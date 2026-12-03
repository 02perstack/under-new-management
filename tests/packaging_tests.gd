extends SceneTree
## Build 14A packaging, packing stations, staging and load building. Model only; 15B surfaces it.
## ACC-190 MF-017: a part fits a carton, a same-mass longer part needs a skid; a heavy pump skid needs a
##   forklift station; a load is checked against the vehicle by kind, height, width, placement and payload.
## ACC-191 HF-08: editable carton/tote/pallet/skid/crate/rack profiles with tare, dunnage, supplies and
##   pack quantity; a load lists its contents, lots and serials and explains its weight.
## ACC-192 MF-018: stations block on capability, packers, capacity and supply shortage; a mislabelled
##   load is held alone with its contents and lots intact; repack keeps contents.
## ACC-193 MF-019/HF-10: two orders consolidate under customer rules; full staging blocks release from
##   packing with a visible decision and then blocks the station.
## ACC-198: packaging and outbound state validate, round-trip, reject corruption and author from a scenario.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const L=preload("res://game/ui/localization.gd")

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	part_fit()
	profiles_and_contents()
	stations()
	staging_and_consolidation()
	vehicle_fit()
	axle_preview()
	schema()
	spanish_messages()
	print("Packaging: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty():
		print("PASS: packaging profiles, packing stations, label holds, staging, consolidation, vehicle fit and axle-load preview.")
		quit(0)
	else:
		quit(1)

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

static func items() -> Array:
	var part=func(id: String, dims: Array, kg: int, policy: String="lot"):
		return {"id":id,"name":id,"kind":"manufactured","default_revision":1,"revisions":[{"revision":1,"unit":"ea","lot_policy":policy,
			"yield_percent":100,"dims_cm":dims,"mass_kg":kg,"bom":[],"stages":[],"substitutes":{},"route":""}]}
	return [part.call("BRK",[30,20,10],2),part.call("TUBE",[150,40,40],2,"serial"),part.call("PUMP",[140,90,100],600,"serial")]

static func scenario_data() -> Dictionary:
	return {
		"packaging":{
			"profiles":[
				{"id":"CTN","kind":"carton","name":"Carton","inner_cm":[40,30,30],"outer_cm":[42,32,32],"tare_kg":1,"dunnage_kg":1,"max_gross_kg":25,"max_pieces":4,"minutes":3,"supplies":{"CTN":1,"tape":1}},
				{"id":"TOTE","kind":"tote","name":"Tote","inner_cm":[55,35,30],"outer_cm":[60,40,32],"tare_kg":2,"max_gross_kg":30,"max_pieces":6,"minutes":2,"returnable":true},
				{"id":"PAL","kind":"pallet","name":"Pallet","inner_cm":[120,80,100],"outer_cm":[120,80,115],"tare_kg":20,"dunnage_kg":2,"max_gross_kg":1000,"max_pieces":40,"minutes":8,"stackable":true,"supplies":{"wrap":1}},
				{"id":"SKID","kind":"skid","name":"Skid","inner_cm":[200,100,120],"outer_cm":[200,100,130],"tare_kg":35,"dunnage_kg":5,"max_gross_kg":2000,"max_pieces":4,"minutes":12,"lift":"forklift","supplies":{"SKID":2}},
				{"id":"CRT","kind":"crate","name":"Crate","inner_cm":[160,110,120],"outer_cm":[170,120,135],"tare_kg":80,"dunnage_kg":10,"max_gross_kg":2500,"max_pieces":2,"minutes":30,"supplies":{"CRT":1}},
				{"id":"RACK","kind":"rack","name":"Return rack","inner_cm":[180,60,150],"outer_cm":[190,70,160],"tare_kg":60,"max_gross_kg":400,"max_pieces":12,"minutes":5,"lift":"forklift","returnable":true}],
			"stations":[
				{"id":"PK1","name":"Carton bench","kinds":["carton","tote"],"capacity":2,"staff_required":1},
				{"id":"PK2","name":"Heavy pack","kinds":["pallet","skid","crate","rack"],"capacity":2,"staff_required":2,"lift":"forklift"}],
			"supplies":{"CTN":10,"tape":10,"wrap":5,"SKID":4,"CRT":1}},
		"outbound":{
			"staging_capacity":1,"loader_minutes_per_position":2,
			"carriers":[
				{"id":"TRUCK","name":"Line haul","service":"scheduled","slots":[100,300],"cutoff_minutes":10,"transit_minutes":60,"cost":400,"missed_fee":150,
					"interior_cm":[1200,240,250],"door_cm":[240,250],"payload_kg":10000,"positions":10,"eligible":["carton","tote","pallet","skid","crate","rack"]},
				{"id":"VAN","name":"Parcel van","service":"parcel","slots":[150],"cutoff_minutes":5,"transit_minutes":30,"cost":90,
					"interior_cm":[300,150,140],"door_cm":[140,130],"payload_kg":700,"positions":2,"eligible":["carton","tote"]},
				{"id":"DED","name":"Dedicated truck","service":"dedicated","lead_minutes":20,"transit_minutes":40,"cost":900,
					"interior_cm":[600,240,250],"door_cm":[240,250],"payload_kg":5000,"positions":5,"eligible":["carton","tote","pallet","skid","crate","rack"]}],
			"customers":[
				{"id":"ACME","name":"Acme Pumps","consolidate":true,"partial":true,"max_wait_minutes":400,"terms_minutes":1440},
				{"id":"SOLO","name":"Solo Works","consolidate":false,"partial":false,"max_wait_minutes":100}],
			"orders":[
				{"id":"O1","customer":"ACME","item":"BRK@1","qty":10,"due":200,"price":50},
				{"id":"O2","customer":"ACME","item":"TUBE@1","qty":1,"due":200,"price":300},
				{"id":"O3","customer":"SOLO","item":"BRK@1","qty":4,"due":200,"price":50},
				{"id":"O4","customer":"ACME","item":"PUMP@1","qty":1,"due":400,"price":9000}],
			"authorisers":["Quality lead"]}}

static func make_model() -> Dictionary:
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	scenario.merge(scenario_data(),true)
	return Scenario.parse(JSON.stringify(scenario))

func line(key: String, qty: int, order: String, lots: Array=[], serials: Array=[]) -> Dictionary:
	return Packaging.content_line(items(),key,qty,order,lots,serials)

func part_fit() -> void:
	var parsed: Dictionary=make_model()
	check(parsed.has("model"),"the packaging scenario parses: "+str(parsed.get("error","")))
	if not parsed.has("model"): return
	var pk: Dictionary=parsed.model.s[Packaging.KEY]
	var bracket: Dictionary=Packaging.choose(pk,[line("BRK",2,"O1")])
	check(bracket.get("profile")=="CTN" and bracket.rejected.is_empty(),"a 2 kg bracket goes in a carton")
	var tube: Dictionary=Packaging.choose(pk,[line("TUBE",1,"O2",[],["T-1"])])
	check(tube.get("profile")=="SKID","a 2 kg tube of the same mass needs a skid: "+str(tube))
	check(tube.rejected.size()==3 and tube.rejected[0].reason=="TUBE@1 (150×40×40 cm) does not fit inside the Carton (40×30×30 cm inside).","the carton rejection gives the size reason: "+str(tube.rejected))
	check(tube.rejected[2].reason.contains("Pallet"),"each rejected profile is named")
	check(Packaging.fit_issue(pk.profiles[0],[line("BRK",5,"O1")])=="The Carton holds at most 4 pieces; this load has 5.","pack quantity is enforced")
	var heavy: Dictionary=pk.profiles[0].duplicate(true)
	heavy.max_gross_kg=9
	check(Packaging.fit_issue(heavy,[line("BRK",4,"O1")])=="The Carton is rated to 9 kg; this load is 10 kg.","rated gross mass includes tare and dunnage")
	var pump: Dictionary=Packaging.choose(pk,[line("PUMP",1,"O4",[],["P-77"])])
	check(pump.get("profile")=="SKID" and Packaging.required_lift(Packaging.find(pk.profiles,"SKID"),640)=="forklift","a heavy pump goes on a skid that needs a forklift")
	var bench: Dictionary=Packaging.pack(pk,"PK1","SKID",[line("PUMP",1,"O4",[],["P-77"])],10)
	check(bench.get("error")=="Carton bench cannot pack a skid.","the carton bench cannot build a skid")
	var hand: Dictionary=pk.duplicate(true)
	Packaging.find(hand.stations,"PK2").lift="hand"
	Packaging.find(hand.profiles,"SKID").lift="hand"
	check(Packaging.pack(hand,"PK2","SKID",[line("PUMP",1,"O4",[],["P-77"])],10).get("error")=="This Skid weighs 640 kg and needs a forklift; Heavy pack has hand only.","a heavy load needs lifting equipment the station has")
	var packed: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("PUMP",1,"O4",[],["P-77"])],10)
	check(packed.has("load") and packed.load.gross_kg==640 and packed.load.lift=="forklift","the pump skid packs at the heavy station with a forklift")

