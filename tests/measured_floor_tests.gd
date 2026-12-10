extends "res://tests/test_case.gd"
## ACC-1305 (#16): the known-dimension fixture (12 m x 8 m floor at 0.5 m tiles, a 600 x 400 px plan) keeps its shape,
## scale, origin and orientation through save and reload.

const Editor=preload("res://game/planner/site_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Save=preload("res://game/sim/save_validation.gd")

func run() -> void:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.site={"width":12,"height":10,"receiving":[0,5],"dispatch":[11,8],"tile_cm":50}
	var source=TextEdit.new()
	root.add_child(source)
	source.text=JSON.stringify(data)
	var editor=Editor.new()
	root.add_child(editor)
	editor.setup(source)
	var message: String=editor.set_floor_size("12 m","8 m")
	var site: Dictionary=JSON.parse_string(source.text).site
	check(site.width==24 and site.height==16 and message.contains("0.0 mm across"),"ACC-1305 12 x 8 m is 24 x 16 tiles with no rounding: "+message)
	var image=Image.create_empty(600,400,false,Image.FORMAT_RGBA8)
	var path: String="user://plan.png"
	image.save_png(path)
	check(editor.load_underlay(path).is_empty(),"the plan image loads")
	editor.open_underlay_settings()
	var dialog=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Plan underlay")[0]
	dialog.find_child("UnderlayWidth",true,false).text_submitted.emit("12 m")
	dialog.find_child("UnderlayTurn",true,false).item_selected.emit(2)
	editor.underlay_offset=Vector2(1,-2)
	dialog.confirmed.emit()
	var saved: Dictionary=JSON.parse_string(source.text).site.underlay
	check(editor.underlay_span==Vector2(24,16) and int(saved.width_tenths)==120000 and int(saved.depth_tenths)==80000 and saved.image=="plan.png",
		"ACC-1305 600 px for 12 m spans 24 tiles; only the file name is kept: "+str(saved))
	# Save and reload the scenario into a fresh editor, and the running state through save validation.
	var other=TextEdit.new()
	root.add_child(other)
	other.text=source.text
	var reopened=Editor.new()
	root.add_child(reopened)
	reopened.setup(other)
	check(reopened.underlay_span==Vector2(24,16) and reopened.underlay_offset==Vector2(1,-2) and reopened.underlay_turns==2 and reopened.underlay!=null,"ACC-1305 scale, origin, orientation and image return")
	var parsed: Dictionary=Scenario.parse(source.text)
	check(parsed.has("model"),"the measured scenario starts: "+str(parsed.get("error","")))
	if parsed.has("model"):
		var state: Dictionary=JSON.parse_string(JSON.stringify(parsed.model.s))
		check(Save.check_state(state) and state.site.width==24 and state.site.height==16 and state.site.underlay==saved,"ACC-1305 identical geometry in the saved game")
		state.site.underlay.image="C:/Users/x/plan.png"
		check(not Save.check_state(state),"a path is refused; saves carry no folder names")
	var rounded: String=reopened.set_floor_size("11.3 m","8 m")
	check(rounded.contains("23 × 16") and rounded.contains("200.0 mm across"),"ACC-1305 an off-grid length says how much it was rounded: "+rounded)
	if failures.is_empty(): print("PASS: measured floor calibration survives reload.")
	quit(0 if failures.is_empty() else 1)
