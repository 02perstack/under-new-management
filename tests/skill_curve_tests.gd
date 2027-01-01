extends "res://tests/test_case.gd"
## ACC-6318 (#1583): one measure for all cases of a skill, every attempt on the chart, points with their range and what they rest on, and
## plain words when there is too little evidence.
const Skills=preload("res://game/sim/skill_curve.gd")
const Ui=preload("res://game/ui/skill_curve_ui.gd")
const NextCases=preload("res://game/ui/next_cases_ui.gd")
const Habit=preload("res://game/sim/daily_habit.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func hazard(at: int, good: bool, day: int) -> Dictionary:
	var entry: Dictionary=Hazards.cases()[at]
	var made: Dictionary=Results.attempt(entry,entry.responses.filter(func(r): return r.defensible==good)[0])
	made.finished="2026-12-%02dT09:00:00" % day
	return made

## Tries at different cases, one letter each: r for right, w for wrong.
func tries(pattern: String) -> Array:
	return range(pattern.length()).map(func(i): return {"key":str(i),"at":"","right":pattern[i]=="r","state":"first"})

func run() -> void:
	L.install()
	L.select_locale("en")
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)
	figures()
	attempts()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)
	Place.drop("case/the_faster_machine")
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d skill curve checks: every attempt is shown, and a curve only when the evidence carries it." % checks)
	quit(0 if failures.is_empty() else 1)

func figures() -> void:
	# Wilson score interval, worked out by hand: 5 of 5 gives 56.6 to 100 percent, 5 of 10 gives 23.7 to 76.3.
	var all: Dictionary=Skills.share(5,5)
	check(absf(all.low-0.5655)<0.001 and all.high==1.0,"five of five still leave doubt: "+str(all))
	var half: Dictionary=Skills.share(5,10)
	check(absf(half.low-0.2366)<0.001 and absf(half.high-0.7634)<0.001,"half of ten: "+str(half))
	check(Skills.points(tries("rrrrrrrrr")).is_empty() and Skills.verdict([])=="few","nine cases give no curve")
	var ten: Array=Skills.points(tries("wwwwwrrrrr"))
	check(ten.size()==2 and ten.all(func(point): return point.n==5) and Skills.verdict(ten)=="higher","from none to all in ten cases is a change")
	check(Skills.verdict(Skills.points(tries("wwwwrrrrrr")))=="unclear","one of five to five of five is not yet")
	check(Skills.verdict(Skills.points(tries("rrrrrwwwww")))=="lower","a fall is said as well")
	var many: Array=Skills.points(tries("wr".repeat(21)))
	check(many.size()==4 and many.reduce(func(sum,point): return sum+point.n,0)==42 and many.all(func(point): return point.n>=10) and many[3].to==41,"with more cases each point rests on more, and none is left out: "+str(many))

