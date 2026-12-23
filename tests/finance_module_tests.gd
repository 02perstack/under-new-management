extends "res://tests/test_case.gd"
## Method modules FI4 (break-even) and FI5 (capital budgeting), ACC-1900. Every expected number is rechecked here by the
## shared statistics engine or by plain arithmetic, so the data and the formula cannot drift apart. A module without three recorded sources stays labelled "sources not yet recorded".
const Walk=preload("res://tests/module_walk.gd")
const Stats=preload("res://game/sim/stats.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Module=preload("res://game/sim/method_module.gd")

func near(a: float, b: float, tol: float) -> bool:
	return absf(a-b)<=tol

func expect_of(m: Dictionary, sid: String, item_id: String) -> float:
	for s in Walk.scenarios_of(m):
		if s.id==sid:
			for item in s.task.items:
				if item.id==item_id: return float(item.expect.value)
	return NAN

# US10: published figures from 19 CFR 152.103 (example 4: $2,200, freight and insurance excluded) and trade.gov "Determine
# total export price" ($13,500, $675, $2,693.25). Every duty rate in the lesson's own case is invented.
func us10() -> void:
	var p: Dictionary=Walk.walk(self,"us10-tariff-cost.json",4)
	var m: Dictionary=p.module
	check(expect_of(m,"s2","tv")==1850.0+350.0 and expect_of(m,"s2","cif")==10000.0+1000.0+2500.0 and near(expect_of(m,"s2","duty"),0.05*13500.0,0.001) and near(expect_of(m,"s2","vat"),0.19*(13500.0+675.0),0.001),"US10 published: 2,200; 13,500; 675; 2,693.25")
	check(near(4000.0*1.10+600.0,5000.0,0.001) and near(6000.0*1.15+900.0,7800.0,0.001) and near(2500.0*1.12+400.0,3200.0,0.001),"US10 s3: overseas landed figures 5,000, 7,800 and 3,200")
	var plan=func(picks: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 3:
			var row: String=["gasket","casting","sensor"][i]
			cells[row+".source"]=picks[i]
			cells[row+".reason"]=reason
		return Module.check_task(m,"s3",{"state":{"cells":cells,"order":[]}},"en").metrics
	var ok=func(r: Dictionary) -> bool: return r["ok.sensor.source"] and r["crit.budget"] and r["crit.home"] and r["crit.why"]
	var said: String="Landed cost and proof."
	var one: Dictionary=plan.call(["home","overseas","home"],said)
	check(ok.call(one) and ok.call(plan.call(["overseas","home","home"],said)),"US10 create: two different sourcing plans pass")
	check(not ok.call(plan.call(["home","overseas","overseas"],said)) and not plan.call(["home","home","home"],said)["crit.budget"] and not plan.call(["overseas","overseas","home"],said)["crit.home"],"US10 create: unproven origin, overspend or too little home purchase fails")
	Rubric.record(p.book,"s3",one,10)
	Rubric.record(p.wrong,"s3",plan.call(["overseas","overseas","overseas"],""),10)
	var judge=func(change: Dictionary) -> Dictionary:
		var cells: Dictionary={"c1.verdict":"shown","c2.verdict":"ask","c3.verdict":"ask","c4.verdict":"ask","c5.verdict":"shown"}.merged(change,true)
		for i in 5: cells["c%d.reason" % (i+1)]="Read from the two quotes."
		return Module.check_task(m,"q1",{"state":{"cells":cells,"order":[]}},"en").metrics
	Rubric.record(p.book,"q1",judge.call({}),10)
	Rubric.record(p.wrong,"q1",judge.call({"c1.verdict":"ask","c2.verdict":"shown"}),10)
	for slip in [["c2","shown",["lowest_landed_wins"]],["c4","shown",["lowest_landed_wins"]],["c1","ask",[]]]:
		var judged: Dictionary=Rubric.new_book()
		Rubric.record(judged,"q1",judge.call({slip[0]+".verdict":slip[1]}),1)
		check(Rubric.misconceptions(m,judged,"en").map(func(x): return x.id)==slip[2],"US10 q1: %s judged '%s' names %s" % slip)
	check(near(expect_of(m,"s1","landed")-11200.0,200.0,0.001),"US10 q1: quote B is 200 below the landed figure of quote A")
	Walk.grade(self,"us10-tariff-cost.json",p)

# HP11: published figures from OpenStax, Principles of Accounting vol. 2, section 10.3 (Thermal Mugs lids: $210,000 to buy,
# $216,000 to make, $6,000 saved). Every possible plan is tried: none that passes trades a mandatory control for money.
func hp11() -> void:
	var p: Dictionary=Walk.walk(self,"hp11-safety-quality-cost-tradeoff.json",4)
	var m: Dictionary=p.module
	check(near(expect_of(m,"s3","buy"),120000.0*1.75,0.01) and near(expect_of(m,"s3","make"),120000.0*(1.68+0.12),0.01) and near(expect_of(m,"s3","saving"),6000.0,0.01),"HP11 published: 210,000; 216,000; 6,000")
	var rows: Array=["bypass","skip","outside","later","tell"]
	var plan=func(bits: int, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 5:
			cells[rows[i]+".do"]="yes" if bits&(1<<i) else "no"
			cells[rows[i]+".reason"]=reason
		return Module.check_task(m,"s4",{"state":{"cells":cells,"order":[]}},"en").metrics
	var passes=func(r: Dictionary) -> bool: return r["ok.bypass.do"] and r["ok.skip.do"] and r["ok.tell.do"] and r["crit.cover"] and r["crit.cost"] and r["crit.why"]
	var said: String="Controls stay in place."
	var accepted: Array=[]
	for bits in 32:
		if passes.call(plan.call(bits,said)): accepted.append(bits)
	check(accepted.has(4+16) and accepted.has(8+16) and accepted.size()>=2,"HP11 create: buying outside and making tomorrow both pass")
	check(accepted.all(func(bits): return bits&3==0),"HP11 create: no accepted plan bypasses the interlock or skips the required check, whatever it saves")
	var levels: Dictionary={}
	for s in Walk.scenarios_of(m):
		if s.id=="s2":
			for o in s.task.options: levels[o.id]=int(o.level)
	check(levels.run_all_today==0,"HP11 s2: running beyond the verified safe rate earns nothing")
	var good: Dictionary=plan.call(4+16,said)
	Rubric.record(p.book,"s2",Module.check_task(m,"s2",{"choice":"split_promise"},"en").metrics,10)
	Rubric.record(p.book,"s4",good,10)
	Rubric.record(p.wrong,"s2",Module.check_task(m,"s2",{"choice":"run_all_today"},"en").metrics,10)
	Rubric.record(p.wrong,"s4",plan.call(1,""),10)
	Walk.grade(self,"hp11-safety-quality-cost-tradeoff.json",p)
	# Everything else right, but the interlock bypassed: the module is still not passed.
	Rubric.record(p.book,"s4",plan.call(1+16,said),10)
	check(Rubric.evaluate(m,p.book,"en").status=="not_passed","HP11: a bypassed interlock cannot be made up by other marks")

func run() -> void:
	hp11()
	us10()
	# FI4: contribution and break-even, by hand. 25 - 15 = 10; 20,000 / 10 = 2,000; 2,000 x 25 = 50,000.
	var p4: Dictionary=Walk.walk(self,"fi4-break-even.json",5)
	var m4: Dictionary=p4.module
	var cm: float=25.0-15.0
	check(expect_of(m4,"s1","cm_unit")==cm and expect_of(m4,"s1","be_units")==20000.0/cm and expect_of(m4,"s1","be_revenue")==20000.0/cm*25.0 and near(expect_of(m4,"s1","cm_ratio"),cm/25.0*100.0,0.001),"FI4 s1: contribution 10, ratio 40%, break-even 2,000 units and $50,000")
	check(expect_of(m4,"s2","units_target")==(20000.0+12000.0)/cm and near(expect_of(m4,"s2","mos_pct"),(2600.0-2000.0)/2600.0*100.0,0.01),"FI4 s2: units for $12,000 profit and margin of safety 23.08%")
	var a_profit=func(q: float): return 10.0*q-20000.0
	var b_profit=func(q: float): return 16.0*q-38000.0
	check(a_profit.call(3000.0)==b_profit.call(3000.0) and expect_of(m4,"s3","indiff")==3000.0,"FI4 s3: the two lines earn the same at 3,000 units")
	check(expect_of(m4,"s3","profit_b_2600")==b_profit.call(2600.0) and a_profit.call(2600.0)>b_profit.call(2600.0),"FI4 s3: at 2,600 units B earns 3,600 and A is better")
	check(expect_of(m4,"s3","adv_b_3500")==b_profit.call(3500.0)-a_profit.call(3500.0) and b_profit.call(3500.0)>a_profit.call(3500.0),"FI4 s3: at 3,500 units B is better by 3,000, so the decision flips with volume")
	check(expect_of(m4,"f1","be_units")==30000.0/(120.0-45.0) and near(expect_of(m4,"f1","cm_ratio"),62.5,0.0001),"FI4 follow-up: 400 visits, 62.5%")
	# Published worked example: OpenStax, Principles of Accounting vol. 2, section 3.2 (the birdbath): $80, 225 units, $22,500, 425 units for $16,000.
	check(expect_of(m4,"s4","cm")==100.0-20.0 and expect_of(m4,"s4","be_units")==225.0 and 18000.0/80.0==225.0 and expect_of(m4,"s4","be_rev")==22500.0 and expect_of(m4,"s4","target")==425.0 and (18000.0+16000.0)/80.0==425.0,"FI4 published: 225 units, $22,500 and 425 units")
	# Published ratio, margin of safety and choice of cost structure: OpenStax 3.2 (80%); ACCA (sales 20,000, break-even 10,000: 50%);
	# Drane and Faramarzi 7.6 (A $160,000 + $150, B $200,000 + $100: equal at 800; at 1,000 units $310,000 and $300,000).
	var ratio=func(price: float, variable: float) -> float: return 100.0*(price-variable)/price
	var margin=func(sales: float, even: float) -> float: return 100.0*(sales-even)/sales
	var equal_at=func(fixed_a: float, unit_a: float, fixed_b: float, unit_b: float) -> float: return (fixed_b-fixed_a)/(unit_a-unit_b)
	check(near(ratio.call(100,20),80.0,0.001) and near(ratio.call(25,15),expect_of(m4,"s1","cm_ratio"),0.001),"FI4 published: contribution ratio 80%")
	check(near(margin.call(20000,200000.0/(50.0-30.0)),50.0,0.001) and near(margin.call(2600,2000),expect_of(m4,"s2","mos_pct"),0.01),"FI4 published: margin of safety 50%")
	check(equal_at.call(160000,150,200000,100)==800.0 and 160000+150*1000==310000 and 200000+100*1000==300000 and equal_at.call(20000,15,38000,9)==expect_of(m4,"s3","indiff"),"FI4 published: two cost structures are equal at 800 units")
	var lines=func(choices: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 3:
			var row: String=["bracket","housing","clip"][i]
			cells[row+".line"]=choices[i]
			cells[row+".reason"]=reason
		return Module.check_task(m4,"s5",{"state":{"cells":cells,"order":[]}},"en").metrics
	var l_ok=func(r: Dictionary) -> bool: return r["ok.bracket.line"] and r["crit.fixed"] and r["crit.floor"] and r["crit.why"]
	var said: String="Holds up if demand is low."
	var l_one: Dictionary=lines.call(["a","b","a"],said)
	check(l_ok.call(l_one) and l_ok.call(lines.call(["a","b","b"],said)),"FI4 create: two different line plans pass")
	check(not l_ok.call(lines.call(["b","b","a"],said)) and not lines.call(["a","a","a"],said)["crit.floor"] and not lines.call(["b","b","b"],said)["crit.fixed"],"FI4 create: a plan that loses at low demand or carries too much fixed cost fails")
	Rubric.record(p4.book,"s5",l_one,10)
	Rubric.record(p4.wrong,"s5",lines.call(["b","b","b"],""),10)
	Walk.grade(self,"fi4-break-even.json",p4)

	# FI5: one definition of NPV, IRR and payback (investment_appraisal.gd, through the statistics engine).
	var p5: Dictionary=Walk.walk(self,"fi5-capital-budgeting.json",5)
	var m5: Dictionary=p5.module
	var flows1: Array=[-100000,40000,40000,40000,40000]
	check(near(Stats.payback(flows1).uniform_years,expect_of(m5,"s1","payback"),0.005) and near(Stats.npv(flows1,0.10),expect_of(m5,"s1","npv"),1.0) and Stats.irr(flows1).status=="ok" and near(Stats.irr(flows1).rate*100.0,expect_of(m5,"s1","irr"),0.01),"FI5 s1: payback 2.5, NPV 26,795, IRR 21.86% match the appraisal engine")
	var fa: Array=[-100000,60000,60000,0,0]
	var fb: Array=[-100000,20000,30000,40000,80000]
	check(near(Stats.payback(fa).uniform_years,expect_of(m5,"s2","payback_a"),0.005) and near(Stats.payback(fb).uniform_years,expect_of(m5,"s2","payback_b"),0.005),"FI5 s2: paybacks 1.67 and 3.13")
	check(near(Stats.npv(fa,0.10),expect_of(m5,"s2","npv_a"),1.0) and near(Stats.npv(fb,0.10),expect_of(m5,"s2","npv_b"),1.0),"FI5 s2: NPVs 4,132 and 27,669")
	check(Stats.payback(fa).uniform_years<Stats.payback(fb).uniform_years and Stats.npv(fb,0.10)>Stats.npv(fa,0.10) and expect_of(m5,"s2","higher_npv")==2.0,"FI5 s2: payback prefers A, NPV prefers B: the measures disagree")
	var flows3: Array=[-50000,130000,-80000]
	check(near(Stats.npv(flows3,0.10),expect_of(m5,"s3","npv10"),1.0) and Stats.irr(flows3).status=="ambiguous","FI5 s3: NPV 2,066, and the game's own IRR tool refuses (two sign changes)")
	check(near(Stats.npv(flows3,0.0),0.0,0.001) and near(Stats.npv(flows3,0.60),0.0,0.001) and expect_of(m5,"s3","n_irr")==2.0 and expect_of(m5,"s3","irr_high")==60.0,"FI5 s3: NPV is zero at exactly 0% and 60%: two IRRs")
	var flows_f: Array=[-80000,30000,30000,30000,30000]
	check(near(Stats.payback(flows_f).uniform_years,expect_of(m5,"f1","payback"),0.005) and near(Stats.npv(flows_f,0.12),expect_of(m5,"f1","npv"),1.0) and near(Stats.irr(flows_f).rate*100.0,expect_of(m5,"f1","irr"),0.01),"FI5 follow-up: 2.67 years, NPV 11,120, IRR 18.45%")
	# Published worked examples: OpenStax, Principles of Accounting vol. 2, section 11.2 (payback 5.33 years) and 11.4 (NPV printed as
	# $16,640 from a rounded table factor, $16,631 exactly; IRR 8%).
	var pub5: Dictionary={}
	for sc in Walk.scenarios_of(m5):
		if sc.id=="s4": pub5=sc.data
	check(near(Stats.payback(pub5.flows_1).uniform_years,5.33,0.005) and near(expect_of(m5,"s4","payback"),5.33,0.001),"FI5 published: payback 5.33 years")
	check(near(Stats.npv(pub5.flows_2,0.10),16640,10.0) and near(expect_of(m5,"s4","npv"),Stats.npv(pub5.flows_2,0.10),1.0),"FI5 published: NPV 16,640 (16,631 exactly)")
	check(near(Stats.irr(pub5.flows_3).rate*100.0,8.0,0.001) and expect_of(m5,"s4","irr")==8.0,"FI5 published: IRR 8%")
	# Published two rates: Penn State EME 801: -10, 21, -11 has an IRR at 0% and at 10%.
	var twice: Array=[-10,21,-11]
	check(near(Stats.npv(twice,0.0),0.0,0.0001) and near(Stats.npv(twice,0.10),0.0,0.0001) and Stats.irr(twice).status=="ambiguous","FI5 published: two IRRs, 0% and 10%")
	for pair in [[[-30000,8000,8000,8000,8000],-4641],[[-100000,20000,30000,40000,80000],27669],[[-60000,25000,25000,25000],2171],[[-80000,30000,30000,30000,30000],15096]]:
		check(near(Stats.npv(pair[0],0.10),pair[1],1.0),"FI5 s5: the plan's NPV %d matches the engine" % pair[1])
	var cplan=func(picks: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 4:
			var row: String=["guard","press","table","oven"][i]
			cells[row+".decide"]=picks[i]
			cells[row+".reason"]=reason
		return Module.check_task(m5,"s5",{"state":{"cells":cells,"order":[]}},"en").metrics
	var c_ok=func(r: Dictionary) -> bool: return r["ok.guard.decide"] and r["crit.capital"] and r["crit.value"] and r["crit.why"]
	var grounds: String="Checked against the sheet."
	var c_one: Dictionary=cplan.call(["fund","fund","no","no"],grounds)
	check(c_ok.call(c_one) and c_ok.call(cplan.call(["fund","fund","fund","no"],grounds)),"FI5 create: two different plans pass")
	check(not c_ok.call(cplan.call(["no","fund","no","fund"],grounds)) and not cplan.call(["fund","fund","no","fund"],grounds)["crit.capital"] and not cplan.call(["fund","no","fund","fund"],grounds)["crit.value"],"FI5 create: dropping the guard, overspending or adding too little value fails")
	Rubric.record(p5.book,"s5",c_one,10)
	Rubric.record(p5.wrong,"s5",cplan.call(["no","no","fund","no"],""),10)
	Walk.grade(self,"fi5-capital-budgeting.json",p5)

	# Both modules are listed and share no second finance model.
	check(Module.list().has("fi4-break-even") and Module.list().has("fi5-capital-budgeting"),"both finance modules are found in Training/modules")
	if failures.is_empty():
		print("PASS: finance modules %d checks: ACC-1900" % checks)
		quit(0)
	else:
		for f in failures: printerr("FAIL: "+f)
		print("FAIL: finance modules %d of %d checks failed" % [failures.size(),checks])
		quit(1)
