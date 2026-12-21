extends "res://tests/test_case.gd"
## Proof for sweep features that had code but no suite: PX-011 authored commitment, PX-045 training
## comparison, PX-069 adoption disclosure, PX-076 corrective-action owner/reopen, HF-19 length entry and
## MF-034 observed supplier comparison, MF-027 scripted incident replayed in Ghost.

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const DevelopmentChoice=preload("res://game/sim/development_choice.gd")
const PlanAdoption=preload("res://game/sim/plan_adoption.gd")
const Corrective=preload("res://game/sim/lot_corrective_action.gd")
const Units=preload("res://game/sim/units.gd")
const Suppliers=preload("res://game/sim/supplier_performance.gd")

## Just enough of main.gd for investigation.pinned_promise().
class GameStub:
	var model
	func is_rush_workshop() -> bool: return false

func run() -> void:
	preload("res://game/sim/simulation.gd").check_every_minute=true # HC-43: every simulated minute keeps every state rule
	authored_commitment()
	training_comparison_matches_the_outcome()
	adoption_discloses_cost_and_downtime()
	corrective_action_owner_and_reopen()
	length_entry()
	supplier_comparison()
	supplier_cohort()
	supplier_agreement()
	scripted_incident()
	if failures.is_empty():
		print("PASS: authored commitment, training comparison, adoption disclosure, corrective-action reopen, length entry, supplier comparison and scripted incident replay.")
	quit(1 if not failures.is_empty() else 0)

func scenario_with(commitment) -> Dictionary:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/short-delivery.json"))
	data.commitment=commitment
	return Scenario.parse(JSON.stringify(data))

## PX-011: an authored case pins its own promise, not the earliest due order, and the save keeps it.
func authored_commitment() -> void:
	var parsed: Dictionary=scenario_with({"order":2,"reason":"Customer line-down"})
	check(parsed.has("model"),"commitment scenario parses: "+str(parsed.get("error","")))
	var model=parsed.model
	var stub:=GameStub.new()
	stub.model=model
	check(model.authored_commitment()==1 and Investigation.pinned_promise(stub)==1,"the pinned promise is the authored order #02")
	var earliest: int=-1
	for job in model.s.jobs:
		if earliest<0 or job.due<model.s.jobs[earliest].due: earliest=int(job.id)
	check(earliest!=1,"the authored order is not simply the earliest due")
	check(model.s.workplace.commitment.reason=="Customer line-down","the reason is kept")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(saved) and saved.workplace.commitment.job==1,"the commitment survives a save round trip")
	saved.workplace.commitment.job=99
	check(not Save.check_state(saved),"a save naming a missing order is rejected")
	check(scenario_with({"order":9}).get("error","").begins_with("Commitment order must be one of"),"an order number outside the case is refused")
	check(scenario_with({"order":1,"reason":"x".repeat(121)}).get("error","").begins_with("Commitment reason"),"an over-long reason is refused")
	model.s.jobs[1].status="Delivered"
	check(model.authored_commitment()==-1 and Investigation.pinned_promise(stub)!=1,"a delivered commitment stops pinning")

## PX-045: the comparison shown before choosing names three options, and the course branch then
## qualifies the worker in the stated time and adds the stated cover.
func training_comparison_matches_the_outcome() -> void:
	var model=Model.new()
	var index: int=model.s.workers.find_custom(func(worker): return model.workplace_stages().any(func(stage): return stage not in worker.skills))
	check(index>=0,"a worker has a process to learn")
	var preview: Dictionary=model.compare_development(index)
	check(preview.options.map(func(o): return o.option)==["course","practice","defer"],"three options in a fixed order")
	var course: Dictionary=preview.options[0]
	var defer: Dictionary=preview.options[2]
	check(defer.coverage_after==defer.coverage_before and defer.qualified_in==-1,"deferring changes no cover")
	check(DevelopmentChoice.lines(preview).size()>=3,"each option has a line readable without colour")
	model.train(index)
	for minute in course.qualified_in: model.tick()
	check(int(preview.kind) in model.s.workers[index].skills,"the course qualifies %s in %dm" % [preview.process,course.qualified_in])
	check(DevelopmentChoice.coverage(model,int(preview.kind),-1)==course.coverage_after,"cover after the course matches the preview")
	check(model.compare_development(-1).has("error"),"no worker selected is refused")

