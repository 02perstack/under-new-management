extends "res://tests/plan_cash_modules_tests.gd"
## Method modules LE12 (find the bottleneck), ACC-4862 and ACC-4863, and LE9 (faster changeovers), ACC-4864 and ACC-4865.
## Published examples are asserted as printed; case 1 is played on the real workshop here and must show the figures on its sheet;
## every set of choices is played to show that no wrong idea passes.
const Toc=preload("res://game/sim/constraint_analysis.gd")
const Lesson=preload("res://game/sim/hazard_lesson.gd")
const Surface=preload("res://game/ui/inventory_surface.gd")

class Production extends RefCounted:
	func has_definition() -> bool: return false
class Host extends RefCounted:
	var model
	var production_surface=Production.new()

func run() -> void:
	published_lines()
	le12()
	published_changeovers()
	le9()
	for file in ["le12-bottleneck","le9-faster-changeovers"]: spanish_numbers(file)
	await on_screen()
	if failures.is_empty(): print("PASS: bottleneck and changeover modules %d checks: ACC-4862, ACC-4863, ACC-4864, ACC-4865" % checks)
	quit(0 if failures.is_empty() else 1)

func published_lines() -> void:
	# MacEwan University, chair factory, figures 3 and 4: 120, 135, 110, 200 and 150 a day; the factory makes 110, at sanding.
	# One more sander: 132 there, but the factory only makes 120, at cutting.
	var chairs: Dictionary={"cutting":{"machines":2,"cycle":8,"minutes":480},"drilling":{"machines":3,"cycle":10,"minutes":450},"sanding":{"machines":5,"cycle":20,"minutes":440},"finishing":{"cycle":2,"minutes":400},"assembly":{"machines":3,"cycle":9,"minutes":450}}
	var before: Dictionary=Toc.changed(chairs,[])
	check(before.can=={"cutting":120,"drilling":135,"sanding":110,"finishing":200,"assembly":150} and before.bound==110 and before.limiting=="sanding","MacEwan figure 3: "+str(before))
	var after: Dictionary=Toc.changed(chairs,[{"sanding":{"machines":1}}])
	check(after.can.sanding==132 and after.bound==120 and after.limiting=="cutting","MacEwan figure 4: "+str(after))
	check(Toc.changed(chairs,[{"drilling":{"machines":3}}]).bound==110,"MacEwan 2.3.1: robots at drilling add nothing")
	# Schönsleben (ETH Zurich), OPESS 5.7.3: machine II needs 9.5 of 8 hours for 3 A and 5 B, 7.5 after a quarter of an hour less each;
	# then machine I, with 5 x 1.6 = 8 hours, is the next limit. Counted in whole daily programmes of minutes.
	var register: Dictionary={"rows":[{"id":"day","label":"day"}],"columns":[{"id":"a","kind":"number","label":"A"},{"id":"b","kind":"number","label":"B"}]}
	var day:=func(a: float,b: float,each: Dictionary) -> float: return Module._loads({"uses":each},register,{"cells":{"day.a":a,"day.b":b}})[0]
	check(day.call(3.0,5.0,{"a":1.5,"b":1.0})==9.5 and day.call(2.0,5.0,{"a":1.5,"b":1.0})==8.0 and day.call(3.0,5.0,{"a":1.25,"b":0.75})==7.5,"OPESS 5.7.3: 9.5, 8 and 7.5 hours at machine II")
	check(Toc.changed({"one":{"cycle":480,"minutes":480},"two":{"cycle":570,"minutes":480}},[]).limiting=="two" and Toc.changed({"one":{"cycle":480,"minutes":480},"two":{"cycle":570,"minutes":480}},[{"two":{"cycle":450}}]).limiting=="one","OPESS 5.7.3: the limit moves from machine II to machine I")

## Minutes each station of the real workshop worked, had nothing to do and stood empty, as the game's own page samples them.
func measured(m: Dictionary, index: int) -> Dictionary:
	var trial: Dictionary=m.scenarios[0].trial
	var out: Dictionary=Lesson.begin(trial,0)
	var host=Host.new()
	host.model=out.model
	var page=Surface.new(host)
	for minute in 220:
		Lesson.minute(trial,trial.responses[index],out)
		page.after_tick()
	return {"rows":page.toc_rows()}

