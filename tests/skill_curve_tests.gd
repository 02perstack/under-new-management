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
	check(all.all.tries.map(func(one): return one.state)==["first","again","first","stopped"] and Skills.counted(all.all.tries).size()==2,"every attempt is there, and only the first at a case counts: "+str(all.all.tries))
	check(all["kind/output_first"].tries.size()==1 and all["kind/output_first"].tries[0].state=="stopped","a case that was stopped is shown with its skills")
	check(all.size()==15 and all.keys().all(func(skill): return Skills.title(skill).en!="" and Skills.title(skill).es!="" and all[skill].cases>0),"all kinds together, nine kinds and five habits")
	# The curve asks only whether this mistake was made, so an unpassed case stays in it, for the kinds that were not missed too.
	var unpassed: Dictionary={"attempts":[{"scenario":"case/where_the_week_goes","finished":"2026-12-05T09:00:00","lesson":{"result":"not passed yet, 4 of 8","mistakes":["too_soon"]}},hazard(0,true,6)]}
	unpassed.attempts[1].hazard.cost_named=false
	all=Skills.skills(unpassed,{},[])
	check(all["kind/output_first"].tries.map(func(one): return one.right)==[true] and all["kind/too_soon"].tries.map(func(one): return one.right)==[false] and all.all.tries.map(func(one): return one.right)==[false,true],"no attempt falls out of the curve: "+str(all.all.tries))
	unpassed.attempts=[unpassed.attempts[0]]
	unpassed.attempts[0].lesson.mistakes=["other"]
	check(Skills.skills(unpassed,{},[]).all.tries.map(func(one): return one.right)==[false],"a mistake of no known kind is still no good answer")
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

func screen() -> void:
	NextCases.show(game)
	await settle()
	game.report_links.find_child("SkillCurve",false,false).pressed.emit()
	await settle()
	check(game.report_text.text.contains("Too little evidence: 0 different cases") and not game.session_panels.story.visible,"without an attempt there is no chart")
	var record=Record.new()
	for i in 4: check(record.add_attempt(hazard(i,i>1,i+1))=="","an answer goes into the record")
	record.save_record()
	Place.keep("case/the_faster_machine",{},{"book":{}})
	Ui.show(game)
	await settle()
	var page: String=game.report_text.text
	check(page.contains("Too little evidence: 4 different cases so far") and page.contains("no trend is drawn") and page.contains("So far: 2 of 4 without the mistake (50%); the range that fits is 15% to 85%") and page.contains("have not finished: 1, drawn"),"four cases are too few: "+page)
	var chart=game.session_panels.story.get_child(0)
	check(chart.kind=="curve" and chart.data.tries.size()==5 and chart.data.points.is_empty() and chart.legend.size()==3,"the chart shows all five attempts and no point: "+str(chart.legend))
	check(page.contains("does not show that the game caused a change") and page.contains("compares you with nobody"),"it claims nothing for the game")
	for i in range(4,12): check(record.add_attempt(hazard(i,true,i+1))=="","an answer goes into the record")
	record.save_record()
	Ui.show(game)
	await settle()
	page=game.report_text.text
	chart=game.session_panels.story.get_child(0)
	check(chart.data.points.size()==2 and page.contains("Cases 1 to 6: 4 of 6 without the mistake") and page.contains("Cases 7 to 12: 6 of 6") and page.contains("No clear change in 12 different cases"),"twelve cases give two points and no claim: "+page)
	chart.size=Vector2(600,chart.custom_minimum_size.y)
	chart.queue_redraw()
	await settle()
	var kind: Button=game.report_links.get_children().filter(func(b): return b is Button and str(b.name).begins_with("Skill_kind") and not b.is_queued_for_deletion())[0]
	kind.grab_focus()
	check(kind.has_focus(),"the keys reach another skill")
	kind.pressed.emit()
	await settle()
	check(game.report_text.text.begins_with("Skill: ") and not game.report_text.text.contains("All kinds"),"another skill opens")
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
