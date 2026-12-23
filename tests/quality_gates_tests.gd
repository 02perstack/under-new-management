extends "res://tests/test_case.gd"
## Quality gates (MF-015, HF-27): ACC-275 sampling, calibration, a failed test followed
## through material genealogy to stock and orders, containment, authorised dispositions with cost and
## capacity; ACC-276 correction, prevention verified on a later shift and the effect on promises.

const Model=preload("res://game/sim/simulation.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

func round_trip(model) -> bool:
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	return Save.check_state(restored) and Gates.valid_state(restored) and model.validate_state()

func gated_model():
	var model=Model.new()
	model.start_business(1)
	model.s.workers[3].role="quality"
	var error: String=Gates.configure(model,{"gauges":[{"name":"Caliper A","interval":10},{"name":"Height gauge","interval":600}],
		"gates":[{"id":"G1","name":"Assembly gate","stage":1,"every":2,"gauge":"Caliper A"},{"id":"G2","name":"Final gate","stage":2,"every":3,"gauge":"Height gauge"}]})
	check(error.is_empty(),"gates configure: "+error)
	return model

func run_until(model, limit: int, done: Callable) -> bool:
	for minute in limit:
		if done.call(): return true
		model.tick()
	return done.call()

func run() -> void:
	gates_sample_and_hold()
	failed_test_follows_genealogy()
	scenario_and_validation()
	spc_chart_and_signal()
	ncr_limits()
	if failures.is_empty():
		print("PASS: quality gates %d checks: ACC-275 gates, sampling, calibration, nonconformance, containment through lots to stock and orders, rework and scrap with cost and capacity; ACC-276 correction, prevention verified next shift, promise effect." % checks)
	quit(1 if not failures.is_empty() else 0)

func gates_sample_and_hold() -> void:
	var model=gated_model()
	check(Gates.configure(model,{"gauges":[{"name":"X","interval":5}],"gates":[{"id":"G","name":"Bad","stage":0,"every":1,"gauge":"X"}]}).contains("before a stage"),"a gate cannot sit before the first stage")
	model=gated_model()
	check(run_until(model,60,func(): return model.s.jobs[0].has("gate_due")),"the first order to reach Assembly is sampled")
	var order: Dictionary=model.s.jobs[0]
	check(order.gate_due=="G1" and order.stage==1 and order.status=="Waiting","sampled order waits in front of Assembly")
	var arrived: int=int(model.s.minute)
	for minute in 6: model.tick()
	check(order.status=="Waiting" and order.stage==1,"a sampled order is not assigned to Assembly until tested")
	check(model.s.jobs.any(func(job): return job.id!=0 and job.status in ["Assigned","Waiting"] and not job.has("gate_due")),"other orders keep moving while one waits at the gate")
	check(round_trip(model),"a waiting gate order saves and validates")
	for minute in maxi(0,arrived+11-int(model.s.minute)): model.tick()
	check(Gates.record_test(model,0,3,true,"Bore 12.02 mm").contains("out of calibration"),"an out-of-calibration gauge cannot release an order")
	check(Gates.calibration_lines(model)[0].contains("OUT OF CALIBRATION"),"calibration status is shown")
	check(Gates.calibrate(model,"Caliper A",0).contains("quality or inspection"),"an untrained worker cannot calibrate")
	var cash: float=float(model.s.cash)
	check(Gates.calibrate(model,"Caliper A",3).contains("calibrated by Sam"),"the quality worker calibrates the gauge")
	check(is_equal_approx(cash-float(model.s.cash),Gates.CALIBRATION_COST),"calibration has a cost")
	check(Gates.record_test(model,0,0,true,"Bore 12.02 mm").contains("quality or inspection"),"an untrained worker cannot record a gate test")
	check(Gates.record_test(model,0,3,true,"Bore 12.02 mm").contains("passed"),"a passing test is recorded")
	check(not order.has("gate_due"),"a passed order is released from the gate")
	check(run_until(model,30,func(): return order.status!="Waiting" or order.stage!=1),"the passed order goes on to Assembly")
	check(model.s.quality_gates.counts.G1>=1 and model.s.quality_gates.tests.size()==1,"sampling counts arrivals and keeps the test record")

func failed_test_follows_genealogy() -> void:
	var model=gated_model()
	model.s.quality_gates.gauges[0].interval=2000
	check(run_until(model,60,func(): return model.s.jobs[0].has("gate_due")),"first order sampled")
	Gates.record_test(model,0,3,true,"Bore in tolerance")
	check(run_until(model,120,func(): return model.s.jobs.any(func(job): return job.get("gate_due","")=="G1")),"a second order is sampled at the Assembly gate")
	var failed: Dictionary=model.s.jobs.filter(func(job): return job.get("gate_due","")=="G1").front()
	var id: int=int(failed.id)
	var lot: int=int(failed.material_lots[0].id)
	var result: String=Gates.record_test(model,id,3,false,"Bore 12.31 mm, limit 12.10 mm")
	check(result.contains("FAILED") and result.contains("NCR 1"),"a failed test opens a nonconformance: "+result)
	var ncr: Dictionary=Gates.find_ncr(model,1)
	var expected: Array=model.orders_for_material_lot(lot)
	if id not in expected: expected.append(id)
	expected.sort()
	check(ncr.orders==expected and ncr.orders.size()>=2,"the NCR follows the lot to every order made from it: %s" % str(ncr.orders))
	check(ncr.lots==[lot] and ncr.stock_units==int(model.s.supply.lots[lot].remaining) and ncr.stock_units>0,"the NCR counts the unissued stock from the same lot")
	check(failed.ncr==1 and failed.gate_due=="G1","the failed order stays stopped at the gate")
	var effect: Array=Gates.promise_effect(model,1)
	check(effect.size()==ncr.orders.size() and effect.any(func(row): return row.order==id and row.stopped and row.text.contains("STOPPED")),"the stopped output is shown against each promise")
	check(Gates.dispose(model,1,id,"rework",3,"Re-bore").contains("containment"),"disposition needs containment first")
	check(Gates.contain(model,1,"lots",0).contains("quality lead"),"containment needs quality authority")
	check(Gates.contain(model,1,"lots",3).contains("lots held"),"the quality worker contains the linked lots")
	check(model.s.supply.lots[lot].held and not model.lot_can_issue(model.s.supply.lots[lot]),"held stock can no longer be issued")
	var others: Array=ncr.orders.filter(func(order): return order!=id)
	check(others.all(func(order): return not model.held_material_lots(model.s.jobs[order]).is_empty()),"every linked order is held through its lot")
	check(round_trip(model),"an open contained NCR saves and validates")
	var refused=model.copy_model()
	var linked: int=others.front()
	var held_job: Dictionary=refused.s.jobs[linked]
	held_job.gate_due="G2"
	held_job.partial_departures=[{"units":1}]
	var before: String=JSON.stringify(held_job)
	check(not Gates.dispose(refused,1,linked,"scrap",3,"Same bore fault").contains("NCR 1"),"a refused remake records no scrap disposition")
	check(JSON.stringify(held_job)==before,"a refused scrap leaves the linked order unchanged, gate stop included")
	var stage_before: int=int(failed.stage)
	check(Gates.dispose(model,1,id,"use_as_is",3,"Customer concession").contains("general manager"),"use as is needs the general manager or business lead")
	result=Gates.dispose(model,1,id,"rework",3,"Re-bore and re-check")
	check(result.contains("rework") and result.contains("14m capacity"),"rework records cost and capacity: "+result)
	var rework: Dictionary=ncr.dispositions[0]
	check(rework.capacity_minutes==Model.DURATIONS[1] and rework.cost==roundi(Model.DURATIONS[1]*model.wage_per_minute()),"rework capacity and labour cost are recorded")
	check(rework.allocations==failed.material_lots and failed.get("reworked",false) and not failed.has("gate_due") and not failed.has("ncr"),"rework keeps the order's genealogy and sends it back")
	check(stage_before==1 and failed.stage==1 and failed.route[int(failed.route_index)]==1,"rework returns the order to Assembly")
	check(Gates.dispose(model,1,id,"scrap",3,"Again").contains("already has"),"one disposition per order")
	var scrapped: int=-1
	for order in others:
		var job: Dictionary=model.s.jobs[order]
		if scrapped<0 and job.status in ["Waiting","Ready to dispatch","Blocked output"] and not job.has("components"):
			var allocations: Array=job.material_lots.duplicate(true)
			result=Gates.dispose(model,1,order,"scrap",3,"Same bore fault")
			check(result.contains("scrap"),"a linked batch is scrapped: "+result)
			check(job.status=="Backlog" and job.discarded_batches.back().allocations==allocations,"scrap keeps the discarded genealogy on the order")
			var entry: Dictionary=ncr.dispositions.back()
			var value: int=0
			for allocation in allocations: value+=int(allocation.units)*Model.MATERIAL_PRICES[int(model.s.supply.lots[int(allocation.id)].kind)]
			check(entry.cost==value and value>0 and entry.capacity_minutes>=Model.DURATIONS[0],"scrap records material cost and lost capacity: %s" % str(entry))
			scrapped=order
	model.s.business.lead=2
	for order in others:
		if order==scrapped: continue
		check(Gates.dispose(model,1,order,"use_as_is",2,"Bore fault not on this batch").contains("use as is"),"the business lead accepts a linked order as is")
	check(Gates.release_lots(model,1,3).contains("correction"),"lots stay held until the correction is recorded")
	check(Gates.prevent(model,1,"Tool life limit").contains("correction"),"prevention follows the correction")
	check(Gates.correct(model,1,"Replaced the worn boring bar").contains("recorded"),"correction recorded")
	check(Gates.release_lots(model,1,3).contains("Released 1 lots"),"lots are released after every order has a disposition")
	check(not model.s.supply.lots[lot].held,"the lot is available again")
	check(Gates.prevent(model,1,"Tool life limit of 40 parts on the boring bar").contains("Verify it from minute"),"prevention is recorded for a later shift")
	check(Gates.verify_prevention(model,1,3).contains("later shift"),"prevention cannot be verified on the same shift")
	check(round_trip(model),"a released NCR with prevention saves and validates")
	run_until(model,Model.SHIFT_LENGTH+5,func(): return model.shift_ended())
	check(model.next_business_shift().begins_with("New shift"),"next shift starts")
	check(Gates.verify_prevention(model,1,3).contains("No tests"),"verification needs tests at the gate since the change")
	check(run_until(model,200,func(): return model.s.jobs.any(func(job): return job.get("gate_due","")=="G1")),"a later order reaches the gate")
	var later: Dictionary=model.s.jobs.filter(func(job): return job.get("gate_due","")=="G1").front()
	var failing=model.copy_model()
	Gates.record_test(model,int(later.id),3,true,"Bore 12.04 mm")
	check(Gates.verify_prevention(model,1,3).contains("held: 1 tests"),"prevention held on the next shift")
	check(model.s.quality_gates.ncrs[0].verification.held,"the verification is recorded")
	Gates.record_test(failing,int(later.id),3,false,"Bore 12.25 mm")
	check(Gates.verify_prevention(failing,1,3).contains("did not hold"),"a later failure shows the prevention did not hold")
	check(round_trip(model) and round_trip(failing),"verified and failed prevention both save and validate")

func scenario_and_validation() -> void:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.quality_gates={"gauges":[{"name":"Caliper A","interval":300}],"gates":[{"id":"G1","name":"Assembly gate","stage":1,"every":2,"gauge":"Caliper A"}]}
	var loaded: Dictionary=Scenario.parse(JSON.stringify(data))
	check(loaded.has("model") and loaded.model.s.quality_gates.gates[0].name=="Assembly gate","a scenario imports quality gates: "+str(loaded.get("error","")))
	data.quality_gates.gates[0].gauge="Missing"
	check(Scenario.parse(JSON.stringify(data)).get("error","").contains("Quality gates"),"a scenario gate must name a listed gauge")
	var model=gated_model()
	model.s.quality_gates.gauges[0].interval=2000
	run_until(model,60,func(): return model.s.jobs[0].has("gate_due"))
	Gates.record_test(model,0,3,false,"Bore out of tolerance")
	Gates.contain(model,1,"order",3)
	check(round_trip(model),"order-only containment saves")
	check(Gates.dispose(model,1,0,"scrap",3,"Scrap").contains("Hold the linked lots"),"scrap needs the linked lots held")
	var crafted: Array=[
		["unknown gate on an order",func(state): state.jobs[0].gate_due="G9"],
		["ncr marker without a gate",func(state): state.jobs[0].erase("gate_due")],
		["non-boolean test result",func(state): state.quality_gates.tests[0].passed="no"],
		["unknown disposition",func(state): state.quality_gates.ncrs[0].dispositions.append({"order":0,"kind":"bury","by":3,"minute":1,"cost":0,"capacity_minutes":0,"note":"x","allocations":[]})],
		["NCR order outside its linked orders",func(state): state.quality_gates.ncrs[0].order=7],
		["future calibration",func(state): state.quality_gates.gauges[0].calibrated_at=99999],
		["containment by a missing worker",func(state): state.quality_gates.ncrs[0].containment.by=40],
		["prevention without correction",func(state): state.quality_gates.ncrs[0].prevention={"text":"x","minute":1,"review_from":300}],
	]
	for entry in crafted:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		entry[1].call(bad)
		check(not Save.check_state(Save.normalize(bad)),"a crafted save with %s is rejected" % entry[0])

## WIM-SPC-REF-001: p-chart limits from a baseline proportion, 3 sigma, lower limit clipped at 0.
func spc_chart_and_signal() -> void:
	for row in [[200,10,0.05,0.0037668949777326793,0.09623310502226733,"none"],[200,0,0.0,0.0037668949777326793,0.09623310502226733,"below"],
			[200,24,0.12,0.0037668949777326793,0.09623310502226733,"above"],[100,0,0.0,0.0,0.1153834841531101,"none"],
			[100,12,0.12,0.0,0.1153834841531101,"above"],[400,34,0.085,0.017308257923444953,0.08269174207655505,"above"]]:
		var c: Dictionary=Gates.p_chart(row[0],row[1],0.05)
		check(c.valid and is_equal_approx(c.proportion,row[2]) and absf(c.lower-row[3])<1e-12 and absf(c.upper-row[4])<1e-12 and c.signal==row[5],"SPC fixture row %s" % [row])
	for bad in [[0,0],[200,201],[200,2.5]]: check(not Gates.p_chart(bad[0],bad[1],0.05).valid,"SPC refuses %s" % [bad])
	var model=gated_model()
	var book: Dictionary=model.s.quality_gates
	# Only measured tests count; a gate with no tests is unavailable, not zero defects.
	var before: String=JSON.stringify(model.s)
	check(Gates.review_chart(model,"G1",4,3).contains("no chart"),"SPC refuses a gate without enough measured tests")
	check(JSON.stringify(model.s)==before,"refused SPC review leaves state unchanged")
	for i in 30:
		book.tests.append({"id":book.next_test,"order":0,"gate":"G1","gauge":"Caliper A","minute":0,"by":3,"passed":i%5!=0 if i<20 else i<21,"evidence":"m"})
		book.next_test+=1
	before=JSON.stringify(model.s)
	check(Gates.review_chart(model,"G1",20,0).contains("authority"),"SPC review needs quality authority")
	check(JSON.stringify(model.s)==before,"unauthorised review leaves state unchanged")
	var text: String=Gates.review_chart(model,"G1",20,3)
	check(text.contains("Out of control") and book.spc.has("G1"),"a high defect proportion signals and opens a 100% sampling alarm: "+text)
	var twin=gated_model()
	twin.s.quality_gates.tests=book.tests.duplicate(true); twin.s.quality_gates.next_test=book.next_test
	Gates.review_chart(twin,"G1",20,3)
	check(JSON.stringify(twin.s.quality_gates.spc)==JSON.stringify(book.spc),"SPC review is deterministic")
	check(round_trip(model),"SPC alarm survives save validation")
	var crafted: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	crafted.quality_gates.spc.G1.upper=2
	check(not Gates.valid_state(crafted),"a crafted SPC alarm is rejected")
	# Consequence: while the alarm is open the gate samples every order instead of every second.
	book.counts.G1=1
	var job: Dictionary={"id":99,"status":"Waiting","stage":1,"trace":[]}
	model.s.jobs.append(job)
	Gates.on_arrival(model,job)
	check(job.get("gate_due","")=="G1","an open SPC alarm samples an order the normal interval would skip")
	# Independent hold reasons: a lot hold and the Assembly hold do not clear the alarm, and clearing it touches neither.
	model.s.quality_hold=true
	if not model.s.supply.has("lots"): model.s.supply.lots=[]
	model.s.supply.lots.append({"held":true})
	check(Gates.clear_alarm(model,"G1",3,"").contains("evidence") and book.spc.has("G1"),"clearing needs evidence")
	check(Gates.clear_alarm(model,"G1",3,"Fixture reset, 20 parts in tolerance").contains("adjustment") and book.spc.has("G1"),"clearing needs a corrective adjustment")
	Gates.adjust_process(model,"G1",3,"Fixture reset")
	check(Gates.clear_alarm(model,"G1",3,"Fixture reset, 20 parts in tolerance").contains("cleared") and not book.spc.has("G1"),"quality clears the SPC alarm")
	check(model.s.quality_hold and model.s.supply.lots[-1].held,"clearing the SPC alarm leaves other holds in place")

## A failed test at G1 with genealogy, ready to open an NCR.
func failing_at_gate():
	var model=gated_model()
	model.s.quality_gates.gauges[0].interval=2000
	run_until(model,60,func(): return model.s.jobs[0].has("gate_due"))
	Gates.record_test(model,0,3,true,"Bore in tolerance")
	run_until(model,120,func(): return model.s.jobs.any(func(job): return job.get("gate_due","")=="G1"))
	return model

func ncr_limits() -> void:
	var model=failing_at_gate()
	var id: int=int(model.s.jobs.filter(func(job): return job.get("gate_due","")=="G1").front().id)
	var full=model.copy_model()
	var book: Dictionary=full.s.quality_gates
	for n in Gates.MAX_NCRS:
		book.ncrs.append({"id":n+1,"order":id,"orders":[id],"dispositions":[]})
	book.next_ncr=Gates.MAX_NCRS+1
	check(Gates.record_test(full,id,3,false,"Bore 12.31 mm").contains("log is full"),"a log of open NCRs refuses a new one")
	book.ncrs[3].released={}
	book.ncrs[3].verification={"held":true}
	book.ncrs[5].released={}
	book.ncrs[5].verification={"held":true}
	full.s.jobs[id].erase("ncr")
	check(Gates.record_test(full,id,3,false,"Bore 12.31 mm").contains("NCR %d" % (Gates.MAX_NCRS+1)),"a full log drops its oldest closed NCR for a new one")
	check(book.ncrs.size()==Gates.MAX_NCRS and Gates.find_ncr(full,4).is_empty() and not Gates.find_ncr(full,6).is_empty(),"only the oldest closed NCR is dropped")
	var wide=model.copy_model()
	var source: Dictionary=wide.s.jobs[id]
	for n in 70:
		var twin: Dictionary=source.duplicate(true)
		twin.id=wide.s.jobs.size()
		twin.erase("gate_due")
		wide.s.jobs.append(twin)
	var ncrs: String=JSON.stringify(wide.s.quality_gates.ncrs)
	var next: int=int(wide.s.quality_gates.next_ncr)
	check(Gates.record_test(wide,id,3,false,"Bore 12.31 mm").contains("more than 64"),"an NCR reaching too many orders is refused with a reason")
	check(JSON.stringify(wide.s.quality_gates.ncrs)==ncrs and int(wide.s.quality_gates.next_ncr)==next and not wide.s.jobs[id].has("ncr"),"a refused NCR changes nothing")
