extends RefCounted
## The packaging, load-building, carrier and returns model (packaging.gd, load_plan.gd,
## returns.gd) in the game. Reads state.packaging and state.outbound (authored by a scenario's "packaging"
## and "outbound" blocks) and drives them from the OUTBOUND DESK clipboard at the live factory minute.
##
## Player surface:
##   HF-08 MF-017  each load: contents by order, item, lots and serials; weight as parts + tare + dunnage;
##                 where it is now; the orders it serves. One shipment lists several loads; one order can
##                 span loads when its customer consolidates.
##   MF-017 MF-018 pack an order at a chosen station: the profile chosen and why others were rejected, the
##                 packing minutes, lifting needs, and the shortage, capability or staffing that blocks it.
##                 A wrong label holds only that load; its contents and lots stay.
##   MF-019 HF-10  staging space; a full staging area blocks release from packing with a visible decision
##                 (add space, book an earlier pickup, hold at packing). Booking a pickup shows the slot,
##                 cutoff, ETA and freight cost; a busy shared forklift makes a load miss its cutoff.
##   MF-020        a missed pickup compares holding, partial shipping and expediting by ETA, freight cost
##                 and each order's promise, and books the choice.
##   HF-12 MF-022  the order timeline from ready through packed, staged, loading, loaded, departed, in
##                 transit, delivered or refused, returned and paid; proof of delivery, a partial receipt
##                 or a refusal tied to the order's promise, invoice, payment and credit. Production,
##                 service and collections are measured separately.
##   MF-021        returns tied to customer, order, shipment and load; received, inspected, authorised
##                 disposition and resolved by credit or replacement, then reconciled with freight.
##
## The desk runs alongside the live job dispatch (shipping.gd): outbound orders are the scenario's
## customer orders, marked ready here, not the floor's jobs.

