extends "res://tests/test_case.gd"
## ACC-4331 to ACC-4334: the 3D floor lines up with the floor's own clicks and labels, first person walks the same floor,
## and the safety walk can be taken there.
## ACC-7170: the notice before the first 3D picture in the browser.
## ACC-4360 to ACC-4365: first person by touch and by controller. All input here is simulated; no phone or controller was used.
const Scene=preload("res://game/render/workshop_3d_scene.gd")
const SafetyWalk=preload("res://game/sim/safety_walk.gd")
const L=preload("res://game/ui/localization.gd")
const SitePlan=preload("res://game/planner/site_plan.gd")
const SaveThumbnail=preload("res://game/ui/save_thumbnail.gd")
const RealArt=preload("res://game/render/real_art.gd")

var game
var floor_3d

func key(code: int) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event)

func frames(count: int=2) -> void:
	for frame in count: await process_frame

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames()
	game.shell.close_menu()
	floor_3d=game.floor_3d
	check(not floor_3d.on,"without a screen the 3D floor waits to be switched on")
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).is_empty(),"the large workshop opens")
	game.hud.lens_menu.id_pressed.emit(103)
	check(not floor_3d.on and floor_3d.wanted,"the flat floor stays while the models load")
	for frame in 3000:
		if floor_3d.on: break
		await process_frame
	await frames()
	check(floor_3d.on and floor_3d.visible,"Lenses switches the 3D floor on")
	await lines_up()
	await finishes()
	await sharp()
	await same_play()
	one_floor_at_a_time()
	await first_picture()
	await first_person()
	await training()
	await other_floor()
	root.size=Vector2i(1440,900)
	await frames(4)
	await by_touch()
	await by_controller()
	await sizes()
	await tutorial_steps_aside()
	game.hud.lens_menu.id_pressed.emit(103)
	await frames()
	check(not floor_3d.on and not floor_3d.visible,"Lenses switches it off again")
	check(not Scene._shapes.is_empty(),"the models stay loaded while the game is open")
	game.queue_free()
	await frames()
	check(Scene._shapes.is_empty(),"G-017: quitting lets go of every loaded model")
	Scene.unload()
	print("PASS: floor 3D (%d checks)" % checks if failures.is_empty() else "FAIL: %s" % "\n".join(failures))
	quit(0 if failures.is_empty() else 1)

## G-219: the finish chosen in Settings colours the 3D floor, and a paused floor shows it at once.
func finishes() -> void:
	var seen: Array=[]
	for finish in game.Model.FACTORY_FINISHES:
		game.model.set_factory_finish(finish)
		await frames(3)
		seen.append(floor_3d.scene.finish_cached("slab",5.0).albedo_color)
	check(seen[0]!=seen[1] and seen[1]!=seen[2] and seen[0]!=seen[2],"each finish has its own 3D floor: "+str(seen))
	game.model.s.erase("factory_finish")
	await frames(3)
	check(floor_3d.scene.finish_cached("slab",5.0).albedo_color==seen[0],"the first finish is the standard floor")

## Each tile's model stands under the point the floor's own clicks and labels use, at any turn, zoom and pan.
func lines_up() -> void:
	var model=game.model
	for turn in 4:
		game.wall_view.turn=turn
		for zoom in [0.6,1.0,1.7]:
			game.zoom=zoom
			game.pan=Vector2(40*turn,-25)
			floor_3d.sync(0.0)
			for cell in [Vector2.ZERO,Vector2(model.site_width()-1,0),Vector2(3,model.site_height()-1),Vector2(7.5,4)]:
				var drawn: Vector2=floor_3d.camera.unproject_position(Scene.spot(cell,Scene.tile_m(model)))*floor_3d.size*floor_3d.scale/Vector2(floor_3d.view.size)
				check(drawn.distance_to(game.iso(cell))<1.5,"turn %d zoom %.1f: tile %s is drawn where it is clicked (%s, %s)" % [turn,zoom,cell,drawn,game.iso(cell)])
	game.wall_view.turn=0
	game.zoom=1.0
	game.pan=Vector2.ZERO
	await frames()

