extends "res://tests/test_case.gd"
## #147: the report opens facilitator notes one case at a time (objective, watch-for, questions, worked answer),
## and the workshop library shows a case's objective and watch-for before it starts.

const L=preload("res://game/ui/localization.gd")
const Notes=preload("res://game/sim/teaching_notes.gd")

func find_all(node: Node, type: String, out: Array) -> Array:
	if node.is_class(type): out.append(node)
	for child in node.get_children(): find_all(child,type,out)
	return out

func run() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	game.show_report()
	var link: Button=null
	for node in game.report_links.get_children():
		if node is Button and node.text=="Teaching notes by case": link=node
	check(link!=null,"the report links to the teaching notes")
	if link!=null:
		link.pressed.emit()
		var text: String=game.report_text.text
		var late: Dictionary=Notes.for_scenario("late-kit.json")
		check(text.contains(late.objective) and text.contains(late.example_answer) and text.contains(late.questions[0]),"the late kit's own objective, question and worked answer show")
		check(text.contains(Notes.for_scenario("fit-check.json").example_answer),"a second case in the same file has its own worked answer")
		check(text.contains(Notes.for_scenario("sensible").get("objective","")) or text.contains("Compare a stage-price machine line"),"policy cases show too")
	game.casual_mode.open_workshop_library()
	await process_frame
	var dialog: ConfirmationDialog=null
	for child in game.get_children():
		if child is ConfirmationDialog and child.title=="Workshop scenario library": dialog=child
	check(dialog!=null,"the workshop library opens")
	if dialog!=null:
		var picker: ItemList=dialog.find_child("CasePicker",true,false)
		var index: int=-1
		for i in picker.item_count: if picker.get_item_text(i).get_slice("\n",0)=="The late kit": index=i
		picker.select(index)
		picker.item_selected.emit(index)
		var shown: String=" ".join(find_all(dialog,"Label",[]).map(func(label): return label.text))
		check(shown.contains("Objective: "+Notes.for_scenario("late-kit.json").objective) and shown.contains("Watch for: "),"the library shows the case objective and what to watch for before starting")
		picker.select(0)
		picker.item_selected.emit(0)
		shown=" ".join(find_all(dialog,"Label",[]).map(func(label): return label.text))
		check(not shown.contains("Objective: "),"a case without a note shows only its description")
	if failures.is_empty():
		print("PASS: teaching notes ui %d checks: the report opens per-case notes with worked answers and the library previews objective and watch-for." % checks)
		quit(0)
	else:
		print("FAIL: %d teaching notes ui checks failed." % failures.size())
		quit(1)
