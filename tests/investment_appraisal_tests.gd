extends "res://tests/test_case.gd"
## Investment appraisal against independent Python (plain bisection, direct sums) results.
const Model=preload("res://game/sim/simulation.gd")
const Appraisal=preload("res://game/sim/investment_appraisal.gd")
const BoardPack=preload("res://game/sim/board_pack.gd")
const Ledger=preload("res://game/sim/ledger.gd")

func near(a: float, b: float, eps: float=1e-6) -> bool:
	return absf(a-b)<eps

func run() -> void:
	var a: Array=[-10000,4500,4500,4500]
	var r: Dictionary=Appraisal.appraise(a,1000)
	check(near(r.npv,1190.834,1e-3) and near(r.irr.rate,0.16648741726482197,1e-9) and r.payback.year==3 and near(r.payback.uniform_years,2.2222222222222223),"reference case: NPV, IRR, payback")
	check(near(r.sensitivity.npv_low,npv_ref(a,0.08)) and near(r.sensitivity.npv_high,npv_ref(a,0.12)),"sensitivity is NPV at rate +/- 2 points")
	var b: Dictionary=Appraisal.appraise([-100,60,60],1000)
	check(near(b.npv,4.132231404958674) and near(b.irr.rate,0.13066238629180738,1e-9) and b.payback.year==2 and near(b.payback.uniform_years,1.6666666666666667),"second case")
	check(near(Appraisal.appraise([-100,60,60],0).npv,20.0),"zero discount rate sums the flows")
	var loss: Dictionary=Appraisal.appraise([-100,30,30,30],1000)
	check(near(loss.npv,-25.39444,1e-4) and near(loss.irr.rate,-0.05088544137262058,1e-9) and loss.payback.year==-1,"loss case has a negative IRR and no payback")
	check(Appraisal.appraise([-100,-10,-10],1000).irr.status=="none","all-negative flows have no IRR")
	check(Appraisal.appraise([-100,230,-132],1000).irr.status=="ambiguous","two sign changes: IRR reported ambiguous, not picked")
	check(Appraisal.appraise([100,50],1000).has("error") and Appraisal.appraise([-100],1000).has("error") and Appraisal.appraise([-100,5],-1).has("error"),"bad inputs are refused")
	# Published payback: OpenStax, Principles of Accounting vol. 2, Managerial Accounting (2019), section 11.2.
	check(near(Appraisal.payback([-40000,10000,10000,5000,5000,7500,7500]).uniform_years,5.33,0.005),"OpenStax 11.2 partial year: 5.33 years")
	check(near(Appraisal.payback([-150000,10000,20000,20000,15000,15000,20000,20000,20000,20000]).uniform_years,8.5),"OpenStax 11.2 uneven flows: 8.5 years")
	# Published NPV, same book, section 11.4. It prints $16,640 and $7,860 using three-decimal annuity factors (3.791,
	# 5.786); the unrounded sums are $16,631.47 and $7,863.73.
	check(near(Appraisal.npv([-135000,40000,40000,40000,40000,40000],0.10),16640.0,10.0),"OpenStax 11.4: NPV 16,640 to table rounding")
	check(near(Appraisal.npv([-50000,10000,10000,10000,10000,10000,10000,10000],0.05),7860.0,5.0),"OpenStax 11.4: NPV 7,860 to table rounding")
	# Published present cost with salvage: S. Duran, METU IE347 lecture notes, week 4, "Equal-life alternatives": electric,
	# gas and solar machines at 10% over 5 years print -5,787.54, -5,936.245 and -6,127.45 (four-decimal factors).
	var electric: float=Appraisal.life_cycle_cost([2500,900,900,900,900,900],0.10,200)
	var gas: float=Appraisal.life_cycle_cost([3500,700,700,700,700,700],0.10,350)
	var solar: float=Appraisal.life_cycle_cost([6000,50,50,50,50,50],0.10,100)
	check(near(electric,5787.54,0.05) and near(gas,5936.245,0.05) and near(solar,6127.45,0.05) and electric<gas and gas<solar,"METU life-cycle example")
	# Issue 984 comparison, independent sums: A 14,973.70, B 14,947.41; one 500 repair in year 2 adds 413.22 to B.
	var cost_a: float=Appraisal.life_cycle_cost([10000,2000,2000,2000],0.10)
	var cost_b: float=Appraisal.life_cycle_cost([5000,4000,4000,4000],0.10)
	check(near(cost_a,14973.70,0.005) and near(cost_b,14947.41,0.005) and cost_b<cost_a,"B is cheaper over three years")
	var repaired: float=Appraisal.life_cycle_cost([5000,4000,4500,4000],0.10)
	check(near(repaired-cost_b,413.22,0.005) and repaired>cost_a,"one repair makes A cheaper")
	check(is_nan(Appraisal.npv([-100,121],-1.0)) and is_nan(Appraisal.npv([-100,121],-2.0)) and near(Appraisal.npv([-100,121],-0.5),142.0),"a discount rate of -100% or below is invalid, not zero")
	check(is_nan(Appraisal.npv([-100,INF],0.1)) and is_nan(Appraisal.npv([-100,5],NAN)) and Appraisal.irr([-100,NAN]).status=="none" and Appraisal.payback([-100,INF]).year==-1,"non-finite flows give no figure")
	check(is_nan(Appraisal.life_cycle_cost([],0.1)) and is_nan(Appraisal.life_cycle_cost([100],0.1,INF)),"no costs or endless salvage: no figure")
	var m=Model.new()
	m.start_business(1)
	var before: String=JSON.stringify(m.s)
	check(Appraisal.valid_state(m.s) and not m.s.has("appraisals"),"an old save has no section and is valid")
	check(Appraisal.decide(m,"buy",[1,2],1000,true).begins_with("buy approved"),"decision recorded")
	check(m.s.appraisals.decisions[0].flows[0]<0 and m.s.appraisals.decisions[0].rate_bp==1000,"decision keeps its assumptions")
	var reload=Model.new()
	reload.s=JSON.parse_string(JSON.stringify(m.s))
	check(Appraisal.valid_state(reload.s) and reload.s.appraisals.decisions[0].rate_bp==1000 and int(reload.s.appraisals.decisions[0].npv_cents)==m.s.appraisals.decisions[0].npv_cents,"section survives save and reload")
	check(Appraisal.decide(m,"nonsense",[1],1000,true).contains("Choose") and m.s.appraisals.decisions.size()==1,"unknown option refused")
	# Realised return from the ledger (criterion 3).
	check(Appraisal.realised(m,0).status=="absent" and Appraisal.review(m,0).begins_with("No realised"),"no time passed: no realised return invented")
	for i in 400: m.tick()
	Ledger.post_accruals(m)
	var real: Dictionary=Appraisal.realised(m,0)
	var cash_rows: int=0
	for entry in m.s.ledger.entries:
		for line in entry.lines: if line.account=="cash": cash_rows+=int(line.debit_cents)-int(line.credit_cents)
	check(real.status=="ok" and not real.shared and real.cash_cents==cash_rows,"realised cash is the ledger cash movement since approval")
	check(Appraisal.review(m,0).contains("reviewed") and Appraisal.review(m,0).contains("reviewed") and m.s.appraisals.decisions[0].reviews.size()==2,"repeated reviews are kept")
	# Campaign ticks stop at shift end, so later minutes are set directly and cash is posted through the ledger's own path.
	m.s.minute=250
	Ledger.move(m,120.0,"cash","revenue","sale","epoch-a")
	m.s.minute=300
	Appraisal.decide(m,"repair",[1,2],1000,true)
	m.s.minute=400
	Ledger.move(m,30.0,"cash","revenue","sale","epoch-b")
	m.s.minute=450
	var r0: Dictionary=Appraisal.realised(m,0)
	var r1: Dictionary=Appraisal.realised(m,1)
	check(r0.shared and r0.to==300 and r1.from==300 and r0.cash_cents==BoardPack.totals(m,0,299).cash and Appraisal.review(m,0).contains("own epoch"),"a project owns only the cash up to the next approval")
	check(r1.cash_cents==BoardPack.totals(m,300,450).cash and r0.cash_cents+r1.cash_cents==BoardPack.totals(m,0,450).cash,"epochs partition the ledger cash: nothing counted for two projects")
	check(r0.later_shared_cents==r1.cash_cents and r1.baseline=="ok" and r1.baseline_cents==BoardPack.totals(m,150,299).cash and r1.incremental_cents==r1.cash_cents-r1.baseline_cents and r1.cash_cents==3000,"incremental return is epoch cash against the equal-length window before approval")
	check(r0.baseline=="absent" and not r0.has("incremental_cents"),"approved at minute 0: no baseline invented")
	Appraisal.decide(m,"buy",[1,2],1000,true)
	check(Appraisal.realised(m,2).status=="absent" and Appraisal.realised(m,1).to==450,"a project approved now has no return yet; the earlier one ends its epoch at that approval")
	Appraisal.decide(m,"repair",[1,2],1000,true)
	m.s.minute=500
	check(Appraisal.realised(m,2).status=="joint" and Appraisal.review(m,2).begins_with("No realised") and Appraisal.realised(m,3).status=="ok","two approvals in the same minute cannot split the cash")
	Appraisal.decide(m,"lease",[1,2],1000,false)
	check(Appraisal.realised(m,4).status=="none" and Appraisal.review(m,4).begins_with("No realised"),"a declined option has no realised return")
	var again=Model.new()
	again.s=JSON.parse_string(JSON.stringify(m.s))
	check(Appraisal.valid_state(again.s) and again.s.appraisals.decisions[0].reviews.size()==3 and again.s.appraisals.decisions[1].get("reviews",[]).size()==0,"reviews survive save and reload")
	again.s.appraisals.decisions[0].reviews[0].shared="yes"
	check(not Appraisal.valid_state(again.s),"corrupt review rejected")
	check(before!=JSON.stringify(m.s),"sanity")
	if failures.is_empty(): print("Investment appraisal: %d checks, 0 failures." % checks)
	else: for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)

func npv_ref(f: Array, rate: float) -> float:
	var t: float=0.0
	for i in f.size(): t+=float(f[i])/pow(1.0+rate,i)
	return t

