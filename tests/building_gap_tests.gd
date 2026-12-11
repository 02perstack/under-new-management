extends "res://tests/test_case.gd"
## ACC-1500..1509: the missing parts of HC-11, HC-24, HF-20, HF-21, HF-22, HF-24, AUD-06, PX-024 and PX-037.
const Model=preload("res://game/sim/simulation.gd")
const Editor=preload("res://game/planner/site_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Templates=preload("res://game/sim/planner_area_templates.gd")
const Rooms=preload("res://game/sim/planner_rooms.gd")
const Painter=preload("res://game/render/floor_painter.gd")
const Save=preload("res://game/sim/save_validation.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func parse(draft: Dictionary):
	var result: Dictionary=Scenario.parse(JSON.stringify(draft))
	check(not result.has("error"),"the draft loads: "+str(result.get("error","")))
	return result.get("model")

func draft_with_machine(extra: Dictionary) -> Dictionary:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.tile_cm=100
	draft.stations[0]={"kind":0,"x":4,"y":4,"rotation":0}.merged(extra,true)
	draft.site.mask=blank_mask()
	return draft

func blank_mask() -> Array:
	var rows: Array=[]
	for y in 10: rows.append(".".repeat(12))
	return rows

func button(parent: Node, text: String) -> Button:
	for found in parent.find_children("*","Button",true,false):
		if found.text==text and not found.is_queued_for_deletion(): return found
	return null

func editor_for(draft: Dictionary) -> Control:
	var editor=Editor.new()
	root.add_child(editor)
	var source=TextEdit.new()
	root.add_child(source)
	source.text=JSON.stringify(draft)
	editor.setup(source)
	return editor

## ACC-1500 HC-24 and ACC-1501 PX-024.
func floor_mouse_and_lead() -> void:
	var camera=game.floor_camera
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=camera.iso(Vector2(8,8))
	camera._gui_input(press)
	var before: Vector2=game.pan
	var move:=InputEventMouseMotion.new()
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	move.position=press.position+Vector2(60,30)
	move.relative=Vector2(60,30)
	camera._gui_input(move)
	check(game.pan.is_equal_approx(before+Vector2(60,30)),"ACC-1500 dragging the floor moves the view with the pointer: %s" % (game.pan-before))
	var release:=InputEventMouseButton.new()
	release.button_index=MOUSE_BUTTON_LEFT
	release.position=move.position
	camera._gui_input(release)
	before=game.pan
	move.button_mask=0
	camera._gui_input(move)
	check(game.pan==before,"ACC-1500 moving without a button does not pan")
	var worker: Dictionary=game.model.s.workers[0]
	var ids=func(): return game.floor_painter.crew_markers(worker).map(func(marker): return marker.id)
	check(not "LEAD" in ids.call(),"no lead marker before a lead is named")
	game.model.s.business.lead=0
	check("LEAD" in ids.call(),"ACC-1501 the lead carries a LEAD word and shape on the floor")
	game.model.s.business.lead=-1

## ACC-1502 PX-037 and ACC-1503 HF-24.
func selected_objects() -> void:
	game.model=parse(JSON.parse_string(FileAccess.get_file_as_string("res://Training/belt-clearance.json")))
	game.build_mode=false
	game.selected_station=-1
	var link: Dictionary=game.model.s.links[0]
	var tile: Vector2i=game.model.cell_vec(link.route[link.route.size()/2])
	game.floor_camera.activate_floor_tile(tile)
	await settle()
	var text: String=game.report_text.text
	check(game.report_panel.visible and text.contains("BELT OR LINK 1") and text.contains("Throughput") and text.contains("Orders affected"),"ACC-1502 clicking a belt shows throughput and affected orders: "+text)
	var model=Model.new()
	model.s.site={"zones":{"aisle":[[1,4]]},"aisle_capacity":1}
	model.s.workers[0].cell=[1,5]
	model.s.workers[0].merge({"task":"To pickup","path":[[1,4]],"job":0,"station":0},true)
	model.s.stations[0].busy=0
	model.s.jobs[0].status="Assigned"
	SitePlacement.ensure_fleet(model)
	model.s.fleet.crossings=[[1,4]]
	check(model.s.workers[0].name in Traffic.affected_at(model,[Vector2i(1,4)]).people,"ACC-1503 a crossing names the people whose path uses it")
	game.model=model
	var lines: String="\n".join(game.layout_routes.tile_lines(Vector2i(1,4)))
	check(lines.contains("CROSSING") and lines.contains("Loads:") and lines.contains(str(model.s.workers[0].name)) and lines.contains("Operations:"),"ACC-1503 a crossing lists loads, people and operations: "+lines)

## ACC-1504 AUD-06: the planner's compare runs compare_layouts and shows dispatch beside labour and transfer.
func planner_compare() -> void:
	var editor=editor_for(JSON.parse_string(Scenario.template()))
	editor.open_traffic_study()
	var dialog=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Factory traffic study")[0]
	button(dialog,"Keep layout as reference").pressed.emit()
	var shown: String=""
	for label in dialog.find_children("*","Label",true,false):
		if label.text.begins_with("Change vs reference"): shown=label.text
	check(shown.contains("Labour +0") and shown.contains("Transfer +0") and shown.contains("Dispatch +0"),"ACC-1504 labour, transfer and dispatch are compared separately: "+shown)
	var yard: Dictionary=JSON.parse_string(Scenario.template())
	yard.site.dispatch=[11,5]
	var model=parse(yard)
	model.s.jobs[0].status="Ready to dispatch"
	model.s.jobs[0].cell=model.s.site.receiving.duplicate()
	check(int(Traffic.analyze(model,5).dispatch_minutes)>0,"ACC-1504 a finished batch waiting to leave counts as dispatch time")
	editor.queue_free()

## ACC-1505 HF-20: second distance, dimension lock, and the plan against the isometric floor.
func measured_plan() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.tile_cm=100
	draft.site.mask=blank_mask()
	var editor=editor_for(draft)
	var path="user://building-gap-underlay.png"
	var image=Image.create_empty(20,10,false,Image.FORMAT_RGBA8)
	image.save_png(path)
	editor.load_underlay(path)
	editor.calibrate_underlay("12 m")
	check(editor.check_underlay("6 m").contains("holds"),"ACC-1505 a matching second distance confirms the calibration")
	check(editor.check_underlay("9 m").contains("again"),"ACC-1505 a second distance that disagrees says so")
	editor.lock_dimensions.button_pressed=true
	var locked: String=editor.source.text
	editor.width_input.value=14
	editor.resize_site()
	check(editor.source.text==locked and editor.feedback.text.contains("locked"),"ACC-1505 locked dimensions refuse a resize")
	check(parse(editor.read_draft()).s.site.locked,"ACC-1505 the lock saves with the site")
	editor.lock_dimensions.button_pressed=false
	check(not editor.read_draft().site.has("locked"),"unticking unlocks")
	editor.queue_free()
	draft.site.mask[2]="....#......."
	draft.site.structure=[{"tile":[4,2],"kind":"column"}]
	draft.site.terrain=[{"name":"Loading yard","kind":"yard","surface":"gravel","bounds":[8,0,2,2]}]
	var plan=editor_for(draft)
	game.model=parse(draft)
	var camera=game.floor_camera
	var same: bool=true
	for turn in 4:
		for y in game.model.site_height():
			for x in game.model.site_width():
				var cell=Vector2i(x,y)
				if (plan.grid.get_child(y*game.model.site_width()+x).text in ["×","C","W"])==game.model.floor_has(cell): same=false
				if camera.from_screen(camera.iso(Vector2(cell)))!=cell: same=false
		camera.rotate_camera(1)
	check(same,"ACC-1505 every plan tile is the same floor tile in all four isometric views")
	check(game.model.s.site.terrain[0].name=="Loading yard" and game.model.s.site.structure[0].kind=="column","ACC-1505 yards and columns reach play")
	game.queue_redraw()
	await settle()
	plan.queue_free()

## ACC-1506 HF-21.
func machine_services() -> void:
	var extra: Dictionary={"infeed":1,"outfeed":3,"utilities":["power","air"],"max_workpiece":{"kg":50,"cm":250},"name":"Long sheet brake"}
	var draft: Dictionary=draft_with_machine(extra)
	draft.site.utilities={"power":[[4,3]]}
	draft.site.mask[4]="..#........."
	var model=parse(draft)
	var by: Dictionary={}
	for finding in Model.MachineServices.findings(model,model.s.stations[0]): by[finding.check]=finding
	check(not by.infeed.ok and by.infeed.cells.size()==3 and by.infeed.text.contains("long stock"),"ACC-1506 long stock cannot be presented past the wall: "+by.infeed.text)
	check(by.outfeed.ok and by.power.ok and by.air["class"]=="unknown","ACC-1506 outfeed clear, power reaches, air unrecorded")
	var moved: Dictionary=SitePlacement.machine_preview(model,0,Vector2i(5,6),0,Vector2i.ONE,0)
	check(moved.services.any(func(finding): return finding.check=="air") and SitePlacement.preview_text(moved).contains("Compressed air"),"ACC-1506 moving the machine in play says which service fails")
	model.s.stations[0].attachment="fitted"
	check(Model.MachineServices.port_cells(model,model.s.stations[0],"infeed").size()==4,"ACC-1506 a fitted infeed table lengthens the run")
	check(Save.check_site(model.s.site),"the save accepts supply points")
	var editor=editor_for(draft_with_machine({}))
	var fields=GridContainer.new()
	root.add_child(fields)
	var controls: Dictionary={}
	var items: Dictionary=editor.read_draft()
	editor.fill_equipment_fields(fields,controls,"stations",items.stations[0])
	controls.infeed.select(2)
	controls.utilities.air.button_pressed=true
	controls.attachment.select(2)
	check(editor.update_equipment(items,"stations",0,controls,false).is_empty(),"the machine editor saves")
	var saved: Dictionary=items.stations[0]
	check(saved.infeed==1 and saved.utilities==["air"] and saved.attachment=="fitted","ACC-1506 the author sets ports, utilities and attachment: %s" % [saved])
	for index in editor.brush.item_count:
		if editor.brush.get_item_metadata(index)=="supply:power": editor.brush.select(index)
	editor.edit_tile(Vector2i(1,1))
	check(editor.read_draft().site.utilities.power==[[1.0,1.0]] or editor.read_draft().site.utilities.power==[[1,1]],"ACC-1506 a supply point is painted on the plan")
	editor.queue_free()
	fields.queue_free()

## ACC-1507 HF-22.
func areas() -> void:
	var draft: Dictionary=draft_with_machine({})
	var placed: Dictionary=Templates.apply(draft,7,Vector2i(5,1),false)
	check(placed.has("draft") and placed.draft.site.areas[0].stock=="quarantine","ACC-1507 a template names its area and allowed stock: "+str(placed.get("error","")))
	if not placed.has("draft"): return
	var editor=editor_for(placed.draft)
	editor.open_area_rules()
	var dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Area rules")[0]
	dialog.find_child("AreaLeadOnly",true,false).button_pressed=true
	dialog.find_child("capacity",true,false).value=1
	dialog.confirmed.emit()
	var area: Dictionary=editor.read_draft().site.areas[0]
	check(area.access=="lead" and int(area.capacity)==1,"ACC-1507 the author edits capacity and permission")
	var model=parse(editor.read_draft())
	for index in 2:
		model.s.jobs[index].status="Waiting"
		model.s.jobs[index].cell=[5,1]
	var seen: Dictionary=Model.SiteAreas.occupancy(model,model.s.site.areas[0])
	check(seen.breaches.size()==2,"ACC-1507 wrong stock and over capacity are both reported: %s" % [seen.breaches])
	model.s.site.areas[0].tiles=[[model.service_cell(0).x,model.service_cell(0).y]]
	check(Rooms.access_issue(model,{},0,0).contains("lead"),"ACC-1507 a lead-only area refuses other crew work")
	model.s.business.lead=0
	check(Rooms.access_issue(model,{},0,0).is_empty(),"the lead may work there")
	editor.queue_free()

## ACC-1508 HF-24 services view.
func services_view() -> void:
	var draft: Dictionary=draft_with_machine({"utilities":["air"],"max_workpiece":{"kg":1,"cm":1}})
	var model=parse(draft)
	model.s.jobs[0].workpiece={"kg":5,"cm":5}
	model.s.jobs[0].stage=0
	var text: String="\n".join(Painter.service_tags(model).map(func(tag): return tag.text))
	check(text.contains("Compressed air") and text.contains("Too big for this machine"),"ACC-1508 the Services view names the missing utility and orders that do not fit: "+text)
	game.model=model
	game.set_floor_view(5)
	game.queue_redraw()
	await settle()
	check(game.overlay_legend.text.contains("Utility"),"ACC-1508 the Services view is offered with a legend")
	game.set_floor_view(0)

## ACC-1509 HC-11.
func shaped_machine() -> void:
	var draft: Dictionary=draft_with_machine({})
	var editor=editor_for(draft)
	var fields=GridContainer.new()
	root.add_child(fields)
	var controls: Dictionary={}
	var items: Dictionary=editor.read_draft()
	editor.fill_equipment_fields(fields,controls,"stations",items.stations[0])
	controls.width.value=3
	controls.height.value=2
	await settle()
	for index in [1,2]: controls.shape.get_child(index).button_pressed=false
	check(editor.update_equipment(items,"stations",0,controls,false).is_empty() and items.stations[0].shape==["#..","###"],"ACC-1509 the author draws an L-shaped machine: %s" % [items.stations[0].get("shape")])
	var model=parse(items)
	var station: Dictionary=model.s.stations[0]
	check(model.station_cells(station).size()==4 and not model.blocked(Vector2i(5,4)) and model.blocked(Vector2i(6,5)),"ACC-1509 only drawn tiles block the floor")
	check(model.service_cell(0)==Vector2i(4,6),"the operator stands against the machine")
	station.rotation=1
	check(model.station_cells(station).size()==4 and Vector2i(5,4) in model.station_cells(station),"ACC-1509 the shape turns with the machine: %s" % [model.station_cells(station)])
	var restored=model.copy_model()
	check(restored.s.stations[0].shape==["#..","###"] and Model.valid_shape(restored.s.stations[0].shape,[3,2]),"the shape round-trips")
	game.model=model
	game.queue_redraw()
	await settle()
	editor.queue_free()
	fields.queue_free()

func run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	floor_mouse_and_lead()
	await selected_objects()
	planner_compare()
	await measured_plan()
	machine_services()
	areas()
	await services_view()
	await shaped_machine()
	if failures.is_empty(): print("PASS: building gap %d checks: ACC-1500 ACC-1501 ACC-1502 ACC-1503 ACC-1504 ACC-1505 ACC-1506 ACC-1507 ACC-1508 ACC-1509 " % checks)
	quit(1 if not failures.is_empty() else 0)
