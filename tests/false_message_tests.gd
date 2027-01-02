extends "res://tests/safety_management_tests.gd"
## #1737 (ACC-6750 to ACC-6752): three false messages of growing quality, a check through another channel, and a person who reports
## a mistake. Also: nothing is saved or moved, who is not at work is not named, keyboard, Spanish and a phone.
const Page=preload("res://game/ui/false_message_ui.gd")
var pages

func run() -> void:
	L.install()
	L.select_locale("en")
	texts()
	await screen()
	if failures.is_empty(): print("PASS: is this message real (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func both(value, where: String) -> void:
	if value is Dictionary and value.has("en"):
		for language in ["en","es"]: check(value.get(language) is String and not value[language].strip_edges().is_empty(),"%s is written in %s" % [where,language])
	elif value is Dictionary: for key in value: if key not in ["version","note","id"]: both(value[key],where+"/"+str(key))
	elif value is Array: for one in value: both(one,where)

func texts() -> void:
	var file: Dictionary=Page.case_file()
	both(file,"false messages")
	check(file.messages.size()==3 and "no person who knows" in file.note,"three drafts, labelled as unchecked")
	var best: Array=file.messages.map(func(m): return m.options.map(func(o): return o.id).find("check"))
	check(-1 not in best and best[0]!=best[1] and best[1]!=best[2] and best[0]!=best[2],"the check is offered each time, never in the same place: %s" % str(best))
	for step in file.messages+[file.report]:
		var right: String="check" if step.has("from") else "praise"
		for language in ["en","es"]:
			var mine: int=step.options.filter(func(o): return o.id==right)[0].label[language].length()
			check(step.options.any(func(o): return o.label[language].length()>mine),"the best answer is not the longest (%s)" % language)

func named(what: String) -> Button:
	return game.report_links.get_node_or_null(what)

func press_named(what: String) -> void:
	var button: Button=named(what)
	check(button!=null,"button "+what+": "+page())
	if button!=null: button.pressed.emit()
	for frame in 3: await process_frame

func screen() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=Model.new()
	m.start_business(1)
	m.s.workers[0].personal_leave=[[0,600]]
	m.s.workers[1].departed=0
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	var before: int=m.s.hash()
	game.alert_inbox.open_inbox()
	await process_frame
	check(press("Practise: is this message real?"),"the alert inbox offers the practice")
	await process_frame
	check(page().contains("Draft, not reviewed") and page().contains("Message 1 of 3") and page().contains("gift cards"),"the first message: "+page())
	var focus=root.gui_get_focus_owner()
	check(focus is Button and str(focus.name).begins_with("Pick_"),"the keyboard starts on an answer")
	await press_named("Pick_check")
	check(page().contains("never wrote it") and page().contains("tell the others"),"the check answers, and the others are warned: "+page())
	check(root.gui_get_focus_owner()==game.report_text,"a second Enter does not skip the result")
	await press_named("Next")
	check(page().contains("Message 2 of 3") and page().contains("password"),"the second is better: "+page())
	await press_named("Pick_obey")
	check(page().contains("read and change your orders") and not page().contains("tell the others"),"obeying shows what follows: "+page())
	game.alert_inbox.show_inbox()
	press("Practise: is this message real?")
	await process_frame
	check(page().contains("read and change your orders"),"leaving and coming back keeps the place")
	await press_named("Next")
	await press_named("Pick_check")
	check(page().contains("same account as always"),"the check also settles the best made one: "+page())
	await press_named("Next")
	var third: String=str(m.s.workers[2].name)
	check(page().contains(third+" comes to you") and not page().contains(str(m.s.workers[0].name)+" comes"),"somebody at work reports, not one who is away or gone: "+page())
	await press_named("Pick_praise")
	check(page().contains("they were fooled too") or page().contains("he was fooled") or page().contains("thanks the one who spoke"),"praise, and the owner admits it too: "+page())
	await press_named("Next")
	check(page().contains("2 of 3 times") and page().contains("always confirmed by voice"),"the end counts the checks and says what gave each away: "+page())
	check(m.s.hash()==before,"nothing of it is saved or moved")
	await press_named("Again")
	check(page().contains("Message 1 of 3"),"again from the start")
	root.size=Vector2i(844,390)
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0),"on a phone every button fits")
	L.select_locale("es")
	game.alert_inbox.show_inbox()
	press("Practicar: ¿es real este mensaje?")
	await process_frame
	check(page().contains("Mensaje 1 de 3") and page().contains("sin revisar"),"in Spanish: "+page())
	for id in ["silent","obey","reply"]:
		await press_named("Pick_"+id)
		await press_named("Next")
	await press_named("Pick_blame")
	await press_named("Next")
	check(page().contains("0 de 3") and not page().contains("What gave"),"and to the end: "+page())
	for worker in m.s.workers: worker.departed=0
	await press_named("Again")
	for id in ["check","check","check"]:
		await press_named("Pick_"+id)
		await press_named("Next")
	check(page().contains("Una persona nueva"),"nobody of the crew left: "+page())
	L.select_locale("en")
	root.size=Vector2i(1440,900)
