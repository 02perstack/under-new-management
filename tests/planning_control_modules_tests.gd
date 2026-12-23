extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules PR4 (rough-cut capacity), PR6 (dispatch rules) and PR7 (lot sizes), ACC-4680. Uses the helpers of the
## suite above. Each published worked example is asserted as printed, then reworked; plans of the player's own are judged
## by their effect, and the game's own planning models must agree with the lesson.
const Capacity=preload("res://game/sim/capacity_plan.gd")
const Scheduling=preload("res://game/sim/scheduling.gd")

func run() -> void:
	pr4()
	pr6()
	pr7()
	if failures.is_empty(): print("PASS: planning and control modules %d checks: ACC-4680 to ACC-4683" % checks)
	quit(0 if failures.is_empty() else 1)

## The criteria and cells a plan fails. `plan` is {column: [one value a row]} laid over the right answers.
func fails(m: Dictionary, sid: String, plan: Dictionary) -> Array:
	var r: Dictionary=judge(m,sid,planned(m,sid,plan))
	return r.keys().filter(func(k): return (k.begins_with("crit.") or k.begins_with("ok.")) and not r[k])

func planned(m: Dictionary, sid: String, plan: Dictionary) -> Dictionary:
	var cells: Dictionary=right_cells(m,sid)
	var ids: Array=Module.register_spec(m,sid).rows.map(func(r): return str(r.id))
	for col in plan:
		for i in ids.size(): cells["%s.%s" % [ids[i],col]]=float(plan[col][i])
	return cells

