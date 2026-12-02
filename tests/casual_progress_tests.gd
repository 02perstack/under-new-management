extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var progress=ConfigFile.new()
	progress.set_value("best_minutes","Casual Factory",135)
	assert(progress.save(game.shell.CASUAL_PROGRESS_PATH)==OK)
	game.shell.open_casual_start()
	var cards=game.shell.menu_box.find_children("*","Button",true,false)
	assert(cards.any(func(card): return card.text.begins_with("First Workshop") and card.text.contains("Best finish: 135m.")))
	game.shell.record_casual_result("First Workshop",160)
	assert(progress.load(game.shell.CASUAL_PROGRESS_PATH)==OK)
	assert(progress.get_value("best_minutes","First Workshop")==135)
	game.shell.record_casual_result("First Workshop",120)
	assert(progress.load(game.shell.CASUAL_PROGRESS_PATH)==OK)
	assert(progress.get_value("best_minutes","First Workshop")==120)
	assert(game.shell.casual_best_minutes(progress,"First Workshop")==120)
	assert(progress.get_value("best_minutes","Casual Factory")==135)
	print("PASS: First Workshop displays the legacy best and retains the faster time after writing the canonical key.")
	quit()

