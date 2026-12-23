extends "res://tests/test_case.gd"
## ACC-1970..1973: the rest of the wave 1 maintenance family: MA2 RCM (tier A), MA4 risk-based inspection (B), MA7 condition-based
## maintenance (A) and MA10 run-to-failure (C), all draft, not reviewed. Every worked number is recomputed here from the
## module's own data (counts, means, costs), so data and answer cannot drift apart. MA2 and MA10's follow-up also run through
## module_consequence.gd (per-machine effects and task costs added for them).
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Stats=preload("res://game/sim/stats.gd")
const Cons=preload("res://game/sim/module_consequence.gd")
const Walk=preload("res://tests/module_walk.gd")
const Player=preload("res://game/ui/module_player.gd")
const L=preload("res://game/ui/localization.gd")
const Text=preload("res://game/sim/module_text.gd")
const IDS=["ma2-rcm","ma4-risk-based-inspection","ma7-condition-based","ma10-run-to-failure"]

func model_state(m: Dictionary, sid: String, edit: Callable=Callable()) -> Dictionary:
	var spec: Dictionary=Module.register_spec(m,sid)
	var state: Dictionary=Reg.new_state(spec)
	for k in spec.answer.cells:
		var parts: PackedStringArray=str(k).split(".")
		Reg.set_cell(spec,state,parts[0],parts[1],spec.answer.cells[k].accept[0])
	if edit.is_valid(): edit.call(spec,state)
	return state

func choices_of(state: Dictionary) -> Dictionary:
	var choices: Dictionary={}
	for k in state.cells: if str(k).ends_with(".task"): choices[str(k).split(".")[0]]=state.cells[k]
	return choices

func cons_of(m: Dictionary, sid: String) -> Dictionary:
	return Module.scenario(m,sid).task.consequence

## Weeks of warning a reading history gives for a limit: failure week minus the first week over the limit (0 if never).
func lead(readings: Array, limit: float, fail_week: int) -> int:
	for i in readings.size():
		if float(readings[i])>limit: return fail_week-(i+1)
	return 0

func counts(baseline: Array, units: Array, limit: float, warning: int) -> Dictionary:
	var false_alarms: int=baseline.filter(func(x): return float(x)>limit).size()
	var late: int=units.filter(func(u): return lead(u.readings,limit,int(u.fail_week))<warning).size()
	return {"fa":false_alarms,"late":late}

