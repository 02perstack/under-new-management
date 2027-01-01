extends "res://tests/test_case.gd"
## #545 criterion 2: fingers on the floor. The events come in the order the engine sends them: for the first finger a
## mouse event marked as emulated, then the touch itself. No real touch screen has been tried.

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func finger(index: int, at: Vector2, down: bool) -> void:
	if index==0:
		var mouse:=InputEventMouseButton.new()
		mouse.device=InputEvent.DEVICE_ID_EMULATION
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed=down
		mouse.position=at
		mouse.global_position=at
		root.push_input(mouse)
	var touch:=InputEventScreenTouch.new()
	touch.index=index
	touch.position=at
	touch.pressed=down
	root.push_input(touch)

func slide(index: int, from: Vector2, to: Vector2) -> void:
	if index==0:
		var mouse:=InputEventMouseMotion.new()
		mouse.device=InputEvent.DEVICE_ID_EMULATION
		mouse.button_mask=MOUSE_BUTTON_MASK_LEFT
		mouse.position=to
		mouse.global_position=to
		mouse.relative=to-from
		root.push_input(mouse)
	var drag:=InputEventScreenDrag.new()
	drag.index=index
	drag.position=to
	drag.relative=to-from
	root.push_input(drag)

## Enters photo mode and taps one of its buttons.
func photo_button(game, text: String) -> bool:
	game.floor_camera.enter_photo_mode()
	await settle()
	for button in game.find_children("*","Button",true,false):
		if not button.is_visible_in_tree() or button.text!=text: continue
		finger(0,button.get_global_rect().get_center(),true)
		await settle(1)
		finger(0,button.get_global_rect().get_center(),false)
		await settle()
		return true
	return false

func run() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.reset_shift(false)
	game.shell.close_menu()
	await settle()
	var cell: Vector2i=game.model.cell_vec(game.model.s.stations[1].cell)
	var at: Vector2=game.floor_camera.iso(cell)
	game.selected_station=-1
	# A tap: nothing on the way down, the machine on the way up.
	finger(0,at,true)
	await settle(1)
	check(game.selected_station==-1,"a finger that only touches the floor does nothing yet")
	finger(0,at,false)
	await settle()
	check(game.selected_station==1,"a tap selects the machine under it: %d" % game.selected_station)
	# One finger drags the floor and selects nothing.
	game.selected_station=-1
	game.floor_camera.fingers.clear()
	var pan: Vector2=game.pan
	finger(0,at,true)
	slide(0,at,at+Vector2(30,0))
	slide(0,at+Vector2(30,0),at+Vector2(60,20))
	finger(0,at+Vector2(60,20),false)
	await settle()
	check(game.pan.is_equal_approx(pan+Vector2(60,20)) and game.selected_station==-1,"one finger moves the floor with it: %s" % (game.pan-pan))
	# Two fingers: the floor between them stays between them, and it grows with the distance.
	var left:=Vector2(620,430)
	var right:=Vector2(720,430)
	game.zoom=1.0 # well inside the limits, which would cut a pinch short
	var zoom: float=game.zoom
	finger(0,left,true)
	finger(1,right,true)
	var held: Vector2=game.floor_camera.floor_point((left+right)*0.5)
	slide(0,left,left-Vector2(10,0))
	slide(1,right,right+Vector2(10,0))
	check(is_equal_approx(game.zoom,zoom*1.2) and game.floor_camera.floor_point((left+right)*0.5).distance_to(held)<0.01,"pinching out by a fifth zooms in by a fifth around the same spot: %.3f of %.3f" % [game.zoom,zoom])
	pan=game.pan
	zoom=game.zoom
	slide(0,left-Vector2(10,0),left+Vector2(-10,40))
	slide(1,right+Vector2(10,0),right+Vector2(10,40))
	check(game.pan.distance_to(pan+Vector2(0,40))<1.0 and absf(game.zoom-zoom)<0.01,"two fingers side by side move the floor: %s" % (game.pan-pan))
	finger(1,right+Vector2(10,40),false)
	pan=game.pan
	slide(0,left+Vector2(-10,40),left+Vector2(80,40))
	finger(0,left+Vector2(80,40),false)
	await settle()
	check(game.pan==pan and game.selected_station==-1 and game.floor_camera.fingers.is_empty(),"lifting the fingers one after the other neither jumps nor selects")
	# With a machine in hand a pinch buys nothing, and a tap on a free tile does.
	game.set_build_mode(true)
	game.begin_build(0)
	var free:=Vector2i(-1,-1)
	for y in game.model.site_height():
		for x in game.model.site_width():
			if free.x<0 and game.model.place(0,Vector2i(x,y),-1,0,true).is_empty() and preload("res://game/sim/site_placement.gd").machine_blocker(game.model,Vector2i(x,y),0,Vector2i.ONE,-1).is_empty(): free=Vector2i(x,y)
	game.floor_camera.centre_floor(free)
	await settle()
	var spot: Vector2=game.floor_camera.iso(free)
	var machines: int=game.model.s.stations.size()
	finger(0,spot,true)
	finger(1,spot+Vector2(80,0),true)
	finger(1,spot+Vector2(80,0),false)
	finger(0,spot,false)
	await settle()
	check(game.model.s.stations.size()==machines and game.build_kind==0,"a pinch with a machine in hand places nothing")
	finger(0,spot,true)
	finger(0,spot,false)
	await settle()
	check(game.model.s.stations.size()==machines+1,"a tap places it: "+game.status.text)
	# Photo mode hides everything and its keys are Enter and Escape: a finger gets two buttons, which are not in the picture.
	game.set_build_mode(false)
	check(await photo_button(game,"Leave photo mode") and game.floor_camera.photo_hidden.is_empty() and game.play_button.is_visible_in_tree(),"a finger leaves photo mode")
	check(await photo_button(game,"Take the picture") and not game.floor_camera.photo_buttons.visible,"a finger takes the picture, without the buttons on it")
	game.floor_camera.leave_photo_mode()
	game.floor_3d.using="keys"
	game.floor_camera.enter_photo_mode()
	check(game.floor_camera.photo_buttons==null,"with a mouse or keys photo mode shows no buttons")
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: touch %d checks: tap, drag, pinch, two-finger move, placing and photo mode with a finger." % checks)
	quit(1 if not failures.is_empty() else 0)