## PX-069: adopting a plan discloses what it spent and how long changed machines stand.
func adoption_discloses_cost_and_downtime() -> void:
	var live: Dictionary=Model.new().s
	var plan: Dictionary=live.duplicate(true)
	plan.cash=int(live.cash)-100
	plan.stations[1].cell=[4,3]
	plan.workers[0].training=20
	var disclosed: Dictionary=PlanAdoption.disclose(live,plan)
	check(disclosed.cost==100 and disclosed.downtime_minutes==PlanAdoption.SERVICE_TIME and disclosed.training_minutes==20,"cost, downtime and training are disclosed: "+str(disclosed))
	check(disclosed.affected_stations==[1] and Array(disclosed.changes).any(func(c): return c.begins_with("Relocate")),"the relocated station is named")
	check(PlanAdoption.disclose(live,live.duplicate(true)).changes==PackedStringArray(["No layout or staffing changes"]),"an unchanged plan says so")
	var record: Dictionary=PlanAdoption.record("Trial",10,60,{"on_time":5,"cash":9000},{"on_time":4,"cash":8800},disclosed)
	check(record.disclosed_cost==100 and record.disclosed_downtime==16 and record.review_at==70 and PlanAdoption.valid_extension(record),"the adoption record keeps the disclosure")
	record.disclosed_cost=-1
	check(not PlanAdoption.valid_extension(record),"a negative disclosed cost is invalid")

## PX-076: an owner and measure, no early review, verification later, reopening on new evidence.
func corrective_action_owner_and_reopen() -> void:
	var lot: Dictionary={"sample_review":{"failures":1}}
	check(Corrective.start({},"Retrain",0,100).begins_with("Record a failed lot check"),"an action needs a failed check")
	check(Corrective.start(lot,"Replace the fixture",10,100,"Ana","First-pass yield on 20 parts").is_empty(),"an action opens with owner and measure")
	check(Corrective.summary(lot).owner=="Ana" and Corrective.summary(lot).state=="awaiting_review","the summary names the owner")
	check(Corrective.review(lot,"Looks fine",true,50).begins_with("Review the action in a later shift"),"an early review is refused")
	check(Corrective.assign(lot,"Ben","Scrap rate over a week").is_empty() and Corrective.summary(lot).owner=="Ben","the owner can change before verification")
	check(Corrective.review(lot,"20 of 20 passed",true,120).is_empty() and Corrective.summary(lot).state=="verified","a later review verifies")
	check(Corrective.assign(lot,"Cara","x").begins_with("This action is already verified"),"a verified action keeps its owner")
	check(Corrective.reopen(lot,"Two failures",120,200).begins_with("Advance time"),"reopening needs later evidence")
	check(Corrective.reopen(lot,"Two failures on the next lot",150,200).is_empty() and Corrective.summary(lot).state=="reopened","later evidence reopens it")
	check(Corrective.review(lot,"Checked again",true,170).begins_with("Review the action in a later shift"),"the reopened action waits for the next shift")
	check(Corrective.review(lot,"30 of 30 passed",true,210).is_empty() and Corrective.summary(lot).state=="verified","it can be verified again")
	check(Corrective.valid(lot.corrective_action,210),"the full history is valid")
	lot.corrective_action.reopened[0].after_review=5
	check(not Corrective.valid(lot.corrective_action,210),"a reopen pointing past the reviews is invalid")

