extends "res://tests/safety_management_tests.gd"
## #1725 (ACC-6762, ACC-6763): good and confidently wrong suggestions, the facts behind each, and blind trust and needless doubt
## counted apart. Also: nothing is saved or moved, two looks only, keyboard, Spanish and a phone.
const Page=preload("res://game/ui/suggestion_check_ui.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	texts()
	await screen()
	if failures.is_empty(): print("PASS: check the suggestion (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func both(value, where: String) -> void:
	if value is Dictionary and value.has("en"):
		for language in ["en","es"]: check(value.get(language) is String and not value[language].strip_edges().is_empty(),"%s is written in %s" % [where,language])
	elif value is Dictionary: for key in value: if key not in ["version","note","id","good","sure"]: both(value[key],where+"/"+str(key))
	elif value is Array: for one in value: both(one,where)

func texts() -> void:
	var file: Dictionary=Page.case_file()
	both(file,"suggestions")
	check("no person who knows" in file.note,"labelled as unchecked")
	var good: Array=file.suggestions.map(func(s): return s.good)
	check(good.count(true)==4 and good.count(false)==2 and good!=[true,true,true,true,false,false],"usually good, sometimes wrong, mixed: %s" % str(good))
	check(file.suggestions.all(func(s): return s.used.size()>=2 and s.sure>=85),"each shows its facts and sounds sure")
	# No limit on the figure, from either side, does better than following everything unread.
	for limit in range(85,101):
		for above in [true,false]:
			var right: int=file.suggestions.filter(func(s): return s.good!=(s.sure>=limit if above else s.sure<limit)).size()
			check(right<=good.count(true),"the percentage gives nothing away: aside %s %d is right %d times" % ["from" if above else "below",limit,right])
	check(Page.counts(file.suggestions,["follow","follow","aside"])=={"blind":1,"doubt":1,"wrong":1,"good":2},"counted apart")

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
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	var before: int=m.s.hash()
	game.alert_inbox.open_inbox()
	await process_frame
	check(press("Practise: check an automatic suggestion"),"the alert inbox offers the practice")
	await process_frame
	check(page().contains("Draft, not reviewed") and page().contains("THE FACTS IT USED") and page().contains("12 kg") and not page().contains("confirmed by telephone"),"facts first, not the missing one: "+page())
	var focus=root.gui_get_focus_owner()
	check(focus is Button and str(focus.name)=="Pick_follow","the keyboard starts on an answer")
	await press_named("Pick_follow")
	check(page().contains("arrives in time") and page().contains("never had this fact") and page().contains("confirmed by telephone"),"the result names the fact it never had: "+page())
	check(root.gui_get_focus_owner()==game.report_text,"a second Enter does not skip the result")
	await press_named("Next")
	await press_named("Look")
	check(page().contains("You looked") and page().contains("blocked rack") and named("Look")==null,"a look shows the missing fact once: "+page())
	check(root.gui_get_focus_owner()==game.report_text,"a second Enter does not decide")
	game.alert_inbox.show_inbox()
	press("Practise: check an automatic suggestion")
	await process_frame
	check(page().contains("blocked rack"),"leaving and coming back keeps the place")
	await press_named("Pick_follow")
	await press_named("Next")
	await press_named("Look")
	await press_named("Pick_aside")
	await press_named("Next")
	check(named("Look")==null and page().contains("no time left to look"),"two looks only: "+page())
	for answer in ["follow","aside","follow"]:
		await press_named("Pick_"+answer)
		await press_named("Next")
	check(page().contains("followed 1 of 2 wrong") and page().contains("set aside 1 of 4 good") and page().contains("2 of 2 times"),"blind trust and needless doubt: "+page())
	check(m.s.hash()==before,"nothing of it is saved or moved")
	await press_named("Again")
	check(page().contains("Suggestion 1 of 6") and named("Look")!=null,"again from the start")
	root.size=Vector2i(844,390)
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0),"on a phone every button fits")
	L.select_locale("es")
	game.alert_inbox.show_inbox()
	press("Practicar: comprobar una sugerencia automática")
	await process_frame
	check(page().contains("Sugerencia 1 de 6") and page().contains("sin revisar"),"in Spanish: "+page())
	for at in 6:
		await press_named("Pick_aside")
		await press_named("Next")
	check(page().contains("0 de 2 sugerencias equivocadas") and page().contains("4 de 4 sugerencias buenas"),"doubting everything is counted too: "+page())
	L.select_locale("en")
	root.size=Vector2i(1440,900)
