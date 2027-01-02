extends RefCounted
## Design challenges for the site designer: a hall, a crew and orders that stay as they are, and a floor the player
## arranges. A goal to reach, and three records of the player's own that no single layout is meant to hold.
## The numbers were set by trying many layouts of each (see tests/layout_challenge_tests.gd), not by feel.
const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")
const PATH="user://layout_records.cfg"
## Raise this when a change to the rules or the simulation makes old records unfair.
const RULES=1
const RECORDS=["minutes","steps","cost"]
## `due` is when each order is promised, `crew` the skills of each person, `price` the most the machines may cost.
const LIST=[
	{"id":"small-crew","name":"Small crew","brief":"Three people, six orders. Get every order out on time.",
		"crew":[["Mara",[0,1]],["Jules",[1,2]],["Ren",[0,2]]],"due":[70,95,120,145,170,195],"price":0},
	{"id":"columns","name":"Columns in the way","brief":"An old hall full of columns. Get every order out on time.",
		"crew":[["Mara",[0]],["Jules",[0,1]],["Ren",[1,2]],["Sam",[2]]],"due":[80,105,130,155,180],"price":0,
		"columns":[[3,3],[6,3],[9,3],[3,6],[6,6],[9,6],[6,1],[6,8]]},
	{"id":"tight-budget","name":"Tight budget","brief":"Every order on time, with machines that cost no more than %s.",
		"crew":[["Mara",[0]],["Jules",[0,1]],["Ren",[1,2]],["Sam",[2]]],"due":[80,100,120,140,160],"price":7000}]
const ORDERS=["Panel batch","Bracket batch","Mounting plate batch","Guard panel batch","Shelf batch","Cover batch"]

## The floor a challenge starts from.
static func plan(challenge: Dictionary) -> Dictionary:
	var start: Dictionary=JSON.parse_string(Scenario.template())
	start.name=challenge.name
	start.cash=20000
	start.stock=[40,0,0]
	start.site.dispatch=[11,8]
	start.site.mask=range(10).map(func(_row): return "............")
	if challenge.has("columns"):
		start.site.structure=challenge.columns.map(func(tile): return {"tile":tile,"kind":"column"})
		for tile in challenge.columns: start.site.mask[tile[1]][tile[0]]="#"
	start.workers=range(challenge.crew.size()).map(func(index):
		return {"name":challenge.crew[index][0],"skills":challenge.crew[index][1],"x":1+index,"y":8,"hourly_wage":30})
	start.stations=[{"kind":0,"x":2,"y":2},{"kind":1,"x":9,"y":1},{"kind":2,"x":4,"y":5}]
	start.orders=range(challenge.due.size()).map(func(index):
		return {"name":ORDERS[index],"material":0,"units":2,"due":challenge.due[index],"price":850,"setup":0,"route":[0,1,2]})
	return JSON.parse_string(JSON.stringify(start))

## What to do, in the player's language.
static func task(challenge: Dictionary) -> String:
	return L.t(challenge.brief) if int(challenge.price)==0 else L.f(challenge.brief,[L.money(challenge.price)])

## The challenge this plan belongs to, or nothing.
static func of(draft: Dictionary) -> Dictionary:
	for challenge in LIST:
		if challenge.name==str(draft.get("name","")): return challenge
	return {}

## Why a result does not count, or "". Only the machines and where everything stands may change.
static func broken_rule(challenge: Dictionary, draft: Dictionary) -> String: return changed_rule(plan(challenge),draft)

## The same against any plan that a challenge starts from (#1668).
static func changed_rule(start: Dictionary, draft: Dictionary) -> String:
	if draft.get("orders")!=start.orders: return "This no longer counts for the challenge: the orders changed."
	# People may start anywhere; everything else about them stays.
	var team=func(workers: Array) -> Array: return workers.map(func(worker):
		var kept: Dictionary=worker.duplicate()
		for key in ["x","y"]: kept.erase(key)
		return kept)
	if team.call(draft.get("workers",[]))!=team.call(start.workers): return "This no longer counts for the challenge: the crew changed."
	for key in ["mask","structure","receiving","dispatch"]:
		if draft.site.get(key)!=start.site.get(key): return "This no longer counts for the challenge: the hall changed."
	var known: Array=["version","name","cash","wip_cap","stock","site","process_minutes","input_sources","workers","stations","orders"]
	if draft.keys().any(func(key): return key not in known) or ["cash","wip_cap","stock","process_minutes"].any(func(key): return draft.get(key)!=start.get(key)):
		return "This no longer counts for the challenge: the rules of the shop changed."
	# A machine keeps the minutes it has in the catalogue.
	for station in draft.stations:
		if station!=honest(station): return "This no longer counts for the challenge: a machine works at its own settings."
	return ""

## The machine as the designer places it from the row of pictures.
static func honest(station: Dictionary) -> Dictionary:
	var known: Dictionary={}
	for key in ["kind","x","y","rotation"]:
		if station.has(key): known[key]=station[key]
	if not station.has("name"): return known
	for machine in Scenario.Model.WorkplaceCatalogue.machines():
		if str(machine.name)!=str(station.name): continue
		known.merge({"name":station.name,"footprint":machine.footprint.map(func(side): return float(side)),
			"process_minutes":float(machine.minutes),"output_buffer":float(machine.output_buffer)})
	return known

static func reached(challenge: Dictionary, result: Dictionary) -> bool:
	return int(result.on_time)==int(result.orders) and (int(challenge.price)==0 or int(result.cost)<=int(challenge.price))

static func best(id: String, path: String=PATH) -> Dictionary:
	var file=ConfigFile.new()
	if file.load(path)!=OK: return {}
	var row=file.get_value("%d.%s" % [RULES,id],"best",{})
	return row if row is Dictionary and RECORDS.all(func(key): return row.get(key) is int) else {}

## Keeps what this result does better than before. Returns the records it broke; a first finish sets all three.
static func record(id: String, result: Dictionary, path: String=PATH) -> Array:
	var row: Dictionary=best(id,path)
	var broken: Array=RECORDS.filter(func(key): return not row.has(key) or int(result[key])<int(row[key]))
	if broken.is_empty(): return []
	for key in broken: row[key]=int(result[key])
	var file=ConfigFile.new()
	file.load(path)
	file.set_value("%d.%s" % [RULES,id],"best",row)
	file.save(path)
	return broken