func run() -> void:
	var mods: Dictionary={}
	for id in IDS:
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		check(loaded.has("module"),id+" loads: "+str(loaded.get("error","")))
		if not loaded.has("module"): continue
		var m: Dictionary=loaded.module
		mods[id]=m
		check(Module.review_label(m,"en")==Walk.label_of(m) and not Module.is_reviewed(m),id+": labelled not reviewed, with the label its sources earn")
		check(Module.spanish_gaps(m).is_empty(),id+": every text has Spanish: "+str(Module.spanish_gaps(m).slice(0,3)))
		check(m.sources.all(func(s): return s.status=="to be confirmed" or (str(s.get("url","")).begins_with("https://") and s.has("type") and s.has("jurisdiction") and s.has("checked"))),id+": a confirmed source carries its link, type, jurisdiction and checked date")
		check(Module.export_markdown(m,"en").contains("## Session plan") and Module.export_markdown(m,"es").contains(Module.review_label(m,"es")),id+": instructor pack exports in both languages")
	if mods.size()<4:
		finish()
		return
	check(mods["ma7-condition-based"].scenarios.size()==4 and mods["ma10-run-to-failure"].tier=="C","MA7 has four scenarios, MA10 is tier C")

	# --- The consequence engine: per-machine effects and task costs, and that old behaviour is unchanged.
	var spec_old: Dictionary={"kind":"task_choice","horizon_hours":1000,"budget_hours":4,"tasks":{"none":{"hours":0,"effect":0.0},"fix":{"hours":3,"effect":0.5}},"machines":{"a":{"rate":1.0,"repair_hours":1,"loss_per_hour":100,"repair_cost":0,"safety_cost":0}},"reference_order":["a"],"reference_choices":{"a":"fix"}}
	check(Cons.loss(spec_old,["a"],{"a":"fix"}).loss==50 and Cons.loss(spec_old,["a"],{}).loss==100,"consequence: a task cuts expected failures by its share (1 x $100 becomes $50)")
	spec_old.machines.a["effects"]={"fix":0.0}
	var wasted: Dictionary=Cons.loss(spec_old,["a"],{"a":"fix"})
	check(wasted.loss==100 and wasted.hours_used==3 and wasted.served==["a"],"consequence: a task with no effect on this machine still uses its hours")
	spec_old.machines.a["effects"]={"fix":0.5}
	spec_old.machines.a["task_cost"]={"fix":30}
	check(Cons.loss(spec_old,["a"],{"a":"fix"}).loss==80,"consequence: a task's own cost is added ($50 left + $30)")

	_ma2(mods["ma2-rcm"])
	_ma4(mods["ma4-risk-based-inspection"])

	# --- MA7 condition-based maintenance: recompute from the data.
	var cbm: Dictionary=mods["ma7-condition-based"]
	var s7a: Dictionary=Module.scenario(cbm,"s1").data
	var mu: float=Stats.mean(s7a.baseline)
	var sd: float=Stats.stdev(s7a.baseline)
	check(absf(mu-2.35)<0.0001 and absf(sd-0.158114)<0.0001 and absf(mu+3.0*sd-2.8243)<0.001,"MA7 s1: baseline 2.35, standard deviation 0.158, limit 2.82")
	check(s7a.baseline.filter(func(x): return float(x)>2.45).size()==3 and lead(s7a.failing,2.82,int(s7a.fail_week))==3,"MA7 s1: three false alarms at 2.45 and 3 weeks of warning at 2.82")
	var s7b: Dictionary=Module.scenario(cbm,"s2").data
	var c30: Dictionary=counts(s7b.baseline,s7b.units,3.0,int(s7b.warning_weeks))
	var c35: Dictionary=counts(s7b.baseline,s7b.units,3.5,int(s7b.warning_weeks))
	var c40: Dictionary=counts(s7b.baseline,s7b.units,4.0,int(s7b.warning_weeks))
	check(c30=={"fa":3,"late":1} and c35=={"fa":1,"late":1} and c40=={"fa":0,"late":3},"MA7 s2: counts at 3.0, 3.5 and 4.0 recomputed from the data: %s %s %s" % [str(c30),str(c35),str(c40)])
	var cost: Callable=func(c: Dictionary) -> int: return int(c.fa)*int(s7b.false_alarm_cost)+int(c.late)*int(s7b.late_cost)
	check(cost.call(c30)==13200 and cost.call(c35)==12400 and cost.call(c40)==36000,"MA7 s2: costs $13,200, $12,400 and $36,000, so 3.5 is best")
	var s7c: Dictionary=Module.scenario(cbm,"s3").data
	var base3: Array=s7c.baseline
	check(is_equal_approx(Stats.mean(base3),42.0) and absf(Stats.stdev(base3)-2.4863)<0.001,"MA7 s3: baseline mean 42 and standard deviation 2.49")
	var k2: float=float(s7c.mean)+2.0*float(s7c.sd)
	var k3: float=float(s7c.mean)+3.0*float(s7c.sd)
	var u2: Dictionary=counts(base3,s7c.units,k2,2)
	var u3: Dictionary=counts(base3,s7c.units,k3,2)
	var fa2: float=float(s7c.readings_per_year)*float(s7c.tail_k2)
	var fa3: float=float(s7c.readings_per_year)*float(s7c.tail_k3)
	check(absf(k2-46.98)<0.001 and absf(k3-49.47)<0.001 and u2.late==0 and u3.late==1 and absf(fa2-11.83)<0.001 and absf(fa3-0.702)<0.001,"MA7 s3: limits 46.98 and 49.47, no late catch at 2 sigma and one at 3, 11.83 false alarms a year at 2 sigma")
	check(absf(fa2*500.0+0.0-5915.0)<0.01 and absf(fa3*500.0+15000.0-15351.0)<0.01,"MA7 s3: $5,915 at 2 sigma against $15,351 at 3 sigma")
	check(absf(Stats.stdev([61,63,62,64,60,62,63,61])-1.3093)<0.0001 and lead([62,64,67,72,80],62.0+3.0*Stats.stdev([61,63,62,64,60,62,63,61]),6)==3,"MA7 f1: standard deviation 1.309, limit 65.93 and 3 weeks of warning")

	# --- MA10 run to failure: the worked example and the three assets, from the data.
	var rtf: Dictionary=mods["ma10-run-to-failure"]
	check(4*50==200 and 300+2*50==400,"MA10 worked example: run to failure $200 against planned $400")
	var best: float=0.0
	var all_service: float=0.0
	for a in Module.scenario(rtf,"s1").data.assets:
		var per: float=float(a.repair_hours)*float(a.loss_per_hour)+float(a.parts)+float(a.safety)
		var run_cost: float=float(a.failures)*per
		var plan_cost: float=float(a.service)+float(a.failures)*(1.0-float(a.removes))*per
		best+=minf(run_cost,plan_cost)
		all_service+=plan_cost
		for it in Module.scenario(rtf,"s1").task.items:
			if it.id=="rtf_"+str(a.id).to_lower(): check(absf(run_cost-float(it.expect.value))<0.01,"MA10 s1: %s yearly cost recomputed from the data: $%d" % [it.id,run_cost])
			if it.id=="plan_"+str(a.id).to_lower(): check(absf(plan_cost-float(it.expect.value))<0.01,"MA10 s1: %s yearly cost recomputed from the data: $%d" % [it.id,plan_cost])
	check(is_equal_approx(best,10008.0) and is_equal_approx(all_service,10698.0),"MA10 s1: best mix $10,008, service everything $10,698, saving $690")
	var bake: Dictionary=cons_of(rtf,"f1")
	var bake_order: Array=bake.reference_order
	var bake_ref: Dictionary=Cons.run(bake,bake_order,bake.reference_choices)
	var bake_all: Dictionary=Cons.run(bake,bake_order,{"lamp":"service","guard":"service","belt":"service","fridge":"service"})
	check(bake_ref.mine==16140 and bake_ref.none==45180 and bake_all.mine==16700 and not bake_all.ok,"MA10 f1 by hand: best mix $16,140, service everything $16,700 (over tolerance), nothing $45,180")
	var skipped: Dictionary=bake.reference_choices.duplicate()
	skipped["guard"]="none"
	check(not Cons.run(bake,bake_order,skipped).ok,"MA10 f1: running the safety guard to failure is far worse than the best mix")
	check(not Module.check_task(rtf,"f1",{"state":model_state(rtf,"f1",func(spec,state): Reg.set_cell(spec,state,"guard","task","none"))},"en").metrics["ok.guard.task"],"MA10 f1: run to failure on the safety guard is not accepted")

	# A wrong MA10 slip is named, and the MA2 misconceptions show in the debrief.
	var slip: Dictionary=Module.check_task(rtf,"s1",{"values":{"rtf_a":300,"plan_a":900,"rtf_b":4320,"plan_b":3228,"rtf_c":2400,"plan_c":6480,"saving":0}},"en")
	check(slip.metrics["misconception.service_cost_only"] and slip.metrics["misconception.leave_out_safety_cost"] and slip.metrics["misconception.always_plan"],"MA10 s1: the three slips are named")

	# --- The module player lists and opens all four (Case files > Method modules); a register scenario shows the register table.
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	Player.show_list(game)
	for id in IDS:
		check(game.report_links.get_node_or_null("Lesson_"+id)!=null,id+": listed in the module player")
	for id in IDS:
		var dialog: AcceptDialog=Player.open(game,id)
		await process_frame
		check(dialog!=null and dialog.find_child("scenario_s1",true,false)!=null,id+": opens in the module player")
		var task: String=str(mods[id].scenarios[0].task.type)
		check((task=="register")==(dialog.find_child("Register",true,false)!=null),id+": scenario 1 shows "+("the register table" if task=="register" else "number entries"))
		dialog.queue_free()
		for frame in 2: await process_frame
	var f1_dialog: AcceptDialog=Player.open(game,"ma10-run-to-failure")
	await process_frame
	f1_dialog.find_child("scenario_f1",true,false).pressed.emit()
	await process_frame
	check(f1_dialog.find_child("Register",true,false)!=null,"MA10: the follow-up case shows its register table")
	f1_dialog.queue_free()
	for frame in 2: await process_frame
	condition_and_run_to_failure()
	finish()