## HF-19: typed lengths in metric or imperial land on one internal unit.
func length_entry() -> void:
	var imperial: Dictionary=Units.parse_length("10 ft 6 in")
	check(imperial.get("tenths")==32004 and is_equal_approx(float(imperial.get("mm")),3200.4),"10 ft 6 in is 3,200.4 mm: "+str(imperial))
	check(Units.parse_length("3.2 m").get("tenths")==32000,"3.2 m is 3,200 mm")
	check(Units.parse_length("abc").has("error"),"an unknown unit is refused")

## MF-034: an unreliable Economy supplier quotes less but costs more per good unit under the same demand,
## and needs more safety stock; the purchase log survives a save.
func supplier_comparison() -> void:
	var model=Model.new()
	model.start_business(1)
	set_cash(model,100000)
	check(Suppliers.configure(model,{"Economy":{"late_percent":100,"late_minutes":120,"short_percent":100,"short_units":3}}).is_empty(),"an unreliable Economy profile is set")
	var before: Dictionary=Suppliers.compare(model,0,2,0,24)
	check(not before.rows[0].observed and not before.rows[1].observed and before.cheaper_per_good=="Economy","with no deliveries the comparison uses quoted terms")
	for round in 3:
		check(model.buy_material(0,0).begins_with("Standard"),"buy from Standard")
		check(model.buy_material(0,2).begins_with("Economy"),"buy from Economy")
	for minute in 240: model.tick()
	var seen: Dictionary=Suppliers.observed(model)
	check(int(seen.Economy.arrived)==3 and int(seen.Standard.arrived)==3,"every purchase has arrived: "+str(seen))
	var result: Dictionary=Suppliers.compare(model,0,2,0,24)
	var standard: Dictionary=result.rows[0]
	var economy: Dictionary=result.rows[1]
	check(economy.observed and standard.observed,"both suppliers are judged on observed deliveries")
	check(result.cheaper_quote=="Economy" and result.cheaper_per_good=="Standard","Economy quotes less but Standard costs less per good unit: "+str(result))
	check(economy.late==3 and economy.short==9 and standard.late==0 and standard.short==0,"lateness and short units are counted per supplier")
	check(economy.safety_stock>standard.safety_stock and economy.shift_cost>standard.shift_cost,"the late supplier needs more safety stock and costs more a shift")
	check(Suppliers.lines(model,result).size()==4,"the comparison reads as one line per supplier plus the verdict")
	check(Suppliers.compare(model,0,0,0,24).has("error") and Suppliers.compare(model,0,2,0,0).has("error"),"a supplier against itself or zero demand is refused")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(saved) and saved.supply.purchases.size()==6,"the purchase log survives a save")

