extends SceneTree

const Editor=preload("res://game/planner/site_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const ScenarioLayout=preload("res://game/sim/scenario_layout.gd")
const ScenarioPlanner=preload("res://game/planner/scenario_planner.gd")
const ScenarioPartsEditor=preload("res://game/planner/scenario_parts_editor.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const PlannerVehicleRoute=preload("res://game/sim/planner_vehicle_route.gd")
const PlannerEquipmentTemplates=preload("res://game/sim/planner_equipment_templates.gd")
const Save=preload("res://game/sim/save_validation.gd")

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	call_deferred("verify")

func verify() -> void:
	var editor=Editor.new()
	root.add_child(editor)
	var source=TextEdit.new()
	root.add_child(source)
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.tile_cm=150
	source.text=JSON.stringify(draft)
	editor.setup(source)
	assert(editor.dimension_summary.text.contains("18.00 m (59.06 ft)"))
	assert(editor.dimension_summary.text.contains("15.00 m (49.21 ft)"))
	verify_imperial_scale(editor,source)
	verify_typed_length(editor,source)
	var reference="user://planner-test-underlay.png"
	var image=Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
	image.fill(Color.BLUE)
	assert(image.save_png(reference)==OK)
	var unmodified=source.text
	assert(editor.load_underlay(reference).is_empty())
	assert(editor.underlay.get_width()==16 and source.text==unmodified)
	assert(editor.grid.get_child(0).modulate.a<1.0)
	editor.open_underlay_settings()
	var settings=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Plan underlay")[0]
	var controls=settings.get_child(0).get_child(0)
	controls.get_child(1).get_node("span_x").value=9
	controls.get_child(1).get_node("offset_y").value=2
	assert(editor.underlay_span.x==9 and editor.underlay_offset.y==2)
	controls.get_children().back().pressed.emit()
	await process_frame
	assert(editor.underlay==null and editor.grid.get_child(0).modulate.a==1.0 and source.text==unmodified)
	editor.brush.select(editor.brush.item_count-1)
	var before=source.text
	editor.grid.get_child(0).pressed.emit()
	assert(editor.feedback.text.contains("Select a second tile"))
	editor.grid.get_child(51).pressed.emit()
	assert(editor.feedback.text.contains("5.00 tiles"))
	assert(editor.feedback.text.contains("7.50 m (24.61 ft)"))
	assert(source.text==before)
	editor.check_clearance()
	var dialogs=editor.get_children().filter(func(node): return node is AcceptDialog)
	var summary=dialogs[0].get_child(0).get_child(1)
	assert(summary.text.contains("Shortest walk:") and summary.text.contains(" ft)"))
	var clearance=dialogs[0].get_child(0).get_child(3).get_child(1)
	clearance.value=1200
	assert(summary.text.contains("Straight clearance") and summary.text.contains("Below requirement"))
	clearance.value=25
	assert(summary.text.contains("Meets width requirement"))
	dialogs[0].confirmed.emit()
	await process_frame
	editor.check_handling_route()
	var handling=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Handling route")[0]
	var handling_body=handling.get_child(0)
	var handling_summary=handling_body.get_child(1)
	assert(handling_summary.text.begins_with("Route fits"))
	handling_body.get_child(0).get_node("load_width").value=1200
	handling_body.get_child(0).get_node("load_length").value=1200
	handling_body.get_child(3).pressed.emit()
	assert(handling_summary.text.begins_with("No handling route fits"))
	assert(source.text==before)
	handling.confirmed.emit()
	await process_frame
	editor.tile_size_input.value=0
	editor.resize_site()
	var unscaled=source.text
	assert(not editor.read_draft().site.has("tile_cm"))
	assert(not editor.dimension_summary.text.contains(" ft)"))
	assert(not editor.undo_button.disabled)
	editor.undo_button.pressed.emit()
	assert(source.text==before and editor.tile_size_input.value==150)
	assert(not editor.redo_button.disabled)
	editor.redo_button.pressed.emit()
	assert(source.text==unscaled and editor.tile_size_input.value==0)
	editor.undo_button.pressed.emit()
	editor.tile_size_input.value=200
	editor.resize_site()
	assert(editor.redo_button.disabled and editor.read_draft().site.tile_cm==200)
	editor.find_child("AreaTemplates",true,false).pressed.emit()
	var area_dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Area templates")[0]
	var area_body=area_dialog.get_child(0)
	var area_picker=area_body.get_child(0)
	assert(area_picker.item_count==30)
	var area_fields=area_body.get_child(1)
	area_fields.get_node("anchor_x").value=23
	area_dialog.confirmed.emit()
	assert(area_body.get_child(3).text.contains("fit entirely"))
	area_fields.get_node("anchor_x").value=1
	area_fields.get_node("anchor_y").value=0
	area_body.get_child(2).button_pressed=true
	area_dialog.confirmed.emit()
	await process_frame
	assert(editor.read_draft().site.zones.storage.size()==6)
	assert(editor.grid.get_child(3).text=="S")
	editor.undo_button.pressed.emit()
	assert(not editor.read_draft().site.has("zones"))
	test_equipment_templates(editor)
	await process_frame
	await test_work_rooms(editor)
	draft=editor.read_draft()
	var layout=ScenarioLayout
	var blocked=Vector2i(7,7)
	for index in editor.brush.item_count:
		if editor.brush.get_item_metadata(index)=="column": editor.brush.select(index)
	editor.edit_tile(blocked)
	draft=editor.read_draft()
	var model=Scenario.parse(JSON.stringify(draft)).model
	assert(model.blocked(blocked))
	assert(editor.grid.get_child(91).text=="C")
	var exported=layout.decode(layout.export_layout(draft).text).layout
	assert(exported.site.structure==draft.site.structure)
	var cad=ScenarioPlanner
	var cad_dialog=cad.new()
	editor.add_child(cad_dialog)
	cad_dialog.setup(editor,null)
	cad_dialog.find_child("ExportCad",true,false).pressed.emit()
	await process_frame
	var cad_picker=cad_dialog.get_children().filter(func(node): return node is FileDialog)[0]
	cad_picker.file_selected.emit(ProjectSettings.globalize_path("user://measured-floor-readback"))
	var dxf=FileAccess.get_file_as_string("user://measured-floor-readback.dxf")
	assert(dxf.contains("$INSUNITS\r\n70\r\n5"))
	assert(dxf.contains("8\r\nCOLUMN") and dxf.contains("8\r\nMACHINES"))
	assert(dxf.contains("11\r\n2400") and dxf.contains("21\r\n-2000"))
	assert(dxf.ends_with("EOF\r\n"))
	cad_dialog.close()
	await process_frame
	var inconsistent=draft.duplicate(true)
	inconsistent.site.structure[0].kind="door"
	assert(Scenario.parse(JSON.stringify(inconsistent)).has("error"))
	for index in editor.brush.item_count:
		if editor.brush.get_item_metadata(index)=="door": editor.brush.select(index)
	editor.edit_tile(blocked)
	draft=editor.read_draft()
	model=Scenario.parse(JSON.stringify(draft)).model
	assert(not model.blocked(blocked))
	assert(editor.grid.get_child(91).text=="+")
	editor.undo_button.pressed.emit()
	assert(editor.grid.get_child(91).text=="C")
	var parts=ScenarioPartsEditor
	draft=editor.read_draft()
	draft.orders[0].route=[0,1,2]
	draft.orders[0].operation_minutes=[5,12,3]
	var opener=Button.new()
	editor.add_child(opener)
	parts.open(editor,draft,opener)
	var order_editor=editor.find_child("ScenarioPartsEditor",true,false)
	if order_editor==null: order_editor=editor.get_children().back()
	assert(order_editor.operation_minutes==[5,12,3])
	order_editor.steps.select(1)
	order_editor.move_step(-1)
	assert(order_editor.operation_minutes==[12,5,3])
	order_editor.steps.select(2)
	order_editor.steps.item_selected.emit(2)
	order_editor.step_minutes.value=9
	assert(order_editor.operation_minutes==[12,5,9])
	order_editor.write_current()
	assert(order_editor.current_record().operation_minutes==[12,5,9])
	order_editor.custom_route.button_pressed=false
	order_editor.write_current()
	assert(not order_editor.current_record().has("operation_minutes"))
	order_editor.close()
	await process_frame
	test_turn_envelope()
	await verify_fabrication_plan()
	print("PASS: measured ruler, typed feet-and-inches tile length, straight route clearance, structural mask exchange, atomic undo/redo, and per-operation timings.")
	quit()

func verify_imperial_scale(editor, source: TextEdit) -> void:
	var original=source.text
	var units: OptionButton=editor.find_child("TileUnits",true,false)
	var apply_size: Button=editor.find_child("ApplySiteSize",true,false)
	units.select(1)
	units.item_selected.emit(1)
	assert(is_equal_approx(editor.tile_size_input.value,4.92) and source.text==original)
	assert(editor.undo_button.disabled)
	editor.tile_size_input.value=0.01
	apply_size.pressed.emit()
	assert(source.text==original and editor.feedback.text.contains("0.82 ft"))
	editor.tile_size_input.value=6.56
	apply_size.pressed.emit()
	assert(editor.read_draft().site.tile_cm==200)
	assert(editor.dimension_summary.text.contains("24.00 m (78.74 ft)"))
	var parsed=Scenario.parse(source.text)
	assert(parsed.model.s.site.tile_cm==200)
	var layout=ScenarioLayout
	var exported=layout.decode(layout.export_layout(editor.read_draft()).text).layout
	assert(exported.site.tile_cm==200)
	assert(layout.apply_layout(JSON.parse_string(original),exported).model.s.site.tile_cm==200)
	var edited=source.text
	editor.undo_button.pressed.emit()
	assert(source.text==original and is_equal_approx(editor.tile_size_input.value,4.92))
	editor.redo_button.pressed.emit()
	assert(source.text==edited and is_equal_approx(editor.tile_size_input.value,6.56))
	units.select(0)
	units.item_selected.emit(0)
	assert(source.text==edited and editor.tile_size_input.value==200)
	editor.undo_button.pressed.emit()
	assert(source.text==original and editor.tile_size_input.value==150)

## HF-19: type 10 ft 6 in, see 3,200.4 mm, toggle units, save and reopen to the same exact tile.
func verify_typed_length(editor, source: TextEdit) -> void:
	var original=source.text
	var units: OptionButton=editor.find_child("TileUnits",true,false)
	var typed: LineEdit=editor.find_child("TileLength",true,false)
	var apply_size: Button=editor.find_child("ApplySiteSize",true,false)
	typed.text_submitted.emit("ten feet")
	assert(source.text==original and editor.typed_tenths==0 and not editor.feedback.text.is_empty())
	typed.text_submitted.emit("10 ft 6 in")
	assert(editor.feedback.text.contains("3,200.4 mm") and typed.text=="3,200.4 mm" and editor.tile_size_input.value==320)
	apply_size.pressed.emit()
	var site: Dictionary=editor.read_draft().site
	assert(site.tile_cm==320 and site.tile_tenths==32004)
	units.select(1)
	units.item_selected.emit(1)
	assert(is_equal_approx(editor.tile_size_input.value,10.5) and typed.text=="3,200.4 mm")
	apply_size.pressed.emit()
	assert(editor.read_draft().site.tile_tenths==32004)
	units.select(0)
	units.item_selected.emit(0)
	var parsed=Scenario.parse(source.text)
	assert(parsed.model.s.site.tile_tenths==32004)
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(parsed.model.s)))
	assert(Save.check_state(saved) and saved.site.tile_tenths==32004)
	saved.site.tile_tenths=40000
	assert(not Save.check_state(saved))
	typed.text=""
	editor.draw_grid()
	assert(typed.text=="3,200.4 mm" and editor.typed_tenths==32004)
	editor.tile_size_input.value=300
	apply_size.pressed.emit()
	assert(editor.read_draft().site.tile_cm==300 and not editor.read_draft().site.has("tile_tenths"))
	for step in 3: editor.undo_button.pressed.emit()
	assert(source.text==original and editor.tile_size_input.value==150 and typed.text.is_empty())

