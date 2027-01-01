extends "res://tests/test_case.gd"
## HC-43 (#52): one validator names the rule a broken state or save breaks. Each case corrupts one rule in a
## copy of a running business shift and expects state_problem() or SaveValidation.problem() to name it.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")

## #2156: the seed of the generated cases. The same seed gives the same cases on every computer.
const SEED=2156
const CASES=40
const STEPS=14
const OPS=["buy","hold","scrap","upgrade","train","cash","post","tick"]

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
	generated_cases()
	if failures.is_empty():
		print("PASS: %d generated cases from seed %d keep goods and money whole and change nothing when refused; state_problem() and SaveValidation.problem() accept a running shift and name the broken rule for negative stock, mismatched receivables, a false completed count, two workers on one job, a broken system record and a crafted save mode." % [CASES,SEED])
	quit(1 if not failures.is_empty() else 0)

func broken(label: String, corrupt: Callable, expected: String) -> void:
	var model=Model.new()
	model.s=base.duplicate(true)
	corrupt.call(model.s)
	check(model.state_problem()==expected,"%s names its rule: %s" % [label,model.state_problem()])
	check(not model.validate_state(),label+": validate_state() still refuses it")

## #2156: short random runs of real actions on a copy of the running shift, some valid and some not. After every
## step the goods and money rules hold, and an action that took no effect left the state as it was. A failure
## prints the seed and the shortest run of steps that still shows it.
func generated_cases() -> void:
	var random:=RandomNumberGenerator.new()
	random.seed=SEED
	var took:={}
	var refused:={}
	for number in CASES:
		var steps: Array=[]
		for i in STEPS: steps.append([OPS[random.randi_range(0,OPS.size()-1)],random.randi_range(-1,9),random.randi_range(0,5000)])
		if run_case(steps,took,refused).is_empty(): continue
		# The small case may break another rule than the long one did, so its own fault is printed.
		var small: Array=shrink(steps,fault_of)
		check(false,"seed %d, case %d, smallest failing case %s: %s" % [SEED,number,str(small),fault_of(small)])
		return
	for op in ["buy","hold","scrap","upgrade","train","post"]:
		check(took.has(op) and refused.has(op),"the generated cases both do and refuse '%s'" % op)
	# The same steps give the same state, byte for byte.
	var again: Array=[["buy",1,0],["tick",9,0],["hold",0,1],["upgrade",0,0],["tick",9,0]]
	check(JSON.stringify(state_after(again))==JSON.stringify(state_after(again)),"the same steps give the same state")
	# The search itself: a unit that vanishes among other steps is found and cut down to that one step.
	var planted: Array=[["buy",0,0],["tick",3,0],["leak",0,0],["upgrade",1,0]]
	check(not run_case(planted,{},{}).is_empty() and shrink(planted,fault_of)==[["leak",0,0]],"a vanishing unit is found and shrunk: "+str(shrink(planted,fault_of)))
	# "open" only matters while "shut" is there, so it can go only after "shut" has gone.
	var door: Callable=func(steps: Array): return "it leaks" if "leak" in steps and ("open" in steps or not "shut" in steps) else ""
	check(shrink(["shut","open","leak"],door)==["leak"],"a step that became needless is dropped too: "+str(shrink(["shut","open","leak"],door)))

func state_after(steps: Array) -> Dictionary:
	var model=Model.new()
	model.s=base.duplicate(true)
	for step in steps: apply(model,step)
	return model.s

func fault_of(steps: Array) -> String: return run_case(steps,{},{})

## The first broken rule of a run, or "".
func run_case(steps: Array,took: Dictionary,refused: Dictionary) -> String:
	var model=Model.new()
	model.s=base.duplicate(true)
	for step in steps:
		var before: String=JSON.stringify(model.s)
		var effect: bool=apply(model,step)
		if effect: took[step[0]]=true
		else:
			refused[step[0]]=true
			if JSON.stringify(model.s)!=before: return "the refused step %s changed the state" % str(step)
		var fault: String=model.state_problem()
		if fault.is_empty(): fault=Model.Ledger.custody_problem(model.s)
		if fault.is_empty() and not Model.Ledger.reconciles(model.s): fault="cash or receivables differ from the ledger"
		if not fault.is_empty(): return "after %s: %s" % [str(step),fault]
	return ""

## Performs one step and says whether it took effect. Numbers of -1 or past the end are invalid on purpose.
func apply(model,step: Array) -> bool:
	var pick: int=step[1]
	var amount: int=step[2]
	var lots: Array=model.s.supply.get("lots",[])
	var lot: int=-1 if pick<0 else pick%(lots.size()+1)
	match step[0]:
		"buy":
			var orders: int=model.s.supply.incoming.size()
			model.buy_material(-1 if pick<0 else pick%(Model.MATERIALS.size()+1),amount%Model.SUPPLIERS.size())
			return model.s.supply.incoming.size()>orders
		"hold":
			var was: bool=lot>=0 and lot<lots.size() and lots[lot].get("held",false)
			model.set_material_lot_hold(lot,amount%2==1)
			return lot>=0 and lot<lots.size() and model.s.supply.lots[lot].get("held",false)!=was
		"scrap":
			var left: int=lots[lot].remaining if lot>=0 and lot<lots.size() else -1
			model.scrap_held_stock(lot)
			return left>=0 and int(model.s.supply.lots[lot].remaining)<left
		"upgrade":
			var index: int=-1 if pick<0 else pick%(model.s.stations.size()+1)
			var money: float=model.s.cash
			model.upgrade_equipment(index)
			return float(model.s.cash)!=money
		"train":
			var index: int=maxi(pick,0)%model.s.workers.size()
			var money: float=model.s.cash
			model.train(index)
			return float(model.s.cash)!=money
		"cash":
			set_cash(model,amount)
		"post":
			# Unbalanced when the pick is odd, and a second post under one name is refused too.
			var lines: Array=[{"account":"equity","debit_cents":amount+1,"credit_cents":0},{"account":"payables","debit_cents":0,"credit_cents":amount+1+(pick&1)}]
			return Model.Ledger.post(model,lines,{"minute":model.s.minute,"kind":"case","ref":str(pick/4)}).is_empty()
		"tick":
			for i in maxi(pick,0)*3+1: model.tick()
		"leak":
			model.s.supply.stock[0]-=1
	return true

## Drops one step at a time while the run still fails, and starts again until no step can go.
func shrink(steps: Array,find: Callable) -> Array:
	var small: Array=steps.duplicate(true)
	while true:
		var before: int=small.size()
		for i in range(before-1,-1,-1):
			var trial: Array=small.duplicate(true)
			trial.remove_at(i)
			if not find.call(trial).is_empty(): small=trial
		if small.size()==before: break
	return small