func attempts() -> void:
	var record: Dictionary={"attempts":[hazard(0,false,1),hazard(0,true,2),hazard(1,true,3)]}
	var all: Dictionary=Skills.skills(record,{},["case/the_faster_machine","module/x"])
	check(all["all/hazard"].tries.map(func(one): return one.state)==["first","again","first"] and Skills.counted(all["all/hazard"].tries).size()==2,"every attempt is there, and only the first at a case counts: "+str(all["all/hazard"].tries))
	check(all["all/case"].tries.map(func(one): return one.state)==["stopped"] and not all.has("all"),"one answer and four answers are not one measure: hazard lessons and case files stand apart (#1583)")
	check(all["kind/output_first"].tries.size()==1 and all["kind/output_first"].tries[0].state=="stopped","a case that was stopped is shown with its skills")
	check(all.size()==16 and all.keys().all(func(skill): return Skills.title(skill).en!="" and Skills.title(skill).es!="" and all[skill].cases>0),"two forms of lesson, nine kinds and five habits")
	# The curve asks only whether this mistake was made, so an unpassed case stays in it, for the kinds that were not missed too.
	var unpassed: Dictionary={"attempts":[{"scenario":"case/where_the_week_goes","finished":"2026-12-05T09:00:00","lesson":{"result":"not passed yet, 4 of 8","mistakes":["too_soon"]}},hazard(0,true,6)]}
	unpassed.attempts[1].hazard.cost_named=false
	all=Skills.skills(unpassed,{},[])
	check(all["kind/output_first"].tries.map(func(one): return one.right)==[true] and all["kind/too_soon"].tries.map(func(one): return one.right)==[false] and all["all/case"].tries.map(func(one): return one.right)==[false] and all["all/hazard"].tries.map(func(one): return one.right)==[true],"no attempt falls out of the curve: "+str(all["all/case"].tries))
	unpassed.attempts=[unpassed.attempts[0]]
	unpassed.attempts[0].lesson.mistakes=["other"]
	check(Skills.skills(unpassed,{},[])["all/case"].tries.map(func(one): return one.right)==[false],"a mistake of no known kind is still no good answer")
	# A failed case file without a named mistake: kept so today when all four answers were half right, and always before the kinds existed.
	var failed: Dictionary={"scenario":"case/the_faster_machine","finished":"2026-12-05T09:00:00","lesson":{"result":"not passed yet, 4 of 8"}}
	var passed: Dictionary={"scenario":"case/the_faster_machine","finished":"2026-12-06T09:00:00","lesson":{"result":"passed, 8 of 8","mistakes":[]}}
	all=Skills.skills({"attempts":[failed,passed]},{},[])
	check(all["all/case"].tries.map(func(one): return [one.right,one.state])==[[false,"first"],[true,"again"]],"the failed first answer is the first, and the retry does not stand in for it: "+str(all["all/case"].tries))
	check(all["kind/output_first"].tries.map(func(one): return one.state)==["unsorted","again"],"for one kind nobody knows what it was, so it is shown and not counted: "+str(all["kind/output_first"].tries))
	failed.lesson.mistakes=[]
	check(Skills.skills({"attempts":[failed,passed]},{},[])["kind/output_first"].tries.map(func(one): return [one.right,one.state])==[[true,"first"],[true,"again"]],"an empty list says that no such mistake was made")
	# The clock goes back: the record keeps the order.
	check(Skills.skills({"attempts":[hazard(0,false,20),hazard(0,true,2),hazard(1,true,3)]},{},[])["all/hazard"].tries.map(func(one): return [one.right,one.state])==[[false,"first"],[true,"again"],[true,"first"]],"the order in the record decides what came first, not the clock")
	var back: Dictionary={"look-late-bench":{"day":"2026-12-02","pick":0,"first":{"day":"2026-12-20","pick":1}}}
	check(Skills.skills({"attempts":[]},back,[])["habit/look"].tries.map(func(one): return [one.right,one.state])==[[false,"first"],[true,"again"]],"and for a daily situation the answer that was kept as the first")
	# A daily habit: a later answer to the same situation never replaces the first.
	Habit.choose("look")
	var id: String=Habit.habit("look").situations[0].id
	var good: int=range(3).filter(func(i): return Habit.habit("look").situations[0].options[i].get("good",false))[0]
	Habit.answer(id,(good+1)%3,"2026-12-01")
	Habit.answer(id,good,"2026-12-12")
	Habit.answer(id,good,"2026-12-23")
	var seen: Dictionary=Habit.kept().seen
	var habit: Array=Skills.skills({"attempts":[]},seen,[])["habit/look"].tries
	check(habit.size()==2 and not habit[0].right and habit[0].at=="2026-12-01" and habit[1].state=="again" and habit[1].right,"the first answer of a situation stays: "+str(habit))
	check(not Journal.valid({"version":1,"notes":[],"practised":{},"habit":{"id":"look","seen":{id:{"day":"2026-12-12","pick":1,"first":{"day":"x","pick":1}}}}}),"a wrong first answer is refused")

func the_chart():
	var found: Array=game.session_panels.briefing.get_children().filter(func(part): return part is PageChart)
	return null if found.is_empty() else found[0]

## Whether every attempt and every point left a mark on the chart, and what stands outside the order is under the line of 0 per cent.
func drawn(points: int=0) -> bool:
	var chart=the_chart()
	chart.hits.clear()
	chart.queue_redraw()
	await settle()
	var zero: float=chart.curve_area().end.y
	for i in chart.data.tries.size():
		var one: Dictionary=chart.data.tries[i]
		var outside: bool=one.state in ["stopped","unsorted"]
		if i>=chart.hits.size() or (chart.hits[i][0].get_center().y>zero+1.0)!=outside: return false
		if chart.hits[i][0].end.y>chart.size.y: return false
	return chart.hits.size()==chart.data.tries.size()+points

