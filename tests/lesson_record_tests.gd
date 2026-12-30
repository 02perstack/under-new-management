extends "res://tests/test_case.gd"
## T-098, T-099, T-101: every finished lesson is in the learner record and on the completion record, each case has one
## line, and a trainer finds these pages behind the Train others door.
const Record=preload("res://game/sim/learner_record.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const Module=preload("res://game/sim/method_module.gd")
const Player=preload("res://game/ui/module_player.gd")
const L=preload("res://game/ui/localization.gd")
const FILE="user://learner_record.json"

func press(game, words: String) -> void:
	var found: Array=game.report_links.get_children().filter(func(link): return link is Button and link.text==words and not link.is_queued_for_deletion())
	check(not found.is_empty(),"the page offers: "+words)
	if not found.is_empty(): found[0].pressed.emit()

func lessons() -> Array:
	var record=Record.new()
	check(record.load_record().is_empty(),"the record can be read")
	return record.data.attempts.filter(func(a): return a.has("lesson")).map(func(a): return a.lesson)

func play_a_case(game, id: String, wanted: int) -> void:
	CasesUi.show_case(game,id)
	for question in Cases.cases()[id].questions:
		if question!=Cases.cases()[id].questions[0]: press(game,L.t("Next question")) # one question stands on a page (T-032)
		var option: Array=question.options.filter(func(one): return int(one.score)==wanted)
		press(game,L.dynamic((option[0] if not option.is_empty() else question.options[0]).text))

func played(game) -> void:
	var case: String=Cases.cases().keys()[0]
	play_a_case(game,case,0)
	check(lessons().size()==1 and lessons()[0].result.begins_with("not passed yet, "),"a case that is not passed is kept as such: "+str(lessons()))
	CasesUi.show_case(game,case)
	check(lessons().size()==1,"reading the result again keeps nothing more")
	press(game,L.t("Try the case again"))
	play_a_case(game,case,2)
	check(lessons().size()==2 and lessons()[1]=={"kind":"case","id":case,"title":str(Cases.cases()[case].title),"result":"passed, 8 of 8"},"a passed case is kept: "+str(lessons()))
	var role: String=RoleDayUi.playable(RoleDay.roles(),RoleDayUi.AREAS[0])[0]
	for lesson in [["role_day",role,RoleDay.roles()[role],Callable()],["dilemma",RoleDay.dilemmas().keys()[0],RoleDay.dilemmas().values()[0],CasesUi.show_list.bind(game)]]:
		var before: int=lessons().size()
		var picks: Array=[]
		RoleDayUi.show_day(game,lesson[1],picks,lesson[3])
		for moment in lesson[2].moments.size():
			check(lessons().size()==before,"%s: an unfinished day is not kept" % lesson[1])
			press(game,RoleDay.play(lesson[1],picks,L.spanish()).options[0])
			picks.append(0)
		check(lessons().size()==before+1 and lessons()[-1].kind==lesson[0] and lessons()[-1].id==lesson[1],"%s is kept once when it ends" % lesson[1])
	check(lessons()[-2].result.contains("goals met") and lessons()[-1].result=="finished","a role day keeps its goals, a dilemma has none")
	var id: String="pr11-wip-limits"
	var m: Dictionary=Module.load_file(Module.DIR+id+".json").module
	var page: AcceptDialog=Player.open(game,id)
	for s in m.scenarios+[m.follow_up_case]:
		check(lessons().size()==4,"a module is not kept before its last case")
		page.find_child("scenario_"+str(s.id),true,false).pressed.emit()
		await process_frame
		page.find_child("CheckButton",true,false).pressed.emit()
		await process_frame
	check(lessons().size()==5 and lessons()[4]=={"kind":"module","id":id,"title":str(m.title.en),"result":"not passed yet","ideas":[]},"a module tried to its end is kept: "+str(lessons()))
	page.find_child("CheckButton",true,false).pressed.emit()
	await process_frame
	check(lessons().size()==5,"another try with the same result keeps nothing more")
	page.queue_free()

func pages(game) -> void:
	var record=Record.new()
	record.load_record()
	for shift in 25: record.record_run("campaign",0.0,"2026-12-24T09:00:00")
	var page: Dictionary=Record.completion_record(record.data)
	check(page.text.count("Campaign, latest of 25")==1 and page.text.count("game result")==1 and not page.text.contains("no concepts are listed"),"25 shifts of one campaign take one line: "+page.text)
	check(page.text.contains("25 completed attempts of 1 different cases") and not page.text.contains("earlier attempts are not listed"),"lessons are not counted as runs, and nothing is called hidden")
	for lesson in lessons(): check(page.text.contains(lesson.title) and page.html.contains("Lessons finished"),"the completion record lists "+lesson.title)
	check(page.text.contains("passed, 8 of 8, %s, finished 2 times" % Time.get_date_string_from_system()),"a lesson has one line with its latest result and date")
	check(Cohort.cohort([record.data]).rows.map(func(row): return row.case)==["campaign"],"the scored cohort view does not list lessons as unassessed cases")
	check(Record.validate(JSON.parse_string(record.export_text())).is_empty(),"an exported record can be imported")
	for broken in [[],{"kind":"exam","id":"x","title":"x","result":"x"},{"kind":"case","id":"x","title":"","result":"x"},{"kind":"case","id":"x","title":"x","result":"x".repeat(500)}]:
		var bad: Dictionary=record.data.duplicate(true)
		bad.attempts[0].lesson=broken
		check(Record.validate(bad)=="bad lesson","a broken lesson is refused: "+str(broken).left(60))
	for locale in ["en","es"]:
		L.select_locale(locale)
		for words in ["Learner record","Cohort and course view (instructor)","Team results (class comparison)"]:
			game.shell.open_door("Train others")
			for frame in 3: await process_frame
			var card: Array=game.shell.menu_box.get_children().filter(func(one): return one is Button and one.text.begins_with(L.t(words)+"\n"))
			check(card.size()==1,"Train others lists %s in %s" % [words,locale])
			card[0].pressed.emit()
			for frame in 3: await process_frame
			check(game.report_text.is_visible_in_tree() and game.report_back.atr(game.report_back.text)==L.t("Back to Train others"),"%s opens and leads back, in %s: %s" % [words,locale,game.report_back.text])
			check(not game.report_links.get_children().any(func(link): return link is Button and link.text=="Back to shift results"),"a page opened from the menu does not lead to a shift nobody played")
	L.select_locale("en")
	root.size=Vector2i(960,600)
	game.report_dialogs.show_learner_record()
	for frame in 3: await process_frame
	check(game.report_text.is_visible_in_tree(),"the record itself is on the page in a small window")

func run() -> void:
	root.size=Vector2i(1440,900)
	if FileAccess.file_exists(FILE): DirAccess.remove_absolute(FILE)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	await played(game)
	await pages(game)
	DirAccess.remove_absolute(FILE)
	for failure in failures: print("FAIL: "+failure)
	if failures.is_empty(): print("PASS: lesson record %d checks: finished lessons reach the learner record and the completion record" % checks)
	quit(int(not failures.is_empty()))
