extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules PJ1 (critical path), FI7 (weekly cash forecast) and FI12 (special order), ACC-4940, ACC-4941 and ACC-5190.
## The helpers come from the planning and warehouse suite. Published examples are asserted as printed; the module's own cases
## are worked out again here, and every set of choices is played to show that no wrong idea passes.
const Model=preload("res://game/sim/simulation.gd")
const Player=preload("res://game/ui/module_player.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	published_networks()
	published_cash()
	pj1()
	fi7()
	fi12()
	for file in ["pj1-critical-path","fi7-weekly-cash-forecast","fi12-special-order"]: spanish_numbers(file)
	await on_screen()
	if failures.is_empty(): print("PASS: plan and cash modules %d checks: ACC-4940, ACC-4941, ACC-5190" % checks)
	quit(0 if failures.is_empty() else 1)

## Spanish amounts read as the game writes them, "8.000 $": no "$8", no "8,000", no "0.4".
func spanish_numbers(file: String) -> void:
	var line:=RegEx.create_from_string("\"es\": \".*")
	var english:=RegEx.create_from_string("\\$\\d|\\d,\\d{3} \\$|\\d,000|\\d\\.\\d{1,2}(?!\\d)")
	var lines: Array=line.search_all(FileAccess.get_file_as_string("res://Training/modules/%s.json" % file))
	var bad: Array=lines.map(func(m): return m.get_string()).filter(func(t): return english.search(t)!=null)
	check(not lines.is_empty() and bad.is_empty(),"%s: Spanish numbers in the Spanish style %s" % [file,bad])

func tasks(rows: Dictionary) -> Dictionary: # {id: [time, "ab"]} to the shape critical_path reads
	var out: Dictionary={}
	for id in rows: out[id]={"time":rows[id][0],"after":Array(rows[id][1].split(",",false))}
	return out

func published_networks() -> void:
	# Hendrickson (Carnegie Mellon), chapter 10, tables 10-2 and 10-3, as printed. H and I both end the project.
	var nine: Dictionary=tasks({"a":[4,""],"b":[3,""],"c":[8,"a"],"d":[7,"a"],"e":[9,"b,c"],"f":[12,"b,c"],"g":[2,"d,e"],"h":[5,"d,e"],"i":[6,"f,g"]})
	var net: Dictionary=Stats.critical_path(nine)
	check(net.finish==30.0 and net.critical==["a","c","f","i"],"Hendrickson 10-3: 30 days, critical A, C, F, I: "+str(net))
	var early: Array=[0,0,4,4,12,12,21,21,24]
	var late: Array=[0,9,4,15,13,12,22,25,24]
	for i in 9:
		var t: Dictionary=net.tasks["abcdefghi"[i]]
		check(t.early==early[i] and t.late==late[i] and t.float==late[i]-early[i],"Hendrickson 10-3: earliest and latest start of %s" % "ABCDEFGHI"[i])
	check(net.tasks.d.float==11.0,"Hendrickson 10.4: total float of D is 11")
	for change in [["e",2,31],["d",11,30],["d",12,31]]:
		var later: Dictionary=nine.duplicate(true)
		later[change[0]].time+=change[1]
		check(Stats.critical_path(later).finish==change[2],"%s takes %d longer: %d" % change)
	# Hendrickson, chapter 11, example 11-5, shortened step by step: 32, 28, 22, 21, 19 and 18 days for $70,000 to $120,000.
	var plan: Dictionary=tasks({"a":[6,""],"b":[1,"a"],"c":[8,""],"d":[5,"c"],"e":[9,"b,c"],"f":[12,"d,e"],"g":[3,"f"]})
	check(Stats.critical_path(plan).finish==32.0,"Hendrickson 11-5: 32 days before anything is shortened")
	for step in [[{"e":5},28],[{"f":6},22],[{"c":7},21],[{"a":4,"c":5},19],[{"g":2},18]]:
		for id in step[0]: plan[id].time=step[0][id]
		check(Stats.critical_path(plan).finish==step[1],"Hendrickson 11-5: %d days" % step[1])
	# Beasley, OR-Notes: 24 weeks at normal times, 16 at crash times, activity 2 with 6 weeks of slack at 18 weeks.
	var weeks: Dictionary=tasks({"1":[6,""],"2":[2,""],"3":[3,"1"],"4":[2,"2"],"5":[4,"3"],"6":[1,"4"],"7":[1,"5,6"],"8":[6,"7"],"9":[3,"8"],"10":[1,"8"],"11":[1,"9,10"]})
	var limit: Dictionary={"1":[2,70],"2":[1,50],"5":[2,40],"8":[3,20],"9":[1,40]}
	check(Stats.critical_path(weeks).finish==24.0 and Stats.critical_path(weeks).critical==["1","3","5","7","8","9","11"],"Beasley: 24 weeks along 1-3-5-7-8-9-11")
	# The cheapest way to 19 weeks costs 140, and to 16 weeks 320 on top of the normal 500 (printed: 820), through the lesson's own criterion.
	var register: Dictionary={"rows":weeks.keys().map(func(id): return {"id":id,"label":id}),"columns":[{"id":"cut","kind":"number","label":"cut"}]}
	for id in weeks: weeks[id].merge({"cut":limit.get(id,[0,0])[0],"price":limit.get(id,[0,0])[1]})
	var least: Dictionary={}
	for n in 3*2*3*4*2:
		var cut: Dictionary={"1":n%3,"2":(n/3)%2,"5":(n/6)%3,"8":(n/18)%4,"9":(n/72)%2}
		var cells: Dictionary={}
		for id in weeks: cells[id+".cut"]=float(cut.get(id,0))
		var got: Dictionary=Module.network({"sets":"cut","column":"cut","tasks":weeks},register,{"cells":cells})
		least[got.finish]=minf(least.get(got.finish,INF),got.cost)
	check(least.keys().min()==16.0 and least[16.0]==820.0-500.0 and least[19.0]==140.0 and least[23.0]==20.0 and least[24.0]==0.0,"Beasley: the cheapest price of each finish "+str(least))
	check(Stats.critical_path(tasks({"a":[1,"b"],"b":[1,"a"]})).has("error") and Stats.critical_path(tasks({"a":[1,"z"]})).has("error"),"a loop and an unknown task are refused")
	check(Stats.critical_path({}).finish==0.0 and Stats.critical_path(tasks({"a":[3,""],"m":[0,"a"],"b":[3,""]})).critical.size()==3,"an empty plan, a milestone and two critical chains")
	check(Stats.call_named("critical_path",[nine,"float","d"]).value==11.0 and Stats.call_named("critical_path",[nine,"finish"]).value==30.0 and Stats.call_named("critical_path",[nine,"late","z"]).has("error"),"module data can name one figure of a network")

func published_cash() -> void:
	# ACCA, 'Cash budgets', in $000: opening 150; printed closing balances 12, (30) and 94, while gross profit is 120, 160 and 219.
	check(Stats.project(150,[30,202,374],[45+88+35,75+119+50,108+69+73])==[12.0,-30.0,94.0],"ACCA: closing cash 12, (30), 94")
	# Managerial Accounting 7.5, Leed Company: first quarter -6,750; $11,750 borrowed keeps 5,000, and goes back with 3%.
	var receipts: Array=[560000,1200000,1120000,920000]
	var payments: Array=[696750,824500,916500,1304250]
	var register: Dictionary={"rows":[{"id":"loan","label":"loan"}],"columns":[{"id":"do","kind":"choice","label":"do","choices":[{"id":"no","label":"no"},{"id":"yes","label":"yes"}]}]}
	var rule: Dictionary={"column":"do","opening":130000,"receipts":receipts,"payments":payments,"min":5000,"moves":{"loan":{"no":[],"yes":[11750,-11750-353,0,0]}}}
	check(Module.cash_path(rule,register,{"cells":{"loan.do":"no"}})[0]==-6750.0,"Leed: the first quarter ends at -6,750")
	check(Module.cash_path(rule,register,{"cells":{"loan.do":"yes"}})==[5000.0,368397.0,571897.0,187647.0],"Leed: with the loan 5,000, 368,397, 571,897 and 187,647")
	check(Module.cash_path(rule,register,{"cells":{}}).is_empty(),"a blank page forecasts nothing")

func pj1() -> void:
	var file:="pj1-critical-path.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# s1: the critical path follows from the links the player draws, right or wrong.
	var task: Dictionary=Module.scenario(m,"s1").task
	var drawn: Dictionary=Module.check_task(m,"s1",{"links":task.accept[0]},"en")
	var chain: Array=drawn.network.filter(func(bar): return not bar.open).map(func(bar): return bar.name)
	check(drawn.metrics["ok.diagram"] and chain==["Unpack press","Build panel","Connect","Test run"] and drawn.network.map(func(bar): return bar.to).max()==33.0,"PJ1 s1: 33 hours, and the heavy work is not critical: "+str(chain))
	var row: Array=range(1,task.nodes.size()).map(func(i): return [task.nodes[i-1].id,task.nodes[i].id])
	var queue: Dictionary=Module.check_task(m,"s1",{"links":row},"en")
	check(not queue.metrics["ok.diagram"] and queue.network.map(func(bar): return bar.to).max()==64.0 and queue.network.all(func(bar): return not bar.open),"PJ1 s1: one job after another takes 64 hours, all critical")
	check(not Module.check_task(m,"s1",{"links":[]},"en").has("network"),"PJ1 s1: a blank page draws nothing")
	# s2: every cell from the published network, worked out by the statistics engine.
	var nine: Dictionary=tasks({"a":[4,""],"b":[3,""],"c":[8,"a"],"d":[7,"a"],"e":[9,"b,c"],"f":[12,"b,c"],"g":[2,"d,e"],"h":[5,"d,e"],"i":[6,"f,g"]})
	var net: Dictionary=Stats.critical_path(nine)
	var cells: Dictionary=right_cells(m,"s2")
	for id in nine:
		check(cells[id+".early"]==net.tasks[id].early and cells[id+".late"]==net.tasks[id].late and cells[id+".crit"]==("yes" if id in net.critical else "no"),"PJ1 s2 %s: early, late and critical follow the network" % id)
		check(Reg.computed(m.registers.move,{"cells":cells},id,"spare")==net.tasks[id].float,"PJ1 s2 %s: the spare hours show themselves" % id)
	slips(m,"s2")
	# s3: every way to buy hours. Three pass; none keeps an hour that saves nothing, none touches the guard test.
	var buy: Dictionary=m.registers.buy
	var plan: Dictionary=Module.scenario(m,"s3").task.network
	var ids: Array=plan.tasks.keys().filter(func(id): return int(plan.tasks[id].cut)>0)
	var cut: Dictionary={}
	for id in plan.tasks: cut[id+".cut"]=0.0
	check(Module.network(plan,buy,{"cells":cut}).finish==38.0,"PJ1 s3: the plan ends at hour 38 when nothing is bought")
	var all: int=ids.reduce(func(product,id): return product*(int(plan.tasks[id].cut)+1),1)
	var fit: Array=[]
	var idle: int=0
	for n in all:
		var rest: int=n
		for id in ids:
			cut[id+".cut"]=float(rest%(int(plan.tasks[id].cut)+1))
			rest/=int(plan.tasks[id].cut)+1
		var got: Dictionary=Module.network(plan,buy,{"cells":cut})
		if got.finish<=34.0 and got.cost<=560.0 and cut["test.cut"]==0.0:
			fit.append(cut.duplicate())
			if got.off or got.moved: idle+=1
	check(fit.size()==3 and idle==0,"PJ1 s3: %d of %d ways to buy hours pass, %d with a useless hour" % [fit.size(),all,idle])
	for good in fit:
		var r: Dictionary=judge(m,"s3",good)
		check(r["crit.finish"] and r["crit.cost"] and r["ok.test.cut"] and not r.keys().any(func(k): return k.begins_with("misconception.")),"PJ1 s3: a passing plan names no mistake")
	var zero: Dictionary={}
	for id in plan.tasks: zero[id+".cut"]=0.0
	check(judge(m,"s3",zero.merged({"cable.cut":4.0},true)).get("misconception.any_faster_helps",false),"PJ1 s3: buying hours on the cable names the mistake")
	var far: Dictionary=judge(m,"s3",zero.merged({"floor.cut":4.0},true))
	check(far.get("misconception.path_never_moves",false) and not far.has("misconception.any_faster_helps") and not far["crit.finish"],"PJ1 s3: four hours on the floor alone: the panel is the longest chain by then")
	check(judge(m,"s3",zero.merged({"test.cut":3.0},true)).get("misconception.test_is_spare_time",false),"PJ1 s3: a shorter guard test names the mistake")
	check(not judge(m,"s3",{}).keys().any(func(k): return k.begins_with("misconception.")) and not judge(m,"s3",{})["crit.cost"],"PJ1 s3: a blank page passes nothing and names nothing")
	var beside: Dictionary=Module.compared(m,"s3",{"state":{"cells":fit[0],"order":[]}},"en")
	check(beside.rows.size()==2 and beside.rows[0].values[1]>34.0 and beside.rows[1].values[2]>560.0,"PJ1 s3: the cheapest hours come too late, an hour off every job costs too much "+str(beside.rows.map(func(r): return r.values)))
	# s4: every timetable of 20 hours, crane and electrician in every order. 12 pass, none is shorter, and the network says 18.
	var table: Dictionary=Module.scenario(m,"s4").task.network
	check(Stats.critical_path(table.tasks).finish==18.0,"PJ1 s4: the network alone says 18 hours")
	var starts: Array=[]
	timetables(table.tasks,Stats.critical_path(table.tasks),20.0,{},starts)
	var ends: Array=starts.map(func(s): return Module.network(table,m.registers.table,{"cells":s}).finish)
	check(starts.size()==12 and ends.min()==20.0,"PJ1 s4: %d timetables of 20 hours work, none of 19" % starts.size())
	for s in starts:
		var r: Dictionary=judge(m,"s4",s)
		check(r["crit.early"] and r["crit.clash"] and r["crit.finish"],"PJ1 s4: a timetable that works is accepted")
	var loose: Array=Module.check_task(m,"s4",{"state":{"cells":starts[0],"order":[]}},"en").network.filter(func(bar): return bar.open).map(func(bar): return bar.name)
	loose.sort()
	check(loose==["New air duct","Rewire the panel"],"PJ1 s4: with one crane the fan lift has no spare time either, only the duct and the panel do: "+str(loose))
	var soon: Dictionary={}
	for id in table.tasks: soon[id+".start"]=Stats.critical_path(table.tasks).tasks[id].early
	var twice: Dictionary=judge(m,"s4",soon)
	check(twice["crit.early"] and twice["crit.finish"] and not twice["crit.clash"] and twice.get("misconception.network_counts_people",false),"PJ1 s4: the network's own hours book the crane twice")
	check(judge(m,"s4",starts[0].merged({"new.start":5.0},true)).get("misconception.start_on_hope",false),"PJ1 s4: the new oven cannot come before the old one is out")
	for pair in [[p.book,drawn],[p.wrong,queue]]: Rubric.record(pair[0],"s1",pair[1].metrics,10) # finish() plays only answers in numbers and choices
	finish(m,file,p,{"s3":fit[0],"s4":starts[0]})

## Every timetable by whole hours that keeps the order, never needs one `who` twice and ends by `limit`.
func timetables(all: Dictionary, net: Dictionary, limit: float, chosen: Dictionary, out: Array) -> void:
	if chosen.size()==all.size():
		out.append(chosen.duplicate())
		return
	var id: String=all.keys()[chosen.size()]
	var from: float=all[id].after.reduce(func(most,before): return maxf(most,chosen[before+".start"]+all[before].time),0.0)
	for hour in range(int(from),int(net.tasks[id].late+limit-net.finish)+1):
		if chosen.keys().any(func(k):
			var other: Dictionary=all[k.get_slice(".",0)]
			return other.who!="" and other.who==all[id].who and hour<chosen[k]+other.time and chosen[k]<hour+all[id].time): continue
		chosen[id+".start"]=float(hour)
		timetables(all,net,limit,chosen,out)
		chosen.erase(id+".start")

## Every plan of a register with one choice column: [{cells, metrics}].
func plans(m: Dictionary, sid: String, col: String) -> Array:
	var spec: Dictionary=Module.register_spec(m,sid)
	var choices: Array=Reg.column(spec,col).choices.map(func(c): return str(c.id))
	var out: Array=[]
	for n in int(pow(choices.size(),spec.rows.size())):
		var cells: Dictionary={}
		var rest: int=n
		for r in spec.rows:
			cells[r.id+"."+col]=choices[rest%choices.size()]
			cells[r.id+".reason"]="It costs least and holds."
			rest/=choices.size()
		out.append({"cells":cells,"metrics":judge(m,sid,cells)})
	return out

func fi7() -> void:
	var file:="fi7-weekly-cash-forecast.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# s1 and f1: the balances follow from the amounts, the first dips below zero although the weeks earn a profit.
	for pair in [["s1",9000.0,-500.0],["f1",4000.0,-2300.0]]:
		var cells: Dictionary=right_cells(m,pair[0])
		var ids: Array=Module.register_spec(m,pair[0]).rows.map(func(r): return str(r.id))
		var left: Array=Stats.project(pair[1],ids.map(func(w): return cells[w+".in"]),ids.map(func(w): return cells[w+".out"]))
		check(left==ids.map(func(w): return float(cells[w+".close"])) and left.min()==pair[2],"FI7 %s: the balances add up, the lowest is %s" % [pair[0],pair[2]])
		var seen: Dictionary=Module.check_task(m,pair[0],{"state":{"cells":cells,"order":[]}},"en")
		check(seen.path.size()==ids.size() and not Module.check_task(m,pair[0],{"state":{"cells":{},"order":[]}},"en").has("path"),"FI7 %s: the player sees the line of balances, a blank page draws none" % pair[0])
		slips(m,pair[0])
	check(9000+12000+4000-6*2000-9000-6*200==2800,"FI7 s1: the profit on the sheet")
	# s2: worked out again from the sheet.
	var bank: Array=Stats.project(6000,[3500,3500,3500,3500,3500,13500,3500,13500],[3000,8000,3000,7000,5000,3000,3000,3000])
	var deep: Dictionary=Walk.right(Module.scenario(m,"s2"))
	check(deep.profit==8*3500+20000-8*3000-9000-1000 and deep.first==1+Module.first_low(bank,0.0) and deep.low==bank.min() and deep.need==2000-bank.min() and deep.end==bank.back(),"FI7 s2: "+str(deep))
	# s3: all 243 plans. Asking always beats not asking, the guard is never the way out, and three different ways pass.
	var fit: Array=plans(m,"s3","do").filter(func(plan): return plan.metrics["crit.cash"] and plan.metrics["crit.price"] and plan.metrics["ok.guard.do"])
	check(fit.size()==3 and fit.all(func(plan): return not "push" in plan.cells.values() and not plan.metrics.keys().any(func(k): return k.begins_with("misconception."))),"FI7 s3: %d of 243 plans pass, none without asking" % fit.size())
	check(fit.any(func(plan): return plan.cells["loan.do"]=="agree") and fit.any(func(plan): return plan.cells["norte.do"]=="agree") and fit.any(func(plan): return plan.cells["sur.do"]=="agree"),"FI7 s3: with the bank, the customer or the supplier")
	var hold: Dictionary={"sur.do":"leave","lease.do":"leave","loan.do":"leave","guard.do":"leave","norte.do":"leave"}
	var one: Dictionary=judge(m,"s3",hold.merged({"norte.do":"agree"},true))
	check(one.get("misconception.first_gap",false) and not one["crit.cash"],"FI7 s3: money brought forward closes week 5 and leaves week 8 open")
	check(not judge(m,"s3",hold).has("misconception.first_gap") and not judge(m,"s3",{}).has("misconception.first_gap"),"FI7 s3: doing nothing, or a blank page, is not that mistake")
	# s4: all 81 plans. Six hold in both futures at the price; five that only hold if the customer keeps the promise do not pass.
	var tried: Array=plans(m,"s4","how")
	var both: Array=tried.filter(func(plan): return plan.metrics["crit.promise"] and plan.metrics["crit.late"] and plan.metrics["crit.price"])
	var hope: Array=tried.filter(func(plan): return plan.metrics["crit.promise"] and not plan.metrics["crit.late"] and plan.metrics["crit.price"])
	check(both.size()==6 and hope.size()==5,"FI7 s4: %d plans hold in both futures, %d only on the promise" % [both.size(),hope.size()])
	check(tried.all(func(plan): return plan.metrics["crit.promise"] or not plan.metrics["crit.late"]),"FI7 s4: a plan for the late date also holds for the promised one")
	var named: Dictionary=Rubric.new_book()
	Rubric.record(named,"s4",hope[0].metrics,10)
	check(Rubric.misconceptions(m,named,"en").any(func(x): return x.id=="promised_dates"),"FI7 s4: a plan built on the promise names the mistake")
	finish(m,file,p,{"s3":fit[0].cells,"s4":both[0].cells})

## What an order leaves: its price less the costs it adds, less a cost paid once, less what the pushed-out work would have left.
func leaves(units: float, price: float, adds: float, once: float=0.0, pushed_out: float=0.0) -> float:
	return units*(price-adds)-once-pushed_out

func fi12() -> void:
	# Published figures, as printed. OpenStax 10.2: 800 chairs, $1,850 to cover the extra shift. Penn State ACCTG 211: $500.
	# Saylor 7.6: the shirts leave $200; the copy shop wins $150 with room and loses $450 when full, 20,000 copies pushed out at 8 less 5 cents.
	check(leaves(800,1850,1650,160000)==0.0 and leaves(500,19,18)==500.0 and leaves(200,17,13,600)==200.0,"FI12: the published orders with room")
	check(is_equal_approx(leaves(20000,0.07,0.05,250),150.0) and is_equal_approx(leaves(20000,0.07,0.05,250,20000*(0.08-0.05)),-450.0),"FI12: the published copy shop, with room and full")
	var file:="fi12-special-order.json"
	var p: Dictionary=Walk.walk(self,file,4)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# The module's own answers follow from the same sum, worked out from the sheet.
	var cells: Dictionary=right_cells(m,"s1")
	var added: float=["sheet","coat","freight","wages","rent","jig","draw"].reduce(func(sum,line): return sum+cells[line+".amount"],0.0)
	check(added==100*(45+12+8)+600 and leaves(100,90,65,600)==9000-added,"FI12 s1: the lines that change add up to $7,100")
	slips(m,"s1")
	var chairs: Dictionary=Walk.right(Module.scenario(m,"s2"))
	check(chairs.free==leaves(800,1800,1650) and chairs.net==leaves(800,1800,1650,160000) and leaves(800,chairs.floor,1650,160000)==0.0,"FI12 s2: "+str(chairs))
	var press: Dictionary=Walk.right(Module.scenario(m,"s3"))
	check(press.lost==100*0.5/2*(200-80) and press.net==leaves(100,90,65,0,press.lost) and leaves(100,press.floor,65,0,press.lost)==0.0,"FI12 s3: "+str(press))
	var coach: Dictionary=Walk.right(m.follow_up_case)
	check(coach.change==160+110+30+40 and coach.net==leaves(1,420,coach.change,0,600-250) and leaves(1,coach.floor,coach.change,0,600-250)==0.0,"FI12 f1: "+str(coach))
	# s4: all 64 sets of answers. Two pass; both leave the largest order, the hope and the dealer alone.
	var asked: Dictionary={"mill":leaves(200,30,22),"builder":leaves(60,150,110),"school":leaves(50,40,28),"farm":leaves(100,70,74),"broker":leaves(80,60,45,100*(95-60)),"garage":leaves(30,100,70)}
	var plan: Dictionary=right_cells(m,"s4")
	for id in asked: check(plan[id+".gain"]==asked[id],"FI12 s4: %s leaves %d" % [id,asked[id]])
	var fit: Array=plans(m,"s4","go").filter(func(tried): return tried.metrics["crit.hours"] and tried.metrics["crit.gain"])
	check(fit.size()==2 and fit.all(func(tried): return tried.cells["mill.go"]=="take" and tried.cells["garage.go"]=="take" and ["builder.go","farm.go","broker.go"].all(func(k): return tried.cells[k]=="refuse")),"FI12 s4: %d of 64 sets of answers pass" % fit.size())
	slips(m,"s4",{"school.go":"take"})
	finish(m,file,p,{"s4":plan.merged({"school.go":"take"})})

## The player sees what follows from the plan: drawn, and written in words, in both languages.
func on_screen() -> void:
	L.install()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	for lang in ["en","es"]:
		L.select_locale(lang)
		var words: Dictionary={"en":["Your plan is done after 33 hours. Jobs without spare time: Unpack press, Build panel, Connect, Test run.","In the bank at the end of each week: $8,500, $3,500, -$500"],"es":["Tu plan termina a las 33 horas. Tareas sin margen: Desembalar, Armar tablero, Conectar, Prueba.","En el banco al final de cada semana: 8500"]}
		var dialog: AcceptDialog=Player.open(game,"pj1-critical-path")
		await process_frame
		var builder=dialog.find_child("Diagram",true,false)
		builder.links=Module.load_file(Module.DIR+"pj1-critical-path.json").module.scenarios[0].task.accept[0].duplicate(true)
		dialog.find_child("CheckButton",true,false).pressed.emit()
		await process_frame
		check(text_of(dialog).contains(words[lang][0]),"PJ1 s1 %s: the critical path of the player's own network is written out" % lang)
		dialog.queue_free()
		for frame in 2: await process_frame
		var cash: AcceptDialog=Player.open(game,"fi7-weekly-cash-forecast")
		await process_frame
		var table=cash.find_child("Register",true,false)
		table.state={"cells":right_cells(Module.load_file(Module.DIR+"fi7-weekly-cash-forecast.json").module,"s1"),"order":[]}
		table.check_now()
		await process_frame
		check(text_of(cash).contains(words[lang][1]),"FI7 s1 %s: the line of balances is written out" % lang)
		cash.queue_free()
		for frame in 2: await process_frame
	L.select_locale("en")
	game.queue_free()
	await process_frame

func text_of(node: Node) -> String:
	return " ".join(node.find_children("*","Label",true,false).map(func(l): return l.text))
