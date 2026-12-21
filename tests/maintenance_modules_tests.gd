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
	if task.has("criteria"): # a Create task: the reference plan with a reason for every row
		for row in task.consequence.reference_choices:
			Reg.set_cell(spec,state,row,"task",task.consequence.reference_choices[row])
			Reg.set_cell(spec,state,row,"reason","A reason a person can check.")
	if edit.is_valid(): edit.call(spec,state)
	state.order=Reg.sorted_order(spec,state)
	return state

func run() -> void:
	var mods: Dictionary={}
	for id in IDS:
		mods[id]=load_module(id)
		var m: Dictionary=mods[id]
		var sourced: bool=Module.sourced(m) # which label each file has earned; MA1 and MA3 have three sources recorded
		if id!="ma12-mtbf-mttr": check(sourced,id+": three university sources recorded")
		var english: String=Walk.label_of(m)
		check(Module.review_label(m,"en")==english and not Module.is_reviewed(m),id+": labelled, never reviewed")
		check(Module.spanish_gaps(m).is_empty(),id+": every text has Spanish: "+str(Module.spanish_gaps(m).slice(0,3)))
		if not sourced: check(m.sources.all(func(s): return s.status=="to be confirmed"),id+": no source claims to be confirmed")
		var md: String=Module.export_markdown(m,"en")
		check(md.contains("## Session plan") and md.contains("## Misconceptions") and md.contains(english),id+": instructor pack exports")
		check(Module.export_markdown(m,"es").contains("Basado en investigación, no revisado" if sourced else "Borrador, no revisado por una persona cualificada; fuentes aún sin registrar"),id+": Spanish instructor pack")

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
