extends "res://tests/test_case.gd"
## Board pack: window figures come from ledger entries and reconcile to the account balances; targets are frozen.
const Model=preload("res://game/sim/simulation.gd")
const Pack=preload("res://game/sim/board_pack.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const EnvRollup=preload("res://game/sim/environment_rollup.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")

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
	if q.delivered==0: check(q.on_time_percent<0.0 and not q.has("on_time_gap_points"),"on-time absent until an order completes")
	else: check(absf(q.on_time_gap_points-(q.on_time_percent-90.0))<1e-9,"on-time gap in points")
	# Seeded conflict: revenue met, on-time missed (synthetic gap).
	var forced={"revenue":0,"on_time_percent":100}
	m.s.board_targets.quarters[0].merge(forced,true)
	var c: Dictionary=Pack.pack(m,0)
	check(c.conflicts.any(func(t): return t.begins_with("Sales vs capacity")) == (c.delivered>0 and c.on_time_percent<100.0),"conflict flagged only when numbers show it")
	# Windowed on-time and drill-down: planted deliveries land in the quarter their delivery minute names.
	var mark: int=m.s.jobs.size()
	for spec in [[mark,100,150],[mark+1,200,150],[mark+2,Pack.QUARTER_MINUTES+5,10]]:
		m.s.jobs.append({"id":spec[0],"status":"Delivered","finished":spec[1],"due":spec[2]})
	var w: Array=Pack.delivered(m,0,Pack.QUARTER_MINUTES-1).filter(func(o): return o.id>=mark)
	check(w.size()==2 and w.filter(func(o): return o.late).size()==1,"delivered orders are windowed by delivery minute, lateness from due")
	var base: Array=Pack.delivered(m,0,Pack.QUARTER_MINUTES-1)
	check(Pack.delivered(m,Pack.QUARTER_MINUTES,2*Pack.QUARTER_MINUTES-1).any(func(o): return o.id==mark+2),"a later delivery counts in the next quarter")
	var per: Dictionary=Pack.pack(m,0)
	check(per.delivered==base.size() and absf(per.on_time_percent-100.0*base.filter(func(o): return not o.late).size()/base.size())<1e-9,"pack on-time share is the windowed figure")
	var rev: Array=Pack.entries_for(m,0,"revenue")
	var sum: int=0
	for e in rev: sum+=int(e.cents)
	check(sum==Pack.totals(m,0,Pack.QUARTER_MINUTES-1).revenue,"drill-down revenue entries sum to the window total")
	# #127: environment totals roll up from real equipment minutes and match the unit-level figures.
	check(not p.has("carbon_kg_per_order") or p.delivered>0,"no per-order intensity without deliveries")
	var eq=Model.new()
	eq.start_business(1)
	var profile: String=Equipment.PROFILES.keys()[0]
	check(Equipment.add_unit(eq,profile,false).contains("added") and Equipment.add_unit(eq,Equipment.PROFILES.keys()[1],false).contains("added"),"two equipment units")
	for unit in eq.s.equipment.units: unit.assigned=true
	for i in 1000: eq.tick()
	var site_wh60: int=0
	var site_minutes: int=0
	for unit in eq.s.equipment.units:
		site_minutes+=int(unit.minutes)
		site_wh60+=int(unit.minutes)*roundi(float(Equipment.profile(unit.profile).energy_per_hour)*1000.0)
	var q0: Dictionary=Pack.pack(eq,0)
	var q1: Dictionary=Pack.pack(eq,1)
	check(site_minutes>0 and EnvRollup.quarter_row(eq,0).minutes+EnvRollup.quarter_row(eq,1).minutes==site_minutes,"quarter minutes sum to the units' own minutes")
	check(EnvRollup.quarter_row(eq,0).wh60+EnvRollup.quarter_row(eq,1).wh60==site_wh60,"rolled-up energy equals the sum of site-level unit energy exactly")
	var machine_wh60: int=0
	for row in eq.s[EnvRollup.KEY].quarters: machine_wh60+=int(row.get("machine_wh60",0))
	var worked: int=eq.s.stations.reduce(func(sum, station): return sum+int(station.worked),0)
	check(worked>0 and machine_wh60==worked*roundi(EnvRollup.MACHINE_KW*1000.0),"machine energy is the processing minutes at the assumed rating")
	check(absf((q0.energy_kwh+q1.energy_kwh)*60000.0-site_wh60-machine_wh60)<1e-6 and absf(q0.carbon_kg+q1.carbon_kg-(q0.energy_kwh+q1.energy_kwh)*0.5)<1e-9,"pack energy and carbon (assumed 0.5 kg/kWh) follow from the same minutes")
	check(q0.carbon_scope.contains("only") and Pack.pack(m,5).energy_kwh==0.0 and not Pack.pack(m,5).has("expense_cents_per_kg_carbon"),"partial scope is stated; an empty quarter shows zero, no invented ratio")
	var scrapped: int=0
	for e in eq.s.ledger.entries: if e.kind=="scrap": for line in e.lines: if line.account=="materials": scrapped+=int(line.debit_cents)
	check(q0.scrap_cents+q1.scrap_cents==scrapped,"scrap value in the packs equals the ledger's scrap postings")
	check(EnvRollup.valid_state(eq.s) and Model.valid_systems(eq.s),"environment section valid")
	var bad_env=JSON.parse_string(JSON.stringify(eq.s))
	bad_env.environment.quarters.append(bad_env.environment.quarters[0].duplicate())
	check(not EnvRollup.valid_state(bad_env),"duplicate environment quarter rejected")
	var text: Dictionary=JSON.parse_string(Pack.export_text(m,0))
	check(int(text.revenue_cents)==per.revenue_cents and text.orders.size()==base.size() and text.revenue_entries.size()==rev.size(),"export is the same pack with its evidence")
	check(Pack.commit(m,99,1,1).begins_with("Targets:"),"bad quarter refused")
	var reload=Model.new()
	reload.s=JSON.parse_string(JSON.stringify(m.s))
	check(Pack.valid_state(reload.s),"section survives reload")
	reload.s.board_targets.quarters.append(reload.s.board_targets.quarters[0].duplicate())
	check(not Pack.valid_state(reload.s),"duplicate quarter rejected")
	# #1291: two questions from the pack, one recorded answer each, outcome in the next pack.
	var b=Model.new()
	b.start_business(1)
	check(Pack.answer(b,0,"cash","stand").begins_with("The board asks once"),"no questions before targets are committed")
	Pack.commit(b,0,5000,90)
	for i in 100: b.tick()
	var asked: Dictionary=Pack.pack(b,0)
	check(asked.has("low_cash_cents") and asked.has("overdue") and asked.board_follow_up.is_empty(),"the pack carries both challenge figures")
	check(Pack.answer(b,0,"cash","control",0,0,99).begins_with("No risk") and Pack.answers(b,0).is_empty(),"a refused control records nothing")
	check(Pack.answer(b,0,"cash","revise",3000,80).contains("revised"),"the revision goes through commit")
	var goal: Dictionary=Pack.target(b,0)
	check(goal.revenue==3000 and goal.on_time_percent==80 and goal.first.revenue==5000,"revised target kept beside the first one")
	check(Pack.commit(b,0,1,1,true).contains("once") and Pack.commit(b,0,1,1).contains("frozen"),"one revision only")
	check(Pack.answer(b,0,"overdue","revise",1,1).contains("once") and Pack.answers(b,0).size()==1,"a second revision is refused and not recorded")
	Pack.answer(b,0,"overdue","stand")
	check(Pack.answer(b,0,"overdue","stand")=="That question is already answered.","one answer a question")
	b.s.jobs.append({"id":b.s.jobs.size(),"status":"Backlog","due":150,"finished":-1,"price":0})
	b.s.minute=Pack.QUARTER_MINUTES+1
	var next: Array=Pack.pack(b,1).board_follow_up
	var end: Dictionary=Pack.pressure(b,0)
	check(next.size()==2 and next[0].choice=="revise" and next[0].figure==asked.low_cash_cents and next[0].outcome==end.low_cash_cents,"the next pack shows the cash answer against the outcome")
	check(next[1].outcome==end.overdue and end.overdue>next[1].figure,"the later overdue order shows in the outcome")
	check(Pack.valid_state(JSON.parse_string(JSON.stringify(b.s))),"answers survive reload")
	b.s.board_targets.answers.append(b.s.board_targets.answers[0].duplicate())
	check(not Pack.valid_state(b.s),"a duplicate answer is rejected")
	if failures.is_empty(): print("Board pack: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)
