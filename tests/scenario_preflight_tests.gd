extends "res://tests/test_case.gd"

const Scenario=preload("res://game/sim/scenario_io.gd")
const Checks=preload("res://game/sim/scenario_preflight.gd")
const Preflight=preload("res://game/planner/scenario_preflight_dialog.gd")
const Receiving=preload("res://game/planner/scenario_receiving_editor.gd")
const Safety=preload("res://game/planner/scenario_safety_editor.gd")

var setup: ConfirmationDialog
var source: TextEdit
var opener: Button
var editor: VBoxContainer

func run() -> void:
	if not await verify():
		quit(1)
		return
	print("PASS: Sandbox preflight flags parser, access, machine, logistics and crew/safety findings and focuses the matching tile or editor.")
	quit()

func verify() -> bool:
	# B5: at 800x600 the preflight text grows to stay at least 16 px; full-size windows keep the base size.
	if Preflight.text_size(Vector2i(800,600),13)<16 or Preflight.text_size(Vector2i(800,600),12)<16 or Preflight.text_size(Vector2i(1440,900),13)!=13:
		print("FAIL: preflight text at 800x600 is %d px" % Preflight.text_size(Vector2i(800,600),12))
		return false
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	setup=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	opener=setup.find_child("OpenPreflight",true,false)
	editor=opener.get_parent().get_parent()
	source=editor.source
	var draft: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	draft.orders[0].workpiece={"kg":70,"cm":120}
	draft.stations[1].max_workpiece={"kg":30,"cm":100}
	draft.workers=[{"name":"Mara","skills":[0,2],"x":1,"y":8,"hourly_wage":30}]
	var starting=JSON.stringify(draft)
	source.text=starting
	editor.draw_grid()
	assert(Scenario.parse(starting).has("model"))
	var dialog=open_dialog()
	await process_frame
	if DisplayServer.get_name()!="headless":
		assert(dialog.size.x<root.get_visible_rect().size.x and dialog.size.y<root.get_visible_rect().size.y,str(dialog.size))
		assert(dialog.get_ok_button().is_visible_in_tree() and dialog.action.is_visible_in_tree())
	assert(dialog.get_viewport().gui_get_focus_owner()==dialog.list)
	assert(dialog.summary.text.begins_with("0 validation blockers"))
	assert(dialog.findings.any(func(finding): return finding.text.contains("No worker is qualified for Assembly.")))
	var category=category_index(dialog,"Machines")
	dialog.category.select(category)
	dialog.category.item_selected.emit(category)
	assert(dialog.list.item_count==1)
	assert(dialog.list.get_item_metadata(0).index==1 and dialog.detail.text.contains("70 kg"))
	dialog.action.pressed.emit()
	await process_frame
	assert(editor.preflight_tile==Vector2i(5,4) and is_instance_valid(editor.preflight_target))
	assert(editor.preflight_target.has_theme_stylebox_override("normal"))
	await process_frame
	assert(centred(editor.grid_scroll,editor.preflight_target),"PX-040: the selected finding's tile is centred in the grid view")
	var machine: ConfirmationDialog=editor.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Machine editor")[0]
	assert(machine.find_child("EquipmentPicker",true,false).selected==1)
	assert(source.text==starting)
	machine.canceled.emit()
	await process_frame

	dialog=open_dialog()
	select_text(dialog,"units short")
	dialog.action.pressed.emit()
	await process_frame
	assert(editor.preflight_tile==Vector2i(0,5))
	var dock: Receiving=editor.get_children().filter(func(node): return node is Receiving)[0]
	dock.canceled.emit()
	await process_frame
	dialog=open_dialog()
	select_text(dialog,"Near miss")
	dialog.action.pressed.emit()
	await process_frame
	assert(editor.preflight_tile==Vector2i(5,4))
	var safety: Safety=editor.get_children().filter(func(node): return node is Safety)[0]
	safety.canceled.emit()
	await process_frame

	var invalid=draft.duplicate(true)
	invalid.links=[{"from":[2,4],"to":[5,5],"minutes":4,"capacity":1}]
	source.text=JSON.stringify(invalid)
	editor.draw_grid()
	dialog=open_dialog()
	select_text(dialog,"Handoff 1")
	var issue=dialog.list.get_item_metadata(dialog.list.get_selected_items()[0])
	assert(issue.blocking and issue.tile==Vector2i(5,5) and issue.index==0)
	dialog.action.pressed.emit()
	await process_frame
	assert(editor.preflight_tile==Vector2i(5,5))
	var belts: ConfirmationDialog=editor.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Belts and handoffs")[0]
	assert(belts.find_child("EquipmentPicker",true,false).selected==0)
	belts.canceled.emit()
	await process_frame

	invalid=draft.duplicate(true)
	invalid.site.mask=[]
	for row in 10: invalid.site.mask.append("............")
	invalid.site.mask[4]=".....#......"
	source.text=JSON.stringify(invalid)
	dialog=open_dialog()
	select_text(dialog,"Assembly bench service tile")
	issue=dialog.list.get_item_metadata(dialog.list.get_selected_items()[0])
	assert(issue.blocking and issue.tile==Vector2i(5,4))
	dialog.get_ok_button().pressed.emit()
	await process_frame
	assert(setup.gui_get_focus_owner()==opener)

	# T-115: every blocker at once, each with a way to it.
	invalid=draft.duplicate(true)
	invalid.workers[0].y=40
	invalid.workers[0].x=3
	invalid.cash=-1
	invalid.safety_incidents[0].station=99
	source.text=JSON.stringify(invalid)
	dialog=open_dialog()
	var blockers: Array=dialog.findings.filter(func(finding): return finding.blocking)
	assert(blockers.map(func(finding): return finding.action)==["people","basics","safety"],str(blockers))
	select_text(dialog,"Mara is off the floor")
	assert(dialog.action.text=="Move onto the floor")
	dialog.action.pressed.emit()
	await process_frame
	assert(int(JSON.parse_string(source.text).workers[0].y)<10 and editor.feedback.text.contains("Mara"),editor.feedback.text)
	dialog=open_dialog()
	assert(dialog.findings.filter(func(finding): return finding.blocking).size()==2)
	dialog.get_ok_button().pressed.emit()
	await process_frame
	var orders: Dictionary=JSON.parse_string(Scenario.template())
	orders.orders[1].units=0
	assert(Checks.inspect(JSON.stringify(orders)).filter(func(finding): return finding.blocking).size()==1,"one fault is told once, without made-up faults after it")

	source.text="{"
	dialog=open_dialog()
	assert(dialog.list.item_count==1 and dialog.detail.text.contains("Invalid JSON"))
	dialog.action.pressed.emit()
	await process_frame
	assert(setup.gui_get_focus_owner()==source and source.is_visible_in_tree() and source.text=="{")
	return true