func le12() -> void:
	var file:="le12-bottleneck.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# s1: the sheet and the answers are what the real workshop does.
	var rows: Array=measured(m,0).rows
	var facts: String=" ".join(m.scenarios[0].sheet.map(func(line): return line.en))
	check(facts.contains("Cutting %d, Assembly %d, Inspection %d." % rows.map(func(r): return r.busy)) and facts.contains("Cutting %d, Assembly %d, Inspection %d." % rows.map(func(r): return r.starved)) and facts.contains("%d minutes with nobody" % rows[1].unstaffed),"LE12 s1: the sheet shows measured minutes "+str(rows))
	check(rows[0].busy>rows[1].busy,"LE12 s1: the busiest station is not the bottleneck")
	var made: Array=range(4).map(func(i): return int(Module.try_setting(m.scenarios[0].trial,i)[Lesson.FACTS.delivered]))
	var cells: Dictionary=right_cells(m,"s1")
	check(made[0]==3 and range(3).all(func(i): return cells[["cut","asm","turn"][i]+".more"]==made[i+1]-made[0]),"LE12 s1: orders delivered with each idea "+str(made))
	slips(m,"s1")
	# s2: what each station can do, from its own record; three signs point at three stations.
	cells=right_cells(m,"s2")
	var line: Dictionary=Toc.changed({"cut":{"cycle":6,"minutes":420},"weld":{"cycle":8,"minutes":360},"paint":{"cycle":6,"minutes":420},"pack":{"cycle":5,"minutes":450}},[])
	check(line.can.keys().all(func(id): return int(cells[id+".can"])==line.can[id]) and line.limiting=="weld" and line.can.keys().all(func(id): return cells[id+".role"]==("hold" if id==line.limiting else "free")),"LE12 s2: "+str(line))
	slips(m,"s2")
	# s3: all 128 plans. One reaches 60 for $60 with the check in place: it uses every lost minute. Nothing bought first passes.
	var tried: Array=plans(m,"s3","do")
	var named:=func(plan: Dictionary) -> Array: return plan.metrics.keys().filter(func(k): return k.begins_with("misconception."))
	var passes: Array=tried.filter(func(plan): return plan.metrics["crit.output"] and plan.metrics["crit.cost"])
	var fit: Array=passes.filter(func(plan): return plan.metrics["ok.check.do"])
	check(tried.size()==128 and fit.size()==1 and named.call(fit[0]).is_empty() and ["lunch","plates","sort","over"].all(func(id): return fit[0].cells[id+".do"]=="1"),"LE12 s3: %d of 128 plans pass, %d keep the check" % [passes.size(),fit.size()])
	check(passes.all(func(plan): return plan==fit[0] or plan.metrics.get("misconception.safety_minutes",false)),"LE12 s3: every other plan that reaches the figures skipped the check, and is told so")
	var none: Dictionary={}
	for r in m.registers.more.rows: none[r.id+".do"]="0"
	check(Module.line_plan(m.scenarios[2].task.line,m.registers.more,{"cells":none}).output==40,"LE12 s3: 40 good frames a day before anything changes")
	var second: Dictionary=judge(m,"s3",none.merged({"second.do":"1"},true))
	check(second["crit.output"] and not second["crit.cost"] and second.get("misconception.buy_first",false),"LE12 s3: a second welding station reaches the output, costs $420 and names the mistake")
	var cutter: Dictionary=judge(m,"s3",none.merged({"cutter.do":"1"},true))
	check(not cutter["crit.output"] and cutter.get("misconception.any_faster",false),"LE12 s3: a faster cutter adds nothing")
	check(judge(m,"s3",{}).keys().all(func(k): return not k.begins_with("misconception.")) and not judge(m,"s3",{})["crit.cost"] and judge(m,"s3",none).keys().all(func(k): return not k.begins_with("misconception.")),"LE12 s3: a blank page and a page of No name nothing")
	var beside: Dictionary=Module.compared(m,"s3",{"state":{"cells":fit[0].cells,"order":[]}},"en")
	check(beside.rows.map(func(r): return r.values)==[[63,70,40],[60,420,120]],"LE12 s3: beside the rivals "+str(beside.rows.map(func(r): return r.values)))
	# s4: many weeks work, cutting flat out never does.
	var week: Dictionary={"mon.cut":10.0,"tue.cut":60.0,"wed.cut":40.0,"thu.cut":60.0,"fri.cut":40.0}
	slips(m,"s4",week)
	var good: int=0
	for n in 14*14*14*14*9: # steps of 5 frames
		var given: Array=[n%14*5,n/14%14*5,n/196%14*5,n/2744%14*5,n/38416*5]
		var left: Array=Stats.project(100,given,[60,60,40,60,60])
		if left.min()>=20 and left.max()<=50 and given[4]<=40: good+=1
		if n%5000==0:
			var r: Dictionary=judge(m,"s4",{"mon.cut":float(given[0]),"tue.cut":float(given[1]),"wed.cut":float(given[2]),"thu.cut":float(given[3]),"fri.cut":float(given[4])})
			check(r["crit.pile"]==(left.min()>=20 and left.max()<=50),"LE12 s4: the pile is judged as worked out by hand "+str(given))
	check(good>20,"LE12 s4: %d weeks in steps of 5 frames work" % good)
	var flat: Dictionary=judge(m,"s4",{"mon.cut":65.0,"tue.cut":65.0,"wed.cut":65.0,"thu.cut":65.0,"fri.cut":40.0})
	check(not flat["crit.pile"] and flat["crit.hours"] and flat.get("misconception.keep_busy",false),"LE12 s4: everybody busy floods the walkway")
	# s5: all 256 plans. Only one buys each machine in the month in which its station holds up the line.
	tried=plans(m,"s5","do")
	fit=tried.filter(func(plan): return plan.metrics["crit.output"] and plan.metrics["crit.month"] and plan.metrics["crit.total"])
	check(fit.size()==1 and fit[0].cells=={"saw.do":"3","saw.reason":fit[0].cells["saw.reason"],"glue.do":"1","glue.reason":fit[0].cells["saw.reason"],"sand.do":"2","sand.reason":fit[0].cells["saw.reason"],"var.do":"0","var.reason":fit[0].cells["saw.reason"]} and named.call(fit[0]).is_empty(),"LE12 s5: gluing, sanding, sawing; %d of 256 pass" % fit.size())
	var open: Array=tried.filter(func(plan): return plan.metrics["crit.output"] and plan.metrics["crit.month"] and not plan.metrics["crit.total"])
	check(open.size()==5 and open.all(func(plan): return named.call(plan)==["misconception.order_free"]),"LE12 s5: the same machines in another order pass at the lower level and name the order: %d" % open.size())
	check(tried.filter(func(plan): return plan.cells["var.do"]!="0").all(func(plan): return plan.metrics.get("misconception.any_faster",false) and not (plan.metrics["crit.output"] and plan.metrics["crit.month"])),"LE12 s5: the special offer never pays")
	var months: Array=Module.check_task(m,"s5",{"state":{"cells":fit[0].cells,"order":[]}},"en").line.filter(func(bar): return bar.limit).map(func(bar): return "%s %s %d" % [bar.period,bar.name,bar.can])
	check(months==["Month 1 Sanding 34","Month 2 Sawing 40","Month 3 Gluing 56"],"LE12 s5: the player sees the bottleneck move "+str(months))
	# f1: the clinic, worked out again on the same line.
	var clinic: Dictionary={"desk":{"cycle":5,"minutes":240},"nurse":{"machines":2,"cycle":12,"minutes":240},"doctor":{"cycle":15,"minutes":195},"glasses":{"cycle":8,"minutes":240}}
	var steps: Array=[{"doctor":{"minutes":45}},{"doctor":{"cycle":10},"nurse":{"cycle":17}},{"doctor":{"machines":1}},{"desk":{"machines":1}}]
	var seen: Array=range(5).map(func(n): return Toc.changed(clinic,steps.slice(0,n)).bound)
	var asked: Dictionary=Walk.right(m.follow_up_case)
	check([asked.now,asked.calls,asked.drops,asked.second]==seen.slice(0,4).map(func(v): return float(v)) and asked.desk==seen[4]-seen[3],"LE12 f1: %s, asked %s" % [seen,asked])
	# A badly written line is refused.
	for bad in [["periods",[]],["stations",{}],["changes",{}]]:
		var broken: Dictionary=m.duplicate(true)
		broken.scenarios[2].task.line[bad[0]]=bad[1]
		check(Module.module_issue(broken)!="","LE12: a line without %s is refused" % bad[0])
	finish(m,file,p,{"s3":tried_best(m,"s3"),"s4":week,"s5":fit[0].cells})

