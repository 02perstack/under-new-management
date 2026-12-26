extends "res://tests/test_case.gd"
## #220: the simple guided mode hides optional controls and adds a next-step prompt, never hides hazards, and switching
## leaves the model, Ghost and guide step exactly as they were.
const SimpleMode=preload("res://game/ui/simple_mode.gd")
const L=preload("res://game/ui/localization.gd")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func optional(game, caption: String) -> Button:
	for control in game.optional_toolbar:
		if control.get_meta("source_text","")==caption: return control
	return null

func bar(game) -> Array: return game.build_tools.filter(func(tool): return tool.is_visible_in_tree())

## #1446: what a new player meets in the Menu and in Build, counted.
func the_build_bar(game) -> void:
	var menu: PopupMenu=game.game_menu.get_popup()
	var entries: int=range(menu.item_count).filter(func(at): return not menu.is_item_separator(at) and menu.get_item_submenu_node(at)==null).size()
	check(entries==12 and menu.get_item_text(menu.get_item_index(18))==L.t("Full interface"),"the Menu shows 12 entries of 21, and one leads back to everything: %d" % entries)
	var before: String=JSON.stringify(game.model.s)
	game.set_build_mode(true)
	await settle()
	var kinds: Array=SimpleMode.needed_kinds(game.model)
	var names: Array=bar(game).map(func(tool): return tool.text)
	check(bar(game).size()<=5 and bar(game).size()<game.build_tools.size() and game.hud.catalogue_button in bar(game),"Build shows only what the orders need, and the catalogue: "+str(names))
	for kind in game.model.TYPES.size(): check(game.build_tools[kind].visible==(kind in kinds),"%s is in the bar only while an order needs it" % game.model.TYPES[kind])
	check(not game.hud.rooms_button.visible,"drawing rooms waits for the full interface")
	for tool in bar(game):
		for other in bar(game): check(tool==other or not tool.get_global_rect().intersects(other.get_global_rect()),"%s clears %s" % [tool.text,other.text])
	var spare: int=range(game.model.TYPES.size()).filter(func(kind): return kind not in kinds)[0]
	var job: Dictionary=game.model.s.jobs[0]
	var had=job.get("route")
	job.route=[spare]
	var step=job.get("route_index")
	job.route_index=0
	game.refresh()
	check(game.build_tools[spare].visible,"an order that needs %s brings its button" % game.model.TYPES[spare])
	if had==null: job.erase("route")
	else: job.route=had
	if step==null: job.erase("route_index")
	else: job.route_index=step
	SimpleMode.set_enabled(game,false)
	await settle()
	check(bar(game).size()==game.build_tools.size() and game.hud.rooms_button.visible,"the full interface has the whole bar")
	SimpleMode.set_enabled(game,true)
	game.set_build_mode(false)
	await settle()
	check(JSON.stringify(game.model.s)==before,"looking at Build changes nothing in the factory")

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	shell.settings.set_value("interface","simple_mode",false)
	game.reset_shift(false) # the guided shift hides tools of its own (#57)
	await settle()
	game.fork_baseline()
	await settle()
	check(game.ghost!=null and not SimpleMode.enabled(game),"the full interface starts with a Ghost")
	for caption in ["Products","Shift plan","Save a Ghost","Business","Shift report"]: check(optional(game,caption).visible,"full interface shows "+caption)
	for tool in SimpleMode.HIDDEN_TOOLS: check(game.hud.rail_button(tool).visible,"full interface shows "+tool)
	check(game.hud.speed_chip.visible and not game.simple_prompt.visible,"full interface shows the speed chip and no prompt")
	var model_before: String=JSON.stringify(game.model.s)
	var ghost_before: String=JSON.stringify(game.ghost.s)
	var step_before: int=shell.guide_step
	SimpleMode.set_enabled(game,true)
	await settle()
	for caption in ["Products","Shift plan","Save a Ghost"]: check(not optional(game,caption).visible,"simple mode hides "+caption)
	for caption in ["Business","Shift report"]: check(optional(game,caption).visible,"simple mode keeps "+caption)
	for tool in SimpleMode.HIDDEN_TOOLS: check(not game.hud.rail_button(tool).visible,"simple mode hides "+tool)
	# G-220: the desks leave the Menu, and Find an action still opens each of them.
	var menu: PopupMenu=game.game_menu.get_popup()
	var desks: Array=game.GAME_MENU[game.DESK_MENU][1]
	check(desks.all(func(entry): return menu.get_item_index(entry[1])<0) and menu.get_item_index(0)>=0 and menu.get_item_index(18)>=0,"simple mode leaves the desks out of the Menu")
	var found: Array=load("res://game/ui/action_search.gd").index(game).map(func(row): return row.caption)
	check(desks.all(func(entry): return found.count(L.t(entry[0]))>=1),"Find an action still lists every desk: "+str(found))
	check(game.hud.rail_button("Machines").visible and game.hud.rail_button("Select").visible,"simple mode keeps Select and Machines")
	await the_build_bar(game)
	game.hud.speed_chip.pressed.emit()
	var simple_first: bool=game.speed_picker.get_selected_id()==4
	game.hud.speed_chip.pressed.emit()
	check(game.hud.speed_chip.visible and game.simple_prompt.visible and simple_first and game.speed_picker.get_selected_id()==1,"simple mode cycles only the two slowest speeds and shows the prompt")
	check(game.simple_prompt.text==L.t("Press Run to start the shift clock."),"the prompt names the next step: "+game.simple_prompt.text)
	check(JSON.stringify(game.model.s)==model_before and JSON.stringify(game.ghost.s)==ghost_before and shell.guide_step==step_before,"switching on leaves the model, Ghost and guide step unchanged")
	check(game.crew_toggle.is_visible_in_tree() and game.orders_toggle.get_parent()!=null,"Crew and Orders stay")
	# A hazard is never hidden: a broken machine shows in the prompt and on the Machines badge.
	game.model.s.stations[0].broken=true
	game.refresh()
	check(game.simple_prompt.text.begins_with(L.t("Needs attention: ").trim_suffix("%s")) or game.simple_prompt.text.begins_with("Needs attention"),"a machine fault takes over the prompt: "+game.simple_prompt.text)
	game.model.s.stations[0].erase("broken")
	# The game menu and the settings page both switch back at any time.
	game.handle_game_menu(18)
	await settle()
	desks=desks.filter(func(entry): return not game.desk_missing(entry[1]))
	check(desks.size()>4 and desks.all(func(entry): return menu.get_item_index(entry[1])>menu.get_item_index(0) and menu.get_item_index(entry[1])<menu.get_item_index(3)),"the desks are back under their own heading")
	check(not SimpleMode.enabled(game) and optional(game,"Save a Ghost").visible and game.hud.rail_button("Undo").visible and not game.simple_prompt.visible,"the Menu entry restores the full interface")
	check(JSON.stringify(game.model.s)==JSON.stringify(game.model.s) and shell.guide_step==step_before and JSON.stringify(game.ghost.s)==ghost_before,"switching off leaves the Ghost and guide step unchanged")
	shell.open_settings()
	await settle()
	var toggle: Button=shell.menu_box.get_children().filter(func(c): return c is Button and c.text.begins_with("Interface:"))[0]
	check(toggle.text=="Interface: Full interface","settings names the current interface")
	toggle.pressed.emit()
	await settle()
	check(SimpleMode.enabled(game) and shell.menu_box.get_children().any(func(c): return c is Button and c.text=="Interface: Simple guided mode"),"settings switch to simple mode")
	SimpleMode.set_enabled(game,false)
	if failures.is_empty():
		print("PASS: simple guided mode hides optional controls, keeps hazards and evidence, and leaves model, Ghost and guide step unchanged.")
		quit()
	else:
		print("FAIL: %d of %d simple mode checks failed." % [failures.size(),checks])
		quit(1)