func verify_fabrication_plan() -> void:
	var reference: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/fabrication-shop.json"))
	var draft=reference.duplicate(true)
	draft.site.dispatch=[11,8]
	draft.site.erase("tile_cm")
	for station in draft.stations: station.y=2
	var source=TextEdit.new()
	root.add_child(source)
	source.text=JSON.stringify(draft)
	var editor=Editor.new()
	root.add_child(editor)
	editor.setup(source)
	var plan=Image.create_empty(120,100,false,Image.FORMAT_RGBA8)
	plan.fill(Color("#d9e5ec"))
	for station in reference.stations:
		plan.fill_rect(Rect2i(int(station.x)*10,int(station.y)*10,10,10),Color("#345262"))
	var path="user://fabrication-plan-fixture.png"
	assert(plan.save_png(path)==OK and editor.load_underlay(path).is_empty())
	assert(editor.underlay_span==Vector2(12,10))
	var units: OptionButton=editor.find_child("TileUnits",true,false)
	units.select(1)
	units.item_selected.emit(1)
	editor.tile_size_input.value=4.92
	editor.find_child("ApplySiteSize",true,false).pressed.emit()
	assert(editor.dimension_summary.text.contains("18.00 m (59.06 ft)"))
	assert(editor.dimension_summary.text.contains("15.00 m (49.21 ft)"))
	editor.brush.select(2)
	editor.grid.get_child(70).pressed.emit()
	for index in reference.stations.size():
		editor.open_equipment_editor("stations",index)
		var dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Machine editor")[0]
		dialog.find_child("y",true,false).value=reference.stations[index].y
		dialog.confirmed.emit()
		await process_frame
		assert(editor.read_draft().stations[index].y==3)
	editor.check_handling_route()
	var clearance=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Handling route")[0]
	var body=clearance.get_child(0)
	assert(body.get_child(1).text.contains("15.00 m (49.21 ft)"))
	body.get_child(0).get_node("load_width").value=220
	body.get_child(0).get_node("load_length").value=220
	body.get_child(3).pressed.emit()
	assert(body.get_child(1).text.begins_with("No handling route fits"))
	clearance.confirmed.emit()
	await process_frame
	var layout=ScenarioLayout
	var saved=layout.decode(layout.export_layout(editor.read_draft()).text).layout
	var imported=layout.apply_layout(draft,saved)
	assert(imported.has("draft"))
	assert(imported.model.s.site.tile_cm==150 and imported.model.dispatch_cell()==Vector2i(10,5))
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	assert(game.start_workplace_case(JSON.stringify(imported.draft)).is_empty())
	game.set_speed(60)
	game.play_button.pressed.emit()
	for tick in range(250):
		if not game.running: break
		game._process(game.SECONDS_PER_TICK)
	assert(game.model.s.completed==3 and game.model.s.finance.collected==4500)
	game.queue_free()
	editor.queue_free()
	source.queue_free()
	DirAccess.remove_absolute(path)
	await process_frame
	print("PASS: scaled Fabrication Shop, 18 x 15 m, edited against a synthetic underlay, clearance recheck, layout import, three orders and $4,500 collected.")

