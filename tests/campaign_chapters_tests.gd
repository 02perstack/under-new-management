extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Culture=preload("res://game/sim/culture.gd")
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func _initialize() -> void:
	var titles: Array=[]
	for origin in range(3):
		var model=Model.new()
		model.start_business(origin)
		assert(not Chapters.enabled(model))
		Chapters.start(model,0)
		var brief=Chapters.brief(model)
		titles.append(brief.title)
		assert(brief.primary_id==0 and brief.mastery_id==1)
		assert(brief.commitment.contains(model.s.jobs[0].name))
		assert(Chapters.valid_state(model.s))
		assert(Save.check_state(model.s))
		assert(Chapters.valid_state(JSON.parse_string(JSON.stringify(model.s))))
	assert(titles[0]!=titles[1] and titles[1]!=titles[2] and titles[0]!=titles[2])
	var trained=prepare_finale(true)
	var untrained=prepare_finale(false)
	assert(Chapters.brief(trained).description.contains("shortened the scheduled outage from 40 to 30 minutes"))
	assert(not Chapters.brief(untrained).description.contains("shortened the scheduled outage from 40 to 30 minutes"))
	assert(trained.s.stations[1].outages[0]==[25,55])
	assert(untrained.s.stations[1].outages[0]==[25,65])
	var baseline=trained.copy_model()
	while not trained.shift_ended():
		trained.tick()
	Chapters.record_close(trained)
	assert(not trained.s.business.chapters.finished)
	assert(not baseline.s.business.chapters.finished and baseline.s.minute==0)
	assert(trained.next_business_shift().begins_with("New shift"))
	assert(Chapters.brief(trained).id==Chapters.FINALE)
	# Orders left over push the other promises back, never the three of the finale.
	var again: Dictionary=trained.s.business.chapters.current
	assert(trained.s.jobs[again.regular].due==trained.shift_start()+200 and trained.s.jobs[again.regular+1].due>trained.shift_start()+trained.SHIFT_LENGTH)
	assert(trained.s.stations[1].outages==[[245,275]],"Retry uses a new outage and prunes the expired interval.")
	var damaged=trained.s.duplicate(true)
	damaged.business.chapters.current.first_order=damaged.jobs.size()
	assert(not Save.check_state(damaged))
	damaged=trained.s.duplicate(true)
	damaged.business.chapters.best.finale=2
	assert(not Save.check_state(damaged),"A record cannot claim mastery while the campaign is unfinished.")
	var completed=prepare_finale(true)
	completed.s.minute=completed.SHIFT_LENGTH
	completed.s.completed=completed.delivery_target()
	completed.s.jobs[0].finished=120
	completed.s.jobs[0].status="Delivered"
	var supported=prepare_finale(true,0)
	assert(not supported.s.business.chapters.current.has("regular"),"Supported keeps the milder finale.")
	# G-071: the drive alone does not win the district; the regular order the briefing names counts too.
	var regular: int=completed.s.business.chapters.current.regular
	assert(regular not in [0,1] and Chapters.brief(completed).commitment.contains(completed.clock_at(completed.s.jobs[regular].due)))
	assert(not Chapters.result(completed).complete)
	assert(Chapters.trust_outlook(completed).state=="missed")
	completed.s.jobs[regular].status="Delivered"
	completed.s.jobs[regular].finished=completed.s.jobs[regular].due+1
	assert(not Chapters.result(completed).complete)
	completed.s.jobs[regular].finished=completed.s.jobs[regular].due
	assert(Chapters.result(completed).complete)
	# A finale saved before this rule keeps the promise it was opened with.
	var older=completed.copy_model()
	older.s.business.chapters.current.erase("regular")
	older.s.jobs[regular].status="Waiting"
	assert(Chapters.result(older).complete and Chapters.valid_state(older.s))
	older.s.business.chapters.current.regular=older.s.jobs.size()
	assert(not Chapters.valid_state(older.s))
	Chapters.record_close(completed)
	assert(Chapters.valid_state(completed.s))
	assert(Chapters.finale_summary(completed).contains("delivered at minute 120"))
	assert(completed.next_business_shift().begins_with("New shift"))
	assert(Chapters.finale_summary(completed).contains("delivered at minute 120"))
	verify_mastery_rules()
	verify_close_before_bridge_repayment()
	verify_build15()
	verify_unlock_history()
	verify_history()
	print("Chapters build 15A: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: distinct chapter briefs and mastery, conditional finale, persistence, and legacy compatibility; chapter responsibilities, milestones and replay, a finale shaped by earlier choices, constraint-led unlocks, and recoverable default play with closure only in Hard.")
	quit(1 if not failures.is_empty() else 0)

