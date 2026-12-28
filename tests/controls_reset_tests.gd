extends "res://tests/test_case.gd"
## The run key runs the clock whatever button has the focus (G-210); the reset covers every option on its page (G-217); a pause opens on
## Resume (G-215); floor text has three steps (G-214) and menu text reaches every page (G-213); Build puts an open page away (G-120); catalogue tooltips can be read (G-123);
## Find an action knows the Menu and shows the button it opens (G-194).
const Shell=preload("res://game/ui/shell.gd")
const Print=preload("res://game/ui/catalogue_print.gd")
const ActionSearch=preload("res://game/ui/action_search.gd")
const L=preload("res://game/ui/localization.gd")

func press(code: int) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		if down and code==KEY_SPACE: event.unicode=32 # a real key press carries its character
		root.push_input(event)
	await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	game.launch_business(1)
	for frame in 4: await process_frame
	await run_key(game)
	await build_over_panel(game)
	await search(game)
	await large_text(game)
	await settings_stay_put(game)
	await settings(game)
	var paper: Theme=Print.theme()
	var ground: StyleBox=paper.get_stylebox("panel","TooltipPanel")
	check(ground is StyleBoxFlat and absf(ground.bg_color.get_luminance()-paper.get_color("font_color","TooltipLabel").get_luminance())>0.5,"a catalogue tooltip is light on dark")
	for text in ["Also in the Menu.","Restored. Every option on this page is back to its standard.","Motion: smooth","Motion: reduced","Grid contrast: normal","Grid contrast: high"]: check(L.spanish_entry(text)!="","no Spanish for: "+text)
	if failures.is_empty(): print("PASS: controls and reset %d checks: the run key, Build, search and the settings do what they say" % checks)
	quit(int(not failures.is_empty()))

func run_key(game) -> void:
	game.running=false
	for button in [game.play_button,game.mode_button,game.crew_toggle]:
		button.grab_focus()
		var was: bool=game.running
		await press(KEY_SPACE)
		check(game.running!=was and not game.build_mode and not game.people_panel.visible,"Space runs or stops the clock with the focus on '%s'" % button.text)
	game.running=false
	game.open_business()
	for frame in 3: await process_frame
	await press(KEY_SPACE)
	check(not game.running or game.business_panel.visible,"in an open page Space does not reach past it")
	game.running=false
	game.hud.close_panels()
	var field:=LineEdit.new()
	game.ui.add_child(field)
	field.grab_focus()
	await process_frame
	await press(KEY_SPACE)
	check(not game.running,"Space in a text field does not start the clock")
	check(field.text==" ","it types a space")
	field.queue_free()
	await process_frame

func build_over_panel(game) -> void:
	for open in [game.open_business,func(): game.people_surface.open_desk(),func(): game.operations_desk.open_desk()]:
		if game.build_mode: game.placement_tool.set_build_mode(false)
		open.call()
		for frame in 2: await process_frame
		check(game.hud.desk_open(),"a page is open")
		game.mode_button.pressed.emit()
		await process_frame
		check(game.build_mode and not game.hud.desk_open(),"Build puts the open page away")
	game.placement_tool.set_build_mode(false)

func search(game) -> void:
	var first:=func(query: String) -> Dictionary:
		var found: Array=ActionSearch.matching(ActionSearch.index(game),query)
		return {} if found.is_empty() else found[0]
	check(first.call("finance desk").get("caption","")=="Finance desk","the finance desk is found by its name: "+str(first.call("finance desk").get("caption","")))
	check(first.call("scheduling").get("caption","")=="Scheduling rules","a page that is only in the Menu is found")
	ActionSearch.go(game,first.call("finance desk"))
	for frame in 4: await process_frame
	check(game.finance_desk_button.has_focus(),"it shows the button that opens it")
	game.finance_desk_button.pressed.emit()
	await process_frame
	check(game.report_panel.visible and game.report_text.text.begins_with("FINANCE DESK"),"which opens the desk: "+game.report_text.text.left(60))
	game.hud.close_panels()
	var advance: Dictionary=first.call("advance to next shift")
	check(advance.has("button"),"the desk's own button is found: "+str(advance.get("caption","")))
	ActionSearch.go(game,advance)
	for frame in 4: await process_frame
	check(advance.button.has_focus() and game.business_scroll.get_global_rect().intersects(advance.button.get_global_rect()),"the desk opens on the button")
	game.hud.close_panels()

## G-213: Menu text reaches the pages, the HUD, the orders and the Menu over the floor, not only the pause menu.
func large_text(game) -> void:
	var shell=game.shell
	var seen: Array=[]
	for size in Shell.MENU_TEXT_SIZES:
		shell.settings.set_value("accessibility","menu_text_size",size)
		shell.apply_settings()
		game.layout_floor_toolbar()
		game.open_business()
		for frame in 3: await process_frame
		var desk: Button=game.business_panel.find_children("*","Button",true,false).filter(func(b): return b.visible and not b.text.is_empty() and b.name!="BusinessBack")[0]
		var popup: PopupMenu=game.game_menu.get_popup()
		popup.popup()
		await process_frame
		seen.append([desk.get_theme_font_size("font_size"),popup.get_theme_font_size("font_size"),game.crew_toggle.get_theme_font_size("font_size"),game.hud.ticket_toggle.get_theme_font_size("font_size")])
		popup.hide()
		game.hud.close_panels()
	for part in 4: check(seen[0][part]<seen[1][part] and seen[1][part]<seen[2][part],"Menu text enlarges the %s: %s" % [["Business desk","Menu","top bar","orders ticket"][part],str(seen.map(func(row): return row[part]))])
	shell.settings.erase_section_key("accessibility","menu_text_size")
	shell.apply_settings()
	game.layout_floor_toolbar()