func test_work_rooms(editor) -> void:
	editor.find_child("WorkRooms",true,false).pressed.emit()
	var dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Work rooms")[0]
	var body=dialog.get_child(0)
	var fields=body.get_child(2)
	body.get_child(1).text="Process room"
	fields.get_node("room_width").value=12
	fields.get_node("room_height").value=10
	dialog.confirmed.emit()
	await process_frame
	var draft: Dictionary=editor.read_draft()
	assert(draft.site.rooms[0].name=="Process room")
	assert(editor.grid.get_child(10).tooltip_text.contains("Process room"))
	var model=Scenario.parse(JSON.stringify(draft)).model
	var rooms=PlannerRooms
	var cells=rooms.parse(model.s.site).tiles
	assert(rooms.access_issue(model,cells,0,0).is_empty())
	model.tick()
	assert(model.s.stations.filter(func(station): return station.busy>=0).size()==1)
	assert(rooms.access_issue(model,cells,1,1).contains("capacity"))
	draft.site.rooms[0].access="lead"
	model=Scenario.parse(JSON.stringify(draft)).model
	for i in range(10): model.tick()
	assert(model.s.stations.all(func(station): return station.busy<0))
	model.s.business.lead=0
	model.tick()
	assert(model.s.stations.any(func(station): return station.busy==0))
	editor.undo_button.pressed.emit()
	assert(not editor.read_draft().site.has("rooms"))
	draft.site.rooms[0]={"name":"Rest area","bounds":[1,6,2,2],"capacity":1,"access":"qualified","purpose":"break"}
	model=Scenario.parse(JSON.stringify(draft)).model
	for worker in model.s.workers: worker.break_until=12
	for minute in range(10): model.tick()
	var resting: Array=model.s.workers.filter(func(worker): return worker.task=="Break room")
	assert(resting.size()==1,"Only one worker may reserve the break room.")
	var room_tiles=rooms.parse(model.s.site).tiles
	assert(room_tiles.get(model.cell_vec(resting[0].cell),{}).get("purpose")=="break")
	for minute in range(3): model.tick()
	assert(model.s.workers.all(func(worker): return worker.task not in ["To break room","Break room"]))
	draft.site.rooms[0]={"name":"Purchasing desk","bounds":[8,8,1,1],"capacity":1,"access":"qualified","purpose":"office"}
	draft.stock=[0,0,0]
	model=Scenario.parse(JSON.stringify(draft)).model
	model.s.business.lead=0
	model.s.business.purchase_limit=1000
	model.tick()
	assert(model.s.workers[0].task=="To purchasing office")
	assert(model.s.business.get("lead_spend",0)==0)
	for minute in range(30):
		if model.s.business.get("lead_spend",0)>0: break
		model.tick()
	assert(model.s.business.get("lead_spend",0)>0)
	assert(model.cell_vec(model.s.workers[0].cell)==Vector2i(8,8))
	var restricted=draft.duplicate(true)
	restricted.site.rooms[0].access="lead"
	model=Scenario.parse(JSON.stringify(restricted)).model
	model.s.business.lead=0
	model.s.workers[1].cell=[8,8]
	assert(not rooms.advance_office(model,model.s.workers[1]),"A backup cannot submit a purchase from a lead-only office.")
	var closed=draft.duplicate(true)
	closed.site.rooms[0].bounds=[8,8,1,1]
	var row: String=closed.site.mask[8]
	closed.site.mask[8]=row.left(8)+"#"+row.substr(9)
	assert(Scenario.parse(JSON.stringify(closed)).get("error","").contains("floor tile"))

