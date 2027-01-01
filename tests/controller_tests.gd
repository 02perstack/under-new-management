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
	# Title order: the first-shift button, the small floor (#1702), Learn, then Play.
	await tap(JOY_BUTTON_DPAD_DOWN)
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
	await menus(game)
	await question(game)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: controller inputs navigate menus, answer %d pop-up menus and a question, open Guided First Shift, move the floor cursor, pause/resume and toggle the simulation." % tried)
	quit(1 if not failures.is_empty() else 0)

var tried: int=0
var windows: Dictionary={}

## #2181 criterion 1: in every pop-up menu the game has built, B closes and changes nothing, and A picks the row in focus once.
func menus(game) -> void:
	for menu in root.find_children("*","PopupMenu",true,false):
		# A menu in a window that is built and waits, as Blueprints does: the window opens for it.
		var window: Window=menu.get_parent().get_window()
		if window!=root:
			if window==game.blueprint_panel: window.open_blueprints()
			else: window.popup_centered()
			await settle()
		var label: String="%s in %s" % [menu.get_parent().name,menu.get_parent().get_parent().name]
		# A menu that is filled when it opens has no row yet.
		if menu.item_count==0: menu.add_item("One")
		# What a choice does belongs to other suites: here only that it is made.
		var held: Array=[]
		for from in [menu.id_pressed,menu.index_pressed]+([menu.get_parent().item_selected] if menu.get_parent() is OptionButton else []):
			for link in from.get_connections():
				if link.callable.is_custom() and link.callable.get_object() is OptionButton: continue
				held.append([from,link.callable])
		for link in held: link[0].disconnect(link[1])
		var picks: Array=[]
		var note: Callable=func(id: int): picks.append(id)
		menu.id_pressed.connect(note)
		menu.popup()
		await settle()
		await tap(JOY_BUTTON_B)
		check(not menu.visible and picks.is_empty(),"B closes the menu of "+label)
		menu.hide()
		var row: int=range(menu.item_count).filter(func(index): return not menu.is_item_disabled(index) and not menu.is_item_separator(index) and menu.get_item_submenu_node(index)==null).pop_back() if menu.item_count>0 else -1
		menu.popup()
		await settle()
		menu.set_focused_item(row)
		await tap(JOY_BUTTON_A)
		check(picks==[menu.get_item_id(row)],"A picks once in the menu of %s: %s" % [label,picks])
		menu.hide()
		menu.id_pressed.disconnect(note)
		for link in held: link[0].connect(link[1])
		if window!=root:
			check(window.visible,"the window stays when its menu closes: "+label)
			window.hide()
			windows[window]=true
		tried+=1
	check(windows.has(game.blueprint_panel),"the menu of the Blueprints window was tried")
	check(tried>=5,"the menus of the game were found: %d" % tried)
	await settle()

## The same inside a question, which is a window too: the shoulder buttons move through it, A opens its menu and presses its buttons, B says no.
func question(game) -> void:
	game.shell.close_menu()
	var dialog:=ConfirmationDialog.new()
	var box:=VBoxContainer.new()
	var choice:=OptionButton.new()
	for text in ["One","Two","Three"]: choice.add_item(text)
	box.add_child(choice)
	dialog.add_child(box)
	var said: Array=[]
	dialog.confirmed.connect(func(): said.append("yes"))
	dialog.canceled.connect(func(): said.append("no"))
	game.add_child(dialog)
	dialog.popup_centered()
	await settle()
	choice.grab_focus()
	await tap(JOY_BUTTON_A)
	check(choice.get_popup().visible,"A opens a menu inside a question")
	for press in 3:
		if choice.get_popup().get_focused_item()<1: await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A)
	check(choice.selected==1 and dialog.visible and said.is_empty(),"the D-pad and A choose in it, and the question stays: %d %s" % [choice.selected,said])
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_B)
	check(not choice.get_popup().visible and dialog.visible and choice.selected==1,"B closes only the menu")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	var after: Control=dialog.gui_get_focus_owner()
	check(after is Button and after!=choice,"the right shoulder button moves on: %s" % after)
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check(dialog.gui_get_focus_owner()==choice,"and the left one back")
	await tap(JOY_BUTTON_B)
	check(not dialog.visible and said==["no"],"B says no: %s" % [said])
	dialog.popup_centered()
	await settle()
	dialog.get_ok_button().grab_focus()
	await tap(JOY_BUTTON_A)
	check(not dialog.visible and said==["no","yes"],"A presses the button in focus once: %s" % [said])
	check(not game.shell.is_open(),"the answer does not also act on the floor behind it")
	dialog.queue_free()

func tap(button: JoyButton) -> void:
	for down in [true,false]:
		var event=InputEventJoypadButton.new()
		event.button_index=button
		event.pressed=down
		await send(event)

## Through the engine's input, as a device sends it: a menu asks it whether a direction was pressed just now.
func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await settle()

func settle() -> void:
	for frame in range(4): await process_frame
