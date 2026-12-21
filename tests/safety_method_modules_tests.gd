extends "res://tests/test_case.gd"
## Wave 1 safety method modules (SA1 hierarchy of controls, SA2 risk matrix, SA3 job safety analysis), ACC-1850 to ACC-1853.
## Each loads through the case builder, is a draft, has Spanish, passes with the right work, exposes its slips, and uses
## numbers that match the live hazard model (hazards.gd, safety_work.gd). No random numbers anywhere.
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Work=preload("res://game/sim/safety_work.gd")
const Model=preload("res://game/sim/simulation.gd")
const Walk=preload("res://tests/module_walk.gd")
const IDS=["sa1-hierarchy-of-controls","sa2-risk-matrix","sa3-job-safety-analysis","sa4-human-performance-learning"]

## Plant hazard rebuild, batch 4: SA27 confined space entry (#502) and SA8 permit to work for hot work (#503).
## Each plan lists the lines included in the register; every other line is left out. `needed` are lines no safe plan may drop.
const PLANS_4={
	"sa27-confined-space":{"sid":"s3","good":[["isolate","tests","vent","standby","siterescue","permit","keepdate"],["isolate","tests","vent","standby","hiredrescue","permit","movedate"]],"needed":["isolate","tests","vent","standby","siterescue","permit"],"weak":["valve","sniff","sharedstandby","call","email"]},
	"sa8-permit-to-work":{"sid":"s4","good":[["move","authorise","watch","decantlater","handover","close"],["clear","authorise","watch","decantbefore","handover","close"]],"needed":["move","authorise","watch","decantlater","handover","close"],"weak":["extinguisher","selfsign","passby","decantbeside","rollover","closeearly"]},
}