func category_index(dialog: Preflight, group: String) -> int:
	for index in dialog.category.item_count:
		if dialog.category.get_item_metadata(index)==group: return index
	assert(false,"Missing category "+group)
	return -1

func select_text(dialog: Preflight, expected: String) -> void:
	for index in dialog.list.item_count:
		if dialog.list.get_item_metadata(index).text.contains(expected):
			dialog.list.select(index)
			dialog.list.item_selected.emit(index)
			return
	assert(false,"Missing finding "+expected+" · "+str(dialog.findings))

func open_dialog() -> Preflight:
	opener.pressed.emit()
	return editor.get_children().filter(func(node): return node is Preflight and not node.is_queued_for_deletion())[0]

## Centred on each axis, unless the scroll is already at that axis's edge.
func centred(scroll: ScrollContainer, tile: Control) -> bool:
	var offset: Vector2=tile.get_global_rect().get_center()-scroll.get_global_rect().get_center()
	var bars=[scroll.get_h_scroll_bar(),scroll.get_v_scroll_bar()]
	for axis in 2:
		var bar: ScrollBar=bars[axis]
		var at_edge: bool=bar.value<=bar.min_value+0.5 or bar.value>=bar.max_value-bar.page-0.5
		if absf(offset[axis])>1.0 and not at_edge: return false
	return scroll.get_global_rect().encloses(tile.get_global_rect())
