extends SceneTree
## Carrier slots, fulfilment events, proof of delivery, OTIF and returns.
## ACC-194 MF-020/HF-10: a load misses its pickup when the shared forklift is busy; hold, partial and
##   expedite compare ETA, freight cost and the promise; the choice changes them.
## ACC-195 HF-12: ready, packed, staged, loading, loaded, departed, in transit, delivered, refused,
##   returned and paid are separate events; load identity is verified and released before departure.
## ACC-196 MF-022: five of ten units on time is a partial delivery; production, service and collections
##   are measured independently; proof of delivery and payment tie to the order.
## ACC-197 MF-021: damage, refusal, wrong-order and return cases tie to customer, order, shipment and
##   load, go through inspection and authorised disposition, and reconcile credit, replacement and freight.
## ACC-199: outbound fulfilment and returns state round-trips and rejects corruption.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const QualityCosts=preload("res://game/sim/quality_costs.gd")
const Returns=preload("res://game/sim/returns.gd")
const Fixture=preload("res://tests/packaging_tests.gd")
const L=preload("res://game/ui/localization.gd")

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	var world: Dictionary=missed_slot()
	events_and_delivery(world)
	returns_flow(world)
	refusal(world)
	schema(world)
	spanish_messages()
	print("Returns: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty():
		print("PASS: missed carrier slot options, separate fulfilment events, proof of delivery, OTIF, payments and returns.")
		quit(0)
	else:
		quit(1)

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func line(key: String, qty: int, order: String, lots: Array=[], serials: Array=[]) -> Dictionary:
	return Packaging.content_line(Fixture.items(),key,qty,order,lots,serials)

func missed_slot() -> Dictionary:
	var model=Fixture.make_model().model
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	plan.staging_capacity=8
	check(LoadPlan.mark_ready(plan,"O1",10,0).is_empty() and LoadPlan.mark_ready(plan,"O1",1,0)=="Order O1 has 10 of 10 ready.","production marks units ready, never more than ordered")
	var a: Dictionary=Packaging.pack(pk,"PK1","TOTE",[line("BRK",5,"O1",["LOT-A"])],1).load
	var b: Dictionary=Packaging.pack(pk,"PK1","TOTE",[line("BRK",5,"O1",["LOT-B"])],1).load
	var c: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("TUBE",1,"O2",[],["T-1"])],1).load
	for unit_load in [a,b,c]: LoadPlan.stage(plan,pk,unit_load.id,20)
	var shipment: Dictionary=LoadPlan.build(plan,pk,"TRUCK",100,[a.id,b.id,c.id],30).shipment
	check(shipment.eta==160 and shipment.freight_cost==400,"the booked pickup sets ETA and freight cost")
	plan.loader_free_at=95
	var missed: String=LoadPlan.start_loading(plan,pk,shipment.id,80)
	check(missed=="Shipment SH-0001 misses the pickup at minute 100: the shared forklift is busy until minute 95, so loading would finish at minute 103.","a busy shared forklift makes the load miss its cutoff: "+missed)
	check(shipment.state=="missed","the shipment is marked missed")
	var options: Array=LoadPlan.missed_options(plan,pk,shipment.id,90)
	var by_kind: Dictionary={}
	for option in options: by_kind[option.kind]=option
	check(by_kind.keys()==["hold","partial","expedite"],"hold, partial and expedite are compared")
	var hold: Dictionary=by_kind.hold
	check(hold.available and hold.eta==360 and hold.freight_cost==550 and hold.promise=={"O1":"late","O2":"late"},"holding waits for the next slot: later ETA, missed-pickup fee, late promise: "+str(hold))
	var partial: Dictionary=by_kind.partial
	check(partial.available and partial.carrier=="VAN" and partial.loads==[a.id,b.id] and partial.eta==180 and partial.freight_cost==640 and partial.promise=={"O1":"on time","O2":"late"},"a parcel service takes part on time; the rest waits: "+str(partial))
	var expedite: Dictionary=by_kind.expedite
	check(expedite.available and expedite.carrier=="DED" and expedite.eta==150 and expedite.freight_cost==1050 and expedite.promise=={"O1":"on time","O2":"on time"},"a dedicated truck keeps the promise at a higher cost: "+str(expedite))
	var strict: Dictionary=plan.duplicate(true)
	Packaging.find(strict.customers,"ACME").max_wait_minutes=100
	Packaging.find(strict.customers,"ACME").partial=false
	var strict_options: Array=LoadPlan.missed_options(strict,pk,shipment.id,90)
	check(strict_options[0].reason=="Holding waits 200 min; Acme Pumps allows 100." and not strict_options[0].available,"customer maximum wait limits holding")
	check(strict_options[1].reason=="Acme Pumps does not accept partial shipments." and not strict_options[1].available,"customer terms can rule out partial shipping")
	check(LoadPlan.rebook(plan,pk,shipment.id,"expedite",90).is_empty(),"the dedicated option is booked")
	check(shipment.carrier=="DED" and shipment.slot==110 and shipment.eta==150 and shipment.freight_cost==1050 and shipment.state=="built","expediting changes carrier, ETA and freight cost")
	check([a,b,c].all(func(x): return x.state=="staged"),"loads go back to staging after a miss")
	return {"model":model,"shipment":shipment,"loads":[a,b,c]}

