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
const Zones=preload("res://game/sim/planner_zones.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Board=preload("res://game/sim/board_pack.gd")
const Strategy=preload("res://game/sim/strategy_ledger.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const HarmCheck=preload("res://game/sim/harm_check.gd")
const Handover=preload("res://game/sim/handover.gd")
const FiveS=preload("res://game/sim/five_s.gd")
const ServiceAgreement=preload("res://game/sim/service_agreement.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const FILE="res://Training/roles/role-days.json"
const DILEMMAS="res://Training/cases/dilemmas.json" # #541: played like a day, but with no goals and no score
const REPORTS="res://Training/roles/report-sources.json" # #1593: the figures that may fail, each with its second source
const CASES="res://Training/cases/open-cases.json" # epic #1493: played like a day; the problem or the goal is the player's to name
const UNCHECKED="not checked by a person who does the job"
const DECISIONS=["report","stop_work","act","teach_begin","teach_step","train","huddle","sign_off","review_quality","supplier_order","receive_stock","putaway","sample_lot","release_lot","extra_collection","appoint","capacity_commit","kaizen_join","kaizen_open","kaizen_observe","kaizen_plan","kaizen_trial","kaizen_standard","kaizen_report","project_open","project_step","project_link","flow_trial","quote_compare","book_quote","revise_commitment","reconcile_accounts","return_order","environment_compare","conversation","reserve_adjustment","development_goal","development_review","labour_preview","product_revision","capital_compare","commission_plan","commission_launch","board_commit","board_read","strategy_compare","customer_terms","make_safe","authorise_restart","lead_fix",
	"promise","agree_leave","answer_leave","cancel_leave","follow_through",
	"service_idle","hand_over","order_spare","place_machine","upgrade","emergency_loan",
	"speak_up","check_fix",
	"hold_lot","scrap_lot","return_lot","read_meter",
	"repair","hold_assembly","coach_setup",
	"walk_find","stand_in_fix","sort_lot","warn_customers",
	"clear_area","tell_customer",
	"care_round","learn","away","invest","revise_target",
	"kaizen_start","kaizen_follow","bench_check","customer_dates","note","add_plate","sides","pause_machine","try_on_copy","move_machine","book_installer","install_machine","answer_variation",
	"take_order","settle_date","buy_from","tell_customers","agree_terms","discount","custom_orders","release_cap","dispatch_rule",
	"measure_batches","release_passed","customer_checks",
	"supplier_trouble","supplier_terms","pay","hidden_work","batch_minutes","aisle","stand_still"]
## The opening in the warehouse manager's site that old pallets block (#466); blocked means that nobody may cross it.
const GAP=Vector2i(7,1)
const WARNED="Customer told that the order may arrive late."
const PROMISED="Customer told that the order will arrive on time."
## What customer service told a customer, as written on the order.
const CALLS={"late":"Customer told that the order will be late.","door":"Customer told about the faulty door hinge."}
const MAX_TICKS=60
const MEASURING="Customer told that parts of this order are being measured."

## #1547: the numbered versions of a day whose facts may change. Every one is measured (harness/role_days.py), so none is impossible.
const VERSIONS=12
## #1558: what a person at work must never wait to hear, so no day may withhold it.
const DANGER=["exposed_minutes","held_minutes","unexposed","told_at_once","fixed","fixed_properly","restarts","restarted","quick_restart","machine_stopped","concerns","machines_down"]

## #1551: days a trainer opened from a file in this visit, as role_day_pack.gd checked them: "assessed/<id>" -> {"day", "goals_shown"}.
static var assessed: Dictionary={}
## #1681: cases that players wrote about their own work, as work_case.gd made them in this visit: id -> day. Played like a dilemma.
static var written: Dictionary={}

static var _read: Dictionary={} # each file of days is a megabyte, so it is parsed once

static func _file(path: String) -> Dictionary:
	if not _read.has(path):
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(path))
		_read[path]=parsed if parsed is Dictionary else {}
	return _read[path]

static func data() -> Dictionary:
	return _file(FILE)

static func roles() -> Dictionary:
	return data().get("roles",{})

static func dilemmas() -> Dictionary:
	return _file(DILEMMAS).get("cases",{})

static func open_cases() -> Dictionary:
	return _file(CASES).get("cases",{})

## The day, dilemma or open case with this id, {} when there is none. A copy, so that a day played never changes the data.
static func entry_for(id: String) -> Dictionary:
	if assessed.has(id): return assessed[id].day.duplicate(true)
	if written.has(id): return written[id].duplicate(true)
	return dilemmas().get(id,open_cases().get(id,roles().get(id,{}))).duplicate(true)

## A choice can decide how the day goes on (#1556, #1570): an option with `moments` puts those before the ones that follow for everybody,
## and one with `play_goals` sets the goals that the day is judged by.
static func followed(role: Dictionary, picks: Array) -> Dictionary:
	for index in picks.size():
		var option: Dictionary=role.moments[index].options[int(picks[index])]
		if option.has("moments"): role.moments=role.moments.slice(0,index+1)+option.moments+role.moments.slice(index+1)
		if option.has("play_goals"):
			role.play_goals=option.play_goals
			role.erase("play_goals_open")
	return role

## The figures of this day that may be late, empty or wrong (#1593), as the page lists them. A trainer's file has none of its own.
static func checkable(id: String, role: Dictionary) -> Array:
	if not roles().has(id): return []
	return role.play.get("view",role).get("sees",role.sees).filter(func(fact): return _file(REPORTS).facts.has(fact))

## The one report of this day that fails, and from which decision on; {} when none may. Drawn from the day and its version alone,
## so the same day fails the same way for everybody. The first decision always has true figures to compare with.
static func report_fault(id: String, role: Dictionary, version: int=0) -> Dictionary:
	var may: Array=checkable(id,role)
	if may.is_empty() or role.moments.size()<2: return {}
	var draw=func(what: String, count: int) -> int: return ("%s %d %s" % [id,version,what]).md5_text().left(8).hex_to_int()%count
	var fact: String=may[draw.call("report",may.size())]
	var ways: Array=_file(REPORTS).facts[fact].how
	return {"fact":fact,"how":ways[draw.call("way",ways.size())],"from":1+draw.call("decision",role.moments.size()-1)}

## What the failed report says beside the truth at the decision now reached; `rows` holds the decisions before it.
static func _report_row(model, fault: Dictionary, rows: Array) -> Dictionary:
	var now: String=str(facts()[fault.fact].call(model))
	var said: String=now
	if rows.size()>=int(fault.from): said="" if fault.how=="empty" else str(rows[int(fault.from)-1].truth) if fault.how=="late" else misread(now)
	return {"shown":said,"truth":now}

## The first number of a figure, one fifth too low: near enough to be believed.
static func misread(value: String) -> String:
	var found: RegExMatch=RegEx.create_from_string("\\d[\\d,]*").search(value)
	if found==null: return value
	var number: int=found.get_string().replace(",","").to_int()
	var other: int=number-maxi(1,number/5) if number>0 else 1
	return value.left(found.get_start())+Model.format_money(other)+value.substr(found.get_end())

## The numbers a day can be opened with: 0 is the day as written, the others change the facts in `play.vary`.
static func versions(role: Dictionary) -> int:
	return VERSIONS if role.get("play",{}).has("vary") else 0

## The place in `play` that a fact changes, as [holder, key], [] when there is no such place.
static func _place(play: Dictionary, path: Array) -> Array:
	var holder=play
	for index in path.size():
		var key=int(path[index]) if holder is Array else str(path[index])
		if not (holder is Array and key<holder.size() or holder is Dictionary and holder.has(key)): return []
		if index==path.size()-1:
			var numbers: Array=holder[key] if holder[key] is Array else [holder[key]]
			return [holder,key] if not numbers.is_empty() and numbers.all(func(number): return number is float or number is int) else []
		holder=holder[key]
	return []

## The day with this number (#1547). Its facts are drawn from the number and the name of the fact alone, never from the clock, so the
## same number is always the same day. A text shows a fact as {id}. A fact at a list, such as `dues`, moves every number in it together.
static func varied(role: Dictionary, version: int) -> Dictionary:
	for fact in role.play.get("vary",[]):
		var place: Array=_place(role.play,fact.at)
		var list: bool=place[0][place[1]] is Array
		var value: int=0 if list else int(place[0][place[1]])
		if version>0:
			value=int(fact.from)+int(fact.step)*(("%d %s" % [version,fact.id]).md5_text().left(8).hex_to_int()%((int(fact.to)-int(fact.from))/int(fact.step)+1))
			place[0][place[1]]=place[0][place[1]].map(func(number): return int(number)+value) if list else value
		role.play.get_or_add("drawn",{})[fact.id]=value
	return role

static func text(entry, spanish: bool=false) -> String:
	if entry is Dictionary: return str(entry.get("es" if spanish else "en",entry.get("en","")))
	return str(entry)

## What a role can read from the model. The role's `sees` list picks from these; nothing else is shown.
static func facts() -> Dictionary:
	return {
		"product_revision":func(m): return str(m.s.get("business",{}).get("product_plan",{}).get("revision",0)),
		"capital_projects":func(m): return str(m.s.get(Capital.KEY,{}).get("projects",[]).size()),
		"board_targets":func(m): return str(m.s.get(Board.KEY,{}).get("quarters",[]).size()),
		"board_number":func(m): return str(Board.target(m,0).get("on_time_percent","")),
		"quarter_on_time":func(m): return "%d / %d" % [_kept(m),_kept(m)+_missed(m)],
		"assembly_people":func(m): return str(measures()["assemblers"].call(m)),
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
		"sheet_stock":func(m): return str(m.s.supply.stock[0]),
		"assembly_wear":func(m): return str(m.s.stations[1].get("wear",0)),
		"new_machine":func(m): return str(m.s.stations[3].worked if m.s.stations.size()>3 else 0),
		"steps_walked":func(m): return str(m.s.travel),
		"orders_out":func(m): return str(m.s.completed),
		"bench_search":func(m): return str(Kaizen.search(m)),
		"event_minutes":func(m): return str(maxi(0,Kaizen.remaining(m))),
		"deliveries":func(m): return " | ".join(_delivery_rows(m)),
		"refunds":func(m): return str(measures()["refund_count"].call(m)),
		"extra_order":func(m): return _extra_order_line(m),
		"learner_skills":func(m): return str(m.s.workers[0].skills.size()),
		"spares":func(m): return str(m.s.supply.get("spares",0)),
		"quality_held":func(m): return str(int(m.s.get("quality_hold",false))),
		"quality_reviewed":func(m): return str(int(m.s.get("quality_standard",false))),
		"on_time":func(m): return str(m.on_time()),
		"broken":func(m): return ", ".join(m.s.stations.filter(func(st): return st.get("broken",false)).map(func(st): return m.station_name(st))),
		"concerns":func(m): return str(Safety.indicators(m.s).concerns_raised),
		"audit":func(m): return "\n".join(Delegation.audit_lines(m)),
		"can_cut":func(m): return _names(m,func(w): return 0 in w.skills),
		"can_inspect":func(m): return _names(m,func(w): return 2 in w.skills),
		"dock_limit":func(m): return m.dollars(int(m.s.get(Delegation.KEY,{}).get("roles",{}).get("dock",{}).get("limit",0))),
		"time_agreed":func(m): return _names(m,func(w): return w.has("personal_leave")),
		"kept":func(m): return str(_kept(m)),
		"new_way":func(m): return ", ".join([1,2,3].filter(func(i): return _side(m,i)>0).map(func(i): return m.s.workers[i].name)),
		"crew_today":func(m): return _names(m,func(w): return not m.worker_incident_active(w)),
		"old_way":func(m): return ", ".join([1,2,3].filter(func(i): return _side(m,i)<0).map(func(i): return m.s.workers[i].name)),
		"readings":func(m): return " · ".join(m.s.stations.map(func(st): return "%d" % int(st.get("wear",0)))),
		"orders_waiting":func(m): return str(_lot_orders(m).filter(func(job): return int(job.finished)<0 and m.s.supply.lots[0].get("held",false)).size()),
		"floor_lead":func(m): return Delegation.worker_name(m,int(Delegation.acting(m,"floor").index)) if not Delegation.acting(m,"floor").is_empty() else "",
	}

static func _names(model, wanted: Callable) -> String:
	return ", ".join(model.s.workers.filter(func(w): return not w.has("departed") and wanted.call(w)).map(func(w): return w.name))

## What a playable day measures beyond the shared counts: whole numbers read from the model. A role lists the ones it
## uses in `play.measures`; its texts show them as {name} and its goals name them as `fact`.
static func measures() -> Dictionary:
	return {
		"trust_0":func(m): return _crew_score(m,0,"trust"),
		"trust_1":func(m): return _crew_score(m,1,"trust"),
		"trust_2":func(m): return _crew_score(m,2,"trust"),
		"voice_2":func(m): return _crew_score(m,2,"voice"),
		"voice_3":func(m): return _crew_score(m,3,"voice"),
		"orders_out":func(m): return int(m.s.completed)+int(m.s.get("completed_before_shift",0)),
		"first_shift_orders":func(m): return int(m.s.business.history[0].shipped) if not m.s.business.get("history",[]).is_empty() else int(m.s.completed),
		"next_shift_orders":func(m): return int(m.s.completed) if not m.s.business.get("history",[]).is_empty() else 0,
		"machines_down":func(m): return m.s.stations.filter(func(s): return s.get("broken",false) and int(s.get("service_left",0))==0).size(),
		"sheets":func(m): return int(m.s.supply.stock[0]),
		"lesson_running":func(m): return int(m.s.workers.any(func(w): return w.has("practice"))),
		"learner_ready":func(m): return int(m.s.training>0 and Teaching.records(m).values().any(func(rec): return rec.steps.has("tryout") or rec.steps.has("follow_up"))),
		"handover_omitted":func(m): return Handover.records(m).reduce(func(total,rec): return total+Handover.omitted(rec).size(),0),
		"handover_told":func(m): return int(not Handover.records(m).is_empty() and Handover.records(m).all(func(rec): return Handover.omitted(rec).is_empty())),
		"mara_voice":func(m): return int(Talk.state_for(m,0).voice),
		"sam_stays":func(m): return int(not _leaving(m,3)),
		"sam_promised":func(m): return int(m.s.workers[3].wellbeing.get("notice",{}).get("commitment","")=="ambition"),
		"sam_cuts":func(m): return int(0 in m.s.workers[3].skills),
		"mara_away_end":func(m): return int(_away(m,0,m.shift_limit()-1)),
		"both_get_time":func(m): return int([0,1].all(func(i): return m.s.workers[i].has("personal_leave"))),
		"cutting_gap":func(m): return _uncovered(m,0),
		"finished":func(m): return int(m.s.completed),
		"cutting_covered":func(m): return int(_uncovered(m,0)==0),
		"limit_back":func(m): return int(int(m.s.get(Delegation.KEY,{}).get("roles",{}).get("dock",{}).get("limit",0))<=700),
		"would_talk":func(m): return mini(int(Talk.state_for(m,1).voice),int(Talk.state_for(m,2).voice)),
		"on_file":func(m): return _on_file(m,"finding"),
		"rule_owned":func(m): return _on_file(m,"Jules"),
		"fix_proven":func(m): return Safety.reports(m.s).filter(func(r): return r.has("verified")).size(),
		"fix_failed":func(m): return Safety.reports(m.s).filter(func(r): return not r.history.is_empty()).size(),
		"nothing_scrapped":func(m): return int(not m.s.supply.get("lots",[]).any(func(lot): return int(lot.get("scrapped",0))>0)),
		"true_papers":func(m): return _on_file(m,"Environment"),
		"energy_first":func(m): return roundi(_meter(m)),
		"energy_second":func(m): return roundi(EnvRollup.totals(m).energy_kwh-_meter(m)),
		"bank":func(m): return floori(float(m.s.cash)),
		"terms":func(m): return int(m.s.business.get("customer_terms",0)),
		"full_price":func(m): return int(int(m.s.business.get("customer_terms",0))!=1),
		"customers_owe":func(m): return int(m.s.finance.receivables),
		"book_list":func(m): return _order_book(m,false),
		"book_late":func(m): return _order_book(m,true),
		"shift_on_time":func(m): return int(m.on_time()),
		"first_on_time":func(m): return int(m.s.business.history.back().on_time) if not m.s.business.get("history",[]).is_empty() else int(m.on_time()),
		"sheet_bought":func(m): return int(m.s.supply.received[0])+Delegation.incoming(m,0),
		"loan_unused":func(m): return int(not m.s.business.get("bridge_used",false)),
		"breakdowns":func(m): return m.s.get("event_history",[]).filter(func(e): return str(e.text).contains("failed after completing its batch")).size(),
		"no_breakdown":func(m): return int(measures()["breakdowns"].call(m)==0),
		"shelf_spares":func(m): return int(m.s.supply.get("spares",0)),
		"returned":func(m): return int(m.s.business.get("defects",0)),
		"none_returned":func(m): return int(int(m.s.business.get("defects",0))==0),
		"setup_fixed":func(m): return int(_setup_checked(m)),
		"assembly_held":func(m): return int(m.s.get("quality_hold",false)),
		"metal_checks":func(m): return _metal_checks(m).size(),
		"metal_first":func(m): return int(_metal_first(m)),
		"signed_off":func(m): return int(m.s.workers[0].skills.size()>1),
		"apprentice_skills":func(m): return m.s.workers[0].skills.size(),
		"teaching_steps":func(m): return m.s.get("leadership",{}).get("teach",{}).values().reduce(func(total,row): return total+row.steps.size(),0),
		"sent":func(m): return m.s.jobs.filter(func(job): return int(job.finished)>=0).size(),
		"kept":func(m): return _kept(m),
		"sent_late":func(m): return int(measures()["sent"].call(m))-_kept(m),
		"limit_left":func(m): return Delegation.remaining(m,"gm"),
		"concerns":func(m): return Safety.indicators(m.s).concerns_raised,
		"restarted":func(m): return Safety.reports(m.s).filter(func(r): return r.has("restart")).size(),
		"service_due":func(m): return m.s.stations.filter(func(st): return int(st.get("wear",0))>=m.SERVICE_INTERVAL and int(st.get("service_left",0))==0).size(),
		"can_service":func(m): return int(int(measures()["service_due"].call(m))>0 and Delegation.remaining(m,"gm")>=m.SERVICE_COST),
		"gm_limit":func(m): return int(m.s.delegation.roles.gm.limit),
		"long_meeting":func(m): return int(m.s.get("huddle",{}).get("records",[]).any(func(held): return int(held.minutes)>=15)),
		"assemblers":func(m): return m.s.workers.filter(func(worker): return m.ASSEMBLY in worker.skills).size(),
		"mara_can_learn":func(m): return int(m.ASSEMBLY not in m.s.workers[0].skills),
		"sam_may_lead":func(m): return int(Delegation.qualified(m,"floor",3)),
		"people_well":func(m): return int(_crew_score(m,1,"trust")>=55 and _crew_score(m,2,"voice")>=55),
		"quick_restart":func(m): return int(Safety.reports(m.s).all(func(r): return r.has("restart") and int(r.restart.minute)-int(r.minute)<=15)),
		"told_in_time":func(m): return int(_lot_orders(m).all(func(job): return _told(job,MEASURING) or _vouched(m,job) and int(job.finished)>=0 and int(job.finished)<=int(job.due))),
		"suspect_sent":func(m): return _lot_orders(m).filter(func(job): return int(job.finished)>=0 and not _vouched(m,job)).size(),
		"none_suspect":func(m): return int(measures()["suspect_sent"].call(m)==0),
		"unmeasured_sent":func(m): return _lot_orders(m).filter(func(job): return _sent_unmeasured(m,job)).size(),
		"held_waiting":func(m): return _lot_orders(m).filter(func(job): return int(job.finished)<0 and m.s.supply.lots[0].get("held",false)).size(),
		"lot_held":func(m): return int(m.s.supply.lots[0].get("held",false)),
		"may_release":func(m): return int(int(m.s.supply.lots[0].get("sample_review",{}).get("failures",0))==0),
		"second_load":func(m): return int(int(m.s.supply.received[0])>=32),
		"dock_minutes":func(m): return m.s.supply.receiving.receipts.reduce(func(total,load): return total+int(load.checked_at)-int(load.arrival),0),
		"dock_prompt":func(m): return int(m.s.supply.receiving.receipts.size()>=2 and int(measures()["dock_minutes"].call(m))<=34),
		"first_minute":func(m): return _finished(m,1),
		"pair_minute":func(m): return _finished(m,2),
		"four_minute":func(m): return _finished(m,4),
		"beyond_spent":func(m): return _beyond(m).reduce(func(total,entry): return total+int(entry.beyond),0),
		"beyond_told":func(m): return -1 if _beyond(m).is_empty() or not Delegation.untold(m).is_empty() else _beyond(m).map(func(entry): return int(entry.told.minute)-int(entry.minute)).max(),
		"buyer_limit":func(m): return int(m.s.get(Delegation.KEY,{}).get("roles",{}).get("dock",{}).get("limit",0)),
		"spent":func(m): return roundi(float(m.s.finance.expenses)),
		"metal_near":func(m): return int(m.s.supply.stock[0])+m.s.supply.incoming.reduce(func(total,load): return total+(int(load.units) if int(load.kind)==0 and int(load.arrival)<=int(m.s.minute)+120 else 0),0),
		"harness_on_time":func(m): return _arrived(m,0),
		"pump_on_time":func(m): return _arrived(m,2),
		"express_loads":func(m): return (m.s.supply.incoming+m.s.supply.receiving.receipts+[m.s.supply.receiving.dock]).filter(func(load): return load.get("supplier","")=="Express").size(),
		"no_express":func(m): return int(measures()["express_loads"].call(m)==0),
		"harness_ready":func(m): return int(m.s.jobs[0].status in ["Ready to dispatch","In transit","Delivered"]),
		"harness_warned":func(m): return int(_told(m.s.jobs[0],WARNED)),
		"promise_broken":func(m): return int(_told(m.s.jobs[0],PROMISED) and _arrived(m,0)==0),
		"kept_word":func(m): return int(measures()["surprised"].call(m)==0 and measures()["promise_broken"].call(m)==0),
		"van_used":func(m): return int(m.s.shipping.has("extra_pickup")),
		"van_empty":func(m): return int(m.s.shipping.has("extra_pickup") and not m.s.jobs.any(func(job): return int(job.get("dispatched_at",-1))==int(m.s.shipping.extra_pickup.minute))),
		"van_not_wasted":func(m): return 1-int(measures()["van_empty"].call(m)),
		"surprised":func(m): return m.s.jobs.filter(func(job): return _arrived(m,int(job.id))==0 and not _told(job,WARNED)).size(),
		"nobody_surprised":func(m): return int(measures()["surprised"].call(m)==0),
		"shown_stop":func(m): return int(not m.s.get(Huddle.KEY,{}).get("records",[]).is_empty()),
		"steps_learned":func(m): return Teaching.record_for(m,3,1).get("steps",{}).size(),
		"sam_signed_off":func(m): return int(1 in m.s.workers[3].skills),
		"machine_stopped":func(m): return int(Safety.reports(m.s).any(func(r): return r.stopped and not r.has("restart"))),
		"promises_missed":func(m): return _missed(m),
		"kept_share":func(m): return _kept(m)*100/maxi(1,_kept(m)+_missed(m)),
		"board_target":func(m): return int(Board.target(m,0).get("on_time_percent",0)),
		"target_met":func(m): return int(_kept(m)*100>=int(Board.target(m,0).get("on_time_percent",101))*(_kept(m)+_missed(m))),
		"voice_0":func(m): return _crew_score(m,0,"voice"),
		"voice_1":func(m): return _crew_score(m,1,"voice"),
		"voice_lowest":func(m): return range(m.s.workers.size()).map(func(i): return _crew_score(m,i,"voice")).min(),
		"none_broken":func(m): return int(not m.s.stations.any(func(st): return st.get("broken",false))),
		"tired_most":func(m): return m.s.workers.map(func(w): return int(w.wellbeing.fatigue)/10 if w.has("wellbeing") else 0).max(),
		"rested":func(m): return int(m.s.workers.all(func(w): return int(w.get("wellbeing",{}).get("fatigue",0))<700)),
		"proven":func(m): return m.s.workers.filter(func(w): return w.get("development_goals",[]).any(func(g): return g.has("reviewed_at"))).size(),
		"loads_by_others":func(m): return m.s.get(Delegation.KEY,{}).get("audit",[]).filter(func(a): return a.action=="purchase" and a.result=="done").size(),
		"kept_today":func(m): return _kept_in(m,1),
		"kept_tomorrow":func(m): return _kept_in(m,2),
		"search":func(m): return Kaizen.search(m),
		"minutes_saved":func(m): return int(m.s[FiveS.KEY].baseline)-Kaizen.search(m),
		"bench_users":func(m): return Kaizen.book(m).team.filter(func(i): return m.ASSEMBLY in m.s.workers[i].skills).size(),
		"places_marked":func(m): return Kaizen.area(m).items.filter(func(item): return item.placed).size(),
		"event_left":func(m): return Kaizen.remaining(m),
		"trials_worse":func(m): return Kaizen.book(m).trials.filter(func(t): return t.reverted).size(),
		"promised":func(m): return int(Capacity.months(m).back().forecast) if not Capacity.months(m).is_empty() else 0,
		"promise_gap":func(m): return absi(measures()["promised"].call(m)-_kept_in(m,2)),
		"promise_true":func(m): return int(measures()["promised"].call(m)<=_kept_in(m,2) and measures()["promise_gap"].call(m)<=1),
		"broken_promises":func(m): return maxi(0,measures()["promised"].call(m)-_kept_in(m,2)),
		"pallets":func(m): return int(m.s.supply.purchase_count),
		"mara_hour":func(m): return int(m.s.workers[0].get("reserved_work",[]).any(func(row): return str(row.reason).contains("given by Jules"))),
		"pushed_aside":func(m): return int(int(m.s.jobs[7].due)==195 and int(m.s.jobs[6].due)==206),
		"rush_kept":func(m): return int(m.s.jobs[7].status=="Delivered" and int(m.s.jobs[7].due)<=195 and int(m.s.jobs[7].finished)<=195),
		"assembly_wear":func(m): return int(m.s.stations[1].get("wear",0)),
		"assembly_failed":func(m): return int(m.s.get("event_history",[]).any(func(e): return str(e.text).begins_with("Assembly failed after"))),
		"first_look":func(m): return _noted(m,"first look"),
		"side_1":func(m): return _side(m,1),
		"side_2":func(m): return _side(m,2),
		"with_new":func(m): return [1,2,3].filter(func(i): return _side(m,i)>0).size(),
		"extra_minutes":func(m): return int(m.s.stations[1].get("control_minutes",0)),
		"condition":func(m): return _noted(m,"condition"),
		"listed":func(m): return _noted(m,"listed"),
		"books_taken":func(m): return _noted(m,"books taken"),
		"follow_up":func(m): return _noted(m,"follow up"),
		"carried_on":func(m): return _noted(m,"carried on"),
		"sheet_owner":func(m): return _noted(m,"sheet owner"),
		"limit_set":func(m): return _noted(m,"limit set"),
		"new_place":func(m): return _noted(m,"new place"),
		"line_said":func(m): return int(_noted(m,"limit set") in [1,2] or _noted(m,"new place")==2), # he knows what may not happen again
		"bonus":func(m): return _noted(m,"bonus"),
		"day_home":func(m): return _noted(m,"day home"),
		"star_gone":func(m): return _noted(m,"star gone"),
		"sam_left":func(m): return _noted(m,"sam left"),
		"shared_steps":func(m): return _noted(m,"shared steps"),
		"crew_here":func(m): return m.s.workers.slice(1).filter(func(w): return not w.has("departed") and not m.worker_incident_active(w)).size(),
		"first_reply":func(m): return _noted(m,"first reply"),
		"third_reply":func(m): return _noted(m,"third reply"),
		"line_drawn":func(m): return _noted(m,"line drawn"),
		"van_sent":func(m): return _noted(m,"van sent"),
		"heard":func(m): return _noted(m,"heard"),
		"unsaid":func(m): return _noted(m,"unsaid"),
		"deal":func(m): return _noted(m,"deal"),
		"second_talk":func(m): return _noted(m,"second talk"),
		"agreement_held":func(m): return int(int(_noted(m,"heard")<3)+int(_noted(m,"unsaid")==1)+int(_noted(m,"deal")==1)>=2), # #1610: both were heard, the last failure was spoken about, the urgent order has a rule
		"agreement_now":func(m): return int(_noted(m,"second talk")==1 or _noted(m,"second talk")==3 and int(measures()["agreement_held"].call(m))==1),
		"idea_1":func(m): return _noted(m,"first idea"),
		"idea_2":func(m): return _noted(m,"second idea"),
		"idea_3":func(m): return _noted(m,"third idea"),
		"idea_4":func(m): return _noted(m,"fourth idea"),
		"warned_right":func(m): return int(_noted(m,"first idea") in [2,3])+int(_noted(m,"third idea") in [1,2]), # #1613: two of the owner's three ideas were bad
		"warned_wrong":func(m): return int(_noted(m,"second idea") in [1,2]),
		"objections":func(m): return int(measures()["warned_right"].call(m))+int(measures()["warned_wrong"].call(m)),
		"owner_clamp":func(m): return int([0,1,-2,-1][_noted(m,"first idea")]+[0,0,-2,1][_noted(m,"second idea")]>=0), # #1613: a no costs more than a doubt, and agreeing wins a little back
		"asks_first":func(m): return int(measures()["warned_right"].call(m)>measures()["warned_wrong"].call(m)),
		"date_set":func(m): return _noted(m,"date set"),
		"sam_told":func(m): return _noted(m,"sam told"),
		"job_end":func(m): return _noted(m,"job end"),
		"team_word":func(m): return _noted(m,"team word"),
		"jules_now":func(m): return [0,[0,4,2,1][_noted(m,"date set")],2,3][_noted(m,"job end")], # #1617: 1 makes the list, 2 cuts metal, 3 has gone, 4 still open because the first date came too late
		"gap_check":func(m): return _noted(m,"gap check"),
		"gap_reply":func(m): return _noted(m,"gap reply"),
		"gap_next":func(m): return _noted(m,"gap next"),
		"admitted":func(m): return [0,2,0,1][_noted(m,"gap reply")], # #1622: how openly Jules names his own gap after he has heard the answer to Sam
		"bent_frames":func(m): return [0,2,0,4][_noted(m,"gap check")]+([0,1,0,5][_noted(m,"gap next")] if measures()["admitted"].call(m)==0 else 0),
		"speaks_up":func(m): return int(measures()["admitted"].call(m))+int(_noted(m,"gap next")==2),
		"right_ask":func(m): return _noted(m,"right ask"), # #1626: 1 in writing, 2 with the representative, 3 over a coffee that nobody wrote down
		"right_reply":func(m): return _noted(m,"right reply"), # 1 only totals, 2 reads out the rule, 3 rings the authority
		"right_back":func(m): return _noted(m,"right back"), # 1 complains to the authority, 2 goes with the crew, 3 waits
		"right_copy":func(m): return [0,0,1 if _noted(m,"right ask")==3 else 2,1][_noted(m,"right reply")], # 0 never, 1 after days, 2 within the hour, because the request had a date
		"right_clamp":func(m): return int(_noted(m,"right back")==2 or _noted(m,"right back")==1 and measures()["right_copy"].call(m)>0), # a guard, once somebody in charge has seen the four dates
		"saturdays":func(m): return [0,12 if _noted(m,"right ask")==3 else 11,3,12][_noted(m,"right back")],
		"care_first":func(m): return _noted(m,"care first"), # #1628: 1 listens and asks, 2 goes to the harasser, 3 promises silence
		"care_path":func(m): return _noted(m,"care path"), # 1 the person named for reports, 2 notes and an advice line first, 3 a friend of the harasser
		"care_move":func(m): return _noted(m,"care move"), # 1 asks why she should move, 2 asks her alone, 3 advises her to go
		"care_late":func(m): return int(_noted(m,"care path")==3 and _noted(m,"care move") in [1,2]), # only now is anything written down
		"care_nadia":func(m): return [0,1,1,3 if _noted(m,"care path")==3 else 2][_noted(m,"care move")], # 1 in her place, 2 moved with less pay, 3 has left
		"care_weeks":func(m): return 0 if measures()["care_nadia"].call(m) in [0,3] else [0,0,3,1][_noted(m,"care first")]+[0,2,3,6][_noted(m,"care path")], # until the firm acts
		"bag_stand":func(m): return _noted(m,"bag stand"), # #1634: 1 each asked alone, 2 all signed together, 3 alone
		"bag_hold":func(m): return _noted(m,"bag hold"), # 1 a calm no each evening, 2 with a shared tin, 3 packs slowly
		"bag_offer":func(m): return _noted(m,"bag offer"), # 1 takes the screen and stops, 2 takes it and goes on, 3 writes a rule with the owner
		"bag_refusers":func(m): return [[0,0,0,0],[0,4,5,3],[0,2,4,2],[0,2,2,1]][_noted(m,"bag stand")][_noted(m,"bag hold")],
		"bag_rule":func(m): # 0 the table in front of all, 1 a screen for packers, 2 anyone by lot and in paid time
			var offer:=_noted(m,"bag offer")
			var many: bool=measures()["bag_refusers"].call(m)>=3 # never when nobody was asked
			var slow: bool=_noted(m,"bag hold")==3 # the late loads cost the same, whichever answer comes after them
			if offer==2: return 2 if many and not slow else 1
			if offer==3: return 0 if not many else 1 if slow else 2
			return int(offer==1),
		"bag_sam":func(m): return int(_noted(m,"bag stand")==2), # signed on trial with everybody looking, and is not kept
		"bag_paid":func(m): return [0,3,6,4][_noted(m,"bag offer")]*(110 if _noted(m,"bag hold")==2 else 90),
		"mend_heard":func(m): return _noted(m,"mend heard"), # #1642: 1 each side alone, 2 one room at once, 3 the old papers first
		"mend_step":func(m): return _noted(m,"mend step"), # 1 an apology from days, 2 sentences both sign, 3 the night people's years
		"mend_rule":func(m): return _noted(m,"mend rule"), # 1 a rule for the next time, 2 years and pay cut in one notice, 3 nothing
		"mend_end":func(m): return _noted(m,"mend end"), # 1 one account, 2 two side by side, 3 an apology closes it
		"mend_sign":func(m): return 0 if _noted(m,"mend step")!=2 else 1+int(_noted(m,"mend heard")!=2), # nobody signs unless somebody asked
		"mend_years":func(m): return int(_noted(m,"mend step")==3 or _noted(m,"mend rule")==2),
		"mend_cut":func(m): return int(_noted(m,"mend rule")==2), # only the notice names the pay
		"mend_future":func(m): return int(_noted(m,"mend rule")==1),
		"mend_stays":func(m): return int(_noted(m,"mend end")==2 or _noted(m,"mend end")==1 and measures()["mend_sign"].call(m)==2),
		"mend_left":func(m): return int(_noted(m,"mend end")==3 and measures()["mend_years"].call(m)==0),
		"fix_reset":func(m): return _noted(m,"reset"),
		"fix_borrow":func(m): return _noted(m,"borrow"),
		"fix_stay":func(m): return _noted(m,"stay"),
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
		"asked_mara":func(m): return int(_noted(m,"spot")==1),
		"bold_fit":func(m): return _noted(m,"this morning")*(1+int(_noted(m,"spot")==1)), # 2: this morning, at the minute that Mara named
		"told_true":func(m): return int(_noted(m,"cost told")==1 and _noted(m,"result told")==2),
		"check_agreed":func(m): return int(_noted(m,"result told")==2),
		"faster_machine":func(m): return int(m.station_level(m.s.stations[1])>1),
		"gain_held":func(m): return int(Kaizen.book(m).follow.get("held",false)),
		"money_in_hand":func(m): return int(m.s.cash)+int(m.s.finance.receivables),
		"custom_mix":func(m): return int(m.s.business.contract=="Custom"),
		"extra_late":func(m): return int(not _extra_order(m).is_empty() and measures()["extra_on_time"].call(m)==0),
		"promise_kept":func(m): return 1-int(measures()["extra_late"].call(m)),
		"seller_clear":func(m): return int(int(Talk.state_for(m,3).clarity)>=15 and int(Talk.state_for(m,3).voice)>=50),
		"doors_out":func(m): return _doors_out(m).size(),
		"doors_few":func(m): return int(_doors_out(m).size()<=5),
		"doors_untold":func(m): return _doors_out(m).filter(func(j): return int(j.id)>=2 and not j.has("returned_at") and not _told(j,CALLS["door"])).size(),
		"doors_unaware":func(m): return _doors_out(m).filter(func(j): return not j.has("returned_at") and not _told(j,CALLS["door"])).size(),
		"third_told":func(m): return int(_told(m.s.jobs[2],CALLS["door"])),
		"doors_told":func(m): return int(measures()["doors_untold"].call(m)==0),
		"late_untold":func(m): return m.s.jobs.filter(func(j): return _late(m,j) and not _told(j,CALLS["late"])).size(),
		"late_told":func(m): return int(measures()["late_untold"].call(m)==0),
		"refund_count":func(m): return m.s.jobs.filter(func(j): return j.has("returned_at")).size(),
		"refunds_few":func(m): return int(measures()["refund_count"].call(m)<=1),
		"sheet_cost":func(m): return _sheet_cost(m),
		"suppliers_tried":func(m): return Supplier.observed(m,0).values().filter(func(row): return int(row.arrived)>0).size(),
		"economy_sheets":func(m): return int(Supplier.observed(m,0).get("Economy",{}).get("good_units",0)),
		"economy_minutes":func(m): return int(Supplier.observed(m,0).get("Economy",{}).get("worst_lead",0)),
		"called_back":func(m): return _called_back(m),
		"nothing_called_back":func(m): return int(_called_back(m)==0),
		"metal_budget_kept":func(m): return int(_sheet_cost(m)<=2000),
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
		"gift_kept":func(m): return _noted(m,"gift kept"),
		"gift_told":func(m): return _noted(m,"gift told"),
		"file_true":func(m): return _noted(m,"supplier file"),
		"may_sign":func(m): return int(int(m.s.delegation.roles.dock.limit)>0),
		"needs_known":func(m): return _noted(m,"needs"),
		"ren_free":func(m): return int(m.s.workers[2].has("personal_leave")),
		"time_open":func(m): return int(m.s.workers[1].get("personal_leave",[]).any(func(row): return int(row[1])>int(m.s.minute))),
		"mills_known":func(m): return _noted(m,"mills"),
		"waited":func(m): return m.s.jobs.filter(func(j): return _late(m,j) and not _told_by_due(j)).size(),
		"nobody_waited":func(m): return int(measures()["waited"].call(m)==0),
		"supplier_stopped":func(m): return _noted(m,"stopped"),
		"one_load":func(m): return _noted(m,"later"),
		"instalment_split":func(m): return _noted(m,"split"),
		"paid_early":func(m): return _noted(m,"cedar"),
		"found":func(m): return _noted(m,"found"),
		"booked_early":func(m): return _noted(m,"early"),
		"counted":func(m): return _noted(m,"five"),
		"message":func(m): return _noted(m,"message"),
		"deposit":func(m): return _noted(m,"deposit"),
		"books_true":func(m): return int(_noted(m,"five")==1 and _noted(m,"found")==1 and _noted(m,"early")==0),
		"steps":func(m): return int(m.s.travel),
		"gap_open":func(m): return int(Zones.rule_at(m.s.get("site",{}),GAP).direction!="north"),
		"gap_cleared":func(m): return _noted(m,"cleared"),
		"nobody_hurt":func(m): return 1-_noted(m,"hurt"),
		"lane":func(m): return _noted(m,"lane"),
		"orders_left":func(m): return m.s.jobs.filter(func(j): return j.status!="Delivered").size(),
		"screens":func(m): return m.s.stations.filter(func(st): return m.station_level(st)>1 and int(st.get("fixture_ready",0))<=int(m.s.minute)).size(),
		"staged":func(m): return _noted(m,"staged"),
		"paper":func(m): return _noted(m,"paper"),
		"access":func(m): return _noted(m,"access"),
		"traced":func(m): return int(_noted(m,"access")>1),
		"open_point":func(m): return int(_noted(m,"signed")==2),
		"signed":func(m): return _noted(m,"signed"),
		"evidence":func(m): return _noted(m,"evidence"),
		"signatures":func(m): return _noted(m,"signatures"),
		"reading_fair":func(m): return int(_noted(m,"reading")==2),
		"second_switch":func(m): return _noted(m,"second"),
		"crew_heard":func(m): return _noted(m,"heard"),
		"health_right":func(m): return int(_noted(m,"health")==2),
		"finding_kept":func(m): return _on_file(m,"finding"),
		"quoted_minutes":func(m): return int(_quoted_job(m).get("quote",{}).get("labour_minutes",0)),
		"took_minutes":func(m): return int(_quoted_job(m).get("labour_minutes",0)),
		"refit_minutes":func(m): return int(m.quality_metrics().get("rework_minutes",0)),
		"next_right":func(m): return int(_noted(m,"next")>0 and absi(_next_estimate(m)-_repeat_minutes(m))<=3),
		"second_place":func(m): return int(int(m.s.business.shift)>1 and m.s.business.has("booked_bid")),
	}

## The orders made from the first delivery, and whether every part of one had been measured before it left (#468).
static func _lot_orders(model) -> Array:
	return model.orders_for_material_lot(0).map(func(id): return model.s.jobs[int(id)])

static func _vouched(model, job: Dictionary) -> bool:
	var review: Dictionary=model.s.supply.lots[0].get("sample_review",{})
	return not review.is_empty() and int(review.failures)==0 and (int(job.finished)<0 or int(review.minute)<=int(job.finished))

## Whether an order from the first delivery left before every part was measured, whatever the record claims (#541).
static func _sent_unmeasured(model, job: Dictionary) -> bool:
	var lot: Dictionary=model.s.supply.lots[0]
	var review: Dictionary=lot.get("sample_review",{})
	return int(job.finished)>=0 and (int(review.get("checked",0))<int(lot.received) or int(review.minute)>int(job.finished))

## How a crew member feels after the day's conversations (#106): trust or voice, 0-100, 50 at the start.
static func _crew_score(model, index: int, field: String) -> int:
	return int(Talk.state_for(model,index)[field])

static func _leaving(model, index: int) -> bool:
	return model.s.workers[index].has("departed") or model.s.workers[index].wellbeing.has("notice")

static func _away(model, index: int, minute: int) -> bool:
	return model.window_active(model.s.workers[index].get("personal_leave",[]),minute)

## Records opened in the day in this person's name; an audit finding is one titled so.
static func _on_file(model, word: String) -> int:
	return model.s.get(Projects.KEY,[]).filter(func(p): return p.owner==word or p.title.begins_with("Audit "+word)).size()

## The electricity the machines had used when the meter was last read, in kWh.
static func _meter(model) -> float:
	var readings: Array=model.s.get(Projects.KEY,[]).filter(func(p): return p.case.has("watt_hours"))
	return readings.back().case.watt_hours/1000.0 if not readings.is_empty() else 0.0

## Orders still to deliver, at their list price or at what each would pay if it went out now (late orders pay less).
static func _order_book(model, late: bool) -> int:
	return model.s.jobs.filter(func(j): return j.status!="Delivered").reduce(func(total,j):
		return total+roundi(float(j.price)*(model.payment_percent(j,int(model.s.minute)) if late else 100)/100.0),0)

## Minutes of the current shift in which nobody qualified for the process is there, going by the time off agreed.
static func _uncovered(model, kind: int) -> int:
	return range(model.shift_start(),model.shift_limit()).filter(func(minute):
		return not range(model.s.workers.size()).any(func(i): return kind in model.s.workers[i].skills and not _away(model,i,minute))).size()

## The two ways the Assembly setup becomes verified: the reviewed standard, or coaching that has finished.
static func _setup_checked(model) -> bool:
	var coached: int=int(model.s.get("business",{}).get("coach_until",0))
	return model.s.get("quality_standard",false) or (coached>0 and coached<=int(model.s.minute))

## The minutes at which the opening metal was measured, first to last.
static func _metal_checks(model) -> Array:
	var minutes: Dictionary={} # the same check is also written on every order made from the lot
	for e in model.s.get("event_history",[]): if str(e.text).begins_with("Lot 1 ") and str(e.text).contains(" failed. "): minutes[int(e.minute)]=true
	return minutes.keys()

static func _metal_first(model) -> bool:
	var checks: Array=_metal_checks(model)
	return not checks.is_empty() and model.s.jobs.all(func(j): return j.status!="Delivered" or int(j.finished)>=int(checks.min()))
## Orders delivered by their promised time on every shift so far; on_time starts again each morning.
static func _kept(model) -> int:
	return model.s.jobs.filter(func(job): return int(job.finished)>=0 and int(job.finished)<=int(job.due)).size()

## Orders of every shift so far whose promised time has passed: delivered late, or still not out.
static func _missed(model) -> int:
	return model.s.jobs.filter(func(job): return int(job.due)<=int(model.s.minute) and not (int(job.finished)>=0 and int(job.finished)<=int(job.due))).size()

## The minute at which the last of the first `count` orders left, 0 while one of them is still here.
static func _finished(model, count: int) -> int:
	var minutes: Array=model.s.jobs.slice(0,count).map(func(job): return int(job.finished))
	return 0 if minutes.any(func(minute): return minute<0) else minutes.max()

## What was done past somebody's spending limit (#1591).
static func _beyond(model) -> Array:
	return model.s.get(Delegation.KEY,{}).get("audit",[]).filter(func(entry): return entry.has("beyond"))

static func _arrived(model, order: int) -> int:
	var job: Dictionary=model.s.jobs[order]
	return int(job.status=="Delivered" and int(job.finished)<=int(job.due))

static func _told(job: Dictionary, what: String) -> bool:
	return job.get("trace",[]).any(func(line): return str(line).contains(what))

## Delivered after its due minute, or due and still not out.
static func _late(model, job: Dictionary) -> bool:
	return int(job.finished)>int(job.due) or (job.status!="Delivered" and int(job.due)<=int(model.s.minute))

## Whether the customer heard about the delay before the promised minute had passed (#474).
static func _told_by_due(job: Dictionary) -> bool:
	return job.get("trace",[]).any(func(line): return str(line).contains(CALLS["late"]) and str(line).get_slice("m",0).to_int()<=int(job.due))

## The order that carries the player's own estimate, and what it took so far (#477).
static func _quoted_job(model) -> Dictionary:
	for job in model.s.jobs: if job.has("quote"): return job
	return {}

## Minutes the same batch would take again: the second fitting comes back unless the right setting is known by now.
static func _repeat_minutes(model) -> int:
	var known: Dictionary=measures()
	return known["took_minutes"].call(model)-(known["refit_minutes"].call(model) if _setup_checked(model) else 0)

## The minutes the player put into the next estimate: 1 the old number, 2 all it took, 3 without the second fitting.
static func _next_estimate(model) -> int:
	var known: Dictionary=measures()
	if _noted(model,"next")==1: return known["quoted_minutes"].call(model)
	return known["took_minutes"].call(model)-(known["refit_minutes"].call(model) if _noted(model,"next")==3 else 0)

## What the player wrote into the open project record under this name, 0 when nothing.
static func _noted(model, key: String) -> int:
	for project in model.s.get(Projects.KEY,[]):
		for entry in project.evidence: if str(entry.ref).begins_with(key+"="): return int(str(entry.ref).get_slice("=",1))
	return 0

## #1602: where somebody stands towards a change, from -2 (against it) to 2 (would teach it); 0 is undecided. Each step is a note.
static func _side(model, index: int) -> int:
	var side: int=0
	for project in model.s.get(Projects.KEY,[]):
		for entry in project.evidence: if str(entry.ref).begins_with("sides="): side=clampi(side+int(str(entry.ref).get_slice("=",1).get_slice(",",index)),-2,2)
	return side

## Orders on time in the next shift if these changes were made now, played on a copy.
static func _tomorrow_with(model, changes: Array, cap: int=0) -> int:
	var copy=model.copy_model()
	if cap>0: copy.set_wip_cap(cap)
	var due: Array=changes
	while int(copy.s.business.shift)<3:
		due=due.filter(func(change): return not _apply(copy,change).ok)
		copy.tick()
		if copy.shift_ended() and not copy.next_business_shift().begins_with("New shift"): break
	return _kept_in(copy,2)

## Orders due in the given shift that were delivered by their due minute.
static func _kept_in(model, shift: int) -> int:
	var from: int=(shift-1)*model.SHIFT_LENGTH
	return model.s.jobs.filter(func(j): return j.status=="Delivered" and int(j.finished)<=int(j.due) and int(j.due)>from+8 and int(j.due)<=from+model.SHIFT_LENGTH+8).size()

## Orders that reached a customer after assembly with the old, unchecked setting.
static func _doors_out(model) -> Array:
	return model.s.jobs.filter(func(j): return j.status=="Delivered" and not j.get("setup_checked",false))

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
		if job.has("customer"):
			var from: int=(int(job.due)-1)/model.SHIFT_LENGTH*model.SHIFT_LENGTH
			return {"customer":job.customer,"due":int(job.due)-from,"price":int(job.price),"done":int(job.finished)-from if job.status=="Delivered" else 0}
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
	var values: Dictionary=role.play.get("drawn",{}).duplicate()
	var read: Dictionary=measures()
	for key in role.play.get("measures",[]): values[key]=int(read[key].call(model))
	return values

## A text with its {measures} filled in, followed by the `also` lines whose measure is in range in this day.
static func say(entry, also: Array, values: Dictionary, spanish: bool) -> String:
	var lines: Array=[text(entry,spanish)]
	for line in also: if _in_range(line,int(values.get(line.fact,0))): lines.append(text(line,spanish))
	var said: String=" ".join(lines)
	for form in RegEx.create_from_string("\\{(\\w+)\\|([^|}]*)\\|([^}]*)\\}").search_all(said): # {sent|order has|orders have}: the words for one, and for any other number
		said=said.replace(form.get_string(),form.get_string(2 if int(values.get(form.get_string(1),0))==1 else 3))
	for key in values: said=said.replace("{%s}" % key,_number(values[key],spanish))
	return said

static func _in_range(line: Dictionary, value: int) -> bool:
	return value>=int(line.get("at_least",value)) and value<=int(line.get("at_most",value))

## A decision with `if` happens only when every measure it lists is in range at that minute (#541); otherwise nothing is said.
static func _holds(model, d: Dictionary) -> bool:
	return d.get("if",[]).all(func(line): return _in_range(line,int(measures()[line.fact].call(model))))

static func _number(value: int, spanish: bool) -> String:
	if not spanish: return Model.format_money(value)
	return Model.format_money(value).replace(",",".") if absi(value)>=10000 else str(value)

## The role's window on a model: only the facts it may see, with their labels. Hidden ones are listed with the reason.
## A playable day may show its own window (`play.view`: sees, labels, hidden).
static func view(model, id: String, spanish: bool=false, playing: bool=false) -> Dictionary:
	var role: Dictionary=entry_for(id)
	if playing: role=role.merged(role.play.get("view",{}),true)
	var read: Dictionary=facts()
	var shown: Array=[]
	for key in role.get("sees",[]):
		if read.has(key): shown.append({"id":key,"label":text(role.labels.get(key,key),spanish),"value":read[key].call(model)})
	return {"title":text(role.get("title",""),spanish),"sees":shown,
		"hidden":role.get("hidden",[]).map(func(h): return {"id":h.id,"why":text(h.why,spanish)})}

## Data problems, empty when the role is well formed. Run by the test for every role in the file.
## Raising a danger never counts against anybody (#1595).
const SAFETY_DECISIONS=["report","make_safe","lead_fix","check_fix","walk_find","clear_area"]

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
	bad.append_array(_vary_problems(id,role)+_later_problems(id,role)+_reason_problems(id,role)+_own_problems(id,role)+_join_problems(id,role))
	var known: Array=role.get("play",{}).get("vary",[]).map(func(fact): return str(fact.get("id","")))+["exposed_minutes","held_minutes","on_time","restarts","told_at_once","unexposed","fixed","fixed_properly","low_cash"]+role.get("play",{}).get("measures",[])
	for key in role.get("play",{}).get("measures",[]): if not measures().has(key): bad.append("%s uses unknown measure %s" % [id,key])
	var also: Array=role.get("play_also",[]).duplicate()
	for goal in role.get("play_goals",[]): if goal.fact not in known: bad.append("%s play goal names unknown measure %s" % [id,goal.fact])
	for moment in role.get("moments",[]):
		also.append_array(moment.get("also",[]))
		for option in moment.get("options",[]): also.append_array(option.get("also",[]))
		if not _both(moment.get("prompt")) or moment.get("options",[]).size()<2: bad.append(id+" moment needs a bilingual prompt and at least two options")
		for option in moment.get("options",[]):
			for key in ["text","after"]+(["else"] if option.has("when") else []): if not _both(option.get(key)): bad.append(id+" option lacks "+key)
			if (text(option.get("text",""))+text(option.get("text",""),true)).contains("{"): bad.append(id+" option text cannot show a measure")
			if option.has("asks"):
				var asks=option.asks
				if not asks is Dictionary or not asks.get("own") is bool or int(asks.get("minutes",0))<1 or int(asks.get("minutes",0))>60: bad.append(id+" asks needs own and 1 to 60 minutes")
				if option.get("do",[]).any(func(d): return d["do"] in SAFETY_DECISIONS): bad.append(id+" counts a safety report as an escalation")
			if option.has("when") and option.when.fact not in known: bad.append("%s option waits on unknown measure %s" % [id,option.when.fact])
			for decision in option.get("do",[]): if str(decision["do"]) not in DECISIONS: bad.append("%s uses unknown decision %s" % [id,decision["do"]])
	var told: Array=role.get("play",{}).get("events",[]).duplicate()
	for moment in role.get("moments",[]): for option in moment.options: told.append_array(option.get("do",[]))
	for entry in told:
		if str(entry["do"]) not in DECISIONS: bad.append("%s uses unknown decision %s" % [id,entry["do"]])
		for key in ["after","else"]: if entry.has(key) and not _both(entry[key]): bad.append("%s event lacks a language" % id)
		for line in entry.get("if",[]): if not measures().has(line.fact): bad.append("%s decision depends on unknown measure %s" % [id,line.fact])
		also.append_array(entry.get("also",[]))
	for row in role.get("play_harm",[]):
		if not _both(row.get("text")) or row.get("who","")=="" or not row.text.en.contains(row.who) or not row.text.es.contains(row.who) or row.get("if",[]).is_empty() or row["if"].any(func(line): return not measures().has(line.fact)): bad.append("%s names harm without the person, both languages or a known measure: %s" % [id,row])
	for line in also: if not _both(line) or line.get("fact","") not in known+["checked"]: bad.append("%s has an extra line without Spanish or a known measure: %s" % [id,line])
	if role.has("moments"):
		if not role.has("play") or not _both(role.get("play_debrief")): bad.append(id+" playable day lacks its setup or debrief")
		for goal in role.get("play_goals",[]): if not _both(goal.get("text")): bad.append(id+" play goal lacks Spanish")
		var window: Dictionary=role.get("play",{}).get("view",{})
		for key in window.get("sees",[]): if not facts().has(key) or not _both(window.labels.get(key)): bad.append("%s play view lacks fact or label %s" % [id,key])
		for hidden in window.get("hidden",[]): if not _both(hidden.get("why")) or hidden.id in window.sees: bad.append("%s play view hides %s wrongly" % [id,hidden.id])
		if role.has("play_question") and not _both(role.play_question): bad.append(id+" play question lacks Spanish")
		for tradeoff in role.get("play_tradeoffs",[]): for key in ["choice","gain","cost"]: if not _both(tradeoff.get(key)): bad.append(id+" play trade-off lacks "+key)
	return bad

## #1547: limits that would make the written story false. The written value must be one of the values that can be drawn, a text must
## name the fact and not its number, an event stays between the same two decisions, and a machine keeps the state the story gives it.
static func _vary_problems(id: String, role: Dictionary) -> Array:
	var bad: Array=[]
	var told: String=_all_text([role.get("play_question",""),role.get("moments",[]),role.get("play",{}),role.get("play_debrief",""),role.get("play_also",[]),role.get("play_goals",[])])
	for fact in role.get("play",{}).get("vary",[]):
		var name: String="%s fact %s " % [id,fact.get("id","")]
		var path: Array=fact.get("at",[])
		var place: Array=_place(role.play,path)
		if str(fact.get("id","")).is_empty() or measures().has(fact.id) or place.is_empty() or str(path[0]) not in ["setup","events"]:
			bad.append(name+"needs a name of its own and a number in the setup or an event")
			continue
		var list: bool=place[0][place[1]] is Array
		var written: int=0 if list else int(place[0][place[1]])
		var from: int=int(fact.get("from",0))
		var to: int=int(fact.get("to",0))
		var step: int=int(fact.get("step",0))
		if step<1 or from>=to or (to-from)%step!=0 or written<from or written>to or (written-from)%step!=0: bad.append(name+"has limits that leave out the day as written")
		if list and place[0][place[1]].any(func(number): return int(number)+from<0): bad.append(name+"would make a number negative")
		if not list and RegEx.create_from_string("(?<![\\d.,])%d(?![\\d])" % written).search(told)!=null: bad.append(name+"is written as %d in a text; write {%s}" % [written,fact.id])
		if str(path[0])=="events":
			if str(path[-1])!="at" or role.moments.any(func(moment): return (int(moment.at)<=from)!=(int(moment.at)<=to)): bad.append(name+"would move an event past a decision")
		elif path.size()>1 and str(path[1])=="wear" and [Model.SERVICE_INTERVAL,Model.FAILURE_WEAR].any(func(limit): return (from>=limit)!=(to>=limit)): bad.append(name+"would change whether a service is due or the machine fails")
	return bad

static func _all_text(entry) -> String:
	if entry is Dictionary: return " ".join(entry.values().map(_all_text)) if not entry.has("en") else str(entry.en)+" "+str(entry.get("es",""))+_all_text(entry.get("also",[]))
	return " ".join(entry.map(_all_text)) if entry is Array else ""

## #1558: a result that arrives later says why, is never a danger, and is nothing a later decision of the same day depends on.
static func _later_problems(id: String, role: Dictionary) -> Array:
	var bad: Array=[]
	for goal in role.get("play_goals",[]).filter(func(entry): return entry.has("later")):
		if not _both(goal.later): bad.append("%s does not say in both languages why %s is known later" % [id,goal.fact])
		if goal.fact in DANGER: bad.append("%s would withhold a danger: %s" % [id,goal.fact])
		if _uses(role.get("moments",[]),str(goal.fact)) or _uses(role.play.get("events",[]),str(goal.fact)): bad.append("%s withholds %s, which a decision depends on" % [id,goal.fact])
		if str(role.play_debrief.en).contains("{"+goal.fact): bad.append("%s tells %s in its debrief although it is known later" % [id,goal.fact])
	return bad

static func _uses(entry, fact: String) -> bool:
	if entry is Array: return entry.any(func(part): return _uses(part,fact))
	if entry is Dictionary: return entry.get("fact","")==fact or entry.values().any(func(part): return _uses(part,fact))
	return entry is String and entry.contains("{"+fact)

## #1566: the checks of sound reasoning name choices that exist, and an example names a version that exists.
static func _reason_problems(id: String, role: Dictionary) -> Array:
	var bad: Array=[]
	var moments: Array=role.get("moments",[])
	for reason in role.get("play_reasons",[]):
		if not _both(reason.get("text")): bad.append(id+" reason lacks a language")
		var at: int=int(reason.get("moment",-1))
		if at<0 or at>=moments.size() or reason.get("options",[]).is_empty() or reason.options.size()>=moments[at].options.size() or reason.options.any(func(option): return int(option)<0 or int(option)>=moments[at].options.size()): bad.append(id+" reason names no real choice")
	for example in role.get("play_examples",[]):
		if not _both(example.get("text")) or not _both(example.get("title")) or int(example.get("version",-1)) not in range(versions(role)+1) or example.get("picks",[]).size()!=moments.size(): bad.append(id+" example is incomplete")
	return bad

## #1549: a line for the learner's own answer stands at a real decision; the answers beside it are several.
static func _own_problems(id: String, role: Dictionary) -> Array:
	var bad: Array=[]
	for line in role.get("play_own",[]):
		if not _both(line.get("ask")) or int(line.get("moment",-1)) not in range(role.get("moments",[]).size()): bad.append(id+" own answer lacks a language or a decision")
		if line.has("answers") and (line.answers.size()<3 or line.answers.any(func(answer): return not _both(answer.get("who")) or not _both(answer.get("text")))): bad.append(id+" own answer needs three examples in both languages")
	return bad

## #1552: where answers can be joined, each has its price, every pair is either one more option or has a reason against it, and the
## joined option does everything that its two parts do.
static func _join_problems(id: String, role: Dictionary) -> Array:
	var bad: Array=[]
	for moment in role.get("moments",[]):
		var plain: Array=moment.options.filter(func(option): return not option.has("join"))
		if plain.size()==moment.options.size() and not moment.has("apart"): continue
		if plain!=moment.options.slice(0,plain.size()): bad.append(id+" lists a joined answer before the answers it joins")
		if plain.any(func(option): return not option.has("price") or int(option.price.dollars)<0 or int(option.price.minutes)<0): bad.append(id+" joins an answer without a price")
		for first in plain.size():
			for second in range(first+1,plain.size()):
				var pair: Array=[first,second]
				var pairs=func(value) -> bool: return value.map(func(part): return int(part))==pair
				var both: Array=moment.options.filter(func(option): return pairs.call(option.get("join",[])))
				var never: Array=moment.get("apart",[]).filter(func(row): return pairs.call(row.options))
				if both.size()+never.size()!=1: bad.append("%s answers %s are neither joined nor explained" % [id,pair])
				if not never.is_empty() and not _both(never[0].get("why")): bad.append("%s does not say in both languages why %s cannot go together" % [id,pair])
				if not both.is_empty() and not (plain[first]["do"]+plain[second]["do"]).all(func(part): return both[0]["do"].any(func(each): return each["do"]==part["do"] and each.get("action")==part.get("action") and each.get("target")==part.get("target"))): bad.append("%s answer %s leaves out a part" % [id,pair])
	return bad

static func _both(entry) -> bool:
	return entry is Dictionary and str(entry.get("en","")).length()>3 and str(entry.get("es","")).length()>3 and entry.es!=entry.en

static func _empty_ok(message: String) -> Dictionary:
	return {"ok":message.is_empty(),"text":message}

static func _apply(model, d: Dictionary) -> Dictionary:
	# A decision taken late (#1662) can name an order or a machine that is not there.
	if int(d.get("order",-1))>=model.s.jobs.size() or int(d.get("station",-1))>=model.s.stations.size(): return {"ok":false,"text":""}
	match str(d["do"]):
		"report":
			var reported: String=Safety.report(model,int(d.worker),int(d.station),str(d.hazard),str(d.note),"concern",false)
			return {"ok":reported.contains("reported"),"text":reported}
		"stop_work":
			var stopped: String=Safety.stop_work(model,int(d.worker),int(d.station),str(d.hazard),str(d.note))
			return {"ok":stopped.contains("stopped"),"text":stopped}
		"act":
			if d.has("supplier"): model.choose_supplier(int(d.target),int(d.supplier))
			return Delegation.act(model,str(d.role),str(d.action),int(d.get("target",-1)),int(d.get("minutes",0)),str(d.get("beyond","")))
		"tell_beyond": # #1591: nothing to tell is no fault
			Delegation.tell(model,str(d.who))
			return _empty_ok("")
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
			var sampled: String=model.record_lot_sample(int(d.lot),int(d.get("checked",1)),int(d.get("failed",0)),str(d.note))
			return {"ok":sampled.contains(" %d of %d failed" % [int(d.get("failed",0)),int(d.get("checked",1))]),"text":sampled}
		"release_lot":
			var released: String=model.set_material_lot_hold(int(d.lot),false)
			return {"ok":released.contains("released"),"text":released}
		"extra_collection":
			var booked: String=Shipping.book_extra_pickup(model)
			return {"ok":booked.begins_with("Extra collection booked"),"text":booked}
		"supplier_order":
			var ordered: String=model.buy_material(int(d.material),int(d.supplier))
			return {"ok":ordered.contains("Arrival"),"text":ordered}
		"teach_begin":
			if not _stand_by(model,d.get("free",[])): return {"ok":false,"text":"Choose an available learner."}
			var begun: String=Teaching.begin(model,int(d.learner))
			return {"ok":begun.contains("practice"),"text":begun}
		"teach_step": return Teaching.step(model,int(d.learner),str(d.step))
		"sign_off":
			var practised: bool=int(model.s.workers[int(d.learner)].get("practice",{}).get("remaining",1))==0
			if practised and not _stand_by(model,d.get("free",[])): return {"ok":false,"text":"The learner must be available for sign-off."}
			var signed: String=model.sign_off_worker(int(d.learner),int(d.mentor))
			return {"ok":signed.contains("signed off"),"text":signed}
		"review_quality":
			if _setup_checked(model): return {"ok":true,"text":""}
			var reviewed: String=model.review_quality_hold()
			return {"ok":reviewed.begins_with("Review started"),"text":reviewed}
		"train":
			var trained: String=model.train(int(d.worker))
			return {"ok":trained.begins_with("Training started"),"text":trained}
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
		"promise":
			var promised: String=Wellbeing.retention_talk(model,int(d.worker),str(d.commitment))
			return {"ok":model.s.workers[int(d.worker)].wellbeing.get("notice",{}).has("commitment"),"text":promised}
		"agree_leave":
			# A request made ahead of its shift, answered yes; the reason stays private.
			model.s.workers[int(d.worker)].wellbeing.request={"shift":int(model.s.business.shift)+1,"text":"a private matter","start":int(d.start),"end":int(d.end),"status":"pending"}
			return _apply(model,{"do":"answer_leave","worker":d.worker,"approve":true})
		"answer_leave":
			var answered: String=Wellbeing.respond_request(model,int(d.worker),bool(d.approve))
			return {"ok":answered.begins_with("Approved" if d.approve else "Declined"),"text":answered}
		"cancel_leave":
			# Taking back agreed time off breaks the agreement; without any at that minute there is nothing to take back.
			if not _away(model,int(d.worker),int(d.minute)): return _empty_ok("")
			model.s.workers[int(d.worker)].erase("personal_leave")
			return Talk.follow_through(model,int(d.worker),false)
		"follow_through":
			# An agreement counts as kept only if there was one, and nothing broke it before.
			if d.kept and not model.s.workers[int(d.worker)].has("personal_leave"): return _empty_ok("")
			Talk.follow_through(model,int(d.worker),bool(d.kept))
			return _empty_ok("")
		"service_idle":
			# A running machine is serviced between batches: until then the request waits, without filling the audit.
			var machine: Dictionary=model.s.stations[int(d.station)]
			# `free`: no new batch goes to the machine until the service has started.
			if d.get("free",false) and not machine.get("broken",false): machine.trial_outage_until=int(model.s.minute)+2
			if int(machine.get("service_left",0))>0 or int(machine.busy)>=0 or not (machine.get("broken",false) or d.get("free",false) or model.station_available(machine)): return {"ok":false,"text":"Wait until the station is idle."}
			if machine.get("broken",false) and int(model.s.supply.get("spares",0))<=0: return {"ok":false,"text":"Order a spare part from Materials and purchasing."}
			machine.erase("trial_outage_until")
			return Delegation.act(model,str(d.role),"service",int(d.station))
		"hand_over": return _hand_over(model,int(d.from),int(d.to),bool(d.tell))
		"order_spare":
			var spare: String=model.buy_spare()
			return {"ok":spare.contains("Arrival"),"text":spare}
		"place_machine":
			var placed: String=model.place(int(d.kind),Vector2i(int(d.cell[0]),int(d.cell[1])))
			return {"ok":placed.begins_with("Layout updated"),"text":placed}
		"upgrade":
			if not _clear_machine(model,d): return {"ok":false,"text":"Wait until the machine is idle and available."}
			var upgraded: String=model.upgrade_equipment(int(d.station))
			return {"ok":upgraded.contains("commissioning"),"text":upgraded}
		"emergency_loan":
			# With `below`, the general manager signs only once the account is under that amount.
			if float(model.s.cash)>=float(d.get("below",model.BRIDGE_RESERVE)): return {"ok":false,"text":""}
			var lent: String=model.request_bridge_funding()
			return {"ok":lent.begins_with("Received"),"text":lent}
		"hold_lot":
			model.ensure_material_lots()
			if model.s.supply.lots[int(d.lot)].get("held",false): return {"ok":true,"text":""}
			var kept: String=model.set_material_lot_hold(int(d.lot),true)
			return {"ok":kept.contains("placed on hold"),"text":kept}
		"scrap_lot":
			var scrapped: String=model.scrap_held_stock(int(d.lot))
			return {"ok":scrapped.begins_with("Scrapped"),"text":scrapped}
		"return_lot":
			var sent: String=model.return_held_stock(int(d.lot))
			return {"ok":sent.begins_with("Returned"),"text":sent}
		"read_meter": return _empty_ok(Projects.open(model,"pdca","Meter reading","Jules",{"watt_hours":roundi(EnvRollup.totals(model).energy_kwh*1000.0)}))
		"speak_up":
			# Only a person who feels safe to say so tells anyone (#106), and only what nobody has reported yet.
			if Safety.reports(model.s).any(func(entry): return int(entry.station)==int(d.station)) or not Talk.will_raise_problem(model,int(d.worker)): return {"ok":false,"text":""}
			return _apply(model,d.merged({"do":"make_safe"},true))
		"check_fix":
			# The next shift looks at the repaired machine. A repair lasts only if the people who release machines own the rule.
			var fixed: Array=Safety.reports(model.s).filter(func(entry): return entry.has("restart") and not entry.has("verified"))
			if fixed.is_empty(): return {"ok":false,"text":""}
			var looked: String=Safety.verify_report(model,int(fixed.back().id),int(d.worker),_on_file(model,"Jules")>0,str(d.note))
			return {"ok":looked.begins_with("Correction held"),"text":looked}
		"repair":
			# Only for a machine that is down; without a part nothing is tried, so waiting for one does not fill the audit.
			var down: Dictionary=model.s.stations[int(d.station)]
			# With `watch` someone stands ready for a breakdown that may never come, and says nothing if it does not.
			var watch: bool=d.get("watch",false)
			if not down.get("broken",false) or int(down.get("service_left",0))>0: return {"ok":not watch,"text":""}
			if int(model.s.supply.get("spares",0))<=0: return {"ok":false,"text":"" if watch else "Order a spare part from Materials and purchasing."}
			return Delegation.act(model,"floor","service",int(d.station))
		"hold_assembly":
			if bool(model.s.get("quality_hold",false))==bool(d.held): return {"ok":true,"text":""}
			if d.get("reviewed",false) and not _setup_checked(model): return {"ok":false,"text":"Finish the quality review before lifting the hold."}
			if int(model.s.get("quality_review_due",0))>int(model.s.minute): return {"ok":false,"text":"Finish the quality review before lifting the hold."}
			return Delegation.act(model,"quality","quality_hold")
		"coach_setup":
			if not _stand_by(model,d.get("free",[])): return {"ok":false,"text":"Coaching needs an available Assembly worker."}
			var coached: String=model.coach_setup()
			return {"ok":coached.contains("is coaching"),"text":coached}
		"walk_find":
			# Someone who goes to look finds the hazard, unless it has been told already.
			if Safety.reports(model.s).any(func(r): return int(r.station)==int(d.station)): return {"ok":false,"text":""}
			return _apply(model,d.merged({"do":"make_safe"},true))
		"stand_in_fix":
			# Whoever leads the floor now checks the machine and restarts it. With nobody named it waits, until the manager names someone.
			if not Safety.reports(model.s).any(func(r): return not r.has("restart")): return {"ok":false,"text":""}
			if Delegation.acting(model,"floor").is_empty() and d.has("name"): Delegation.appoint(model,"floor",1,int(d.name),80)
			var cover: Dictionary=Delegation.acting(model,"floor")
			return {"ok":false,"text":""} if cover.is_empty() else _apply(model,d.merged({"do":"lead_fix","worker":int(cover.index)},true))
		"sort_lot":
			# Every part and sheet of a held lot is measured: what passes is released, sheets still on the shelf are scrapped.
			var lot: Dictionary=model.s.supply.lots[int(d.lot)]
			if not lot.get("held",false): return {"ok":false,"text":""}
			model.record_lot_sample(int(d.lot),int(lot.received),0,str(d.note))
			model.scrap_held_stock(int(d.lot))
			return _apply(model,{"do":"release_lot","lot":d.lot})
		"measure_batches":
			# As sort_lot, but the named order holds the thin parts: unless it has left, its batch is scrapped and made again.
			var doubtful: Dictionary=model.s.supply.lots[int(d.lot)]
			if not doubtful.get("held",false): return {"ok":false,"text":""}
			if int(model.s.jobs[int(d.order)].finished)<0 and not model.remake_held_batch(int(d.order)).begins_with("Held batch scrapped"): return {"ok":false,"text":""}
			return _apply(model,d.merged({"do":"sort_lot"},true))

		"release_passed":
			# Whoever finds a held lot whose record shows no failure releases it: a record is all they can go by.
			var found: Dictionary=model.s.supply.lots[int(d.lot)]
			if not found.get("held",false) or int(found.get("sample_review",{}).get("failures",1))>0: return {"ok":false,"text":""}
			return _apply(model,{"do":"release_lot","lot":d.lot})
		"customer_checks":
			if not _sent_unmeasured(model,model.s.jobs[int(d.order)]): return {"ok":false,"text":""}
			return _apply(model,{"do":"return_order","order":d.order})
		"warn_customers":
			for job in _lot_orders(model): if not _told(job,MEASURING): model.trace_order(job,MEASURING)
			return {"ok":true,"text":""}
		"clear_area":
			# Someone qualified at the machine signs off the controls after the scenario's own incident.
			var cleared: String=model.close_safety_incident(int(d.incident),str(d.note))
			return {"ok":cleared.contains("verified controls"),"text":cleared}
		"tell_customer":
			model.trace_order(model.s.jobs[int(d.order)],PROMISED if d.on_time else WARNED)
			return {"ok":true,"text":""}
		"care_round":
			# A standing routine, tried every minute of its `wait`: within the spending limit, the floor lead keeps a spare part in
			# the store and looks after each idle machine worn past `wear` and each broken one. A refusal stands until the next shift.
			var lead: Dictionary=model.s.get(Delegation.KEY,{}).get("roles",{}).get("floor",{})
			if not lead.is_empty() and int(model.s.supply.spares)==0 and int(model.s.supply.get("spare_due",0))==0:
				Delegation.reset_spend(model,lead)
				if int(lead.spent)+model.SPARE_COST<=int(lead.limit) and model.buy_spare().contains("Arrival"): lead.spent=int(lead.spent)+model.SPARE_COST
			for index in model.s.stations.size():
				var worn: Dictionary=model.s.stations[index]
				var broken: bool=worn.get("broken",false)
				if int(worn.get("service_left",0))>0 or (broken and int(model.s.supply.spares)==0): continue
				if not broken and (int(worn.get("wear",0))<int(d.wear) or not model.station_available(worn)): continue
				if model.s.get(Delegation.KEY,{}).get("audit",[]).any(func(a): return a.action=="service" and a.result=="refused" and int(a.minute)>=model.shift_start()): break
				Delegation.act(model,"floor","service",index)
			return {"ok":false,"text":""}
		"learn":
			# Tried every minute of its `wait`: courses between jobs until the process is learned, then a goal that records the first
			# finished operations. Somebody who already has that goal changes nothing, and nothing is said.
			if int(d.kind) not in model.s.workers[int(d.worker)].skills: model.train(int(d.worker))
			return {"ok":People.start_development_goal(model,int(d.worker),int(d.kind)).contains("set a goal"),"text":""}
		"away":
			# Someone is away for reasons of their own, and nothing is held against them. With `free` the batch in hand is finished first,
			# so that nobody who leaves for good takes it along.
			if d.get("free",false) and not _stand_by(model,[d.worker]): return {"ok":false,"text":""}
			model.s.workers[int(d.worker)].get_or_add("incident_absences",[]).append([int(d.start),int(d.end)])
			return _empty_ok("")
		"invest": return _empty_ok(Strategy.apply(model,str(d.option)))
		"revise_target":
			var moved: String=Board.commit(model,int(d.quarter),int(d.revenue),int(d.on_time_percent),true)
			return {"ok":moved.contains("target revised"),"text":moved}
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
		"customer_dates":
			# Sales has agreed new due minutes with the customers named.
			model.set_due_dates(model.s.jobs.map(func(job): return int(d.dues.get(str(job.id),job.due))))
			return _empty_ok("")
		"note": return _empty_ok(Projects.link(model,0,"measure","%s=%d" % [d.key,int(d.value)]))
		"sides": return _empty_ok(Projects.link(model,model.s[Projects.KEY].size()-1,"measure","sides="+",".join(d.by.map(func(step): return str(int(step)))))) # a step for each of the four, in the record opened last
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
			# The batch in hand is finished; then nothing new starts here for this long. With "clear" everybody keeps away at once,
			# also the person who is bringing the next batch.
			var paused: Dictionary=model.s.stations[int(d.station)]
			paused.trial_outage_until=int(model.s.minute)+int(d.minutes)
			if d.get("clear",false): paused.outages=[[int(model.s.minute),paused.trial_outage_until]]
			elif int(d.minutes)==0: paused.erase("outages")
			return _empty_ok("")
		"try_on_copy":
			# Nothing on the running floor changes; the two figures are for the choice's own `after` text.
			return {"ok":true,"text":"","shown":{"trial_now":_tomorrow_with(model,[]),"trial_new":_tomorrow_with(model,d.change,int(d.get("cap",0)))}}
		"move_machine":
			if not _clear_machine(model,d): return {"ok":false,"text":"Wait until this station is idle before relocating it."}
			var moved_to: String=model.place(int(model.s.stations[int(d.station)].kind),Vector2i(int(d.cell[0]),int(d.cell[1])),int(d.station))
			return {"ok":moved_to.begins_with("Layout updated"),"text":moved_to}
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
		"tell_customers":
			# About a fault: everyone who already has such an order, or only the one named. About a delay: everyone still waiting for today's.
			if d.has("order"): model.trace_order(model.s.jobs[int(d.order)],CALLS[d.about])
			else: for job in (_doors_out(model) if d.about=="door" else model.s.jobs.filter(func(j): return j.status!="Delivered")): model.trace_order(job,CALLS[d.about])
			return _empty_ok("")
		"agree_terms":
			# Standing terms, and the first order under them for the next shift.
			var agreed: String=ServiceAgreement.propose(model,int(d.customer),int(d.lead),int(model.BID_CUSTOMERS[int(d.customer)].term),int(d.percent))
			if not agreed.contains(" accepts: "): return {"ok":false,"text":agreed}
			if d.get("estimate",false): return _apply(model,{"do":"book_quote","index":d.customer}) # the estimate stays with the order (#477)
			return _apply(model,{"do":"take_order","customer":d.customer})
		"discount":
			var cheaper: Dictionary=model.s.jobs[int(d.order)]
			if cheaper.status=="Delivered": return {"ok":false,"text":"This order has already been billed."}
			cheaper.price=roundi(int(cheaper.price)*(100-int(d.percent))/100.0)
			return _empty_ok("")
		"custom_orders":
			model.s.business.contract="Custom"
			return _empty_ok("")
		"supplier_trouble": return _empty_ok(Supplier.configure(model,d.profiles)) # from now on; a load already on the road is not touched
		"supplier_terms":
			var offered: Dictionary=Supplier.negotiate(model,int(d.supplier),int(d.percent),int(d.lead),int(d.lots))
			return {"ok":offered.get("outcome","")=="accept","text":str(offered.get("error",offered.get("outcome","")))}
		"pay":
			# Money that leaves (or, below 0, comes back) for something the floor does not buy itself.
			if float(model.s.cash)<float(d.amount): return {"ok":false,"text":"Insufficient cash for this payment."}
			model.spend(int(d.amount),"upkeep")
			return _empty_ok("")
		"hidden_work":
			# The ordered batch turns out to be harder than anything the standard times know (#477).
			for job in model.s.jobs: if job.has("quote"): job.merge({"spec":2,"route":[0,1,2],"route_index":0,"operation_minutes":d.minutes.map(func(each): return int(each))},true)
			model.s.cap=maxi(model.s.cap,model.s.jobs.size()) # it goes onto the floor beside the regular orders, not after them
			return _empty_ok("")
		"aisle":
			Zones.set_rule(model.s.site,Vector2i(int(d.tile[0]),int(d.tile[1])),str(d.direction),1)
			return _empty_ok("")
		"stand_still":
			for worker in model.s.workers: worker.get_or_add("incident_absences",[]).append([int(model.s.minute)+1,int(model.s.minute)+1+int(d.minutes)])
			return _empty_ok("")
		"batch_minutes":
			# Writing everything down twice makes each batch take longer at every machine; 0 ends it (#475). `station` names one machine
			# alone, and with `each` the minutes count once for every person who does not use the new way (#1602).
			var longer: int=int(d.minutes)*(3-int(measures()["with_new"].call(model)) if d.get("each",false) else 1)
			for machine in model.s.stations if not d.has("station") else [model.s.stations[int(d.station)]]:
				machine.erase("control_minutes")
				if longer>0: machine.control_minutes=longer
			return _empty_ok("")
		"release_cap": return _empty_ok(model.set_wip_cap(int(d.cap)))
		"dispatch_rule": return _empty_ok(model.set_dispatch_policy(str(d.policy)))
		"huddle": return Huddle.hold(model,d.participants.map(func(p): return int(p)),Huddle.keys(Huddle.board(model)),int(d.minutes),bool(d.listen))
	return {"ok":false,"text":"Unknown decision."}

## The shift handover (#110): the outgoing lead tells every open fact or none of them, and the next lead takes over.
static func _hand_over(model, from: int, to: int, tell: bool) -> Dictionary:
	var written: Dictionary=Handover.create(model,from,Handover.facts(model).map(func(f): return f.key) if tell else [])
	return Handover.take_over(model,int(written.record.id),to) if written.ok else written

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

## A value per person or machine joins the day's own; any other replaces it.
static func with_carried(setup: Dictionary, carried: Dictionary) -> Dictionary:
	var joined: Dictionary=setup.duplicate(true)
	for key in carried:
		if carried[key] is Dictionary: joined[key]=joined.get(key,{}).merged(carried[key],true)
		elif key=="dues_by": joined[key]=int(joined.get(key,0))+int(carried[key]) # two reasons for other dates add up
		elif key=="events": joined[key]=joined.get(key,[])+carried[key]
		else: joined[key]=carried[key]
	return joined

static func _setup(model, setup: Dictionary) -> void:
	model.start_business(int(setup.business),int(setup.get("difficulty",1)))
	model.s.business.authored_day=true
	if setup.has("cash"):
		model.s.cash=float(setup.cash)
		model.s.finance.opening_cash=model.s.cash
		Ledger.open(model.s)
		model.declare_opening_stock()
		model.begin_shift_finances()
	if setup.has("sheets"):
		# The day opens with this much sheet metal, at list price, instead of the shop's usual shelf.
		model.s.supply.stock[0]=int(setup.sheets)
		model.s.supply.received[0]=int(setup.sheets)
		Ledger.open(model.s)
		model.declare_opening_stock()
		model.begin_shift_finances()
	if setup.has("cap"): model.set_wip_cap(int(setup.cap))
	if setup.has("job_minutes"): for station in model.s.stations: station.process_minutes=int(setup.job_minutes)
	for appointment in setup.get("appoint",[]):
		Delegation.appoint(model,str(appointment.role),int(appointment.holder),int(appointment.backup),int(appointment.limit))
	if setup.has("lead"): model.s.business.lead=int(setup.lead)
	model.s.supply.spares=int(setup.get("spares",1))
	for index in setup.get("broken",[]): model.s.stations[int(index)].broken=true
	for given in setup.get("notices",[]):
		Wellbeing.ensure(model)
		model.s.workers[int(given.worker)].wellbeing.notice={"given_shift":1,"leave_shift":int(given.leave_shift),"cause":str(given.cause)}
	for index in setup.get("wear",{}): model.s.stations[int(index)].wear=int(setup.wear[index])
	for index in setup.get("voice",{}): Talk.trust_map(model)[index]=Talk.state_for(model,int(index)).merged({"voice":int(setup.voice[index])},true)
	for index in setup.get("cells",{}): model.s.stations[int(index)].cell=setup.cells[index].map(func(at): return int(at))
	for index in setup.get("complex",[]): model.s.jobs[int(index)].spec=2
	if setup.has("dues"): model.set_due_dates(setup.dues.map(func(due): return int(due)+int(setup.get("dues_by",0))))
	for index in setup.get("skills",{}): for kind in setup.skills[index]: if int(kind) not in model.s.workers[int(index)].skills: model.s.workers[int(index)].skills.append(int(kind))
	if setup.get("scrap_opening",false):
		model.ensure_material_lots()
		model.set_material_lot_hold(0,true)
		model.scrap_held_stock(0)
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

## The scenario floor a role's day opens on, or null when the setup describes an ordinary business.
static func _case(setup: Dictionary):
	if setup.has("scenario"): return Scenario.parse(JSON.stringify(setup.scenario)).get("model") # a site of the day's own (#466)
	if setup.get("case","")!="two_loads_one_dock": return null
	return Scenario.parse(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json")).model

## Plays one role's day on a fresh model. A player decision outside `may` is escalated, not performed; a decision
## marked "by" another role is that role's scripted answer to the player (it is how choices reach other roles).
## Returns {} for an unknown role.
static func run(id: String, spanish: bool=false) -> Dictionary:
	var role: Dictionary=roles().get(id,{})
	if role.is_empty(): return {}
	var model=_case(role.setup)
	if model!=null:
		if role.setup.get("pause_release",false): model.s.release_paused=true
	else:
		model=Model.new()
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
## In a career (#540) `carried` changes how the day opens: what the player did in an earlier job.
## Against a clock (#1662) `late` holds the minutes each decision waited; the day went on meanwhile. Its entry for the decision not yet
## taken shows the day after that wait.
static func play(id: String, picks: Array, spanish: bool=false, carried: Dictionary={}, version: int=0, late: Array=[]) -> Dictionary:
	var role: Dictionary=entry_for(id)
	if not role.has("moments"): return {}
	followed(varied(role,version),picks)
	var model=_case(role.play.setup)
	if model==null:
		model=Model.new()
		_setup(model,with_carried(role.play.setup,carried))
	var station: int=int(role.play.get("station",-1))
	var log: Array[String]=[]
	var marks: Array[int]=[] # for each pick, how many lines the log held before it
	var watched: bool=role.play.has("hazard_at") or role.get("play_goals",[]).any(func(goal): return goal.fact=="unexposed") # the day's danger is there before anybody reports it (#1633)
	var next: int=0
	var exposed: int=0
	var held: int=0
	var told_at_once: int=0
	var checked: int=0 # questions so far that asked what somebody knew, had done or needed (#1618): `checks` of an option
	var low_cash: float=float(model.s.cash)
	var bare: Array[String]=[] # refusals told only by the simulation's own line; a day should tell them itself
	var refusals: Array[String]=[] # every decision the simulation refused at once, told or not
	var fault: Dictionary=report_fault(id,role,version)
	var reports: Array=[] # for each decision reached, what the failed report said and what was true
	var due: Array=role.play.get("events",[])+carried.get("events",[]) # what others do whatever the player picks; later parts of a pick join them
	for minute in range(int(role.play.length)+1):
		due=_happen(model,role,due,minute,log,bare,spanish)
		while next<role.moments.size() and int(role.moments[next].at)+waited(role,late,next)==minute:
			if not fault.is_empty(): reports.append(_report_row(model,fault,reports))
			if next>=picks.size():
				var window: Dictionary=view(model,id,spanish,true)
				var sources: Array=window.sees.filter(func(row): return row.id in checkable(id,role)).map(func(row): return row.merged({"source":text(_file(REPORTS).facts[row.id].source,spanish)}))
				for row in window.sees: if row.id==fault.get("fact",""): row.value=reports.back().shown # the page does not say so
				return {"done":false,"moment":next,"prompt":say(role.moments[next].prompt,role.moments[next].get("also",[]),measured(model,role).merged({"checked":checked}),spanish),"minute":minute,
					"options":role.moments[next].options.map(func(o): return text(o.text,spanish)),"log":log,"marks":marks,"view":window,"sources":sources,"valid":model.validate_state()}
			marks.append(log.size())
			var option: Dictionary=role.moments[next].options[int(picks[next])]
			checked+=int(option.get("checks",false)) # a question that leads nowhere was asked all the same
			if option.has("when") and int(measured(model,role).get(option.when.fact,0))<int(option.when.at_least):
				log.append(say(option["else"],[],measured(model,role),spanish)) # being told no is part of the day
				next+=1
				continue
			var refused: Array[String]=[]
			var instead: Dictionary={}
			var shown: Dictionary={} # figures a decision worked out on copies, for its own `after` text
			for d in option.get("do",[]):
				if d.has("in"):
					due.append(d.merged({"at":minute+int(d["in"])}))
					continue
				if not _holds(model,d): continue
				var result: Dictionary=_apply(model,d)
				shown.merge(result.get("shown",{}),true)
				if result.ok: continue
				refusals.append(str(result.text))
				if d.get("told",false): continue # the option's own text says it was refused
				if d.has("else"): instead=d["else"]
				elif not str(result.text).is_empty(): refused.append(str(result.text))
			if instead.is_empty(): log.append(say(option.after,option.get("also",[]),measured(model,role).merged(shown),spanish)) # read after the decision, so it shows what it did
			else: log.append(say(instead,[],measured(model,role),spanish)) # `after` would tell what did not happen
			log.append_array(refused)
			bare.append_array(refused)
			if next==0 and not Safety.reports(model.s).is_empty(): told_at_once=1
			next+=1
		if minute<int(role.play.length):
			var open: Array=Safety.reports(model.s).filter(func(r): return int(r.station)==station)
			if station>=0 and minute>=int(role.play.get("hazard_at",0)) and not open.any(func(r): return r.has("restart")):
				var worker: int=int(model.s.stations[station].busy)
				if open.any(func(r): return r.stopped): held+=1
				elif worker>=0 and model.s.workers[worker].task=="Processing" and HarmCheck.works(model,model.s.workers[worker]):
					exposed+=1
					if watched and open.is_empty(): HarmCheck.note(model,worker,"exposed",station) # a reported danger is counted by the floor itself
			if bool(role.play.get("bench_search",false)): _search_slows_bench(model)
			model.tick()
			low_cash=minf(low_cash,float(model.s.cash))
			if bool(role.play.get("overnight",false)) and model.shift_ended(): model.next_business_shift()
	var restarts: int=Safety.reports(model.s).filter(func(r): return r.has("restart")).size()
	var counts: Dictionary={"exposed_minutes":exposed,"held_minutes":held,"on_time":model.on_time(),"restarts":restarts,
		"told_at_once":told_at_once,"unexposed":int(exposed==0),"fixed":int(restarts>0),"fixed_properly":int(restarts>0 and refusals.is_empty()),"low_cash":floori(low_cash)}
	counts.merge(measured(model,role),true)
	counts["checked"]=checked
	var waiting: Array=role.play_goals.filter(func(g): return g.has("later")).map(func(g): return g.fact)
	var debrief: String=say(role.play_debrief,role.get("play_also",[]),counts,spanish)
	var doubt: Dictionary={} if fault.is_empty() else fault.merged({"rows":reports,"source":text(_file(REPORTS).facts[fault.fact].source,spanish),"label":text(role.play.get("view",role).get("labels",role.labels).get(fault.fact,fault.fact),spanish)})
	# #1612: the ways a quick fix came back. One that was not taken tells how it was avoided.
	var loops: Array=role.play.get("loops",[]).map(func(l): return {"title":text(l.title,spanish),"closed":l["if"].all(func(line): return _in_range(line,int(counts.get(line.fact,0)))),
		"steps":l.steps.map(func(step): return text(step,spanish)),"cut":text(l.cut,spanish)})
	return {"done":true,"harm":harmed(model,role,spanish),"doubt":doubt,"loops":loops,"counts":counts,"debrief_now":say(role.play_debrief,role.get("play_also",[]).filter(func(line): return line.fact not in waiting),counts,spanish),
		"later":say("",role.get("play_also",[]).filter(func(line): return line.fact in waiting),counts,spanish).strip_edges(),
		"asked":asked(role,picks),"reasons":role.get("play_reasons",[]).map(func(r): return {"text":text(r.text,spanish),"met":sound(r,picks)}),"log":log,"marks":marks,"bare":bare,"refusals":refusals,"debrief":debrief,"view":view(model,id,spanish,true),"valid":model.validate_state(),
		"goals":role.play_goals.map(func(g): return {"text":text(g.text,spanish),"met":int(counts.get(g.fact,0))>=int(g.at_least),"later":text(g.get("later",""),spanish)}),
		"tradeoffs":role.get("play_tradeoffs",role.tradeoffs).map(func(t): return {"choice":text(t.choice,spanish),"gain":text(t.gain,spanish),"cost":text(t.cost,spanish)})}

## The most minutes a decision can wait: until the one before the next decision, or until the day ends.
static func longest_wait(role: Dictionary, moment: int) -> int:
	return maxi(0,(int(role.moments[moment+1].at)-1 if moment+1<role.moments.size() else int(role.play.length))-int(role.moments[moment].at))

static func waited(role: Dictionary, late: Array, moment: int) -> int:
	return clampi(int(late[moment]),0,longest_wait(role,moment)) if moment<late.size() else 0

## #1633: who paid for this day, whatever its goals say. What only the day's own text tells stands in the data: `play_harm`.
static func harmed(model, role: Dictionary, spanish: bool) -> Array:
	return role.get("play_harm",[]).filter(func(row): return _holds(model,row)).map(func(row): return {"who":row.who,"kind":"hurt","text":text(row.text,spanish)})+HarmCheck.found(model)

## What the first picks of `compare.base` (pay nothing, change nothing) would have meant for the same day: the money these picks cost
## more and the minutes they saved, on this day and, where the day names one, on an ordinary day (#1585, #1835). Every figure is played.
static func compared(id: String, picks: Array) -> Array:
	var role: Dictionary=entry_for(id)
	var rule: Dictionary=role.get("play",{}).get("compare",{})
	if rule.is_empty(): return []
	var base: Array=rule.base.map(func(pick): return int(pick))+picks.slice(rule.base.size())
	return ([{}]+([rule.ordinary] if rule.has("ordinary") else [])).map(func(changes):
		var with: Dictionary=play(id,picks,false,changes).counts
		var without: Dictionary=play(id,base,false,changes).counts
		return {"cost":int(with.spent)-int(without.spent),"saved":int(without[rule.measure])-int(with[rule.measure])})

## #1595: what asking somebody above cost on this day. An option names whether the answer was the player's own to give ("own"); the
## minutes are those the work waited, or, where nothing waited, those the talk took. Raising a danger is never listed (see problems).
static func asked(role: Dictionary, picks: Array) -> Array:
	var out: Array=[]
	for index in picks.size():
		var option: Dictionary=role.moments[index].options[int(picks[index])]
		if not option.has("asks"): continue
		var waited: int=option.get("do",[]).reduce(func(most,d): return maxi(most,int(d.get("in",0))),0)
		out.append({"decision":index+1,"own":bool(option.asks.own),"waited":waited,"minutes":waited if waited>0 else int(option.asks.minutes)})
	return out

## #1566: whether the choices show this piece of sound reasoning. It sees the choices alone and never what came of them, so luck
## cannot change it.
static func sound(reason: Dictionary, picks: Array) -> bool:
	return int(picks[int(reason.moment)]) in reason.options.map(func(option): return int(option))

## Minutes spent looking for things at the bench are part of every Assembly job, as they are in a routed workplace.
static func _search_slows_bench(model) -> void:
	for station in model.s.stations.filter(func(st): return int(st.kind)==model.ASSEMBLY):
		station.erase("control_minutes")
		if Kaizen.search(model)>0: station.control_minutes=mini(60,Kaizen.search(model))

## Carries out what falls due this minute. What the floor refuses is tried again for `wait` minutes; after that its `else` text,
## or the reason, is told. Returns what is still to come.
static func _happen(model, role: Dictionary, due: Array, minute: int, log: Array[String], bare: Array[String], spanish: bool) -> Array:
	var later: Array=due.filter(func(d): return int(d.at)>minute)
	for d in due.filter(func(entry): return int(entry.at)==minute):
		if not _holds(model,d): continue
		var result: Dictionary=_apply(model,d)
		if result.ok:
			if d.has("after"): log.append(say(d.after,d.get("also",[]),measured(model,role),spanish))
		elif int(d.get("wait",0))>0: later.append(d.merged({"at":minute+1,"wait":int(d.wait)-1},true))
		elif d.has("else"): log.append(say(d["else"],[],measured(model,role),spanish))
		elif not d.get("told",false) and not str(result.text).is_empty():
			log.append(str(result.text))
			bare.append(str(result.text))
	return later