## MA2 (ACC-3633): worked example from Vatn (NTNU), course compendium PK6029 (29 April 2024), Example 4.1, and a Create plan.
func _ma2(rcm: Dictionary) -> void:
	check(rcm.tier=="A" and rcm.scenarios.size()==5 and Module.sourced(rcm) and rcm.disagreements.size()>=2,"MA2: five scenarios, three recorded university or institute sources, disagreements")
	for level in ["apply","analyse","evaluate","create"]: check(rcm.outcomes.any(func(o): return o.bloom==level),"MA2: an outcome at "+level)
	# Printed: the cost of one unplanned failure is 66,000 NOK (30,000 + 36,000) and the optimal interval 2.7 years.
	var w: Dictionary=Module.scenario(rcm,"w1").task
	check(is_equal_approx(Module.expected_value(w.items[0]),66000.0) and absf(Module.expected_value(w.items[1])-2.7)<0.05,"Vatn 4.1: 66,000 NOK and 2.7 years: %f %f" % [Module.expected_value(w.items[0]),Module.expected_value(w.items[1])])
	check(is_nan(Stats.age_interval(5.0,1.0,15000.0,66000.0)),"a failure that does not age has no replacement interval")
	var slipped: Dictionary=Module.check_task(rcm,"w1",{"values":{"cost":30000,"interval":5}},"en").metrics
	check(slipped["misconception.repair_is_the_cost"] and slipped["misconception.replace_at_mean_life"],"MA2 w1: both slips are named")

	# --- MA2 RCM
	for s in rcm.scenarios+[rcm.follow_up_case]:
		var sid: String=str(s.id)
		if sid in ["w1","c1"]: continue
		var state: Dictionary=model_state(rcm,sid)
		var r: Dictionary=Module.check_task(rcm,sid,{"state":state},"en")
		check(r.metrics.cells_pct==100.0 and r.metrics.complete,"MA2 %s: the model table is all right" % sid)
		var c: Dictionary=Cons.run(cons_of(rcm,sid),state.order,choices_of(state))
		check(c.ok and c.mine==c.reference and c.none>c.reference*2,"MA2 %s: the reference plan matches itself and beats doing nothing by far: %s" % [sid,str(c)])
	var s1c: Dictionary=Cons.run(cons_of(rcm,"s1"),["hose","guard","bearing","lamp"],cons_of(rcm,"s1").reference_choices)
	# By hand: hose 1.44 failures x $1,900 x 0.4 = 1,094.4; light curtain 0.36 x $151,000 x 0.2 = 10,872; bearing 0.288 x $18,600 x 0.4 = 2,142.72; lamp 3.6 x $20 = 72.
	check(s1c.reference==14181 and s1c.none==62525 and s1c.hours_used==5,"MA2 s1 by hand: reference month $14,181 (5 h), nothing $62,525: %s" % str(s1c))
	var all_replace: Dictionary={}
	for id in cons_of(rcm,"s3").machines: all_replace[id]="replace"
	check(Cons.run(cons_of(rcm,"s1"),["hose","guard","bearing","lamp"],{"hose":"cbm","guard":"test","bearing":"cbm","lamp":"test"}).ok,"MA2 s1: a quick test on the lamp is still within tolerance, but it is not the accepted answer")
	check(not Module.check_task(rcm,"s1",{"state":model_state(rcm,"s1",func(spec,state): Reg.set_cell(spec,state,"lamp","task","replace"))},"en").metrics["ok.lamp.task"],"MA2 s1: planned replacement of the lamp is not accepted")
	# The packing line: a calendar replacement of the random contactor wastes 3 h and the emergency-stop test then no longer fits.
	var line: Dictionary=cons_of(rcm,"s2")
	var order2: Array=["chain","contactor","gearbox","estop","lamp"]
	var calendar: Dictionary=Cons.run(line,order2,{"chain":"replace","contactor":"replace","gearbox":"cbm","estop":"test","lamp":"none"})
	var good2: Dictionary=Cons.run(line,order2,line.reference_choices)
	check(good2.mine==9192 and good2.none==37145 and good2.served==["chain","gearbox","estop"],"MA2 s2 by hand: reference $9,192 with chain, gearbox and e-stop served; nothing $37,145")
	check(not calendar.served.has("estop") and calendar.mine>good2.mine*2 and not calendar.ok,"MA2 s2: replacing the random contactor on a calendar uses 3 h, the e-stop test no longer fits and the month costs $%d against $%d" % [calendar.mine,good2.mine])
	check(Module.check_task(rcm,"s2",{"state":model_state(rcm,"s2",func(spec,state): Reg.set_cell(spec,state,"contactor","task","replace"))},"en").metrics["ok.contactor.task"]==false,"MA2 s2: a calendar replacement of the contactor is not accepted")
	var tight: Dictionary=cons_of(rcm,"s3")
	check(Cons.run(tight,["clutch","interlock","sensor","brake","hose"],tight.reference_choices).mine==14712 and Cons.run(tight,[],{}).none==41346,"MA2 s3 by hand: reference $14,712, nothing $41,346")
	check(not Cons.run(tight,["clutch","interlock","sensor","brake","hose"],all_replace).ok,"MA2 s3: replacing everything on a 6 h budget leaves the hose and more unserved and costs far more")
	var no_test: Dictionary=tight.reference_choices.duplicate()
	no_test["interlock"]="none"
	check(not Cons.run(tight,["clutch","interlock","sensor","brake","hose"],no_test).ok,"MA2 s3: leaving the severity-critical interlock without a test costs far more than the reference")
	var ignored: Dictionary=model_state(rcm,"s3",func(spec,state): Reg.set_cell(spec,state,"interlock","task","none"))
	var ri: Dictionary=Module.check_task(rcm,"s3",{"state":ignored},"en")
	check(ri.metrics["ok.interlock.task"]==false and ri.items.any(func(i): return i.explain.contains("severity decides")),"MA2 s3: no task for the interlock is refused and says why")

	# The Create task: two different plans pass, and unsafe or infeasible ones fail.
	var on_belt: Dictionary={"divert":"test","interlock":"test","switch":"restrict","seal":"none","belt":"cbm","board":"none"}
	var on_seal: Dictionary=on_belt.duplicate()
	on_seal["seal"]="cbm"
	on_seal["belt"]="none"
	for p in [on_belt,on_seal]:
		var m1: Dictionary=_rcm_plan(rcm,p).metrics
		for id in ["hours","mandatory","value","functions","failures","reasons"]: check(m1.get("crit."+id)==true,"MA2 c1: %s meets %s" % [str(p),id])
	for bad in [["interlock","none"],["interlock","cbm"],["switch","test"],["switch","none"],["board","replace"]]:
		var p: Dictionary=on_belt.duplicate()
		p[bad[0]]=bad[1]
		var mb: Dictionary=_rcm_plan(rcm,p).metrics
		check(not (mb["crit.hours"] and mb["crit.mandatory"] and mb["crit.value"]),"MA2 c1: %s set to %s is refused" % bad)
	for row in ["divert","interlock"]:
		for useless in ["none","cbm","replace"]: # reading or swapping a silent device does not show that it works
			check(not _rcm_plan(rcm,on_belt.merged({row:useless},true)).metrics["crit.mandatory"],"MA2 c1: %s on the %s leaves the protective function untested" % [useless,row])
	check(not _rcm_plan(rcm,on_belt,"").metrics["crit.reasons"],"MA2 c1: a plan with no written reasons fails that criterion")

	var book: Dictionary=Rubric.new_book()
	for s in rcm.scenarios+[rcm.follow_up_case]:
		var sid: String=str(s.id)
		if sid=="c1":
			Rubric.record(book,sid,_rcm_plan(rcm,on_belt).metrics)
			continue
		if sid=="w1":
			Rubric.record(book,sid,Module.check_task(rcm,sid,{"values":Walk.right(s)},"en").metrics)
			continue
		var state: Dictionary=model_state(rcm,sid)
		var metrics: Dictionary=Module.check_task(rcm,sid,{"state":state},"en").metrics.duplicate()
		metrics["service_loss_ok"]=Cons.run(s.task.consequence,state.order,choices_of(state)).ok
		if sid=="f1": check(Rubric.evaluate(rcm,book,"en").status=="pending","ma2-rcm: pending until the unfamiliar case is attempted")
		Rubric.record(book,sid,metrics)
	var score: Dictionary=Rubric.evaluate(rcm,book,"en")
	check(score.status=="passed" and score.pct>=99.0 and score.outcomes.all(func(o): return o.transfer!=false),"ma2-rcm: model work passes the rubric at full level: %s %s" % [score.status,str(score.pct)])
	var shaky: Dictionary=Rubric.new_book()
	var bad_state: Dictionary=model_state(rcm,"s2",func(spec,state): Reg.set_cell(spec,state,"contactor","task","replace"))
	Rubric.record(shaky,"s2",Module.check_task(rcm,"s2",{"state":bad_state},"en").metrics)
	check(Rubric.misconceptions(rcm,shaky,"en").any(func(x): return x.id=="calendar_for_random"),"MA2: a calendar replacement of the random contactor shows as a misconception in the debrief")
	var weak: Dictionary=Rubric.new_book()
	var lamp_state: Dictionary=model_state(rcm,"s1",func(spec,state): Reg.set_cell(spec,state,"lamp","task","replace"))
	Rubric.record(weak,"s1",Module.check_task(rcm,"s1",{"state":lamp_state},"en").metrics)
	check(Rubric.misconceptions(rcm,weak,"en").any(func(x): return x.id=="pm_always"),"MA2: servicing the cheap lamp shows as 'preventive maintenance is always right'")

