extends RefCounted
## #128 (ACC-316, post-v1): the quarterly board pack. Money figures are sums of ledger.gd entries in the quarter's
## minute window, so they reconcile to the one ledger (window totals over a partition equal the account balances); no
## second financial engine. Targets are frozen when committed. On-time share is the run-to-date model measure, not a
## window figure, and is shown as absent until an order completes. Executive conflicts (sales vs capacity, procurement
## vs cash) are flagged only where the simulated numbers show them. Optional section `state.board_targets`.
const Ledger=preload("res://game/sim/ledger.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="board_targets"
const QUARTER_MINUTES=880 ## four 220-minute shifts: a named game-time assumption
const MAX_QUARTERS=16
const EXPENSES=["cost_of_sales","materials","wages","upkeep","carrying","site_items","interest"]

static func window(quarter: int) -> Array:
	return [quarter*QUARTER_MINUTES,(quarter+1)*QUARTER_MINUTES-1]

## Signed cents per account (debit positive) over entries with from <= minute <= to.
static func totals(model, from: int, to: int) -> Dictionary:
	var sums: Dictionary={}
	for account in Ledger.ACCOUNTS: sums[account]=0
	for entry in model.s.get(Ledger.KEY,{}).get("entries",[]):
		if int(entry.minute)<from or int(entry.minute)>to: continue
		for line in entry.lines: sums[line.account]+=int(line.debit_cents)-int(line.credit_cents)
	return sums

## Freezes the targets for a quarter: revenue in whole dollars and on-time share in percent (0-100). Cannot be re-set.
static func commit(model, quarter: int, revenue: int, on_time_percent: int) -> String:
	if not Units.whole(quarter,0,MAX_QUARTERS-1) or not Units.whole(revenue,0,100000000) or not Units.whole(on_time_percent,0,100): return "Targets: a quarter 0-%d, revenue in dollars, on-time 0-100%%." % (MAX_QUARTERS-1)
	if not model.s.has(KEY): model.s[KEY]={"quarters":[]}
	if model.s[KEY].quarters.any(func(q): return int(q.quarter)==quarter): return "Quarter %d targets are already committed and frozen." % (quarter+1)
	model.s[KEY].quarters.append({"quarter":quarter,"revenue":revenue,"on_time_percent":on_time_percent,"committed_minute":int(model.s.minute)})
	return "Quarter %d targets committed: revenue $%d, on-time %d%%." % [quarter+1,revenue,on_time_percent]

static func target(model, quarter: int) -> Dictionary:
	for q in model.s.get(KEY,{}).get("quarters",[]):
		if int(q.quarter)==quarter: return q
	return {}

static func pack(model, quarter: int) -> Dictionary:
	var span: Array=window(quarter)
	var sums: Dictionary=totals(model,span[0],span[1])
	var revenue: int=-int(sums.revenue)
	var costs: int=0
	for account in EXPENSES: costs+=int(sums[account])
	var out: Dictionary={"quarter":quarter,"from":span[0],"to":span[1],"revenue_cents":revenue,"expense_cents":costs,"result_cents":revenue-costs,
		"cash_change_cents":int(sums.cash),"raw_inventory_change_cents":int(sums.raw_inventory),"balanced":sums.values().reduce(func(a,b): return a+b,0)==0,
		"complete":int(model.s.minute)>int(span[1]),"expenses":EXPENSES.map(func(a): return {"account":a,"cents":int(sums[a])})}
	var done: int=int(model.s.get("completed",0))
	out.on_time_percent=100.0*model.on_time()/done if done>0 else -1.0
	var goal: Dictionary=target(model,quarter)
	out.target=goal
	var conflicts: Array=[]
	if not goal.is_empty():
		out.revenue_gap_cents=revenue-int(goal.revenue)*100
		if out.on_time_percent>=0.0: out.on_time_gap_points=out.on_time_percent-float(goal.on_time_percent)
		if out.revenue_gap_cents>=0 and out.get("on_time_gap_points",0.0)<0.0: conflicts.append("Sales vs capacity: revenue target met while on-time delivery is below target.")
	if out.cash_change_cents<0 and out.raw_inventory_change_cents>0: conflicts.append("Procurement vs cash: raw stock rose while cash fell this quarter.")
	out.conflicts=conflicts
	return out

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or not book.get("quarters") is Array or book.quarters.size()>MAX_QUARTERS: return false
	var seen: Array=[]
	for q in book.quarters:
		if not q is Dictionary or not Units.whole(q.get("quarter"),0,MAX_QUARTERS-1) or q.quarter in seen: return false
		seen.append(q.quarter)
		if not Units.whole(q.get("revenue"),0,100000000) or not Units.whole(q.get("on_time_percent"),0,100) or not Units.whole(q.get("committed_minute"),0,2147483647): return false
	return true
