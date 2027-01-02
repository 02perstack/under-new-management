extends "res://tests/safety_management_tests.gd"
## #1730 (ACC-6765, ACC-6766): a case about measuring people, three limits negotiated with the crew, and what happens when a
## limit is broken. Also: nothing is saved or moved, keyboard, Spanish and a phone.
const Page=preload("res://game/ui/watch_agreement_ui.gd")
const Culture=preload("res://game/ui/culture_page.gd")
const Conversation=preload("res://game/sim/conversation.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	texts()
	await screen()
	if failures.is_empty(): print("PASS: what may be watched (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func both(value, where: String) -> void:
	if value is Dictionary and value.has("en"):
		for language in ["en","es"]: check(value.get(language) is String and not value[language].strip_edges().is_empty(),"%s is written in %s" % [where,language])
	elif value is Dictionary: for key in value: both(value[key],where+"/"+str(key))
	elif value is Array: for one in value: both(one,where)

func texts() -> void:
	var file: Dictionary=Page.case_file()
	for key in ["title","draft","breaks","talk"]: both(file[key],key)
	var task: Dictionary=file.talk
	check(Conversation.issue(task)=="","the talk is well formed: "+Conversation.issue(task))
	check("no person who knows" in file.note and file.breaks.size()==3,"labelled as unchecked; one break for each limit")
	check(task.turns.slice(0,3).map(func(t): return t.id)==["what","who","delete"],"the three limits")
	var places: Array=[]
	for at in task.turns.size():
		var turn: Dictionary=task.turns[at]
		var best: int=turn.options.map(func(o): return o.id).find(task.best[at])
		places.append(best)
		for language in ["en","es"]:
			check(turn.options.any(func(o): return o.say[language].length()>turn.options[best].say[language].length()),"the best answer is not the longest: %s %s" % [turn.id,language])
	check(places.any(func(p): return p!=places[0]),"nor always in the same place: %s" % str(places))

	every_talk(task)

## Every way through the talk: the page names only what this agreement has, and a limit holds only where it was agreed.
func every_talk(task: Dictionary) -> void:
	for what in ["everything","narrow"]: for who in ["owner","screen","named"]: for delete in ["days","keep","later"]: for after in ["quiet","refuse","warn"]:
		var picks: Array=[what,who,delete,after]
		for language in ["en","es"]:
			var found: Dictionary=Conversation.check(task,picks,language)
			var told: String=" ".join(found.talk.after)+" "+str(found.talk.steps.back().why)
			check(found.metrics["ok.held"]==(who=="named" and after=="refuse"),"held only where it was agreed: %s" % str(picks))
			check(what=="everything" or not (told.contains("badge") or told.contains("tarjeta")),"no badge without a tracker: %s %s" % [picks,told])
			check(what=="narrow" or not (told.contains("alarm ") or told.contains("alarma")),"no alarm where none was chosen: %s %s" % [picks,told])
			check(who=="named" or not (told.contains("limit broken") or told.contains("outside what was agreed") or told.contains("limit holds") or told.contains("límite roto") or told.contains("fuera de lo acordado") or told.contains("límite aguanta")),"no limit that nobody agreed: %s %s" % [picks,told])
			check(who=="named" or told.contains("agreed who may look and when" if language=="en" else "acordado quién puede mirar ni cuándo"),"without that limit the page names the one that is missing, not all of them: %s %s" % [picks,told])

func named(what: String) -> Button:
	return game.report_links.get_node_or_null(what)

func press_named(what: String) -> void:
	var button: Button=named(what)
	check(button!=null,"button "+what+": "+page())
	if button!=null: button.pressed.emit()
	for frame in 3: await process_frame

func culture() -> void:
	var from=Culture.new(game)
	from.back=func(): pass
	from.open()
	await process_frame

func screen() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=Model.new()
	m.start_business(1)
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	var before: int=m.s.hash()
	await culture()
	check(press("Practise: agree what may be watched"),"the culture page offers the case")
	await process_frame
	check(page().contains("Draft, not reviewed") and page().contains("What is measured"),"the first limit: "+page())
	var focus=root.gui_get_focus_owner()
	check(focus is Button and str(focus.name).begins_with("Pick_"),"the keyboard starts on an answer")
	await press_named("Pick_narrow")
	check(page().contains("after work") and page().contains("Who sees it"),"the crew answers and asks the next: "+page())
	check(root.gui_get_focus_owner()==game.report_text,"a second Enter does not answer the next")
	await culture()
	press("Practise: agree what may be watched")
	await process_frame
	check(page().contains("Who sees it"),"leaving and coming back keeps the place")
	await press_named("Pick_named")
	await press_named("Pick_days")
	check(page().contains("who stood around talking"),"then somebody pushes: "+page())
	await press_named("Pick_quiet")
	check(page().contains("what the camera is for") and page().contains("Missed · The limit held") and page().contains("WHEN A LIMIT IS BROKEN") and page().contains("third person") and page().contains("three-month-old"),"breaking it shows: "+page())
	check(m.s.hash()==before,"nothing of it is saved or moved")
	await press_named("Again")
	for id in ["narrow","named","days","refuse"]: await press_named("Pick_"+id)
	check(page().contains("reports a near miss") and not page().contains("Missed ·"),"the limits that hold: "+page())
	await press_named("Again")
	for id in ["narrow","owner","days","refuse"]: await press_named("Pick_"+id)
	check(page().contains("Missed · The limit held") and page().contains("Who sees it: no limit was agreed") and not page().contains("two named ones") and page().contains("three-month-old"),"only the two agreed limits can be broken: "+page())
	await press_named("Again")
	for id in ["everything","owner","keep","quiet"]: await press_named("Pick_"+id)
	check(page().count("no limit was agreed")==3 and not page().contains("crossing camera") and not page().contains("alarm") and not page().contains("three-month-old"),"without a limit nothing is broken: "+page())
	check(press("All measures") and page().contains("not a culture score"),"back to the Culture page: "+page())
	await process_frame
	press("Practise: agree what may be watched")
	await process_frame
	await press_named("Again")
	await press_named("Pick_nothing")
	check(page().contains("no limit to break") and page().contains("Nothing was bought"),"nothing measured, nothing protected: "+page())
	root.size=Vector2i(844,390)
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0),"on a phone every button fits")
	L.select_locale("es")
	await culture()
	press("Practicar: acordar qué se puede vigilar")
	await process_frame
	check(page().contains("Nada;") or page().contains("No se ha comprado"),"in Spanish: "+page())
	await press_named("Again")
	for id in ["everything","owner","keep","warn"]: await press_named("Pick_"+id)
	check(page().contains("CUANDO SE ROMPE") and page().contains("Confianza en ti") and page().contains("sin revisar"),"and to the end: "+page())
	L.select_locale("en")
	root.size=Vector2i(1440,900)
