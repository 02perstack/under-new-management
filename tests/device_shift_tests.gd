extends "res://tests/test_case.gd"
## #545, #2181 criterion 2 and #2182 criterion 2: the guided first shift from the title to its last delivery, once with
## controller buttons only and once with one finger only. Nothing here pushes a key, a right click or a hovering mouse, and
## only the clock is sped up. Limitation: simulated input. No person has played with a real controller or touch screen.

const L=preload("res://game/ui/localization.gd")
const DPAD={Vector2i.LEFT:JOY_BUTTON_DPAD_LEFT,Vector2i.RIGHT:JOY_BUTTON_DPAD_RIGHT,Vector2i.UP:JOY_BUTTON_DPAD_UP,Vector2i.DOWN:JOY_BUTTON_DPAD_DOWN}

var game
var hand: String

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	for device in ["controller","finger"]:
		hand=device
		await shift()
	if failures.is_empty(): print("PASS: device shift %d checks: a whole shift with a simulated controller and with a simulated finger." % checks)
	quit(1 if not failures.is_empty() else 0)

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

## Through the engine's input, as a device sends it: a menu asks it whether a direction was pressed just now, and it makes the
## mouse events of the first finger itself.
func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await settle()

func finger(at: Vector2, down: bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.position=root.get_screen_transform()*at
	event.pressed=down
	await send(event)

func slide(from: Vector2, to: Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.position=root.get_screen_transform()*to
	event.relative=root.get_screen_transform().basis_xform(to-from)
	await send(event)

func pad(button: JoyButton) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=button
		event.pressed=down
		await send(event)

func tap(at: Vector2) -> void:
	await finger(at,true)
	await finger(at,false)

## Uses one control: the right shoulder button moves to it and A presses it, or a finger swipes to it and taps.
func use(control: Control, label: String) -> void:
	var there: bool=control!=null and control.is_visible_in_tree() and not (control is BaseButton and control.disabled)
	check(there,"%s: %s is there" % [hand,label])
	if not there: return
	if hand=="controller":
		var steps: int=0
		while root.gui_get_focus_owner()!=control and steps<200:
			await pad(JOY_BUTTON_RIGHT_SHOULDER)
			steps+=1
		check(root.gui_get_focus_owner()==control,"%s: the shoulder button reaches %s (%d presses, now %s)" % [hand,label,steps,root.gui_get_focus_owner()])
		await pad(JOY_BUTTON_A)
		return
	var page: Node=control.get_parent()
	while page!=null and not page is ScrollContainer: page=page.get_parent()
	for swipe in 30:
		if page==null or page.get_global_rect().has_point(control.get_global_rect().get_center()): break
		var middle: Vector2=page.get_global_rect().get_center()
		var way:=Vector2(0,40 if control.get_global_rect().get_center().y<middle.y else -40)
		await finger(middle,true)
		for step in 4: await slide(middle+way*step,middle+way*(step+1))
		await finger(middle+way*4,false)
	await tap(control.get_global_rect().get_center())

## Save (0) or Load (1) from the Menu, and the button on the page it opens. Loading asks first, and the answer is yes.
func saves(id: int, label: String) -> void:
	await use(game.game_menu,"Menu")
	var menu: PopupMenu=game.game_menu.get_popup()
	check(menu.visible,hand+": Menu opens")
	var row: int=menu.get_item_index(id)
	if hand=="controller":
		for press in menu.item_count:
			if menu.get_focused_item()<row: await pad(JOY_BUTTON_DPAD_DOWN)
		await pad(JOY_BUTTON_A)
	else: await tap(Vector2(menu.position)+Vector2(menu.size)*Vector2(0.5,(row+0.5)/menu.item_count))
	check(game.save_panel.visible and game.saving_slot==(id==0) and not menu.visible,"%s: %s opens its page" % [hand,label])
	var slot: int=game.save_selector.selected
	await use(game.save_action,label)
	if id==0:
		check(int(game.read_slot(slot).get("current",{}).get("minute",-1))==int(game.model.s.minute),hand+": the finished shift is saved")
		return
	var question: ConfirmationDialog=null
	for node in game.get_children():
		if node is ConfirmationDialog and node.visible: question=node
	check(question!=null,hand+": loading asks first")
	if question==null: return
	var before=game.model
	if hand=="controller":
		for press in 5:
			if not question.get_ok_button().has_focus(): await pad(JOY_BUTTON_RIGHT_SHOULDER)
		await pad(JOY_BUTTON_A)
	else: await tap(Vector2(question.position)+question.get_ok_button().get_global_rect().get_center())
	check(game.model!=before and not game.save_panel.visible,hand+": yes loads the saved shift")

## Points at a tile of the floor: with the floor cursor, or with a tap.
func point(cell: Vector2i, label: String) -> void:
	if hand=="finger":
		await tap(game.floor_camera.iso(Vector2(cell)))
		return
	if not game.keyboard_floor: await pad(JOY_BUTTON_Y)
	check(game.keyboard_floor,hand+": Y opens the floor cursor")
	for step in 80:
		if game.hover==cell: break
		# The view can be turned, so the button is the one whose tile comes nearer.
		var best: Vector2i=Vector2i.ZERO
		for way in DPAD:
			if (cell-game.hover-game.wall_view.cell_direction(way)).length_squared()<(cell-game.hover).length_squared(): best=way
		await pad(DPAD[best])
	check(game.hover==cell,"%s: the D-pad reaches %s" % [hand,label])
	await pad(JOY_BUTTON_A)

func start_clock(label: String) -> void:
	if hand=="controller": await pad(JOY_BUTTON_X)
	else: await use(game.play_button,"Run")
	check(game.running,"%s: %s" % [hand,label])

func back(label: String) -> void:
	if hand=="controller": await pad(JOY_BUTTON_B)
	else: await use(button("Back"),"a way back")
	check(not game.report_panel.visible,"%s: %s" % [hand,label])

func button(text: String) -> Button:
	for found in root.find_children("*","Button",true,false):
		if found.is_visible_in_tree() and found.text.split("\n")[0].begins_with(text): return found
	return null

func machine(name: String) -> Vector2i: return game.model.cell_vec(game.model.s.stations[game.foreman.station_index(name)].cell)

func wait_while(going: Callable) -> void:
	var started: int=Time.get_ticks_msec()
	while going.call() and Time.get_ticks_msec()-started<60000: await process_frame

func shift() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	shell.open_title()
	await settle()
	await use(button("Learn"),"the Learn door")
	await use(button("Guided First Shift"),"Guided First Shift")
	await point(machine("Cutting"),"Cutting")
	check(shell.guide_step==2,"%s: Cutting is inspected (step %d)" % [hand,shell.guide_step])
	await point(machine("Assembly"),"Assembly")
	check(game.selected_station==game.foreman.station_index("Assembly"),hand+": Assembly is selected")
	var move: Button=null
	for found in game.find_children("*","Button",true,false):
		if found.is_visible_in_tree() and (found==game.station_relocate_button or found.accessibility_name.begins_with("Relocate") or found.get_meta("tool","")=="Move"): move=found
	await use(move,"Move")
	var tile: Vector2i=game.foreman.move_tile()
	await point(tile,"the new tile")
	if hand=="finger":
		check(game.moving and shell.guide_step==2 and game.hover==tile,"finger: the first tap shows Assembly on the new tile")
		await point(tile,"the new tile")
	check(shell.guide_step==3,"%s: Assembly has moved (step %d): %s" % [hand,shell.guide_step,game.status.text])
	Engine.time_scale=20.0
	await start_clock("the shift runs")
	await wait_while(func(): return game.running)
	check(shell.guide_step==4,"%s: the clock stops to compare (step %d)" % [hand,shell.guide_step])
	await use(shell.guide_compare,"Compare the two results")
	check(game.report_panel.visible and shell.guide_step==5,hand+": the comparison is open")
	await back("the comparison closes")
	await use(shell.guide_refuse,"Say no to the extra order")
	await use(shell.guide_take,"Put a lamp in the box")
	check(game.model.s.workshop_guide.get("lamp",false),hand+": the lamp is in the box")
	for press in 3: await use(game.hud.speed_chip,"the speed")
	check(game.speed==60,"%s: the speed is %d" % [hand,game.speed])
	await start_clock("the shift goes on")
	await wait_while(func(): return game.running)
	Engine.time_scale=1.0
	check(game.session_ended() and game.model.s.completed==8 and game.model.s.late==0,"%s: the shift is over with %d orders delivered, %d late" % [hand,game.model.s.completed,game.model.s.late])
	await settle()
	check(game.report_panel.visible,hand+": the shift report opens")
	await back("the report closes")
	await saves(0,"Save")
	await saves(1,"Load")
	game.floor_3d.using="keys"
	game.queue_free()
	await settle()