func tried_best(m: Dictionary, sid: String) -> Dictionary:
	var cells: Dictionary={}
	for r in Module.register_spec(m,sid).rows: cells[r.id+".do"]="1" if r.id in ["lunch","plates","sort","over"] else "0"
	return cells

## A register of one choice or number column, so that a published table runs through the lesson's own criteria.
func table_of(ids: Array, column: Dictionary) -> Dictionary: return {"rows":ids.map(func(id): return {"id":id,"label":id}),"columns":[column.merged({"id":"v","label":"v"})]}

func published_changeovers() -> void:
	# Sahin and Kologlu (Gazi University), table 1: five improvements save 10, 19, 291, 140 and 28 minutes, 488 of 1418, and 930 are left.
	var before: Dictionary={"tools":10,"cutting":19,"chucks":918,"measuring":182,"bolts":289}
	var after: Dictionary={"tools":0,"cutting":0,"chucks":627,"measuring":42,"bolts":261}
	var steps: Dictionary=table_of(before.keys(),{"kind":"choice","choices":[{"id":"old","label":"old"},{"id":"new","label":"new"}]})
	var minutes: Dictionary={"kind":"total","column":"v","amounts":{}}
	for id in before: minutes.amounts[id]={"old":before[id],"new":after[id]}
	var sum:=func(choice: String) -> float:
		var cells: Dictionary={}
		for id in before: cells[id+".v"]=choice
		return Module._sums(minutes,steps,{"cells":cells}).all
	check(sum.call("old")==1418.0 and sum.call("new")==930.0 and sum.call("old")-sum.call("new")==488.0,"Sahin and Kologlu table 1: 1418, 930 and 488 minutes")
	# Moreira and Pais (University of Aveiro), table 17: 5 x 72, 6 x 89 and 1 x 125 minutes a day are 1019; the small machines go to 5 x 39 = 195 and win 165.
	# The 350 printed for 6 x 50 does not add up, so it is not used.
	var day: Callable=func(times: Array) -> float: return Module._loads({"uses":{"v":times[1]}},table_of(["m"],{"kind":"number"}),{"cells":{"m.v":float(times[0])}})[0]
	check(day.call([5,72])==360.0 and day.call([6,89])==534.0 and day.call([5,72])+day.call([6,89])+day.call([1,125])==1019.0 and day.call([5,39])==195.0 and day.call([5,72])-day.call([5,39])==165.0,"Moreira and Pais table 17: 1019 minutes a day, 165 won on the small machines")
	# Their page 133: 3 hours of changeover, 1 minute a piece, batches of 100, 48 an hour: 2.24 a piece.
	check(is_equal_approx(each(180,1,100)*48/60,2.24),"Moreira and Pais: 2.24 a piece")
	# Schönsleben (ETH Zurich), OPESS 6.8.1: setup, run time and batch give operation time and time per unit as printed.
	for row in [[200,4,600,150],[200,20,2200,110],[100,20,2100,105],[100,5,600,120],[100,2,300,150]]:
		check(each(row[0],100,row[1])==row[3] and each(row[0],100,row[1])*row[1]==row[2],"OPESS 6.8.1: setup %d, batch %d: %d and %d" % row)