func test_turn_envelope() -> void:
	var model=Scenario.Model.new()
	model.s.stations=[]
	model.s.site={"width":5,"height":5,"tile_cm":100,"mask":["#####","#...#","###.#","###.#","#####"]}
	var solver=PlannerVehicleRoute
	var start=Vector2i(1,1)
	var finish=Vector2i(3,3)
	assert(solver.find_route(model,start,finish,65,65).size()==5)
	assert(solver.find_route(model,start,finish,95,95).is_empty(),"A load that fits straight cannot necessarily turn.")
	model.s.site.mask=["##...","#....","##...","###.#","#####"]
	assert(solver.find_route(model,start,finish,95,95).size()==5,"Clearing the turn envelope restores a route.")

func test_equipment_templates(editor) -> void:
	var catalog=PlannerEquipmentTemplates
	editor.find_child("EquipmentTemplates",true,false).pressed.emit()
	var dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Equipment templates")[0]
	var body=dialog.get_child(0)
	assert(body.get_child(1).item_count==catalog.all_process().size() and catalog.all_process().size()==catalog.PROCESS.size()+80)
	var fields=body.get_child(2)
	fields.get_node("anchor_x").value=1
	fields.get_node("anchor_y").value=0
	dialog.confirmed.emit()
	var draft: Dictionary=editor.read_draft()
	var model=Scenario.parse(JSON.stringify(draft)).model
	var shear=model.s.stations.back()
	assert(shear.name=="Bench shear" and shear.process_minutes==8 and shear.max_workpiece.kg==35 and shear.output_buffer==1)
	var rack=catalog.apply(draft,0,true,Vector2i(8,0),0)
	assert(not rack.has("error"),str(rack.get("error","")))
	var rack_model=Scenario.parse(JSON.stringify(rack.draft)).model
	assert(rack_model.s.supply.warehouse.locations.back().capacity==12)
	var freight: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	var cart=catalog.apply(freight,15,true,Vector2i.ZERO,0)
	assert(not cart.has("error"),str(cart.get("error","")))
	assert(Scenario.parse(JSON.stringify(cart.draft)).model.s.shipping.outbound_cart.capacity_kg==3000)
	var packing=catalog.apply(freight,23,true,Vector2i.ZERO,0)
	assert(not packing.has("error"),str(packing.get("error","")))
	var resolved=Scenario.parse(JSON.stringify(packing.draft)).model
	assert(resolved.s.shipping.stations.any(func(profile): return profile.format=="Crate" and profile.minutes==22))
	editor.undo_button.pressed.emit()