## A large window gets a picture with its own pixels, not a stretched one, and it still covers the floor and lines up.
func sharp() -> void:
	var was: Vector2i=root.size
	for row in [[Vector2i(2560,1600),Vector2i(2560,1600)],[Vector2i(5760,3600),Vector2i(2880,1800)],[Vector2i(960,600),Vector2i(1440,900)]]:
		root.size=row[0]
		await frames(4)
		floor_3d.sync(0.0)
		check(floor_3d.view.size==row[1],"a window of %s draws the 3D floor at %s, not %s" % [row[0],row[1],floor_3d.view.size])
		check((floor_3d.size*floor_3d.scale).distance_to(game.size)<1.0,"%s: the picture covers the floor" % row[0])
		await lines_up()
	root.size=was
	await frames(4)

## Selecting works as on the flat floor, and a shift gives the same result.
func same_play() -> void:
	var cell: Vector2i=game.model.cell_vec(game.model.s.stations[2].cell)
	game.activate_floor_tile(cell)
	check(game.selected_station==2 and game.active_drawer=="machine","a click on a machine's tile opens that machine")
	game.set_floor_drawer("",false)
	var results: Array=[]
	for on in [false,true]:
		game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
		floor_3d.set_on(on)
		for minute in 40:
			game.model.tick()
			if on: floor_3d.sync(0.02)
		results.append(hash(var_to_str(game.model.s)))
	check(results[0]==results[1],"a shift played in 3D ends the same as on the flat floor")
	check(floor_3d.scene.figures.has("owner"),"you stand on the floor")

## The view menu switches the 3D floor on over whichever flat floor was chosen, and gives that one back afterwards.
func one_floor_at_a_time() -> void:
	game.floor_camera.set_floor_look(2)
	check(RealArt.on and not floor_3d.on,"the realistic floor is shown")
	game.zoom_camera(3.0)
	game.hud.lens_menu.id_pressed.emit(103)
	floor_3d.load_some(INF)
	check(floor_3d.on and not RealArt.on,"the 3D floor takes its place and nothing realistic is drawn over it")
	check(game.zoom<=game.floor_camera.MAX_ZOOM,"the camera comes back to where the 3D floor may be seen from")
	game.hud.lens_menu.id_pressed.emit(103)
	check(RealArt.on and not floor_3d.on and game.floor_camera.floor_look()==2,"without the 3D floor the realistic one is back")
	for other in [SitePlan,SaveThumbnail]:
		var canvas: Control=other.new()
		check(RealArt.covers(game) and RealArt.covers(game.floor_backdrop) and not RealArt.covers(canvas),"only the live floor is realistic, not "+other.resource_path)
		canvas.free()
	game.floor_camera.set_floor_look(1)
	check(not RealArt.on,"and the drawn one can be chosen")
	floor_3d.set_on(true)
	floor_3d.load_some(INF)

## #2267: in the browser the first 3D picture stops the page, so the words are there two frames before it.
func first_picture() -> void:
	var was: Vector2i=root.size
	for size in [Vector2i(1440,900),Vector2i(844,390)]:
		for language in ["en","es"]:
			root.size=size
			L.select_locale(language)
			await frames(4)
			floor_3d.shown=[]
			floor_3d.first_frames=3
			for wait in 2:
				floor_3d.sync(0.0)
				check(floor_3d.notice!=null and floor_3d.notice.visible and floor_3d.shown.is_empty(),"%s %s: the words come before the first picture" % [size,language])
			check(Rect2(Vector2.ZERO,game.size).encloses(floor_3d.notice.get_global_rect()),"%s %s: the whole notice is on the screen" % [size,language])
			check(language=="en" or not floor_3d.notice.text.begins_with("Preparing"),"the notice is in Spanish")
			floor_3d.sync(0.0)
			check(floor_3d.notice!=null and not floor_3d.shown.is_empty(),"they stay while the picture is made")
			floor_3d.sync(0.0)
			check(floor_3d.notice==null and floor_3d.first_frames==0,"and leave afterwards, once in a visit")
	L.select_locale("en")
	root.size=was
	await frames(4)

func face(cell: Vector2) -> void:
	floor_3d.heading=Scene.facing(cell-floor_3d.at)+PI
	floor_3d.pitch=-0.12
	floor_3d.sync(0.0)