func profiles_and_contents() -> void:
	var pk: Dictionary=make_model().model.s[Packaging.KEY]
	check(Packaging.KINDS==["carton","tote","pallet","skid","crate","rack"] and pk.profiles.size()==6,"carton, tote, pallet, skid, crate and returnable rack profiles exist")
	check(Packaging.find(pk.profiles,"RACK").returnable and Packaging.find(pk.profiles,"TOTE").returnable and Packaging.find(pk.profiles,"PAL").stackable,"returnable and stackable flags are kept")
	var edited: Dictionary=Packaging.find(pk.profiles,"CTN").duplicate(true)
	edited.tare_kg=2
	edited.max_pieces=6
	edited.inner_cm=[45,30,30]
	edited.outer_cm=[47,32,32]
	check(Packaging.edit_profile(pk,edited).is_empty() and Packaging.find(pk.profiles,"CTN").tare_kg==2,"a profile is editable")
	var broken: Dictionary=edited.duplicate(true)
	broken.inner_cm=[50,30,30]
	check(Packaging.edit_profile(pk,broken)=="CTN inner dimensions must fit inside its outer dimensions.","an impossible profile edit is refused")
	broken=edited.duplicate(true)
	broken.max_gross_kg=3
	check(Packaging.edit_profile(pk,broken)=="CTN rated gross mass must exceed its tare and dunnage.","rated mass must exceed tare and dunnage")
	var result: Dictionary=Packaging.pack(pk,"PK1","CTN",[line("BRK",3,"O1",["LOT-A"]),line("BRK",2,"O3",["LOT-B"])],20)
	check(result.has("load"),"a carton serving two orders packs: "+str(result.get("error","")))
	if not result.has("load"): return
	var unit_load: Dictionary=result.load
	check(unit_load.id=="LD-0001" and unit_load.label=="O1,O3" and unit_load.net_kg==10 and unit_load.tare_kg==2 and unit_load.gross_kg==13,"a load has an id, a label for its orders and a weight breakdown")
	check(pk.supplies.CTN==9 and pk.supplies.tape==9,"packing consumes the profile's supplies")
	var text: Array=Packaging.describe(unit_load)
	check("3 × BRK@1 for order O1 lots LOT-A." in text and "Weight 13 kg = 10 kg parts + 2 kg tare + 1 kg dunnage." in text and "Serves orders O1, O3." in text,"a load explains what is inside, why it weighs that and which orders it serves: "+str(text))
	edited.tare_kg=5
	Packaging.edit_profile(pk,edited)
	check(unit_load.tare_kg==2,"a packed load keeps the profile values it was built with")
	var serial: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("TUBE",1,"O2",[],["T-1"])],20)
	check(serial.has("load") and serial.load.contents[0].serials==["T-1"],"serial numbers travel with a load")
	check(Packaging.pack(pk,"PK2","SKID",[line("TUBE",1,"O2",[],["T-1","T-2"])],20).get("error")=="TUBE@1 lists 2 serials for 1 pieces.","serials must match the piece count")

