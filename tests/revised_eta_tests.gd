extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")

func _initialize() -> void:
	var source=FileAccess.get_file_as_string("res://Training/revised-eta.json")
	var normal_result=Scenario.parse(source)
	assert(normal_result.has("model"),str(normal_result))
	var normal=normal_result.model
	var express=normal.copy_model()
	normal.buy_material(1,0)
	express.buy_material(1,1)
	for minute in range(Scenario.Model.SHIFT_LENGTH):
		normal.tick()
		express.tick()
	assert(normal.validate_state() and express.validate_state())
	assert(normal.on_time()==2 and express.on_time()==4)
	assert(normal.s.jobs[1].finished==130 and express.s.jobs[1].finished==87)
	assert(normal.s.jobs[3].finished==153 and express.s.jobs[3].finished==133)
	assert(is_equal_approx(normal.s.cash-express.s.cash,210.0))
	print("PASS: The revised ETA shows the Express premium, disruption timing and both customer commitments.")
	quit()
