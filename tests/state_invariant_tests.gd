extends "res://tests/test_case.gd"
## HC-43 (#52): one validator names the rule a broken state or save breaks. Each case corrupts one rule in a
## copy of a running business shift and expects state_problem() or SaveValidation.problem() to name it.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")

var base: Dictionary

func run() -> void:
	Model.check_every_minute=true
	var model=Model.new()
	model.start_business(1)
	while model.s.minute<model.shift_start()+60: model.tick()
	base=model.s
	check(model.state_problem()=="","a running business shift is valid: "+model.state_problem())
	check(Save.problem(base)=="","its save is valid: "+Save.problem(base))
	broken("negative stock",func(s): s.supply.stock[0]=-1,"%s stock is negative." % Model.MATERIALS[0])
	broken("receivables that do not match the jobs",func(s): s.finance.receivables+=1,"Receivables or collections do not match the jobs.")
	broken("a completed count with no delivery",func(s): s.completed+=1,"Delivered jobs do not match the completed count.")
	var holder: int=base.workers.find_custom(func(w): return w.job>=0)
	check(holder>=0 and holder<base.workers.size()-1,"a worker holds a job and has a later colleague")
	if holder>=0 and holder<base.workers.size()-1:
		broken("two workers on one job",func(s): s.workers[holder+1].job=s.workers[holder].job,"Two workers hold the same job.")
	# #79: each game system is registered once, and a broken system record names its system.
	var names: Array=Model.systems().map(func(system): return system.name)
	check(names.size()==Model.systems().size() and names.all(func(n): return names.count(n)==1),"every registered system has its own name")
	check(names.back()=="site placement","SitePlacement is checked last")
	broken("a receipt that moved a missing order",func(s): s.supply.get_or_add("receiving",{}).get_or_add("receipts",[]).append({"schedule_impact":[s.jobs.size()]}),"The receiving schedule record is invalid.")
	var save: Dictionary=base.duplicate(true)
	save.mode="nonsense"
	check(Save.problem(save)=="The saved mode does not match its records.","a crafted mode names its rule: "+Save.problem(save))
	check(not Save.check_state(save),"check_state still refuses it")
	if failures.is_empty():
		print("PASS: state_problem() and SaveValidation.problem() accept a running shift and name the broken rule for negative stock, mismatched receivables, a false completed count, two workers on one job, a broken system record and a crafted save mode.")
	quit(1 if not failures.is_empty() else 0)

func broken(label: String, corrupt: Callable, expected: String) -> void:
	var model=Model.new()
	model.s=base.duplicate(true)
	corrupt.call(model.s)
	check(model.state_problem()==expected,"%s names its rule: %s" % [label,model.state_problem()])
	check(not model.validate_state(),label+": validate_state() still refuses it")
