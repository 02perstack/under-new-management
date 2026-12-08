extends "res://tests/test_case.gd"
## Board pack: window figures come from ledger entries and reconcile to the account balances; targets are frozen.
const Model=preload("res://game/sim/simulation.gd")
const Pack=preload("res://game/sim/board_pack.gd")
const Ledger=preload("res://game/sim/ledger.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(Pack.valid_state(m.s) and not m.s.has("board_targets"),"old save: no section, valid")
	for i in 1100: m.tick()
	Ledger.post_accruals(m)
	var whole: Dictionary={}
	var parts: Dictionary=Pack.totals(m,0,Pack.QUARTER_MINUTES-1)
	var rest: Dictionary=Pack.totals(m,Pack.QUARTER_MINUTES,1000000)
	var all_ok: bool=true
	for account in Ledger.ACCOUNTS:
		if int(parts[account])+int(rest[account])!=Ledger.balance(m,account): all_ok=false
	check(all_ok,"two quarter windows sum to every ledger account balance")
	var p: Dictionary=Pack.pack(m,0)
	check(p.balanced and not p.complete,"window entries balance; the quarter is not yet complete")
	var costs: int=0
	for row in p.expenses: costs+=int(row.cents)
	check(costs==p.expense_cents and p.result_cents==p.revenue_cents-p.expense_cents,"pack arithmetic is ledger sums")
	check(p.target.is_empty() and not p.has("revenue_gap_cents"),"no target, no gap invented")
	check(Pack.commit(m,0,5000,90).begins_with("Quarter 1 targets committed") and Pack.commit(m,0,1,1).contains("frozen"),"targets freeze")
	check(Pack.target(m,0).revenue==5000,"original target kept")
	var q: Dictionary=Pack.pack(m,0)
	check(q.revenue_gap_cents==q.revenue_cents-500000,"revenue gap from target")
	if m.s.completed==0: check(q.on_time_percent<0.0 and not q.has("on_time_gap_points"),"on-time absent until an order completes")
	else: check(absf(q.on_time_gap_points-(q.on_time_percent-90.0))<1e-9,"on-time gap in points")
	# Seeded conflict: revenue met, on-time missed (synthetic gap).
	var forced={"revenue":0,"on_time_percent":100}
	m.s.board_targets.quarters[0].merge(forced,true)
	var c: Dictionary=Pack.pack(m,0)
	check(c.conflicts.any(func(t): return t.begins_with("Sales vs capacity")) == (m.s.completed>0 and c.on_time_percent<100.0),"conflict flagged only when numbers show it")
	check(Pack.commit(m,99,1,1).begins_with("Targets:"),"bad quarter refused")
	var reload=Model.new()
	reload.s=JSON.parse_string(JSON.stringify(m.s))
	check(Pack.valid_state(reload.s),"section survives reload")
	reload.s.board_targets.quarters.append(reload.s.board_targets.quarters[0].duplicate())
	check(not Pack.valid_state(reload.s),"duplicate quarter rejected")
	if failures.is_empty(): print("Board pack: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)
