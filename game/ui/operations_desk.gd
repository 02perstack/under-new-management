extends "res://game/ui/desk_page.gd"
## The safety, quality, maintenance and continuity models in the game, on the
## SAFETY AND QUALITY DESK clipboard (Game menu id 16, the Safety button's report and the machine
## drawer). Every page is report text plus focusable link buttons, so it works by mouse and keyboard.
## Pages are built once per click; nothing here runs per frame.
##
##   MF-026 MF-028  REPORTS: raise a concern or near miss at the selected machine with or without
##                  stop-work; follow escalation; assign an investigation owner and evidence check, record
##                  the corrective action and evidence, authorise restart, verify on the next shift.
##   MF-024 MF-025  HAZARDS AND EGRESS: hazard areas at a machine, design or workflow controls with cost,
##                  a same-orders comparison of each control, named preflight warnings, floor items that
##                  stop a machine until moved, and a marked emergency route.
##   MF-023         TRAFFIC: a pedestrian/vehicle exposure study of the next hour with named crossings.
##   MF-015 HF-27   QUALITY GATES: gauges and calibration, orders sampled at a gate, pass or fail with
##                  evidence, the nonconformance with its genealogy, containment, dispositions, correction,
##                  prevention verified on a later shift and the effect on customer promises.
##   MF-016         MAINTENANCE: work orders, planned service, restart checks and restart, the policy and
##                  a planned-against-breakdown comparison on the same orders.
##   MF-040         CONTINUITY: schedule a systems, utilities, transport or supplier disruption with a
##                  response, compare the three responses, and record recovery with the integrity check.

