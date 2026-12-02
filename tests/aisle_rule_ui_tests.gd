extends SceneTree

const Editor=preload("res://game/planner/site_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Zones=preload("res://game/sim/planner_zones.gd")

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.mask=[]
	for row in range(10): draft.site.mask.append("............")
	draft.site.dispatch=[11,8]
	var editor=Editor.new()
	root.add_child(editor)
	var source=TextEdit.new()
	root.add_child(source)
	source.text=JSON.stringify(draft)
	editor.setup(source)
	editor.open_aisle_rules()
	assert(editor.feedback.text.contains("Paint aisle"))
	assert(not JSON.parse_string(source.text).site.has("aisle_rules"))
	editor.brush.select(5)
	editor.edit_tile(Vector2i(4,4))
	editor.edit_tile(Vector2i(5,4))
	editor.aisle_limit.value=2
	var original: String=source.text
	var opener: Button=editor.find_children("*","Button",true,false).filter(func(child): return child.text=="Aisle rules")[0]
	opener.grab_focus()
	opener.pressed.emit()
	var dialog=find_dialog(editor)
	var body=dialog.get_child(0)
	var controls=body.get_child(1)
	var direction: OptionButton=controls.get_node("Direction")
	var lanes: SpinBox=controls.get_node("Lanes")
	var paint: CheckButton=controls.get_node("Paint")
	var tiles=body.get_child(3).get_node("AisleTiles")
	assert(tiles.get_child(4+4*12).text=="A1")
	assert(body.get_node("Summary").text.contains("2 entries/min"))
	assert(dialog.gui_get_focus_owner()==tiles.get_child(4+4*12))
	direction.select(1)
	direction.item_selected.emit(1)
	lanes.value=3
	assert(tiles.get_child(4+4*12).text=="E3")
	assert(body.get_node("Summary").text.contains("6 entries/min"))
	assert(source.text==original)
	paint.button_pressed=true
	tiles.get_child(5+4*12).pressed.emit()
	assert(tiles.get_child(5+4*12).text=="E3")
	dialog.canceled.emit()
	await process_frame
	await process_frame
	assert(source.text==original)
	assert(root.gui_get_focus_owner()==opener)
	opener.pressed.emit()
	dialog=find_dialog(editor)
	body=dialog.get_child(0)
	controls=body.get_child(1)
	direction=controls.get_node("Direction")
	lanes=controls.get_node("Lanes")
	direction.select(1)
	direction.item_selected.emit(1)
	lanes.value=3
	dialog.confirmed.emit()
	var result=Scenario.parse(source.text)
	assert(result.has("model"),str(result))
	assert(Zones.rule_at(result.model.s.site,Vector2i(4,4)).width==3)
	assert(Zones.rule_at(result.model.s.site,Vector2i(4,4)).direction=="east")
	assert(Zones.rule_at(result.model.s.site,Vector2i(5,4)).direction=="both")
	var east: Array=result.model.path_between(Vector2i(3,4),Vector2i(5,4))
	var west: Array=result.model.path_between(Vector2i(5,4),Vector2i(3,4))
	assert(east==[[4,4],[5,4]] and west.size()>east.size(),"Routing uses the marked one-way tile eastbound and detours westbound.")
	assert(editor.grid.get_child(4+4*12).tooltip_text.contains("east"))
	await process_frame
	opener.pressed.emit()
	dialog=find_dialog(editor)
	body=dialog.get_child(0)
	body.get_child(1).get_node("Reset").pressed.emit()
	dialog.confirmed.emit()
	assert(not JSON.parse_string(source.text).site.has("aisle_rules"))
	await process_frame
	draft=JSON.parse_string(source.text)
	draft.site.zones.aisle.append(draft.site.receiving)
	editor.write_draft(draft)
	var last_valid: String=source.text
	opener.pressed.emit()
	dialog=find_dialog(editor)
	body=dialog.get_child(0)
	controls=body.get_child(1)
	tiles=body.get_child(3).get_node("AisleTiles")
	tiles.get_child(5*12).pressed.emit()
	direction=controls.get_node("Direction")
	direction.select(2)
	direction.item_selected.emit(2)
	dialog.confirmed.emit()
	assert(source.text==last_valid)
	assert(not body.get_node("Error").text.is_empty())
	dialog.canceled.emit()
	print("PASS: aisle rule inspect, paint, cancel/focus, scenario round-trip, reset, and unreachable route rejection.")
	quit()

func find_dialog(editor) -> ConfirmationDialog:
	return editor.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Aisle direction and width")[0]
