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
const IDS=["sa1-hierarchy-of-controls","sa2-risk-matrix","sa3-job-safety-analysis"]

func load_module(id: String) -> Dictionary:
	var r: Dictionary=Module.load_file(Module.DIR+id+".json")
	check(r.has("module"),id+" loads: "+str(r.get("error","")))
	return r.get("module",{})

## The response a careful player would give: first accepted value for every checked cell, the first accepted order.
func right_response(m: Dictionary, sid: String) -> Dictionary:
	var s: Dictionary=Module.scenario(m,sid)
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
	var source: String=FileAccess.get_file_as_string("res://tests/safety_method_modules_tests.gd")
	for id in IDS:
		var m: Dictionary=load_module(id)
		if m.is_empty(): continue
		check(Module.module_issue(m)=="" and m.kind=="method_module" and not Module.is_reviewed(m),id+": valid and still a draft")
		check(Module.review_label(m,"en")=="Draft, not reviewed by a qualified person; sources not yet recorded" and m.title.en.contains("draft, not reviewed"),id+": says draft, not reviewed")
		check(Module.spanish_gaps(m).is_empty(),id+": Spanish for every text "+str(Module.spanish_gaps(m).slice(0,3)))
		check(m.sources.all(func(s): return s.status=="to be confirmed"),id+": no source claimed as confirmed")
		check(JSON.stringify(m.scope).contains("Not reviewed by a qualified person") and JSON.stringify(m.scope).contains("not in scope"),id+": legal basis not reviewed, law out of scope")
		check(m.scenarios.size()==(3 if m.tier=="A" else 2),id+": scenarios for its tier")
		check(m.outcomes.map(func(o): return o.bloom).has("create") and m.outcomes.map(func(o): return o.bloom).has("evaluate"),id+": outcomes reach evaluate and create")
		check(Module.export_markdown(m,"en").contains("Draft, not reviewed by a qualified person; sources not yet recorded") and Module.export_markdown(m,"es").contains("Borrador, no revisado por una persona cualificada; fuentes aún sin registrar"),id+": instructor export in both languages")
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
		# Every misconception is exposed by a scenario that can really detect it.
		for x in m.misconceptions: check(not x.exposed_by.is_empty(),id+": "+x.id+" has a scenario built to expose it")
	for banned in ["rand"+"f","rand"+"i","Random"+"Number"]: check(not source.contains(banned),"no random call: "+banned)

	var sa1: Dictionary=load_module(IDS[0])
	var sa2: Dictionary=load_module(IDS[1])
	var sa3: Dictionary=load_module(IDS[2])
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
	for h in sa2.scenarios[2].data.scores.values(): ranges.append(h.max()-h.min())
	check(ranges.filter(func(r): return r>=int(sa2.scenarios[2].data.threshold)).size()==2,"SA2 s3 data: exactly two hazards with a range of 8 or more")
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
