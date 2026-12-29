extends "res://game/planner/layout_study_dialog.gd"
## #1740: one worker's whole shift on the drawn plan, seen from their own eyes, with the places that are hard on them marked
## on the floor and listed. The same shift as the test: a copy of the plan runs along, minute by minute.
const Scene=preload("res://game/render/workshop_3d_scene.gd")
const Strain=preload("res://game/sim/layout_strain.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const LOAD_MS=25
const PACE=1.6   # minutes of the shift a second
const TINTS={"alone":Color("5b4b9e"),"blind":Color("c9503c"),"reach":Color("2e6fa8"),"walk":Color("e8743b")}
var result: Dictionary
var study: Dictionary
var model
var person: int=0
var minute: int=0
var along: float=1.0     # how far the step of this minute has come
var turned: float=0.0    # the head, away from where the body faces
var heading: float=0.0
var playing: bool=false
var missing: Array=[]
var view=SubViewport.new()
var camera=Camera3D.new()
var scene: Node3D
var marks: Node3D
var says=Label.new()
var who=OptionButton.new()
var time=HSlider.new()
var play: Button
var list=VBoxContainer.new()

func _init(owner_editor, from: Control, tested: Dictionary) -> void:
	super(owner_editor,from,"Walk one shift",Vector2(1060,580))
	name="Walk"
	result=tested
	study=Strain.study(result)
	var halves=HBoxContainer.new()
	halves.add_theme_constant_override("separation",16)
	body.add_child(halves)
	var left=VBoxContainer.new()
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	halves.add_child(left)
	var holder=SubViewportContainer.new()
	holder.name="Eyes"
	holder.stretch=true
	holder.custom_minimum_size=Vector2(660,400)
	left.add_child(holder)
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	holder.add_child(view)
	camera.fov=68.0
	camera.near=0.05
	camera.far=600.0
	view.add_child(camera)
	says.name="Says"
	says.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	left.add_child(says)
	time.name="Minute"
	time.max_value=result.minutes
	time.accessibility_name="Minute of the shift"
	time.custom_minimum_size.y=28
	time.value_changed.connect(func(value: float): go_to(int(value)))
	left.add_child(time)
	var row=HFlowContainer.new()
	left.add_child(row)
	play=editor.tool_button(row,"PlayWalk","Walk")
	play.theme_type_variation="AccentButton"
	play.pressed.connect(func(): set_playing(not playing))
	editor.tool_button(row,"LookLeft","Look left").pressed.connect(func(): turn(PI/4))
	editor.tool_button(row,"LookRight","Look right").pressed.connect(func(): turn(-PI/4))
	var right=VBoxContainer.new()
	right.custom_minimum_size.x=340
	halves.add_child(right)
	words("Whose shift?",right)
	who.name="Who"
	who.accessibility_name="Whose shift?"
	for one in study.people: who.add_item(one.name)
	who.item_selected.connect(follow)
	right.add_child(who)
	list.name="WorstPlaces"
	right.add_child(list)
	words("This compares places in the game. It is not a safety or ergonomic assessment.",body)
	restart()
	if Scene.available(): missing=Scene.missing(model)
	else: says.text="The 3D models are not in this build. The list still counts the whole shift."
	set_process(Scene.available())

func _ready() -> void: follow(0)

func restart() -> void:
	model=Scenario.parse(result.plan).model
	minute=0

## Loads the models a few at a time, then shows every change; the last picture stays while nothing moves.
func _process(delta: float) -> void:
	if scene==null:
		var until: int=Time.get_ticks_msec()+LOAD_MS
		while not missing.is_empty() and Time.get_ticks_msec()<until: Scene.load_model(missing.pop_back())
		if not missing.is_empty(): return
		scene=Scene.new()
		view.add_child(scene)
		mark()
		show_minute()
	if not playing: return
	along+=delta*PACE
	if along>=1.0:
		if minute>=result.minutes:
			along=1.0
			set_playing(false)
		else:
			along-=1.0
			time.set_value_no_signal(minute+1)
			advance(minute+1)
			show_minute()
	look()

func set_playing(on: bool) -> void:
	if on and minute>=result.minutes: go_to(0)
	playing=on
	play.text="Pause" if on else "Walk"
	if on and editor.test.still: # without movement the shift goes on one minute for each press
		playing=false
		play.text="Walk"
		time.value=minute+1

func go_to(wanted: int) -> void:
	time.set_value_no_signal(wanted)
	if wanted<minute: restart()
	advance(wanted)
	along=1.0
	show_minute()
	look()

func advance(wanted: int) -> void:
	while minute<wanted:
		model.tick()
		minute+=1

func follow(index: int) -> void:
	person=index
	turned=0.0
	who.select(index)
	fill_list()
	mark()
	go_to(minute)

func turn(by: float) -> void:
	turned=wrapf(turned+by,-PI,PI)
	look()

func at(when: int) -> Vector2: return result.frames[clampi(when,0,result.frames.size()-1)].crew[person][0]

func show_minute() -> void:
	var cell=Vector2i(at(minute))
	var crew: Array=result.frames[minute].crew
	var near: Array=range(result.crew).filter(func(other): return other!=person and not crew[other][2] and Strain.clear(study.tall,cell,Vector2i(crew[other][0]),false))
	near=near.map(func(other): return result.people[other])
	if Scene.available():
		says.text=L.f("Minute %d · %s",[minute,L.f("%s sees %s.",[result.people[person],", ".join(near)]) if not near.is_empty() else L.f("Nobody is in sight of %s.",[result.people[person]])])
	if scene==null: return
	scene.refresh(model,Callable())
	for key in scene.figures: scene.figures[key].node.visible=key!="crew:%d" % person
	look()

## The camera at the worker's eyes: along the step while they walk, at the machine while they stand in front of it.
func look() -> void:
	if scene==null: return
	var from: Vector2=at(minute-1)
	var to: Vector2=at(minute)
	var progress: float=clampf(along,0.0,1.0)
	var ahead: Vector2=to-from
	if ahead==Vector2.ZERO:
		for station in model.s.stations.size():
			if model.service_cell(station)==Vector2i(to): ahead=Scene.machine_stand(model,model.s.stations[station],scene.tile).middle-to
	if ahead!=Vector2.ZERO:
		var wanted: float=Scene.facing(ahead)+PI
		heading=lerp_angle(heading,wanted,0.2) if playing else wanted
	scene.animate(progress,playing,func(_index: int) -> Vector3: return Vector3.ZERO)
	camera.position=Scene.spot(from.lerp(to,progress),scene.tile,Strain.EYE_M)
	camera.rotation=Vector3(-0.08,heading+turned,0)
	scene.set_shadow_reach(45.0)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

## The worst three places of this worker, in words, each with a way to stand there and to find it on the plan.
func fill_list() -> void:
	Nodes.clear_children(list)
	var one: Dictionary=study.people[person]
	words(L.f("The hardest places for %s",[one.name]),list,true)
	var worst: Array=Strain.worst(one.places)
	if worst.is_empty(): words("This person stood still in a place where others can see them.",list)
	for index in worst.size():
		var cell: Vector2i=worst[index]
		words("%d. %s" % [index+1,Strain.place_name(study,cell)],list,true)
		words("\n".join(Strain.reasons(study,cell,one.places[cell])),list)
		var row=HFlowContainer.new()
		list.add_child(row)
		editor.tool_button(row,"Stand%d" % (index+1),"Stand there").pressed.connect(func():
			set_playing(false)
			go_to(first_minute(cell)))
		editor.tool_button(row,"Mark%d" % (index+1),"Show on the plan").pressed.connect(func(): show_on_plan(cell))
	words(L.f("Whole shift: %d steps, %d minutes out of sight, %d steps past a blind corner, %d minutes at a long reach.",[one.totals.walk,one.totals.alone,one.totals.blind,one.totals.reach]),list)

func first_minute(cell: Vector2i) -> int:
	return maxi(0,range(1,result.frames.size()).filter(func(index): return Vector2i(at(index))==cell).front())

## The marks on the floor: every tile this worker walks, darker where they walk more, and a sign with words at the worst places.
func mark() -> void:
	if scene==null: return
	if marks!=null: marks.queue_free()
	marks=Node3D.new()
	scene.add_child(marks)
	var places: Dictionary=study.people[person].places
	var most: float=maxf(1.0,places.values().map(func(place): return place.walk).max() if not places.is_empty() else 1.0)
	for cell in places: if places[cell].walk>0: plate(cell,Color(TINTS.walk,0.15+0.45*places[cell].walk/most),0.02)
	var worst: Array=Strain.worst(places)
	for index in worst.size():
		var kind: String=Strain.main_kind(places[worst[index]])
		plate(worst[index],Color(TINTS[kind],0.55),0.03)
		var board=Label3D.new()
		board.text="%d · %s" % [index+1,L.t(Strain.LABELS[kind])]
		board.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		board.font_size=64
		board.pixel_size=0.004
		board.outline_size=18
		board.modulate=UiTheme.CREAM
		board.outline_modulate=UiTheme.INK
		board.position=Scene.spot(Vector2(worst[index]),scene.tile,0.5)
		marks.add_child(board)

func plate(cell: Vector2i, colour: Color, height: float) -> void:
	var paint=StandardMaterial3D.new()
	paint.albedo_color=colour
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	scene.box(marks,Scene.spot(Vector2(cell),scene.tile,height),Vector3(scene.tile*0.9,0.01,scene.tile*0.9),paint)