func verify_close_before_bridge_repayment() -> void:
	var model=Model.new()
	model.start_business(2,1,true)
	var brief: Dictionary=Chapters.brief(model)
	for order_id in [brief.primary_id,brief.mastery_id]:
		var order: Dictionary=model.s.jobs[order_id]
		order.status="Delivered"
		order.finished=order.due
		order.paid_at=200
	model.s.completed=model.delivery_target()
	model.s.minute=Model.SHIFT_LENGTH
	model.s.cash=10000
	model.s.business.bridge_due=1000
	var result: Dictionary=Chapters.result(model)
	assert(result.complete and not result.mastered)
	assert(model.next_business_shift().begins_with("New shift"))
	assert(model.s.business.bridge_due==0)
	assert(model.s.business.chapters.best.fabrication==1,
		"Rollover repayment cannot change the mastery result shown at close.")

func verify_mastery_rules() -> void:
	for origin in range(3):
		var model=Model.new()
		model.start_business(origin)
		Chapters.start(model,0)
		var brief=Chapters.brief(model)
		var secondary: Dictionary=model.s.jobs[brief.mastery_id]
		for order_id in [brief.primary_id,brief.mastery_id]:
			var order: Dictionary=model.s.jobs[order_id]
			order.status="Delivered"
			order.finished=order.due
		model.s.completed=model.delivery_target()
		var opening=Chapters.result(model)
		assert(opening.complete and opening.mastery_on_time)
		match origin:
			0:
				assert(brief.mastery.contains("$6500"))
				model.s.cash=6499
				assert(not Chapters.result(model).mastered)
				model.s.cash=6500
				assert(Chapters.result(model).mastered)
			1:
				assert(brief.mastery.contains("fit rework"))
				secondary.reworked=true
				assert(not Chapters.result(model).mastered)
				secondary.erase("reworked")
				assert(Chapters.result(model).mastered)
			2:
				assert(brief.mastery.contains("Collect its invoice"))
				assert(not opening.mastered)
				secondary.paid_at=200
				model.s.business.bridge_due=1
				assert(not Chapters.result(model).mastered)
				model.s.business.bridge_due=0
				assert(Chapters.result(model).mastered)
		assert(not Chapters.result(model).mastery_evidence.is_empty())
		var saved: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		assert(Chapters.valid_state(saved),"Save round-trip preserves the named rule.")
		saved.business.chapters.current.mastery_rule="unknown"
		assert(not Chapters.valid_state(saved))
		saved.business.chapters.current.erase("mastery_rule")
		assert(Chapters.valid_state(saved))
		model.s.business.chapters.current.erase("mastery_rule")
		secondary.reworked=true
		secondary.erase("paid_at")
		model.s.cash=10
		assert(Chapters.result(model).mastered,"Earlier in-flight records keep secondary-order-only scoring.")
		assert(Chapters.result(model).mastery_evidence.is_empty())

func prepare_finale(electrical_mastery: bool, difficulty: int=1):
	var model=Model.new()
	model.start_business(1,difficulty)
	model.s.business.sector=2
	model.s.business.product_plan.sector=2
	model.configure_contract(0)
	Chapters.start(model,0)
	model.s.business.chapters.best.industrial=1
	if electrical_mastery: model.s.business.chapters.best.electrical=2
	model.s.business.chapters.finale_ready=true
	Chapters.open_shift(model,0)
	assert(Chapters.valid_state(model.s))
	return model

# ---------------------------------------------------------------- ACC-227 (PX-052..PX-055, HC-06)

func deliver_chapter(model) -> void:
	var brief: Dictionary=Chapters.brief(model)
	for order_id in [brief.primary_id,brief.mastery_id]:
		var order: Dictionary=model.s.jobs[order_id]
		order.status="Delivered"
		order.finished=order.due
	model.s.completed=model.delivery_target()
	model.s.minute=model.shift_limit()

