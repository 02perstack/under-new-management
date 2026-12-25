extends "res://tests/test_case.gd"

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	# The headless runner deliberately omits the graphical boot page.
	# Enter the same landing state before exercising injected player controls.
	game.shell.open_landing()
	await settle()
	await tap(JOY_BUTTON_A)
	assert(game.shell.screen==game.shell.TITLE)
	# Title order: the first-shift button, Learn, then Play.
	await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_DPAD_DOWN)
	var focused=root.gui_get_focus_owner()
	assert(focused is Button and focused.text.begins_with("Play"),str(focused))
	await tap(JOY_BUTTON_A)
	assert(game.shell.screen=="door_Play")
	# ACC-4669: the recommended card comes first, then Casual Factory.
	await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A)
	assert(game.shell.screen=="casual_start")
	await tap(JOY_BUTTON_B)
	assert(game.shell.screen=="door_Play")
	await tap(JOY_BUTTON_B)
	assert(game.shell.screen==game.shell.TITLE)
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A)
	assert(game.shell.screen=="door_Learn")
	await tap(JOY_BUTTON_A)
	assert(game.shell.guide_step==0)
	await tap(JOY_BUTTON_Y)
	assert(game.keyboard_floor)
	var origin: Vector2i=game.hover
	await tap(JOY_BUTTON_DPAD_RIGHT)
	assert(game.hover==origin+Vector2i.RIGHT)
	var motion=InputEventJoypadMotion.new()
	motion.axis=JOY_AXIS_LEFT_X
	motion.axis_value=-0.8
	root.push_input(motion)
	await settle()
	assert(game.hover==origin)
	root.push_input(motion)
	await settle()
	assert(game.hover==origin)
	await tap(JOY_BUTTON_B)
	assert(not game.keyboard_floor)
	await tap(JOY_BUTTON_START)
	assert(game.shell.screen==game.shell.PAUSE)
	await tap(JOY_BUTTON_B)
	assert(not game.shell.visible)
	await tap(JOY_BUTTON_X)
	assert(not game.running,"the first lesson runs once Assembly has moved")
	game.shell.stop_guide()
	await tap(JOY_BUTTON_X)
	assert(game.running)
	await tap(JOY_BUTTON_X)
	assert(not game.running)
	game.queue_free()
	await settle()
	print("PASS: controller inputs navigate menus, open Guided First Shift, move the floor cursor, pause/resume and toggle the simulation.")
	quit()

func tap(button: JoyButton) -> void:
	for down in [true,false]:
		var event=InputEventJoypadButton.new()
		event.button_index=button
		event.pressed=down
		root.push_input(event)
		await settle()

func settle() -> void:
	for frame in range(4): await process_frame
