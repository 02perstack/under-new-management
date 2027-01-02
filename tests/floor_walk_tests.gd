extends "res://tests/test_case.gd"
## ACC-7000 (#1661): ten lessons end with a task for the learner's own workplace, a one-page sheet and notes in the private journal.

const Module=preload("res://game/sim/method_module.gd")
const Player=preload("res://game/ui/module_player.gd")
const Walk=preload("res://game/ui/floor_walk.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const L=preload("res://game/ui/localization.gd")
const ID="pr11-wip-limits"

func find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name,true,false)

func run() -> void:
	L.install()
	var all: Dictionary=Walk.tasks()
	check(all.size()==10,"ten lessons have a task")
	for id in all:
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		check(loaded.has("module"),"%s is a lesson" % id)
		for lang in ["en","es"]:
			check(not str(all[id].get(lang,"")).strip_edges().is_empty(),"%s is written in %s" % [id,lang])
			L.select_locale(lang)
			var page: String=Walk.page(loaded.module)
			check(page.contains(all[id][lang].xml_escape()) and page.contains(L.t(Walk.DRAFT)) and page.contains(L.t(Walk.SAFE)),"%s: the sheet has the task, the safety line and says that it is a draft (%s)" % [id,lang])
	L.select_locale("en")
	DirAccess.remove_absolute(Journal.PATH)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var lesson: AcceptDialog=Player.open(game,ID)
	for s in Module.load_file(Module.DIR+ID+".json").module.scenarios:
		check(find(lesson,"FloorWalk")==null,"no task before every part is tried")
		find(lesson,"scenario_"+s.id).pressed.emit()
		await process_frame
		find(lesson,"CheckButton").pressed.emit()
		await process_frame
	check(find(lesson,"FloorWalk")!=null and find(lesson,"FloorWalk").text.contains(all[ID].en),"the lesson ends with the task")
	check(find(lesson,"PrintWalk")!=null,"and a sheet to print")
	find(lesson,"WalkNotes").pressed.emit()
	await process_frame
	var window: Node=find(root,"PracticeJournal")
	check(window!=null,"the notes come back to the private journal")
	if window!=null:
		find(window,"NoteText").text="Seven jobs wait for one person."
		find(window,"SaveNote").pressed.emit()
	check(Journal.notes("module/"+ID).map(func(n): return n.text)==["Seven jobs wait for one person."],"and are kept under the lesson")
	lesson.queue_free()
	for frame in 3: await process_frame
	L.select_locale("es")
	game.shell.settings.set_value("accessibility","menu_text_size",24)
	game.shell.apply_settings()
	for size in [Vector2i(800,600),Vector2i(844,390)]:
		root.size=size
		lesson=Player.open(game,ID)
		for s in Module.load_file(Module.DIR+ID+".json").module.scenarios:
			find(lesson,"scenario_"+s.id).pressed.emit()
			await process_frame
			find(lesson,"CheckButton").pressed.emit()
			await process_frame
		for frame in 5: await process_frame # the page brings the result into view first
		for name in ["PrintWalk","WalkNotes"]:
			var button: Button=find(lesson,name)
			button.grab_focus() # the keyboard's way; the page scrolls to it
			for frame in 3: await process_frame
			if not Rect2(Vector2.ZERO,Vector2(lesson.size)).encloses(button.get_global_rect()): printerr(lesson.size," ",button.get_global_rect()," ",button.has_focus())
			check(button.has_focus() and Rect2(Vector2.ZERO,Vector2(lesson.size)).encloses(button.get_global_rect()),"%s is in sight at %s in Spanish with large text" % [name,size])
		lesson.queue_free()
		for frame in 2: await process_frame
	L.select_locale("en")
	game.free()
	if failures.is_empty(): print("PASS: ten lessons end with a task for the learner's own workplace, on one page, with the notes in the private journal.")
	quit(0 if failures.is_empty() else 1)
