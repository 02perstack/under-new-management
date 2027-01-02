extends Control
## 3D view: the player's own floor, crew, batches and trucks as models, live from the simulation. It changes nothing;
## every decision stays on the normal floor. The library shows any single model with its movements. A hazard lesson can
## open it on one model, with the lesson's words beside it.

const Scene=preload("res://game/render/workshop_3d_scene.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const Words=preload("res://game/ui/device_words.gd")
const GamepadInput=preload("res://game/ui/gamepad_input.gd")
const FLOOR_NOTE="Live 3D picture of your floor · drag to turn · wheel to zoom · arrows or W A S D to move. Buildings and plants outside are scenery."
const LIBRARY_NOTE="Pick a model · drag to turn · wheel to zoom. Drafts: nobody has reviewed their technical accuracy."
const LESSON_NOTE="Example model: %s · drag to turn · wheel to zoom · arrows or W A S D to move. Drafts: nobody has reviewed their technical accuracy."
const DANGER_QUESTION="Where is the danger? Click on the model."
const LESSON_EDGE=0.62  # the model has the screen left of this, a lesson's words and buttons the rest

var main
var holder: SubViewportContainer
var view: SubViewport
var camera: Camera3D
var scene: Node3D
var bar: HFlowContainer
var note: Label
var labels: Control
var run_button: Button
var library_button: Button
var eye_button: Button
var names_button: Button
var picker: OptionButton
var movement: OptionButton
var showing: Dictionary={}   # the library's one model, as a scene figure
var lesson: Dictionary={}    # title, situation, model, danger [boxes, words] and opener (its link), when a hazard lesson opened this view
var danger_note: Label       # the question, then what the lesson says about that place
var danger_shown: bool=false
var pressed_at:=Vector2.INF  # where the left button went down; a click is a press that did not drag
var yaw: float=PI*0.25
var tilt: float=0.62
var span: float=24.0
var aim:=Vector3.ZERO
var eye_level: bool=false
var names_on: bool=true

static func open(host, from_lesson: Dictionary={}) -> Control:
	if is_instance_valid(host.view_3d): return host.view_3d
	var made=new()
	made.main=host
	made.lesson=from_lesson
	host.view_3d=made
	host.ui.add_child(made)
	made.home()
	return made

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index=60
	mouse_filter=Control.MOUSE_FILTER_STOP
	holder=SubViewportContainer.new()
	holder.stretch=true
	holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	view=SubViewport.new()
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	view.positional_shadow_atlas_size=0
	holder.add_child(view)
	scene=Scene.new()
	view.add_child(scene)
	camera=Camera3D.new()
	camera.far=400.0
	view.add_child(camera)
	labels=Control.new()
	labels.mouse_filter=Control.MOUSE_FILTER_IGNORE
	labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	labels.draw.connect(draw_labels)
	add_child(labels)
	make_bar()
	if lesson.is_empty():
		refresh()
		run_button.grab_focus.call_deferred()
	else:
		show_model()
		keep_focus()
		bar.get_child(0).grab_focus.call_deferred()

func make_bar() -> void:
	var panel:=PanelContainer.new()
	panel.theme=UiTheme.text_theme(UiTheme.body_size(UiTheme.window_pixels(main.get_window())))
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(panel)
	var column:=VBoxContainer.new()
	panel.add_child(column)
	bar=HFlowContainer.new()
	column.add_child(bar)
	add_button("Back to floor" if lesson.is_empty() else "Back to lesson",close)
	run_button=add_button("Run",toggle_run)
	add_button("Turn left",func(): turn(-PI*0.25))
	add_button("Turn right",func(): turn(PI*0.25))
	add_button("Zoom in",func(): zoom(0.8))
	add_button("Zoom out",func(): zoom(1.25))
	add_button("Whole floor" if lesson.is_empty() else "Whole model",home)
	eye_button=add_button("Eye level",func(): set_eye_level(not eye_level))
	names_button=add_button("Names",func(): names_on=names_button.button_pressed; labels.queue_redraw())
	eye_button.toggle_mode=true
	names_button.toggle_mode=true
	names_button.button_pressed=true
	library_button=add_button("Model library",func(): show_library(showing.is_empty()))
	picker=OptionButton.new()
	picker.accessibility_name=L.t("Model library")
	picker.fit_to_longest_item=false
	picker.custom_minimum_size.x=320
	for id in Scene.records(): picker.add_item("%s · %s" % [id,L.catalogue(id+".name",L.t(Scene.records()[id].name))])
	picker.item_selected.connect(func(_index): show_model())
	bar.add_child(picker)
	movement=OptionButton.new()
	movement.accessibility_name=L.t("Movement")
	movement.item_selected.connect(func(index): showing.row.clip="" if index==0 else str(Scene.records()[showing.id].clips[index-1]))
	bar.add_child(movement)
	picker.hide()
	movement.hide()
	note=Label.new()
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.text=Words.say(FLOOR_NOTE)
	if not lesson.is_empty(): make_lesson(panel,column)
	column.add_child(note)

## The lesson's title and situation in a column beside the model, in place of the bar across the top.
func make_lesson(panel: PanelContainer, column: VBoxContainer) -> void:
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.anchor_left=LESSON_EDGE
	column.add_theme_constant_override("separation",6 if UiTheme.window_pixels(main.get_window()).y<480 else 12) # a phone has no room to spare
	for button in [eye_button,names_button,library_button]: button.hide()
	picker.select(Scene.records().keys().find(lesson.model))
	note.text=Words.say(LESSON_NOTE,[picker.text.get_slice(" · ",1)])
	for words in [lesson.title,lesson.situation]:
		var line:=Label.new()
		line.text=words
		line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		column.add_child(line)
	column.get_child(1).add_theme_font_override("font",UiTheme.heading_font())
	danger_note=Label.new()
	danger_note.text=Words.say(DANGER_QUESTION)
	danger_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	danger_note.accessibility_live=AccessibilityServer.LIVE_POLITE
	column.add_child(danger_note)
	add_button("Show the danger",show_danger)

## The places of the danger on the screen, as this view sees them now.
func danger_places() -> Array:
	var stretch: Vector2=Vector2(size.x*LESSON_EDGE,size.y)/Vector2(view.size)
	return lesson.danger[0].map(func(box: AABB):
		var place:=Rect2(camera.unproject_position(box.position)*stretch,Vector2.ZERO)
		for corner in 8: place=place.expand(camera.unproject_position(box.get_endpoint(corner))*stretch)
		return place.grow(6))

func show_danger() -> void:
	danger_shown=true
	danger_note.text=L.t(lesson.danger[1])
	labels.queue_redraw()

func point_at(at: Vector2) -> void:
	if danger_shown or at.x>size.x*LESSON_EDGE: return
	if danger_places().any(func(place: Rect2): return place.has_point(at)): show_danger()
	else: danger_note.text=L.t("Not there. Look again, or press “Show the danger”.")

## Tab stays on this view's buttons: the lesson is still open behind it. The arrow keys move the view, not the focus.
func keep_focus() -> void:
	var stops: Array=bar.get_children().filter(func(stop): return stop.visible and not stop.disabled)
	for index in stops.size():
		stops[index].focus_next=stops[index].get_path_to(stops[(index+1)%stops.size()])
		stops[index].focus_previous=stops[index].get_path_to(stops[index-1])
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: stops[index].set_focus_neighbor(side,^".")

## Runs the shift, or in a lesson starts and stops the model's movement.
func toggle_run() -> void:
	if lesson.is_empty(): main.press_run()
	elif not run_button.disabled and run_button.visible:
		movement.select(1 if str(showing.row.clip).is_empty() else 0)
		movement.item_selected.emit(movement.selected)

func add_button(caption: String, action: Callable) -> Button:
	var button:=Button.new()
	button.text=L.t(caption)
	button.pressed.connect(action)
	bar.add_child(button)
	return button

func close() -> void:
	main.view_3d=null
	hide()
	queue_free()
	if not main.floor_3d.wanted: Scene.unload.call_deferred()
	main.queue_redraw()
	if lesson.is_empty(): main.hud.rail_button("Lenses").grab_focus()
	else: (lesson.opener if UiTheme.focusable(lesson.opener) else main.report_back).grab_focus()

# ------------------------------------------------------------------ the camera

func home() -> void:
	var size: float=Scene.tile_m(main.model)
	eye_level=false
	eye_button.set_pressed_no_signal(false)
	tilt=0.62
	if showing.is_empty():
		aim=Vector3((main.model.site_width()-1)*size*0.5,0.8,(main.model.site_height()-1)*size*0.5)
		span=maxf(10.0,(main.model.site_width()+main.model.site_height())*size*0.56)
	else:
		var bulk: Vector3=Scene.size_of(showing.id)
		aim=Vector3(0,bulk.y*0.5,0)
		span=maxf(0.35,bulk.length()*1.25)
	place_camera()

func turn(by: float) -> void:
	yaw=wrapf(yaw+by,-PI,PI)
	place_camera()

func zoom(by: float) -> void:
	span=clampf(span*by,0.3,160.0)
	place_camera()

func set_eye_level(on: bool) -> void:
	eye_level=on
	eye_button.set_pressed_no_signal(on)
	tilt=0.12 if on else 0.62
	if on: span=minf(span,12.0)
	else: span=maxf(span,10.0)
	place_camera()

func place_camera() -> void:
	var towards:=Vector3(sin(yaw)*cos(tilt),sin(tilt),cos(yaw)*cos(tilt))
	if eye_level:
		camera.projection=Camera3D.PROJECTION_PERSPECTIVE
		camera.fov=60.0
		camera.near=0.05
		camera.position=aim+towards*span*0.8+Vector3(0,0.8,0)
	else:
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=span
		camera.near=0.1
		camera.position=aim+towards*maxf(8.0,span*1.4)
	camera.look_at(aim)
	scene.set_shadow_reach(maxf(16.0,span*3.4))
	scene.hide_near_walls(Vector2(sin(yaw),cos(yaw)))
	labels.queue_redraw()

## Two fingers move the floor and zoom it (#2182); the mouse events of the first finger wait meanwhile.
var fingers: Dictionary={}

func follow_fingers(event) -> void:
	if event is InputEventScreenTouch:
		if event.pressed: fingers[event.index]=event.position
		else: fingers.erase(event.index)
		return
	if not fingers.has(event.index): return
	var before: Array=fingers.values()
	fingers[event.index]=event.position
	if before.size()!=2: return
	var after: Array=fingers.values()
	var moved: Vector2=(after[0]+after[1]-before[0]-before[1])*0.5*span/size.y
	aim-=Vector3(moved.x,0,moved.y/maxf(sin(tilt),0.3)).rotated(Vector3.UP,yaw)
	zoom(before[0].distance_to(before[1])/maxf(after[0].distance_to(after[1]),1.0))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag: follow_fingers(event)
	if fingers.size()>1:
		accept_event()
		return
	if event is InputEventMouseMotion and event.button_mask&(MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT):
		yaw=wrapf(yaw-event.relative.x*0.006,-PI,PI)
		tilt=clampf(tilt+event.relative.y*0.005,0.05,1.5)
		place_camera()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		zoom(0.88 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/0.88)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not lesson.is_empty():
		if event.pressed: pressed_at=event.position
		elif pressed_at.distance_to(event.position)<6.0: point_at(event.position)
	accept_event()

## The normal floor's shortcuts stay off while this view covers it; Space still runs and pauses.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed: return
	match event.keycode:
		KEY_ESCAPE: close()
		KEY_Q: turn(-PI*0.25)
		KEY_E: turn(PI*0.25)
		KEY_EQUAL,KEY_KP_ADD: zoom(0.8)
		KEY_MINUS,KEY_KP_SUBTRACT: zoom(1.25)
		KEY_HOME: home()
		KEY_SPACE: if not event.echo: toggle_run()
	if is_inside_tree(): get_viewport().set_input_as_handled()

func slide(delta: float) -> void:
	if get_viewport().gui_get_focus_owner() is OptionButton: return
	var x: float=float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var y: float=float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	# shortcut: the first controller only, until two are used at once
	var push: Vector2=Vector2(x,y).normalized()+GamepadInput.dead_zone(Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y)))
	if push==Vector2.ZERO: return
	aim+=Vector3(push.x,0,push.y).rotated(Vector3.UP,yaw)*span*0.6*delta
	place_camera()

