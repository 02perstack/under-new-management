extends "res://tests/test_case.gd"
## ACC-361 (#110): a shift handover with a checklist. Facts are read from the live model and never changed by
## what is written; omitted facts are recorded, not lost; an omitted machine fault is found later and the repair
## starts later; saves reload identically.
## Fixture: Business 1 with Jules (1) as floor lead and Ren (2) as backup, one spare part, Assembly (station 1)
## broken, Inspection (station 2) stopped for a safety report, 8 sheet stock ordered (arrives minute 28).
## Facts (sorted): custody|0|28, fault|station:1, safety|station:2. Sam (3) writes the handover, Mara (0) takes over at minute 0.
## Repair takes 26 minutes. A written fault is answered at takeover, so the machine is back at minute 26. An omitted one
## is found at minute 10 (the discovery walk) and answered in that tick: back at minute 35.

const Model=preload("res://game/sim/simulation.gd")
const Handover=preload("res://game/sim/handover.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Save=preload("res://game/sim/save_validation.gd")
const FAULT="fault|station:1"
const SAFETY="safety|station:2"
const CUSTODY="custody|0|28"

func fixture() -> Model:
	var model=Model.new()
	model.start_business(1)
	Delegation.appoint(model,"floor",1,2,500)
	model.s.supply.spares=1
	model.s.stations[1].broken=true
	Safety.stop_work(model,1,2,"Guard fault","Guard loose")
	model.buy_material(0)
	return model

func physical(model) -> String:
	return JSON.stringify([model.s.stations.map(func(s): return [s.get("broken",false),s.get("holds",{})]),model.s.supply.stock,model.s.supply.incoming,model.s.supply.spares,model.s.cash])

## {fixed, worked, model}: run 60 minutes after a handover that wrote `written`.
func branch(written: Array, inspect_at: String="") -> Dictionary:
	var model=fixture()
	check(Handover.create(model,3,written).ok,"handover written")
	check(Handover.take_over(model,1,0).ok,"handover taken over")
	if inspect_at!="": Handover.inspect(model,1,inspect_at)
	var fixed: int=-1
	for i in 60:
		model.tick()
		if fixed<0 and not model.s.stations[1].broken: fixed=int(model.s.minute)
	return {"fixed":fixed,"worked":int(model.s.stations[1].worked),"model":model}

func run() -> void:
	var model=fixture()
	check(Handover.facts(model).map(func(f): return f.key)==[CUSTODY,FAULT,SAFETY],"the three facts are read from the live model")
	# Refusals change nothing.
	var before: String=JSON.stringify(model.s)
	check(not Handover.create(model,9,[]).ok and not Handover.create(model,3,["fault|station:0"]).ok and JSON.stringify(model.s)==before,"a bad author or an unknown fact is refused with no change")
	var bare=Model.new()
	check(not Handover.create(bare,0,[]).ok,"a handover needs a running business")
	var made: Dictionary=Handover.create(model,3,[CUSTODY,FAULT],{CUSTODY:"Kit due at 28, count it in"})
	check(made.ok and made.record.written==[CUSTODY,FAULT] and Handover.omitted(made.record)==[SAFETY] and made.record.notes[CUSTODY].begins_with("Kit"),"two facts written, the safety stop is recorded as omitted, not lost")
	check(not Handover.create(model,3,[]).ok,"a second handover for the same shift is refused until it is taken over")
	check(not Handover.take_over(model,1,3).ok and not Handover.take_over(model,9,0).ok and not Handover.take_over(model,1,0).ok==false,"the author cannot take their own handover; a different lead can")
	check(not Handover.take_over(model,1,0).ok,"a handover is taken over once")

	# Omission never changes the physical state: same stock, holds, cash and incoming either way.
	var a=fixture()
	var b=fixture()
	Handover.create(a,3,Handover.facts(a).map(func(f): return f.key))
	Handover.create(b,3,[])
	check(physical(a)==physical(b),"omitting every item changes no physical fact")
	Handover.take_over(b,1,0)
	for i in 30: b.tick()
	check(b.s.stations[2].holds.has("report") and Safety.reports(b.s)[0].stopped and Handover.problems(b,1).any(func(p): return p.key==SAFETY and not p.written),"an omitted safety stop stays in force and is listed as an unwritten problem")
	for rec in [a,b]:
		var r: Dictionary=Handover.records(rec)[0]
		check(r.facts.size()==r.written.size()+Handover.omitted(r).size(),"every fact is written or recorded as omitted")

	# The consequence: written fault repaired at takeover (back at 26), omitted fault found at 10 (back at 35).
	var full: Dictionary=branch([CUSTODY,FAULT,SAFETY])
	var omit: Dictionary=branch([CUSTODY,SAFETY])
	check(full.fixed==26 and omit.fixed==35,"the omitted machine fault is repaired 9 simulated minutes later: %d vs %d" % [full.fixed,omit.fixed])
	check(full.worked>omit.worked,"the later repair costs the machine real work: %d vs %d station-minutes" % [full.worked,omit.worked])
	var line: Dictionary=Handover.problems(omit.model,1).filter(func(p): return p.key==FAULT)[0]
	check(not line.written and line.late_by==10 and line.known_at==10 and line.response.minute==10 and line.line.contains("NOT written"),"the next shift's problem list traces the omission: "+line.line)
	# Inspecting the floor finds it at once; amending later finds it from the amendment.
	check(branch([CUSTODY,SAFETY],FAULT).fixed==26,"inspecting the machine at takeover removes the delay: the floor is always inspectable")
	var amended=fixture()
	Handover.create(amended,3,[CUSTODY,SAFETY])
	Handover.take_over(amended,1,0)
	for i in 5: amended.tick()
	check(Handover.amend(amended,1,FAULT,"Assembly down").ok and not Handover.amend(amended,1,FAULT).ok and Handover.records(amended)[0].amendments[0].minute==5,"the outgoing lead amends at minute 5")
	for i in 40: amended.tick()
	check(not amended.s.stations[1].broken and Handover.records(amended)[0].responses[FAULT].minute==6,"the amended fault is answered from the amendment (next tick)")
	# Exploit: no handover at all and nobody repairs: the fault just stays.
	var none=fixture()
	for i in 60: none.tick()
	check(none.s.stations[1].broken and int(none.s.supply.spares)==1,"skipping the handover leaves the fault unrepaired and the spare unused")

	# Saves: before acknowledgement and after receipt.
	var saved=fixture()
	Handover.create(saved,3,[CUSTODY,FAULT])
	var round_trip=func(m): return Save.normalize(JSON.parse_string(JSON.stringify(m.s)))
	check(Save.check_state(round_trip.call(saved)) and JSON.stringify(round_trip.call(saved).handover)==JSON.stringify(saved.s.handover),"a handover saved before acknowledgement reloads identically")
	Handover.take_over(saved,1,0)
	for i in 3: saved.tick()
	check(Save.check_state(round_trip.call(saved)) and JSON.stringify(round_trip.call(saved).handover)==JSON.stringify(saved.s.handover),"and after receipt, with its answered fault")
	check(Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(fixture().s)))),"an old save with no handover section is valid")
	for edit in [func(s): s.handover.records[0].written=["fault|station:9"],func(s): s.handover.records[0].aware={},func(s): s.handover.records[0].ack.by=9,func(s): s.handover.records[0].facts[0].kind="mood",func(s): s.handover.next=1]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(saved.s))
		edit.call(bad)
		check(not Save.check_state(Save.normalize(bad)),"a crafted handover record is rejected")
	if failures.is_empty(): print("PASS: handover %d checks: ACC-361 facts preserved apart from what is written, omissions recorded and traced, later repair after an omitted fault, saves." % checks)
	quit(0 if failures.is_empty() else 1)
