extends "res://tests/test_case.gd"
## Maintenance and continuity: ACC-277 (MF-016) work orders, technician and spare
## availability, repair, restart checks and planned service compared with waiting for the breakdown on
## the same orders; ACC-278 (MF-040) systems, utilities, transport and supplier disruptions with manual
## fallback, shifted work or controlled shutdown, recovered with quantities, authorisations and
## customer commitments intact.

const Model=preload("res://game/sim/simulation.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

func round_trip(model) -> bool:
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	return Save.check_state(restored) and Maintenance.valid_state(restored) and model.validate_state()

func run_until(model, limit: int, done: Callable) -> bool:
	for minute in limit:
		if done.call(): return true
		model.tick()
	return done.call()

func maintained(policy: String="breakdown"):
	var model=Model.new()
	model.start_business(1)
	model.s.workers[3].role="maintenance"
	var error: String=Maintenance.configure(model,{"restart_checks":["Guards refitted","First piece within tolerance"],"policy":policy,"threshold":100})
	check(error.is_empty(),"maintenance configures: "+error)
	return model

## A save whose work orders nobody can do frees its machines: the orders close and the floor repair works again.
func nobody_to_do_it() -> void:
	var model=maintained()
	model.s.stations[0].broken=true
	check(run_until(model,5,func(): return model.s.stations[0].get("holds",{}).has("maintenance")),"a breakdown holds the machine")
	for worker in model.s.workers: worker.role="fabrication"
	var stuck=Model.new()
	stuck.s=str_to_var(var_to_str(model.s))
	check(stuck.validate_state(),"the stuck save is a valid save")
	stuck.tick()
	var order: Dictionary=stuck.s[Maintenance.KEY].orders[0]
	check(order.state=="closed" and not stuck.s.stations[0].get("holds",{}).has("maintenance") and stuck.s.stations[0].broken,"the order closes and the machine waits for a floor repair")
	check(stuck.validate_state(),"and the save still loads")
	stuck.s.supply.spares=1
	var said: String=stuck.service_station(0)
	check(run_until(stuck,120,func(): return not stuck.s.stations[0].get("broken",false)),"the floor repair finishes: "+said)
	check(stuck.s[Maintenance.KEY].orders.size()==1 and stuck.validate_state(),"no new order holds it again")

func run() -> void:
	breakdown_work_order()
	nobody_to_do_it()
	planned_against_breakdown()
	continuity_responses()
	continuity_recovery()
	overlapping_shutdown()
	event_log_recycles()
	criticality()
	backlog_priority()
	keep_or_replace()
	recurring_failure()
	scheduled_overhaul()
	scenario_and_validation()
	if failures.is_empty():
		print("PASS: maintenance %d checks: ACC-277 work orders, technician and spare availability, verified restart, planned service against breakdown on the same orders; ACC-278 continuity fallback, shifted work and controlled shutdown recovered with quantities, authorisations and commitments intact." % checks)
	quit(1 if not failures.is_empty() else 0)

func breakdown_work_order() -> void:
	var model=maintained()
	model.s.supply.spares=0
	model.s.stations[0].wear=Model.FAILURE_WEAR-3
	check(run_until(model,80,func(): return model.s.stations[0].get("broken",false)),"the worn Cutting machine breaks down")
	model.tick()
	var order: Dictionary=model.s.maintenance.orders[0]
	check(order.kind=="breakdown" and order.state=="waiting" and model.s.stations[0].holds.maintenance==order.id,"the breakdown becomes a work order and holds the machine")
	model.s.workers[3].incident_absences=[[int(model.s.minute),int(model.s.minute)+5]]
	model.tick()
	check(order.waiting_for=="a maintenance technician","the order waits while no technician is at work")
	for minute in 6: model.tick()
	check(order.state=="waiting" and order.waiting_for=="a spare part","with the technician back it waits for a spare")
	model.s.supply.spares=1
	model.tick()
	check(order.state=="repair" and order.technician==3 and order.spare and model.s.supply.spares==0,"the technician starts the repair with the spare")
	check(not model.station_available(model.s.stations[0]),"the machine is unavailable during repair")
	check(round_trip(model),"a repair in progress saves and validates")
	check(run_until(model,40,func(): return order.state=="restart"),"the repair finishes")
	check(not model.s.stations[0].broken and int(model.s.stations[0].wear)==0,"repair resets the failure and wear")
	for minute in 5: model.tick()
	check(model.s.stations[0].busy<0 and not model.station_available(model.s.stations[0]),"a repaired machine stays stopped until its restart checks pass")
	check(Maintenance.restart(model,order.id,0).contains("Guards refitted"),"restart lists the missing checks")
	check(Maintenance.record_check(model,order.id,"Guards refitted",2).contains("qualified"),"a worker not qualified on the machine cannot sign a check")
	check(Maintenance.record_check(model,order.id,"Guards refitted",0).contains("recorded"),"the operator confirms the guards")
	check(Maintenance.restart(model,order.id,0).contains("First piece"),"one missing check still blocks restart")
	check(Maintenance.record_check(model,order.id,"First piece within tolerance",3).contains("recorded"),"the technician confirms the first piece")
	var downtime: int=int(order.downtime)
	check(Maintenance.restart(model,order.id,0).contains("restarted"),"a qualified operator restarts the machine")
	check(order.state=="closed" and not model.s.stations[0].has("holds") and model.station_available(model.s.stations[0]),"the restarted machine is available")
	check(downtime>=30 and Maintenance.order_lines(model)[0].contains("closed"),"downtime is recorded on the work order")
	check(round_trip(model),"a closed work order saves and validates")
	var legacy=maintained()
	check(legacy.service_station(1).contains("planned for"),"the Service button plans a work order when work orders are enabled")
	check(legacy.s.maintenance.orders[0].kind=="planned" and legacy.s.maintenance.orders[0].state=="planned","the planned order waits for the machine")
	legacy.tick()
	check(legacy.s.maintenance.orders[0].state in ["waiting","repair"] and legacy.s.stations[1].get("holds",{}).has("maintenance"),"planned service starts when the machine is idle")

func planned_against_breakdown() -> void:
	var model=maintained()
	model.s.supply.spares=2
	for station in model.s.stations: station.wear=120
	var comparison: Dictionary=Maintenance.compare_policies(model,Model.SHIFT_LENGTH)
	var planned: Dictionary=comparison.planned
	var breakdown: Dictionary=comparison.breakdown
	check(comparison.same_orders and model.s.maintenance.orders.is_empty(),"both policies run on copies of the same orders")
	check(planned.planned>=1 and planned.breakdowns==0,"planned service avoids the breakdowns: %s" % str(planned))
	check(breakdown.breakdowns>=1 and breakdown.planned==0,"waiting for failure gives breakdowns: %s" % str(breakdown))
	check(planned.downtime!=breakdown.downtime and planned.maintenance_cost!=breakdown.maintenance_cost,"downtime and cost differ between the policies")
	check(planned.completed>=breakdown.completed,"planned service completes at least as many orders: %d vs %d" % [planned.completed,breakdown.completed])
	print("MAINTENANCE COMPARE planned=%s breakdown=%s" % [str(planned),str(breakdown)])

## #1282: the mark is saved, shows what stops and moves the planned service threshold.
func criticality() -> void:
	var model=maintained("planned")
	var down: Dictionary=Maintenance.consequence(model,0)
	check(down.orders>0 and down.stopped==down.orders and down.due>=0,"the only Cutting machine stops every open order that needs it: %s" % str(down))
	var spare_machine=model.copy_model()
	spare_machine.s.stations.append(spare_machine.s.stations[0].duplicate(true))
	check(Maintenance.consequence(spare_machine,0).stopped==0 and Maintenance.consequence(spare_machine,0).orders==down.orders,"a second Cutting machine covers them")
	check(Maintenance.service_threshold(model,0)==100 and not model.s.stations[0].has("criticality"),"standard keeps the threshold")
	# Same machines at 80 wear, one marked each way.
	var runs: Dictionary={}
	for mark in Maintenance.CRITICALITY:
		var sample=model.copy_model()
		if mark!="standard": check(Maintenance.set_criticality(sample,0,mark).contains("marked"),"marked "+mark)
		sample.s.stations[0].wear=80
		sample.tick()
		runs[mark]=sample.s.maintenance.orders.any(func(order): return int(order.station)==0)
		check(round_trip(sample),mark+" saves and validates")
	check(runs.critical and not runs.standard and not runs.run_to_failure,"only the critical machine is serviced at 80 wear: %s" % str(runs))
	Maintenance.set_criticality(model,0,"run_to_failure")
	model.s.stations[0].wear=120
	model.tick()
	check(not model.s.maintenance.orders.any(func(order): return int(order.station)==0),"run to failure opens no planned service")
	model.s.stations[0].criticality="vital"
	check(not Maintenance.valid_state(model.s),"a crafted criticality is rejected")

## #1283: two machines, one technician, one spare; the manager's choice decides which returns.
func backlog_priority() -> void:
	var model=maintained()
	model.s.supply.spares=0
	model.s.stations[0].broken=true
	model.s.stations[1].broken=true
	model.tick()
	check(model.s.maintenance.orders.size()==2 and Maintenance.backlog(model)[0].station==0,"both wait, oldest first")
	model.s.supply.spares=1
	var finished: Dictionary={}
	for first in [0,1]:
		var sample=model.copy_model()
		var order: Dictionary=sample.s.maintenance.orders[first]
		var other: Dictionary=sample.s.maintenance.orders[1-first]
		if first==1: check(Maintenance.prioritise(sample,int(order.id)).contains("now first"),"the manager puts the second order first")
		check(Maintenance.backlog(sample)[0].id==order.id,"the backlog shows the choice on top")
		sample.tick()
		check(order.state=="repair" and other.state=="waiting" and other.waiting_for=="a maintenance technician","the chosen machine is repaired, the other waits with a reason")
		check(Maintenance.prioritise(sample,int(order.id)).contains("not started"),"a repair under way cannot be reordered")
		check(run_until(sample,40,func(): return order.state=="restart"),"the chosen repair finishes")
		check(sample.s.stations[int(order.station)].holds.maintenance==order.id,"the restart hold stays until the checks pass")
		check(round_trip(sample),"a prioritised backlog saves and validates")
		for minute in 120:
			sample.tick()
			Maintenance.crew_restart(sample)
		check(order.state=="closed" and other.waiting_for=="a spare part","the chosen machine returns, the other waits for a spare")
		finished[first]=sample.s.jobs.map(func(job): return [job.stage,job.status])
	check(finished[0]!=finished[1],"the orders progress differently with the choice: %s" % str(finished))
	var crafted=model.copy_model()
	crafted.s.maintenance.orders[0].priority=0
	check(not Maintenance.valid_state(crafted.s),"a crafted priority is rejected")

## #1284: one horizon, two rows from the existing cost and risk models, each routed to an existing action.
func keep_or_replace() -> void:
	var model=maintained("planned")
	model.s.stations[0].wear=130
	var result: Dictionary=Maintenance.keep_or_replace(model,0)
	check(result.shifts==4 and result.work_per_shift>0 and result.risk_now>0.0,"one horizon over the booked work: %s" % str(result))
	check(result.keep.cash_now==Model.SERVICE_COST and result.replace.cash_now>result.keep.cash_now,"replacing costs more now")
	check(result.keep.service_cost==result.replace.service_cost and result.keep.risk_after==result.replace.risk_after,"both start from zero wear")
	check(result.keep.total==result.keep.cash_now+result.keep.service_cost and result.keep.downtime>result.keep.downtime_now,"totals add up")
	var often: Dictionary=Maintenance.expected_cycles(880,100,true)
	var never: Dictionary=Maintenance.expected_cycles(880,Model.FAILURE_WEAR,false)
	check(often.breakdowns<never.breakdowns and never.services==0.0,"planned service lowers expected breakdowns")
	var keep=model.copy_model()
	check(Maintenance.plan(keep,0,int(keep.s.minute)).contains("Work order") and keep.s.maintenance.orders.size()==1,"keep opens a work order")
	var swap=model.copy_model()
	var owner: String=swap.s.workers[0].name
	check(Maintenance.choose_replace(swap,0,owner).contains("CP-") and swap.s.capital.projects[0].option=="replace","replace plans a capital project")
	check(swap.s.capital.projects[0].cash_needed==result.replace.cash_now,"the project carries the compared cash")
	check(Maintenance.choose_replace(swap,0,owner).contains("already open"),"a second project is refused")
	check(round_trip(swap) and round_trip(keep),"both choices save and validate")

## #1285: the same keyed draws with no fix, the matching fix and a wrong one.
func recurring_failure() -> void:
	var model=maintained()
	model.s.supply.spares=4
	check(Maintenance.fix_cause(model,0,"alignment").contains("more than once"),"one machine history is needed before a fix")
	for n in 2:
		model.s.stations[0].broken=true
		model.tick()
		for minute in 60:
			Maintenance.crew_restart(model)
			model.tick()
	check(Maintenance.failures(model,0).size()==2 and Maintenance.recurring(model,0) and not Maintenance.recurring(model,1),"a repeat failure is read from the retained work orders")
	var cause: String=Maintenance.true_cause(model,0)
	var wrong: String=Maintenance.CAUSES.keys().filter(func(key): return key!=cause)[0]
	var counts: Dictionary={}
	for fix in ["",cause,wrong]:
		var sample=model.copy_model()
		if not fix.is_empty(): check(Maintenance.fix_cause(sample,0,fix).contains("fitted"),"fix fitted: "+fix)
		var failed: Array=[]
		var wear: int=0
		var state: Dictionary=Maintenance.hazard(sample)
		state.stations[0]=[0,0,0.0,0]
		for event in 200:
			wear+=20
			sample.s.stations[0].wear=wear
			if Maintenance.fails(sample,0):
				failed.append(event)
				wear=0
				state.stations[0]=[int(state.stations[0][0]),0,0.0,0]
		counts[fix]=failed
		check(round_trip(sample),"fitted fixes save and validate")
	check(counts[cause].size()<counts[""].size(),"the matching fix lowers later failures: %d vs %d" % [counts[cause].size(),counts[""].size()])
	check(counts[wrong]==counts[""],"a wrong fix brings the same failures back")
	var fixed=model.copy_model()
	Maintenance.fix_cause(fixed,0,cause)
	check(Maintenance.fix_cause(fixed,0,cause).contains("already"),"a fix is fitted once")
	check(Maintenance.risk(fixed,0,60)<Maintenance.risk(model,0,60),"the shown risk follows the fix")
	fixed.s.stations[0].cause_fixes=["gremlins"]
	check(not Maintenance.valid_state(fixed.s),"a crafted cause is rejected")

## #1286: preview two shifts, run the overhaul, and refuse restart until the checks are recorded.
func scheduled_overhaul() -> void:
	var model=maintained()
	model.s.supply.spares=1
	var rows: Array=Maintenance.overhaul_preview(model,0)
	check(rows.size()==2 and not rows[0].next and rows[1].next and rows[1].start==model.shift_limit(),"this shift and the next are previewed: %s" % str(rows))
	check(rows[0].held>0 and rows[0].technicians==[3] and rows[0].spares==1 and rows[1].held<=rows[0].held,"held orders, technician and spares are shown")
	var later=model.copy_model()
	check(Maintenance.plan(later,0,int(rows[1].start),"overhaul").contains("Work order"),"next shift can be booked")
	for minute in 20: later.tick()
	check(later.s.maintenance.orders[0].state=="planned" and not later.s.stations[0].has("holds"),"the machine runs until its window")
	Maintenance.plan(model,0,int(model.s.minute),"overhaul")
	var order: Dictionary=model.s.maintenance.orders[0]
	for minute in 40: model.tick()
	check(order.state=="waiting" and order.waiting_for=="a spare part","one spare is not enough")
	model.s.supply.spares=2
	model.tick()
	check(order.state=="repair" and int(model.s.supply.spares)==0,"the overhaul takes two spares")
	check(round_trip(model),"an overhaul saves and validates")
	check(run_until(model,120,func(): return order.state=="restart"),"the overhaul finishes")
	check(model.s.stations[0].cause_fixes.size()==Maintenance.CAUSES.size(),"the overhaul puts every cause right")
	check(Maintenance.restart(model,order.id,3).contains("Guards refitted") and order.state=="restart","restart is refused until the checks are recorded")
	for item in model.s.maintenance.checks: Maintenance.record_check(model,order.id,item,3)
	var report: String=Maintenance.restart(model,order.id,3)
	check(report.contains("Planned %dm down, actual %dm" % [Maintenance.OVERHAUL_TIME,order.downtime]) and order.downtime>Maintenance.OVERHAUL_TIME,"planned against actual downtime: "+report)
	check(round_trip(model),"a closed overhaul saves and validates")

func business(roles: bool=false):
	var model=Model.new()
	model.start_business(1)
	if roles:
		check(Delegation.appoint(model,"floor",1,2,500).contains("backup "),"floor lead appointed")
	return model

func continuity_responses() -> void:
	var model=business()
	check(Maintenance.disrupt(model,"utilities",5,30,"shift_work",[0]).contains("scheduled"),"a utilities loss is scheduled")
	for minute in 6: model.tick()
	check(model.s.stations[0].holds.utility==1 and not model.s.stations[1].has("holds"),"shifted work stops only the machine without power")
	check(round_trip(model),"an active disruption saves and validates")
	run_until(model,40,func(): return model.s.continuity.events[0].state=="ended")
	check(not model.s.stations[0].has("holds"),"power returns and the stop clears")
	var shutdown=business()
	Maintenance.disrupt(shutdown,"systems",1,20,"controlled_shutdown")
	shutdown.tick()
	var released: int=int(shutdown.s.released)
	for minute in 10: shutdown.tick()
	check(int(shutdown.s.released)==released and shutdown.s.stations.all(func(station): return station.holds.utility==1),"a controlled shutdown stops release and every machine")
	var fallback=business()
	Maintenance.disrupt(fallback,"systems",1,40,"manual_fallback")
	for minute in 30: fallback.tick()
	check(int(fallback.s.continuity.events[0].cost)==Maintenance.FALLBACK_COST*30 and int(fallback.s.released)>0,"manual fallback keeps releasing orders at a cost per minute")
	var supplier=business()
	supplier.buy_material(0,0)
	var arrival: int=int(supplier.s.supply.incoming[0].arrival)
	Maintenance.disrupt(supplier,"supplier",1,60,"shift_work",[],Model.SUPPLIERS[0].name)
	supplier.tick()
	check(int(supplier.s.supply.incoming[0].arrival)==61 and arrival<61,"losing a supplier holds its deliveries to the end of the disruption")
	var transport=business()
	Maintenance.disrupt(transport,"transport",1,1000,"shift_work")
	transport.tick()
	check(Maintenance.dispatch_blocked(transport),"a transport disruption stops dispatch")
	var compare: Dictionary=Maintenance.compare_responses(business(),"utilities",5,60,120,[1])
	var outcomes: Array=Maintenance.RESPONSES.map(func(response): return compare[response].completed+compare[response].released*100+compare[response].cost*10000)
	check(compare.manual_fallback.cost>0 and compare.shift_work.cost==0 and compare.controlled_shutdown.released<=compare.shift_work.released,"the three responses are compared on the same state: %s" % str(compare))
	check(outcomes[0]!=outcomes[1] or outcomes[1]!=outcomes[2],"the responses lead to different results")
	print("CONTINUITY COMPARE %s" % str(compare))

func continuity_recovery() -> void:
	var model=business(true)
	model.buy_material(1,0)
	Maintenance.disrupt(model,"supplier",2,40,"controlled_shutdown",[],Model.SUPPLIERS[0].name)
	check(Maintenance.recover(model,1,1).contains("after the disruption"),"recovery waits for the disruption to end")
	run_until(model,60,func(): return model.s.continuity.events[0].state=="ended")
	var changed=model.copy_model()
	var result: String=Maintenance.recover(model,1,1)
	check(result.contains("quantities intact") and result.contains("authorisations intact") and result.contains("commitments intact"),"recovery keeps quantities, authorisations and commitments: "+result)
	check(model.s.continuity.events[0].recovered.quantities and model.s.continuity.events[0].recovered.commitments,"the recovery check is recorded")
	check(round_trip(model),"a recovered disruption saves and validates")
	changed.s.jobs[3].due=int(changed.s.jobs[3].due)+30
	changed.s.stations[2].stop_work=true
	result=Maintenance.recover(changed,1,1)
	check(result.contains("authorisations CHANGED") and result.contains("commitments CHANGED"),"a moved promise or changed stop-work is caught at recovery: "+result)
	var lost=business(true)
	Maintenance.disrupt(lost,"systems",1,5,"shift_work")
	run_until(lost,10,func(): return lost.s.continuity.events[0].state=="ended")
	lost.s.jobs[0].units=int(lost.s.jobs[0].get("units",1))+3
	check(Maintenance.recover(lost,1,0).contains("floor lead"),"recovery needs the acting floor lead, general manager or business lead")
	check(Maintenance.recover(lost,1,1).contains("quantities CHANGED"),"a changed order quantity is caught at recovery")

func scenario_and_validation() -> void:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.maintenance={"restart_checks":["Guards refitted"],"policy":"planned","threshold":90}
	data.disruptions=[{"kind":"utilities","start":10,"duration":20,"response":"shift_work","stations":[0]}]
	var loaded: Dictionary=Scenario.parse(JSON.stringify(data))
	check(loaded.has("model") and loaded.model.s.maintenance.policy=="planned" and loaded.model.s.continuity.events.size()==1,"a scenario imports maintenance and disruptions: "+str(loaded.get("error","")))
	data.disruptions[0].response="panic"
	check(Scenario.parse(JSON.stringify(data)).get("error","").contains("Disruption"),"a scenario disruption needs a known response")
	var model=maintained()
	model.s.supply.spares=0
	model.s.stations[0].wear=Model.FAILURE_WEAR-3
	run_until(model,80,func(): return not model.s.maintenance.orders.is_empty())
	Maintenance.disrupt(model,"utilities",int(model.s.minute)+1,30,"shift_work",[1])
	model.tick()
	check(round_trip(model),"open work order and active disruption save together")
	var crafted: Array=[
		["maintenance hold without an order",func(state): state.stations[1].holds={"maintenance":99}],
		["an unknown order state",func(state): state.maintenance.orders[0].state="fixed"],
		["a restart check that is not listed",func(state): state.maintenance.orders[0].checks={"Painted":0}],
		["two open orders on one machine",func(state): state.maintenance.orders.append(state.maintenance.orders[0].duplicate(true)); state.maintenance.orders[1].id=2; state.maintenance.next=3],
		["a utility hold without an active event",func(state): state.stations[2].holds={"utility":7}],
		["an unknown disruption response",func(state): state.continuity.events[0].response="ignore"],
		["an unknown station hold",func(state): state.stations[2].holds={"magic":1}],
	]
	for entry in crafted:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		entry[1].call(bad)
		check(not Save.check_state(Save.normalize(bad)),"a crafted save with %s is rejected" % entry[0])

func overlapping_shutdown() -> void:
	for shutdown_first in [true,false]:
		var model=business()
		var first: Array=["systems",1,60,"controlled_shutdown"] if shutdown_first else ["systems",1,60,"manual_fallback"]
		var second: Array=["systems",1,60,"manual_fallback"] if shutdown_first else ["systems",1,60,"controlled_shutdown"]
		Maintenance.disrupt(model,first[0],first[1],first[2],first[3])
		Maintenance.disrupt(model,second[0],second[1],second[2],second[3])
		model.tick()
		var released: int=int(model.s.released)
		for minute in 10: model.tick()
		check(int(model.s.released)==released,"a controlled shutdown stops release whatever the event order (%s)" % str(shutdown_first))
		var power=business()
		var utility: Array=["utilities",1,60,"manual_fallback" if shutdown_first else "shift_work",[0]]
		if shutdown_first: Maintenance.disrupt(power,"systems",1,60,"controlled_shutdown")
		Maintenance.disrupt(power,utility[0],utility[1],utility[2],utility[3],utility[4])
		if not shutdown_first: Maintenance.disrupt(power,"systems",1,60,"controlled_shutdown")
		var shutdown_id: int=1 if shutdown_first else 2
		var held: bool=true
		for minute in 10:
			power.tick()
			if minute>0: held=held and power.s.stations[0].get("holds",{}).get("utility",-1)==shutdown_id
		check(held,"a utility response never lifts or takes over a controlled shutdown's hold (%s)" % str(shutdown_first))
	var ending=business()
	Maintenance.disrupt(ending,"systems",1,60,"controlled_shutdown")
	Maintenance.disrupt(ending,"utilities",1,5,"shift_work",[0])
	for minute in 10: ending.tick()
	check(ending.s.stations[0].get("holds",{}).get("utility",-1)==1,"a utility event ending under a shutdown leaves the shutdown hold")

func event_log_recycles() -> void:
	var model=business()
	for n in Maintenance.MAX_EVENTS: Maintenance.disrupt(model,"systems",100,5,"shift_work")
	check(Maintenance.disrupt(model,"systems",100,5,"shift_work").contains("at most"),"a log of open disruptions refuses another")
	model.s.continuity.events[2].state="recovered"
	model.s.continuity.events[4].state="recovered"
	check(Maintenance.disrupt(model,"systems",100,5,"shift_work").contains("scheduled"),"a full log drops its oldest recovered disruption")
	var ids: Array=model.s.continuity.events.map(func(event): return int(event.id))
	check(model.s.continuity.events.size()==Maintenance.MAX_EVENTS and 3 not in ids and 5 in ids and Maintenance.MAX_EVENTS+1 in ids,"only the oldest recovered disruption is dropped: %s" % str(ids))
