extends "res://tests/test_case.gd"
## #1273 (ACC-3503): a support obligation recorded at delivery; repair, replace or credit on the return case;
## one shipped quantity is never credited through both return paths.
const Model=preload("res://game/sim/simulation.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const Returns=preload("res://game/sim/returns.gd")
const Fixture=preload("res://tests/packaging_tests.gd")
const L=preload("res://game/ui/localization.gd")

## A business with the fixture's outbound desk, five units of order O1 delivered on one shipment.
func delivered() -> Dictionary:
	var fixture=Fixture.make_model().model
	var model=Model.new()
	model.start_business(1,1)
	for key in [Packaging.KEY,LoadPlan.KEY]: model.s[key]=fixture.s[key].duplicate(true)
	var pk: Dictionary=model.s[Packaging.KEY]
	var plan: Dictionary=model.s[LoadPlan.KEY]
	LoadPlan.mark_ready(plan,"O1",5,0)
	var load_record: Dictionary=Packaging.pack(pk,"PK1","TOTE",[Packaging.content_line(Fixture.items(),"BRK",5,"O1",["LOT-A"],[])],1).load
	LoadPlan.stage(plan,pk,load_record.id,20)
	var shipment: Dictionary=LoadPlan.build(plan,pk,"DED",100,[load_record.id],30).shipment
	for step in [LoadPlan.start_loading(plan,pk,shipment.id,40),LoadPlan.finish_loading(plan,pk,shipment.id,60),
			LoadPlan.release(plan,pk,shipment.id,70),LoadPlan.deliver(plan,pk,shipment.id,150,"R. Ng")]:
		check(step.is_empty(),"shipping step: "+step)
	return {"model":model,"pk":pk,"plan":plan,"shipment":shipment}

func dispositioned(world: Dictionary, qty: int, action: String) -> Dictionary:
	var case: Dictionary=Returns.open_case(world.plan,world.pk,"damage",world.shipment.id,"O1",qty,200).case
	Returns.receive(world.plan,case.id,210,0,"us")
	Returns.inspect(world.plan,case.id,"damaged","Ana",220)
	check(Returns.disposition(world.plan,case.id,action,"Quality lead",230).is_empty(),"dispositioned "+action)
	return case

func run() -> void:
	obligation_and_options()
	no_double_credit()
	await desk()
	L.select_locale("en")
	if failures.is_empty(): print("PASS: after sales %d checks: ACC-3503" % checks)
	quit(0 if failures.is_empty() else 1)

func obligation_and_options() -> void:
	var world: Dictionary=delivered()
	var order: Dictionary=Packaging.find(world.plan.orders,"O1")
	check(order.get("support",{}).get("until",0)==150+Returns.SUPPORT_MINUTES,"obligation recorded at delivery: %s" % str(order.get("support")))
	var scrapped: Dictionary=dispositioned(world,1,"scrap")
	check(Returns.options(world.plan,scrapped.id,2.0)[0].reason!="","scrap cannot be repaired")
	check(Returns.resolve(world.plan,scrapped.id,"repair",240)!="","and is refused")
	var case: Dictionary=dispositioned(world,2,"rework")
	var options: Array=Returns.options(world.plan,case.id,2.0)
	check(options.map(func(o): return o.kind)==["repair","replacement","credit"],"three ways")
	check(options[0].minutes==24 and options[0].cost==48 and options[1].minutes==60 and options[2].cost==2*int(order.price),"cost and capacity: %s" % str(options))
	check(Returns.resolve(world.plan,case.id,"repair",240,60).is_empty(),"repair")
	check(Returns.resolve(world.plan,case.id,"credit",241)!="","a resolved case pays once")
	var summary: Dictionary=Returns.reconcile(world.plan,world.pk,case.id)
	check(summary.shipment==world.shipment.id and summary.replacement_order=="O1-"+case.id and summary.credit==0,"tied to the original shipment: %s" % str(summary))
	check(Returns.support_record(world.plan,case.customer)=={"met":1,"late":0},"the promise was kept")
	check(world.model.validate_state(),"valid: %s" % world.model.state_problem())
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(world.model.s)))
	check(preload("res://game/sim/save_validation.gd").check_state(saved),"survives a save")

## A floor order handed to the desk exists twice: as the job (floor refund) and as the desk order (credit note).
func no_double_credit() -> void:
	var world: Dictionary=delivered()
	var model=world.model
	var job: Dictionary=model.s.jobs[0]
	job.outbound_order="O1"
	model.deliver_order(job)
	dispositioned(world,1,"scrap")
	var cash: float=model.s.cash
	var refusal: String=model.accept_customer_return(job.id)
	check(refusal.contains("outbound desk") and not job.has("returned_at") and model.s.cash==cash,"desk first: the floor refund is refused: "+refusal)
	L.select_locale("es")
	check(L.untranslated_parts(refusal).is_empty(),"Spanish refusal")
	L.select_locale("en")
	world=delivered()
	model=world.model
	job=model.s.jobs[0]
	job.outbound_order="O1"
	model.deliver_order(job)
	check(model.accept_customer_return(job.id).begins_with("Return accepted"),"floor first")
	var opened: Dictionary=Returns.open_case(world.plan,world.pk,"damage",world.shipment.id,"O1",1,200)
	check(opened.get("error","").contains("refunded on the floor"),"and the desk opens no case: %s" % str(opened))

## The desk offers each step of a case as a link, down to repair, replace and credit with their cost.
func desk() -> void:
	L.select_locale("en")
	var world: Dictionary=delivered()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	await process_frame
	for key in [Packaging.KEY,LoadPlan.KEY]: game.model.s[key]=world.model.s[key]
	game.model.s.minute=200
	var freight=game.freight_surface
	freight.open_desk()
	await process_frame
	check(links(game).any(func(text): return text.begins_with("Customer reports a fault")),"a delivered shipment can be called in: %s" % str(links(game)))
	freight.open_return("damage",world.shipment.id,"O1",2)
	freight.receive_return("RMA-0001",0,"us")
	freight.inspect_return("RMA-0001","damaged","Quality lead")
	freight.disposition("RMA-0001","rework","Quality lead")
	freight.open_desk()
	await process_frame
	check(["RMA-0001: repair","RMA-0001: replacement","RMA-0001: credit"].all(func(text): return text in links(game)),"three ways offered: %s" % str(links(game)))
	check(game.report_text.text.contains("min of labour"),"cost and capacity shown")
	var cash: float=game.model.s.cash
	freight.resolve("RMA-0001","repair",60)
	check(game.model.s.cash<cash,"the repair is paid for")

func links(game) -> Array:
	return game.find_children("*","Button",true,false).map(func(b): return b.text)