func stations() -> void:
	var pk: Dictionary=make_model().model.s[Packaging.KEY]
	var heavy: Dictionary=Packaging.find(pk.stations,"PK2")
	heavy.staff=1
	check(Packaging.pack(pk,"PK2","CRT",[line("PUMP",1,"O4")],30).get("error")=="Heavy pack needs 2 packers; 1 assigned.","a station without its packers cannot pack")
	heavy.staff=2
	var first: Dictionary=Packaging.pack(pk,"PK2","CRT",[line("PUMP",1,"O4",[],["P-1"])],30)
	check(first.has("load") and first.load.ready_at==60,"crate packing takes the profile's time")
	check(Packaging.pack(pk,"PK2","CRT",[line("PUMP",1,"O4",[],["P-2"])],31).get("error")=="Packaging shortage: Crate needs 1 CRT, 0 on hand.","a missing crate blocks that load")
	check(Packaging.pack(pk,"PK1","CTN",[line("BRK",2,"O1")],31).has("load"),"a crate shortage does not block a carton")
	var a: Dictionary=Packaging.pack(pk,"PK1","TOTE",[line("BRK",5,"O1",["LOT-A"])],32).load
	check(Packaging.pack(pk,"PK1","CTN",[line("BRK",1,"O3")],33).get("error")=="Carton bench is full: 2 loads are waiting to move to staging.","a station holds at most its capacity")
	check(Packaging.misprint(pk,a.id,"O3").is_empty(),"a label can be misprinted")
	var held: String=Packaging.verify_label(pk,a.id,34)
	check(held=="Load %s held: its label reads O3; its contents are for O1." % a.id and a.hold=="label","a wrong label holds the load")
	var others: Array=pk.loads.filter(func(x): return x.id!=a.id)
	check(others.all(func(x): return x.hold.is_empty()),"only the mislabelled load is held")
	check(a.contents[0].qty==5 and a.contents[0].lots==["LOT-A"],"the held load keeps its contents and lots")
	check(Packaging.relabel(pk,a.id,35).is_empty() and a.hold.is_empty() and Packaging.verify_label(pk,a.id,36).is_empty() and a.relabels==1,"a relabel releases the hold")
	check(Packaging.repack(pk,a.id,"CTN",37)=="The Carton holds at most 4 pieces; this load has 5.","repack checks the new profile")
	check(Packaging.repack(pk,a.id,"PAL",37)=="Carton bench cannot pack a pallet.","repack is limited to the kinds the load's station builds")
	var bench: Dictionary=Packaging.find(pk.stations,"PK1")
	bench.kinds.append("pallet")
	check(Packaging.repack(pk,a.id,"PAL",37)=="This Pallet weighs 32 kg and needs a forklift; Carton bench has hand only." and a.kind=="tote","repack needs the station's lifting gear")
	bench.lift="forklift"
	var tote_to_pallet: String=Packaging.repack(pk,a.id,"PAL",37)
	check(tote_to_pallet.is_empty() and a.kind=="pallet" and a.contents[0].lots==["LOT-A"] and a.gross_kg==10+20+2 and a.repacks==1,"repack moves the same contents and lots: "+tote_to_pallet)
	check(Packaging.state_issue(pk).is_empty(),"packaging stays valid after station work: "+Packaging.state_issue(pk))

