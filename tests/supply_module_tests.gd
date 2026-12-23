extends "res://tests/test_case.gd"
## Method modules SU1 (reorder point, safety stock, EOQ), SU2 (ABC and XYZ), SU3 (demand forecasting) and SU4 (forecast
## accuracy and bias), ACC-1901. Expected numbers are rechecked by the shared statistics engine; the stock-out replays stored
## in the scenarios are rerun here. Nothing scored uses a random number. A module without three recorded sources stays labelled "sources not yet recorded".
const Walk=preload("res://tests/module_walk.gd")
const Stats=preload("res://game/sim/stats.gd")
const Trial=preload("res://game/sim/reorder_trial.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Module=preload("res://game/sim/method_module.gd")

func near(a: float, b: float, tol: float) -> bool:
	return absf(a-b)<=tol

func scenario_of(m: Dictionary, sid: String) -> Dictionary:
	for s in Walk.scenarios_of(m):
		if s.id==sid: return s
	return {}

func expect_of(m: Dictionary, sid: String, item_id: String) -> float:
	for item in scenario_of(m,sid).task.items:
		if item.id==item_id: return float(item.expect.value)
	return NAN

func replay_ok(m: Dictionary, sid: String) -> bool:
	var c: Dictionary=scenario_of(m,sid).data.consequence
	var last_short: int=1<<30
	var last_held: float=-1.0
	for p in c.policies:
		var r: Dictionary=Trial.run(c.demand,c.leads,int(p.reorder_point),int(c.quantity),int(c.start_stock))
		if r.stockout_units!=p.stockout_units or r.stockout_days!=p.stockout_days or r.orders!=p.orders or not near(r.avg_on_hand,float(p.avg_on_hand),0.01): return false
		if r.stockout_units>last_short or r.avg_on_hand<last_held: return false # more buffer: fewer stock-outs, more stock held
		last_short=r.stockout_units
		last_held=r.avg_on_hand
	return true

## CM5: published case is Caplice, MIT ESD.260J Lecture 11 (2006), slides 18 and 24: safety stock 330, 423 and 601 units at 90, 95 and 99%,
## priced at the lecture's own v=$250 and r=10% (slide 18).
func cm5() -> void:
	var p: Dictionary=Walk.walk(self,"cm5-service-level.json",5)
	var m: Dictionary=p.module
	check(near(expect_of(m,"s4","cost95"),423*250*0.1,0.1) and near(expect_of(m,"s4","extra99"),(601-423)*250*0.1,0.1) and near(Stats.reorder_policy(250,1316.0/sqrt(52.0),2,0,0.99).safety_stock,601,2.0),"CM5 published: $10,575 at 95% and $4,450 more for 99%")
	# Published share on time: Goncalves, Fiix, 2023: 250 of 300 orders is 83.3%. The same sum gives this module's desk figures.
	var on_time=func(met: float, due: float) -> float: return 100.0*met/due
	check(near(on_time.call(250,300),83.3,0.05) and near(on_time.call(18,20),expect_of(m,"s1","response_pct"),0.01) and near(on_time.call(15,20),expect_of(m,"s1","resolution_pct"),0.01),"CM5 published: 83.3% on time, and the case's own 90% and 75%")
	var plan=func(targets: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 3:
			var row: String=["fault","order","billing"][i]
			cells[row+".target"]=targets[i]
			cells[row+".reason"]=reason
		return Module.check_task(m,"s5",{"state":{"cells":cells,"order":[]}},"en").metrics
	var passes=func(r: Dictionary) -> bool: return r["ok.fault.target"] and r["crit.budget"] and r["crit.misses"] and r["crit.why"]
	var why: String="Keeps the safety queue covered."
	var one: Dictionary=plan.call(["t95","t95","t80"],why)
	check(passes.call(one) and passes.call(plan.call(["t95","t80","t95"],why)),"CM5 create: two different promise sets pass")
	check(not passes.call(plan.call(["t90","t95","t95"],why)) and not plan.call(["t95","t95","t95"],why)["crit.budget"] and not plan.call(["t95","t80","t80"],why)["crit.misses"],"CM5 create: an unsafe, unaffordable or too-weak set fails")
	Rubric.record(p.book,"s3",Module.check_task(m,"s3",{"choice":"cohort_with_plan"},"en").metrics,10)
	Rubric.record(p.wrong,"s3",Module.check_task(m,"s3",{"choice":"closed_only"},"en").metrics,10)
	Rubric.record(p.book,"s5",one,10)
	Rubric.record(p.wrong,"s5",plan.call(["t80","t80","t80"],""),10)
	Walk.grade(self,"cm5-service-level.json",p)

## HP5: published buffer is Paredes Rodríguez et al., Ingeniería 27(1), 2022, Table II item 3 (36 a week, 3 weeks): yellow 108, green 72,
## red 57. The tops of yellow (165) and green (237) are our sums of the printed zones.
func hp5() -> void:
	var p: Dictionary=Walk.walk(self,"hp5-demand-driven-buffers.json",5)
	var m: Dictionary=p.module
	check(expect_of(m,"p1","yellow")==108 and expect_of(m,"p1","green")==72 and expect_of(m,"p1","red")==57 and ceilf(36*3*0.3*1.75)==57 and expect_of(m,"p1","top_yellow")==57+108 and expect_of(m,"p1","top_green")==57+108+72,"HP5 published: zones 57, 108, 72; tops 165 and 237")
	for row in [[15,40,70,55],[25,50,90,65]]:
		check(row[0]<=row[1] and row[2]-row[0]==row[3],"HP5 s4: full order %d" % row[3])
	check(15+26>40 and 25+26>50 and 26*20==520 and 26*10==260 and 55*20==1100 and 65*10==650,"HP5 s4: the smaller orders clear top of yellow and the costs add up")
	var orders=func(picks: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 3:
			var row: String=["seal","filter","belt"][i]
			cells[row+".order"]=picks[i]
			cells[row+".reason"]=reason
		return Module.check_task(m,"s4",{"state":{"cells":cells,"order":[]}},"en").metrics
	var o_ok=func(r: Dictionary) -> bool: return r["ok.seal.order"] and r["ok.filter.order"] and r["ok.belt.order"] and r["crit.cash"] and r["crit.why"]
	var grounds: String="Trigger and cash checked."
	var one: Dictionary=orders.call(["full","part","none"],grounds)
	check(o_ok.call(one) and o_ok.call(orders.call(["part","full","none"],grounds)),"HP5 create: two different order plans pass")
	check(not o_ok.call(orders.call(["full","none","none"],grounds)) and not orders.call(["full","full","none"],grounds)["crit.cash"] and not o_ok.call(orders.call(["part","part","full"],grounds)),"HP5 create: skipping a due part, overspending or ordering an untriggered part fails")
	Rubric.record(p.book,"s3",Module.check_task(m,"s3",{"choice":"buffer"},"en").metrics,10)
	Rubric.record(p.wrong,"s3",Module.check_task(m,"s3",{"choice":"wait"},"en").metrics,10)
	Rubric.record(p.book,"s4",one,10)
	Rubric.record(p.wrong,"s4",orders.call(["none","none","full"],""),10)
	Walk.grade(self,"hp5-demand-driven-buffers.json",p)

func run() -> void:
	hp5()
	# SU1
	var p1: Dictionary=Walk.walk(self,"su1-reorder-eoq.json",5)
	var m1: Dictionary=p1.module
	check(near(Stats.eoq(12000,50,2),expect_of(m1,"s1","eoq"),0.05) and near(Stats.eoq(12000,50,2),774.5967,0.001),"SU1 s1: EOQ sqrt(2 x 12,000 x 50 / 2) = 774.6")
	var q: float=Stats.eoq(12000,50,2)
	check(near(12000.0/q*50.0+q/2.0*2.0,expect_of(m1,"s1","total_cost"),0.05) and near(12000.0/500.0*50.0+500.0/2.0*2.0,expect_of(m1,"s1","cost_at_500"),0.001),"SU1 s1: total cost 1,549.2 at the EOQ and 1,700 at 500")
	var rp: Dictionary=Stats.reorder_policy(40,8,5,0,0.95)
	check(near(rp.safety_stock,expect_of(m1,"s2","safety"),0.05) and near(rp.reorder_point,expect_of(m1,"s2","rop"),0.05) and near(rp.z,1.645,0.001),"SU1 s2: safety stock 29.4 and reorder point 229.4 at 95%")
	var rl: Dictionary=Stats.reorder_policy(40,8,5,2,0.95)
	check(near(rl.lead_time_demand_sd,expect_of(m1,"s3","sd_lt"),0.01) and near(rl.safety_stock,expect_of(m1,"s3","safety"),0.05) and near(rl.reorder_point,expect_of(m1,"s3","rop"),0.05),"SU1 s3: sd 82.0, safety stock 134.8, reorder point 334.8 with a variable lead time")
	check(replay_ok(m1,"s2") and replay_ok(m1,"s3"),"SU1: the stored 60-day replays match the replay engine: more buffer, fewer stock-outs, more stock held")
	check(Trial.run([5],[1],10,5,0).stockout_units==5 and Trial.run([],[1],1,1,1).has("error") and Trial.run([5],[1],10,5,0)==Trial.run([5],[1],10,5,0),"the replay is deterministic and refuses bad input")
	check(near(Stats.eoq(5000,30,0.25*12.0),expect_of(m1,"f1","eoq"),0.05) and near(5000.0/Stats.eoq(5000,30,3),expect_of(m1,"f1","orders"),0.05),"SU1 follow-up: EOQ 316.2 and 15.8 orders a year")
	# Published worked case: Caplice, MIT ESD.260J Lecture 11 (2006), slides 18 and 24: EOQ 228; safety stock 217, 330, 423 and 601 at 80, 90, 95 and 99%
	# (the slides round z to two decimals, hence the tolerance).
	check(near(Stats.eoq(13000,50,25),228,0.5),"SU1 published: EOQ 228")
	for pair in [[0.80,217],[0.90,330],[0.95,423],[0.99,601]]:
		var mit: Dictionary=Stats.reorder_policy(13000.0/52.0,1316.0/sqrt(52.0),2,0,pair[0])
		check(near(mit.safety_stock,pair[1],2.0),"SU1 published: safety stock %d at %.2f" % [pair[1],pair[0]])
	# Published yearly costs: BYU-Idaho, Inventory Management chapter: D 3,600, S $70, H $2.20 give EOQ 479, $526 to order and $526 to hold.
	var byu: float=Stats.eoq(3600,70,2.2)
	check(near(byu,479,0.5) and near(3600.0/byu*70.0,526,0.75) and near(byu/2.0*2.2,526,0.75),"SU1 published: EOQ 479, ordering $526, holding $526")
	# Published variable lead time: King 2011, p. 35: 50 a week (sd 10), 8 days (sd 0.07 weeks), z 1.65: 19 rolls, against 18 with a steady lead time.
	check(near(Stats.reorder_policy(50,10,8.0/7.0,0.07,0.95).safety_stock,19,0.5) and near(Stats.reorder_policy(50,10,8.0/7.0,0,0.95).safety_stock,18,0.5),"SU1 published: safety stock 19 with a variable lead time, 18 without")
	check(near(expect_of(m1,"s4","safety95"),423,0.1) and near(expect_of(m1,"s4","safety99"),601,0.1) and near(expect_of(m1,"s4","rop95"),500+423,0.1),"SU1 s4 asks for the printed figures")
	check(near(expect_of(m1,"f1","rop"),Stats.reorder_policy(5000.0/52.0,20,2,0,0.95).reorder_point,0.1),"SU1 follow-up reorder point 238.8")
	var plan=func(levels: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 3:
			var row: String=["seal","bearing","film"][i]
			cells[row+".service"]=levels[i]
			cells[row+".reason"]=reason
		return Module.check_task(m1,"s5",{"state":{"cells":cells,"order":[]}},"en").metrics
	var passes=func(r: Dictionary) -> bool: return r["ok.seal.service"] and r["crit.budget"] and r["crit.stockouts"] and r["crit.why"]
	var why: String="Needed to keep the line running."
	var one: Dictionary=plan.call(["s99","s95","s95"],why)
	check(passes.call(one) and passes.call(plan.call(["s99","s90","s99"],why)),"SU1 create: two different policies pass")
	check(not passes.call(plan.call(["s95","s99","s95"],why)) and not plan.call(["s99","s99","s99"],why)["crit.budget"] and not plan.call(["s99","s90","s90"],why)["crit.stockouts"] and not plan.call(["s99","s95","s95"],"ok")["crit.why"],"SU1 create: an unsafe, unaffordable, short or unexplained policy fails")
	Rubric.record(p1.book,"s5",one,10)
	Rubric.record(p1.wrong,"s5",plan.call(["s90","s90","s90"],""),10)
	Walk.grade(self,"su1-reorder-eoq.json",p1)

	cm5()

	# SU3
	var p3: Dictionary=Walk.walk(self,"su3-demand-forecasting.json",5)
	var m3: Dictionary=p3.module
	var d1: Array=scenario_of(m3,"s1").data.actuals
	check(near(Stats.moving_average(d1,3).next,expect_of(m3,"s1","ma3"),0.005) and near(Stats.exponential_smoothing(d1,0.3).next,expect_of(m3,"s1","ses"),0.005),"SU3 s1: 3-month average 112.0 and smoothing 109.63")
	var d2: Array=scenario_of(m3,"s2").data.actuals
	var e02: Dictionary=Stats.forecast_error(d2,Stats.exponential_smoothing(d2,0.2).forecasts)
	var e07: Dictionary=Stats.forecast_error(d2,Stats.exponential_smoothing(d2,0.7).forecasts)
	check(near(e02.bias,expect_of(m3,"s2","bias_02"),0.005) and near(e07.bias,expect_of(m3,"s2","bias_07"),0.005) and absf(e07.bias)<absf(e02.bias) and expect_of(m3,"s2","better_alpha")==0.7,"SU3 s2: bias -20.57 at alpha 0.2, -9.03 at 0.7; the larger weight lags less")
	var d3: Array=scenario_of(m3,"s3").data.actuals
	var fixed: Array=d3.duplicate()
	fixed[5]=100
	var raw_ma: float=Stats.moving_average(d3,3).next
	check(near(Stats.moving_average(fixed,3).next,expect_of(m3,"s3","ma3_clean"),0.005) and near(raw_ma-Stats.moving_average(fixed,3).next,expect_of(m3,"s3","excess"),0.005) and near(raw_ma,167.333,0.001),"SU3 s3: raw 167.33, corrected 100.67, 66.7 extra units")
	check(near(Stats.exponential_smoothing(scenario_of(m3,"f1").data.actuals,0.4).next,expect_of(m3,"f1","ses"),0.05),"SU3 follow-up: 58.3")
	# Published worked example: Hyndman and Athanasopoulos, FPP3 section 8.1, Table 8.1 (Algerian exports; alpha 0.84, start 39.54).
	var fpp: Dictionary=Stats.exponential_smoothing(scenario_of(m3,"s4").data.actuals,0.84,39.54)
	check(near(fpp.forecasts[1],39.12,0.01) and near(fpp.forecasts[2],45.10,0.01) and near(fpp.forecasts[3],23.84,0.01) and near(fpp.forecasts[4],24.55,0.01) and near(fpp.next,25.00,0.01),"SU3 published: the printed forecasts 39.12, 45.10, 23.84, 24.55, 25.00")
	check(near(expect_of(m3,"s4","f1961"),39.12,0.001) and near(expect_of(m3,"s4","f1962"),45.10,0.001) and near(expect_of(m3,"s4","f1965"),25.00,0.001),"SU3 s4 asks for the printed figures")
	# Published moving average: Drane and Faramarzi, section 3.6: demand 42, 37, 34, 40 gives 37 for period 5 (n = 3) and 38.985 smoothed at 0.3.
	check(near(Stats.moving_average([42,37,34,40],3).next,37,0.001) and near(Stats.exponential_smoothing([42,37,34,40],0.3).next,38.985,0.001),"SU3 published: 3-period average 37 and smoothing 38.985")
	var fplan=func(methods: Array, data: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 3:
			var row: String=["filter","belt","pump"][i]
			cells[row+".method"]=methods[i]
			cells[row+".data"]=data[i]
			cells[row+".reason"]=reason
		return Module.check_task(m3,"s5",{"state":{"cells":cells,"order":[]}},"en").metrics
	var f_ok=func(r: Dictionary) -> bool: return r["ok.pump.data"] and r["ok.filter.data"] and r["crit.hours"] and r["crit.errorcost"] and r["crit.why"]
	var why3: String="Matches the pattern of demand."
	var clean: Array=["raw","raw","corrected"]
	var f_one: Dictionary=fplan.call(["ses","trend","ses"],clean,why3)
	check(f_ok.call(f_one) and f_ok.call(fplan.call(["ma","trend","ma"],clean,why3)),"SU3 create: two different plans pass")
	check(not f_ok.call(fplan.call(["ses","trend","ses"],["raw","raw","raw"],why3)) and not fplan.call(["trend","trend","ses"],clean,why3)["crit.hours"] and not fplan.call(["ses","ses","ses"],clean,why3)["crit.errorcost"],"SU3 create: an uncleaned, too slow or too costly plan fails")
	Rubric.record(p3.book,"s5",f_one,10)
	Rubric.record(p3.wrong,"s5",fplan.call(["ma","ma","ma"],["raw","raw","raw"],""),10)
	Walk.grade(self,"su3-demand-forecasting.json",p3)

	# SU4
	var p4: Dictionary=Walk.walk(self,"su4-forecast-accuracy.json",4)
	var m4: Dictionary=p4.module
	var s41: Dictionary=scenario_of(m4,"s1").data
	var e1: Dictionary=Stats.forecast_error(s41.actuals,s41.forecasts)
	check(near(e1.mape*100.0,expect_of(m4,"s1","mape"),0.005) and near(e1.bias,expect_of(m4,"s1","bias"),0.005) and near(e1.tracking_signal,6.0,0.0001),"SU4 s1: MAPE 6.45%, bias +8.33, tracking signal 6.0")
	var s42: Dictionary=scenario_of(m4,"s2").data
	var ea: Dictionary=Stats.forecast_error(s42.actuals,s42.a)
	var eb: Dictionary=Stats.forecast_error(s42.actuals,s42.b)
	check(near(ea.mape*100.0,expect_of(m4,"s2","mape_a"),0.005) and near(eb.mape*100.0,expect_of(m4,"s2","mape_b"),0.005) and eb.mape<ea.mape,"SU4 s2: B has the lower MAPE (5.77% against 7.07%)")
	check(near(eb.tracking_signal,expect_of(m4,"s2","tracking_b"),0.0001) and absf(ea.tracking_signal)<1.0 and absf(eb.tracking_signal)>4.0 and ea.bias<eb.bias and expect_of(m4,"s2","fix_first")==2.0,"SU4 s2: B's tracking signal is 6.0 (biased), A's is under 1: the low MAPE hides B's bias")
	var sf: Dictionary=scenario_of(m4,"f1").data
	var ef: Dictionary=Stats.forecast_error(sf.actuals,sf.forecasts)
	check(near(ef.mape*100.0,expect_of(m4,"f1","mape"),0.005) and near(ef.bias,expect_of(m4,"f1","bias"),0.0001) and ef.skipped==1,"SU4 follow-up: the zero month is skipped in MAPE (9.52%) and kept in bias (+5)")
	# Published worked example: OpenStax, Principles of Data Science, section 5.4, Example 5.9: MAE 453.52, MAPE 0.127.
	var pub4: Dictionary=scenario_of(m4,"s3").data
	var eo: Dictionary=Stats.forecast_error(pub4.actuals,pub4.forecasts)
	check(near(eo.mad,453.52,0.01) and near(eo.mape,0.127,0.001),"SU4 published: MAE 453.52 and MAPE 12.7%")
	check(near(expect_of(m4,"s3","mae"),453.52,0.001) and near(expect_of(m4,"s3","mape"),eo.mape*100.0,0.1) and near(expect_of(m4,"s3","bias"),eo.bias,0.1),"SU4 s3 figures come from the printed data")
	# Published bias: NC State tutorial, 2011, periods 3 to 8: mean error -0.33 and MAD 2.33, taken there as actual minus forecast.
	var nc: Dictionary=Stats.forecast_error([11,9,10,8,14,12],[13.5,13,10,9.5,9,11])
	check(near(nc.bias,0.33,0.005) and near(nc.mad,2.33,0.005),"SU4 published: bias 0.33 (our sign) and MAD 2.33")
	# Published tracking signal: TrustEd Institute: actuals 110, 115, 105, 120, 108 against 100: 58 / 11.6 = 5.0, there as actual minus forecast.
	var ts: Dictionary=Stats.forecast_error([110,115,105,120,108],[100,100,100,100,100])
	check(near(ts.mad,11.6,0.001) and near(ts.tracking_signal,-5.0,0.001),"SU4 published: MAD 11.6 and tracking signal 5.0 (minus 5.0 in our sign)")
	var rplan=func(actions: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 4:
			var row: String=["valve","chain","glove","motor"][i]
			cells[row+".action"]=actions[i]
			cells[row+".reason"]=reason
		return Module.check_task(m4,"s4",{"state":{"cells":cells,"order":[]}},"en").metrics
	var r_ok=func(r: Dictionary) -> bool: return r["ok.valve.action"] and r["ok.chain.action"] and r["ok.glove.action"] and r["crit.hours"] and r["crit.why"]
	var said: String="The tracking signal shows it."
	var r_one: Dictionary=rplan.call(["review","review","keep","keep"],said)
	check(r_ok.call(r_one) and r_ok.call(rplan.call(["rebuild","review","keep","keep"],said)),"SU4 create: two different plans pass")
	check(not r_ok.call(rplan.call(["keep","review","review","review"],said)) and not rplan.call(["rebuild","rebuild","keep","keep"],said)["crit.hours"],"SU4 create: a missed bias or too much work fails")
	Rubric.record(p4.book,"s4",r_one,10)
	Rubric.record(p4.wrong,"s4",rplan.call(["keep","keep","rebuild","rebuild"],""),10)
	Walk.grade(self,"su4-forecast-accuracy.json",p4)

	# SU2: registers.
	var p2: Dictionary=Walk.walk(self,"su2-abc-xyz.json",4,false)
	var m2: Dictionary=p2.module
	var book: Dictionary=p2.book
	var wrong: Dictionary=p2.wrong
	var states: Dictionary={}
	for sid in ["s1","s2","f1"]:
		var spec: Dictionary=m2.registers[scenario_of(m2,sid).task.register]
		var cells: Dictionary={}
		var bad: Dictionary={}
		for key in spec.answer.cells:
			var acc=spec.answer.cells[key].accept[0]
			cells[key]=(float(acc.min)+float(acc.max))/2.0 if acc is Dictionary else acc
			# any option the answer does not accept, as a player would pick it
			bad[key]=0.0 if acc is Dictionary else spec.columns.filter(func(c): return c.id==key.get_slice(".",1))[0].choices.filter(func(o): return not o.id in spec.answer.cells[key].accept)[0].id
		var order: Array=spec.rows.map(func(r): return r.id)
		if spec.has("rank"): order=spec.answer.rank.accept[0].duplicate()
		var reverse: Array=order.duplicate()
		reverse.reverse()
		var r: Dictionary=Module.check_task(m2,sid,{"state":{"cells":cells,"order":order}},"en")
		check(r.metrics.complete and r.metrics.cells_pct==100.0 and r.metrics.rank_ok,"SU2 %s: the right classes, values and order are accepted" % sid)
		Rubric.record(book,sid,r.metrics,10)
		Rubric.record(wrong,sid,Module.check_task(m2,sid,{"state":{"cells":bad,"order":reverse}},"en").metrics,10)
	p2.book=book
	p2.wrong=wrong
	var named: Array=Rubric.misconceptions(m2,wrong,"en").map(func(x): return x.id)
	check(named.has("abc_by_price") and named.has("cv_confused") and named.has("class_is_importance") and Rubric.misconceptions(m2,book,"en").is_empty(),"SU2: wrong play shows all three misconceptions, right play none")
	# The classes follow from the stored data, not typed twice.
	var series: Dictionary=scenario_of(m2,"s2").data.series
	for id in series:
		var cv: float=100.0*Stats.stdev(series[id])/Stats.mean(series[id])
		var accept: Dictionary=m2.registers.xyz.answer.cells[id+".cv"].accept[0]
		var want: String="X" if cv<=25.0 else ("Y" if cv<=50.0 else "Z")
		check(cv>=accept.min and cv<=accept.max and m2.registers.xyz.answer.cells[id+".xyz"].accept[0]==want,"SU2: CV and class of item %s come from the 12 months of demand (%.1f%%, %s)" % [id,cv,want])
	var total: float=0.0
	var values: Array=[]
	for r in m2.registers.abc.answer.cells:
		if r.ends_with(".value"):
			var acc: Dictionary=m2.registers.abc.answer.cells[r].accept[0]
			values.append((acc.min+acc.max)/2.0)
			total+=values[-1]
	values.sort()
	values.reverse()
	var run_sum: float=0.0
	var classes: Array=[]
	for v in values:
		run_sum+=v
		classes.append("A" if run_sum/total<=0.80+1e-9 else ("B" if run_sum/total<=0.95+1e-9 else "C"))
	# Published example: University of Kentucky course notes, five items of $80,000, $10,000, $5,000, $3,000 and $2,000: classes A B B C C.
	var uky: Array=[]
	var uky_sum: float=0.0
	for v in [80000.0,10000.0,5000.0,3000.0,2000.0]:
		uky_sum+=v
		uky.append("A" if uky_sum/100000.0<=0.80+1e-9 else ("B" if uky_sum/100000.0<=0.95+1e-9 else "C"))
	check(uky==["A","B","B","C","C"],"SU2 published: the same limits give the printed classes A B B C C")
	# Each row label states the units and price that make its value, so the learner can work it out.
	var figures:=RegEx.create_from_string("([0-9,]+) (?:rolls |boxes )?a year at \\$([0-9.,]+)")
	for r in m2.registers.abc.rows:
		var f: RegExMatch=figures.search(r.label.en)
		var v: Dictionary=m2.registers.abc.answer.cells[r.id+".value"].accept[0]
		check(f!=null and near(float(f.get_string(1).replace(",",""))*float(f.get_string(2).replace(",","")),(v.min+v.max)/2.0,0.01),"SU2 s1: units times price gives the value of "+r.label.en)
	check(near(total,100000.0,0.01) and classes==["A","A","B","B","C","C","C","C"],"SU2 s1: running shares 50, 80, 90, 95, ... give A A B B C C C C")
	# Published figures: Stojanovic and Regodic, Acta Polytechnica Hungarica 14(5), 2017, table 6: mean, standard deviation, variation coefficient.
	var printed: Dictionary={"i38":0.25,"i19":0.34,"i44":0.65,"i16":1.13}
	var pd: Dictionary=scenario_of(m2,"s3").data
	for id in printed:
		var cv: float=float(pd.sd[id])/float(pd.mean[id])
		check(near(cv,printed[id],0.005) and near(expect_of(m2,"s3",id),100.0*cv,0.05),"SU2 published: CV of item %s" % id)
	var rules=func(picks: Array, reason: String) -> Dictionary:
		var cells: Dictionary={}
		for i in 4:
			var row: String=["bearing","board","grease","estop"][i]
			cells[row+".rule"]=picks[i]
			cells[row+".reason"]=reason
		return Module.check_task(m2,"s4",{"state":{"cells":cells,"order":[]}},"en").metrics
	var u_ok=func(r: Dictionary) -> bool: return r["ok.bearing.rule"] and r["ok.estop.rule"] and r["crit.hours"] and r["crit.why"]
	var u_said: String="Fits value and variation."
	var u_one: Dictionary=rules.call(["tight_ss","to_order","two_bin","two_bin"],u_said)
	check(u_ok.call(u_one) and u_ok.call(rules.call(["tight_ss","forecast_buy","two_bin","two_bin"],u_said)),"SU2 create: two different rule sets pass")
	check(not u_ok.call(rules.call(["tight_ss","to_order","two_bin","to_order"],u_said)) and not rules.call(["tight_ss","tight_ss","tight_ss","tight_ss"],u_said)["crit.hours"],"SU2 create: an unstocked safety part or too many hours fails")
	Rubric.record(book,"s4",u_one,10)
	Rubric.record(wrong,"s4",rules.call(["to_order","tight_ss","tight_ss","to_order"],""),10)
	Walk.grade(self,"su2-abc-xyz.json",p2)
	check(Module.list().has("su1-reorder-eoq") and Module.list().has("su2-abc-xyz") and Module.list().has("su3-demand-forecasting") and Module.list().has("su4-forecast-accuracy"),"all four supply modules are found in Training/modules")

	if failures.is_empty():
		print("PASS: supply modules %d checks: ACC-1901" % checks)
		quit(0)
	else:
		for f in failures: printerr("FAIL: "+f)
		print("FAIL: supply modules %d of %d checks failed" % [failures.size(),checks])
		quit(1)
