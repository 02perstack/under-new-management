extends "res://tests/test_case.gd"
## Epic #1493 in a role day: an answer in the learner's own words before the answers of the game are shown (#1549).

const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const Own=preload("res://game/ui/role_day_own.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Record=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
const DAY="supply_chain_manager"
const WORDS="Borrow eight sheets from the shop next door."

var game

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

func has(caption: String) -> bool:
	return links().any(func(node): return node.text==caption)

func press(caption: String) -> void:
	for node in links():
		if node.text==caption:
			node.pressed.emit()
			return
	check(false,"no button %s in %s" % [caption,links().map(func(node): return node.text)])

func field(title: String) -> LineEdit:
	return game.report_links.get_children().filter(func(node): return node is LineEdit and not node.is_queued_for_deletion() and str(node.name).begins_with(title))[0]

func text() -> String:
	return game.report_text.text

func option(id: String, moment: int, index: int) -> String:
	return RoleDay.text(RoleDay.roles()[id].moments[moment].options[index].text,L.spanish())

func own_answer(spanish: bool) -> void:
	var role: Dictionary=RoleDay.roles()[DAY]
	var line: Dictionary=role.play_own[0]
	var at: int=int(line.moment)
	var picks: Array=role.play_best.map(func(pick): return int(pick))
	Days.show_day(game,DAY,[])
	for moment in at: press(option(DAY,moment,picks[moment]))
	check(text().contains(RoleDay.play(DAY,picks.slice(0,at),spanish).prompt),"#1549: the page tells what happened")
	check(role.moments[at].options.all(func(each): return not has(RoleDay.text(each.text,spanish))) and line.answers.all(func(answer): return not text().contains(RoleDay.text(answer.text,spanish))),"#1549: an empty line stands in the place of the answers, and gives none away")
	press(L.t("Compare my answer"))
	check(not has(option(DAY,at,0)),"#1549: an empty line is no answer")
	field("OwnAnswer").text=WORDS
	field("OwnAnswer").text_submitted.emit(WORDS) # the Enter key
	check(text().contains(L.t("Your answer")+"\n"+WORDS) and line.answers.size()>=3 and line.answers.all(func(answer): return text().contains(RoleDay.text(answer.who,spanish)+": "+RoleDay.text(answer.text,spanish))),"#1549: several other answers stand beside the learner's own")
	check(text().contains(L.t("These are examples that an AI tool wrote for this game. No person who does this job has given or checked them.")) and text().contains(L.t("It is in your private practice journal on this device. Nobody marks it, and the game does not either.")),"#1549: the page says who wrote the examples and that nobody marks the words")
	check(Journal.notes("role_day/"+DAY)[0].text==WORDS,"#1549: the words are in the private journal")
	press(L.t("Copy my answer, to share it"))
	check(game.status.text in [L.t("This device cannot copy text. Your answer is in your practice journal."),L.t("Copied. Paste it where you want to share it.")],"#1549: sharing is something the learner does")
	for moment in range(at,picks.size()): press(option(DAY,moment,picks[moment]))
	check(text().contains(L.f("In your own words: %s",[WORDS])),"#1549: the end shows the words beside the choice they led to")
	var record=Record.new()
	record.load_record()
	check(not JSON.stringify(record.data).contains(WORDS) and not JSON.stringify(game.model.s).contains(WORDS),"#1549: neither the learner record nor the save holds the words")
	check(RoleDay.play(DAY,picks,spanish).goals.all(func(goal): return goal.met),"#1549: a day answered with an empty line can be won")

func without_writing() -> void:
	var notes: int=Journal.notes().size()
	var role: Dictionary=RoleDay.roles()[DAY]
	var at: int=int(role.play_own[0].moment)
	Days.show_day(game,DAY,[])
	for moment in at: press(option(DAY,moment,int(role.play_best[moment])))
	press(L.t("Go on without writing"))
	check(has(option(DAY,at,0)) and not text().contains(L.t("Your answer")) and not has(L.t("Copy my answer, to share it")) and Journal.notes().size()==notes,"#1549: writing is not a duty, and the last visit's words are gone")

## The page of a small and of a large window: the line and its buttons are reached with the Tab key alone.
func by_keyboard() -> void:
	for size in [Vector2i(960,600),Vector2i(1440,900),Vector2i(1920,1080)]:
		root.size=size
		var role: Dictionary=RoleDay.roles()[DAY]
		Days.show_day(game,DAY,[])
		for moment in int(role.play_own[0].moment): press(option(DAY,moment,int(role.play_best[moment])))
		for i in 4: await process_frame
		var line: LineEdit=field("OwnAnswer")
		line.grab_focus()
		check(line.has_focus() and line.accessibility_name==RoleDay.text(role.play_own[0].ask,L.spanish()),"#1549: the line takes the keyboard and has a name at %s" % size)
		var reached: Array=[]
		for step in 3:
			var key:=InputEventKey.new()
			key.keycode=KEY_TAB
			key.pressed=true
			root.push_input(key)
			await process_frame
			reached.append(root.gui_get_focus_owner())
		check(reached.any(func(control): return control is Button and control.text==L.t("Compare my answer")),"#1549: Tab goes on to the button at %s" % size)
		check(game.report_back.is_visible_in_tree() and game.report_back.text==L.t("All role days"),"#1549: the way out stays at %s" % size)

func run() -> void:
	L.install()
	L.select_locale("en")
	for id in RoleDay.roles(): for problem in RoleDay._own_problems(id,RoleDay.roles()[id]): check(false,problem)
	check(not RoleDay._own_problems("x",{"moments":[{}],"play_own":[{"moment":1,"ask":{"en":"What now?","es":"¿Y ahora?"}}]}).is_empty(),"#1549: a line at no decision is refused")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale)
		game.shell.store_settings()
		game.shell.apply_settings()
		own_answer(locale=="es")
		without_writing()
		await by_keyboard()
	game.queue_free()
	await process_frame
	print(("PASS: role day own %d checks" % checks) if failures.is_empty() else ("FAIL: %d of %d role day own checks" % [failures.size(),checks]))
	quit(int(not failures.is_empty()))
