extends SceneTree

const Circuit=preload("res://game/sim/industry_campaign.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.open_title()
	var entry: Button=game.shell.menu_box.get_children().filter(func(node): return node is Button and node.text=="Industry Circuit")[0]
	entry.pressed.emit()
	await process_frame
	for stage in Circuit.STAGES.size():
		assert(game.model.s.industry_circuit.stage==stage)
		assert(Circuit.valid(game.model.s) and Circuit.valid(game.ghost.s))
		if stage==1:
			game.model.s.release_paused=true
			run_until_close(game)
			assert(not Circuit.eligibility(game.model).passed)
			assert(game.report_text.text.contains("commitment missed"))
			game.restart()
			assert(game.model.s.industry_circuit.stage==1)
		var model=game.model
		if stage==0: model.s.policy="High value"
		if stage==1: assert(model.set_station_tool_pool(1,0).contains("dedicated tools"))
		run_until_close(game)
		var result=Circuit.eligibility(model)
		assert(result.passed,str(result))
		print("PASS district ",stage,": ",model.on_time()," on time, ",result.paid," paid, $",result.cash)
		if stage<Circuit.STAGES.size()-1:
			var continue_action: Button=game.session_panels.primary_action
			assert(continue_action.visible and continue_action.text.begins_with("Continue to"))
			continue_action.pressed.emit()
			await process_frame
			assert(game.model.s.cash==result.cash)
			assert(game.model.s.industry_circuit.history.size()==stage+1)
			game.load_game(3)
			assert(game.model.s.industry_circuit.stage==stage+1)
		else:
			assert(game.report_text.text.contains("Industry Circuit complete"))
			game.save_game(0,"Complete circuit")
			game.load_game(0)
			game.show_report()
			assert(game.report_text.text.contains("Industry Circuit complete"))
	print("PASS: three districts, failed-district replay, cash carryover, campaign save resume and finale.")
	quit()

func run_until_close(game) -> void:
	while not game.session_ended():
		game.model.tick()
		game.ghost.tick()
	game.show_report()
