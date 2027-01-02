extends SubViewportContainer
## The floor you play on, in 3D. It stands behind the game's own floor layer and follows the same camera, so every click,
## label, mark, lens and building tool works on it unchanged; the painter only leaves out its flat pictures.
## First person (`eyes`) walks the owner through the same floor; a click there does what a click on that tile does.

const Scene=preload("res://game/render/workshop_3d_scene.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const SafetyWalk=preload("res://game/sim/safety_walk.gd")
const GamepadInput=preload("res://game/ui/gamepad_input.gd")
const EYE_HEIGHT=1.65
const PACE=2.6    # metres a second
const LOAD_MS=25.0
const REACH=14.0  # how far ahead a machine or person can be picked, metres
const TURN=1.8    # radians a second
const NUDGE=0.6   # metres for one press of an arrow button that no finger holds
const NOBODY=-2   # no finger; -1 is the mouse
## What the prompt says for the input in use.
const PROMPTS={
	"keys":"W A S D or arrows walk · drag or Q and E look · click or Enter opens what you look at · Escape leaves",
	"touch":"Arrow buttons walk · drag the view to look · tap opens what you look at · Leave goes back",
	"pad":"Left stick walks · right stick looks · A opens what you look at · B leaves"}
const WALK_PROMPTS={
	"keys":"Safety walk: look at a machine and press N to note a hazard.",
	"touch":"Safety walk: look at a machine and tap Note hazard.",
	"pad":"Safety walk: look at a machine and press Y to note a hazard."}
## The walking buttons by their place in a grid of three by three: name, the way they push, their arrow.
const ARROWS={1:["Walk forward",Vector2.UP,"M4 15 L11 7 L18 15"],3:["Step left",Vector2.LEFT,"M15 4 L7 11 L15 18"],
	5:["Step right",Vector2.RIGHT,"M7 4 L15 11 L7 18"],7:["Walk back",Vector2.DOWN,"M4 7 L11 15 L18 7"]}

const Words=preload("res://game/ui/device_words.gd")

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
var using: String="keys":   # the input used last: keys, touch or pad
	set(now):
		using=now
		Words.hand=now
var away: bool=false       # another window or a dialog has the input
var was_free: bool=false   # first person had the input in the last frame
var pad_device: int=-1
var sticks: Dictionary={}  # joypad axis -> value
var thumb:=Vector2.ZERO    # push on the walking buttons, as on a stick: right and down
var thumb_finger: int=NOBODY
var look_finger: int=NOBODY
var walk_pad: GridContainer
var arrows: Dictionary={}  # way -> its button
var actions: VBoxContainer
var open_button: Button
var hazard_button: Button
var leave_button: Button
var text_size: int=0
var focus_before: WeakRef
## #2267: the first 3D picture of a visit makes the browser build the shaders, and the page stands still meanwhile.
## The words come two frames before that picture and leave after it.
static var first_frames: int=3 if OS.has_feature("web") else 0
var notice: Label

func _init(host) -> void:
	main=host
	using="keys"
	name="Floor3D"
	stretch=true
	show_behind_parent=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func _ready() -> void:
	tree_exited.connect(Scene.unload) # G-017: the loaded models stand outside the tree, so quitting would leave them behind
	get_window().focus_exited.connect(set_away.bind(true))
	get_window().focus_entered.connect(set_away.bind(false))

func set_away(gone: bool) -> void:
	away=gone
	release()

func set_on(setting: bool) -> void:
	wanted=setting and Scene.available()
	main.detail.reset()
	loading=Scene.missing(main.model) if wanted else []
	show_floor(wanted and loading.is_empty())

func show_floor(shown_now: bool) -> void:
	on=shown_now
	main.floor_camera.show_flat(not on)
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
	build_thumbs()

## The on-screen controls. A finger anywhere on the walking pad steers it, so its arrows only take presses that are
## no touch: a screen reader's or the keyboard's.
func build_thumbs() -> void:
	walk_pad=GridContainer.new()
	walk_pad.columns=3
	walk_pad.mouse_filter=Control.MOUSE_FILTER_STOP
	walk_pad.gui_input.connect(walk_touch)
	for place in 9:
		if not ARROWS.has(place):
			var gap:=Control.new()
			gap.mouse_filter=Control.MOUSE_FILTER_IGNORE
			walk_pad.add_child(gap)
			continue
		var way: Vector2=ARROWS[place][1]
		var arrow:=Button.new()
		arrow.mouse_filter=Control.MOUSE_FILTER_IGNORE
		arrow.expand_icon=true
		arrow.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		arrow.icon=UiTheme.picture("<path d='%s' fill='none' stroke='#%s' stroke-width='3.4' stroke-linecap='round' stroke-linejoin='round'/>" % [ARROWS[place][2],UiTheme.INK.to_html(false)],Vector2i(66,66))
		arrow.pressed.connect(func(): step(stride(way)*NUDGE/Scene.tile_m(main.model)))
		walk_pad.add_child(arrow)
		arrows[way]=arrow
	actions=VBoxContainer.new()
	actions.mouse_filter=Control.MOUSE_FILTER_IGNORE
	open_button=add_action(use)
	hazard_button=add_action(note_hazard)
	leave_button=add_action(leave_eyes)
	for controls in [walk_pad,actions]:
		controls.hide()
		main.add_child(controls)
		main.move_child(controls,main.floor_backdrop.get_index()+1)  # panels cover them

func add_action(action: Callable) -> Button:
	var button:=Button.new()
	button.pressed.connect(action)
	button.gui_input.connect(action_touch.bind(button))
	actions.add_child(button)
	return button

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
func sync(delta: float, due: bool=true) -> void:
	if wanted and not on: load_some(LOAD_MS)
	var covered: bool=(main.shell.is_open() and not main.shell.session_open) or is_instance_valid(main.view_3d)  # G-015: the pause menu dims the floor, the title replaces it
	visible=on and not covered
	var free: bool=eyes and visible and not busy()
	if free!=was_free:
		was_free=free
		release()
		# Enter and A open what you look at, not the button a closed page gave the focus back to.
		if free and get_viewport().gui_get_focus_owner()!=null: get_viewport().gui_release_focus()
	if aim!=null:
		aim.visible=eyes and visible and not busy()
		prompt.visible=aim.visible
		walk_pad.visible=free and thumbs_wanted()
		actions.visible=walk_pad.visible
	fade_hud(delta)
	if not visible or prepare(): return
	scene.set_night(float(main.floor_painter.daylight().alpha)/0.26)
	position=Vector2.ZERO
	Scene.fit_window(self,main.size,main.detail.step().size)
	if eyes:
		if not can_stand(Vector2i(at.round())): stand()  # another site, shift or save was opened, or a machine stands here now
		walk(delta)
	var changed: bool=scene.follow(main,eyes)
	var moving: bool=(changed or due) and scene.animate_for(main)
	if eyes: place_eyes()
	else: place_camera()
	var picture: Array=[camera.transform,camera.size,camera.projection,size,main.wall_view.mode,main.wall_view.turn]
	# A still floor keeps its last picture instead of drawing the same one again.
	if changed or moving or picture!=shown: view.render_target_update_mode=SubViewport.UPDATE_ONCE
	shown=picture

## G-042: in first person the game's own buttons and the hint leave after three quiet seconds. The mouse, any key that does
## not walk, a stopped clock, a caption or a walk with its own bar brings them back. By touch they stay: a finger cannot find what it cannot see.
const QUIET_MS=3000
const WALK_KEYS=[KEY_W,KEY_A,KEY_S,KEY_D,KEY_Q,KEY_E,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]
var woken_ms: int=0
var ran: bool=false
func fade_hud(delta: float) -> void:
	if main.running!=ran or not eyes or not visible or busy() or using=="touch" or main.hud.hunts.any(func(walk): return walk.on_floor()) \
		or main.hud.caption_rows.any(func(row): return int(row.shown)>=0): woken_ms=Time.get_ticks_msec()
	ran=main.running
	var to: float=1.0 if Time.get_ticks_msec()-woken_ms<QUIET_MS else 0.0
	main.ui.modulate.a=to if main.reduced_motion or not eyes else move_toward(main.ui.modulate.a,to,delta*4.0)
	if prompt!=null: prompt.modulate.a=main.ui.modulate.a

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
	if not eyes: focus_before=weakref(get_viewport().gui_get_focus_owner())
	if main.keyboard_floor: main.set_keyboard_floor(false)
	main.set_floor_drawer("",false)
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

## True while the first picture still has to wait for its notice.
func prepare() -> bool:
	if first_frames==0:
		if notice!=null: notice.queue_free()
		notice=null
		return false
	first_frames-=1
	if notice==null:
		notice=make_label(HORIZONTAL_ALIGNMENT_CENTER)
		main.move_child(notice,-1)  # over the panels: nothing else says why the page stands still
		notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		notice.add_theme_font_size_override("font_size",maxi(UiTheme.BODY_SIZE,UiTheme.least_text(UiTheme.window_pixels(get_window()))))
		notice.text=L.t("Preparing the workshop. The first time, the page can stand still for a few seconds.")
		notice.show()
	notice.size.x=minf(560.0,main.size.x-40.0)
	notice.size.y=notice.get_minimum_size().y  # asked for after the width: a label without one is a tall column of letters
	notice.position=(main.size-notice.size)*0.5
	return first_frames>0

## #1698: the soft edges, the shadows and the size of the picture (detail_steps.gd).
func apply_detail(step: Dictionary) -> void:
	if view==null: return
	view.msaa_3d=Viewport.MSAA_2X if step.edges else Viewport.MSAA_DISABLED
	scene.sun.shadow_enabled=step.shadows
	shown=[]

func leave_eyes() -> void:
	if not eyes: return
	eyes=false
	release()
	shown=[]
	var before=focus_before.get_ref()
	if get_viewport().gui_get_focus_owner()==null and main.inspector_history.focusable(before): before.grab_focus()
	main.queue_redraw()
	main.floor_backdrop.queue_redraw()

func can_stand(cell: Vector2i) -> bool: return main.model.floor_has(cell) and not main.model.blocked(cell)

func free_tile() -> Vector2i:
	for y in main.model.site_height(): for x in main.model.site_width(): if can_stand(Vector2i(x,y)): return Vector2i(x,y)
	return Vector2i.ZERO

func forward() -> Vector2: return Vector2(-sin(heading),-cos(heading))

func reading() -> bool: return main.hud.desk_open() or main.build_catalogue.visible or main.blueprint_panel.visible

func busy() -> bool: return main.shell.is_open() or reading() or main.active_drawer!=""

func thumbs_wanted() -> bool: return using=="touch" or (using=="keys" and UiTheme.phone_window(UiTheme.window_pixels(get_window())))

## Lets go of every finger and stick: a page, a dialog or another window took the input.
func release() -> void:
	sticks.clear()
	thumb=Vector2.ZERO
	thumb_finger=NOBODY
	look_finger=NOBODY
	press=Vector2.INF
	if actions!=null:
		for button in actions.get_children(): button.modulate=Color.WHITE

func stick(across: JoyAxis, down: JoyAxis) -> Vector2:
	return GamepadInput.dead_zone(Vector2(sticks.get(across,0.0),sticks.get(down,0.0)))

## A push on a stick (right and down) as a direction on the floor.
func stride(push: Vector2) -> Vector2: return forward()*-push.y+Vector2(-forward().y,forward().x)*push.x

func typing() -> bool:
	var focus: Control=get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit or focus is SpinBox

func walk(delta: float) -> void:
	delta=minf(delta,0.1)
	var push: Vector2=thumb
	if not (typing() or busy() or away or not get_window().has_focus()):
		push+=Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
			float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
		push+=stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
		var look: Vector2=stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		turn(Vector2(float(Input.is_key_pressed(KEY_Q))-float(Input.is_key_pressed(KEY_E))-look.x,-look.y)*TURN*delta)
	if push!=Vector2.ZERO: step(stride(push.limit_length())*PACE*delta/Scene.tile_m(main.model))

func turn(by: Vector2) -> void:
	heading=wrapf(heading+by.x,-PI,PI)
	pitch=clampf(pitch+by.y,-1.2,1.2)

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
	lay_out()

## Labels and on-screen controls between the game's own buttons: clear of the rail, the top strip and the bottom rows.
func lay_out() -> void:
	var window: Vector2i=UiTheme.window_pixels(get_window())
	var letters: int=maxi(UiTheme.BODY_SIZE,UiTheme.least_text(window))
	if letters!=text_size:
		text_size=letters
		for part in [aim,prompt,open_button,hazard_button,leave_button]: part.add_theme_font_size_override("font_size",letters)
		var target: float=maxf(56.0,UiTheme.on_screen(44.0,window))
		for button in arrows.values(): button.custom_minimum_size=Vector2.ONE*target
		for button in actions.get_children(): button.custom_minimum_size.y=target
	aim.text="+" if looking_at.is_empty() else str(looking_at.name)+state_word()+"".join(main.hud.hunts.map(func(walk): return walk.noted_at(int(looking_at.get("station",-1)))))
	aim.size=aim.get_minimum_size()
	aim.position=Vector2(main.size.x*0.5-aim.size.x*0.5,main.size.y*0.5+18)
	var from: float=12.0
	var to: float=main.size.x-12.0
	var taken: Array[Rect2]=main.hud.caption_obstacles()
	if walk_pad.visible:
		for place in ARROWS: UiTheme.set_accessible(arrows[ARROWS[place][1]],L.t(ARROWS[place][0]))
		for way in arrows: arrows[way].modulate=UiTheme.PEACH.darkened(0.15) if thumb.dot(way)>0.35 else Color.WHITE
		open_button.text=L.t("Talk" if int(looking_at.get("worker",-1))>=0 else "Open machine")
		open_button.disabled=looking_at.is_empty()
		hazard_button.text=L.t("Note hazard")
		hazard_button.visible=SafetyWalk.active(main.model)
		hazard_button.disabled=int(looking_at.get("station",-1))<0
		leave_button.text=L.t("Leave")
		for controls in [walk_pad,actions]: controls.size=controls.get_combined_minimum_size()
		walk_pad.position.x=main.hud.rail[0].get_global_rect().end.x+14.0
		walk_pad.position.y=row_top(taken,walk_pad.position.x,walk_pad.position.x+walk_pad.size.x)-walk_pad.size.y
		actions.position.x=main.size.x-20.0-actions.size.x
		actions.position.y=row_top(taken,actions.position.x,main.size.x)-actions.size.y
		# A crew card or an alert on the right pushes the buttons beside it.
		for rect in taken:
			if rect.intersects(actions.get_rect()): actions.position.x=minf(actions.position.x,rect.position.x-14.0-actions.size.x)
		from=walk_pad.get_rect().end.x+14.0
		to=actions.position.x-14.0
	prompt.text=L.t(PROMPTS[using])+("\n"+L.t(WALK_PROMPTS[using]) if SafetyWalk.active(main.model) else "")
	prompt.size=Vector2(minf(760.0*letters/UiTheme.BODY_SIZE,to-from),0)
	prompt.position.x=clampf((main.size.x-prompt.size.x)*0.5,from,to-prompt.size.x)
	prompt.position.y=minf(main.size.y*0.66,row_top(taken,prompt.position.x,prompt.get_rect().end.x)-prompt.size.y)
	aim.position.y=minf(aim.position.y,prompt.position.y-aim.size.y-8.0)  # a flat window has no room for both below the middle

## The top of the HUD's bottom rows between two places, less a gap.
func row_top(taken: Array[Rect2], from: float, to: float) -> float:
	var top: float=main.size.y
	for rect in taken:
		if rect.position.y>main.size.y*0.4 and rect.position.x<to and rect.end.x>from: top=minf(top,rect.position.y)
	return top-14.0

## #1687: the lamp of the machine you look at shows its state by colour alone; this says it. A safety walk gets no hint.
func state_word() -> String:
	var station: int=int(looking_at.get("station",-1))
	return "" if station<0 or SafetyWalk.active(main.model) else " · "+L.t(main.floor_painter.MACHINE_STATES[main.floor_painter.machine_state(station)])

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
	if looking_at.is_empty():
		woken_ms=Time.get_ticks_msec()
		main.refuse(L.t("Nothing to open here. Look at a machine or a person."))
		return
	if int(looking_at.worker)>=0: main.hud_panels.talk_to_worker(int(looking_at.worker))
	else: main.activate_floor_tile(looking_at.cell)

## 3D training: the card of the machine you look at offers the five kinds of hazard.
func note_hazard() -> void:
	if not SafetyWalk.active(main.model) or int(looking_at.get("station",-1))<0: return
	main.selected_station=int(looking_at.station)
	main.set_floor_drawer("machine",false)
	if using!="touch": main.hud.hunt.buttons.layout.grab_focus()

## The bare floor, by mouse or by finger. A finger's copy as a mouse is left out: a second finger has none.
func look_input(event: InputEvent) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed: press=event.position
		elif press!=Vector2.INF:
			if press.distance_to(event.position)<6.0: use()
			press=Vector2.INF
	elif event is InputEventMouseMotion and event.button_mask&(MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT):
		turn(event.relative*Vector2(0.005,0.004))
	elif event is InputEventScreenTouch:
		if event.pressed and look_finger==NOBODY:
			look_finger=event.index
			press=event.position
		elif not event.pressed and event.index==look_finger:
			look_finger=NOBODY
			if press!=Vector2.INF and not event.canceled: use()
			press=Vector2.INF
	elif event is InputEventScreenDrag and event.index==look_finger:
		if press.distance_to(event.position)>UiTheme.on_screen(10.0,UiTheme.window_pixels(get_window())): press=Vector2.INF
		turn(event.relative*Vector2(0.005,0.004))

## The walking pad: how far a finger, or the mouse, is from its middle.
func walk_touch(event: InputEvent) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION: return
	var finger: int=event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		if event.pressed and thumb_finger==NOBODY: thumb_finger=finger
		elif not event.pressed and finger==thumb_finger:
			thumb_finger=NOBODY
			thumb=Vector2.ZERO
	if finger==thumb_finger: thumb=GamepadInput.dead_zone((event.position/walk_pad.size-Vector2(0.5,0.5))/0.3)

## Any finger presses these, not only the first one, which is all a button hears by itself.
func action_touch(event: InputEvent, button: Button) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION: button.accept_event()
	elif event is InputEventScreenTouch:
		button.modulate=UiTheme.PEACH.darkened(0.15) if event.pressed else Color.WHITE
		if event.pressed or event.canceled or button.disabled: return
		button.release_focus()
		if Rect2(Vector2.ZERO,button.size).has_point(event.position): button.pressed.emit()

## Remembers which input is in use, in first person or not, so the first prompt is already the right one.
func note_input(event: InputEvent) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION or event.has_meta("controller"): return
	if event is InputEventMouse and event.button_mask==0 or event is InputEventKey and event.keycode not in WALK_KEYS or event is InputEventJoypadButton: woken_ms=Time.get_ticks_msec()
	if event is InputEventScreenTouch: using="touch"
	elif event is InputEventKey or event is InputEventMouseButton: using="keys"
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>0.5): using="pad"

## True when first person used the controller itself; A, B and the rest arrive as the keys they always were.
func pad_input(event: InputEvent) -> bool:
	if not eyes or not visible or busy(): return false
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]:
		if event.device!=pad_device:
			if absf(event.axis_value)<0.5: return true  # a second controller lying still
			pad_device=event.device
			sticks.clear()
		sticks[event.axis]=event.axis_value
		main.stick_directions.clear()
		return true
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y:
		if event.pressed: note_hazard()
		return true
	return false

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
