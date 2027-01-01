extends "res://tests/test_case.gd"
## ACC-6522: no way of building, moving, pulling or taking away leaves a floor that cannot be saved, and no room loses its
## last way out unseen (#1935, #1936). The last part builds at random and looks at the save after every step.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Openings=preload("res://game/sim/wall_openings.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Warehouse=preload("res://game/sim/warehouse.gd")
const Works=preload("res://game/sim/room_works.gd")
const L=preload("res://game/ui/localization.gd")

const DOWN=0
const LEFT=1
const UP=2
const RIGHT=3

func run() -> void:
	L.install()
	a_room_built_against_the_door()
	a_wall_pulled_against_the_door()
	a_room_moved_with_its_door_to_a_wall()
	two_rooms_together()
	a_room_taken_away()
	a_rack_on_a_service_tile()
	a_wall_section()
	sealed_before()
	built_at_random()
	if failures.is_empty(): print("PASS: ACC-6522 a way out stays %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

## A bay of 3 x 2 tiles at 4,0 with one door, in its left wall at 4,0, and somebody inside.
func bay() -> Model:
	var model=Model.new()
	set_cash(model,60000)
	Placement.place(model,"r10",Vector2i(4,0))
	Openings.place(model,"door",Vector2i(4,0),LEFT)
	Openings.place(model,"door",Vector2i(5,1),DOWN)
	model.s.workers[0].cell=[5,0]
	check(model.s.site.rooms[0].doors==[[4,0,"west"]] and sound(model),"a bay with one door on the left: "+model.state_problem())
	return model

func sound(model) -> bool: return model.state_problem().is_empty() and Save.check_state(model.s)

func refused(model, said: String, label: String) -> void:
	check(said.contains("no way out of Maintenance"),label+" is refused and names the room: "+said)
	check(sound(model),label+" leaves a floor that can be saved: "+model.state_problem())

func uid_of(model, index: int) -> int: return int(model.s.site_items[index].uid)

func a_room_built_against_the_door() -> void:
	var model=bay()
	var cash: float=model.s.cash
	refused(model,Placement.place(model,"r12",Vector2i(2,0),0,Vector2i(2,2)),"a room against the only door")
	check(model.s.site.rooms.size()==1 and is_equal_approx(model.s.cash,cash),"nothing is built or paid")
	L.select_locale("es")
	check(Placement.check(model,"r12",Vector2i(2,0),0,Vector2i(2,2)).contains("sin salida"),"Spanish: "+Placement.check(model,"r12",Vector2i(2,0),0,Vector2i(2,2)))
	L.select_locale("en")
	check(Placement.place(model,"r12",Vector2i(2,0),0,Vector2i(1,2)).begins_with("Placed") and sound(model),"one tile further away it may stand")
	# With nobody inside, nobody could get in either.
	var empty=bay()
	empty.s.workers[0].cell=[0,4]
	refused(empty,Placement.place(empty,"r12",Vector2i(2,0),0,Vector2i(2,2)),"a room against the door of an empty one")

	var waiting=Model.new()
	set_cash(waiting,60000)
	check(Placement.place(waiting,"r10",Vector2i(7,0)).begins_with("Placed") and sound(waiting),"an empty new room behind a machine may stand")
	check(waiting.path_between(waiting.receiving_cell(),Vector2i(8,0)).is_empty(),"though nobody can walk in yet")
	Openings.place(waiting,"door",Vector2i(7,0),LEFT)
	check(Placement.succeeded(waiting) and not waiting.path_between(waiting.receiving_cell(),Vector2i(8,0)).is_empty(),"until it gets a door")

func a_wall_pulled_against_the_door() -> void:
	var model=bay()
	Placement.place(model,"r12",Vector2i(1,0),0,Vector2i(2,1))
	var uid: int=uid_of(model,1)
	refused(model,str(Works.quote(model,uid,"resize",[1,0,3,1]).error),"a wall pulled against the only door")
	# The works begin while the bay still has another door, which goes before they end.
	Openings.place(model,"door",Vector2i(6,1),RIGHT)
	check(Works.start(model,uid,"resize",[1,0,3,1]).begins_with("Started"),"with a second door the wall may go there")
	Openings.place(model,"door",Vector2i(6,1),RIGHT)
	check(Placement.succeeded(model),"that door is walled up during the works")
	var cash: float=model.s.cash
	for minute in 200:
		model.s.workers[0].cell=[5,0]
		model.s.workers[0].path=[]
		model.s.minute=int(model.s.minute)+1
		Works.advance(model)
	check(model.s.site.rooms[1].bounds==[1,0,2,1] and model.s.cash>cash,"the works are given up and paid back: "+str(model.s.events[0]))
	check(model.valid_layout(),"and the floor can be saved")
	# Its own wall pulled, so that its only door faces the other room.
	var own=Model.new()
	set_cash(own,60000)
	Placement.place(own,"r10",Vector2i(4,0))
	Openings.place(own,"door",Vector2i(4,0),LEFT)
	Openings.place(own,"door",Vector2i(5,1),DOWN)
	Placement.place(own,"r12",Vector2i(1,0),0,Vector2i(2,1))
	own.s.workers[0].cell=[5,0]
	refused(own,str(Works.quote(own,uid_of(own,0),"resize",[3,0,4,2]).error),"a room pulled with its only door against another")

func a_room_moved_with_its_door_to_a_wall() -> void:
	var model=bay()
	model.s.workers[0].cell=[0,4]
	Placement.place(model,"r12",Vector2i(0,0),0,Vector2i(2,2))
	var cash: float=model.s.cash
	refused(model,Placement.move(model,uid_of(model,0),Vector2i(2,0)),"a room moved with its only door against another")
	check(model.s.site.rooms[0].bounds==[4,0,3,2] and is_equal_approx(model.s.cash,cash),"it stays where it was, unpaid")

func two_rooms_together() -> void:
	var model=Model.new()
	set_cash(model,60000)
	Placement.place(model,"r10",Vector2i(4,0))
	Placement.place(model,"r12",Vector2i(7,0),0,Vector2i(1,2))
	Openings.place(model,"door",Vector2i(6,1),RIGHT)
	model.s.workers[0].cell=[5,0]
	Openings.place(model,"door",Vector2i(5,1),DOWN)
	check(Placement.succeeded(model) and sound(model),"the first room keeps a way out through the second")
	var second: Array=Openings.doors_of(model,model.s.site.rooms[1]).filter(func(door): return door!=[7,1,"west"])
	var cell:=Vector2i(int(second[0][0]),int(second[0][1]))
	var side: int=Placement.SERVICE.find(PlannerRooms.DOOR_DIRECTIONS[second[0][2]])
	var said: String=Openings.place(model,"door",cell,side)
	check(not Placement.succeeded(model) and said.contains("People need this way out") and said.contains("no way out of"),"the last door of both together stays: "+said)
	check(sound(model),"and the floor can be saved")
	model.s.workers[0].cell=[0,4]
	check(not Openings.offer(model,"door",cell,side).error.is_empty(),"also with nobody inside")

## A room without a door record opens its nearest free wall. Taking its neighbour away can turn that to a solid tile.
func a_room_taken_away() -> void:
	var model=Model.new()
	set_cash(model,60000)
	var rows: Array=[]
	for y in model.site_height(): rows.append(".".repeat(model.site_width()))
	rows[2]="....."+"#"+rows[2].substr(6)
	Placement.ensure_site(model)
	model.s.site.mask=rows
	Placement.place(model,"r12",Vector2i(5,2),0,Vector2i(2,1))
	check(model.s.site.get("rooms",[]).size()==1,"a room stands over a solid tile below")
	var said: String=Placement.place(model,"r10",Vector2i(4,0))
	check(said.begins_with("Placed"),"and another above it: "+said)
	model.s.workers[0].cell=[5,0]
	check(model.valid_layout(),"with a way out")
	var offer: Dictionary=Works.quote(model,uid_of(model,0),"demolish")
	refused(model,str(offer.error),"to demolish the room below")

## A wall section takes the floor in front of a door, or all the floor a small room has.
func a_wall_section() -> void:
	var model=bay()
	model.s.workers[0].cell=[0,4]
	refused(model,Placement.place(model,"y06",Vector2i(3,0),1),"a wall section in front of the only door of an empty room")
	var small=Model.new()
	set_cash(small,60000)
	Placement.place(small,"r12",Vector2i(5,4),0,Vector2i(2,1))
	check(small.s.site.rooms.size()==1,"a small room stands")
	Placement.place(small,"y06",Vector2i(5,4))
	check(not Placement.succeeded(small) and sound(small),"a wall section over its whole floor is refused")

## A floor that keeps its material on racks.
func stocked() -> Model:
	var model=Model.new()
	model.start_business(1)
	check(Warehouse.configure(model,{"intake_capacity":40,"transfer_minutes":4,"opening_locations":[-1,-1,-1],"locations":[{"name":"Rack A","cell":[5,8],"capacity":20}]}).is_empty(),"racks are ready")
	set_cash(model,60000)
	return model

func a_rack_on_a_service_tile() -> void:
	var model=stocked()
	var tried: int=0
	for id in Placement.SPECS:
		if Placement.effect_for(model.s,id)!="rack": continue
		for y in model.site_height():
			for x in model.site_width():
				for rotation in 4:
					var cell:=Vector2i(x,y)
					if Placement.access_tile(cell,Placement.dims_for(model,id,cell,rotation,Vector2i.ZERO),rotation)!=model.service_cell(0): continue
					tried+=1
					if Placement.check(model,id,cell,rotation).is_empty(): check(false,"a rack is offered on the tile of an operator: %s %s %d" % [id,cell,rotation])
	check(tried>0,"racks were tried in front of a machine")

## A game saved in time may hold a room that is shut already: it opens, and its room can be given a door.
func sealed_before() -> void:
	var model=bay()
	model.s.workers[0].cell=[0,4]
	model.s.site.rooms.append({"name":"Rest","bounds":[2,0,2,2],"capacity":2,"access":"qualified"})
	var loaded=Model.new()
	loaded.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(sound(loaded),"a game with a shut, empty room still opens")
	check(Placement.place(loaded,"r12",Vector2i(9,7),0,Vector2i(1,1)).begins_with("Placed"),"and building elsewhere goes on")
	Openings.place(loaded,"door",Vector2i(6,1),RIGHT)
	check(Placement.succeeded(loaded) and sound(loaded) and not loaded.path_between(loaded.receiving_cell(),Vector2i(5,0)).is_empty(),"and the room gets a door")

func built_at_random() -> void:
	var dice:=RandomNumberGenerator.new()
	var ids: Array=Placement.SPECS.keys().filter(func(id): return Placement.placeable(id))
	var zones: Array=ids.filter(func(id): return Placement.layer(id) in ["zone","wall"])
	var changes: int=0
	for seed in range(40,60):
		dice.seed=seed
		var model=stocked() if seed%2==1 else Model.new()
		set_cash(model,900000)
		for step in 120:
			var cell:=Vector2i(dice.randi_range(0,model.site_width()-1),dice.randi_range(0,model.site_height()-1))
			var turn: int=dice.randi_range(0,3)
			var items: Array=Placement.items(model.s)
			var uid: int=int(items[dice.randi_range(0,items.size()-1)].uid) if not items.is_empty() else -1
			var size:=Vector2i(dice.randi_range(1,4),dice.randi_range(1,3))
			var said: String=""
			match dice.randi_range(0,8):
				0,1: said="place "+Placement.place(model,zones[dice.randi_range(0,zones.size()-1)],cell,turn,size)
				2: said="place "+Placement.place(model,ids[dice.randi_range(0,ids.size()-1)],cell,turn)
				3: said="move "+Placement.move(model,uid,cell,turn)
				4: said="dismantle "+Placement.dismantle(model,uid)
				5: said="resize "+Works.start(model,uid,"resize",[cell.x,cell.y,size.x,size.y])
				6: said="demolish "+Works.start(model,uid,"demolish")
				7: said="opening "+Openings.place(model,"door",cell,Openings.turn_to_wall(model,cell,turn))
				8:
					var station: int=dice.randi_range(0,model.s.stations.size()-1)
					said="machine "+(model.place(int(model.s.stations[station].kind),cell,station,turn) if Placement.machine_blocker(model,cell,turn,Vector2i.ONE,station).is_empty() else "")
			if Placement.succeeded(model): changes+=1
			var open: Array=[]
			for index in model.s.workers.size():
				if dice.randi_range(0,3)==0: open.append(index)
			for index in open:
				var to:=Vector2i(dice.randi_range(0,model.site_width()-1),dice.randi_range(0,model.site_height()-1))
				if not model.path_between(model.receiving_cell(),to).is_empty() and not Placement.obstacles(model.s).has(to) and not Placement.station_tiles(model).has(to): model.s.workers[index].cell=[to.x,to.y]
			if step%10==9 and model.s.has(Works.KEY):
				model.s.minute=int(model.s.minute)+500
				for work in model.s[Works.KEY].duplicate(): Works.finish(model,work)
				if model.s[Works.KEY].is_empty(): model.s.erase(Works.KEY)
				said+=" and the works ended: "+str(model.s.events[0])
			var plan: String=str(PlannerRooms.parse(model.s.get("site",{}).merged({"width":model.site_width(),"height":model.site_height()})).get("error",""))
			if not model.valid_layout() or not plan.is_empty():
				check(false,"seed %d step %d at %s: the floor cannot be saved (%s) after: %s" % [seed,step,cell,plan,said])
				break
	check(changes>300,"the random builder changed something %d times" % changes)
