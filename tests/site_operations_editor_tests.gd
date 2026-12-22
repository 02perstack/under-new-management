extends SceneTree

const Editor=preload("res://game/planner/site_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const ShippingEditor=preload("res://game/planner/scenario_shipping_editor.gd")
const SafetyEditor=preload("res://game/planner/scenario_safety_editor.gd")
const TimelineEditor=preload("res://game/planner/scenario_timeline_editor.gd")

const Model=preload("res://game/sim/simulation.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Save=preload("res://game/sim/save_validation.gd")

var editor: VBoxContainer
var safety_failures: Array[String]=[]
var safety_checks: int=0
var source: TextEdit

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	editor=Editor.new()
	root.add_child(editor)
	source=TextEdit.new()
	root.add_child(source)
	source.text=Scenario.template()
	editor.setup(source)
	await process_frame
	if not await verify_shipping() or not await verify_safety() or not await verify_imported_shipping():
		quit(1)
		return
	if not verify_safety_operations():
		quit(1)
		return
	print("PASS: Sandbox shipping, scheduled rush packages and pickup exceptions, safety incident and tile edits, cancellation and preserved scenario data. Build 17A safety operations %d checks: ACC-270 traffic exposure, ACC-271 obstruction preflight and stop, ACC-272 hazard controls, ACC-273 worker reports and escalation, ACC-274 investigation, restart and next-shift verification." % safety_checks)
	quit()

func draft() -> Dictionary:
	return JSON.parse_string(source.text)

func check_dialog(dialog: ConfirmationDialog) -> bool:
	if DisplayServer.get_name()=="headless": return true
	assert(dialog.size.x<root.get_visible_rect().size.x and dialog.size.y<root.get_visible_rect().size.y,str(dialog.size))
	assert(dialog.get_ok_button().is_visible_in_tree())
	assert(dialog.get_cancel_button().is_visible_in_tree())
	return true

func verify_shipping() -> bool:
	var base=draft()
	base.orders[1].workpiece={"kg":7,"cm":19}
	source.text=JSON.stringify(base)
	var before: String=source.text
	var opener: Button=editor.find_child("ShippingSetup",true,false)
	opener.pressed.emit()
	var dialog: ShippingEditor=editor.get_children().filter(func(node): return node is ShippingEditor)[0]
	await process_frame
	assert(check_dialog(dialog))
	assert(dialog.get_viewport().gui_get_focus_owner()==dialog.enabled)
	dialog.enabled.button_pressed=true
	dialog.confirmed.emit()
	assert(source.text==before and not dialog.feedback.text.is_empty())
	dialog.tabs.current_tab=1
	dialog.find_child("SuggestPackages",true,false).pressed.emit()
	assert(dialog.package_status.text.contains("0 of 4 orders"))
	dialog.package_fields.kg.value=600
	assert(dialog.package_status.text.contains("exceeds"))
	dialog.confirmed.emit()
	assert(source.text==before)
	dialog.package_fields.kg.value=11
	dialog.package_fields.cm.value=28
	dialog.tabs.current_tab=2
	dialog.find_child("CancelPickup",true,false).pressed.emit()
	dialog.capacity_fields.first_pickup.value=50
	dialog.confirmed.emit()
	assert(dialog.feedback.text.contains("outside") and source.text==before)
	dialog.cancelled_list.select(0)
	dialog.cancelled_list.item_selected.emit(0)
	dialog.find_child("RestorePickup",true,false).pressed.emit()
	dialog.find_child("CancelPickup",true,false).pressed.emit()
	dialog.confirmed.emit()
	assert(draft().shipping.cancelled_pickups==[50.0],str(draft().shipping))
	assert(draft().orders[0].package.kg==11 and draft().orders[0].package.cm==28)
	assert(draft().orders[1].workpiece=={"kg":7.0,"cm":19.0})
	assert(Scenario.parse(source.text).has("model"))
	await process_frame
	TimelineEditor.open(editor,draft())
	var timeline: TimelineEditor=editor.get_children().filter(func(node): return node is TimelineEditor)[0]
	timeline.kind.select(1)
	timeline.kind.item_selected.emit(1)
	timeline.inputs.order_name.text="Extra brackets"
	timeline.inputs.minute.value=40
	timeline.inputs.due.value=120
	timeline.save_event.pressed.emit()
	assert(timeline.schedule.item_count==1,timeline.feedback.text)
	timeline.confirmed.emit()
	assert(draft().timeline[0].order.package.format=="Carton")
	await process_frame
	opener.pressed.emit()
	dialog=editor.get_children().filter(func(node): return node is ShippingEditor)[0]
	assert(dialog.order_picker.item_count==5)
	assert(dialog.order_picker.get_item_text(4).contains("Extra brackets"))
	dialog.tabs.current_tab=1
	dialog.order_picker.select(4)
	dialog.order_picker.item_selected.emit(4)
	dialog.package_fields.kg.value=7
	assert(dialog.orders[4].order.package.kg==7,"Order selection or field update failed: %s / %s" % [dialog.order_picker.selected,dialog.orders[4].order])
	dialog.confirmed.emit()
	assert(draft().timeline[0].order.package.kg==7,str([draft().timeline[0].order,dialog.feedback.text]))
	await process_frame
	TimelineEditor.open(editor,draft())
	timeline=editor.get_children().filter(func(node): return node is TimelineEditor)[0]
	timeline.schedule.select(0)
	timeline.schedule.item_selected.emit(0)
	timeline.inputs.order_name.text="Late brackets"
	timeline.save_event.pressed.emit()
	timeline.confirmed.emit()
	assert(draft().timeline[0].order.name=="Late brackets" and draft().timeline[0].order.package.kg==7)
	await process_frame
	before=source.text
	opener.pressed.emit()
	dialog=editor.get_children().filter(func(node): return node is ShippingEditor)[0]
	dialog.enabled.button_pressed=false
	dialog.canceled.emit()
	assert(source.text==before)
	await process_frame
	assert(root.gui_get_focus_owner()==opener)
	opener.pressed.emit()
	dialog=editor.get_children().filter(func(node): return node is ShippingEditor)[0]
	dialog.enabled.button_pressed=false
	dialog.confirmed.emit()
	assert(not draft().has("shipping") and not draft().orders[0].has("package") and not draft().timeline[0].order.has("package"))
	assert(Scenario.parse(source.text).has("model"))
	await process_frame
	return true

func verify_safety() -> bool:
	var opener: Button=editor.find_child("SafetySetup",true,false)
	opener.pressed.emit()
	var dialog: SafetyEditor=editor.get_children().filter(func(node): return node is SafetyEditor)[0]
	await process_frame
	assert(check_dialog(dialog))
	assert(dialog.get_viewport().gui_get_focus_owner()==dialog.schedule)
	dialog.station.select(1)
	dialog.hazard.select(3)
	dialog.minute.value=46
	dialog.control_minutes.value=8
	dialog.zone_button.pressed.emit()
	var zone: ConfirmationDialog=dialog.get_children().filter(func(node): return node is ConfirmationDialog)[0]
	await process_frame
	assert(check_dialog(zone))
	var tile: Button=zone.find_child("Tile2_4",true,false)
	assert(zone.find_child("Tile2_2",true,false).disabled)
	tile.button_pressed=true
	zone.canceled.emit()
	assert(dialog.zone.is_empty())
	await process_frame
	dialog.zone_button.pressed.emit()
	zone=dialog.get_children().filter(func(node): return node is ConfirmationDialog)[0]
	zone.find_child("Tile2_4",true,false).button_pressed=true
	zone.find_child("Tile3_4",true,false).button_pressed=true
	zone.confirmed.emit()
	assert(dialog.zone==[[2,4],[3,4]])
	dialog.confirmed.emit()
	assert(not draft().has("safety_incidents") and dialog.feedback.text.contains("Add"))
	dialog.keep.pressed.emit()
	assert(not draft().has("safety_incidents") and dialog.schedule.item_count==1)
	dialog.confirmed.emit()
	var expected={"station":1,"minute":46,"hazard":"Spill","control_minutes":8,"zone":[[2,4],[3,4]]}
	assert(draft().safety_incidents==[{"station":1.0,"minute":46.0,"hazard":"Spill","control_minutes":8.0,"zone":[[2.0,4.0],[3.0,4.0]]}],str(draft().safety_incidents))
	var parsed=Scenario.parse(source.text)
	assert(parsed.has("model"),str(parsed))
	assert(parsed.model.s.safety_incidents==[expected])
	var before: String=source.text
	await process_frame
	opener.pressed.emit()
	dialog=editor.get_children().filter(func(node): return node is SafetyEditor)[0]
	dialog.load_incident(0)
	dialog.minute.value=35
	dialog.keep.pressed.emit()
	dialog.canceled.emit()
	assert(source.text==before)
	await process_frame
	opener.pressed.emit()
	dialog=editor.get_children().filter(func(node): return node is SafetyEditor)[0]
	dialog.load_incident(0)
	dialog.remove.pressed.emit()
	dialog.confirmed.emit()
	assert(not draft().has("safety_incidents"))
	await process_frame
	return true

func verify_imported_shipping() -> bool:
	source.text=FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json")
	editor.draw_grid()
	var before=draft()
	var opener: Button=editor.find_child("ShippingSetup",true,false)
	opener.pressed.emit()
	var dialog: ShippingEditor=editor.get_children().filter(func(node): return node is ShippingEditor)[0]
	assert(dialog.enabled.button_pressed)
	assert(dialog.capacity_fields.carrier_slots.value==2)
	assert(dialog.order_picker.item_count==3)
	dialog.capacity_fields.carrier_slots.value=4
	dialog.confirmed.emit()
	assert(draft().shipping.carrier_slots==4)
	assert(draft().orders==before.orders and draft().warehouse==before.warehouse and draft().safety_incidents==before.safety_incidents)
	assert(Scenario.parse(source.text).has("model"))
	await process_frame
	return true


# ---------------------------------------------------------------- Safety operations (model)

func expect(condition: bool, label: String) -> void:
	safety_checks+=1
	if not condition:
		safety_failures.append(label)
		printerr("FAIL: "+label)

func saves(model) -> bool:
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	return Save.check_state(restored) and model.validate_state()

func ticks(model, count: int) -> void:
	for minute in count: model.tick()

func verify_safety_operations() -> bool:
	traffic_exposure()
	obstruction_preflight()
	hazard_controls()
	worker_reports()
	investigation_restart()
	safety_scenario_import()
	return safety_failures.is_empty()

func fleet_floor(units: Array, extra: Dictionary={}):
	var model=Model.new()
	model.start_business(1)
	var spec: Dictionary={"units":units,"docks":[{"name":"Door A","cell":[0,3],"direction":"in"},{"name":"Door B","cell":[11,4],"direction":"both"}],
		"trucks":[{"direction":"in","arrival":2,"pallets":4,"pallet_kg":900,"carrier":"North"},{"direction":"in","arrival":40,"pallets":4,"pallet_kg":900,"carrier":"North"}]}
	spec.merge(extra,true)
	expect(Vehicles.configure(model,spec).is_empty(),"traffic fleet configures")
	model.s.workers[3].licences=["forklift"]
	return model

## ACC-270 (MF-023): the shared layout shows a congested crossing before any incident; parking the
## truck by its door and marking walkways separates the paths and lowers exposure, same orders and service.
func traffic_exposure() -> void:
	var shared=fleet_floor([{"type":"h03","cell":[3,6],"name":"FLT 1"}])
	var separate=fleet_floor([{"type":"h03","cell":[0,1],"name":"FLT 1"}],{"walkways":[[1,5],[2,5],[1,6],[2,6],[3,6],[3,5],[1,7],[2,7],[1,4],[2,4]]})
	var study: Dictionary=Traffic.vehicle_exposure(shared,120)
	var warnings: Array=Traffic.crossing_warnings(shared,study)
	expect(not shared.s.has("safety_reports") and shared.s.get("safety_incidents",[]).is_empty() and int(shared.s.minute)==0,"the crossing study runs before anything has happened on the floor")
	expect(not warnings.is_empty() and warnings[0].text.begins_with("Congested crossing at column") and warnings[0].text.contains("pedestrian and"),"a congested crossing is named before an incident: %s" % str(warnings.slice(0,1)))
	expect(study.exposure_minutes>0 and study.crossing_tiles>=3,"people and the forklift share tiles in the shared layout")
	var compare: Dictionary=Traffic.compare_vehicle_exposure(shared,separate,120)
	expect(compare.same_orders,"both layouts run the same orders")
	expect(compare.second.exposure_minutes<compare.first.exposure_minutes and compare.second.crossing_tiles<compare.first.crossing_tiles,"separate paths lower exposure and crossings: %s" % str(compare))
	expect(compare.second.vehicle_steps<compare.first.vehicle_steps,"the separated truck travels less")
	expect(compare.second.pallets_handled==compare.first.pallets_handled and compare.second.completed==compare.first.completed,"service is unchanged under identical demand")
	expect(int(shared.s.minute)==0 and int(separate.s.minute)==0,"the study runs on copies")

## ACC-271 (MF-024): a misplaced pallet and a moved machine give named preflight warnings and stop
## the machine; relocating them clears the condition.
func obstruction_preflight() -> void:
	var model=Model.new()
	model.start_business(1)
	var route: Array=[]
	for y in 10: route.append([11,y])
	expect(Hazards.mark_egress(model,route).contains("10 tiles"),"an emergency route is marked")
	expect(Hazards.preflight(model).is_empty(),"a clear floor has no warnings")
	ticks(model,4)
	expect(Hazards.place(model,"Pallet of sheet stock","pallet",[3,2]).contains("placed"),"a pallet is left beside the cutting machine")
	var warnings: Array=Hazards.preflight(model)
	expect(warnings.any(func(warning): return warning.name=="Access blocked at Cutting" and warning.text.contains("Pallet of sheet stock") and warning.stop),"the pallet gives a named access warning: %s" % str(warnings))
	expect(model.s.stations[0].get("holds",{}).get("obstruction","")=="Access blocked at Cutting" and model.station_outage_active(model.s.stations[0]),"the warning stops work at that machine")
	expect(not model.s.stations[1].has("holds") and not model.s.stations[2].has("holds"),"other machines keep working")
	var worked: int=int(model.s.stations[0].worked)
	ticks(model,8)
	expect(int(model.s.stations[0].worked)==worked,"no processing happens at the stopped machine")
	expect(saves(model),"an obstruction stop saves and validates")
	expect(Hazards.relocate(model,1,[5,5]).contains("moved"),"the pallet is moved to an open tile")
	expect(not model.s.stations[0].has("holds"),"relocating the pallet clears the stop")
	expect(model.s.events.any(func(line): return line.contains("Access blocked at Cutting cleared")),"the clearance is logged")
	Hazards.place(model,"Tall stack","stock",[5,7],220)
	expect(Hazards.preflight(model).any(func(warning): return warning.check=="load" and warning.text.contains("2.2 m") and not warning.stop),"an over-height stack gives a load stability warning")
	Hazards.place(model,"Bin of offcuts","bin",[11,5])
	expect(Hazards.preflight(model).any(func(warning): return warning.name=="Emergency route blocked" and warning.text.contains("Bin of offcuts")),"an item on the emergency route is named")
	Hazards.relocate(model,3,[6,6])
	var moved=model.copy_model()
	moved.s.stations[1].cell=[11,2]
	expect(moved.valid_layout(),"the assembly machine can be moved to the wall")
	moved.tick()
	warnings=Hazards.preflight(moved)
	expect(warnings.any(func(warning): return warning.text.contains("Assembly stands on the marked route")),"the moved machine gives a named egress warning")
	expect(moved.s.stations[1].get("holds",{}).has("obstruction"),"the moved machine is stopped")
	moved.s.stations[1].cell=[8,2]
	moved.tick()
	expect(not moved.s.stations[1].has("holds"),"moving the machine back clears its stop")
	var crafted: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	crafted.hazards.obstructions[0].kind="crate"
	expect(not Save.check_state(Save.normalize(crafted)),"an unknown floor item kind is rejected")

## ACC-272 (MF-025): the exposed people and minutes are shown; a design and a workflow control are
## compared on the same orders without calling the result an assessment.
func hazard_controls() -> void:
	var model=Model.new()
	model.start_business(1)
	var text: String=Hazards.add_area(model,0,"guarding",6)
	expect(text.contains("Machine guarding recorded at Cutting") and text.contains("Metal fabrication: Press brake point of operation"),"the hazard uses an example from the sector the business works in: "+text)
	model.s.business.sector=1
	expect(Hazards.sector_example(model,"guarding")=="Electrical assembly: Cable stripper rollers","the example follows the business into the next sector")
	model.s.business.sector=0
	expect(Hazards.add_area(model,0,"guarding",6).contains("already"),"one record per hazard and machine")
	expect(Hazards.add_area(model,1,"noise",11).contains("rate"),"rates are bounded")
	ticks(model,40)
	var area: Dictionary=Hazards.find_area(model,1)
	expect(int(area.exposure)>0 and not area.exposed.is_empty(),"exposure accrues while someone processes at the machine")
	var lines: Array=Hazards.exposure_lines(model)
	expect(not lines.is_empty() and lines[0].contains("Machine guarding at Cutting") and lines[0].contains("controls: none") and (area.exposed.is_empty() or lines[0].contains(area.exposed.keys()[0])),"the exposed person, minutes and controls are listed: %s" % str(lines))
	var design: Dictionary=Hazards.compare_control(model,1,"interlock",170)
	var workflow: Dictionary=Hazards.compare_control(model,1,"guard_check",170)
	expect(design.get("same_orders",false) and design.without.exposure>0 and design.with.exposure<design.without.exposure*0.75 and design.with.per_worked_minute<design.without.per_worked_minute,"an interlocked guard cuts the simulated exposure: %s" % str(design))
	expect(workflow.with.exposure<workflow.without.exposure and workflow.with.exposure>design.with.exposure,"a pre-use check reduces exposure less than the design control: %s" % str(workflow))
	expect(design.with.cash<design.without.cash and design.exposure_change_percent<0,"the design control has a cost")
	expect(design.note.contains("not an engineering") and design.note.contains("compliance assessment"),"results are labelled as a simulated index, not an assessment")
	expect(int(model.s.minute)==40 and Hazards.find_area(model,1).controls.is_empty(),"comparisons run on copies")
	var fitted: String=""
	for minute in 150:
		fitted=Hazards.apply_control(model,1,"interlock")
		if not fitted.begins_with("Let the running batch"): break
		model.tick()
	expect(fitted.contains("Remaining exposure 15%"),"the interlock is fitted at an idle machine: "+fitted)
	expect(not model.station_available(model.s.stations[0]) and int(model.s.stations[0].get("control_until",0))>int(model.s.minute),"fitting the guard takes the machine out for its install time")
	expect(Hazards.apply_control(model,1,"guard_check").contains("Remaining exposure 9%"),"a workflow control adds to the design control")
	expect(int(model.s.stations[0].get("control_minutes",0))==1,"the workflow control adds a minute to each operation")
	expect(saves(model),"hazard areas and controls save and validate")
	var crafted: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	crafted.hazards.areas[0].controls.append("magic")
	expect(not Save.check_state(Save.normalize(crafted)),"an unknown control is rejected")

func reporting_floor():
	var model=Model.new()
	model.start_business(1)
	expect(Delegation.appoint(model,"floor",1,2,500).contains("backup "),"floor lead appointed")
	expect(Delegation.appoint(model,"gm",3,0,2000).contains("backup "),"general manager appointed")
	ticks(model,24)
	return model

## ACC-273 (MF-026): a worker's concern stops only that machine, climbs the role ladder while nobody
## owns it, stays visible and carries no penalty.
func worker_reports() -> void:
	var model=reporting_floor()
	var before: String=JSON.stringify(model.s.workers[0])
	var cash: float=float(model.s.cash)
	var text: String=Safety.report(model,0,0,"Guard fault","Guard latch does not hold")
	expect(text.contains("Mara reported guard fault at Cutting") and text.contains("this machine only"),"a worker raises a concern and stops the machine: "+text)
	expect(JSON.stringify(model.s.workers[0])==before and is_equal_approx(float(model.s.cash),cash),"reporting changes nothing about the reporter and costs nothing")
	expect(model.s.stations[0].get("holds",{}).get("report",-1)==1 and model.station_outage_active(model.s.stations[0]),"the affected machine pauses")
	var worked: Array=model.s.stations.map(func(station): return int(station.worked))
	ticks(model,10)
	expect(int(model.s.stations[0].worked)==worked[0],"the stopped machine does no work")
	expect(int(model.s.stations[1].worked)+int(model.s.stations[2].worked)>worked[1]+worked[2],"safe work continues on the other machines")
	var record: Dictionary=Safety.find_report(model,1)
	expect(int(record.level)==1 and record.escalations[0].to.contains("General manager · Sam"),"a report nobody owns escalates from the floor lead to the general manager: %s" % str(record.escalations))
	ticks(model,10)
	expect(int(record.level)==2 and record.escalations[1].to.begins_with("Owner"),"it then reaches the owner")
	expect(Safety.report(model,2,1,"Near miss","Forklift reversed past the bench","near_miss",false).contains("near miss"),"a near miss is recorded without stopping work")
	expect(not model.s.stations[1].has("holds"),"a report without a stop leaves the machine running")
	var lines: Array=Safety.report_lines(model)
	expect(lines.size()==2 and lines[1].contains("Report 1") and lines[1].contains("Escalated to the owner") and lines[0].contains("Report 2"),"every report stays visible: %s" % str(lines))
	expect(saves(model),"reports save and validate")
	var crafted: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	crafted.stations[2].holds={"report":1}
	expect(not Save.check_state(Save.normalize(crafted)),"a report hold on the wrong machine is rejected")
	crafted=JSON.parse_string(JSON.stringify(model.s))
	crafted.safety_reports.reports.pop_front()
	expect(not Save.check_state(Save.normalize(crafted)),"a stop whose report was removed is rejected")

## ACC-274 (MF-028): owner and evidence check, the stop holds until the conditions are met, restart by
## authority, next-shift verification; a correction that does not hold stops the machine again.
func investigation_restart() -> void:
	var model=reporting_floor()
	Safety.report(model,0,0,"Guard fault","Guard latch does not hold","concern",true,[[4,4],[4,5]])
	expect(Model.SafetyIncidents.restricted_tiles(model.s).has(Vector2i(4,4)),"the reported zone is closed to travel")
	expect(Safety.authorise_restart(model,1,1).contains("investigation owner"),"restart needs an investigation")
	expect(Safety.investigate(model,1,1,"Latch holds under a 50 N pull").contains("owned by Jules"),"an owner and an evidence check are assigned")
	expect(Safety.authorise_restart(model,1,1).contains("corrective action"),"restart needs a corrective action")
	ticks(model,5)
	expect(model.s.stations[0].get("holds",{}).get("report",-1)==1,"the stopped machine stays stopped while conditions are open")
	expect(Safety.correct(model,1,"Replaced the latch spring").contains("recorded"),"corrective action recorded")
	expect(Safety.authorise_restart(model,1,1).contains("evidence check result"),"restart needs the evidence")
	expect(Safety.record_evidence(model,1,2,"Pulled at 60 N, latch held").contains("owner records"),"only the owner records the evidence")
	expect(Safety.record_evidence(model,1,1,"Pulled at 60 N, latch held").contains("recorded"),"the owner records the evidence")
	expect(Safety.authorise_restart(model,1,0).contains("floor lead"),"a worker without authority cannot restart")
	var text: String=Safety.authorise_restart(model,1,1)
	expect(text.contains("Jules authorised restart at Cutting"),"the floor lead restarts the machine: "+text)
	expect(not model.s.stations[0].has("holds") and not Model.SafetyIncidents.restricted_tiles(model.s).has(Vector2i(4,4)),"restart lifts the stop and reopens the zone")
	expect(Safety.verify_report(model,1,1,true,"Latch held").contains("next shift"),"verification waits for the next shift")
	expect(saves(model),"a restarted report saves and validates")
	for minute in Model.SHIFT_LENGTH:
		if model.shift_ended(): break
		model.tick()
	expect(model.next_business_shift().begins_with("New shift"),"the next shift starts")
	var failing=model.copy_model()
	expect(Safety.verify_report(failing,1,2,false,"Latch slipped at first-off").contains("did not hold"),"a correction that did not hold is reported")
	expect(failing.s.stations[0].get("holds",{}).get("report",-1)==1 and Safety.find_report(failing,1).history.size()==1 and not Safety.find_report(failing,1).has("restart"),"the machine is stopped again and the first attempt kept")
	expect(Safety.authorise_restart(failing,1,1).contains("corrective action"),"a new action is needed after a failed verification")
	expect(saves(failing),"a failed verification saves and validates")
	expect(Safety.verify_report(model,1,2,true,"Latch held all morning").contains("Correction held"),"the next shift verifies the correction held")
	expect(Safety.report_lines(model)[0].contains("Verified"),"the verified report stays on record")
	expect(saves(model),"a verified report saves and validates")
	var crafted: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	crafted.safety_reports.reports[0].erase("evidence")
	expect(not Save.check_state(Save.normalize(crafted)),"a restart without recorded evidence is rejected")

func safety_scenario_import() -> void:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.hazards={"areas":[{"station":0,"kind":"dust","rate":4}],"egress":[[0,0],[1,0]],"obstructions":[{"name":"Spare pallet","kind":"pallet","cell":[5,5],"height_cm":120}]}
	var loaded: Dictionary=Scenario.parse(JSON.stringify(data))
	expect(loaded.has("model") and loaded.model.s.hazards.areas[0].kind=="dust" and loaded.model.s.hazards.obstructions.size()==1,"a scenario imports hazards, the route and floor items: "+str(loaded.get("error","")))
	data.hazards.areas[0].kind="radiation"
	expect(Scenario.parse(JSON.stringify(data)).get("error","").begins_with("Hazard:"),"a scenario hazard must be a listed kind")
