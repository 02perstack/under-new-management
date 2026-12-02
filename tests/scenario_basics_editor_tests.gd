extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const Basics=preload("res://game/planner/scenario_basics_editor.gd")

var editor: VBoxContainer
var source: TextEdit
var opener: Button

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not await verify():
		quit(1)
		return
	print("PASS: visual scenario basics, presets, opening resources, validation, compact controls, cancel and playable draft.")
	quit()

func verify() -> bool:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	var panel: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	opener=panel.find_child("ScenarioBasics",true,false)
	editor=opener.get_parent().get_parent()
	source=editor.source
	assert(editor.aisle_limit.prefix.is_empty())
	var aisle_row=editor.aisle_limit.get_parent()
	assert(aisle_row.get_child(editor.aisle_limit.get_index()-1).text=="Entries/lane")
	var original: Dictionary=JSON.parse_string(source.text)
	original.input_sources.stock="measured"
	original.input_sources.cash="measured"
	original.input_sources.wip_cap="estimate"
	source.text=JSON.stringify(original)
	var before=source.text
	await process_frame
	var dialog=open_basics()
	await process_frame
	assert(dialog.get_viewport().gui_get_focus_owner()==dialog.title_input)
	if DisplayServer.get_name()!="headless":
		assert(dialog.size.x<root.get_visible_rect().size.x and dialog.size.y<root.get_visible_rect().size.y,str(dialog.size))
		assert(dialog.get_ok_button().is_visible_in_tree() and dialog.get_cancel_button().is_visible_in_tree())
		assert(editor.aisle_limit.get_line_edit().size.x>=22)
	dialog.preset.select(2)
	dialog.preset.item_selected.emit(2)
	assert(dialog.cash.value==18000 and dialog.wip.value==5 and dialog.stock[2].value==8)
	assert(source.text==before)
	dialog.title_input.text="  "
	dialog.confirmed.emit()
	assert(dialog.feedback.text.contains("scenario name") and source.text==before)
	dialog.canceled.emit()
	await process_frame
	assert(source.text==before and panel.gui_get_focus_owner()==opener)

	dialog=open_basics()
	dialog.title_input.text="Café assembly shift"
	dialog.cash.value=6400
	dialog.wip.value=2
	dialog.stock[0].value=19
	dialog.stock[1].value=6
	dialog.confirmed.emit()
	var changed: Dictionary=JSON.parse_string(source.text)
	assert(changed.name=="Café assembly shift" and changed.cash==6400 and changed.wip_cap==2 and changed.stock==[19.0,6.0,0.0])
	assert(changed.site==original.site and changed.orders==original.orders and changed.workers==original.workers)
	assert(changed.input_sources.stock=="assumption" and changed.input_sources.cash=="assumption" and changed.input_sources.wip_cap=="assumption")
	var parsed=Scenario.parse(source.text)
	assert(parsed.has("model"),str(parsed))
	assert(parsed.model.s.cap==2 and parsed.model.s.cash==6400 and parsed.model.s.supply.stock==[19,6,0])
	await process_frame
	before=source.text
	dialog=open_basics()
	dialog.confirmed.emit()
	assert(JSON.parse_string(source.text)==changed)
	await process_frame
	assert(game.start_workplace_case(source.text).is_empty())
	assert(game.model.s.workplace.name=="Café assembly shift")
	return true

func open_basics() -> Basics:
	opener.pressed.emit()
	return editor.get_children().filter(func(node): return node is Basics and not node.is_queued_for_deletion())[0]
