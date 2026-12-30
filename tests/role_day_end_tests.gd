extends "res://tests/test_case.gd"
## Epic #1490 on the screen: how sure the player is, the result before its explanation, both explanations, the range over the versions
## of a day, reasoning beside the result, and a result that arrives on another day.

const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const End=preload("res://game/ui/role_day_end.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Record=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
const VARIED="maintenance_manager"
const LATER="sales_representative"

var game

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

func press(text: String) -> void:
	for node in links():
		if node.text==text or node.text.begins_with(text+"\n"):
			node.pressed.emit()
			return
	check(false,"no button %s in %s" % [text,links().map(func(node): return node.text)])

func field(title: String) -> LineEdit:
	return game.report_links.get_children().filter(func(node): return node is LineEdit and not node.is_queued_for_deletion() and str(node.name).begins_with(title))[0]

func best(id: String) -> Array:
	return RoleDay.roles()[id].play_best.map(func(pick): return int(pick))

func play_to_the_end(id: String, picks: Array, version: int=0) -> void:
	Days.show_day(game,id,[],Callable(),"",{},version)
	for moment in picks.size(): press(RoleDay.text(RoleDay.roles()[id].moments[moment].options[picks[moment]].text,L.spanish()))

func text() -> String:
	return game.report_text.text

func lessons() -> Array:
	var record=Record.new()
	record.load_record()
	return record.data.attempts.filter(func(a): return a.has("lesson")).map(func(a): return a.lesson)

func own_words(spanish: bool) -> void:
	var picks: Array=best(VARIED)
	var day: Dictionary=RoleDay.play(VARIED,picks,spanish,{},4)
	play_to_the_end(VARIED,picks,4)
	check(text().contains(L.t(End.PRIVATE)) and not text().contains(day.debrief) and not text().contains(L.t("Met: %s").trim_suffix("%s")),"#1811: the question comes before the result")
	check(links().size()==End.SURE.size()+1,"#1811: a few steps, and a way past them")
	press(L.t(End.SURE[2]))
	check(Journal.notes("role_day/"+VARIED)[0].text.contains(L.t(End.SURE[2])),"#1811: the answer is in the private journal")
	check(not text().contains(day.debrief) and text().contains(L.t("Your choices, and what followed")) and not text().contains(L.t("Trade-offs")),"#1561: the result comes without its explanation")
	field("Explanation").text="The meters told me first."
	press(L.t("Compare with the game's explanation"))
	check(Journal.notes("role_day/"+VARIED)[0].text=="The meters told me first.","#1561: the player's words are in the private journal")
	check(text().contains(L.t("Your explanation")+"\nThe meters told me first.") and text().contains(L.t("The game's explanation")+"\n"+day.debrief),"#1561: both explanations stand on one page")
	var reasons: int=day.reasons.size()
	check(text().contains(L.f("Your reasoning: %d of %d checks. It counts your choices, not what came of them.",[reasons,reasons])) and text().contains(L.f("Your result: %d of %d goals.",[day.goals.filter(func(goal): return goal.met).size(),day.goals.size()])),"#1823: reasoning and result are two lines")
	check(lessons()[-1].reasoning=="%d of %d checks of reasoning" % [reasons,reasons] and lessons()[-1].result.ends_with("goals met") and int(lessons()[-1].version)==4,"#1823: the learner record keeps both apart: "+str(lessons()[-1]))
	for example in RoleDay.roles()[VARIED].play_examples:
		press(RoleDay.text(example.title,spanish))
		check(text().contains(RoleDay.text(example.text,spanish)) and text().contains(L.t("Your choices, and what followed")),"#1825: the example can be read")
		press(L.t("Back to your own day"))

## #1595: asking upwards is counted when the answer was the player's own, and a report of danger never is.
func asking_upwards() -> void:
	for case in [["shift_supervisor",0,2,true,15],["shift_supervisor",3,1,false,0]]:
		var picks: Array=best(case[0])
		picks[case[1]]=case[2]
		var asked: Array=RoleDay.play(case[0],picks).asked
		check(asked.any(func(row): return row.decision==case[1]+1 and row.own==case[3] and row.waited==case[4]),"%s, decision %d: %s" % [case[0],case[1]+1,asked])
	var picks: Array=best("shift_supervisor")
	picks[0]=2
	play_to_the_end("shift_supervisor",picks)
	while links().any(func(node): return node.text==L.t("Skip this question")): press(L.t("Skip this question"))
	check(text().contains(L.t("Asking somebody above")) and text().contains(L.f("the work waited %d minutes",[15])) and text().contains(L.t("Reporting a danger is never counted here. Raise it at once, every time.")),"the page says what asking cost")
	var danger: Array=RoleDay.roles().worker_safety_representative.play_best.map(func(pick): return int(pick))
	for option in 3:
		danger[1]=option
		check(RoleDay.play("worker_safety_representative",danger).asked.is_empty(),"going to the general manager about a danger is not counted")
	var role: Dictionary=RoleDay.roles().worker_safety_representative.duplicate(true)
	role.moments[1].options[1].asks={"own":true,"minutes":5}
	check(RoleDay.problems("worker_safety_representative",role).any(func(line): return line.contains("safety report")),"the check refuses a day that would count it")

func skipped() -> void:
	var notes: int=Journal.notes().size()
	play_to_the_end(VARIED,best(VARIED))
	press(L.t("Skip this question"))
	press(L.t("Skip this question"))
	check(text().contains(RoleDay.play(VARIED,best(VARIED),L.spanish()).debrief) and not text().contains(L.t("Your explanation")) and Journal.notes().size()==notes,"both questions can be skipped, and nothing is written")

func range_of_results() -> void:
	var picks: Array=best(VARIED)
	play_to_the_end(VARIED,picks)
	press(L.t(End.SURE[3]))
	press(L.t("Skip this question"))
	press(L.f("Play the same choices on %d versions of this day",[RoleDay.VERSIONS]))
	var frames: int=0
	while not game.session_panels.briefing.get_children().any(func(part): return part.name.begins_with("PageChart")) and frames<600:
		frames+=1
		await process_frame
	check(frames>=RoleDay.VERSIONS*2-2,"#1814: the versions are played in small steps: %d frames" % frames)
	var won: int=0
	var met: Array=RoleDay.roles()[VARIED].play_goals.map(func(_goal): return 0)
	for number in range(1,RoleDay.VERSIONS+1):
		var goals: Array=RoleDay.play(VARIED,picks,false,{},number).goals
		won+=int(goals.all(func(goal): return goal.met))
		for index in goals.size(): met[index]+=int(goals[index].met)
	check(text().begins_with(End.range_sentence(won,RoleDay.VERSIONS,3)),"#1817: one plain sentence first: "+text().left(200))
	for index in met.size(): check(text().contains("• %s: %s" % [RoleDay.text(RoleDay.roles()[VARIED].play_goals[index].text,L.spanish()),L.f("%d of %d",[met[index],RoleDay.VERSIONS])]),"#1814: the count matches separate plays: goal %d" % index)
	# Leaving the page stops the plays: nothing is written on the next page.
	play_to_the_end(VARIED,picks)
	press(L.t("Skip this question"))
	press(L.t("Skip this question"))
	press(L.f("Play the same choices on %d versions of this day",[RoleDay.VERSIONS]))
	await process_frame
	Days.show_start(game,"team_leader")
	var page: String=text()
	for i in 12: await process_frame
	check(text()==page,"#1814: leaving the page stops the plays")

func sentences() -> void:
	check(End.range_sentence(12,12,3).contains("12 of 12 versions: that fits") and End.range_sentence(12,12,1).contains("could have been surer"),"#1817: a very lucky choice")
	check(End.range_sentence(6,12,1).contains("that fits") and End.range_sentence(6,12,3).contains("surer than this day allows") and End.range_sentence(6,12,0).contains("could have been surer"),"#1817: an ordinary one")
	check(End.range_sentence(0,12,0).contains("that fits") and End.range_sentence(0,12,2).contains("only 0 of 12"),"#1817: a hopeless one")
	check(End.range_sentence(5,12)=="The same choices met every goal in 5 of 12 versions of this day.","#1817: without an answer nothing is compared")

func by_number() -> void:
	Days.show_start(game,VARIED)
	field("Version").text="99"
	press(L.t("Play this version"))
	check(game.report_links.get_children().any(func(node): return node is LineEdit),"#1813: a number that does not exist opens nothing")
	field("Version").text="7"
	press(L.t("Play this version"))
	check(text().contains(L.f("This is version %d of the day. Some facts differ from the day as it was written.",[7])) and text().contains(RoleDay.play(VARIED,[],L.spanish(),{},7).prompt) and game.session_panels.report_header.text.contains(L.f("version %d",[7]).to_upper()),"#1813: the page says which version it is")
	Days.show_start(game,"team_leader")
	check(not game.report_links.get_children().any(func(node): return node is LineEdit and not node.is_queued_for_deletion()),"#1810: a day without versions offers none")

func another_day(days: int) -> void:
	var kept: Dictionary=game.shell.settings.get_value(End.LATER,LATER)
	kept.day=Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(Journal.today()))-86400*days)
	kept.shown=false
	game.shell.settings.set_value(End.LATER,LATER,kept)

