extends SceneTree
## ACC-3054 (#21, WIM-BOM-REF-001): one journey from two released revisions through stock, split shipments,
## per-shipment invoices and collection, with a save and reload after the first delivery. Also the
## wrong-order invoicing probe and the duplicate component-line demand check.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Items=preload("res://game/sim/item_master.gd")
const Routes=preload("res://game/sim/route_model.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")

var failures: int=0
var checks: int=0

func _initialize() -> void:
	journey()
	named_shipment_holds_order()
	duplicate_component_lines()
	print("Revision reconcile: %d checks, %d failures." % [checks,failures])
	if failures==0: print("PASS: two revisions, split shipments, $1,120 invoiced and collected once, reload, wrong-order refusal and duplicate bill lines.")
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
