extends SceneTree
const Model=preload("res://game/sim/simulation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
var failures=0
func without_wellbeing(workers: Array) -> Array:
	var result: Array=[]
	for worker in workers:
		var copy: Dictionary=worker.duplicate(true)
		copy.erase("wellbeing")
		copy.erase("chances")
		result.append(copy)
	return result

func check(value: bool,message: String) -> void:
	if not value:
		failures+=1
		printerr("FAIL: "+message)

func _initialize() -> void:
	var a=Model.new()
	var b=a.copy_model()
	for i in range(400):
		a.tick()
		b.tick()
		check(a.validate_state(),"conservation and unique reservations at tick %d" % i)
	check(a.s==b.s,"same snapshot produces identical timeline")
	check(a.s.completed==8,"all eight orders finish")
	var materials=0
	for j in a.s.jobs: materials+=j.material
	check(a.s.cash==12000-800-materials+a.s.earned,"cash reconciles wages, material and receipts")
	var c=Model.new()
	var baseline=c.copy_model()
	c.place(1,Vector2i(4,3),1)
	check(baseline.s.stations[1].cell==[8,2],"fork isolates layout mutations")
	for i in range(400):
		c.tick()
		baseline.tick()
	check(c.s.completed==8,"changed layout completes orders")
	check(c.s.travel!=baseline.s.travel,"layout affects measured travel")
	var d=Model.new()
	d.train(0)
	for i in range(29): d.tick()
	check(d.s.workers[0].skills.size()==1,"training does not grant early capability")
	d.tick()
	check(d.s.workers[0].skills.size()==2,"training completes after thirty minutes")
	check(d.place(0,Vector2i(8,2)).begins_with("Choose"),"occupied tiles rejected")
	var e=Model.new()
	e.s.cap=2
	for i in range(200):
		e.tick()
		check(e.active_count()<=2,"WIP release limit enforced")
	var campaign=Model.new()
	campaign.start_business(1)
	for i in range(Model.SHIFT_LENGTH-1): campaign.tick()
	var carry_id: int=campaign.s.jobs.find_custom(func(job): return job.finished<0)
	check(carry_id>=0,"fixture has unfinished work")
	for i in campaign.s.workers.size():
		if campaign.s.workers[i].job<0:
			campaign.train(i)
			break
	campaign.tick()
	var previous_jobs: Array=campaign.s.jobs.duplicate(true)
	var previous_workers: Array=campaign.s.workers.duplicate(true)
	var cash_before: float=campaign.s.cash
	campaign.next_business_shift()
	# ACC-075: one on-time delivery misses the delivery target, so the next shift opens six orders.
	check(campaign.s.business.demand_level=="weak" and campaign.s.jobs.size()==8+6,"new orders append after the existing book")
	check(campaign.s.jobs.slice(0,8)==previous_jobs,"existing orders and event history survive closing")
	# Shift close updates wellbeing (fatigue recovery, morale review) and counts the shift in chances (#1630) by design; everything else must survive.
	check(without_wellbeing(campaign.s.workers)==without_wellbeing(previous_workers),"assignments and training survive closing")
	check(campaign.s.cash==cash_before,"shift rollover does not change solvent cash")
	check(campaign.shift_start()==Model.SHIFT_LENGTH and not campaign.shift_ended(),"new shift starts on the same clock")
	for i in range(Model.SHIFT_LENGTH):
		campaign.tick()
		check(campaign.validate_state(),"campaign invariants after shift change")
	check(campaign.s.jobs[carry_id].finished>=0,"unfinished order eventually ships")
	var commissioning=Model.new()
	commissioning.start_business(1)
	commissioning.s.business.trust=2
	commissioning.fund_expansion()
	check(commissioning.commissioning_blocker().contains("Electrical kits"),"commissioning identifies missing sector materials")
	commissioning.buy_material(1)
	for step in range(Model.SUPPLY_LEAD): commissioning.tick()
	check(commissioning.commissioning_blocker().is_empty(),"received stock satisfies commissioning")
	check(commissioning.commissioning_readiness().size()==7,"readiness enumerates stock, equipment and qualifications")
	commissioning.s.stations[1].fixture_ready=commissioning.s.minute+5
	check(commissioning.commissioning_blocker().contains("Assembly"),"a machine cannot satisfy its own commissioning while offline for upgrade")
	commissioning.s.stations[1].fixture_ready=0
	commissioning.s.stations[1].broken=true
	check(commissioning.commissioning_blocker().contains("Assembly"),"broken equipment cannot commission")
	var practice=Model.new()
	practice.start_sandbox(0)
	for step in range(Model.SHIFT_LENGTH+1): practice.tick()
	check(not practice.shift_ended() and practice.s.minute>Model.SHIFT_LENGTH,"practice can continue beyond normal closing")
	var buyer=Model.new()
	buyer.start_business(1)
	buyer.s.business.lead=2
	buyer.s.supply.stock[0]=0
	buyer.s.supply.received[0]=0
	var manual=buyer.copy_model()
	buyer.change_purchase_limit()
	for step in range(3):
		buyer.tick()
		manual.tick()
	check(buyer.s.supply.incoming.size()==1 and buyer.s.business.lead_spend==640,"lead orders within the per-shift limit")
	check(manual.s.supply.incoming.is_empty() and buyer.validate_state(),"delegated purchasing preserves Ghost and reconciles cash")
	var books=Model.new()
	books.start_business(1)
	books.service_station(0)
	for step in range(25): books.tick()
	var statement: Dictionary=books.shift_finances()
	check(statement.labor==50 and statement.upkeep==Model.SERVICE_COST,"shift statement separates wages and maintenance")
	check(statement.cash_change==statement.collections-statement.spending,"shift cash statement reconciles")
	while not books.shift_ended(): books.tick()
	statement=books.shift_finances()
	check(statement.invoiced>0 and statement.materials>0,"delivered orders recognize revenue and standard material cost")
	books.next_business_shift()
	check(books.shift_finances().invoiced==0 and books.shift_finances().cash_change==0,"new shift resets statement")
	var supply=Model.new()
	supply.start_business(0)
	var cash_before_order: float=supply.s.cash
	supply.buy_material(1)
	check(supply.s.cash==cash_before_order-Model.MATERIAL_PRICES[1]*Model.SUPPLY_LOT,"supplier charges at order placement")
	for i in range(Model.SUPPLY_LEAD-1): supply.tick()
	check(supply.s.supply.stock[1]==0,"stock cannot be used before delivery")
	supply.tick()
	check(supply.s.supply.stock[1]==Model.SUPPLY_LOT and supply.validate_state(),"receiving adds conserved stock on the due tick")
	var maintenance=Model.new()
	maintenance.start_business(1)
	maintenance.s.stations[0].wear=Model.SERVICE_INTERVAL
	maintenance.service_station(0)
	for i in range(Model.SERVICE_TIME-1): maintenance.tick()
	check(not maintenance.station_available(maintenance.s.stations[0]),"serviced station stays offline")
	maintenance.tick()
	check(maintenance.s.stations[0].wear==0,"service clears accumulated wear")
	var failure=Model.new()
	failure.start_business(1)
	var cutter: Dictionary=failure.s.stations[0]
	cutter.wear=Model.FAILURE_WEAR
	failure.buy_spare()
	for i in range(80): failure.tick()
	check(cutter.get("broken",false) and cutter.busy<0,"failure occurs after the active batch and blocks dispatch")
	check(failure.s.supply.get("spares",0)==1,"spare arrives from supplier")
	failure.service_station(0)
	check(failure.s.supply.spares==0 and not failure.station_available(cutter),"repair consumes a spare and blocks dispatch")
	for i in range(Model.REPAIR_TIME): failure.tick()
	check(not cutter.broken and cutter.wear==0 and failure.validate_state(),"repair clears failure and preserves state consistency")
	var layout=Model.new()
	var ghost=layout.copy_model()
	var tile=Vector2i(5,4)
	check(layout.place(0,tile,-1,2,true).is_empty(),"preview accepts valid rotated access")
	check(layout.s==ghost.s,"preview leaves state unchanged")
	layout.place(0,tile,-1,2)
	check(layout.service_cell(3)==Vector2i(5,3),"rotation changes service tile")
	check(ghost.s.stations.size()==3,"layout change leaves Ghost untouched")
	check(layout.undo_layout()=="Layout change undone.","undo restores paused edit")
	check(layout.s.stations==ghost.s.stations and layout.s.cash==ghost.s.cash,"undo restores layout and cash")
	layout.place(0,tile)
	layout.tick()
	check(layout.undo_layout()!="Layout change undone.","undo cannot rewrite an elapsed tick")
	var resale=Model.new()
	resale.start_business(1)
	resale.s.workers[0].station=1
	resale.s.workers[0].job=0
	# #341: the validator refuses unqualified work, so the fixture worker is trained for this machine.
	if int(resale.s.stations[1].kind) not in resale.s.workers[0].skills: resale.s.workers[0].skills.append(int(resale.s.stations[1].kind))
	resale.s.stations[1].busy=0
	var cash_before_resale: float=resale.s.cash
	resale.dismantle_station(0)
	check(resale.s.workers[0].station==0 and resale.validate_state(),"dismantling preserves other reservations and cash accounting")
	check(resale.s.cash==cash_before_resale+720,"working machine receives resale credit")
	resale.undo_layout()
	check(resale.s.workers[0].station==1 and resale.s.cash==cash_before_resale and resale.validate_state(),"undo restores station indices and reverses credit")
	var quality=Model.new()
	quality.start_business(1)
	quality.s.business.contract="Custom"
	quality.configure_contract(0)
	var untreated=quality.copy_model()
	quality.install_fixture(1)
	check(not quality.station_available(quality.s.stations[1]),"fixture installation blocks dispatch")
	for i in range(Model.SHIFT_LENGTH):
		quality.tick()
		untreated.tick()
	check(untreated.s.business.defects>0,"complex work without checks produces defects")
	check(quality.s.business.defects==0 and quality.quality_metrics().first_passes>0,"fixture prevents complex setup defects")
	check(untreated.quality_metrics().rework_minutes>0,"rework costs processing time")
	var planned=Model.new()
	planned.start_business(1)
	planned.s.supply.stock[0]=0
	planned.s.supply.received[0]=0
	var reference=planned.copy_model()
	planned.buy_material(0)
	var before: Dictionary=planned.s.duplicate(true)
	var result: Dictionary=Experiment.run(planned,reference,"Test","Buy ahead",130)
	check(result.trials.size()==5,"all delay cases use paired runs")
	check(planned.s==before and reference.s.minute==0,"trials leave playable timelines unchanged")
	check(result.trials[0].plan.open<result.trials[0].baseline.open,"trial exposes stockout effects")
	check(result==Experiment.run(planned,reference,"Test","Buy ahead",130),"experiment is reproducible")
	var stress: Dictionary=Experiment.run(planned,reference,"Staffing","Test a late start",65,true)
	check(stress.staffing_stress and stress.trials.size()==5,"staffing stress runs paired trials")
	check(not planned.s.workers[0].has("trial_absence_until"),"staffing stress does not change live worker state")
	var outage: Dictionary=Experiment.run(planned,reference,"Outage","Protect Assembly",65,false,false,true)
	check(outage.trials[4].outage_minutes==32 and not planned.s.stations[1].has("trial_outage_until"),"outage trials leave live equipment unchanged")
	var interrupted=planned.copy_model()
	Experiment.apply_outage(interrupted,8)
	check(not interrupted.station_available(interrupted.s.stations[1]),"outage blocks new Assembly assignments")
	interrupted.s.minute+=9
	check(interrupted.station_available(interrupted.s.stations[1]),"Assembly accepts assignments after outage")
	check(result.changes.has("Stock or outstanding deliveries differ"),"experiment records purchasing differences")
	for trial in result.trials:
		var delta: int=trial.plan.on_time-trial.baseline.on_time
		check(delta>=result.sensitivity.on_time.min and delta<=result.sensitivity.on_time.max,"trial outcome is within sensitivity range")
	planned.toggle_quality_hold()
	var input_changes: Array[String]=Experiment.compare_inputs(planned,reference)
	check(input_changes.has("Order-release availability differs") and input_changes.has("Quality containment or setup standard differs"),"experiment identifies containment and release changes")
	print("RESULT: %d failures. Baseline travel %d; changed layout %d. Eight orders delivered." % [failures,baseline.s.travel,c.s.travel])
	quit(1 if failures else 0)