func staging_and_consolidation() -> void:
	var model=make_model().model
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	var one: Dictionary=Packaging.pack(pk,"PK1","TOTE",[line("BRK",5,"O1")],0).load
	var two: Dictionary=Packaging.pack(pk,"PK1","TOTE",[line("BRK",5,"O1")],0).load
	check(LoadPlan.stage(plan,pk,one.id,1).get("error")=="Load LD-0001 is still being packed until minute 2.","a load is staged only when packed")
	check(LoadPlan.stage(plan,pk,one.id,2).is_empty() and one.state=="staged","a packed load moves to staging")
	var full: Dictionary=LoadPlan.stage(plan,pk,two.id,3)
	check(full.get("error")=="Staging is full (1 of 1). Load LD-0002 stays at packing." and full.get("options")==["Add staging space","Book an earlier pickup","Hold at packing"],"full staging blocks release from packing with a decision")
	check(two.state=="packed","the blocked load stays at packing")
	var filler: Dictionary=Packaging.pack(pk,"PK1","CTN",[line("BRK",1,"O3")],4)
	check(filler.has("load") and Packaging.pack(pk,"PK1","CTN",[line("BRK",1,"O3")],4).get("error")=="Carton bench is full: 2 loads are waiting to move to staging.","blocked staging fills the packing station and then blocks packing")
	check(LoadPlan.add_staging(plan,6).is_empty() and LoadPlan.stage(plan,pk,two.id,5).is_empty(),"more staging space releases the load")
	check(LoadPlan.stage(plan,pk,filler.load.id,7).is_empty() and Packaging.occupancy(pk,"PK1")==0,"staging the waiting loads frees the station")
	var tube: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("TUBE",1,"O2",[],["T-1"])],0).load
	LoadPlan.stage(plan,pk,tube.id,20)
	var built: Dictionary=LoadPlan.build(plan,pk,"TRUCK",100,[one.id,tube.id],30)
	check(built.has("shipment") and built.shipment.loads.size()==2,"two orders for one customer share a shipment: "+str(built.get("error","")))
	check(built.shipment.positions=={one.id:[0,1],tube.id:[1,2]},"specific truck positions are reserved: "+str(built.get("shipment",{}).get("positions")))
	check(LoadPlan.build(plan,pk,"TRUCK",100,[one.id],30).get("error")=="Load LD-0001 is already on a shipment.","a load is on one shipment")
	var solo: Dictionary=Packaging.pack(pk,"PK1","CTN",[line("BRK",2,"O3")],0).load
	var solo_full: Dictionary=Packaging.pack(pk,"PK1","CTN",[line("BRK",4,"O3")],0).load
	LoadPlan.stage(plan,pk,solo.id,10)
	LoadPlan.stage(plan,pk,solo_full.id,10)
	check(LoadPlan.build(plan,pk,"TRUCK",100,[two.id,solo_full.id],30).get("error")=="Solo Works does not allow its orders to share a shipment.","a customer can refuse consolidation")
	check(LoadPlan.build(plan,pk,"TRUCK",100,[solo.id],30).get("error")=="Solo Works does not accept partial shipments: order O3 has 2 of 4 here.","a customer can refuse partial shipments")
	check(LoadPlan.build(plan,pk,"TRUCK",100,[solo_full.id],95).get("error")=="Missed the cutoff for the pickup at minute 100 (cutoff minute 90).","the carrier cutoff applies")
	check(LoadPlan.build(plan,pk,"DED",40,[solo_full.id],30).get("error")=="Dedicated truck needs 20 minutes' notice; earliest pickup minute 50.","a dedicated truck needs notice")
	check(LoadPlan.plan_issue(plan,pk).is_empty(),"the outbound plan stays valid: "+LoadPlan.plan_issue(plan,pk))

