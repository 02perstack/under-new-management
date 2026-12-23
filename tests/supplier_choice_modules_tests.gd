extends "res://tests/test_case.gd"
## Method modules SU7 (supplier scorecards) and SU9 (total cost of ownership), ACC-4780 and ACC-4781. The published worked examples are
## asserted here as printed, and the module measures suppliers the way the game's own supplier records do.
const Walk=preload("res://tests/module_walk.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Module=preload("res://game/sim/method_module.gd")
const Supplier=preload("res://game/sim/supplier_performance.gd")

class Shop:
	var s: Dictionary={"supply":{"purchases":[]}}

func run() -> void:
	su7()
	su9()
	if failures.is_empty(): print("PASS: supplier choice modules %d checks: ACC-4780 ACC-4781" % checks)
	quit(0 if failures.is_empty() else 1)

func points(scores: Array, weights: Array, top: float=100.0) -> float:
	var sum: float=0.0
	for i in scores.size(): sum+=scores[i]*weights[i]/top
	return sum

func near(a: float, b: float, by: float=0.006) -> bool: return absf(a-b)<=by

## The weight of the first row at which two options tie when the other rows share the rest equally, by halving.
func tie(a: Array, b: Array, top: float) -> float:
	var low: float=0.0
	var high: float=100.0
	var lead: Callable=func(w: float) -> float: return points(a,[w,(100.0-w)/2.0,(100.0-w)/2.0],top)-points(b,[w,(100.0-w)/2.0,(100.0-w)/2.0],top)
	for i in 60:
		var mid: float=(low+high)/2.0
		if (lead.call(mid)>0.0)==(lead.call(high)>0.0): high=mid
		else: low=mid
	return low

func judge(m: Dictionary, sid: String, cells: Dictionary, order: Array=[]) -> Dictionary:
	return Module.check_task(m,sid,{"state":{"cells":cells,"order":order}},"en").metrics

func keyed(m: Dictionary, sid: String) -> Dictionary:
	var cells: Dictionary={}
	var answers: Dictionary=Module.register_spec(m,sid).answer.cells
	for k in answers:
		var first=answers[k].accept[0]
		cells[k]=(first.min+first.max)/2.0 if first is Dictionary else first
	return cells

func order(po: int, days_late: int, ordered: int, received: int, held: int, rejected: int, cost: int, arrived: bool=true) -> Dictionary:
	return {"po":po,"supplier":"Birch","kind":0,"ordered":0,"promised":10,"expected_arrival":10+days_late,"ordered_units":ordered,"cost":cost,
		"arrived":10+days_late if arrived else -1,"received":received,"held":held,"rejected":rejected}

func su7() -> void:
	var file:="su7-supplier-scorecard.json"
	var p: Dictionary=Walk.walk(self,file,6)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# The same orders in the game's own supplier records give the same figures.
	var shop:=Shop.new()
	for i in 24: shop.s.supply.purchases.append(order(i,2 if i<3 else 0,100,2303-23*95 if i==23 else 95,0,47 if i==23 else 0,46060-23*1900 if i==23 else 1900))
	shop.s.supply.purchases.append(order(24,0,100,60,40,0,1960))
	shop.s.supply.purchases.append(order(25,0,100,0,0,0,1960,false))
	var seen: Dictionary=Supplier.observed(shop).Birch
	var s1: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(seen.arrived==25 and seen.open_orders==1 and seen.pending_units==40 and near(100.0*(seen.arrived-seen.late)/seen.arrived,s1.birch_time),"SU7 s1: the game counts late orders the same way "+str(seen))
	check(near(100.0*seen.good_units/(seen.good_units+seen.rejected),s1.birch_good) and near(seen.cost_per_good,s1.birch_cost),"SU7 s1: and good housings and their cost "+str(seen))
	# Dodgson and others 2009, table 6.4: seven toasters, six weights, the totals as printed.
	var weights: Array=[30,5,15,25,15,10]
	var printed: Dictionary={"boots":[[100,0,0,0,0,50],35],"kenwood":[[25,100,100,100,0,80],61],"marks":[[42,100,100,0,100,50],53],"morphy":[[67,0,0,0,0,100],30],
		"philips":[[67,100,0,0,100,90],49],"kenwood2":[[0,0,0,0,0,90],9],"tefal":[[84,100,0,100,100,0],70]}
	for k in printed: check(roundi(points(printed[k][0],weights))==printed[k][1],"SU7 published: %s scores %d" % [k,printed[k][1]])
	var w1: Dictionary=Walk.right(Module.scenario(m,"w1"))
	var even: Array=[30,5,15,25,30,10]
	check(near(points(printed.tefal[0],weights),w1.tefal) and near(points(printed.kenwood[0],weights),w1.kenwood) and near(points(printed.tefal[0],even)-points(printed.philips[0],even),w1.lead),"SU7 w1: the module's sums, and more weight on toasting does not help the Philips")
	# s2 and s3: the same scores, and the winner changes with the weights.
	var card: Dictionary=keyed(m,"s2")
	var row: Callable=func(who: String) -> Array: return ["cost","time","good"].map(func(c): return float(card[who+"."+c]))
	var ranked: Array=["alder","birch","cedar","dunmore"]
	var right: Dictionary=judge(m,"s2",card,ranked)
	check(right.rank_ok and right.rank_consistent and right.cells_pct==100.0 and points(row.call("cedar"),[40,30,30],5)>points(row.call("alder"),[40,30,30],5),"SU7 s2: Alder first with cost at 50, Cedar with cost at 40")
	check(points(row.call("dunmore"),[50,25,25],5)==95.0 and judge(m,"s2",card.merged({"dunmore.gate":1},true),["dunmore","alder","birch","cedar"]).get("misconception.points_buy_must_have",false),"SU7 s2: the supplier without a certificate has the most points and may not win")
	var s3: Dictionary=Walk.right(Module.scenario(m,"s3"))
	check(near(points(row.call("alder"),[46,27,27],5),s3.alder46) and near(points(row.call("cedar"),[46,27,27],5),s3.cedar46) and near(points([2,3,5],[44,28,28],5),s3.cedar_late),"SU7 s3: totals")
	check(near(tie(row.call("alder"),row.call("cedar"),5),s3.tie) and points(row.call("cedar"),[44,28,28],5)>points(row.call("alder"),[44,28,28],5) and s3.alder46>s3.cedar46,"SU7 s3: the winner changes between 44 and 46")
	# s4: the money behind the weights, for a late order that costs 2,000, 4,000 or 6,000.
	var own: Dictionary=keyed(m,"s4")
	check(near(own["cost.gap"],(23.10-17.40)*5000,0.5) and near(own["time.gap"],0.09*50*4000,0.5) and near(own["good.gap"],0.031*5000*300,0.5),"SU7 s4: what each gap is worth")
	var accept: Dictionary=Module.register_spec(m,"s4").answer.cells
	for late in [2000.0,4000.0,6000.0]:
		var money: Dictionary={"cost":28500.0,"time":4.5*late,"good":46500.0}
		for k in money: check(str(int(snappedf(100.0*money[k]/(money.values().reduce(func(a,b): return a+b)),5.0))) in accept[k+".weight"].accept,"SU7 s4: %s with a late order at %d is an accepted weight" % [k,late])
	for r in ["cost","time","good"]: own[r+".why"]="Its share of the money at stake."
	var set_weights: Callable=func(c: String, t: String, g: String) -> Dictionary: return judge(m,"s4",own.merged({"cost.weight":c,"time.weight":t,"good.weight":g},true))
	for w in [["30","20","50"],["35","10","55"],["30","25","45"]]:
		var r: Dictionary=set_weights.call(w[0],w[1],w[2])
		check(r.cells_pct==100.0 and r["crit.hundred"] and r["crit.lead"] and r["crit.reasons"],"SU7 create: %s pass" % str(w))
	check(not set_weights.call("30","20","45")["crit.hundred"],"SU7 create: 95 is not 100")
	check(not set_weights.call("50","20","30")["crit.lead"] and set_weights.call("50","20","30").get("misconception.price_weighs_most",false),"SU7 create: with cost at 50 the lead is gone, and the slip is named")
	check(Module.check_task(m,"s4",{"state":{"cells":own,"order":[]}},"es").criteria[1].text.contains("Tu total: 40."),"SU7 create: the player sees the lead that their own weights give")
	# f1: the United Nations price rule, and the tie.
	var f1: Dictionary=Walk.right(m.follow_up_case)
	check(near(40.0*24000/30000,f1.quest_price) and near(f1.quest_price+points([95,90],[30,30]),f1.quest) and near(40+points([70,75],[30,30]),f1.prime) and near(tie([100,70,75],[80,95,90],100),f1.tie),"SU7 f1: totals and tie")
	Rubric.record(p.book,"s2",right,10)
	Rubric.record(p.book,"s4",judge(m,"s4",own),10)
	Rubric.record(p.book,"s5",Module.check_task(m,"s5",{"choice":"split"},"en").metrics,10)
	Rubric.record(p.wrong,"s2",judge(m,"s2",card.merged({"dunmore.gate":1},true),["dunmore","alder","birch","cedar"]),10)
	Rubric.record(p.wrong,"s4",set_weights.call("50","20","30"),10)
	Rubric.record(p.wrong,"s5",Module.check_task(m,"s5",{"choice":"raise"},"en").metrics,10)
	Walk.grade(self,file,p)
	check(Rubric.misconceptions(m,p.book,"en").is_empty(),file+": right work shows no misconception")

func su9() -> void:
	var file:="su9-total-cost.json"
	var p: Dictionary=Walk.walk(self,file,6)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Zhao 2019 (HEC Montreal), tables 5.3 and 5.5: jeans from China, costs as printed.
	var purchase: float=207824.17
	check(near(208353.15+4643.94+25731.61,238728.70),"SU9 published: visible cost")
	check(near(purchase*0.0325,6754.29) and near(purchase*0.0125,2597.80) and near((purchase+4258.0)*0.003,636.25),"SU9 published: quality, brokerage and insurance as a share of the purchase")
	check(near(-528.98+2597.80+636.25+2395.25+75.0+6754.29,11929.61),"SU9 published: what the visible cost left out")
	# Singapore 2025, section 4.1: the ranking turns with the tax, and the printed 3.69%.
	var w1: Dictionary=Walk.right(Module.scenario(m,"w1"))
	check(near(670.99-647.13,w1.lead) and near(100.0*w1.lead/647.13,3.69) and near(695.37-670.99,w1.back) and 599.03<647.13,"SU9 w1: China leads without tax, Malaysia with it, China again if the exemption ends")
	# One rule for every offer: price, freight and duty, bad ones, stock, late orders.
	var cost: Callable=func(price: float, freight: float, bad: float, more: float, late: float, stop: float) -> Array:
		return [2000*price,2000*freight,2000*bad*110,more*price*0.2,late*stop]
	var offers: Dictionary={"elm":[58.0,3.5+0.05*58,0.03,400.0,3.0],"fir":[62.0,1.5,0.02,150.0,1.0],"oak":[66.0,0.5,0.005,50.0,0.25]}
	var whole: Callable=func(who: String, stop: float) -> float: return cost.callv(offers[who]+[stop]).reduce(func(a,b): return a+b)
	var table: Dictionary=keyed(m,"s2")
	for who in offers:
		var parts: Array=cost.callv(offers[who]+[4000.0])
		for i in 5: check(near(table["%s.%s" % [who,["price","freight","bad","stock","late"][i]]],parts[i],0.5),"SU9 s2: %s cost %d" % [who,i])
	var s1: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(near(s1.total,whole.call("elm",4000.0)) and near(s1.freight,table["elm.freight"],0.5) and near(s1.late,table["elm.late"],0.5),"SU9: the first case and the table agree")
	var landed: Callable=func(who: String) -> float: return table[who+".price"]+table[who+".freight"]
	check(landed.call("fir")<landed.call("elm") and landed.call("elm")<landed.call("oak"),"SU9 s2: Fir leads at the door")
	var right: Dictionary=judge(m,"s2",table,["oak","fir","elm"])
	check(right.rank_ok and right.rank_consistent and right.cells_pct==100.0 and not judge(m,"s2",table,["elm","fir","oak"]).rank_ok,"SU9 s2: Oak leads in total, the price order is wrong")
	# s4 and s5: the tie, and Elm loses at any cost of a late order.
	var s4: Dictionary=Walk.right(Module.scenario(m,"s4"))
	check(near(whole.call("fir",s4.tie),whole.call("oak",s4.tie)) and whole.call("fir",1500.0)<whole.call("oak",1500.0) and near(whole.call("fir",6000.0)-whole.call("oak",6000.0),s4.high),"SU9 s4: Fir and Oak tie at 2,000")
	for stop in [0.0,1500.0,6000.0]: check(whole.call("elm",stop)>=whole.call("oak",stop)+s4.elm_zero-0.01,"SU9 s4: Elm loses at %d" % stop)
	var log: Array=["oak","fir","elm"].map(func(w): return roundi(whole.call(w,3100.0)))
	check(log==[135535,136360,149340],"SU9 s5: totals with the measured stop "+str(log))
	# s3: every checking plan; only those that look up the biggest guess within the budget pass.
	var plan: Dictionary=keyed(m,"s3")
	for r in ["price","freight","bad","stock","late"]: plan[r+".why"]="Offer, count or guess, and why."
	var good: Array=[]
	for n in 243:
		var pick: Array=[]
		for i in 5: pick.append(["none","look","study"][n/int(pow(3,i))%3])
		var cells: Dictionary=plan.duplicate()
		for i in 5: cells[["price","freight","bad","stock","late"][i]+".check"]=pick[i]
		var r: Dictionary=judge(m,"s3",cells)
		if r["crit.budget"] and r["crit.guess"]:
			good.append(pick)
			check(pick[4]=="look" and not "study" in pick,"SU9 create: no expensive or blind plan passes "+str(pick))
	check(["none","none","none","none","look"] in good and ["none","none","look","none","look"] in good and ["none","none","none","look","look"] in good and good.size()==6,"SU9 create: several plans pass, %d in all" % good.size())
	var order: Array=["freight","late","bad","stock","price"]
	var best: Dictionary=judge(m,"s3",plan,order)
	check(best.cells_pct==100.0 and best.rank_ok and best["crit.reasons"],"SU9 create: the plan with reasons is complete")
	check(judge(m,"s3",plan.merged({"late.check":"none"},true)).get("misconception.guess_is_fact",false),"SU9 create: an unchecked guess is named")
	# f1: the dear mould wins only when it is needed long enough.
	var f1: Dictionary=Walk.right(m.follow_up_case)
	var mould: Callable=func(buy: float, make: float, scrap: float, years: float) -> float: return buy+20000*years*(make+scrap*2)
	check(near(mould.call(8000,1.1,0.02,2),f1.alu2) and near(mould.call(30000,0.7,0.005,2),f1.steel2) and near(mould.call(8000,1.1,0.02,4)-mould.call(30000,0.7,0.005,4),f1.four) and near(22000.0/8600.0,f1.tie),"SU9 f1: two years, four years and the tie")
	Rubric.record(p.book,"s2",right,10)
	Rubric.record(p.book,"s3",best,10)
	Rubric.record(p.book,"s5",Module.check_task(m,"s5",{"choice":"oak"},"en").metrics,10)
	Rubric.record(p.wrong,"s2",judge(m,"s2",table,["elm","fir","oak"]),10)
	Rubric.record(p.wrong,"s3",judge(m,"s3",plan.merged({"late.check":"none","price.check":"study"},true)),10)
	Rubric.record(p.wrong,"s5",Module.check_task(m,"s5",{"choice":"elm"},"en").metrics,10)
	Walk.grade(self,file,p)
	check(Rubric.misconceptions(m,p.book,"en").is_empty(),file+": right work shows no misconception")