func events_and_delivery(world: Dictionary) -> void:
	var model=world.model
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	var shipment: Dictionary=world.shipment
	var a: Dictionary=world.loads[0]
	check(LoadPlan.start_loading(plan,pk,shipment.id,90).is_empty() and shipment.loading_start==95 and shipment.loading_finish==103,"loading waits for the shared forklift")
	check(LoadPlan.finish_loading(plan,pk,shipment.id,100)=="Shipment SH-0001 finishes loading at minute 103.","loading takes its time")
	check(LoadPlan.finish_loading(plan,pk,shipment.id,103).is_empty(),"loading finishes")
	Packaging.misprint(pk,a.id,"O3")
	var held: String=LoadPlan.release(plan,pk,shipment.id,104)
	check(held=="Load LD-0001 held: its label reads O3; its contents are for O1." and shipment.state=="loaded","release verifies each load's identity before departure")
	check(LoadPlan.release(plan,pk,shipment.id,105)=="Load LD-0001 held: its label reads O3; its contents are for O1.","a held load cannot leave")
	Packaging.relabel(pk,a.id,106)
	check(LoadPlan.release(plan,pk,shipment.id,107).is_empty() and shipment.state=="departed" and shipment.departed_at==110,"the verified shipment departs at its pickup")
	var load_events: Array=LoadPlan.events_for(plan,a.id).map(func(e): return e.event)
	check(load_events==["staged","staged","loading","loaded","departed"],"a load's events are separate: "+str(load_events))
	var ship_events: Array=LoadPlan.events_for(plan,shipment.id).map(func(e): return e.event)
	check(ship_events==["missed","loading","loaded","departed","in_transit"],"a shipment's events are separate: "+str(ship_events))
	check(a.history.map(func(h): return h.event).slice(0,1)==["packed"],"packing is recorded on the load")
	check(LoadPlan.deliver(plan,pk,shipment.id,140,"")=="Proof of delivery needs a name.","proof of delivery needs a signature")
	check(LoadPlan.deliver(plan,pk,shipment.id,140,"R. Diaz",{"O1":11})=="Shipment SH-0001 carried no 11 units for order O1.","a receipt cannot exceed the load")
	check(LoadPlan.deliver(plan,pk,shipment.id,140,"R. Diaz",{"O1":5}).is_empty() and shipment.pod=={"minute":140,"signed_by":"R. Diaz","received":{"O1":5,"O2":1}},"proof of delivery records a partial receipt")
	var status: Dictionary=LoadPlan.order_status(plan,pk,"O1")
	check(status.outcome=="partial" and status.delivered_on_time==5 and status.ordered==10 and status.shipped==10 and status.ready==10,"five of ten units on time is a partial delivery: "+str(status))
	check(LoadPlan.order_status(plan,pk,"O2").outcome=="on time in full","the tube arrived on time in full")
	check(status.invoiced==250 and status.paid==0,"only delivered units are invoiced")
	check(LoadPlan.record_payment(plan,"O1",300,200)=="Order O1 has 250 outstanding.","payment cannot exceed the invoice")
	check(LoadPlan.record_payment(plan,"O1",250,300).is_empty() and LoadPlan.order_status(plan,pk,"O1").paid==250,"a payment is recorded against the order")
	check(not LoadPlan.events_for(plan,"O1").any(func(e): return e.event=="paid"),"a partly delivered order is not yet paid in full")
	check(LoadPlan.record_payment(plan,"O2",300,300).is_empty() and LoadPlan.events_for(plan,"O2").map(func(e): return e.event)==["paid"],"a fully delivered and paid order records its paid event")
	var measures: Dictionary=LoadPlan.measures(plan,pk,240)
	check(measures.ready==10 and measures.delivered==6 and measures.due==3 and measures.otif==1 and measures.otif_percent==33 and measures.invoiced==550 and measures.paid==550 and measures.outstanding==0,
		"production, service and collections are measured separately: "+str(measures))