func later() -> void:
	var spanish: bool=L.spanish()
	var picks: Array=best(LATER)
	var day: Dictionary=RoleDay.play(LATER,picks,spanish)
	var total: int=day.goals.size()
	var why: String=day.goals.filter(func(goal): return not goal.later.is_empty())[0].later
	play_to_the_end(LATER,picks)
	check(text().contains(why) and not text().contains(day.later) and text().contains(L.f("Goals met: %d of %d. Your best: %d.",[total-1,total,total-1])),"#1818: the page says what is not known yet, and why")
	check(lessons()[-1].result=="%d of %d goals met, 1 known later" % [total-1,total],"the learner record does not tell it either: "+lessons()[-1].result)
	press(L.t("Skip this question"))
	check(text().contains(day.debrief_now) and not text().contains(day.later),"#1818: nor does the explanation")
	field("Expectation").text="They will wait for us."
	press(L.t("Save what I expect"))
	check(Journal.notes("expect/"+LATER)[0].text=="They will wait for us." and Journal.notes("expect/"+LATER)[0].written==Journal.today(),"#1821: the expectation is in the private journal with its date")
	Days.show_list(game)
	check(not text().contains(day.later) and End.news(game)=="","#1824: on the same day it has not arrived")
	Days.show_start(game,LATER)
	check(text().contains(L.t("One result of your last try is still to come. Look again on another day.")),"#1824: the day says that it is still to come")
	another_day(7)
	Days.show_list(game)
	check(text().contains(day.later) and text().contains(L.t("What you expected")+"\nThey will wait for us."),"#1824: a week later it stands beside the expectation: "+text().left(300))
	check(int(game.shell.settings.get_value(Days.SECTION,LATER))==total,"the best result counts it now")
	Days.show_list(game)
	check(not text().contains(day.later),"#1824: it is shown once")
	Days.show_start(game,LATER)
	press(L.t("How your last try ended"))
	check(text().contains(day.later),"#1824: and can be opened again from the day")
	# A journal that is damaged, and one that is gone.
	for damage in ["{ not a journal",""]:
		if damage.is_empty(): DirAccess.remove_absolute(Journal.PATH)
		else: FileAccess.open(Journal.PATH,FileAccess.WRITE).store_string(damage)
		another_day(1)
		Days.show_list(game)
		check(text().contains(day.later) and text().contains(L.t("You wrote nothing about what you expected.")),"#1821: the result comes without a readable journal")
	game.shell.settings.erase_section(End.LATER)
	game.shell.settings.erase_section(Days.SECTION)

