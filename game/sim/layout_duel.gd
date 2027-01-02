extends RefCounted
## #1668: a layout as a challenge for another player. A file carries the first orders and the layout to beat, and no result: both
## layouts are played here, through the same simulated shift with the same demand. The layout that wins is the next one to beat,
## and the demand changes, so that no layout stays the best for long. The pages are in layout_duel_ui.gd.

const Challenge=preload("res://game/sim/seeded_challenge.gd")
const Challenges=preload("res://game/sim/layout_challenges.gd")
const Race=preload("res://game/sim/crew_race.gd")
const Pack=preload("res://game/sim/content_pack.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Units=preload("res://game/sim/units.gd")
const FORMAT="work-in-motion-layout-challenge"
const VERSION=1
const PATH="user://layout_challenge.json" ## the challenge that was opened last
const MAX_BYTES=131072
const MAX_NUMBER=9999
const MAX_ROUND=999
const MAX_BUDGET=10000000
const NAME="Layout challenge"
## All that a file may hold. Belts, painted floors, rooms and drawings stay out.
const KEYS=["format","version","number","round","budget","plan"]
const PLAN=["version","name","cash","wip_cap","stock","site","process_minutes","input_sources","workers","stations","orders"]
const SITE=["width","height","receiving","dispatch","mask","structure","tile_cm","tile_tenths","locked"]
const ROWS={"workers":["name","skills","x","y","hourly_wage"],"orders":["name","material","units","due","price","setup","route"],
	"stations":["kind","x","y","rotation","name","footprint","process_minutes","output_buffer"]}
## What decides, in this order: a key of LayoutTest.run, its name, and 1 when more is better.
const MEASURES=[["on_time","Orders on time",1],["out","Orders delivered",1],["minutes","Last order out after",-1],["steps","Steps walked",-1],["cost","Price of the machines",-1]]
## The demands beside the first orders: what happens, and with which of the orders that allow it ("skip" takes every second one).
const CHANGES=[["small",0],["skip",0],["skip",1],["swap",0]]

static var current: Dictionary={} # the open challenge, as opened() gives it

static func title(challenge: Dictionary) -> String: return NAME+" %d, round %d" % [challenge.number,challenge.round]

# ---------------------------------------------------------------- the demand

## The orders after a change, with how many of the first orders it touched. The pieces and the money stay the same in all.
static func changed_orders(first: Array, id: String, offset: int) -> Dictionary:
	var orders: Array=[]
	var able: int=0
	var changed: int=0
	for order in first:
		var route: Array=order.get("route",[0,1,2]).map(func(step): return int(step))
		var can: bool=int(order.units)>1 if id=="small" else 0 in route and 1 in route and (id=="swap" or int(order.get("setup",0))<2) # a complex setup needs the assembly
		if can: able+=1
		if not can or id=="skip" and (able+offset)%2==0:
			orders.append(order)
			continue
		changed+=1
		if id=="small":
			var half: int=int(order.units)/2
			var money: int=int(order.price)/2
			orders.append(order.merged({"units":int(order.units)-half,"price":int(order.price)-money},true))
			orders.append(order.merged({"units":half,"price":money},true))
		elif id=="skip": orders.append(order.merged({"route":route.filter(func(step): return step!=1)},true))
		else: orders.append(order.merged({"route":route.map(func(step): return 1-step if step<2 else step)},true))
	return {"orders":orders,"changed":changed}

## Every demand these orders allow, the first orders in front. All are made from the first orders, so changes never add up.
static func demands(plan: Dictionary) -> Array:
	var found: Array=[{"id":"first","orders":plan.orders,"changed":0}]
	for change in CHANGES:
		var made: Dictionary=changed_orders(plan.orders,change[0],change[1])
		if made.changed>0 and not Scenario.parse(JSON.stringify(plan.merged({"orders":made.orders},true),"\t")).has("error"): found.append(made.merged({"id":change[0]}))
	return found

## Which demand a round has. The first round has the first orders; after that the number of the challenge draws one of the others.
static func turn(number: int, round_number: int, choices: int) -> int:
	var state: Array=[number]
	var now: int=0
	for step in range(1,round_number):
		var drawn: int=Challenge.draw(state,choices-1)
		now=drawn if drawn<now else drawn+1
	return now

# ---------------------------------------------------------------- a challenge

## Why this plan cannot be a challenge, or "".
static func plan_problem(plan: Dictionary) -> String:
	const PLAIN="A layout challenge takes plain plans only: hall, walls, machines, people and orders. Belts, painted floor, rooms, drawings and other extras have to go first."
	if not Pack.data_only(plan) or not Pack.only_keys(plan,PLAN) or not plan.get("site") is Dictionary or not Pack.only_keys(plan.site,SITE): return PLAIN
	for key in ROWS:
		if not plan.get(key) is Array or not plan[key].all(func(row): return row is Dictionary and Pack.only_keys(row,ROWS[key])): return PLAIN
	if Scenario.parse(JSON.stringify(plan,"\t")).has("error"): return "The layout of this challenge cannot run."
	if plan.site.get("structure",[]).any(func(tile): return not Pack.only_keys(tile,["tile","kind"])): return PLAIN
	if plan.stations.any(func(station): return station!=Challenges.honest(station)): return "A machine of this layout works at its own settings. A challenge takes machines as they stand in the catalogue."
	return ""

## A challenge with everything worked out: "start" is the plan to play, "demand" what its orders are, and "held" the figures of the
## layout to beat, played now. {"error"} when it cannot be played.
static func opened(number: int, round_number: int, budget: int, source: Dictionary) -> Dictionary:
	var problem: String=plan_problem(source)
	if not problem.is_empty(): return {"error":problem}
	var plan: Dictionary=source.duplicate(true)
	plan.name=NAME # a name typed by another player is not carried along
	if not plan.site.has("mask"): plan.site.mask=range(int(plan.site.height)).map(func(_row): return ".".repeat(int(plan.site.width)))
	if not plan.site.has("dispatch"): plan.site.dispatch=plan.site.receiving.duplicate()
	var choices: Array=demands(plan)
	if choices.size()<2: return {"error":"The demand for these orders cannot change. A challenge needs an order of two pieces, or one that is cut and assembled."}
	var now: Dictionary=choices[turn(number,round_number,choices.size())]
	var found: Dictionary={"number":number,"round":round_number,"budget":budget,"plan":plan,"demand":{"id":now.id,"changed":int(now.changed),"of":plan.orders.size()}}
	found.start=JSON.parse_string(JSON.stringify(plan.merged({"orders":now.orders,"name":title(found)},true)))
	var played: Dictionary=LayoutTest.run(JSON.stringify(found.start,"\t"))
	if played.has("error"): return {"error":"The layout of this challenge cannot run."}
	if int(played.cost)>budget: return {"error":"The machines of this layout cost more than its challenge allows."}
	found.held={}
	for measure in MEASURES: found.held[measure[0]]=int(played[measure[0]])
	found.held.orders=int(played.orders)
	return found

## A new challenge from a tested layout (LayoutTest.run).
static func begin(result: Dictionary) -> Dictionary:
	if int(result.out)<int(result.orders): return {"error":"Not every order left in this test. Change the layout until all orders are out, then save it as a challenge."}
	return opened(randi_range(1,MAX_NUMBER),1,int(result.cost),JSON.parse_string(result.plan))

## The next round after a win: this layout is the one to beat, and the demand changes.
static func next(challenge: Dictionary, result: Dictionary) -> Dictionary:
	var draft: Dictionary=JSON.parse_string(result.plan)
	return opened(challenge.number,int(challenge.round)%MAX_ROUND+1,challenge.budget,challenge.plan.merged({"stations":draft.stations,"workers":draft.workers},true))

## Why this tested plan does not count for the challenge, or "".
static func broken_rule(challenge: Dictionary, draft: Dictionary, result: Dictionary) -> String:
	var broken: String=Challenges.changed_rule(challenge.start,draft)
	if broken.is_empty() and draft.site!=challenge.start.site: return "This no longer counts for the challenge: the hall changed."
	if broken.is_empty() and int(result.cost)>int(challenge.budget): return "This does not count: the machines cost more than the challenge allows."
	return broken

## {"winner": 1 for the tested layout, 0 for the layout to beat, "measure"}, or {} for a draw.
static func decide(challenge: Dictionary, result: Dictionary) -> Dictionary: return Race.decide(challenge.held,result,MEASURES)

# ---------------------------------------------------------------- the file

static func file_of(challenge: Dictionary) -> Dictionary:
	return {"format":FORMAT,"version":VERSION,"number":challenge.number,"round":challenge.round,"budget":challenge.budget,"plan":challenge.plan}

## A file of another player is not trusted: known keys and plain data only, and its figures are played here.
static func read(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>MAX_BYTES: return {"error":"This file is too large for a layout challenge."}
	var data=LearnerRecord.quiet_parse(text)
	if not data is Dictionary or str(data.get("format",""))!=FORMAT: return {"error":"This file is not a layout challenge."}
	var version: String=FileVersion.refusal(data.get("version"),VERSION,VERSION)
	if not version.is_empty(): return {"error":version}
	if not Pack.only_keys(data,KEYS) or not Units.whole(data.get("version"),VERSION,VERSION) or not Units.whole(data.get("number"),1,MAX_NUMBER) \
		or not Units.whole(data.get("round"),1,MAX_ROUND) or not Units.whole(data.get("budget"),0,MAX_BUDGET) or not data.get("plan") is Dictionary:
		return {"error":"This layout challenge is damaged or was changed by hand."}
	return opened(int(data.number),int(data.round),int(data.budget),data.plan)

## Keeps the open challenge for the next visit. "" or why not.
static func hold(challenge: Dictionary) -> String:
	current=challenge
	return Challenge.persist(file_of(challenge),PATH)

## The open challenge, when this plan belongs to it, or {}.
static func of(draft: Dictionary) -> Dictionary:
	var name: String=str(draft.get("name",""))
	if not name.begins_with(NAME+" "): return {}
	if current.is_empty():
		for path in [PATH,PATH+".previous"]:
			if not FileAccess.file_exists(path): continue
			var found: Dictionary=read(FileAccess.get_file_as_string(path))
			if found.has("error"): continue
			current=found
			break
	return current if not current.is_empty() and title(current)==name else {}
