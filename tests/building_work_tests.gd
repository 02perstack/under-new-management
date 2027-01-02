extends "res://tests/test_case.gd"
## #1943, ACC-6520: building work is shown in three stages while the clock runs, its tiles stay closed to new things,
## it can be run on to its end, the minutes are those of the quote, and reduced motion gives one still picture.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Works=preload("res://game/sim/room_works.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const Scene3D=preload("res://game/render/workshop_3d_scene.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")
const L=preload("res://game/ui/localization.gd")
const Sites=preload("res://game/sim/site_market.gd")

func run() -> void:
	stages_follow_the_plan()
	area_is_closed()
	nothing_beside_cancels_the_work()
	await on_the_floor()
	await a_cancelled_work_says_so()
	await each_work_is_named()
	await said_on_a_normal_clock()
	await things_arrive()
	await another_site_stands()
	await the_caption_is_whole()
	if failures.is_empty(): print("PASS: ACC-6520 building work %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func site(size: Vector2i=Vector2i.ZERO) -> Model:
	var model=Model.new()
	set_cash(model,60000)
	check(Placement.place(model,"r10",Vector2i(4,0),0,size).begins_with("Placed"),"a maintenance bay stands")
	return model

func uid(model) -> int: return int(model.s.site_items[0].uid)

## How high the walls of the room stand, and how many pieces the new walls have at which height.
func heights(model) -> Dictionary:
	var walls: Array=WallView.new().segments(model).filter(func(wall): return wall.kind=="room")
	return {"old":walls.filter(func(wall): return not wall.has("planned")).map(func(wall): return wall.get("rise",1.0)),"new":walls.filter(func(wall): return wall.has("planned")).map(func(wall): return wall.rise)}

func stages_follow_the_plan() -> void:
	var model=site()
	check(heights(model).new.is_empty() and heights(model).old.all(func(rise): return rise==1.0),"without works every wall stands")
	var offer: Dictionary=Works.quote(model,uid(model),"resize",[4,0,5,2])
	Works.start(model,uid(model),"resize",[4,0,5,2])
	var work: Dictionary=Works.works(model.s)[0]
	check(int(work.finish)-int(work.start)==int(offer.minutes),"the work takes the minutes of the quote")
	var seen: Array=[]
	while model.s.has(Works.KEY):
		var now: Dictionary=heights(model)
		var row: Array=[Works.stage(work,int(model.s.minute)),now.new.max()]
		if seen.is_empty() or seen.back()!=row: seen.append(row)
		if row[0]==1: check(now.old.size()>0 and now.old.all(func(rise): return rise==1.0),"the walls that stand stay: %s" % [now.old])
		model.tick()
	check(seen==[[0,0.0],[1,0.5],[2,1.0]],"new walls are marked, half up and up: %s" % [seen])
	check(int(model.s.minute)-int(work.start)==int(offer.minutes) and heights(model).new.is_empty(),"and stand as real walls at the minute of the quote")
	Works.start(model,uid(model),"demolish")
	work=Works.works(model.s)[0]
	seen=[]
	while model.s.has(Works.KEY):
		var high: float=heights(model).old.max()
		if seen.is_empty() or seen.back()!=high: seen.append(high)
		model.tick()
	check(seen==[1.0,0.5,0.0],"walls that go come down in stages: %s" % [seen])
	check(heights(model).old.is_empty(),"then the room is gone")
	# the pictures change nothing in the factory
	var one=site()
	Works.start(one,uid(one),"resize",[4,0,5,2])
	var twin=one.copy_model()
	for minute in 90:
		one.tick()
		WallView.new().segments(one)
		twin.tick()
	check(JSON.stringify(one.s)==JSON.stringify(twin.s),"looking changes nothing")
	# the 3D floor has the same heights
	var rooms: Array=Scene3D.walls(twin).filter(func(wall): return not wall[3])
	check(rooms.all(func(wall): return wall[6]==1.0),"all up in 3D")
	Works.start(twin,uid(twin),"demolish")
	for minute in int((Works.works(twin.s)[0].finish-Works.works(twin.s)[0].start)*0.5): twin.tick()
	check(Scene3D.walls(twin).filter(func(wall): return not wall[3]).all(func(wall): return wall[6]==0.5),"half down in 3D")

func area_is_closed() -> void:
	var model=site()
	var before: String=Placement.machine_blocker(model,Vector2i(7,0),0,Vector2i.ONE)
	Works.start(model,uid(model),"resize",[4,0,5,2])
	var said: String=Placement.machine_blocker(model,Vector2i(7,0),0,Vector2i.ONE)
	check(before.is_empty() and said.contains("Building work goes on there"),"no machine goes where a wall is being built: "+said)
	check(Placement.check(model,"s00",Vector2i(7,0)).contains("Building work goes on there"),"and no rack")
	check(not Placement.machine_blocker(model,Vector2i(5,0),0,Vector2i.ONE).contains("Building work goes on there"),"inside the room work goes on")
	check(not Placement.machine_preview(model,0,Vector2i(7,0)).error.is_empty(),"the preview of a machine says it before it is paid for")
	while model.s.has(Works.KEY): model.tick()
	check(model.s.site.rooms[0].bounds.map(func(part): return int(part))==[4,0,5,2],"so nothing is in the way in the end")
	check(Placement.machine_blocker(model,Vector2i(7,0),0,Vector2i.ONE).is_empty(),"then the floor is free again")
	Works.start(model,uid(model),"demolish")
	check(Placement.machine_blocker(model,Vector2i(5,0),0,Vector2i.ONE).contains("Building work goes on there"),"nothing goes into a room that comes down")

## ACC-6528: what is put down beside the works never cancels them, by no way in.
func nothing_beside_cancels_the_work() -> void:
	var model=site()
	Works.start(model,uid(model),"resize",[4,0,5,2])
	# the rack stands outside, the tile people pick from lies where the room will be
	var said: String=Placement.check(model,"s04",Vector2i(9,0),1)
	check(Placement.access_tile(Vector2i(9,0),Placement.footprint("s04",1),1)==Vector2i(8,0) and said.contains("Building work goes on there"),"a rack that is used from the new floor is refused: "+said)
	while model.s.has(Works.KEY): model.tick()
	check(model.s.site.rooms[0].bounds.map(func(part): return int(part))==[4,0,5,2],"and the room gets its size")
	# a whole floor from the library
	var bare=site()
	bare.s.stations.clear()
	Works.start(bare,uid(bare),"resize",[4,0,5,2])
	var plan: Dictionary={"version":1,"name":"Plan","stations":[{"kind":0,"cell":[7,0],"rotation":0}]}
	said=LayoutTools.apply_to(bare,plan)
	check(said.contains("Building work goes on there") and bare.s.stations.is_empty(),"a whole floor keeps off too: "+said)
	plan.stations[0].cell=[1,3]
	said=LayoutTools.apply_to(bare,plan)
	check(said.is_empty(),"and stands beside them: "+said)
	# belts that were pasted with a group
	check(Placement.belt_blocker(bare,[{"route":[[6,1],[7,1],[8,1],[9,1]]}]).contains("Building work goes on there"),"no belt is laid over them")
	check(Placement.belt_blocker(bare,[{"route":[[6,4],[7,4],[8,4]]}]).is_empty(),"one beside them is")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func start_game():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	set_cash(game.model,60000)
	return game

func on_the_floor() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=await start_game()
	Placement.place(game.model,"r10",Vector2i(4,0))
	game.refresh()
	game.building_show.arrivals.clear()
	Works.start(game.model,uid(game.model),"renovate","r04")
	var work: Dictionary=Works.works(game.model.s)[0]
	var key: int=game.floor_painter.backdrop_key()
	while Works.stage(work,int(game.model.s.minute))==0: game.model.tick()
	check(game.floor_painter.works_caption(work).contains("fitting out the room"),"the floor names the stage: "+game.floor_painter.works_caption(work))
	check(game.floor_painter.backdrop_key()==key,"a renovation leaves the walls")
	game.queue_redraw()
	await settle()
	game.set_build_mode(true)
	game.placement_tool.open_room_works(uid(game.model))
	await settle()
	var dialog: AcceptDialog=game.find_children("RoomWorksDialog","AcceptDialog",true,false)[0]
	var lines: String="\n".join(PackedStringArray(dialog.find_children("*","Label",true,false).map(func(label): return label.text)))
	check(lines.contains("Stage 2 of 3: fitting out the room"),"Room works names it too: "+lines)
	var run: Array=dialog.find_children("*","Button",true,false).filter(func(button): return button.text=="Run on until it is ready")
	check(run.size()==1 and run[0].focus_mode==Control.FOCUS_ALL,"with a button to run on, which the keyboard reaches")
	var cash_clock: int=int(work.finish)
	run[0].pressed.emit()
	check(game.running and game.advance_until==cash_clock and not game.build_mode,"it starts the clock at full speed")
	var frames: int=0
	while game.running and frames<400:
		frames+=1
		game._process(0.05)
	check(int(game.model.s.minute)<=cash_clock,"and never runs past the plan: %d of %d" % [game.model.s.minute,cash_clock])
	if int(game.model.s.minute)==cash_clock: check(not game.model.s.has(Works.KEY) and game.status.text.contains("The building work is ready"),"there it stops and says so: "+game.status.text)
	else: check(game.model.s.has(Works.KEY) and not game.status.text.is_empty(),"something else stopped the clock, and is named: "+game.status.text)
	check(game.advance_until==-1,"the clock is back in hand")
	for kind in Works.KINDS:
		check(Works.STAGES[kind].size()==3,"three stages for "+kind)
		for said in Works.STAGES[kind]:
			L.select_locale("es")
			check(L.t(said)!=said,"in Spanish too: "+said)
			L.select_locale("en")
	game.queue_free()
	await settle()

## The mark over a broken machine leaves the caption of the works whole, wherever the machine stands.
func the_caption_is_whole() -> void:
	var game=await start_game()
	Placement.place(game.model,"r10",Vector2i(4,0))
	Works.start(game.model,uid(game.model),"renovate","r04")
	var painter=game.floor_painter
	var station: Dictionary=game.model.s.stations[0]
	station.broken=true
	var mark: Dictionary={"scope":"machine","index":0,"id":"breakdown"}
	var size: int=13+painter.floor_text_extra()
	var caption:=Rect2(game.floor_camera.iso(Vector2(4,0))+Vector2(-30,-34)*game.zoom,Vector2(game.font.get_string_size(painter.works_caption(Works.works(game.model.s)[0]),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+12.0,size+8))
	var tried: int=0
	for y in 5:
		for x in game.model.site_width():
			station.cell=[x,y]
			if not game.floor_signals.icon_rect(mark).intersects(caption): continue
			tried+=1
			game.queue_redraw()
			await settle(2)
			check(painter.caption_rects.size()>0 and not painter.caption_rects.any(func(rect): return rect.intersects(game.floor_signals.icon_rect(mark))),"the caption keeps off the mark of a machine at %d, %d" % [x,y])
	check(tried>0,"a mark stood in the way")
	station.broken=false
	for column in [1400,1200,20]: # the room near an edge of the window
		game.floor_camera.centre_floor(Vector2i(4,0),Vector2(column,400))
		game.queue_redraw()
		await settle(2)
		var room: Vector2=game.floor_camera.iso(Vector2(4,0))
		var near: Array=painter.caption_rects.filter(func(rect): return absf(rect.size.x-caption.size.x)<1.0 and absf(rect.position.y-room.y)<120.0)
		check(near.size()==1 and near[0].position.x>=0.0 and near[0].end.x<=game.size.x,"at %s the caption is whole in the window %s: %s" % [room,game.size,near])
	game.set_build_mode(true)
	L.select_locale("es")
	game.placement_tool.open_room_works(uid(game.model))
	await settle()
	var lines: String="\n".join(PackedStringArray(game.find_children("RoomWorksDialog","AcceptDialog",true,false)[0].find_children("*","Label",true,false).map(func(label): return label.text)))
	check(lines.contains("Taller de mantenimiento · ") and not lines.contains("Maintenance bay"),"and Room works names the room in Spanish: "+lines)
	Placement.place(game.model,"r10",Vector2i(0,7))
	check(game.model.s.site_items.size()==2,"a second room stands")
	var began: String=Works.start(game.model,int(game.model.s.site_items[-1].uid),"renovate","r04")
	check(began.contains("Taller de mantenimiento") and not began.contains("Maintenance bay"),"so does the line that says the work has begun: "+began)
	L.select_locale("en")
	game.queue_free()
	await settle()

## Another site of the same business simply stands there.
func another_site_stands() -> void:
	var game=await start_game()
	game.launch_business(1)
	game.shell.enter_session()
	set_cash(game.model,90000)
	game.refresh()
	Sites.open_site(game.model,"canal")
	Sites.switch(game.model,"canal")
	game.refresh()
	check(Sites.current(game.model.s)=="canal","the business runs the other site")
	Sites.switch(game.model,"hq")
	game.refresh()
	check(game.model.s.stations.size()>0 and game.building_show.arrivals.is_empty(),"its machines stand, and do not arrive in crates")
	game.queue_free()
	await settle()

func a_cancelled_work_says_so() -> void:
	for locale in ["en","es"]:
		var game=await start_game()
		L.select_locale(locale)
		Placement.place(game.model,"r10",Vector2i(4,0))
		Works.start(game.model,uid(game.model),"resize",[4,0,5,2])
		# an old save may hold a rack whose tile in front lies on the new floor
		var works: Array=game.model.s[Works.KEY]
		game.model.s.erase(Works.KEY)
		Placement.place(game.model,"s04",Vector2i(9,0),1)
		check(Placement.succeeded(game.model),"a rack stands beside")
		game.model.s[Works.KEY]=works
		game.run_on_to_works(int(Works.works(game.model.s)[0].finish),uid(game.model))
		for frame in 400:
			if not game.running: break
			game._process(0.05)
			if not game.running and game.model.s.has(Works.KEY): game.run_on_to_works(int(Works.works(game.model.s)[0].finish),uid(game.model))
		check(not game.model.s.has(Works.KEY) and game.model.s.site.rooms[0].bounds.map(func(part): return int(part))==[4,0,3,2],"the work ends without the new walls")
		var want: Array=["was cancelled","is in the way"] if locale=="en" else ["Obra cancelada, redimensionado","estorba"]
		check(want.all(func(part): return game.status.text.contains(part)) and not game.status.text.contains(L.t("The building work is ready.")),"and the clock stops with the reason: "+game.status.text)
		L.select_locale("en")
		game.queue_free()
		await settle()

## Two rooms under works: what became of the one that was waited for is said, and what went wrong with the other.
func each_work_is_named() -> void:
	for waited_fails in [false,true]:
		var game=await start_game()
		Placement.place(game.model,"r10",Vector2i(4,0))
		Placement.place(game.model,"r10",Vector2i(0,7))
		check(game.model.s.site_items.size()==2,"two rooms stand")
		for item in game.model.s.site_items: Works.start(game.model,int(item.uid),"renovate","r04")
		var works: Array=Works.works(game.model.s)
		check(works.size()==2,"both are under works")
		if works.size()<2: return
		var waited: Dictionary=works[0]
		var other: Dictionary=works[1]
		other.finish=int(waited.finish)-10 # the clock stops in between, for what the cancelling changed
		for work in ([waited,other] if waited_fails else [other]): # a resize that runs off the site
			work.merge({"kind":"resize","to":[4,0,40,2],"delta":0,"credit":0},true)
		var names: Array=[waited.room,other.room]
		check(names[0]!=names[1],"with names of their own: "+str(names))
		var stops: Array=[]
		for frame in 400:
			if not game.running:
				if frame>0: stops.append([int(game.model.s.minute),game.status.text])
				if int(game.model.s.minute)>=int(waited.finish): break
				game.run_on_to_works(int(waited.finish),int(waited.uid))
			game._process(0.05)
		check(stops.any(func(stop): return stop[0]==int(other.finish) and stop[1].contains(names[1]+" was cancelled")),"the clock stops at the minute the other one is cancelled and says so: "+str(stops))
		check(stops.filter(func(stop): return stop[1].contains(names[1]+" was cancelled")).size()==1,"and says it once")
		var said: String=" ".join(PackedStringArray(stops.map(func(stop): return stop[1])))
		check(said.contains("The building work is ready")!=waited_fails,"what was waited for is ready or not: "+said)
		check(said.contains(names[1]+" was cancelled") and said.contains(names[0]+" was cancelled")==waited_fails,"and each cancelled work is named: "+said)
		check(game.model.get_meta("works_cancelled",[]).is_empty(),"and only once")
		game.queue_free()
		await settle()

## Who goes on with Run hears of a cancelled work too, and new work in the same room takes no word away.
func said_on_a_normal_clock() -> void:
	for way in ["run","after a stop","same room"]:
		var game=await start_game()
		Placement.place(game.model,"r10",Vector2i(4,0))
		Works.start(game.model,uid(game.model),"renovate","r04")
		var work: Dictionary=Works.works(game.model.s)[0]
		var room: String=work.room
		work.merge({"kind":"resize","to":[4,0,40,2],"delta":0,"credit":0},true)
		if way=="after a stop":
			game.run_on_to_works(int(work.finish),uid(game.model))
			game._process(0.05)
			game.toggle_run()
			check(not game.running and game.model.s.has(Works.KEY),"the player stops the clock first")
		if way=="same room": # cancelled while nobody could be told, as in a night
			game.model.s.minute=int(work.finish)
			Works.advance(game.model)
			Works.start(game.model,uid(game.model),"renovate","r04")
			check(game.model.s.has(Works.KEY),"new work in the same room")
			game.run_on_to_works(int(Works.works(game.model.s)[0].finish),uid(game.model))
		var said: Array=[]
		for frame in 1200:
			if not game.running:
				if frame>0: said.append(game.status.text)
				if not game.model.s.has(Works.KEY): break
				if way=="same room": game.run_on_to_works(int(Works.works(game.model.s)[0].finish),uid(game.model))
				else: game.toggle_run()
			game._process(0.25)
		check(said.filter(func(text): return text.contains(room+" was cancelled")).size()==1,"%s: the cancelled work is said once: %s" % [way,said])
		if way=="same room": check(said.back().contains("The building work is ready"),"and the new one is ready: "+str(said))
		game.queue_free()
		await settle()

func things_arrive() -> void:
	var game=await start_game()
	game.refresh()
	var show=game.building_show
	check(show.arrivals.is_empty(),"a floor that is opened stands")
	var at:=Vector2i(-1,-1)
	for y in game.model.site_height():
		for x in game.model.site_width():
			if at.x<0 and game.model.place(0,Vector2i(x,y),-1,0,true).is_empty(): at=Vector2i(x,y)
	game.set_build_mode(true)
	game.begin_build(0)
	game.activate_floor_tile(at)
	var station: Dictionary=game.model.s.stations[-1]
	check(game.model.cell_vec(station.cell)==at and show.arrivals.size()==1 and show.station_step(station)==0,"a bought machine arrives in a crate")
	game.queue_redraw()
	await settle()
	var key: int=game.floor_painter.paused_key()
	for each in show.arrivals: show.arrivals[each]=Time.get_ticks_msec()-show.STEP_MS
	check(show.station_step(station)==1 and game.floor_painter.paused_key()!=key,"which opens")
	for each in show.arrivals: show.arrivals[each]=Time.get_ticks_msec()-3*show.STEP_MS
	show.watch()
	check(show.station_step(station)==2 and show.arrivals.is_empty(),"and the machine stands")
	game.cancel_tool()
	# a move is no delivery, nor is its undo, nor what an undo brings back
	var last: int=game.model.s.stations.size()-1
	var aside:=Vector2i(-1,-1)
	for y in game.model.site_height():
		for x in game.model.site_width():
			if aside.x<0 and Vector2i(x,y)!=at and game.model.place(0,Vector2i(x,y),last,0,true).is_empty(): aside=Vector2i(x,y)
	var moved: String=game.model.place(0,aside,last)
	game.refresh()
	check(game.model.cell_vec(game.model.s.stations[last].cell)==aside and show.arrivals.is_empty(),"a machine that was moved is not delivered: "+moved)
	game.model.undo_layout()
	game.refresh()
	check(game.model.cell_vec(game.model.s.stations[last].cell)==at and show.arrivals.is_empty(),"nor one whose move was taken back")
	game.model.dismantle_station(last)
	game.refresh()
	game.model.undo_layout()
	game.refresh()
	check(game.model.s.stations.size()==last+1 and show.arrivals.is_empty(),"nor one that was sold and taken back")
	# a room rises
	var spot:=Vector2i(-1,-1)
	for y in game.model.site_height():
		for x in game.model.site_width():
			if spot.x<0 and Placement.check(game.model,"r10",Vector2i(x,y),0,Vector2i(2,2)).is_empty() and Works.contents(game.model,Rect2i(x,y,2,2)).values().all(func(found): return found.is_empty()): spot=Vector2i(x,y)
	var said: String=Placement.place(game.model,"r10",spot,0,Vector2i(2,2))
	check(said.begins_with("Placed"),"a room is bought at %s: %s" % [spot,said])
	game.refresh()
	show.watch()
	check(heights(game.model).old.max()==0.0,"a new room begins as lines")
	for each in show.arrivals: show.arrivals[each]=Time.get_ticks_msec()-show.STEP_MS
	show.watch()
	check(heights(game.model).old.max()==0.5,"and rises")
	# any press skips it
	show.skip()
	check(show.arrivals.is_empty() and heights(game.model).old.min()==1.0,"a press ends the show")
	check(not JSON.stringify(game.model.s).contains("rising"),"and nothing of it is in a save")
	# reduced motion: one still picture
	game.reduced_motion=true
	Placement.undo(game.model)
	game.refresh()
	Placement.place(game.model,"r10",spot,0,Vector2i(2,2))
	game.refresh()
	show.watch()
	check(show.arrivals.is_empty() and heights(game.model).old.min()==1.0,"with reduced motion everything stands at once")
	var room: int=int(game.model.s.site_items[-1].uid)
	Works.start(game.model,room,"demolish")
	var key_still: int=game.floor_painter.backdrop_key()
	var work: Dictionary=Works.works(game.model.s)[0]
	show.watch()
	while Works.stage(work,int(game.model.s.minute))<2: game.model.tick()
	check(heights(game.model).old.min()==1.0 and game.floor_painter.backdrop_key()==key_still,"and the walls do not change while the work goes on")
	check(game.floor_painter.works_caption(work).contains("sweeping up"),"the words still say how far it is")
	game.queue_free()
	await settle()
