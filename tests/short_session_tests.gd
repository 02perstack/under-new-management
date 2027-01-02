extends "res://tests/test_case.gd"
## ACC-7001 (#1666): three scenes that fit in fifteen minutes, each with one question, one action and a one-page plan.

const Short=preload("res://game/ui/short_session.gd")
const LiveUi=preload("res://game/ui/live_scene_ui.gd")
const FirstSession=preload("res://game/ui/first_session_ui.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	var scenes: Dictionary=LiveUi.scenes()
	check(scenes.size()==3,"three scenes to choose from")
	check(Short.STEPS.reduce(func(sum,step): return sum+step[0],0)==15,"the plan takes fifteen minutes")
	for lang in ["en","es"]:
		L.select_locale(lang)
		for id in scenes:
			var ask: String=str(scenes[id].get("ask",{}).get(lang,""))
			check(ask.ends_with("?"),"%s has one question in %s" % [id,lang])
			var page: String=Short.page(id)
			check(page.contains(ask.xml_escape()) and page.contains(L.t(Short.DRAFT)) and page.contains(L.t("Our one action")),"%s: the page has the question, room for the action and the draft line (%s)" % [id,lang])
	L.select_locale("es")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.settings.set_value("accessibility","menu_text_size",24)
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.apply_settings()
	game.shell.enter_session()
	L.select_locale("es")
	for size in [Vector2i(800,600),Vector2i(844,390)]:
		root.size=size
		FirstSession.show(game)
		await press(game,"Only fifteen minutes? Stand up before a shift")
		await press(game,LiveUi.words(scenes["change-the-record"].title))
		check(game.report_text.text.contains(scenes["change-the-record"].ask.es),"the plan shows the question in Spanish")
		await press(game,"Save the one-page plan to print",false)
		await press(game,"Open the scene and its cards")
		check(game.report_text.text.contains(LiveUi.words(scenes["change-the-record"].scene)),"and leads to the scene")
	L.select_locale("en")
	game.free()
	if failures.is_empty(): print("PASS: three scenes fit a fifteen-minute session, each with one question, one action and a one-page plan.")
	quit(0 if failures.is_empty() else 1)

## The keyboard's way: the link takes the focus, comes into sight and is then pressed.
func press(game, words: String, go: bool=true) -> void:
	var found: Array=game.report_links.get_children().filter(func(child): return child is Button and not child.is_queued_for_deletion() and child.text.contains(L.t(words)))
	check(found.size()>0,"there is a link \"%s\"" % words)
	if found.is_empty(): return
	for frame in 3: await process_frame
	found[0].grab_focus()
	for frame in 3: await process_frame
	check(found[0].has_focus() and root.get_visible_rect().encloses(found[0].get_global_rect()),"\"%s\" is in sight at %s" % [words,root.size])
	if go: found[0].pressed.emit()
	for frame in 2: await process_frame
