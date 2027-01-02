extends RefCounted
## Saves with a second site from before each site had its own vehicles, dock doors, floor markings, preparation, promised weeks and
## installations. Those records were shared and stood with the site in view, so the other site named vehicles that it no longer had and
## could not be entered. migrate() gives each part to the site that it belongs to, once: afterwards `sites.apart` is true.
## Footsteps stay with the site in view: they name nothing, and nobody can tell them apart.
const Sites=preload("res://game/sim/site_market.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Week=preload("res://game/sim/week_promises.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
## [state key, its list, what the event log says when a record is made]
const RECORDS=[[Prep.KEY,"failures","The crew named "],[Prep.KEY,"signals","A stop signal is agreed."],[Prep.KEY,"repeats","Two people said the plan back"],
	[Prep.KEY,"spare","A second plan is ready."],[Week.KEY,"weeks","people promised their work for the next"],[Capital.KEY,"projects",""]]
const LINES=["walkways","lanes","crossings"]


class Floor extends RefCounted: ## what Placement.refresh_marks reads of a model
	var s: Dictionary


static func migrate(state: Dictionary) -> void:
	if not state.get(Sites.KEY) is Dictionary or state[Sites.KEY].has("apart"): return
	var jobs=state.get("jobs")
	if not jobs is Array or not jobs.all(func(job): return job is Dictionary): return
	if not Sites.valid_state(state) or not Vehicles.valid_state(state) or not Placement.valid(state): return # the save is refused anyway
	var section: Dictionary=state[Sites.KEY]
	var floors: Dictionary={Sites.current(state):state}
	for id in section.parked: floors[id]=section.parked[id].floor
	var shared=func(key: String) -> bool: return state.has(key) and not section.parked.values().any(func(site): return site.floor.has(key))
	if shared.call("fleet"): split_fleet(state,floors)
	for key in [Prep.KEY,Week.KEY,Capital.KEY]: if shared.call(key): split_records(state,floors,key)
	section.apart=true


## The building the business began in; what no placed item names came with its scenario.
static func first(state: Dictionary, floors: Dictionary) -> String:
	return Sites.HOME if floors.has(Sites.HOME) else Sites.current(state)


## The site with a placed item of this kind that carries this name, or "".
static func placed_at(floors: Dictionary, effect: String, link: String) -> String:
	for id in floors:
		if Placement.items(floors[id]).any(func(item): return item.effect==effect and str(item.get("link",""))==link): return id
	return ""


static func painted(floor: Dictionary) -> Array:
	return Placement.items(floor).filter(func(item): return item.effect in ["walkway","lane"])


static func split_fleet(state: Dictionary, floors: Dictionary) -> void:
	var fleet: Dictionary=state.fleet
	var here: String=Sites.current(state)
	var home: String=first(state,floors)
	var unit_at: Array=fleet.units.map(func(unit): return placed_at(floors,"unit",str(unit.name)))
	for id in floors:
		for entry in floors[id].get("equipment",{}).get("units",[]):
			if int(entry.fleet) in range(unit_at.size()) and unit_at[int(entry.fleet)]=="": unit_at[int(entry.fleet)]=id
	unit_at=unit_at.map(func(id): return id if id!="" else home)
	var dock_at: Array=fleet.docks.map(func(dock):
		var id: String=placed_at(floors,"dock",str(dock.name))
		return id if id!="" else home)
	var truck_at: Array=fleet.trucks.map(func(truck): return dock_at[int(truck.door)] if int(truck.door)>=0 else home)
	var move_at: Array=fleet.moves.map(func(move):
		if int(move.truck)>=0: return truck_at[int(move.truck)]
		for end in [move.from,move.to]: if end.kind=="door": return dock_at[int(end.index)]
		if move.has("job"): return str(state.jobs[int(move.job)].get("site",here))
		return unit_at[int(move.unit)] if int(move.unit)>=0 else here)
	var marked: bool=floors.keys().any(func(id): return id!=here and (floors[id].get("site_base",{}).has("marks") or not painted(floors[id]).is_empty()))
	if not marked and (unit_at+dock_at+truck_at+move_at).all(func(id): return id==here): return
	var lines: Dictionary=first_lines(fleet,floors,home)
	state.erase("fleet")
	for id in floors:
		var floor: Dictionary=floors[id]
		var units: Array=range(unit_at.size()).filter(func(at): return unit_at[at]==id)
		var docks: Array=range(dock_at.size()).filter(func(at): return dock_at[at]==id)
		var trucks: Array=range(truck_at.size()).filter(func(at): return truck_at[at]==id)
		var own: Dictionary=fleet.duplicate(true)
		own.units=park(units.map(func(at): return own.units[at]))
		own.docks=docks.map(func(at): return own.docks[at])
		for dock in own.docks: if str(dock.occupant).begins_with("truck:"): dock.occupant="truck:%d" % trucks.find(int(str(dock.occupant).trim_prefix("truck:")))
		own.trucks=trucks.map(func(at): return own.trucks[at])
		for at in own.trucks.size(): own.trucks[at].merge({"id":at,"door":docks.find(int(own.trucks[at].door))},true)
		own.moves=range(move_at.size()).filter(func(at): return move_at[at]==id).map(func(at): return own.moves[at])
		for move in own.moves:
			if move.status!="Done": # the driver may belong to the other crew: the load is fetched again from where it stood
				move.status="Queued"
				for field in ["picked","note"]: move.erase(field)
			move.unit=units.find(int(move.unit)) if move.status=="Done" else -1
			move.truck=trucks.find(int(move.truck))
			for end in [move.from,move.to]: if end.kind=="door": end.index=docks.find(int(end.index))
		for key in LINES: own[key]=lines[key].duplicate(true) if id==home else []
		if units.is_empty() or id!=home: own.placed=true
		for entry in floor.get("equipment",{}).get("units",[]): entry.fleet=units.find(int(entry.fleet))
		for worker in floor.workers: if worker.get("task")==Vehicles.DUTY and not worker.has("crane"): worker.task="Available"
		var names: Array=own.docks.map(func(dock): return str(dock.name))
		for item in Placement.items(floor):
			if item.effect in ["leveller","carrier"] and str(item.get("link","")) not in names: # it stood at a door of the other building
				item.effect="none"
				item.erase("link")
		if floor.has("site_base"):
			floor.site_base.erase("marks")
			if floor.site_base.is_empty(): floor.erase("site_base")
		floor.fleet=own
		for move in own.moves.duplicate():
			if Vehicles.valid_endpoint(floor,move.from) and Vehicles.valid_endpoint(floor,move.to): continue
			own.moves.erase(move) # it was asked for at a machine that this site does not have
			if move.has("job") and move.status!="Done": state.jobs[int(move.job)].erase("vehicle")
		var model:=Floor.new()
		model.s=floor
		Placement.refresh_marks(model)
		if (own.units+own.docks+own.trucks+own.moves+own.walkways+own.lanes).is_empty() and painted(floor).is_empty(): floor.erase("fleet")


## The lines of the scenario. Painting wrote down the lines that were there, and with a shared record those of the other site too.
static func first_lines(fleet: Dictionary, floors: Dictionary, home: String) -> Dictionary:
	if fleet.get("placed",false): return {"walkways":[],"lanes":[],"crossings":[]}
	var found: Dictionary=fleet
	for id in floors:
		if floors[id].get("site_base",{}).has("marks") and (is_same(found,fleet) or id==home): found=floors[id].site_base.marks
	var others: Dictionary={}
	for id in floors: if id!=home: for item in painted(floors[id]): for cell in Placement.item_cells(item): others[cell]=true
	var lines: Dictionary={}
	for key in LINES: lines[key]=found[key].filter(func(tile): return not others.has(Vector2i(int(tile[0]),int(tile[1]))))
	return lines


## Idle and at home, each on a tile of its own.
static func park(units: Array) -> Array:
	var taken: Array=[]
	for unit in units:
		var tiles: Array=[unit.get("home",unit.cell),unit.cell]+range(Placement.MAX_SITE).map(func(at): return [at,0])
		unit.cell=tiles.filter(func(tile): return tile not in taken)[0].duplicate()
		taken.append(unit.cell)
		unit.merge({"operator":-1,"move":-1,"progress":0},true)
		for field in ["duty","parking","note"]: unit.erase(field)
	return units


static func split_records(state: Dictionary, floors: Dictionary, key: String) -> void:
	for row in RECORDS.filter(func(each): return each[0]==key):
		var list=state[key].get(row[1],[])
		for record in [list] if list is Dictionary else list.duplicate():
			if record.is_empty(): continue
			var id: String=made_at(state,floors,row,record)
			if id==Sites.current(state): continue
			var floor: Dictionary=floors[id]
			var book: Dictionary=floor.get(key,{"projects":[],"next":state[key].next} if key==Capital.KEY else {}).duplicate(true)
			if list is Dictionary: book[row[1]]=record
			else: book.get_or_add(row[1],[]).append(record)
			if not fits(state,floor,key,book): continue # it names somebody who is not there
			floor[key]=book
			if list is Dictionary: state[key].erase(row[1])
			else: list.erase(record)
	if state[key].keys().all(func(field): return field=="next" or state[key][field].is_empty()): state.erase(key)


static func fits(state: Dictionary, floor: Dictionary, key: String, book: Dictionary) -> bool:
	var there: Dictionary=state.duplicate()
	there.merge({"workers":floor.workers,"stations":floor.stations,key:book},true)
	return {Prep.KEY:Prep,Week.KEY:Week,Capital.KEY:Capital}[key].valid_state(there)


## The site that was in view when a record was made: the only one open then, the one with the owner of a project, or what the event log says.
static func made_at(state: Dictionary, floors: Dictionary, row: Array, record: Dictionary) -> String:
	var from: int=int(record.get("minute",record.get("planned_at",-1)))
	var until: int=from
	var only_shift: bool=from<0 # a week and a second plan know no minute
	if only_shift:
		var span: Array=minutes_of(state,int(record.days[0].shift if record.has("days") else record.from))
		from=span[0]
		until=span[1]
	var there: Array=floors.keys().filter(func(id): return int(Sites.record(state,id).opened)<=until)
	if there.size()==1: return there[0]
	if record.has("owner"):
		var with_owner: Array=there.filter(func(id): return floors[id].workers.any(func(worker): return str(worker.name)==record.owner))
		if with_owner.size()==1: return with_owner[0]
	var names: Dictionary={}
	for id in floors: names["Switched to %s." % Sites.record(state,id).name]=id
	var log: Array=state.get("event_history",[])
	var switches: Array=log.filter(func(event): return names.has(event.text))
	var view: String=Sites.current(state)
	if not switches.is_empty(): # before the first switch in the log it was another site
		var before: Array=floors.keys().filter(func(id): return id!=names[switches[0].text])
		view=Sites.HOME if Sites.HOME in before else before[0]
	var then: String=view
	for event in log:
		view=names.get(event.text,view)
		if row[2]!="" and int(event.minute)>=from and int(event.minute)<=until and event.text.contains(row[2]): return view
		if int(event.minute)<=from: then=view
	return Sites.current(state) if only_shift else then


## The first and the last minute in which a shift can have been. A night or a sandbox makes shifts of any length, so only what is written
## down counts: the minute at which a shift began, from the log or for the one that runs. Without it the span reaches to the next one known.
static func minutes_of(state: Dictionary, shift: int) -> Array:
	var starts: Dictionary={1:0,int(state.business.shift):int(state.business.get("shift_start",0))}
	for event in state.get("event_history",[]):
		if event.text.begins_with("Shift ") and event.text.get_slice(" ",2).trim_suffix(".") in ["starts","started"]: starts[int(event.text.get_slice(" ",1))]=int(event.minute)
	var from: int=0
	var until: int=int(state.minute)
	for known in starts:
		if known<=shift: from=maxi(from,starts[known])
		else: until=mini(until,starts[known]-1)
	return [from,until]