const Safety=preload("res://game/sim/safety_incidents.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const SafetyWork=preload("res://game/sim/safety_work.gd")
const SafetyBasis=preload("res://game/sim/safety_basis.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const QualityGates=preload("res://game/sim/quality_gates.gd")
const SectorFloor=preload("res://game/sim/environment_pack.gd")
const ControlPlan=preload("res://game/sim/control_plan.gd")
const QualityCosts=preload("res://game/sim/quality_costs.gd")
const ProcessAudit=preload("res://game/sim/process_audit.gd")
const PokaYoke=preload("res://game/sim/poka_yoke.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Outage=preload("res://game/sim/utility_interruption.gd")
const NameAfter=preload("res://game/sim/name_after_cases.gd")
const Kaizen=preload("res://game/sim/kaizen_event.gd")
const Gemba=preload("res://game/sim/gemba_walk.gd")
const Inherited=preload("res://game/sim/inherited_opening.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Trend=preload("res://game/sim/performance_trend.gd")
const Sites=preload("res://game/sim/site_market.gd")
const EnvRollup=preload("res://game/sim/environment_rollup.gd")
const EnergyWalk=preload("res://game/sim/energy_walk.gd")

const Bullwhip=preload("res://game/sim/bullwhip.gd")
const BullwhipChart=preload("res://game/ui/bullwhip_chart.gd")

const Status=preload("res://game/ui/status_vocabulary.gd")

const COMPARE_MINUTES=60
const HORIZON_SHIFTS=3
const POWER_DRILL_MINUTES=20
const STEP_NAMES={"verify_supply":"Verify supply","inspect_machines":"Inspect machines","energise":"Energise"}
const NOTES={
	"setup":"First piece measured within tolerance on the gate gauge.",
	"concern":"Seen on the floor during the shift.",
	"check":"Guard and access confirmed clear before restart.",
	"action":"Area cleared, guard refitted and the crew briefed.",
	"evidence":"Checked at the machine: the hazard is no longer present.",
	"held":"Checked on the next shift: the correction held.",
	"failed":"Checked on the next shift: the hazard came back.",
	"pass":"Measured within tolerance at the gate.",
	"fail":"Measured outside tolerance at the gate.",
	"rework":"Reworked to drawing after the failed test.",
	"scrap":"Scrapped: cannot be brought back to drawing.",
	"use_as_is":"Accepted as is by concession with the customer.",
	"sort":"Every piece inspected against its record.",
	"correct":"Fixture reset and first-off checked.",
	"audit_correct":"The skipped step is put back and shown to the crew.",
	"audit_prevent":"The step is added to the station's start-of-shift check.",
	"prevent":"Fixture check added to the setup sheet.",
	"adjust":"Fixture offset corrected after the signal.",
	"alarm_clear":"Offset corrected and the next parts measured in tolerance.",
}
const CRITICALITY_NAMES={"critical":"critical","standard":"standard","run_to_failure":"run to failure"}
const RESPONSE_NAMES={"manual_fallback":"Manual fallback","shift_work":"Shift the work","controlled_shutdown":"Controlled shutdown"}
const DISRUPTION_NAMES={"systems":"Systems outage","utilities":"Utilities loss","transport":"Transport disruption","supplier":"Key supplier loss"}

var report_kind: int=0
var report_hazard: int=0
var report_stop: bool=true
var area_kind: int=0
var disruption: int=0
var response: int=0
var bullwhip_pattern: String="alternating"
var bullwhip_policy: String="adaptive"
var wiring: Array=[]           ## machines picked for the next power circuit, in restart order
var safety_management_page=null
var safety_management:
	get:
		if safety_management_page==null: safety_management_page=load("res://game/ui/safety_management.gd").new(main)
		return safety_management_page
var go_and_see_page=null       ## #1597, #1611: floor visits, the standards check and what stayed unseen
var go_and_see:
	get:
		if go_and_see_page==null: go_and_see_page=load("res://game/ui/go_and_see.gd").new(main)
		return go_and_see_page
var crisis_page=null           ## #544: records outage, public questions and recovery
var crisis:
	get:
		if crisis_page==null: crisis_page=load("res://game/ui/public_crisis_page.gd").new(main)
		return crisis_page
var sensor_page=null           ## #1727: a temperature sensor that can drift, and three ways to check it
var sensor:
	get:
		if sensor_page==null: sensor_page=load("res://game/ui/sensor_page.gd").new(main)
		return sensor_page
var scrap_page=null           ## #1758: where scrap comes from and what else it could be
var scrap:
	get:
		if scrap_page==null: scrap_page=load("res://game/ui/scrap_page.gd").new(main)
		return scrap_page
var last_result: Array=[]      ## comparison lines shown once on the page that ran them

func s() -> Dictionary:
	return main.model.s

## A comparison run on this page is shown once, below the page.
func finish(lines: Array) -> void:
	if not last_result.is_empty():
		lines.append("")
		lines.append_array(last_result)
		last_result=[]
	super(lines)

func desk_title() -> String:
	return "SAFETY AND QUALITY DESK"

func back_links() -> void:
	if page!="desk": link(L.t("Safety and quality desk"),open_desk).set_meta("way_back",true)

func station_name(index: int) -> String:
	return L.dynamic(model().station_name(s().stations[index]))+Status.twin_number(model(),index) if index>=0 and index<s().stations.size() else L.t("no machine")

## The selected machine, else the first one.
func machine() -> int:
	if main.selected_station>=0 and main.selected_station<s().stations.size(): return main.selected_station
	return 0 if not s().stations.is_empty() else -1

## Steps to the next machine, so a page can be used for any machine without going back to the floor.
func machine_link(at: int, reopen: Callable) -> void:
	if s().stations.size()>1: link(L.f("Machine: %s (change)",station_name(at)),func():
		main.selected_station=(at+1)%s().stations.size()
		reopen.call())

## First person at work who passes `test` (selected worker first).
func person(test: Callable) -> int:
	var order: Array=[]
	if main.selected_worker>=0 and main.selected_worker<s().workers.size(): order.append(main.selected_worker)
	for index in s().workers.size():
		if index not in order: order.append(index)
	for index in order:
		if s().workers[index].has("departed"): continue
		if Safety.present(model(),index) and test.call(index): return index
	return -1

func anyone(_index: int) -> bool: return true

func note(key: String) -> String:
	return NOTES[key]

func stopped_machines() -> Array:
	var found: Array=[]
	for index in s().stations.size():
		if s().stations[index].has("holds"): found.append(index)
	return found

func hold_text(index: int) -> String:
	return L.f("%s · stopped by %s",[station_name(index),hold_causes(index)])

func hold_causes(index: int) -> String:
	var parts: Array=[]
	for key in s().stations[index].holds:
		parts.append({"report":L.t("safety report"),"obstruction":L.t("blocked access"),"maintenance":L.t("work order"),"utility":L.t("utility loss"),"sensor":L.t("its temperature sensor")}.get(key,key))
	return ", ".join(parts)

## Two machines can share a name; wiring must say which one.
func power_name(index: int) -> String:
	return station_name(index)

# ---------------------------------------------------------------- desk index

func summary() -> Dictionary:
	var reports: Array=Safety.reports(s())
	var gates: Dictionary=s().get(QualityGates.KEY,{})
	var orders: Array=s().get(Maintenance.KEY,{}).get("orders",[])
	return {"open_reports":reports.filter(func(record): return not record.has("verified")).size(),
		"stops":stopped_machines().size(),
		"broken":s().stations.filter(func(station): return station.get("broken",false)).size(),
		"areas":s().get(Hazards.KEY,{}).get("areas",[]).size(),
		"warnings":Hazards.preflight(model()).size(),
		"ncrs":gates.get("ncrs",[]).filter(func(ncr): return not ncr.get("verification",{}).get("held",false)).size(),
		"out_of_calibration":gates.get("gauges",[]).filter(func(entry): return not QualityGates.in_calibration(model(),entry)).size(),
		"sampled":s().jobs.filter(func(job): return job.has("gate_due")).size(),
		"work_orders":orders.filter(func(order): return order.state!="closed").size(),
		"disruptions":s().get(Maintenance.CONTINUITY,{}).get("events",[]).filter(func(event): return event.state in ["scheduled","active","ended"]).size()}

## SAFETY AND QUALITY DESK. operations_desk.gd:open_desk
func open_desk() -> void:
	begin("SAFETY AND QUALITY DESK","desk")
	var count: Dictionary=summary()
	var lines: Array=[L.f("SAFETY AND QUALITY DESK · minute %d",int(s().minute))]
	var groups: Dictionary={
		"safety":L.f("%d open safety report(s) · machines: %d broken, %d stopped for safety · %d hazard area(s) · %d preflight warning(s)",[count.open_reports,count.broken,count.stops,count.areas,count.warnings]),
		"quality":L.f("%d order(s) waiting at a gate · %d open nonconformance(s) · %d gauge(s) out of calibration",[count.sampled,count.ncrs,count.out_of_calibration]),
		"maintenance":L.f("%d open work order(s) · %d disruption(s) to follow",[count.work_orders,count.disruptions])}
	var viewing: String=Delegation.responsibility(model())
	for group in (Delegation.RESPONSIBILITIES[viewing].desk if viewing!="" else ["safety","quality","maintenance"]): lines.append(groups[group])
	if viewing!="":
		lines.append(L.f("VIEWING AS %s · horizon: %s",[L.t(Delegation.RESPONSIBILITIES[viewing].title),L.t(Delegation.RESPONSIBILITIES[viewing].horizon)]))
		for action in Delegation.ACTIONS:
			var to: String=Delegation.escalation(model(),action)
			if not to.is_empty(): lines.append("  "+L.f("%s is outside this responsibility: escalate to %s",[L.t(action.replace("_"," ")),L.dynamic(to)]))
	var stops: Array=stopped_machines()
	if not stops.is_empty():
		lines.append("")
		lines.append(L.t("STOPPED NOW"))
		for index in stops: lines.append("  "+hold_text(index))
	heading("Safety")
	link(L.t("Safety management"),func(): safety_management.open())
	link(L.t("Safety reports"),show_reports)
	link(L.t("Hazards and egress"),show_hazards)
	link(L.t("Traffic study"),show_traffic)
	# G-192: nobody has reviewed this draft, so only a trainer finds it, or a player who has started one.
	if s().has(crisis.Crisis.KEY) or main.shell.settings.get_value("gameplay","trainer_controls",false): link(L.t("Public crisis (draft)"),func(): crisis.open())
	heading("Quality")
	link(L.t("Quality gates"),show_quality)
	link(L.t("Cost of quality"),show_quality_costs)
	link(L.t("Process audit"),show_process_audit)
	if model().is_campaign():
		link(L.t("Go and see"),func(): go_and_see.open())
		link(L.t("Routine check of the standards"),func(): go_and_see.open_standards())
		link(L.t("What is changing?"),func(): go_and_see.open_change())
	link(L.t("Check a claim on the floor"),func(): check_claim())
	heading("Machines and power")
	# G-191: without a technician the page can only say that it is closed. Machines are repaired from their own card.
	if s().has(Maintenance.KEY) or Maintenance.has_technician(model()): link(L.t("Maintenance work orders"),show_maintenance)
	if s().has("business") and s().has("supply"): link(L.t("Temperature sensor"),func(): sensor.open())
	link(L.t("Power outage and safe restart"),show_power)
	link(L.t("Business continuity"),show_continuity)
	heading("The whole business")
	link(L.t("Performance trend"),show_performance)
	link(L.t("Sites"),show_sites)
	link(L.t("Environment against cost"),show_environment)
	link(L.t("Scrap and its second life"),func(): scrap.open())
	link(L.t("Order amplification"),show_bullwhip)
	var here: Array=[]
	if not NameAfter.active(model()).is_empty(): here.append(["Problems to solve on this floor",show_name_after_cases])
	if s().has(Kaizen.KEY): here.append(["Kaizen event",show_kaizen])
	if s().has(Gemba.KEY): here.append(["Gemba walk",show_gemba])
	if s().has(Inherited.KEY): here.append(["Inherited opening",show_inherited])
	if not here.is_empty(): heading("On this floor")
	for entry in here: link(L.t(entry[0]),entry[1])
	heading("Another way to look at it")
	for id in Delegation.RESPONSIBILITIES:
		if id!=viewing:
			var chosen: String=id
			link(L.f("View the desk as: %s",L.t(Delegation.RESPONSIBILITIES[id].title)),func(): act(Delegation.choose_responsibility(model(),chosen),open_desk))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- environment against cost (#26, #127)

func show_environment() -> void:
	begin("ENVIRONMENT AGAINST COST","environment")
	var lines: Array=[L.t("ENVIRONMENT AGAINST COST · energy, carbon and waste beside cost and time")]
	lines.append(L.f("Assumptions: electricity only, from machines at an assumed %.1f kW while processing and from working equipment; %d g CO2e per kWh (an assumed teaching factor, not a measured grid factor); waste is material written off and rework time. Not a full footprint.",[EnvRollup.MACHINE_KW,EnvRollup.GRAMS_PER_KWH]))
	lines.append("")
	lines.append(L.t("SO FAR, BY SITE"))
	var names: Dictionary={}
	for site in s().get(Sites.KEY,{}).get("list",[]): names[site.id]=site.name
	for site in EnvRollup.sites(model()):
		lines.append("  "+environment_line(names.get(site,L.t("Main site")),EnvRollup.totals(model(),-1,site)))
	lines.append("  "+environment_line(L.t("All sites"),EnvRollup.totals(model())))
	lines.append_array(energy_lines())
	link(L.t("Energy walk on the floor"),func():
		main.report_panel.hide() # first: an open page hides the walk's bar
		if not main.hud.energy.walking(): main.hud.energy.start())
	link(L.t("Scrap and its second life"),func(): scrap.open())
	if main.ghost!=null and main.ghost!=main.model:
		link(L.t("Compare with the Ghost plan"),func():
			last_result=environment_comparison(main.ghost)
			show_environment())
	else: lines.append(L.t("Open Plan mode and change something to compare it with the way you work now."))
	back_links()
	finish(lines)

## #1755: what each machine used while it worked, and what only a walk finds: the records count no machine at rest.
func energy_lines() -> Array:
	var price: float=EnergyWalk.CENTS_PER_KWH/100.0
	var rows: Array=["",L.f("ENERGY BY MACHINE · while it worked, at an example price of %s a kWh",L.money_cents(price))]
	for index in s().stations.size():
		var used: float=EnergyWalk.machine_kwh(s().stations[index])
		rows.append("  "+L.f("%s: %.1f kWh · %s",[station_name(index),used,L.money_cents(used*price)]))
	var rework: int=int(s().get("quality",{}).get("rework_minutes",0))
	if rework>0: rows.append("  "+L.f("%.1f kWh of it went into work that was done twice.",rework*EnvRollup.MACHINE_KW/60.0))
	rows.append_array(["",L.t("WASTE THAT NO RECORD SHOWS · found by walking a quiet floor")])
	var walk: Dictionary=EnergyWalk.debrief(model())
	if walk.is_empty(): rows.append("  "+L.t("Nobody has walked the floor for it yet. Go when nothing is being made: before the first order, or after the last."))
	else:
		for row in walk.found+walk.missed: rows.append("  "+L.f("%s: %s",[station_name(int(row.station)),main.hud.energy.priced(row.kind)]))
		rows.append("  "+L.f("All of it: about %s a year. One evening does not show the seasons, so the gate counts for the cold months only.",L.money(int(walk.cents)/100)))
		if not s()[EnergyWalk.KEY].quiet: rows.append("  "+L.t("It was too loud to count motors and leaks. Walk again when nothing is being made."))
	return rows

func environment_line(name: String, row: Dictionary) -> String:
	return L.f("%s: %.1f kWh · %.1f kg CO2e · %s scrap",[name,float(row.energy_kwh),float(row.carbon_kg),L.money(int(row.scrap_cents)/100)])

func environment_comparison(plan) -> Array:
	var result: Dictionary=EnvRollup.compare(model(),plan,COMPARE_MINUTES)
	var rows: Array=[L.f("TRADE-OFF · same orders over %dm from the same start",COMPARE_MINUTES)]
	for entry in [["Now",result.current],["Ghost plan",result.option]]:
		var row: Dictionary=entry[1]
		rows.append("  "+environment_line(L.t(entry[0]),row))
		rows.append("    "+L.f("%dm rework · %dm machine time · %d delivered · %d on time · cash %s",[int(row.rework_minutes),int(row.machine_minutes),int(row.delivered),int(row.on_time),L.signed_money(roundi(row.cash))]))
	var now: Dictionary=result.current
	var other: Dictionary=result.option
	rows.append("  "+L.f("Ghost change: %+.1f kWh · %+.1f kg CO2e · %+dm rework · %+d delivered · cash %s",[float(other.energy_kwh-now.energy_kwh),float(other.carbon_kg-now.carbon_kg),
		int(other.rework_minutes-now.rework_minutes),int(other.delivered-now.delivered),L.signed_money(roundi(other.cash-now.cash))]))
	return rows

# ---------------------------------------------------------------- reports (MF-026, MF-028)

func show_reports() -> void:
	begin("SAFETY REPORTS","reports")
	var lines: Array=[L.t("SAFETY REPORTS · worker concerns, near misses and stop-work"),L.t(Safety.BASIS)]
	lines.append(L.t("Any worker may stop work at one machine. A report nobody owns climbs from the floor lead to the general manager to the owner every 10 minutes."))
	lines.append(follow_through_line())
	link(L.t("Supervisor authority and follow-through"),show_authority)
	var at: int=machine()
	var reporter: int=person(anyone)
	var hazard: String=Safety.REPORT_HAZARDS[report_hazard%Safety.REPORT_HAZARDS.size()]
	var kind: String=Safety.REPORT_KINDS[report_kind%Safety.REPORT_KINDS.size()]
	lines.append("")
	lines.append(L.f("New report: %s · %s · at %s · by %s · %s",[L.t(hazard),L.t("near miss" if kind=="near_miss" else "concern"),station_name(at),worker_name(reporter),
		L.t("stop work at this machine") if report_stop else L.t("work continues")]))
	machine_link(at,show_reports)
	link(L.f("Hazard: %s",L.t(hazard)),func():
		report_hazard=(report_hazard+1)%Safety.REPORT_HAZARDS.size()
		show_reports())
	link(L.t("Concern or near miss"),func():
		report_kind=(report_kind+1)%Safety.REPORT_KINDS.size()
		show_reports())
	link(L.t("Stop work: on") if report_stop else L.t("Stop work: off"),func():
		report_stop=not report_stop
		show_reports())
	if at>=0 and reporter>=0:
		link(L.f("Raise report at %s",station_name(at)),func(): act(Safety.report(model(),reporter,at,hazard,note("concern"),kind,report_stop),show_reports))
	var supervisor: int=person(func(index): return Safety.supervisor_authority(model(),index))
	if at>=0 and supervisor>=0:
		link(L.f("Supervisor %s: stop work at %s for this concern",[worker_name(supervisor),station_name(at)]),func(): act(Safety.stop_work(model(),supervisor,at,hazard,note("concern")),show_reports))
	lines.append(L.t(SafetyBasis.header("generic")))
	lines.append(L.t(SafetyBasis.STOP_WORK_NOTE))
	for row in SafetyWork.candidate_concerns(model()):
		var concern_at: int=int(row.station)
		lines.append(L.f("%s says: \"%s\"",[worker_name(int(row.worker)),L.t(row.words)]))
		link(L.f("Hear %s's concern at %s",[worker_name(int(row.worker)),station_name(concern_at)]),func(): act(SafetyWork.raise_candidate(model(),concern_at),show_reports))
	for index in SafetyWork.open_investigations(model()):
		var inv: Dictionary=s().safety_incidents[index].get("investigation",{})
		lines.append("")
		lines.append(L.f("Incident at minute %d · %s",[int(s().safety_incidents[index].minute),L.t(s().safety_incidents[index].hazard)]))
		for entry in SafetyWork.incident_trail(model(),index): lines.append("  "+L.f(SafetyWork.T[entry.key],entry.args))
		if inv.has("action"): lines.append("  "+L.f("Action: %s",L.dynamic(inv.action)))
		var factors: Array=SafetyWork.incident_trail(model(),index).map(func(entry): return entry.category).filter(func(c): return c in SafetyWork.FACTORS)
		if not inv.has("action") and not factors.is_empty():
			link(L.f("Incident %d: name %s and record an action",[index+1,L.t(factors[0])]),func(): act(SafetyWork.investigate_incident(model(),index,[factors[0]],note("action"),30),show_reports))
		elif inv.has("action"):
			var checker: int=person(anyone)
			link(L.f("Incident %d: check the action held",index+1),func(): act(SafetyWork.check_incident(model(),index,checker,true,note("held")),show_reports))
			link(L.f("Incident %d: the action did not hold",index+1),func(): act(SafetyWork.check_incident(model(),index,checker,false,note("failed")),show_reports))
	var reports: Array=Safety.reports(s())
	lines.append("")
	if reports.is_empty(): lines.append(L.t("No reports yet."))
	for line in Safety.report_lines(model()): lines.append("  "+L.dynamic(line))
	for record in reports:
		if record.has("verified"): continue
		var id: int=int(record.id)
		lines.append("")
		lines.append(L.f("Report %d · %s",[id,L.dynamic(Safety.report_status(record))]))
		if record.stopped: lines.append("  "+L.f("Stopped: nobody worked at the hazard. Cost: held %dm, %dm of them with an order waiting.",[int(record.get("held",0)),int(record.get("lost",0))]))
		else: lines.append("  "+L.f("Work continues: %dm worked at the hazard so far. Cost to output: none.",int(record.get("exposed",0))))
		for step in record.escalations: lines.append("  "+L.f("Escalated at %dm to %s",[int(step.minute),L.dynamic(str(step.to))]))
		if record.has("investigation"): lines.append("  "+L.f("Owner %s · check: %s",[recorded_name(int(record.investigation.owner)),L.dynamic(record.investigation.check)]))
		if record.has("due"): lines.append("  "+L.f("Due by minute %d%s",[int(record.due),L.t(" · overdue") if SafetyWork.overdue(model(),record) else ""]))
		for asked in record.get("consulted",[]): lines.append("  "+L.f("Asked %s: %s",[recorded_name(int(asked.worker)),L.dynamic(asked.note)]))
		if record.has("action"): lines.append("  "+L.f("Action: %s",L.dynamic(record.action.text)))
		if record.has("evidence"): lines.append("  "+L.f("Evidence: %s",L.dynamic(record.evidence.text)))
		var missing: Array=Safety.restart_blockers(record)
		if not record.has("restart") and not missing.is_empty(): lines.append("  "+L.f("Before restart it needs %s.",", ".join(missing.map(func(item): return L.t(item)))))
		for failure in record.history: lines.append("  "+L.f("Earlier correction failed at %dm: %s",[int(failure.failed.minute),L.dynamic(failure.failed.note)]))
		report_links(record)
	back_links()
	finish(lines)

func follow_through_line() -> String:
	var rate: Dictionary=SafetyWork.follow_through(model())
	if int(rate.percent)<0: return L.t("Reporting trust: nothing is due an answer yet.")
	return L.f("Reporting trust: follow-through %d%% · %d checked fix(es) · %d past their date · %d concern(s) nobody has recorded",[int(rate.percent),int(rate.kept),int(rate.late),int(rate.unheard)])

## #438: the fixed authority list and how the follow-through rate is counted.
func show_authority() -> void:
	begin("SUPERVISOR AUTHORITY","authority")
	var lines: Array=[L.t("SUPERVISOR AUTHORITY · this company's policy in the game"),L.t(SafetyBasis.STOP_WORK_NOTE),
		L.t("Generic exercise · Not reviewed by a qualified person"),"",L.t("A SUPERVISOR MAY DO ALONE")]
	for text in SafetyWork.ALONE: lines.append("  "+L.t(text))
	lines.append("")
	lines.append(L.t("MUST GO TO THE OWNER"))
	for text in SafetyWork.OWNER_ONLY: lines.append("  "+L.t(text))
	lines.append("")
	lines.append(follow_through_line())
	lines.append(L.t("Follow-through is the checked fixes divided by the checked fixes, the reports past their date and the concerns nobody has recorded. A new report is not counted until its date passes: the first date you set, or one shift. Raising a concern costs nothing. Leaving one unsaid or unanswered does."))
	lines.append(L.t("At your own workplace: find out what your supervisor may decide alone, who decides the rest, and what happened to the last concern somebody raised."))
	link(L.t("Safety reports"),show_reports)
	back_links()
	finish(lines)

func report_links(record: Dictionary) -> void:
	var id: int=int(record.id)
	if record.has("restart"):
		var verifier: int=person(anyone)
		link(L.f("Report %d: verify the correction held",id),func(): act(Safety.verify_report(model(),id,verifier,true,note("held")),show_reports))
		link(L.f("Report %d: the correction did not hold",id),func(): act(Safety.verify_report(model(),id,verifier,false,note("failed")),show_reports))
		return
	if not record.has("investigation"):
		var owner: int=person(func(index): return Safety.has_authority(model(),index))
		if owner<0: owner=person(anyone)
		link(L.f("Report %d: investigate (owner %s)",[id,worker_name(owner)]),func(): act(Safety.investigate(model(),id,owner,note("check")),show_reports))
	elif not record.has("action"):
		var asked: int=person(func(index): return Safety.present(model(),index) and index!=int(record.investigation.owner))
		if asked>=0: link(L.f("Report %d: ask %s what they see",[id,worker_name(asked)]),func(): act(SafetyWork.consult(model(),id,asked,note("concern")),show_reports))
		link(L.f("Report %d: set the fix due in 2 hours",id),func(): act(SafetyWork.set_due(model(),id,int(s().minute)+120),show_reports))
		link(L.f("Report %d: record corrective action",id),func(): act(Safety.correct(model(),id,note("action")),show_reports))
	elif not record.has("evidence"):
		var owner: int=int(record.investigation.owner)
		link(L.f("Report %d: %s records the evidence",[id,worker_name(owner)]),func(): act(Safety.record_evidence(model(),id,owner,note("evidence")),show_reports))
	if not record.history.is_empty() and Safety.restart_blockers(record).is_empty() and not record.has("owner_ok"):
		link(L.f("Report %d: escalate, and as owner approve this restart",id),func(): act(Safety.owner_decision(model(),id,true),show_reports))
		link(L.f("Report %d: escalate, and as owner send it back for a stronger fix",id),func(): act(Safety.owner_decision(model(),id,false),show_reports))
	var boss: int=person(func(index): return Safety.has_authority(model(),index))
	authority_link(L.t("Report %d: authorise restart (%s)").replace("%d",str(id)),boss,func(): act(Safety.authorise_restart(model(),id,boss),show_reports),show_reports)

# ---------------------------------------------------------------- hazards and egress (MF-024, MF-025)

func show_hazards() -> void:
	begin("HAZARDS AND EGRESS","hazards")
	var lines: Array=[L.t("HAZARDS AND EGRESS · work-area hazards, controls, access and the emergency route")]
	lines.append(L.t(Hazards.DISCLAIMER))
	var kinds: Array=Hazards.KINDS.keys()
	var kind: String=kinds[area_kind%kinds.size()]
	var at: int=machine()
	lines.append("")
	lines.append(L.f("New hazard area: %s at %s",[L.t(Hazards.KINDS[kind].title),station_name(at)]))
	machine_link(at,show_hazards)
	link(L.f("Hazard: %s",L.t(Hazards.KINDS[kind].title)),func():
		area_kind=(area_kind+1)%kinds.size()
		show_hazards())
	if at>=0: link(L.f("Record %s at %s",[L.t(Hazards.KINDS[kind].title),station_name(at)]),func(): act(Hazards.add_area(model(),at,kind,4),show_hazards))
	var areas: Array=s().get(Hazards.KEY,{}).get("areas",[])
	lines.append("")
	lines.append(L.t("HAZARD AREAS"))
	if areas.is_empty(): lines.append("  "+L.t("No hazard areas recorded."))
	for line in Hazards.exposure_lines(model()): lines.append("  "+L.dynamic(line))
	for area in areas:
		var id: int=int(area.id)
		var options: Dictionary=Hazards.KINDS[area.kind].controls
		for ranked in SafetyWork.rank_controls(model(),id):
			var control: String=ranked.control
			if control in area.controls: continue
			var spec: Dictionary=options[control]
			if ranked.required: lines.append("  "+L.f("Required before this work goes on: %s",L.t(spec.title)))
			var detail: String=L.f("%s control · %s · cuts exposure %d%%",[L.t(spec.type),L.money(int(spec.cost)),int(spec.reduction)])
			if int(spec.install)>0: detail+=" · "+L.f("%dm install stop",int(spec.install))
			if int(spec.minutes)>0: detail+=" · "+L.f("+%dm per operation",int(spec.minutes))
			lines.append("  "+L.f("Option at %s: %s (%s)",[station_name(int(area.station)),L.t(spec.title),detail]))
			link(L.f("Apply %s",L.t(spec.title)),func(): act(Hazards.apply_control(model(),id,control),show_hazards))
			link(L.f("Compare %s over %dm",[L.t(spec.title),COMPARE_MINUTES]),func():
				last_result=control_comparison(id,control)
				show_hazards())
	lines.append("")
	lines.append(L.t("EVIDENCE BY MACHINE · layout, equipment, materials, work organisation and exposure. Machines marked on the floor."))
	var walking: bool=model().SafetyWalk.active(model())
	if walking: lines.append("  "+L.t("Hidden while your safety walk is under way. Finish the walk to see it."))
	for row in ([] if walking else SafetyWork.assess(model())):
		lines.append("  "+L.f("%s · %s",[station_name(int(row.station)),L.t(SafetyWork.BAND_TITLES[row.band])]))
		for entry in row.evidence: lines.append("    "+L.f(SafetyWork.T[entry.key],entry.args))
		if not row.uncertainty.is_empty(): lines.append("    "+L.f(SafetyWork.T[row.uncertainty.key],row.uncertainty.args))
	var book: Dictionary=s().get(Hazards.KEY,{})
	lines.append("")
	lines.append(L.t("PREFLIGHT · access, egress, housekeeping and load stability"))
	var warnings: Array=Hazards.preflight(model())
	if walking: # A stopped machine is never hidden.
		lines.append("  "+L.t("Hidden while your safety walk is under way. Finish the walk to see it."))
		warnings=warnings.filter(func(warning): return warning.stop)
	elif warnings.is_empty(): lines.append("  "+L.t("No warnings."))
	for warning in warnings: lines.append("  "+(L.t("STOP")+" · " if warning.stop else "")+L.dynamic(warning.text))
	lines.append(L.f("Emergency route: %d marked tile(s)",book.get("egress",[]).size()))
	link(L.t("Mark the emergency route along the receiving row"),func(): act(Hazards.mark_egress(model(),egress_row()),show_hazards))
	var free: Array=free_tile()
	if at>=0:
		var service: Vector2i=model().service_cell(at)
		link(L.f("Leave a pallet at the service side of %s",station_name(at)),func(): act(Hazards.place(model(),L.t("Pallet of blanks"),"pallet",[service.x,service.y],150),show_hazards))
	for item in book.get("obstructions",[]):
		var item_id: int=int(item.id)
		lines.append("  "+L.f("Floor item %s · %s · %s · %d cm",[L.dynamic(item.name),L.t(item.kind),L.dynamic(Hazards.at(Vector2i(int(item.cell[0]),int(item.cell[1])))),int(item.height_cm)]))
		if not free.is_empty(): link(L.f("Move %s to a clear tile",L.dynamic(item.name)),func(): act(Hazards.relocate(model(),item_id,free),show_hazards))
	back_links()
	finish(lines)

func control_comparison(id: int, control: String) -> Array:
	var result: Dictionary=Hazards.compare_control(model(),id,control,COMPARE_MINUTES)
	if result.has("error"): return [L.dynamic(result.error)]
	return [L.f("COMPARISON · %s · same orders over %dm",[L.t(result.control),COMPARE_MINUTES]),
		"  "+L.f("Without: exposure %.1f · %d delivered · %d worked minutes · cash %s",[result.without.exposure,result.without.completed,result.without.worked_minutes,L.signed_money(int(result.without.cash))]),
		"  "+L.f("With: exposure %.1f · %d delivered · %d worked minutes · cash %s",[result["with"].exposure,result["with"].completed,result["with"].worked_minutes,L.signed_money(int(result["with"].cash))]),
		"  "+L.f("Exposure change %d%%",int(result.exposure_change_percent)),"  "+L.t(result.note)]

## Open floor tiles along the receiving row (stops at the first blocked tile).
func egress_row() -> Array:
	var start: Vector2i=model().receiving_cell()
	var tiles: Array=[]
	for x in range(start.x,model().site_width()):
		var cell: Vector2i=Vector2i(x,start.y)
		if not model().floor_has(cell): break
		if model().blocked(cell) and cell!=start: break
		tiles.append([cell.x,cell.y])
	return tiles

## An open tile outside every machine envelope, the emergency route and the aisles.
func free_tile() -> Array:
	var avoid: Dictionary={}
	for index in s().stations.size():
		for cell in Hazards.envelope(model(),index): avoid[cell]=true
	for tile in s().get(Hazards.KEY,{}).get("egress",[]): avoid[Vector2i(int(tile[0]),int(tile[1]))]=true
	var zones: Dictionary=Hazards.Zones.tiles(s().get("site",{}))
	for tile in zones: avoid[tile]=true
	for item in s().get(Hazards.KEY,{}).get("obstructions",[]): avoid[Vector2i(int(item.cell[0]),int(item.cell[1]))]=true
	for y in range(model().site_height()-1,-1,-1):
		for x in range(model().site_width()-1,-1,-1):
			var cell: Vector2i=Vector2i(x,y)
			if model().floor_has(cell) and not model().blocked(cell) and not avoid.has(cell): return [x,y]
	return []

# ---------------------------------------------------------------- traffic (MF-023)

func show_traffic() -> void:
	begin("TRAFFIC STUDY","traffic")
	var lines: Array=[L.t("TRAFFIC STUDY · people and powered vehicles on the same floor")]
	lines.append(L.t("The study runs a copy of this shift forward; the real floor is not changed."))
	link(L.f("Run the study for the next %dm",COMPARE_MINUTES),func():
		last_result=traffic_lines()
		show_traffic())
	if main.ghost!=null and main.ghost!=main.model:
		link(L.f("Compare this layout with the Ghost layout over %dm",COMPARE_MINUTES),func():
			last_result=layout_comparison_lines(main.ghost)
			show_traffic())
	back_links()
	finish(lines)

func traffic_lines() -> Array:
	var study: Dictionary=Traffic.vehicle_exposure(model(),COMPARE_MINUTES)
	var rows: Array=[L.f("%dm studied · %d pedestrian steps · %d vehicle steps · %d exposure minute(s) · %d crossing tile(s)",[int(study.minutes),int(study.pedestrian_steps),int(study.vehicle_steps),int(study.exposure_minutes),int(study.get("crossing_tiles",0))])]
	rows.append(L.f("%d delivered · %d on time · %d pallet(s) handled",[int(study.delivered),int(study.on_time),int(study.pallets_handled)]))
	var warnings: Array=Traffic.crossing_warnings(model(),study)
	if warnings.is_empty(): rows.append("  "+L.t("No congested crossings: people and powered vehicles did not share a tile."))
	for warning in warnings.slice(0,6): rows.append("  "+L.dynamic(warning.text))
	return rows

## MF-023: the same study on this floor and on the Ghost plan, from the same start, side by side.
func layout_comparison_lines(plan) -> Array:
	var live: Dictionary=Traffic.vehicle_exposure(model(),COMPARE_MINUTES)
	var other: Dictionary=Traffic.vehicle_exposure(plan,COMPARE_MINUTES)
	var row=func(label: String, study: Dictionary, warnings: int) -> String:
		return L.f("%s: %d exposure minute(s) · %d crossing tile(s) · %d warning(s) · %d on time",[L.t(label),int(study.exposure_minutes),int(study.get("crossing_tiles",0)),warnings,int(study.on_time)])
	var live_warnings: int=Traffic.crossing_warnings(model(),live).size()
	var plan_warnings: int=Traffic.crossing_warnings(plan,other).size()
	return [L.f("LAYOUT COMPARISON · next %dm from the same start",COMPARE_MINUTES),row.call("This layout",live,live_warnings),row.call("Ghost layout",other,plan_warnings),
		L.f("Ghost change: exposure %+d · crossing tiles %+d · warnings %+d · on time %+d",[int(other.exposure_minutes)-int(live.exposure_minutes),
			int(other.get("crossing_tiles",0))-int(live.get("crossing_tiles",0)),plan_warnings-live_warnings,int(other.on_time)-int(live.on_time)])]

# ---------------------------------------------------------------- quality gates (MF-015, HF-27)

## Mistake-proofing evidence and devices (poka_yoke.gd), shown only when s.poka_yoke exists.
func poka_yoke_block(lines: Array) -> void:
	if not s().has(PokaYoke.KEY): return
	for line in PokaYoke.page_lines(s()): lines.append(L.dynamic(line))
	for step in s()[PokaYoke.KEY].steps:
		var step_id: String=step.id
		var device: Dictionary=PokaYoke.device_of(s()[PokaYoke.KEY],step_id)
		if device.is_empty():
			for type in PokaYoke.DEVICES:
				var spec: Dictionary=PokaYoke.DEVICES[type]
				var kind: String=type
				link(L.f("Fit a %s at %s (%s, %s)",[L.dynamic(spec.name),L.dynamic(step.name),L.dynamic(spec.kind),L.money(int(spec.cost))]),func(): act(PokaYoke.install(model(),step_id,kind),show_quality))
			continue
		link(L.f("Challenge the device at %s (12 good, 8 wrong inputs)",L.dynamic(step.name)),func(): act(PokaYoke.challenge(model(),step_id),show_quality))
		if int(device.bypassed_at)>=0: link(L.f("Reinstate the bypassed device at %s",L.dynamic(step.name)),func(): act(PokaYoke.reinstate(model(),step_id),show_quality))
	lines.append("")

## #155-#160: the sector floor's controls, picks and batch records, above its gates.
func environment_block(lines: Array) -> void:
	var environment: Dictionary=SectorFloor.book(model())
	if environment.is_empty(): return
	lines.append("")
	lines.append(L.f("SECTOR FLOOR · %s",L.dynamic(environment.sector)))
	lines.append("  "+L.dynamic(environment.note))
	for entry in environment.controls:
		var id: String=entry.id
		var terms: String=L.f("%s · %s once · %d min per operation · %d min per changeover",[L.dynamic(entry.name),L.money(int(entry.get("cost",0))),int(entry.get("minutes",0)),int(entry.get("changeover",0))])
		if id in environment.on: lines.append("  "+L.f("In place: %s",terms))
		else:
			lines.append("  "+L.f("NOT in place: %s",terms))
			link(L.f("Put in place: %s",L.dynamic(entry.name)),func(): act(SectorFloor.put_in_place(model(),id),show_quality))
	if int(environment.pick_wave)>0:
		var rate: Dictionary=SectorFloor.pick_rate(model())
		lines.append("  "+L.f("Pick rate: %d pallets/hour (%d in the last %d min) · %d waiting to move · %d minutes held in traffic",[rate.per_hour,rate.done,rate.window,rate.queued,rate.waits]))
		link(L.f("Release a pick wave of %d pallets",int(environment.pick_wave)),func(): act(SectorFloor.release_picks(model()),show_quality))
	sector_extras(environment,lines)
	lines.append("")

## ACC-1400..1405: batch pieces, resin silo, crane lifts and pick face, only where the floor has them.
func sector_extras(environment: Dictionary, lines: Array) -> void:
	var someone: int=person(func(index): return QualityGates.can_test(model(),index))
	for order in environment.get("sorted",{}):
		lines.append("  "+L.f("Order %02d: %d pieces released, %d scrapped",[int(order)+1,int(environment.sorted[order][0]),int(environment.sorted[order][1])]))
	if environment.has("resin"):
		var stock: Dictionary=SectorFloor.silo(model())
		var held: int=SectorFloor.regrind_kg(model(),false)
		lines.append("  "+L.f("Resin: %d kg virgin · %d kg regrind released · %d kg held · %d kg in good parts · %d kg waste",
			[int(stock.virgin),SectorFloor.regrind_kg(model(),true),held,int(stock.accepted),int(stock.waste)]))
		if held>0 and someone>=0: link(L.f("Inspect and release %d kg of recovered regrind",held),func(): act(SectorFloor.release_regrind(model(),someone),show_quality))
	for job in environment.get("lifts",{}).get("jobs",[]):
		var id: String=job.id
		var booked: Dictionary=environment.get("lifted",{}).get(id,{})
		var terms: String=L.f("%s · %d kg · %d min · due %dm",[L.dynamic(job.name),int(job.kg),int(job.minutes),int(job.due)])
		if booked.is_empty():
			lines.append("  "+L.f("Lift waiting: %s",terms))
			link(L.f("Book the crane for %s",L.dynamic(job.name)),func(): act(SectorFloor.book_lift(model(),id),show_quality))
		else: lines.append("  "+L.f("Lift booked from %dm to %dm: %s",[int(booked.start),int(booked.finish),terms]))
	if environment.has("picks"):
		var face: Dictionary=SectorFloor.pick_face(model())
		lines.append("  "+L.f("Pick face %d of %d · on the way %d · reserve %d · staged for customers %d",[int(face.face),int(environment.picks.capacity),int(face.coming),int(face.reserve),int(face.staged)]))
		link(L.f("Replenish the pick face with %d pallets",int(environment.picks.refill)),func(): act(SectorFloor.replenish(model()),show_quality))
		for job in s().jobs:
			var order: int=int(job.id)
			if environment.picks.orders.has(job.name) and not environment.get("pickface",{}).get("picks",{}).has(str(order)):
				link(L.f("Pick order %02d (%d pallets)",[order+1,int(environment.picks.orders[job.name])]),func(): act(SectorFloor.pick(model(),order),show_quality))

const CHART_BASELINES=[20,30,40,50]
const CHART_SIZES=[5,10,20]

func show_quality() -> void:
	begin("QUALITY GATES","quality")
	var lines: Array=[L.t("QUALITY GATES · sampling, calibration, nonconformance and prevention")]
	environment_block(lines)
	poka_yoke_block(lines)
	var book: Dictionary=s().get(QualityGates.KEY,{})
	if book.is_empty():
		lines.append(L.t("No inspection gates are set up on this floor."))
		link(L.t("Set up an inspection gate (every 3rd order, caliper set)"),func():
			var error: String=QualityGates.configure(model(),{"gauges":[{"name":"Caliper set","interval":240,"calibrated_at":int(s().minute)}],
				"gates":[{"id":"G1","name":"Inspection gate","stage":2,"every":3,"gauge":"Caliper set"}]})
			act(error if not error.is_empty() else "Inspection gate set up: every 3rd order is tested before Inspection.",show_quality))
		back_links()
		finish(lines)
		return
	var tester: int=person(func(index): return QualityGates.can_test(model(),index))
	var lead: int=person(func(index): return QualityGates.has_authority(model(),index))
	var gm: int=person(func(index): return QualityGates.has_authority(model(),index,true))
	lines.append("")
	lines.append(L.t("GATES"))
	if lead<0: lines.append("  "+L.t("Nobody holds quality authority, so no chart can be chosen or process adjusted. Appoint a Quality lead at People desk > Delegation."))
	for entry in book.gates:
		lines.append("  "+L.f("%s · before %s · every %d order(s) · gauge %s",[L.dynamic(entry.name),L.t(model().TYPES[int(entry.stage)]),int(entry.every),L.dynamic(entry.gauge)]))
		var approval: Dictionary=QualityGates.setup_approval(model(),entry.id)
		if approval.is_empty(): lines.append("    "+L.t("Setup not approved"))
		else: lines.append("    "+L.f("Setup approved by %s at %dm against %s · %s",[recorded_name(int(approval.by)),int(approval.minute),L.dynamic(approval.gauge),L.dynamic(approval.evidence)]))
		var gate_id: String=entry.id
		if lead>=0: link(L.f("Approve the setup at %s (%s)",[L.dynamic(entry.name),worker_name(lead)]),func(): act(QualityGates.approve_setup(model(),gate_id,lead,note("setup")),show_quality))
		control_plan_block(entry,lead,lines)
		auto_block(lines,entry,tester,lead)
		for line in QualityGates.chart_lines(model(),gate_id): lines.append("    "+L.dynamic(line))
		if lead>=0:
			var chosen: Dictionary=QualityGates.chart_settings(model(),gate_id)
			var baseline: int=CHART_BASELINES[(CHART_BASELINES.find(chosen.baseline)+1)%CHART_BASELINES.size()]
			var size: int=CHART_SIZES[(CHART_SIZES.find(chosen.size)+1)%CHART_SIZES.size()]
			link(L.f("Baseline for %s: %d tests (change to %d)",[L.dynamic(entry.name),chosen.baseline,baseline]),func(): act(QualityGates.set_chart(model(),gate_id,baseline,chosen.size,lead),show_quality))
			link(L.f("Subgroup size for %s: %d tests (change to %d)",[L.dynamic(entry.name),chosen.size,size]),func(): act(QualityGates.set_chart(model(),gate_id,chosen.baseline,size,lead),show_quality))
			link(L.f("Review the %s p-chart (%s)",[L.dynamic(entry.name),worker_name(lead)]),func(): act(QualityGates.review_chart(model(),gate_id,chosen.baseline,lead,chosen.size),show_quality))
			link(L.f("Adjust the process at %s",L.dynamic(entry.name)),func(): act(QualityGates.adjust_process(model(),gate_id,lead,note("adjust")),show_quality))
			if s().get(QualityGates.KEY,{}).get("spc",{}).has(gate_id): link(L.f("Clear the SPC alarm at %s",L.dynamic(entry.name)),func(): act(QualityGates.clear_alarm(model(),gate_id,lead,note("alarm_clear")),show_quality))
	lines.append(L.t("GAUGES"))
	for line in QualityGates.calibration_lines(model()): lines.append("  "+L.dynamic(line))
	for entry in book.gauges:
		var gauge_name: String=entry.name
		if tester>=0: link(L.f("Calibrate %s (%s, %s)",[L.dynamic(gauge_name),worker_name(tester),L.money(QualityGates.CALIBRATION_COST)]),func(): act(QualityGates.calibrate(model(),gauge_name,tester),show_quality))
	lines.append("")
	lines.append(L.f("WAITING FOR A TEST · tester %s",worker_name(tester)))
	var waiting: Array=s().jobs.filter(func(job): return job.has("gate_due"))
	if waiting.is_empty(): lines.append("  "+L.t("No order is waiting at a gate."))
	for job in waiting:
		var order: int=int(job.id)
		lines.append("  "+L.f("Order %02d %s · at %s",[order+1,L.dynamic(job.name),L.dynamic(QualityGates.gate(model(),job.gate_due).get("name",""))]))
		if job.has("ncr"): continue
		if book.has("environment") and book.environment.batch_record and not SectorFloor.signed(model(),order):
			link(L.f("Order %02d: complete the batch record",order+1),func(): act(SectorFloor.sign_record(model(),order,tester),show_quality))
			continue
		link(L.f("Order %02d: record a pass",order+1),func(): act(QualityGates.record_test(model(),order,tester,true,note("pass")),show_quality))
		link(L.f("Order %02d: record a failure",order+1),func(): act(QualityGates.record_test(model(),order,tester,false,note("fail")),show_quality))
	lines.append("")
	lines.append(L.t("NONCONFORMANCE"))
	if book.ncrs.is_empty(): lines.append("  "+L.t("No nonconformance recorded."))
	for ncr in book.ncrs: ncr_lines(ncr,lines,lead,gm)
	back_links()
	finish(lines)
	for entry in book.gates:
		var chosen: Dictionary=QualityGates.chart_settings(model(),entry.id)
		var tests: Dictionary=QualityGates.series(QualityGates.gate_tests(model(),entry.id),chosen.baseline,chosen.size)
		if not tests.valid: continue # the text above says what is still missing
		var points: Array=range(tests.points.size()).map(func(i):
			var point: Dictionary=tests.points[i]
			return {"shift":i+1,"checks":point.n,"fails":point.defects,"proportion":point.p,"lower":point.lower,"upper":point.upper,"signal":"above" if "beyond_3_sigma" in point.rules else "none"})
		main.session_panels.add_chart(PageChart.control(L.f("Control chart: tests failed at %s",L.dynamic(entry.name)),points,tests.center,"Subgroup"))

## #1279: how much this gate checks, what each level costs and what has slipped past.
func control_plan_block(entry: Dictionary, lead: int, lines: Array) -> void:
	var gate_id: String=entry.id
	var plan: Dictionary=ControlPlan.plan(model(),gate_id)
	var preview: Dictionary=ControlPlan.preview(model(),entry)
	lines.append("    "+L.f("Control plan: %s · for the %d order(s) still to arrive: every order %dm, sample %dm, first piece only %dm of inspection",
		[L.t(ControlPlan.LEVEL_NAMES[plan.level]) if not plan.is_empty() else L.t("none set"),preview.orders,preview.every,preview.sample,preview.first]))
	var spent: Dictionary=s()[QualityGates.KEY].get("inspection",{}).get(gate_id,{})
	if not plan.is_empty(): lines.append("    "+L.f("So far: %dm inspecting · %d defect(s) caught · %d escaped to final inspection · %d order(s) in their lots · %dm rework on the floor",
		[int(spent.get("minutes",0)),int(plan.caught),int(plan.escaped),int(plan.contained_orders),int(model().quality_metrics().rework_minutes)]))
	if lead<0: return
	for level in ControlPlan.LEVELS:
		if level==plan.get("level",""): continue
		link(L.f("Control plan at %s: %s",[L.dynamic(entry.name),L.t(ControlPlan.LEVEL_NAMES[level])]),func(): act(ControlPlan.set_level(model(),gate_id,level,lead),show_quality))

## #1297: the automatic check against a person, on the gate's own batches.
func auto_block(lines: Array, entry: Dictionary, tester: int, lead: int) -> void:
	var gate_id: String=entry.id
	for method in ["manual","auto"]:
		var row: Dictionary=entry.get("stats",{}).get(method,{})
		if not row.is_empty(): lines.append("    "+L.f("%s: %d batches, %.1f min each, %d held",[L.t("By a person" if method=="manual" else "Automatic"),int(row.batches),float(row.minutes)/maxi(1,int(row.batches)),int(row.holds)]))
	if not entry.has("auto"):
		if lead>=0: link(L.f("Install an automatic check at %s (%s; %d min a batch, holds about %d%% of good batches, calibrate every %d min)",
			[L.dynamic(entry.name),L.money(QualityGates.AUTO_COST),QualityGates.AUTO_MINUTES,roundi(QualityGates.AUTO_FALSE_REJECT*100),QualityGates.AUTO_INTERVAL]),
			func(): act(QualityGates.install_auto(model(),gate_id,lead),show_quality))
		return
	var due: int=int(entry.auto.calibrated_at)+int(entry.auto.interval)
	lines.append("    "+(L.f("Automatic check calibrated until %dm",due) if QualityGates.in_calibration(model(),entry.auto) else L.t("Automatic check OUT OF CALIBRATION: it passes nothing")))
	if tester>=0: link(L.f("Calibrate the automatic check at %s (%s, %s)",[L.dynamic(entry.name),worker_name(tester),L.money(QualityGates.CALIBRATION_COST)]),func(): act(QualityGates.calibrate_auto(model(),gate_id,tester),show_quality))

func ncr_lines(ncr: Dictionary, lines: Array, lead: int, gm: int) -> void:
	var id: int=int(ncr.id)
	lines.append("  "+L.f("NCR %d · order %02d · opened %dm · lots %s · %d linked order(s) · %d unissued unit(s)",[id,int(ncr.order)+1,int(ncr.opened),
		", ".join(ncr.lots.map(func(lot): return str(int(lot)+1))),ncr.orders.size(),int(ncr.stock_units)]))
	for row in QualityGates.promise_effect(model(),id): lines.append("    "+L.dynamic(row.text))
	if ncr.has("containment"):
		lines.append("    "+(L.t("Contained: the failed order only") if ncr.containment.scope=="order" else L.f("Contained: %d lot(s) held",ncr.containment.get("held",[]).size()))+
			(" · "+L.f("released %d lot(s)",ncr.released.lots.size()) if ncr.has("released") else ""))
	for entry in ncr.dispositions: lines.append("    "+L.f("Order %02d · %s · cost %s · %dm capacity",[int(entry.order)+1,L.t(str(entry.kind).replace("_"," ")),L.money(int(entry.cost)),int(entry.capacity_minutes)]))
	if ncr.has("correction"): lines.append("    "+L.f("Correction: %s",L.dynamic(ncr.correction.text)))
	if ncr.has("prevention"): lines.append("    "+L.f("Prevention: %s · verify from %dm",[L.dynamic(ncr.prevention.text),int(ncr.prevention.review_from)]))
	if ncr.has("verification"): lines.append("    "+L.f("Verification: %d test(s) since the change, %d failed · %s",[int(ncr.verification.tests),int(ncr.verification.failures),L.t("held") if ncr.verification.held else L.t("did not hold")]))
	if not ncr.has("containment"):
		link(L.f("NCR %d: contain the failed order only",id),func(): act(QualityGates.contain(model(),id,"order",lead),show_quality))
		link(L.f("NCR %d: hold the linked lots",id),func(): act(QualityGates.contain(model(),id,"lots",lead),show_quality))
		return
	for order in ncr.orders:
		if ncr.dispositions.any(func(entry): return int(entry.order)==int(order)): continue
		for kind in QualityGates.DISPOSITIONS:
			if kind=="sort" and (int(order)!=int(ncr.order) or SectorFloor.piece_result(model(),int(order)).is_empty()): continue
			var by: int=gm if kind=="use_as_is" else lead
			link(L.f("NCR %d · order %02d: %s",[id,int(order)+1,L.t(kind.replace("_"," "))]),func(): act(QualityGates.dispose(model(),id,int(order),kind,by,note(kind)),show_quality))
	if not ncr.has("correction"):
		link(L.f("NCR %d: record the correction",id),func(): act(QualityGates.correct(model(),id,note("correct")),show_quality))
	elif not ncr.has("prevention"):
		link(L.f("NCR %d: record prevention",id),func(): act(QualityGates.prevent(model(),id,note("prevent")),show_quality))
	if ncr.has("correction") and not ncr.has("released") and not ncr.containment.get("held",[]).is_empty():
		link(L.f("NCR %d: release the held lots",id),func(): act(QualityGates.release_lots(model(),id,lead),show_quality))
	if ncr.has("prevention") and not ncr.get("verification",{}).get("held",false):
		link(L.f("NCR %d: verify prevention",id),func(): act(QualityGates.verify_prevention(model(),id,lead),show_quality))

# ---------------------------------------------------------------- cost of quality (#1280)

var cost_class: String=""

func show_quality_costs() -> void:
	begin("COST OF QUALITY","quality_costs")
	var number: int=QualityCosts.closed(model()).size()
	var now: Dictionary=QualityCosts.period(model())
	var bars: Array=QualityCosts.pareto(model())
	var lines: Array=[L.t("COST OF QUALITY · each amount comes from a recorded event")]
	lines.append_array(pareto_lines(bars))
	lines.append(L.f("Period %d, still open. Inspection and rework are minutes already paid as wages, priced here, not a second payment.",number+1))
	var before: Dictionary=QualityCosts.period(model(),1) if number>0 else {}
	for kind in QualityCosts.CLASSES:
		var shown: String=L.money(roundi(now[kind]/100.0))
		lines.append("  "+L.f("%s: %s",[L.t(QualityCosts.NAMES[kind]),shown])+(" · "+L.f("period before: %s",L.money(roundi(before[kind]/100.0))) if number>0 else ""))
		link(L.f("Show the records: %s",L.t(QualityCosts.NAMES[kind])),func():
			cost_class=kind
			show_quality_costs())
	if not cost_class.is_empty():
		lines.append("")
		lines.append(L.f("%s · every record since the start",L.t(QualityCosts.NAMES[cost_class])))
		var found: Array=QualityCosts.rows(model()).filter(func(row): return row.class==cost_class)
		if found.is_empty(): lines.append("  "+L.t("No record yet."))
		for row in found:
			var what: String=L.t(row.text) if row.values.is_empty() else L.f(row.text,row.values)
			lines.append("  %s · %s" % [what,L.money(roundi(row.cents/100.0))])
	lines.append("")
	lines.append(L.t("To move spending: set a gate's control plan, calibrate gauges or fit mistake-proofing on the quality gates page, then close the period and compare."))
	link(L.t("Change what is spent: quality gates"),show_quality)
	link(L.t("Close this cost period"),func(): act(QualityCosts.close_period(model()),show_quality_costs))
	back_links()
	finish(lines)
	main.session_panels.add_chart(pareto_chart(bars),L.t("No quality cost is recorded yet, so there is no chart. Inspect, calibrate or finish orders: every kind of cost becomes a bar."),pareto_next(bars))

## The lesson's Pareto chart (DA1). Past PARETO_BARS kinds the smallest share one last bar, so that the names fit on a phone.
const PARETO_BARS=6
func pareto_chart(bars: Array):
	if bars.is_empty(): return null
	var shown: Array=bars
	if bars.size()>PARETO_BARS:
		var rest: Array=bars.slice(PARETO_BARS-1)
		shown=bars.slice(0,PARETO_BARS-1)+[{"name":"Other","cents":rest.reduce(func(sum,bar): return sum+int(bar.cents),0),"share":100.0}]
	return PageChart.plot({"kind":"bars","title":L.t("Your Pareto chart: quality cost since the start"),"x":L.t("Kind of record, dearest first"),"y":L.f("Cost (%s)",L.symbol()),"lines":[],
		"marks":shown.map(func(bar): return {"label":L.t(bar.name),"value":bar.cents/100.0,"share":bar.share,"out":false})})

## The chart in figures.
func pareto_lines(bars: Array) -> Array:
	if bars.is_empty(): return []
	return [L.t("WHAT THE CHART SAYS")]+bars.map(func(bar): return "  "+L.f("%s (%s): %s · running share %d%%",[L.t(bar.name),L.t(QualityCosts.NAMES[bar.class]),bar_cost(bar),roundi(bar.share)]))+[""]

func bar_cost(bar: Dictionary) -> String:
	return L.money(roundi(bar.cents/100.0))

## What to do next. Prevention and appraisal are money the player chose to spend, so a tall bar there is no fault to hunt.
func pareto_next(bars: Array) -> String:
	if bars.is_empty(): return ""
	var total: int=bars.reduce(func(sum,bar): return sum+int(bar.cents),0)
	var said: Array=[L.f("Tallest bar: %s, %s of %s (%d%%).",[L.t(bars[0].name),bar_cost(bars[0]),L.money(roundi(total/100.0)),roundi(bars[0].share)])]
	var failures: Array=bars.filter(func(bar): return bar.class in ["internal","external"])
	if failures.is_empty(): return said[0]+" "+L.t("No failure has cost money yet: every bar is money you chose to spend on preventing or finding faults. Do next: keep the checks, close this period and compare the next one.")
	if bars[0]!=failures[0]: said.append(L.f("That is money you chose to spend on preventing or finding faults. Do not cut it because it is tall. The tallest failure bar is %s, %s.",[L.t(failures[0].name),bar_cost(failures[0])]))
	var tied: Array=failures.filter(func(bar): return bar.cents==failures[0].cents)
	if tied.size()>1: said.append(L.f("These failures cost the same: %s. Start with the one you can change soonest.",", ".join(tied.map(func(bar): return L.t(bar.name)))))
	said.append(L.f("Do next: press \"%s\" and look for what the records under %s have in common. The bar says where to look, not why.",[L.f("Show the records: %s",L.t(QualityCosts.NAMES[failures[0].class])),L.t(failures[0].name)]))
	return " ".join(said)

# ---------------------------------------------------------------- process audit (#1281)

var audit_station: int=-1

func show_process_audit() -> void:
	begin("PROCESS AUDIT","process_audit")
	var lines: Array=[L.t("PROCESS AUDIT · what is done against the approved work instruction")]
	var count: int=s().stations.size()
	var at: int=audit_station if audit_station>=0 and audit_station<count else machine()
	if at<0:
		lines.append(L.t("There is no station to audit."))
		back_links()
		finish(lines)
		return
	var held: Dictionary=s().stations[at].get("instruction",{})
	var lead: int=person(func(index): return QualityGates.has_authority(model(),index))
	var auditor: int=person(func(index): return QualityGates.can_test(model(),index) and not ProcessAudit.busy(model(),index))
	lines.append(L.f("Station: %s",power_name(at)))
	lines.append(L.t("No approved work instruction.") if held.is_empty() else L.f("Approved instruction: revision %d",int(held.rev)))
	lines.append(L.f("An audit takes %d qualified minutes.",ProcessAudit.AUDIT_MINUTES))
	if lead<0: lines.append(L.t("Nobody holds quality authority, so no instruction can be approved and no finding raised. Appoint a Quality lead at People desk > Delegation."))
	if auditor<0: lines.append(L.t("No qualified auditor is free."))
	link(L.t("Next station"),func():
		audit_station=(at+1)%count
		show_process_audit())
	if lead>=0: link(L.f("Approve a new instruction revision (%s)",worker_name(lead)),func(): act(ProcessAudit.approve(model(),at,lead),show_process_audit))
	if auditor>=0 and not held.is_empty(): link(L.f("Audit this station (%s)",worker_name(auditor)),func(): act(ProcessAudit.audit(model(),at,auditor),show_process_audit))
	lines.append("")
	lines.append(L.t("AUDITS"))
	if ProcessAudit.audits(model()).is_empty(): lines.append("  "+L.t("No audit recorded."))
	for record in ProcessAudit.audits(model()):
		var id: int=int(record.id)
		var finding=record.get("finding")
		lines.append("  "+L.dynamic(ProcessAudit.report_text(record)))
		if finding==null:
			if lead>=0: link(L.f("Audit %d: raise a finding",id),func(): act(ProcessAudit.raise_finding(model(),id,lead),show_process_audit))
			continue
		lines.append("    "+(L.t("Finding closed") if finding.has("prevention") else L.t("Finding open")))
		if not finding.has("correction"): link(L.f("Audit %d: record the correction",id),func(): act(ProcessAudit.correct(model(),id,note("audit_correct")),show_process_audit))
		elif not finding.has("prevention"): link(L.f("Audit %d: record prevention",id),func(): act(ProcessAudit.prevent(model(),id,note("audit_prevent")),show_process_audit))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- maintenance (MF-016)

func show_maintenance() -> void:
	begin("MAINTENANCE WORK ORDERS","maintenance")
	var lines: Array=[L.t("MAINTENANCE WORK ORDERS · technicians, spares, restart checks")]
	var book: Dictionary=s().get(Maintenance.KEY,{})
	if book.is_empty():
		lines.append(L.t("Work orders are not in use on this floor; machines are serviced from the machine drawer."))
		if not Maintenance.has_technician(model()): lines.append(L.t("Work orders need a maintenance technician and nobody here has that role. To service a machine, select it on the floor and press Maintenance."))
		else: link(L.t("Use work orders (breakdown policy, two restart checks)"),func():
			var error: String=Maintenance.configure(model(),{})
			act(error if not error.is_empty() else "Maintenance work orders in use.",show_maintenance))
		back_links()
		finish(lines)
		return
	var technicians: int=s().workers.filter(func(worker): return worker.get("role","")=="maintenance" and not worker.has("departed")).size()
	lines.append(L.f("Policy %s · planned service at %d wear minutes · %d technician(s) · %d spare(s) · %s spent",[L.t(policy_label(book.policy)),int(book.threshold),technicians,
		int(s().get("supply",{}).get("spares",0)),L.money(int(book.spent))]))
	lines.append(L.f("Restart checks: %s",", ".join(book.checks.map(func(item): return L.dynamic(item)))))
	if technicians==0: lines.append(L.t("Nobody has the maintenance role, so work orders are off. To service a machine, select it on the floor and press Maintenance."))
	var other: String=Maintenance.POLICIES[(Maintenance.POLICIES.find(book.policy)+1)%Maintenance.POLICIES.size()]
	link(L.f("Switch to the %s policy",L.t(policy_label(other))),func():
		book.policy=other
		act(L.f("Maintenance policy: %s.",L.t(policy_label(other))),show_maintenance))
	if technicians==0: lines.append(L.t(Maintenance.NO_TECHNICIAN))
	else: link(L.f("Compare reactive, planned and operator care over %dm",COMPARE_MINUTES),func():
		last_result=policy_comparison()
		show_maintenance())
	if technicians>0 and s().has("business"): link(L.f("Compare the three strategies over %d shifts",HORIZON_SHIFTS),func():
		last_result=horizon_comparison()
		show_maintenance())
	var at: int=machine()
	machine_link(at,show_maintenance)
	if at>=0: link(L.f("Plan service at %s now",station_name(at)),func(): act(Maintenance.plan(model(),at,int(s().minute)),show_maintenance))
	if at>=0: link(L.f("Keep or replace %s",station_name(at)),func(): show_replacement(at))
	if at>=0: link(L.f("Schedule an overhaul of %s",station_name(at)),func(): show_overhaul(at))
	for index in s().stations.size():
		var repeat: int=index
		if Maintenance.recurring(model(),repeat): link(L.f("Investigate the repeat failure at %s",power_name(repeat)),func(): show_recurring(repeat))
	for index in s().stations.size():
		if not s().stations[index].get("broken",false): lines.append("  "+L.f("%s: about %d%% chance of failing in the next %d minutes of work",[station_name(index),roundi(Maintenance.risk(model(),index)*100.0),Maintenance.CHECK_HORIZON]))
	lines.append("")
	lines.append(L.t("MACHINE CRITICALITY · what stops if it fails"))
	for index in s().stations.size():
		var down: Dictionary=Maintenance.consequence(model(),index)
		var line: String=L.f("%s: %s · %d open order(s) need this process, %d with no other machine",[power_name(index),L.t(CRITICALITY_NAMES[Maintenance.criticality(s().stations[index])]),int(down.orders),int(down.stopped)])
		if down.due>=0: line+=" · "+L.f("earliest due minute %d",[int(down.due)])
		var threshold: int=Maintenance.service_threshold(model(),index)
		line+=" · "+(L.t("no planned service") if threshold<0 else L.f("planned service at %d wear",[threshold]))
		if Maintenance.criticality(s().stations[index])=="critical" and int(s().get("supply",{}).get("spares",0))<=0: line+=" · "+L.t("no spare in stock")
		lines.append("  "+line)
	if at>=0:
		for mark in Maintenance.CRITICALITY:
			if mark==Maintenance.criticality(s().stations[at]): continue
			link(L.f("Mark %s %s (%d order(s) stop if it fails)",[power_name(at),L.t(CRITICALITY_NAMES[mark]),int(Maintenance.consequence(model(),at).stopped)]),func(): act(Maintenance.set_criticality(model(),at,mark),show_maintenance))
	lines.append("")
	if book.orders.is_empty(): lines.append(L.t("No work orders yet."))
	var queue: Array=Maintenance.backlog(model())
	for order in queue:
		var line: String=L.f("WO %d · %s · %s · %s · opened %dm ago · %dm down",[int(order.id),L.t(order.kind),power_name(int(order.station)),L.t(order.state),int(s().minute)-int(order.opened),int(order.downtime)])
		if order.has("estimate"): line+=" · "+L.f("planned %dm down",[int(order.estimate)])
		if not order.waiting_for.is_empty(): line+=" · "+L.f("waits for %s",[L.t(order.waiting_for)])
		lines.append("  "+line)
	var queued: Array=queue.filter(func(order): return order.state in ["planned","waiting"])
	for order in queued.slice(1):
		var id: int=int(order.id)
		link(L.f("WO %d: put first (%s)",[id,power_name(int(order.station))]),func(): act(Maintenance.prioritise(model(),id),show_maintenance))
	for line in Maintenance.order_lines(model()).slice(queue.size()): lines.append("  "+L.dynamic(line))
	for order in book.orders:
		if order.state!="restart": continue
		var id: int=int(order.id)
		var station: int=int(order.station)
		var by: int=person(func(index): return Maintenance.qualified(model(),index,station))
		for check in book.checks:
			if order.checks.has(check): continue
			link(L.f("WO %d: confirm %s (%s)",[id,L.dynamic(check),worker_name(by)]),func(): act(Maintenance.record_check(model(),id,check,by),show_maintenance))
		link(L.f("WO %d: restart %s (%s)",[id,station_name(station),worker_name(by)]),func(): act(Maintenance.restart(model(),id,by),show_maintenance))
	back_links()
	finish(lines)

func show_replacement(at: int) -> void:
	begin("MAINTENANCE WORK ORDERS","maintenance")
	var result: Dictionary=Maintenance.keep_or_replace(model(),at)
	var lines: Array=[]
	if result.has("error"): lines.append(L.t(result.error))
	else:
		lines.append(L.f("KEEP OR REPLACE · %s · %d shifts, each with %d minutes of the work now booked",[power_name(at),int(result.shifts),int(result.work_per_shift)]))
		lines.append(L.f("Left alone: about %d%% chance of failing in the next %d minutes of work",[roundi(result.risk_now*100.0),Maintenance.CHECK_HORIZON]))
		for key in ["keep","replace"]:
			var row: Dictionary=result[key]
			lines.append("  "+L.f("%s: cash now %s · %dm out now · carrying %s a shift · expected service %s and %.1f breakdown(s) · %dm down in all · total %s",[
				L.t("Keep and repair") if key=="keep" else L.t("Replace"),L.money(int(row.cash_now)),int(row.downtime_now),L.signed_money(int(row.carry)),
				L.money(int(row.service_cost)),row.breakdowns,int(row.downtime),L.money(int(row.total))]))
		if result.keep.risk_after==result.replace.risk_after: lines.append(L.t("A work order restores the machine to zero wear, so both carry the same breakdown risk afterwards."))
		link(L.f("Keep: plan a work order for %s",station_name(at)),func(): act(Maintenance.plan(model(),at,int(s().minute)),show_maintenance))
		var owner: int=person(anyone)
		if owner>=0: link(L.f("Replace: plan a capital project owned by %s",worker_name(owner)),func(): act(Maintenance.choose_replace(model(),at,str(s().workers[owner].name)),show_maintenance))
	link(L.t("Maintenance work orders"),show_maintenance)
	back_links()
	finish(lines)

func show_recurring(at: int) -> void:
	begin("MAINTENANCE WORK ORDERS","maintenance")
	var history: Array=Maintenance.failures(model(),at)
	var lines: Array=[L.f("REPEAT FAILURE · %s · %d breakdowns on record",[power_name(at),history.size()])]
	for order in history: lines.append("  "+L.f("WO %d · opened %dm ago · %dm down · %s",[int(order.id),int(s().minute)-int(order.opened),int(order.downtime),L.t(order.state)]))
	lines.append(L.f("Evidence: %s",[L.t(Maintenance.CAUSES[Maintenance.true_cause(model(),at)].evidence)]))
	var fitted: Array=s().stations[at].get("cause_fixes",[])
	for cause in Maintenance.CAUSES:
		var spec: Dictionary=Maintenance.CAUSES[cause]
		if cause in fitted:
			lines.append("  "+L.f("Fitted: %s (for %s)",[L.t(spec.fix),L.t(spec.label)]))
			continue
		link(L.f("%s: suspected %s (%s)",[L.t(spec.fix),L.t(spec.label),L.money(Maintenance.CAUSE_COST)]),func(): act(Maintenance.fix_cause(model(),at,cause),show_maintenance))
	lines.append(L.t("A repair restores wear only. The failure keeps coming back until the fix matches the cause."))
	link(L.t("Maintenance work orders"),show_maintenance)
	back_links()
	finish(lines)

func show_overhaul(at: int) -> void:
	begin("MAINTENANCE WORK ORDERS","maintenance")
	var lines: Array=[L.f("OVERHAUL · %s · %dm out · %d spares · %s · booked orders only",[power_name(at),Maintenance.OVERHAUL_TIME,Maintenance.OVERHAUL_SPARES,L.money(Maintenance.OVERHAUL_COST)])]
	for row in Maintenance.overhaul_preview(model(),at):
		var names: Array=row.technicians.map(func(index): return worker_name(index))
		var start: int=int(row.start)
		var when: String=L.t("Next shift") if row.next else L.t("This shift")
		lines.append("  "+L.f("%s: %d order(s) held, %d due before it returns · technician %s for %dm · %d of %d spares in stock",[when,int(row.held),int(row.due_inside),
			", ".join(names) if not names.is_empty() else L.t("none available"),Maintenance.OVERHAUL_TIME,int(row.spares),Maintenance.OVERHAUL_SPARES]))
		if not row.fits: lines.append("    "+L.t("It will not finish before this shift ends."))
		link(L.f("Overhaul %s: %s",[station_name(at),when]),func(): act(Maintenance.plan(model(),at,maxi(start,int(s().minute)),"overhaul"),show_maintenance))
	lines.append(L.t("An overhaul also puts right any underlying cause of repeat failures. Restart needs the usual checks."))
	link(L.t("Maintenance work orders"),show_maintenance)
	back_links()
	finish(lines)

func horizon_comparison() -> Array:
	var result: Dictionary=Maintenance.compare_horizon(model(),HORIZON_SHIFTS)
	if result.has("error"): return [L.t(result.error)]
	var rows: Array=[L.f("STRATEGY COMPARISON · same opening state and luck over %d shifts",HORIZON_SHIFTS)]
	for policy in Maintenance.POLICIES:
		var row: Dictionary=result[policy]
		rows.append("  "+L.f("%s: %dm planned + %dm unplanned downtime · %d breakdown(s) · %d restart(s) · %d delivered · maintenance %s · cash %s",[L.t(policy_label(policy)),
			int(row.planned_downtime),int(row.unplanned_downtime),int(row.breakdowns),int(row.restarts),int(row.completed),L.money(int(row.maintenance_cost)),L.signed_money(int(row.cash))]))
		if not row.complete: rows.append("    "+L.f("Stopped after %d of %d shifts: %s",[int(row.shifts_run),HORIZON_SHIFTS,L.dynamic(row.stop_reason)]))
	return rows

func policy_label(policy: String) -> String:
	return policy.replace("_"," ")

func policy_comparison() -> Array:
	var result: Dictionary=Maintenance.compare_policies(model(),COMPARE_MINUTES)
	if result.has("error"): return [L.t(result.error)]
	var rows: Array=[L.f("COMPARISON · same orders over %dm",COMPARE_MINUTES)]
	for policy in Maintenance.POLICIES:
		var row: Dictionary=result[policy]
		rows.append("  "+L.f("%s: %dm down · %d breakdown(s) · %d planned · %d delivered · %d on time · maintenance %s · cash %s",[L.t(policy_label(policy)),int(row.downtime),int(row.breakdowns),
			int(row.planned),int(row.completed),int(row.on_time),L.money(int(row.maintenance_cost)),L.signed_money(int(row.cash))]))
		var oee: Dictionary=row.oee
		rows.append("    "+L.f("OEE %d%% = availability %d%% × performance %d%% × quality %d%% · operator care %dm",[roundi(oee.oee*100.0),roundi(oee.availability*100.0),
			roundi(oee.performance*100.0),roundi(oee.quality*100.0),int(row.care_minutes)]))
	return rows

# ---------------------------------------------------------------- continuity (MF-040)

func show_continuity() -> void:
	begin("BUSINESS CONTINUITY","continuity")
	var lines: Array=[L.t("BUSINESS CONTINUITY · systems, utilities, transport and supplier disruption")]
	var kind: String=Maintenance.DISRUPTIONS[disruption%Maintenance.DISRUPTIONS.size()]
	var answer: String=Maintenance.RESPONSES[response%Maintenance.RESPONSES.size()]
	var plan: Dictionary=disruption_plan(kind)
	lines.append(L.f("Next drill: %s from minute %d for %dm · response %s",[L.t(DISRUPTION_NAMES[kind]),int(s().minute),30,L.t(RESPONSE_NAMES[answer])]))
	link(L.f("Disruption: %s",L.t(DISRUPTION_NAMES[kind])),func():
		disruption=(disruption+1)%Maintenance.DISRUPTIONS.size()
		show_continuity())
	link(L.f("Response: %s",L.t(RESPONSE_NAMES[answer])),func():
		response=(response+1)%Maintenance.RESPONSES.size()
		show_continuity())
	link(L.t("Schedule it now"),func(): act(Maintenance.disrupt(model(),kind,int(s().minute),30,answer,plan.stations,plan.supplier),show_continuity))
	link(L.f("Compare the three responses over %dm",COMPARE_MINUTES),func():
		last_result=response_comparison(kind,plan)
		show_continuity())
	if s().has("business"): link(L.t("Work without the system"),func(): crisis.show_manual())
	var events: Array=s().get(Maintenance.CONTINUITY,{}).get("events",[])
	lines.append("")
	if events.is_empty(): lines.append(L.t("No disruptions recorded."))
	var boss: int=person(func(index): return Safety.has_authority(model(),index))
	for event in events:
		var line: String=L.f("Disruption %d · %s · %dm–%dm · %s · %s · cost %s",[int(event.id),L.t(DISRUPTION_NAMES.get(event.kind,event.kind)),int(event.start),int(event.end),
			L.t(RESPONSE_NAMES.get(event.response,event.response)),L.t(event.state),L.money(int(event.cost))])
		if event.has("recovered"):
			line+=" · "+L.f("quantities %s · authorisations %s · commitments %s",[L.t("intact" if event.recovered.quantities else "CHANGED"),
				L.t("intact" if event.recovered.authorisations else "CHANGED"),L.t("intact" if event.recovered.commitments else "CHANGED")])
		lines.append("  "+line)
		if event.state=="ended" and not crisis.Crisis.caught_up(s(),event):
			link(L.f("Disruption %d: enter the paper slips",int(event.id)),func(): crisis.show_records())
		elif event.state=="ended":
			var id: int=int(event.id)
			authority_link(L.t("Disruption %d: record recovery (%s)").replace("%d",str(id)),boss,func(): act(Maintenance.recover(model(),id,boss),show_continuity),show_continuity)
	back_links()
	finish(lines)

## Power-only outage (#23): power returning restarts nothing; the player works the three ordered restart steps.
func show_power() -> void:
	begin("POWER OUTAGE AND SAFE RESTART","power")
	var lines: Array=[L.t("POWER OUTAGE AND SAFE RESTART · power returning restarts nothing; verify, inspect, then energise")]
	var data: Dictionary=s().get(Outage.KEY,{"circuits":{},"outages":[]})
	if data.circuits.is_empty():
		link(L.t("Put every machine on circuit Main"),func(): act(Outage.define_circuit(model(),"Main",range(s().stations.size())),show_power))
	for circuit in data.circuits:
		var fed: Array=data.circuits[circuit].map(func(i): return power_name(int(i)))
		lines.append(L.f("Circuit %s feeds %s",[circuit,", ".join(fed)]))
		link(L.f("Cut power on %s now for %dm",[circuit,POWER_DRILL_MINUTES]),func(): act(Outage.schedule(model(),circuit,int(s().minute),POWER_DRILL_MINUTES).text,show_power))
	if data.circuits.is_empty(): lines.append(L.t("No circuits yet."))
	lines.append("")
	var fed_by: Dictionary={}
	for circuit in data.circuits:
		for i in data.circuits[circuit]: fed_by[int(i)]=circuit
	for index in s().stations.size():
		var state: String=L.t("not stopped") if s().stations[index].get("holds",{}).is_empty() else L.f("stopped by %s",hold_causes(index))
		lines.append("  "+L.f("%s · %s · %s",[power_name(index),L.f("circuit %s",fed_by[index]) if fed_by.has(index) else L.t("not wired"),state]))
	lines.append("")
	if data.outages.is_empty(): lines.append(L.t("No power losses recorded."))
	for outage in data.outages:
		var done: Array=outage.steps.keys().map(func(k): return L.t(STEP_NAMES[k]))
		lines.append("  "+L.f("Power loss %d · %s · %s · minutes %d-%d · %d machine-minutes lost · restart %s",[int(outage.id),outage.circuit,L.t(outage.state),int(outage.start),int(outage.end),int(outage.lost),", ".join(done) if not done.is_empty() else L.t("not started")]))
		if outage.state!="restart": continue
		var id: int=int(outage.id)
		var step: String=Outage.STEPS[outage.steps.size()] if outage.steps.size()<Outage.STEPS.size() else ""
		if step.is_empty(): continue
		var by: int=person(func(index): return true if step=="inspect_machines" else Safety.has_authority(model(),index))
		authority_link(L.t("Power loss %d: %s (%s)").replace("%d: %s","%d: %s" % [id,L.t(STEP_NAMES[step])]),by,func(): act(Outage.restart_step(model(),id,step,by).text,show_power),show_power)
	wiring_links(data.circuits,fed_by)
	back_links()
	finish(lines)

## Map machines to circuits: pick unwired machines, then save. The sim never rewires a saved circuit.
func wiring_links(circuits: Dictionary, fed_by: Dictionary) -> void:
	var free: Array=range(s().stations.size()).filter(func(i): return not fed_by.has(i))
	wiring=wiring.filter(func(i): return i in free)
	if free.is_empty() or circuits.size()>=Outage.MAX_CIRCUITS: return
	var spare: Array=Array("ABCDEFGHI".split("")).filter(func(letter): return not circuits.has(letter))
	var name: String=spare[0]
	for index in free:
		link(L.f("Take %s off circuit %s" if index in wiring else "Add %s to circuit %s",[power_name(index),name]),func():
			if index in wiring: wiring.erase(index)
			else: wiring.append(index)
			show_power())
	if not wiring.is_empty():
		link(L.f("Save circuit %s with %d machine(s); its wiring is then fixed",[name,wiring.size()]),func(): act(Outage.define_circuit(model(),name,wiring),show_power))

func disruption_plan(kind: String) -> Dictionary:
	var stations: Array=[]
	if kind=="utilities" and machine()>=0: stations=[machine()]
	var supplier: String=str(model().SUPPLIERS[0].name) if kind=="supplier" else ""
	return {"stations":stations,"supplier":supplier}

func response_comparison(kind: String, plan: Dictionary) -> Array:
	var result: Dictionary=Maintenance.compare_responses(model(),kind,int(s().minute),30,COMPARE_MINUTES,plan.stations,plan.supplier)
	if result.has("error"): return [L.dynamic(result.error)]
	var rows: Array=[L.f("COMPARISON · %s · same orders over %dm",[L.t(DISRUPTION_NAMES[kind]),COMPARE_MINUTES])]
	for answer in Maintenance.RESPONSES:
		var row: Dictionary=result[answer]
		var intact: bool=row.integrity.get("quantities",true) and row.integrity.get("authorisations",true) and row.integrity.get("commitments",true)
		rows.append("  "+L.f("%s: %d released · %d delivered · %d on time · response cost %s · cash %s · records %s",[L.t(RESPONSE_NAMES[answer]),int(row.released),int(row.completed),
			int(row.on_time),L.money(int(row.cost)),L.signed_money(int(row.cash)),L.t("intact" if intact else "CHANGED")]))
	return rows

## Name-after-assessment cases (name_after_cases.gd): the problem first; the method is named only once shown.
func show_name_after_cases() -> void:
	begin("PROBLEMS TO SOLVE","name_after_cases")
	var lines: Array=[L.t("PROBLEMS TO SOLVE · show what you would do; the method is named afterwards")]
	for id in NameAfter.active(model()):
		var c: Dictionary=NameAfter.case_of(id)
		lines.append("")
		lines.append(L.dynamic(NameAfter.shown_name(model(),id)))
		lines.append(L.dynamic(c.problem))
		if NameAfter.done(model(),id): lines.append(L.dynamic(c.source))
		elif c.has("options"):
			for i in c.options.size(): link(L.dynamic(c.options[i].label),func(): act(NameAfter.submit(model(),id,i),show_name_after_cases))
		else: link(L.t("Check my work against the evidence"),func(): act(NameAfter.submit(model(),id),show_name_after_cases))
		if id=="kaizen" and s().has(Kaizen.KEY): link(L.t("Kaizen event"),show_kaizen)
		if id=="gemba" and s().has(Gemba.KEY): link(L.t("Gemba walk"),show_gemba)
	back_links()
	finish(lines)

var kaizen_expected: int=2
var owner_pick: int=0

func owner_name() -> String:
	return str(s().workers[owner_pick%s().workers.size()].name)

## Kaizen event board (kaizen_event.gd): team, observation, experiments with measured before/after, standard, report-out, follow-up.
func show_kaizen() -> void:
	begin("KAIZEN EVENT","kaizen")
	var lines: Array=Kaizen.lines(model()).map(func(x): return L.dynamic(x))
	var b: Dictionary=s()[Kaizen.KEY]
	var back: Callable=show_kaizen
	if int(b.opened)<0:
		for i in s().workers.size():
			if i not in b.team: link(L.f("Add %s to the team",str(s().workers[i].name)),func(): act(Kaizen.join(model(),i),back))
		link(L.t("Open the time-boxed event"),func(): act(Kaizen.open(model()),back))
	elif int(b.closed)<0:
		var area: Dictionary=Kaizen.area(model())
		for item in area.items:
			var id: String=item.id
			if id not in b.observed: link(L.f("Observe %s at the bench",L.t(item.name)),func(): act(Kaizen.observe(model(),id),back))
			elif item.state=="floor":
				link(L.f("Plan: remove %s if unused",L.t(item.name)),func(): act(Kaizen.plan(model(),id,"sort",kaizen_expected),back))
				link(L.f("Plan: give %s a location",L.t(item.name)),func(): act(Kaizen.plan(model(),id,"set",kaizen_expected),back))
		link(L.f("Expected saving per task: %d min (change)",kaizen_expected),func(): kaizen_expected=kaizen_expected%5+1; show_kaizen())
		link(L.t("Run the planned trial and measure"),func(): act(Kaizen.trial(model()),back))
		link(L.f("Sustain owner: %s (change)",owner_name()),func(): owner_pick+=1; show_kaizen())
		link(L.t("Update the standard and audit"),func(): act(Kaizen.standardise(model(),owner_name()),back))
		link(L.t("Report out to the team"),func(): act(Kaizen.report_out(model()),back))
	elif b.follow.is_empty(): link(L.t("Follow up a shift later"),func(): act(Kaizen.follow_up(model()),back))
	back_links()
	finish(lines)

## #1307: the inherited unfinished improvement, promised order and workaround, and the two ways to take the workaround away.
func show_inherited() -> void:
	begin("INHERITED OPENING","inherited")
	var book: Dictionary=s()[Inherited.KEY]
	var lines: Array=[L.f("Unfinished improvement: %s",L.dynamic(book.improvement)),L.f("Promised order: %s",L.job(s().jobs[int(book.order)].name)),
		L.f("Workaround: %s",L.dynamic(book.workaround)) if book.present else L.t("The workaround is gone.")]
	if book.inspected: lines.append(L.f("Cause: %s",L.dynamic(book.cause)))
	if book.present:
		if not book.inspected: link(L.t("Inspect the workaround"),func(): act(Inherited.inspect(model()),show_inherited))
		link(L.t("Remove the workaround"),func(): act(Inherited.remove(model()),show_inherited))
	for row in Inherited.TEXT.keys().filter(func(event): return book.history.any(func(entry): return entry.event==event)): lines.append("· "+L.t(Inherited.TEXT[row]))
	back_links()
	finish(lines)

## #669: the walk itself is on the floor (claim_hunt.gd).
func check_claim(about: int=-1) -> void:
	main.report_panel.hide() # first: an open page hides the walk's bar
	if not main.hud.claims.walking(): main.hud.claims.start(about)

## Gemba walk notebook (gemba_walk.gd): customer promise first, then upstream; facts, testimony and inference stay apart.
func show_gemba() -> void:
	begin("GEMBA WALK","gemba")
	var lines: Array=Gemba.lines(model()).map(func(x): return L.dynamic(x))
	var b: Dictionary=s()[Gemba.KEY]
	var back: Callable=show_gemba
	var data: Dictionary=Gemba.data()
	link(L.t("Check a claim on the floor"),func(): check_claim())
	if int(b.started)<0: link(L.t("Start at the customer promise"),func(): act(Gemba.start(model()),back))
	else:
		link(L.t("Go to the waiting order"),func(): act(Gemba.observe(model(),"order"),back))
		link(L.t("Go to the receiving dock"),func(): act(Gemba.observe(model(),"dock"),back))
		link(L.t("Go to the machine"),func(): act(Gemba.observe(model(),"machine"),back))
		for p in data.prompts:
			var id: String=p.id
			link(L.dynamic(p.text),func(): act(Gemba.ask(model(),id),back))
		for h in data.hypotheses:
			var id: String=h.id
			link(L.t("I think: ")+L.dynamic(h.text),func(): act(Gemba.hypothesise(model(),id),back))
		link(L.t("Check the hypothesis against the ledger"),func(): act(Gemba.verify(model()),back))
		link(L.f("Owner: %s (change)",owner_name()),func(): owner_pick+=1; show_gemba())
		for a in data.actions:
			var id: String=a.id
			link(L.t("Agree within 60 min: ")+L.dynamic(a.text),func(): act(Gemba.agree(model(),id,owner_name(),60),back))
		link(L.t("Return to the order and revisit"),func(): act(Gemba.revisit(model()),back))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- performance trend (#113)

const TREND_ROWS=[["oee","OEE"],["throughput","Throughput"],["lead","Lead time"],["yield","First-pass yield"],["adherence","Schedule adherence"]]

func show_performance() -> void:
	begin("PERFORMANCE TREND","performance")
	var now: Dictionary=Trend.measure(model())
	var book: Array=s().get(Trend.KEY,[])
	var lines: Array=[L.t("PERFORMANCE TREND · five measures per shift, from simulation events")]
	lines.append(L.t("Each shift is measured from its own start. n/a means nothing was measured, never a perfect score. Throughput and lead time count delivered customer orders; yield and adherence count orders, not parts."))
	lines.append("")
	for pair in TREND_ROWS:
		var name: String=pair[0]
		var line: String=L.f("%s: %s now",[L.t(pair[1]),Trend.fmt(now,name)])
		if not book.is_empty(): line+=" · "+L.f("last shift %s (%s)",[Trend.fmt(book.back(),name),L.t(Trend.trend(now,book.back(),name))])
		lines.append(line)
		if name=="oee" and now.oee is Dictionary: lines.append("    "+L.f("availability %s · performance %s · quality %s. A broken, serviced or stopped machine lowers availability.",[Trend.percent(now.oee.availability),Trend.percent(now.oee.performance),Trend.percent(now.oee.quality)]))
		var past: Array=book.slice(maxi(0,book.size()-4)).map(func(row): return Trend.fmt(row,name))
		if not past.is_empty(): lines.append("    "+L.f("Recent shifts, oldest first: %s",", ".join(past)))
	lines.append("")
	lines.append(L.f("%d delivered · %d orders due, %d on time · %d machine-minutes planned, %d worked",[int(now.deliveries),int(now.due),int(now.met),int(now.planned),int(now.run)]))
	lines.append("")
	lines.append(L.t("CONTROL CHART · share of orders failing their first inspection"))
	var chart: Dictionary=Trend.chart(model())
	if not chart.valid: lines.append(L.f("No limits yet: finish shifts until at least %d first inspections include some failures.",int(chart.need)))
	else:
		lines.append(L.f("Baseline %s (%d of %d, up to shift %d). A point outside its limits is a signal to look for a cause; inside them is noise.",[Trend.percent(chart.center),int(chart.base.fails),int(chart.base.checks),int(chart.base.shift)]))
		for point in chart.points:
			lines.append("  "+L.f("%s: %d of %d = %s · limits %s to %s · %s",[L.f("Shift %d",int(point.shift)) if int(point.shift)>0 else L.t("This shift so far"),int(point.fails),int(point.checks),
				Trend.percent(point.proportion),Trend.percent(point.lower),Trend.percent(point.upper),L.t("inside limits") if point.signal=="none" else L.t("SIGNAL above") if point.signal=="above" else L.t("SIGNAL below")]))
	back_links()
	finish(lines)
	# Only the shares in per cent share one axis; throughput and lead time have other units and stay in the text.
	var shares: Array=TREND_ROWS.filter(func(pair): return pair[0] in ["oee","yield","adherence"])
	var history: Array=(book+[now]).map(func(row): return {"shift":int(row.get("shift",0)),"values":shares.map(func(pair):
		var value=row.get(pair[0])
		return value.oee if value is Dictionary else value)})
	main.session_panels.add_chart(null if book.is_empty() else PageChart.trend(L.t("Shares by shift"),shares.map(func(pair): return L.t(pair[1])),history),
		L.t("No trend to draw yet: finish a shift and it becomes the first point."))
	# Without limits the text above says how many inspections are still missing.
	if chart.valid and not chart.points.is_empty(): main.session_panels.add_chart(PageChart.control(L.t("Control chart: orders failing their first inspection"),chart.points,chart.center))

# ---------------------------------------------------------------- sites (#293 #294)

var move_offer: String=""
var move_sell: Array=[]

func site_line(entry: Dictionary) -> String:
	return L.f("%s · %d × %d tiles · %s · deposit %s, price %s, rent %s a shift, fit-out %s",[L.dynamic(str(entry.name)),int(entry.width),int(entry.height),
		L.t("leased") if entry.tenure=="lease" else L.t("bought"),L.money(int(entry.deposit)),L.money(int(entry.price)),L.money(int(entry.rent)),L.money(Sites.FIT_OUT_PER_TILE*Sites.tiles(entry))])

## The first pin is the current floor. Other pins follow the available listings.
func site_board(here: String, offers: Array, actions: Array) -> void:
	if offers.is_empty(): return
	var panels=main.session_panels
	var board=HBoxContainer.new()
	board.name="DistrictListings"
	panels.briefing.add_child(board)
	var district=preload("res://game/render/campaign_map_art.gd").new()
	district.site_names.append(here)
	for offer in offers: district.site_names.append(L.dynamic(str(offer.name)))
	board.add_child(district)
	district.custom_minimum_size=Vector2(320,152)
	district.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in district.hotspots.size():
		district.hotspots[i].visible=i<=offers.size()
	var cards=VBoxContainer.new()
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.size_flags_stretch_ratio=1.5
	board.add_child(cards)
	panels.cell(cards,"1   "+here+"   /   "+L.t("Current site"),"184c46","fff4d4")
	for i in offers.size():
		var offer: Dictionary=offers[i]
		var title="%d   %s   /   %d × %d" % [i+2,L.dynamic(str(offer.name)),offer.width,offer.height]
		var terms=L.f("%s upfront · %s rent per shift",[L.money(Sites.outlay(offer)),L.money(int(offer.rent))])
		panels.cell(cards,title+"\n"+terms,"f7ebd0" if i%2==0 else "d6e7e3","233834")
		for action in actions[i]:
			action.tooltip_text=site_line(offer)
			action.focus_entered.connect(func(): district.selected_site=i+1)
	district.site_selected.connect(func(index):
		if index>0 and index<=actions.size(): actions[index-1][0].grab_focus())
	panels.briefing.show()

func show_sites() -> void:
	begin("SITES","sites")
	var here: Dictionary=Sites.record(s(),Sites.current(s()))
	var name: String=str(here.get("name","Main site"))
	var lines: Array=[L.t("SITES · relocate the business or run a second site")]
	lines.append(L.f("Running %s · %d × %d tiles · %d%% of the floor used",[L.dynamic(name),model().site_width(),model().site_height(),Sites.used_percent(model())]))
	var warning: String=Sites.warning(model())
	if not warning.is_empty(): lines.append(warning)
	if Sites.moving(s()):
		var move: Dictionary=s()[Sites.KEY].move
		lines.append(L.f("Moving to %s: the floor is closed until minute %d.",[L.dynamic(str(Sites.offer(str(move.offer)).name)),int(move.finish)]))
		back_links()
		finish(lines)
		return
	for entry in s().get(Sites.KEY,{}).get("list",[]):
		if str(entry.id)==Sites.current(s()): continue
		lines.append(L.f("Also yours: %s · %d × %d tiles · %s rent a shift",[L.dynamic(str(entry.name)),int(entry.width),int(entry.height),L.money(int(entry.rent))]))
		lines.append(L.f("  It runs on the same clock: %d order(s) in production there, using its own stock first.",s().jobs.filter(func(job): return str(job.get("site",""))==str(entry.id) and not model().OrderStatus.is_unreleased(job) and job.status!="Delivered").size()))
		link(L.f("Switch to %s",L.dynamic(str(entry.name))),func(): act(Sites.switch(model(),str(entry.id)),show_sites))
	lines.append("")
	lines.append(L.t("SITE MARKET"))
	var listings=Sites.offers(s())
	var actions=[]
	for entry in listings:
		lines.append(site_line(entry))
		var move_button=link(L.f("Relocate to %s",L.dynamic(str(entry.name))),func():
			move_offer=str(entry.id)
			move_sell=[]
			show_move())
		var add_button=link(L.f("Open %s as a second site",L.dynamic(str(entry.name))),func(): act(Sites.open_site(model(),str(entry.id)),show_sites))
		actions.append([move_button,add_button])
	site_board(L.dynamic(name),listings,actions)
	var others: Array=Sites.site_ids(s()).filter(func(id): return id!=Sites.current(s()) and not Sites.record(s(),str(id)).is_empty())
	if not others.is_empty():
		lines.append("")
		lines.append(L.t("ORDERS NOT YET RELEASED · choose which site takes each"))
		for index in Sites.routable(model()).slice(0,8):
			lines.append(L.f("%s · makes at %s",[L.dynamic(str(s().jobs[index].name)),L.dynamic(str(Sites.record(s(),Sites.order_site(model(),index)).name))]))
			for id in [Sites.current(s())]+others:
				if str(id)!=Sites.order_site(model(),index): link(L.f("Send %s to %s",[L.dynamic(str(s().jobs[index].name)),L.dynamic(str(Sites.record(s(),str(id)).name))]),func(): act(Sites.send_order(model(),index,str(id)),show_sites))
	back_links()
	finish(lines)

func show_move() -> void:
	begin("RELOCATE","sites")
	var entry: Dictionary=Sites.offer(move_offer)
	var plan: Dictionary=Sites.quote(model(),move_offer,move_sell)
	var lines: Array=[L.f("RELOCATE TO %s",L.dynamic(str(entry.name)).to_upper()),L.t("Choose which machines move and which are sold. Crew, stock, orders and history come with you.")]
	lines.append(str(plan.summary) if plan.ok or not str(plan.summary).is_empty() else str(plan.error))
	if not plan.ok: lines.append(str(plan.error))
	for index in s().stations.size():
		var selling: bool=index in move_sell
		var label: String=station_name(index)
		link(L.f("Sell %s",label) if not selling else L.f("Move %s instead",label),func():
			if selling: move_sell.erase(index)
			else: move_sell.append(index)
			show_move())
		lines.append(L.f("%s · %s",[label,L.t("sold") if selling else L.t("moves")]))
	if plan.ok: link(L.t("Confirm the move"),func(): act(Sites.start_move(model(),move_offer,move_sell),show_sites))
	link(L.t("Back to sites"),show_sites)
	back_links()
	finish(lines)

# ---------------------------------------------------------------- order amplification (#134)

func show_bullwhip() -> void:
	begin("ORDER AMPLIFICATION","bullwhip")
	var demand: Array=Bullwhip.customer(bullwhip_pattern)
	var run: Dictionary=Bullwhip.run(demand,bullwhip_policy)
	var lines: Array=[L.t("ORDER AMPLIFICATION · four tiers, twelve periods, orders from a stated ordering rule")]
	lines.append(L.t("Fictional teaching parameters. Each tier starts with 100 on hand, 100 inbound and 100 ordered. Orders reach upstream next period and shipments reach downstream next period. Amplification here comes from the ordering rule; it is not a claim that real supply chains always amplify."))
	lines.append(L.f("Customer demand: %s. Ordering rule: %s.",[L.t("99 and 101 alternating") if bullwhip_pattern=="alternating" else L.t("constant 100"),L.t("target follows current demand (200 plus demand)") if bullwhip_policy=="adaptive" else L.t("fixed target of 300")]))
	lines.append(L.f("Measured over the last %d periods, declared before the run. Early periods show the start-up transient.",[Bullwhip.WINDOW]))
	lines.append("")
	for i in Bullwhip.TIERS.size():
		var series: Array=run.orders[i]
		lines.append(L.f("%s: order variance %.0f, amplification vs customer %s · orders %s",[L.t(Bullwhip.TIERS[i]),Bullwhip.variance(series),L.t(Bullwhip.ratio_text(Bullwhip.ratio(series,demand))),", ".join(series.map(func(v): return str(v)))]))
	lines.append("")
	lines.append(L.f("Units held (stock plus in transit) reconcile every period: %s. Largest backlog: %d.",[L.t("yes") if run.reconciled else L.t("NO"),run.peak_backlog.max()]))
	main.report_links.add_child(BullwhipChart.new(demand,run.orders,Bullwhip.TIERS))
	link(L.t("Switch customer demand"),func(): bullwhip_pattern="constant" if bullwhip_pattern=="alternating" else "alternating"; show_bullwhip())
	link(L.t("Switch ordering rule"),func(): bullwhip_policy="fixed" if bullwhip_policy=="adaptive" else "adaptive"; show_bullwhip())
	back_links()
	finish(lines)