func pr4() -> void:
	var file:="pr4-rough-cut-capacity.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# University of Vienna, KFK PM chapter 7, slide 118. Printed: assembly 1133, 1083, 1333!! and 883 h of 1200; inspection
	# 107, 104, 128!! and 83 h of 110.
	var plan: Array=[[1000,0,1500,600],[1000,500,1500,0],[1000,500,1500,600],[1000,0,1500,0]]
	var hours=func(minutes: Array) -> Array: return plan.map(func(w): return range(4).reduce(func(sum,i): return sum+w[i]*minutes[i],0.0)/60.0)
	var assembly: Array=hours.call([20,24,22,25])
	var inspection: Array=hours.call([2,2.5,2,2.4])
	check(assembly.map(func(x): return int(x))==[1133,1083,1333,883] and inspection.map(func(x): return roundi(x))==[107,104,128,83],"PR4 published: Vienna slide 118 %s %s" % [assembly,inspection])
	# Najy 2014, table 2, department 1: printed 650, 770, 780 and 670 h for weeks 1 to 4.
	var syringes: Array=[[1500,2000,2300],[1800,3000,2300],[2000,2500,2300],[1500,2000,2500]]
	check(syringes.map(func(w): return roundi(w[0]*0.20+w[1]*0.06+w[2]*0.10))==[650,770,780,670],"PR4 published: Najy, department 1")
	var spec: Dictionary=Module.register_spec(m,"s1").answer.cells
	for i in 4:
		var w: String="w%d." % (i+1)
		check(Reg.accepts(spec[w+"asm"].accept[0],[1133,1083,1333,883][i]) and Reg.accepts(spec[w+"ins"].accept[0],[107,104,128,83][i]) and not Reg.accepts(spec[w+"asm"].accept[0],assembly[i]+5),"PR4 s1: the printed hours of week %d are accepted" % (i+1))
		# The game's capacity report calls the same week too full, and only that week.
		var report: Dictionary=Capacity.plan({0:roundi(assembly[i]*60),1:roundi(inspection[i]*60)},{0:1200*60,1:110*60})
		check((spec[w+"say"].accept==["both"])==report.rows.all(func(r): return r.state=="over") and report.rows.any(func(r): return r.state=="over")==(i==2),"PR4 s1: the game's capacity report agrees on week %d" % (i+1))
	check(assembly.reduce(func(a,b): return a+b)<4800 and inspection.reduce(func(a,b): return a+b)<440 and inspection[2]/110>assembly[2]/1200,"PR4 s1: the month as a whole fits, and inspection is the tighter step")
	# ETH Zurich exercise 14.7.1. Printed: theoretical 400, demonstrated 230 with week 2 brought to five days.
	var made: Array=[220,160*5/4.0,240,280,220,220]
	var right: Dictionary=Walk.right(Module.scenario(m,"s2"))
	check(Stats.mean(made)==230.0 and right.paper==5*10*8 and right.paper==400 and right.proven==230 and absf(right.full-24500.0/230)<0.1 and right.ana==2*400-480,"PR4 s2: ETH 14.7.1 as printed "+str(right))
	# s3: the paint line and assembly, reworked here from the hours a piece; two different plans pass.
	var stock: Dictionary={"tables":[28,32,40,24,40,32],"benches":[62,66,60,32,64,48],"extra":[0,0,0,0,0,0]}
	var extra: Dictionary={"tables":[22,28,38,36,40,32],"benches":[60,64,64,32,64,48],"extra":[0,0,0,6,0,0]}
	check(fails(m,"s3",stock).is_empty() and fails(m,"s3",extra).is_empty(),"PR4 create: a plan with stock and a plan with extra hours both pass %s %s" % [fails(m,"s3",stock),fails(m,"s3",extra)])
	check(fails(m,"s3",{"tables":[20,24,36,44,40,32],"benches":[48,40,60,72,64,48],"extra":[0,0,0,0,0,0]})==["ok.w4.tables","crit.paint","crit.crew"],"PR4 create: painting what is due overfills week 4")
	check(fails(m,"s3",stock.merged({"benches":[62,66,60,24,72,48]},true)).has("crit.benches"),"PR4 create: putting work off leaves customers without benches")
	check(fails(m,"s3",stock.merged({"tables":[20,24,36,40,40,32],"benches":[62,66,76,16,64,48]},true)).has("crit.crew"),"PR4 create: only benches early helps the paint line and overfills assembly")
	check(fails(m,"s3",stock.merged({"benches":[72,67,60,21,64,48]},true))==["crit.benches"],"PR4 create: the store holds 50 benches, not 51")
	check(fails(m,"s3",extra.merged({"extra":[3,3,3,6,0,0]},true))==["crit.rest"],"PR4 create: 15 extra hours are too many")
	check(Module.check_task(m,"s3",{"state":{"cells":planned(m,"s3",stock),"order":[]}},"en").criteria[0].text.ends_with("Yours, row by row: 29.5, 32.5, 35, 20, 36, 28."),"PR4 create: the player sees the paint hours of each week")
	# s4: hours left follow from the released plan.
	var s4: Dictionary=right_cells(m,"s4")
	var left: Array=range(6).map(func(i): return [36,36,36,20,36,36][i]-[31,30,36,20,36,28][i])
	check(s4["sales.left"]==left[5]-12*0.5 and s4["bench.left"]==left[4] and s4["service.left"]==left[3]+16 and is_equal_approx(s4["rework.left"],left[4]-0.05*36) and s4["train.left"]==left[1]-8,"PR4 s4: hours left "+str(left))
	check(left[1]>=1.8 and left[0]>=2,"PR4 s4: the work that must move fits in the week named")
	# f1: the surgeons' list and two weeks that work.
	var list: Array=[[5,4],[4,6],[4,4],[6,2],[3,6]]
	var f1: Dictionary=right_cells(m,"f1")
	for i in 5: check(f1["d%d.wish" % (i+1)]==list[i][0]*1.5+list[i][1]*0.5,"PR4 f1: washer hours of day %d" % (i+1))
	var week: Dictionary={"hips":[5,4,3,6,4],"hands":[5,6,3,2,6]}
	check(fails(m,"f1",week).is_empty() and fails(m,"f1",{"hips":[5,5,2,6,4],"hands":[4,5,6,2,5]}).is_empty(),"PR4 f1: two different weeks pass")
	check(fails(m,"f1",{"hips":[5,4,4,6,3],"hands":[4,6,4,2,6]})==["crit.washer"],"PR4 f1: the list as it came does not fit Wednesday")
	check(fails(m,"f1",{"hips":[5,4,4,6,3],"hands":[4,7,0,2,9]})==["crit.steriliser"],"PR4 f1: moving only hands overfills the steriliser")
	check(fails(m,"f1",{"hips":[5,4,3,6,3],"hands":[5,6,3,2,6]})==["crit.hips"],"PR4 f1: an operation left out is not a plan")
	slips(m,"s1")
	slips(m,"s3",planned(m,"s3",stock))
	slips(m,"s4")
	slips(m,"f1",planned(m,"f1",week))
	finish(m,file,p,{"s3":planned(m,"s3",stock),"f1":planned(m,"f1",week)})

