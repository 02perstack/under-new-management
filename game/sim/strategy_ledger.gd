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
