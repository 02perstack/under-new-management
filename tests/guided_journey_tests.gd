extends "res://tests/test_case.gd"
## ACC-1340 (#57): a fresh player reaches the guided shift's goal using only pushed mouse and key events.
## Only the clock is sped up. Limitation: injected events in a headless window, not a person at a real display.

const L=preload("res://game/ui/localization.gd")

var game

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func click(point: Vector2) -> void:
	var move=InputEventMouseMotion.new()
	move.position=point
	move.global_position=point
	root.push_input(move)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.global_position=point
		event.pressed=pressed
		root.push_input(event)
	await settle()

func press(control: Control, label: String) -> bool:
	var ok: bool=control!=null and control.is_visible_in_tree() and not (control is Button and control.disabled)
	check(ok,"the player can see and use "+label)
	if ok:
		var parent: Node=control.get_parent()
		while parent!=null and not parent is ScrollContainer: parent=parent.get_parent()
		if parent!=null:
			# A player would scroll to it.
			parent.ensure_control_visible(control)
			await settle()
		await click(control.get_global_rect().get_center())
	return ok

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		root.push_input(event)
	await settle()

func button(parent: Node, text: String) -> Button:
	for child in parent.find_children("*","Button",true,false):
		if child.is_visible_in_tree() and child.text.split("\n")[0].begins_with(text): return child
	return null

func machine(name: String) -> Vector2:
	var foreman=game.foreman
	var index: int=foreman.station_index(name)
	return game.floor_camera.iso(Vector2(game.model.cell_vec(game.model.s.stations[index].cell)))+Vector2(0,-14)*game.zoom

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	shell.open_title()
	await settle()
	await press(button(shell,"Learn"),"the Learn door")
	await press(button(shell,"Guided First Shift"),"Guided First Shift")
	check(shell.guide_step==0 and shell.guide_goal.text.contains("8 orders on time"),"the guide states its goal: "+shell.guide_goal.text)

	await click(machine("Cutting"))
	check(shell.guide_step==1,"clicking Cutting completes step 1 (step %d)" % shell.guide_step)
	# This step by keyboard: focus the button, then Enter.
	shell.guide_baseline.grab_focus()
	await key(KEY_ENTER)
	check(shell.guide_step==2,"saving a copy completes step 2")
	await click(machine("Assembly"))
	var move: Button=null
	for found in game.find_children("*","Button",true,false):
		if found.is_visible_in_tree() and (found==game.station_relocate_button or found.accessibility_name.begins_with("Relocate") or found.get_meta("tool","")=="Move"): move=found
	await press(move,"Move")
	var tile: Vector2i=game.foreman.move_tile()
	await click(game.floor_camera.iso(Vector2(tile)))
	check(shell.guide_step==3,"moving Assembly completes step 3 (step %d)" % shell.guide_step)

	game.speed=60
	Engine.time_scale=20.0
	await press(game.play_button,"Run")
	check(game.running,"Run starts the shift")
	var started: int=Time.get_ticks_msec()
	while game.running and game.model.s.completed<8 and Time.get_ticks_msec()-started<60000: await process_frame
	Engine.time_scale=1.0
	check(game.model.s.completed==8 and game.model.s.late==0,"the goal is reached: %d delivered, %d late at minute %d" % [game.model.s.completed,game.model.s.late,game.model.s.minute])
	check(shell.guide_step==4,"both plans reach the compare step (step %d)" % shell.guide_step)
	if not game.report_panel.visible:
		await press(game.optional_toolbar[0],"Business")
		var review: Button=button(game.business_panel,"Review")
		await press(review,"Review")
	check(shell.guide_step==5,"reviewing the shift completes the guide (step %d)" % shell.guide_step)
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: guided journey %d checks: title to eight on-time orders by mouse and keyboard." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d guided journey checks failed." % [failures.size(),checks])
		quit(1)