func returns_flow(world: Dictionary):
	var model=world.model
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	var shipment: Dictionary=world.shipment
	check(Returns.open_case(plan,pk,"refusal",shipment.id,"O1",1,200).get("error")=="Shipment SH-0001 was not refused.","a refusal needs a refused shipment")
	check(Returns.open_case(plan,pk,"damage",shipment.id,"O3",1,200).get("error")=="Shipment SH-0001 did not carry order O3.","a return ties to an order the shipment carried")
	check(Returns.open_case(plan,pk,"damage",shipment.id,"O1",11,200).get("error")=="Order O1 has 10 units on shipment SH-0001 that can be returned.","a return cannot exceed what shipped")
	var damage: Dictionary=Returns.open_case(plan,pk,"damage",shipment.id,"O1",2,200).case
	check(damage.id=="RMA-0001" and damage.customer=="ACME" and damage.load=="LD-0001" and damage.state=="open","a damage case names customer, order, shipment and load")
	check(Returns.inspect(plan,damage.id,"damaged","Ana",201)=="Return RMA-0001 is open, not received.","goods are received before inspection")
	check(Returns.receive(plan,damage.id,210,80,"us").is_empty() and damage.return_freight==80,"the return is received with its freight")
	check(Returns.inspect(plan,damage.id,"damaged","Ana",220).is_empty(),"the return is inspected")
	check(Returns.disposition(plan,damage.id,"scrap","Ana",230)=="Ana is not authorised to disposition returns.","only an authorised person dispositions")
	check(Returns.disposition(plan,damage.id,"restock","Quality lead",230)=="Inspection found the goods damaged; they cannot be restocked.","damaged goods cannot be restocked")
	check(Returns.disposition(plan,damage.id,"scrap","Quality lead",230).is_empty(),"an authorised scrap disposition")
	var costed=preload("res://game/sim/simulation.gd").new()
	costed.s.outbound=plan
	var external_before: int=int(QualityCosts.totals(costed).external)
	check(Returns.resolve(plan,damage.id,"credit",240).is_empty() and damage.resolution.amount==100,"a credit at the order's unit price")
	var credited: Array=QualityCosts.rows(costed).filter(func(row): return row.values==[damage.id])
	check(int(QualityCosts.totals(costed).external)==external_before+10000 and credited.size()==1 and credited[0].class=="external" and int(credited[0].cents)==10000,"#1280 the credit is external failure in the cost of quality, counted once: "+str(credited))
	var after: Dictionary=LoadPlan.order_status(plan,pk,"O1")
	check(after.invoiced==250 and after.credited==100 and after.paid==250 and after.balance==-100 and after.returned==2,"the credit leaves a credit balance on the paid order: "+str(after))
	var wrong: Dictionary=Returns.open_case(plan,pk,"wrong_order",shipment.id,"O1",3,250).case
	Returns.receive(plan,wrong.id,260,60,"customer")
	Returns.inspect(plan,wrong.id,"good","Ana",270)
	check(Returns.disposition(plan,wrong.id,"restock","Quality lead",280).is_empty(),"good goods can be restocked")
	check(Returns.resolve(plan,wrong.id,"replacement",290,300).is_empty(),"a replacement is raised")
	var replacement: Dictionary=Packaging.find(plan.orders,"O1-RMA-0002")
	check(replacement.get("replaces")=="RMA-0002" and replacement.qty==3 and replacement.price==0 and replacement.due==590 and replacement.customer=="ACME","the replacement order ties back to the return")
	LoadPlan.mark_ready(plan,replacement.id,3,300)
	var r: Dictionary=Packaging.pack(pk,"PK1","CTN",[line("BRK",3,replacement.id)],300).load
	LoadPlan.stage(plan,pk,r.id,305)
	check(LoadPlan.build(plan,pk,"VAN",150,[r.id],305).get("error")=="Missed the cutoff for the pickup at minute 150 (cutoff minute 145).","a passed parcel cutoff cannot be booked")
	var resend: Dictionary=LoadPlan.build(plan,pk,"DED",330,[r.id],305)
	check(resend.has("shipment"),"the replacement ships: "+str(resend.get("error","")))
	var summary: Dictionary=Returns.reconcile(plan,pk,wrong.id)
	check(summary.customer=="ACME" and summary.order=="O1" and summary.shipment=="SH-0001" and summary.load=="LD-0001" and summary.replacement_order=="O1-RMA-0002"
		and summary.return_freight==60 and summary.freight_payer=="customer" and summary.outbound_freight==1050 and summary.freight_cost_to_us==900 and summary.credit==0,"the return reconciles replacement and freight: "+str(summary))
	var credit_summary: Dictionary=Returns.reconcile(plan,pk,damage.id)
	check(credit_summary.credit==100 and credit_summary.freight_cost_to_us==80 and credit_summary.disposition=="scrap","the damage case reconciles credit and freight")
	check(Returns.open_case(plan,pk,"return",shipment.id,"O1",6,300).get("error")=="Order O1 has 5 units on shipment SH-0001 that can be returned.","returns are counted against what shipped")

