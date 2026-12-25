extends "res://tests/test_case.gd"
## Outbound desk proofs. The real game (main.tscn) loads a workplace scenario whose production,
## packaging and outbound blocks author items, packaging profiles, packing stations, supplies, carriers,
## customers and orders; the OUTBOUND DESK clipboard (freight_surface.gd, opened from the game menu and the
## Shipping button) then drives the model at the live factory minute.
##
## ACC-230 HF-08 MF-017 MF-018  a load card shows contents by order, item and lot, the weight as parts + tare +
##                       dunnage, where the load is and the orders it serves; a bracket packs in a carton, a
##                       heavy pump needs a crate at the forklift station; missing crates block only that
##                       shipment; the packing route shows its minutes; a wrong label holds one load and
##                       keeps its contents and lots.
## ACC-231 MF-019 HF-10  two orders of one customer share a shipment, one order spans two loads, a customer
##                       that will not consolidate is refused; a full staging area blocks release from packing
##                       with a visible decision; finished loads wait in staging for the booked pickup; a busy
##                       shared forklift misses the cutoff; expediting shows its service and cash trade-off.
## ACC-232 MF-020 HF-12 MF-022  the missed pickup compares hold, partial and expedite by ETA, freight and
##                       promise and books one from the desk; the load is followed out of the gate to proof of
##                       delivery; a partial receipt, a late delivery and a refusal are tied to the order's
##                       promise, invoice, payment and credit; production, service and collections are separate.
## ACC-233 MF-021        a return names customer, order, shipment and load, is received, inspected, dispositioned
##                       by an authorised person and credited, then reconciled with freight; Spanish desk.