## G-216: a change keeps the page where it stood, and a list shows every choice.
func settings_stay_put(game) -> void:
	var shell=game.shell
	shell.open_display_settings()
	for frame in 5: await process_frame
	var lists: Dictionary={}
	for picker in shell.menu_box.find_children("*","OptionButton",true,false): lists[picker.get_parent().get_child(0).text]=picker
	check(lists.has("Frame limit") and lists["Frame limit"].item_count==shell.FRAME_CAPS.size() and lists.has("Menu text") and lists["Menu text"].item_count==3,"lists show every choice: "+str(lists.keys()))
	var toggle: Button=shell.menu_box.get_children().filter(func(node): return node is Button and node.text.begins_with("Motion: "))[0]
	toggle.grab_focus()
	for frame in 2: await process_frame
	var bar: ScrollBar=shell.menu_scroll.get_v_scroll_bar()
	check(bar.max_value>bar.page,"the page is longer than its window")
	shell.menu_scroll.scroll_vertical=int(toggle.position.y-shell.menu_scroll.size.y*0.5)
	await process_frame
	var stood: int=shell.menu_scroll.scroll_vertical
	check(stood>0,"the setting is in the middle of the page")
	var before: float=toggle.global_position.y
	toggle.pressed.emit()
	for frame in 6: await process_frame
	var again: Button=shell.menu_box.get_children().filter(func(node): return node is Button and node.text.begins_with("Motion: "))[0]
	check(shell.menu_scroll.scroll_vertical==stood and absf(again.global_position.y-before)<2.0 and again.has_focus(),"the page stays where it was: %d, then %d" % [stood,shell.menu_scroll.scroll_vertical])
	again.pressed.emit()
	await process_frame

func settings(game) -> void:
	var shell=game.shell
	var sizes: Array=[]
	for step in 3:
		shell.settings.set_value("accessibility","floor_text",step)
		sizes.append(game.floor_text_extra())
	check(sizes[1]-sizes[0]>=4 and sizes[2]-sizes[1]>=4,"floor text has three clear steps: "+str(sizes))
	shell.settings.set_value("accessibility","floor_text",true)
	check(shell.floor_text_step()==1,"a setting saved before three steps still holds")
	shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.back())
	shell.settings.set_value("accessibility","locale","en")
	for key in ["commitments","deadlines","overdue","critical"]: shell.settings.set_value("time",key,true)
	if not game.reduced_motion: game.toggle_motion()
	if not game.strong_grid: game.toggle_grid_contrast()
	game.floor_camera.set_floor_look(2)
	check(game.floor_camera.floor_look()==2 and not game.floor_3d.wanted,"the realistic floor can be chosen, and the 3D floor makes room for it")
	shell.open_pause()
	for frame in 4: await process_frame
	var focused: Control=root.gui_get_focus_owner()
	check(focused is Button and focused.text==L.t("Resume"),"the pause opens on Resume")
	shell.menu_box.find_children("*","Button",true,false).filter(func(b): return b.text==L.t("Settings"))[0].grab_focus()
	shell.close_menu()
	for frame in 2: await process_frame
	shell.open_pause()
	for frame in 4: await process_frame
	focused=root.gui_get_focus_owner()
	check(focused is Button and focused.text==L.t("Resume") and shell.menu_scroll.get_global_rect().intersects(focused.get_global_rect()),"also the second time, and in sight")
	shell.open_display_settings()
	await process_frame
	shell.menu_box.find_children("*","Button",true,false).filter(func(b): return b.text==L.t("Restore display defaults"))[0].pressed.emit()
	await process_frame
	check(shell.menu_text_size()==Shell.MENU_TEXT_SIZES[0] and shell.floor_text_step()==0,"both text sizes are standard again")
	check(not game.reduced_motion and not game.strong_grid,"motion and grid are standard again")
	check(game.floor_camera.floor_look()==game.floor_camera.standard_look(),"the floor is the one a new player sees")
	first_floor(game)
	check(["commitments","deadlines","overdue","critical"].all(func(key): return not shell.settings.get_value("time",key,false)),"the reasons to pause are standard again")
	check(shell.settings.get_value("accessibility","locale","")=="en","the language stays")
	check(shell.message.text.begins_with("Restored."),"and the page says so: "+shell.message.text)

## The owner's choice of 27 December 2026: a new player sees the realistic floor first, and nobody who played before loses theirs.
func first_floor(game) -> void:
	var camera=game.floor_camera
	var look:=func(saved: Dictionary) -> int:
		var settings:=ConfigFile.new()
		for key in saved: settings.set_value("view",key,saved[key])
		return camera.saved_look(settings)
	check(look.call({})==0,"somebody who played before and never changed the view keeps the 3D floor")
	check(look.call({"floor_3d":true})==0 and look.call({"floor_3d":false})==1,"settings from before it came keep the 3D or the drawn floor")
	check(look.call({"floor_3d":false,"real_floor":true})==2 and look.call({"floor_3d":true,"real_floor":true})==0,"a choice of today stays")