## campaign_chapters_tests.gd:verify_build15
func verify_build15() -> void:
	# PX-052: each chapter adds a responsibility, and its result shows it exercised.
	var model=Model.new()
	model.start_business(1,1,true)
	check(Chapters.brief(model).responsibility.begins_with("Plan capacity"),"the first chapter adds capacity planning")
	check(not Chapters.result(model).responsibility_met,"nothing planned yet")
	var owner: String=model.s.workers[0].name
	check(not Capital.plan_project(model,"buy",owner).has("error"),"an investment becomes a project")
	var outcome: Dictionary=Chapters.result(model)
	check(outcome.responsibility_met and outcome.responsibility_evidence.begins_with("CP-001"),"the result shows the plan: "+outcome.responsibility_evidence)
	var electrical=Model.new()
	electrical.start_business(1,1,true)
	electrical.s.business.sector=1
	Chapters.open_shift(electrical,0)
	check(Chapters.brief(electrical).responsibility.begins_with("Delegate"),"the second chapter adds delegation")
	electrical.s.stations[0].wear=Model.SERVICE_INTERVAL
	Daily.set_limit(electrical,300)
	electrical.s.stations[0].planned_service=electrical.s.minute+50
	Daily.hold_meeting(electrical)
	check(not Chapters.result(electrical).responsibility_met,"T-011 a meeting that hands out nothing shows nothing")
	electrical.s.stations[0].erase("planned_service")
	Daily.hold_meeting(electrical)
	check(Chapters.result(electrical).responsibility_met,"a routine service delegated inside the limit: "+Chapters.result(electrical).responsibility_evidence)
	var industrial=Model.new()
	industrial.start_business(1,1,true)
	industrial.s.business.sector=2
	industrial.s.business.product_plan.sector=2
	Chapters.open_shift(industrial,0)
	industrial.s.stations[1].broken=true
	Daily.hold_meeting(industrial)
	check(not Chapters.result(industrial).responsibility_met,"monitoring needs a review")
	Daily.review_actions(industrial)
	check(not Chapters.result(industrial).responsibility_met,"T-011 looking at open actions is not following them up")
	industrial.s.stations[1].broken=false
	Daily.review_actions(industrial)
	check(Chapters.result(industrial).responsibility_met and Chapters.brief(industrial).responsibility.begins_with("Monitor"),"the third chapter monitors the floor through reviewed actions")
	# PX-053: milestones keep crew and customers through save and reload; completed chapters replay.
	deliver_chapter(model)
	check(model.next_business_shift().begins_with("New shift"),"the first chapter closes")
	var milestones: Array=model.s.business.chapters.get("milestones",[])
	check(milestones.size()==1 and milestones[0].kind=="fabrication" and owner in milestones[0].crew and not milestones[0].replay,"the milestone keeps the chapter and crew: "+str(milestones))
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and Chapters.valid_state(restored) and JSON.stringify(restored.business.chapters.get("milestones",[]))==JSON.stringify(Save.normalize(JSON.parse_string(JSON.stringify(milestones)))),"milestones survive save and reload")
	# Crafted saves with wrong crew or customer element types are rejected.
	var crafted_bad: Array=[[7],[null],[["Mara"]],[{"name":"Mara"}],[""],["   "],["x".repeat(Chapters.MAX_NAME_LENGTH+1)]]
	for field in ["crew","customers"]:
		for bad in crafted_bad:
			var crafted: Dictionary=JSON.parse_string(JSON.stringify(model.s))
			crafted.business.chapters.milestones[0][field]=bad
			check(not Chapters.valid_state(crafted) and not Save.check_state(Save.normalize(crafted)),"a milestone %s list of %s is rejected" % [field,JSON.stringify(bad)])
		var mixed: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		mixed.business.chapters.milestones[0][field]=["Mara",3.0]
		check(not Chapters.valid_state(mixed),"one wrong %s element among names is rejected" % field)
		var many: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		var names: Array=[]
		for index in Chapters.MAX_MILESTONE_NAMES+1: names.append("Name %d" % index)
		many.business.chapters.milestones[0][field]=names
		check(not Chapters.valid_state(many),"an oversized %s list is rejected" % field)
		var good: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		good.business.chapters.milestones[0][field]=["Mara","Northside Works"]
		check(Chapters.valid_state(good) and Save.check_state(Save.normalize(good)),"named %s entries stay valid" % field)
		var none: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		none.business.chapters.milestones[0][field]=[]
		check(Chapters.valid_state(none),"an empty %s list stays valid" % field)
	var lines: Array=Chapters.map_milestones(model)
	check(lines.size()==1 and lines[0].contains("Shift 1") and lines[0].contains(owner),"the map recalls the milestone: "+str(lines))
	check(Chapters.replayable(model)==["fabrication"],"the completed chapter is open for replay")
	check(Chapters.request_replay(model,"electrical").begins_with("Complete"),"an unplayed chapter cannot be replayed")
	check(Chapters.request_replay(model,"fabrication").contains("Earned results are kept"),"replay requested")
	model.s.minute=model.shift_limit()
	model.next_business_shift()
	var current: Dictionary=model.s.business.chapters.current
	check(current.kind=="fabrication" and current.get("replay",false) and Chapters.brief(model).replay,"the next shift replays the first chapter")
	check(model.s.business.chapters.best.fabrication>=1 and Chapters.valid_state(model.s) and Save.check_state(model.s),"earned progress is retained during the replay")
	var damaged: Dictionary=model.s.duplicate(true)
	damaged.business.chapters.current.kind="industrial"
	check(not Chapters.valid_state(damaged),"a replay of an unplayed chapter is rejected")
	damaged=model.s.duplicate(true)
	damaged.business.chapters.replay_next="industrial"
	check(not Chapters.valid_state(damaged),"a requested replay must be earned")
	# PX-054: two different histories change the finale briefing and record.
	var careful=prepare_finale(true)
	var rushed=prepare_finale(false)
	rushed.s.workers[1].departed=true
	rushed.s.business.customer_delivery={"Cedar Works":{"on_time":0,"delivered":2}}
	var careful_brief: String=Chapters.brief(careful).description
	var rushed_brief: String=Chapters.brief(rushed).description
	check(careful_brief.contains("2 people are qualified to cover Assembly") and rushed_brief.contains("Only 1 person is qualified for Assembly"),"staffing choices change the briefing: "+rushed_brief)
	check(rushed_brief.contains("Customers recall 2 late booked deliveries") and careful_brief.contains("no late deliveries"),"customer history changes the briefing")
	for finale in [careful,rushed]:
		finale.s.minute=Model.SHIFT_LENGTH
		finale.s.completed=finale.delivery_target()
		finale.s.jobs[0].finished=120
		finale.s.jobs[0].status="Delivered"
		var regular: Dictionary=finale.s.jobs[finale.s.business.chapters.current.regular]
		regular.status="Delivered"
		regular.finished=regular.due
		Chapters.record_close(finale)
	check(Chapters.finale_summary(careful)!=Chapters.finale_summary(rushed) and Chapters.finale_summary(rushed).contains("Only 1 person"),"the finale result reflects the history")
	check(careful.s.business.chapters.finale_record.get("conditions",[]).size()==4 and Chapters.valid_state(careful.s),"the finale record keeps its conditions")
	# PX-055: an unlock answers a visible constraint and says why.
	var shop=Model.new()
	shop.start_business(1)
	var before: Array=Chapters.unlocks(shop)
	check(before.size()==3 and not before[0].available and before[0].why=="No fit rework yet.","no fixture unlock before rework")
	shop.s.jobs[2].reworked=true
	var after: Array=Chapters.unlocks(shop)
	check(after[0].available and after[0].why=="1 order(s) needed fit rework.","fit rework unlocks the fixture with its reason")
	for extra in 30: shop.s.jobs.append(shop.new_order(shop.s.jobs.size(),extra))
	check(Chapters.unlocks(shop)[1].available and Chapters.unlocks(shop)[1].why.contains("more than a shift"),"an overloaded stage unlocks a second machine: "+Chapters.unlocks(shop)[1].why)
	# HC-06: recoverable by default, closure only in Hard.
	for difficulty in [0,1,2]:
		var business=Model.new()
		business.start_business(1,difficulty)
		business.s.minute=Model.SHIFT_LENGTH
		business.spend(business.s.cash+300)
		if difficulty<2:
			check(business.campaign_cash_blocker()=="bridge","%s: the bridge comes first" % Model.DIFFICULTIES[difficulty])
			business.request_bridge_funding()
			business.spend(business.s.cash+300)
			check(business.campaign_cash_blocker()=="recovery" and business.solvency().mode=="recoverable","%s: after the bridge the business stays recoverable" % Model.DIFFICULTIES[difficulty])
			check(business.next_business_shift().contains("recovery plan"),"advancing asks for a recovery plan")
			var trust: int=business.s.business.trust
			check(business.agree_recovery_plan().begins_with("Recovery plan agreed") and business.s.cash>=Model.BRIDGE_RESERVE-1 and business.validate_state(),"the recovery plan restores a reserve and reconciles")
			check(business.s.business.trust==maxi(0,trust-1) and business.s.business.recovery_plans==1,"the recovery plan costs customer trust")
			check(business.next_business_shift().begins_with("New shift"),"the business continues")
		else:
			check(business.campaign_cash_blocker()=="closed" and business.solvency().mode=="closure","Hard: a negative balance closes the business")
			check(business.agree_recovery_plan().begins_with("Hard play can close"),"Hard play offers no recovery plan")
			check(business.next_business_shift().contains("insolvent"),"Hard play cannot advance")

