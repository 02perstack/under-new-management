extends RefCounted
## #1281 (ACC-3542): an approved work-instruction revision per station (station.instruction), a drift the manager
## cannot see without looking, and an audit that compares the two. A finding takes the same correction and
## prevention steps as a nonconformance. Rates and minutes are game assumptions.

const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="process_audit"
const AUDIT_MINUTES=15
const DRIFT_PCT=20
const DEFECT_PCT=50
const MAX_AUDITS=100

static func gates():
	return load("res://game/sim/quality_gates.gd")

static func audits(model) -> Array:
	return model.s.get(KEY,{}).get("audits",[])

static func find(model, id: int) -> Dictionary:
	for record in audits(model):
		if int(record.id)==id: return record
	return {}

## True while this worker's last audit is still taking their time.
static func busy(model, worker: int) -> bool:
	return audits(model).any(func(record): return int(record.by)==worker and int(model.s.minute)<int(record.minute)+AUDIT_MINUTES)

static func approve(model, station: int, by: int) -> String:
	if station<0 or station>=model.s.stations.size(): return "Choose a station."
	if not gates().has_authority(model,by): return "Approving a work instruction needs quality authority."
	var book: Dictionary=model.s.get(KEY,{"next":1,"next_instruction":1,"audits":[]})
	model.s[KEY]=book
	var machine: Dictionary=model.s.stations[station]
	var held: Dictionary=machine.get("instruction",{})
	if held.is_empty():
		held={"id":int(book.next_instruction),"rev":0,"drift":false}
		book.next_instruction=int(book.next_instruction)+1
	# A new revision on paper does not change what is done at the machine: drift stays until a finding closes.
	held.rev=int(held.rev)+1
	held.by=by
	held.minute=int(model.s.minute)
	machine.instruction=held
	var text: String="Work instruction revision %d approved at %s." % [held.rev,model.station_name(machine)]
	model.log_event(text)
	return text

static func audit(model, station: int, by: int) -> String:
	if station<0 or station>=model.s.stations.size(): return "Choose a station."
	var machine: Dictionary=model.s.stations[station]
	if not machine.has("instruction"): return "Approve a work instruction at this station first."
	if not gates().can_test(model,by): return "A present quality or inspection worker audits a process."
	if busy(model,by): return "That auditor is still on the last audit."
	var book: Dictionary=model.s[KEY]
	if book.audits.size()>=MAX_AUDITS:
		var done: int=book.audits.find_custom(func(record): return not record.has("finding") or record.finding.has("prevention"))
		if done<0: return "The audit log is full of open findings."
		book.audits.remove_at(done)
	var held: Dictionary=machine.instruction
	var record: Dictionary={"id":int(book.next),"instruction":int(held.id),"station":model.station_name(machine),"rev":int(held.rev),
		"drifted":bool(held.drift),"by":by,"minute":int(model.s.minute),"cents":roundi(model.worker_wage(model.s.workers[by])*100.0*AUDIT_MINUTES)}
	book.next=int(book.next)+1
	book.audits.append(record)
	var text: String=report_text(record)
	model.log_event(text)
	return text

static func report_text(record: Dictionary) -> String:
	var said: String="Audit %d at %s against revision %d: the work follows the instruction." if not record.drifted else "Audit %d at %s against revision %d: a step is being skipped."
	return said % [int(record.id),record.station,int(record.rev)]

static func raise_finding(model, id: int, by: int) -> String:
	var record: Dictionary=find(model,id)
	if record.is_empty(): return "Choose a recorded audit."
	if record.has("finding"): return "A finding is already raised."
	if not gates().has_authority(model,by): return "A finding needs quality authority."
	record.finding={}
	var text: String="Finding raised from audit %d." % id
	model.log_event(text)
	return text

static func correct(model, id: int, text: String) -> String:
	var record: Dictionary=find(model,id)
	if record.is_empty() or not record.has("finding"): return "Raise a finding first."
	return gates().record_correction(model,record.finding,"Audit %d" % id,text)

## Prevention closes the finding and puts the station back on the approved standard.
static func prevent(model, id: int, text: String) -> String:
	var record: Dictionary=find(model,id)
	if record.is_empty() or not record.has("finding"): return "Raise a finding first."
	var said: String=gates().record_prevention(model,record.finding,"Audit %d" % id,text)
	if not record.finding.has("prevention"): return said
	for machine in model.s.stations:
		if machine.has("instruction") and int(machine.instruction.id)==int(record.instruction): machine.instruction.drift=false
	return said

## Hook from finish_station_batch for a station with an instruction: the work may drift, and drifted work may be defective.
static func batch(model, machine: Dictionary, job: Dictionary) -> void:
	if job.get("reworked",false): return
	var held: Dictionary=machine.instruction
	var who: String=str(int(held.id))
	if not held.drift and Draws.chance(DRIFT_PCT/100.0,0,"instruction_drift",who,int(job.id)): held.drift=true
	if held.drift and Draws.chance(DEFECT_PCT/100.0,0,"drift_defect",who,int(job.id)): job.drift_defect=int(held.rev)

static func found(job: Dictionary) -> String:
	var rev: int=int(job.drift_defect)
	job.erase("drift_defect")
	return "Work drifted from instruction revision %d" % rev

static func valid_state(state: Dictionary) -> bool:
	var book=state.get(KEY)
	for machine in state.stations:
		if not machine.has("instruction"): continue
		var held=machine.instruction
		if book==null or not held is Dictionary or held.size()!=5 or not Units.whole(held.get("id"),1,1000000) or not Units.whole(held.get("rev"),1,100000): return false
		if not held.get("drift") is bool or not Units.whole(held.get("by"),-1,state.workers.size()-1) or not Units.whole(held.get("minute"),0,int(state.minute)): return false
	for job in state.jobs:
		if job.has("drift_defect") and not Units.whole(job.drift_defect,1,100000): return false
	if book==null: return true
	if not book is Dictionary or book.size()!=3 or not Units.whole(book.get("next"),1,1000000) or not Units.whole(book.get("next_instruction"),1,1000000) or not book.get("audits") is Array or book.audits.size()>MAX_AUDITS: return false
	for record in book.audits:
		if not record is Dictionary or record.size()!=8+int(record.has("finding")) or not record.get("drifted") is bool or not record.get("station") is String: return false
		for key in ["id","instruction","rev","by","minute","cents"]:
			if not Units.whole(record.get(key),-1 if key=="by" else 0,2147483647): return false # -1: they work at another site now
		if int(record.by)>=state.workers.size() or int(record.minute)>int(state.minute): return false
		if not record.has("finding"): continue
		var finding=record.finding
		if not finding is Dictionary or finding.size()!=int(finding.has("correction"))+int(finding.has("prevention")) or (finding.has("prevention") and not finding.has("correction")): return false
		for key in finding:
			if not finding[key] is Dictionary or not finding[key].get("text") is String or not Units.whole(finding[key].get("minute"),0,int(state.minute)): return false
	return true