## #1266 (A02): cost per good unit uses one material and checked-in receipts only; committed spend and
## pending inspection are their own figures; the chosen supplier takes the next order.
func supplier_cohort() -> void:
	var model=Model.new()
	model.start_business(1)
	set_cash(model,100000)
	var name: String=Model.SUPPLIERS[0].name
	var bought: Callable=func(kind: int, units: int, cost: int, received: int, held: int, rejected: int) -> void:
		var delivery: Dictionary=Suppliers.place(model,{"kind":kind,"units":units,"arrival":model.s.minute,"supplier":name,"cost":cost},60)
		if received+held+rejected==0: return
		Suppliers.record(model,delivery,model.s.minute,received,held,rejected)
		if held>0: model.receive_stock(delivery,held,true)
	bought.call(0,10,100,8,0,2)
	check(Suppliers.observed(model,0)[name].cost_per_good==12.5,"ten units for $100, eight accepted: $12.50")
	bought.call(0,10,100,0,0,0)
	bought.call(1,10,1000,10,0,0)
	var row: Dictionary=Suppliers.observed(model,0)[name]
	check(row.cost_per_good==12.5 and row.committed==100 and row.open_orders==1,"an open order and another material change only committed spend: "+str(row))
	bought.call(0,10,60,6,4,0)
	row=Suppliers.observed(model,0)[name]
	check(row.cost_per_good==12.5 and row.pending_units==4 and row.short==0,"held units are pending, neither good nor short: "+str(row))
	var lot: Dictionary=model.s.supply.lots[-1]
	lot.erase("held")
	row=Suppliers.observed(model,0)[name]
	check(row.pending_units==0 and row.good_units==18 and row.cost==160,"released units join the cohort: "+str(row))
	lot.scrapped=4
	check(Suppliers.observed(model,0)[name].good_units==14,"scrapped held units are not good units")
	bought.call(2,10,100,0,0,10)
	var view: Dictionary=Suppliers.compare(model,0,2,2,24)
	check(view.rows[0].observed and view.rows[0].cost_per_good<0 and view.rows[0].mean_lead==0.0 and view.cheaper_per_good==Model.SUPPLIERS[2].name,"all rejected has no unit cost, keeps lead time and ranks last: "+str(view))
	check("\n".join(Suppliers.lines(model,view)).contains("no usable units"),"the page says so")
	# The retention cap drops finished history before an order still on the way.
	for i in Suppliers.MAX_PURCHASES: bought.call(0,10,100,10,0,0)
	row=Suppliers.observed(model,0)[name]
	check(row.committed==100 and model.s.supply.purchases.size()==Suppliers.MAX_PURCHASES,"the open order survives the cap: "+str(row))
	check(model.choose_supplier(0,2).contains(Model.SUPPLIERS[2].name) and model.buy_material(0).begins_with(Model.SUPPLIERS[2].name),"the next order goes to the chosen supplier")
	check(model.buy_material(1).begins_with(name),"other materials keep Standard")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(saved),"the choice and lot links survive a save")
	model.s=saved
	check(model.supplier_for(0)==2 and Suppliers.observed(model,0)[name].committed==100,"and are read back")

## #1269: a supplier accepts, counters or declines; agreed terms apply to new orders only; a missed minimum is charged once.
func supplier_agreement() -> void:
	var model=Model.new()
	model.start_business(1)
	set_cash(model,100000)
	check(model.buy_material(0,0).begins_with("Standard"),"an order is placed before any agreement")
	var old_cost: int=int(model.s.supply.purchases[0].cost)
	var old_arrival: int=int(model.s.supply.incoming[0].arrival)
	var declined: Dictionary=Suppliers.negotiate(model,0,75,28,4)
	check(declined.outcome=="decline" and declined.reason=="price" and not model.s.supply.has("agreements"),"a price more than 20% below list is declined with its reason and changes nothing")
	var countered: Dictionary=Suppliers.negotiate(model,0,90,28,4)
	check(countered.outcome=="counter" and countered.terms.percent==92 and countered.terms.lead==28 and not model.s.supply.has("agreements"),"a price below what the minimum earns is countered: "+str(countered))
	check(Suppliers.negotiate(model,0,92,20,4).outcome=="counter" and Suppliers.negotiate(model,0,92,20,4).terms.lead==23,"a shorter lead than the minimum earns is countered on the lead")
	var accepted: Dictionary=Suppliers.negotiate(model,0,countered.terms.percent,28,4)
	check(accepted.outcome=="accept" and model.material_quote(0,0)==588,"the counter is accepted and the quote drops to 92%: "+str(accepted))
	check(int(model.s.supply.purchases[0].cost)==old_cost and int(model.s.supply.incoming[0].arrival)==old_arrival and old_cost==640,"the order placed earlier keeps its price and arrival")
	check(model.buy_material(0,0).contains("$588") and int(model.s.supply.purchases[1].cost)==588,"a new order uses the agreed price")
	check(Suppliers.negotiate(model,0,92,28,25).has("error"),"a minimum above 20 lots is refused")
	var cash: float=model.s.cash
	var agreement: Dictionary=model.s.supply.agreements.Standard
	check(int(agreement.lots)==1,"one lot is counted against the weekly minimum of four")
	model.s.minute=int(agreement.from)+Suppliers.WEEK_MINUTES
	Suppliers.settle(model)
	var fee: int=3*Suppliers.SHORTFALL_PER_LOT
	check(is_equal_approx(model.s.cash,cash-fee) and model.s.ledger.refs.has("agreement_shortfall|Standard:0"),"three lots short are charged $%d on the ledger" % fee)
	Suppliers.settle(model)
	check(is_equal_approx(model.s.cash,cash-fee) and int(model.s.supply.agreements.Standard.period)==1 and int(model.s.supply.agreements.Standard.lots)==0,"the same week is not charged twice")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(saved) and saved.supply.agreements.Standard.percent==92,"the agreement survives a save")
	saved.supply.agreements.Standard.min_lots=99
	check(not Save.check_state(saved),"an agreement with an impossible minimum is rejected")

