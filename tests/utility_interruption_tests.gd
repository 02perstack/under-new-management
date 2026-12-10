extends "res://tests/test_case.gd"
## ACC-362 (#23, power only): a power circuit stops exactly its machines; power returning restarts nothing; a
## safe-restart sequence brings them back one at a time; report, obstruction and maintenance holds are never
## cleared by it; in-process work and material are frozen, not changed; delay is the lost machine-minutes.
## Fixture: Business 1; circuit "Bay 1" feeds Cutting (0) and Assembly (1); Inspection (2) is on no circuit.
## Outage minutes [10,30). Floor lead Jules (1), backup Ren (2). Restart done at minute 35: Cutting is released at 35,
## Assembly RESTART_GAP=2 later at 37. Cutting held for work in ticks 10..35 = 26, Assembly 10..36 = 27: 53 machine-minutes.

const Model=preload("res://game/sim/simulation.gd")
const U=preload("res://game/sim/utility_interruption.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Draws=preload("res://game/sim/draws.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Save=preload("res://game/sim/save_validation.gd")

func fixture() -> Model:
	var model=Model.new()
	model.start_business(1)
	Delegation.appoint(model,"floor",1,2,500)
	U.define_circuit(model,"Bay 1",[0,1])
	return model

func to(model, minute: int) -> void:
	while int(model.s.minute)<minute: model.tick()

func keys(model, index: int) -> Array:
	return model.s.stations[index].get("holds",{}).keys()

func round_trip(model) -> Dictionary:
	return Save.normalize(JSON.parse_string(JSON.stringify(model.s)))

func material(model) -> Array:
	return [model.s.supply.stock.duplicate(),model.s.supply.used.duplicate(),model.s.supply.received.duplicate()]

func run() -> void:
	var model=fixture()
	check(U.define_circuit(model,"Empty",[]).begins_with("Name") and U.define_circuit(model,"Bad",[7]).begins_with("A circuit") and U.define_circuit(model,"Dup",[1,2]).begins_with("A machine is fed") and U.define_circuit(model,"Bay 1",[2]).begins_with("That circuit"),"circuits need existing machines, each on one circuit")
	var before: String=JSON.stringify(model.s)
	check(not U.schedule(model,"Nowhere",10,20).ok and not U.schedule(model,"Bay 1",-1,20).ok and not U.schedule(model,"Bay 1",10,0).ok and JSON.stringify(model.s)==before,"unknown circuits and bad times are refused with no change")
	Maintenance.disrupt(model,"utilities",20,20,"shift_work",[1])
	before=JSON.stringify(model.s)
	check(not U.schedule(model,"Bay 1",10,20).ok and JSON.stringify(model.s)==before,"an outage overlapping another power event on the same machine is refused with no change")
	var shut=fixture()
	Maintenance.disrupt(shut,"systems",10,20,"controlled_shutdown")
	check(not U.schedule(shut,"Bay 1",10,20).ok,"an outage during a controlled shutdown is refused")

	# The outage: independent holds first (obstruction on Cutting, a stop report on Assembly, a maintenance order on Assembly).
	var m=fixture()
	m.s.business.lead=0
	check(Safety.stop_work(m,1,1,"Guard fault","Guard loose").contains("Work stopped"),"Assembly is stopped by a report")
	Maintenance.configure(m,{"restart_checks":["Guards refitted"],"policy":"breakdown","threshold":100})
	m.s.workers[3].role="maintenance"
	Maintenance.plan(m,1,0)
	m.s.stations[1].holds.maintenance=1
	check(keys(m,0).is_empty() and keys(m,1).has("report"),"Cutting is free, Assembly carries a report")
	check(U.schedule(m,"Bay 1",10,20).ok and not U.schedule(m,"Bay 1",50,5).ok,"one outage per circuit until it is restored")
	var busy_before: int=-1
	var materials: Array=[]
	to(m,9)
	busy_before=int(m.s.stations[0].busy)
	materials=material(m)
	check(keys(m,0).is_empty() and busy_before>=0,"before the outage Cutting is processing: worker %d" % busy_before)
	to(m,11)
	check(keys(m,0).has("utility") and m.s.stations[0].holds.utility==1001 and keys(m,1).has("utility") and keys(m,2).is_empty() and not m.station_outage_active(m.s.stations[2]),"power loss holds exactly the circuit's machines; Inspection is untouched")
	check(m.validate_state(),"the state with an active outage validates")
	to(m,20)
	check(Hazards.place(m,"Pallet of sheet stock","pallet",[3,2]).contains("placed") and keys(m,0).has("obstruction"),"a pallet blocks Cutting's access during the outage")
	to(m,29)
	check(int(m.s.stations[0].busy)==busy_before and material(m)==materials,"in-process work and material are exactly where they were: frozen, not lost")
	to(m,32)
	var outage: Dictionary=U.find(m,1)
	check(outage.state=="restart" and keys(m,0).has("utility") and keys(m,1).has("utility"),"power is back at minute 30 but nothing restarts by itself")
	check(not U.restart_step(m,1,"energise",1).ok and not U.restart_step(m,1,"inspect_machines",0).ok and not U.restart_step(m,1,"verify_supply",3).ok,"steps run in order and need authority to verify")
	check(U.restart_step(m,1,"verify_supply",1).ok and not U.restart_step(m,1,"verify_supply",1).ok,"supply is verified once")
	var inspect: Dictionary=U.restart_step(m,1,"inspect_machines",3)
	check(inspect.ok and inspect.text.contains("keeps its") and inspect.text.contains("obstruction") and inspect.text.contains("report/maintenance") or inspect.text.contains("maintenance/report"),"the inspection says which machines this sequence will not restart: "+inspect.text)
	to(m,35)
	check(keys(m,0).has("utility") and keys(m,1).has("utility"),"waiting costs: still stopped at minute 35")
	check(U.restart_step(m,1,"energise",1).ok and not keys(m,0).has("utility") and keys(m,1).has("utility"),"energising brings Cutting back first")
	check(keys(m,0)==["obstruction"],"Cutting keeps its obstruction hold: restoring power cleared only the utility key")
	m.tick()
	check(keys(m,1).has("utility"),"Assembly waits RESTART_GAP minutes more")
	to(m,37)
	outage=U.find(m,1)
	check(outage.state=="restored" and outage.restored==37 and outage.lost==53,"restored at 37 with 53 machine-minutes lost (26 + 27)")
	check(not keys(m,1).has("utility") and keys(m,1).has("report") and keys(m,1).has("maintenance") and m.station_outage_active(m.s.stations[1]) and m.station_outage_active(m.s.stations[0]),"report, maintenance and obstruction holds all stay after the restore")
	check(m.validate_state() and Save.check_state(round_trip(m)) and JSON.stringify(round_trip(m)[U.KEY])==JSON.stringify(m.s[U.KEY]),"the restored state saves and reloads identically")
	# Delay emerges from the sim: the same fixture with no outage works longer.
	var base=fixture()
	base.s.business.lead=0
	to(base,60)
	var out=fixture()
	U.schedule(out,"Bay 1",10,20)
	to(out,32)
	U.restart_step(out,1,"verify_supply",1)
	U.restart_step(out,1,"inspect_machines",0)
	U.restart_step(out,1,"energise",1)
	to(out,60)
	check(out.s.stations[0].worked<base.s.stations[0].worked and out.s.stations[1].worked<base.s.stations[1].worked,"the outage costs real machine work (A %d vs %d, B %d vs %d)" % [out.s.stations[0].worked,base.s.stations[0].worked,out.s.stations[1].worked,base.s.stations[1].worked])
	# Saves mid-outage and mid-restart continue identically.
	var a=fixture()
	U.schedule(a,"Bay 1",10,20)
	to(a,25)
	check(Save.check_state(round_trip(a)),"a mid-outage save validates")
	var copy=a.copy_model()
	for model2 in [a,copy]:
		to(model2,32)
		U.restart_step(model2,1,"verify_supply",1)
		U.restart_step(model2,1,"inspect_machines",0)
		U.restart_step(model2,1,"energise",1)
		to(model2,50)
	check(JSON.stringify(a.s.stations.map(func(s): return s.worked))==JSON.stringify(copy.s.stations.map(func(s): return s.worked)) and JSON.stringify(a.s[U.KEY])==JSON.stringify(copy.s[U.KEY]),"a reloaded mid-outage copy ends identically")
	# Seeded timing is a keyed draw: same seed, same start, inside the window.
	var s1=fixture()
	var s2=fixture()
	var r1: Dictionary=U.schedule_seeded(s1,424242,"Bay 1",5,20,10)
	var r2: Dictionary=U.schedule_seeded(s2,424242,"Bay 1",5,20,10)
	var expected: int=5+int(Draws.unit(424242,"utility_outage","Bay 1",0)*16)
	check(r1.ok and r2.ok and U.find(s1,1).start==U.find(s2,1).start and U.find(s1,1).start==expected and expected>=5 and expected<=20,"seeded outage timing is the keyed draw: minute %d" % expected)
	# Old saves and crafted records.
	check(Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(Model.new().s)))) ,"an old save with no outage section is valid")
	var mid=fixture()
	U.schedule(mid,"Bay 1",10,20)
	to(mid,25)
	for edit in [func(s): s.utility_interruption.outages[0].state="broken",func(s): s.stations[2].holds={"utility":1001},func(s): s.utility_interruption.outages[0].stations=[2],func(s): s.stations[0].erase("holds"),func(s): s.utility_interruption.circuits={"X":[0],"Y":[0]}]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(mid.s))
		edit.call(bad)
		check(not Save.check_state(Save.normalize(bad)),"a crafted outage record is rejected")
	# ACC-1384: dismantling a wired machine keeps every circuit on its own machines, and undo puts the wiring back.
	var taken=fixture()
	U.define_circuit(taken,"Bay 2",[2])
	check(taken.dismantle_station(0).begins_with("Dismantled"),"a wired machine can be dismantled")
	check(str(taken.s[U.KEY].circuits)==str({"Bay 1":[0],"Bay 2":[1]}) and U.valid_state(round_trip(taken)),"the later machines keep their circuits: "+str(taken.s[U.KEY].circuits))
	check(taken.undo_layout()=="Layout change undone." and str(taken.s[U.KEY].circuits["Bay 1"])=="[0, 1]" and taken.state_problem()=="","undo restores the wiring")
	U.schedule(taken,"Bay 2",int(taken.s.minute),20)
	taken.tick()
	check(taken.dismantle_station(0).begins_with("Restore"),"not while an outage is open")
	if failures.is_empty(): print("PASS: utility interruption %d checks: ACC-362 selective power loss, safe restart sequence, independent holds kept, frozen in-process work, seeded timing, saves; ACC-1384 dismantling keeps circuits on the right machines." % checks)
	quit(0 if failures.is_empty() else 1)
