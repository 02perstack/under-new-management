extends "res://tests/test_case.gd"
## The SAFETY AND QUALITY DESK pages in the real game (main.tscn), driven only by their link buttons.
##
## MF-026 MF-028  SAFETY REPORTS: a report stops one machine; escalation climbs while nobody owns it; restart
##                is refused until owner, action and evidence exist; verification waits for the next shift and
##                a failed check stops the machine again.
## MF-024 MF-025  HAZARDS AND EGRESS: a pallet at a service side is a named STOP warning that holds the machine
##                until it is moved; a hazard area offers controls that are compared and applied.
## MF-023         TRAFFIC: the study reports steps, exposure and crossings for the next hour; on a fleet site the
##                warnings are the planner's, and the Ghost layout is compared from the same start.
## MF-015 HF-27   QUALITY GATES: setup approval is recorded against a calibrated gauge; a sampled order fails, the NCR is contained, every linked order is disposed,
##                and correction and prevention are recorded.
## MF-016         MAINTENANCE: planned service runs to restart, each restart check is confirmed and the machine
##                restarts; planned and breakdown are compared on the same orders.
## PX-076         LOT CORRECTIVE ACTION: owner and measure are named and changed from the lot report,
##                review waits for the next shift, and later evidence reopens a verified action.
## MF-040         CONTINUITY: three responses compared, a disruption scheduled and recovery recorded with the
##                integrity check.

