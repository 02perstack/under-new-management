extends "res://tests/test_case.gd"
## #136 (ACC-950): every statement figure traces to journal entries that add up to it, each entry keeps a stable
## kind and ref to its source, and the link survives a save and the CSV export. #101's $3,500 invoice and collection:
## revenue stays $3,500, receivables clear and the collection moves cash only.
const Model=preload("res://game/sim/simulation.gd")
const Desk=preload("res://game/ui/finance_surface.gd")
const Statements=preload("res://game/sim/statements.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Obs=preload("res://game/sim/period_observations.gd")
const Save=preload("res://game/sim/save_validation.gd")

class Host:
	var model

func every_figure(state: Dictionary, week: int, label: String) -> void:
	var report: Dictionary=Statements.week(state,week)
	check(report.available,label+": statements available")
	for row in Desk.FIGURES:
		var sum: int=0
		for entry in Desk.trace(state,week,row[0]): sum+=int(entry.cents)
		var shown: int=int(row[2])*Obs.pick(report,row[0])
		check(sum==shown,"%s week %d %s: entries add to %d, statement shows %d" % [label,week+1,row[0],sum,shown])

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	var job: Dictionary=m.s.jobs[0]
	job.price=3500
	m.deliver_order(job)
	check(Ledger.balance(m,"receivables")==350000 and Ledger.balance(m,"revenue")==-350000,"the invoice posts revenue and a receivable")
	m.s.minute=int(job.payment_due)
	var cash: int=Ledger.balance(m,"cash")
	m.advance_logistics()
	check(Ledger.balance(m,"receivables")==0 and Ledger.balance(m,"revenue")==-350000 and Ledger.balance(m,"cash")==cash+350000,"collection changes cash only")
	var revenue: Array=Desk.trace(m.s,0,"income.revenue")
	check(revenue.size()==1 and revenue[0].kind=="invoice" and revenue[0].ref=="order:0" and revenue[0].cents==350000,"revenue traces to the order's invoice: "+str(revenue))
	check(Desk.trace(m.s,0,"balance.assets.receivables").map(func(e): return e.kind)==["invoice","collect"],"receivables trace to the invoice and its collection")
	var host=Host.new()
	host.model=m
	var desk=Desk.new(host)
	check(desk.source(revenue[0]).contains("Order 01"),"the entry names its order: "+desk.source(revenue[0]))
	var csv: String=desk.trace_csv(0,"income.revenue")
	check(csv.begins_with("period,figure,minute,kind,ref,amount_usd,source\n") and csv.contains(",invoice,order:0,3500.00,"),"the export keeps the link: "+csv)
	every_figure(m.s,0,"after collection")
	# Live floor, equipment bought, a loan, then two weeks on: depreciation, unposted accruals and every cash class.
	m.s.cap=24
	for i in 400: m.tick()
	m.spend_to(5200,"equipment")
	Ledger.move(m,1000,"cash","loans","bridge","drill")
	every_figure(m.s,0,"live")
	m.s.minute=2*Ledger.WEEK_MINUTES+5
	m.spend(75,"upkeep")
	for week in 3: every_figure(m.s,week,"three weeks")
	check(Desk.trace(m.s,2,"income.depreciation").any(func(e): return e.kind=="depreciation"),"week three depreciates the purchase")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(m.s)))
	for at in [[0,"income.revenue"],[2,"balance.assets.cash"],[2,"balance.assets.equipment"]]:
		check(JSON.stringify(Desk.trace(saved,at[0],at[1]))==JSON.stringify(Desk.trace(m.s,at[0],at[1])),at[1]+" traces the same after a reload")
	print("Statement drill-down: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: every statement figure traces to its entries, before and after a reload.")
	else:
		for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)
