extends "res://tests/test_case.gd"
## Case builder (ACC-1703): a method module is data. It loads, is checked against the college-level standard's shape, marks the
## player's work into evidence, never claims a review that did not happen, and exports an instructor pack in two languages.
const Module=preload("res://game/sim/method_module.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Walk=preload("res://tests/module_walk.gd")

func issue_of(m: Dictionary, edit: Callable) -> String:
	var copy: Dictionary=m.duplicate(true)
	edit.call(copy)
	return Module.module_issue(copy)

## What the playtest of 24 December 2026 asked of every module's data.
func screen_rules(m: Dictionary) -> void:
	check(issue_of(m,func(x): x.rubric.outcomes[0].levels[0].name={"en":"Strong","es":"Fuerte"}).contains("must be called Not yet"),"ACC-5724: every rubric uses the one scale of three words")
	check(issue_of(m,func(x): x.scenarios[0].tables=[{"title":{"en":"A","es":"A"},"columns":["one","two"],"rows":[["only one"]]}]).contains("as many cells"),"ACC-5725: a table with a missing cell is refused")
	for id in Module.list():
		var shipped: Dictionary=Module.load_file(Module.DIR+id+".json").module
		for s in shipped.scenarios+[shipped.follow_up_case]:
			if str(s.task.type)!="decision": continue
			var top: int=s.task.options.map(func(o): return int(o.level)).max()
			var length:=func(best: bool) -> int: return s.task.options.filter(func(o): return (int(o.level)==top)==best).map(func(o): return o.label.en.length()).max()
			check(length.call(true)<=1.45*length.call(false),"ACC-5726: %s %s: the right answer is not far longer than every other" % [id,s.id])
		if id.begins_with("us") or id.begins_with("lr"): check(Module.law_label(shipped).contains("again by 2027") and Module.law_label(shipped).contains("nobody is named yet"),"ACC-5728: a lesson on law says when to read the law again, and that nobody owns it yet: "+id)
	var sa1: Dictionary=Module.load_file(Module.DIR+"sa1-hierarchy-of-controls.json").module
	check(sa1.scenarios[0].task.type=="decision" and sa1.scenarios[0].task.options.any(func(o): return o.label.en.begins_with("Stop the press") and int(o.level)==2),"ACC-5729: stopping the press is asked before any price")
	var qu9: Dictionary=Module.load_file(Module.DIR+"qu9-pareto-fishbone-scatter.json").module
	var state: Dictionary={"cells":{},"order":[]}
	var rows: Array=qu9.registers.faults.rows
	for i in 2:
		Module.Reg.set_cell(qu9.registers.faults,state,str(rows[i].id),"go","now")
		Module.Reg.only_here(qu9.registers.faults,state,str(rows[i].id),"go")
	check(state.cells.keys()==[str(rows[1].id)+".go"],"ACC-5730: only one row can start: "+str(state.cells))

func run() -> void:
	check(Module.list().has("framework-example"),"modules are found in Training/modules")
	catalogue_ids()
	human_performance()
	us_law_modules()
	no_module_cap()
	detector_names()
	no_college_claim("res://Training")
	for id in Module.list(): # a module no other suite names must still open in the player
		var any: Dictionary=Module.load_file(Module.DIR+id+".json")
		check(any.has("module"),"%s loads: %s" % [id,any.get("error","")])
		if any.has("module"): check(Module.spanish_gaps(any.module).is_empty(),"%s: Spanish for every text %s" % [id,Module.spanish_gaps(any.module)])
		if any.has("module"): check(Module.without_sheet(any.module).is_empty(),"%s: each scenario with data needs a sheet with units in both languages. Without one: %s" % [id,Module.without_sheet(any.module)])
	var loaded: Dictionary=Module.load_file(Module.DIR+"framework-example.json")
	check(loaded.has("module"),"the framework example loads: "+str(loaded.get("error","")))
	var m: Dictionary=loaded.module
	check(m.kind=="framework_example" and m.method_id=="none" and m.title.en.begins_with("FRAMEWORK EXAMPLE"),"the example says it is a framework example, not a method module")
	check(Module.load_file("res://Training/modules/missing.json").has("error") and Module.parse("[1]").has("error") and Module.parse("{").has("error"),"missing or malformed files give an error, not a crash")

	var bare: Dictionary=m.duplicate(true)
	bare.scenarios[0].erase("sheet")
	bare.scenarios[0].task.items[0].label="MTBF (hours)"
	check(Module.spanish_gaps(bare)==["/scenarios/0/task/items/0/label"],"a label in English only is a Spanish gap: "+str(Module.spanish_gaps(bare)))
	bare.follow_up_case.data={"hours":[1]}
	bare.follow_up_case.sheet=[]
	check(Module.without_sheet(m).is_empty() and Module.without_sheet(bare)==[str(m.scenarios[0].id),str(m.follow_up_case.id)],"a scenario with data and no sheet, or an empty one, is reported: "+str(Module.without_sheet(bare)))

	# The label is never "reviewed" without a reviewer and a date.
	check(Module.review_label(m,"en")=="Draft, not reviewed by a qualified person; sources not yet recorded" and Module.review_label(m,"es")=="Borrador, no revisado por una persona cualificada; fuentes aún sin registrar" and not Module.is_reviewed(m),"a draft says draft, not reviewed")
	# #1245 ACC-2605: "Research-based" only once three university or institute sources are confirmed and recorded.
	var sourced: Dictionary=m.duplicate(true)
	sourced.sources=[]
	for n in 3: sourced.sources.append({"cite":"Source %d" % n,"status":"confirmed","type":"university","url":"https://example.edu/%d" % n,"jurisdiction":"England","checked":"2026-12-17"})
	check(Module.review_label(sourced,"en")=="Research-based, not reviewed by a qualified person" and Module.review_label(sourced,"es")=="Basado en investigación, no revisado por una persona cualificada","#1245 ACC-2605 three recorded sources earn the tier 2 policy label")
	var short: Dictionary=sourced.duplicate(true)
	short.sources[2].status="to be confirmed"
	check(not Module.review_label(short,"en").contains("Research-based") and not Module.review_label(short,"es").contains("investigación"),"#1245 ACC-2605 a source still to be confirmed does not count")
	short=sourced.duplicate(true)
	short.sources.pop_back()
	check(not Module.review_label(short,"en").contains("Research-based"),"#1245 ACC-2605 two recorded sources are not enough")
	check(issue_of(m,func(x): x.review.state="reviewed").contains("named reviewer"),"claiming a review with no reviewer is refused")
	check(issue_of(m,func(x): x.review={"state":"draft","reviewer":"A. Person","date":""}).contains("draft names no reviewer"),"a draft that names a reviewer is refused")
	var reviewed: Dictionary=m.duplicate(true)
	reviewed.review={"state":"reviewed","reviewer":"Test Reviewer","date":"2026-01-01"}
	check(Module.module_issue(reviewed)=="" and Module.review_label(reviewed,"en")=="Reviewed by: Test Reviewer, 2026-01-01","a named, dated review shows its name and date")

	# The standard's shape.
	check(issue_of(m,func(x): x.outcomes[0].bloom="recall").contains("not recall"),"outcomes must be above recall")
	check(issue_of(m,func(x): x.sources=[]).contains("sources"),"sources are required")
	check(issue_of(m,func(x): x.sources[0].status="maybe").contains("sources"),"a source is confirmed or to be confirmed")
	check(issue_of(m,func(x): x.scope.not_covered=[]).contains("scope"),"scope must say what is not covered")
	check(issue_of(m,func(x):
		x.tier="A"
		x.scenarios.pop_back()).contains("at least 3"),"tier A needs three scenarios")
	check(issue_of(m,func(x): x.scenarios[0].imperfect="").contains("imperfect"),"every scenario names its imperfect data")
	check(issue_of(m,func(x): x.scenarios[2].difficulty=1).contains("rise"),"difficulty must rise")
	check(issue_of(m,func(x): x.erase("follow_up_case")).contains("unique id"),"the unfamiliar follow-up case is required")
	check(issue_of(m,func(x): x.follow_up_case.follow_up=false).contains("follow_up true"),"the follow-up case is flagged as such")
	check(not issue_of(m,func(x): x.rubric.outcomes[0].levels[1]["when"]={"all":[{"metric":"f1:complete","eq":true}]}).contains("does not exist"),"a level may grade the unfamiliar case by its id")
	check(issue_of(m,func(x): x.rubric.outcomes[0].levels[1]["when"]={"all":[{"metric":"zz:complete","eq":true}]}).contains("does not exist"),"a level may not name an unknown case")
	check(issue_of(m,func(x): x.scenarios[2].task.register="nope").contains("register the module does not define"),"a register task must name a defined register")
	check(issue_of(m,func(x): x.scenarios[0].task.type="quiz").contains("task type"),"task types are register, calculation, chart or decision")
	check(issue_of(m,func(x): x.scenarios[0].task.items[0].expect={"stat":"eval","args":[]}).contains("expected value"),"an item must have a usable expected value")
	check(issue_of(m,func(x): x.instructor.session_minutes=95).contains("minutes"),"session plan minutes must add up")
	check(issue_of(m,func(x): x.instructor.discussion=[]).contains("discussion"),"discussion questions are required")
	check(issue_of(m,func(x): x.registers.risk.rows=[]).contains("rows"),"an invalid register is reported with the module")
	check(issue_of(m,func(x): x.rubric.outcomes[0].levels=[x.rubric.outcomes[0].levels[0]]).contains("2 levels"),"an invalid rubric is reported with the module")

	# Marking the player's work.
	var r: Dictionary=Module.check_task(m,"s1",{"values":{"mtbf":900}},"en")
	check(r.metrics["ok.mtbf"]==true and r.metrics.items_pct==100.0 and r.metrics.complete and r.items[0].explain.begins_with("Add all the hours"),"ACC-5723: a right answer gives its reason too: evidence says so (expected value computed by the statistics engine)")
	r=Module.check_task(m,"s1",{"values":{"mtbf":300}},"en")
	check(not r.items[0].ok and r.items[0].explain.begins_with("That is the average of the two failed lives") and r.metrics["misconception.average_failed_only"],"a known slip gets its own explanation and misconception tag")
	r=Module.check_task(m,"s1",{"values":{"mtbf":450}},"en")
	check(not r.items[0].ok and r.items[0].explain.begins_with("Add all the hours") and not r.metrics.has("misconception.average_failed_only"),"any other wrong answer gets the general explanation")
	r=Module.check_task(m,"s2",{"values":{"availability":0.5}},"es")
	check(r.items[0].explain.begins_with("El MTTR es 8"),"explanations are in Spanish when asked")
	r=Module.check_task(m,"s1",{"values":{}},"en")
	check(not r.metrics.complete and r.items[0].explain=="Not answered." and r.metrics.items_pct==0.0,"no answer is wrong, not guessed")
	r=Module.check_task(m,"s3",{"state":{"cells":{"crane.sev":4},"order":["crane","press","label"]}},"en")
	check(r.has("register") and r.metrics["ok.crane.sev"]==true and r.metrics.complete==false and r.items.size()==2,"a register task is marked by the register builder")
	var slipped: Dictionary=m.duplicate(true)
	slipped.registers.risk.answer.cells["crane.sev"]["errors"]={"1":{"en":"That is the easy score.","es":"Esa es la puntuación fácil.","misconception":"easy_score"}}
	for given in [[1,true],[1.0,true],[2,false],[4,false]]: # number columns hold floats
		r=Module.check_task(slipped,"s3",{"state":{"cells":{"crane.sev":given[0]},"order":["crane","press","label"]}},"en")
		check(r.metrics.get("misconception.easy_score",false)==given[1],"a register slip names its misconception only for that answer: %s" % str(given[0]))
	# Chart and decision tasks, on a copy.
	var copy: Dictionary=m.duplicate(true)
	copy.scenarios[0].task={"type":"chart","items":[{"id":"bar1","label":"Bar 1","expect":{"value":4},"tolerance":0.5,"why":"Count the first bin."},{"id":"bar2","label":"Bar 2","expect":{"value":7},"tolerance_pct":10,"why":"Count the second bin."}]}
	copy.scenarios[1].task={"type":"decision","options":[{"id":"a","label":"Replace now","level":2,"why":"Cheapest over the life."},{"id":"b","label":"Wait","level":0,"why":"Ignores the failure rate."}]}
	check(Module.module_issue(copy)=="","chart and decision tasks are valid data: "+Module.module_issue(copy))
	r=Module.check_task(copy,"s1",{"values":{"bar1":4.2,"bar2":7.6}},"en")
	check(r.metrics["ok.bar1"] and r.metrics["ok.bar2"] and r.metrics.items_pct==100.0,"a chart's points are checked with tolerance (absolute or percent)")
	r=Module.check_task(copy,"s2",{"choice":"b"},"en")
	check(r.metrics.decision_level==0 and not r.metrics["ok.choice"] and r.items[0].explain=="Ignores the failure rate.","a decision returns its level and the reason")
	check(Module.check_task(copy,"s2",{"choice":"zzz"},"en").metrics.complete==false,"an unknown choice is not an answer")

	free_criteria(m)
	quality_modules()
	people_modules()

	# Instructor export.
	var md: String=Module.export_markdown(m,"en")
	check(md.begins_with("# FRAMEWORK EXAMPLE") and md.contains("**Draft, not reviewed by a qualified person; sources not yet recorded**") and md.contains("Framework example: it shows how"),"export: title, draft label, framework-example note")
	check(md.contains("## Session plan (90 min)") and md.contains("- 15 min:") and md.contains("## Discussion questions") and md.contains("When would a plain average"),"export: session plan and discussion questions")
	check(md.contains("MTBF (hours) = 900 (±1)") and md.contains("MTBF (hours) = 533.333 (±1)") and not md.contains("crane.sev") and not md.contains(" accepts ") and not md.contains("crane > press"),"ACC-5727: export: answer key, from the statistics engine for stat-based items, in the words of the page")
	check(md.contains("unfamiliar follow-up case") and md.contains("Imperfect data") and md.contains("## Misconceptions") and md.contains("## Rubric") and md.contains("(to be confirmed)") or md.contains("to be confirmed"),"export: follow-up case, imperfect data, misconceptions, rubric, source status")
	var md_es: String=Module.export_markdown(m,"es")
	check(md_es.contains("**Borrador, no revisado por una persona cualificada; fuentes aún sin registrar**") and md_es.contains("## Plan de sesión (90 min)") and md_es.contains("## Preguntas para el debate") and md_es.contains("Gravedad") or md_es.contains("Escenarios y clave"),"the Spanish export uses Spanish headings and texts")
	check(not md_es.contains("Draft, not reviewed by a qualified person; sources not yet recorded"),"the Spanish export carries no English label")
	check(Module.spanish_gaps(m).is_empty(),"the example has every text in both languages")
	screen_rules(m)
	var gap: Dictionary=m.duplicate(true)
	gap.scope.covers[0]={"en":"Only English"}
	check(Module.spanish_gaps(gap)==["/scope/covers/0"],"a missing Spanish text is found by path: "+str(Module.spanish_gaps(gap)))

	if failures.is_empty():
		print("PASS: method module %d checks: ACC-1703" % checks)
		quit(0)
	else:
		print("FAIL: method module %d of %d checks failed" % [failures.size(),checks])
		quit(1)

## #971-#974: the human performance modules. Each published case is asserted as printed, the right work passes, two
## different plans pass the Create task and leaving a fatal hazard to rules or reminders does not.
func human_performance() -> void:
	var cases: Dictionary={
		# Hallowell and Spencer 2024, Professional Safety, the model's direct-control examples.
		"hp4-critical-control-verification":{"good":[{"roof":"rail","shredder":"lockout","truck":"barrier"},{"roof":"platform","shredder":"lockout","truck":"gate"}],"unsafe":{"roof":"training","shredder":"lockout","truck":"barrier"},"case":{"lockout.direct":"yes","guard.direct":"yes","fall.direct":"yes","train.direct":"no","sign.direct":"no","rules.direct":"no"}},
		# Hallowell and Spencer 2024, example cases 1 to 3: Capacity, PSIF, Exposure.
		"hp3-precursor-severity":{"good":[{"barrier":"barrier","jam":"lock","wrap":"wrap"},{"barrier":"barrier","jam":"lock","wrap":"trend"}],"unsafe":{"barrier":"brief","jam":"lock","wrap":"wrap"},"case":{"c1.class":"capacity","c2.class":"psif","c3.class":"exposure"}},
		# Reason 2000, BMJ 320:768-770, active failures and latent conditions.
		"hop27-human-performance":{"good":[{"lockout":"kit","reports":"follow","tool":"plan"},{"lockout":"guard","reports":"follow","tool":"plan"}],"unsafe":{"lockout":"retrain","reports":"follow","tool":"plan"},"case":{"slip.kind":"active","violation.kind":"active","pressure.kind":"latent","alarm.kind":"latent"}},
		# Hollnagel, Wears and Braithwaite 2015, Table 1.
		"hp27-safety-ii-resilience":{"good":[{"monitor":"log","anticipate":"stop","respond":"stop","learn":"go"},{"monitor":"log","anticipate":"less","respond":"stop","learn":"log"}],"unsafe":{"monitor":"log","anticipate":"stop","respond":"log","learn":"go"},"case":{"few.view":"one","many.view":"two","liability.view":"one","resource.view":"two"}},
	}
	var walk=load("res://tests/module_walk.gd")
	var Rubric=load("res://game/sim/rubric_engine.gd")
	for id in cases:
		var m: Dictionary=Module.load_file(Module.DIR+id+".json").get("module",{})
		check(not m.is_empty() and Module.sourced(m) and Module.review_label(m,"en")==walk.label_of(m) and not Module.is_reviewed(m) and m.disagreements.size()>=2,id+": loads, three recorded sources, disagreements, not reviewed")
		if m.is_empty(): continue
		check(Module.spanish_gaps(m).is_empty(),id+": Spanish for every text "+str(Module.spanish_gaps(m)))
		var printed: Dictionary=Module.check_task(m,"o1",{"state":{"cells":cases[id].case,"order":[]}},"en").metrics
		check(cases[id].case.keys().all(func(k): return printed["ok."+k]),id+": the published case is marked as printed")
		var responses: Dictionary={}
		for s in m.scenarios+[m.follow_up_case]: responses[str(s.id)]=careful(m,s,cases[id].good[0])
		var good: Dictionary=Rubric.evaluate(m,book_of(m,responses),"en")
		check(good.status=="passed" and is_equal_approx(good.pct,100.0),id+": the right work passes at 100%: "+str(good.status)+" "+str(good.pct))
		check(Rubric.misconceptions(m,book_of(m,responses),"en").is_empty(),id+": right work shows no misconception "+str(Rubric.misconceptions(m,book_of(m,responses),"en")))
		for plan in cases[id].good: check(Rubric.misconceptions(m,book_of(m,{"a1":careful(m,Module.scenario(m,"a1"),plan)}),"en").is_empty(),id+": a sound plan names no misconception")
		var other: Dictionary=Module.check_task(m,"a1",careful(m,Module.scenario(m,"a1"),cases[id].good[1]),"en").metrics
		check(other.keys().filter(func(k): return k.begins_with("crit.")).all(func(k): return other[k]),id+": a second plan passes too")
		check(cases[id].good[0]!=cases[id].good[1],id+": the second plan is a different plan, not the first one in another order")
		responses.a1=careful(m,Module.scenario(m,"a1"),cases[id].unsafe)
		check(Rubric.evaluate(m,book_of(m,responses),"en").status=="not_passed" and not Rubric.misconceptions(m,book_of(m,responses),"en").is_empty(),id+": the unsafe plan fails and is named")
	# HP2: the two counts follow from the shift log the learner reads.
	var shifts: Dictionary=Module.scenario(Module.load_file(Module.DIR+"hp27-safety-ii-resilience.json").module,"s1")
	var minutes:=RegEx.create_from_string("(\\d+) minutes left")
	var log_lines: Array=shifts.sheet.map(func(l): return str(l.en)).filter(func(l): return l.begins_with("Shift "))
	check(log_lines.size()==10 and log_lines.filter(func(l): return "approved" in l).size()==Module.expected_value(shifts.task.items[0]) and log_lines.filter(func(l): return int(minutes.search(l).get_string(1))<30).size()==Module.expected_value(shifts.task.items[1]),"HP2: the log gives 7 approved changes and 3 thin shifts")

## #966, #967, #969: the US law modules. Each published case is marked as printed, the right work passes, two different
## plans pass the Create task and an unlawful one fails.
func us_law_modules() -> void:
	var drive: Dictionary={"pay":"refer","talk":"leave","late":"records","closure":"refer","lead":"legal"}
	var cover: Dictionary={"b1":"ben","b2":"ben","b3":"chi","b4":"chi"}
	var claim: Dictionary={"first":"care","state":"both","details":"private","money":"estimate","return":"limits"}
	var cases: Dictionary={
		# #966: NLRB v. Transportation Management, 462 U.S. 393: a real infraction, common, never disciplined, warnings skipped, supervisor upset.
		"lr35-union-organizing-decision":{"at":"o1","published":{"did_it.points":"not_enough","common.points":"against","nobody.points":"against","warnings.points":"against","upset.points":"against"},
			"plans":[drive,drive.merged({"closure":"facts"},true)],"unsafe":drive.merged({"late":"warn"},true)},
		# #967: scenario o1 is a calculation; the figures 29 CFR 778 prints are asserted below.
		"us9-overtime-pay":{"at":"","published":{},"plans":[cover,cover.merged({"b4":"ana"},true)],"unsafe":cover.merged({"b4":"next"},true)},
		# #969: scenario o1 is a calculation; the California guidebook's figures are asserted below.
		"us11-workers-comp-two-states":{"at":"","published":{},"plans":[claim,claim.merged({"state":"form","return":"modified"},true)],"unsafe":claim.merged({"state":"wait"},true)},
	}
	for id in cases:
		var c: Dictionary=cases[id]
		var m: Dictionary=Module.load_file(Module.DIR+id+".json").get("module",{})
		check(not m.is_empty() and Module.sourced(m) and Module.review_label(m,"en")==Walk.label_of(m) and not Module.is_reviewed(m) and m.disagreements.size()>=2,id+": loads, three recorded sources, disagreements, not reviewed")
		if m.is_empty(): continue
		check(Module.spanish_gaps(m).is_empty(),id+": Spanish for every text "+str(Module.spanish_gaps(m)))
		if c.at!="":
			var printed: Dictionary=Module.check_task(m,c.at,{"state":{"cells":c.published,"order":[]}},"en").metrics
			check(c.published.keys().all(func(k): return printed["ok."+k]),id+": the published case is marked as printed")
		var responses: Dictionary={}
		for s in m.scenarios+[m.follow_up_case]: responses[str(s.id)]=careful(m,s,c.plans[0])
		var good: Dictionary=Rubric.evaluate(m,book_of(m,responses),"en")
		check(good.status=="passed" and is_equal_approx(good.pct,100.0),id+": the right work passes at 100%: "+str(good.status)+" "+str(good.pct))
		check(Rubric.misconceptions(m,book_of(m,responses),"en").is_empty(),id+": right work shows no misconception "+str(Rubric.misconceptions(m,book_of(m,responses),"en")))
		check(c.plans[0]!=c.plans[1],id+": the second plan is a different plan, not the first one in another order")
		var other: Dictionary=Module.check_task(m,"a1",careful(m,Module.scenario(m,"a1"),c.plans[1]),"en").metrics
		check(other.keys().filter(func(k): return k.begins_with("crit.")).all(func(k): return other[k]),id+": a second plan passes too "+str(other))
		responses.a1=careful(m,Module.scenario(m,"a1"),c.unsafe)
		check(Rubric.evaluate(m,book_of(m,responses),"en").status=="not_passed" and not Rubric.misconceptions(m,book_of(m,responses),"en").is_empty(),id+": the unsafe plan fails and is named")
	# A slip is named by the answer that shows it, and by no other.
	var slips: Array=[
		["lr35-union-organizing-decision","s1",{"choice":"note_names"},["intent_excuses"]],["lr35-union-organizing-decision","s1",{"choice":"carry_on"},[]],
		["lr35-union-organizing-decision","s2",{"choice":"verbal_only"},["reason_is_enough"]],["lr35-union-organizing-decision","f1",{"choice":"decide_alone"},["title_decides"]],["lr35-union-organizing-decision","f1",{"choice":"treat_as_worker"},[]],
		["lr35-union-organizing-decision","a1",drive.merged({"late":"warn"},true),["reason_is_enough"]],["lr35-union-organizing-decision","a1",drive.merged({"talk":"ban"},true),["intent_excuses"]],
		["us9-overtime-pay","f1",{"choice":"salary_only"},["salary_means_exempt"]],["us9-overtime-pay","f1",{"choice":"pay_all_overtime"},[]],
		["us9-overtime-pay","a1",cover.merged({"b4":"lead"},true),["job_title_decides"]],["us9-overtime-pay","a1",cover.merged({"b4":"next"},true),["averaging_weeks"]],
		["us11-workers-comp-two-states","s2",{"choice":"one_state"},["other_state_rule"]],["us11-workers-comp-two-states","s2",{"choice":"later"},["time_to_wait"]],
		["us11-workers-comp-two-states","a1",claim.merged({"money":"higher"},true),["other_state_rule"]],["us11-workers-comp-two-states","a1",claim.merged({"state":"wait"},true),["time_to_wait"]],
	]
	for slip in slips:
		var m: Dictionary=Module.load_file(Module.DIR+slip[0]+".json").module
		var response: Dictionary=slip[2] if slip[2].has("choice") else careful(m,Module.scenario(m,"a1"),slip[2])
		var named: Array=Rubric.misconceptions(m,book_of(m,{slip[1]:response}),"en").map(func(x): return x.id)
		check(named==slip[3],"%s %s: %s names %s, got %s" % [slip[0],slip[1],str(slip[2]),str(slip[3]),str(named)])
	# 29 CFR 778.110(a) $588 and (b) $637; 778.113 $1,560 a month is $9 an hour; 778.104 30 and 50 hours owe 10 overtime hours.
	var overtime: Dictionary=Module.load_file(Module.DIR+"us9-overtime-pay.json").module
	var printed_pay: Dictionary=Module.check_task(overtime,"o1",{"values":{"plain":588,"bonus":637,"salary":9,"weeks":10}},"en").metrics
	check(printed_pay.items_pct==100.0,"US9 accepts the figures 29 CFR 778 prints")
	check(Module.check_task(overtime,"o1",{"values":{"bonus":634}},"en").metrics.get("misconception.bonus_outside_rate",false),"US9 names the bonus left out of the rate")
	# California DWC guidebook, chapter 5: $300 gives $200; $367 gives $244.67; $90 of lost wages gives $60. NY WCL 12: seven days.
	var claims: Dictionary=Module.load_file(Module.DIR+"us11-workers-comp-two-states.json").module
	check(Module.check_task(claims,"o1",{"values":{"g300":200,"aide":244.67,"tpd":60,"wait10":7,"wait20":0}},"en").metrics.items_pct==100.0,"US11 accepts the figures the guidebook prints")
	check(Module.check_task(claims,"f1",{"values":{"ny":300}},"en").metrics.get("misconception.minimum_missed",false),"US11 names the missed minimum")

## A careful player's answer to one scenario; `plan` is the choice per row of a Create task.
func careful(m: Dictionary, s: Dictionary, plan: Dictionary) -> Dictionary:
	match str(s.task.type):
		"decision":
			var best: Array=s.task.options.duplicate()
			best.sort_custom(func(a,b): return int(a.level)>int(b.level))
			return {"choice":best[0].id}
		"calculation":
			var values: Dictionary={}
			for item in s.task.items: values[item.id]=Module.expected_value(item)
			return {"values":values}
	var spec: Dictionary=Module.register_spec(m,str(s.id))
	var cells: Dictionary={}
	for r in Reg.rows(spec):
		for c in Reg.columns(spec):
			var key: String=Reg.key(str(r.id),str(c.id))
			var answer: Array=spec.answer.cells.get(key,{}).get("accept",[])
			if str(c.kind)=="text": cells[key]="The shift supervisor checks this every week and records what was found."
			elif not answer.is_empty(): cells[key]=answer[0]
			else: cells[key]=plan[str(r.id)]
	var state: Dictionary={"cells":cells,"order":[]}
	state.order=Reg.rows(spec).map(func(r): return str(r.id)) if spec.get("rank",{}).is_empty() else Reg.sorted_order(spec,state)
	return {"state":state}

func book_of(m: Dictionary, responses: Dictionary) -> Dictionary:
	var Rubric=load("res://game/sim/rubric_engine.gd")
	var book: Dictionary=Rubric.new_book()
	for sid in responses: Rubric.record(book,sid,Module.check_task(m,sid,responses[sid],"en").metrics,1)
	return book

## #976 and later: the people modules. The published case is asserted as printed, right work passes, two different Create
## plans pass and each unsafe or unworkable one is refused and named.
func people_modules() -> void:
	var Rubric=load("res://game/sim/rubric_engine.gd")
	var cases: Dictionary={
		# Schaffer and McQuain, Virginia Tech CS 2104 notes, "K.T. PA Example": the IS and IS NOT facts as printed.
		"hp27-problem-analysis":{"notes":{"fixture":"yes","rev_only":"no","shift":"no","gauge":"no"},
			"printed":["o1",{"rash":"is","illness":"isnot","newplane":"is","oldplane":"isnot","water":"is","land":"isnot","exposed":"is","other":"isnot","some":"is","every":"isnot"},"side"],
			"good":[{"contain.action":"hold","interact.action":"swap","revision.action":"drawing","gauge.action":"master"},{"contain.action":"quar","interact.action":"seat","revision.action":"swap","gauge.action":"master"}],
			"bad":{"contain":{"contain.action":"ship"},"test":{"gauge.action":"retrain"},"hours":{"interact.action":"swap","revision.action":"swap"}}},
		# Härgestam et al. 2013, BMJ Open 3(10) e003525: 319 call-outs, 45 closed loops, 14%. Ryan et al. 2025, WestJEM 26(6): 13 of 21 blood orders, 61.9%.
		"crm1-crew-resource-management":{"figures":["o1",{"received":45.0,"closed_share":14.1,"per_loop":7.1,"blood_closed":61.9}],
			"good":[{"first.who":"lead","query.who":"deputy","crane.who":"sup","brief.who":"lead","first.how":"loop","query.how":"two","crane.how":"two","brief.how":"signed"},{"first.who":"sup","query.who":"lead","crane.who":"deputy","brief.who":"s2","first.how":"signed","query.how":"two","crane.how":"two","brief.how":"loop"}],
			"bad":{"release":{"crane.who":"s2"},"check":{"crane.how":"assume"},"loop":{"brief.how":"once"},"load":{"query.who":"sup"}}},
		# Tucker and Edmondson 2003, California Management Review 45(2): 194 failures, 166 problems, 86%; 93% stopped at the quick fix.
		"hp8-bad-news-up":{"figures":["o1",{"problems":166.0,"problem_share":85.6,"unreported":93.0}],
			"good":[{"first.action":"thank","parts.action":"hold","customer.action":"tell","feedback.action":"named","follow.action":"review"},{"first.action":"facts","parts.action":"split","customer.action":"tell","feedback.action":"board","follow.action":"review"}],
			"bad":{"reporter":{"first.action":"blame"},"contain":{"parts.action":"ship"},"customer":{"customer.action":"silent"},"heard":{"feedback.action":"close"},"cause":{"follow.action":"warn"}}},
		# Bevan and Hamblin 2009, JRSS A 172(1), Table 3: 3 services met the 75% in 8 minutes target in 2000-01 (of 32), 26 in 2004-05 (of 31).
		"hp12-target-gaming":{"figures":["o1",{"more_met":23.0,"share_first":9.4,"share_last":83.9}],
			"good":[{"safety.measure":"open_reports","delivery.measure":"orig","packing.measure":"net_good","press.measure":"demand","safety.guard":"confidential","delivery.guard":"log","packing.guard":"returns","press.guard":"wip"},{"safety.measure":"open_reports","delivery.measure":"both","packing.measure":"net_good","press.measure":"demand","safety.guard":"confidential","delivery.guard":"log","packing.guard":"returns","press.guard":"wip"}],
			"bad":{"measure":{"safety.measure":"count_down"},"guard":{"packing.guard":"none"}}},
	}
	for id in cases:
		var c: Dictionary=cases[id]
		var m: Dictionary=Module.load_file(Module.DIR+id+".json").get("module",{})
		check(not m.is_empty() and Module.sourced(m) and Module.review_label(m,"en")==Walk.label_of(m) and not Module.is_reviewed(m) and m.disagreements.size()>=2,id+": loads, three recorded sources, disagreements, not reviewed")
		if m.is_empty(): continue
		check(Module.spanish_gaps(m).is_empty(),id+": Spanish for every text "+str(Module.spanish_gaps(m)))
		check(["apply","analyse","evaluate","create"].all(func(b): return m.outcomes.any(func(o): return o.bloom==b)),id+": outcomes at all four levels")
		if c.has("printed"):
			var state: Dictionary={}
			for row in c.printed[1]: state[row+"."+c.printed[2]]=c.printed[1][row]
			var marked: Dictionary=Module.check_task(m,c.printed[0],{"state":{"cells":state,"order":[]}},"en").metrics
			check(c.printed[1].keys().all(func(r): return marked["ok."+r+"."+c.printed[2]]),id+": the published case is marked as printed")
		if c.has("figures"):
			var values: Dictionary={}
			for k in c.figures[1]: values[k]=c.figures[1][k]
			var marked: Dictionary=Module.check_task(m,c.figures[0],{"values":values},"en").metrics
			check(c.figures[1].keys().all(func(k): return marked["ok."+k]),id+": the published figures are accepted")
		var plan_for=func(cells: Dictionary) -> Dictionary:
			var all: Dictionary=cells.duplicate()
			for r in Reg.rows(Module.register_spec(m,"a1")): all[str(r.id)+".reason"]="This result would rule the cause out; if not seen it stays open."
			return {"state":{"cells":all,"order":[]}}
		var responses: Dictionary={}
		for s in m.scenarios+[m.follow_up_case]: responses[str(s.id)]=plan_for.call(c.good[0]) if s.id=="a1" else careful(m,s,c.get("notes",{})) # notes: unscored choice cells of a given register
		var good: Dictionary=Rubric.evaluate(m,book_of(m,responses),"en")
		check(good.status=="passed" and is_equal_approx(good.pct,100.0),id+": the right work passes at 100%: "+str(good.status)+" "+str(good.pct))
		check(Rubric.misconceptions(m,book_of(m,responses),"en").is_empty(),id+": right work shows no misconception "+str(Rubric.misconceptions(m,book_of(m,responses),"en")))
		for plan in c.good: check(Rubric.misconceptions(m,book_of(m,{"a1":plan_for.call(plan)}),"en").is_empty(),id+": a sound plan names no misconception")
		var other: Dictionary=Module.check_task(m,"a1",plan_for.call(c.good[1]),"en").metrics
		check(other.keys().filter(func(k): return k.begins_with("crit.")).all(func(k): return other[k]) and c.good[0]!=c.good[1],id+": a second, different plan passes too "+str(other))
		for criterion in c.bad:
			var cells: Dictionary=c.good[0].duplicate()
			cells.merge(c.bad[criterion],true)
			responses.a1=plan_for.call(cells)
			check(not Module.check_task(m,"a1",responses.a1,"en").metrics["crit."+criterion],"%s: a plan that breaks %s is refused" % [id,criterion])
		var first: Dictionary=c.good[0].duplicate()
		first.merge(c.bad.values()[0],true)
		responses.a1=plan_for.call(first)
		check(Rubric.evaluate(m,book_of(m,responses),"en").status=="not_passed" and not Rubric.misconceptions(m,book_of(m,responses),"en").is_empty(),id+": the unsafe plan fails and is named")

## #991: a Create task needs no maintenance cost model: a budget (total) and a load limit with precedence (group_total) are
## judged from the player's own register. Line-balance figures: three elements of 40, 35 and 30 s against a 75 s takt.
## #991: nothing the player reads in a module or case calls itself college level (docs/planning/method-floor-grades.md).
func no_college_claim(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder): no_college_claim(folder+"/"+sub)
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".json"): continue
		var text: String=FileAccess.get_file_as_string(folder+"/"+file).to_lower()
		check(not ["college level","college-level","university level","university-level","nivel universitario"].any(func(claim): return text.contains(claim)),"no college-level claim: "+folder+"/"+file)