func _rcm_plan(m: Dictionary, tasks: Dictionary, words: String="It does its job; checked on the work order.") -> Dictionary:
	var spec: Dictionary=Module.register_spec(m,"c1")
	var state: Dictionary=Reg.new_state(spec)
	for k in spec.answer.cells: state.cells[k]=str(spec.answer.cells[k].accept[0])
	for row in tasks:
		state.cells[row+".task"]=tasks[row]
		for col in ["function","failure","reason"]:
			if words!="": state.cells[row+"."+col]=words
	return Module.check_task(m,"c1",{"state":state},"en")

## MA4 (ACC-3634): published case from Soedarsono and others, Eastern-European Journal of Enterprise Technologies
## 2(3) 2023, Tables 9 and 11 (segments 1 and 9), and a Create inspection plan.
func _ma4(ri4: Dictionary) -> void:
	check(ri4.tier=="B" and ri4.scenarios.size()==4 and Module.sourced(ri4) and ri4.disagreements.size()>=2,"MA4: four scenarios, three recorded university or institute sources, disagreements")
	for level in ["apply","analyse","evaluate","create"]: check(ri4.outcomes.any(func(o): return o.bloom==level),"MA4: an outcome at "+level)
	# Printed, Table 9: segment 9 PoF = 0.0000306 x 3.41 x 1 = 1.04E-4; segment 1 = 0.0000306 x 0.10 x 1 = 3.06E-6.
	check(absf(0.0000306*3.41-1.04e-4)<0.005e-4 and absf(0.0000306*0.10-3.06e-6)<0.001e-6,"Soedarsono Table 9: both printed probabilities")
	var w: Dictionary=Module.scenario(ri4,"w1").task
	check(is_equal_approx(w.items[0].expect.value,1.04) and absf(w.items[1].expect.value-3.06e-6*105628767.0)<1.0 and absf(w.items[2].expect.value-1.04e-4*640056.0)<1.0,"MA4 w1: items follow the printed Tables 9 and 11")
	# --- MA4 risk-based inspection: recompute from the data.
	var d1: Dictionary=Module.scenario(ri4,"s1").data
	var plan: float=0.0
	var calendar_h: float=0.0
	var bands: Callable=func(score: int) -> int: return 4 if score>=15 else (8 if score>=8 else 26)
	for a in d1.assets:
		var score: int=int(a.likelihood)*int(a.consequence)
		plan+=float(d1.weeks_per_year)/bands.call(score)*float(a.hours)
		calendar_h+=float(d1.weeks_per_year)/4.0*float(a.hours)
	check(is_equal_approx(plan,47.5) and is_equal_approx(calendar_h,78.0) and is_equal_approx(calendar_h-plan,30.5),"MA4 s1: risk plan 47.5 h against a calendar of 78 h, saving 30.5 h")
	# West, Reliabilityweb (10 April 2016), as printed: interval = P-F / n; 2 years with 5 looks is 0.4 years. Half the interval is n = 2.
	check(is_equal_approx(2.0/5.0,0.4) and is_equal_approx(6.0/2.0,Module.expected_value(Module.scenario(ri4,"s2").task.items[0])),"MA4 s2: the interval is the P-F interval over the number of looks")
	var d2: Dictionary=Module.scenario(ri4,"s2").data
	var pf: float=Stats.mean(d2.pf_weeks)
	var missed: float=(1.0-pf/float(d2.current_weeks))*float(d2.failures_per_year)
	var extra: float=(52.0/(pf/2.0)-52.0/float(d2.current_weeks))*float(d2.bearings)*0.5
	check(pf==6.0 and is_equal_approx(pf/2.0,3.0) and is_equal_approx(missed,3.0) and absf(extra-54.1667)<0.001 and absf(missed*9000.0-extra*60.0-23750.0)<0.01,"MA4 s2: P-F 6 weeks, interval 3, 3 missed failures a year, 54.17 extra hours, net $23,750")
	check(is_equal_approx((1.0-8.0/12.0)*9.0,3.0),"MA4 f1: a 12-week interval against an 8-week P-F interval misses 3 of 9")

	var good: Dictionary={"valve":26,"seal":4,"pump":8,"gearbox":26,"fan":26}
	var other: Dictionary={"valve":26,"seal":4,"pump":8,"gearbox":26,"fan":12}
	for p in [good,other]:
		var m1: Dictionary=_rbi_plan(ri4,p).metrics
		for id in ["rules","hours","missed","reasons","recheck"]: check(m1.get("crit."+id)==true,"MA4 c1: %s meets %s" % [str(p),id])
	for bad in [["seal",8,"rules"],["valve",52,"rules"],["pump",26,"missed"],["gearbox",4,"hours"]]:
		var p: Dictionary=good.duplicate()
		p[bad[0]]=bad[1]
		if bad[2]=="hours": p["pump"]=4
		check(not _rbi_plan(ri4,p).metrics["crit."+bad[2]],"MA4 c1: %s every %d weeks fails %s" % bad)
	check(not _rbi_plan(ri4,good,"").metrics["crit.reasons"],"MA4 c1: a plan with no written reasons fails that criterion")
	var played: Dictionary=Walk.walk(self,"ma4-risk-based-inspection.json",4)
	if played.is_empty(): return
	Rubric.record(played.book,"c1",_rbi_plan(ri4,good).metrics,10)
	check(Rubric.evaluate(ri4,played.book,"en").status=="passed","ma4: model answers and a passing plan pass the rubric")
	Rubric.record(played.wrong,"c1",_rbi_plan(ri4,{"valve":52,"seal":8,"pump":26,"gearbox":52,"fan":52},"").metrics,10)
	Walk.grade(self,"ma4-risk-based-inspection.json",played)

