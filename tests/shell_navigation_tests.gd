extends "res://tests/test_case.gd"
const SaveValidation=preload("res://game/sim/save_validation.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	if DisplayServer.get_name()=="headless": root.size=Vector2i(800,500)
	var shell=game.shell
	shell.settings.set_value("accessibility","menu_text_size",24)
	shell.apply_settings()
	shell.open_title()
	await settle()
	check(str(ProjectSettings.get_setting("application/config/name"))=="Under New Management: A Matter of Process","The project uses the approved public title.")
	check(shell.menu_logo.text=="Under New Management:\nA Matter of Process" and shell.landing_logo.text==shell.menu_logo.text,"Both menu wordmarks use the new title.")
	check(str(ProjectSettings.get_setting("application/config/custom_user_dir_name"))=="Godot/app_userdata/Factory - Fork — First Shift","The rebrand preserves the legacy save path.")
	var settings=find_button(shell.menu_box,"Settings")
	settings.grab_focus()
	tap(KEY_ENTER)
	await settle()
	assert(shell.screen=="settings")
	var display=find_button(shell.menu_box,"Display and accessibility")
	var audio=find_button(shell.menu_box,"Audio")
	assert(root.gui_get_focus_owner()==display)
	tap(KEY_TAB)
	await settle()
	assert(root.gui_get_focus_owner()==audio)
	tap(KEY_ENTER)
	await settle()
	assert(shell.screen=="audio")
	tap(KEY_TAB)
	await settle()
	assert(root.gui_get_focus_owner() is HSlider,"Audio sliders accept keyboard focus.")
	assert(menu_fits(shell),"Audio menu fits a small viewport with extra-large text.")
	tap(KEY_ESCAPE)
	await settle()
	assert(shell.screen=="settings" and root.gui_get_focus_owner()==find_button(shell.menu_box,"Audio"))
	tap(KEY_ESCAPE)
	await settle()
	assert(shell.screen=="title" and root.gui_get_focus_owner()==find_button(shell.menu_box,"Settings"))

	shell.enter_session()
	game.play_button.grab_focus()
	shell.open_pause()
	await settle()
	var restart=find_button(shell.menu_box,"Restart shift")
	restart.grab_focus()
	restart.pressed.emit()
	await settle()
	var dialog=shell.get_children().filter(func(node): return node is ConfirmationDialog)[0]
	dialog.hide()
	dialog.canceled.emit()
	await settle()
	assert(root.gui_get_focus_owner()==restart,"Cancel returns focus to the confirmation opener.")
	tap(KEY_ESCAPE)
	await settle()
	assert(not shell.is_open() and root.gui_get_focus_owner()==game.play_button)
	shell.open_title()
	shell.open_campaign()
	await settle()
	assert(menu_fits(shell),"Campaign panel fits a small viewport with extra-large text.")
	assert(shell.menu_box.get_node("District").size.x<=shell.menu_scroll.size.x)
	# PX-029, G-008: the district map is this page's picture; there is no second, unlabelled map under it.
	assert(shell.menu_box.get_node("District").is_visible_in_tree() and shell.menu_box.find_child("ScreenIllustration",true,false)==null,"one map on the campaign page")
	# AUD-05: title-origin cancellation returns to the title; a live shift remains unchanged.
	shell.open_title()
	shell.open_door("Play")
	var before_setup: String=JSON.stringify(game.model.s)
	game.open_site_setup()
	await settle()
	var setup_dialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	illustrated(setup_dialog,"sandbox")
	setup_dialog.hide()
	setup_dialog.canceled.emit()
	await settle()
	assert(shell.screen=="title")
	assert(JSON.stringify(game.model.s)==before_setup)
	illustrated(shell.menu_box,"title")
	shell.enter_session()
	game.show_report()
	await settle()
	illustrated(game.report_panel,"review")
	game.report_panel.hide()
	shell.open_title()
	await settle()
	# PX-030: finishes survive save serialization, without changing the simulation state.
	shell.enter_session()
	var old_state: Dictionary=game.model.s.duplicate(true)
	for finish in 3:
		game.model.s.factory_finish=finish
		var saved: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(game.model.s)))
		assert(saved.factory_finish==finish)
		assert(SaveValidation.check_state(saved))
		var comparison: Dictionary=saved.duplicate(true)
		comparison.erase("factory_finish")
		var original: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(old_state)))
		original.erase("factory_finish")
		assert(comparison==original,"Saved simulation data is unchanged by the finish")
		var live_without_finish: Dictionary=game.model.s.duplicate(true)
		live_without_finish.erase("factory_finish")
		var prior_without_finish: Dictionary=old_state.duplicate(true)
		prior_without_finish.erase("factory_finish")
		assert(live_without_finish==prior_without_finish,"Live simulation data is unchanged by the finish")
	var invalid: Dictionary=game.model.s.duplicate(true)
	invalid.factory_finish=3
	assert(not SaveValidation.check_state(invalid))
	game.model.s=old_state
	print("PASS: %s viewport, extra-large menu text, keyboard navigation and focus restoration." % root.size)
	quit()

func settle() -> void:
	await process_frame
	await process_frame

func find_button(parent: Node, label: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text.split("\n")[0]==label: return child
		var inner: Button=find_button(child,label) if child is HBoxContainer else null
		if inner!=null: return inner
	return null

func tap(key: Key) -> void:
	var event=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	Input.parse_input_event(event)
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)

func menu_fits(shell) -> bool:
	return shell.get_global_rect().grow(1).encloses(shell.shell_panel.get_global_rect())

func illustrated(screen: Node, kind: String) -> void:
	var picture: Control=screen.find_child("ScreenIllustration",true,false)
	assert(picture!=null and picture.get_meta("illustration_kind")==kind,"the %s screen shows the %s illustration" % [kind,kind])
	assert(picture.is_visible_in_tree() and picture.mouse_filter==Control.MOUSE_FILTER_IGNORE and picture.focus_mode==Control.FOCUS_NONE,"the %s illustration is visible and decorative" % kind)