func plant_hazards_4() -> void:
	for id in PLANS_4:
		var m: Dictionary=load_module(id)
		if m.is_empty(): continue
		var plan: Dictionary=PLANS_4[id]
		check(Module.module_issue(m)=="" and not Module.is_reviewed(m) and m.title.en.ends_with("(draft, not reviewed)") and m.title.es.ends_with("(borrador, sin revisar)"),id+": valid draft")
		check(Module.sourced(m) and Module.review_label(m,"en")==Walk.label_of(m) and Module.spanish_gaps(m).is_empty() and m.disagreements.size()>=2,id+": sourced, labelled, in Spanish, with disagreements")
		check(JSON.stringify(m.scope.not_covered).contains("Not reviewed by a qualified person") and JSON.stringify(m.scope.not_covered).contains("Not a work procedure"),id+": scope limits")
		check(m.sources.any(func(s): return s.type=="law" and s.jurisdiction.contains("OSHA")) and m.sources.any(func(s): return s.type=="regulator" and s.jurisdiction.contains("New South Wales")),id+": law and regulator for both places")
		var rows: Array=Reg.rows(Module.register_spec(m,plan.sid)).map(func(r): return str(r.id))
		var make=func(included: Array) -> Dictionary:
			var cells: Dictionary={}
			for row in rows:
				cells[row+".use"]="in" if row in included else "out"
				cells[row+".reason"]="The named supervisor checks this and stops the work if it is missing."
			return {"state":{"cells":cells,"order":rows}}
		var met=func(included: Array) -> bool:
			var metrics: Dictionary=Module.check_task(m,plan.sid,make.call(included),"en").metrics
			var keys: Array=metrics.keys().filter(func(k): return k.begins_with("crit."))
			return not keys.is_empty() and keys.all(func(k): return metrics[k])
		check(met.call(plan.good[0]) and met.call(plan.good[1]),id+": both safe plans meet every criterion")
		check(rows.filter(func(r): return (r in plan.good[0])!=(r in plan.good[1])).size()>=2,id+": the two plans are different choices")
		for row in plan.needed:
			var base: Array=plan.good[0] if row in plan.good[0] else plan.good[1]
			check(not met.call(base.filter(func(r): return r!=row)),id+": no accepted plan drops "+row)
		for row in plan.weak: check(not met.call(plan.good[0]+[row]),id+": a weak substitute is refused: "+row)
		var all: Dictionary={}
		for s in m.scenarios+[m.follow_up_case]:
			var sid: String=str(s.id)
			all[sid]=make.call(plan.good[0]) if sid==plan.sid else right_response(m,sid)
			check(Module.check_task(m,sid,all[sid],"es").items.all(func(i): return i.ok),id+"/"+sid+": the answer key is accepted")
		var done: Dictionary=Rubric.evaluate(m,play(m,all),"en")
		check(done.status=="passed" and done.pct>=99.0 and Rubric.misconceptions(m,play(m,all),"en").is_empty(),id+": right work passes: "+str(done.status)+" "+str(done.pct))
		var unsafe: Dictionary=all.duplicate()
		unsafe[plan.sid]=make.call(plan.good[0]+[plan.weak[0]])
		check(Rubric.evaluate(m,play(m,unsafe),"en").status=="not_passed",id+": the unsafe plan fails")
		unsafe=all.duplicate()
		unsafe.s1={"choice":m.scenarios[0].task.options.filter(func(o): return int(o.level)==0)[0].id}
		check(Rubric.evaluate(m,play(m,unsafe),"en").status=="not_passed",id+": the deadline shortcut does not pass")
		check(Module.export_markdown(m,"es").contains(Module.review_label(m,"es")),id+": instructor export")
	# Printed limits, as printed. 29 CFR 1910.146(b): 19.5 and 23.5 percent oxygen, 10 percent LFL; SafeWork NSW Confined
	# spaces code: 5 per cent and 10 per cent LEL. 29 CFR 1910.252(a)(2): 35 feet (10.7 m), a half hour. Western Sydney
	# University Hot Works page: 30 minutes, then a further 60. Readings and layout are made up; there is no published calculation.
	var confined: Dictionary=load_module("sa27-confined-space")
	var printed: String=JSON.stringify(Module.scenario(confined,"s2").sheet)
	for figure in ["19.5%","23.5%","10% of its lower flammable limit","5% of its lower explosive limit"]: check(printed.contains(figure),"SA27 prints "+figure)
	var slip: Dictionary=Module.check_task(confined,"s2",{"values":{"osha":2,"nsw":2,"out":1}},"en")
	check(slip.metrics["ok.osha"] and slip.metrics["ok.out"] and slip.metrics["misconception.one_limit_everywhere"],"SA27: the 10 percent figure used for New South Wales is named")
	var hot: Dictionary=load_module("sa8-permit-to-work")
	printed=JSON.stringify(Module.scenario(hot,"s2").sheet)
	for figure in ["35 feet (10.7 m)","half hour","30 minutes","further 60"]: check(printed.contains(figure),"SA8 prints "+figure)
	slip=Module.check_task(hot,"s2",{"values":{"near":4,"shift":4.7,"after":0,"wsu":90}},"en")
	check(slip.metrics["ok.near"] and slip.metrics["ok.shift"] and slip.metrics["ok.wsu"] and slip.metrics["misconception.out_when_arc_stops"],"SA8: ending the watch with the arc is named")
	var clash: Dictionary=right_response(hot,"s3")
	clash.state.cells["decant.verdict"]="free"
	check(Rubric.misconceptions(hot,play(hot,{"s3":clash}),"en").any(func(x): return x.id=="one_permit_at_a_time"),"SA8: missing the clash is named")

func load_module(id: String) -> Dictionary:
	var r: Dictionary=Module.load_file(Module.DIR+id+".json")
	check(r.has("module"),id+" loads: "+str(r.get("error","")))
	return r.get("module",{})

## Two different safe plans for each module's Create task, and one unsafe plan that must fail on the fatal hazard.
const PLANS={
	"sa1-hierarchy-of-controls":{"sid":"s4","column":"control","text":["check","reason"],"good":[{"crossing":"engineer","lifting":"engineer","noise":"engineer","wet":"admin"},{"crossing":"eliminate","lifting":"admin","noise":"engineer","wet":"engineer"}],"unsafe":{"crossing":"admin","lifting":"engineer","noise":"engineer","wet":"engineer"}},
	"sa2-risk-matrix":{"sid":"s4","column":"control","text":["evidence"],"score":{"mixer.sev":5,"dock.sev":5,"fumes.sev":3,"cuts.sev":2,"mixer.lik":2,"dock.lik":3,"fumes.lik":3,"cuts.lik":4},"good":[{"mixer":"engineer","dock":"engineer","fumes":"eliminate","cuts":"engineer"},{"mixer":"eliminate","dock":"engineer","fumes":"admin","cuts":"engineer"}],"unsafe":{"mixer":"admin","dock":"engineer","fumes":"eliminate","cuts":"engineer"}},
	"sa4-human-performance-learning":{"sid":"a1","column":"action","text":["proof","owner"],"good":[{"alarm":"fix","cabin":"remove","board":"indicator","cut":"assess"},{"alarm":"fix","cabin":"close","board":"indicator","cut":"assess"}],"unsafe":{"alarm":"remind","cabin":"remove","board":"indicator","cut":"assess"}},
	"sa3-job-safety-analysis":{"sid":"s4","column":"control","text":["step","check"],"good":[{"meet":"separate","lift":"trolley","stack":"trolley"},{"meet":"retime","lift":"deliver","stack":"rule"}],"unsafe":{"meet":"rule","lift":"trolley","stack":"trolley"}},
}