func first_person() -> void:
	game.hud.lens_menu.id_pressed.emit(104)
	await frames()
	check(floor_3d.eyes and floor_3d.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"Lenses opens first person")
	check(not floor_3d.scene.figures.has("owner"),"your own figure is out of your sight")
	var model=game.model
	var index: int=2
	var service: Vector2=Vector2(model.service_cell(index))
	floor_3d.at=service
	var middle: Vector2=Vector2.ZERO
	var cells: Array=model.station_cells(model.s.stations[index])
	for cell in cells: middle+=Vector2(cell)/cells.size()
	for push in 200: floor_3d.step((middle-service).normalized()*0.05)
	check(not Vector2i(floor_3d.at.round()) in cells,"you cannot walk through a machine")
	for push in 2000: floor_3d.step(Vector2(-0.05,0))
	check(model.floor_has(Vector2i(floor_3d.at.round())),"you cannot walk out through a wall")
	check(Vector2(game.owner_pos)==floor_3d.at.round(),"the floor knows where you stand")
	floor_3d.at=service
	face(middle)
	check(int(floor_3d.looking_at.get("station",-1))>=0 or int(floor_3d.looking_at.get("worker",-1))>=0,"something is in front of you at a machine")
	check(floor_3d.aim.get_line_count()==1 and floor_3d.aim.size.x>floor_3d.aim.get_theme_font("font").get_string_size(floor_3d.aim.text,HORIZONTAL_ALIGNMENT_LEFT,-1,floor_3d.aim.get_theme_font_size("font_size")).x,"its name stands on one line")
	floor_3d.looking_at={"cell":cells[0],"station":index,"worker":-1,"name":"x"}
	key(KEY_ENTER)
	check(game.selected_station==index and game.active_drawer=="machine","Enter opens the machine you look at")
	game.set_floor_drawer("",false)
	var minute: int=int(model.s.minute)
	key(KEY_SPACE)
	check(game.running,"Space still runs the shift")
	key(KEY_SPACE)
	check(int(model.s.minute)==minute or not game.running,"and pauses it")
	key(KEY_ESCAPE)
	check(not floor_3d.eyes and floor_3d.on,"Escape goes back to the isometric floor")

## The safety walk in first person: looking at a machine and pressing N opens its note with that machine filled in.
func training() -> void:
	SafetyWalk.start(game.model)
	floor_3d.enter_eyes()
	floor_3d.sync(0.0)
	check(floor_3d.prompt.text.contains("N"),"first person says how to note a hazard during a safety walk")
	floor_3d.looking_at={"cell":game.model.cell_vec(game.model.s.stations[4].cell),"station":4,"worker":-1,"name":"x"}
	key(KEY_N)
	await frames()
	check(game.selected_station==4 and game.hud.hunt.kinds.is_visible_in_tree() and root.gui_get_focus_owner()==game.hud.hunt.buttons.layout,"N offers the kinds of hazard at the machine you look at")
	floor_3d.sync(0.0)
	check(not floor_3d.aim.visible and not floor_3d.prompt.visible,"first person's labels leave an open card clear")
	game.hud.hunt.buttons.equipment.pressed.emit()
	check(game.model.s.safety_walk.notes.size()==1,"one press notes it in first person")
	game.set_floor_drawer("",false)
	game.refresh()
	await frames()
	check(game.selected_station==4 and not game.floor_callouts.labels.any(func(label): return label.visible),"the flat floor's tag on the noted machine stays out of first person")
	floor_3d.leave_eyes()
	await frames()
	key(KEY_F)
	check(floor_3d.eyes,"F opens first person")
	floor_3d.leave_eyes()

## A smaller site opened while in first person puts you on its floor, not outside its walls.
func other_floor() -> void:
	floor_3d.enter_eyes()
	floor_3d.at=Vector2(game.model.site_width()-2,game.model.site_height()-2)
	game.reset_shift(false)
	check(not game.model.floor_has(Vector2i(floor_3d.at.round())),"setup: the old place is outside the new site")
	floor_3d.sync(0.0)
	check(floor_3d.eyes and floor_3d.can_stand(Vector2i(floor_3d.at.round())),"a new shift puts you on its own floor in first person")
	floor_3d.leave_eyes()
	await frames()

## Real input events, through the same door as a screen's or a controller's own.
func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await frames()