func refusal(world: Dictionary):
	var model=world.model
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	var p: Dictionary=Packaging.pack(pk,"PK2","SKID",[line("PUMP",1,"O4",[],["P-9"])],300).load
	LoadPlan.stage(plan,pk,p.id,320)
	var shipment: Dictionary=LoadPlan.build(plan,pk,"DED",400,[p.id],330).shipment
	LoadPlan.start_loading(plan,pk,shipment.id,380)
	LoadPlan.finish_loading(plan,pk,shipment.id,390)
	LoadPlan.release(plan,pk,shipment.id,395)
	check(LoadPlan.deliver(plan,pk,shipment.id,450,"Gate guard",{},true).is_empty() and shipment.state=="refused" and p.state=="refused","a refused delivery is recorded with proof")
	var status: Dictionary=LoadPlan.order_status(plan,pk,"O4")
	check(status.refused==1 and status.delivered==0 and status.invoiced==0 and status.outcome=="open","a refusal is not delivered or invoiced")
	var case: Dictionary=Returns.open_case(plan,pk,"refusal",shipment.id,"O4",1,460).case
	check(case.load==p.id and p.state=="returned" and LoadPlan.events_for(plan,p.id).back().event=="returned","the refused load is tied to the return")
	Returns.receive(plan,case.id,500,700,"carrier")
	Returns.inspect(plan,case.id,"good","Ana",510)
	Returns.disposition(plan,case.id,"restock","Quality lead",520)
	check(Returns.resolve(plan,case.id,"refund",530)=="Resolve a return with credit, replacement, repair.","resolutions are credit, replacement or repair")
	check(Returns.reconcile(plan,pk,case.id).freight_cost_to_us==0,"carrier-paid return freight is not ours")

func schema(world: Dictionary) -> void:
	var model=world.model
	check(model.validate_state() and Save.check_state(model.s),"fulfilment and returns state validates: "+LoadPlan.plan_issue(model.s.outbound,model.s.packaging))
	var loaded=Model.new()
	loaded.s=JSON.parse_string(JSON.stringify(model.s))
	check(loaded.validate_state() and Save.check_state(loaded.s),"fulfilment and returns survive a JSON round trip")
	var corruptions: Array=[
		func(s): s.outbound.returns[0].disposition.by="Ana",
		func(s): s.outbound.returns[0].load="LD-0099",
		func(s): s.outbound.returns[0].state="open",
		func(s): s.outbound.returns[0].customer="SOLO",
		func(s): s.outbound.returns[1].id="RMA-0001",
		func(s): s.outbound.payments.append({"order":"O1","amount":5000,"minute":1}),
		func(s): s.outbound.shipments[0].pod.received.O1=50,
		func(s): s.outbound.shipments[0].pod.signed_by="",
		func(s): s.outbound.shipments[0].state="teleported",
		func(s): s.outbound.next_return=1,
	]
	for index in corruptions.size():
		var bad=model.copy_model()
		corruptions[index].call(bad.s)
		check(not bad.validate_state() and not Save.check_state(bad.s),"corrupt fulfilment state %d is rejected by both validators" % (index+1))

func spanish_messages() -> void:
	L.install()
	L.select_locale("es")
	var samples: Dictionary={
		"Shipment SH-0001 misses the pickup at minute 100: the shared forklift is busy until minute 95, so loading would finish at minute 103.":"El envío SH-0001 pierde la recogida del minuto 100: la carretilla compartida está ocupada hasta el minuto 95, así que la carga terminaría en el minuto 103.",
		"Missed the cutoff for the pickup at minute 150 (cutoff minute 145).":"Se ha pasado la hora límite de la recogida del minuto 150 (límite en el minuto 145).",
		"Holding waits 200 min; Acme Pumps allows 100.":"Esperar supone 200 min; Acme Pumps admite 100.",
		"Acme Pumps does not accept partial shipments.":"Acme Pumps no acepta envíos parciales.",
		"Inspection found the goods damaged; they cannot be restocked.":"La inspección encontró la mercancía dañada; no puede volver al stock.",
		"Ana is not authorised to disposition returns.":"Ana no está autorizada para decidir el destino de devoluciones.",
		"Order O1 has 250 outstanding.":"El pedido O1 tiene 250 pendientes.",
	}
	for english in samples:
		check(L.dynamic(english)==samples[english],"Spanish: %s -> %s" % [english,L.dynamic(english)])
	L.select_locale("en")
