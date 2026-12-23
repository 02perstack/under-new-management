extends "res://tests/test_case.gd"
## ACC-4331 to ACC-4334: the 3D floor lines up with the floor's own clicks and labels, first person walks the same floor,
## and the safety walk can be taken there.
const Scene=preload("res://game/render/workshop_3d_scene.gd")
const SafetyWalk=preload("res://game/sim/safety_walk.gd")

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
	await same_play()
	await first_person()
	await training()
	await other_floor()
	game.hud.lens_menu.id_pressed.emit(103)
	await frames()
	check(not floor_3d.on and not floor_3d.visible,"Lenses switches it off again")
	game.queue_free()
	await frames()
	Scene.unload()
	print("PASS: floor 3D (%d checks)" % checks if failures.is_empty() else "FAIL: %s" % "\n".join(failures))
	quit(0 if failures.is_empty() else 1)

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
				var drawn: Vector2=floor_3d.camera.unproject_position(Scene.spot(cell,Scene.tile_m(model)))*floor_3d.size/Vector2(floor_3d.view.size)
				check(drawn.distance_to(game.iso(cell))<1.5,"turn %d zoom %.1f: tile %s is drawn where it is clicked (%s, %s)" % [turn,zoom,cell,drawn,game.iso(cell)])
	game.wall_view.turn=0
	game.zoom=1.0
	game.pan=Vector2.ZERO
	await frames()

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
	var desk=game.operations_desk.safety_management
	check(game.report_panel.visible and desk.tabs[desk.tab].TITLE=="Safety walk" and desk.tabs[desk.tab].machine==4,"N opens the walk's note at the machine you look at")
	floor_3d.sync(0.0)
	check(not floor_3d.aim.visible and not floor_3d.prompt.visible,"first person's labels leave an open page clear")
	game.report_panel.hide()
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