func free_criteria(example: Dictionary) -> void:
	var m: Dictionary=example.duplicate(true)
	m.registers["plan"]={"id":"plan","title":"Plan","columns":[{"id":"station","kind":"choice","label":"Station","choices":[{"id":"one","label":"1"},{"id":"two","label":"2"}]},{"id":"cost","kind":"number","label":"Cost"}],"rows":[{"id":"a","label":"A"},{"id":"b","label":"B"},{"id":"c","label":"C"}]}
	var load: Dictionary={"id":"load","kind":"group_total","column":"station","amounts":{"a":40,"b":35,"c":30},"max":75,"before":[["a","c"]],"text":"Fits takt","why":"A station over takt is late every cycle."}
	var budget: Dictionary={"id":"budget","kind":"total","column":"cost","max":100,"min":10,"text":"Fits the budget","why":"The money is not there."}
	m.scenarios[2].task={"type":"register","register":"plan","criteria":[load,budget]}
	m.rubric.outcomes[0].levels[1].when={"all":[{"metric":"s3:crit.load","eq":true}]}
	check(Module.module_issue(m)=="","total and group_total criteria need no consequence: "+Module.module_issue(m))
	var judge=func(cells: Dictionary) -> Dictionary: return Module.check_task(m,"s3",{"state":{"cells":cells,"order":[]}},"en").metrics
	var good: Dictionary=judge.call({"a.station":"one","b.station":"one","c.station":"two","a.cost":40,"b.cost":40,"c.cost":20})
	check(good["crit.load"] and good["crit.budget"],"75 s at a 75 s takt and $100 of $100 pass exactly at the limit")
	check(judge.call({"a.station":"one","b.station":"two","c.station":"two","a.cost":1,"b.cost":4,"c.cost":5})["crit.load"],"a second balance is accepted too")
	check(not judge.call({"a.station":"one","b.station":"one","c.station":"one"})["crit.load"],"105 s on one station fails")
	check(not judge.call({"a.station":"two","b.station":"one","c.station":"one"})["crit.load"],"a step placed before the one it depends on fails")
	var over: Dictionary=judge.call({"a.station":"one","b.station":"one","a.cost":40,"b.cost":40,"c.cost":21})
	check(not over["crit.load"] and not over["crit.budget"],"a row left out, or a dollar over, fails")
	check(not judge.call({"a.cost":3,"b.cost":3,"c.cost":3})["crit.budget"],"a total under the minimum fails")
	budget.merge({"column":"station","amounts":{"a":{"one":60,"two":10},"b":{"one":60,"two":10},"c":{"one":60,"two":10}}},true)
	check(Module.module_issue(m)=="" and judge.call({"a.station":"one","b.station":"two","c.station":"two"})["crit.budget"] and not judge.call({"a.station":"one","b.station":"one","c.station":"two"})["crit.budget"],"a choice can carry its own cost per row: $80 fits, $130 does not")
	# #683: balance walks the player's own orders: 5 in stock, orders arrive a row later, 4 and 6 go out, and each unit uses 2.
	var stock: Dictionary={"id":"stock","kind":"balance","column":"cost","opening":5,"lead":1,"demand":[0,4,6],"max":9,"text":"Stock","why":"Someone waits."}
	m.scenarios[2].task.criteria=[load,stock]
	check(Module.module_issue(m)=="" and judge.call({"a.cost":3,"b.cost":2,"c.cost":0})["crit.stock"] and not judge.call({"a.cost":3,"b.cost":1,"c.cost":9})["crit.stock"] and not judge.call({"a.cost":9,"b.cost":0,"c.cost":0})["crit.stock"],"4, 4 and 0 left pass; one short, or one over the shelf, fails")
	check(not judge.call({"a.cost":3,"b.cost":2})["crit.stock"],"a row left empty is not a plan")
	stock.merge({"uses":{"cost":2},"demand":[0,0,0],"opening":6,"max":6},true)
	check(judge.call({"a.cost":3,"b.cost":1,"c.cost":1})["crit.stock"] and not judge.call({"a.cost":4,"b.cost":0,"c.cost":0})["crit.stock"],"what is entered can also use stock")
	check(issue_of(m,func(x): x.scenarios[2].task.criteria[1].demand=[1]).contains("for every row") and issue_of(m,func(x): x.scenarios[2].task.criteria[1].column="station").contains("number columns"),"a balance without a demand per row or a number column is refused")
	# #725: route walks the player's own rounds: a and b stand in one aisle 5 m along, c 15 m along in another.
	var walk: Dictionary={"id":"walk","kind":"route","column":"station","stops":{"a":["A1"],"b":["A2"],"c":["B1"]},"places":{"A1":[5,5],"A2":[5,10],"B1":[15,5]},"max":60,"text":"Walk","why":"Too far."}
	m.scenarios[2].task.criteria=[load,walk]
	check(Module.module_issue(m)=="" and judge.call({"a.station":"one","b.station":"one","c.station":"one"})["crit.walk"] and not judge.call({"a.station":"one","b.station":"two","c.station":"two"})["crit.walk"],"one round of 2 x (15 + 10 + 5) = 60 m passes; rounds of 20 and 60 m do not")
	check(not judge.call({"a.station":"one","b.station":"one"})["crit.walk"],"an order without a round is not a plan")
	check(issue_of(m,func(x): x.scenarios[2].task.criteria[1].stops.c=["Z9"]).contains("known stops") and issue_of(m,func(x): x.scenarios[2].task.criteria[1].column="cost").contains("choice column"),"a route with an unknown place or a number column is refused")
	# #684: load holds every row to its own hours; an empty week does not lend its hours to the next.
	var hours: Dictionary={"id":"hours","kind":"load","uses":{"cost":0.5},"max":[10,4,10],"text":"Fits","why":"A queue."}
	m.scenarios[2].task.criteria=[load,hours]
	check(Module.module_issue(m)=="" and judge.call({"a.cost":20,"b.cost":8,"c.cost":20})["crit.hours"] and not judge.call({"a.cost":0,"b.cost":9,"c.cost":0})["crit.hours"],"10, 4 and 10 hours fit exactly; 4.5 hours in a week of 4 do not, though the weeks around it are empty")
	check(not judge.call({"a.cost":0,"b.cost":0})["crit.hours"],"a week left blank is not a plan")
	check(issue_of(m,func(x): x.scenarios[2].task.criteria[1].max=[1]).contains("one for every row") and issue_of(m,func(x): x.scenarios[2].task.criteria[1].uses={"station":1}).contains("number columns"),"a load without hours for every row or a number column is refused")
	# #687: a set-up takes its hours once a lot, however small; lots adds set-up cost to the cost of what is left over.
	m.scenarios[2].task.criteria=[load,hours.merged({"setup":{"cost":1}},true)]
	check(Module.module_issue(m)=="" and judge.call({"a.cost":18,"b.cost":0,"c.cost":18})["crit.hours"] and not judge.call({"a.cost":18,"b.cost":7,"c.cost":18})["crit.hours"],"18 pieces and a set-up take 10 hours; 7 pieces and a set-up do not fit in 4, and no lot needs no set-up")
	check(issue_of(m,func(x): x.scenarios[2].task.criteria[1].setup={"station":1}).contains("set-up hours"),"set-up hours for an unknown column are refused")
	var lots: Dictionary={"id":"lots","kind":"lots","items":[{"column":"cost","demand":[2,3,4],"opening":1,"setup":10,"hold":0.5}],"parts":["Set-ups","Stock"],"max":21,"text":"Cheap","why":"Too much."}
	m.scenarios[2].task.criteria=[lots]
	check(Module.module_issue(m)=="" and judge.call({"a.cost":4,"b.cost":0,"c.cost":4})["crit.lots"]==false and judge.call({"a.cost":1,"b.cost":7,"c.cost":0})["crit.lots"]==false,"3 left and then 0, two set-ups: 20 + 1.5 = 21.5; 4 left once: 20 + 2 = 22")
	check(judge.call({"a.cost":8,"b.cost":0,"c.cost":0})["crit.lots"] and not judge.call({"a.cost":8,"b.cost":0})["crit.lots"],"one lot of 8: 10 + 0.5 x (7 + 4) = 15.5; an empty row is no plan")
	m.scenarios[2].task.rivals=[{"label":"One lot","cells":{"a.cost":8,"b.cost":0,"c.cost":0}}]
	check(Module.compared(m,str(m.scenarios[2].id),{"state":{"cells":{"a.cost":4,"b.cost":0,"c.cost":4},"order":[]}}).rows.map(func(x): return x.values)==[[20.0,10.0],[1.5,5.5],[21.5,15.5]],"set-ups, stock and their sum stand beside the rival's")
	m.scenarios[2].task.erase("rivals")
	check(issue_of(m,func(x): x.scenarios[2].task.criteria[0].items[0].demand=[1]).contains("demand for every row") and issue_of(m,func(x): x.scenarios[2].task.criteria[0].erase("parts")).contains("two named parts"),"lots without demand for every row or names for its parts is refused")
	# #686: sequence runs the rows one after another on one machine and measures the result; rivals are judged the same way.
	var jobs: Dictionary={"a":{"work":4,"due":4},"b":{"work":2,"due":3},"c":{"work":1,"due":9,"ready":7}}
	var flow: Dictionary={"id":"flow","kind":"sequence","column":"cost","jobs":jobs,"of":"mean_flow","max":3,"text":"Quick","why":"Waiting."}
	m.scenarios[2].task.criteria=[flow,flow.merged({"id":"late","of":"worst_late","max":2},true),flow.merged({"id":"done","of":"finish","row":"c","max":8},true)]
	m.scenarios[2].task.rivals=[{"label":{"en":"As they came","es":"Por llegada"},"cells":{"a.cost":1,"b.cost":2,"c.cost":3}}]
	check(Module.module_issue(m)=="","a sequence with rivals is a valid task: "+Module.module_issue(m))
	var run_first: Dictionary=judge.call({"a.cost":1,"b.cost":2,"c.cost":3})
	check(not run_first["crit.flow"] and not run_first["crit.late"] and run_first["crit.done"],"a, b, c: done at 4, 6 and 8 after waiting for c; mean (4+6+1)/3 = 3.67 and 3 late")
	var run_second: Dictionary=judge.call({"a.cost":2,"b.cost":1,"c.cost":3})
	check(run_second["crit.flow"] and run_second["crit.late"],"b, a, c: done at 2, 6 and 8; mean (2+6+1)/3 = 3 and 2 late pass exactly")
	check(judge.call({"a.cost":3,"b.cost":2,"c.cost":1})["crit.done"] and not judge.call({"a.cost":3,"b.cost":2,"c.cost":1})["crit.late"],"c first: the machine waits until 7, so c is done at 8 and b at 10")
	check(not judge.call({"a.cost":1,"b.cost":1,"c.cost":2})["crit.done"] and not judge.call({"a.cost":1,"b.cost":2})["crit.done"],"two rows with one turn, or a row without one, are no order")
	var beside: Dictionary=Module.compared(m,str(m.scenarios[2].id),{"state":{"cells":{"a.cost":2,"b.cost":1,"c.cost":3},"order":[]}})
	check(beside.answers==["Your plan","As they came"] and beside.rows.map(func(r): return r.values)==[[3.0,11.0/3.0],[2.0,3.0],[8.0,8.0]],"the plan stands beside its rival: "+str(beside))
	check(Module.compared(m,str(m.scenarios[2].id),{"state":{"cells":{},"order":[]}}).is_empty(),"nothing is compared before there is a plan")
	check(issue_of(m,func(x): x.scenarios[2].task.criteria[0].jobs.erase("b")).contains("work and a due time") and issue_of(m,func(x): x.scenarios[2].task.criteria[0].of="luck").contains("known measure") and issue_of(m,func(x): x.scenarios[2].task.criteria[0].column="station").contains("number column") and issue_of(m,func(x): x.scenarios[2].task.rivals[0].erase("cells")).contains("rival plan"),"a sequence without its jobs, measure or number column, or a rival without a plan, is refused")
	m.scenarios[2].task.erase("rivals")
	# #727: refill plays the player's own minimum and maximum: 4 a wave, packs of 5, a refill misses one wave.
	m.registers.plan.columns.append_array([{"id":"min","kind":"number","label":"Min"},{"id":"max","kind":"number","label":"Max"}])
	var short: Dictionary={"id":"short","kind":"refill","measure":"short","max":0,"text":"None missing","why":"A place ran empty."}
	var faces: Dictionary={"lead":1,"items":{}}
	for row in ["a","b","c"]: faces.items[row]={"pack":5,"opening":10,"demand":[4,4,4]}
	m.scenarios[2].task.merge({"criteria":[load,short,short.merged({"id":"calls","measure":"calls","max":6},true)],"faces":faces},true)
	var rules=func(low: int) -> Dictionary: return judge.call({"a.min":low,"b.min":low,"c.min":low,"a.max":11,"b.max":11,"c.max":11})
	check(Module.module_issue(m)=="" and rules.call(7)["crit.short"] and rules.call(7)["crit.calls"],"below 7 calls after the first wave (6 left): one pack each, in time for the third, and again after it: "+Module.module_issue(m))
	check(not rules.call(6)["crit.short"],"exactly at the minimum does not call, so the third wave finds 2 of 4")
	check(not judge.call({"a.min":7,"a.max":10})["crit.short"],"a row without a rule is not a plan")
	check(issue_of(m,func(x): x.scenarios[2].task.faces.items.erase("b")).contains("every row") and issue_of(m,func(x): x.scenarios[2].task.criteria[1].measure="cost").contains("a measure"),"a refill without a pack and demand for every row, or without a known measure, is refused")
	m.scenarios[2].task.criteria=[load,budget]
	check(issue_of(m,func(x): x.scenarios[2].task.criteria[0].amounts.erase("b")).contains("amount for every row") and issue_of(m,func(x): x.scenarios[2].task.criteria[1].amounts.a.erase("two")).contains("every row and choice") and issue_of(m,func(x): x.scenarios[2].task.criteria[0].kind="loss_within").contains("needs a consequence"),"a criterion with missing amounts or no model is refused")

