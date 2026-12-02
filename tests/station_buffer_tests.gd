extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func _initialize() -> void:
	var model=Model.new()
	model.set_station_output_buffer(0,1)
	for worker in model.s.workers:
		worker.skills=[0]
	var blocked=false
	for minute in 180:
		model.tick()
		if model.station_activity(0)=="Blocked output":
			blocked=true
			break
	assert(blocked,"A real cycle completes while the station output buffer is full.")
	var station: Dictionary=model.s.stations[0]
	var job: Dictionary=model.s.jobs[station.blocked_job]
	assert(job.stage==0 and model.station_output_count(0)==1)
	assert(station.busy==-1 and not model.station_available(station))
	assert(model.reason(job).contains("Waiting for space"))
	assert(model.validate_state())
	assert(SaveValidation.check_state(JSON.parse_string(JSON.stringify(model.s))),"A blocked batch passes save validation after serialization.")
	var copy=model.copy_model()
	assert(copy.s.stations[0].blocked_job==job.id)
	model.s.workers[2].skills=[1,2]
	model.s.workers[3].skills=[1,2]
	for minute in 70:
		model.tick()
		if job.status!="Blocked output": break
	assert(job.stage==1 and job.status!="Blocked output")
	assert(copy.s.jobs[job.id].status=="Blocked output")
	assert(model.validate_state())
	print("PASS: finite station output blocks a completed batch, resumes after pickup and preserves Ghost isolation.")
	quit()

