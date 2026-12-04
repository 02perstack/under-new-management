extends "res://tests/test_case.gd"
## Build 17A maintenance and continuity: ACC-277 (MF-016) work orders, technician and spare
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

func run() -> void:
	breakdown_work_order()
	planned_against_breakdown()
	continuity_responses()
	continuity_recovery()
	overlapping_shutdown()
	event_log_recycles()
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
