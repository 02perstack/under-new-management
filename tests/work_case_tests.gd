extends "res://tests/test_case.gd"
## #1681: ten short answers of a team leader become a case that others can play. Words that look like names have to be changed or called
## invented before the case is saved, and no page says which answer was right.

const WorkCase=preload("res://game/sim/work_case.gd")
const Ui=preload("res://game/ui/work_case_ui.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const L=preload("res://game/ui/localization.gd")
const SAVED="user://work_case_test.json"
const WORDS="Ring somebody first."
const ANSWERS={
	"title":"The blank label roll",
	"who":"Kim, packer; Ola, supervisor at Bluefin",
	"when":"a Friday evening at the packing table",
	"what":"Forty boxes get a label and leave on the last van.",
	"wrong":"The labels come out blank and nobody tells Ola.",
	"did":"Stop the table and walk over to the supervisor.",
	"did_led":"Ten boxes missed the van, and the roll was changed.",
	"other":"Write the labels by hand.",
	"other_led":"All boxes might have left, some with a wrong street.",
	"today":"Stopping was right. I would call first and keep a spare roll."}

var game

func settle() -> void:
	for frame in 4: await process_frame

func changed(key: String, words) -> Dictionary:
	var answers: Dictionary=ANSWERS.duplicate()
	answers[key]=words
	return answers

func look_for_names() -> void:
	check(WorkCase.QUESTIONS.size()==10 and WorkCase.QUESTIONS.all(func(row): return ANSWERS.has(row[0])),"the form has ten questions")
	check(WorkCase.names(ANSWERS)==["Kim","Ola","Bluefin"],"people and the company are found, and neither the day of the week nor \"I\": %s" % [WorkCase.names(ANSWERS)])
	var found=func(words: String) -> Array: return WorkCase.names(changed("who","two packers").merged({"wrong":words},true)).filter(func(word): return word!="Ola")
	check(found.call("Write to kim@example.org or 555 123 4567, or see www.example.org today.")==["kim@example.org","555 123 4567","www.example.org"],"contact details are found: %s" % [found.call("Write to kim@example.org or 555 123 4567, or see www.example.org today.")])
	check(found.call("He asked Mr. Smith (from Álvarez) for help.")==["Smith","Álvarez"],"a title ends no sentence, and brackets hide no name: %s" % [found.call("He asked Mr. Smith (from Álvarez) for help.")])
	check(found.call("It broke. Nobody came. ¿Y luego? Nada, 30 boxes at 10:30.").is_empty(),"the start of a sentence, a count and a time are no names: %s" % [found.call("It broke. Nobody came. ¿Y luego? Nada, 30 boxes at 10:30.")])

func refusals() -> void:
	check(WorkCase.problem(ANSWERS).is_empty(),"the example is complete")
	for row in WorkCase.QUESTIONS:
		for wrong in ["","   ",null,7,"x".repeat(int(row[1])+1),"{on_time}","See https://example.org"]:
			check(WorkCase.problem(changed(row[0],wrong)).get("key","")==row[0],"%s refuses %s" % [row[0],str(wrong).left(20)])
		check(L.has_spanish(row[2]),"Spanish: "+row[2])
	check(WorkCase.problem(changed("other"," "+ANSWERS.did)).get("key","")=="other","the same answer twice is no choice")
	check(WorkCase.ready({}).get("key","")=="title" and RoleDay.written.is_empty(),"an empty form makes no case")

func played() -> void:
	var made: Dictionary=WorkCase.ready(ANSWERS)
	check(made.has("id"),"the ten answers make a case: %s" % [made])
	if not made.has("id"): return
	for spanish in [false,true]:
		var first: Dictionary=RoleDay.play(made.id,[],spanish)
		check(not first.done and first.options.size()==2 and first.prompt.contains(ANSWERS.wrong),"it opens with one decision and two answers")
		for pick in 2:
			var day: Dictionary=RoleDay.play(made.id,[pick],spanish)
			check(day.done and day.valid and day.goals.is_empty(),"each answer leads to the end, and nothing is scored")
			check(day.log.size()==1 and day.log[0]==(ANSWERS.did_led if first.options[pick]==ANSWERS.did else ANSWERS.other_led),"and to what came of it: %s" % [day.log])
	var firsts: Array=range(12).map(func(at): return WorkCase.day(changed("did","Do number %d." % at)).moments[0].options[0].text!=ANSWERS.other)
	check(firsts.has(true) and firsts.has(false),"what the leader did is not always the first answer")
	RoleDay.written.clear()

func files() -> void:
	var file: Dictionary=JSON.parse_string(WorkCase.to_text(ANSWERS))
	check(file.review==WorkCase.MARK and file.answers==ANSWERS,"the file says that a player wrote it and nobody reviewed it")
	check(WorkCase.parse(JSON.stringify(file)).has("id"),"and it opens again")
	RoleDay.written.clear()
	for text in ["","{ broken","[]","null","{}",JSON.stringify(ANSWERS),JSON.stringify(file.merged({"extra":1})),JSON.stringify(file.merged({"answers":7},true)),JSON.stringify(file.merged({"answers":changed("extra","x")},true)),
			JSON.stringify(file.merged({"answers":changed("did","")},true)),JSON.stringify(file.merged({"answers":changed("did","two\nlines")},true)),JSON.stringify(file.merged({"version":"1"},true))]:
		check(WorkCase.parse(text).get("error","")==WorkCase.DAMAGED and RoleDay.written.is_empty(),"a damaged file is refused and leaves nothing behind: "+text.left(40))
	check(WorkCase.parse(JSON.stringify(file.merged({"version":2},true))).get("error","")==FileVersion.NEWER,"a later version is named")
	check(WorkCase.parse(JSON.stringify(file.merged({"review":"reviewed"},true))).has("id"),"a file cannot claim a review: no page shows what it says")
	RoleDay.written.clear()

func text() -> String:
	return game.report_text.text

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

func press(caption: String) -> void:
	for node in links():
		if node.text==L.show(caption):
			node.pressed.emit()
			return
	check(false,"no button %s in %s" % [caption,links().map(func(node): return node.text)])

func field(key: String) -> LineEdit:
	return game.report_links.get_node("Case_"+key)

func fill(answers: Dictionary) -> void:
	for key in answers:
		field(key).text=answers[key]
		field(key).text_changed.emit(answers[key])

func told(words: String) -> bool:
	return text().contains(L.dynamic(words))

func pickers() -> Array:
	return game.find_children("*","FileDialog",true,false).filter(func(node): return node.get_parent().get_script()==Exchange and not node.get_parent().is_queued_for_deletion())

func question_open() -> ConfirmationDialog:
	var open: Array=game.shell.get_children().filter(func(node): return node is ConfirmationDialog and node.visible and not node.is_queued_for_deletion())
	return null if open.is_empty() else open.back()

func on_screen() -> void:
	Ui.draft={}
	Ui.invented=[]
	game.inspector_history.clear()
	Days.show_cases(game)
	press(L.t("A case from your own work"))
	await settle()
	check(game.report_links.get_children().filter(func(node): return node is LineEdit).size()==10,"the form asks ten questions")
	press(L.t("Go on: look for names"))
	check(field("title").has_focus() and game.status.text.contains(field("title").accessibility_name),"a missing answer is named and gets the keyboard: "+game.status.text)
	fill(changed("today",""))
	press(L.t("Go on: look for names"))
	check(field("today").has_focus() and field("who").text==ANSWERS.who,"a refusal leaves the other answers alone")
	fill(ANSWERS)
	press(L.t("Go on: look for names"))
	await settle()
	check(told(L.t("This check can miss names, above all at the start of a sentence and in small letters. Read your answers once more yourself.")),"the page says what the check can miss: "+text())
	var ticks: Array=links().filter(func(node): return node is CheckBox)
	check(ticks.size()==3 and ticks[2].text.ends_with(" Bluefin"),"every word is listed: %s" % [ticks.map(func(tick): return tick.text)])
	ticks[0].button_pressed=true
	press(L.t("Save the case to a file"))
	check(pickers().is_empty() and game.status.text.contains("Ola, Bluefin") and not game.status.text.contains("Kim"),"nothing is saved before each word is changed or called invented: "+game.status.text)
	check(game.inspector_history.back(game),"Back leads to the form")
	await settle()
	check(ANSWERS.keys().all(func(key): return field(key).text==ANSWERS[key]),"with the ten answers in it")
	press(L.t("Go on: look for names"))
	await settle()
	ticks=links().filter(func(node): return node is CheckBox)
	check(ticks[0].button_pressed and not ticks[1].button_pressed,"and the ticks are remembered")
	for tick in ticks: tick.button_pressed=true
	press(L.t("Save the case to a file"))
	check(pickers().size()==1,"now the player chooses a file")
	if pickers().is_empty(): return
	pickers()[0].file_selected.emit(SAVED)
	await settle()
	check(game.status.text==L.t("File saved.") and FileAccess.get_file_as_string(SAVED)==WorkCase.to_text(ANSWERS),"which holds the answers: "+game.status.text)
	press(L.t("Change the answers"))
	await settle()
	check(field("who").text==ANSWERS.who and game.inspector_history.entries.size()==1,"the way to the form is one step under the list")

func played_from_file() -> void:
	RoleDay.written.clear()
	Ui.draft={"title":"Something else"}
	game.inspector_history.clear()
	Days.show_cases(game)
	press(L.t("A case from your own work"))
	Ui.open_file(game,{"text":"{ broken"})
	check(game.status.text==L.t(WorkCase.DAMAGED) and RoleDay.written.is_empty(),"a damaged file says so: "+game.status.text)
	Ui.open_file(game,{"text":FileAccess.get_file_as_string(SAVED)})
	await settle()
	check(told(L.t(WorkCase.MARK)) and told(ANSWERS.wrong) and not told(ANSWERS.did),"the case says who wrote it, and its answers wait: "+text())
	var notes: int=Journal.notes().size()
	var own: LineEdit=game.report_links.get_children().filter(func(node): return node is LineEdit)[0]
	own.text=WORDS
	own.text_submitted.emit(WORDS)
	check(Journal.notes().size()==notes+1,"the player's own words go into the private journal")
	press(ANSWERS.other)
	await settle()
	for words in [L.t(WorkCase.MARK),L.t("What the writer did:")+" "+ANSWERS.did,ANSWERS.did_led,ANSWERS.other_led,ANSWERS.today,WORDS,L.t("The game does not know which answer was right. Only people who were there can say, and this is what one of them says.")]:
		check(told(words),"the end tells: %s in %s" % [words,text()])
	check(not told(L.t("This dilemma is a draft made by an AI tool. Nobody has reviewed it.")),"no page says that an AI tool wrote it")
	var record=Record.new()
	record.load_record()
	for kept in [record.data,game.model.s,Place.read()]: check(not JSON.stringify(kept).contains("blank label"),"neither the learner record, the save nor the kept place holds the case")
	press(L.t("Play the case again"))
	await settle()
	check(told(ANSWERS.wrong),"it can be played again")
	press(L.t("Go on without writing"))
	press(ANSWERS.did)
	await settle()
	press(L.t("Write your own version of this case"))
	check(question_open()!=null and Ui.draft.title=="Something else","an answer in the form is not lost without a question")
	question_open().confirmed.emit()
	await settle()
	check(field("did").text==ANSWERS.did and Ui.draft==ANSWERS,"after it the form holds this case")
	press(L.t("Empty all ten answers"))
	question_open().confirmed.emit()
	await settle()
	check(Ui.draft.is_empty() and field("did").text.is_empty(),"and can be emptied")

## Everything on the three pages can be reached with the keys on a phone held sideways and in a small window, in large Spanish text.
func small_windows() -> void:
	var before: int=int(game.shell.settings.get_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES[0]))
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	Ui.draft=ANSWERS.duplicate()
	var id: String=WorkCase.ready(ANSWERS).id
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		await settle()
		for page in [func(): Ui.show_form(game),func(): Ui.show_names(game,id)]:
			page.call()
			await settle()
			var panel: Rect2=game.report_panel.get_global_rect().grow(1)
			for control in game.report_links.get_children().filter(func(node): return (node is Button or node is LineEdit) and not node.is_queued_for_deletion() and node.visible):
				control.grab_focus()
				await settle()
				var place: Rect2=control.get_global_rect()
				check(control.has_focus() and panel.intersects(place) and place.position.x>=panel.position.x and place.end.x<=panel.end.x,"%s is reached at %s" % [control.name,window])
		Ui.show_form(game)
		await settle()
		field("title").grab_focus()
		field("title").text_submitted.emit(ANSWERS.title)
		check(field("who").has_focus(),"Enter goes on to the next question at %s" % window)
	game.shell.settings.set_value("accessibility","menu_text_size",before)
	game.shell.apply_settings()
	root.size=Vector2i(1440,900)

func run() -> void:
	L.install()
	L.select_locale("en")
	look_for_names()
	refusals()
	played()
	files()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale)
		game.shell.store_settings()
		game.shell.apply_settings()
		await on_screen()
		await played_from_file()
	await small_windows()
	DirAccess.remove_absolute(SAVED)
	RoleDay.written.clear()
	game.queue_free()
	await settle()
	print(("PASS: work case %d checks" % checks) if failures.is_empty() else ("FAIL: %d of %d work case checks" % [failures.size(),checks]))
	quit(int(not failures.is_empty()))