## Machine minutes a piece with its share of the changeover, as in case 4.
func each(setup: float, run_time: float, batch: float) -> float: return (setup+batch*run_time)/batch

func le9() -> void:
	var file:="le9-faster-changeovers.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var named:=func(metrics: Dictionary) -> Array: return metrics.keys().filter(func(k): return k.begins_with("misconception."))
	# s1: the minutes in the table are the minutes in the plan, and safety steps moved out of the stop do not pass.
	slips(m,"s1")
	var film: Dictionary=m.scenarios[0].task.criteria[0].amounts
	check(m.registers.sort.rows.all(func(r): return str(r.label.en).begins_with("%d min" % film[r.id].stop)) and film.values().reduce(func(sum,row): return sum+row.stop,0)==88,"LE9 s1: 88 minutes of film")
	var cells: Dictionary=right_cells(m,"s1")
	check(Module._sums(m.scenarios[0].task.criteria[0],m.registers.sort,{"cells":cells}).all==55.0,"LE9 s1: 55 minutes stay in the stop")
	var stopped: Dictionary={}
	for k in cells: stopped[k]="stop"
	check(not judge(m,"s1",stopped)["crit.stop"] and named.call(judge(m,"s1",stopped))==["misconception.all_inside"],"LE9 s1: everything inside the stop names the mistake")
	# s2: all 64 plans. Two pass; no plan with the cart or without the leak check does.
	var tried: Array=plans(m,"s2","do")
	var fit: Array=tried.filter(func(plan): return plan.metrics["crit.saved"] and plan.metrics["crit.cost"] and plan.metrics["ok.leak.do"])
	check(tried.size()==64 and fit.size()==2 and fit.all(func(plan): return plan.cells["cart.do"]=="0" and named.call(plan.metrics).is_empty()),"LE9 s2: %d of 64 plans pass" % fit.size())
	check(tried.all(func(plan): return plan.metrics["ok.leak.do"] or plan.metrics.get("misconception.check_is_waste",false)),"LE9 s2: a plan without the leak check is always told so")
	var beside: Dictionary=Module.compared(m,"s2",{"state":{"cells":fit[0].cells,"order":[]}},"en")
	check(beside.rows.map(func(r): return r.values.slice(1))==[[31.0,7.0],[3100.0,0.0]],"LE9 s2: beside the rivals "+str(beside.rows.map(func(r): return r.values)))
	# s3: 29 minutes is the shortest stop for two people, and several timetables reach it.
	var plan: Dictionary=m.scenarios[2].task.network
	var net: Dictionary=Stats.critical_path(plan.tasks)
	check(net.tasks.first.early+plan.tasks.first.time==49.0,"LE9 s3: no crew, however large, has a good lid before minute 49")
	var starts: Dictionary={"run":0,"fetch":0,"lay":14,"lock":20,"out":23,"clean":23,"load":31,"in":30,"hose":38,"guard":38,"first":43,"store":41}
	var good: Dictionary={}
	for id in starts: good[id+".start"]=float(starts[id])
	var seen: Dictionary=judge(m,"s3",good)
	check(seen["crit.early"] and seen["crit.clash"] and seen["crit.stop"] and named.call(seen).is_empty(),"LE9 s3: a timetable with a stop of 29 minutes is accepted")
	for other in [{"fetch.start":6.0,"lay.start":0.0},{"load.start":23.0,"clean.start":26.0},{"store.start":43.0}]:
		check(judge(m,"s3",good.merged(other,true))["crit.stop"] and named.call(judge(m,"s3",good.merged(other,true))).is_empty(),"LE9 s3: another timetable is accepted too "+str(other))
	# The old habit: put the old mould away first, then bring the new one in.
	var tidy: Dictionary=good.merged({"store.start":30.0,"in.start":35.0,"hose.start":43.0,"guard.start":43.0,"first.start":48.0},true)
	check(judge(m,"s3",tidy)["crit.early"] and judge(m,"s3",tidy)["crit.clash"] and not judge(m,"s3",tidy)["crit.stop"],"LE9 s3: tidying up first keeps the machine waiting 5 minutes")
	# Fetching the new mould only when the machine has stopped costs even more.
	var late: Dictionary=good.merged({"fetch.start":30.0,"in.start":44.0,"hose.start":52.0,"guard.start":52.0,"first.start":57.0,"store.start":55.0},true)
	check(judge(m,"s3",late)["crit.clash"] and not judge(m,"s3",late)["crit.stop"],"LE9 s3: fetching during the stop costs 14 minutes")
	check(judge(m,"s3",good.merged({"store.start":30.0},true)).get("misconception.two_places",false) and judge(m,"s3",good.merged({"in.start":28.0},true)).get("misconception.before_ready",false),"LE9 s3: the setter twice at once, and a mould that goes in before the old one is out")
	check(named.call(judge(m,"s3",{})).is_empty() and not judge(m,"s3",{})["crit.stop"],"LE9 s3: a blank page passes nothing and names nothing")
	var broken: Dictionary=m.duplicate(true)
	broken.scenarios[2].task.criteria[2].row="nobody"
	check(Module.module_issue(broken).contains("known row"),"LE9: a finish for an unknown step is refused")
	# s4: worked out again; the freed minutes are gone once the batches shrink as far as the changeover did.
	var asked: Dictionary=Walk.right(Module.scenario(m,"s4"))
	check(is_equal_approx(asked.each,each(60,1,300)) and is_equal_approx(each(20,1,asked.small),each(60,1,300)) and asked.back==10*(20+100) and asked.free==10*(60-20) and asked.left==10*60-3000/100*20,"LE9 s4: "+str(asked))
	# s5: every plan in steps of 5 changeovers and 150 pieces. No machine spends a minute twice, and only what each machine's customers wait for passes.
	slips(m,"s5",{},{})
	var wins: int=0
	var twice: int=0
	for n in int(pow(35,3)):
		var picks: Array=[n%35,n/35%35,n/1225]
		var given: Dictionary={}
		var over: bool=false
		var runs: int=0
		var right_use: bool=true
		for i in 3:
			var extra: int=picks[i]%5*150
			var times: int=picks[i]/5*5
			given[["lids","cups","grips"][i]+".extra"]=float(extra)
			given[["lids","cups","grips"][i]+".runs"]=float(times)
			over=over or extra+times*20>600
			runs+=times
			right_use=right_use and ((extra>=450 and times<=7) if i==0 else (extra==0 and times>=20))
		if over: twice+=1
		if n%97!=0 and not (right_use and not over and runs<=55): continue
		var r: Dictionary=judge(m,"s5",given)
		check(r["crit.fits"]!=over and r["crit.crew"]==(runs<=55) and (r.cells_pct==100.0)==right_use,"LE9 s5: "+str(given))
		if r["crit.fits"] and r["crit.crew"] and r.cells_pct==100.0: wins+=1
	check(wins==22,"LE9 s5: %d plans pass, %d of 42875 spend a minute twice" % [wins,twice])
	# f1: the day of the operating room.
	var room: Dictionary=Walk.right(m.follow_up_case)
	var fits:=func(gap: int) -> int: return range(12).filter(func(n): return n*60+(n-1)*gap<=500).max()
	check(room.gap==48-8-7 and room.freed==4*(48-33) and room.more==fits.call(33)-5 and room.side==fits.call(33-12)-5 and room.count==0 and fits.call(48)==5,"LE9 f1: "+str(room))
	finish(m,file,p,{"s2":fit[0].cells,"s3":good,"s5":{"lids.extra":600.0,"lids.runs":0.0,"cups.extra":0.0,"cups.runs":25.0,"grips.extra":0.0,"grips.runs":30.0}})

