extends SceneTree
## Real Build input, partial library persistence, rotated preview, refusal, cancellation and undo.
const Model=preload("res://game/sim/simulation.gd")
const Layout=preload("res://game/planner/layout_tools.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
var failures: Array=[]
var game

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
		printerr("FAIL: "+message)

func settle() -> void:
	await process_frame
	await process_frame

func key(code: int) -> void:
	var event=InputEventKey.new()
	event.pressed=true
	event.keycode=code
	if game.keyboard_floor and game.floor_camera.handle_floor_cursor(event): return
	game._unhandled_key_input(event)

func click(cell: Vector2i) -> void:
	var event=InputEventMouseButton.new()
	event.pressed=true
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=game.iso(Vector2(cell))
	game._gui_input(event)
	event.pressed=false
	game._gui_input(event)

func signature() -> String:
	return JSON.stringify({"stations":game.model.s.stations,"site":game.model.s.get("site",{}),"links":game.model.s.get("links",[]),"cash":game.model.s.cash},"",true)

func run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.enter_session()
	game.model=Model.new()
	game.model.start_business(0)
	game.model.Ledger.move(game.model,100000-game.model.s.cash,"cash","equity","adjust")
	game.model.s.finance.opening_cash=100000
	check(game.model.place(0,Vector2i(2,2)).begins_with("Layout updated"),"first source machine")
	check(game.model.place(1,Vector2i(5,2)).begins_with("Layout updated"),"second source machine")
	check(Scenario.apply_links(game.model,[{"from":[2,3],"to":[5,3],"minutes":2,"capacity":1,"route":[[2,3],[3,3],[4,3],[5,3]],"buffer":2}]).is_empty(),"source belt")
	game.model.s.site={"width":12,"height":10,"receiving":[0,5],"zones":{"storage":[[2,4]],"aisle":[[3,4]]},"aisle_rules":[{"tile":[3,4],"direction":"both","width":2}]}
	game.set_build_mode(true)
	game.refresh()
	await settle()
	var before=signature()
	game.blueprint_panel.open_blueprints()
	await settle()
	game.blueprint_panel.find_child("SelectRegion",true,false).pressed.emit()
	check(game.placement_tool.selecting_region and not game.blueprint_panel.visible,"selection button begins floor selection")
	await settle()
	click(Vector2i(1,1))
	game.floor_camera.set_keyboard_floor(true)
	game.hover=Vector2i(6,5)
	game.update_placement()
	check(game.placement_tool.region_area()==Rect2i(1,1,6,5),"selection shows inclusive rectangle")
	key(KEY_ENTER)
	await settle()
	var panel=game.blueprint_panel
	check(panel.visible and panel.blueprint_name.has_focus(),"keyboard second corner opens named save with focus")
	check(panel.captured_region.stations.size()==2 and panel.captured_region.links.size()==1 and panel.captured_region.zones.size()==2,"selection captures machines, internal belt and zones")
	check(signature()==before,"capture does not edit factory")
	panel.blueprint_name.text="Linked cell UI"
	panel.save_region_button.pressed.emit()
	check(not panel.paste_button.disabled,"saved partial is placeable")
	panel.hide()
	panel.open_blueprints()
	var selected=-1
	for index in panel.blueprints.size():
		if panel.blueprints[index].name=="Linked cell UI": selected=index
	check(selected>=0,"reopening reads saved partial library")
	if selected<0:
		quit(1)
		return
	panel.selector.select(selected)
	panel.select_blueprint(selected)
	panel.paste_button.pressed.emit()
	game.hover=Vector2i(7,1)
	game.update_placement()
	key(KEY_R)
	check(game.pending_paste.size==[5,6],"R rotates whole selected rectangle")
	check(game.placement_error.is_empty(),"rotated preview accepts target: "+game.placement_error)
	check(signature()==before,"preview leaves factory unchanged")
	var quoted=game.placement_preview.cost
	key(KEY_ESCAPE)
	check(game.pending_paste.is_empty() and signature()==before,"Escape cancels paste without mutation")
	panel.open_blueprints()
	panel.selector.select(selected)
	panel.select_blueprint(selected)
	panel.paste_button.pressed.emit()
	key(KEY_R)
	game.hover=Vector2i(7,1)
	game.update_placement()
	game.floor_camera.set_keyboard_floor(true)
	var cash=game.model.s.cash
	key(KEY_ENTER)
	check(game.pending_paste.is_empty() and game.model.s.stations.size()==4,"Enter commits rotated partial")
	check(game.model.s.links.size()==2 and game.model.s.site.zones.storage.size()==2,"commit includes links and zones")
	check(game.model.s.cash==cash-quoted,"preview cost matches committed cost")
	var after=signature()
	game.layout_history_step(false)
	check(signature()==before,"one undo restores machines, links, zones and cash")
	game.layout_history_step(true)
	check(signature()==after,"one redo restores entire pasted layout")
	game.placement_tool.begin_paste(panel.selected_blueprint())
	game.hover=Vector2i(1,1)
	game.update_placement()
	check(not game.placement_error.is_empty(),"occupied preview gives refusal")
	var history=game.model.layout_history.duplicate(true)
	game.activate_floor_tile(Vector2i(1,1))
	check(signature()==after and game.model.layout_history==history,"rejected input changes neither state nor history")
	game.cancel_tool()
	game.placement_tool.begin_region_capture()
	game.activate_floor_tile(Vector2i(0,0))
	key(KEY_ESCAPE)
	check(not game.placement_tool.selecting_region and signature()==after,"Escape cancels a half-selected rectangle")
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: partial blueprint UI selects, saves, reloads, previews, rotates, cancels, rejects and atomically undoes linked layouts.")
	quit(0 if failures.is_empty() else 1)