## Finish times when `order` runs on one machine. Written out here, so that it checks the module's own clock.
func one_machine(order: Array, jobs: Dictionary, start: float=0.0) -> Dictionary:
	var out: Dictionary={}
	var clock: float=start
	for id in order:
		if jobs[id].get("ready",0)>clock: clock=jobs[id].ready
		clock+=jobs[id].work
		out[id]=clock
	return out

## The order the game's own dispatch rule gives, asked again each time the machine is free.
func dispatched(jobs: Dictionary, rule: String, start: float=0.0) -> Array:
	var ids: Array=jobs.keys()
	var out: Array=[]
	var clock: float=start
	while out.size()<ids.size():
		var queue: Array=[]
		for i in ids.size():
			if ids[i] not in out and jobs[ids[i]].get("ready",0)<=clock: queue.append({"id":ids[i],"arrival":int(jobs[ids[i]].get("ready",0))*100+i,"due":jobs[ids[i]].due,"work":jobs[ids[i]].work,"status":"queued"})
		out.append(Scheduling.dispatch(queue,rule))
		clock+=jobs[out.back()].work
	return out

func turns(order: Array, rows: Array) -> Array:
	return rows.map(func(r): return order.find(str(r.id))+1)

func pr6() -> void:
	var file:="pr6-dispatch-rules.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# University of Kentucky, course 300, one machine. Printed: average time 60, 47.6, 54.4 and 60.4 days and average days
	# late 13.8, 15.6, 8.4 and 13.4 for first come, shortest, due date and critical ratio (1.5, 1.7, 2.5, 5.0 and 3.3).
	var jobs: Dictionary={"A":{"work":20,"due":30},"B":{"work":30,"due":50},"C":{"work":10,"due":25},"D":{"work":16,"due":80},"E":{"work":18,"due":60}}
	var printed: Dictionary={"fcfs":["fifo",["A","B","C","D","E"],60.0,13.8],"spt":["shortest",["C","D","E","A","B"],47.6,15.6],"edd":["due",["C","A","B","E","D"],54.4,8.4],"cr":["",["A","B","C","E","D"],60.4,13.4]}
	var ratio: Array=jobs.keys()
	ratio.sort_custom(func(a,b): return float(jobs[a].due)/jobs[a].work<float(jobs[b].due)/jobs[b].work)
	check(ratio==printed.cr[1] and jobs.keys().map(func(j): return "%.1f" % (float(jobs[j].due)/jobs[j].work))==["1.5","1.7","2.5","5.0","3.3"],"PR6 published: the printed ratios give the printed order")
	var s1: Dictionary=right_cells(m,"s1")
	var s2: Dictionary=Module.register_spec(m,"s2").answer.cells
	for k in printed:
		var done: Dictionary=one_machine(printed[k][1],jobs)
		var late: Array=done.keys().map(func(j): return maxf(0.0,done[j]-jobs[j].due))
		check(is_equal_approx(Stats.mean(done.values()),printed[k][2]) and is_equal_approx(Stats.mean(late),printed[k][3]),"PR6 published: %s gives %s and %s" % [k,printed[k][2],printed[k][3]])
		check(Reg.accepts(s2[k+".flow"].accept[0],printed[k][2]) and Reg.accepts(s2[k+".late"].accept[0],printed[k][3]) and s2[k+".worst"].accept==[late.max()],"PR6 s2: the printed figures of %s are accepted" % k)
		if printed[k][0]!="": check(dispatched(jobs,printed[k][0])==printed[k][1],"PR6: the game's rule %s runs the jobs in the printed order" % printed[k][0])
		if k!="fcfs": check(jobs.keys().all(func(j): return s1["%s.%s" % [j,k]]==done[j]),"PR6 s1: finish days of "+k)
	# s3: [now, first job, second job], a job as [hours here, hours elsewhere, due]. The keyed job has the lower ratio, and
	# starting it never makes the longest delay worse than starting the other one. (Line 4 is a quality hold, not a race.)
	var s3: Dictionary=Module.register_spec(m,"s3").answer.cells
	var moments: Dictionary={"m1":[8,[2,6,20],[2,0,12]],"m2":[10,[2,6,20],[2,0,12]],"m3":[14,[4,0,12],[3,0,17]],"m5":[14,[1,7,22],[3,0,18]]}
	var delay=func(now: int, one: Array, two: Array) -> int: return maxi(0,maxi(now+one[0]+one[1]-one[2],now+one[0]+two[0]+two[1]-two[2]))
	for k in moments:
		var at: Array=moments[k]
		var ratios: Array=at.slice(1).map(func(j): return float(j[2]-at[0])/(j[0]+j[1]))
		var first: bool=s3[k+".next"].accept==["a"]
		check(Reg.accepts(s3[k+".first"].accept[0],ratios[0]) and Reg.accepts(s3[k+".second"].accept[0],ratios[1]) and first==(ratios[0]<ratios[1]),"PR6 s3: ratios and choice of "+k)
		check(delay.call(at[0],at[1 if first else 2],at[2 if first else 1])<=delay.call(at[0],at[2 if first else 1],at[1 if first else 2]),"PR6 s3: the right answer of %s is also the better job to start" % k)
	# s4 and f1: no plain rule keeps every promise, whoever asks for it; the module's stored rivals are those of the game's rules.
	var good: Dictionary={"s4":["clinic","school","bakery","cinema","brewery","port","farm"],"f1":["emergency","study","surgery","dialysis","wards","clinic"]}
	var plans: Dictionary={}
	for sid in good:
		var task: Dictionary=Module.scenario(m,sid).task
		var rows: Array=Module.register_spec(m,sid).rows
		var own: Dictionary=task.criteria[0].jobs
		var start: float=task.criteria[0].start
		check(task.criteria.all(func(c): return c.jobs==own and c.start==start) and rows.all(func(r): return str(r.label.en).contains(": %d %s, due" % [own[r.id].work,"h" if sid=="s4" else "min"])),"PR6 %s: every check uses the hours the player reads" % sid)
		for rule in ["fifo","shortest","due"]: check(not fails(m,sid,{"turn":turns(dispatched(own,rule,start),rows)}).filter(func(k): return k.begins_with("crit.")).is_empty(),"PR6 %s: %s alone breaks a promise" % [sid,rule])
		for i in 2: check(turns(dispatched(own,["shortest","due"][i],start),rows)==rows.map(func(r): return int(task.rivals[i].cells[r.id+".turn"])),"PR6 %s: rival %d is the game's own rule" % [sid,i+1])
		plans[sid]=planned(m,sid,{"turn":turns(good[sid],rows)})
		check(fails(m,sid,{"turn":turns(good[sid],rows)}).is_empty(),"PR6 %s: a good order passes %s" % [sid,fails(m,sid,{"turn":turns(good[sid],rows)})])
	var shop: Array=Module.register_spec(m,"s4").rows
	check(fails(m,"s4",{"turn":turns(["cinema","clinic","port","school","brewery","bakery","farm"],shop)}).is_empty(),"PR6 create: a second, different order passes")
	check(fails(m,"s4",{"turn":[7,7,7,7,7,7,7]}).has("crit.flow"),"PR6 create: one turn for everybody is no order")
	var shown: Array=Module.check_task(m,"s4",{"state":{"cells":plans.s4,"order":[]}},"en").criteria
	check(shown[0].text.contains("Done one after another at 4, 10, 13, 15, 24, 29, 41") and shown[1].text.ends_with("Yours: 7."),"PR6 create: the player sees when each job is done "+str(shown))
	check(Module.check_task(m,"s4",{"state":{"cells":plans.s4,"order":[]}},"es").criteria[0].text.contains("Tu resultado: 18,57.") and shown[0].text.contains("Yours: 18.57."),"PR6 create: the average has two decimals, and a comma in Spanish")
	var beside: Dictionary=Module.compared(m,"s4",{"state":{"cells":plans.s4,"order":[]}})
	check(beside.answers.size()==3 and beside.rows.size()==3 and beside.rows[1].values==[7.0,9.0,5.0],"PR6 create: the plan stands beside shortest first and due date first "+str(beside))
	slips(m,"s1")
	slips(m,"s2")
	slips(m,"s3")
	slips(m,"s4",plans.s4)
	slips(m,"f1",plans.f1)
	finish(m,file,p,plans)

