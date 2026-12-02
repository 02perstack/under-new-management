extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const Planner=preload("res://game/planner/scenario_planner.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")

var paths: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var passed=await verify()
	for path in paths: DirAccess.remove_absolute(path)
	if not passed:
		quit(1)
		return
	print("PASS: layout-only exchange, preview, cancel, incompatible and stale imports, scenario preservation and remapped scheduled machine references.")
	quit()

func verify() -> bool:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	var setup: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	var opener: Button=setup.find_child("LayoutFiles",true,false)
	var editor=opener.get_parent().get_parent()
	var source: TextEdit=editor.source
	var base: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	base.stations[1].outages=[[48,52]]
	base.links=[{"from":[2,4],"to":[5,4],"minutes":4,"capacity":1,"outages":[[15,20]]}]
	base.input_sources={"site":"measured","stations":"estimate","links":"measured","orders":"measured"}
	var before: String=JSON.stringify(base)
	source.text=before
	editor.draw_grid()
	opener.pressed.emit()
	var planner: Planner=editor.get_children().filter(func(node): return node is Planner)[0]
	await process_frame
	if DisplayServer.get_name()!="headless":
		assert(planner.size.x<root.get_visible_rect().size.x and planner.size.y<root.get_visible_rect().size.y,str(planner.size))
		assert(planner.get_ok_button().is_visible_in_tree() and planner.get_cancel_button().is_visible_in_tree())
	assert(planner.get_viewport().gui_get_focus_owner()==planner.find_child("OpenLayout",true,false))
	assert(planner.get_ok_button().disabled)
	var saved_path="user://layout-export-%d.json" % Time.get_ticks_usec()
	paths.append(saved_path)
	planner.find_child("ExportLayout",true,false).pressed.emit()
	if DisplayServer.get_name()=="headless":
		var exchange=planner.get_children().filter(func(node): return node is Exchange)[0]
		exchange.get_child(0).file_selected.emit(saved_path)
		await process_frame
		assert(planner.feedback.text=="Layout saved.")
	else:
		var exchange=planner.get_children().filter(func(node): return node is Exchange)[0]
		exchange.get_child(0).canceled.emit()
		await process_frame
		assert(Exchange.write_text(saved_path,Layout.export_layout(base).text).has("saved"))
	assert(source.text==before)
	var read=Exchange.read_text(saved_path,Scenario.MAX_TEXT)
	var decoded=Layout.decode(read.text)
	assert(decoded.has("layout"),str(decoded))
	var layout: Dictionary=decoded.layout
	assert(layout.format==Layout.FORMAT and layout.version==1)
	assert(not layout.has("name") and not layout.has("orders") and not layout.has("receiving"))
	assert(not layout.stations[1].has("outages") and not layout.links[0].has("outages"))
	assert(layout.site.receiving==base.site.receiving)
	assert(Layout.decode(JSON.stringify(base)).has("error"))
	assert(Layout.decode("x".repeat(Scenario.MAX_TEXT+1)).has("error"))
	var polluted=layout.duplicate(true)
	polluted.orders=base.orders
	assert(Layout.decode(JSON.stringify(polluted)).has("error"))

	var moved=layout.duplicate(true)
	moved.site.width=14
	moved.site.height=11
	moved.site.mask=[]
	for y in 11: moved.site.mask.append("..............")
	moved.site.mask[10]=".............#"
	moved.site.dispatch=[13,5]
	moved.site.zones={"aisle":[[3,6]]}
	moved.site.aisle_capacity=2
	moved.stations=[layout.stations[1].duplicate(true),layout.stations[2].duplicate(true),layout.stations[0].duplicate(true)]
	moved.stations[1].x=9
	var direct=Layout.apply_layout(base,moved)
	assert(direct.has("draft"),str(direct))
	assert(direct.draft.safety_incidents[0].station==0 and direct.draft.stations[0].outages==base.stations[1].outages)
	assert(direct.draft.links[0].outages==base.links[0].outages and base.safety_incidents[0].station==1)
	var incompatible=moved.duplicate(true)
	incompatible.site.mask[5]="....#........."
	planner.stage_import({"text":JSON.stringify(incompatible)})
	assert(planner.get_ok_button().disabled and planner.feedback.text.contains("warehouse") and source.text==before,planner.feedback.text)
	incompatible=moved.duplicate(true)
	incompatible.stations[0].name="Another assembly bench"
	planner.stage_import({"text":JSON.stringify(incompatible)})
	assert(planner.get_ok_button().disabled and planner.feedback.text.contains("scheduled machine") and source.text==before)
	incompatible=moved.duplicate(true)
	incompatible.links=[]
	planner.stage_import({"text":JSON.stringify(incompatible)})
	assert(planner.get_ok_button().disabled and planner.feedback.text.contains("scheduled outage") and source.text==before)
	var moved_text=JSON.stringify(moved)
	if DisplayServer.get_name()=="headless":
		var import_path="user://layout-import-%d.json" % Time.get_ticks_usec()
		paths.append(import_path)
		assert(Exchange.write_text(import_path,moved_text).has("saved"))
		planner.find_child("OpenLayout",true,false).pressed.emit()
		var exchange=planner.get_children().filter(func(node): return node is Exchange)[0]
		exchange.get_child(0).file_selected.emit(import_path)
		await process_frame
	else:
		planner.stage_import({"text":moved_text})
	assert(not planner.get_ok_button().disabled and planner.preview.text.contains("14 × 11") and source.text==before)
	planner.canceled.emit()
	await process_frame
	assert(source.text==before and setup.gui_get_focus_owner()==opener)

	opener.pressed.emit()
	planner=editor.get_children().filter(func(node): return node is Planner)[0]
	planner.stage_import({"text":moved_text})
	var current=base.duplicate(true)
	current.name="Revised scenario"
	source.text=JSON.stringify(current)
	planner.confirmed.emit()
	assert(planner.get_ok_button().disabled and planner.feedback.text.contains("scenario changed") and JSON.parse_string(source.text).name=="Revised scenario")
	planner.stage_import({"text":moved_text})
	planner.confirmed.emit()
	var saved: Dictionary=JSON.parse_string(source.text)
	assert(saved.name=="Revised scenario" and saved.orders==base.orders and saved.warehouse==base.warehouse)
	assert(saved.receiving==base.receiving and saved.shipping==base.shipping)
	assert(saved.safety_incidents[0].station==0 and saved.stations[0].outages==[[48.0,52.0]])
	assert(saved.input_sources=={"site":"assumption","stations":"assumption","links":"assumption","orders":"measured"})
	assert(saved.site.dispatch==[13.0,5.0] and saved.stations[1].x==9)
	assert(editor.width_input.value==14 and editor.height_input.value==11 and editor.grid.columns==14)
	assert(Scenario.parse(source.text).has("model"))
	await process_frame
	return true
