extends SceneTree

const Compare=preload("res://game/ui/ghost_plan_compare.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var baseline=game.Model.new()
	baseline.start_friday()
	while baseline.s.minute<baseline.RUSH_CLOSE-5: baseline.tick()
	game.model=baseline.copy_model()
	game.ghost=baseline.copy_model()
	var alternative=baseline.copy_model()
	alternative.s.cap=2
	var plans=[{"name":"Current release","model":game.model},{"name":"Lower WIP","model":alternative}]
	var dialog=Compare.new()
	game.add_child(dialog)
	dialog.setup(game)
	dialog.popup_centered()
	dialog.run_comparison(game.ghost,plans,6)
	assert(dialog.result_label.text.contains("ends within") and dialog.export_button.disabled)
	dialog.run_comparison(game.ghost,plans,5)
	for frame in 20:
		if not dialog.active: break
		await process_frame
	assert(not dialog.active and not dialog.export_button.disabled)
	assert(dialog.result_label.text.contains("Lower WIP"))
	assert(game.model.s==baseline.s and game.ghost.s==baseline.s)
	dialog.run_comparison(game.ghost,plans,5)
	assert(dialog.active)
	dialog.canceled.emit()
	await process_frame
	await process_frame
	assert(not is_instance_valid(dialog) and game.model.s==baseline.s and game.ghost.s==baseline.s)
	game.queue_free()
	await process_frame
	print("PASS: Rush comparison rejects an overrun, finishes a valid comparison, and cancels without changing either factory.")
	quit()
