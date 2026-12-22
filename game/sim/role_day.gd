extends RefCounted
## "A player can work as X" (#451 and its children): a role is DATA over the one simulation. Training/role-days.json
## says what the role sees, what is hidden, which decisions it may make, the day's goals and the debrief template.
## This file only loads that data, gates decisions by the role's authority and calls existing actions
## (Delegation, Safety, Teaching, Huddle). There is no second simulation; a decision outside the role's authority is
## escalated (recorded, not performed), and the simulation's own authority rules still apply to what is performed.
##
## Every player-facing string is {"en","es"}. Research is a record for reviewers, in English. Review status is
## data and is never advanced by code: a person who does the job must check the role and say what they said.

const Model=preload("res://game/sim/simulation.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Teaching=preload("res://game/sim/teaching.gd")
const Supplier=preload("res://game/sim/supplier_performance.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Shipping=preload("res://game/sim/shipping.gd")
const Capacity=preload("res://game/sim/capacity_plan.gd")
const Kaizen=preload("res://game/sim/kaizen_event.gd")
const Projects=preload("res://game/sim/project_record.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Quote=preload("res://game/sim/quote_model.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const EnvRollup=preload("res://game/sim/environment_rollup.gd")
const People=preload("res://game/sim/people.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Board=preload("res://game/sim/board_pack.gd")
const Strategy=preload("res://game/sim/strategy_ledger.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const FiveS=preload("res://game/sim/five_s.gd")
const FILE="res://Training/roles/role-days.json"
const UNCHECKED="not checked by a person who does the job"
const DECISIONS=["report","stop_work","act","teach_begin","teach_step","train","huddle","sign_off","review_quality","supplier_order","receive_stock","putaway","sample_lot","release_lot","extra_collection","appoint","capacity_commit","kaizen_join","kaizen_open","kaizen_observe","kaizen_plan","kaizen_trial","kaizen_standard","kaizen_report","project_open","project_step","project_link","flow_trial","quote_compare","book_quote","revise_commitment","reconcile_accounts","return_order","environment_compare","conversation","reserve_adjustment","development_goal","development_review","labour_preview","product_revision","capital_compare","commission_plan","commission_launch","board_commit","board_read","strategy_compare","customer_terms","make_safe","authorise_restart","lead_fix",
	"service_idle","kaizen_start","kaizen_follow","bench_check","repair_when_down","book_bid","customer_dates","move_machine","upgrade","note","try_on_copy","add_plate","pause_machine","book_installer","install_machine","answer_variation"]
const MAX_TICKS=60

static func data() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return parsed if parsed is Dictionary else {}

static func roles() -> Dictionary:
	return data().get("roles",{})

static func text(entry, spanish: bool=false) -> String:
	if entry is Dictionary: return str(entry.get("es" if spanish else "en",entry.get("en","")))
	return str(entry)

## What a role can read from the model. The role's `sees` list picks from these; nothing else is shown.
static func facts() -> Dictionary:
	return {
		"product_revision":func(m): return str(m.s.get("business",{}).get("product_plan",{}).get("revision",0)),
		"capital_projects":func(m): return str(m.s.get(Capital.KEY,{}).get("projects",[]).size()),
		"board_targets":func(m): return str(m.s.get(Board.KEY,{}).get("quarters",[]).size()),
		"customer_terms":func(m): return str(m.s.get("business",{}).get("customer_terms",0)),
		"development_goals":func(m): return str(m.s.workers.reduce(func(total,w): return total+w.get("development_goals",[]).size(),0)),
		"reserved_windows":func(m): return str(m.s.workers.reduce(func(total,w): return total+w.get("reserved_work",[]).size(),0)),
		"environment_energy":func(m): return "%.2f" % EnvRollup.totals(m).energy_kwh,
		"booked_due":func(m): return str(m.s.get("business",{}).get("booked_bid",{}).get("due",-1)),
		"booked_price":func(m): return str(m.s.get("business",{}).get("booked_bid",{}).get("price",0)),
		"receivables":func(m): return str(m.s.get("finance",{}).get("receivables",0)),
		"collected":func(m): return str(m.s.get("finance",{}).get("collected",0)),
		"floor_cover":func(m): return str(Delegation.acting(m,"floor").get("index",-1)),
		"plan_months":func(m): return str(Capacity.months(m).size()),
		"sheet_stock":func(m): return str(m.s.supply.stock[0]),
		"assembly_wear":func(m): return str(m.s.stations[1].get("wear",0)),
		"new_machine":func(m): return str(m.s.stations[3].worked if m.s.stations.size()>3 else 0),
		"steps_walked":func(m): return str(m.s.travel),
		"orders_out":func(m): return str(m.s.completed),
		"bench_search":func(m): return str(Kaizen.search(m)),
		"event_minutes":func(m): return str(maxi(0,Kaizen.remaining(m))),
		"kaizen_trials":func(m): return str(Kaizen.book(m).get("trials",[]).size()),
		"project_steps":func(m): return str(m.s.get(Projects.KEY,[{}])[0].get("steps",[]).size()) if not m.s.get(Projects.KEY,[]).is_empty() else "0",
		"receiving_units":func(m): return str(m.warehouse_load(-1)),
		"rack_units":func(m): return str(m.warehouse_load(0))+" / "+str(m.warehouse_load(1)),
		"collection_minute":func(m): return str(m.s.get("shipping",{}).get("extra_pickup",{}).get("minute",-1)),
		"dispatch_count":func(m): return str(m.s.jobs.filter(func(j): return j.has("dispatched_at")).size()),
		"supplier_evidence":func(m): return "\n".join(Supplier.lines(m,Supplier.compare(m,0,2,0,16))),
		"cash":func(m): return m.dollars(int(m.s.cash)),
		"learner_skills":func(m): return str(m.s.workers[0].skills.size()),
		"spares":func(m): return str(m.s.supply.get("spares",0)),
		"quality_held":func(m): return str(int(m.s.get("quality_hold",false))),
		"quality_reviewed":func(m): return str(int(m.s.get("quality_standard",false))),
		"on_time":func(m): return str(m.on_time()),
		"broken":func(m): return ", ".join(m.s.stations.filter(func(st): return st.get("broken",false)).map(func(st): return m.station_name(st))),
		"concerns":func(m): return str(Safety.indicators(m.s).concerns_raised),
		"audit":func(m): return "\n".join(Delegation.audit_lines(m)),
	}

## What a playable day measures beyond the shared counts: whole numbers read from the model. A role lists the ones it
## uses in `play.measures`; its texts show them as {name} and its goals name them as `fact`.
static func measures() -> Dictionary:
	return {
		"trust_1":func(m): return _crew_score(m,1,"trust"),
		"voice_2":func(m): return _crew_score(m,2,"voice"),
		"finished":func(m): return int(m.s.completed),
		"kept_today":func(m): return _kept(m,1),
		"kept_tomorrow":func(m): return _kept(m,2),
		"search":func(m): return Kaizen.search(m),
		"minutes_saved":func(m): return int(m.s[FiveS.KEY].baseline)-Kaizen.search(m),
		"bench_users":func(m): return Kaizen.book(m).team.filter(func(i): return m.ASSEMBLY in m.s.workers[i].skills).size(),
		"places_marked":func(m): return Kaizen.area(m).items.filter(func(item): return item.placed).size(),
		"event_left":func(m): return Kaizen.remaining(m),
		"trials_worse":func(m): return Kaizen.book(m).trials.filter(func(t): return t.reverted).size(),
		"promised":func(m): return int(Capacity.months(m).back().forecast) if not Capacity.months(m).is_empty() else 0,
		"promise_gap":func(m): return absi(measures()["promised"].call(m)-_kept(m,2)),
		"promise_true":func(m): return int(measures()["promised"].call(m)<=_kept(m,2) and measures()["promise_gap"].call(m)<=1),
		"broken_promises":func(m): return maxi(0,measures()["promised"].call(m)-_kept(m,2)),
		"pallets":func(m): return int(m.s.supply.purchase_count),
		"mara_hour":func(m): return int(m.s.workers[0].get("reserved_work",[]).any(func(row): return str(row.reason).contains("given by Jules"))),
		"pushed_aside":func(m): return int(int(m.s.jobs[7].due)==195 and int(m.s.jobs[6].due)==206),
		"rush_kept":func(m): return int(m.s.jobs[7].status=="Delivered" and int(m.s.jobs[7].due)<=195 and int(m.s.jobs[7].finished)<=195),
		"assembly_wear":func(m): return int(m.s.stations[1].get("wear",0)),
		"assembly_failed":func(m): return int(m.s.get("event_history",[]).any(func(e): return str(e.text).begins_with("Assembly failed after"))),
		"first_look":func(m): return _noted(m,"first look"),
		"layout_evidence":func(m): return int(_noted(m,"first look")==2 or _noted(m,"layout tried")==1),
		"report_fair":func(m): return _noted(m,"report"),
		"order_minutes":func(m): return int(m.s.jobs[0].get("inspected_at",m.s.minute))-int(m.s.jobs[0].started),
		"order_work":func(m): return m.DURATIONS.slice(0,m.CORE_STAGES).reduce(func(total,minutes): return total+int(minutes),0),
		"cutting_wear":func(m): return int(m.s.stations[0].get("wear",0)),
		"side_by_side":func(m): return int(m.s.stations[1].cell==[4,4]),
		"new_design":func(m): return int(m.s.business.product_plan.module==1)+int(m.s.business.product_plan.get("simplified",false)),
		"plates_added":func(m): return m.s.jobs.slice(0,8).filter(func(j): return int(j.product.module)==1).size(),
		"stronger_out":func(m): return m.s.jobs.slice(8).filter(func(j): return int(j.product.module)==1 and j.status=="Delivered").size(),
		"idea_kept":func(m): return _noted(m,"idea"),
		"new_machine":func(m): return int(m.s.stations[3].worked) if m.s.stations.size()>3 else 0,
		"near_machine":func(m): return int(_noted(m,"spot")>0),
		"told_true":func(m): return int(_noted(m,"cost told")==1 and _noted(m,"result told")>0),
		"check_agreed":func(m): return int(_noted(m,"result told")==2),
		"faster_machine":func(m): return int(m.station_level(m.s.stations[1])>1),
		"sheet_left":func(m): return int(m.s.supply.stock[0]),
		"gain_held":func(m): return int(Kaizen.book(m).follow.get("held",false)),
	}

## What the player wrote into the open project record under this name, 0 when nothing.
static func _noted(model, key: String) -> int:
	for project in model.s.get(Projects.KEY,[]):
		for entry in project.evidence: if str(entry.ref).begins_with(key+"="): return int(str(entry.ref).get_slice("=",1))
	return 0

## Orders on time in the next shift if these changes were made now, played on a copy.
static func _tomorrow_with(model, changes: Array, cap: int=0) -> int:
	var copy=model.copy_model()
	if cap>0: copy.set_wip_cap(cap)
	var due: Array=changes
	while int(copy.s.business.shift)<3:
		due=due.filter(func(change): return not _apply(copy,change).ok)
		copy.tick()
		if copy.shift_ended() and not copy.next_business_shift().begins_with("New shift"): break
	return _kept(copy,2)

## Orders due in the given shift that were delivered by their due minute.
static func _kept(model, shift: int) -> int:
	var from: int=(shift-1)*model.SHIFT_LENGTH
	return model.s.jobs.filter(func(j): return j.status=="Delivered" and int(j.finished)<=int(j.due) and int(j.due)>from+8 and int(j.due)<=from+model.SHIFT_LENGTH+8).size()

## How a crew member feels after the day's conversations (#106): trust or voice, 0-100, 50 at the start.
static func _crew_score(model, index: int, field: String) -> int:
	return int(Talk.state_for(model,index)[field])

static func measured(model, role: Dictionary) -> Dictionary:
	var values: Dictionary={}
	var read: Dictionary=measures()
	for key in role.play.get("measures",[]): values[key]=int(read[key].call(model))
	return values

## A text with its {measures} filled in, followed by the `also` lines whose measure is in range in this day.
static func say(entry, also: Array, values: Dictionary, spanish: bool) -> String:
	var lines: Array=[text(entry,spanish)]
	for line in also:
		var value: int=int(values.get(line.fact,0))
		if value>=int(line.get("at_least",value)) and value<=int(line.get("at_most",value)): lines.append(text(line,spanish))
	var said: String=" ".join(lines)
	for key in values: said=said.replace("{%s}" % key,_number(values[key],spanish))
	return said

static func _number(value: int, spanish: bool) -> String:
	if not spanish: return Model.format_money(value)
	return Model.format_money(value).replace(",",".") if absi(value)>=10000 else str(value)

## The role's window on a model: only the facts it may see, with their labels. Hidden ones are listed with the reason.
## A playable day may show its own window (`play.view`: sees, labels, hidden).
static func view(model, id: String, spanish: bool=false, playing: bool=false) -> Dictionary:
	var role: Dictionary=roles().get(id,{})
	if playing: role=role.merged(role.play.get("view",{}),true)
	var read: Dictionary=facts()
	var shown: Array=[]
	for key in role.get("sees",[]):
		if read.has(key): shown.append({"id":key,"label":text(role.labels.get(key,key),spanish),"value":read[key].call(model)})
	return {"title":text(role.get("title",""),spanish),"sees":shown,
		"hidden":role.get("hidden",[]).map(func(h): return {"id":h.id,"why":text(h.why,spanish)})}

## Data problems, empty when the role is well formed. Run by the test for every role in the file.
static func problems(id: String, role: Dictionary) -> Array:
	var bad: Array=[]
	for key in ["issue","epic","title","question","sees","labels","hidden","may","setup","goals","decisions","debrief","tradeoffs","research","review"]:
		if not role.has(key): bad.append("%s lacks %s" % [id,key])
	if not bad.is_empty(): return bad
	if str(role.review.get("status",""))!=UNCHECKED: bad.append(id+" claims a check no one has recorded")
	for key in ["duties","rhythm","authority","safety"]:
		if not (role.research.get(key,[]) is Array) or role.research[key].is_empty(): bad.append("%s research lacks %s" % [id,key])
	var cited: Dictionary={}
	for source in role.research.get("sources",[]): cited[source.id]=true
	for key in ["duties","rhythm","authority","safety"]:
		for claim in role.research.get(key,[]):
			if not cited.has(str(claim.get("source",""))): bad.append("%s claim cites an unlisted source: %s" % [id,claim.get("text","")])
	for key in role.sees: if not facts().has(key): bad.append("%s sees unknown fact %s" % [id,key])
	for hidden in role.hidden: if hidden.id in role.sees: bad.append("%s both shows and hides %s" % [id,hidden.id])
	for decision in role.decisions: if str(decision["do"]) not in DECISIONS: bad.append("%s uses unknown decision %s" % [id,decision["do"]])
	for entry in [role.title,role.question,role.debrief]: if not _both(entry): bad.append(id+" lacks a Spanish string")
	for tradeoff in role.tradeoffs: for key in ["choice","gain","cost"]: if not _both(tradeoff.get(key)): bad.append(id+" trade-off lacks "+key)
	for goal in role.goals: if not _both(goal.get("text")): bad.append(id+" goal lacks a Spanish string")
	for key in role.labels: if not _both(role.labels[key]): bad.append(id+" label lacks Spanish: "+key)
	for hidden in role.hidden: if not _both(hidden.get("why")): bad.append(id+" hidden reason lacks Spanish")
	var known: Array=["exposed_minutes","held_minutes","on_time","restarts","told_at_once","unexposed","fixed"]+role.get("play",{}).get("measures",[])
	for key in role.get("play",{}).get("measures",[]): if not measures().has(key): bad.append("%s uses unknown measure %s" % [id,key])
	var also: Array=role.get("play_also",[]).duplicate()
	for goal in role.get("play_goals",[]): if goal.fact not in known: bad.append("%s play goal names unknown measure %s" % [id,goal.fact])
	for moment in role.get("moments",[]):
		also.append_array(moment.get("also",[]))
		for option in moment.get("options",[]): also.append_array(option.get("also",[]))
		if not _both(moment.get("prompt")) or moment.get("options",[]).size()<2: bad.append(id+" moment needs a bilingual prompt and at least two options")
		for option in moment.get("options",[]):
			for key in ["text","after"]+(["else"] if option.has("when") else []): if not _both(option.get(key)): bad.append(id+" option lacks "+key)
			if option.has("when") and option.when.fact not in known: bad.append("%s option waits on unknown measure %s" % [id,option.when.fact])
			for decision in option.get("do",[]): if str(decision["do"]) not in DECISIONS: bad.append("%s uses unknown decision %s" % [id,decision["do"]])
	var told: Array=role.get("play",{}).get("events",[]).duplicate()
	for moment in role.get("moments",[]): for option in moment.options: told.append_array(option.get("do",[]))
	for entry in told:
		if str(entry["do"]) not in DECISIONS: bad.append("%s uses unknown decision %s" % [id,entry["do"]])
		for key in ["after","else"]: if entry.has(key) and not _both(entry[key]): bad.append("%s event lacks a language" % id)
		also.append_array(entry.get("also",[]))
	for line in also: if not _both(line) or line.get("fact","") not in known: bad.append("%s has an extra line without Spanish or a known measure: %s" % [id,line])
	if role.has("moments"):
		if not role.has("play") or not _both(role.get("play_debrief")): bad.append(id+" playable day lacks its setup or debrief")
		for goal in role.get("play_goals",[]): if not _both(goal.get("text")): bad.append(id+" play goal lacks Spanish")
		var window: Dictionary=role.get("play",{}).get("view",{})
		for key in window.get("sees",[]): if not facts().has(key) or not _both(window.labels.get(key)): bad.append("%s play view lacks fact or label %s" % [id,key])
		for hidden in window.get("hidden",[]): if not _both(hidden.get("why")) or hidden.id in window.sees: bad.append("%s play view hides %s wrongly" % [id,hidden.id])
		if role.has("play_question") and not _both(role.play_question): bad.append(id+" play question lacks Spanish")
		for tradeoff in role.get("play_tradeoffs",[]): for key in ["choice","gain","cost"]: if not _both(tradeoff.get(key)): bad.append(id+" play trade-off lacks "+key)
	return bad

static func _both(entry) -> bool:
	return entry is Dictionary and str(entry.get("en","")).length()>3 and str(entry.get("es","")).length()>3 and entry.es!=entry.en

static func _empty_ok(message: String) -> Dictionary:
	return {"ok":message.is_empty(),"text":message}

static func _apply(model, d: Dictionary) -> Dictionary:
	match str(d["do"]):
		"report":
			var reported: String=Safety.report(model,int(d.worker),int(d.station),str(d.hazard),str(d.note),"concern",false)
			return {"ok":reported.contains("reported"),"text":reported}
		"stop_work":
			var stopped: String=Safety.stop_work(model,int(d.worker),int(d.station),str(d.hazard),str(d.note))
			return {"ok":stopped.contains("stopped"),"text":stopped}
		"act":
			return Delegation.act(model,str(d.role),str(d.action),int(d.get("target",-1)),int(d.get("minutes",0)))
		"appoint":
			var assigned: String=Delegation.appoint(model,str(d.role),int(d.holder),int(d.backup),int(d.limit))
			return {"ok":assigned.contains("backup"),"text":assigned}
		"capacity_commit":
			var committed: String=Capacity.commit(model,int(d.forecast))
			return {"ok":committed.contains("committed:") ,"text":committed}
		"kaizen_join": return _empty_ok(Kaizen.join(model,int(d.worker)))
		"kaizen_open": return _empty_ok(Kaizen.open(model))
		"kaizen_observe": return _empty_ok(Kaizen.observe(model,str(d.item)))
		"kaizen_plan": return _empty_ok(Kaizen.plan(model,str(d.item),str(d.action),int(d.expected)))
		"kaizen_trial":
			var trial: String=Kaizen.trial(model)
			return {"ok":trial.begins_with("Trial:"),"text":trial}
		"kaizen_standard": return _empty_ok(Kaizen.standardise(model,str(d.owner)))
		"service_idle":
			# A running machine is serviced between batches: until then the request waits, without filling the audit.
			var machine: Dictionary=model.s.stations[int(d.station)]
			# `free`: no new batch goes to the machine until the service has started.
			if d.get("free",false) and not machine.get("broken",false): machine.trial_outage_until=int(model.s.minute)+2
			if int(machine.get("service_left",0))>0 or int(machine.busy)>=0 or not (machine.get("broken",false) or d.get("free",false) or model.station_available(machine)): return {"ok":false,"text":"Wait until the station is idle."}
			if machine.get("broken",false) and int(model.s.supply.get("spares",0))<=0: return {"ok":false,"text":"Order a spare part from Materials and purchasing."}
			machine.erase("trial_outage_until")
			return Delegation.act(model,str(d.role),"service",int(d.station))
		"kaizen_start":
			# The team that joined stops together once its batches in hand are done, and its time comes off the floor.
			var team: Array=Kaizen.book(model).team
			if not _stand_by(model,team): return {"ok":false,"text":"Wait until the team is free."}
			for index in team: People.reserve_work(model,index,int(model.s.minute),int(model.s.minute)+int(Kaizen.book(model).box),"improvement event")
			return _empty_ok(Kaizen.open(model))
		"kaizen_follow": return _empty_ok(Kaizen.follow_up(model))
		"bench_check":
			if not _stand_by(model,[d.worker]): return {"ok":false,"text":"Wait until the team is free."}
			People.reserve_work(model,int(d.worker),int(model.s.minute),int(model.s.minute)+FiveS.AUDIT_MIN,"bench check")
			return _empty_ok(FiveS.audit(model,Kaizen.AREA))
		"repair_when_down":
			# Waits for the breakdown, then starts the repair if there is a spare part.
			if not model.s.stations[int(d.station)].get("broken",false): return {"ok":false,"text":""}
			return Delegation.act(model,str(d.role),"service",int(d.station))
		"book_bid":
			var booked_bid: String=model.book_bid(int(d.index),bool(d.get("relaxed",false)))
			return {"ok":booked_bid.begins_with("Customer commitment"),"text":booked_bid}
		"customer_dates":
			# Sales has agreed new due minutes with the customers named.
			model.set_due_dates(model.s.jobs.map(func(job): return int(d.dues.get(str(job.id),job.due))))
			return _empty_ok("")
		"note": return _empty_ok(Projects.link(model,0,"measure","%s=%d" % [d.key,int(d.value)]))
		"add_plate":
			# The last waiting orders of today are changed to the separate extra plate; nobody asked the customer, so the price stays.
			var plan: Dictionary=model.s.business.product_plan
			model.s.business.product_plan=plan.merged({"module":1,"simplified":false},true)
			for job in model.s.jobs.filter(func(j): return j.status=="Backlog").slice(-int(d.orders)):
				var agreed: int=int(job.price)
				model.configure_product(job)
				job.price=agreed
			model.s.business.product_plan=plan
			return _empty_ok("")
		"pause_machine":
			# The batch in hand is finished; then nothing new starts here for this long.
			model.s.stations[int(d.station)].trial_outage_until=int(model.s.minute)+int(d.minutes)
			return _empty_ok("")
		"try_on_copy":
			# Nothing on the running floor changes; the two figures are for the choice's own `after` text.
			return {"ok":true,"text":"","shown":{"trial_now":_tomorrow_with(model,[]),"trial_new":_tomorrow_with(model,d.change,int(d.get("cap",0)))}}
		"move_machine":
			if not _clear_machine(model,d): return {"ok":false,"text":"Wait until this station is idle before relocating it."}
			var moved_to: String=model.place(int(model.s.stations[int(d.station)].kind),Vector2i(int(d.cell[0]),int(d.cell[1])),int(d.station))
			return {"ok":moved_to.begins_with("Layout updated"),"text":moved_to}
		"upgrade":
			if not _clear_machine(model,d): return {"ok":false,"text":"Wait until the machine is idle and available."}
			var upgraded: String=model.upgrade_equipment(int(d.station))
			return {"ok":upgraded.contains("commissioning"),"text":upgraded}
		"kaizen_report": return _empty_ok(Kaizen.report_out(model))
		"project_open": return _empty_ok(Projects.open(model,str(d.method),str(d.title),str(d.owner)))
		"project_step": return _empty_ok(Projects.step(model,int(d.project),str(d.step),d.data))
		"project_link": return _empty_ok(Projects.link(model,int(d.project),str(d.kind),str(d.ref)))
		"flow_trial":
			# Compare the existing simulation on copied states; never commit a preview to the live floor.
			var baseline=model.copy_model()
			var plan=model.copy_model()
			baseline.s.release_paused=false
			plan.s.release_paused=false
			plan.set_wip_cap(int(d.cap))
			if int(plan.s.cap)!=int(d.cap) or plan.s.cap==baseline.s.cap: return {"ok":false,"text":"No distinct flow trial."}
			var tested: Dictionary=Experiment.run_configured(plan,baseline,"Role flow trial","A different WIP cap may change delivery and cash.",int(d.minutes),{"outage_minutes":10})
			return {"ok":int(tested.comparable_trials)>0,"text":str(tested.comparable_trials),"comparison":tested}
		"quote_compare":
			var quotes: Array=[]
			for index in d.indices:
				var forecast=model.copy_model()
				forecast.s.release_paused=false
				var estimate: Dictionary=Quote.preview(forecast,int(index),bool(d.get("relaxed",false)))
				if estimate.has("error"): return {"ok":false,"text":str(estimate.error)}
				quotes.append(Quote.economics(estimate))
			return {"ok":quotes.size()>=2,"text":str(quotes.size()),"quote_evidence":quotes}
		"book_quote":
			# Quote.book in this baseline can replace the stored estimate after a refused second booking.
			# Refuse before calling it; retain the original commercial commitment and estimate.
			if model.s.get("business",{}).has("booked_bid"): return {"ok":false,"text":"One bid is already booked for next shift."}
			var forecast=model.copy_model()
			forecast.s.release_paused=false
			var estimate: Dictionary=Quote.preview(forecast,int(d.index),bool(d.get("relaxed",false)))
			if estimate.has("error"): return {"ok":false,"text":str(estimate.error)}
			var booked_quote: String=model.book_bid(int(d.index),bool(d.get("relaxed",false)))
			if booked_quote.begins_with("Customer commitment"): model.s.business.booked_bid.quote=Quote.compact(estimate)
			return {"ok":booked_quote.begins_with("Customer commitment"),"text":booked_quote}
		"revise_commitment":
			var revised: String=model.revise_booked_bid()
			return {"ok":revised.begins_with("Commitment revised"),"text":revised}
		"return_order":
			var returned: String=model.accept_customer_return(int(d.order))
			return {"ok":returned.begins_with("Return accepted"),"text":returned}
		"reconcile_accounts":
			var balanced: bool=Ledger.reconciles(model.s) and Ledger.valid_journal(model.s) and Ledger.custody_problem(model.s).is_empty()
			var outstanding: int=0
			for job in model.s.jobs:
				if job.has("payment_due") and not job.has("paid_at") and not job.has("returned_at"): outstanding+=int(job.price)
				for shipment in job.get("shipments",[]):
					if not shipment.has("paid_at"): outstanding+=int(shipment.amount)
			var agreed: bool=balanced and outstanding==int(model.s.finance.receivables)
			return {"ok":agreed,"text":str(outstanding),"account_evidence":{"agreed":agreed,"outstanding":outstanding,"ledger_cents":Ledger.balance(model,"receivables"),"collected":int(model.s.finance.collected)}}
		"environment_compare":
			var baseline=model.copy_model()
			var option=model.copy_model()
			baseline.s.release_paused=false
			option.s.release_paused=false
			if not option.set_wip_cap(int(d.cap)).is_empty(): return {"ok":false,"text":"Invalid release cap."}
			var result: Dictionary=EnvRollup.compare(baseline,option,int(d.minutes))
			var comparable: bool=int(result.current.ran)>0 and result.current.ran==result.option.ran
			return {"ok":comparable,"text":str(result.current.ran),"environment_evidence":result}
		"conversation": return Talk.hold(model,int(d.worker),str(d.topic),str(d.approach))
		"reserve_adjustment":
			var reserved: String=People.reserve_work(model,int(d.worker),int(d.start),int(d.end),str(d.reason))
			return {"ok":reserved.contains("reserved"),"text":reserved}
		"development_goal":
			var goal: String=People.start_development_goal(model,int(d.worker),int(d.kind))
			return {"ok":goal.contains("set a goal"),"text":goal}
		"development_review":
			var review: String=People.review_development_goal(model,int(d.worker),str(d.note))
			return {"ok":review.contains("follow-up was recorded"),"text":review}
		"labour_preview":
			var plan: Dictionary=People.labour_plan(model,d.demand)
			# Expose actual available regular minutes, not health information or assumptions about identity.
			plan["available_minutes"]=[]
			for index in model.s.workers.size():
				plan.available_minutes.append({"worker":index,"minutes":People.available_minutes(model,model.s.workers[index],plan.window)})
			return {"ok":not plan.get("rows",[]).is_empty(),"text":str(plan.get("rows",[]).size()),"labour_evidence":plan}
		"product_revision":
			var before: Array=model.s.jobs.duplicate(true)
			var revised: String=model.set_product_plan(int(d.module),int(d.quantity),bool(d.get("simplified",false)))
			return {"ok":revised.contains("saved for the next shift"),"text":revised,"executive_evidence":{"kind":"product","existing_orders_unchanged":before==model.s.jobs}}
		"capital_compare":
			var options: Dictionary=Capital.compare(model,str(d.first),str(d.second),int(d.budget))
			return {"ok":not options.has("error"),"text":str(options.get("error","")),"executive_evidence":{"kind":"capital","result":options}}
		"commission_plan":
			var project: Dictionary=Capital.plan_project(model,str(d.option),str(d.owner),-1,int(d.get("stage",-1)))
			return {"ok":not project.has("error"),"text":str(project.get("error",""))}
		"commission_launch":
			var launched: String=Capital.launch(model,str(d.project))
			return {"ok":launched.contains("launched:"),"text":launched}
		"book_installer":
			var booked: String=Capital.book_installer(model,str(d.project),int(d.worker),int(d.start))
			return {"ok":booked.contains(" reserved "),"text":booked}
		"install_machine":
			# The machine stands once its fitter is done, on the spot the player settled earlier: `cells` holds one for each.
			var planned: Dictionary=Capital.find(model,str(d.project))
			if not planned.has("install") or Capital.install_open(planned): return {"ok":false,"text":"Wait until the installation is finished."}
			var spot: Array=d.cells[_noted(model,"spot")]
			var stands: String=model.place(int(planned.kind),Vector2i(int(spot[0]),int(spot[1])))
			return {"ok":stands.begins_with("Layout updated"),"text":stands}
		"answer_variation":
			var answered: String=Capital.answer_variation(model,str(d.project),str(d.choice),str(d.approver),str(d.reason))
			return {"ok":answered.contains("variation answered"),"text":answered}
		"board_commit":
			var committed: String=Board.commit(model,int(d.quarter),int(d.revenue),int(d.on_time_percent))
			return {"ok":committed.contains("targets frozen") or (committed.contains("committed") and not committed.contains("already")),"text":committed}
		"board_read":
			var pack: Dictionary=Board.pack(model,int(d.quarter))
			return {"ok":pack.balanced,"text":str(pack.complete),"executive_evidence":{"kind":"board","result":pack}}
		"strategy_compare":
			var live=model.copy_model()
			live.s.release_paused=false
			var result: Dictionary=Strategy.run(live,str(d.first),str(d.second))
			return {"ok":not result.has("error"),"text":str(result.get("error","")),"executive_evidence":{"kind":"strategy","result":result}}
		"customer_terms":
			var terms: String=model.rotate_customer_terms()
			return {"ok":terms.begins_with("Next shift"),"text":terms}
		"receive_stock":
			var received: String=model.check_in_delivery(int(d.held),int(d.rejected))
			return {"ok":received.begins_with("Checked in"),"text":received}
		"putaway":
			var moved: String=model.move_stock_lot(int(d.lot),int(d.destination))
			return {"ok":moved.begins_with("Moving"),"text":moved}
		"sample_lot":
			var sampled: String=model.record_lot_sample(int(d.lot),1,0,str(d.note))
			return {"ok":sampled.contains("0 of 1 failed"),"text":sampled}
		"release_lot":
			var released: String=model.set_material_lot_hold(int(d.lot),false)
			return {"ok":released.contains("released"),"text":released}
		"extra_collection":
			var booked: String=Shipping.book_extra_pickup(model)
			return {"ok":booked.begins_with("Extra collection booked"),"text":booked}
		"supplier_order":
			var ordered: String=model.buy_material(int(d.material),int(d.supplier))
			return {"ok":ordered.contains("Arrival"),"text":ordered}
		"teach_begin": return {"ok":Teaching.begin(model,int(d.learner)).contains("practice"),"text":"Teaching begun."}
		"teach_step": return Teaching.step(model,int(d.learner),str(d.step))
		"sign_off":
			var signed: String=model.sign_off_worker(int(d.learner),int(d.mentor))
			return {"ok":signed.contains("signed off"),"text":signed}
		"review_quality":
			var reviewed: String=model.review_quality_hold()
			return {"ok":reviewed.begins_with("Review started"),"text":reviewed}
		"train":
			var trained: String=model.train(int(d.worker))
			return {"ok":not trained.is_empty(),"text":trained}
		"make_safe":
			# Stop the machine and say so, unless it is already stopped on the record.
			if Safety.reports(model.s).any(func(r): return int(r.station)==int(d.station) and r.stopped and not r.has("restart")): return {"ok":true,"text":""}
			var safe: String=Safety.report(model,int(d.worker),int(d.station),str(d.hazard),str(d.note),"concern",true)
			return {"ok":safe.contains("reported"),"text":safe}
		"authorise_restart":
			if not Safety.reports(model.s).any(func(r): return r.stopped and not r.has("restart")): return {"ok":true,"text":""}
			if not Safety.has_authority(model,int(d.worker)): return {"ok":false,"text":"Restart needs the acting floor lead, general manager or business lead."}
			var restarted: String=""
			for r in Safety.reports(model.s): restarted=Safety.authorise_restart(model,int(r.id),int(d.worker))
			return {"ok":restarted.contains("authorised"),"text":restarted}
		"lead_fix":
			# The lead owns each open report at the machine: check, correction, evidence, then an authorised restart.
			var lead: int=int(d.worker)
			var last: String=""
			for r in Safety.reports(model.s):
				if int(r.station)!=int(d.station) or r.has("restart"): continue
				Safety.investigate(model,int(r.id),lead,str(d.get("look","Look at the guard and its fixings")))
				Safety.correct(model,int(r.id),str(d.get("fix","Guard refitted and fixed in place")))
				Safety.record_evidence(model,int(r.id),lead,str(d.get("proof","Guard checked closed and secure")))
				last=Safety.authorise_restart(model,int(r.id),lead)
			return {"ok":last.contains("authorised"),"text":last}
		"huddle": return Huddle.hold(model,d.participants.map(func(p): return int(p)),Huddle.keys(Huddle.board(model)),int(d.minutes),bool(d.listen))
	return {"ok":false,"text":"Unknown decision."}

## True once these people have finished the batch or lesson in hand; until then they take no new batch.
static func _stand_by(model, people: Array) -> bool:
	var crew: Array=people.map(func(index): return model.s.workers[int(index)])
	var free: bool=crew.all(func(w): return int(w.job)<0 and int(w.training)==0)
	for w in crew:
		if free: w.erase("trial_absence_until")
		elif int(w.training)==0: w.trial_absence_until=int(model.s.minute)+2 # an absent person's lesson would stand still
	return free

## With `free`, no new batch goes to the machine until the one in hand is off it; true once it stands idle.
static func _clear_machine(model, d: Dictionary) -> bool:
	var machine: Dictionary=model.s.stations[int(d.station)]
	if not d.get("free",false): return true
	if int(machine.busy)<0 and int(machine.get("service_left",0))==0: machine.erase("trial_outage_until")
	else: machine.trial_outage_until=int(model.s.minute)+2
	return int(machine.busy)<0

static func _setup(model, setup: Dictionary) -> void:
	model.start_business(int(setup.business))
	for appointment in setup.get("appoint",[]):
		Delegation.appoint(model,str(appointment.role),int(appointment.holder),int(appointment.backup),int(appointment.limit))
	model.s.supply.spares=int(setup.get("spares",1))
	for index in setup.get("broken",[]): model.s.stations[int(index)].broken=true
	for index in setup.get("wear",{}): model.s.stations[int(index)].wear=int(setup.wear[index])
	for index in setup.get("cells",{}): model.s.stations[int(index)].cell=setup.cells[index].map(func(at): return int(at))
	if setup.has("five_s"): FiveS.configure(model,setup.five_s)
	if setup.has("kaizen"): Kaizen.configure(model,setup.kaizen)
	for absence in setup.get("absences",[]): model.s.workers[int(absence.worker)].incident_absences=[[0,int(absence.until)]]
	if setup.has("supplier_profiles"): Supplier.configure(model,setup.supplier_profiles)
	model.buy_material(0)
	if setup.get("account_fixture",false):
		# Authored opening delivered invoices, posted via the ordinary delivery path (finance suite fixture).
		model.deliver_order(model.s.jobs[0])
		model.deliver_order(model.s.jobs[1])
	if setup.get("quote_fixture",false):
		# Same opening capacity fixture as quote_actual_tests; normal lot and receipt accounting.
		model.set_wip_cap(24)
		model.ensure_material_lots()
		# The live role day stays paused, but the quote must project a running floor.
		var extra: int=80-int(model.s.supply.stock[0])
		model.append_material_lot(0,extra,"Opening teaching stock",int(model.s.minute))
		model.s.supply.stock[0]+=extra
		model.s.supply.received[0]+=extra
		for station in model.s.stations: station.process_minutes=1

## Plays one role's day on a fresh model. A player decision outside `may` is escalated, not performed; a decision
## marked "by" another role is that role's scripted answer to the player (it is how choices reach other roles).
## Returns {} for an unknown role.
static func run(id: String, spanish: bool=false) -> Dictionary:
	var role: Dictionary=roles().get(id,{})
	if role.is_empty(): return {}
	var model=Model.new()
	if role.setup.get("case","")=="two_loads_one_dock":
		var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
		if not parsed.has("model"): return {}
		model=parsed.model
		if role.setup.get("pause_release",false): model.s.release_paused=true
	else:
		model.s.release_paused=true
		_setup(model,role.setup)
	var done: Array[String]=[]
	var escalated: Array[String]=[]
	var refused: Array[String]=[]
	var comparisons: Array=[]
	var quote_evidence: Array=[]
	var account_evidence: Array=[]
	var environment_evidence: Array=[]
	var labour_evidence: Array=[]
	var executive_evidence: Array=[]
	for minute in range(int(role.setup.run)+1):
		for d in role.decisions:
			if int(d.at)!=minute: continue
			if not d.has("by") and str(d["do"]) not in role.may:
				escalated.append(str(d["do"]))
				continue
			var result: Dictionary=_apply(model,d)
			(done if result.get("ok",false) else refused).append(str(result.get("text","")))
			if result.has("comparison"): comparisons.append(result.comparison)
			if result.has("quote_evidence"): quote_evidence.append_array(result.quote_evidence)
			if result.has("account_evidence"): account_evidence.append(result.account_evidence)
			if result.has("environment_evidence"): environment_evidence.append(result.environment_evidence)
			if result.has("labour_evidence"): labour_evidence.append(result.labour_evidence)
			if result.has("executive_evidence"): executive_evidence.append(result.executive_evidence)
		if minute<int(role.setup.run): model.tick()
	var counts: Dictionary={"concerns":Safety.indicators(model.s).concerns_raised,"stops":Safety.indicators(model.s).stops,
		"on_time":model.on_time(),"cash":model.dollars(int(model.s.cash)),"done":done.size(),"escalated":escalated.size(),
		"refused":refused.size(),"learner_skills":model.s.workers[0].skills.size(),"training":int(model.s.training),
		"spares":int(model.s.supply.get("spares",0)),"quality_held":int(model.s.get("quality_hold",false)),
		"quality_reviewed":int(model.s.get("quality_standard",false)),"audit_refused":model.s.get("delegation",{}).get("audit",[]).filter(func(a): return a.result=="refused").size()}
	counts["product_revision"]=int(model.s.get("business",{}).get("product_plan",{}).get("revision",0))
	counts["product_preserved"]=executive_evidence.filter(func(row): return row.kind=="product" and row.existing_orders_unchanged).size()
	counts["capital_projects"]=model.s.get(Capital.KEY,{}).get("projects",[]).size()
	counts["capital_planned"]=model.s.get(Capital.KEY,{}).get("projects",[]).filter(func(p): return p.state=="planned").size()
	counts["capital_comparisons"]=executive_evidence.filter(func(row): return row.kind=="capital" and not row.result.has("error")).size()
	counts["board_targets"]=model.s.get(Board.KEY,{}).get("quarters",[]).size()
	counts["board_reads"]=executive_evidence.filter(func(row): return row.kind=="board" and row.result.balanced).size()
	counts["strategy_pairs"]=executive_evidence.filter(func(row): return row.kind=="strategy" and not row.result.has("error")).size()
	counts["customer_terms"]=int(model.s.get("business",{}).get("customer_terms",0))
	counts["environment_pairs"]=environment_evidence.filter(func(row): return int(row.current.ran)>0 and row.current.ran==row.option.ran).size()
	counts["labour_previews"]=labour_evidence.size()
	counts["reserved_windows"]=model.s.workers.reduce(func(total,w): return total+w.get("reserved_work",[]).size(),0)
	counts["development_goals"]=model.s.workers.reduce(func(total,w): return total+w.get("development_goals",[]).size(),0)
	counts["conversations"]=model.s.get("leadership",{}).get("trust",{}).values().reduce(func(total,row): return total+row.get("talks",[]).size(),0)
	counts["quoted_options"]=quote_evidence.size()
	var booked: Dictionary=model.s.get("business",{}).get("booked_bid",{})
	counts["booked_quote"]=int(booked.has("quote"))
	counts["revised_commitment"]=int(booked.get("revised",false))
	counts["booked_price"]=int(booked.get("price",0))
	counts["booked_due"]=int(booked.get("due",-1))
	counts["returned_orders"]=model.s.jobs.filter(func(j): return j.has("returned_at")).size()
	counts["account_checks"]=account_evidence.filter(func(row): return row.agreed).size()
	counts["receivables"]=int(model.s.get("finance",{}).get("receivables",0))
	counts["collected"]=int(model.s.get("finance",{}).get("collected",0))
	counts["backup_decisions"]=model.s.get("delegation",{}).get("audit",[]).filter(func(a): return str(a.authority).begins_with("backup") and a.result=="done").size()
	counts["plan_months"]=Capacity.months(model).size()
	counts["kaizen_trials"]=Kaizen.book(model).get("trials",[]).size()
	counts["kaizen_better"]=Kaizen.book(model).get("trials",[]).filter(func(t): return int(t.after)<int(t.before)).size()
	counts["kaizen_reported"]=int(int(Kaizen.book(model).get("closed",-1))>=0)
	counts["project_steps"]=0
	counts["project_links"]=0
	for project in model.s.get(Projects.KEY,[]):
		counts.project_steps+=project.steps.size()
		counts.project_links+=project.evidence.size()
	counts["comparable_trials"]=comparisons.reduce(func(total,c): return total+int(c.comparable_trials),0)
	counts["rack_units"]=0
	counts["receipts"]=model.s.get("supply",{}).get("receiving",{}).get("receipts",[]).size()
	counts["collection_booked"]=int(model.s.get("shipping",{}).has("extra_pickup"))
	counts["dispatch_count"]=model.s.jobs.filter(func(j): return j.has("dispatched_at")).size()
	if model.s.get("supply",{}).has("warehouse"):
		counts["rack_units"]=model.warehouse_load(1)
	var supplier_rows: Array=Supplier.compare(model,0,2,0,16).get("rows",[])
	counts["suppliers_observed"]=supplier_rows.filter(func(row): return row.observed).size()
	counts["supplier_late"]=supplier_rows.reduce(func(total,row): return total+int(row.late),0)
	counts["supplier_short"]=supplier_rows.reduce(func(total,row): return total+int(row.short),0)
	counts["supplier_orders"]=model.s.supply.get("purchases",[]).size()
	var goals: Array=[]
	for goal in role.goals:
		goals.append({"id":goal.id,"text":text(goal.text,spanish),"met":int(counts.get(goal.fact,0))>=int(goal.at_least)})
	var debrief: String=text(role.debrief,spanish)
	for key in counts: debrief=debrief.replace("{%s}" % key,str(counts[key]))
	return {"id":id,"view":view(model,id,spanish),"counts":counts,"goals":goals,"debrief":debrief,"valid":model.validate_state(),
		"tradeoffs":role.tradeoffs.map(func(t): return {"choice":text(t.choice,spanish),"gain":text(t.gain,spanish),"cost":text(t.cost,spanish)}),
		"review":role.review.status,"comparisons":comparisons,"quote_evidence":quote_evidence,"account_evidence":account_evidence,"environment_evidence":environment_evidence,"labour_evidence":labour_evidence,"executive_evidence":executive_evidence}

## The playable day (#452, shared by any role whose data lists `moments`). Replays the day from the start with the
## player's picks and stops at the first moment not yet answered, so the screen keeps no state of its own.
## A role may name one `station` whose hazard the day follows; the measures are read off the running floor. With
## `overnight` the day runs on into the next shift, so a choice about people or money is seen to land.
static func play(id: String, picks: Array, spanish: bool=false) -> Dictionary:
	var role: Dictionary=roles().get(id,{})
	if not role.has("moments"): return {}
	var model=Model.new()
	_setup(model,role.play.setup)
	var station: int=int(role.play.get("station",-1))
	var log: Array[String]=[]
	var next: int=0
	var exposed: int=0
	var held: int=0
	var told_at_once: int=0
	var due: Array=role.play.get("events",[]).duplicate() # what others do whatever the player picks; later parts of a pick join them
	for minute in range(int(role.play.length)+1):
		due=_happen(model,role,due,minute,log,spanish)
		while next<role.moments.size() and int(role.moments[next].at)==minute:
			if next>=picks.size():
				return {"done":false,"moment":next,"prompt":say(role.moments[next].prompt,role.moments[next].get("also",[]),measured(model,role),spanish),"minute":minute,
					"options":role.moments[next].options.map(func(o): return text(o.text,spanish)),"log":log,"view":view(model,id,spanish,true),"valid":model.validate_state()}
			var option: Dictionary=role.moments[next].options[int(picks[next])]
			if option.has("when") and int(measured(model,role).get(option.when.fact,0))<int(option.when.at_least):
				log.append(say(option["else"],[],measured(model,role),spanish)) # being told no is part of the day
				next+=1
				continue
			var refused: Array[String]=[]
			var shown: Dictionary={} # figures a decision worked out on copies, for its own `after` text
			for d in option.get("do",[]):
				if d.has("in"):
					due.append(d.merged({"at":minute+int(d["in"])}))
					continue
				var result: Dictionary=_apply(model,d)
				shown.merge(result.get("shown",{}),true)
				if not result.ok and not str(result.text).is_empty(): refused.append(str(result.text))
			log.append(say(option.after,option.get("also",[]),measured(model,role).merged(shown),spanish)) # read after the decision, so it shows what it did
			log.append_array(refused)
			if next==0 and not Safety.reports(model.s).is_empty(): told_at_once=1
			next+=1
		if minute<int(role.play.length):
			var open: Array=Safety.reports(model.s).filter(func(r): return int(r.station)==station)
			if station>=0 and minute>=int(role.play.get("hazard_at",0)) and not open.any(func(r): return r.has("restart")):
				var worker: int=int(model.s.stations[station].busy)
				if open.any(func(r): return r.stopped): held+=1
				elif worker>=0 and model.s.workers[worker].task=="Processing": exposed+=1
			if bool(role.play.get("bench_search",false)): _search_slows_bench(model)
			model.tick()
			if bool(role.play.get("overnight",false)) and model.shift_ended(): model.next_business_shift()
	var restarts: int=Safety.reports(model.s).filter(func(r): return r.has("restart")).size()
	var counts: Dictionary={"exposed_minutes":exposed,"held_minutes":held,"on_time":model.on_time(),"restarts":restarts,
		"told_at_once":told_at_once,"unexposed":int(exposed==0),"fixed":int(restarts>0)}
	counts.merge(measured(model,role),true)
	var debrief: String=say(role.play_debrief,role.get("play_also",[]),counts,spanish)
	return {"done":true,"counts":counts,"log":log,"debrief":debrief,"view":view(model,id,spanish,true),"valid":model.validate_state(),
		"goals":role.play_goals.map(func(g): return {"text":text(g.text,spanish),"met":int(counts.get(g.fact,0))>=int(g.at_least)}),
		"tradeoffs":role.get("play_tradeoffs",role.tradeoffs).map(func(t): return {"choice":text(t.choice,spanish),"gain":text(t.gain,spanish),"cost":text(t.cost,spanish)})}

## Minutes spent looking for things at the bench are part of every Assembly job, as they are in a routed workplace.
static func _search_slows_bench(model) -> void:
	for station in model.s.stations.filter(func(st): return int(st.kind)==model.ASSEMBLY):
		station.erase("control_minutes")
		if Kaizen.search(model)>0: station.control_minutes=mini(60,Kaizen.search(model))

## Carries out what falls due this minute. What the floor refuses is tried again for `wait` minutes; after that its `else` text,
## or the reason, is told. Returns what is still to come.
static func _happen(model, role: Dictionary, due: Array, minute: int, log: Array[String], spanish: bool) -> Array:
	var later: Array=due.filter(func(d): return int(d.at)>minute)
	for d in due.filter(func(entry): return int(entry.at)==minute):
		var result: Dictionary=_apply(model,d)
		if result.ok:
			if d.has("after"): log.append(say(d.after,d.get("also",[]),measured(model,role),spanish))
		elif int(d.get("wait",0))>0: later.append(d.merged({"at":minute+1,"wait":int(d.wait)-1},true))
		elif d.has("else"): log.append(say(d["else"],[],measured(model,role),spanish))
		elif not str(result.text).is_empty(): log.append(str(result.text))
	return later
