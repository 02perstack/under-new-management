extends SceneTree
const SeededChallenge=preload("res://game/sim/seeded_challenge.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const ContentPack=preload("res://game/sim/content_pack.gd")

func _initialize() -> void: call_deferred("run")

func find_button(node: Node, title: String):
	if node is Button and node.text==title: return node
	for child in node.get_children():
		var found=find_button(child,title)
		if found!=null: return found
	return null

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.open_casual_start()
	# Mode cards use child labels; invoke the same public screen and actual start button.
	game.shell.open_seeded_challenge()
	assert(game.shell.screen=="seeded_challenge")
	var start=find_button(game.shell,"Start this seed")
	assert(start!=null)
	start.pressed.emit()
	assert(game.model.s.workplace.seeded_challenge.seed==1)
	assert(game.ghost.s==game.model.s)
	game.open_save_panel(true)
	assert(find_button(game.save_panel,"Export portable save…")!=null)
	assert(find_button(game.save_panel,"Import portable save…")!=null)
	var text: String=game.portable_save_text()
	game.restore_save_data(game.parse_save_text(text))
	assert(game.model.s.workplace.seeded_challenge.seed==1)
	for i in 300:
		game.model.tick()
		game.ghost.tick()
	game.show_report()
	assert(game.report_text.text.contains("result recorded in local rankings"))
	assert(not SeededChallenge.rankings(1).is_empty())
	var pack={"format":"work-in-motion-content-pack","version":1,"id":"ui-test-pack","name":"UI Test Pack", "scenarios":[{"id":"case-one","name":"Installed UI Case","scenario":JSON.parse_string(ScenarioIo.template())}]}
	assert(not ContentPack.install(JSON.stringify(pack)).has("error"))
	game.open_workshop_library()
	var library: ConfirmationDialog
	for child in game.get_children():
		if child is ConfirmationDialog and child.title=="Workshop scenario library": library=child
	assert(library!=null and find_button(library,"Import scenario pack…")!=null)
	var picker: OptionButton
	for child in library.get_children():
		if child is VBoxContainer:
			for control in child.get_children():
				if control is OptionButton and control.name=="CasePicker": picker=control
	assert(picker!=null)
	var index: int=-1
	for i in picker.item_count:
		if picker.get_item_text(i)=="Installed UI Case": index=i
	assert(index>=0)
	picker.select(index)
	library.confirmed.emit()
	assert(game.model.s.workplace.name==pack.scenarios[0].scenario.name)
	assert(game.model.s.minute==0 and game.model.validate_state())
	game.queue_free()
	await process_frame
	print("PASS: seed controls start a reproducible case; portable save retains its identity; report records local result; imported pack starts from workshop picker.")
	quit()