# ------------------------------------------------------------------ following the simulation

func _process(delta: float) -> void:
	Scene.fit_window(holder,Vector2(size.x*(1.0 if lesson.is_empty() else LESSON_EDGE),size.y))
	if get_window().has_focus(): slide(delta)
	if lesson.is_empty(): run_button.text=L.t("Pause" if main.running else "Run")
	else: run_button.text=L.t("Movement off: reduced motion is on" if main.reduced_motion else "Start movement" if str(showing.row.clip).is_empty() else "Stop movement")
	refresh()
	if showing.is_empty():
		if scene.animate_for(main): labels.queue_redraw()
	else: Scene.run_clip(showing,str(showing.row.clip),not main.reduced_motion)

func refresh() -> void:
	if not showing.is_empty() or not scene.follow(main): return
	scene.hide_near_walls(Vector2(sin(yaw),cos(yaw)))
	labels.queue_redraw()

## #1687: the lamp beside a machine shows its state by colour alone, so the name says it in a word.
func station_label(index: int) -> String:
	return main.floor_painter.station_title(main.model.s.stations[index])+" · "+L.t(main.floor_painter.MACHINE_STATES[main.floor_painter.machine_state(index)])

func draw_labels() -> void:
	if danger_shown:
		for place in danger_places():
			labels.draw_rect(place,UiTheme.CREAM,false,7.0)
			labels.draw_rect(place,UiTheme.INK,false,3.0)
	if not names_on or not showing.is_empty(): return
	var size: int=maxi(14,main.hud.least_text)
	var taken: Array[Rect2]=[]
	var keys: Array=scene.figures.keys()
	keys.sort_custom(func(a,b): return str(a)>str(b))  # machines before people
	for key in keys:
		var station: bool=str(key).begins_with("station:")
		if not station and not str(key).begins_with("crew:"): continue
		var index: int=int(str(key).get_slice(":",1))
		var text: String=station_label(index) if station else str(main.model.s.workers[index].name)
		if not station and span>30.0 and not eye_level: continue  # names of people would cover a large floor
		var top: Vector3=scene.figures[key].node.position+Vector3(0,Scene.size_of(scene.figures[key].id).y*float(scene.figures[key].row.scale)+0.25,0)
		if camera.is_position_behind(top): continue
		var extent: Vector2=main.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
		var plate:=Rect2(camera.unproject_position(top)*labels.size/Vector2(view.size)-Vector2(extent.x*0.5+6,extent.y+4),extent+Vector2(12,4))
		if taken.any(func(other: Rect2): return other.intersects(plate)): plate.position.y-=plate.size.y+3.0
		if plate.position.y<bar.get_parent().size.y or taken.any(func(other: Rect2): return other.intersects(plate)): continue  # zooming in makes room
		taken.append(plate)
		labels.draw_rect(plate,UiTheme.CREAM if station else Color("e4f1ea"))
		labels.draw_rect(plate,UiTheme.INK,false,1.0)
		labels.draw_string(main.font,plate.position+Vector2(6,2+main.font.get_ascent(size)),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,UiTheme.INK)