## #1227: every shipped module carries the id and tier of its row in docs/planning/method-tiers.md, and no id twice.
func catalogue_ids() -> void:
	var rows: Dictionary={}
	var row:=RegEx.create_from_string("(?m)^\\| ([A-Z]+[0-9]+) \\| [^|]+ \\| ([ABC]) \\|")
	for found in row.search_all(FileAccess.get_file_as_string("res://docs/planning/method-tiers.md")): rows[found.get_string(1)]=found.get_string(2)
	check(rows.size()>300,"the catalogue table is read")
	var seen: Dictionary={}
	var titles: Dictionary={}
	for id in Module.list():
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		check(not loaded.has("error"),id+" loads")
		if loaded.has("error") or loaded.module.kind!="method_module": continue
		var method: String=loaded.module.method_id
		check(rows.has(method),"%s: %s is a catalogue id" % [id,method])
		check(rows.get(method,"")==loaded.module.tier,"%s: %s is tier %s in the catalogue" % [id,method,rows.get(method,"?")])
		check(not seen.has(method),"%s: %s is also claimed by %s" % [id,method,seen.get(method,"")])
		seen[method]=id
		var title: String=str(loaded.module.title.en)
		check(not titles.has(title),"%s shows the same title as %s" % [id,titles.get(title,"")])
		titles[title]=id

