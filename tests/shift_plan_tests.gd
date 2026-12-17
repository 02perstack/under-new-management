extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const ShiftPlan=preload("res://game/ui/shift_plan_ui.gd")

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var plan=Model.new()
	var baseline=plan.copy_model()
	plan.set_crew_plan([1,-1,-1])
	assert(plan.set_crew_plan([3,-1,-1]).contains("not qualified"))
	plan.tick()
	baseline.tick()
	assert(plan.s.stations[0].busy==1)
	assert(baseline.s.stations[0].busy==0)
	var fallback=Model.new()
	fallback.set_crew_plan([1,-1,-1])
	fallback.s.workers[1].break_until=12
	fallback.tick()
	assert(fallback.s.stations[0].busy==0)
	assert(fallback.validate_state())
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	var dialog=ShiftPlan.new()
	game.add_child(dialog)
	dialog.setup(func(): return game.model,func(): game.running=false,game.refresh,game.set_status)
	dialog.open_plan()
	assert(dialog.summary.text.contains("Cutting: 2 qualified"))
	assert(dialog.pickers[0].get_selected_id()==0)
	dialog.pickers[0].select(dialog.pickers[0].get_item_index(2))
	dialog.save_plan()
	assert(game.model.preferred_worker(0)==1)
	# #1041: the shift plan sets the shift-change time the locker room shortens.
	dialog.open_plan()
	assert(dialog.shift_change.value==0)
	dialog.shift_change.value=12
	dialog.save_plan()
	assert(game.model.s.shift_change_minutes==12)
	dialog.open_plan()
	assert(dialog.shift_change.value==12)
	dialog.shift_change.value=0
	dialog.save_plan()
	assert(not game.model.s.has("shift_change_minutes"))
	print("PASS: crew preference, qualified fallback, rejected invalid plan, Ghost isolation and shift-change time.")
	quit()
