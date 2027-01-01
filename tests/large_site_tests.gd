extends "res://tests/test_case.gd"
## #1695: a site of 500 people (large_site.gd). Its minutes cost about as much for each person as those of the largest
## sample, the shorter ways to the same answer give the same answer, and neither the speed nor a slow picture changes
## what happens in the shop. It counts work instead of milliseconds, so a busy computer cannot fail it.
const Large=preload("res://tests/large_site.gd")
const Model=preload("res://game/sim/simulation.gd")
const IdleDuties=preload("res://game/sim/idle_duties.gd")
const Zones=preload("res://game/sim/planner_zones.gd")

class Counted extends "res://game/sim/simulation.gd":
	var calls: int=0
	func service_cell(index: int) -> Vector2i:
		calls+=1
		return super(index)
	func station_cells(station: Dictionary) -> Array[Vector2i]:
		calls+=1
		return super(station)
	func floor_has(cell: Vector2i) -> bool:
		calls+=1
		return super(cell)

func run() -> void:
	var large=Large.build()
	check(large.s.workers.size()==500 and large.s.stations.size()==220 and large.s.jobs.size()==170,"the test site has 500 people, 220 stations and 170 orders")
	for name in ["workers","stations"]:
		check(large.s[name].all(func(row): return large.floor_has(large.cell_vec(row.cell))),"everything on it stands on its floor: "+name)
	work_per_person()
	for minute in 12: large.tick()
	same_routes(large)
	same_duties(large)
	await every_speed()
	if failures.is_empty(): print("PASS: large site %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

## Lookups of tiles and machines, per person and minute.
func work_per_person() -> void:
	var share: Array=[]
	for state in [Large.workshop().s,Large.build().s]:
		var model=Counted.new()
		model.s=state
		for minute in 40: model.tick()
		share.append(float(model.calls)/state.workers.size()/40.0)
	print("Lookups per person and minute: %.1f with 50 people, %.1f with 500" % share)
	check(share[1]<share[0]*1.5,"ten times the people is about ten times the work, not a hundred times: %.1f and %.1f lookups a person" % share)

## A plain search from tile to tile, as the rules read: the first tile that reaches another keeps it.
func plain_search(model, start: Vector2i, restrictions: Dictionary) -> Dictionary:
	var previous: Dictionary={start:start}
	var queue: Array=[start]
	while not queue.is_empty():
		var here: Vector2i=queue.pop_front()
		for step in Model.STEPS:
			var next: Vector2i=here+step
			if previous.has(next) or restrictions.has(next) or model.blocked(next) or not model.walking_step_allowed(here,next): continue
			previous[next]=here
			queue.append(next)
	return previous

func same_routes(large) -> void:
	var small=Large.workshop()
	# No sample has one-way aisles or a floor with a missing corner, so both are added here.
	small.s.site.aisle_rules=[]
	for x in range(2,22,3): small.s.site.aisle_rules.append({"tile":[x,11],"direction":["east","north","west","south"][x%4],"width":1})
	small.s.site.mask=range(24).map(func(y): return ".".repeat(24) if y<20 else ".".repeat(18)+"#".repeat(6))
	for row in [[large,2,{Vector2i(30,12):true}],[small,5,{Vector2i(8,11):true}]]:
		var model=row[0]
		var context: Dictionary=model.path_context(Vector2i(-1,-1),row[2])
		var width: int=model.site_width()
		var different: int=0
		var reached: int=0
		for index in row[1]:
			var start: Vector2i=model.cell_vec(model.s.workers[index*9].cell)
			var plain: Dictionary=plain_search(model,start,row[2])
			var found: PackedInt32Array=model.search_from(context,start,Vector2i(-1,-1))
			for y in model.site_height(): for x in width:
				var from: Vector2i=plain.get(Vector2i(x,y),Vector2i(-1,-1))
				different+=int(found[y*width+x]!=(from.y*width+from.x if from.x>=0 else -1))
			reached+=plain.size()
		check(reached>400 and different==0,"%d x %d tiles: every tile is reached from the same neighbour as in a plain search (%d of %d differ)" % [width,model.site_height(),different,reached])

## The duty each person would choose now, against a reading of every machine and every room tile.
func same_duties(model) -> void:
	var area: Dictionary=model.path_context()
	area.room_tiles=model.PlannerRooms.parse(model.s.site).tiles
	IdleDuties.survey(model,area)
	var compared: int=0
	var different: int=0
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		IdleDuties.unclaim(area,index)
		var start: Vector2i=model.cell_vec(worker.cell)
		var taken: Dictionary={}
		for other in model.s.workers.size() if index%10==0 else 0:
			var peer: Dictionary=model.s.workers[other]
			if other!=index and str(peer.get("duty",{}).get("kind",""))!="": taken[model.cell_vec(peer.duty.route.back() if peer.duty.has("route") else IdleDuties.shown_cell(peer))]=true
		if index%10==0: # every tenth person, so the plain reading stays short
			var known: Array=area.taken.keys()
			different+=int(known.size()!=taken.size() or not known.all(func(cell): return taken.has(cell)))
			for kind in IdleDuties.KINDS:
				compared+=1
				different+=int(IdleDuties.target_for(model,worker,index,3,kind,area)!=plain_target(model,worker,index,3,kind,area.room_tiles,taken))
		IdleDuties.claim(area,worker,index)
	check(compared==200 and different==0,"%d of %d duty choices differ from a reading of the whole site" % [different,compared])

func plain_target(model, worker: Dictionary, index: int, count: int, kind: String, room_tiles: Dictionary, taken: Dictionary) -> Dictionary:
	var start: Vector2i=model.cell_vec(worker.cell)
	var gap=func(cell: Vector2i) -> int: return absi(cell.x-start.x)+absi(cell.y-start.y)
	var free=func(cell: Vector2i) -> bool: return not taken.has(cell) and not model.blocked(cell)
	if kind=="Tidying stores": return {"cell":model.receiving_cell()} if gap.call(model.receiving_cell())<=IdleDuties.REACH and free.call(model.receiving_cell()) else {}
	if kind=="Informal break":
		for cell in room_tiles: if room_tiles[cell].get("purpose","work")=="break" and gap.call(cell)<=IdleDuties.BREAK_REACH and free.call(cell): return {"cell":cell}
		return {}
	var options: Array=[]
	for at in model.s.stations.size():
		var station: Dictionary=model.s.stations[at]
		var cell: Vector2i=model.service_cell(at)
		if (kind=="Calibrating" and station.kind not in worker.skills) or gap.call(cell)>IdleDuties.REACH or not free.call(cell) or not model.station_open_for_work(station): continue
		options.append([gap.call(cell),at,cell])
	if options.is_empty(): return {}
	options.sort()
	var chosen: Array=options[(index+count)%mini(3,options.size())]
	return {"cell":chosen[2],"station":chosen[1],"gap":chosen[0]}

const MINUTES=16
## The same minutes with pictures as fast as they come and with a slow picture: each speed ends in the same state.
func every_speed() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.enter_session()
	var plain=Large.build()
	for minute in MINUTES: plain.tick()
	var wanted: String=JSON.stringify(plain.s)
	for speed in game.hud.SPEEDS:
		for paced in [false,true]:
			game.restore_save_data({"current":Large.build().s,"ghost":null,"opening_shift":{},"guide_progress":{}})
			game.paced=paced
			game.speed=speed
			game.accumulator=0.0
			var pictures: int=0
			while game.model.s.minute<MINUTES and pictures<4000:
				pictures+=1
				game.running=true
				game._process(minf(game.SECONDS_PER_TICK/speed,0.05))
			game.running=false
			check(game.model.s.minute==MINUTES and JSON.stringify(game.model.s)==wanted,"%dx with frame pacing %s ends in the same state after %d minutes" % [speed,paced,MINUTES])
	# At 1x the clock follows real time however few pictures there are.
	game.speed=1
	for pictures in [60,20,5]:
		game.restore_save_data({"current":Large.workshop().s,"ghost":null,"opening_shift":{},"guide_progress":{}})
		game.accumulator=0.0
		for picture in pictures*6:
			game.running=true
			game._process(1.0/pictures)
		check(absi(game.model.s.minute-20)<=1,"six seconds at 1x are 20 minutes with %d pictures a second: %d" % [pictures,game.model.s.minute])
	game.running=false
	game.queue_free()
	await process_frame
