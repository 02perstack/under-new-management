extends SceneTree
const Scenario=preload("res://game/sim/scenario_io.gd")
const Shipping=preload("res://game/sim/shipping.gd")
const Simulation=preload("res://game/sim/simulation.gd")

func _initialize() -> void:
	check_existing_outbound()
	check_existing_inbound()
	print("PASS: opposing yard admission reserves the existing truck's traversal, preserves pickup deadlines and replays serialized queues deterministically without starvation")
	quit()

func fixture():
	var source=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-routed-receiving.json"))
	var model=Scenario.parse(JSON.stringify(source)).model
	model.s.site.receiving=[0,5]
	model.s.site.dispatch=[10,5]
	model.s.site.mask=["............","............","............","............","############","............","############","............","............","............"]
	model.s.shipping.yard_gate=[11,5]
	model.s.shipping.erase("yard_check_corners")
	model.s.supply.receiving.yard_gate=[11,5]
	model.s.supply.receiving.dock={}
	return model

func check_existing_outbound() -> void:
	var model=fixture()
	var outbound: Dictionary=model.s.shipping
	var inbound: Dictionary=model.s.supply.receiving
	model.s.minute=55
	outbound.yard_truck={"cell":[10,5],"phase":"Departing","departure":55}
	for minute in range(56,61):
		model.s.minute=minute
		model.Receiving.approach_ready(model,inbound,model.s.supply.incoming)
		Shipping.advance_yard_truck(model)
		print("YARD minute=",minute," inbound=",inbound.get("yard_truck",{})," outbound=",outbound.get("yard_truck",{}))
	assert(not outbound.has("yard_truck") or outbound.yard_truck.phase!="Departing","Existing outbound occupant must clear shared single lane")
	assert(inbound.has("yard_truck"),"Queued inbound must subsequently enter")
	print("PASS: existing departing truck clears before incoming truck enters shared single lane")

func check_existing_inbound() -> void:
	var model=fixture()
	var inbound: Dictionary=model.s.supply.receiving
	var outbound: Dictionary=model.s.shipping
	model.s.minute=50
	inbound.yard_truck={"cell":[6,5],"phase":"Approaching","heading":[-1,0]}
	Shipping.advance_yard_truck(model)
	assert(not outbound.has("yard_truck"),"Outgoing arrival waits outside lane reserved by an existing inbound")
	var restored=Simulation.new()
	restored.s=JSON.parse_string(JSON.stringify(model.s))
	var entry_minute=-1
	for minute in range(51,100):
		advance_fixture(model,minute)
		advance_fixture(restored,minute)
		assert(JSON.parse_string(JSON.stringify(model.s))==JSON.parse_string(JSON.stringify(restored.s)),"Serialized queue must replay deterministically")
		if inbound.has("yard_truck") and outbound.has("yard_truck"):
			assert(inbound.yard_truck.cell!=outbound.yard_truck.cell,"Trucks must never overlap")
		if outbound.has("yard_truck") and entry_minute<0:
			entry_minute=minute
			assert(outbound.yard_truck.departure==90,"Missed minute 55 cutoff must not be shifted or granted retroactively")
	assert(entry_minute>55 and entry_minute<=90,"Outbound must enter next available scheduled collection")
	assert(not inbound.has("yard_truck"),"Inbound clears lane without starvation")
	print("PASS: existing inbound clears narrow lane, outbound enters at ",entry_minute," for unchanged departure 90; serialized replay identical")

func advance_fixture(model, minute: int) -> void:
	model.s.minute=minute
	var inbound: Dictionary=model.s.supply.receiving
	# One original supplier truck only; keep subsequent arrivals outside this
	# synthetic route/admission fixture after its observed departure.
	if inbound.has("yard_truck"):
		if inbound.yard_truck.phase=="At dock": inbound.yard_truck.phase="Departing"
		model.Receiving.approach_ready(model,inbound,model.s.supply.incoming)
	Shipping.advance_yard_truck(model)
	Shipping.mark_yard_departure(model)