const Model=preload("res://game/sim/simulation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const QualityGates=preload("res://game/sim/quality_gates.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const L=preload("res://game/ui/localization.gd")
const Leadership=preload("res://game/sim/leadership_cases.gd")
const SandboxReplay=preload("res://game/sim/sandbox_replay.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const PageChart=preload("res://game/ui/page_chart.gd")

var game

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

## Presses the first link whose label starts with `prefix`; a missing link is a failure.
func press(prefix: String) -> bool:
	for button in links():
		if button.text.begins_with(prefix):
			button.pressed.emit()
			return true
	check(false,"link '%s' is offered; have %s" % [prefix,str(links().map(func(button): return button.text))])
	return false

func has_link(prefix: String) -> bool:
	return links().any(func(button): return button.text.begins_with(prefix))

func page() -> String:
	return game.report_text.text

## The visible answer above the Back button; the floor's own status line is hidden behind the page.
func answer() -> String:
	var line: Label=game.report_panel.find_child("ResultLine",true,false)
	return line.text if line.is_visible_in_tree() else ""

func tick(minutes: int) -> void:
	for minute in minutes: game.model.tick()

func fresh() -> void:
	game.model=Model.new()
	game.model.start_business(1)
	game.ghost=game.model.copy_model()
	game.model.tick()
	game.refresh()

func run() -> void:
	L.install()
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	nobody_named()
	reports()
	hazards()
	traffic()
	leadership_page()
	await sandbox_trade_off()
	await fleet_traffic()
	quality()
	quality_manager_pages()
	maintenance()
	performance_trend()
	order_amplification()
	continuity()
	power()
	circuits()
	await lot_corrective_action()
	supplier_page()
	if failures.is_empty():
		print("PASS: safety and quality desk pages: reports, hazards, traffic, quality gates, maintenance, continuity and lot corrective action (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

## Owner, 2 January 2027: nobody restarts a machine because nobody was named.
func nobody_named() -> void:
	fresh()
	var model=game.model
	var at_work: Array=range(model.s.workers.size()).filter(func(index): return Safety.present(model,index))
	model.s.business.lead=-1
	check(at_work.size()>1 and not at_work.any(func(index): return Safety.has_authority(model,index)),"without a name nobody at work may approve a restart")
	game.operations_desk.open_desk()
	press("Safety reports")
	press("Raise report at Cutting")
	press("Report 1: investigate")
	press("Report 1: record corrective action")
	press("Report 1: Mara records the evidence")
	check(game.report_links.get_children().all(func(link): return not link is Button or link.is_queued_for_deletion() or not link.text.contains("authorise restart")),"no button that would be refused")
	press("Name who may approve a restart")
	check(page().contains("The machine stays off"),"the page says why")
	press("Name Mara as business lead")
	check(model.s.business.lead==0 and Safety.has_authority(model,0) and not Safety.has_authority(model,at_work[1]),"one named person may, and nobody else")
	press("Report 1: authorise restart (Mara)")
	check(Safety.reports(model.s)[0].has("restart") and not model.s.stations[0].has("holds"),"with a name the machine starts again")

func reports() -> void:
	fresh()
	game.model.name_business_lead(0)
	game.operations_desk.open_desk()
	press("Safety reports")
	check(page().contains("not legal advice"),"the safety page says what the exercise rests on (#439)")
	press("Raise report at Cutting")
	var stations: Array=game.model.s.stations
	check(stations[0].get("holds",{}).has("report"),"the report stops Cutting")
	check(range(1,stations.size()).all(func(i): return not stations[i].has("holds")),"other machines keep working")
	tick(3)
	game.operations_desk.show_reports()
	check(page().contains("Escalated at") and page().contains("Owner"),"an unowned report escalates to the owner")
	press("Report 1: authorise restart")
	check(not Safety.reports(game.model.s)[0].has("restart") and stations[0].holds.has("report"),"restart is refused before investigation, action and evidence")
	press("Report 1: investigate")
	press("Report 1: record corrective action")
	press("Report 1: Mara records the evidence")
	press("Report 1: authorise restart")
	var record: Dictionary=Safety.reports(game.model.s)[0]
	check(record.has("restart") and not stations[0].has("holds"),"restart lifts the stop once the evidence is in")
	press("Report 1: verify the correction held")
	check(not record.has("verified"),"verification waits for the next shift")
	game.model.s.minute=int(record.restart.verify_from)
	game.operations_desk.show_reports()
	press("Report 1: the correction did not hold")
	check(not record.has("restart") and stations[0].get("holds",{}).has("report") and record.history.size()==1,"a failed check stops the machine again and keeps the history")
	check(page().contains("Earlier correction failed"),"the page shows the failed correction")
	press("Report 1: record corrective action")
	press("Report 1: Mara records the evidence")
	press("Report 1: authorise restart")
	check(not record.has("restart") and stations[0].holds.has("report"),"after a failed correction the supervisor cannot restart alone (#438)")
	press("Report 1: escalate, and as owner send it back")
	check(not record.has("action") and stations[0].holds.has("report"),"the owner sends the fix back and the stop stays")
	press("Report 1: record corrective action")
	press("Report 1: Mara records the evidence")
	press("Report 1: escalate, and as owner approve")
	press("Report 1: authorise restart")
	check(record.has("restart") and not stations[0].has("holds"),"the owner's approval lets the restart through")
	game.model.s.minute=int(record.restart.verify_from)
	game.operations_desk.show_reports()
	press("Report 1: verify the correction held")
	game.operations_desk.show_reports()
	check(page().contains("follow-through") and page().contains("1 checked fix"),"the reports page shows the follow-through rate")
	press("Supervisor authority and follow-through")
	check(page().contains("MAY DO ALONE") and page().contains("MUST GO TO THE OWNER") and page().contains("separate from any legal right") and page().contains("Not reviewed by a qualified person"),"the authority page states the limits, labelled and kept apart from law")

func hazards() -> void:
	fresh()
	game.operations_desk.show_hazards()
	press("Leave a pallet at the service side of Cutting")
	check(Hazards.preflight(game.model).any(func(warning): return warning.stop),"the pallet is a STOP warning")
	check(page().contains("STOP · ") and game.model.s.stations[0].get("holds",{}).has("obstruction"),"the warning is listed and Cutting holds")
	press("Move Pallet of blanks to a clear tile")
	check(not game.model.s.stations[0].get("holds",{}).has("obstruction"),"moving the pallet clears the hold")
	press("Record Manual lifting and repetition at Cutting")
	check(game.model.s.get(Hazards.KEY,{}).get("areas",[]).size()==1,"the hazard area is recorded")
	press("Compare Vacuum lift assist")
	check(page().contains("never stood idle"),"a control whose install never fits the shift says so")
	press("Compare Job rotation and team lifts")
	check(page().contains("COMPARISON") and page().contains("Exposure change") and page().contains("not an engineering"),"the comparison runs on the same orders with the disclaimer")
	press("Apply Job rotation and team lifts")
	check(game.model.s[Hazards.KEY].areas[0].controls.has("rotation") or not game.model.s[Hazards.KEY].areas[0].controls.is_empty(),"the workflow control is applied")
	check(not has_link("Apply Job rotation"),"an applied control is no longer offered")
	press("Mark the emergency route along the receiving row")
	check(not game.model.s[Hazards.KEY].get("egress",[]).is_empty(),"the emergency route is marked")

func traffic() -> void:
	fresh()
	var before: String=JSON.stringify(game.model.s)
	game.operations_desk.show_traffic()
	press("Run the study for the next 1h")
	check(page().contains("1h studied") and page().contains("exposure minute"),"the study reports the next hour")
	check(JSON.stringify(game.model.s)==before,"the study runs on a copy")

## #1279-#1281: the control plan, cost of quality and process audit by their links.
func quality_manager_pages() -> void:
	fresh()
	game.model.s.workers[1].role="quality"
	game.operations_desk.show_quality()
	press("Set up an inspection gate")
	game.operations_desk.show_quality()
	press("Control plan at Inspection gate: First piece only")
	check(page().contains("Control plan: First piece only") and page().contains("escaped to final inspection"),"the desk shows minutes against escapes")
	press("Calibrate Caliper set")
	game.operations_desk.show_quality_costs()
	pareto_page()
	press("Show the records: Appraisal")
	check(page().contains("Gauge calibration at "),"a cost class opens to its records")
	press("Close this cost period")
	check(page().contains("period before"),"the next period shows beside the last")
	game.operations_desk.show_process_audit()
	press("Approve a new instruction revision")
	press("Audit this station")
	check(page().contains("Audit 1 at"),"the audit reports observed against approved")
	press("Audit 1: raise a finding")
	press("Audit 1: record the correction")
	press("Audit 1: record prevention")
	check(page().contains("Finding closed"),"the finding closes through both steps")

func drawn_charts() -> Array:
	return game.session_panels.briefing.get_children().filter(func(part): return part.get_script()==PageChart and not part.is_queued_for_deletion())

func advice() -> String:
	return "\n".join(game.session_panels.briefing.get_children().filter(func(part): return part is Label and not part.is_queued_for_deletion()).map(func(part): return part.text))

## The Pareto chart of lesson DA1 on the player's own records: one bar, a failure behind it, a tie, many kinds, none.
func pareto_page() -> void:
	var desk=game.operations_desk
	var charts: Array=drawn_charts()
	check(charts.size()==1 and charts[0].kind=="plot" and charts[0].data.marks.map(func(one): return [one.label,one.value,one.share])==[["Calibration",float(QualityGates.CALIBRATION_COST),100.0]],"one cost is one bar in the lesson's own chart")
	check(advice().contains("Tallest bar: Calibration") and advice().contains("No failure has cost money yet"),"with checks only, the page finds no fault to hunt")
	for i in 2: game.model.s.jobs[i].price=500
	game.model.s.jobs[0].returned_at=0
	desk.show_quality_costs()
	check(drawn_charts()[0].data.marks.map(func(one): return one.label)==["Returns","Calibration"],"dearest first")
	check(page().contains("Returns (External failure): $500 · running share "),"the bars stand in the text too")
	check(advice().contains("Do next: press \"Show the records: External failure\"") and has_link("Show the records: External failure"),"the page names the button that comes next")
	var spent=game.model.s.jobs[1].get("cost_cents")
	game.model.s.jobs[1].merge({"replaces":0,"cost_cents":50000},true)
	desk.show_quality_costs()
	check(advice().contains("These failures cost the same: Replacements, Returns."),"two equal failures are both named")
	game.model.s.jobs[0].erase("returned_at")
	game.model.s.jobs[1].erase("replaces")
	if spent==null: game.model.s.jobs[1].erase("cost_cents")
	else: game.model.s.jobs[1].cost_cents=spent
	desk.show_quality_costs()
	var many: Array=range(8).map(func(i): return {"name":"Scrap","class":"internal","cents":800-100*i,"share":0.0})
	var chart=desk.pareto_chart(many)
	var marks: Array=chart.data.marks
	chart.free()
	check(marks.size()==desk.PARETO_BARS and marks[-1].label=="Other" and marks[-1].value==6.0 and marks[-1].share==100.0,"past six kinds the smallest share the last bar: "+str(marks))
	check(desk.pareto_chart([])==null and desk.pareto_lines([]).is_empty() and desk.pareto_next([]).is_empty(),"nothing recorded, nothing drawn")

func quality() -> void:
	fresh()
	game.operations_desk.show_quality()
	press("Set up an inspection gate")
	game.model.s.workers[1].role="quality"
	game.model.s.business.lead=2  # concessions (use as is) need the business lead
	# HF-27: setup approval is its own record, refused against an out-of-date gauge.
	game.operations_desk.show_quality()
	check(page().contains("Setup not approved"),"a new gate starts with its setup unapproved")
	var gauge: Dictionary=QualityGates.gauge(game.model,"Caliper set")
	gauge.calibrated_at=-1000
	check(QualityGates.approve_setup(game.model,"G1",1,"First piece").begins_with("Calibrate Caliper set"),"a setup cannot be approved against an overdue gauge")
	check(QualityGates.approve_setup(game.model,"G1",0,"First piece").begins_with("The quality lead"),"only a quality or business lead approves a setup")
	gauge.calibrated_at=int(game.model.s.minute)
	press("Approve the setup at Inspection gate")
	var approval: Dictionary=QualityGates.setup_approval(game.model,"G1")
	check(approval.get("gauge","")=="Caliper set" and int(approval.get("minute",-1))==int(game.model.s.minute) and page().contains("Setup approved by "),"the approval names who, when, the gauge and the evidence")
	check(game.model.validate_state(),"the approval record is valid state")
	var crafted: Dictionary=game.model.s.duplicate(true)
	crafted[QualityGates.KEY].approvals[0].gate="G9"
	check(not QualityGates.valid_state(crafted),"an approval for a missing gate is rejected")
	var waiting: Array=[]
	for minute in 400:
		waiting=game.model.s.jobs.filter(func(job): return job.has("gate_due"))
		if not waiting.is_empty() or game.model.shift_ended(): break
		game.model.tick()
	check(not waiting.is_empty(),"an order reaches the gate")
	if waiting.is_empty(): return
	var order: int=int(waiting[0].id)
	game.operations_desk.show_quality()
	press("Order %02d: record a failure" % (order+1))
	var ncrs: Array=game.model.s[QualityGates.KEY].ncrs
	check(ncrs.size()==1 and page().contains("NCR 1"),"the failure opens an NCR shown with its genealogy")
	if ncrs.is_empty(): return
	press("NCR 1: hold the linked lots")
	check(ncrs[0].has("containment"),"the NCR is contained")
	# The failed order is reworked at its stopping point; orders not yet started need another disposition.
	for linked in ncrs[0].orders:
		for kind in ["rework","scrap","use as is"]:
			if ncrs[0].dispositions.any(func(entry): return int(entry.order)==int(linked)): break
			press("NCR 1 · order %02d: %s" % [int(linked)+1,kind])
	check(ncrs[0].dispositions.any(func(entry): return int(entry.order)==order and entry.kind=="rework"),"the failed order is reworked")
	check(ncrs[0].dispositions.size()==ncrs[0].orders.size(),"every linked order is disposed")
	press("NCR 1: record the correction")
	press("NCR 1: record prevention")
	check(ncrs[0].has("correction") and ncrs[0].has("prevention") and page().contains("verify from"),"correction and prevention are recorded with a later verification")

func maintenance() -> void:
	fresh()
	game.selected_station=-1
	game.operations_desk.show_maintenance()
	check(not has_link("Use work orders") and page().contains("Work orders need a maintenance technician"),"a crew without a technician cannot switch on work orders that would never finish")
	Maintenance.configure(game.model,{})
	game.operations_desk.show_maintenance()
	check(not has_link("Compare") and page().contains(Maintenance.NO_TECHNICIAN),"with nobody to repair a machine the comparison is not offered, and the page says why")
	game.model.s.stations[0].broken=true
	check(Maintenance.compare_policies(game.model,60).get("error","")==Maintenance.NO_TECHNICIAN,"no perfect floor is reported when nobody can repair a broken machine")
	game.model.s.stations[0].broken=false
	press("Machine: Cutting (change)")
	press("Plan service at Assembly now")
	check(game.model.s[Maintenance.KEY].orders.is_empty() and answer().contains("Nobody here has the maintenance role"),"service nobody can do is refused and the page says why: "+answer())
	press("Machine: Assembly (change)")
	check(has_link("Plan service at Inspection now") and answer().is_empty(),"any machine can be chosen on the page, and the old answer is gone")
	game.model.s.erase(Maintenance.KEY)
	game.model.s.workers[0].role="maintenance"
	game.operations_desk.show_maintenance()
	press("Use work orders")
	check(answer().contains("Maintenance work orders in use."),"the page answers an accepted action: "+answer())
	game.report_panel.hide()
	game.report_panel.show()
	check(answer().is_empty(),"an answer does not come back when the page is opened again")
	press("Compare reactive, planned and operator care over 1h")
	check(page().contains("COMPARISON") and page().contains("planned:") and page().contains("breakdown:"),"planned and breakdown compared on the same orders")
	game.selected_station=0
	game.operations_desk.show_maintenance()
	press("Mark Cutting critical")
	check(game.model.s.stations[0].criticality=="critical" and page().contains("Cutting: critical"),"the desk marks a machine and shows what stops")
	press("Keep or replace Cutting")
	check(page().contains("KEEP OR REPLACE") and page().contains("Replace:"),"the desk compares keeping with replacing")
	game.operations_desk.show_maintenance()
	press("Plan service at Cutting now")
	var orders: Array=game.model.s[Maintenance.KEY].orders
	check(orders.size()==1,"a work order is planned")
	for minute in 200:
		if orders[0].state=="restart" or game.model.shift_ended(): break
		game.model.tick()
	check(orders[0].state=="restart","the service runs to its restart checks")
	game.operations_desk.show_maintenance()
	press("WO 1: restart")
	check(orders[0].state=="restart","restart is refused until the checks pass")
	for item in game.model.s[Maintenance.KEY].checks: press("WO 1: confirm %s" % item)
	press("WO 1: restart")
	check(orders[0].state=="closed" and not game.model.s.stations[0].get("holds",{}).has("maintenance"),"the machine restarts after the checks")
	orders[0].kind="breakdown"
	orders.append(orders[0].duplicate(true))
	orders[1].id=2
	game.model.s[Maintenance.KEY].next=3
	game.operations_desk.show_maintenance()
	press("Investigate the repeat failure at Cutting")
	check(page().contains("REPEAT FAILURE") and page().contains("Evidence:"),"the desk shows the history and evidence")
	press("Align the drive")
	check(game.model.s.stations[0].cause_fixes==["alignment"],"the chosen fix is fitted")
	press("Schedule an overhaul of Cutting")
	check(page().contains("OVERHAUL") and page().contains("This shift:"),"the desk previews the overhaul shifts")
	press("Overhaul Cutting: This shift")
	check(orders.back().kind=="overhaul","the overhaul is booked as a work order")

func power() -> void:
	fresh()
	game.model.s.business.lead=0
	game.operations_desk.show_power()
	press("Put every machine on circuit Main")
	press("Cut power on Main now for 20m")
	check(game.model.s.has("utility_interruption") and game.model.s.utility_interruption.outages.size()==1,"the outage is scheduled from the desk")
	tick(32)
	game.operations_desk.show_power()
	check(page().contains("restart") and not has_link("Power loss 1: Inspect") and has_link("Power loss 1: Verify supply"),"only the next restart step is offered once power is back")
	press("Power loss 1: Verify supply")
	press("Power loss 1: Inspect machines")
	check(game.model.s.stations[0].holds.has("utility"),"machines stay stopped until energised")
	press("Power loss 1: Energise")
	tick(10)
	check(game.model.s.utility_interruption.outages[0].state=="restored" and not game.model.s.stations[0].get("holds",{}).has("utility"),"the desk restarts the machines")
	L.select_locale("es")
	game.operations_desk.show_power()
	check(page().contains("CORTE DE LUZ"),"the power page is in Spanish")
	L.select_locale("en")

## #23: the player maps some machines to a circuit; cutting it stops those while the unwired one keeps working.
func circuits() -> void:
	fresh()
	game.model.s.business.lead=0
	var stations: Array=game.model.s.stations
	game.operations_desk.show_power()
	check(not has_link("Save circuit"),"an empty circuit cannot be saved")
	press("Add Cutting to circuit A")
	press("Take Cutting off circuit A")
	press("Add Assembly to circuit A")
	press("Add Inspection to circuit A")
	press("Save circuit A with 2")
	check(game.model.s.utility_interruption.circuits=={"A":[1,2]},"exactly the picked machines are on circuit A")
	check(page().contains("Cutting · not wired") and page().contains("Assembly · circuit A") and not has_link("Add Assembly"),"the page shows the wiring and offers only unwired machines")
	press("Add Cutting to circuit B")
	press("Save circuit B with 1")
	check(game.model.s.utility_interruption.circuits.get("B")==[0] and game.model.validate_state(),"a second circuit is wired")
	var worked: Array=stations.map(func(station): return int(station.worked))
	press("Cut power on A now")
	tick(15)
	game.operations_desk.show_power()
	check(not stations[0].get("holds",{}).has("utility") and int(stations[0].worked)>worked[0],"Cutting keeps working during the outage")
	check([1,2].all(func(i): return stations[i].holds.has("utility") and int(stations[i].worked)==worked[i]),"the wired machines stand still")
	check(page().contains("Cutting · circuit B · not stopped") and page().contains("Assembly · circuit A · stopped by utility loss"),"the page says which machines stopped")
	tick(10)
	game.operations_desk.show_power()
	press("Power loss 1: Verify supply")
	press("Power loss 1: Inspect machines")
	press("Power loss 1: Energise")
	tick(5)
	check(game.model.s.utility_interruption.outages[0].state=="restored" and not stations[1].get("holds",{}).has("utility") and game.model.validate_state(),"the circuit restarts from the desk")
	fresh()
	L.select_locale("es")
	game.operations_desk.show_power()
	check(page().contains("sin circuito · sin paradas") and has_link("Añadir "),"the wiring controls are in Spanish")
	L.select_locale("en")

func continuity() -> void:
	fresh()
	game.operations_desk.show_continuity()
	press("Compare the three responses over 1h")
	for name in ["Manual fallback","Shift the work","Controlled shutdown"]:
		check(page().contains(name+":"),"the comparison lists %s" % name)
	press("Schedule it now")
	var events: Array=game.model.s.get(Maintenance.CONTINUITY,{}).get("events",[])
	check(events.size()==1,"the disruption is scheduled")
	if events.is_empty(): return
	for minute in 40:
		if events[0].state=="ended": break
		game.model.tick()
	game.operations_desk.show_continuity()
	game.model.name_business_lead(0)
	game.operations_desk.show_continuity()
	press("Disruption 1: record recovery")
	check(events[0].has("recovered") and page().contains("quantities intact"),"recovery is recorded with the integrity check")

## Fills the open corrective-action dialog and confirms it.
func confirm_action(fields: Dictionary) -> void:
	await process_frame
	var dialog: ConfirmationDialog=game.find_child("CorrectiveAction",true,false)
	check(dialog!=null,"the corrective action dialog opens")
	if dialog==null: return
	for name in fields:
		var field=dialog.find_child(name,true,false)
		if field is CheckBox: field.button_pressed=fields[name]
		else: field.text=fields[name]
	dialog.confirmed.emit()
	if is_instance_valid(dialog) and not dialog.is_queued_for_deletion(): dialog.queue_free()
	await process_frame

func lot_corrective_action() -> void:
	fresh()
	var model=game.model
	model.ensure_material_lots()
	model.set_material_lot_hold(0,true)
	model.record_lot_sample(0,1,1,"Failed receiving check")
	game.report_dialogs.inspect_material_lot(0,-1,0)
	press("Record corrective action")
	await confirm_action({"Note":"Recalibrate the supplier gauge","Owner":"Mara","Measure":"First-pass yield on the next 20 parts"})
	var lot: Dictionary=model.s.supply.lots[0]
	check(lot.get("corrective_action",{}).get("owner","")=="Mara","the action opens with its owner")
	check(page().contains("Owner: Mara · Measure: First-pass yield on the next 20 parts"),"the lot report shows owner and measure")
	check(not has_link("Review corrective action"),"review waits for the next shift")
	press("Change owner and measure")
	await confirm_action({"Owner":"Ben","Measure":"Scrap rate over a week"})
	check(lot.corrective_action.owner=="Ben" and page().contains("Owner: Ben · Measure: Scrap rate over a week"),"the owner and measure change before verification")
	for minute in range(Model.SHIFT_LENGTH): model.tick()
	model.next_business_shift()
	model.tick()
	game.report_dialogs.inspect_material_lot(0,-1,0)
	press("Review corrective action")
	await confirm_action({"Note":"20 of 20 passed","Effective":true})
	check(Model.LotCorrectiveAction.summary(lot).state=="verified" and has_link("Reopen corrective action") and not has_link("Change owner"),"a verified action can only be reopened")
	model.tick()
	game.report_dialogs.inspect_material_lot(0,-1,0)
	press("Reopen corrective action")
	await confirm_action({"Note":"Two failures on the next lot"})
	check(Model.LotCorrectiveAction.summary(lot).state=="reopened","later evidence reopens the action")
	check(page().contains("Reopened · Two failures on the next lot") and page().contains("Review opens at "),"the report shows the reopening and the next review")
	check(model.validate_state(),"the reopened history is valid state")

## MF-034: the purchasing button opens the supplier comparison on the report page.
func supplier_page() -> void:
	fresh()
	var button: Button=game.find_child("CompareSuppliers",true,false)
	check(button!=null,"the inventory panel offers the supplier comparison")
	if button==null: return
	button.pressed.emit()
	check(page().contains("SUPPLIERS · quoted price against what was delivered") and page().contains("Economy: quoted") and page().contains("quoted terms, no deliveries yet"),"the page compares each supplier with Standard")
	press("Compare for Electrical kits")
	check(page().contains("Electrical kits · 24 units per shift"),"another material can be compared")
	check(page().contains("Committed: $0") and page().contains("Pending inspection: 0 units"),"committed spend and pending inspection are separate figures")
	press("Use Economy for Electrical kits")
	check(page().contains("order goes to Economy"),"the page states the choice")
	game.material_buttons[1].pressed.emit()
	check(game.model.s.supply.incoming.back().supplier=="Economy","the panel's next order uses the chosen supplier")
	# #1269: propose terms from the purchasing desk; agreed terms show against the request.
	press("Propose 25 points off to Standard")
	check(page().contains("Requested: 75% of list price") and page().contains("Declined: The price is more than 20% below the list price.") and not game.model.s.supply.has("agreements"),"a deep discount is declined with its reason")
	press("Propose 10 points off to Standard")
	check(page().contains("Countered: 92% of list price · lead 28m · minimum 4 lots a week") and not game.model.s.supply.has("agreements"),"a large discount is countered")
	press("Accept the counter from Standard")
	check(page().contains("Accepted: 92% of list price") and page().contains("Agreement with Standard: 92% of list price") and game.model.material_quote(0,0)==588,"the accepted counter shows agreed against requested terms and applies to new quotes")

## MF-023: on a fleet site the page lists exactly the planner's crossing warnings, and the Ghost layout is
## compared with this one from the same start.
func fleet_traffic() -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).is_empty(),"the mature workshop with its fleet loads")
	await process_frame
	for minute in 20: game.model.tick()
	var study: Dictionary=Traffic.vehicle_exposure(game.model,game.operations_desk.COMPARE_MINUTES)
	var warnings: Array=Traffic.crossing_warnings(game.model,study)
	game.operations_desk.show_traffic()
	press("Run the study for the next 1h")
	check(page().contains("%d exposure minute(s)" % int(study.exposure_minutes)),"the page reports the planner's exposure")
	for warning in warnings.slice(0,6): check(page().contains(warning.text),"the page lists the crossing warning: "+warning.text)
	if warnings.is_empty(): check(page().contains("No congested crossings"),"no warnings is said in words")
	var plan=game.model.copy_model()
	plan.s.fleet.units=plan.s.fleet.units.filter(func(unit): return not Vehicles.powered(Vehicles.row(unit.type)))
	game.ghost=plan
	game.operations_desk.show_traffic()
	press("Compare this layout with the Ghost layout")
	var other: Dictionary=Traffic.vehicle_exposure(plan,game.operations_desk.COMPARE_MINUTES)
	check(page().contains("LAYOUT COMPARISON") and page().contains("This layout: %d exposure" % int(study.exposure_minutes)) and page().contains("Ghost layout: %d exposure" % int(other.exposure_minutes)),"both layouts are studied from the same start")
	check(int(other.exposure_minutes)==0 and page().contains("Ghost change: exposure %+d" % -int(study.exposure_minutes)),"a plan without powered vehicles removes the exposure")

## PX-050: after The Rush Order, the shift results link to the leadership page, which shows every route's
## measured result with its benefit, cost and debrief.
func leadership_page() -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json")).is_empty(),"The Rush Order loads")
	var lines: Array[String]=[]
	game.report_dialogs.clear_report_links()
	game.report_dialogs.append_rush_debrief(lines)
	check(press("Compare leadership routes"),"the rush debrief links the leadership routes")
	var entry: Dictionary=Leadership.cases()["rush-order.json"]
	for route in entry.routes:
		check(page().contains(route.label) and page().contains(route.benefit) and page().contains(route.cost) and page().contains(route.debrief),"the page shows %s with its benefit, cost and debrief" % route.id)
	check(page().contains("closing cash") and page().count(" on time · $")==3,"each route shows its measured result")
	check(press("Back to shift results"),"the page returns to the shift results")

## HF-32: from a Sandbox run, the shift report opens the assumptions and the opening settings, and replays the
## opening with one decision changed; the result matches the same replay run headless.
func sandbox_trade_off() -> void:
	game.launch_business(0,true)
	await process_frame
	check(game.model.is_sandbox(),"Sandbox practice starts")
	for minute in 90: game.model.tick()
	game.show_report()
	check(press("Assumptions behind this trade-off"),"the Sandbox report links the assumptions")
	check(page().contains("One batch per order") and page().contains("WIP limit: %d" % int(game.opening_shift.cap)) and page().contains("Dispatch rule: "+str(game.opening_shift.policy)),"the page lists the model assumptions and the opening settings")
	check(press("Replay from the opening with one decision changed"),"the assumptions page leads to the replay")
	var decisions: Array=SandboxReplay.decisions(game.opening_shift)
	check(decisions.size()>=2,"at least a dispatch rule and a WIP limit can change")
	var decision: Dictionary=decisions[0]
	check(press(decision.label),"choose one decision to change")
	var expected: Dictionary=SandboxReplay.compare(game.opening_shift,decision,90)
	check(page().contains("REPLAY · "+decision.label) and page().contains("Unchanged: %d on time" % expected.unchanged.on_time) and page().contains("Changed: %d on time" % expected.changed.on_time),"the page shows the replay with and without the decision")
	check(expected.unchanged.valid and expected.changed.valid and game.model.s.minute==90,"both replays end valid and the live run is untouched")
	var cap=SandboxReplay.compare(game.opening_shift,decisions.filter(func(d): return d.kind=="cap")[0],90)
	check(JSON.stringify(cap.unchanged)==JSON.stringify(expected.unchanged),"the unchanged replay is the same whichever decision is tested")
	check(game.model.set_wip_cap(99).begins_with("The WIP limit") and game.model.s.cap>=2,"an out-of-range WIP limit is refused")

func performance_trend() -> void:
	fresh()
	game.operations_desk.open_desk()
	press("Performance trend")
	check(page().contains("PERFORMANCE TREND") and page().contains("OEE:") and page().contains("Schedule adherence: n/a now") and not page().contains("100%"),"the page reports unavailable figures, not perfect defaults")
	game.model.s.minute=game.model.shift_start()+60
	for machine in game.model.s.stations: machine.worked=30
	game.operations_desk.show_performance()
	check(not page().contains("OEE: n/a now"),"worked machine minutes give an OEE")

func order_amplification() -> void:
	fresh()
	game.operations_desk.open_desk()
	press("Order amplification")
	check(page().contains("ORDER AMPLIFICATION") and page().contains("Supplier: order variance 6561") and page().contains("reconcile every period: yes"),"the alternating demand shows the reference amplification")
	press("Switch customer demand")
	check(page().contains("amplification vs customer undefined") and page().contains("Supplier: order variance 0"),"constant demand shows an undefined ratio, not zero")
	press("Switch ordering rule")
	check(page().contains("fixed target of 300"),"the ordering rule can be switched")