func vehicle_fit() -> void:
	var model=make_model().model
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	var truck: Dictionary=Packaging.find(plan.carriers,"TRUCK")
	var skid: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("PUMP",1,"O4",[],["P-1"])],0).load
	var reserved: Dictionary=LoadPlan.reserve(truck,[skid])
	check(reserved.get("positions")=={skid.id:[0,2]} and reserved.gross==640,"the boxed pump fits the truck interior")
	var low: Dictionary=truck.duplicate(true)
	low.interior_cm=[1200,240,120]
	check(LoadPlan.reserve(low,[skid]).get("error")=="Load LD-0001 is 130 cm high; Line haul takes 120 cm.","a low interior rejects by height")
	var narrow: Dictionary=truck.duplicate(true)
	narrow.door_cm=[90,250]
	check(LoadPlan.reserve(narrow,[skid]).get("error")=="Load LD-0001 is 100 cm wide; Line haul takes 90 cm.","a narrow door rejects by width")
	var short: Dictionary=truck.duplicate(true)
	short.interior_cm=[360,240,250]
	short.positions=3
	var second: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("PUMP",1,"O4",[],["P-2"])],0).load
	check(LoadPlan.reserve(short,[skid,second]).get("error")=="No floor position left for load LD-0002: it needs 2, 1 free.","floor placement rejects with a reason")
	var light: Dictionary=truck.duplicate(true)
	light.payload_kg=1000
	check(LoadPlan.reserve(light,[skid,second]).get("error")=="Payload 1280 kg of 1000 kg: load LD-0002 adds 640 kg.","payload rejects with a reason")
	check(LoadPlan.reserve(Packaging.find(plan.carriers,"VAN"),[skid]).get("error")=="Parcel van does not carry skid loads.","a parcel service carries eligible goods only")

