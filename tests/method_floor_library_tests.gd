extends "res://tests/test_case.gd"
## ACC-900: every Training/method-*.json practice floor starts from the Workshop scenario library under its problem
## title, and neither the library entry nor the loaded floor's name gives away the method. Seven are then passed
## with the desk buttons; the 5S page does not open on its floor (production_surface.gd, #240), so it is not walked.

const L=preload("res://game/ui/localization.gd")
const Cases=preload("res://game/sim/name_after_cases.gd")
const METHOD_WORDS=["statistical process","spc","kanban","heijunka","standard work","standardized work","5s","poka","kaizen","gemba"]

func unnamed(text: String) -> bool:
	return METHOD_WORDS.all(func(word): return not text.to_lower().contains(word))

func open_library(game) -> ConfirmationDialog:
	game.open_workshop_library()
	for child in game.get_children():
		if child is ConfirmationDialog and child.title=="Workshop scenario library" and not child.is_queued_for_deletion(): return child
	return null

func press(game, prefix: String) -> bool:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text.begins_with(prefix):
			node.pressed.emit()
			return true
	return false

func desk(game, pages: Array) -> void:
	game.handle_game_menu(16)
	for page in pages: check(press(game,page),"the desk offers "+page)

## Only buttons a player has, plus the clock: each case is passed on its loaded floor, then named.
func pass_from_the_desk(game, id: String) -> void:
	var c: Dictionary=Cases.case_of(id)
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/"+c.scenario)).is_empty(),id+": floor loads")
	match id:
		"spc","kanban","heijunka","standard_work":
			desk(game,["Problems to solve"])
			var offered: Array=game.report_links.get_children().filter(func(n): return n is Button and not n.is_queued_for_deletion()).map(func(n): return n.text)
			for option in c.options:
				if not Cases.done(game.model,id) and option.label in offered: press(game,option.label)
		"poka_yoke":
			desk(game,["Quality gates"])
			check(press(game,"Fit a "),id+": a device can be fitted")
			check(press(game,"Challenge the device"),id+": and challenged")
		"kaizen":
			desk(game,["Kaizen event","Add Mara","Add Jules","Open the time-boxed event"])
			for item in ["old vice","rags"]:
				for step in ["Observe "+item,"Plan: remove "+item,"Run the planned trial"]: check(press(game,step),id+": "+step)
			for step in ["Update the standard","Report out"]: check(press(game,step),id+": "+step)
			for minute in 481: game.model.tick()
			desk(game,["Kaizen event","Follow up a shift later"])
		"gemba":
			desk(game,["Gemba walk","Start at the customer promise","Go to the waiting order"])
			for minute in 200:
				if game.model.Receiving.ready(game.model.s.supply.receiving.dock,game.model.s.minute): break
				game.model.tick()
			check(game.model.check_in_delivery(7,0).contains("7 of 10"),id+": the delivery is checked in")
			desk(game,["Gemba walk","Go to the receiving dock","Go to the machine"])
			var data: Dictionary=game.model.GembaWalk.data()
			for prompt in data.prompts:
				if prompt.id=="need": check(press(game,prompt.text),id+": ask what is needed")
			for hypothesis in data.hypotheses:
				if hypothesis.id=="materials": check(press(game,"I think: "+hypothesis.text),id+": hypothesis")
			check(press(game,"Check the hypothesis"),id+": verified")
			for action in data.actions:
				if action.id=="release": check(press(game,"Agree within 60 min: "+action.text),id+": action agreed")
			for minute in 61: game.model.tick()
			desk(game,["Gemba walk","Return to the order"])
	if not Cases.done(game.model,id) and not c.has("options"):
		desk(game,["Problems to solve"])
		check(press(game,"Check my work"),id+": work can be checked")
	check(Cases.done(game.model,id),id+": passed and named from the player's buttons")
	await process_frame

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var files: Array=Array(DirAccess.get_files_at("res://Training")).filter(func(f): return f.begins_with("method-") and f.ends_with(".json"))
	check(files.size()>=8,"the practice floors are found")
	for file in files:
		var found: Array=Cases.cases().filter(func(c): return c.scenario==file)
		check(found.size()==1,file+": has one case to list it by")
		if found.size()!=1: continue
		var library: ConfirmationDialog=open_library(game)
		var body: Node=library.find_children("*","VBoxContainer",false,false)[0]
		var picker: ItemList=body.find_child("CasePicker",false,false)
		var briefing: Label=body.find_children("*","Label",false,false)[0]
		var index: int=-1
		for i in picker.item_count:
			if picker.get_item_text(i).get_slice("\n",0)==found[0].title: index=i
		check(index>=0,file+": listed in the library under its problem title")
		if index<0:
			library.free()
			continue
		picker.select(index)
		picker.item_selected.emit(index)
		check(briefing.text.contains(L.dynamic(found[0].problem)) and unnamed(picker.get_item_text(index).get_slice("\n",0)+briefing.text),file+": the entry shows the problem, not the method")
		library.confirmed.emit()
		var floor_name: String=JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+file)).name
		check(game.model.s.workplace.name==floor_name and Cases.active(game.model)==[found[0].id],file+": starting it loads the floor with its case open")
		check(unnamed(floor_name),file+": the floor's name does not give away the method")
		await process_frame
	for id in ["spc","kanban","heijunka","standard_work","poka_yoke","kaizen","gemba"]: await pass_from_the_desk(game,id)
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("PASS: method floor library %d checks: ACC-900 every practice floor starts from the workshop library, unnamed; seven passed from the desk." % checks)
	quit(1 if not failures.is_empty() else 0)