## #1227: a learner who has attempted 60 modules can still attempt the next one.
## Detectors read one attempt's own metrics, so a "scenario:metric" name never fires.
func detector_names() -> void:
	for id in Module.list():
		for x in Module.load_file(Module.DIR+id+".json").get("module",{}).get("misconceptions",[]):
			for name in Rubric.metric_names(x.detect):
				check(not ":" in name,"%s: misconception %s reads %s without a scenario prefix" % [id,x.id,name])

func no_module_cap() -> void:
	var Modules=load("res://game/sim/method_modules.gd")
	var model=load("res://game/sim/simulation.gd").new()
	model.start_business(1)
	var all: Dictionary={}
	for n in 60: all["earlier-%d" % n]={"attempts":[]}
	model.s[Modules.KEY]=all
	var m: Dictionary=Module.load_file(Module.DIR+"framework-example.json").module
	var result: Dictionary=Modules.attempt(model,m,str(m.scenarios[0].id),{})
	check(not result.has("error") and model.s[Modules.KEY].size()==61,"the 61st module is recorded")

## #625, #626, #627: the quality modules on the MA1 template. Published figures are asserted here against each module's own
## reference answers; each Create task takes two different plans and refuses an unsafe or unworkable one.
func quality_modules() -> void:
	var qu1: Dictionary=template("qu1-control-charts",5,"s5",
		{"column":"plan","good":{"bore":"xbar_hourly","coat":"imr_shift","wall":"xbar_hourly","label":"none"},
		"other":{"bore":"imr_hourly","coat":"imr_shift","wall":"xbar_hourly","label":"xbar_hourly"},
		"bad":{"bore":{"bore":"none"},"coat":{"coat":"xbar_shift"},"time":{"coat":"imr_shift","wall":"xbar_hourly","label":"xbar_hourly","bore":"xbar_hourly"}}})
	# NIST/SEMATECH e-Handbook 6.3.2.2, flow-rate example: mean 50.81, limits 55.8041 and 45.8159.
	var flow: Array=Module.scenario(qu1,"s1").task.items
	check(absf(Module.expected_value(flow[2])-55.8041)<0.0001 and absf(Module.expected_value(flow[3])-45.8159)<0.0001,"QU1 computes the NIST 6.3.2.2 individuals limits")
	var qu2: Dictionary=template("qu2-process-capability",5,"s5",
		{"column":"work","good":{"press":"centre","seal":"none","brake":"chart","paint":"gauge"},
		"other":{"press":"none","seal":"tighten","brake":"chart","paint":"none"},
		"bad":{"brake":{"press":"centre","seal":"none","brake":"centre","paint":"gauge"},"fits":{"press":"tighten","paint":"centre"},"days":{"press":"centre","seal":"tighten","brake":"chart","paint":"gauge"},"two":{"press":"none","seal":"none","brake":"chart","paint":"none"}}})
	# NIST/SEMATECH e-Handbook 6.1.6: LSL 8, USL 20, mean 16, s 2 gives Cp 1.0 and Cpk 0.6667.
	var cap: Array=Module.scenario(qu2,"s1").task.items
	check(is_equal_approx(Module.expected_value(cap[0]),1.0) and absf(Module.expected_value(cap[1])-0.6667)<0.0001,"QU2 computes the NIST 6.1.6 capability figures")
	var parts: Callable=func(chosen: Array) -> Dictionary:
		var out: Dictionary={}
		for n in range(1,10): out["p%d" % n]="use" if n in chosen else "leave"
		return out
	var qu3: Dictionary=template("qu3-gauge-study",5,"s5",
		{"column":"role","good":parts.call([1,2,4,7,8]),"other":parts.call([1,2,5,6,7,8]),
		"bad":{"low":parts.call([3,4,5,7,8]),"high":parts.call([1,2,3,4,5]),"count":parts.call([1,2,7,8]),"time":parts.call([1,2,3,4,5,6,7,8]),"sound":parts.call([1,2,4,7,9])}})
	# Koretsky (Oregon State, 2005): R&R 0.143 mil. NIST/SEMATECH 2.4.4.1: pooled 0.07871 ohm.cm.
	check(absf(Module.expected_value(Module.scenario(qu3,"s4").task.items[2])-0.143)<0.0005 and absf(Module.expected_value(Module.scenario(qu3,"s1").task.items[1])-0.07871)<0.00002,"QU3 computes the published gauge study figures")