func schema() -> void:
	var model=make_model().model
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	var a: Dictionary=Packaging.pack(pk,"PK1","TOTE",[line("BRK",5,"O1",["LOT-A"])],0).load
	var b: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("TUBE",1,"O2",[],["T-1"])],0).load
	plan.staging_capacity=4
	LoadPlan.stage(plan,pk,a.id,20)
	LoadPlan.stage(plan,pk,b.id,20)
	LoadPlan.build(plan,pk,"TRUCK",100,[a.id,b.id],30)
	check(model.validate_state() and Save.check_state(model.s),"packaging and outbound state validate")
	var loaded=Model.new()
	loaded.s=JSON.parse_string(JSON.stringify(model.s))
	check(loaded.validate_state() and Save.check_state(loaded.s),"packaging and outbound state survive a JSON round trip")
	var plain=Model.new()
	plain.start_business(1)
	check(plain.validate_state() and Save.check_state(plain.s),"saves without packaging stay valid")
	var corruptions: Array=[
		func(s): s.packaging.loads[0].gross_kg=99,
		func(s): s.packaging.loads[0].station="PK9",
		func(s): s.packaging.loads[1].contents[0].serials=["T-1","T-2"],
		func(s): s.packaging.loads[0].label="O3",
		func(s): s.packaging.loads[0].state="lost",
		func(s): s.packaging.profiles[0].kind="bag",
		func(s): s.packaging.supplies.CTN=-1,
		func(s): s.packaging.loads.append(s.packaging.loads[0].duplicate(true)),
		func(s): s.outbound.shipments[0].positions[s.outbound.shipments[0].loads[1]]=[0,1],
		func(s): s.outbound.shipments[0].carrier="BUS",
		func(s): s.outbound.shipments[0].loads.append("LD-0099"),
		func(s): s.outbound.orders[0].customer="NOBODY",
		func(s): s.outbound.events.append({"minute":1,"ref":"X","event":"teleported"}),
		func(s): s.outbound.carriers[0].slots=[300,100],
		func(s): s.outbound.staging_capacity=0,
	]
	for index in corruptions.size():
		var bad=model.copy_model()
		corruptions[index].call(bad.s)
		check(not bad.validate_state() and not Save.check_state(bad.s),"corrupt packaging/outbound state %d is rejected by both validators" % (index+1))
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	scenario.merge(scenario_data(),true)
	scenario.packaging.profiles[0].inner_cm=[50,30,30]
	check(str(Scenario.parse(JSON.stringify(scenario)).get("error",""))=="Packaging: CTN inner dimensions must fit inside its outer dimensions.","an invalid authored profile is rejected with a reason")
	scenario=JSON.parse_string(Scenario.template())
	scenario.merge(scenario_data(),true)
	scenario.outbound.carriers[2].slots=[10]
	check(str(Scenario.parse(JSON.stringify(scenario)).get("error","")).begins_with("Outbound: DED: a dedicated service"),"an invalid authored carrier is rejected with a reason")