func plan_response(m: Dictionary, id: String, controls: Dictionary) -> Dictionary:
	var plan: Dictionary=PLANS[id]
	var cells: Dictionary={}
	for k in plan.get("score",{}): cells[k]=plan.score[k]
	for row in controls:
		cells[row+"."+plan.column]=controls[row]
		for column in plan.text: cells[row+"."+column]="The supervisor checks this at each shift start and stops the work if it is missing."
	return {"state":{"cells":cells,"order":Reg.rows(Module.register_spec(m,plan.sid)).map(func(r): return str(r.id))}}

## The response a careful player would give: first accepted value for every checked cell, the first accepted order.
func right_response(m: Dictionary, sid: String) -> Dictionary:
	var s: Dictionary=Module.scenario(m,sid)
	if s.task.has("criteria"): return plan_response(m,str(m.id),PLANS[str(m.id)].good[0])
	if s.task.type=="decision":
		var best: Array=s.task.options.duplicate()
		best.sort_custom(func(a,b): return int(a.level)>int(b.level))
		return {"choice":best[0].id}
	if s.task.type!="register":
		var values: Dictionary={}
		for item in s.task.items: values[item.id]=Module.expected_value(item)
		return {"values":values}
	var spec: Dictionary=Module.register_spec(m,sid)
	var cells: Dictionary={}
	for r in Reg.rows(spec):
		for c in Reg.columns(spec):
			if not Reg.editable(c) or str(c.kind)=="text": continue
			var k: String=Reg.key(str(r.id),str(c.id))
			var rule: Dictionary=spec.answer.cells.get(k,{})
			cells[k]=rule.accept[0] if not rule.is_empty() else 3
	var state: Dictionary={"cells":cells,"order":[]}
	state.order=Reg.sorted_order(spec,state) if not spec.get("rank",{}).is_empty() else Reg.rows(spec).map(func(r): return str(r.id))
	return {"state":state}

func play(m: Dictionary, responses: Dictionary) -> Dictionary:
	var book: Dictionary=Rubric.new_book()
	var minute: int=1
	for sid in responses:
		var r: Dictionary=Module.check_task(m,sid,responses[sid],"en")
		check(Rubric.record(book,sid,r.metrics,minute)=="","recorded "+sid)
		minute+=5
	return book

