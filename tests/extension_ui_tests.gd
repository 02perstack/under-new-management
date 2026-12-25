extends SceneTree
const SeededChallenge=preload("res://game/sim/seeded_challenge.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const ContentPack=preload("res://game/sim/content_pack.gd")

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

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
	# G-160: what is not a number is refused in words, and Enter starts.
	var box: LineEdit=game.shell.menu_box.find_child("SeedNumber",true,false)
	for wrong in ["-5","abc",""]:
		box.text=wrong
		box.text_changed.emit(wrong)
		assert(start.disabled and game.shell.menu_box.get_children().any(func(node): return node is Label and node.text.contains("up to nine digits")),wrong)
	assert(box.max_length==9)
	box.text="1"
	box.text_changed.emit("1")
	assert(not start.disabled)
	box.text_submitted.emit("1")
	assert(game.model.s.workplace.seeded_challenge.seed==1)
	assert(game.ghost.s==game.model.s)
	# G-161: a seeded shift has a goal on its ticket.
	var aim: Dictionary=load("res://game/ui/job_ticket.gd").objectives(game.model,-1,game.casual_goal,game.casual_goal_met)[0]
	assert(aim.id=="seeded" and aim.target==3 and aim.progress==0 and aim.state=="active",str(aim))
	game.open_save_panel(true)
	assert(find_button(game.save_panel,"Export portable save…")!=null)
	assert(find_button(game.save_panel,"Import portable save…")!=null)
	# An imported save without a name is called unnamed, not left out of the question.
	for named in ["","Night shift"]:
		game.save_name.text=named
		game.import_portable_save()
		var exchange: Node=game.get_children().filter(func(child): return child.get("max_bytes")!=null).back()
		exchange.get_child(0).hide() # the file window closes before the question opens
		exchange.finish({"text":game.portable_save_text()})
		var question: ConfirmationDialog=game.get_children().filter(func(child): return child is ConfirmationDialog and child.title=="Import portable save").back()
		assert(question.dialog_text.begins_with("Open %s at 08:00?" % ("Unnamed shift" if named.is_empty() else named)),question.dialog_text)
		question.free()
	game.save_name.text=""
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
	var picker: ItemList
	for child in library.get_children():
		if child is VBoxContainer:
			for control in child.get_children():
				if control is ItemList and control.name=="CasePicker": picker=control
	assert(picker!=null)
	var index: int=-1
	for i in picker.item_count:
		if picker.get_item_text(i).get_slice("\n",0)=="Installed UI Case": index=i
	assert(index>=0)
	assert(find_button(library,"Remove pack…").disabled and find_button(library,"Save pack to a file…").disabled,"A built-in case has no pack to save or remove.")
	picker.select(index)
	picker.item_selected.emit(index)
	assert(not find_button(library,"Remove pack…").disabled and not find_button(library,"Save pack to a file…").disabled)
	library.confirmed.emit()
	assert(game.model.s.workplace.name==pack.scenarios[0].scenario.name)
	assert(game.model.s.minute==0 and game.model.validate_state())
	await removal(game,pack)
	game.queue_free()
	await process_frame
	print("PASS: seed controls start a reproducible case; portable save retains its identity; report records local result; imported pack starts from workshop picker, is saved to a file and is removed without touching a save (ACC-4042).")
	quit()

func library_of(game):
	var open: Array=game.get_children().filter(func(child): return child is ConfirmationDialog and child.title=="Workshop scenario library" and not child.is_queued_for_deletion())
	return open.back() if not open.is_empty() else null

func select_case(library, name: String) -> bool:
	var picker: ItemList=library.find_child("CasePicker",true,false)
	for i in picker.item_count:
		if picker.get_item_text(i).get_slice("\n",0)!=name: continue
		picker.select(i)
		picker.item_selected.emit(i)
		return true
	return false

## ACC-4042 (#207): the shift started from the pack is saved, the pack is saved to a file and removed after a
## confirmation, and the save is byte for byte the same and still loads.
func removal(game, pack: Dictionary) -> void:
	await process_frame
	for minute in 5:
		game.model.tick()
		game.ghost.tick()
	assert(game.save_game(0,"From the pack"),game.status.text+game.save_problem)
	var saved: PackedByteArray=FileAccess.get_file_as_bytes(game.slot_paths(0)[0])
	game.open_workshop_library()
	var library=library_of(game)
	assert(select_case(library,"Installed UI Case"))
	find_button(library,"Save pack to a file…").pressed.emit()
	var file_dialog: FileDialog=library.find_children("*","FileDialog",true,false)[0]
	assert(file_dialog.current_file=="ui-test-pack.json")
	var target: String=ProjectSettings.globalize_path("user://ui-test-pack.json")
	file_dialog.file_selected.emit(target)
	assert(ContentPack.parse(FileAccess.get_file_as_string(target)).pack.name=="UI Test Pack","The saved file is a pack that Import accepts.")
	await process_frame
	find_button(library,"Remove pack…").pressed.emit()
	var ask: ConfirmationDialog=library.get_children().filter(func(child): return child is ConfirmationDialog)[0]
	assert(ask.dialog_text.contains("Remove UI Test Pack (1 scenario)") and ask.dialog_text.contains("stay in your saves"),ask.dialog_text)
	ask.canceled.emit()
	await process_frame
	assert(ContentPack.load_installed().packs.size()==1,"Cancel keeps the pack.")
	find_button(library,"Remove pack…").pressed.emit()
	library.get_children().filter(func(child): return child is ConfirmationDialog)[0].confirmed.emit()
	await process_frame
	assert(ContentPack.load_installed().packs.is_empty() and not select_case(library_of(game),"Installed UI Case"),"The library opens again without the pack.")
	assert(game.status.text.contains("UI Test Pack is removed"))
	assert(FileAccess.get_file_as_bytes(game.slot_paths(0)[0])==saved,"Removing a pack never touches a save.")
	library_of(game).queue_free()
	game.launch_business(1)
	game.load_game(0)
	assert(game.model.s.workplace.name==pack.scenarios[0].scenario.name and int(game.model.s.minute)==5 and game.model.validate_state(),"The save from the removed pack still opens.")
	DirAccess.remove_absolute(target)
