extends "res://tests/test_case.gd"
## G-014 G-130 G-189 G-190 G-224: Escape goes back one step at a time, also with a tooltip open.
## G-158: an open question gets Enter and Escape back after a click outside it. G-016: only the floor zooms.
## G-211 G-212: speed keys, the speed button in the Tab order, and a focus ring that shows on pale and dark.

const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
var game

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func press(code: Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event)
		await settle(2)

func point_at(at: Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	root.push_input(event)

## Past the moment in which one Escape too many is ignored.
func pause_over() -> void: game.floor_camera.left_at=-1000

func run() -> void:
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.launch(1,false)
	await settle(6)
	game.report_panel.hide()
	await escape()
	await speed()
	await wheel_and_question()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: escape and keys %d checks: one step back at a time, speed keys, the wheel and open questions" % checks)
	quit(0 if failures.is_empty() else 1)

func escape() -> void:
	var business: Button=game.optional_toolbar[0]
	point_at(business.get_global_rect().get_center())
	business.pressed.emit()
	for frame in 400:
		if root.get_embedded_subwindows().any(func(window): return window.visible and window.theme_type_variation=="TooltipPanel"): break
		await create_timer(0.01).timeout
	check(root.get_embedded_subwindows().any(func(window): return window.visible and window.theme_type_variation=="TooltipPanel"),"the button's tooltip is open over the desk")
	await press(KEY_ESCAPE)
	check(not game.business_panel.visible,"one Escape closes the desk although a tooltip is open")
	await press(KEY_ESCAPE)
	check(not game.shell.is_open(),"one Escape too many does not open the pause menu")
	pause_over()
	point_at(Vector2(700,450))
	game.selected_station=0
	game.set_floor_drawer("machine",false)
	await press(KEY_ESCAPE)
	check(game.selected_station<0 and game.active_drawer.is_empty(),"Escape deselects the machine")
	pause_over()
	game.set_build_mode(true)
	await press(KEY_ESCAPE)
	check(not game.build_mode and not game.shell.is_open(),"Escape leaves Build")
	game.operations_desk.open_desk()
	await settle()
	var desk: String=game.report_text.text
	game.operations_desk.crisis.open()
	await settle()
	check(game.report_text.text!=desk,"a page under the desk is open")
	await press(KEY_ESCAPE)
	check(game.report_panel.visible and game.report_text.text==desk,"Escape goes up to the desk")
	for step in 4:
		if game.report_panel.visible or game.business_panel.visible: await press(KEY_ESCAPE)
	check(not game.hud.desk_open(),"and on to the floor, never round in a circle")
	pause_over()
	await press(KEY_ESCAPE)
	check(game.shell.is_open(),"Escape on the bare floor opens the pause menu")
	game.shell.close_menu()

func speed() -> void:
	await settle()
	game.hud.set_speed(1)
	await press(KEY_MINUS)
	check(game.speed_picker.get_selected_id()==1,"- at the slowest speed changes nothing")
	await press(KEY_EQUAL)
	var faster: int=game.speed_picker.get_selected_id()
	check(faster>1,"+ is one step faster")
	await press(KEY_MINUS)
	check(game.speed_picker.get_selected_id()==1,"- is one step slower")
	game.play_button.grab_focus()
	await press(KEY_TAB)
	check(root.gui_get_focus_owner()==game.hud.speed_chip,"Tab goes from Run to the speed: "+str(root.gui_get_focus_owner()))
	var ring: StyleBoxFlat=UiTheme.focus_style()
	check(ring.border_color==UiTheme.FOCUS and ring.border_color.s>0.8 and ring.shadow_size>0 and ring.shadow_color==UiTheme.CREAM,"the focus ring has a colour no outline uses, and a light edge")

func wheel_and_question() -> void:
	game.shell.open_pause()
	game.shell.open_display_settings()
	await settle()
	var zoom: float=game.zoom
	point_at(Vector2(720,450))
	for turn in 60:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_WHEEL_DOWN
		event.pressed=true
		event.position=Vector2(720,450)
		event.global_position=event.position
		root.push_input(event)
	await settle()
	check(is_equal_approx(game.zoom,zoom),"scrolling past the end of the settings leaves the camera alone")
	game.shell.close_menu()
	await settle()
	var question:=ConfirmationDialog.new()
	var answers: Array=[]
	question.canceled.connect(func(): answers.append("no"))
	game.add_child(question)
	question.popup_centered()
	await settle()
	game.hud.speed_chip.grab_focus()
	root.grab_focus()
	await settle()
	await press(KEY_ESCAPE)
	await settle()
	check(answers==["no"] and not question.visible,"Escape answers the question after a click outside it")
	question.queue_free()
