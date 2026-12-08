extends "res://tests/test_case.gd"
## Ghost experiments never change the live business: after a paired run (plain and stressed) both input models
## are byte-identical, the books still balance, and the same run repeated gives the same result.
const Model=preload("res://game/sim/simulation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Ledger=preload("res://game/sim/ledger.gd")

func run() -> void:
	var planned=Model.new()
	planned.start_business(1)
	var reference=planned.copy_model()
	planned.buy_material(0)
	for i in 30: planned.tick()
	var live_before: String=JSON.stringify(planned.s)
	var ref_before: String=JSON.stringify(reference.s)
	var first: Dictionary=Experiment.run(planned,reference,"Isolation","Buy ahead",130)
	var stressed: Dictionary=Experiment.run(planned,reference,"Isolation","Late staff",65,true,true,true)
	check(JSON.stringify(planned.s)==live_before,"a Ghost run leaves the live model unchanged")
	check(JSON.stringify(reference.s)==ref_before,"a Ghost run leaves the baseline model unchanged")
	check(planned.state_problem()=="" and reference.state_problem()=="","both models stay valid: "+planned.state_problem())
	check(Ledger.reconciles(planned.s),"the live books still balance after Ghost runs")
	check(first==Experiment.run(planned,reference,"Isolation","Buy ahead",130),"the same Ghost run repeats exactly")
	check(stressed.trials.size()==first.trials.size(),"stressed and plain runs use the same case count")
	if failures.is_empty(): print("PASS: Ghost runs leave live and baseline models unchanged, valid and balanced, and repeat exactly.")
	quit(1 if not failures.is_empty() else 0)
