extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules PR11 (limiting work in process), PR15 (variability and queues) and PR12 (yield and scrap), ACC-4760.
## Each published worked example is asserted here as printed, and every figure of a lesson that the game can also work out
## is compared with the game's own model. The helpers come from the planning suite.
const Lesson=preload("res://game/sim/hazard_lesson.gd")
const Model=preload("res://game/sim/simulation.gd")
const Player=preload("res://game/ui/module_player.gd")
const Plan=preload("res://game/sim/capacity_plan.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	pr11()
	pr15()
	pr12()
	for id in ["pr11-wip-limits","pr15-load-and-queues","pr12-yield-and-scrap"]: typed(Module.load_file(Module.DIR+id+".json").module)
	await pages()
	if failures.is_empty(): print("PASS: flow modules %d checks: ACC-4760" % checks)
	quit(0 if failures.is_empty() else 1)

## Right decisions go into the good book, the worst ones into the other.
func decide(m: Dictionary, sid: String, played: Dictionary) -> void:
	var options: Array=Module.scenario(m,sid).task.options.duplicate()
	options.sort_custom(func(a,b): return int(a.level)<int(b.level))
	Rubric.record(played.wrong,sid,Module.check_task(m,sid,{"choice":options[0].id},"en").metrics,10)
	Rubric.record(played.book,sid,Module.check_task(m,sid,{"choice":options.back().id},"en").metrics,10)

## A listed mistake that the box refuses would never be explained (a wait of -132 minutes was one).
func typed(m: Dictionary) -> void:
	for spec in m.registers.values():
		for k in spec.answer.cells:
			var at: PackedStringArray=k.split(".")
			for given in spec.answer.cells[k].get("errors",{}):
				check(Reg.set_cell(spec,{"cells":{}},at[0],at[1],float(given) if given.is_valid_float() else given)=="","%s: %s can be entered in %s" % [m.id,given,k])

func near(a: float, b: float, by: float=0.001) -> bool:
	return absf(a-b)<=by

func inside(m: Dictionary, sid: String, cell: String, value: float) -> bool:
	return Reg.accepts(Module.register_spec(m,sid).answer.cells[cell].accept[0],value)

# ---- PR11 ---------------------------------------------------------------------------------------------------------------
## Output an hour of a line with `w` orders in it: every station steady, and Gallego's practical worst case.
func steady(w: float, critical: float, rate: float) -> float: return minf(rate,w/critical*rate)
func uneven(w: float, critical: float, rate: float) -> float: return rate*w/(critical+w-1.0)

func pr11() -> void:
	var file:="pr11-wip-limits.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Gallego, four stations of two hours: critical WIP 4, output 0.125 w up to 4 and then 0.5, time 8 hours and then 2 w.
	for w in [1,2,3,4,6,10]: check(near(steady(w,0.5*8,0.5),minf(0.125*w,0.5)) and near(w/steady(w,4,0.5),maxf(8,2*w)),"PR11 published: steady line with %d in it" % w)
	# Gallego, five stations of one an hour: w / (4 + w), and a push line at that output needs 1.25 w.
	for w in [1,4,16]: check(near(uneven(w,5,1),w/(4.0+w)) and near(5*uneven(w,5,1)/(1-uneven(w,5,1)),1.25*w),"PR11 published: uneven line with %d in it" % w)
	# Little's law as printed: 45,000 wafers at 1,000 a day; 10,000 pretzels an hour for 6 minutes; 30 patients in 3 hours.
	check(45000/1000.0==45 and near(10000*0.1,1000) and 30/3.0==10,"PR11 published: Little's law, wafers, pretzels and patients")
	# s1 is the game's own shift. Every figure of the table comes from the flow report of a workshop that was played.
	var trial: Dictionary=Module.scenario(m,"s1").trial
	var limits: Array=trial.responses.map(func(r): return int(r.sim[0][2]))
	var shift: Array=trial.responses.map(func(r): return Lesson.play(trial,r,0))
	var most: float=shift.map(func(x): return x.delivered).max()
	var floor_minutes: Array=shift.map(func(x): return x.wip*Model.SHIFT_LENGTH/x.delivered)
	var quickest: float=INF
	for i in shift.size():
		if shift[i].delivered==most: quickest=minf(quickest,floor_minutes[i])
	var cells: Dictionary=right_cells(m,"s1")
	for i in shift.size():
		var row: String="l%d" % limits[i]
		var verdict: String="starved" if shift[i].delivered<most else ("best" if floor_minutes[i]==quickest else "crowded")
		check(inside(m,"s1",row+".minutes",floor_minutes[i]) and cells[row+".verdict"]==verdict,"PR11 s1: limit %s as played: %s, %.1f minutes, %s" % [limits[i],shift[i],floor_minutes[i],verdict])
		check(Module.register_spec(m,"s1").answer.cells[row+".minutes"].errors.has(str(roundi(shift[i].lead))),"PR11 s1: the slip is the lead time the game shows, %.1f" % shift[i].lead)
		check(shift[i].wip<=limits[i] and shift[i].queue<shift[i].wip,"PR11 s1: the limit holds")
	check(shift.back().queue*2>shift.back().wip,"PR11 s1: with the highest limit more than half of the orders stand in a queue")
	# The lesson's player adds nothing to the flow: a bare workshop run for one shift gives the same figures.
	var bare=Model.new()
	bare.start_business(1)
	bare.set_wip_cap(2)
	for i in Model.SHIFT_LENGTH: bare.tick()
	var flow: Dictionary=Lesson.Flow.capture(bare)
	check(flow.average_wip==shift[0].wip and flow.deliveries==shift[0].delivered and flow.release_to_delivery_mean==shift[0].lead,"PR11 s1: the figures are the game's own flow report")
	# s2: four stations of ten minutes, critical WIP 4.
	var line: Dictionary=right_cells(m,"s2")
	for w in [3,6,9,15]:
		var out: float=uneven(w,4,6)
		check(near(line["w%d.steady" % w],steady(w,4,6)) and near(line["w%d.uneven" % w],out) and near(line["w%d.time" % w],w/out*60),"PR11 s2: limit %d" % w)
		check(line["w%d.fits" % w]==("low" if out<4.5 else ("slow" if w/out*60>150 else "fits")),"PR11 s2: verdict for limit %d" % w)
	var count: Dictionary=right_cells(m,"s3")
	check(count["saw.n"]+count["machine.n"]+count["trolley.n"]+count["hold.n"]+count["rework.n"]==12 and count["now.n"]==0,"PR11 s3: the line is full")
	# s4: more than one plan passes, and each unworkable one fails for its own reason.
	var fails=func(limits_now: Array) -> Array:
		var plan: Dictionary=right_cells(m,"s4")
		for i in 4: plan[["saw","weld","paint","pack"][i]+".limit"]=float(limits_now[i])
		var r: Dictionary=judge(m,"s4",plan)
		return r.keys().filter(func(k): return (k.begins_with("crit.") or k.begins_with("ok.")) and not r[k])
	for plan in [[1,3,1,1],[2,4,1,1],[1,3,2,2]]: check(fails.call(plan).is_empty(),"PR11 create: %s passes" % str(plan))
	check(fails.call([1,2,1,1])==["ok.weld.limit"] and fails.call([3,6,2,1])==["crit.promise"] and fails.call([1,3,3,1])==["ok.paint.limit"],"PR11 create: a starved welder, a line too full and a full rack fail")
	check(6*80/60.0==8 and near(60/4.5,13.33,0.01),"PR11 s4 and s5: eight orders in 80 minutes, a free place every 13 minutes")
	for sid in ["s1","s2","s3","s4","f1"]: slips(m,sid)
	var raised: Dictionary=Rubric.new_book()
	Rubric.record(raised,"s5",Module.check_task(m,"s5",{"choice":"raise"},"en").metrics,1)
	check(Rubric.misconceptions(m,raised,"en").map(func(x): return x.id)==["more_is_safe"],"PR11 s5: raising the limit names the mistake")
	decide(m,"s5",p)
	finish(m,file,p,{})

# ---- PR15 ---------------------------------------------------------------------------------------------------------------
## Orders in 100 that take longer than `promise` minutes through a line of fully irregular stations: the time at each is
## exponential with mean minutes / (1 - rho), and the times add up (Erlang).
func late(rho: float, stations: int, minutes: float, promise: float) -> float:
	var x: float=promise*(1.0-rho)/minutes
	var term: float=1.0
	var sum: float=0.0
	for n in stations:
		sum+=term
		term*=x/(n+1)
	return 100.0*exp(-x)*sum

## The same line played order by order: [mean minutes through it, orders in 100 over the promise]. Fixed seed.
func played_line(rho: float, stations: int, minutes: float, promise: float, orders: int) -> Array:
	var dice:=RandomNumberGenerator.new()
	dice.seed=15
	var free: Array=[]
	free.resize(stations)
	free.fill(0.0)
	var now: float=0.0
	var total: float=0.0
	var over: int=0
	for i in orders:
		now-=log(1.0-dice.randf())*minutes/rho
		var at: float=now
		for k in stations:
			at=maxf(at,free[k])-log(1.0-dice.randf())*minutes
			free[k]=at
		total+=at-now
		if at-now>promise: over+=1
	return [total/orders,100.0*over/orders]

func pr15() -> void:
	var file:="pr15-load-and-queues.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Adan and Resing, table 4.1 (mean service time 1) and table 6.1 (steadier work, squared variation 1/r).
	for row in [[0.5,1],[0.8,4],[0.9,9],[0.95,19]]: check(near(Plan.kingman_wait(row[0],1),row[1]),"PR15 published: Eindhoven table 4.1 at %s" % row[0])
	for row in [[0.8,2,3],[0.8,4,2.5],[0.8,10,2.2],[0.9,2,6.75],[0.9,4,5.625],[0.9,10,4.95]]: check(near(Plan.kingman_wait(row[0],1,1,1/sqrt(row[1])),row[2]),"PR15 published: Eindhoven table 6.1 at "+str(row))
	# Roser: orders every 10 minutes (deviation 8), 8 minutes of work (deviation 7), 22.49 minutes of waiting.
	check(near(Plan.kingman_wait(0.8,8,0.8,0.875),22.49,0.005),"PR15 published: Roser's example")
	# Hong Kong notes: time through a line is the sum of 1 / (service rate - arrival rate), here 4 an hour against 5.
	check(near(Plan.line_load(0.8,2,12).through,2*60.0/(5-4)),"PR15 published: two stations in a row")
	# s1: the figures of the buttons are the game's formula, and the line played order by order agrees.
	var trial: Dictionary=Module.scenario(m,"s1").trial
	var steps: Dictionary=right_cells(m,"s1")
	var loads: Array=trial.responses.map(func(r): return float(r.load))
	var through: Array=loads.map(func(x): return Plan.line_load(x/100.0,4,12).through)
	for i in range(1,loads.size()):
		var row: String="to%d" % loads[i]
		var more: float=(loads[i]-loads[i-1])*0.4
		check(near(steps[row+".more"],more) and near(steps[row+".longer"],through[i]-through[i-1]) and near(steps[row+".each"],(through[i]-through[i-1])/more),"PR15 s1: "+row)
		check(steps[row+".promise"]==("broken" if through[i]>600 else ("room" if through[i]<300 else "tight")),"PR15 s1: the promise at "+row)
	for said in [[0.8,600,1],[0.85,600,6],[0.9,600,26],[0.95,600,76],[0.95,1440,15]]: check(near(late(said[0],4,12,said[1]),said[2],0.6),"PR15: %s in 100 late at %s, worked out %.1f" % [said[2],said[0],late(said[0],4,12,said[1])])
	var line: Array=played_line(0.8,4,12,600,150000)
	check(near(line[0],240,8) and near(line[1],late(0.8,4,12,600),0.4),"PR15: 150,000 orders played through the line take %.0f minutes and %.2f in 100 are late" % line)
	# s2, s3 and f1 against the game's formula.
	var paint: Dictionary=right_cells(m,"s2")
	for row in [["now",0.9,1,1],["split",0.9,1,0.5],["both",0.9,0.5,0.5],["fewer",0.8,1,1],["bunch",0.9,2,1]]:
		check(inside(m,"s2",row[0]+".wait",Plan.kingman_wait(row[1],12,row[2],row[3])) and near(paint[row[0]+".load"],row[1]/(1-row[1])),"PR15 s2: "+row[0])
	for row in [["saw",5.0],["weld",7.2/0.8],["paint",8.0],["pack",2.0]]: check(inside(m,"s3",row[0]+".wait",Plan.kingman_wait(row[1]/10,row[1])),"PR15 s3: "+row[0])
	check(near(Plan.kingman_wait(0.72,7.2),18.5,0.05),"PR15 s3: the slip is the wait the job card gives")
	var rooms: Dictionary=right_cells(m,"f1")
	for row in [["a",0,0],["b",1,1],["c",1,0]]: check(near(rooms[row[0]+".wait"],Plan.kingman_wait(0.8,12,row[1],row[2])),"PR15 f1: room "+row[0])
	check(Plan.kingman_wait(1.1,12)==INF and rooms["d.honest"]=="no","PR15 f1: above 100% the game gives no wait either")
	# s4: each limit just keeps its promise; several plans pass, one target for all never does.
	var tops: Dictionary={}
	for row in [["repair",20,2.0,60],["frames",20,0.25,45],["paint",12,1.0,48],["pack",5,1.0,15]]:
		var top: float=Module.register_spec(m,"s4").answer.cells[row[0]+".limit"].accept[0].max
		tops[row[0]]=top
		check(near(Plan.kingman_wait(top/100,row[1],sqrt(row[2]),sqrt(row[2])),row[3]),"PR15 s4: %s waits just as long as promised at %d%%" % [row[0],top])
	var plan=func(loads_now: Array) -> Dictionary:
		var cells: Dictionary=right_cells(m,"s4")
		for i in 4: cells[tops.keys()[i]+".limit"]=float(loads_now[i])
		return judge(m,"s4",cells)
	for good in [[60,90,80,75],[50,85,75,70],[60,80,70,70]]: check(plan.call(good).cells_pct==100.0 and plan.call(good)["crit.pay"],"PR15 create: %s passes" % str(good))
	for one in range(5,101,5):
		var r: Dictionary=plan.call([one,one,one,one])
		check(r.cells_pct<100.0 or not r["crit.pay"],"PR15 create: %d%% for every area fails" % one)
	check(not plan.call([40,60,60,60])["crit.pay"],"PR15 create: too much free time does not pay the wages")
	var good_plan: Dictionary={"repair.limit":60.0,"frames.limit":90.0,"paint.limit":80.0,"pack.limit":75.0}
	for sid in ["s1","s2","s3","f1"]: slips(m,sid)
	slips(m,"s4",good_plan)
	var filled: Dictionary=Rubric.new_book()
	Rubric.record(filled,"s5",Module.check_task(m,"s5",{"choice":"all"},"en").metrics,1)
	check(Rubric.misconceptions(m,filled,"en").map(func(x): return x.id)==["full_is_best"],"PR15 s5: filling the line names the mistake")
	decide(m,"s5",p)
	finish(m,file,p,{"s4":right_cells(m,"s4").merged(good_plan,true)})

# ---- PR12 ---------------------------------------------------------------------------------------------------------------
## Becker and Sandborn: money spent on one started part, bad parts thrown out by the checks in `at` (and always at the end),
## over the share that is good. steps: [[cost, yield], ...].
func yielded(steps: Array, at: Array, check_cost: float=0.0) -> float:
	var flow: float=1.0
	var alive: float=1.0
	var money: float=0.0
	for k in steps.size():
		money+=flow*steps[k][0]
		alive*=steps[k][1]
		if k in at or k==steps.size()-1:
			money+=flow*check_cost
			flow=alive
	return money/alive

func pr12() -> void:
	var file:="pr12-yield-and-scrap.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	check(roundi(yielded([[100,0.9],[100,0.9],[100,0.9]],[]))==412,"PR12 published: three steps of $100 at 90% cost $412 a good assembly")
	check(near(snappedf(950/1000.0,0.01)*snappedf(800/950.0,0.01)*snappedf(700/800.0,0.01),0.70,0.005) and near(950/1000.0*800/950.0*700/800.0,0.7),"PR12 published: Minitab's labels, 0.70 for the route")
	check(near(60/7.0*0.92*0.88,6.94,0.005) and near(60/7.0*0.88+60/7.0*0.12*0.9,8.47,0.005),"PR12 published: Zurich, 6.94 an hour after scrap and 8.47 with rework")
	# s1: the parts add up, and the game counts a pass the same way.
	var s1: Dictionary=right_cells(m,"s1")
	var parts: int=1000
	var route: float=1.0
	for row in [["cut",960,20,20],["weld",833,117,30],["mach",893,7,50],["paint",882,12,6]]:
		check(row[1]+row[2]+row[3]==parts and s1[row[0]+".in"]==parts and inside(m,"s1",row[0]+".first",100.0*row[1]/parts),"PR12 s1: "+row[0])
		route*=float(row[1])/parts
		parts-=row[3]
		check(s1[row[0]+".out"]==parts,"PR12 s1: parts passed on by "+row[0])
	check(inside(m,"s1","all.first",100*route) and s1["all.out"]==parts,"PR12 s1: the whole route, %.1f%%" % (100*route))
	var shop=Model.new()
	shop.start_business(1)
	for job in [{},{"reworked":true}]: shop.record_inspection(job,false)
	shop.record_inspection({},true)
	check(shop.quality_metrics().first_checks==2 and shop.quality_metrics().first_passes==1,"PR12: a repaired order is not a first pass in the game either")
	var s2: Dictionary=right_cells(m,"s2")
	var totals: Array=["found","started","cost"].map(func(col): return ["cut","weld","mach","paint","final"].reduce(func(sum,row): return sum+s2[row+"."+col],0))
	check(int(totals[0])==60 and int(totals[1])==60 and int(totals[2])==6*25+30*45+24*55,"PR12 s2: every tag is found once, starts once and is paid once")
	var cost: Array=[[30,0.8],[40,0.95],[10,0.95]]
	for row in [["end",[]],["weld",[0]],["mach",[1]],["all",[0,1]]]: check(inside(m,"s3",row[0]+".each",yielded(cost,row[1],2)) and near(right_cells(m,"s3")[row[0]+".money"],yielded(cost,row[1],2)*722),"PR12 s3: checks "+row[0])
	# s4 agrees with the tags of case 2: four weeks of finding a fault at its own step, not later, save at least what the gauge promises.
	var saves: Dictionary=Module.scenario(m,"s4").task.criteria[1].amounts
	for row in [["cut",4*420],["weld",4*(20*(45-25)+14*(55-25))],["mach",4*8*(55-45)],["paint",4*2*(55-45)]]: check(saves[row[0]].gauge<=row[1] and saves[row[0]].cause<=4*s2[row[0]+".cost"],"PR12 s4: the savings fit the tags at "+row[0])
	# s4: all 81 plans. Those that pass all remove the cause at welding.
	var passed: Array=[]
	var choices: Array=["none","gauge","cause"]
	for n in 81:
		var cells: Dictionary=right_cells(m,"s4")
		var picks: Array=[n%3,n/3%3,n/9%3,n/27].map(func(k): return choices[k])
		for i in 4: cells[["cut","weld","mach","paint"][i]+".do"]=picks[i]
		var r: Dictionary=judge(m,"s4",cells)
		if r["crit.budget"] and r["crit.saving"] and r.cells_pct==100.0: passed.append(picks)
	check(passed.size()==4 and passed.all(func(x): return x[1]=="cause"),"PR12 create: 4 of 81 plans pass "+str(passed))
	var plan: Dictionary={"cut.do":"gauge","mach.do":"none","paint.do":"none"}
	for sid in ["s1","s2","s3","f1"]: slips(m,sid)
	slips(m,"s4",plan)
	var quiet: Dictionary=Rubric.new_book()
	Rubric.record(quiet,"s5",Module.check_task(m,"s5",{"choice":"quiet"},"en").metrics,1)
	check(Rubric.misconceptions(m,quiet,"en").map(func(x): return x.id)==["repair_hidden"],"PR12 s5: a hidden repair names the mistake")
	decide(m,"s5",p)
	finish(m,file,p,{"s4":right_cells(m,"s4").merged(plan,true)})

# ---- the page ------------------------------------------------------------------------------------------------------------
func pages() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	var before: String=JSON.stringify(game.model.s.get("flow_observation",{}))+str(game.model.s.wip_cap if game.model.s.has("wip_cap") else game.model.s.cap)
	for id in ["pr11-wip-limits","pr15-load-and-queues"]:
		var dialog: AcceptDialog=Player.open(game,id)
		await process_frame
		var words=func() -> String: return " ".join(dialog.find_child("Trial",true,false).find_children("*","Label",true,false).map(func(l): return l.text))
		check(words.call()=="" and dialog.find_child("PageChart",true,false)==null,id+": nothing is shown before a setting is tried")
		for i in [3,0]:
			dialog.find_child("try_%d" % i,true,false).pressed.emit()
			await process_frame
		var trial: Dictionary=Module.load_file(Module.DIR+id+".json").module.scenarios[0].trial
		var charts: Array=dialog.find_child("Trial",true,false).find_children("PageChart","",true,false)
		check(charts.size()==1 and charts[0].data.answers==[trial.responses[0].label.en,trial.responses[3].label.en],id+": one chart, with the settings tried, lowest first")
		check(words.call().contains(L.num(snappedf(Module.try_setting(trial,0).values()[0],0.01))) and words.call().contains(trial.leaves_out.en) and not words.call().contains(trial.responses[1].label.en),id+": the same figures in words, what is left out, and nothing about a setting not tried")
		dialog.queue_free()
		await process_frame
	check(before==JSON.stringify(game.model.s.get("flow_observation",{}))+str(game.model.s.wip_cap if game.model.s.has("wip_cap") else game.model.s.cap),"a trial leaves the player's own workshop alone")
	var setting: Dictionary={"label":"a","sim":[]}
	for wrong in [{"responses":[setting,setting],"leaves_out":"x"},{"sim":{"facts":["wip"]},"responses":[setting],"leaves_out":"x"},{"sim":{"facts":["dream"]},"responses":[setting,setting],"leaves_out":"x"},{"sim":{"facts":["wip"]},"responses":[setting,setting]},{"line":{},"responses":[setting,setting],"leaves_out":"x"}]:
		check(Module._trial_issue(wrong)!="","a trial that cannot be played, or does not say what it leaves out, is refused")
	game.queue_free()
	await process_frame