## ACC-1001: unlocks are kept with their reason, and the finale reports the outage actually scheduled.
func verify_unlock_history() -> void:
	var model=Model.new()
	model.start_business(1,1,true)
	model.s.jobs[2].reworked=true
	deliver_chapter(model)
	Chapters.record_close(model)
	Chapters.record_close(model)
	var history: Array=Chapters.unlock_history(model).filter(func(entry): return entry.id=="fixture")
	check(history.size()==1 and history[0].shift==1 and history[0].why=="1 order(s) needed fit rework.","the unlock keeps its shift and reason: "+str(history))
	check(Chapters.valid_state(JSON.parse_string(JSON.stringify(model.s))),"the history survives a save round-trip")
	var damaged: Dictionary=model.s.duplicate(true)
	damaged.business.chapters.unlocks[0].shift=99
	check(not Chapters.valid_state(damaged),"an unlock from a future shift is rejected")
	var finale=prepare_finale(false)
	finale.s.business.chapters.best.electrical=2
	check(Chapters.finale_conditions(finale)[0].effect.contains("40m"),"later mastery does not rewrite the scheduled outage")
	finale.s.business.chapters.current.outage_minutes=0
	check(Chapters.finale_conditions(finale)[0].effect.contains("no outage was scheduled"),"no machine, no claimed outage")