# ------------------------------------------------------------------ the library

func show_library(on: bool) -> void:
	picker.visible=on
	library_button.text=L.t("Back to live floor" if on else "Model library")
	note.text=Words.say(LIBRARY_NOTE if on else FLOOR_NOTE)
	if on: show_model()
	else:
		movement.hide()
		showing.node.queue_free()
		showing={}
		for child in scene.get_children(): if child is Node3D and not child is Light3D: child.show()
		scene.seen=[]
		refresh()
		home()

func show_model() -> void:
	if not showing.is_empty(): showing.node.queue_free()
	for child in scene.get_children(): if child is Node3D and not child is Light3D: child.hide()
	var id: String=str(Scene.records().keys()[maxi(0,picker.selected)])
	var node: Node3D=Scene.make(id)
	if node==null: node=Node3D.new()
	scene.add_child(node)
	var clips: Array=Scene.records()[id].clips
	showing={"id":id,"node":node,"player":node.find_child("AnimationPlayer",true,false),"clip":"","row":{"clip":str(clips[0]) if not clips.is_empty() else ""}}
	if showing.player==null: showing.row.clip=""
	movement.clear()
	movement.add_item(L.t("Still"))
	for clip in clips: movement.add_item(L.t(MOVEMENTS.get(clip,"Moving part")))
	if not lesson.is_empty():  # a lesson opens still; its button starts the movement
		showing.row.clip=""
		run_button.visible=not clips.is_empty()
		run_button.disabled=main.reduced_motion
	elif not clips.is_empty(): movement.select(1)
	movement.visible=clips.size()>(0 if lesson.is_empty() else 1)
	home()

const MOVEMENTS={"Walk":"Walking","Carry":"Carrying","Reach":"Reaching","Look":"Looking around","WheelRoll":"Wheels","CarriageLift":"Lifting"}
