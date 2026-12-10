extends "res://tests/test_case.gd"
## #138 (ACC-791): activity allocation beside variable contribution. Fixture: setup pool $600 over six setups, inspection
## pool $400 over 20 checks; A uses 4 setups and 5 checks, B uses 2 and 15; both receive $500. A sells 100 at $30 with
## $14 variable cost, B 50 at $50 with $25: contribution $1,600 and $1,250, after allocation $1,100 and $750.
const Model=preload("res://game/sim/simulation.gd")
const Act=preload("res://game/sim/activity_costing.gd")
const Save=preload("res://game/sim/save_validation.gd")

func run() -> void:
	fixture()
	live_week()
	print("Activity costing: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: activity allocation fixture, exact spreading, unallocated pools and live week.")
	else:
		for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)

func fixture() -> void:
	var products: Dictionary={"A":{"revenue_cents":300000,"variable_cents":140000,"setups":4,"inspections":5},"B":{"revenue_cents":250000,"variable_cents":125000,"setups":2,"inspections":15}}
	var r: Dictionary=Act.compare(products,{"setups":60000,"inspections":40000})
	check(r.rows[0].setup_cents==40000 and r.rows[0].inspection_cents==10000 and r.rows[0].allocated_cents==50000,"A gets $400 + $100")
	check(r.rows[1].setup_cents==20000 and r.rows[1].inspection_cents==30000 and r.rows[1].allocated_cents==50000,"B gets $200 + $300")
	check(r.rows[0].contribution_cents==160000 and r.rows[1].contribution_cents==125000,"contribution $1,600 and $1,250, before allocation")
	check(r.rows[0].profit_cents==110000 and r.rows[1].profit_cents==75000 and r.profit_cents==185000 and r.allocated_cents==100000,"profit after allocation $1,100, $750 and $1,850 in all")
	var shares: Dictionary=Act.spread(100,{"a":1,"b":1,"c":1})
	check(shares.a+shares.b+shares.c==100 and shares.a==34,"an indivisible pool is spread to the cent: "+str(shares))
	check(Act.spread(100,{"a":0,"b":0}).is_empty(),"no drivers gives no rate")
	var none: Dictionary=Act.compare({"A":{"revenue_cents":1000,"variable_cents":400,"setups":0,"inspections":2}},{"setups":60000,"inspections":40000})
	check(none.unallocated=={"setups":60000} and none.rows[0].setup_cents==0 and none.rows[0].inspection_cents==40000,"a pool with zero drivers is shown unallocated, not invented: "+str(none))

func live_week() -> void:
	var m=Model.new()
	m.start_business(1)
	m.s.cap=24
	set_stock(m,0,80)
	for station in m.s.stations: station.process_minutes=1
	check(Act.valid_state(m.s) and Act.report(m,0).status=="no_pools","an old save has no pools and nothing is compared")
	check(Act.declare(m,0,600,400).begins_with("Week 1 pools") and Act.declare(m,0,1,1).contains("already") and Act.declare(m,0,-5,1).begins_with("Activity pools:"),"one declaration per week, whole dollars only")
	for i in 400: m.tick()
	var r: Dictionary=Act.report(m,0)
	check(r.status=="ok" and not r.rows.is_empty(),"orders delivered in the week are compared: "+str(r.status))
	if r.status!="ok": return
	var driven: int=0
	for row in r.rows: driven+=row.setup_cents
	check(driven==60000 or r.unallocated.has("setups"),"the setup pool is fully allocated or shown unallocated")
	check(r.allocated_cents+int(r.unallocated.get("setups",0))+int(r.unallocated.get("inspections",0))==100000,"allocated plus unallocated equals both pools")
	for row in r.rows: check(row.profit_cents==row.contribution_cents-row.allocated_cents,"%s profit = contribution - allocated" % row.name)
	by_customer(m)
	var copy: Dictionary=JSON.parse_string(JSON.stringify(m.s))
	check(m.validate_state() and Act.valid_state(copy) and Save.check_state(Save.normalize(copy)),"the section survives a save")
	var bad: Dictionary=copy.duplicate(true)
	bad.activity_pools.weeks.append(bad.activity_pools.weeks[0].duplicate(true))
	check(not Act.valid_state(bad),"a duplicate week is rejected")

## ACC-951: the same orders grouped by customer carry the same revenue and the same allocated pools.
func by_customer(m) -> void:
	var delivered: Array=m.s.jobs.filter(func(job): return job.status=="Delivered" and int(job.finished)<10080)
	var had: Variant=delivered[0].get("customer")
	delivered[0].customer="Acme"
	var products: Dictionary=Act.report(m,0)
	var customers: Dictionary=Act.report(m,0,"customer")
	var names: Array=customers.rows.map(func(row): return row.name)
	check("Acme" in names and "" in names,"a named customer has a row and orders without one share another: "+str(names))
	for field in ["revenue_cents","contribution_cents","setups","inspections"]:
		var sums: Array=[products,customers].map(func(report): return report.rows.reduce(func(sum, row): return sum+int(row[field]),0))
		check(sums[0]==sums[1],"customer and product totals agree on "+field)
	check(customers.allocated_cents==products.allocated_cents and customers.profit_cents==products.profit_cents,"customer margins allocate the same pools")
	if had==null: delivered[0].erase("customer")
	else: delivered[0].customer=had
