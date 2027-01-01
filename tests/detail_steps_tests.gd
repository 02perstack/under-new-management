extends "res://tests/test_case.gd"
## #1698: the floor gives up detail step by step while the game is getting slow, takes it back when there is time to
## spare, never swings to and fro, and changes nothing in the shop. The pace is given by the test: no clock decides it.
const Large=preload("res://tests/large_site.gd")
const L=preload("res://game/ui/localization.gd")
const Scene=preload("res://game/render/workshop_3d_scene.gd")
var game
var detail

func run() -> void:
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	restore(Large.workshop().s)
	game.shell.enter_session()
	detail=game.detail
	steps_down()
	steps_back()
	counting()
	limits()
	slow_screen()
	guide_arrow()
	flat_floor()
	pictures()
	the_real_floor()
	same_shop()
	await setting()
	await most_expensive()
	game.queue_free()
	await process_frame
	Scene.unload()
	if failures.is_empty(): print("PASS: detail steps %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func restore(state: Dictionary) -> void: game.restore_save_data({"current":state,"ghost":null,"opening_shift":{},"guide_progress":{}})

## The 3D floor as the steps see it, without loading its models.
func with_3d(on: bool) -> void:
	game.floor_3d.on=on
	detail.reset()

func steps_down() -> void:
	with_3d(true)
	check(detail.level==0 and detail.step()=={"edges":true,"shadows":true,"size":1.0,"gap":0},"a floor starts with full detail")
	detail.judge(40.0,60.0)
	check(detail.level==0,"40 pictures a second lose nothing")
	var seen: Array=[]
	for time in 8:
		detail.judge(33.0,60.0)
		seen.append(detail.level)
	check(seen==[1,2,3,4,5,5,5,5],"33 a second, still above the target of 30, lose one step at a time: "+str(seen))
	for step in range(1,detail.STEPS.size()):
		var before: Dictionary=detail.STEPS[step-1]
		var after: Dictionary=detail.STEPS[step]
		check(after!=before and int(after.edges)<=int(before.edges) and int(after.shadows)<=int(before.shadows) and after.size<=before.size and after.gap>=before.gap,"step %d only takes away" % step)

func judge_often(times: int, pace: float) -> void:
	for time in times: detail.judge(pace,60.0)

func steps_back() -> void:
	with_3d(true)
	judge_often(3,20.0)
	check(detail.level==3,"three slow counts, three steps")
	judge_often(detail.CALM-1,60.0)
	check(detail.level==3,"a short calm gives nothing back")
	judge_often(1,30.0)
	judge_often(detail.CALM-1,60.0)
	check(detail.level==4,"a slow count takes a step and starts the wait again")
	judge_often(1,60.0)
	check(detail.level==3,"after half a minute that is fast enough one step comes back")
	judge_often(detail.CALM,45.0)
	check(detail.level==2,"45 a second is fast enough too: the test computer reaches about 52 without drawing the floor at all")
	judge_often(1,20.0)
	check(detail.level==3,"and goes again when it was too much")
	judge_often(200,60.0)
	check(detail.level==3,"then it stays away, so the picture does not swing to and fro")
	# The worst case: a computer that is slow whenever a step is back and fast whenever it is gone.
	detail.reset()
	var changes: int=0
	for time in 1000:
		var before: int=detail.level
		detail.judge(20.0 if detail.level<3 else 60.0,60.0)
		changes+=int(detail.level!=before)
	check(changes==5 and detail.level==3,"50 minutes on the edge: three steps down, one back, one down, and no more: %d" % changes)
	detail.reset()
	check(detail.level==0,"another kind of floor starts again with full detail")
	# 15 seconds at 60x take every step; back at 1x the largest site runs at 45 a second.
	judge_often(5,14.0)
	check(detail.level==5,"60x takes every step")
	judge_often(5*detail.CALM,45.0)
	check(detail.level==0,"back at 1x all of them return: step %d" % detail.level)

func counting() -> void:
	with_3d(false)
	game.paced=true
	game.running=true
	var now: int=1000
	detail.watch(now)
	for picture in 45: # 15 pictures a second for three seconds
		now+=67
		detail.watch(now)
	check(detail.level>0,"three slow seconds of play lower the detail")
	detail.reset()
	detail.watch(now)
	for second in 12: # 45 pictures a second, and one of 0.7 s in every count of three seconds
		for picture in 31 if second%3==0 else 45:
			now+=22
			detail.watch(now)
		if second%3==0:
			now+=700
			detail.watch(now)
	check(detail.level==0,"one long picture in a count is no slow floor")
	for state in ["paused","menu","headless"]:
		game.running=state!="paused"
		game.paced=state!="headless"
		if state=="menu": game.shell.open_pause()
		for picture in 200:
			now+=67
			detail.watch(now)
		check(detail.level==0,"slow pictures do not count: "+state)
		if state=="menu": game.shell.enter_session()
	game.paced=true
	game.running=true
	detail.watch(now)
	for picture in 20:
		now+=50
		detail.watch(now)
	game.running=false
	detail.watch(now+60000)
	game.running=true
	for picture in 200:
		now+=16
		detail.watch(now+60000)
	check(detail.level==0,"a pause in the middle of a count starts a new count")
	now+=60000
	for hidden in 5:
		detail.watch(now)
		now+=20000
	check(detail.level==0,"a hidden browser tab, which shows no pictures, is not a slow computer")
	detail.final=true
	detail.watch(now)
	check(detail.final,"at the same speed a step that had to go twice stays away")
	game.speed=60
	detail.watch(now)
	check(not detail.final,"another speed is a new chance: 60x is slow because of the rules, not the picture")
	game.speed=1
	detail.move(4)
	restore(Large.workshop().s)
	detail.watch(now)
	check(detail.level==4,"the next shift of the same site goes on with the same detail")
	var smaller: Dictionary=Large.workshop().s
	smaller.workers.resize(10)
	game.model.s=smaller
	game.model=game.model.copy_model()
	detail.watch(now)
	check(detail.level==0,"a smaller site starts again with full detail")
	restore(Large.workshop().s)
	game.running=false
	game.paced=false

## A limit of 30 pictures a second is the player's own wish, not a slow computer.
func limits() -> void:
	with_3d(true)
	for time in 20: detail.judge(29.0,30.0)
	check(detail.level==0,"29 of at most 30 pictures lose nothing")
	detail.judge(24.0,30.0)
	check(detail.level==1,"24 of 30 lose a step")
	var before: int=Engine.max_fps
	Engine.max_fps=30
	check(detail.most()==30.0,"the player's frame limit counts")
	Engine.max_fps=before

## A browser does not tell the game how fast its screen is, so 30 a second on a screen of 30 looks like a slow computer.
func slow_screen() -> void:
	with_3d(true)
	judge_often(200,30.0)
	check(detail.level==0,"a screen of 30 pictures a second gets all its detail back, because no step made it faster: step %d" % detail.level)
	judge_often(1,24.0)
	check(detail.level==1,"and loses a step when it really gets slower")
	detail.reset()
	for time in 200: detail.judge(20.0 if detail.level<2 else 30.0,60.0)
	check(detail.level==2,"the steps that did help stay away: step %d" % detail.level)
	detail.reset()

## The bobbing arrow of the first shift must not put off the next picture of the people in 3D.
func guide_arrow() -> void:
	with_3d(false)
	game.paced=true
	game.running=true
	detail.level=5
	for arrow in [false,true]:
		var later: int=Time.get_ticks_msec()+60000
		game.floor_drawn_ms=later
		game.foreman.animating=arrow
		game._process(0.0)
		check(game.floor_drawn_ms==later,"between two floor pictures nothing starts the wait again, arrow %s" % arrow)
		game.floor_drawn_ms=0
		game._process(0.0)
		check(game.floor_drawn_ms>0,"and a due picture is drawn, arrow %s" % arrow)
	game.foreman.animating=false
	game.running=false
	game.paced=false
	detail.reset()

func flat_floor() -> void:
	with_3d(false)
	detail.judge(20.0,60.0)
	check(detail.level==detail.FLAT_FROM and int(detail.step().gap)>0,"the drawn floors go straight to fewer floor pictures: they have no 3D edges or shadows")
	judge_often(detail.CALM,60.0)
	check(detail.level==0,"and straight back")

func pictures() -> void:
	game.paced=true
	detail.level=0
	check(detail.due(0,0) and not detail.due(99,100) and detail.due(100,100),"full detail: every picture, and ten a second at 12x and faster as before")
	detail.level=4
	check(not detail.due(49,0) and detail.due(50,0) and not detail.due(60,100),"step 4: at most 20 floor pictures a second")
	detail.level=5
	check(not detail.due(99,0) and detail.due(100,0),"step 5: at most ten")
	game.paced=false
	check(detail.due(0,0),"without a screen every picture is due, so tests see each one")
	detail.reset()

## What is really drawn: the 3D floor with its models, and the game's own _process with the real clock.
func the_real_floor() -> void:
	var floor_3d=game.floor_3d
	floor_3d.on=false
	floor_3d.set_on(true)
	floor_3d.load_some(INF)
	check(floor_3d.on and floor_3d.view!=null,"the 3D floor is loaded and shown")
	game.paced=true
	game.running=true
	game.speed=1
	detail.automatic=false
	var full: float=0.0
	for step in detail.STEPS.size():
		detail.move(step)
		game._process(0.0)
		if step==0: full=floor_3d.size.x
		var wanted: Dictionary=detail.STEPS[step]
		check((floor_3d.view.msaa_3d!=Viewport.MSAA_DISABLED)==wanted.edges,"step %d: the soft edges" % step)
		check(floor_3d.scene.sun.shadow_enabled==wanted.shadows,"step %d: the shadows" % step)
		check(is_equal_approx(floor_3d.size.x,full*wanted.size) and absf(floor_3d.view.size.x-full*wanted.size)<=1.0,"step %d: the size of the picture, %s of %s" % [step,floor_3d.view.size.x,full])
		check(is_equal_approx(floor_3d.size.x*floor_3d.scale.x,game.size.x),"step %d: it still fills the window" % step)
	# The people of the last step, with the arrow of the first shift: no picture between two, and one when it is due.
	game.foreman.animating=true
	for due in [false,true]:
		game.floor_drawn_ms=0 if due else Time.get_ticks_msec()+60000
		floor_3d.view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		game._process(0.0)
		check((floor_3d.view.render_target_update_mode==SubViewport.UPDATE_ONCE)==due,"step 5 with the arrow: a new 3D picture only when it is due, %s" % due)
	game.foreman.animating=false
	detail.automatic=true
	detail.reset()
	var until: int=Time.get_ticks_msec()+10000
	while detail.level==0 and Time.get_ticks_msec()<until:
		OS.delay_msec(70)
		game._process(0.0)
	check(detail.level==1 and floor_3d.view.msaa_3d==Viewport.MSAA_DISABLED,"a game that really runs slowly loses its soft edges by itself")
	game.running=false
	game.paced=false
	detail.reset()

## The same shift at every step of detail ends in the same state, with the 3D floor and the pace of a real window.
func same_shop() -> void:
	var results: Dictionary={}
	check(game.floor_3d.on,"played on the 3D floor, where every step differs")
	game.paced=true
	detail.automatic=false
	for step in detail.STEPS.size():
		restore(Large.workshop().s)
		game.speed=4
		game.accumulator=0.0
		detail.move(step)
		while game.model.s.minute<30:
			game.running=true
			game._process(game.SECONDS_PER_TICK/4.0)
		check(detail.level==step,"step %d for the whole time" % step)
		game.running=false
		results[JSON.stringify(game.model.s)]=true
	check(results.size()==1,"30 minutes at every step of detail give one and the same state: %d" % results.size())
	game.paced=false
	detail.set_automatic(true)
	game.floor_3d.set_on(false)

func setting() -> void:
	detail.level=2
	for locale in ["en","es"]:
		TranslationServer.set_locale(locale)
		game.shell.open_display_settings()
		await process_frame
		var note: Label=game.shell.find_child("DetailNow",true,false)
		check(note!=null and note.text==L.t(detail.words()),"%s: Settings says that the floor shows less now" % locale)
	check(L.t(detail.words())!=detail.words(),"in Spanish too")
	TranslationServer.set_locale("en")
	game.shell.change_setting("display","full_detail",true)
	check(not detail.automatic and detail.level==0,"Always full brings the detail back at once")
	game.paced=true
	game.running=true
	for picture in 200: detail.watch(picture*100)
	check(detail.level==0,"and keeps it however slow the game gets")
	game.running=false
	game.paced=false
	game.shell.open_display_settings()
	var restore: Array=game.shell.find_children("*","Button",true,false).filter(func(button): return button.text==L.t("Restore display defaults"))
	check(restore.size()==1,"Restore display defaults is on the page")
	restore[0].pressed.emit()
	check(detail.automatic,"it makes the detail automatic again")
	check(game.shell.find_child("DetailNow",true,false)==null,"full detail needs no note")

## Which part of a 3D picture of 50 people costs most, counted without a graphics card: surfaces (one drawing call each)
## and triangles, by kind of thing. The shadows draw everything that casts one a second time.
func most_expensive() -> void:
	var scene:=Scene.new()
	root.add_child(scene)
	scene.refresh(Large.workshop(),Callable())
	var kinds: Dictionary={}
	var shaded:=Vector2i.ZERO
	var all:=Vector2i.ZERO
	for node in scene.find_children("*","GeometryInstance3D",true,false):
		var many: MultiMesh=node.multimesh if node is MultiMeshInstance3D else null
		var mesh: Mesh=many.mesh if many!=null else node.mesh if node is MeshInstance3D else null
		if mesh==null: continue
		var cost:=Vector2i(mesh.get_surface_count(),mesh.get_faces().size()/3*(many.instance_count if many!=null else 1))
		var kind: String="building and surroundings"
		for key in scene.figures:
			if scene.figures[key].node.is_ancestor_of(node): kind=str(key).get_slice(":",0)
		kinds[kind]=kinds.get(kind,Vector2i.ZERO)+cost
		all+=cost
		if node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: shaded+=cost
	var order: Array=kinds.keys()
	order.sort_custom(func(a,b): return kinds[a].x>kinds[b].x)
	for kind in order: print("3D picture, %s: %d surfaces, %d triangles" % [kind,kinds[kind].x,kinds[kind].y])
	print("3D picture, all: %d surfaces, %d triangles; again for the shadows: %d, %d" % [all.x,all.y,shaded.x,shaded.y])
	check(order[0]=="crew" and kinds.crew.x*2>all.x,"the people are the most expensive part of a 3D picture, which is what docs/PERFORMANCE.md says")
	check(shaded.x>kinds.crew.x,"the shadows cost more calls than any one kind of thing, so they go before the size of the picture")
	scene.queue_free()
	await process_frame