func finger(index: int, at: Vector2, down: bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.position=root.get_screen_transform()*at
	event.pressed=down
	await send(event)

func drag(index: int, at: Vector2, by: Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.index=index
	event.position=root.get_screen_transform()*at
	event.relative=root.get_screen_transform().basis_xform(by)
	await send(event)

func tap(at: Vector2, index: int=0) -> void:
	await finger(index,at,true)
	await finger(index,at,false)

func push(axis: JoyAxis, value: float, device: int=0) -> void:
	var event:=InputEventJoypadMotion.new()
	event.device=device
	event.axis=axis
	event.axis_value=value
	await send(event)

func button(index: JoyButton) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=index
		event.pressed=down
		await send(event)

func middle(control: Control) -> Vector2: return control.get_global_rect().get_center()

## Whether you walk by yourself during the next frames.
func walks() -> bool:
	var before: Vector2=floor_3d.at
	await frames(8)
	return floor_3d.at.distance_to(before)>0.0001

func open_ground() -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
	game.set_floor_drawer("",false)

## The middle of the longest way ahead, so that a held walk does not end at a wall while it is measured.
func clear_way() -> void:
	var best: float=0.0
	for cell in [Vector2i(floor_3d.at.round())]+game.model.s.workers.map(func(worker): return game.model.cell_vec(worker.cell)):
		if not floor_3d.can_stand(cell): continue
		for turn in 8:
			floor_3d.at=Vector2(cell)
			floor_3d.heading=turn*PI/4
			for metre in 40: floor_3d.step(floor_3d.forward()*0.25)
			if floor_3d.at.distance_to(Vector2(cell))>best:
				best=floor_3d.at.distance_to(Vector2(cell))
				set_meta("way",[Vector2(cell),floor_3d.heading])
	floor_3d.at=get_meta("way")[0]
	floor_3d.heading=get_meta("way")[1]
	check(best>4.0,"setup: there is room to walk (%.1f tiles)" % best)

func by_touch() -> void:
	open_ground()
	await frames()
	check(not floor_3d.walk_pad.visible,"no on-screen controls outside first person")
	# In: the Lenses button and its menu, with a finger.
	var menu: PopupMenu=game.hud.lens_menu
	await tap(middle(game.hud.rail_button("Lenses")))
	check(menu.visible,"a finger opens the Lenses menu")
	var line: float=(menu.size.y-16.0)/menu.item_count
	for item in range(menu.item_count-1,-1,-1):  # rows differ in height, so feel for the right one
		if floor_3d.eyes: break
		if menu.get_item_id(item)==104: menu.set_focused_item(item)
	await tap(Vector2(menu.position)+Vector2(menu.size.x*0.5,8.0+line*(menu.get_item_index(104)+0.5)))
	check(floor_3d.eyes,"a finger opens first person from the Lenses menu")
	if not floor_3d.eyes: floor_3d.enter_eyes()
	await frames()
	check(floor_3d.using=="touch" and floor_3d.walk_pad.visible and floor_3d.actions.visible,"touch shows the on-screen controls")
	check(floor_3d.prompt.text.contains("Leave") and not floor_3d.prompt.text.contains("Escape"),"the prompt names the touch controls")
	check(not floor_3d.hazard_button.visible,"Note hazard is only there during a safety walk")
	for shown in floor_3d.arrows.values()+[floor_3d.open_button,floor_3d.leave_button]:
		check(shown is Button and not (str(shown.accessibility_name)+shown.text).is_empty(),"every on-screen control is a button with a name")
	clear_way()
	# Two thumbs: one walks while the other looks.
	var ahead: Vector2=middle(floor_3d.arrows[Vector2.UP])
	var view:=Vector2(760,330)
	await finger(0,ahead,true)
	check(await walks(),"a thumb on the walking buttons walks")
	var heading: float=floor_3d.heading
	await finger(1,view,true)
	await drag(1,view+Vector2(60,0),Vector2(60,0))
	check(absf(wrapf(floor_3d.heading-heading,-PI,PI))>0.2,"a second finger looks round meanwhile")
	floor_3d.heading=heading
	check(await walks(),"and the first keeps walking")
	await finger(1,view+Vector2(60,0),false)
	check(await walks(),"lifting the second finger does not stop the first")
	check(not game.report_panel.visible and game.active_drawer=="","looking round opens nothing")
	await drag(0,middle(floor_3d.walk_pad),middle(floor_3d.walk_pad)-ahead)
	check(not await walks(),"the middle of the pad is a dead zone")
	await drag(0,ahead,ahead-middle(floor_3d.walk_pad))
	await finger(0,ahead,false)
	check(not await walks(),"lifting the thumb stops at once")
	# The second finger presses a button while the first walks; the page stops the walk for good.
	await finger(0,ahead,true)
	floor_3d.looking_at={}
	var cell: Vector2i=game.model.cell_vec(game.model.s.stations[2].cell)
	floor_3d.at=Vector2(game.model.service_cell(2))
	face(Vector2(cell))
	await frames()
	check(not floor_3d.open_button.disabled,"Open works when something is ahead")
	await tap(middle(floor_3d.open_button),1)
	check(game.report_panel.visible or game.active_drawer=="machine","a second finger on Open opens what you look at")
	check(floor_3d.thumb==Vector2.ZERO and not await walks(),"an open page stops a held walk")
	check(not floor_3d.walk_pad.visible,"and hides the on-screen controls")
	await drag(0,ahead+Vector2(3,0),Vector2(3,0))
	check(floor_3d.thumb==Vector2.ZERO,"the finger still held does not start it again")
	game.report_panel.hide()
	game.set_floor_drawer("",false)
	await finger(0,ahead,false)
	clear_way()
	await finger(0,ahead,true)
	check(await walks(),"after the page, a new touch walks again")
	root.focus_exited.emit()
	check(not await walks(),"losing the window stops a held walk")
	root.focus_entered.emit()
	check(not await walks(),"and coming back does not start it")
	await finger(0,ahead,false)
	# A cancelled touch, such as a system gesture, opens nothing.
	floor_3d.at=Vector2(game.model.service_cell(2))
	face(Vector2(cell))
	await finger(0,view,true)
	var cancelled:=InputEventScreenTouch.new()
	cancelled.position=root.get_screen_transform()*view
	cancelled.canceled=true
	await send(cancelled)
	check(not game.report_panel.visible and game.active_drawer=="","a cancelled touch opens nothing")
	# A press that is no touch, such as a screen reader's, takes one short step.
	clear_way()
	var before: Vector2=floor_3d.at
	floor_3d.arrows[Vector2.UP].pressed.emit()
	check(before.distance_to(floor_3d.at)>0.1 and not await walks(),"an arrow pressed without a finger takes one step")
	heading=floor_3d.heading
	game.hud.camera_buttons[0].pressed.emit()
	check(floor_3d.heading!=heading and game.wall_view.turn==0,"the camera buttons turn you, so looking needs no drag")
	# The safety walk.
	SafetyWalk.start(game.model)
	await frames()
	check(floor_3d.hazard_button.visible and floor_3d.prompt.text.contains("Note hazard"),"a safety walk shows Note hazard")
	floor_3d.at=Vector2(game.model.service_cell(4))
	for turn in 24:
		floor_3d.heading=turn*PI/12
		await frames()
		if int(floor_3d.looking_at.get("station",-1))>=0: break
	var machine: int=int(floor_3d.looking_at.get("station",-1))
	await tap(middle(floor_3d.hazard_button))
	check(machine>=0 and game.selected_station==machine and game.hud.hunt.kinds.is_visible_in_tree(),"Note hazard offers the kinds at the machine you look at")
	await tap(middle(game.hud.hunt.buttons.materials))
	check(game.model.s.safety_walk.notes.size()==1 and game.model.s.safety_walk.notes[0].category=="materials","a tap notes a kind")
	check(game.hud.hunt.buttons.materials.text.begins_with("✓ ") and not game.hud.hunt.buttons.values().any(func(button): return button!=game.hud.hunt.buttons.materials and button.text.begins_with("✓")),"ACC-6061: the kind you noted has a tick, not only another colour")
	await tap(middle(game.hud.hunt.back_button))
	check(floor_3d.eyes and game.active_drawer=="","Close goes back to walking")
	check(floor_3d.aim.text.ends_with(" · Materials"),"the machine you look at names your note: "+floor_3d.aim.text)
	game.set_floor_drawer("",false)
	await frames()
	game.toggle_motion()
	clear_way()
	ahead=middle(floor_3d.arrows[Vector2.UP])  # the order ticket can move the pad
	await finger(0,ahead,true)
	await finger(0,ahead,false)
	check(game.reduced_motion and not await walks(),"with reduced motion nothing glides on either")
	game.toggle_motion()
	await tap(middle(floor_3d.leave_button))
	check(not floor_3d.eyes and not floor_3d.walk_pad.visible,"Leave goes back to the floor")

func by_controller() -> void:
	open_ground()
	await frames()
	# In: Lenses again, with the buttons alone.
	game.hud.rail_button("Lenses").grab_focus()
	await button(JOY_BUTTON_A)
	var menu: PopupMenu=game.hud.lens_menu
	check(menu.visible,"A opens the Lenses menu")
	await button(JOY_BUTTON_B)
	check(not menu.visible,"B closes it")
	await button(JOY_BUTTON_A)
	for press in menu.item_count:
		if menu.get_item_id(maxi(0,menu.get_focused_item()))==104: break
		await button(JOY_BUTTON_DPAD_DOWN)
	await button(JOY_BUTTON_A)
	check(floor_3d.eyes and not menu.visible,"A on First person enters it")
	if not floor_3d.eyes: floor_3d.enter_eyes()
	await frames()
	check(floor_3d.using=="pad" and floor_3d.prompt.text.contains("Left stick") and not floor_3d.walk_pad.visible,"the prompt names the controller, without on-screen controls")
	clear_way()
	var from: Vector2=floor_3d.at
	await push(JOY_AXIS_LEFT_Y,-0.15)
	check(not await walks(),"a stick resting off its middle does not walk")
	await push(JOY_AXIS_LEFT_Y,-0.5)
	floor_3d.at=from
	floor_3d.walk(0.1)
	var slow: float=from.distance_to(floor_3d.at)
	await push(JOY_AXIS_LEFT_Y,-1.0)
	floor_3d.at=from
	floor_3d.walk(0.1)
	check(slow>0.0 and from.distance_to(floor_3d.at)>slow*1.5,"half a push walks slower than a full one")
	check(floor_3d.forward().dot(floor_3d.at-from)>0.0,"up on the left stick walks ahead")
	await push(JOY_AXIS_LEFT_Y,0.05,1)
	check(await walks(),"a second controller lying still does not interrupt")
	var heading: float=floor_3d.heading
	var pitch: float=floor_3d.pitch
	await push(JOY_AXIS_RIGHT_X,0.6)
	floor_3d.walk(0.1)
	check(wrapf(floor_3d.heading-heading,-PI,PI)<0.0,"the right stick turns you right")
	await push(JOY_AXIS_RIGHT_X,0.0)
	await push(JOY_AXIS_RIGHT_Y,-0.8)
	floor_3d.walk(0.1)
	check(floor_3d.pitch>pitch,"and looks up")
	await push(JOY_AXIS_RIGHT_Y,0.0)
	floor_3d.heading=heading
	floor_3d.pitch=-0.12
	root.focus_exited.emit()
	check(not await walks(),"losing the window stops a held stick")
	root.focus_entered.emit()
	floor_3d.at=Vector2(game.model.service_cell(2))
	face(Vector2(game.model.cell_vec(game.model.s.stations[2].cell)))
	await push(JOY_AXIS_LEFT_Y,-0.9)
	floor_3d.at=Vector2(game.model.service_cell(2))
	await frames()
	await button(JOY_BUTTON_A)
	check(game.report_panel.visible or game.active_drawer=="machine","A opens what you look at")
	check(not await walks(),"an open page stops a held stick")
	await button(JOY_BUTTON_B)
	await frames()
	check(floor_3d.eyes and not game.report_panel.visible and game.active_drawer=="","B closes the page first")
	check(root.gui_get_focus_owner()==null,"then A is for what you look at again, not for a button")
	await push(JOY_AXIS_LEFT_Y,0.0)
	SafetyWalk.start(game.model)
	floor_3d.at=Vector2(game.model.service_cell(4))
	for turn in 24:
		floor_3d.heading=turn*PI/12
		await frames()
		if int(floor_3d.looking_at.get("station",-1))>=0: break
	check(floor_3d.prompt.text.contains("Y"),"the prompt names the button for a hazard")
	await button(JOY_BUTTON_Y)
	check(game.hud.hunt.kinds.is_visible_in_tree() and not game.keyboard_floor,"Y notes a hazard, and opens no floor cursor")
	await button(JOY_BUTTON_DPAD_RIGHT)
	await button(JOY_BUTTON_A)
	check(game.model.s.safety_walk.notes.size()==1 and game.model.s.safety_walk.notes[0].category=="equipment","the arrow buttons and A note a kind")
	game.set_floor_drawer("",false)
	await frames()
	await button(JOY_BUTTON_B)
	check(not floor_3d.eyes,"B leaves first person")
	# Outside first person the stick still moves the floor cursor a tile at a time.
	game.set_keyboard_floor(true)
	game.hover=Vector2i(6,6)
	await push(JOY_AXIS_LEFT_X,0.8)
	check(game.hover==Vector2i(7,6),"outside first person the stick is the arrow keys it was")
	await push(JOY_AXIS_LEFT_X,0.0)
	game.set_keyboard_floor(false)
	key(KEY_SHIFT)
	check(floor_3d.using=="keys","a key press gives the keyboard's prompt back")

## On a phone the First Shift tutorial card lies where the walking buttons go.
func tutorial_steps_aside() -> void:
	var was: Vector2i=root.size
	root.size=Vector2i(844,390)
	game.shell.start_guide()
	game.shell.close_menu()
	await frames(6)
	# G-015: the pause menu dims the floor instead of leaving its labels on black; the title has a picture of its own.
	game.shell.open_pause()
	await frames(6)
	check(floor_3d.visible,"the 3D floor stays behind the pause menu")
	game.shell.open_settings()
	await frames(6)
	check(floor_3d.visible,"and behind Settings opened from it")
	game.shell.close_menu() # back to the pause menu
	game.shell.close_menu()
	await frames(6)
	check(game.shell.guide_card.visible,"the tutorial card shows on the floor")
	floor_3d.enter_eyes()
	floor_3d.using="touch"
	await frames(6)
	check(floor_3d.walk_pad.visible and not game.shell.guide_card.visible,"it steps aside for the walking buttons")
	floor_3d.leave_eyes()
	await frames(6)
	check(game.shell.guide_card.visible,"and is back after first person")
	game.shell.stop_guide()
	floor_3d.using="keys"
	root.size=was
	await frames()

## The on-screen controls keep clear of the prompt and the game's own buttons, in both languages.
func sizes() -> void:
	var was: Vector2i=root.size
	SafetyWalk.start(game.model)
	for language in ["en","es"]:
		L.select_locale(language)
		for size in [Vector2i(844,390),Vector2i(960,600),Vector2i(1440,900)]:
			root.size=size
			await frames(4)
			game.refresh()
			floor_3d.enter_eyes()
			floor_3d.using="keys"
			await frames(4)
			check(floor_3d.walk_pad.visible==(size.x==844),"%s: without touch only a phone-sized window shows the on-screen controls" % size)
			floor_3d.using="touch"
			await frames(6)
			var ours: Array=floor_3d.arrows.values()+floor_3d.actions.get_children()
			var scale: float=root.get_screen_transform().get_scale().x
			for part in ours:
				check(minf(part.size.x,part.size.y)*scale>=43.5,"%s %s: a thumb can hit %s%s" % [size,language,part.tooltip_text,part.text])
				check(Rect2(Vector2.ZERO,game.size).encloses(part.get_global_rect()),"%s %s: it is on the screen" % [size,language])
			for label in [floor_3d.prompt,floor_3d.aim]: ours.append(label)
			for part in ours:
				for rect in game.hud.caption_obstacles():
					check(not part.get_global_rect().intersects(rect),"%s %s: '%s' covers no HUD control" % [size,language,part.text])
				for other in ours:
					check(part==other or not part.get_global_rect().intersects(other.get_global_rect()),"%s %s: '%s' and '%s' stand apart" % [size,language,part.text,other.text])
			for kind in ["keys","pad"]:
				floor_3d.using=kind
				await frames(3)
				check(language=="en" or L.t(floor_3d.PROMPTS[kind])!=floor_3d.PROMPTS[kind],"the %s prompt is in Spanish" % kind)
				for rect in game.hud.caption_obstacles():
					check(not floor_3d.prompt.get_global_rect().intersects(rect),"%s %s: the %s prompt covers no HUD control" % [size,language,kind])
				check(not floor_3d.prompt.get_global_rect().intersects(floor_3d.aim.get_global_rect()),"%s %s: the %s prompt leaves the name of what you look at clear" % [size,language,kind])
			floor_3d.leave_eyes()
	L.select_locale("en")
	root.size=was
	await frames(4)
