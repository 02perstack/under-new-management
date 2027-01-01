extends "res://tests/test_case.gd"
## ACC-6103 (#1587): role cards for three existing cases, questions for those who watch, and the spoken result entered into the case.

const RoleDay=preload("res://game/sim/role_day.gd")
const Scene=preload("res://game/ui/live_scene_ui.gd")
const Page=preload("res://game/ui/live_exercise_page.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	cards()
	await screen()
	if failures.is_empty(): print("PASS: role cards for three cases are complete in both languages, and the spoken result goes into the case.")
	quit(0 if failures.is_empty() else 1)

func both(value, what: String) -> void:
	check(value is Dictionary and not str(value.get("en","")).strip_edges().is_empty() and not str(value.get("es","")).strip_edges().is_empty(),"%s is written in both languages" % what)

func cards() -> void:
	var all: Dictionary=Scene.scenes()
	check(all.size()==3,"three cases")
	for id in all:
		var scene: Dictionary=all[id]
		check(not RoleDay.entry_for(id).is_empty(),"%s is an existing case" % id)
		both(scene.title,id)
		both(scene.scene,id)
		check(scene.cards.size()>=3 and scene.cards.filter(func(card): return card.get("silent",false)).size()==1,"%s: at least three players, and one of them carries a silence" % id)
		for card in scene.cards:
			for part in ["name","who","want","know","play"]: both(card[part],"%s, card %s, %s" % [id,card.name,part])
		check(scene.watch.size()>=3,"%s: questions for the people who watch" % id)
		for line in scene.watch: both(line,id)
		var page: String=Scene.page(id)
		check(page.count("break-after:page")>=scene.cards.size() and page.contains("Nobody has reviewed them"),"%s: a sheet for every player, marked as a draft" % id)
		check(not page.contains("silent"),"%s: the sheet does not name the silent card" % id)

func screen() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.open_door("Train others")
	var card: Array=game.shell.find_children("*","Button",true,false).filter(func(button): return button.text.contains("Run a live exercise") and button.visible)
	check(card.size()>0,"the door Train others has the page")
	card[0].pressed.emit()
	link(game,"Play a case with people")
	link(game,"The sales manager wants another number")
	link(game,"Card 3")
	check(game.report_text.text.contains("Only you read this card.") and game.report_text.text.contains("Say nothing"),"a player can read one card on the screen")
	game.inspector_history.back(game)
	link(game,"Questions for the people who watch")
	check(game.report_text.text.contains("Who said nothing?"),"the watchers get their questions")
	game.inspector_history.back(game)
	link(game,"Write that all five are good")
	check(game.report_text.text.contains("The record says five good sheets") and game.session_panels.report_header.text.contains("2"),"the spoken decision is the first choice and the case goes on: "+game.report_text.text.left(300))
	L.select_locale("es")
	Scene.show_scene(game,"time-that-was-promised")
	check(game.report_text.text.contains("en el comedor") and texts(game).contains("Preguntas para quienes observan"),"the page is in Spanish")
	L.select_locale("en")
	game.free()

func texts(game) -> String:
	return "\n".join(game.report_links.get_children().filter(func(child): return (child is Button or child is Label) and child.visible and not child.is_queued_for_deletion()).map(func(child): return child.text))

func link(game, words: String) -> void:
	var found: Array=game.report_links.get_children().filter(func(child): return child is Button and not child.is_queued_for_deletion() and child.text.contains(words))
	check(found.size()>0,"there is a link \"%s\" in: %s" % [words,texts(game)])
	if found.size()>0: found[0].pressed.emit()