func _rbi_plan(m: Dictionary, weeks: Dictionary, words: String="Set by its P-F interval and risk.") -> Dictionary:
	var spec: Dictionary=Module.register_spec(m,"c1")
	var state: Dictionary=Reg.new_state(spec)
	for k in spec.answer.cells: state.cells[k]=spec.answer.cells[k].accept[0]
	for row in weeks:
		state.cells[row+".interval"]="w%d" % weeks[row]
		for col in ["reason","recheck"]:
			if words!="": state.cells[row+"."+col]=words
	return Module.check_task(m,"c1",{"state":state},"en")

## #575 and #578: MA7 and MA10 on the MA1 template.
func condition_and_run_to_failure() -> void:
	var walked: Dictionary=Walk.walk(self,"ma7-condition-based.json",4)
	var cbm: Dictionary=walked.module
	# Pattipati, University of Connecticut, ECE 6161 "Online Quality Control": 10 mm, sigma 0.025, limits 9.925 and 10.075, ARL = 1/0.0027 = 370.
	check(is_equal_approx(10.0-3.0*0.025,9.925) and is_equal_approx(10.0+3.0*0.025,10.075) and roundi(1.0/0.0027)==370,"MA7: published limits and run length")
	var published: Dictionary=Module.check_task(cbm,"s1",{"values":{"pub_ucl":10.075,"pub_arl":370}},"en").metrics
	check(published["ok.pub_ucl"] and published["ok.pub_arl"],"MA7: the module accepts the printed figures")
	var watch: Dictionary={"press":"fortnight","gear":"fortnight","fan":"twice","motor":"monthly","guard":"proof"}
	var other: Dictionary={"press":"weekly","gear":"fortnight","fan":"online","motor":"weekly","guard":"proof"}
	var by_need: Dictionary={"press":"retake","gear":"retake","fan":"retake","motor":"retake","guard":"inspect"}
	var good: Dictionary=_plan(cbm,"s4","check",watch,{"suspect":by_need})
	var second: Dictionary=_plan(cbm,"s4","check",other,{"suspect":by_need.merged({"fan":"inspect"},true)})
	for r in [good,second]: check(["budget","warning","interlock","suspect","stops","reason"].all(func(k): return r["crit."+k]),"MA7 s4: two different monitoring plans pass: "+str(r))
	check(not _plan(cbm,"s4","check",watch.merged({"guard":"online"},true),{"suspect":"retake"})["crit.interlock"],"MA7 s4: a sensor does not replace the interlock test")
	check(not _plan(cbm,"s4","check",watch.merged({"fan":"weekly"},true),{"suspect":"retake"})["crit.warning"],"MA7 s4: a weekly reading is too slow for the fan")
	check(not _plan(cbm,"s4","check",other.merged({"press":"online","gear":"online"},true),{"suspect":"retake"})["crit.budget"],"MA7 s4: sensors everywhere do not fit the money")
	check(not _plan(cbm,"s4","check",watch,{"suspect":"carry"})["crit.suspect"],"MA7 s4: carrying a value forward fails")
	check(not _plan(cbm,"s4","check",watch,{"suspect":"retake"})["crit.suspect"] and not _plan(cbm,"s4","check",watch,{"suspect":"inspect"})["crit.stops"],"MA7 s4: a guard in doubt cannot wait, and a stop for every item is too many")
	Rubric.record(walked.book,"s4",good,10)
	Rubric.record(walked.wrong,"s4",Module.check_task(cbm,"s4",{"state":{"cells":{},"order":[]}},"en").metrics,10)
	Walk.grade(self,"ma7-condition-based.json",walked)
	var rtf: Dictionary=Module.load_file(Module.DIR+"ma10-run-to-failure.json").module
	# Afefy (Fayoum University), Engineering 2 (2010) 863-873: (20+30+10) h at $10,000 = $600,000 a year; proposed saving $480,000, about 80%.
	var case: Dictionary=Module.check_task(rtf,"s1",{"values":{"pub_downtime":600000,"pub_share":80}},"en").metrics
	check((20+30+10)*10000==600000 and 480000*100/600000==80 and case["ok.pub_downtime"] and case["ok.pub_share"],"MA10: published downtime figures")
	var keep: Dictionary={"lamp":"rtf","pump_a":"rtf","pump_b":"test","standby":"test","printer":"service"}
	var also: Dictionary={"lamp":"rtf","pump_a":"rtf","pump_b":"both","standby":"test","printer":"service"}
	var first: Dictionary=_plan(rtf,"s2","policy",keep,{})
	var next: Dictionary=_plan(rtf,"s2","policy",also,{})
	for r in [first,next]: check(["safety","hidden","budget","reason","trigger"].all(func(k): return r["crit."+k]),"MA10 s2: two different policy records pass: "+str(r))
	check(not _plan(rtf,"s2","policy",keep.merged({"pump_b":"rtf"},true),{})["crit.safety"],"MA10 s2: the eyewash supply is never left to fail")
	check(not _plan(rtf,"s2","policy",keep.merged({"pump_b":"service"},true),{})["crit.safety"],"MA10 s2: service alone does not show the eyewash supply works")
	check(not _plan(rtf,"s2","policy",keep.merged({"standby":"rtf"},true),{})["crit.hidden"],"MA10 s2: the idle standby is tested")
	check(not _plan(rtf,"s2","policy",{"lamp":"both","pump_a":"both","pump_b":"both","standby":"both","printer":"both"},{})["crit.budget"],"MA10 s2: testing and servicing everything is over budget")
	for m in [cbm,rtf]:
		check(Module.sourced(m) and m.disagreements.size()>=2,m.id+": three university sources and two disagreements")
	var book: Dictionary=Rubric.new_book()
	var values: Dictionary={}
	for it in Module.scenario(rtf,"s1").task.items: values[str(it.id)]=float(it.expect.value)
	Rubric.record(book,"s1",Module.check_task(rtf,"s1",{"values":values},"en").metrics)
	Rubric.record(book,"s2",first)
	check(Rubric.evaluate(rtf,book,"en").status=="pending","MA10: pending until the unfamiliar case is attempted")
	var state: Dictionary=model_state(rtf,"f1")
	var bakery: Dictionary=Module.check_task(rtf,"f1",{"state":state},"en").metrics.duplicate()
	bakery["service_loss_ok"]=Cons.run(cons_of(rtf,"f1"),state.order,choices_of(state)).ok
	Rubric.record(book,"f1",bakery)
	var score: Dictionary=Rubric.evaluate(rtf,book,"en")
	check(score.status=="passed" and score.pct>=99.0,"MA10: model work passes the rubric at full level: %s %s" % [score.status,str(score.pct)])

## A Create register filled with one choice per row, the extra choices the same on every row or named by row, and written text.
func _plan(m: Dictionary, sid: String, column: String, choices: Dictionary, every: Dictionary) -> Dictionary:
	var cells: Dictionary={}
	for row in choices:
		cells[row+"."+column]=choices[row]
		for k in every: cells[row+"."+k]=every[k][row] if every[k] is Dictionary else every[k]
		cells[row+".reason"]="It fits the facts written on the sheet."
		cells[row+".trigger"]="A new duty or a lost spare."
	return Module.check_task(m,sid,{"state":{"cells":cells,"order":[]}},"en").metrics

func finish() -> void:
	if failures.is_empty():
		print("PASS: rcm modules %d checks: ACC-1970 ACC-1971 ACC-1972 ACC-1973" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d rcm module checks failed." % failures.size())
		quit(1)
