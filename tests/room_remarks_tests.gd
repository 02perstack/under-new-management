extends "res://tests/test_case.gd"
## #1945, ACC-6521: what the crew say of a room comes from counts of that room, seldom, and a press says from which.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Works=preload("res://game/sim/room_works.gd")
const Remarks=preload("res://game/sim/room_remarks.gd")
const Voices=preload("res://game/ui/room_voices.gd")
const SiteLook=preload("res://game/sim/site_look.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	counted_in_the_room()
	await on_the_floor()
	if failures.is_empty(): print("PASS: ACC-6521 room remarks %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func said(model, room: Dictionary) -> Array: return Remarks.remarks(model,room).map(func(remark): return remark.id)

func counted_in_the_room() -> void:
	var model=Model.new()
	set_cash(model,60000)
	check(Placement.place(model,"r10",Vector2i(4,0),0,Vector2i(3,2)).begins_with("Placed"),"a maintenance bay stands")
	var room: Dictionary=model.s.site.rooms[0]
	var before: String=JSON.stringify(model.s)
	var m: Dictionary=Remarks.measure(model,room)
	check(m.tiles==6 and m.windows==0 and m.free<=6,"tiles, windows and free floor are counted: %s" % [m])
	check("light:miss" in said(model,room) and not "light:like" in said(model,room),"no window is missed")
	check(JSON.stringify(model.s)==before,"asking changes nothing")
	room.windows=[[4,1,"south"]]
	check("light:like" in said(model,room) and not "light:miss" in said(model,room),"one window for six tiles is liked")
	room.bounds=[4,0,4,3]
	check(not said(model,room).any(func(id): return id.begins_with("light")),"in between nobody speaks of light")
	room.bounds=[4,0,3,2]
	room.look={"floor":"vinyl"}
	check("look:like" in said(model,room),"chosen colours are liked")
	# space
	var full: Dictionary=room.duplicate(true)
	var cell: Vector2i=model.cell_vec(model.s.stations[0].cell)
	full.bounds=[cell.x,cell.y,1,1]
	check("space:miss" in said(model,full) and not "space:like" in said(model,full),"a full room is tight")
	# noise: machines that stand are not loud, machines at work are
	check(not "noise:miss" in said(model,full) and not "noise:like" in said(model,full),"a machine that stands still makes no noise, and no quiet room")
	full.purpose="office"
	model.s.stations[0].busy=0
	model.s.workers[0].task="Processing"
	check(model.station_activity(0)=="Working" and "noise:miss" in said(model,full),"one at work is loud in an office: %s" % [said(model,full)])
	full.purpose="work"
	check(("noise:miss" in said(model,full))==(Remarks.measure(model,full).working>=Remarks.LOUD_AT),"a work room bears one")
	model.s.stations[0].busy=-1
	model.s.workers[0].task="Available"
	# the walk
	check(Remarks.measure(model,room).walk==-1 and not said(model,room).any(func(id): return id.begins_with("walk")),"without a break room nobody speaks of the walk")
	for y in model.site_height():
		for x in model.site_width(): if model.s.site.rooms.size()==1: Placement.place(model,"r00",Vector2i(x,y),0,Vector2i(2,2))
	check(model.s.site.rooms.size()==2,"a break room stands: "+Placement.place(model,"r00",Vector2i(0,0),0,Vector2i(2,2)))
	var steps: int=Remarks.measure(model,room).walk
	check(steps>0 and ("walk:like" in said(model,room))==(steps<=Remarks.SHORT_WALK) and ("walk:miss" in said(model,room))==(steps>=Remarks.LONG_WALK),"then the steps are counted: %d" % steps)
	room.closed=true
	check(said(model,room).is_empty(),"nobody speaks of a closed room")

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
	check(game.selected_worker==0 and game.status.text.contains("Windows in this room: 0, for 1 tile.") and game.status.text.contains("Put in a window"),"a press says where it comes from and what helps: "+game.status.text)
	check(JSON.stringify(game.model.s)==before,"and changes nothing")
	# limits
	var heard: Array=[voices.speaking.remark.id]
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
	check(heard.all(func(one): return heard.count(one)==1),"nothing is said twice in a day: %s" % [heard])
	voices.speaking={"worker":0,"room":"","remark":{"id":"space:like","like":true,"values":[1,1]},"at":Time.get_ticks_msec()-voices.SHOW_MS-1}
	voices.watch()
	check(voices.speaking.is_empty(),"and it goes away by itself")
	# the same in Room works, for the keyboard
	game.running=false
	game.set_build_mode(true)
	game.placement_tool.open_room_works(int(game.model.s.site_items[0].uid))
	await settle()
	var dialog: AcceptDialog=game.find_children("RoomWorksDialog","AcceptDialog",true,false)[0]
	var lines: String="\n".join(PackedStringArray(dialog.find_children("*","Label",true,false).map(func(label): return label.text)))
	check(lines.contains("What the crew say about this room") and lines.contains("I never see daylight in here.") and lines.contains("Windows in this room: 0"),"Room works lists every remark with its cause: "+lines)
	L.select_locale("es")
	for id in Remarks.SAID:
		for part in Remarks.SAID[id]: check(part.is_empty() or L.raw(part)!=part,"in Spanish too: "+part)
	L.select_locale("en")
	game.queue_free()
	await settle()
