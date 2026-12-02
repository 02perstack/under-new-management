extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const CASES=["packaging-changeover","plastics-tooling","assurance-release"]
var failures: int=0

func _initialize() -> void:
	for scenario in CASES:
		run_case(scenario)
	quit(1 if failures else 0)

func check(condition: bool, detail: String) -> void:
	if condition: return
	failures+=1
	printerr(detail)

func run_case(scenario: String) -> void:
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+scenario+".json"))
	if parsed.has("error"):
		check(false,scenario+": "+parsed.error)
		return
	var model=parsed.model
	var alternative=model.copy_model()
	match scenario:
		"packaging-changeover":
			alternative.s.policy="High value"
		"plastics-tooling":
			var change: String=alternative.set_station_tool_pool(1,0)
			print(change)
		"assurance-release":
			var change: String=alternative.set_crew_plan([-1,-1,3])
			print(change)
	for i in range(model.SHIFT_LENGTH):
		model.tick()
		alternative.tick()
		if not model.validate_state() or not alternative.validate_state():
			check(false,scenario+": invariant failed at minute %d" % (i+1))
			return
	var results: Array=[]
	for run in [model,alternative]:
		var finished: Array=[]
		for job in run.s.jobs:
			if not job.has("component_for"): finished.append(job.finished)
		results.append(finished)
		print(scenario,": ",finished," cash ",int(run.s.cash)," travel ",run.s.travel)
		check(finished.all(func(minute): return minute>=0),scenario+": all customer orders must deliver")
	check(results[0]!=results[1],scenario+": choices must produce different delivery outcomes")
