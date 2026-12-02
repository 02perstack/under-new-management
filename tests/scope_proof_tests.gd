extends SceneTree
## ACC-078: proofs for two checklist targets the owner kept small in v1 (harness/scope-decisions.json,
## SD-2026-11-19-11). "Skill trees" maps to crew qualifications and development goals; "Research and
## development" maps to Mk 2/Mk 3 equipment upgrades and catalogue price tiers. Model-level proofs of
## unlocks and progression; the player-facing dialogs are covered by crew_development_tests.gd and
## the build catalogue suites.

const Model=preload("res://game/sim/simulation.gd")
const Crew=preload("res://game/sim/people.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Balance=preload("res://game/sim/economy_balance.gd")

var failures: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func run() -> void:
	qualifications_unlock_in_order()
	development_goals_need_a_qualification_and_progress()
	mk_upgrades_progress_to_mk3()
	catalogue_tiers_unlock_through_earnings()
	if failures.is_empty():
		print("PASS: skill tree — qualifications unlock stage by stage through training, development goals unlock with a qualification and progress to a reviewed follow-up; research — Mk 2 and Mk 3 upgrades cost more, commission, run 15% faster per level and stop at Mk 3; catalogue tiers rise in price and capability and the premium line is earned, not given.")
	quit(1 if not failures.is_empty() else 0)

func shop() -> Model:
	var model=Model.new()
	model.start_business(1,1,false)
	return model

## A course starts once the person has finished the job in hand.
func train_when_free(model, index: int) -> String:
	var message: String=model.train(index)
	for minute in 120:
		if not message.begins_with("Training requires an available worker"): break
		model.tick()
		message=model.train(index)
	return message

func finish_training(model, index: int) -> void:
	for minute in 120:
		if model.s.workers[index].training<=0: return
		model.tick()

## Skill tree: each course teaches the person's first missing workplace stage, so qualifications open
## in a fixed order (the tree's branches); a fully qualified person has nothing left to unlock.
func qualifications_unlock_in_order() -> void:
	var model=shop()
	var index: int=-1
	for i in model.s.workers.size():
		var missing: Array=model.workplace_stages().filter(func(k): return k not in model.s.workers[i].skills)
		if missing.size()>=2 and index<0: index=i
	check(index>=0,"precondition: someone lacks at least two workplace qualifications")
	if index<0: return
	var worker: Dictionary=model.s.workers[index]
	var unlocked: Array=[]
	for course in 4:
		var missing: Array=model.workplace_stages().filter(func(k): return k not in worker.skills)
		if missing.is_empty():
			check(train_when_free(model,index)=="Already qualified for every process in this workplace.","a fully qualified person has nothing left to unlock")
			break
		model.s.cash=maxf(model.s.cash,1000.0)
		var message: String=train_when_free(model,index)
		check(message.begins_with("Training started") and int(worker.train_kind)==int(missing[0]),"course %d teaches the next stage in order (%s)" % [course+1,Model.TYPES[int(missing[0])]])
		check(int(missing[0]) not in worker.skills,"the stage is locked until the course ends")
		finish_training(model,index)
		check(int(missing[0]) in worker.skills,"finishing the course unlocks %s" % Model.TYPES[int(missing[0])])
		unlocked.append(int(missing[0]))
	var sorted: Array=unlocked.duplicate(); sorted.sort()
	check(unlocked.size()>=2 and unlocked==sorted,"qualifications unlocked in stage order: %s" % str(unlocked))
	check(model.validate_state(),"the trained crew validates")

## Development goals: a goal is only available for a held qualification (the next tier of the tree)
## and progresses with recorded operations to a reviewed follow-up.
func development_goals_need_a_qualification_and_progress() -> void:
	var model=shop()
	var index: int=0
	var worker: Dictionary=model.s.workers[index]
	var locked: Array=model.workplace_stages().filter(func(k): return k not in worker.skills)
	check(not locked.is_empty(),"precondition: the first person lacks a qualification")
	if not locked.is_empty():
		check(Crew.start_development_goal(model,index,int(locked[0])).contains("qualify"),"a goal for an unheld stage stays locked")
	var reached: bool=false
	for kind in worker.skills.duplicate():
		var trial=shop()
		var person: Dictionary=trial.s.workers[index]
		check(Crew.start_development_goal(trial,index,int(kind)).contains("set a goal"),"a goal for a held qualification unlocks (%s)" % Model.TYPES[int(kind)])
		check(Crew.review_development_goal(trial,index,"Too early").contains("Finish"),"an unfinished goal cannot be reviewed")
		Balance.order_to_target(trial,0,16)
		for minute in Model.SHIFT_LENGTH:
			if person.development_goals[0].evidence.size()>=Crew.DEVELOPMENT_TARGET: break
			Balance.maintain(trial)
			trial.tick()
		if person.development_goals[0].evidence.size()>=Crew.DEVELOPMENT_TARGET:
			check(Crew.review_development_goal(trial,index,"Ready for the next process.").contains("recorded"),"a finished goal is reviewed")
			check(Crew.start_development_goal(trial,index,int(kind)).contains("set a goal"),"after review the next goal can start")
			check(trial.validate_state(),"the development record validates")
			reached=true
			break
	check(reached,"working a shift completes a development goal (%d operations)" % Crew.DEVELOPMENT_TARGET)

## Research and development: Mk 2 and Mk 3 upgrades cost more at each level, take commissioning time,
## cut processing time by 15% a level and stop at Mk 3; what was spent is invested value.
func mk_upgrades_progress_to_mk3() -> void:
	var model=shop()
	var station: Dictionary=model.s.stations[0]
	var job: Dictionary=model.s.jobs[0].duplicate(true)   # a Cutting operation, kept as it was at minute 0
	var base: int=model.station_processing_time(station,job)
	var paid: Array=[]
	for level in [2,3]:
		for minute in 120:
			if model.station_available(station): break
			model.tick()
		var cost: int=model.equipment_upgrade_cost(station)
		check(model.equipment_upgrade_quote(0).contains("Mk %d" % level),"the next research step is Mk %d" % level)
		var cash: float=model.s.cash
		check(model.upgrade_equipment(0).contains("Mk %d" % level) and roundi(cash-model.s.cash)==cost,"Mk %d bought for $%d" % [level,cost])
		check(int(station.fixture_ready)>model.s.minute and not model.station_available(station),"Mk %d commissions before use" % level)
		check(model.station_processing_time(station,job)==maxi(1,ceili(base*(1.0-0.15*(level-1)))),"Mk %d runs %d%% faster" % [level,15*(level-1)])
		paid.append(cost)
	check(paid.size()==2 and paid[1]>paid[0],"Mk 3 costs more than Mk 2 ($%d vs $%d)" % [paid[0],paid[1]])
	check(model.equipment_upgrade_quote(0)=="Equipment fully upgraded","Mk 3 is the top of the tree")
	check(model.upgrade_equipment(0)=="Equipment fully upgraded.","no upgrade past Mk 3")
	check(int(station.get("upgrade_spend",0))==paid[0]+paid[1],"the research spend is the machine's invested value")
	check(model.validate_state(),"the upgraded line validates")

## Catalogue tiers: for every core stage the cheapest, median and premium machines rise in price, and
## the premium tier offers more capability than the cheapest. No campaign start affords the premium
## core line; a sensible business earns it by the time it fulfils the contract.
func catalogue_tiers_unlock_through_earnings() -> void:
	for kind in 3:
		var band: Dictionary=Balance.price_band(kind)
		check(int(band.low)<int(band.mid) and int(band.mid)<int(band.high),"%s tiers rise in price ($%d / $%d / $%d)" % [Model.TYPES[kind],band.low,band.mid,band.high])
		var low: Dictionary=Balance.band_machine(kind,"low")
		var high: Dictionary=Balance.band_machine(kind,"high")
		check(float(high.max_kg)>float(low.max_kg) or float(high.minutes)<float(low.minutes),"%s premium tier (%s) outperforms the cheapest (%s)" % [Model.TYPES[kind],high.name,low.name])
	var premium_line: int=Balance.line_cost([0,1,2],"high")
	for origin in Model.START_CASH.size():
		for difficulty in Model.DIFFICULTIES.size():
			var model=Model.new()
			model.start_business(origin,difficulty,true)
			check(model.s.cash<premium_line,"origin %d %s starts below the premium line ($%d < $%d)" % [origin,Model.DIFFICULTIES[difficulty],int(model.s.cash),premium_line])
	var run_entry: Dictionary=Balance.run_campaign(0,0,"sensible")
	check(run_entry.goal and run_entry.end_cash>=premium_line,"a sensible empty-site business earns the premium line by its goal ($%d ≥ $%d)" % [run_entry.end_cash,premium_line])