func screen() -> void:
	NextCases.show(game)
	await settle()
	game.report_links.find_child("SkillCurve",false,false).pressed.emit()
	await settle()
	check(game.report_text.text.contains("Too little evidence: 0 different cases") and the_chart()==null,"without an attempt there is no chart")
	var record=Record.new()
	for i in 4: check(record.add_attempt(hazard(i,i>1,i+1))=="","an answer goes into the record")
	record.save_record()
	# A case file answered half right four times, on the screen.
	var half: String="the_faster_machine"
	CasesUi.show_case(game,half)
	for question in CasesUi.Cases.cases()[half].questions:
		var words: String=L.dynamic(question.options.filter(func(option): return int(option.score)==1)[0].text)
		game.report_links.get_children().filter(func(b): return b is Button and b.text==words and not b.is_queued_for_deletion())[0].pressed.emit()
		await settle()
		var next: Node=game.report_links.find_child("NextQuestion",false,false)
		if next!=null: next.pressed.emit()
		await settle()
	record.load_record()
	check(record.data.attempts.back().lesson.get("mistakes")==[] and record.data.attempts.back().lesson.result=="not passed yet, 4 of 8","the record says that no answer was a sorted mistake: "+str(record.data.attempts.back().get("lesson")))
	Place.keep("case/the_faster_machine",{},{"book":{}})
	Ui.show(game,"all/case")
	await settle()
	check(game.report_text.text.contains("Started and not finished") and game.report_text.text.contains("last 8 unfinished lessons") and game.report_text.text.contains("whoever began them"),"an unfinished case is named, and that only eight are remembered: "+game.report_text.text)
	check(await drawn(),"two attempts at case files are drawn")
	Ui.show(game)
	await settle()
	var page: String=game.report_text.text
	check(page.contains("Too little evidence: 4 different cases so far") and page.contains("no trend is drawn") and page.contains("So far: 2 of 4 went well (50%); the range that fits is 15% to 85%") and page.contains("Every hazard lesson asks for one answer"),"four cases are too few: "+page)
	var titles: Array=range(4).map(func(i): return "2026-12-%02d, %s: %s" % [i+1,JournalUi.subject("hazard/"+str(Hazards.cases()[i].id)),"Went well" if i>1 else "Did not go well"])
	check(titles.all(func(line): return page.contains(line)) and page.find(titles[0])<page.find(titles[3]),"every attempt is written down with its day and its result: "+page)
	var chart=the_chart()
	check(await drawn(),"and drawn")
	check(chart.kind=="curve" and chart.data.tries.size()==4 and chart.data.points.is_empty() and chart.legend.size()==2,"the chart shows all four attempts and no point: "+str(chart.legend))
	root.size=Vector2i(1440,900)
	await settle()
	Ui.show(game)
	await settle()
	check(game.report_scroll.get_global_rect().encloses(the_chart().get_global_rect()) and game.report_scroll.scroll_vertical==0,"at 1440x900 the whole chart is seen without scrolling: %s in %s" % [the_chart().get_global_rect(),game.report_scroll.get_global_rect()])
	check(page.contains("does not show that the game caused a change") and page.contains("compares you with nobody"),"it claims nothing for the game")
	check(not page.contains("yours alone") and not page.contains("our attempts"),"and it does not call yours what the next learner sees too: "+page)
	for i in range(4,12): check(record.add_attempt(hazard(i,true,i+1))=="","an answer goes into the record")
	record.save_record()
	Ui.show(game)
	await settle()
	page=game.report_text.text
	chart=the_chart()
	check(chart.data.points.size()==2 and page.contains("Cases 1 to 6: 4 of 6 went well") and page.contains("Cases 7 to 12: 6 of 6") and page.contains("No clear change in 12 different cases"),"twelve cases give two points and no claim: "+page)
	check(await drawn(2),"twelve attempts and two points are drawn")
	var kind: Button=game.report_links.get_children().filter(func(b): return b is Button and str(b.name).begins_with("Skill_kind") and not b.is_queued_for_deletion())[0]
	kind.grab_focus()
	check(kind.has_focus(),"the keys reach another skill")
	kind.pressed.emit()
	await settle()
	check(game.report_text.text.begins_with("Skill: ") and not game.report_text.text.contains("All hazard lessons"),"another skill opens")
	Ui.show(game,"kind/known_cause")
	await settle()
	check(game.report_text.text.contains("The game has only 3 cases for this skill"),"a skill with too few cases says that it cannot have a curve")
	L.select_locale("es")
	Ui.show(game)
	await settle()
	check(game.report_text.text.contains("No hay un cambio claro en 12 casos distintos") and game.report_text.text.contains("no demuestra que el juego"),"in Spanish too: "+game.report_text.text)
	L.select_locale("en")
	game.inspector_history.back(game)
	await settle()
	check(game.report_links.find_child("SkillCurve",false,false)!=null,"Back returns to the next cases")
