extends "res://tests/test_case.gd"
## #137 (ACC-790): standard cost frozen before production and four variances at actual output. Issue fixtures:
## 100 good units, standard 200 kg at $5 and 50 h at $24, actual 220 kg at $6 and 55 h at $26.
const Model=preload("res://game/sim/simulation.gd")
const Std=preload("res://game/sim/standard_cost.gd")
const Save=preload("res://game/sim/save_validation.gd")

func run() -> void:
	fixtures()
	live_order()
	print("Standard cost: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: standard cost fixtures, favourable and zero-usage signs, frozen standard and live order variances.")
	else:
		for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)

func fixtures() -> void:
	# Units are kg and minutes here; prices and rates in cents.
	var std: Dictionary={"units":[200,0,0],"prices":[500,0,0],"minutes":3000,"rate":40}   # 50 h = 3000 min at $24/h = 40 cents a minute
	var v: Dictionary=Std.compute(std,{"units":[220,0,0],"material_cents":132000,"minutes":3300,"labour_cents":143000})
	check(v.standard_cents==220000 and v.actual_cents==275000,"standard $2,200 and actual $2,750")
	check(v.rows[0].cents==22000 and v.rows[1].cents==10000,"materials price $220 and usage $100 adverse")
	check(v.rows[2].cents==11000 and v.rows[3].cents==12000,"labour rate $110 and efficiency $120 adverse: "+str(v.rows))
	check(v.variance_cents==55000 and v.reconciles,"the four variances sum to $550 adverse")
	var good: Dictionary=Std.compute(std,{"units":[180,0,0],"material_cents":81000,"minutes":2700,"labour_cents":100000})
	check(good.rows[0].cents==-9000 and good.rows[1].cents==-10000 and good.rows[2].cents==-8000 and good.rows[3].cents==-12000 and good.reconciles,"favourable variances are negative and reconcile: "+str(good.rows))
	var zero: Dictionary=Std.compute(std,{"units":[200,0,0],"material_cents":100000,"minutes":3000,"labour_cents":120000})
	check(zero.rows.all(func(r): return r.cents==0) and zero.variance_cents==0 and Std.kind(0)=="on standard","zero usage change gives zero variances")

func live_order() -> void:
	var m=Model.new()
	m.start_business(1)
	m.s.cap=24
	set_stock(m,0,0) # bought lots carry their cost; opening stock does not
	for i in 2: m.buy_material(0)
	for station in m.s.stations: station.process_minutes=1
	check(Std.valid_state(m.s) and not m.s.has(Std.KEY),"an old save has no section and is valid")
	check(Std.variances(m,0).status=="no_standard","no frozen standard, no variance invented")
	check(Std.freeze(m,0).begins_with("Order 1 standard frozen") and Std.freeze(m,0).contains("already has"),"a standard freezes once")
	var e: Dictionary=Std.entry(m,0)
	check(e.units==m.order_bill(m.s.jobs[0]).slice(0,3) and e.minutes>0 and e.rate>0,"the standard is the bill and operation minutes")
	check(Std.freeze(m,99)=="Choose an order.","an unknown order is refused")
	check(Std.variances(m,0).status=="in_progress","an unfinished order is in progress")
	var guard: int=0
	while m.s.jobs[0].status!="Delivered" and guard<3000:
		if m.shift_ended(): m.next_business_shift()
		m.tick()
		guard+=1
	var job: Dictionary=m.s.jobs[0]
	check(job.status=="Delivered","the order was delivered: "+job.status)
	check(Std.freeze(m,0).contains("already has") and Std.freeze(m,1).is_empty()==false,"later orders freeze only before they start or finish")
	var v: Dictionary=Std.variances(m,0)
	check(v.status=="ok" and v.reconciles,"live variances reconcile: "+str(v))
	check(job.get("material_cents",0)>0 and job.get("direct_minutes",0)>0,"the order recorded its actual material cents and direct minutes")
	check(not v.material_unpriced,"bought material carries a recorded cost")
	var sum: int=0
	for r in v.rows: sum+=int(r.cents)
	check(sum==v.actual_cents-v.standard_cents,"price + usage + rate + efficiency = actual - standard")
	var copy: Dictionary=JSON.parse_string(JSON.stringify(m.s))
	check(m.validate_state() and Std.valid_state(copy) and Save.check_state(Save.normalize(copy)),"the section survives a save")
	var bad: Dictionary=copy.duplicate(true)
	bad.standard_costs.orders.append(bad.standard_costs.orders[0].duplicate(true))
	check(not Std.valid_state(bad),"a duplicate order is rejected")
	bad=copy.duplicate(true)
	bad.standard_costs.orders[0].minutes=-1
	check(not Std.valid_state(bad),"negative standard minutes are rejected")
