extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Validation=preload("res://game/sim/save_validation.gd")

func _initialize() -> void:
	var data=JSON.parse_string(Scenario.template())
	data.stations[0].tool_pool=1
	data.stations[1].tool_pool=1
	var model=Scenario.parse(JSON.stringify(data)).model
	assert(model.shared_tool_available(model.s.stations[1]))
	model.tick()
	assert(model.s.stations[0].busy>=0)
	assert(not model.shared_tool_available(model.s.stations[1]))
	assert(model.station_activity(1)=="Waiting for shared tool")
	var saw_second=false
	for step in range(150):
		model.tick()
		assert(Validation.check_state(model.s))
		if model.s.stations[1].busy>=0: saw_second=true
	assert(saw_second,"Shared tool must become available for the downstream operation")
	assert(model.validate_state())
	print("PASS: shared tool reservations serialize operations and release for downstream work.")
	quit()