## The question and its field need the width of the page, in a wide window too.
func wide() -> void:
	var window: Vector2i=root.size
	for size in [Vector2i(1440,900),Vector2i(1920,1080),Vector2i(960,600)]:
		root.size=size
		Days.show_start(game,VARIED)
		for i in 6: await process_frame
		check(field("Version").size.x>300,"the field for a version is wide enough at %s: %d" % [size,field("Version").size.x])
		play_to_the_end(LATER,best(LATER))
		for i in 6: await process_frame
		check(field("Explanation").size.x>300,"the field for an explanation is wide enough at %s: %d" % [size,field("Explanation").size.x])
	root.size=window

func run() -> void:
	L.install()
	sentences()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	game.shell.close_menu()
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale) # the game goes back to its own setting whenever it stores one
		game.shell.apply_settings()
		own_words(locale=="es")
		skipped()
		asking_upwards()
		by_number()
		later()
		await range_of_results()
		await wide()
	check(preload("res://game/ui/practice_journal_ui.gd").subject("expect/"+LATER)==RoleDay.text(RoleDay.roles()[LATER].title,true),"the journal names the day a note is about")
	L.select_locale("en")
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("PASS: role day end %d checks: confidence, both explanations, the range, reasoning beside the result, and results that arrive later." % checks)
	else: print("FAIL: %d of %d role day end checks failed." % [failures.size(),checks])
	quit(int(not failures.is_empty()))
