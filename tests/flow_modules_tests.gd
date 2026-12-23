extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules PR11 (limiting work in process), PR15 (variability and queues) and PR12 (yield and scrap), ACC-4760.
## Each published worked example is asserted here as printed, and every figure of a lesson that the game can also work out
## is compared with the game's own model. The helpers come from the planning suite.
const Lesson=preload("res://game/sim/hazard_lesson.gd")
const Model=preload("res://game/sim/simulation.gd")
const Player=preload("res://game/ui/module_player.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	pr11()
	await pages()
	if failures.is_empty(): print("PASS: flow modules %d checks: ACC-4760" % checks)
	quit(0 if failures.is_empty() else 1)

## Right decisions go into the good book, the worst ones into the other.
func decide(m: Dictionary, sid: String, played: Dictionary) -> void:
	var options: Array=Module.scenario(m,sid).task.options.duplicate()
	options.sort_custom(func(a,b): return int(a.level)<int(b.level))
	Rubric.record(played.wrong,sid,Module.check_task(m,sid,{"choice":options[0].id},"en").metrics,10)
	Rubric.record(played.book,sid,Module.check_task(m,sid,{"choice":options.back().id},"en").metrics,10)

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

# ---- the page ------------------------------------------------------------------------------------------------------------
func pages() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	var before: String=JSON.stringify(game.model.s.get("flow_observation",{}))+str(game.model.s.wip_cap if game.model.s.has("wip_cap") else game.model.s.cap)
	for id in ["pr11-wip-limits"]:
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
