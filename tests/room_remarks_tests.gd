extends "res://tests/test_case.gd"
## #1945, ACC-6521: what the crew say of a room comes from counts of that room, seldom, and a press says from which.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Works=preload("res://game/sim/room_works.gd")
const Remarks=preload("res://game/sim/room_remarks.gd")
const Voices=preload("res://game/ui/room_voices.gd")
const Rooms=preload("res://game/sim/planner_rooms.gd")
const RealArt=preload("res://game/render/real_art.gd")
const Scene3D=preload("res://game/render/workshop_3d_scene.gd")
const Sites=preload("res://game/sim/site_market.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	counted_in_the_room()
	await on_the_floor()
	await said_while_it_is_true()
	if failures.is_empty(): print("PASS: ACC-6521 room remarks %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func said(model, room: Dictionary) -> Array: return Remarks.remarks(model,room).map(func(remark): return remark.id)

func values(model, room: Dictionary, id: String) -> Array:
	for remark in Remarks.remarks(model,room): if remark.id==id: return remark.values
	return []

## The numbers in here are counted by hand on the floor of 12 x 10 tiles, not by the code that is tested.
func counted_in_the_room() -> void:
	var model=Model.new()
	set_cash(model,60000)
	check(Placement.place(model,"r10",Vector2i(4,0),0,Vector2i(3,2)).begins_with("Placed"),"a maintenance bay stands")
	var room: Dictionary=model.s.site.rooms[0]
	var before: String=JSON.stringify(model.s)
	# light: the north wall of the building is 12 tiles long and has glass in tiles 0.5-2.5, 3.5-5.5, 6.5-8.5 and 9.5-11.5
	check(values(model,room,"light:like")==[2,6],"two windows of the building are seen from x 4 to 7, for 6 tiles: %s" % [Remarks.remarks(model,room)])
	check(JSON.stringify(model.s)==before,"asking changes nothing")
	room.bounds=[4,0,4,4]
	check(not said(model,room).any(func(id): return id.begins_with("light")),"two for 16 tiles: nobody speaks of light")
	model.s.site.windows=[[4,0,"north"]]
	check(Remarks.measure(model,room).windows==2,"a window of the builder takes the place of the one that was there")
	model.s.site.windows=[[4,0,"north"],[5,0,"north"],[6,0,"north"]]
	check(values(model,room,"light:like")==[3,16],"three are bright enough for 16 tiles")
	model.s.site.erase("windows")
	room.bounds=[4,1,3,2]
	check(values(model,room,"light:miss")==[0,6] and not "light:like" in said(model,room),"a room that touches no outer wall misses daylight")
	room.windows=[[4,1,"west"],[5,1,"north"]]
	check(values(model,room,"light:miss")==[0,6],"windows to the next room let none in")
	room.erase("windows")
	# a wall section on the floor is no outer wall, with or without a window
	model.s.site.mask=range(10).map(func(y): return "....####...." if y==0 else "............")
	model.s.site.structure=range(4,8).map(func(x): return {"tile":[x,0],"kind":"wall"})
	model.s.site.windows=[[5,1,"north"]]
	check(values(model,room,"light:miss")==[0,6],"nor does a window in a wall that stands on the floor")
	model.s.site.erase("structure")
	check("light:like" in said(model,room),"with the open air behind it, it does")
	for key in ["mask","windows"]: model.s.site.erase(key)
	room.bounds=[4,0,3,2]
	room.look={"floor":"vinyl"}
	check("look:like" in said(model,room),"chosen colours are liked")
	# space
	check(values(model,room,"space:like")==[6,6],"six free tiles are liked")
	var small: Dictionary=room.merged({"bounds":[4,0,1,1]},true)
	check(not said(model,small).any(func(id): return id.begins_with("space")),"one free tile is not praised for its space: %s" % [said(model,small)])
	var full: Dictionary=room.duplicate(true)
	var cell: Vector2i=model.cell_vec(model.s.stations[0].cell)
	full.bounds=[cell.x,cell.y,1,1]
	check(values(model,full,"space:miss")==[0,1] and not "space:like" in said(model,full),"a full room is tight")
	# noise: machines that stand are not loud, machines at work are
	check(not "noise:miss" in said(model,full) and not "noise:like" in said(model,full),"a machine that stands still makes no noise, and no quiet room")
	full.purpose="office"
	model.s.stations[0].busy=0
	model.s.workers[0].task="Processing"
	check(model.station_activity(0)=="Working" and values(model,full,"noise:miss")==[2,1],"one at work is loud in an office: %s" % [Remarks.remarks(model,full)])
	full.purpose="work"
	check(not "noise:miss" in said(model,full),"a work room bears one")
	var other: Vector2i=model.cell_vec(model.s.stations[1].cell)
	var kept: Array=model.s.stations[1].cell
	model.s.stations[1].cell=[cell.x+2,cell.y]
	model.s.stations[1].busy=1
	model.s.workers[1].task="Processing"
	check(model.station_activity(1)=="Working" and values(model,full,"noise:miss")==[2,2],"two are too loud there: %s, second machine from %s" % [Remarks.remarks(model,full),other])
	model.s.stations[1].cell=[cell.x+3,cell.y]
	check(not "noise:miss" in said(model,full),"one three tiles away is not heard")
	model.s.stations[1].cell=kept
	for index in 2:
		model.s.stations[index].busy=-1
		model.s.workers[index].task="Available"
	var placed: Array=model.s.stations
	model.s.stations=placed.slice(0,1)
	model.s.stations[0].cell=[7,8]
	check(not "noise:like" in said(model,full.merged({"bounds":[9,8,2,2]},true)),"a machine two tiles away is heard")
	check(values(model,full.merged({"bounds":[10,8,2,2]},true),"noise:like")==[2,0],"a corner without machines is quiet")
	# the walk: on an empty floor, along the tiles
	check(Remarks.measure(model,room).walk==-1 and not said(model,room).any(func(id): return id.begins_with("walk")),"without a break room nobody speaks of the walk")
	model.s.stations.clear()
	room.bounds=[0,0,1,1]
	var rest: Dictionary={"name":"Break","bounds":[11,9,1,1],"purpose":"break"}
	model.s.site.rooms.append(rest)
	check(values(model,room,"walk:miss")==[20,16],"11 tiles along and 9 down are a long way: %s" % [Remarks.remarks(model,room)])
	rest.bounds=[8,2,1,1] # both doors are below: 1 out, 8 along, 2 down, 1 in
	check(Remarks.measure(model,room).walk==12 and not said(model,room).any(func(id): return id.begins_with("walk")),"twelve steps are nothing to speak of: %d" % Remarks.measure(model,room).walk)
	rest.bounds=[3,1,1,1]
	check(values(model,room,"walk:like")==[6,6],"six are just around the corner")
	room.closed=true
	check(said(model,room).is_empty(),"nobody speaks of a closed room")
	# the pictures: the glass of the building gives way to a window of the builder
	check(Rooms.open_glass(12.0,[]).size()==4 and Rooms.open_glass(12.0,[4.5]).size()==3 and Rooms.open_glass(2.0,[]).is_empty(),"on the drawn floor")
	# the boards on the stretch without a window make room as well: in tiles of a stretch, notices with their shadow 0.28 to 1.28, tools 2.95 to 3.8
	for middle in [0.5,1.5,2.5,3.5]:
		for done in [0.0,4.0]:
			var pieces: Array=RealArt.back_pieces(done,true,[done+middle])
			check(pieces[0][1]==0.0 and pieces[-1][2]==RealArt.PERIOD and range(1,pieces.size()).all(func(index): return pieces[index][1]==pieces[index-1][2]),"the pieces make a whole stretch: "+str(pieces))
			for board in [[0.28,1.28],[2.95,3.8]]:
				if middle+0.34<=board[0] or middle-0.34>=board[1]: continue
				var gone: Array=pieces.map(func(piece): return [piece[0],piece[1]+(piece[3] if piece.size()>3 else 0.0),piece[2]+(piece[3] if piece.size()>3 else 0.0)]) # where in the picture
				check(not gone.any(func(piece): return piece[0]==RealArt.BLANK_WALL and piece[1]<board[1] and piece[2]>board[0]),"a window at %.1f has no board at its side: %s" % [done+middle,pieces])
			check(not pieces.any(func(piece): return piece[0]!=RealArt.BLANK_WALL and middle+0.34>RealArt.GLASS_FROM and middle-0.34<RealArt.GLASS_TO and piece[1]<RealArt.GLASS_TO and piece[2]>RealArt.CUTS[0]),"and no second window: "+str(pieces))
			check(pieces[0][0]==RealArt.BLANK_WALL or pieces.size()==1 or pieces[0][2]<=1.21,"nor its sill, which begins at 1.21: "+str(pieces))
	check(RealArt.back_pieces(4.0,true,[])==[[RealArt.BLANK_WALL,0.0,RealArt.PERIOD]],"without a window of the builder the boards hang there")
	check(RealArt.back_strip(0.0,true,[])=="back" and RealArt.back_strip(0.0,true,[2.0])==RealArt.BLANK_WALL and RealArt.back_strip(0.0,true,[3.5])=="back" and RealArt.back_strip(8.0,true,[10.0])==RealArt.BLANK_WALL,"on the realistic floor")
	for outer in [true,false]:
		var boxes: Array=Scene3D.pane_boxes(Vector2(3,0),true,outer,2.0)
		var frame: Array=boxes[0]
		var glass: Array=boxes[1]
		check(frame[0]=="builder_frame" and frame[2].x>glass[2].x and frame[2].y>glass[2].y and glass[2].z>frame[2].z,"in 3D the glass has a frame round it")
		check(frame[2].z>(0.3 if outer else 0.12),"and stands out of its wall")
		check(frame[1].y-frame[2].y*0.5>0.1 and frame[1].y+frame[2].y*0.5<(Scene3D.WALL_HEIGHT if outer else Scene3D.ROOM_HEIGHT),"and lies inside the height of the wall, also of a low one: %s" % [frame])

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func on_the_floor() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	game.set_process(false)
	set_cash(game.model,60000)
	var cell: Vector2i=game.model.cell_vec(game.model.s.workers[0].cell)
	check(Placement.place(game.model,"r10",cell,0,Vector2i(1,1)).begins_with("Placed"),"a room stands where somebody works")
	var voices=game.room_voices
	game.running=true
	voices.watch()
	check(voices.speaking.is_empty(),"nobody speaks as the shift opens")
	game.model.s.minute+=voices.GAP-1
	voices.watch()
	check(voices.speaking.is_empty(),"nor a minute too early")
	game.model.s.minute+=1
	voices.watch()
	check(not voices.speaking.is_empty() and voices.speaking.worker==0 and voices.speaking.remark.id=="light:miss","then the person in the room says what is missing: %s" % [voices.speaking])
	var before: String=JSON.stringify(game.model.s)
	game.queue_redraw()
	await settle()
	check(voices.plate.has_area() and Rect2(Vector2.ZERO,game.size).encloses(voices.plate),"it stands beside them: %s" % voices.plate)
	check(game.floor_signals.all_labels().any(func(line): return line.contains("I never see daylight in here.")),"a screen reader hears it")
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=voices.plate.get_center()
	game.floor_camera._gui_input(event)
	check(game.selected_worker==0 and game.status.text.contains("Windows to the outside: 0, for 1 tile.") and game.status.text.contains("put a window there"),"a press says where it comes from and what helps: "+game.status.text)
	check(JSON.stringify(game.model.s)==before,"and changes nothing")
	# limits
	var heard: Array=[[voices.speaking.room,voices.speaking.remark.id]]
	for hour in 12:
		voices.speaking={}
		game.model.s.minute+=1
		voices.watch()
		check(voices.speaking.is_empty(),"one sentence an hour at most")
		game.model.s.minute+=voices.GAP
		var day: int=int(game.model.calendar_snapshot().day)
		if day!=voices.day: break
		voices.watch()
		if not voices.speaking.is_empty(): heard.append([voices.speaking.room,voices.speaking.remark.id])
	check(heard.size()>1 and heard.all(func(one): return heard.count(one)==1),"nothing is said twice in a day: %s" % [heard])
	voices.speaking={"worker":0,"room":str(game.model.s.site.rooms[0].name),"remark":{"id":"space:like","like":true,"values":[1,1]},"at":Time.get_ticks_msec()-voices.SHOW_MS-1}
	voices.watch()
	check(voices.speaking.is_empty(),"and it goes away by itself")
	# the same in Room works, for the keyboard
	game.running=false
	game.set_build_mode(true)
	game.placement_tool.open_room_works(int(game.model.s.site_items[0].uid))
	await settle()
	var dialog: AcceptDialog=game.find_children("RoomWorksDialog","AcceptDialog",true,false)[0]
	var lines: String="\n".join(PackedStringArray(dialog.find_children("*","Label",true,false).map(func(label): return label.text)))
	check(lines.contains("What the crew say about this room") and lines.contains("I never see daylight in here.") and lines.contains("Windows to the outside: 0"),"Room works lists every remark with its cause: "+lines)
	L.select_locale("es")
	for id in Remarks.SAID:
		for part in Remarks.SAID[id]: check(part.is_empty() or L.raw(part)!=part,"in Spanish too: "+part)
	L.select_locale("en")
	game.queue_free()
	await settle()

## ACC-6529: a sentence stays as long as it takes to read, only while its speaker is in the room, and only where it can be seen.
func said_while_it_is_true() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.launch_business(1)
	game.shell.enter_session()
	game.set_process(false)
	set_cash(game.model,90000)
	Placement.ensure_site(game.model)
	game.model.s.site.rooms=[]
	var last: int=game.model.s.workers.size()-1
	var worker: Dictionary=game.model.s.workers[last]
	game.model.s.site.rooms.append({"name":"Hall","bounds":[int(worker.cell[0]),int(worker.cell[1]),1,1],"purpose":"work"})
	var voices=game.room_voices
	var home: Array=worker.cell.duplicate()
	var start:=func() -> void:
		voices.speaking={"worker":last,"room":"Hall","remark":{"id":"light:miss","like":false,"values":[0,1]},"at":Time.get_ticks_msec()}
		voices.told=[["Hall","light:miss"]]
	game.running=true
	voices.watch()
	# a fast clock
	start.call()
	game.speed=60.0
	game.model.s.minute+=voices.GAP*3
	voices.watch()
	check(not voices.speaking.is_empty() and voices.speaking.remark.id=="light:miss" and voices.told.size()==1,"three hours later on a fast clock the sentence still stands: %s" % [voices.speaking])
	voices.speaking.at-=voices.SHOW_MS+1
	# the time runs on
	game.advance_until=int(game.model.s.minute)+500
	for look in 2: voices.watch()
	check(voices.speaking.is_empty() and voices.told.size()==1,"nobody speaks while the time runs on")
	start.call()
	voices.watch()
	check(voices.speaking.is_empty() and voices.told.is_empty(),"and who was cut short was not heard")
	game.advance_until=-1
	# the speaker walks away, or the room closes
	start.call()
	worker.cell=[home[0]+1,home[1]]
	check(voices.heard().is_empty() and voices.explain().is_empty() and voices.told.is_empty(),"the sentence does not follow its speaker out of the room")
	worker.cell=home
	start.call()
	game.model.s.site.rooms[0].closed=true
	check(voices.heard().is_empty(),"it ends when the room closes")
	game.model.s.site.rooms[0].erase("closed")
	# clear of what lies over the floor
	start.call()
	game.open_floor_drawer("orders")
	game.queue_redraw()
	await settle(6)
	check(voices.plate.has_area() and not game.floor_painter.label_obstacles().any(func(cover): return cover.intersects(voices.plate)),"its plate is clear of cards and buttons: %s" % voices.plate)
	var feet: Vector2=voices.feet_of(last)
	game.floor_callouts.avoid=[Rect2(feet-Vector2(160,200),Vector2(320,220))]
	var beside: Rect2=voices.spot(last,voices.speaking.remark)
	check(not beside.intersects(game.floor_callouts.avoid[0]),"it goes beside a card that lies there: %s" % beside)
	game.floor_callouts.avoid=[Rect2(-2000,-2000,6000,6000)]
	voices.speaking={}
	voices.told.clear()
	game.model.s.minute+=voices.GAP
	voices.watch()
	check(voices.speaking.is_empty() and voices.told.is_empty(),"and where nothing could be read nobody speaks")
	# another site, with another crew, in the same minute
	game.launch_business(1)
	set_cash(game.model,90000)
	check(Sites.open_site(game.model,"canal").contains("Opened"),"a second site opens")
	check(Sites.current(game.model.s)=="hq","the first one still runs")
	Placement.ensure_site(game.model)
	var at_home: int=game.model.s.workers.size()-1 # one of the crew went to the new site
	worker=game.model.s.workers[at_home]
	game.model.s.site.rooms=[{"name":"Hall","bounds":[int(worker.cell[0]),int(worker.cell[1]),1,1],"purpose":"work"}]
	voices.watch()
	start.call()
	voices.speaking.worker=at_home
	check(at_home>0 and not voices.heard().is_empty() and game.floor_signals.all_labels().any(func(line): return line.contains(str(worker.name)+" in Hall")),"somebody speaks here: %s" % [game.model.s.site.get("rooms")])
	check(Sites.switch(game.model,"canal").contains("Now running"),"and runs")
	check(game.model.s.workers.size()<=at_home,"with a smaller crew: %d" % game.model.s.workers.size())
	game.floor_signals.all_labels()
	voices.draw()
	check(voices.speaking.is_empty() and not voices.click(Vector2.ZERO),"nobody is named who is not there")
	game.queue_free()
	await settle()
