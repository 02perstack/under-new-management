extends "res://tests/test_case.gd"
## ACC-1862..1854: the first maintenance method modules (MA12 MTBF, MA1 criticality, MA3 FMECA), all draft, not reviewed.
## Each loads, has both languages, checks its own worked examples against the statistics engine, marks a model answer
## as right and known slips as the named misconception, and passes its own rubric. Costs come from module_consequence.gd.
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Stats=preload("res://game/sim/stats.gd")
const Cons=preload("res://game/sim/module_consequence.gd")
const Walk=preload("res://tests/module_walk.gd")
const IDS=["ma12-mtbf-mttr","ma1-asset-criticality","ma3-fmeca"]

func load_module(id: String) -> Dictionary:
	var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
	check(loaded.has("module"),id+" loads: "+str(loaded.get("error","")))
	return loaded.get("module",{})

func model_values(task: Dictionary) -> Dictionary:
	var values: Dictionary={}
	for item in task.items: values[str(item.id)]=Module.expected_value(item)
	return values

## A register filled with the first accepted value of every scored cell, and the order sorted by the rank column.
func model_state(m: Dictionary, sid: String, edit: Callable=Callable()) -> Dictionary:
	var spec: Dictionary=Module.register_spec(m,sid)
	var state: Dictionary=Reg.new_state(spec)
	for k in spec.answer.cells:
		var item=spec.answer.cells[k].accept[0]
		var parts: PackedStringArray=str(k).split(".")
		var value=item if not item is Dictionary else item.min
		if value is float: value=int(value) # JSON numbers load as floats; score cells take whole numbers
		Reg.set_cell(spec,state,parts[0],parts[1],value)
	var task: Dictionary=Module.scenario(m,sid).task
	if task.has("criteria") and task.has("consequence"): # a Create task: the reference plan with a reason for every row
		for row in task.consequence.reference_choices:
			Reg.set_cell(spec,state,row,"task",task.consequence.reference_choices[row])
			Reg.set_cell(spec,state,row,"reason","A reason a person can check.")
	elif task.has("criteria"): # MA12 c1: an accepted plan, with a reason and a doubt for every machine
		var choices: Dictionary={"filler":"none","labeller":"check","packer":"kit"}
		for row in choices:
			Reg.set_cell(spec,state,row,"action",choices[row])
			Reg.set_cell(spec,state,row,"reason","A reason a person can check.")
			Reg.set_cell(spec,state,row,"doubt","Only a few failures are behind it.")
	if edit.is_valid(): edit.call(spec,state)
	state.order=Reg.sorted_order(spec,state)
	return state

