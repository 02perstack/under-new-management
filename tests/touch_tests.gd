extends "res://tests/test_case.gd"
## #545 criterion 2: fingers on the floor. The events come in the order the engine sends them: for the first finger a
## mouse event marked as emulated, then the touch itself. No real touch screen has been tried.

const L=preload("res://game/ui/localization.gd")
const Words=preload("res://game/ui/device_words.gd")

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

func press(at: Vector2) -> void:
	finger(0,at,true)
	finger(0,at,false)
	await settle()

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

## #545: a prompt names what the input in use has, in both languages.
func words(game) -> void:
	for text in Words.WORDS:
		for hand in Words.WORDS[text]:
			var line: String=Words.WORDS[text][hand]
			check(key_free(line),"%s names a key or the mouse: %s" % [hand,line])
			check(line.count("%")<=text.count("%"),"%s has more to fill in than its original" % line)
			L.select_locale("es")
			check(L.t(line)!=line or line.begins_with(" "),"in Spanish: "+line)
			L.select_locale("en")
	var camera=game.floor_camera
	var said: Dictionary={}
	for hand in ["keys","touch","pad"]:
		game.floor_3d.using=hand
		camera.set_keyboard_floor(true)
		said[hand]=[game.status.text]
		game.begin_build(0)
		said[hand].append(game.build_hint.text if game.build_mode else game.status.text)
		game.placement_tool.cancel_tool()
		game.placement_tool.begin_region_capture()
		said[hand].append(game.status.text)
		game.placement_tool.cancel_tool()
		camera.set_keyboard_floor(false)
	check(said.keys[0]=="Floor cursor: arrows move, Enter inspects, Tab returns to controls." and said.keys[2].contains("Escape cancels"),"keys and mouse read what they read before: %s" % [said.keys])
	check(said.pad[0].contains("D-pad") and said.pad[2].contains("B cancels") and said.touch[2].contains("tap a tile"),"a controller and a finger read their own: %s %s" % [said.pad,said.touch])
	for hand in ["touch","pad"]: for line in said[hand]: check(key_free(line),"%s: %s" % [hand,line])
	game.floor_3d.using="touch"

## The 3D view turned with one finger and with its buttons, but moved with keys only.
func overview(game) -> void:
	var view=preload("res://game/ui/workshop_3d.gd").open(game)
	await settle()
	check(key_free(view.note.text) and view.note.text.contains("two fingers"),"the note names fingers: "+view.note.text)
	view.turn(-view.yaw) # looking north, so right on the screen is right on the floor
	var left: Vector2=view.size*0.5
	var right: Vector2=left+Vector2(100,0)
	var from: Vector3=view.aim
	var span: float=view.span
	var yaw: float=view.yaw
	finger(0,left,true)
	finger(1,right,true)
	for step in 10:
		slide(0,left+Vector2(5*step,0),left+Vector2(5*step+5,0))
		slide(1,right+Vector2(5*step,0),right+Vector2(5*step+5,0))
	check(absf((from.x-view.aim.x)/(50.0*view.span/view.size.y)-1.0)<0.05 and absf(view.aim.z-from.z)<0.01 and absf(view.span-span)<0.01,"two fingers move the floor with them: %s" % (view.aim-from))
	check(view.yaw==yaw,"and do not turn it")
	slide(1,right+Vector2(50,0),right+Vector2(150,0))
	check(absf(view.span-span*0.5)<0.01,"twice as far apart shows it twice as large: %.2f of %.2f" % [view.span,span])
	finger(1,right+Vector2(150,0),false)
	slide(0,left+Vector2(50,0),left+Vector2(90,0))
	check(view.yaw!=yaw,"one finger turns it, as before")
	finger(0,left+Vector2(90,0),false)
	# The right stick of a controller moves it too.
	from=view.aim
	for push in [1.0,0.0]:
		var stick:=InputEventJoypadMotion.new()
		stick.axis=JOY_AXIS_RIGHT_X
		stick.axis_value=push
		Input.parse_input_event(stick)
		Input.flush_buffered_events()
		if push>0.0: view.slide(0.1)
	check(view.aim.distance_to(from)>0.1,"the right stick moves it: %s" % (view.aim-from))
	from=view.aim
	view.slide(0.1)
	check(view.aim==from,"and lets go")
	view.close()
	await settle()
	game.floor_3d.using="touch"

static func key_free(line: String) -> bool:
	return RegEx.create_from_string("(?i)\\b(click|enter|escape|tab|shift|ctrl|delete|right-click|arrows|wheel)\\b|\\bR\\b|\\[").search(line)==null

