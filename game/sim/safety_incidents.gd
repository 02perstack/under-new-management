extends RefCounted

const Receipt=preload("res://game/sim/receiving.gd")
const HarmCheck=preload("res://game/sim/harm_check.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Units=preload("res://game/sim/units.gd")
const HAZARDS=["Blocked access","Near miss","Guard fault","Spill"]

static func valid_zone(zone, max_size: int) -> bool:
	if not zone is Array or zone.size()>12: return false
	var seen: Array=[]
	for cell in zone:
		if not cell is Array or cell.size()!=2 or cell in seen: return false
		if not Units.whole(cell[0],0,max_size-1) or not Units.whole(cell[1],0,max_size-1): return false
		seen.append(cell)
	return true

static func valid_incident(record, station_count: int, shift_length: int) -> bool:
	return (record is Dictionary and Units.whole(record.get("station"),0,station_count-1)
		and Units.whole(record.get("minute"),1,shift_length-1) and record.get("hazard") in HAZARDS
		and Units.whole(record.get("control_minutes"),1,shift_length))

static func configure(model, incidents) -> String:
	if not incidents is Array or incidents.size()>16: return "Use at most 16 safety incidents."
	var entries: Array=[]
	for record in incidents:
		if not valid_incident(record,model.s.stations.size(),model.SHIFT_LENGTH):
			return "Each safety incident needs a station index, a shift minute, a hazard and a positive control time."
		var incident={"station":int(record.station),"minute":int(record.minute),
			"hazard":record.hazard,"control_minutes":int(record.control_minutes)}
		var zone=record.get("zone",[])
		if not valid_zone(zone,model.MAX_SITE_SIZE): return "A safety zone needs up to 12 distinct floor tiles."
		if not zone.is_empty():
			incident.zone=[]
			for point in zone:
				var cell: Vector2i=model.cell_vec(point)
				if model.blocked(cell): return "Safety zone tiles must be unoccupied floor tiles."
				incident.zone.append([cell.x,cell.y])
		# MF-027: an incident may take a person off the floor (injury or absence) from its minute.
		if record.has("absent"):
			if not Units.whole(record.absent,0,model.s.workers.size()-1) or not Units.whole(record.get("absent_minutes"),1,model.SHIFT_LENGTH):
				return "An incident absence names a worker and 1 to %d minutes." % model.SHIFT_LENGTH
			incident.absent=int(record.absent)
			incident.absent_minutes=int(record.absent_minutes)
			var worker: Dictionary=model.s.workers[incident.absent]
			var windows: Array=worker.get("incident_absences",[])
			windows.append([incident.minute,incident.minute+incident.absent_minutes])
			worker.incident_absences=windows
		entries.append(incident)
	entries.sort_custom(func(a,b): return a.minute<b.minute)
	model.s.safety_incidents=entries
	return ""

static func valid_state(state: Dictionary, shift_length: int, max_size: int) -> bool:
	var incidents=state.get("safety_incidents",[])
	if not incidents is Array or incidents.size()>16: return false
	var previous: int=0
	for incident in incidents:
		if not valid_incident(incident,state.stations.size(),shift_length) or incident.minute<previous: return false
		if not valid_zone(incident.get("zone",[]),max_size): return false
		previous=incident.minute
		if incident.has("controlled_at"):
			if not Units.whole(incident.controlled_at,int(incident.minute)+int(incident.control_minutes),int(state.minute)): return false
			if not Units.whole(incident.get("reviewer"),-1,state.workers.size()-1): return false
			var evidence=incident.get("evidence")
			if not evidence is String or evidence.strip_edges().is_empty() or evidence.length()>160: return false
		elif incident.has("reviewer") or incident.has("evidence"):
			return false
		if incident.has("absent") and (not Units.whole(incident.absent,-1 if int(incident.minute)<=int(state.minute) else 0,state.workers.size()-1) or not Units.whole(incident.get("absent_minutes"),1,shift_length)): return false
		if incident.has("recovered_at") and (not incident.has("controlled_at") or not Units.whole(incident.recovered_at,int(incident.controlled_at),int(state.minute))): return false
	return true

## MF-027: recovery is the first minute the stopped machine processes work again after sign-off.
static func advance_recovery(model) -> void:
	for incident in model.s.get("safety_incidents",[]):
		if not incident.has("controlled_at") or incident.has("recovered_at"): continue
		var station: Dictionary=model.s.stations[incident.station]
		if station.busy>=0 and model.s.workers[station.busy].task=="Processing":
			incident.recovered_at=int(model.s.minute)
			model.log_event("%s recovered at minute %d, %dm after the %s." % [model.station_name(station),int(model.s.minute),int(model.s.minute)-int(incident.minute),incident.hazard.to_lower()])

static func restricted_tiles(state: Dictionary) -> Dictionary:
	var tiles: Dictionary={}
	for incident in state.get("safety_incidents",[]):
		if incident.minute>state.minute: break
		if incident.has("controlled_at"): continue
		for tile in incident.get("zone",[]):
			tiles[Vector2i(int(tile[0]),int(tile[1]))]=true
	if state.has(REPORTS): report_tiles(state,tiles)
	return tiles


# ------------------------------------------------------------------ Worker reports (MF-026, MF-028)
## ACC-273 (MF-026): any worker raises a concern or near miss and may stop the affected machine
## (stop-work authority). Only that machine pauses (station.holds.report); other work continues.
## A report nobody owns climbs the role ladder (floor lead, general manager, owner). Reports are never
## removed and the reporter's pay, morale and score are untouched: there is no reporting penalty.
## ACC-274 (MF-028): an investigation names an owner and the evidence check; a corrective action and
## the owner's recorded evidence are both needed before someone with restart authority lifts the stop.
## The next shift verifies the correction; a failed verification stops the machine again and keeps
## the earlier attempt in history. Optional state.safety_reports {reports, next}; absent costs nothing.

const REPORTS="safety_reports"
const REPORT_KINDS=["concern","near_miss"]
## Stands for the name of somebody whose place in the crew is gone (site_market.gd:drop_finished_records).
const ELSEWHERE="Someone now at another site"
const REPORT_HAZARDS=["Blocked access","Near miss","Guard fault","Spill","Lifting","Noise","Dust","Hot work","Stored energy","Vehicle crossing","Obstruction",
	"Chemical","Biological","Heat","Severe weather","Sharp edge","Flammable liquid","Racking","Radiation"]
const ESCALATE_MINUTES=10
const ESCALATION=["floor","gm","owner"]
const LEVEL_TITLES=["Floor lead","General manager","Owner"]
const MAX_REPORTS=64
const MAX_NOTE=160
## #439: shown on every safety screen until a lesson has a reviewed jurisdiction.
const BASIS="Generic exercise: not based on any country's law, not reviewed by a qualified person, and not legal advice."
const HOLD_KEYS=["report","obstruction","maintenance","utility","sensor"]

static func note_ok(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=MAX_NOTE

static func reports(state: Dictionary) -> Array:
	return state.get(REPORTS,{}).get("reports",[])

static func find_report(model, id: int) -> Dictionary:
	for record in reports(model.s):
		if int(record.id)==id: return record
	return {}

## station.holds {report, obstruction, maintenance, utility, sensor}: any entry stops that machine only.
static func hold(station: Dictionary, key: String, value) -> void:
	var holds: Dictionary=station.get("holds",{})
	holds[key]=value
	station.holds=holds

static func release(station: Dictionary, key: String) -> void:
	if not station.has("holds"): return
	station.holds.erase(key)
	if station.holds.is_empty(): station.erase("holds")

## The machine carries the newest open stopping report; it runs again only when none is open.
static func refresh_hold(model, station: int) -> void:
	var newest: int=-1
	for record in reports(model.s):
		if int(record.station)==station and record.stopped and not record.has("restart"): newest=maxi(newest,int(record.id))
	if newest>0: hold(model.s.stations[station],"report",newest)
	else: release(model.s.stations[station],"report")

static func valid_holds(state: Dictionary) -> bool:
	for station in state.stations:
		if not station.has("holds"): continue
		var holds=station.holds
		if not holds is Dictionary or holds.is_empty(): return false
		for key in holds:
			if key not in HOLD_KEYS: return false
			var value=holds[key]
			if key=="obstruction":
				if not note_ok(value): return false
			elif not Units.whole(value,1,2147483647 if key=="sensor" else 100000): return false
	return true

static func present(model, index: int) -> bool:
	return index>=0 and index<model.s.workers.size() and model.within_worker_calendar(model.s.workers[index])

## Raise a concern. `stop` uses the reporter's stop-work authority on that machine only.
static func report(model, worker: int, station: int, hazard: String, note: String, kind: String="concern", stop: bool=true, zone: Array=[]) -> String:
	if worker<0 or worker>=model.s.workers.size() or model.s.workers[worker].has("departed"): return "Choose a worker on the crew."
	if station<0 or station>=model.s.stations.size(): return "Choose the machine or work area concerned."
	if hazard not in REPORT_HAZARDS or kind not in REPORT_KINDS: return "Choose a hazard and whether it is a concern or a near miss."
	if not note_ok(note): return "Describe what was seen in 1–160 characters."
	if not valid_zone(zone,model.MAX_SITE_SIZE): return "A stopped zone needs up to 12 distinct floor tiles."
	if not model.s.has(REPORTS): model.s[REPORTS]={"reports":[],"next":1}
	var book: Dictionary=model.s[REPORTS]
	if book.reports.size()>=MAX_REPORTS: return "The report book is full. Close and verify older reports first."
	var record: Dictionary={"id":int(book.next),"by":worker,"station":station,"hazard":hazard,"kind":kind,"note":note.strip_edges(),
		"minute":int(model.s.minute),"stopped":stop,"level":0,"escalations":[],"history":[]}
	if not zone.is_empty(): record.zone=zone.map(func(cell): return [int(cell[0]),int(cell[1])])
	book.next=int(book.next)+1
	book.reports.append(record)
	var machine: Dictionary=model.s.stations[station]
	var text: String="%s reported %s at %s: %s" % [model.s.workers[worker].name,("a near miss" if kind=="near_miss" else hazard.to_lower()),model.station_name(machine),record.note]
	if stop:
		refresh_hold(model,station)
		text+=" Work stopped at this machine only; other work continues."
		if record.has("zone"): model.replan_travel()
	model.log_event(text)
	if machine.busy>=0: model.trace_order(model.s.jobs[model.s.workers[machine.busy].job],text)
	return text

## ACC-300 (#109): a supervisor (the acting floor lead or general manager) stops one machine for a stated
## safety concern. It is an ordinary report hold: only investigation, correction, evidence and an
## authorised restart clear it, never money. No penalty to the reporter; the concern is a leading
## indicator, counted apart from lagging incidents.
static func supervisor_authority(model, worker: int) -> bool:
	for role in ["floor","gm"]:
		var who: Dictionary=Delegation.acting(model,role)
		if not who.is_empty() and int(who.index)==worker: return true
	return false

static func stop_work(model, worker: int, station: int, hazard: String, note: String) -> String:
	if not supervisor_authority(model,worker): return "Anyone can stop for danger: raise a report with stop work on. Only the supervisor's formal stop-work hold on the record needs the acting floor lead or general manager; restart and override of a safety stop need authority too."
	var before: int=reports(model.s).size()
	var text: String=report(model,worker,station,hazard,note,"concern",true)
	if reports(model.s).size()==before: return text
	model.log_f("Leading indicator: concern raised at %s (%s).",[model.station_name(model.s.stations[station]),hazard])
	return text

## Leading (concerns raised, stops) against lagging (incidents that happened) safety measures.
static func indicators(state: Dictionary) -> Dictionary:
	var list: Array=reports(state)
	return {"concerns_raised":list.size(),"stops":list.filter(func(r): return r.stopped).size(),
		"open_stops":list.filter(func(r): return r.stopped and not r.has("restart")).size(),"incidents":state.get("safety_incidents",[]).size()}

static func escalation_owner(model, level: int) -> String:
	if level>=2: return "Owner"
	var who: Dictionary=Delegation.acting(model,ESCALATION[level])
	return str(model.s.workers[int(who.index)].name) if not who.is_empty() else ""

## ACC-1385 (#109): what each open report's choice protected and cost, counted minute by minute. `exposed` is work done
## at the machine while the concern stood; `held` is time it was stopped, `lost` the part with an order waiting for it.
## These are exposure minutes, not predicted injuries.
static func count_exposure(model) -> void:
	var told: Array=[] # #1633: several reports of one danger are one minute beside it
	for record in reports(model.s):
		if record.has("restart"): continue
		var machine: Dictionary=model.s.stations[int(record.station)]
		if record.stopped:
			record.held=int(record.get("held",0))+1
			if model.floor_jobs().any(func(job): return job.status=="Waiting" and int(job.stage)==int(machine.kind)): record.lost=int(record.get("lost",0))+1
		elif int(machine.busy)>=0 and model.s.workers[int(machine.busy)].task=="Processing" and HarmCheck.works(model,model.s.workers[int(machine.busy)]):
			record.exposed=int(record.get("exposed",0))+1
			var spot_cleared: bool=model.s.get("safety_incidents",[]).any(func(incident): return int(incident.station)==int(record.station) and incident.hazard==record.hazard and int(incident.get("controlled_at",-1))>=int(record.minute))
			if spot_cleared or [record.station,record.hazard] in told: continue
			told.append([record.station,record.hazard])
			HarmCheck.note(model,int(machine.busy),"exposed",int(record.station),str(record.hazard))

## Tick: a report nobody owns climbs the role ladder every ESCALATE_MINUTES, at once when the
## current level has nobody acting.
static func advance_reports(model) -> void:
	count_exposure(model)
	var minute: int=int(model.s.minute)
	for record in model.s[REPORTS].reports:
		if record.has("investigation") or int(record.level)>=2: continue
		var since: int=int(record.escalations.back().minute) if not record.escalations.is_empty() else int(record.minute)
		if minute-since<ESCALATE_MINUTES and not escalation_owner(model,int(record.level)).is_empty(): continue
		record.level=int(record.level)+1
		var to: String=escalation_owner(model,int(record.level))
		record.escalations.append({"minute":minute,"to":"%s · %s" % [LEVEL_TITLES[int(record.level)],to if not to.is_empty() else "nobody acting"]})
		model.log_event("Report %d escalated to the %s." % [int(record.id),LEVEL_TITLES[int(record.level)].to_lower()])

## A business names who may restart (owner, 2 January 2027). Without a name nobody at work may. Only a floor without a business, where nobody can be named, lets anybody.
static func has_authority(model, worker: int) -> bool:
	if not present(model,worker): return false
	for role in ["floor","gm"]:
		var who: Dictionary=Delegation.acting(model,role)
		if not who.is_empty() and int(who.index)==worker: return true
	if int(model.s.get("business",{}).get("lead",-1))==worker: return true
	return not model.s.has(Delegation.KEY) and not model.s.has("business")

## MF-028: assign an owner and the evidence check that must pass before restart.
static func investigate(model, id: int, owner: int, check: String) -> String:
	var record: Dictionary=find_report(model,id)
	if record.is_empty(): return "Choose a recorded report."
	if record.has("restart"): return "This report has already been restarted."
	if not present(model,owner): return "The investigation owner must be at work."
	if not note_ok(check): return "Name the evidence check in 1–160 characters."
	record.investigation={"owner":owner,"check":check.strip_edges(),"minute":int(model.s.minute)}
	var text: String="Report %d investigation owned by %s. Evidence check: %s" % [id,model.s.workers[owner].name,record.investigation.check]
	model.log_event(text)
	return text

static func correct(model, id: int, action: String) -> String:
	var record: Dictionary=find_report(model,id)
	if record.is_empty() or not record.has("investigation"): return "Assign an investigation owner first."
	if record.has("restart"): return "This report has already been restarted."
	if not note_ok(action): return "Describe the corrective action in 1–160 characters."
	record.action={"text":action.strip_edges(),"minute":int(model.s.minute)}
	record.erase("owner_ok")
	model.log_f("Report %d corrective action: %s",[id,record.action.text])
	return "Corrective action recorded for report %d." % id

static func record_evidence(model, id: int, by: int, evidence: String) -> String:
	var record: Dictionary=find_report(model,id)
	if record.is_empty() or not record.has("action"): return "Record the corrective action before its evidence."
	if record.has("restart"): return "This report has already been restarted."
	if by!=int(record.investigation.owner): return "The investigation owner records the evidence check."
	if not present(model,by): return "The investigation owner must be at work."
	if not note_ok(evidence): return "Describe the evidence in 1–160 characters."
	record.evidence={"text":evidence.strip_edges(),"minute":int(model.s.minute),"by":by}
	model.log_f("Report %d evidence: %s",[id,record.evidence.text])
	return "Evidence recorded for report %d." % id

## Conditions still missing before restart (empty when the stop may be lifted).
static func restart_blockers(record: Dictionary) -> Array:
	var missing: Array=[]
	if not record.has("investigation"): missing.append("an investigation owner and evidence check")
	if not record.has("action"): missing.append("a corrective action")
	if not record.has("evidence"): missing.append("the evidence check result")
	return missing

static func authorise_restart(model, id: int, by: int) -> String:
	var record: Dictionary=find_report(model,id)
	if record.is_empty(): return "Choose a recorded report."
	if record.has("restart"): return "This report has already been restarted."
	var missing: Array=restart_blockers(record)
	if not missing.is_empty(): return "The stop stays in place until it has %s." % ", ".join(missing)
	if not has_authority(model,by): return "Restart needs the acting floor lead, general manager or business lead."
	if not record.history.is_empty() and not record.has("owner_ok"): return "A correction on this report already failed, so a supervisor may not restart it alone. Escalate it to the owner, who approves the restart or sends it back."
	var next_shift: int=maxi(int(model.s.minute)+1,model.shift_start()+model.SHIFT_LENGTH)
	record.restart={"by":by,"minute":int(model.s.minute),"verify_from":next_shift}
	var machine: Dictionary=model.s.stations[int(record.station)]
	refresh_hold(model,int(record.station))
	if record.has("zone"): model.replan_travel()
	var text: String="%s authorised restart at %s after report %d. Verify the correction from minute %d." % [model.s.workers[by].name,model.station_name(machine),id,next_shift]
	model.log_event(text)
	return text

## #438: the owner's answer to an escalated restart. Approval covers this action only; sending it back
## clears the action and its evidence, and the stop stays.
static func owner_decision(model, id: int, approve: bool) -> String:
	var record: Dictionary=find_report(model,id)
	if record.is_empty() or record.has("restart"): return "Choose a report that is waiting for restart."
	if record.history.is_empty(): return "No correction has failed on this report. A supervisor may do alone what it needs."
	if not restart_blockers(record).is_empty(): return "The owner cannot decide until there is a new corrective action and its evidence."
	if approve:
		record.owner_ok={"minute":int(model.s.minute)}
		model.log_f("Report %d: the owner approved the restart.",[id])
		return "The owner approved the restart for report %d." % id
	for key in ["action","evidence","owner_ok"]: record.erase(key)
	model.log_f("Report %d: the owner sent the fix back.",[id])
	return "The owner sent report %d back for a stronger fix. The stop stays." % id

## MF-028: the next shift checks whether the correction held. A failed check stops the machine again.
static func verify_report(model, id: int, by: int, held: bool, note: String) -> String:
	var record: Dictionary=find_report(model,id)
	if record.is_empty() or not record.has("restart"): return "Restart the work before verifying the correction."
	if record.has("verified"): return "This correction is already verified."
	if int(model.s.minute)<int(record.restart.verify_from): return "Verify the correction on the next shift, from minute %d." % int(record.restart.verify_from)
	if not present(model,by): return "The verifier must be at work."
	if not note_ok(note): return "Describe what was verified in 1–160 characters."
	var machine: Dictionary=model.s.stations[int(record.station)]
	if held:
		record.verified={"by":by,"minute":int(model.s.minute),"note":note.strip_edges()}
		model.log_f("Report %d correction verified by %s: %s",[id,model.s.workers[by].name,record.verified.note])
		return "Correction held. Report %d closed and kept on record." % id
	if record.history.size()>=8: record.history.pop_front() # a save holds 8; a ninth made it unloadable
	record.history.append({"investigation":record.investigation,"action":record.action,"evidence":record.evidence,"restart":record.restart,
		"failed":{"by":by,"minute":int(model.s.minute),"note":note.strip_edges()}})
	for key in ["action","evidence","restart","owner_ok"]: record.erase(key)
	if int(record.investigation.owner)<0: record.erase("investigation") # they work at another site now: somebody here takes it over
	refresh_hold(model,int(record.station))
	if record.has("zone"): model.replan_travel()
	model.log_f("Report %d correction did not hold: %s Work stopped again at %s.",[id,note.strip_edges(),model.station_name(machine)])
	return "Correction did not hold. The machine is stopped until a new action and evidence are recorded."

static func report_status(record: Dictionary) -> String:
	if record.has("verified"): return "Verified"
	if record.has("restart"): return "Restarted · verify next shift"
	if record.has("evidence"): return "Ready for restart"
	if record.has("investigation"): return "Investigating"
	return "Escalated to the %s" % LEVEL_TITLES[int(record.level)].to_lower() if int(record.level)>0 else "Raised"

## Every report stays visible, open or closed, newest first.
static func report_lines(model) -> Array:
	var lines: Array=[]
	for record in reports(model.s):
		lines.push_front("Report %d · %dm · %s · %s · %s · %s" % [int(record.id),int(record.minute),str(model.s.workers[int(record.by)].name) if int(record.by)>=0 else ELSEWHERE,
			record.hazard,model.station_name(model.s.stations[int(record.station)]),report_status(record)])
	return lines

static func report_tiles(state: Dictionary, tiles: Dictionary) -> void:
	for record in reports(state):
		if record.has("restart") or not record.stopped or not record.has("zone"): continue
		for tile in record.zone: tiles[Vector2i(int(tile[0]),int(tile[1]))]=true

const STEP_KEYS={
	"investigation":{"owner":"worker","check":"note","minute":"minute"},
	"action":{"text":"note","minute":"minute"},
	"evidence":{"text":"note","minute":"minute","by":"worker"},
	"restart":{"by":"worker","minute":"minute","verify_from":"future"},
	"verified":{"by":"worker","minute":"minute","note":"note"},
	"failed":{"by":"worker","minute":"minute","note":"note"},
}

static func valid_step(value, keys: Dictionary, workers: int, minute: int) -> bool:
	if not value is Dictionary or value.size()!=keys.size(): return false
	for key in keys:
		match keys[key]:
			"worker": if not Units.whole(value.get(key),-1,workers-1): return false
			"minute": if not Units.whole(value.get(key),0,minute): return false
			"note": if not note_ok(value.get(key)): return false
			"future": if not Units.whole(value.get(key),1,2147483647): return false
	return true

static func valid_reports(state: Dictionary, max_size: int) -> bool:
	if not valid_holds(state): return false
	if not state.has(REPORTS): return state.stations.all(func(station): return not station.get("holds",{}).has("report"))
	var book=state[REPORTS]
	if not book is Dictionary or book.size()!=2 or not book.get("reports") is Array or not Units.whole(book.get("next"),1,100000): return false
	if book.reports.size()>MAX_REPORTS: return false
	var workers: int=state.workers.size()
	var minute: int=int(state.minute)
	var ids: Dictionary={}
	var held: Dictionary={}
	for record in book.reports:
		if not record is Dictionary or not Units.whole(record.get("id"),1,int(book.next)-1) or ids.has(record.id): return false
		ids[record.id]=true
		if not Units.whole(record.get("by"),-1,workers-1) or not Units.whole(record.get("station"),0,state.stations.size()-1): return false
		if record.get("hazard") not in REPORT_HAZARDS or record.get("kind") not in REPORT_KINDS or not note_ok(record.get("note")): return false
		if not Units.whole(record.get("minute"),0,minute) or not record.get("stopped") is bool or not Units.whole(record.get("level"),0,2): return false
		for key in ["exposed","held","lost"]:
			if not Units.whole(record.get(key,0),0,minute): return false
		if not valid_zone(record.get("zone",[]),max_size) or not record.get("escalations") is Array or not record.get("history") is Array: return false
		if record.escalations.size()!=int(record.level): return false
		for step in record.escalations:
			if not step is Dictionary or step.size()!=2 or not Units.whole(step.get("minute"),int(record.minute),minute) or not note_ok(step.get("to")): return false
		for key in STEP_KEYS:
			if key!="failed" and record.has(key) and not valid_step(record[key],STEP_KEYS[key],workers,minute): return false
		for pair in [["action","investigation"],["evidence","action"],["restart","evidence"],["verified","restart"]]:
			if record.has(pair[0]) and not record.has(pair[1]): return false
		if record.history.size()>8: return false
		if record.has("owner_ok") and (not record.has("evidence") or record.history.is_empty() or not valid_step(record.owner_ok,{"minute":"minute"},workers,minute)): return false
		for entry in record.history:
			if not entry is Dictionary or entry.size()!=5: return false
			for key in ["investigation","action","evidence","restart","failed"]:
				if not valid_step(entry.get(key),STEP_KEYS[key],workers,minute): return false
		if record.stopped and not record.has("restart"): held[int(record.station)]=maxi(int(held.get(int(record.station),0)),int(record.id))
	for index in state.stations.size():
		var holds=state.stations[index].get("holds",{})
		if holds.has("report") != held.has(index): return false
		if holds.has("report") and int(holds.report)!=held[index]: return false
	return true