## The line with the player's changes is written out below its bars, in both languages.
func on_screen() -> void:
	L.install()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	var m: Dictionary=Module.load_file(Module.DIR+"le12-bottleneck.json").module
	for lang in ["en","es"]:
		L.select_locale(lang)
		var dialog: AcceptDialog=Player.open(game,"le12-bottleneck")
		await process_frame
		dialog.find_child("scenario_s3",true,false).pressed.emit()
		await process_frame
		var table=dialog.find_child("Register",true,false)
		table.state={"cells":tried_best(m,"s3"),"order":[]}
		table.check_now()
		await process_frame
		var words: String={"en":"With your changes: Cutting 65, Welding 63, Painting 70, Packing 81. Holds up the line: Welding.","es":"Con tus cambios: Corte 65, Soldadura 63, Pintura 70, Embalaje 81. Frena la línea: Soldadura."}[lang]
		check(text_of(dialog).contains(words),"LE12 s3 %s: the line is written out" % lang)
		dialog.queue_free()
		for frame in 2: await process_frame
		var clock: AcceptDialog=Player.open(game,"le9-faster-changeovers")
		await process_frame
		clock.find_child("scenario_s3",true,false).pressed.emit()
		await process_frame
		var sheet=clock.find_child("Register",true,false)
		sheet.state={"cells":{"run.start":0.0,"fetch.start":0.0,"lay.start":14.0,"lock.start":20.0,"out.start":23.0,"clean.start":23.0,"load.start":31.0,"in.start":30.0,"hose.start":38.0,"guard.start":38.0,"first.start":43.0,"store.start":41.0},"order":[]}
		sheet.check_now()
		await process_frame
		check(text_of(clock).contains({"en":"Your plan is done after 49 minutes.","es":"Tu plan termina a los 49 minutos."}[lang]) and text_of(clock).contains({"en":"New mould in: minute 30 to 38.","es":"Meter el molde nuevo: minuto 30 a 38."}[lang]),"LE9 s3 %s: the timetable is written out in minutes" % lang)
		clock.queue_free()
		for frame in 2: await process_frame
	L.select_locale("en")
	game.queue_free()
	await process_frame