func spanish_messages() -> void:
	L.install()
	L.select_locale("es")
	var samples: Dictionary={
		"Staging is full (1 of 1). Load LD-0002 stays at packing.":"La zona de expedición está llena (1 de 1). La carga LD-0002 se queda en embalaje.",
		"Carton bench is full: 2 loads are waiting to move to staging.":"Carton bench está lleno: 2 cargas esperan pasar a expedición.",
		"Packaging shortage: Crate needs 1 CRT, 0 on hand.":"Falta embalaje: Crate necesita 1 CRT, hay 0.",
		"Load LD-0001 held: its label reads O3; its contents are for O1.":"Carga LD-0001 retenida: su etiqueta dice O3; su contenido es para O1.",
		"Load LD-0001 is 130 cm high; Line haul takes 120 cm.":"La carga LD-0001 mide 130 cm de alto; Line haul admite 120 cm.",
		"Payload 1280 kg of 1000 kg: load LD-0002 adds 640 kg.":"Carga útil 1280 kg de 1000 kg: la carga LD-0002 añade 640 kg.",
		"Solo Works does not allow its orders to share a shipment.":"Solo Works no permite que sus pedidos compartan envío.",
	}
	for english in samples:
		check(L.dynamic(english)==samples[english],"Spanish: %s -> %s" % [english,L.dynamic(english)])
	L.select_locale("en")

## HF-11: the load preview places each load on the deck and reports axle loads. Missing axle data or a load
## without dimensions asks for review instead of claiming a fit; an overloaded axle is rejected with its reason.
func axle_preview() -> void:
	var model=make_model().model
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	var truck: Dictionary=Packaging.find(plan.carriers,"TRUCK")
	var skid: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("PUMP",1,"O4",[],["P-1"])],0).load
	var plain: Dictionary=LoadPlan.preview(truck,[skid])
	check(plain.status=="requires_review" and plain.placements.size()==1 and Array(plain.unknown).any(func(u): return u.contains("no axle profile")),"no axle data needs review: "+str(plain))
	check(plain.placements[0].from_cm==0 and plain.placements[0].kg==640,"the skid sits at the deck front")
	var axled: Dictionary=truck.duplicate(true)
	axled.merge({"axle_cm":[100,1100],"axle_limits_kg":[9000,11000],"tare_axle_kg":[2000,3000],"jurisdiction":"Test"},true)
	check(LoadPlan.axle_profile_issue(axled).is_empty(),"a full axle profile is accepted")
	var fits: Dictionary=LoadPlan.preview(axled,[skid])
	check(fits.status=="fits" and fits.axle_kg[0]+fits.axle_kg[1]==5000+640,"axle loads add the tare and the load: "+str(fits))
	check(fits.axle_kg[0]>2000+320,"a load at the deck front sits mostly on the front axle")
	var tight: Dictionary=axled.duplicate(true)
	tight.axle_limits_kg=[2100,11000]
	var over: Dictionary=LoadPlan.preview(tight,[skid])
	check(over.status=="rejected" and str(over.reason).begins_with("Front axle"),"a front-axle overload is rejected with its reason: "+str(over))
	var partial: Dictionary=truck.duplicate(true)
	partial.axle_cm=[100,1100]
	check(LoadPlan.axle_profile_issue(partial).contains("together"),"partial axle data is refused")
	var unknown: Dictionary=LoadPlan.preview(axled,[skid,{"id":"LD-X"}])
	check(unknown.status=="requires_review" and Array(unknown.unknown).any(func(u): return u.contains("LD-X")),"a load without dimensions needs review")