## [set-up cost, stock left at the end of each period] of one lot plan, written out here to check the module's own sums.
func lot_plan(made: Array, needed: Array, setup: float, opening: float=0.0) -> Array:
	var stock: float=opening
	var left: Array=[]
	for i in made.size():
		stock+=made[i]-needed[i]
		left.append(stock)
	return [setup*made.filter(func(x): return x>0).size(),left]

func total(list: Array) -> float:
	return list.reduce(func(sum,x): return sum+x,0.0)

func pr7() -> void:
	var file:="pr7-lot-sizes.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# ETH Zurich, figure 12.4.2.1. Printed totals: optimum 355, part period balancing 365, period order quantity 395, EOQ 475.
	var needed: Array=[10,20,110,50,70,40]
	var printed: Dictionary={"best":[[30,0,160,0,110,0],355.0],"ppb":[[30,0,270,0,0,0],365.0],"poq":[[140,0,0,160,0,0],395.0],"eoq":[[140,0,0,140,0,140],475.0]}
	var s1: Dictionary=right_cells(m,"s1")
	for k in printed:
		var worked: Array=lot_plan(printed[k][0],needed,100.0)
		var carried: float=0.5*total(worked[1].slice(0,5))
		check(worked[0]+carried==printed[k][1] and s1[k+".total"]==printed[k][1] and s1[k+".setups"]==worked[0] and s1[k+".carry"]==carried and s1[k+".left"]==worked[1][5],"PR7 published: ETH plan %s costs %s" % [k,printed[k][1]])
		check(str(Module.register_spec(m,"s1").rows.filter(func(r): return r.id==k)[0].label.en).ends_with(": "+", ".join(printed[k][0].map(func(x): return str(x)))),"PR7 s1: the player reads the lots of plan "+k)
	check(s1["each.total"]==600.0 and roundi(Stats.eoq(300,100,0.5*6))==141,"PR7 published: ETH lot of 141 for steady demand, from the game's own formula")
	# American University in Cairo, MENG 445. Stock is charged on the average: half a period in its own period. Printed: part
	# period balancing 1,022 and Silver-Meal 966. Each lot covers whole periods.
	var cairo=func(groups: Array) -> float: return groups.reduce(func(sum,lot): return sum+150.0+range(lot.size()).reduce(func(part,i): return part+2.0*lot[i]*(i+0.5),0.0),0.0)
	check(cairo.call([[10,15,12],[16,15,12],[18,14,22],[16]])==1022.0 and cairo.call([[10,15,12],[16,15,12],[18,14],[22,16]])==966.0,"PR7 published: Gaafar's two plans")
	# s2: the formula, the flat curve and the hours.
	var s2: Dictionary=Walk.right(Module.scenario(m,"s2"))
	var year=func(lot: float, setup: float) -> float: return 9600.0/lot*setup+lot/2*4
	check(s2.eoq==Stats.eoq(9600,75,4) and s2.cost==year.call(600,75) and s2.big==year.call(900,75) and s2.quick==Stats.eoq(9600,75/4.0,4) and is_equal_approx(s2.least,9600/((1800-9600*0.18)/1.5)),"PR7 s2 reworked "+str(s2))
	check(s2.big/s2.cost<1.09,"PR7 s2: half as much again costs under 9% more")
	# s3: the cheapest plan does not fit the press; others pass.
	var good: Dictionary={"brackets":[40,80,0,80,50,50],"covers":[40,0,70,0,40,30]}
	var other: Dictionary={"brackets":[40,80,0,80,50,50],"covers":[30,10,70,0,40,30]}
	check(fails(m,"s3",good).is_empty() and fails(m,"s3",other).is_empty() and fails(m,"s3",{"brackets":[40,80,0,80,50,55],"covers":[40,0,70,0,40,35]}).is_empty(),"PR7 create: different plans pass %s %s" % [fails(m,"s3",good),fails(m,"s3",other)])
	check(fails(m,"s3",{"brackets":[40,80,0,130,0,50],"covers":[40,0,70,0,70,0]})==["ok.w4.brackets","crit.press"],"PR7 create: the cheapest plan, $670, does not fit week 4")
	check(fails(m,"s3",{"brackets":[40,80,0,80,50,60],"covers":[40,0,70,0,40,40]})==["crit.press"],"PR7 create: ten more of each in the last week need 35 hours of 34")
	check(fails(m,"s3",{"brackets":[40,60,20,80,50,50],"covers":[30,10,50,20,40,30]})==["ok.w4.covers","crit.press","crit.cost"],"PR7 create: a lot every week eats the press and the money")
	check(fails(m,"s3",{"brackets":[100,0,100,0,100,0],"covers":[40,0,70,0,70,0]})==["crit.press"],"PR7 create: a lot every two weeks overfills the press")
	check(fails(m,"s3",{"brackets":[40,80,0,80,50,40],"covers":[40,0,70,0,40,30]})==["crit.brackets"],"PR7 create: a customer without brackets")
	var set: Array=lot_plan(good.brackets,[40,60,20,80,50,50],60.0)
	var rest: Array=lot_plan(good.covers,[30,10,50,20,40,30],90.0)
	var told: Array=Module.check_task(m,"s3",{"state":{"cells":planned(m,"s3",good),"order":[]}},"en").criteria
	check(set[0]+rest[0]==660 and total(set[1])+1.5*total(rest[1])==65 and told[3].text.ends_with("Yours: 660 + 65 = 725.") and told[2].text.ends_with("Yours, row by row: 31, 19, 32, 19, 33, 29."),"PR7 create: the player sees set-ups and stock, and the press hours "+str(told))
	var beside: Dictionary=Module.compared(m,"s3",{"state":{"cells":planned(m,"s3",good),"order":[]}})
	check(beside.rows.map(func(r): return r.values)==[[660.0,900.0,450.0],[65.0,0.0,280.0],[725.0,900.0,730.0]],"PR7 create: set-ups against stock, beside two plain rules "+str(beside))
	# s4: every figure follows from the part of case 2.
	var s4: Dictionary=right_cells(m,"s4")
	var figures: Dictionary={"pallet":year.call(640,75),"quarter":year.call(2400,75),"small":9600*0.18+96*1.5,"fixture":year.call(300,18.75),"design":5*200-250}
	var asked: Dictionary=Module.register_spec(m,"s4").answer.cells
	for k in figures: check(Reg.accepts(asked[k+".figure"].accept[0],figures[k]),"PR7 s4: figure of %s is %s" % [k,figures[k]])
	check(figures.fixture+500<2400 and year.call(600,18.75)==1500 and s4["fixture.say"]=="change","PR7 s4: the fixture pays, and more so with smaller lots")
	# f1: the clinic's orders.
	var orders: Dictionary={"order":[130,0,150,0,100,0]}
	var fridge: Array=lot_plan(orders.order,[50,90,30,120,60,40],90.0,30.0)
	check(fridge[0]+0.5*total(fridge[1])==455 and fridge[1].min()>=20 and fridge[1].max()<=150 and fails(m,"f1",orders).is_empty() and fails(m,"f1",{"order":[140,0,150,0,95,0]}).is_empty(),"PR7 f1: two different order plans pass")
	check(fails(m,"f1",{"order":[40,90,150,0,60,40]})==["crit.cost"],"PR7 f1: a delivery every week costs $570")
	check(fails(m,"f1",{"order":[380,0,0,0,0,0]})==["ok.w1.order","crit.doses","crit.cost"],"PR7 f1: one delivery does not fit the fridge")
	slips(m,"s1")
	slips(m,"s3",planned(m,"s3",good))
	slips(m,"s4")
	slips(m,"f1",planned(m,"f1",orders))
	finish(m,file,p,{"s3":planned(m,"s3",good),"f1":planned(m,"f1",orders)})