func run() -> void:
	L.install()
	L.select_locale("en")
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
	# The first tap shows it with its price and whether it fits, the second on the same tile buys.
	var cash: float=game.model.s.cash
	var beside: Vector2i=free+Vector2i(1,0) if game.model.floor_has(free+Vector2i(1,0)) else free-Vector2i(1,0)
	await press(game.floor_camera.iso(beside))
	check(game.model.s.stations.size()==machines and game.hover==beside,"the first tap buys nothing and shows the machine there: %s" % game.hover)
	await press(spot)
	check(game.model.s.stations.size()==machines and game.model.s.cash==cash and game.hover==free and game.placement_error.is_empty() and game.build_hint.text.begins_with("Fits."),"a tap on another tile shows it there: "+game.build_hint.text)
	check(game.build_hint.text.contains("second tap") and not game.build_hint.text.contains("lick"),"the hint says what a second tap does: "+game.build_hint.text)
	slide(0,spot,spot+Vector2(6,0))
	check(game.hover==free,"a trembling finger does not move what is shown")
	await press(spot)
	check(game.model.s.stations.size()==machines+1 and game.model.s.cash<cash,"the second tap places it: "+game.status.text)
	# What is taken in the hand afresh is shown afresh, also on the same tile.
	game.selected_station=game.model.s.stations.size()-1
	game.placement_tool.begin_move()
	await press(game.floor_camera.iso(beside))
	game.placement_tool.cancel_tool()
	game.placement_tool.begin_move()
	await press(game.floor_camera.iso(beside))
	check(game.moving and game.model.cell_vec(game.model.s.stations[-1].cell)==free,"a move is shown first too")
	game.placement_tool.cancel_tool()
	# A copy and an item of the site go the same way, and the mouse still places with one click.
	game.placement_tool.begin_paste(game.placement_tool.LayoutTools.copy_station(game.model,0))
	await press(spot)
	check(not game.pending_paste.is_empty() and game.build_hint.text.contains("second tap"),"a copy is shown first: "+game.build_hint.text)
	game.model.s.cash=90000.0
	var items: int=game.model.s.get("site_items",[]).size()
	game.placement_tool.begin_site_build("s00")
	var open:=Vector2i(-1,-1)
	for y in game.model.site_height():
		for x in game.model.site_width():
			if open.x<0 and game.placement_tool.site_plan(game.model,"s00",Vector2i(x,y),0,game.site_size,-1).error.is_empty(): open=Vector2i(x,y)
	game.floor_camera.centre_floor(open)
	spot=game.floor_camera.iso(open)
	await press(spot)
	check(game.model.s.get("site_items",[]).size()==items and game.build_hint.text.contains("second tap"),"an item of the site is shown first: "+game.build_hint.text)
	await press(spot)
	check(game.model.s.get("site_items",[]).size()==items+1,"and the second tap places it: "+game.status.text)
	game.begin_build(0)
	for y in game.model.site_height():
		for x in game.model.site_width():
			if game.model.place(0,Vector2i(x,y),-1,0,true).is_empty() and preload("res://game/sim/site_placement.gd").machine_blocker(game.model,Vector2i(x,y),0,Vector2i.ONE,-1).is_empty(): open=Vector2i(x,y)
	game.floor_camera.centre_floor(open)
	machines=game.model.s.stations.size()
	for down in [true,false]:
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed=down
		mouse.position=game.floor_camera.iso(open)
		mouse.global_position=mouse.position
		root.push_input(mouse)
	await settle()
	check(game.model.s.stations.size()==machines+1,"one click of the mouse places it, as before: "+game.status.text)
	game.floor_3d.using="touch"
	# Photo mode hides everything and its keys are Enter and Escape: a finger gets two buttons, which are not in the picture.
	game.set_build_mode(false)
	check(await photo_button(game,"Leave photo mode") and game.floor_camera.photo_hidden.is_empty() and game.play_button.is_visible_in_tree(),"a finger leaves photo mode")
	check(await photo_button(game,"Take the picture") and not game.floor_camera.photo_buttons.visible,"the press on Take the picture hides the buttons before the picture")
	# Only the press is tested: without a screen nothing is drawn and the next frame never comes. What follows it starts here
	# with an image made by the test. No picture was ever taken with a finger on a real screen.
	game.floor_camera.finish_photo(Image.create(8,8,false,Image.FORMAT_RGB8))
	await settle()
	check(game.floor_camera.photo_hidden.is_empty() and game.floor_camera.photo_buttons==null and game.play_button.is_visible_in_tree() and game.status.text.begins_with("Photo saved to "),"the image is saved and photo mode ends: "+game.status.text)
	game.floor_camera.enter_photo_mode()
	game.floor_camera.finish_photo(null)
	check(game.floor_camera.photo_hidden.is_empty() and game.status.text=="The photo could not be saved.","without an image photo mode ends and says so: "+game.status.text)
	# On a phone the buttons are as large for a finger as the others.
	root.size=Vector2i(844,390)
	await settle()
	game.floor_camera.enter_photo_mode()
	await settle()
	for button in game.floor_camera.photo_buttons.get_children():
		var high: float=button.get_global_rect().size.y*root.get_screen_transform().get_scale().y
		check(high>=43.9,"%s is %.1f pixels high at 844 x 390" % [button.text,high])
	game.floor_camera.leave_photo_mode()
	root.size=Vector2i(1440,900)
	await settle()
	words(game)
	await overview(game)
	game.floor_3d.using="keys"
	game.floor_camera.enter_photo_mode()
	check(game.floor_camera.photo_buttons==null,"with a mouse or keys photo mode shows no buttons")
	game.floor_3d.using="keys"
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: touch %d checks: tap, drag, pinch, two-finger move, placing, photo mode and prompts with a finger." % checks)
	quit(1 if not failures.is_empty() else 0)
