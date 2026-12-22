extends SubViewportContainer
## The floor you play on, in 3D. It stands behind the game's own floor layer and follows the same camera, so every click,
## label, mark, lens and building tool works on it unchanged; the painter only leaves out its flat pictures.
## First person (`eyes`) walks the owner through the same floor; a click there does what a click on that tile does.

const Scene=preload("res://game/render/workshop_3d_scene.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const SafetyWalk=preload("res://game/sim/safety_walk.gd")
const EYE_HEIGHT=1.65
const PACE=2.6    # metres a second
const LOAD_MS=25.0
const REACH=14.0  # how far ahead a machine or person can be picked, metres
const PROMPT="W A S D or arrows walk · drag or Q and E look · click or Enter opens what you look at · Escape leaves"
const WALK_PROMPT="Safety walk: look at a machine and press N to note a hazard."

var main
var view: SubViewport
var camera: Camera3D
var scene: Node3D
var wanted: bool=false     # the player's setting
var on: bool=false         # shown: the flat floor stays until every model it needs is loaded
var loading: Array=[]
var eyes: bool=false
var at:=Vector2.ZERO       # first person: where you stand, in tiles
var heading: float=0.0
var pitch: float=-0.08
var looking_at: Dictionary={}  # {cell, station, worker, name}
var aim: Label
var prompt: Label
var press:=Vector2.INF
var shown: Array=[]        # what the last picture was made from

func _init(host) -> void:
	main=host
	name="Floor3D"
	stretch=true
	show_behind_parent=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func set_on(setting: bool) -> void:
	wanted=setting and Scene.available()
	loading=Scene.missing(main.model) if wanted else []
	show_floor(wanted and loading.is_empty())

func show_floor(shown_now: bool) -> void:
	on=shown_now
	if not on: leave_eyes()
	if on and view==null: build()
	visible=on
	shown=[]
	main.floor_backdrop.queue_redraw()
	main.queue_redraw()

## Loads models for about `budget` milliseconds, so the game keeps moving meanwhile; the last one shows the 3D floor.
func load_some(budget: float) -> void:
	var until: float=Time.get_ticks_msec()+budget
	while not loading.is_empty() and Time.get_ticks_msec()<until: Scene.load_model(loading.pop_back())
	if loading.is_empty(): show_floor(true)

func build() -> void:
	view=SubViewport.new()
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(view)
	scene=Scene.new()
	view.add_child(scene)
	camera=Camera3D.new()
	camera.far=600.0
	view.add_child(camera)
	aim=make_label(HORIZONTAL_ALIGNMENT_CENTER)
	prompt=make_label(HORIZONTAL_ALIGNMENT_CENTER)
	prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func make_label(align: int) -> Label:
	var label:=Label.new()
	label.horizontal_alignment=align
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color",UiTheme.INK)
	label.add_theme_stylebox_override("normal",main.box_style(UiTheme.CREAM,UiTheme.INK))
	label.hide()
	main.add_child(label)
	main.move_child(label,main.floor_backdrop.get_index()+1)  # panels cover it
	return label

## Called before every frame, beside the flat backdrop's own sync.
func sync(delta: float) -> void:
	if wanted and not on: load_some(LOAD_MS)
	var covered: bool=main.shell.is_open() or is_instance_valid(main.view_3d)
	visible=on and not covered
	if aim!=null:
		aim.visible=eyes and visible and not reading()
		prompt.visible=aim.visible
	if not visible: return
	position=Vector2.ZERO
	size=main.size
	if eyes:
		if not can_stand(Vector2i(at.round())): stand()  # another site, shift or save was opened, or a machine stands here now
		walk(delta)
	var changed: bool=scene.follow(main,eyes)
	var moving: bool=scene.animate_for(main)
	if eyes: place_eyes()
	else: place_camera()
	var picture: Array=[camera.transform,camera.size,camera.projection,size,main.wall_view.mode,main.wall_view.turn]
	# A still floor keeps its last picture instead of drawing the same one again.
	if changed or moving or picture!=shown: view.render_target_update_mode=SubViewport.UPDATE_ONCE
	shown=picture

## The flat floor's own angle: tiles twice as wide as they are high is a level camera tipped 30 degrees.
func place_camera() -> void:
	var tile: float=Scene.tile_m(main.model)
	var pixels: float=31.0*main.zoom*sqrt(2.0)/tile
	var yaw: float=PI*0.25+PI*0.5*main.wall_view.turn
	var middle: Vector2=main.floor_camera.floor_point(main.size*0.5)
	var towards:=Vector3(sin(yaw)*cos(PI/6),0.5,cos(yaw)*cos(PI/6))
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=main.size.y/pixels
	camera.near=0.1
	var span: float=maxf(camera.size,main.size.x/pixels)
	camera.position=Scene.spot(middle,tile)+towards*maxf(60.0,span*1.4)
	camera.look_at(Scene.spot(middle,tile))
	scene.set_shadow_reach(maxf(60.0,span*1.4)+span*1.6)
	scene.show_walls(main.wall_view.mode,Vector2(sin(yaw),cos(yaw)))

# ------------------------------------------------------------------ first person

func enter_eyes() -> void:
	if not on:
		set_on(true)
		if not wanted: return
		load_some(INF)
	eyes=true
	stand()
	main.placement_tool.cancel_tool()
	main.queue_redraw()
	main.floor_backdrop.queue_redraw()

## Puts you where the floor says you are, or on its first free tile, looking to the middle.
func stand() -> void:
	at=Vector2(main.owner_pos)
	if not can_stand(Vector2i(at.round())): at=Vector2(free_tile())
	heading=Scene.facing(Vector2(main.model.site_width(),main.model.site_height())*0.5-at)+PI
	pitch=-0.08

func leave_eyes() -> void:
	if not eyes: return
	eyes=false
	shown=[]
	main.queue_redraw()
	main.floor_backdrop.queue_redraw()

func can_stand(cell: Vector2i) -> bool: return main.model.floor_has(cell) and not main.model.blocked(cell)

func free_tile() -> Vector2i:
	for y in main.model.site_height(): for x in main.model.site_width(): if can_stand(Vector2i(x,y)): return Vector2i(x,y)
	return Vector2i.ZERO

func forward() -> Vector2: return Vector2(-sin(heading),-cos(heading))

func reading() -> bool: return main.report_panel.visible or main.people_panel.visible

func typing() -> bool:
	var focus: Control=get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit or focus is SpinBox

func walk(delta: float) -> void:
	if typing() or reading() or not get_window().has_focus(): return
	var ahead: float=float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))-float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
	var side: float=float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	heading+=(float(Input.is_key_pressed(KEY_Q))-float(Input.is_key_pressed(KEY_E)))*1.8*delta
	if ahead!=0.0 or side!=0.0:
		step((forward()*ahead+Vector2(-forward().y,forward().x)*side).normalized()*PACE*minf(delta,0.1)/Scene.tile_m(main.model))