## Loads a module, plays it right to 100%, and judges its Create task. `plans.bad` maps a criterion id to choices that must fail it.
func template(id: String, count: int, create: String, plans: Dictionary) -> Dictionary:
	var played: Dictionary=Walk.walk(self,id+".json",count,false)
	var m: Dictionary=played.module
	check(Module.sourced(m) and m.get("disagreements",[]).size()>=2,id+": three university or institute sources and two disagreements")
	var fill=func(choices: Dictionary) -> Dictionary:
		var cells: Dictionary={}
		for row in choices:
			cells[row+"."+plans.column]=choices[row]
			cells[row+".reason"]="It fits the facts on the sheet."
		return Module.check_task(m,create,{"state":{"cells":cells,"order":[]}},"en").metrics
	var ids: Array=Module.scenario(m,create).task.criteria.map(func(c): return "crit."+str(c.id))
	for which in ["good","other"]:
		var r: Dictionary=fill.call(plans[which])
		check(ids.all(func(k): return r[k]),"%s: the %s plan meets every criterion: %s" % [id,which,str(r)])
	check(plans.good!=plans.other,id+": the two accepted plans differ")
	for criterion in plans.bad: check(not fill.call(plans.bad[criterion])["crit."+criterion],"%s: an unworkable plan fails %s" % [id,criterion])
	for s in m.scenarios:
		var response: Dictionary={}
		if s.task.type=="decision": response={"choice":s.task.options.filter(func(o): return int(o.level)==2)[0].id}
		elif s.task.type=="register" and s.id!=create:
			var spec: Dictionary=Module.register_spec(m,s.id)
			var cells: Dictionary={}
			for k in spec.answer.cells: cells[k]=str(spec.answer.cells[k].accept[0])
			response={"state":{"cells":cells,"order":spec.rows.map(func(x): return x.id)}}
		if not response.is_empty(): Rubric.record(played.book,s.id,Module.check_task(m,s.id,response,"en").metrics,10)
		if s.task.type!="calculation": Rubric.record(played.wrong,s.id,Module.check_task(m,s.id,{"state":{"cells":{},"order":[]}},"en").metrics,10)
	Rubric.record(played.book,create,fill.call(plans.good),10)
	Walk.grade(self,id+".json",played)
	return m
