extends "res://tests/test_case.gd"

const Rubric=preload("res://game/sim/run_rubric.gd")

func process_of(level: int) -> Dictionary:
	var p={}
	for c in Rubric.CRITERIA: p[c]={"level":level,"evidence":"fixture evidence for "+c}
	return p

func run() -> void:
	var sound=Rubric.score({"process":process_of(2),"outcome":{"on_time":1,"orders":5}})
	var lucky=Rubric.score({"process":process_of(0),"outcome":{"on_time":5,"orders":5}})
	assert(sound.process.total==100.0 and sound.outcome.score==20.0,"good process, bad luck: process stays high, outcome low")
	assert(lucky.process.total==0.0 and lucky.outcome.score==100.0,"bad process, good luck: process stays low, outcome high")
	assert(sound.process.lines[0].evidence.contains("problem_identification"),"each line carries its evidence")
	var partial=process_of(2)
	partial.erase("reflection")
	var r=Rubric.score({"process":partial})
	assert(r.process.pending and r.process.total==null and r.process.assessed==8 and r.outcome.score==null,"missing is pending/unassessed, never zero")
	assert(Rubric.score({"process":{}}).process.lines[0].level==null)
	var mixed=process_of(2)
	mixed.execution.level=0
	var heavy=Rubric.WEIGHTS.duplicate()
	heavy.execution=Rubric.MAX_WEIGHT
	assert(Rubric.score({"process":mixed},heavy).process.total<Rubric.score({"process":mixed}).process.total,"weights are adjustable")
	heavy.execution=9.0
	assert(Rubric.score({"process":mixed},heavy).error!="","unbounded weight refused")
	assert(Rubric.score({"process":{"reflection":{"level":3}}}).error!="" and Rubric.score({"process":{"reflection":{"level":1.0}}}).error!="","bad level refused")
	assert(Rubric.CRITERIA.size()==9 and Rubric.WEIGHTS.size()==9)
	print("PASS: run rubric process and outcome stay separate")
	quit(0)