const Packaging=preload("res://game/sim/packaging.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const Returns=preload("res://game/sim/returns.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const QuoteModel=preload("res://game/sim/quote_model.gd")
const L=preload("res://game/ui/localization.gd")
const ITEMS_KEY="production_definition"

var main
var decisions: Array[String]=[]

func _init(host) -> void:
	main=host

func pk() -> Dictionary:
	var found=main.model.s.get(Packaging.KEY,{})
	return found if found is Dictionary else {}

func plan() -> Dictionary:
	var found=main.model.s.get(LoadPlan.KEY,{})
	return found if found is Dictionary else {}

func has_desk() -> bool:
	return not pk().is_empty() and not plan().is_empty()

func minute() -> int:
	return int(main.model.s.minute)

func items() -> Array:
	return main.model.s.get(ITEMS_KEY,{}).get("items",[])

func done(message: String, success: String) -> String:
	var text: String=L.dynamic(message) if not message.is_empty() else success
	if message.is_empty(): decisions.append("%03dm %s" % [minute(),success])
	return text

# ---------------------------------------------------------------- actions (each returns the shown message)

func mark_ready(order_id: String, qty: int) -> String:
	return done(LoadPlan.mark_ready(plan(),order_id,qty,minute()),L.f("Order %s: %d ready to pack.",[order_id,qty]))

## Pack `qty` units of an order at a station. The profile is the first that fits unless one is named; serial
## items take serials <order>-<n> unless given. An order filled from stock takes finished lots of its own revision,
## the oldest first unless `lots` names them (#21). Returns the shown message, including rejected profiles.
func pack(order_id: String, qty: int, station_id: String, profile_id: String="", lots: Array=[], serials: Array=[]) -> String:
	var order: Dictionary=Packaging.find(plan().orders,order_id)
	if order.is_empty(): return L.dynamic("Unknown order %s." % order_id)
	var stock: Dictionary=LoadPlan.stock_for(main.model,order,qty,lots) if LoadPlan.from_stock(main.model,order_id) else {}
	if stock.has("error"): return L.dynamic(stock.error)
	var line: Dictionary=Packaging.content_line(items(),str(order.item),qty,order_id,lots,serials)
	if line.has("error"): return L.dynamic(line.error)
	if serials.is_empty() and serial_item(str(order.item)):
		var first: int=0
		for unit_load in pk().loads:
			for content in unit_load.contents:
				if content.order==order_id: first+=content.serials.size()
		for index in qty: line.serials.append("%s-%d" % [order_id,first+index+1])
	var choice: Dictionary={"profile":profile_id,"rejected":[]}
	if profile_id.is_empty(): choice=Packaging.choose(pk(),[line])
	if choice.has("error"): return L.dynamic(choice.error)+" "+rejections(choice.rejected)
	var result: Dictionary=Packaging.pack(pk(),station_id,str(choice.profile),[line],minute())
	if result.has("error"): return L.dynamic(result.error)
	var unit_load: Dictionary=result.load
	if stock.has("rows"): LoadPlan.take_stock(main.model,order,unit_load,stock.rows)
	var text: String=L.f("Packed %s: %s at %s, ready at minute %d (%d min).",[unit_load.id,profile_name(unit_load.profile),station_name(unit_load.station),int(unit_load.ready_at),int(unit_load.ready_at)-int(unit_load.packed_at)])
	if not choice.rejected.is_empty(): text+=" "+rejections(choice.rejected)
	decisions.append("%03dm %s" % [minute(),text])
	return text

func rejections(rejected: Array) -> String:
	return " ".join(rejected.map(func(row): return L.f("Not %s: %s",[profile_name(row.profile),L.dynamic(row.reason)])))

func serial_item(key: String) -> bool:
	var parts: PackedStringArray=key.split("@")
	for item in items():
		if item.id!=parts[0]: continue
		for revision in item.revisions:
			if parts.size()<2 or int(revision.revision)==int(parts[1]): return str(revision.get("lot_policy",""))=="serial"
	return false

func verify(load_id: String) -> String:
	return done(Packaging.verify_label(pk(),load_id,minute()),L.f("Load %s label verified.",load_id))

func misprint(load_id: String, printed: String) -> String:
	return done(Packaging.misprint(pk(),load_id,printed),L.f("Load %s label printed as %s.",[load_id,printed]))

func relabel(load_id: String) -> String:
	return done(Packaging.relabel(pk(),load_id,minute()),L.f("Load %s relabelled.",load_id))

func repack(load_id: String, profile_id: String) -> String:
	return done(Packaging.repack(pk(),load_id,profile_id,minute()),L.f("Load %s repacked into a %s.",[load_id,profile_name(profile_id)]))

## Release a packed load to staging; a full staging area returns the decision instead.
func stage(load_id: String) -> String:
	var result: Dictionary=LoadPlan.stage(plan(),pk(),load_id,minute())
	if result.has("error"):
		var text: String=L.dynamic(result.error)
		if result.has("options"): text+=" "+L.f("Decide: %s.",", ".join(result.options.map(func(option): return L.t(option))))
		return text
	return done("",L.f("Load %s moved to outbound staging.",load_id))

func add_staging(extra: int) -> String:
	return done(LoadPlan.add_staging(plan(),extra),L.f("Staging now holds %d loads.",int(plan().staging_capacity)+0))

func book(carrier_id: String, slot: int, load_ids: Array) -> String:
	var result: Dictionary=LoadPlan.build(plan(),pk(),carrier_id,slot,load_ids,minute())
	if result.has("error"): return L.dynamic(result.error)
	return done("",L.f("Booked %s on %s: pickup minute %d, ETA minute %d, freight %s.",[result.shipment.id,carrier_name(carrier_id),slot,int(result.shipment.eta),L.money(int(result.shipment.freight_cost))]))

func start_loading(shipment_id: String) -> String:
	return done(LoadPlan.load_truck(main.model,shipment_id),L.f("Loading %s.",shipment_id))

func finish_loading(shipment_id: String) -> String:
	return done(LoadPlan.finish_loading(plan(),pk(),shipment_id,minute()),L.f("%s loaded.",shipment_id))

func release(shipment_id: String) -> String:
	return done(LoadPlan.depart(main.model,shipment_id),L.f("%s released and departed through the gate.",shipment_id))

func take_off_held(shipment_id: String) -> String:
	return done(LoadPlan.take_off_held(main.model,shipment_id),L.f("Held loads are off %s and back in staging.",shipment_id))

func options(shipment_id: String) -> Array:
	return LoadPlan.missed_options(plan(),pk(),shipment_id,minute())

func rebook(shipment_id: String, kind: String) -> String:
	return done(LoadPlan.rebook(plan(),pk(),shipment_id,kind,minute()),L.f("%s rebooked: %s.",[shipment_id,L.t(kind)]))

func deliver(shipment_id: String, signed_by: String, received: Dictionary={}, refused: bool=false) -> String:
	var success: String=L.f("%s refused by the customer.",shipment_id) if refused else L.f("%s delivered; proof of delivery signed by %s.",[shipment_id,signed_by])
	var refusal: String=LoadPlan.deliver(plan(),pk(),shipment_id,minute(),signed_by,received,refused)
	if refusal.is_empty() and not refused:
		LoadPlan.bill_delivery(main.model,shipment_id)
		deliver_floor_orders(shipment_id)
	return done(refusal,success)

## HC-18: floor orders handed to the desk close on the floor when a shipment carrying their desk order is delivered.
func deliver_floor_orders(shipment_id: String) -> void:
	var received: Dictionary=Packaging.find(plan().shipments,shipment_id).get("pod",{}).get("received",{})
	for job in main.model.s.jobs:
		if job.has("outbound_handed") and job.status=="Ready to dispatch" and int(received.get(job.outbound_order,0))>0:
			main.model.trace_order(job,"Delivered with shipment %s." % shipment_id)
			main.model.deliver_order(job)

func pay(order_id: String, amount: int) -> String:
	return done(LoadPlan.record_payment(plan(),order_id,amount,minute()),L.f("Payment of %s recorded on order %s.",[L.money(amount),order_id]))

func open_return(kind: String, shipment_id: String, order_id: String, qty: int) -> String:
	var result: Dictionary=Returns.open_case(plan(),pk(),kind,shipment_id,order_id,qty,minute())
	if result.has("error"): return L.dynamic(result.error)
	return done("",L.f("Return %s opened: %d of order %s from %s (load %s).",[result.case.id,qty,order_id,shipment_id,result.case.load]))

func receive_return(case_id: String, freight: int, payer: String) -> String:
	return done(Returns.receive(plan(),case_id,minute(),freight,payer),L.f("Return %s received.",case_id))

func inspect_return(case_id: String, result: String, inspector: String) -> String:
	return done(Returns.inspect(plan(),case_id,result,inspector,minute()),L.f("Return %s inspected: %s.",[case_id,L.t(result)]))

func disposition(case_id: String, action: String, by: String) -> String:
	return done(Returns.disposition(plan(),case_id,action,by,minute()),L.f("Return %s disposition: %s, authorised by %s.",[case_id,L.t(action),by]))

func resolve(case_id: String, kind: String, lead: int=480) -> String:
	var cost: int=0
	var case: Dictionary=Returns.find(plan().returns,case_id)
	if kind!="credit" and not case.is_empty() and Returns.covered(plan(),case):
		for option in support_options(case_id):
			if option.kind==kind: cost=option.cost
	var refusal: String=Returns.resolve(plan(),case_id,kind,minute(),lead)
	if refusal.is_empty() and cost>0: main.model.spend(cost)
	return done(refusal,L.f("Return %s resolved by %s.",[case_id,L.t(kind)]))

func support_options(case_id: String) -> Array:
	return Returns.options(plan(),case_id,QuoteModel.average_wage(main.model))

func option_text(option: Dictionary) -> String:
	if option.kind=="credit": return L.f("Credit %s · no work · the customer keeps no goods",L.money(int(option.cost)))
	var caption: String="Repair · %d min of labour · cost %s · repaired goods go back" if option.kind=="repair" else "Replace · %d min of labour · cost %s · new goods go out"
	return L.f(caption,[int(option.minutes),L.money(int(option.cost))])

## The next step for one case, as links; the last step shows each way to meet it.
func case_links(case: Dictionary, lines: Array, reopen: Callable) -> void:
	var id: String=case.id
	var authoriser: String=str(plan().authorisers[0]) if not plan().authorisers.is_empty() else ""
	match str(case.state):
		"open":
			var freight: int=int(Packaging.find(plan().shipments,case.shipment).get("freight_cost",0))
			main.report_dialogs.report_link(L.f("Receive %s back (freight %s, paid by us)",[id,L.money(freight)]),func(): act(receive_return(id,freight,"us"),reopen))
		"received":
			for result in Returns.RESULTS:
				main.report_dialogs.report_link(L.f("Inspect %s: %s",[id,L.t(result.replace("_"," "))]),func(): act(inspect_return(id,result,authoriser),reopen))
		"inspected":
			for action in Returns.ACTIONS:
				main.report_dialogs.report_link(L.f("Disposition %s: %s",[id,L.t(action)]),func(): act(disposition(id,action,authoriser),reopen))
		"dispositioned":
			for option in support_options(id):
				var kind: String=option.kind
				if not option.reason.is_empty(): lines.append("  "+L.dynamic(option.reason))
				else:
					lines.append("  "+option_text(option))
					main.report_dialogs.report_link(L.f("%s: %s",[id,L.t(kind)]),func(): act(resolve(id,kind,maxi(60,int(option.minutes))),reopen))

func support_line(case: Dictionary) -> String:
	var record: Dictionary=Returns.support_record(plan(),case.customer)
	if not Returns.covered(plan(),case): return L.t("No support obligation covers this case.")
	return L.f("Support promise: answer by minute %d · %s so far: %d kept, %d late",[int(case.opened_at)+Returns.RESPONSE_MINUTES,customer_name(case.customer),int(record.met),int(record.late)])

# ---------------------------------------------------------------- what the desk shows

func profile_name(id: String) -> String:
	return L.t(str(Packaging.find(pk().profiles,id).get("name",id)))

func station_name(id: String) -> String:
	return L.t(str(Packaging.find(pk().stations,id).get("name",id)))

func carrier_name(id: String) -> String:
	return L.t(str(Packaging.find(plan().carriers,id).get("name",id)))

func customer_name(id: String) -> String:
	return str(Packaging.find(plan().customers,id).get("name",id))

func shipment_of(load_id: String) -> Dictionary:
	for shipment in plan().shipments:
		if load_id in shipment.loads and shipment.state!="missed": return shipment
	return {}

## Where a load is now. freight_surface.gd:location
func location(unit_load: Dictionary) -> String:
	var shipment: Dictionary=shipment_of(unit_load.id)
	match str(unit_load.state):
		"packed": return L.f("at %s",station_name(unit_load.station))
		"staged":
			if not shipment.is_empty(): return L.f("in outbound staging, booked on %s",shipment.id)
			return L.t("in outbound staging")
		"loading","loaded":
			var positions: Array=shipment.get("positions",{}).get(unit_load.id,[])
			return L.f("on the %s at the dock (%s, positions %s)",[carrier_name(shipment.carrier),shipment.id,", ".join(positions.map(func(p): return str(int(p)+1)))])
		"departed": return L.f("outside the gate on %s, ETA minute %d",[shipment.id,int(shipment.eta)])
		"delivered": return L.f("delivered to %s",customer_name(customer_of(unit_load)))
		"refused": return L.f("refused by %s",customer_name(customer_of(unit_load)))
		"returned": return L.t("returned to the site")
	return L.t(str(unit_load.state))

func customer_of(unit_load: Dictionary) -> String:
	for line in unit_load.contents:
		var order: Dictionary=Packaging.find(plan().orders,line.order)
		if not order.is_empty(): return str(order.customer)
	return ""

## A load's card: what is inside, why it weighs what it does, where it is and which orders it serves.
## freight_surface.gd:load_lines
func load_lines(unit_load: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	for line in Packaging.describe(unit_load): lines.append(L.dynamic(line))
	lines.append(L.f("Where: %s.",location(unit_load)))
	lines.append(L.f("Lift: %s · outer %s cm · label %s",[L.t(unit_load.lift),Packaging.dims_text(unit_load.outer_cm),unit_load.printed_label]))
	return lines

func shipment_lines(shipment: Dictionary) -> Array[String]:
	var loads: Array=LoadPlan.shipment_loads(pk(),shipment)
	var orders: Array=[]
	for unit_load in loads:
		for order in Packaging.orders_of(unit_load):
			if order not in orders: orders.append(order)
	var lines: Array[String]=[L.f("%s · %s · pickup minute %d · ETA minute %d · freight %s · %s",[shipment.id,carrier_name(shipment.carrier),int(shipment.slot),int(shipment.eta),L.money(int(shipment.freight_cost)),L.t(shipment.state)])]
	lines.append("  "+L.f("%d loads: %s · orders %s",[loads.size(),", ".join(loads.map(func(unit_load): return unit_load.id)),", ".join(orders)]))
	if shipment.has("handler"): lines.append("  "+L.f("Loaded by %s",main.model.s.workers[int(shipment.handler)].name))
	if str(shipment.state) in ["built","loading","loaded"]: lines.append_array(deck_lines(shipment,loads))
	if not shipment.pod.is_empty():
		var received: Array=[]
		for order in shipment.pod.received: received.append("%s %d" % [order,int(shipment.pod.received[order])])
		lines.append("  "+L.f("Proof of delivery: minute %d, signed by %s, received %s",[int(shipment.pod.minute),shipment.pod.signed_by,", ".join(received) if not received.is_empty() else L.t("nothing (refused)")]))
	return lines

## HF-11: where each load sits on the deck and what each axle carries, before the truck is loaded.
func deck_lines(shipment: Dictionary, loads: Array) -> Array[String]:
	var preview: Dictionary=LoadPlan.preview(Packaging.find(plan().carriers,shipment.carrier),loads)
	var lines: Array[String]=[]
	if preview.status=="rejected":
		lines.append("  "+L.f("Deck plan rejected: %s",L.dynamic(str(preview.reason))))
		return lines
	var spots: Array=preview.placements.map(func(row): return L.f("%s %d–%d cm %d kg",[row.load,int(row.from_cm),int(row.to_cm),int(row.kg)]))
	lines.append("  "+L.f("Deck: %s",", ".join(spots)))
	if preview.has("axle_kg"):
		lines.append("  "+L.f("Axles: front %d of %d kg · rear %d of %d kg",[int(preview.axle_kg[0]),int(preview.axle_limits_kg[0]),int(preview.axle_kg[1]),int(preview.axle_limits_kg[1])]))
	for note in preview.unknown: lines.append("  "+L.f("Check before loading: %s",L.dynamic(str(note))))
	return lines

## Every fulfilment event for one order in time order: the order's own events, each of its loads' events
## and each shipment that carried them, with proof of delivery, payment and returns.
## freight_surface.gd:order_timeline
func order_timeline(order_id: String) -> Array[Dictionary]:
	var entries: Array[Dictionary]=[]
	for event in LoadPlan.events_for(plan(),order_id): entries.append({"minute":int(event.minute),"ref":order_id,"event":str(event.event)})
	var shipments: Array=[]
	for unit_load in pk().loads:
		if order_id not in Packaging.orders_of(unit_load): continue
		for event in unit_load.history:
			if event.event in ["packed","held","relabelled","repacked","label verified"]: entries.append({"minute":int(event.minute),"ref":unit_load.id,"event":str(event.event)})
		for event in LoadPlan.events_for(plan(),unit_load.id):
			if event.event!="packed": entries.append({"minute":int(event.minute),"ref":unit_load.id,"event":str(event.event)})
		for shipment in plan().shipments:
			if unit_load.id in shipment.loads and shipment.id not in shipments: shipments.append(shipment.id)
	for id in shipments:
		for event in LoadPlan.events_for(plan(),id): entries.append({"minute":int(event.minute),"ref":id,"event":str(event.event)})
	for payment in plan().payments:
		if payment.order==order_id: entries.append({"minute":int(payment.minute),"ref":order_id,"event":"payment %s" % L.money(int(payment.amount))})
	for case in plan().returns:
		if case.order!=order_id: continue
		for note in case.history: entries.append({"minute":int(note.minute),"ref":case.id,"event":str(note.event)})
	entries.sort_custom(func(a,b): return a.minute<b.minute)
	return entries

## The promise outcome tied to delivery evidence and money. freight_surface.gd:promise_lines
func promise_lines(order_id: String) -> Array[String]:
	var order: Dictionary=Packaging.find(plan().orders,order_id)
	var status: Dictionary=LoadPlan.order_status(plan(),pk(),order_id)
	if status.is_empty(): return []
	var lines: Array[String]=[L.f("Order %s · %s · %d × %s · due minute %d · %s",[order.id,customer_name(order.customer),int(order.qty),order.item,int(order.due),L.t(status.outcome).to_upper()])]
	lines.append("  "+L.f("Produced %d · packed %d · staged %d · loaded %d · shipped %d · delivered %d (%d on time) · refused %d · returned %d",
		[int(status.ready),int(status.packed),int(status.staged),int(status.loaded),int(status.shipped),int(status.delivered),int(status.delivered_on_time),int(status.refused),int(status.returned)]))
	for shipment in plan().shipments:
		if shipment.pod.is_empty() or not LoadPlan.order_qty_in(LoadPlan.shipment_loads(pk(),shipment)).has(order_id): continue
		var got: int=int(shipment.pod.received.get(order_id,0))
		var timing: String=L.t("late") if int(shipment.pod.minute)>int(order.due) else L.t("on time")
		if shipment.state=="refused": lines.append("  "+L.f("%s refused at minute %d (signed %s): nothing received.",[shipment.id,int(shipment.pod.minute),shipment.pod.signed_by]))
		else: lines.append("  "+L.f("%s proof of delivery minute %d (%s), signed %s: %d received.",[shipment.id,int(shipment.pod.minute),timing,shipment.pod.signed_by,got]))
	lines.append("  "+L.f("Invoiced %s · paid %s · credited %s · balance %s",[L.money(int(status.invoiced)),L.money(int(status.paid)),L.money(int(status.credited)),balance_text(int(status.balance))]))
	if LoadPlan.from_stock(main.model,order_id) and int(status.packed)<int(order.qty):
		lines.append("  "+L.f("Finished units of %s not packed: %d",[order.item,free_stock(order)]))
	return lines

func free_stock(order: Dictionary) -> int:
	return Ledger.quantity_in(Ledger.packable(main.model.s[Ledger.KEY],str(order.item),int(LoadPlan.floor_order(main.model,order.id).get("id",-1))))

## Units of an order that can be packed now: its finished lots, or the units marked ready.
func packable_units(order: Dictionary) -> int:
	if LoadPlan.from_stock(main.model,order.id): return mini(int(order.qty)-LoadPlan.packed_from_stock(main.model,order.id),free_stock(order))
	return int(order.ready)-int(LoadPlan.order_status(plan(),pk(),order.id).packed)

func open_pack(order: Dictionary, reopen: Callable) -> ConfirmationDialog:
	var units: int=packable_units(order)
	var names: Array=pk().stations.map(func(station): return station.name)
	return main.inventory_surface.ask(L.f("Pack %s",order.id),[{"name":L.t("Units"),"min":1,"max":units,"value":units},{"name":L.t("Packing station"),"options":names}],
		func(values): act(pack(order.id,int(values[0]),str(pk().stations[names.find(values[1])].id)),reopen))

func unbooked_loads() -> Array:
	return pk().loads.filter(func(unit_load): return unit_load.state=="staged" and not plan().shipments.any(func(s): return unit_load.id in s.loads)).map(func(unit_load): return str(unit_load.id))

## One staged load on the next pickup of a chosen carrier.
func open_book(reopen: Callable) -> ConfirmationDialog:
	var slots: Array=plan().carriers.map(func(carrier): return LoadPlan.first_slot(carrier,minute(),minute()))
	var offered: Array=range(slots.size()).filter(func(index): return int(slots[index])>=0)
	var names: Array=offered.map(func(index): return L.f("%s, pickup minute %d",[carrier_name(plan().carriers[index].id),int(slots[index])]))
	return main.inventory_surface.ask(L.t("Book a truck"),[{"name":L.t("Staged load"),"options":unbooked_loads()},{"name":L.t("Carrier and pickup"),"options":names}],func(values):
		var index: int=offered[names.find(values[1])]
		act(book(str(plan().carriers[index].id),int(slots[index]),[values[0]]),reopen))

## The floor order's invoices for this desk order, with the reference the statements use.
func money_lines(order_id: String) -> Array[String]:
	var lines: Array[String]=[]
	var job: Dictionary=LoadPlan.floor_order(main.model,order_id)
	for bill in job.get("shipments",[]):
		var state: String=L.f("paid at minute %d",int(bill.paid_at)) if bill.has("paid_at") else L.f("payable at minute %d",int(bill.payment_due))
		lines.append("  "+L.f("%s · %d units · invoiced %s at minute %d · %s · statement reference %s",[bill.id,int(bill.units),L.money(int(bill.amount)),int(bill.invoiced_at),state,"order:%d:%s" % [int(job.id),bill.id]]))
	return lines

## A negative balance is a credit the customer is owed.
func balance_text(amount: int) -> String:
	return L.money(amount) if amount>=0 else L.f("%s credit owed",L.money(-amount))

func measure_line() -> String:
	var m: Dictionary=LoadPlan.measures(plan(),pk(),minute())
	return L.f("Production %d of %d ready · service %d of %d due orders on time in full (%d%%) · collections %s invoiced, %s paid, %s credited, %s outstanding",
		[int(m.ready),int(m.ordered),int(m.otif),int(m.due),int(m.otif_percent),L.money(int(m.invoiced)),L.money(int(m.paid)),L.money(int(m.credited)),L.money(int(m.outstanding))])

func option_line(option: Dictionary, carrier: String="") -> String:
	if not option.get("available",false): return L.f("%s: not available · %s",[L.t(option.kind),L.dynamic(str(option.get("reason","")))])
	var promise: Array=[]
	for order in option.promise: promise.append("%s %s" % [order,L.t(option.promise[order])])
	return L.f("%s: %s · ETA minute %d · freight %s · %s",[L.t(option.kind),carrier_name(str(option.get("carrier",carrier))),int(option.eta),L.money(int(option.freight_cost)),", ".join(promise)])

func shipping_option_line(name: String, option: Dictionary) -> String:
	if not option.possible: return L.f("%s: not possible · %s",[L.t(name),L.dynamic(str(option.reason))])
	var promise: Array=[]
	for order in option.promise: promise.append("%s %s" % [order,L.t(option.promise[order])])
	return L.f("%s: %d shipment(s) · freight %s · loading %d min · %s",[L.t(name),int(option.shipments),L.money(int(option.freight)),int(option.loading_minutes),", ".join(promise)])

## The first two staged, unbooked loads on the first carrier: one truck against two (#1265).
func shipping_choice() -> Dictionary:
	var free: Array=unbooked_loads()
	if free.size()<2 or plan().carriers.is_empty(): return {}
	var carrier: String=str(plan().carriers[0].id)
	var result: Dictionary=LoadPlan.compare_shipping(plan(),pk(),carrier,[free[0]],[free[1]],minute())
	result.carrier=carrier
	result.groups=[[free[0]],[free[1]]]
	return result

func book_choice(choice: Dictionary, kind: String) -> String:
	var option: Dictionary=choice[kind]
	var groups: Array=[choice.groups[0]+choice.groups[1]] if kind=="combined" else choice.groups
	var message: String=""
	for index in groups.size():
		var before: int=plan().shipments.size()
		message=book(str(choice.carrier),int(option.slots[index]),groups[index])
		if plan().shipments.size()==before: break
	return message

func return_line(case: Dictionary) -> String:
	return L.f("%s · %s · %s order %s · %d from %s (load %s) · %s",[case.id,L.t(case.kind),customer_name(case.customer),case.order,int(case.qty),case.shipment,case.load,L.t(case.state)])

## The reconciled return: disposition, credit or replacement order, and who pays which freight.
## freight_surface.gd:reconcile_line
func reconcile_line(case_id: String) -> String:
	var r: Dictionary=Returns.reconcile(plan(),pk(),case_id)
	if r.is_empty(): return ""
	var outcome: String=L.f("credit %s",L.money(int(r.credit))) if int(r.credit)>0 else (L.f("repair order %s" if Returns.find(plan().returns,case_id).resolution.get("kind","")=="repair" else "replacement order %s",r.replacement_order) if not str(r.replacement_order).is_empty() else L.t("open"))
	return L.f("%s reconciled · disposition %s · %s · outbound freight %s · return freight %s paid by %s · freight cost to us %s",
		[r.case,L.t(str(r.disposition)) if not str(r.disposition).is_empty() else "-",outcome,L.money(int(r.outbound_freight)),L.money(int(r.return_freight)),L.t(str(r.freight_payer)) if not str(r.freight_payer).is_empty() else "-",L.money(int(r.freight_cost_to_us))])

# ---------------------------------------------------------------- clipboard pages

func open_desk() -> void:
	main.report_dialogs.clear_report_links()
	show_desk()
	main.report_dialogs.open_detail_report()

var shown_state: int=0

func act(message: String, reopen: Callable) -> void:
	# An action that changed nothing was refused (#69).
	main.answer(message if main.model.s.hash()==shown_state else "",message)
	reopen.call()

## The OUTBOUND DESK clipboard. freight_surface.gd:show_desk
func show_desk() -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("OUTBOUND DESK")
	shown_state=main.model.s.hash()
	if not has_desk():
		main.report_text.text=L.t("This site has no outbound desk. Load a workplace scenario with packaging and outbound blocks to pack loads, book carriers and follow orders to payment.")
		return
	var reopen: Callable=show_desk
	var lines: Array[String]=[L.f("OUTBOUND DESK · minute %d",minute()),measure_line()]
	var used: int=LoadPlan.staged_count(pk())
	lines.append(L.f("Staging %d of %d",[used,int(plan().staging_capacity)])+(" · "+L.t("FULL") if used>=int(plan().staging_capacity) else ""))
	lines.append("")
	lines.append(L.t("ORDERS"))
	for order in plan().orders:
		lines.append_array(promise_lines(order.id))
		var id: String=order.id
		var left: int=int(order.qty)-int(order.ready)
		if left>0 and not LoadPlan.from_stock(main.model,id): main.report_dialogs.report_link(L.f("Mark %d of %s ready",[left,id]),func(): act(mark_ready(id,left),reopen))
		if packable_units(order)>0: main.report_dialogs.report_link(L.f("Pack %s…",id),func(): open_pack(order,reopen))
		main.report_dialogs.report_link(L.f("Timeline for %s",id),func(): show_order(id))
	lines.append("")
	lines.append(L.t("LOADS"))
	for unit_load in pk().loads:
		lines.append(L.f("%s · %s · %d kg · %s · orders %s",[unit_load.id,profile_name(unit_load.profile),int(unit_load.gross_kg),location(unit_load),unit_load.label.replace(",",", ")])+(" · "+L.t("ON HOLD") if not unit_load.hold.is_empty() else ""))
		var load_id: String=unit_load.id
		main.report_dialogs.report_link(L.f("Open load %s",load_id),func(): show_load(load_id))
		if unit_load.state=="packed": main.report_dialogs.report_link(L.f("Move %s to staging",load_id),func(): act(stage(load_id),reopen))
	if not unbooked_loads().is_empty(): main.report_dialogs.report_link(L.t("Book a truck…"),func(): open_book(reopen))
	var choice: Dictionary=shipping_choice()
	if not choice.is_empty():
		lines.append("")
		lines.append(L.f("ONE TRUCK OR TWO · %s",carrier_name(str(choice.carrier))))
		for kind in ["combined","separate"]:
			lines.append("  "+shipping_option_line("Combined" if kind=="combined" else "Separate",choice[kind]))
			if choice[kind].possible:
				var picked: String=kind
				main.report_dialogs.report_link(L.t("Book combined shipment") if kind=="combined" else L.t("Book separate shipments"),func(): act(book_choice(choice,picked),reopen))
	lines.append("")
	lines.append(L.t("SHIPMENTS"))
	for shipment in plan().shipments:
		lines.append_array(shipment_lines(shipment))
		var ship_id: String=shipment.id
		if shipment.state=="delivered":
			for order_id in shipment.pod.received:
				var called: String=order_id
				if Packaging.find(plan().orders,called).has("support") and Returns.returned_qty(plan(),called,ship_id)<int(shipment.pod.received[called]):
					main.report_dialogs.report_link(L.f("Customer reports a fault: 1 unit of %s from %s",[called,ship_id]),func(): act(open_return("damage",ship_id,called,1),reopen))
		match str(shipment.state):
			"built": main.report_dialogs.report_link(L.f("Start loading %s",ship_id),func(): act(start_loading(ship_id),reopen))
			"loading": main.report_dialogs.report_link(L.f("Finish loading %s",ship_id),func(): act(finish_loading(ship_id),reopen))
			"loaded":
				main.report_dialogs.report_link(L.f("Verify and release %s",ship_id),func(): act(release(ship_id),reopen))
				if LoadPlan.held_loads(main.model,shipment).size() in range(1,shipment.loads.size()): main.report_dialogs.report_link(L.f("Take the held loads off %s",ship_id),func(): act(take_off_held(ship_id),reopen))
			"departed":
				if minute()>=int(shipment.eta): main.report_dialogs.report_link(L.f("Record delivery of %s",ship_id),func(): act(deliver(ship_id,customer_name(customer_of(LoadPlan.shipment_loads(pk(),shipment)[0]))),reopen))
			"missed":
				for option in options(ship_id):
					lines.append("  "+option_line(option,str(shipment.carrier)))
					if option.get("available",false):
						var kind: String=option.kind
						main.report_dialogs.report_link(L.f("%s: %s",[ship_id,L.t(kind)]),func(): act(rebook(ship_id,kind),reopen))
	if not plan().returns.is_empty():
		lines.append("")
		lines.append(L.t("RETURNS"))
		for case in plan().returns:
			lines.append(return_line(case))
			lines.append("  "+reconcile_line(case.id))
			lines.append("  "+support_line(case))
			case_links(case,lines,reopen)
	if used>=int(plan().staging_capacity) and pk().loads.any(func(unit_load): return unit_load.state=="packed"):
		main.report_dialogs.report_link(L.t("Add staging space"),func(): act(add_staging(1),reopen))
	main.report_text.text="\n".join(lines)

func show_load(load_id: String) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("OUTBOUND DESK")
	shown_state=main.model.s.hash()
	var unit_load: Dictionary=Packaging.load_record(pk(),load_id)
	var lines: Array[String]=load_lines(unit_load)
	lines.append("")
	for event in unit_load.history: lines.append(L.f("minute %d · %s",[int(event.minute),L.t(event.event)]))
	var reopen: Callable=func(): show_load(load_id)
	if not unit_load.hold.is_empty(): main.report_dialogs.report_link(L.f("Relabel %s",load_id),func(): act(relabel(load_id),reopen))
	main.report_dialogs.report_link(L.f("Verify the label on %s",load_id),func(): act(verify(load_id),reopen))
	for record in Ledger.lots_in_load(main.model.s.get(Ledger.KEY,{}),load_id):
		var lot_id: int=int(record.id)
		main.report_dialogs.report_link(L.f("Trace %s",main.inventory_surface.lot_name(lot_id)),func(): main.inventory_surface.show_trace(lot_id))
	for order in Packaging.orders_of(unit_load):
		var order_id: String=order
		main.report_dialogs.report_link(L.f("Timeline for %s",order_id),func(): show_order(order_id))
	main.report_dialogs.report_link(L.t("Back to the outbound desk"),show_desk)
	main.report_text.text="\n".join(lines)

func show_order(order_id: String) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("OUTBOUND DESK")
	shown_state=main.model.s.hash()
	var lines: Array[String]=promise_lines(order_id)
	var money: Array[String]=money_lines(order_id)
	lines.append_array(money)
	if not money.is_empty(): main.report_dialogs.report_link(L.t("Trace this week's revenue"),func(): main.finance_surface.show_current_figure("income.revenue"))
	for unit_load in pk().loads:
		var load_id: String=unit_load.id
		if order_id in Packaging.orders_of(unit_load): main.report_dialogs.report_link(L.f("Open load %s",load_id),func(): show_load(load_id))
	lines.append("")
	lines.append(L.t("TIMELINE"))
	for entry in order_timeline(order_id): lines.append(L.f("minute %d · %s · %s",[int(entry.minute),entry.ref,L.dynamic(L.t(entry.event))]))
	main.report_dialogs.report_link(L.t("Back to the outbound desk"),show_desk)
	main.report_text.text="\n".join(lines)