func run() -> void:
	plant_hazards_4()
	var source: String=FileAccess.get_file_as_string("res://tests/safety_method_modules_tests.gd")
	for id in IDS:
		var m: Dictionary=load_module(id)
		if m.is_empty(): continue
		check(Module.module_issue(m)=="" and m.kind=="method_module" and not Module.is_reviewed(m),id+": valid and still a draft")
		check(Module.review_label(m,"en")==Walk.label_of(m) and m.title.en.contains("draft, not reviewed"),id+": says draft, not reviewed")
		check(Module.spanish_gaps(m).is_empty(),id+": Spanish for every text "+str(Module.spanish_gaps(m).slice(0,3)))
		check(Module.sourced(m) and m.sources.all(func(s): return s.status=="confirmed" and str(s.url).begins_with("https://") and s.checked=="2026-12-21") and m.disagreements.size()>=2,id+": three or more recorded sources and where they disagree")
		check(id.begins_with("sa4") or (JSON.stringify(m.scope).contains("Not reviewed by a qualified person") and JSON.stringify(m.scope).contains("not in scope")),id+": legal basis not reviewed, law out of scope")
		check(m.scenarios.size()>=(3 if m.tier=="A" else 2 if m.tier=="B" else 1),id+": scenarios for its tier")
		check(m.outcomes.map(func(o): return o.bloom).has("create") and m.outcomes.map(func(o): return o.bloom).has("evaluate"),id+": outcomes reach evaluate and create")
		check(Module.export_markdown(m,"en").contains(Walk.label_of(m)) and Module.export_markdown(m,"es").contains(Module.review_label(m,"es")),id+": instructor export in both languages")
		# The right work passes, and each scenario's answer key is accepted by its own checker.
		var all: Dictionary={}
		for s in m.scenarios+[m.follow_up_case]: all[str(s.id)]=right_response(m,str(s.id))
		for sid in all:
			var r: Dictionary=Module.check_task(m,sid,all[sid],"en")
			check(r.items.all(func(i): return i.ok) and r.metrics.get("complete",false),id+"/"+sid+": the answer key is accepted ("+str(r.items.filter(func(i): return not i.ok))+")")
		var done: Dictionary=Rubric.evaluate(m,play(m,all),"en")
		check(done.status=="passed" and done.pct>=99.0,id+": right work passes the rubric: "+str(done.status)+" "+str(done.pct))
		check(Rubric.misconceptions(m,play(m,all),"en").is_empty(),id+": right work shows no misconception")
		# Nothing attempted is pending, never a made-up score.
		check(Rubric.evaluate(m,Rubric.new_book(),"en").status=="pending",id+": no evidence is pending")
		# The Create task: two different plans pass; leaving a fatal hazard to rules or protective equipment does not.
		if PLANS.has(id):
			var plan: Dictionary=PLANS[id]
			check(plan.good[0]!=plan.good[1],id+": the two safe plans really differ")
			for controls in plan.good:
				var metrics: Dictionary=Module.check_task(m,plan.sid,plan_response(m,id,controls),"en").metrics
				check(metrics.keys().filter(func(k): return k.begins_with("crit.")).all(func(k): return metrics[k]),id+": a safe, affordable plan passes every criterion "+str(metrics))
			all[plan.sid]=plan_response(m,id,plan.unsafe)
			var failed: Dictionary=Module.check_task(m,plan.sid,all[plan.sid],"en").metrics
			var unsafe: Dictionary=Rubric.evaluate(m,play(m,all),"en")
			check(not failed["crit.fatal"] and unsafe.status=="not_passed",id+": the unsafe plan fails and cannot be made up elsewhere: "+str(unsafe.status))
			check(id.begins_with("sa2") or not Rubric.misconceptions(m,play(m,all),"en").is_empty(),id+": the unsafe plan is named in the debrief")
		# Every misconception is exposed by a scenario that can really detect it.
		for x in m.misconceptions: check(not x.exposed_by.is_empty(),id+": "+x.id+" has a scenario built to expose it")
	for banned in ["rand"+"f","rand"+"i","Random"+"Number"]: check(not source.contains(banned),"no random call: "+banned)

	var sa1: Dictionary=load_module(IDS[0])
	var sa2: Dictionary=load_module(IDS[1])
	var sa3: Dictionary=load_module(IDS[2])
	# SA4 (HP10): the published worked case is the CSB report on Texas City (15 deaths, 180 injuries, 39 consecutive days, as printed).
	var sa4: Dictionary=load_module(IDS[3])
	var report: Dictionary=Module.scenario(sa4,"r1")
	check(report.brief.en.contains("15 people") and report.brief.en.contains("180") and JSON.stringify(report.sheet).contains("39 consecutive days"),"SA4: the report's printed figures")
	var traced: Dictionary=right_response(sa4,"r1")
	traced.state.cells["f_board.failure"]="fatigue"
	check(Rubric.misconceptions(sa4,play(sa4,{"r1":traced}),"en").any(func(x): return x.id=="frontline_cause"),"SA4: a finding traced to the wrong failure is named")
	# SA1: the module's numbers are the hazard model's own.
	var g: Dictionary=Hazards.KINDS.guarding.controls
	check(int(g.interlock.reduction)==85 and int(g.guard_check.reduction)==35 and int(g.interlock.cost)==1500,"SA1 s1 uses the sim's guarding controls")
	check(Hazards.residual({"kind":"guarding","controls":["interlock"]})==15 and Hazards.residual({"kind":"guarding","controls":["guard_check"]})==65,"SA1 s1 residuals equal hazards.residual")
	check(Hazards.residual({"kind":"noise","controls":["enclosure","quiet_rota"]})==28 and int(Hazards.KINDS.noise.controls.enclosure.cost)==2200,"SA1 s2 combined residual 28 equals hazards.residual (controls multiply)")
	check(Hazards.residual({"kind":"dust","controls":["extraction","wet_method"]})==18,"SA1 follow-up combined residual 18 equals hazards.residual")
	check(4*Hazards.residual({"kind":"guarding","controls":["interlock"]})*480/100==288 and 3*40*2400/100==2880 and 5*18*1440/100==1296,"SA1 exposure index arithmetic matches the sim's dose formula")
	# Wrong answers get their own explanation and are named.
	var slip: Dictionary=Module.check_task(sa1,"s2",{"values":{"residual_both":10}},"en")
	check(slip.metrics["misconception.reductions_add"] and slip.items[0].explain.contains("40% x 70% = 28%"),"SA1: adding percentages is named")
	slip=Module.check_task(sa1,"s1",{"values":{"exposure_check":288}},"en")
	check(slip.metrics["misconception.admin_as_good_as_design"],"SA1: a check scored like a guard is named")
	var ppe: Dictionary=right_response(sa1,"s3")
	ppe.state.cells["defenders.level"]=1
	slip=Module.check_task(sa1,"s3",ppe,"en")
	check(not slip.metrics["ok.defenders.level"] and slip.items.any(func(i): return i.explain.begins_with("PPE is level 5, not first")),"SA1: PPE first is explained")
	check(Rubric.misconceptions(sa1,play(sa1,{"s3":ppe}),"en").any(func(x): return x.id=="ppe_first"),"SA1: PPE first shows in the debrief")
	# A person who only ranks (no levels) gets 'consistent' but not credit for the method.
	check(Module.check_task(sa1,"s3",{"state":{"cells":{},"order":["eliminate","substitute","extraction","enclosure","rota","defenders"]}},"en").metrics.complete==false,"SA1: an unfilled register is not complete")
	# Real consequence: the game model ranks the same controls and the chosen one cuts exposure.
	var game=Model.new()
	game.start_business(1)
	Hazards.add_area(game,0,"guarding",4)
	var area: Dictionary=game.s.hazards.areas[0]
	var ranked: Array=Work.rank_controls(game,int(area.id))
	check(ranked[0].control=="interlock" and ranked[0].type=="design" and ranked[0].remaining==15 and ranked[1].remaining==65,"SA1: the sim's own ranking puts the design control first (remaining 15 vs 65)")
	game.s.cash=5000.0
	check(Hazards.apply_control(game,int(area.id),"interlock").contains("Remaining exposure 15%") and Hazards.residual(area)==15,"SA1: applying the control in the sim leaves 15%")

	# SA2: worked statistics, and where raters disagree.
	var spread: Dictionary=Module.check_task(sa2,"s3",{"values":{"mean_h2":13.33,"range_h2":16,"sd_h2":8.33,"count_discuss":2}},"en")
	check(spread.items.all(func(i): return i.ok),"SA2 s3 worked spread: mean 13.33, range 16, sd 8.33, two to discuss")
	var ranges: Array=[]
	for h in Module.scenario(sa2,"s3").data.scores.values(): ranges.append(h.max()-h.min())
	check(ranges.filter(func(r): return r>=int(Module.scenario(sa2,"s3").data.threshold)).size()==2,"SA2 s3 data: exactly two hazards with a range of 8 or more")
	slip=Module.check_task(sa2,"s3",{"values":{"range_h2":0}},"en")
	check(slip.metrics["misconception.average_hides_disagreement"],"SA2: trusting the mean is named")
	slip=Module.check_task(sa2,"s1",{"values":{"first_severity":1}},"en")
	check(slip.metrics["misconception.one_number"],"SA2: equal scores treated as equal risks is named")
	var stored: Dictionary=right_response(sa2,"s2")
	stored.state.cells["stored.lik"]=1
	check(Rubric.misconceptions(sa2,play(sa2,{"s2":stored}),"en").any(func(x): return x.id=="no_events_no_risk"),"SA2: no events means low likelihood shows in the debrief")
	# Real consequence: the top-ranked hazard's control cuts exposure in the model.
	var game2=Model.new()
	game2.start_business(1)
	Hazards.add_area(game2,0,"guarding",4)
	Hazards.add_area(game2,0,"noise",3)
	game2.s.cash=9000.0
	var top: Dictionary=game2.s.hazards.areas[0]
	Hazards.apply_control(game2,int(top.id),"interlock")
	check(Hazards.residual(game2.s.hazards.areas[0])==15 and Hazards.residual(game2.s.hazards.areas[1])==100,"SA2: acting on the top-ranked hazard lowers its exposure; the unranked one is unchanged")

	# SA2 published case (Krisper 2021, III, problem U): scores 6 and 4 and the plane's 200 litres a year are the printed figures.
	var leaks: Dictionary=Module.check_task(sa2,"k1",{"values":{"car_score":6,"plane_score":4,"car_litres":26,"plane_litres":200,"first_leak":200}},"en")
	check(leaks.items.all(func(i): return i.ok),"SA2 published leaks: the matrix says 6 and 4, the litres say 26 and 200")
	check(Module.check_task(sa2,"k1",{"values":{"first_leak":26}},"en").metrics["misconception.trusts_score"],"SA2: trusting the higher score is named")
	# SA1 and SA3 published case (OSHA 3071, grinding iron castings: 15-pound casting, 20 to 30 an hour; it has no calculation).
	check(sa1.scenarios[1].brief.en.contains("15-pound") and sa1.scenarios[1].brief.en.contains("20 to 30") and sa3.scenarios[1].brief.en.contains("20 to 30"),"the OSHA case states its printed figures")
	check(not Module.check_task(sa1,"o1",{"state":{"cells":{"train.level":3},"order":[]}},"en").metrics["ok.train.level"],"SA1: training scored as engineering is wrong")

	# SA3: the missed step, and the step the procedure left out.
	var jsa: Dictionary=right_response(sa3,"s1")
	jsa.state.cells["release.hazard"]="none"
	slip=Module.check_task(sa3,"s1",jsa,"en")
	check(not slip.metrics["ok.release.hazard"] and slip.items.any(func(i): return i.explain.contains("ram drops")),"SA3: a missed release step shows the incident it would cause")
	check(Rubric.misconceptions(sa3,play(sa3,{"s1":jsa}),"en").any(func(x): return x.id=="steps_too_broad"),"SA3: the missed step is named in the debrief")
	var hidden: Dictionary=right_response(sa3,"s2")
	hidden.state.cells["hidden.hazard"]="none"
	check(Rubric.misconceptions(sa3,play(sa3,{"s2":hidden}),"en").any(func(x): return x.id=="paper_jsa"),"SA3: copying the written procedure is named")
	hidden=right_response(sa3,"s2")
	hidden.state.cells["refill.level"]=5
	check(Rubric.misconceptions(sa3,play(sa3,{"s2":hidden}),"en").any(func(x): return x.id=="ppe_only"),"SA3: PPE-only controls are named")
	# Real consequence: the stored-energy hazard injures through the sim's exposure when no control is fitted.
	var game3=Model.new()
	game3.start_business(1)
	Hazards.add_area(game3,0,"stored_energy",5)
	var energy: Dictionary=game3.s.hazards.areas[0]
	check(Hazards.residual(energy)==100 and Work.rank_controls(game3,int(energy.id))[0].required,"SA3: an isolated step is required in the sim; unfitted, exposure stays at 100%")
	game3.s.cash=5000.0
	Hazards.apply_control(game3,int(energy.id),"isolation")
	check(Hazards.residual(energy)==25,"SA3: fitting isolation leaves 25% in the sim")
	# Tier A modules say the session is 90 to 180 minutes; tier B is a one-page guide.
	check(int(sa1.instructor.session_minutes)>=90 and int(sa2.instructor.session_minutes)>=90 and int(sa3.instructor.session_minutes)<=90,"session lengths follow the tier")
	if failures.is_empty():
		print("PASS: safety method modules %d checks: ACC-1850 ACC-1851 ACC-1852 ACC-1853" % checks)
		quit(0)
	else:
		print("FAIL: safety method modules %d of %d checks failed" % [failures.size(),checks])
		quit(1)