const Scenario=preload("res://game/sim/scenario_io.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const L=preload("res://game/ui/localization.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")

var proved: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var error: String=game.start_workplace_case(JSON.stringify(scenario()))
	check(error.is_empty(),"the outbound scenario loads: "+error)
	if not error.is_empty():
		finish()
		return
	if game.shell.is_open(): game.shell.enter_session()
	await settle()
	var desk=game.freight_surface
	check(desk.has_desk(),"the scenario's packaging and outbound blocks reach the game state")
	entry_points(game)
	var loads: Dictionary=packing(game,desk)
	var shipment: String=staging_and_booking(game,desk,loads)
	gate_and_delivery(game,desk,loads,shipment)
	returns(game,desk,shipment)
	spanish(game,desk)
	floor_handover(game,desk)
	await stock_trace(game,desk)
	game.queue_free()
	await settle()
	finish()

func finish() -> void:
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: freight surface %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d freight surface checks failed." % [failures.size(),checks])
		quit(1)

# ---------------------------------------------------------------- scenario

func item(id: String, dims: Array, kg: int, policy: String) -> Dictionary:
	return {"id":id,"name":id,"kind":"purchased","default_revision":1,"revisions":[{"revision":1,"unit":"ea","lot_policy":policy,
		"yield_percent":100,"dims_cm":dims,"mass_kg":kg,"bom":[],"stages":[],"substitutes":{},"route":""}]}

func scenario() -> Dictionary:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Outbound desk"
	data.orders[0].outbound_order="O6"
	data.production={"items":[item("BRK",[30,20,10],2,"lot"),item("TUBE",[150,40,40],2,"serial"),item("PUMP",[140,90,100],600,"serial")],"routes":[],"machines":[]}
	data.packaging={
		"profiles":[
			{"id":"CTN","kind":"carton","name":"Carton","inner_cm":[40,30,30],"outer_cm":[42,32,32],"tare_kg":1,"dunnage_kg":1,"max_gross_kg":25,"max_pieces":4,"minutes":3,"supplies":{"CTN":2,"tape":1}},
			{"id":"TOTE","kind":"tote","name":"Tote","inner_cm":[55,35,30],"outer_cm":[60,40,32],"tare_kg":2,"max_gross_kg":30,"max_pieces":6,"minutes":2,"returnable":true},
			{"id":"PAL","kind":"pallet","name":"Pallet","inner_cm":[120,80,100],"outer_cm":[120,80,115],"tare_kg":20,"dunnage_kg":2,"max_gross_kg":1000,"max_pieces":40,"minutes":8,"stackable":true,"supplies":{"wrap":1}},
			{"id":"SKID","kind":"skid","name":"Skid","inner_cm":[200,100,120],"outer_cm":[200,100,130],"tare_kg":35,"dunnage_kg":5,"max_gross_kg":2000,"max_pieces":4,"minutes":12,"lift":"forklift","supplies":{"SKID":2}},
			{"id":"CRT","kind":"crate","name":"Crate","inner_cm":[160,110,120],"outer_cm":[170,120,135],"tare_kg":80,"dunnage_kg":10,"max_gross_kg":2500,"max_pieces":2,"minutes":30,"supplies":{"CRT":1}},
			{"id":"RACK","kind":"rack","name":"Return rack","inner_cm":[180,60,150],"outer_cm":[190,70,160],"tare_kg":60,"max_gross_kg":400,"max_pieces":12,"minutes":5,"lift":"forklift","returnable":true}],
		"stations":[
			{"id":"PK1","name":"Carton bench","kinds":["carton","tote"],"capacity":2,"staff_required":1},
			{"id":"PK2","name":"Heavy pack","kinds":["pallet","skid","crate","rack"],"capacity":3,"staff_required":2,"lift":"forklift"}],
		"supplies":{"CTN":10,"tape":10,"wrap":5,"SKID":4,"CRT":1}}
	data.outbound={
		"staging_capacity":1,"loader_minutes_per_position":2,
		"carriers":[
			{"id":"TRUCK","name":"Line haul","service":"scheduled","slots":[100,180],"cutoff_minutes":10,"transit_minutes":60,"cost":400,"missed_fee":150,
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
			{"id":"O4","customer":"ACME","item":"PUMP@1","qty":1,"due":80,"price":9000},
			{"id":"O5","customer":"ACME","item":"PUMP@1","qty":1,"due":400,"price":9000}],
		"authorisers":["Quality lead"]}
	return data

# ---------------------------------------------------------------- helpers

func page(game) -> String:
	return game.report_text.text

func press(game, text: String) -> bool:
	for node in game.report_links.get_children():
		if node is Button and node.text==text and not node.disabled:
			node.pressed.emit()
			return true
	return false

func links(game) -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button).map(func(node): return node.text)

func advance(game, to_minute: int) -> void:
	while game.model.s.minute<to_minute: game.model.tick()

func load_of(desk, id: String) -> Dictionary:
	return Packaging.load_record(desk.pk(),id)

# ---------------------------------------------------------------- journeys

func entry_points(game) -> void:
	var menu: PopupMenu=game.game_menu.get_popup()
	game.refresh()
	check(menu.get_item_index(12)>=0 and menu.get_item_text(menu.get_item_index(12))=="Outbound desk" and not menu.get_item_tooltip(menu.get_item_index(12)).is_empty(),"ACC-267, G-181: a workplace with outbound work has the desk in its Menu, with a tooltip")
	game.handle_game_menu(12)
	check(page(game).begins_with("OUTBOUND DESK · 08:00"),"the game menu opens the OUTBOUND DESK: "+page(game).left(60))
	check(game.report_panel.visible,"the desk opens on the report clipboard")
	game.report_panel.hide()
	game.shipping_button.pressed.emit()
	check(page(game).begins_with("OUTBOUND DESK"),"the Shipping button opens the desk when the site has no floor shipping plan")
	check(page(game).contains("Order O1 · Acme Pumps · 10 × BRK rev 1 · due 11:20 · OPEN"),"orders show customer, quantity, item, due minute and outcome")
	check(links(game).has("Mark 10 of O1 ready"),"the desk offers production readiness")

func packing(game, desk) -> Dictionary:
	check(press(game,"Mark 10 of O1 ready"),"mark O1 ready from the desk")
	check(page(game).contains("Produced 10 · packed 0"),"production readiness is counted separately from packing: "+page(game))
	for order in [["O2",1],["O3",4],["O4",1],["O5",1]]: check(desk.mark_ready(order[0],order[1])=="Order %s: %d ready to pack." % order,"mark %s ready" % order[0])
	# MF-017: a small bracket goes through the carton line; a heavy pump needs a crate and a forklift.
	var bracket: String=desk.pack("O3",4,"PK1")
	check(bracket=="Packed LD-0001: Carton at Carton bench, ready at 08:03 (3 min).","a 4-bracket order packs in a carton on the carton bench, with its packing minutes: "+bracket)
	check(desk.pack("O4",1,"PK1","CRT")=="Carton bench cannot pack a crate.","the carton bench cannot build a crate")
	var crate: String=desk.pack("O4",1,"PK2","CRT")
	check(crate=="Packed LD-0002: Crate at Heavy pack, ready at 08:30 (30 min).","the pump packs in a crate at the heavy station: "+crate)
	var pump: Dictionary=load_of(desk,"LD-0002")
	check(pump.gross_kg==690 and pump.lift=="forklift" and pump.contents[0].serials==["O4-1"],"the crated pump weighs 690 kg, needs a forklift and carries its serial")
	var short: String=desk.pack("O5",1,"PK2","CRT")
	check(short=="Packaging shortage: Crate needs 1 CRT, 0 on hand.","missing crates block the second pump's shipment: "+short)
	check(desk.pk().loads.size()==2,"a blocked pack changes nothing")
	var auto: String=desk.pack("O2",1,"PK2")
	check(auto.begins_with("Packed LD-0003: Skid at Heavy pack") and auto.contains("Not Carton: TUBE rev 1 (150×40×40 cm) does not fit inside the Carton (40×30×30 cm inside).") and auto.contains("Not Pallet:"),
		"an automatic choice names the profile and why each earlier one was rejected: "+auto)
	# HF-08: one order spans two totes with their lots; each load card says what, why it weighs that, where and for whom.
	check(desk.pack("O1",5,"PK1","TOTE",["LOT-A"]).begins_with("Packed LD-0004: Tote"),"first O1 tote")
	check(desk.pack("O1",5,"PK1","TOTE",["LOT-B"])=="Carton bench is full: 2 loads are waiting to move to staging.","a packing station full of unstaged loads blocks the next pack")
	advance(game,3)
	desk.stage("LD-0001")
	check(desk.pack("O1",5,"PK1","TOTE",["LOT-B"]).begins_with("Packed LD-0005: Tote"),"second O1 tote once the bench frees")
	var card: Array[String]=desk.load_lines(load_of(desk,"LD-0004"))
	check(card[0]=="Load LD-0004: TOTE, packed." and card[1]=="5 × BRK rev 1 for order O1 lots LOT-A." and card[2]=="Weight 12 kg = 10 kg parts + 2 kg tare + 0 kg dunnage."
		and card[3]=="Serves orders O1." and card[4]=="Where: at Carton bench.","the load card shows contents, weight breakdown, orders and place: "+str(card))
	# MF-018: a misprinted label holds only that load; contents and lots stay.
	desk.misprint("LD-0005","O3")
	var held: String=desk.verify("LD-0005")
	check(held=="Load LD-0005 held: its label reads O3; its contents are for O1.","the label scan holds the mislabelled load: "+held)
	game.freight_surface.show_desk()
	check(page(game).contains("LD-0005 · Tote · 12 kg · at Carton bench · orders O1 · ON HOLD"),"the desk marks the held load")
	game.freight_surface.show_load("LD-0005")
	check(page(game).contains("On hold: label.") and page(game).contains("5 × BRK rev 1 for order O1 lots LOT-B."),"the held load keeps its contents and lot")
	check(press(game,"Relabel LD-0005") and load_of(desk,"LD-0005").hold.is_empty(),"relabel from the load page releases the hold")
	check(page(game).contains("08:03 · relabelled"),"the load history shows the relabel")
	proved.append("ACC-230 load contents, weight, place and orders; carton, crate and lift; shortage; packing minutes; label hold")
	return {"o1":["LD-0004","LD-0005"],"tube":"LD-0003","pump":"LD-0002","bracket":"LD-0001"}

func staging_and_booking(game, desk, _loads: Dictionary) -> String:
	advance(game,5)
	var full: String=desk.stage("LD-0004")
	check(full=="Staging is full (1 of 1). Load LD-0004 stays at packing. Decide: Add staging space, Book an earlier pickup, Hold at packing.","a full staging area blocks release from packing with a visible decision: "+full)
	desk.show_desk()
	check(page(game).contains("Staging 1 of 1 · FULL") and links(game).has("Add staging space"),"the desk shows the full staging area and the space decision")
	check(press(game,"Add staging space") and int(desk.plan().staging_capacity)==2,"adding space from the desk")
	desk.add_staging(6)
	for id in ["LD-0004","LD-0005"]: check(desk.stage(id)=="Load %s moved to outbound staging." % id,"stage "+id)
	advance(game,15)
	check(desk.stage("LD-0003")=="Load LD-0003 moved to outbound staging.","stage the skid")
	# #1265: combined against separate shipping, with cost, loading and promise.
	var minute_now: int=game.model.s.minute
	var saving: Dictionary=LoadPlan.compare_shipping(desk.plan(),desk.pk(),"TRUCK",["LD-0004"],["LD-0005"],minute_now)
	check(saving.combined.possible and int(saving.combined.freight)==400 and int(saving.separate.freight)==800 and saving.combined.promise==saving.separate.promise,"one truck saves freight with the same promise: "+JSON.stringify(saving))
	var refused: Dictionary=LoadPlan.compare_shipping(desk.plan(),desk.pk(),"TRUCK",["LD-0004"],["LD-0001"],minute_now)
	check(not refused.combined.possible and str(refused.combined.reason).contains("Solo Works") and refused.separate.possible,"a customer that refuses shared shipments blocks the combined option with the reason")
	var free_at: int=int(desk.plan().loader_free_at)
	desk.plan().loader_free_at=96
	var tight: Dictionary=LoadPlan.compare_shipping(desk.plan(),desk.pk(),"TRUCK",["LD-0004"],["LD-0003"],90)
	desk.plan().loader_free_at=free_at
	check(tight.combined.promise.values().has("late") and tight.separate.promise.values().has("on time") and int(tight.combined.freight)<int(tight.separate.freight),"waiting for the fuller truck makes orders late: "+JSON.stringify(tight))
	desk.show_desk()
	check(page(game).contains("ONE TRUCK OR TWO · Line haul") and page(game).contains("Combined: not possible · Solo Works does not allow") and links(game).has("Book separate shipments") and not links(game).has("Book combined shipment"),"the desk shows the refused combination with its reason and still offers separate shipments")
	# MF-019: two orders of one customer share a shipment; a customer that will not consolidate is refused.
	var mixed: String=desk.book("TRUCK",100,["LD-0004","LD-0005","LD-0003","LD-0001"])
	check(mixed.contains("Solo Works") ,"a customer that does not consolidate cannot share the shipment: "+mixed)
	var booked: String=desk.book("TRUCK",100,["LD-0004","LD-0005","LD-0003"])
	check(booked=="Booked SH-0001 on Line haul: pickup 09:40, ETA 10:40, freight $400.","the booking shows pickup, ETA and freight: "+booked)
	desk.show_desk()
	check(page(game).contains("SH-0001 · Line haul · pickup 09:40 · ETA 10:40 · freight $400 · built") and page(game).contains("3 loads: LD-0004, LD-0005, LD-0003 · orders O1, O2"),
		"one shipment lists its loads and the two orders it serves")
	# HF-11: the built shipment shows where each load sits on the deck, and the axle loads once the carrier has a profile.
	check(page(game).contains("Deck: LD-0004 0–") and page(game).contains("LD-0003 "),"the desk shows each load's deck position: "+page(game))
	check(page(game).contains("Check before loading: Line haul has no axle profile"),"a carrier without axle data is flagged for review")
	var truck: Dictionary=Packaging.find(desk.plan().carriers,"TRUCK")
	truck.merge({"axle_cm":[100,1100],"axle_limits_kg":[9000,11000],"tare_axle_kg":[2000,3000],"jurisdiction":"Test"},true)
	desk.show_desk()
	check(page(game).contains("Axles: front ") and page(game).contains(" of 9000 kg · rear ") and not page(game).contains("no axle profile"),"axle loads against their limits: "+page(game))
	truck.axle_limits_kg=[1000,11000]
	desk.show_desk()
	check(page(game).contains("Deck plan rejected: Front axle"),"an overloaded axle is shown as rejected with its reason")
	for key in ["axle_cm","axle_limits_kg","tare_axle_kg","jurisdiction"]: truck.erase(key)
	proved.append("HF-11 deck and axle preview")
	check(desk.location(load_of(desk,"LD-0004"))=="in outbound staging, booked on SH-0001","finished goods wait in staging for the booked collection")
	# A late delivery: the pump crate leaves on a dedicated truck that arrives after the order's due minute.
	advance(game,30)
	check(desk.stage("LD-0002")=="Load LD-0002 moved to outbound staging.","stage the pump crate")
	var pump_booking: String=desk.book("DED",50,["LD-0002"])
	check(pump_booking=="Booked SH-0002 on Dedicated truck: pickup 08:50, ETA 09:30, freight $900.","book the pump: "+pump_booking)
	check(desk.start_loading("SH-0002")=="Loading SH-0002.","load the pump crate")
	advance(game,40)
	check(desk.finish_loading("SH-0002")=="SH-0002 loaded." and desk.release("SH-0002")=="SH-0002 released and departed through the gate.","the pump leaves")
	# HF-10: the shared forklift is busy until minute 95, so loading cannot finish by the cutoff.
	advance(game,80)
	desk.plan().loader_free_at=95
	var missed: String=desk.start_loading("SH-0001")
	check(missed=="Shipment SH-0001 misses the pickup at 09:40: the shared forklift is busy until 09:35, so loading would finish at 09:43.","a busy shared forklift makes the load miss its cutoff: "+missed)
	advance(game,90)
	desk.show_desk()
	var text: String=page(game)
	check(text.contains("hold: Line haul · ETA 12:00 · freight $550 · O1 late, O2 late"),"holding shows the next slot's ETA, the missed-pickup fee and the late promise: "+text)
	check(text.contains("partial: Parcel van · ETA 11:00 · freight $640 · O1 on time, O2 late"),"partial shipping shows its ETA, freight and per-order promise")
	check(text.contains("expedite: Dedicated truck · ETA 10:30 · freight $1,050 · O1 on time, O2 on time"),"expediting shows its service and cash trade-off")
	check(press(game,"SH-0001: expedite"),"book the expedite from the desk")
	var shipment: Dictionary=Packaging.find(desk.plan().shipments,"SH-0001")
	check(shipment.carrier=="DED" and shipment.eta==150 and shipment.freight_cost==1050,"expediting changes carrier, ETA and freight cost")
	proved.append("ACC-231 consolidation, staging decision, waiting at staging, forklift cutoff, expedite trade-off")
	return "SH-0001"

func gate_and_delivery(game, desk, _loads: Dictionary, id: String) -> void:
	check(press(game,"Start loading SH-0001"),"start loading from the desk")
	check(desk.location(load_of(desk,"LD-0004")).begins_with("on the Dedicated truck at the dock (SH-0001, positions"),"a loading load is at the dock in its reserved positions: "+desk.location(load_of(desk,"LD-0004")))
	advance(game,103)
	desk.show_desk()
	check(press(game,"Finish loading SH-0001"),"finish loading")
	desk.misprint("LD-0004","O3")
	desk.show_desk()
	check(press(game,"Verify and release SH-0001") and game.status.text.contains("Load LD-0004 held"),"release verifies each load's identity before departure")
	desk.relabel("LD-0004")
	desk.show_desk()
	check(press(game,"Verify and release SH-0001"),"release after the relabel")
	check(desk.location(load_of(desk,"LD-0004"))=="outside the gate on SH-0001, ETA 10:30","the load is followed outside the gate")
	desk.deliver("SH-0002","M. Okafor")
	var o4: Array[String]=desk.promise_lines("O4")
	check(o4[0].ends_with("LATE") and o4.has("  SH-0002 proof of delivery 09:43 (late), signed M. Okafor: 1 received."),"a late delivery is tied to its proof of delivery: "+str(o4))
	check(o4.back()=="  Invoiced $9,000 · paid $0 · credited $0 · balance $9,000","a late delivery is invoiced and still owed")
	advance(game,140)
	check(desk.deliver(id,"R. Diaz",{"O1":5})=="SH-0001 delivered; proof of delivery signed by R. Diaz.","proof of delivery with a partial receipt")
	var o1: Array[String]=desk.promise_lines("O1")
	check(o1[0].ends_with("PARTIAL") and o1.has("  SH-0001 proof of delivery 10:20 (on time), signed R. Diaz: 5 received."),"five of ten on time is a partial delivery tied to its proof of delivery: "+str(o1))
	check(desk.pay("O1",250)=="Payment of $250 recorded on order O1.","record the customer's payment")
	check(desk.promise_lines("O1").back()=="  Invoiced $250 · paid $250 · credited $0 · balance $0","the order's invoice and payment follow the delivered units")
	# A refusal: the bracket carton goes by parcel van to a customer who refuses it.
	var refused: String=desk.book("VAN",150,["LD-0001"])
	check(refused.begins_with("Booked SH-0003 on Parcel van"),"book the bracket carton on the parcel van: "+refused)
	desk.start_loading("SH-0003")
	advance(game,148)
	desk.finish_loading("SH-0003")
	desk.release("SH-0003")
	advance(game,185)
	check(desk.deliver("SH-0003","Gate office",{},true)=="SH-0003 refused by the customer.","the customer refuses the parcel")
	check(desk.promise_lines("O3").has("  SH-0003 refused at 11:05 (signed Gate office): nothing received."),"a refusal is tied to the order: "+str(desk.promise_lines("O3")))
	# HF-12: the order timeline follows every separate event from ready to payment.
	var events: Array=desk.order_timeline("O1").map(func(entry): return entry.event)
	var expected: Array=["ready","packed","staged","missed","loading","loaded","departed","in_transit","delivered"]
	var cursor: int=0
	for event in events:
		if cursor<expected.size() and event==expected[cursor]: cursor+=1
	check(cursor==expected.size() and events.back().begins_with("payment"),"the O1 timeline runs ready, packed, staged, missed, loading, loaded, departed, in transit, delivered, payment: "+str(events))
	desk.show_order("O1")
	check(page(game).contains("TIMELINE") and page(game).contains("· SH-0001 · delivered"),"the order timeline page lists shipment events")
	desk.show_desk()
	check(page(game).contains("Production 17 of 17 ready · service 0 of 1 due orders on time in full (0%) · collections $9,550 invoiced, $250 paid, $0 credited, $9,300 outstanding"),
		"production, service and collections are measured separately: "+page(game).get_slice("\n",1))
	proved.append("ACC-232 missed-slot options booked; out of the gate; partial, late and refused tied to promise and money; separate measures")

func returns(game, desk, shipment: String):
	var opened: String=desk.open_return("damage",shipment,"O1",2)
	check(opened=="Return RMA-0001 opened: 2 of order O1 from SH-0001 (load LD-0004).","a return names its order, shipment and load: "+opened)
	check(desk.inspect_return("RMA-0001","damaged","Ana")=="Return RMA-0001 is open, not received.","goods are received before inspection")
	check(desk.receive_return("RMA-0001",80,"us")=="Return RMA-0001 received.","receive the return with its freight")
	check(desk.inspect_return("RMA-0001","damaged","Ana")=="Return RMA-0001 inspected: damaged.","inspect it")
	check(desk.disposition("RMA-0001","scrap","Ana")=="Ana is not authorised to disposition returns.","only an authorised person dispositions")
	check(desk.disposition("RMA-0001","scrap","Quality lead")=="Return RMA-0001 disposition: scrap, authorised by Quality lead.","authorised scrap")
	check(desk.resolve("RMA-0001","credit")=="Return RMA-0001 resolved by credit.","credit the customer")
	desk.show_desk()
	check(page(game).contains("RMA-0001 · damage · Acme Pumps order O1 · 2 from SH-0001 (load LD-0004) · resolved"),"the desk ties the return to customer, order, shipment and load")
	check(page(game).contains("RMA-0001 reconciled · disposition scrap · credit $100 · outbound freight $1,050 · return freight $80 paid by us · freight cost to us $80"),"the return reconciles credit and freight: "+page(game))
	check(desk.promise_lines("O1").back()=="  Invoiced $250 · paid $250 · credited $100 · balance $100 credit owed","the credit leaves a credit balance on the paid order: "+desk.promise_lines("O1").back())
	check(desk.open_return("wrong_order",shipment,"O1",3).begins_with("Return RMA-0002 opened: 3 of order O1"),"a wrong-order return")
	desk.receive_return("RMA-0002",60,"customer")
	desk.inspect_return("RMA-0002","good","Ana")
	check(desk.disposition("RMA-0002","restock","Quality lead")=="Return RMA-0002 disposition: restock, authorised by Quality lead.","good goods are restocked")
	check(desk.resolve("RMA-0002","replacement",30)=="Return RMA-0002 resolved by replacement.","a replacement is raised")
	desk.show_desk()
	check(page(game).contains("Order O1-RMA-0002 · Acme Pumps · 3 × BRK rev 1"),"the replacement order joins the desk")
	check(page(game).contains("RMA-0002 reconciled · disposition restock · replacement order O1-RMA-0002 · outbound freight $1,050 · return freight $60 paid by customer · freight cost to us $0"),"the replacement reconciles with freight: "+page(game))
	proved.append("ACC-233 return tied, inspected, authorised, credited or replaced and reconciled")

func spanish(game, desk) -> void:
	L.select_locale("es")
	desk.show_desk()
	var text: String=page(game)
	check(text.begins_with("MESA DE EXPEDICIÓN · ") and text.contains("Producción 17 de 20 lista") and text.contains("PEDIDOS") and text.contains("ENVÍOS") and text.contains("DEVOLUCIONES"),"the desk is in Spanish: "+text.left(200))
	check(desk.stage("LD-0099")=="Carga desconocida: LD-0099." or not desk.stage("LD-0099").begins_with("Unknown load"),"model messages route through Spanish")
	var source: String=FileAccess.get_file_as_string("res://game/ui/freight_surface.gd")
	var literal=RegEx.create_from_string("L\\.(?:t|f)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var missing: Array=[]
	for found in literal.search_all(source):
		if not L.has_spanish(found.get_string(1)): missing.append(found.get_string(1))
	check(missing.is_empty(),"every desk string has Spanish: "+str(missing))
	L.select_locale("en")
	proved.append("Spanish desk")

## Confirms the open dialog with the given title, after `edit` has changed its fields.
func confirm(game, title: String, edit: Callable=Callable()) -> bool:
	for node in game.find_children("*","ConfirmationDialog",true,false):
		if node.title!=title or node.is_queued_for_deletion(): continue
		if edit.is_valid(): edit.call(node)
		node.hide()
		node.confirmed.emit()
		return true
	return false

## ACC-4204 (#21): with an inventory ledger, a player packs, books, loads, releases and delivers an order from the desk's
## own links, and the order, load, lot and statement pages lead to each other.
func stock_trace(game, desk) -> void:
	L.select_locale("en")
	game.launch_business(1)
	var model=game.model
	model.toggle_release_pause()
	var frame: Dictionary=item("FRAME",[30,20,10],2,"lot")
	frame.kind="manufactured"
	model.s.production_definition={"items":[item("BAR",[30,20,10],2,"lot"),frame],"routes":[],"machines":[],"work_orders":[],"staging":{},"tasks":[]}
	check(Ledger.configure(model,{"items":{"BAR@1":{"unit":"ea"},"FRAME@1":{"unit":"ea"}},"zones":[{"id":"Line","kind":"lineside","capacity":20,"cell":[0,0]},{"id":"FG","kind":"finished","capacity":20,"cell":[2,0]}],
		"opening":[{"item":"BAR@1","quantity":4,"zone":"Line"}]}).is_empty(),"the ledger configures")
	var data: Dictionary=scenario()
	check(Packaging.configure(model,data.packaging).is_empty(),"packaging configures")
	data.outbound.orders=[{"id":"O1","customer":"ACME","item":"FRAME@1","qty":4,"due":200,"price":50}]
	data.outbound.carriers=[data.outbound.carriers[0]]
	data.outbound.carriers[0].dock_skill=0
	check(LoadPlan.configure(model,data.outbound).is_empty(),"the desk configures")
	model.s.jobs[0].merge({"outbound_order":"O1","price":200,"due":500},true)
	desk.open_desk()
	check(page(game).contains("Finished units of FRAME rev 1 not packed: 0") and not links(game).has("Pack O1…") and not links(game).has("Mark 4 of O1 ready"),"nothing can be packed or called ready before it is made: "+page(game))
	var book: Dictionary=model.s[Ledger.KEY]
	Ledger.issue(book,int(Ledger.reserve(book,"WO","BAR@1",4,0).reservation.id),0,0)
	var made: Dictionary=Ledger.complete(book,0,"FRAME@1",4,0,"frame r1","FG")
	check(made.has("lot"),"four frames are stocked")
	desk.show_desk()
	check(press(game,"Pack O1…") and confirm(game,"Pack O1",func(dialog): dialog.find_children("*","SpinBox",true,false)[0].value=3),"pack three of four from the desk")
	var unit_load: Dictionary=desk.pk().loads[0]
	var lot: Dictionary=Ledger.lots_in_load(book,"LD-0001")[0]
	var lot_name: String="Lot %d" % (int(lot.id)+1)
	check(int(unit_load.contents[0].qty)==3 and page(game).contains("Finished units of FRAME rev 1 not packed: 1"),"one frame is left: "+page(game))
	advance(game,3)
	desk.show_desk()
	check(press(game,"Move LD-0001 to staging") and press(game,"Book a truck…") and confirm(game,"Book a truck") and desk.plan().shipments.size()==1,"one staged load can be booked from the desk")
	check(press(game,"Start loading SH-0001") and page(game).contains("Loaded by "),"the desk names who loads: "+page(game))
	advance(game,8)
	desk.show_desk()
	check(press(game,"Finish loading SH-0001") and press(game,"Verify and release SH-0001") and not links(game).has("Record delivery of SH-0001"),"a truck on the road cannot be recorded as delivered")
	advance(game,160)
	desk.show_desk()
	check(press(game,"Record delivery of SH-0001") and int(model.s.finance.receivables)==150,"the delivery is recorded and three frames are invoiced")
	# Order, load, lot and statement lead to each other.
	check(press(game,"Timeline for O1") and page(game).contains("SH-0001 · 3 units · invoiced $150 at 10:40") and page(game).contains("statement reference order:0:SH-0001"),"the order page names its invoice: "+page(game))
	check(press(game,"Open load LD-0001") and page(game).contains("3 × FRAME rev 1 for order O1 lots LOT-%d." % (int(lot.id)+1)),"the load page names order, revision and lot: "+page(game))
	check(press(game,"Trace "+lot_name) and page(game).contains("Customer shipments: SH-0001") and page(game).contains("Work orders: WO 1"),"the lot page names its work order and truck: "+page(game))
	check(press(game,"Open load LD-0001") and press(game,"Timeline for O1") and press(game,"Trace this week's revenue") and page(game).contains("order:0:SH-0001 · $150"),"the revenue figure lists the same invoice: "+page(game))
	check(press(game,"Timeline for O1") and page(game).contains("TIMELINE"),"and leads back to the order")
	game.inventory_surface.show_ledger()
	check(page(game).contains("shipped") and page(game).contains(" · load LD-0001") and not links(game).any(func(text): return str(text).begins_with("Invoice shipment")),"the stock ledger names the load and offers no second invoice")
	L.select_locale("es")
	desk.show_desk()
	check(page(game).contains("Cargado por ") and page(game).contains("sin embalar: 1") and links(game).has("Embalar O1…"),"the new desk lines are in Spanish: "+page(game))
	for text in ["Order O1 needs 4 of FRAME@1; 1 finished and not packed.","Order O1 needs FRAME@2; LOT-3 is FRAME@1.","Order O1 names no revision of FRAME, so it cannot be packed.","Nobody qualified is free to load shipment SH-0001.",
		"Load LD-0001 cannot leave: lot 3 is blocked.","Lot 3 is packed in load LD-0001.","Lot 3 is held for order 08.","Shipment SH-0001 has not been delivered for order 01."]:
		check(L.untranslated_parts(text).is_empty() and L.dynamic(text)!=text,"in Spanish: %s -> %s" % [text,L.dynamic(text)])
	L.select_locale("en")
	await settle()
	proved.append("ACC-4204 packed from named lots, booked, loaded, delivered and traced from order, load, lot and statement pages")

## HC-18: a floor order that names a desk order, once it passes inspection on the live floor, is marked
## ready on the outbound desk (not queued for the floor's own dispatch), and closes on the floor when the
## desk delivers the shipment that carries it.
func floor_handover(game, desk) -> void:
	var model=game.model
	L.select_locale("en")
	desk.plan().orders.append({"id":"O6","customer":"ACME","item":"BRK@1","qty":2,"ready":0,"due":int(model.s.minute)+400,"price":50})
	var job: Dictionary=model.s.jobs[0]
	check(job.get("outbound_order","")=="O6","the scenario's floor order names its desk order")
	# The floor may already have delivered and invoiced that order; re-delivering it would invoice it twice (#167),
	# so the handover runs on a fresh order that names the same desk order.
	if job.status=="Delivered":
		job=model.new_order(model.s.jobs.size(),0)
		job.outbound_order="O6"
		model.s.jobs.append(job)
	var inspection: int=-1
	for index in model.s.stations.size():
		if int(model.s.stations[index].kind)==model.INSPECTION: inspection=index
	check(inspection>=0,"the site has an inspection station")
	if inspection<0: return
	job.units=2
	if job.has("route"): job.route_index=job.route.size()-1
	job.stage=model.INSPECTION
	job.status="Assigned"
	model.finish_station_batch(inspection,job)
	var order: Dictionary=Packaging.find(desk.plan().orders,"O6")
	check(job.status=="Ready to dispatch" and job.has("outbound_handed") and int(order.ready)==2,"inspection hands the order to the desk: %s, O6 ready %d" % [job.status,int(order.ready)])
	check(job.get("trace",[]).any(func(entry): return str(entry).contains("Handed to the outbound desk: 2 for order O6")) or str(job).contains("Handed to the outbound desk: 2 for order O6"),"the order's trace says where it went")
	if model.s.has("shipping"):
		model.Shipping.advance(model)
		check(not job.has("packing_ready_at") and not job.has("packed_at"),"the floor's own dispatch leaves a handed order alone")
	var completed: int=int(model.s.completed)
	var loads: String=desk.pack("O6",2,"PK1")
	var load_id: String=desk.pk().loads.back().id
	model.s.minute+=5 # packing takes a few minutes
	desk.add_staging(1)
	var staged: String=desk.stage(load_id)
	var booked: String=desk.book("DED",int(model.s.minute)+60,[load_id])
	var ship_id: String=desk.plan().shipments.back().id
	var start: int=int(model.s.minute)
	model.s.minute=start+5 # the desk works at the factory minute; the floor shift may already be closed
	var steps: Array=[desk.start_loading(ship_id)]
	model.s.minute=start+30
	steps.append(desk.finish_loading(ship_id))
	model.s.minute=start+60
	steps.append(desk.release(ship_id))
	model.s.minute=start+120
	steps.append(desk.deliver(ship_id,"R. Ortiz"))
	var trail: String="; ".join([loads,staged,booked]+steps)
	check(job.status=="Delivered" and int(model.s.completed)==completed+1,"delivering the desk shipment closes the floor order (%s; %s)" % [job.status,trail])
	proved.append("HC-18 inspected floor output handed to the outbound desk and closed by its delivery")
