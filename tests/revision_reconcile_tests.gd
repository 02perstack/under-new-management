extends SceneTree
## ACC-3054 (#21, WIM-BOM-REF-001): one journey from two released revisions through stock, split shipments,
## per-shipment invoices and collection, with a save and reload after the first delivery. Also the
## wrong-order invoicing probe and the duplicate component-line demand check.
## ACC-4200 to 4203 (#21): the outbound desk's own journey over the same two revisions: a rejected part, partial
## production, split packing from named lots, two orders of one revision on one truck, staffed loading, a late truck,
## per-shipment invoices and payment, saved and reloaded on the way.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Items=preload("res://game/sim/item_master.gd")
const Routes=preload("res://game/sim/route_model.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const Journal=preload("res://game/sim/ledger.gd")
const Desk=preload("res://game/ui/freight_surface.gd")

class Host:
	var model

var failures: int=0
var checks: int=0

func _initialize() -> void:
	journey()
	named_shipment_holds_order()
	duplicate_component_lines()
	desk_journey()
	held_lots_keep_their_order()
	packed_lots_and_a_second_site()
	old_desk_save()
	print("Revision reconcile: %d checks, %d failures." % [checks,failures])
	if failures==0: print("PASS: two revisions, split shipments, $1,120 invoiced and collected once, reload, wrong-order refusal and duplicate bill lines; and one desk journey from a rejected part to $1,219 paid, with named lots, staffed loading and a late truck.")
	quit(1 if failures>0 else 0)

func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failures+=1
		printerr("FAIL: "+label)

func part(id: String) -> Dictionary:
	return {"id":id,"name":id,"kind":"purchased","default_revision":1,"revisions":[{"revision":1,"unit":"ea","lot_policy":"lot","yield_percent":100,"dims_cm":[60,40,2],"mass_kg":2,"bom":[],"stages":[],"substitutes":{},"route":""}]}

func definition(bom: Array, consumes: Array=[]) -> Dictionary:
	var assemble: Dictionary={"id":"assemble","name":"Assemble","capability":"assemble","predecessors":[],"time":{"cycle":5,"source":"measured"}}
	if not consumes.is_empty(): assemble.consumes=consumes
	var guard: Dictionary=part("guard")
	guard.kind="manufactured"
	guard.revisions[0].bom=bom
	guard.revisions[0].route="guard-r1"
	return {"items":[part("guard-panel"),part("guard-rail"),guard],"routes":[{"id":"guard-r1","revision":1,"ops":[assemble]}],
		"machines":[],"work_orders":[],"staging":{},"tasks":[]}

func bill(rails: int) -> Array:
	return [{"item":"guard-panel","qty":1,"issue_op":"assemble"},{"item":"guard-rail","qty":rails,"issue_op":"assemble"}]

func make(model, quantity: int, rails: int) -> Dictionary:
	var order: Dictionary=Routes.release_work_order(model.s[Routes.KEY],"guard",quantity)
	var book: Dictionary=model.s[Ledger.KEY]
	for line in [["guard-panel@1",quantity],["guard-rail@1",quantity*rails]]:
		check(Ledger.issue(book,int(Ledger.reserve(book,"WO",line[0],line[1],0).reservation.id),int(order.id),0).is_empty(),"order %d draws %s" % [int(order.id),line[0]])
	check(Routes.complete_operation(model.s[Routes.KEY],order,"assemble").is_empty(),"order %d finishes its route" % int(order.id))
	return Ledger.complete_work_order(book,order,0,"FG")

func journey() -> void:
	var model=Model.new()
	model.start_business(1)
	model.toggle_release_pause()
	check(Ledger.configure(model,{"items":{"guard-panel@1":{"unit":"ea"},"guard-rail@1":{"unit":"ea"},"guard@1":{"unit":"ea"}},
		"zones":[{"id":"Line","kind":"lineside","capacity":100,"cell":[0,0]},{"id":"FG","kind":"finished","capacity":20,"cell":[2,0]}],
		"opening":[{"item":"guard-panel@1","quantity":12,"zone":"Line"},{"item":"guard-rail@1","quantity":30,"zone":"Line"}]}).is_empty(),"the ledger configures")
	model.s[Routes.KEY]=definition(bill(2))
	var made_a: Dictionary=make(model,4,2)
	check(made_a.has("lot") and made_a.lot.item=="guard@1" and int(made_a.lot.quantity)==4,"order A stocks four revision-1 guards: "+str(made_a))
	var guard: Dictionary=Items.find(model.s[Routes.KEY].items,"guard")
	var revised: Dictionary=guard.revisions[0].duplicate(true)
	revised.bom=bill(3)
	check(Items.add_revision(guard,revised).is_empty(),"revision 2 becomes the default")
	var book: Dictionary=model.s[Ledger.KEY]
	var before: String=JSON.stringify(book)
	check(Ledger.reserve(book,"WO","guard-rail@1",23,0).has("error") and JSON.stringify(book)==before,"insufficient rail stock refuses and changes nothing")
	var made_b: Dictionary=make(model,6,3)
	check(made_b.has("lot") and made_b.lot.item=="guard@2" and int(made_b.lot.quantity)==6,"a released revision-2 order stocks six guard@2 with no hand-added stock item: "+str(made_b))
	if not made_b.has("lot"): return
	check(Ledger.on_hand(book,"guard-panel@1",100)==2 and Ledger.on_hand(book,"guard-rail@1",100)==4,"closing parts are two panels and four rails")

	var a: int=0
	var b: int=1
	var other: int=2
	model.s.jobs[a].price=400
	model.s.jobs[b].price=720
	model.s.jobs[other].price=999
	for id in [a,b,other]: model.s.jobs[id].payment_term=30
	var lots: Dictionary={"A1":[made_a.lot.id,1,a],"A2":[made_a.lot.id,3,a],"B1":[made_b.lot.id,2,b],"B2":[made_b.lot.id,4,b]}
	var plan: Array=[[30,"A1",a,1,4,"guard@1"],[60,"A2",a,3,4,"guard@1"],[80,"B1",b,2,6,"guard@2"],[100,"B2",b,4,6,"guard@2"]]
	var expected: Dictionary={30:[100,0],60:[300,100],80:[540,100],90:[240,400],100:[720,400],110:[480,640],130:[0,1120]}
	for id in lots:
		check(Ledger.ship(model.s[Ledger.KEY],int(lots[id][0]),lots[id][1],id,0,lots[id][2]).has("lot"),"shipment %s leaves for its order" % id)
	before=JSON.stringify(model.s)
	check(model.invoice_shipment(other,"A1",1,4,"guard@1")=="Shipment A1 is for order 01.","before any invoice, a shipment for order 01 cannot bill another order of the same revision")
	check(JSON.stringify(model.s)==before,"the wrong-order refusal changes nothing")
	check(not model.invoice_shipment(a,"B1",2,4,"guard@2").is_empty() and JSON.stringify(model.s)==before,"the wrong revision's shipment cannot bill order A")
	var base: int=model.s.minute
	var cash: float=model.s.cash
	for minute in range(0,131):
		model.s.minute=base+minute
		for step in plan:
			if step[0]==minute: check(model.invoice_shipment(step[2],step[1],step[3],step[4],step[5]).is_empty(),"shipment %s invoices at %d" % [step[1],minute])
		model.advance_logistics()
		if expected.has(minute):
			check([int(model.s.finance.receivables),int(model.s.finance.collected)]==expected[minute],"at %d AR/receipts are %s, got %d/%d" % [minute,str(expected[minute]),model.s.finance.receivables,model.s.finance.collected])
			check(model.validate_state(),"state reconciles at %d: %s" % [minute,model.state_problem()])
		if minute==30:
			# Save after the first delivery and continue from the restored state.
			var restored: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
			check(Save.check_state(restored),"the journey saves after the first delivery")
			model=Model.new()
			model.s=restored
			before=JSON.stringify(model.s)
			check(not model.invoice_shipment(a,"A1",1,4,"guard@1").is_empty() and JSON.stringify(model.s)==before,"after reload, A1 cannot invoice twice")
	check(int(model.s.finance.receivables)==0 and int(model.s.finance.collected)==1120 and model.s.cash==cash+1120,"$1,120 collected, nothing outstanding")
	check(model.s.jobs[a].status=="Delivered" and model.s.jobs[b].status=="Delivered" and not model.s.jobs[other].has("shipments"),"A and B are delivered; the third order is untouched")
	var shipped: Dictionary={}
	for record in model.s[Ledger.KEY].lots:
		if record.state=="shipped": shipped[record.shipment]=[record.item,int(record.quantity),int(record.order)]
	check(shipped=={"A1":["guard@1",1,0],"A2":["guard@1",3,0],"B1":["guard@2",2,1],"B2":["guard@2",4,1]},"each shipment keeps its revision, quantity and order: "+str(shipped))
	check(model.s[Routes.KEY].work_orders.map(func(order): return int(order.revision))==[1,2],"each work order keeps its frozen revision after the reload")
	var money: Array=[model.s.cash,int(model.s.finance.collected)]
	model.s.minute+=60
	model.advance_logistics()
	check([model.s.cash,int(model.s.finance.collected)]==money,"a later pass collects nothing again")
	var bad: Dictionary=model.s[Ledger.KEY].duplicate(true)
	for record in bad.lots:
		if record.has("order"): record.order=-4
	check(not Ledger.ledger_issue(bad).is_empty(),"a corrupt shipment order link is rejected")

func named_shipment_holds_order() -> void:
	var model=Model.new()
	model.start_business(1)
	check(Ledger.configure(model,{"items":{"guard-panel@1":{"unit":"ea"},"guard-rail@1":{"unit":"ea"},"guard@1":{"unit":"ea"}},
		"zones":[{"id":"Line","kind":"lineside","capacity":100,"cell":[0,0]},{"id":"FG","kind":"finished","capacity":20,"cell":[2,0]}],
		"opening":[{"item":"guard-panel@1","quantity":4,"zone":"Line"},{"item":"guard-rail@1","quantity":8,"zone":"Line"}]}).is_empty(),"the ledger configures")
	model.s[Routes.KEY]=definition(bill(2))
	var made: Dictionary=make(model,4,2)
	check(Ledger.ship(model.s[Ledger.KEY],int(made.lot.id),4,"SHIP-1",0,0).has("lot"),"the units leave for order 01")
	for tick in 600: model.tick()
	check(int(model.s.jobs[0].get("started",-1))<0 and model.s.jobs[0].status=="Backlog","an order with stock shipped for it is not released to the floor")
	check(model.s.released>0,"other orders are still released")
	check(model.invoice_shipment(0,"SHIP-1",4,4,"guard@1").is_empty(),"and its shipment still invoices")

func duplicate_component_lines() -> void:
	var built: Dictionary=definition([],[{"item":"guard-rail","qty":2},{"item":"guard-rail","qty":3}])
	var order: Dictionary=Routes.release_work_order(built,"guard",2)
	built.staging["guard-rail"]=8
	var before: String=JSON.stringify(built)
	check(not Routes.complete_operation(built,order,"assemble").is_empty() and JSON.stringify(built)==before,"lines of 2 and 3 for two assemblies refuse with eight staged and change nothing")
	built.staging["guard-rail"]=10
	check(Routes.complete_operation(built,order,"assemble").is_empty() and int(built.staging["guard-rail"])==0 and int(order.done.assemble)==1,"with ten staged, ten are consumed and one pass is recorded")

# ---------------------------------------------------------------- the outbound desk journey (ACC-4200 to 4203)

func desk_model() -> RefCounted:
	var model=Model.new()
	model.start_business(1)
	model.toggle_release_pause()
	check(Ledger.configure(model,{"items":{"guard-panel@1":{"unit":"ea"},"guard-rail@1":{"unit":"ea"},"guard@1":{"unit":"ea"}},
		"zones":[{"id":"Dock","kind":"receiving","capacity":20,"cell":[1,0]},{"id":"Line","kind":"lineside","capacity":100,"cell":[0,0]},
			{"id":"QC","kind":"quarantine","capacity":5,"cell":[1,1]},{"id":"FG","kind":"finished","capacity":20,"cell":[2,0]}],
		"orders":[{"supplier":"Panelworks","item":"guard-panel@1","ordered":1,"unit_cost":20,"window":[0,200]}],
		"opening":[{"item":"guard-panel@1","quantity":11,"zone":"Line"},{"item":"guard-rail@1","quantity":30,"zone":"Line"}]}).is_empty(),"the ledger configures")
	model.s[Routes.KEY]=definition(bill(2))
	var packaging: String=Packaging.configure(model,{"profiles":[{"id":"CTN","kind":"carton","name":"Carton","inner_cm":[70,50,40],"outer_cm":[72,52,42],"tare_kg":1,"max_gross_kg":60,"max_pieces":4,"minutes":2,"lift":"forklift"}],
		"stations":[{"id":"PK1","name":"Bench","kinds":["carton"],"capacity":4,"staff_required":1,"lift":"forklift"}]})
	check(packaging.is_empty(),"packaging configures: "+packaging)
	var outbound: String=LoadPlan.configure(model,{"staging_capacity":6,"loader_minutes_per_position":2,
		"carriers":[{"id":"TRUCK","name":"Line haul","service":"scheduled","slots":[40,80,120,160],"cutoff_minutes":5,"transit_minutes":10,"cost":50,"missed_fee":20,"dock_skill":0,
			"interior_cm":[600,240,250],"door_cm":[240,250],"payload_kg":5000,"positions":6,"eligible":["carton"]}],
		"customers":[{"id":"ACME","name":"Acme Guards","consolidate":true,"partial":true,"max_wait_minutes":400,"terms_minutes":30}],
		"orders":[{"id":"OA","customer":"ACME","item":"guard@1","qty":4,"due":150,"price":100},{"id":"OB","customer":"ACME","item":"guard@2","qty":6,"due":100,"price":120},
			{"id":"OC","customer":"ACME","item":"guard@1","qty":1,"due":150,"price":99},{"id":"OX","customer":"ACME","item":"guard","qty":1,"due":150,"price":1}]})
	check(outbound.is_empty(),"the desk configures: "+outbound)
	for row in [[0,"OA",400],[1,"OB",720],[2,"OC",99]]:
		model.s.jobs[row[0]].merge({"outbound_order":row[1],"price":row[2],"payment_term":30,"due":500},true)
	return model

func to_minute(model, minute: int) -> void:
	while int(model.s.minute)<minute: model.tick()
	check(int(model.s.minute)==minute and model.validate_state(),"state is valid at minute %d: %s" % [minute,model.state_problem()])

func reload(host: Host) -> void:
	var restored: Dictionary=Model.migrate_state(Save.normalize(JSON.parse_string(JSON.stringify(host.model.s))))
	check(Save.check_state(restored) and JSON.stringify(restored[Ledger.KEY])==JSON.stringify(host.model.s[Ledger.KEY]),"the journey saves and loads at minute %d with every lot unchanged" % int(host.model.s.minute))
	host.model=Model.new()
	host.model.s=restored

## `text` is refused and nothing in the game changes.
func refused(host: Host, action: Callable, text: String) -> void:
	var before: String=JSON.stringify(host.model.s)
	var said: String=action.call()
	check(said==text and JSON.stringify(host.model.s)==before,"refused with nothing changed: %s (said: %s)" % [text,said])

## Cents of the journal's revenue per floor order.
func revenue(model) -> Dictionary:
	var cents: Dictionary={}
	for entry in model.s[Journal.KEY].entries:
		for line in entry.lines:
			if line.account=="revenue" and str(entry.ref).begins_with("order:"):
				var id: int=int(str(entry.ref).get_slice(":",1))
				cents[id]=int(cents.get(id,0))+int(line.credit_cents)-int(line.debit_cents)
	return cents

func lots_of(model, load_id: String) -> Array:
	return Ledger.lots_in_load(model.s[Ledger.KEY],load_id).map(func(record): return [record.item,int(record.quantity),record.state,int(record.order)])

func desk_journey() -> void:
	var host:=Host.new()
	host.model=desk_model()
	var desk=Desk.new(host)
	var finance: Dictionary=host.model.s.finance
	# One panel fails inspection, so revision 2 can only be made in part.
	var held: Dictionary=Ledger.hold(host.model.s[Ledger.KEY],0,1,"Bent corner",0)
	check(Ledger.disposition(host.model.s[Ledger.KEY],int(held.lot.id),0,1,0).has("rejected"),"one panel is rejected")
	var first: Dictionary=make(host.model,5,2)
	check(first.has("lot") and first.lot.item=="guard@1","five revision-1 guards are stocked for orders of four and one")
	# Packing takes named lots of the order's own revision, or nothing.
	var rev1: String=LoadPlan.lot_label(int(first.lot.id))
	refused(host,func(): return desk.pack("OB",2,"PK1"),"Order OB needs 2 of guard@2; 0 finished and not packed.")
	refused(host,func(): return desk.pack("OB",2,"PK1","",[rev1]),"Order OB needs guard@2; %s is guard@1." % rev1)
	refused(host,func(): return desk.pack("OX",1,"PK1"),"Order OX names no revision of guard, so it cannot be packed.")
	for step in [["OA",1],["OA",3],["OC",1]]: check(desk.pack(step[0],step[1],"PK1").begins_with("Packed LD-"),"pack %d for %s" % [step[1],step[0]])
	refused(host,func(): return desk.pack("OA",1,"PK1"),"Order OA would ship 5 of 4.")
	var small: Dictionary=Packaging.load_record(desk.pk(),"LD-0001")
	var line: Dictionary=small.contents[0]
	check(line.order=="OA" and line.item=="guard@1" and line.lots.size()==1 and lots_of(host.model,"LD-0001")==[["guard@1",1,"finished",0]],"a packed load names its order, revision and lot: "+str(line))
	var packed_lot: int=str(line.lots[0]).trim_prefix("LOT-").to_int()-1
	check(Ledger.ship(host.model.s[Ledger.KEY],packed_lot,1,"SHIP-9",0).get("error","")=="Lot %d is packed in load LD-0001." % (packed_lot+1),"a packed lot leaves only with its load")
	check(Ledger.move(host.model.s[Ledger.KEY],packed_lot,1,"Line",0).has("error"),"and cannot be moved out of it")
	refused(host,func(): return host.model.invoice_shipment(0,"SH-0001",1,4,"guard@1"),"Shipment SH-0001 has not been delivered for order 01.")
	reload(host)

	# Truck 1 carries one unit each for OA and OC, which share a revision. Someone has to load it.
	to_minute(host.model,5)
	for id in ["LD-0001","LD-0002","LD-0003"]: check(desk.stage(id).contains("moved to outbound staging"),"stage "+id)
	check(desk.book("TRUCK",40,["LD-0001","LD-0003"]).begins_with("Booked SH-0001"),"two orders of one revision share truck 1")
	var truck: Dictionary=Packaging.find(desk.plan().carriers,"TRUCK")
	truck.dock_skill=99
	refused(host,func(): return desk.start_loading("SH-0001"),"Nobody qualified is free to load shipment SH-0001.")
	truck.dock_skill=0
	var began: String=desk.start_loading("SH-0001")
	check(began=="Loading SH-0001.","loading starts with a qualified person: "+began)
	var loader: Dictionary=host.model.s.workers[int(desk.plan().shipments[0].handler)]
	check(not host.model.available_for_assignment(loader,0),"%s does nothing else while loading" % loader.name)
	reload(host)
	to_minute(host.model,9)
	loader=host.model.s.workers[int(desk.plan().shipments[0].handler)]
	check(desk.finish_loading("SH-0001")=="SH-0001 loaded." and host.model.available_for_assignment(loader,0),"and is free again when it is loaded")
	refused(host,func(): return desk.deliver("SH-0001","R. Diaz"),"Shipment SH-0001 is not in transit.")
	check(desk.release("SH-0001").contains("departed"),"truck 1 leaves")
	check(lots_of(host.model,"LD-0001")==[["guard@1",1,"shipped",0]] and lots_of(host.model,"LD-0002")==[["guard@1",3,"finished",0]],"only the lots on the truck have shipped")
	refused(host,func(): return host.model.invoice_shipment(0,"SH-0001",1,4,"guard@1"),"Shipment SH-0001 has not been delivered for order 01.")
	check(int(host.model.s.finance.receivables)==0,"nothing is owed while the truck is on the road")

	# Revision 2, made in part: three of six, because of the rejected panel.
	var guard: Dictionary=Items.find(host.model.s[Routes.KEY].items,"guard")
	var revised: Dictionary=guard.revisions[0].duplicate(true)
	revised.bom=bill(3)
	check(Items.add_revision(guard,revised).is_empty(),"revision 2 is released")
	check(make(host.model,3,3).get("lot",{}).get("item","")=="guard@2","three revision-2 guards are stocked")
	check(desk.pack("OB",2,"PK1").begins_with("Packed LD-0004"),"two are packed for OB")
	refused(host,func(): return desk.pack("OB",4,"PK1"),"Order OB needs 4 of guard@2; 1 finished and not packed.")
	to_minute(host.model,50)
	desk.stage("LD-0004")
	check(desk.deliver("SH-0001","R. Diaz").begins_with("SH-0001 delivered"),"truck 1 is delivered")
	check(revenue(host.model)=={0:10000,2:9900} and int(host.model.s.finance.receivables)==199,"each order on the shared truck is invoiced for its own unit: "+str(revenue(host.model)))
	check(host.model.s.jobs[2].status=="Delivered" and host.model.s.jobs[0].status!="Delivered","OC is complete; OA still waits for three units")
	refused(host,func(): return host.model.invoice_shipment(2,"SH-0001",1,1,"guard@1"),"Order 03 is already invoiced in full.")
	refused(host,func(): return host.model.invoice_shipment(1,"SH-0001",1,6,"guard@1"),"Order 02 ships guard@2.")
	reload(host)

	# Truck 2 is late: nobody starts loading in time.
	check(desk.book("TRUCK",80,["LD-0002","LD-0004"]).begins_with("Booked SH-0002"),"truck 2 takes the rest of OA and the first of OB")
	to_minute(host.model,78)
	check(desk.start_loading("SH-0002")=="Shipment SH-0002 misses the pickup at minute 80: loading would finish at minute 82.","truck 2 is missed")
	refused(host,func(): return desk.deliver("SH-0002","R. Diaz"),"Shipment SH-0002 is not in transit.")
	refused(host,func(): return desk.release("SH-0002"),"Shipment SH-0002 is not loaded.")
	to_minute(host.model,81)
	check(int(host.model.s.finance.receivables)==0 and int(host.model.s.finance.collected)==199 and revenue(host.model).size()==2,"truck 1 is paid; the missed truck has earned nothing")
	check(LoadPlan.paid(desk.plan(),"OA")==100 and LoadPlan.paid(desk.plan(),"OC")==99,"the desk shows the same payments")
	reload(host)
	check(desk.rebook("SH-0002","hold")=="SH-0002 rebooked: hold.","it waits for the next pickup")
	check(desk.start_loading("SH-0002")=="Loading SH-0002.","loaded for minute 120")
	to_minute(host.model,85)
	desk.finish_loading("SH-0002")
	check(desk.release("SH-0002").contains("departed"),"truck 2 leaves late")
	# The missing panel arrives; the last three units come from two lots of the right revision.
	var arrived: Dictionary=Ledger.receive(host.model.s[Ledger.KEY],0,1,85)
	check(arrived.has("lot") and Ledger.move(host.model.s[Ledger.KEY],int(arrived.lot.id),1,"Line",85,"lineside").has("lot"),"the replacement panel arrives and goes to the line: "+str(arrived.get("error","")))
	to_minute(host.model,90)
	check(make(host.model,3,3).has("lot") and desk.pack("OB",4,"PK1").begins_with("Packed LD-0005"),"the rest of OB is made and packed")
	check(lots_of(host.model,"LD-0005")==[["guard@2",1,"finished",1],["guard@2",3,"finished",1]],"from the two revision-2 lots: "+str(lots_of(host.model,"LD-0005")))
	to_minute(host.model,130)
	check(desk.deliver("SH-0002","R. Diaz").begins_with("SH-0002 delivered"),"truck 2 is delivered")
	check(LoadPlan.order_status(desk.plan(),desk.pk(),"OB").outcome=="late partial","OB is late: "+str(LoadPlan.order_status(desk.plan(),desk.pk(),"OB").outcome))
	desk.stage("LD-0005")
	check(desk.book("TRUCK",160,["LD-0005"]).begins_with("Booked SH-0003") and desk.start_loading("SH-0003")=="Loading SH-0003.","truck 3 takes the last four")
	to_minute(host.model,132)
	desk.finish_loading("SH-0003")
	desk.release("SH-0003")
	to_minute(host.model,170)
	desk.deliver("SH-0003","R. Diaz")
	reload(host)
	to_minute(host.model,200)

	# Units, dollars and cents at the end.
	var model=host.model
	var book: Dictionary=model.s[Ledger.KEY]
	check(int(model.s.finance.receivables)==0 and int(model.s.finance.collected)==1219 and revenue(model)=={0:40000,1:72000,2:9900},"$1,219.00 is invoiced once and paid: "+str(revenue(model)))
	for order_id in ["OA","OB","OC"]:
		var status: Dictionary=LoadPlan.order_status(desk.plan(),desk.pk(),order_id)
		check(int(status.delivered)==int(status.ordered) and int(status.balance)==0 and int(status.paid)==int(status.invoiced) and int(status.ready)==int(status.ordered),"%s is delivered and paid in full: %s" % [order_id,str(status)])
	check(int(Ledger.balances(book,"guard@1").shipped)==5 and int(Ledger.balances(book,"guard@2").shipped)==6 and Ledger.quantity_in(book.lots.filter(func(record): return record.state=="finished"))==0,"eleven guards made, eleven shipped")
	var panels: Dictionary=Ledger.balances(book,"guard-panel@1")
	check([int(panels.consumed),int(panels.blocked),int(panels.available)]==[11,1,0] and int(Ledger.balances(book,"guard-rail@1").available)==2,"twelve panels: eleven used, one rejected; two rails left: "+str(panels))
	check(Ledger.reconcile(book).is_empty(),"every unit reconciles")
	check(model.s.jobs.slice(0,3).all(func(job): return job.status=="Delivered" and int(job.started)<0),"the three floor orders closed without being made twice")
	check(desk.money_lines("OA").size()==2 and desk.money_lines("OA")[0].ends_with("paid at minute 80 · statement reference order:0:SH-0001"),"the order page names its statement entries: "+str(desk.money_lines("OA")))
	var no_loader: Dictionary=model.s.duplicate(true)
	no_loader[LoadPlan.KEY].shipments[0].handler=99
	check(LoadPlan.valid_state(model.s) and not LoadPlan.valid_state(no_loader),"a save whose truck was loaded by nobody on the crew is refused")
	for field in ["load","state"]:
		var bad: Dictionary=model.s.duplicate(true)
		for record in bad[Ledger.KEY].lots:
			if record.get("load","")=="LD-0005": record[field]={"load":"LD-0001","state":"blocked"}[field]
		check(not LoadPlan.valid_state(bad),"a save whose packed lots do not match their load is refused (%s)" % field)

## A save from before #21: a load that names no lot. It loads, and the floor still makes and hands over that order.
func old_desk_save() -> void:
	var host:=Host.new()
	host.model=desk_model()
	var made: Dictionary=make(host.model,5,2)
	check(made.has("lot"),"five guards are stocked")
	var desk=Desk.new(host)
	var many=desk_model()
	for index in 20:
		var single: Dictionary=made.lot.duplicate(true)
		single.merge({"id":many.s[Ledger.KEY].lots.size(),"quantity":1},true)
		many.s[Ledger.KEY].lots.append(single)
	check(LoadPlan.stock_for(many,LoadPlan.find(many.s[LoadPlan.KEY].orders,"OA"),4).rows.size()==16,"one load never names more lots than a save accepts")
	check(desk.pack("OA",2,"PK1").begins_with("Packed"),"two are packed for OA")
	for record in host.model.s[Ledger.KEY].lots: record.erase("load")
	desk.pk().loads[0].contents[0].lots=[]
	reload(host)
	check(not LoadPlan.from_stock(host.model,"OA") and LoadPlan.from_stock(host.model,"OC"),"only the order with the old load keeps the old way")
	host.model.toggle_release_pause()
	for tick in 60: host.model.tick()
	check(int(host.model.s.jobs[0].started)>=0 and int(host.model.s.jobs[2].started)<0,"the floor makes OA, not OC")

func packed_lots_and_a_second_site() -> void:
	const Sites=preload("res://game/sim/site_market.gd")
	var host:=Host.new()
	host.model=desk_model()
	make(host.model,4,2)
	host.model.s.cash=100000
	Sites.open_site(host.model,"canal")
	check(Desk.new(host).pack("OA",1,"PK1").begins_with("Packed"),"a load is packed at the first site")
	Sites.switch(host.model,"canal")
	check(Sites.current(host.model.s)=="canal" and Save.problem(host.model.s)=="","the paid second site can be entered, and saved from, while a packed load waits at the first")
	var strange: Dictionary=host.model.s.duplicate(true)
	strange.sites.parked.hq.floor.packaging.loads.clear()
	check(LoadPlan.lots_issue(strange)!="","a packed lot whose load is on no floor is still refused")
	Sites.switch(host.model,"hq")
	check(Sites.current(host.model.s)=="hq" and Desk.new(host).pk().loads.size()==1 and Save.problem(host.model.s)=="","and the load is there on the way back")

func held_lots_keep_their_order() -> void:
	var host:=Host.new()
	host.model=desk_model()
	var book: Dictionary=host.model.s[Ledger.KEY]
	var made: Dictionary=make(host.model,5,2)
	Ledger.set_fulfilment(book,"guard","make_to_stock",4)
	var held: Dictionary=Ledger.reserve_finished(book,7,"guard@1",3)
	check(Ledger.ship(book,int(held.lots[0]),1,"SHIP-1",0,3).get("error","")=="Lot %d is held for order 08." % (int(held.lots[0])+1),"a lot held for one order cannot ship for another")
	check(int(Ledger.ship(book,int(held.lots[0]),1,"SHIP-1",0).get("lot",{}).get("order",-1))==7,"and part of it shipped without naming an order still belongs to that order")
	check(host.model.invoice_shipment(3,"SHIP-1",1,1,"guard@1")=="Shipment SHIP-1 is for order 08.","so another order of the same revision cannot be billed for it")
	# With releases open, the desk's orders stay off the floor and other work starts.
	host.model.toggle_release_pause()
	for tick in 60: host.model.tick()
	check(int(host.model.s.jobs[0].started)<0 and host.model.s.released>0,"an order the desk packs from stock is not also made on the floor")
	# A recall stops the truck.
	var desk=Desk.new(host)
	check(desk.pack("OA",1,"PK1").begins_with("Packed"),"one unit is packed for OA: "+str(made.has("lot")))
	host.model.s.minute+=2
	var second: String=desk.pack("OA",1,"PK1")
	check(second.begins_with("Packed"),"and a second one: "+second)
	host.model.s.minute+=2
	desk.stage("LD-0001")
	desk.stage("LD-0002")
	desk.book("TRUCK",80,["LD-0001","LD-0002"])
	Packaging.find(desk.plan().carriers,"TRUCK").dock_skill=-1
	desk.start_loading("SH-0001")
	host.model.s.minute+=4
	desk.finish_loading("SH-0001")
	refused(host,func(): return desk.take_off_held("SH-0001"),"Shipment SH-0001 has no held load to take off, or nothing else to send.")
	Ledger.lots_in_load(book,"LD-0001")[0].state="blocked"
	refused(host,func(): return desk.release("SH-0001"),"Load LD-0001 cannot leave: lot %d is blocked." % (int(Ledger.lots_in_load(book,"LD-0001")[0].id)+1))
	# The held load comes off, and the good one is no longer kept here by it.
	check(desk.take_off_held("SH-0001").begins_with("Held loads are off") and Packaging.load_record(desk.pk(),"LD-0001").state=="staged" and desk.plan().shipments[0].loads==["LD-0002"] and desk.plan().shipments[0].positions.keys()==["LD-0002"],"the held load goes back to staging")
	check(host.model.validate_state(),"the state is valid after it: "+host.model.state_problem())
	var leaving=Host.new()
	leaving.model=host.model.copy_model()
	check(Desk.new(leaving).release("SH-0001").contains("departed") and Packaging.load_record(leaving.model.s[Packaging.KEY],"LD-0002").state=="departed","the good load leaves")
	Ledger.lots_in_load(book,"LD-0001")[0].state="finished"
	host.model.s.minute=81
	check(desk.release("SH-0001")=="Shipment SH-0001 missed its pickup at minute 80." and desk.rebook("SH-0001","hold")=="SH-0001 rebooked: hold.","a loaded truck released too late can be booked again")
