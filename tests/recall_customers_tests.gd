extends "res://tests/test_case.gd"
## #544: a recall the customer hears about (ACC-4240 to ACC-4244). A campaign lot on hold and a supplier recall in a
## ledger site both list who has the goods, tell each customer what is known, and refund or replace by existing rules.

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const Recall=preload("res://game/sim/recall_notice.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Costs=preload("res://game/sim/quality_costs.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	campaign()
	supplier_recall()
	await screens()
	if failures.is_empty(): print("PASS: recall customers %d checks: who has it, early and later messages, refund, replacement, units, costs and saves." % checks)
	quit(1 if not failures.is_empty() else 0)

func reload(model):
	var other=Model.new()
	other.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(other.validate_state() and Save.check_state(other.s),"the save reloads")
	return other

func adds_up(model, kind: String, id: int) -> bool:
	var rows: Array=Recall.rows(model,kind,id)
	return rows.all(func(row): return row.units==row.returned+row.replaced+row.out and mini(row.returned,mini(row.replaced,row.out))>=0)

## A campaign played until three orders are with customers; the first belongs to a named customer.
func shipped_campaign():
	var model=Model.new()
	model.start_business(1)
	model.s.jobs[0].customer=Model.BID_CUSTOMERS[0].name
	while model.s.completed<3 and not model.shift_ended(): model.tick()
	check(model.s.completed>=3,"three orders reach customers in the first shift")
	return model

func campaign() -> void:
	var model=shipped_campaign()
	var lot: int=int(model.s.jobs[0].material_lots[0].id)
	model.set_material_lot_hold(lot,true)
	var rows: Array=Recall.rows(model,"lot",lot)
	var arrived: Array=rows.filter(func(row): return row.arrived)
	check(arrived.size()>=2 and arrived[0].ref==0 and arrived[0].customer==Model.BID_CUSTOMERS[0].name,"the hold lists the shipped orders and the customer: %s" % str(rows))
	check(rows.all(func(row): return Recall.holds_lot(model,model.s.jobs[row.ref],lot) and model.s.jobs[row.ref].status in ["In transit","Delivered"]),"only shipped orders that hold the lot")
	check(adds_up(model,"lot",lot) and Recall.totals(rows).out==Recall.totals(rows).units,"everything shipped is still out")
	var second: int=arrived[1].ref

	# Telling early, with nothing checked yet, is allowed; it changes neither money nor standing.
	var before: Array=[model.s.cash,JSON.stringify(model.s.finance),JSON.stringify(model.s.business)]
	check(Recall.remedy_issue(model,"lot",lot,0)=="Tell the customer first.","no refund for a customer who knows nothing")
	check(Recall.decide(model,"lot",lot,0,true).is_empty(),"a customer can be told before anything is checked")
	check(Recall.stage(Recall.last_told(model,"lot",lot,0))=="unknown","and is told the cause is not known")
	check(Recall.decide(model,"lot",lot,second,false).is_empty() and Recall.last_told(model,"lot",lot,second).is_empty(),"another waits and is not told")
	check(not Recall.decide(model,"lot",lot,second,false).is_empty() and not Recall.decide(model,"lot",lot,0,true).is_empty(),"nothing is said twice without new facts")
	check(before==[model.s.cash,JSON.stringify(model.s.finance),JSON.stringify(model.s.business)],"messages cost nothing and move no standing")
	check(str(model.s.jobs[0].trace).contains("the cause is not known"),"the message is on the order's record")

	# A failed check is news: the first customer hears again and the waiting one can be told.
	model.record_lot_sample(lot,4,1,"One crack in four.")
	check(not Recall.same_facts(Recall.last_told(model,"lot",lot,0),Recall.facts(model,"lot",lot)),"the first message is now out of date")
	for ref in [0,second]: check(Recall.decide(model,"lot",lot,ref,true).is_empty() and Recall.stage(Recall.last_told(model,"lot",lot,ref))=="fault","order %d hears of the failed check" % ref)

	# Refund: the existing customer return, at the invoiced price.
	var worth: float=model.s.cash+model.s.finance.receivables
	var price: int=int(model.s.jobs[second].price)
	check(model.accept_customer_return(second).begins_with("Return accepted"),"the refund is the ordinary customer return")
	check(is_equal_approx(model.s.cash+model.s.finance.receivables,worth-price) and Recall.costs(model,"lot",lot).refunds==price*100,"it costs the invoiced price")
	check(Recall.row_for(model,"lot",lot,second).out==0 and adds_up(model,"lot",lot),"those units are returned")
	check(not Recall.remedy_issue(model,"lot",lot,second).is_empty(),"and cannot be replaced as well")

	# Replacement: a normal order at no charge that must be made and shipped.
	var made: Dictionary=Recall.replace(model,"lot",lot,0)
	check(made.has("order") and int(made.order.price)==0 and made.order.customer==model.s.jobs[0].customer and model.order_bill(made.order)==model.order_bill(model.s.jobs[0]),"the replacement is the same product, free: %s" % str(made))
	check(Recall.row_for(model,"lot",lot,0).pending and Recall.row_for(model,"lot",lot,0).out==2,"until it arrives the old units are still out")
	check(Recall.replace(model,"lot",lot,0).has("error") and model.accept_customer_return(0).contains("replaced"),"one order gets one remedy")
	var half=reload(model)
	check(Recall.rows(half,"lot",lot)==Recall.rows(model,"lot",lot) and half.s.supply.lots[lot].notices==model.s.supply.lots[lot].notices,"messages and units survive a save half way")
	var record: Dictionary=model.s.business.customer_delivery[made.order.customer].duplicate()
	for kind in Model.MATERIALS.size(): model.buy_material(kind)
	for shift in 3:
		while made.order.status!="Delivered" and not model.shift_ended(): model.tick()
		if made.order.status=="Delivered": break
		model.next_business_shift()
	check(made.order.status=="Delivered","the crew makes and ships it")
	check(Recall.row_for(model,"lot",lot,0).replaced==2 and Recall.row_for(model,"lot",lot,0).out==0 and adds_up(model,"lot",lot),"then the units count as replaced")
	check(int(model.s.business.customer_delivery[made.order.customer].delivered)==int(record.delivered)+1,"and it is a delivery on that customer's record")
	check(Recall.costs(model,"lot",lot).replacements>0 and Costs.rows(model).any(func(row): return row.text=="Order %02d replaced at no charge" and row.class=="external"),"its making is a cost of external failure")
	check(not made.order.material_lots.any(func(entry): return int(entry.id)==lot),"no held material went into it")
	var done=reload(model)
	check(Recall.rows(done,"lot",lot)==Recall.rows(model,"lot",lot) and Recall.costs(done,"lot",lot)==Recall.costs(model,"lot",lot),"the finished recall survives a save")

	# Saves: old ones have none of this; broken links and messages are refused.
	var old=reload(shipped_campaign())
	check(not old.s.supply.lots[lot].has("notices"),"a save without a recall loads")
	for damage in [func(s): s.supply.lots[lot].notices["0"][0].failures=9,func(s): s.supply.lots[lot].notices["999"]=s.supply.lots[lot].notices["0"],func(s): s.jobs[0].replaced_by=1,func(s): s.jobs[int(made.order.id)].erase("replaces")]:
		var bad=model.copy_model()
		damage.call(bad.s)
		check(not (bad.validate_state() and Save.check_state(bad.s)),"a damaged recall is refused")

	# A good lot: the wait ends without an alarm, and a customer told early hears it is safe.
	var good=shipped_campaign()
	good.set_material_lot_hold(lot,true)
	Recall.decide(good,"lot",lot,0,true)
	good.record_lot_sample(lot,5,0,"All within size.")
	check(Recall.stage(Recall.facts(good,"lot",lot))=="no_fault","checked, no fault, still held")
	good.set_material_lot_hold(lot,false)
	check(Recall.decide(good,"lot",lot,0,true).is_empty() and Recall.stage(Recall.last_told(good,"lot",lot,0))=="clear","the told customer hears the goods are safe")
	check(Recall.decide(good,"lot",lot,second,true).contains("nothing to tell"),"the other never needed a message")
	check(Recall.replace(good,"lot",lot,0).has("error"),"and nothing is replaced")

## Three of four products made from AX-1 have shipped and been billed when the supplier recall opens.
func supplier_recall() -> void:
	var model=Model.new()
	model.start_business(1)
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/revisioned-parts.json")).inventory_ledger
	check(Ledger.configure(model,Save.normalize(data)).is_empty(),"the site's ledger opens")
	var book: Dictionary=model.s[Ledger.KEY]
	make(book,0,4)
	check(not Ledger.ship(book,int(book.lots.back().id),3,"SHIP-1",100).has("error"),"three ship")
	var sold: int=int(book.lots.back().id)
	model.s.jobs[0].customer=Model.BID_CUSTOMERS[0].name
	check(model.invoice_shipment(0,"SHIP-1",3,3,"module@2").is_empty(),"and are billed")
	var price: int=int(model.s.jobs[0].price)
	model.s.minute=200
	check(Ledger.open_recall(book,"Axis Drives","AX-1","Cracked casting.","Mara","supplier",200).has("recall"),"the recall opens")
	var rows: Array=Recall.rows(model,"recall",0)
	check(rows.size()==1 and rows[0].units==3 and rows[0].order==0 and rows[0].customer==Model.BID_CUSTOMERS[0].name and rows[0].shipment=="SHIP-1","it names the shipment, order and customer: %s" % str(rows))
	check(Recall.decide(model,"recall",0,sold,true).is_empty() and Recall.stage(Recall.last_told(model,"recall",0,sold))=="unknown","the customer is told early")
	check(Recall.replace(model,"recall",0,sold).has("error"),"held products cannot be the replacement")

	# One unit comes back through the ordinary return; nothing recalled goes back on sale.
	var back: int=int(Ledger.customer_return(book,"SHIP-1","module@2",1,210,"returns").lot.id)
	Ledger.inspect_return(book,back,"Quality lead",210)
	var graded: Dictionary=Ledger.grade_return(book,back,1,0,0,"Quality lead",210)
	check(graded.saleable.state=="blocked" and Ledger.ship(book,int(graded.saleable.id),1,"SHIP-9",210).has("error"),"a good returned unit stays held")
	check(Recall.facts(model,"recall",0)=={"held":true,"checked":1,"failures":0},"but counts as checked without a fault")
	check(model.credit_shipment_return("SHIP-1","module@2",1)==price/3 and Recall.costs(model,"recall",0).refunds==price/3*100,"the credit is the unit's share of the invoice")

	# Two replacements from the unaffected supplier lot; they cannot be billed.
	make(book,1,2)
	var free: Dictionary=book.lots.back()
	book.items["module@2"].unit_value=400
	free.order=1
	check(Recall.replace(model,"recall",0,sold).has("error"),"stock held for another order is not sent as a replacement")
	free.erase("order")
	free.load="LOAD-9"
	check(Recall.replace(model,"recall",0,sold).has("error"),"nor is stock already packed in a load")
	free.erase("load")
	var sent: Dictionary=Recall.replace(model,"recall",0,sold)
	check(sent.has("lot") and int(sent.lot.quantity)==2 and Recall.costs(model,"recall",0).replacements==80000,"good stock replaces two: %s" % str(sent))
	var row: Dictionary=Recall.row_for(model,"recall",0,sold)
	check([row.units,row.returned,row.replaced,row.out]==[3,1,2,0] and adds_up(model,"recall",0),"3 shipped = 1 returned + 2 replaced + 0 out")
	check(model.uninvoiced_shipped(sent.lot.shipment,"module@2")==0,"the replacement shipment has nothing to bill")
	check(Ledger.customer_return(book,"SHIP-1","module@2",1,220,"returns").has("error"),"a replaced unit cannot be credited too")
	check(Ledger.reconcile(book).is_empty() and Ledger.recall_custody(book,book.recalls[0]).reconciled,"the ledger still reconciles")
	var other=reload(model)
	check(Recall.rows(other,"recall",0)==Recall.rows(model,"recall",0) and other.s[Ledger.KEY].recalls[0].notices==book.recalls[0].notices,"the recall and its messages survive a save")
	Ledger.open_recall(book,"Axis Drives","AX-2","Practice.","Mara","drill",230)
	check(Recall.rows(model,"recall",1).size()==1 and Recall.decide(model,"recall",1,int(sent.lot.id),true).contains("drill"),"a drill shows who has it and tells nobody")

func make(book: Dictionary, work_order: int, units: int) -> void:
	var kit: Dictionary=Ledger.reserve(book,"job-%d" % work_order,"drive@1",units,0)
	for entry in book.lots.duplicate():
		if int(entry.reservation)==int(kit.reservation.id): Ledger.move(book,int(entry.id),int(entry.quantity),"lineside",0)
	Ledger.advance(book,100)
	check(Ledger.issue(book,int(kit.reservation.id),work_order,100).is_empty(),"material issued")
	check(Ledger.complete(book,work_order,"module@2",units,100,"r","finished").has("lot"),"products made")

func press(node: Node, text: String) -> bool:
	if node is Button and node.text==text and not node.disabled:
		node.pressed.emit()
		return true
	return node.get_children().any(func(child): return press(child,text))

func screens() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	game.model=shipped_campaign()
	var lot: int=int(game.model.s.jobs[0].material_lots[0].id)
	game.report_dialogs.inspect_material_lot(lot,-1,-1)
	await process_frame
	check(not game.report_text.text.contains("CUSTOMERS WHO HAVE IT"),"a lot that is not held shows no recall")
	check(press(game.report_links,"Hold this lot"),"the lot page holds the lot")
	await process_frame
	check(game.report_text.text.contains("CUSTOMERS WHO HAVE IT") and game.report_text.text.contains("Not known yet: whether there is a fault"),"and shows who has it and what is not known")
	check(game.report_links.find_children("*","Button",true,false).any(func(link): return link.text=="Order 01: tell the customer now" and link.tooltip_text.contains("We do not know the cause yet")),"the button carries the message, for a window that folds the details")
	check(press(game.report_links,"Order 01: wait for more facts"),"waiting is a choice")
	await process_frame
	check(game.report_text.text.contains("Not told. Waiting for more facts since minute"),"and is shown")
	check(press(game.report_links,"Order 01: tell the customer now"),"telling is a choice")
	await process_frame
	check(game.report_text.text.contains("Told at minute") and game.report_text.text.contains("Please set the goods aside"),"the customer's message is shown with its advice")
	var refund: String="Order 01: take it back and refund %s" % L.money(int(game.model.s.jobs[0].price))
	check(press(game.report_links,refund),"then a refund is offered")
	await process_frame
	check(game.model.s.jobs[0].has("returned_at") and game.report_text.text.contains("returned 2 "),"and the units come back")
	for ref in range(1,game.model.s.jobs.size()):
		if not Recall.row_for(game.model,"lot",lot,ref).is_empty(): Recall.decide(game.model,"lot",lot,ref,true)
	TranslationServer.set_locale("es")
	game.report_dialogs.inspect_material_lot(lot,-1,-1)
	await process_frame
	var page: String=game.report_text.text
	check(page.contains("CLIENTES QUE YA LO TIENEN") and not page.contains("customer") and not page.contains("Told") and not page.contains("shipped"),"the page is in Spanish: "+page)
	for text in ["Order 01: Customer told that lot 1 is on hold and the cause is not known: set the goods aside.","Shipment SHIP-1: 2 replacement units sent at no charge.","Customer told that lot AX-1 failed 1 of 4 checks: stop using the goods."]:
		check(not L.dynamic(text).contains("ustomer") and not L.dynamic(text).contains("units"),"the event reads in Spanish: "+L.dynamic(text))
	TranslationServer.set_locale("en")
