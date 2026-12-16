extends "res://tests/test_case.gd"
## #21 Stage 51, ACC-2200: two open orders for the same item revision. A physical shipment belongs to the order that
## invoices it first, so the other order cannot bill its units; a 10001 price split over three single-unit shipments
## invoices 3333, 3334 and 3334; repeating any invoice adds no quantity, revenue or receivable; refusals change nothing.
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

## Finished lots of guard@1 leave the ledger as the named shipments: {shipment: units}.
func ship(model, shipments: Dictionary) -> void:
	check(Ledger.configure(model,{"items":{"part@1":{"unit":"ea"},"guard@1":{"unit":"ea"}},
		"zones":[{"id":"FG","kind":"finished","capacity":100,"cell":[2,0]}],"opening":[]}).is_empty(),"the ledger configures")
	var ledger: Dictionary=model.s[Ledger.KEY]
	for id in shipments:
		var wo: int=ledger.lots.size()
		Ledger.new_lot(ledger,{"item":"part@1","quantity":1,"state":"wip","zone":"","work_order":wo})
		Ledger.sources(ledger,"part@1").opening+=1
		var made: Dictionary=Ledger.complete(ledger,wo,"guard@1",shipments[id],0,"r1","FG").get("lot",{})
		check(Ledger.ship(ledger,int(made.id),shipments[id],id,0).has("lot"),"the ledger ships "+id)

func refused(model, id: int, shipment: String, units: int, ordered: int, label: String) -> void:
	var before: String=JSON.stringify(model.s)
	check(not model.invoice_shipment(id,shipment,units,ordered,"guard@1").is_empty() and JSON.stringify(model.s)==before,label)

func run() -> void:
	var model=Model.new()
	model.start_business(1)
	model.toggle_release_pause()
	ship(model,{"S1":2,"S2":1,"S3":1,"S4":1})
	model.s.jobs[0].price=10001
	model.s.jobs[1].price=500
	var receivables: int=model.s.finance.receivables
	var completed: int=model.s.completed
	check(model.invoice_shipment(0,"S1",1,3,"guard@1").is_empty(),"order A invoices one unit of shipment S1")
	# Save after the first invoice and carry on from the restored state.
	model.s=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.check_state(model.s) and model.validate_state(),"the allocation survives a save round trip")
	check(model.uninvoiced_shipped("S1","guard@1")==0 and model.uninvoiced_shipped("S4","guard@1")==1,"S1 has no units left to bill; S4 is still open")
	refused(model,1,"S1",1,1,"order B cannot invoice the unit S1 carried for order A")
	refused(model,0,"S1",1,3,"order A cannot invoice S1 twice")
	check(model.invoice_shipment(0,"S2",1,3,"guard@1").is_empty() and model.invoice_shipment(0,"S3",1,3,"guard@1").is_empty(),"order A invoices S2 and S3")
	var a: Dictionary=model.s.jobs[0]
	check(a.shipments.map(func(x): return int(x.amount))==[3333,3334,3334],"10001 splits as 3333, 3334, 3334: "+str(a.shipments))
	check(a.status=="Delivered" and model.s.completed==completed+1 and model.s.finance.receivables==receivables+10001,"order A is delivered once and owes exactly 10001")
	refused(model,0,"S3",1,3,"repeating order A's last invoice adds nothing")
	refused(model,1,"S3",1,1,"order B cannot take a shipment order A already billed")
	check(model.invoice_shipment(1,"S4",1,1,"guard@1").is_empty() and model.s.finance.receivables==receivables+10501,"order B invoices its own shipment S4")
	check(model.validate_state() and SaveValidation.check_state(model.s),"cash, receivables and revenue still reconcile")
	if failures.is_empty():
		print("PASS: order allocation %d checks: ACC-2200" % checks)
		quit(0)
	else:
		for f in failures: printerr("FAIL: "+f)
		print("FAIL: order allocation %d of %d checks failed" % [failures.size(),checks])
		quit(1)
