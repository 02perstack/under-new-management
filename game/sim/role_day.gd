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
const ServiceAgreement=preload("res://game/sim/service_agreement.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Board=preload("res://game/sim/board_pack.gd")
const Strategy=preload("res://game/sim/strategy_ledger.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const FILE="res://Training/roles/role-days.json"
const UNCHECKED="not checked by a person who does the job"
const DECISIONS=["report","stop_work","act","teach_begin","teach_step","train","huddle","sign_off","review_quality","supplier_order","receive_stock","putaway","sample_lot","release_lot","extra_collection","appoint","capacity_commit","kaizen_join","kaizen_open","kaizen_observe","kaizen_plan","kaizen_trial","kaizen_standard","kaizen_report","project_open","project_step","project_link","flow_trial","quote_compare","book_quote","revise_commitment","reconcile_accounts","return_order","environment_compare","conversation","reserve_adjustment","development_goal","development_review","labour_preview","product_revision","capital_compare","commission_plan","commission_launch","board_commit","board_read","strategy_compare","customer_terms","make_safe","authorise_restart","lead_fix",
	"take_order","settle_date","dispatch_rule",
	"buy_from","hold_lot","return_lot","order_spare",
	"hold_assembly","tell_customers",
	"agree_terms","discount","custom_orders","release_cap",
	"service_idle"]
const MAX_TICKS=60
## What customer service told a customer, as written on the order.
const CALLS={"late":"Customer told that the order will be late.","door":"Customer told about the faulty door hinge."}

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
		"deliveries":func(m): return " | ".join(_delivery_rows(m)),
		"refunds":func(m): return str(measures()["refund_count"].call(m)),
		"extra_order":func(m): return _extra_order_line(m),
	}

## What a playable day measures beyond the shared counts: whole numbers read from the model. A role lists the ones it
## uses in `play.measures`; its texts show them as {name} and its goals name them as `fact`.
static func measures() -> Dictionary:
	return {
		"money_in_hand":func(m): return int(m.s.cash)+int(m.s.finance.receivables),
		"custom_mix":func(m): return int(m.s.business.contract=="Custom"),
		"extra_late":func(m): return int(not _extra_order(m).is_empty() and measures()["extra_on_time"].call(m)==0),
		"promise_kept":func(m): return 1-int(measures()["extra_late"].call(m)),
		"seller_clear":func(m): return int(int(Talk.state_for(m,3).clarity)>=15 and int(Talk.state_for(m,3).voice)>=50),
		"voice_1":func(m): return int(Talk.state_for(m,1).voice),
		"doors_out":func(m): return _doors_out(m).size(),
		"doors_few":func(m): return int(_doors_out(m).size()<=5),
		"doors_untold":func(m): return _doors_out(m).filter(func(j): return int(j.id)>=2 and not j.has("returned_at") and not _was_told(j,"door")).size(),
		"doors_told":func(m): return int(measures()["doors_untold"].call(m)==0),
		"late_untold":func(m): return m.s.jobs.filter(func(j): return (int(j.finished)>int(j.due) or (j.status!="Delivered" and int(j.due)<=int(m.s.minute))) and not _was_told(j,"late")).size(),
		"late_told":func(m): return int(measures()["late_untold"].call(m)==0),
		"refund_count":func(m): return m.s.jobs.filter(func(j): return j.has("returned_at")).size(),
		"refunds_few":func(m): return int(measures()["refund_count"].call(m)<=1),
		"shelf_sheets":func(m): return int(m.s.supply.stock[0]),
		"sheet_cost":func(m): return _sheet_cost(m),
		"suppliers_tried":func(m): return Supplier.observed(m,0).values().filter(func(row): return int(row.arrived)>0).size(),
		"economy_sheets":func(m): return int(Supplier.observed(m,0).get("Economy",{}).get("good_units",0)),
		"economy_minutes":func(m): return int(Supplier.observed(m,0).get("Economy",{}).get("worst_lead",0)),
		"goods_in_voice":func(m): return _crew_score(m,3,"voice"),
		"called_back":func(m): return _called_back(m),
		"nothing_called_back":func(m): return int(_called_back(m)==0),
		"metal_budget_kept":func(m): return int(_sheet_cost(m)<=2050),
		"day_orders":func(m): return int(m.s.business.history[0].shipped) if not m.s.business.get("history",[]).is_empty() else int(m.s.completed),
		"next_day_orders":func(m): return int(m.s.completed) if not m.s.business.get("history",[]).is_empty() else 0,
		"extra_open":func(m): return int(_extra_order(m).is_empty()),
		"extra_northline":func(m): return int(_extra_order(m).get("customer","")==m.BID_CUSTOMERS[0].name),
		"extra_cedar":func(m): return int(_extra_order(m).get("customer","")==m.BID_CUSTOMERS[1].name),
		"extra_due":func(m): return int(_extra_order(m).get("due",0)),
		"extra_done":func(m): return int(_extra_order(m).get("done",0)),
		"extra_left":func(m): return int(_extra_order(m).get("done",0)>0),
		"extra_price":func(m): return int(_extra_order(m).get("price",0)),
		"extra_on_time":func(m): return int(_extra_order(m).get("done",0)>0 and _extra_order(m).done<=_extra_order(m).due),
		"regular_on_time":func(m): return _regular(m).filter(func(j): return j.status=="Delivered" and int(j.finished)<=int(j.due)).size(),
		"cutter_failed":func(m): return int(m.s.stations[0].get("broken",false)),
		"second_place":func(m): return int(int(m.s.business.shift)>1 and m.s.business.has("booked_bid")),
	}

## How a crew member feels after the day's conversations (#106): trust or voice, 0-100, 50 at the start.
static func _crew_score(model, index: int, field: String) -> int:
	return int(Talk.state_for(model,index)[field])

## Orders that reached a customer after assembly with the old, unchecked setting.
static func _doors_out(model) -> Array:
	return model.s.jobs.filter(func(j): return j.status=="Delivered" and not j.get("setup_checked",false))

static func _was_told(job: Dictionary, about: String) -> bool:
	return job.get("trace",[]).any(func(line): return str(line).contains(CALLS[about]))

## The two ways the Assembly setup becomes verified: the reviewed standard, or coaching that has finished.
static func _setup_checked(model) -> bool:
	var coached: int=int(model.s.get("business",{}).get("coach_until",0))
	return model.s.get("quality_standard",false) or (coached>0 and coached<=int(model.s.minute))

static func _delivery_rows(model) -> Array:
	var seen: Dictionary=Supplier.observed(model,0)
	return seen.keys().filter(func(name): return seen[name].checked>0).map(func(name): return "%s · %d · %d / %d" % [name,seen[name].worst_lead,seen[name].good_units,seen[name].ordered_units])

## Paid for sheet metal during the day, less what suppliers credited; the load already on its way at the start is not counted.
static func _sheet_cost(model) -> int:
	var bought: Array=model.s.supply.get("purchases",[]).slice(1)
	return bought.reduce(func(total,p): return total+int(p.cost),0)-model.s.supply.get("lots",[]).reduce(func(total,lot): return total+int(lot.get("credited",0)),0)

## Orders already made or in the making when the metal in them was put on hold.
static func _called_back(model) -> int:
	return model.s.jobs.filter(func(j): return j.get("trace",[]).any(func(line): return str(line).contains("placed on hold"))).size()

## The one extra order a shift takes on top of the regular ones: promised for the next shift, or already on the floor.
## Minutes count from the start of the shift it is made in; `done` is 0 until it has reached the customer.
static func _extra_order(model) -> Dictionary:
	for job in model.s.jobs:
		if job.has("customer"): return {"customer":job.customer,"due":int(job.due)-model.shift_start(),"price":int(job.price),
			"done":int(job.finished)-model.shift_start() if job.status=="Delivered" else 0}
	var booked: Dictionary=model.s.business.get("booked_bid",{})
	return {} if booked.is_empty() else {"customer":booked.name,"due":int(booked.due),"price":int(booked.price),"done":0}

static func _extra_order_line(model) -> String:
	var order: Dictionary=_extra_order(model)
	return "" if order.is_empty() else "%s · %d · %s" % [order.customer,order.due,model.dollars(order.price)]

## The current shift's own regular orders.
static func _regular(model) -> Array:
	var orders: Array=model.s.jobs.filter(func(j): return not j.has("customer"))
	return orders.slice(8*(int(model.s.business.shift)-1))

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
			var revised: String=model.set_product_plan(int(d.module),int(d.quantity))
			return {"ok":revised.contains("saved for the next shift"),"text":revised,"executive_evidence":{"kind":"product","existing_orders_unchanged":before==model.s.jobs}}
		"capital_compare":
			var options: Dictionary=Capital.compare(model,str(d.first),str(d.second),int(d.budget))
			return {"ok":not options.has("error"),"text":str(options.get("error","")),"executive_evidence":{"kind":"capital","result":options}}
		"commission_plan":
			var project: Dictionary=Capital.plan_project(model,str(d.option),str(d.owner))
			return {"ok":not project.has("error"),"text":str(project.get("error",""))}
		"commission_launch":
			var launched: String=Capital.launch(model,str(d.project))
			return {"ok":launched.contains("launched:"),"text":launched}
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
				Safety.investigate(model,int(r.id),lead,"Look at the guard and its fixings")
				Safety.correct(model,int(r.id),"Guard refitted and fixed in place")
				Safety.record_evidence(model,int(r.id),lead,"Guard checked closed and secure")
				last=Safety.authorise_restart(model,int(r.id),lead)
			return {"ok":last.contains("authorised"),"text":last}
		"take_order":
			# `customer` -1 is the one the extra place has not gone to. With `if_open` a promise already made simply stands.
			if d.get("if_open",false) and not _extra_order(model).is_empty(): return _empty_ok("")
			var buyer: int=int(d.customer) if int(d.customer)>=0 else measures()["extra_northline"].call(model)
			var taken: String=model.book_bid(buyer,bool(d.get("relaxed",false)))
			return {"ok":taken.begins_with("Customer commitment"),"text":taken}
		"settle_date":
			# Before a promise the first customer takes the later date for less; after it, only the smaller change is left.
			if _extra_order(model).is_empty(): return _apply(model,{"do":"take_order","customer":d.customer,"relaxed":true})
			return _apply(model,{"do":"revise_commitment"})
		"buy_from":
			# The buyer's own limit, or Mara's, is checked by the delegation as for any purchase.
			model.choose_supplier(int(d.material),int(d.supplier))
			return Delegation.act(model,str(d.role),"purchase",int(d.material))
		"hold_lot":
			model.ensure_material_lots()
			var lot_held: String=model.set_material_lot_hold(int(d.lot),true)
			return {"ok":lot_held.contains("on hold"),"text":lot_held}
		"return_lot":
			model.set_material_lot_hold(int(d.lot),true)
			var sent_back: String=model.return_held_stock(int(d.lot))
			return {"ok":sent_back.begins_with("Returned"),"text":sent_back}
		"order_spare":
			var spare: String=model.buy_spare()
			return {"ok":spare.contains("Arrival"),"text":spare}
		"hold_assembly":
			if bool(model.s.get("quality_hold",false))==bool(d.held): return {"ok":true,"text":""}
			if d.get("reviewed",false) and not _setup_checked(model): return {"ok":false,"text":"Finish the quality review before lifting the hold."}
			if int(model.s.get("quality_review_due",0))>int(model.s.minute): return {"ok":false,"text":"Finish the quality review before lifting the hold."}
			return Delegation.act(model,"quality","quality_hold")
		"tell_customers":
			# About a fault: everyone who already has such an order. About a delay: everyone still waiting for today's.
			for job in (_doors_out(model) if d.about=="door" else model.s.jobs.filter(func(j): return j.status!="Delivered")): model.trace_order(job,CALLS[d.about])
			return _empty_ok("")
		"agree_terms":
			# Standing terms, and the first order under them for the next shift.
			var agreed: String=ServiceAgreement.propose(model,int(d.customer),int(d.lead),int(model.BID_CUSTOMERS[int(d.customer)].term),int(d.percent))
			if not agreed.contains(" accepts: "): return {"ok":false,"text":agreed}
			return _apply(model,{"do":"take_order","customer":d.customer})
		"discount":
			var cheaper: Dictionary=model.s.jobs[int(d.order)]
			if cheaper.status=="Delivered": return {"ok":false,"text":"This order has already been billed."}
			cheaper.price=roundi(int(cheaper.price)*(100-int(d.percent))/100.0)
			return _empty_ok("")
		"custom_orders":
			model.s.business.contract="Custom"
			return _empty_ok("")
		"release_cap": return _empty_ok(model.set_wip_cap(int(d.cap)))
		"dispatch_rule": return _empty_ok(model.set_dispatch_policy(str(d.policy)))
		"service_idle":
			# A running machine is serviced between batches: until then the request waits, without filling the audit.
			var machine: Dictionary=model.s.stations[int(d.station)]
			if int(machine.get("service_left",0))>0 or (not machine.get("broken",false) and not model.station_available(machine)): return {"ok":false,"text":"Wait until the station is idle."}
			return Delegation.act(model,str(d.role),"service",int(d.station))
		"huddle": return Huddle.hold(model,d.participants.map(func(p): return int(p)),Huddle.keys(Huddle.board(model)),int(d.minutes),bool(d.listen))
	return {"ok":false,"text":"Unknown decision."}

static func _setup(model, setup: Dictionary) -> void:
	model.start_business(int(setup.business),int(setup.get("difficulty",1)))
	for appointment in setup.get("appoint",[]):
		Delegation.appoint(model,str(appointment.role),int(appointment.holder),int(appointment.backup),int(appointment.limit))
	model.s.supply.spares=int(setup.get("spares",1))
	if setup.has("sheets"):
		# The day opens with this much sheet metal, at list price, instead of the shop's usual shelf.
		model.s.supply.stock[0]=int(setup.sheets)
		model.s.supply.received[0]=int(setup.sheets)
		Ledger.open(model.s)
		model.declare_opening_stock()
		model.begin_shift_finances()
	if setup.has("cap"): model.set_wip_cap(int(setup.cap))
	if setup.has("job_minutes"): for station in model.s.stations: station.process_minutes=int(setup.job_minutes)
	for index in setup.get("wear",{}): model.s.stations[int(index)].wear=int(setup.wear[index])
	for index in setup.get("broken",[]): model.s.stations[int(index)].broken=true
	if setup.has("kaizen"): Kaizen.configure(model,setup.kaizen)
	if setup.has("dues"): model.set_due_dates(setup.dues.map(func(due): return int(due)))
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
			for d in option.get("do",[]):
				if d.has("in"):
					due.append(d.merged({"at":minute+int(d["in"])}))
					continue
				var result: Dictionary=_apply(model,d)
				if not result.ok and not str(result.text).is_empty(): refused.append(str(result.text))
			log.append(say(option.after,option.get("also",[]),measured(model,role),spanish)) # read after the decision, so it shows what it did
			log.append_array(refused)
			if next==0 and not Safety.reports(model.s).is_empty(): told_at_once=1
			next+=1
		if minute<int(role.play.length):
			var open: Array=Safety.reports(model.s).filter(func(r): return int(r.station)==station)
			if station>=0 and not open.any(func(r): return r.has("restart")):
				var worker: int=int(model.s.stations[station].busy)
				if open.any(func(r): return r.stopped): held+=1
				elif worker>=0 and model.s.workers[worker].task=="Processing": exposed+=1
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