func run() -> void:
	var mods: Dictionary={}
	for id in IDS:
		mods[id]=load_module(id)
		var m: Dictionary=mods[id]
		check(Module.sourced(m),id+": three university sources recorded")
		var english: String=Walk.label_of(m)
		check(Module.review_label(m,"en")==english and not Module.is_reviewed(m),id+": labelled, never reviewed")
		check(Module.spanish_gaps(m).is_empty(),id+": every text has Spanish: "+str(Module.spanish_gaps(m).slice(0,3)))
		var md: String=Module.export_markdown(m,"en")
		check(md.contains("## Session plan") and md.contains("## Misconceptions") and md.contains(english),id+": instructor pack exports")
		check(Module.export_markdown(m,"es").contains("Basado en investigación, no revisado"),id+": Spanish instructor pack")

	# --- MA12: worked examples against the statistics engine.
	var a: Dictionary=mods["ma12-mtbf-mttr"]
	var s1: Dictionary=Stats.reliability(Module.scenario(a,"s1").data.runs)
	check(is_equal_approx(s1.mtbf,1565.0) and is_equal_approx(s1.naive_mean_life,645.0) and s1.censored==3 and is_equal_approx(s1.failure_rate*1000.0,3.0/4695.0*1000.0),"MA12 s1: 4,695 h / 3 failures = 1,565; the plain average of failed lives is 645")
	var ra: Dictionary=Stats.reliability(Module.scenario(a,"s2").data.line_a)
	var rb: Dictionary=Stats.reliability(Module.scenario(a,"s2").data.line_b)
	check(is_equal_approx(ra.mtbf,1725.0) and is_equal_approx(rb.mtbf,855.0),"MA12 s2: Line A 1,725 h, Line B 855 h")
	var down_a: float=8000.0/ra.mtbf*Stats.mttr([8,12])
	var down_b: float=8000.0/rb.mtbf*Stats.mttr([2,3,2,3])
	check(absf(down_a-46.38)<0.01 and absf(down_b-23.39)<0.01 and absf((down_a-down_b)*400.0-9194.0)<1.0,"MA12 s2: expected downtime 46.4 h and 23.4 h, a gap of about $9,194")
	check(absf(Stats.availability(1050.0,6.0)-0.99432)<0.0001,"MA12 f1: availability 1050 / 1056")
	for sid in ["s1","s2","f1"]:
		var task: Dictionary=Module.scenario(a,sid).task
		var r: Dictionary=Module.check_task(a,sid,{"values":model_values(task)},"en")
		check(r.metrics.items_pct==100.0 and r.metrics.complete,"MA12 "+sid+": the model answer is all right")
	var slip: Dictionary=Module.check_task(a,"s1",{"values":{"mtbf":645.0,"rate":0.64}},"en")
	check(slip.metrics["misconception.average_failed_only"] and slip.items[0].explain.contains("failed units only"),"MA12 s1: the plain average of failed lives is named")
	check(Module.check_task(a,"s1",{"values":{"mtbf":782.5,"rate":0.64}},"en").metrics["misconception.divide_by_units"],"MA12 s1: dividing by units is named")
	check(Module.check_task(a,"s2",{"values":{"mtbf_a":1725,"mtbf_b":855,"down_a":4.64,"down_b":9.36}},"en").metrics["misconception.ignore_repair_time"],"MA12 s2: forgetting the repair time is named")

	# --- MA1 and MA3: registers. Model answers are right, in the accepted order, in all scenarios.
	for id in ["ma1-asset-criticality","ma3-fmeca"]:
		var m: Dictionary=mods[id]
		for s in m.scenarios+[m.follow_up_case]:
			if str(s.task.type)!="register": continue
			var state: Dictionary=model_state(m,str(s.id))
			var r: Dictionary=Module.check_task(m,str(s.id),{"state":state},"en")
			check(r.metrics.cells_pct==100.0 and r.metrics.complete and r.metrics.rank_consistent and r.metrics.rank_ok,"%s %s: the model register is all right and in an accepted order" % [id,s.id])
	var c: Dictionary=mods["ma1-asset-criticality"]
	var c_spec: Dictionary=Module.register_spec(c,"s1")
	var wrong: Dictionary=model_state(c,"s1",func(spec,state): Reg.set_cell(spec,state,"crane","safety",1))
	var rw: Dictionary=Module.check_task(c,"s1",{"state":wrong},"en")
	check(not rw.metrics["ok.crane.safety"] and rw.metrics.rank_consistent and not rw.metrics.rank_ok and rw.items.any(func(i): return i.explain.contains("A dropped load can kill")),"MA1 s1: scoring the crane's safety 1 is consistent with itself but not accepted, and says why")
	var bad_order: Dictionary=model_state(c,"s1")
	bad_order.order=["labeller","crane","press","packer","compressor"]
	check(not Module.check_task(c,"s1",{"state":bad_order},"en").metrics.rank_consistent,"MA1: an order that ignores the player's own numbers is not consistent")
	# The criticality numbers worked by hand: press 4x4+3x5+2x3+4 = 41, crane 36, boiler 39, furnace 46.
	for pair in [["s3","hoist","repair",4,3],["f1","mri","output",4,5],["f1","autoclave","output",4,3]]: # $3,000, $800 an hour and $700 an hour, read on the module's own guide
		for given in [pair[3],pair[4]]:
			var at: Dictionary=model_state(c,pair[0],func(spec,state): Reg.set_cell(spec,state,pair[1],pair[2],given))
			check(Module.check_task(c,pair[0],{"state":at},"en").metrics["ok.%s.%s" % [pair[1],pair[2]]]==(given==pair[3]),"MA1 %s: %s %s scored %d" % [pair[0],pair[1],pair[2],given])
	var state1: Dictionary=model_state(c,"s1")
	check(Reg.computed(c_spec,state1,"press","crit")==41.0 and Reg.computed(c_spec,state1,"crane","crit")==36.0,"MA1 s1: press 41 and crane 36 by hand")
	check(Reg.computed(Module.register_spec(c,"s3"),model_state(c,"s3"),"furnace","crit")==46.0 and Reg.computed(Module.register_spec(c,"s2"),model_state(c,"s2"),"boiler","crit")==39.0,"MA1: furnace 46 and boiler 39 by hand")

	# --- The consequence: where the hours go changes the loss, and it is the same every time.
	var spec3: Dictionary=Module.scenario(c,"s3").task.consequence
	var mine: Dictionary=Cons.run(spec3,["furnace","robot","lathe","hoist","mixer","printer"])
	check(mine.ok and mine.mine==mine.reference and mine.none>mine.mine and mine.served==["furnace","robot","hoist"],"MA1 s3: the reference order serves furnace, robot and hoist (19 h); service beats none: %s" % str(mine))
	var swapped: Dictionary=Cons.run(spec3,["furnace","lathe","robot","hoist","mixer","printer"])
	check(swapped.mine>mine.mine and not swapped.ok and swapped.served.has("lathe") and not swapped.served.has("robot"),"MA1 s3: ranking the lathe above the robot leaves the robot unserved and costs more: %d against %d" % [swapped.mine,mine.mine])
	check(Cons.run(spec3,["printer","mixer","hoist","lathe","robot","furnace"]).mine>swapped.mine,"MA1 s3: the printer first (the most failures, the least consequence) is worse again")
	check(Cons.run(spec3,["furnace","robot","lathe","hoist","mixer","printer"])==mine,"the consequence is the same every time")
	var f: Dictionary=mods["ma3-fmeca"]
	var spec_f: Dictionary=Module.scenario(f,"s3").task.consequence
	var order_f: Array=["gearbox","chain","motor","interlock","eye"]
	var ref_choices: Dictionary=spec_f.reference_choices
	var good: Dictionary=Cons.run(spec_f,order_f,ref_choices)
	var skip: Dictionary=ref_choices.duplicate()
	skip["interlock"]="none"
	var rpn_only: Dictionary=Cons.run(spec_f,order_f,skip)
	check(good.ok and good.mine==good.reference and good.served.has("interlock") and rpn_only.mine>good.mine and not rpn_only.ok,"MA3 s3: leaving the severity-10 interlock without a task costs more ($%d against $%d)" % [rpn_only.mine,good.mine])
	var redesign: Dictionary=ref_choices.duplicate()
	redesign["interlock"]="redesign"
	check(not Cons.run(spec_f,order_f,redesign).served.has("interlock"),"MA3 s3: a redesign (8 h) does not fit in what is left of 12 h after the tasks above it")
	var play_f: Dictionary=model_state(f,"s3",func(spec,state): Reg.set_cell(spec,state,"interlock","task","none"))
	check(not Module.check_task(f,"s3",{"state":play_f},"en").metrics["ok.interlock.task"],"MA3 s3: 'no task' for the severity-10 mode is not accepted")

	ma3_template(mods["ma3-fmeca"])
	ma8_template()
	maintenance_3()
	availability_modules()
	task_review_modules()

	# --- The rubric: a full set of model answers passes, a missing follow-up leaves it pending, a slip is named.
	for id in IDS:
		var m: Dictionary=mods[id]
		var book: Dictionary=Rubric.new_book()
		for s in m.scenarios+[m.follow_up_case]:
			var task: Dictionary=s.task
			var response: Dictionary={"values":model_values(task)} if str(task.type)=="calculation" else {"state":model_state(m,str(s.id))}
			var result: Dictionary=Module.check_task(m,str(s.id),response,"en")
			var metrics: Dictionary=result.metrics
			if str(s.id)!="f1": check(Rubric.record(book,str(s.id),metrics)=="" ,id+" "+str(s.id)+": evidence recorded")
			else:
				var pending: Dictionary=Rubric.evaluate(m,book,"en")
				check(pending.status=="pending" and not pending.follow_up.attempted,id+": pending until the unfamiliar case is attempted")
				Rubric.record(book,"f1",metrics)
		var score: Dictionary=Rubric.evaluate(m,book,"en")
		check(score.status=="passed" and score.pct>=99.0 and score.outcomes.all(func(o): return o.transfer!=false),id+": model answers pass the rubric at full level: %s %s" % [score.status,str(score.pct)])
	var book: Dictionary=Rubric.new_book()
	var first: Dictionary=Module.check_task(a,"s1",{"values":{"mtbf":645.0,"rate":0.64}},"en")
	Rubric.record(book,"s1",first.metrics)
	check(Rubric.misconceptions(a,book,"en").any(func(x): return x.id=="average_failed_only"),"the slip appears in the debrief")
	# The cheapest plan, as found by trying every combination of tasks (22 December 2026).
	for known in [["ma1-asset-criticality",197624],["ma2-rcm",17041],["ma3-fmeca",62784]]:
		var plan: Dictionary=Module.scenario(Module.load_file(Module.DIR+known[0]+".json").module,"c1").task
		check(Cons.best_loss(plan.consequence,plan.criteria)==known[1],"%s c1: the cheapest plan costs $%d" % known)
	if failures.is_empty():
		print("PASS: maintenance modules %d checks: ACC-1862 ACC-1863 ACC-1864" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d maintenance module checks failed." % failures.size())
		quit(1)

## MA3 to the template (#571). Published: Lundteigen (NTNU), TTK4175 chapter 8, Table 5, pressure transmitter:
## occurrence x severity printed as 21, 12, 8 and 14. Modes A (4,4,4) and B (10,2,3) are this module's own.
func ma3_template(m: Dictionary) -> void:
	check("create" in m.outcomes.map(func(o): return o.bloom) and m.disagreements.size()>=2,"MA3: a create outcome and two disagreements")
	# PTC help, RPN Calculation Examples, Example 1, as printed: 1 x 2 x 3 = 6 and 4 x 5 x 6 = 120.
	for row in [[1,2,3,6.0],[4,5,6,120.0]]:
		var rated: Dictionary=model_state(m,"s1",func(spec,state):
			for i in 3: Reg.set_cell(spec,state,"hose",["sev","occ","det"][i],row[i]))
		check(Reg.computed(Module.register_spec(m,"s1"),rated,"hose","rpn")==row[3],"MA3: the published RPN %d" % row[3])
	var items: Array=Module.scenario(m,"w1").task.items
	check(items.map(func(i): return int(Module.expected_value(i)))==[21,12,8,14,64,60,10],"MA3 w1: the published 21, 12, 8, 14, then 64 against 60")
	check(Module.check_task(m,"w1",{"values":{"first":4}},"en").metrics["misconception.rpn_alone_decides"],"MA3 w1: acting on the bigger product is named")
	var good: Dictionary={"lid":"replace","motor":"replace","oil":"replace","belt":"cbm","lift":"test","timer":"none"}
	var other: Dictionary={"lid":"replace","motor":"replace","oil":"replace","belt":"replace","lift":"none","timer":"none"}
	for plan in [good,other]:
		var r: Dictionary=mixer(m,plan)
		check(["hours","mandatory","value","reasons"].all(func(c): return r.metrics["crit."+c]),"MA3 c1: two different plans pass: "+str(plan)+" "+str(r.consequence))
	var unsafe: Dictionary=good.duplicate()
	unsafe["lid"]="none"
	unsafe["timer"]="test"
	check(not mixer(m,unsafe).metrics["crit.mandatory"],"MA3 c1: leaving the lid interlock with no task fails")
	var greedy: Dictionary={}
	for row in good: greedy[row]="replace"
	check(not mixer(m,greedy).metrics["crit.hours"],"MA3 c1: 18 hours of tasks do not fit 12")
	check(not mixer(m,good,"").metrics["crit.reasons"],"MA3 c1: no written reasons fails that criterion")

func mixer(m: Dictionary, tasks: Dictionary, reason: String="It can kill, or it earns its hours.") -> Dictionary:
	return Module.check_task(m,"c1",{"state":model_state(m,"c1",func(spec,state):
		for row in tasks:
			Reg.set_cell(spec,state,row,"task",tasks[row])
			if reason=="": state.cells.erase(row+".reason")
			else: Reg.set_cell(spec,state,row,"reason",reason))},"en")

## MA8 to the template (#576). Published: Vatn (NTNU), PK6029 compendium, Example 5.1 and Table 5.1, rail inspection:
## safety cost 0.05 x NOK 15 million = 750000, cost of a rail break c_F = 40000 + 750000 = 790000, PF interval 5 years,
## best inspection interval 1.2 years.
func ma8_template() -> void:
	var m: Dictionary=load_module("ma8-monitoring-technique")
	check(Module.sourced(m) and Module.review_label(m,"en")==Walk.label_of(m) and not Module.is_reviewed(m),"MA8: three university sources, not reviewed")
	check(Module.spanish_gaps(m).is_empty(),"MA8: every text has Spanish: "+str(Module.spanish_gaps(m).slice(0,3)))
	check("create" in m.outcomes.map(func(o): return o.bloom) and m.disagreements.size()>=2,"MA8: a create outcome and two disagreements")
	var book: Dictionary=Rubric.new_book()
	for s in m.scenarios+[m.follow_up_case]:
		if str(s.task.type)!="calculation": continue
		var r: Dictionary=Module.check_task(m,str(s.id),{"values":model_values(s.task)},"en")
		check(r.metrics.items_pct==100.0 and r.metrics.complete,"MA8 "+str(s.id)+": the model answer is all right")
		Rubric.record(book,str(s.id),r.metrics)
	var rail: Dictionary=model_values(Module.scenario(m,"w1").task)
	check(int(rail.safety)==750000 and int(rail.failure)==790000 and absf(float(rail.per_interval)-5.0/1.2)<0.05,"MA8 w1: the published 750,000 and 790,000, and 1.2 years into 5")
	check(Module.check_task(m,"w1",{"values":{"per_interval":1}},"en").metrics["misconception.interval_ignored"],"MA8 w1: one check per warning period is named")
	# Assis and Marques (2021), section 3, as printed: P-F 500 h less M-F 50 h leaves 450 h. Same step as s1: warning less repair lead time.
	var usable: Dictionary=model_values(Module.scenario(m,"s1").task)
	check(500-50==450 and usable.vib_usable==6-4 and usable.oil_usable==9-4,"MA8 s1: usable warning is warning less the time to act")
	var good: Dictionary={"bearing":"oil","gear":"oil","terminal":"thermo","gland":"ultra","fan":"rtf"}
	var other: Dictionary={"bearing":"vib","gear":"vib","terminal":"thermo","gland":"ultra","fan":"rtf"}
	for plan in [good,other]:
		var r: Dictionary=pumps(m,plan)
		check(["safety","output","budget","reasons"].all(func(c): return r.metrics["crit."+c]),"MA8 c1: two different plans pass: "+str(plan))
	Rubric.record(book,"c1",pumps(m,good).metrics)
	var score: Dictionary=Rubric.evaluate(m,book,"en")
	check(score.status=="passed" and score.pct>=99.0,"MA8: model work passes at full level: %s %s" % [score.status,str(score.pct)])
	for change in [["terminal","rtf","safety"],["gland","thermo","safety"],["bearing","ultra","output"],["bearing","online","budget"]]:
		var bad: Dictionary=good.duplicate()
		bad[change[0]]=change[1]
		check(not pumps(m,bad).metrics["crit."+change[2]],"MA8 c1: %s on %s fails %s" % [change[1],change[0],change[2]])

func pumps(m: Dictionary, tasks: Dictionary) -> Dictionary:
	var state: Dictionary=Reg.new_state(Module.register_spec(m,"c1"))
	for row in tasks:
		Reg.set_cell(Module.register_spec(m,"c1"),state,row,"method",tasks[row])
		Reg.set_cell(Module.register_spec(m,"c1"),state,row,"reason","The warning left still covers the repair.")
	return Module.check_task(m,"c1",{"state":state},"en")

## A plan given as {row: choice} for one choice column, with a written reason on every row.
func m3_plan(m: Dictionary, sid: String, column: String, choices: Dictionary, reason: String="The facts on the sheet support it.") -> Dictionary:
	var spec: Dictionary=Module.register_spec(m,sid)
	var state: Dictionary=Reg.new_state(spec)
	var cells: Dictionary={}
	for row in choices:
		cells[row+"."+column]=choices[row]
		if reason!="": cells[row+".reason"]=reason
	state.cells=cells
	return Module.check_task(m,sid,{"state":state},"en")

func m3_common(m: Dictionary) -> void:
	check(Module.review_label(m,"en")=="Research-based, not reviewed by a qualified person" and not Module.is_reviewed(m),m.id+": three university sources, never reviewed")
	for level in ["apply","analyse","evaluate","create"]: check(level in m.outcomes.map(func(o): return o.bloom),m.id+": an outcome at "+level)
	var md: String=Module.export_markdown(m,"en")
	check(md.contains("How the plan is scored") and md.contains("Where sources disagree") and md.contains("https://") and Module.export_markdown(m,"es").contains("Cómo se puntúa el plan"),m.id+": the pack carries criteria, disagreements and links")

## #573, #574: MA5 and MA6 on the MA1 template. Each Create task takes two different plans and refuses an unsafe one.
func maintenance_3() -> void:
	# MA5. Universiti Teknologi Malaysia, SMN 4842 TPM slides, Example 1, as printed: availability 87%, performance 50%,
	# quality 98%, OEE 42.6%.
	var a: Dictionary=Walk.walk(self,"ma5-tpm-six-losses.json",6)
	var m: Dictionary=a.module
	m3_common(m)
	var v: Dictionary=Walk.right(Module.scenario(m,"w1"))
	check(roundi(v.availability*100)==87 and roundi(v.performance*100)==50 and roundi(v.quality*100)==98 and roundi(v.oee*1000)==426,"MA5: the printed Example 1 figures: "+str(v))
	check(absf((920.0-120.0)/920.0*(800.0/(800.0*2.0))*((800.0-10.0-6.0)/800.0)-v.oee)<0.001,"MA5: they follow from the printed facts")
	for minutes in [30.0,50.0]: # the log says 30 to 50 min: both ends are defensible
		var run_min: float=480.0-minutes-30.0
		check(Module.check_task(m,"s2",{"values":Walk.right(Module.scenario(m,"s2")).merged({"availability":run_min/480.0,"performance":360.0/run_min},true)},"en").metrics.items_pct==100.0,"MA5 s2: a breakdown of %d min is accepted" % minutes)
	v=Walk.right(Module.scenario(m,"s4"))
	check(absf(343.0/480.0-v.oee_before)<0.0001 and absf((430.0/480.0)*(380.0/430.0)*(372.0/380.0)-v.oee_after)<0.0001 and v.speed==(430-380)-(390-350) and v.packs==372-343 and v.net==29*60*4-120*50,"MA5 s4: losses, OEE, packs and money follow from the two records: "+str(v))
	var one: Dictionary={"stops":"care","setup":"project","scrap":"care","press":"none","guard":"planned"}
	var two: Dictionary={"stops":"planned","setup":"project","scrap":"none","press":"none","guard":"planned"}
	var r: Dictionary=m3_plan(m,"c1","action",one)
	for id in ["guard","hours","output","reasons"]: check(r.metrics.get("crit."+id)==true,"MA5: a safe plan meets "+id+": "+str(r.get("criteria")))
	var r2: Dictionary=m3_plan(m,"c1","action",two)
	for id in ["guard","hours","output","reasons"]: check(r2.metrics.get("crit."+id)==true,"MA5: a second plan with other actions meets "+id)
	for bad in ["none","care","project"]:
		var unsafe: Dictionary=two.duplicate()
		unsafe.guard=bad
		check(not m3_plan(m,"c1","action",unsafe).metrics["crit.guard"],"MA5: the guard without a technician fails: "+bad)
	var all: Dictionary=two.duplicate()
	for row in ["stops","setup","scrap","press"]: all[row]="project"
	check(not m3_plan(m,"c1","action",all).metrics["crit.hours"],"MA5: too many hours fails")
	check(not m3_plan(m,"c1","action",{"stops":"none","setup":"none","scrap":"project","press":"project","guard":"planned"}).metrics["crit.output"],"MA5: minutes away from the constraint do not count enough")
	check(not m3_plan(m,"c1","action",two,"").metrics["crit.reasons"],"MA5: no reasons fails")
	Rubric.record(a.book,"c1",r.metrics,20)
	Rubric.record(a.book,"s3",Module.check_task(m,"s3",{"choice":"constraint_care"},"en").metrics,20)
	var done: Dictionary=Rubric.evaluate(m,a.book,"en")
	check(done.status=="passed" and is_equal_approx(done.pct,100.0),"MA5: all-right play passes: "+str(done))

	# MA6. Same slides, Example 3, as printed: 600 and 500 minutes and 510 units lost; 73%, 70%, 82% and 42%.
	var b: Dictionary=Walk.walk(self,"ma6-autonomous-maintenance.json",4)
	m=b.module
	m3_common(m)
	v=Walk.right(Module.scenario(m,"w1"))
	check(v.perf_min==500 and roundi(v.availability)==73 and roundi(v.performance)==70 and roundi(v.quality)==82 and roundi(v.ome)==42,"MA6: the printed Example 3 figures: "+str(v))
	check(2*5*7.5*5+15*5+5*2*5==500.0 and 60+5*60/4.0+2.25*3*60+6*60/6.0==600.0 and roundi(5*7.5*5+30+220+24*3)==510,"MA6: the losses follow from the printed facts")
	one={"sight":"op_shift","drain":"op_week","chain":"tech","sensor":"op_shift","motor":"tech","noise":"op_week"}
	two={"sight":"op_shift","drain":"op_shift","chain":"tech","sensor":"tech","motor":"tech","noise":"op_week"}
	for choices in [one,two]:
		r=m3_plan(m,"c1","owner",choices)
		for id in ["safety","time","visits","cover","reasons"]: check(r.metrics.get("crit."+id)==true,"MA6: a safe plan meets "+id+": "+str(r.get("criteria")))
	for row in ["chain","motor"]:
		for bad in ["op_shift","op_week","none"]:
			var unsafe: Dictionary=one.duplicate()
			unsafe[row]=bad
			check(not m3_plan(m,"c1","owner",unsafe).metrics["crit.safety"],"MA6: %s given to %s fails" % [row,bad])
	var busy: Dictionary=one.duplicate()
	busy.drain="op_shift"
	busy.noise="op_shift"
	check(not m3_plan(m,"c1","owner",busy).metrics["crit.time"],"MA6: more than 9 operator minutes fails")
	busy=two.duplicate()
	busy.sight="tech"
	check(not m3_plan(m,"c1","owner",busy).metrics["crit.visits"],"MA6: a fourth technician check fails")
	var idle: Dictionary={"sight":"none","drain":"none","chain":"tech","sensor":"none","motor":"tech","noise":"none"}
	check(not m3_plan(m,"c1","owner",idle).metrics["crit.cover"],"MA6: checking too little fails")

## MA11 (#579) and MA12 (#580).
func availability_modules() -> void:
	# --- MA11 reliability block diagrams.
	var b: Dictionary=Module.load_file(Module.DIR+"ma11-reliability-block-diagrams.json").get("module",{})
	check(not b.is_empty() and Module.sourced(b) and not Module.is_reviewed(b) and Module.spanish_gaps(b).is_empty(),"MA11 loads, sourced, never reviewed, in both languages")
	var printed: Dictionary={}
	for item in Module.scenario(b,"w1").task.items: printed[item.id]=float(Module.expected_value(item))
	# Vatn (NTNU), PK6032 Appendix F, Figure F.4 example: 1 in series with 2 and 3 in parallel, 0.99, 0.9, 0.9 gives 0.9801.
	check(printed.ntnu==0.9801 and is_equal_approx(0.99*(1.0-0.1*0.1),0.9801),"MA11: NTNU Appendix F prints 0.9801")
	# University College Cork CS6423 lecture 19, Numerical Comparison (1) and (2): 0.98990001, 0.890109, 0.987923968.
	var single: float=0.99*0.9*0.999
	check(is_equal_approx(single,printed.one) and printed.one==0.890109,"MA11: Cork, one computer 0.890109")
	check(absf(1.0-pow(1.0-single,2)-printed.way_a)<0.000000001 and printed.way_a==0.987923968,"MA11: Cork, two computers 0.987923968")
	check(absf((1.0-pow(0.01,2))*(1.0-pow(0.1,2))*(1.0-pow(0.001,2))-printed.way_b)<0.00000001 and printed.way_b==0.98990001,"MA11: Cork, a spare at every part 0.98990001")
	var draw: Dictionary=Module.scenario(b,"s1").task
	check(draw.type=="diagram","MA11: the player draws the blocks")
	var links: Array=[["in","conveyor"],["conveyor","pump1"],["conveyor","pump2"],["pump1","capper"],["pump2","capper"],["capper","air"],["air","out"]]
	check(Module.check_task(b,"s1",{"links":links},"en").metrics["ok.diagram"],"MA11: the line with the air supply last is accepted")
	var other: Array=[["in","air"],["air","conveyor"],["conveyor","pump1"],["conveyor","pump2"],["pump1","capper"],["pump2","capper"],["capper","out"]]
	check(Module.check_task(b,"s1",{"links":other},"en").metrics["ok.diagram"],"MA11: the air supply first is accepted too")
	var chain: Array=[["in","conveyor"],["conveyor","pump1"],["pump1","pump2"],["pump2","capper"],["capper","air"],["air","out"]]
	check(not Module.check_task(b,"s1",{"links":chain},"en").metrics["ok.diagram"],"MA11: the pumps drawn in series are refused")
	check(Module.check_task(b,"s2",{"values":{"beta":0.99}},"en").metrics["misconception.ignore_common_cause"],"MA11: ignoring the common cause is named")
	var buy: Callable=func(chosen: Array, reason: String="It earns more hours than it costs.") -> Dictionary:
		var state: Dictionary=Reg.new_state(Module.register_spec(b,"c1"))
		for row in ["pump","capper","air","conveyor"]:
			state.cells[row+".buy"]="standby" if row in chosen else "none"
			state.cells[row+".reason"]=reason
		return Module.check_task(b,"c1",{"state":state},"en").metrics
	for chosen in [["pump","air"],["pump","conveyor"]]:
		var got: Dictionary=buy.call(chosen)
		check(["cost","hours","value","reasons"].all(func(c): return got["crit."+c]),"MA11: the plan %s passes" % str(chosen))
	check(not buy.call(["pump","capper"])["crit.cost"],"MA11: a plan over budget fails")
	check(not buy.call(["pump"])["crit.hours"],"MA11: a plan that wins too few hours fails")
	check(not buy.call(["pump","air"],"")["crit.reasons"],"MA11: a plan with no reasons fails")
	var line: float=0.99*0.95*0.95*0.99
	check(absf((line/0.95*0.9975-line)*6000.0-265.0)<1.0 and absf((line/0.99*0.9999-line)*6000.0-53.0)<1.0,"MA11: the running hours in the plan table are the block diagram's")
	full_marks(b,{"s1":{"links":links},"c1":buy})
	# --- MA12 MTBF with units still running.
	var a: Dictionary=Module.load_file(Module.DIR+"ma12-mtbf-mttr.json").get("module",{})
	check(not a.is_empty() and Module.sourced(a) and not Module.is_reviewed(a) and Module.spanish_gaps(a).is_empty(),"MA12 loads, sourced, never reviewed, in both languages")
	# Reliamag, "How to Calculate MTBF and MTTR" (7 December 2026), as printed: 714 h and 3.33 h give 99.54%; 1,040 scheduled
	# hours, 5 failures and 15 h of repair give an MTBF of 205 h and an MTTR of 3 h, so 1,025 running hours expect 15 h down.
	check(absf(Stats.availability(714.0,10.0/3.0)*100.0-99.54)<0.005 and is_equal_approx(1025.0/205.0*3.0,15.0),"MA11 and MA12: published availability and downtime")
	check(absf(8000.0/1725.0*10.0-Walk.right(Module.scenario(a,"s2")).down_a)<0.001,"MA12 s2: downtime by the same step")
	# Breneman, ASQ Reliability Division "Reliability Testing" slides, Example 1 prints 55.7 days, Example 2 prints 62.4 days.
	var gyro: Dictionary={}
	for item in Module.scenario(a,"w1").task.items: gyro[item.id]=float(Module.expected_value(item))
	check(absf(gyro.test1-55.7)<0.000001,"MA12: example 1, 501.3 / 9 = 55.7 days: %f" % gyro.test1)
	check(absf(gyro.test2-62.4)<=0.05+0.000001,"MA12: example 2, 624.5 / 10 = 62.4 days: %f" % gyro.test2)
	var values: Dictionary={"filler":[[500,700],[1200,1200,1200],2400.0],"labeller":[[300,350,420,430],[500],500.0],"packer":[[200],[900,900,900],2900.0]}
	for row in values:
		var runs: Array=values[row][0].map(func(h): return {"hours":h,"failed":true})+values[row][1].map(func(h): return {"hours":h,"failed":false})
		check(is_equal_approx(Stats.reliability(runs).mtbf,values[row][2]),"MA12 c1: MTBF of the %s" % row)
	var act: Callable=func(actions: Dictionary, doubt: String="Only a few failures are behind it.") -> Dictionary:
		var state: Dictionary=Reg.new_state(Module.register_spec(a,"c1"))
		for row in values:
			state.cells[row+".mtbf"]=int(values[row][2])
			state.cells[row+".action"]=actions.get(row,"none")
			state.cells[row+".reason"]="It saves the most hours for the money."
			state.cells[row+".doubt"]=doubt
		return Module.check_task(a,"c1",{"state":state},"en").metrics
	for plan in [{"filler":"kit","labeller":"check","packer":"check"},{"labeller":"check","packer":"kit"}]:
		var got: Dictionary=act.call(plan)
		check(["budget","saved","reasons","doubts"].all(func(c): return got["crit."+c]) and got.cells_pct==100.0,"MA12: the plan %s passes" % str(plan))
	check(not act.call({"filler":"kit","labeller":"check","packer":"kit"})["crit.budget"],"MA12: a plan over budget fails")
	check(not act.call({"filler":"kit","labeller":"check"})["crit.saved"],"MA12: a plan that saves too little fails")
	check(not act.call({"labeller":"check","packer":"kit"},"")["crit.doubts"],"MA12: a plan that states no doubt fails")
	full_marks(a,{"c1":func(_x): return act.call({"labeller":"check","packer":"kit"})})

## Model answers in every scenario pass the rubric at full level, and the unfamiliar case is required.
func full_marks(m: Dictionary, special: Dictionary) -> void:
	var book: Dictionary=Rubric.new_book()
	for s in m.scenarios+[m.follow_up_case]:
		var metrics: Dictionary
		if str(s.task.type)=="calculation":
			var values: Dictionary={}
			for item in s.task.items: values[str(item.id)]=Module.expected_value(item)
			metrics=Module.check_task(m,str(s.id),{"values":values},"en").metrics
		elif str(s.task.type)=="diagram": metrics=Module.check_task(m,str(s.id),special[s.id],"en").metrics
		else: metrics=special[s.id].call(["pump","air"])
		if s.follow_up: check(Rubric.evaluate(m,book,"en").status=="pending",m.id+": pending until the unfamiliar case")
		Rubric.record(book,str(s.id),metrics)
	var score: Dictionary=Rubric.evaluate(m,book,"en")
	check(score.status=="passed" and score.pct>=99.0,"%s: model answers pass at full level: %s %s" % [m.id,score.status,str(score.pct)])

## MA9 (#577) and HP9 (#979).
func task_review_modules() -> void:
	# Fiix, "Preventive maintenance compliance (PMC)" (14 July 2015), as printed: 40 of 50 jobs is 80%. MA9 s2 uses the same step.
	var review: Dictionary=load_module("ma9-pm-optimisation")
	check(40.0/50.0*100.0==80.0 and Walk.right(Module.scenario(review,"s2")).comp0==30.0/40.0*100.0,"MA9 s2: compliance is jobs done on time over jobs due")
	# MA9 (#577): grouping example as printed by Wildeman, Dekker and Smit (Econometric Institute report): 13 x 15 = 195,
	# penalty 3.76, total savings 191.24, about 4.03% of 4740. HP9 (#979): Mendes et al. (2023), Processes 11(7) 1956:
	# 14 h of 105 h stopped = 86.7%; after, 7.6 h = 92.8%, average repair 0.8 h.
	for spec in [
		["ma9-pm-optimisation",{"setups":195.0,"net":191.24,"share":4.03},"own",
			[{"a":"join","b":"drop","c":"drop","d":"keep","e":"keep","f":"keep","g":"keep","h":"keep"},
			{"a":"join","b":"fortnight","c":"fortnight","d":"keep","e":"keep","f":"keep","g":"keep","h":"fortnight"}],
			{"law":{"d":"fortnight"},"safety":{"e":"drop"},"evidence":{"f":"drop"},"minutes":{"a":"keep","b":"keep","c":"keep"}},"do"],
		["hp9-operator-early-fault-finding",{"before":86.7,"after":92.8,"stop":0.8},"share",
			[{"a":"do","b":"look","c":"look","d":"look","e":"look","f":"look","g":"maint"},
			{"a":"maint","b":"do","c":"do","d":"look","e":"look","f":"maint","g":"maint"}],
			{"hands":{"d":"do"},"find":{"d":"maint","e":"maint"},"share":{"a":"look"},"minutes":{"c":"do","b":"do"}},"who"]]:
		var id: String=spec[0]
		var m: Dictionary=Module.load_file(Module.DIR+id+".json").get("module",{})
		check(not m.is_empty(),id+" loads")
		if m.is_empty(): continue
		check(Module.review_label(m,"en")=="Research-based, not reviewed by a qualified person" and not Module.is_reviewed(m),id+": three university or institute sources, never reviewed")
		check(Module.spanish_gaps(m).is_empty(),id+": Spanish: "+str(Module.spanish_gaps(m).slice(0,3)))
		var bloom: Array=m.outcomes.map(func(o): return o.bloom)
		for level in ["apply","analyse","evaluate","create"]: check(level in bloom,id+": an outcome at "+level)
		var items: Dictionary={}
		for item in Module.scenario(m,"w1").task.items: items[str(item.id)]=float(item.expect.value)
		check(items==spec[1],id+": the printed published figures "+str(items))
		check(Module.check_task(m,"w1",{"values":spec[1]},"en").metrics.items_pct==100.0,id+": they are accepted")

		var plan=func(choices: Dictionary, reason: String="Checked against the normal reading, else tell maintenance.") -> Dictionary:
			var state: Dictionary=Reg.new_state(Module.register_spec(m,"c1"))
			for row in choices:
				state.cells[row+"."+spec[5]]=choices[row]
				state.cells[row+".reason"]=reason
			return Module.check_task(m,"c1",{"state":state},"en").metrics
		var passes=func(r: Dictionary) -> bool:
			return m.scenarios.back().task.criteria.all(func(c): return r["crit."+str(c.id)])
		check(spec[3][0]!=spec[3][1],id+": the two plans are different choices")
		for good in spec[3]: check(passes.call(plan.call(good)),id+": a defensible plan passes "+str(good))
		for broken in spec[4]:
			var bad: Dictionary=spec[3][0].duplicate()
			bad.merge(spec[4][broken],true)
			check(not plan.call(bad)["crit."+broken],id+": "+broken+" fails for "+str(spec[4][broken]))
		check(not plan.call(spec[3][0],"")["crit.why"],id+": no reasons fails")

		# All-right play passes the rubric; wrong play does not; the pack exports.
		var book: Dictionary=Rubric.new_book()
		var wrong: Dictionary=Rubric.new_book()
		for s in Walk.scenarios_of(m):
			if s.task.type=="calculation":
				var values: Dictionary=Walk.right(s)
				Rubric.record(book,s.id,Module.check_task(m,s.id,{"values":values},"en").metrics,10)
				for item in s.task.items:
					for e in item.get("errors",[]).filter(func(x): return x.has("misconception")):
						var slip: Dictionary=values.duplicate()
						slip[item.id]=float(e.near)
						check(Module.check_task(m,s.id,{"values":slip},"en").metrics.get("misconception."+str(e.misconception),false),"%s %s: slip %s is named" % [id,s.id,e.misconception])
				var bad_values: Dictionary={}
				for k in values: bad_values[k]=values[k]*3.0+7.0
				Rubric.record(wrong,s.id,Module.check_task(m,s.id,{"values":bad_values},"en").metrics,10)
			elif s.id!="c1":
				var register: Dictionary=Module.register_spec(m,s.id)
				var state: Dictionary=Reg.new_state(register)
				for k in register.answer.cells:
					var value=register.answer.cells[k].accept[0]
					state.cells[k]=int(value) if value is float else value
				state.order=Reg.sorted_order(register,state)
				Rubric.record(book,s.id,Module.check_task(m,s.id,{"state":state},"en").metrics,10)
		for s in Walk.scenarios_of(m):
			if s.task.type=="register": Rubric.record(wrong,s.id,Module.check_task(m,s.id,{"state":Reg.new_state(Module.register_spec(m,s.id))},"en").metrics,10)
		var state: Dictionary=Reg.new_state(Module.register_spec(m,"c1"))
		for row in spec[3][0]:
			state.cells[row+"."+spec[5]]=spec[3][0][row]
			state.cells[row+".reason"]="Checked against the normal reading, else tell maintenance."
		Rubric.record(book,"c1",Module.check_task(m,"c1",{"state":state},"en").metrics,10)
		Walk.grade(self,id,{"module":m,"book":book,"wrong":wrong})