## #1304: the history reads kept records, shows setbacks beside achievements, and is empty for a company with none.
func verify_history() -> void:
	var fresh=Model.new()
	fresh.start_business(1,1,true)
	check(Chapters.history(fresh).is_empty(),"a company with no history has no rows")
	var model=Model.new()
	model.start_business(1,1,true)
	deliver_chapter(model)
	model.next_business_shift()
	Culture.record(model,"Mara","kept")
	Culture.record(model,"Ines","broken")
	model.s.capital={"projects":[{"id":"CP-001","owner":"Mara","state":"stopped","planned_shift":1,"spent":120}],"next":2}
	var rows: Array=Chapters.history(model)
	var tags: Array=rows.map(func(row): return row.kind+":"+row.tag)
	check("milestone:achieved" in tags and "project:setback" in tags and "commitment:setback" in tags and "commitment:achieved" in tags,"achievements and setbacks both appear: "+str(tags))
	var shifts: Array=rows.map(func(row): return row.shift)
	var sorted_shifts: Array=shifts.duplicate()
	sorted_shifts.sort()
	check(shifts==sorted_shifts and rows.all(func(row): return row.link in ["campaign","capital","daily"]),"rows are dated in order and each links to its record")
	var restored: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	var again=Model.new()
	again.s=restored
	check(JSON.stringify(Chapters.history(again))==JSON.stringify(rows),"the history is the same after save and load")
