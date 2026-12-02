extends SceneTree

const Model=preload("res://game/sim/simulation.gd")

func _initialize() -> void:
	var standard=Model.new()
	var plan=standard.copy_model()
	assert(plan.toggle_constraint_release().contains("Assembly"))
	standard.tick()
	plan.tick()
	assert(standard.s.released==4 and plan.s.released==2,"Constraint release limits queued work ahead of Assembly.")
	assert(plan.reason(plan.s.jobs[2]).contains("Assembly release buffer"))
	for minute in range(100):
		plan.tick()
	assert(plan.s.released>2 and plan.s.completed>0,"Progress frees release slots.")
	var blocked=Model.new()
	blocked.toggle_constraint_release()
	blocked.s.stations[2].outages=[[0,12]]
	assert(blocked.constraint_release_summary().contains("Inspection"))
	assert(blocked.copy_model().s.release_rule=="Constraint")
	blocked.toggle_constraint_release()
	assert(blocked.constraint_release_summary().begins_with("Standard"))
	print("PASS: constraint selection, release buffer, progress, and default release.")
	quit()