func sign_off(model) -> String:
	return model.close_safety_incident(0,"Spill cleared, floor dry, guard checked.")

## Ticks to the incident's earliest sign-off, signs off, then runs until the machine processes again.
func run_incident(model, delay: int) -> void:
	var incident: Dictionary=model.s.safety_incidents[0]
	while model.s.minute<int(incident.minute)+int(incident.control_minutes)+delay: model.tick()
	var result: String=sign_off(model)
	check(result.contains("verified controls"),"a qualified, present worker signs off: "+result)
	for minute in 120:
		if incident.has("recovered_at"): break
		model.tick()

## MF-027: an authored incident with a time, a stopped machine, an injured worker off the floor, qualified
## sign-off and a recorded recovery; Ghost replays the same starting event from the same start.
func scripted_incident() -> void:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.safety_incidents=[{"station":0,"minute":10,"hazard":"Spill","control_minutes":5,"absent":0,"absent_minutes":60}]
	var parsed: Dictionary=Scenario.parse(JSON.stringify(data))
	check(parsed.has("model"),"the incident scenario parses: "+str(parsed.get("error","")))
	if not parsed.has("model"): return
	var live=parsed.model
	var ghost=live.copy_model()
	var start=live.copy_model()
	bad_incident_is_refused(data)
	for minute in 12:
		live.tick()
		ghost.tick()
	check(not live.within_worker_calendar(live.s.workers[0]) and not ghost.within_worker_calendar(ghost.s.workers[0]),"the injured worker is off the floor in both runs")
	check(not live.active_safety_hold(live.s.stations[0]).is_empty(),"the machine is stopped by the incident")
	check(sign_off(live).begins_with("Controls are being checked"),"sign-off waits for the control time")
	run_incident(live,0)
	run_incident(ghost,0)
	var a: Dictionary=live.s.safety_incidents[0]
	var b: Dictionary=ghost.s.safety_incidents[0]
	check(a.has("recovered_at") and int(a.recovered_at)>=int(a.controlled_at),"recovery is recorded after sign-off: "+str(a))
	check(int(a.controlled_at)==int(b.controlled_at) and int(a.get("recovered_at",-1))==int(b.get("recovered_at",-2)),"Ghost replays the same event to the same recovery")
	check(live.validate_state() and ghost.validate_state(),"incident records are valid state")
	var later=start
	run_incident(later,20)
	var kind: int=int(live.s.stations[0].kind)
	var cover: Array=range(1,live.s.workers.size()).filter(func(index): return kind in live.s.workers[index].skills)
	if cover.is_empty():
		check(int(a.recovered_at)>=int(a.minute)+int(a.absent_minutes),"with no qualified cover the machine waits for the injured operator: recovered at %d" % int(a.recovered_at))
	check(int(later.s.safety_incidents[0].get("recovered_at",0))>=int(a.recovered_at),"signing off later in a replay never recovers sooner")

func bad_incident_is_refused(data: Dictionary) -> void:
	var bad: Dictionary=data.duplicate(true)
	bad.safety_incidents[0].absent=99
	check(Scenario.parse(JSON.stringify(bad)).get("error","").begins_with("An incident absence names a worker"),"an absence for a missing worker is refused")
