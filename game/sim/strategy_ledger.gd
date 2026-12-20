extends RefCounted
## ACC-1542 (AUD-09): two strategies forked from the same minute, run to the same shift end, and read from the
## double-entry journal. The forks share orders, people, stock and keyed random draws; the live floor is untouched.

const Statements=preload("res://game/sim/statements.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const NAMES={"hold":"Keep the current plan","machine":"Buy another machine at the constraint","fixture":"Fit the Assembly fixture",
	"value":"Highest value first","wip":"Limit work in progress to 2"}
const PAIRS=[["hold","machine"],["hold","value"],["hold","wip"],["machine","fixture"]]

static func apply(fork, id: String) -> String:
	match id:
		"value": return fork.set_dispatch_policy("High value")
		"wip": return fork.set_wip_cap(fork.MIN_WIP_CAP)
		"fixture":
			var said: String="Select an Assembly station."
			for index in fork.s.stations.size():
				if int(fork.s.stations[index].kind)!=fork.ASSEMBLY: continue
				said=fork.install_fixture(index)
				if fork.s.stations[index].get("fixture",false): return ""
			return said
		"machine":
			var kind: int=int(Capital.constraint(fork).get("kind",0))
			var site: Dictionary=fork.s.get("site",{})
			var said: String="No free floor tile for another machine."
			# #1342: beside the machine it duplicates, so the trial measures capacity and not a long walk.
			var peers: Array=fork.s.stations.filter(func(station): return int(station.kind)==kind).map(func(station): return fork.cell_vec(station.cell))
			var ranked: Array=[]
			for y in int(site.get("height",10)):
				for x in int(site.get("width",14)):
					var near: int=1<<30
					for peer in peers: near=mini(near,absi(x-peer.x)+absi(y-peer.y))
					ranked.append(Vector3i(near,y,x))
			ranked.sort()
			for tile in ranked:
				said=fork.place(kind,Vector2i(tile.z,tile.y))
				if said.begins_with("Layout updated"): return ""
			return said
	return ""

## #1292: what a department is measured on, mapped to the release limit that measure pushes it to.
const MEASURE_KEY="department_measure"
const MEASURES={"releases":{"label":"Orders released","cap":8},"on_time":{"label":"Orders delivered on time","cap":4}}

## Both measures from this minute to shift end: same orders, people, machines and draws; only the release limit differs.
static func preview(model) -> Dictionary:
	var minutes: int=0 if model.shift_ended() else model.shift_start()+model.SHIFT_LENGTH-int(model.s.minute)
	if not model.s.has(Ledger.KEY) or minutes<=0: return {"error":"Preview a measure during an open business shift."}
	var rows: Array=[]
	for id in MEASURES:
		var fork=model.copy_model()
		var before: int=int(fork.s.released)
		fork.set_wip_cap(MEASURES[id].cap)
		var held: int=0
		var run: int=0
		for minute in minutes:
			if fork.shift_ended(): break
			fork.tick()
			held+=fork.active_count()
			run+=1
		var delivery: Dictionary=Daily.scorecard(fork).delivery
		rows.append({"id":id,"released":int(fork.s.released)-before,"wip":float(held)/maxi(1,run),"due":int(delivery.due),"on_time":int(delivery.due)-int(delivery.missed)})
	return {"minutes":minutes,"rows":rows}

## The sentences the measured pair supports, as [template, values]; nothing is said about a measure that did not move.
static func claims(rows: Array) -> Array:
	var a: Dictionary=rows[0]
	var b: Dictionary=rows[1]
	var out: Array=[]
	if a.released!=b.released: out.append(["Measuring releases let out %d order(s); measuring on-time delivery let out %d.",[a.released,b.released]])
	if not is_equal_approx(a.wip,b.wip): out.append(["Average work in progress was %.1f against %.1f.",[a.wip,b.wip]])
	if a.on_time!=b.on_time: out.append(["Promises kept were %d against %d of the orders due.",[a.on_time,b.on_time]])
	if out.is_empty(): return [["In this run the two measures gave the same releases, work in progress and on-time service.",[]]]
	if a.released>b.released and a.on_time<b.on_time: out.append(["The release count rose while on-time service fell: this local target hurts the company.",[]])
	return out

static func adopt(model, id: String) -> String:
	if not MEASURES.has(id): return "Choose a listed measure."
	var refused: String=model.set_wip_cap(MEASURES[id].cap)
	if not refused.is_empty(): return refused
	model.s[MEASURE_KEY]=id
	return "Measure adopted; the release limit is now %d orders." % MEASURES[id].cap

## Ledger balances including spending accrued but not yet posted.
static func balances(state: Dictionary) -> Dictionary:
	var out: Dictionary=state[Ledger.KEY].accounts.duplicate()
	for line in Statements.pending_lines(state): out[line.account]=int(out[line.account])+int(line.debit_cents)-int(line.credit_cents)
	return out

static func run(model, first: String, second: String) -> Dictionary:
	if not model.s.has(Ledger.KEY) or model.shift_ended(): return {"error":"Compare strategies during an open business shift."}
	var minutes: int=model.shift_start()+model.SHIFT_LENGTH-int(model.s.minute)
	if minutes<=0: return {"error":"Compare strategies during an open business shift."}
	var rows: Array=[]
	for id in [first,second]:
		var fork=model.copy_model()
		var opening: Dictionary=balances(fork.s)
		var cash: float=float(fork.s.cash)
		var refused: String=apply(fork,id)
		if not refused.is_empty(): return {"error":refused}
		for minute in minutes:
			if fork.shift_ended(): break
			fork.tick()
		var closing: Dictionary=balances(fork.s)
		var moved: Dictionary={}
		for account in closing:
			if int(closing[account])!=int(opening[account]): moved[account]=int(closing[account])-int(opening[account])
		var delivery: Dictionary=Daily.scorecard(fork).delivery
		rows.append({"id":id,"moved":moved,"cash_cents":roundi((float(fork.s.cash)-cash)*100.0),"due":int(delivery.due),"missed":int(delivery.missed),"delivered":int(delivery.throughput),
			# Cash rounds to whole cents in the journal, with the sub-cent kept aside.
			"agrees":absi(int(moved.get("cash",0))-roundi((float(fork.s.cash)-cash)*100.0))<=1})
	return {"minutes":minutes,"rows":rows}