## Walks as far as the floor allows, sliding along machines and walls.
func step(move: Vector2) -> void:
	for part in [Vector2(move.x,0),Vector2(0,move.y)]:
		var from:=Vector2i(at.round())
		var to:=Vector2i((at+part+part.sign()*0.15).round())
		if Scene.in_the_way(main.model,at,at+part): continue  # a pallet, cart or bin left on the floor
		if from==to or (can_stand(to) and main.model.walking_step_allowed(from,to)): at+=part
	main.owner_pos=at.round()
	main.owner_path=[]

func place_eyes() -> void:
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.fov=68.0
	camera.near=0.05
	camera.position=Scene.spot(at,Scene.tile_m(main.model),EYE_HEIGHT)
	camera.rotation=Vector3(pitch,heading,0)
	scene.set_shadow_reach(45.0)
	scene.show_walls(0,Vector2.ZERO)
	looking_at=target()
	aim.text="+" if looking_at.is_empty() else str(looking_at.name)
	aim.size=aim.get_minimum_size()
	aim.position=Vector2(main.size.x*0.5-aim.size.x*0.5,main.size.y*0.5+18)
	prompt.text=L.t(PROMPT)+("\n"+L.t(WALK_PROMPT) if SafetyWalk.active(main.model) else "")
	prompt.size=Vector2(minf(760.0,main.size.x-24.0),0)
	prompt.position=Vector2((main.size.x-prompt.size.x)*0.5,main.size.y*0.66)

## The first person or machine along the line of sight, by the tiles it passes over.
func target() -> Dictionary:
	var tile: float=Scene.tile_m(main.model)
	var ray: Vector3=-camera.global_basis.z
	for metre in range(1,int(REACH/0.2)):
		var point: Vector3=camera.position+ray*metre*0.2
		if point.y<0.0: break
		var cell:=Vector2i(roundi(point.x/tile),roundi(point.z/tile))
		for index in main.model.s.workers.size():
			var worker: Dictionary=main.model.s.workers[index]
			var figure: Dictionary=scene.figures.get("crew:%d" % index,{})
			if figure.is_empty() or point.y>1.9: continue
			if Vector2(figure.node.position.x-point.x,figure.node.position.z-point.z).length()<0.35: return {"cell":main.model.cell_vec(scene.IdleDuties.shown_cell(worker)),"station":-1,"worker":index,"name":str(worker.name)}
		if point.y>2.6: continue
		for index in main.model.s.stations.size():
			if cell in main.model.station_cells(main.model.s.stations[index]): return {"cell":cell,"station":index,"worker":-1,"name":main.floor_painter.station_title(main.model.s.stations[index])}
	return {}

func use() -> void:
	if looking_at.is_empty(): return
	if int(looking_at.worker)>=0: main.hud_panels.talk_to_worker(int(looking_at.worker))
	else: main.activate_floor_tile(looking_at.cell)

## 3D training: a finding noted where you stand opens the walk's own form with that machine filled in.
func note_hazard() -> void:
	if not SafetyWalk.active(main.model) or int(looking_at.get("station",-1))<0: return
	main.selected_station=int(looking_at.station)
	main.operations_desk.safety_management.open_walk()

func look_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed: press=event.position
		elif press!=Vector2.INF:
			if press.distance_to(event.position)<6.0: use()
			press=Vector2.INF
	elif event is InputEventMouseMotion and event.button_mask&(MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT):
		heading=wrapf(heading+event.relative.x*0.005,-PI,PI)
		pitch=clampf(pitch+event.relative.y*0.004,-1.2,1.2)

## True when first person used the key, so the floor's own shortcuts do not also act on it.
func key_input(event: InputEvent) -> bool:
	if not eyes or not visible or not event.pressed: return false
	match event.keycode:
		KEY_ESCAPE:
			if main.active_drawer!="" or reading(): return false
			leave_eyes()
		KEY_ENTER,KEY_KP_ENTER: use()
		KEY_N: note_hazard()
		KEY_W,KEY_A,KEY_S,KEY_D,KEY_Q,KEY_E,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT: pass
		_: return false
	return true
