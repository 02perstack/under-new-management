extends "res://tests/test_case.gd"
## ACC-6133 (#1741): cover with an own share and a limit, rare losses that reach the ledger, and the same ten years with
## and without cover.
const Model=preload("res://game/sim/simulation.gd")
const Insurance=preload("res://game/sim/insurance.gd")
const Calendar=preload("res://game/sim/cash_calendar.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func run() -> void:
	terms()
	losses()
	decade()
	survival()
	saves()
	if failures.is_empty(): print("PASS: insurance %d checks: covers with limits, rare losses, ten years both ways." % checks)
	quit(1 if not failures.is_empty() else 0)

func shop():
	var model=Model.new()
	model.start_business(1,1,false)
	model.s.class_seed=5
	return model

func terms() -> void:
	check(Insurance.KINDS.size()==4 and Insurance.pays("fire")==20000 and Insurance.pays("claim")==8000,"a limit caps what the insurer pays")
	check(Insurance.pays("machine")==2200 and Insurance.pays("theft")==700,"the own share stays with the firm")
	for kind in Insurance.KINDS:
		var row: Dictionary=Insurance.KINDS[kind]
		check(row.premium*Insurance.YEAR>Insurance.pays(kind)*row.percent/100.0,"%s: over many years a premium costs more than it brings back" % kind)
	var model=shop()
	var cash: float=model.s.cash
	for shift in range(2,200):
		model.s.business.shift=shift
		Insurance.next_shift(model)
	check(is_equal_approx(model.s.cash,cash),"nothing happens before the owner decides")
	check(Insurance.toggle(model,"fire")=="This cover starts with the next shift." and Insurance.book(model).covers==["fire"],"a cover is chosen")
	check(Calendar.plan(model,true).rows.filter(func(row): return row.kind=="insurance").size()==29,"its premium is in the six weeks")
	check(Insurance.toggle(model,"fire")=="This cover ends with the shift." and Insurance.book(model).covers.is_empty(),"and given up")
	check(Insurance.toggle(model,"flood")=="Insurance is for a campaign or sandbox business.","an unknown kind is refused")

## Plays the change of shift for a year count and holds the till against the record.
func losses() -> void:
	for covers in [[],["fire","claim","machine","theft"]]:
		var model=shop()
		set_cash(model,500000)
		Insurance.open(model)
		for kind in covers: Insurance.toggle(model,kind)
		var cash: float=model.s.cash
		var upkeep: int=Ledger.balance(model,"upkeep")
		for shift in range(2,162):
			model.s.business.shift=shift
			Insurance.next_shift(model)
		var log: Array=Insurance.book(model).log
		check(log.size()>=3 and log.size()<=35,"rare losses happen in ten years: %d" % log.size())
		var cost: int=log.reduce(func(sum,row): return sum+row[2]-row[3],0)+160*covers.reduce(func(sum,kind): return sum+Insurance.KINDS[kind].premium,0)
		check(is_equal_approx(model.s.cash,cash-cost),"the till paid the losses, less the insurer's part, and the premiums")
		check(Ledger.balance(model,"upkeep")==upkeep+cost*100 and Ledger.reconciles(model.s) and Ledger.valid_journal(model.s),"through the ledger")
		check(log.all(func(row): return row[3]==(Insurance.pays(row[1]) if row[1] in covers else 0)),"the insurer pays for covered kinds only")

func decade() -> void:
	var all: Array=Insurance.KINDS.keys()
	var one: Dictionary=Insurance.ten_years(7,all)
	check(one==Insurance.ten_years(7,all),"the same ten years come again")
	check(one.events==Insurance.ten_years(7,[]).events and Insurance.ten_years(7,[]).with==one.without,"the same losses hit with and without cover")
	var dearer: int=0
	var calmer: int=0
	var fires: int=0
	var quiet: int=0
	for run_seed in 300:
		var years: Dictionary=Insurance.ten_years(run_seed,["fire","claim"])
		var paid: int=years.with.reduce(func(sum,cost): return sum+cost,0)
		var alone: int=years.without.reduce(func(sum,cost): return sum+cost,0)
		if paid>alone: dearer+=1
		if years.with.max()<years.without.max(): calmer+=1
		if years.events.any(func(event): return event[1]=="fire"): fires+=1
		quiet+=years.quiet
	check(dearer>150,"in most decades cover costs more in all: %d of 300" % dearer)
	check(calmer>100,"but it often softens the worst year: %d of 300" % calmer)
	check(fires>60 and fires<140,"a fire comes in about a third of the decades: %d of 300" % fires)
	check(quiet>300,"some years are quiet: %d of 3000" % quiet)

func survival() -> void:
	var model=shop()
	set_cash(model,5000)
	check(Insurance.ends_firm(model,"fire",false) and not Insurance.ends_firm(model,"fire",true)==(5000+int(model.s.finance.receivables)>=4000),"a fire ends a small firm without cover, not with it")
	check(not Insurance.ends_firm(model,"theft",false),"a theft does not")
	set_cash(model,50000)
	check(not Insurance.ends_firm(model,"fire",false),"a rich firm can carry a fire")

func saves() -> void:
	var model=shop()
	Insurance.toggle(model,"claim")
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	check(model.s.journal.any(func(entry): return str(entry.ref).begins_with("premium:claim:2")) if model.s.has("journal") else Ledger.reconciles(model.s),"the change of shift takes the premium")
	Insurance.strike(model,"claim")
	check(str(model.s.events[0]).contains("the insurer pays") and model.state_problem()=="","a loss is told and the books agree: "+model.state_problem())
	var state: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(state)=="","a save with cover loads: "+SaveValidation.problem(state))
	state.business.insurance.covers=["flood"]
	check(not Insurance.valid_state(state),"a broken record is refused")
	var role=shop()
	role.s.business.authored_day="x"
	check(Insurance.open(role)=="Insurance is for a campaign or sandbox business.","a role day has no insurance")
