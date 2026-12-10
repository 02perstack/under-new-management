extends "res://tests/test_case.gd"
## #18 #22 #24 #25 #26 #127: storage rules, one operator across handling fleets, engineering change readiness,
## supplier recall custody and the environmental trade-off, on the shipped floors (ACC-1160 to ACC-1165).

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const Routes=preload("res://game/sim/route_model.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const EnvRollup=preload("res://game/sim/environment_rollup.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Books=preload("res://game/sim/ledger.gd")

func run() -> void:
	storage_rules()
	one_operator()
	engineering_change()
	recall()
	environment()
	await screens()
	if failures.is_empty():
		print("PASS: plant gaps %d checks: storage rules, shared operator, change readiness, recall custody, environment trade-off and their screens." % checks)
	quit(1 if not failures.is_empty() else 0)

func shipped(file: String):
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+file))
	check(parsed is Object or not parsed.has("error"),"%s parses: %s" % [file,str(parsed.get("error","")) if parsed is Dictionary else ""])
	return parsed.model if parsed is Dictionary else parsed

func reload(model):
	var other=Model.new()
	other.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(other.validate_state() and Save.check_state(other.s),"the save reloads")
	return other

func storage_rules() -> void:
	var model=shipped("revisioned-parts.json")
	var book: Dictionary=model.s[Ledger.KEY]
	check(Ledger.zone_used(book,"stores")==42,"the stores count what both bays hold")
	var drives: int=int(book.lots[0].id)
	check(str(Ledger.move(book,drives,2,"harness-bay",0).get("error","")).contains("does not take"),"the harness bay refuses drives")
	check(Ledger.free_space(book,"harness-bay")==18 and Ledger.free_space(book,"drive-bay")==10,"each bay has its own hard limit")
	Ledger.zone(book,"stores").capacity=44
	check(Ledger.free_space(book,"harness-bay")==2,"the location above caps the bay")
	check(str(Ledger.cycle_count(book,"harness-bay","harness@1",15,0).get("error","")).contains("cannot hold"),"a count gain cannot overfill the stores")
	check(str(Ledger.cycle_count(book,"harness-bay","drive@1",1,0).get("error","")).contains("cannot hold"),"a count cannot put drives in the harness bay")
	check(Ledger.assign_zone(book,"drive-bay",["harness@1"]).contains("still holds"),"a rule that would strand stock is refused")
	check(Ledger.assign_zone(book,"lineside",["drive@1"]).is_empty() and Ledger.reconcile(book).is_empty(),"the player assigns what lineside takes")
	var ghost=model.copy_model()
	for other in [reload(model),ghost]:
		var copy: Dictionary=other.s[Ledger.KEY]
		check(Ledger.zone(copy,"lineside").items==["drive@1"] and Ledger.zone(copy,"drive-bay").parent=="stores" and Ledger.zone_used(copy,"drive-bay")==30,"rules and stock stay in their zones through save and Ghost")
	Ledger.zone(book,"stores").parent="drive-bay"
	check(not Ledger.ledger_issue(book).is_empty(),"a location loop is rejected")

func one_operator() -> void:
	var model=Model.new()
	check(Vehicles.configure(model,{"units":[{"type":"h01","cell":[3,5]}]}).is_empty(),"a floor fleet")
	var worker: Dictionary=model.s.workers[0]
	var unit: Dictionary=model.s.fleet.units[0]
	for other in model.s.workers.slice(1): other.task="Away"
	for domain in ["Dock duty","Equipment duty"]:
		worker.task=domain
		check(not Vehicles.find_operator(model,unit),"an operator on %s cannot also take a floor truck" % domain)
	worker.task="Available"
	check(Vehicles.find_operator(model,unit) and not model.available_for_assignment(worker,0),"a floor truck operator cannot be taken by outbound equipment")

func engineering_change() -> void:
	var model=shipped("revisioned-parts.json")
	var definition: Dictionary=model.s[Routes.KEY]
	var people: Array=[["assembly","inspection"]]
	var old: Dictionary=Routes.release_work_order(definition,"module",4)
	check(int(old.get("revision",0))==1,"an order releases on revision 1")
	check(Routes.change_default(definition,"module",2,10).is_empty(),"the process changes to revision 2")
	var before: int=definition.work_orders.size()
	for case_row in [[[],{"drive":18,"harness":6},"skills"],[people,{"drive":17,"harness":6},"materials"]]:
		var refused: Dictionary=Routes.release_work_order(definition,"module",6,-1,case_row[0],20,case_row[1])
		check(refused.has("error") and not refused.readiness[case_row[2]].is_empty() and definition.work_orders.size()==before,"not released while %s are missing" % case_row[2])
	definition.machines[1].available=false
	check(not Routes.release_work_order(definition,"module",6,-1,people,20,{"drive":18,"harness":6}).readiness.tooling.is_empty(),"not released without tooling")
	definition.machines[1].available=true
	var made: Dictionary=Routes.release_work_order(definition,"module",6,-1,people,30,{"drive":18,"harness":6})
	var change: Dictionary=definition.changes[0]
	check(int(made.get("revision",0))==2 and int(change.released)==30 and int(change.review_due)==250,"released once ready, with a dated review")
	check(int(old.revision)==1 and int(old.definition.item.bom[0].qty)==2,"the old order stays traceable to revision 1")
	check(not Routes.release_work_order(definition,"module",1).has("error"),"a released revision needs no second commissioning")
	check(Routes.review_change(definition,0,"Quality lead","Early.",100).contains("due at minute 250"),"the review waits for its date")
	check(Routes.review_change(definition,0,"Quality lead","Cycle 9m against 12m; one more drive each.",250).is_empty(),"the review is recorded")
	check(reload(model).s[Routes.KEY].changes[0].review.by=="Quality lead","the change survives a save")

## WIM-RECALL-REF-002: lot X 100 components (30 raw, 20 in process, 50 in 25 assemblies, 20 shipped), control Y 50.
func recall() -> void:
	var book: Dictionary=Ledger.empty_ledger()
	book.items={"part@1":{"unit":"ea","suppliers":[{"id":"Acme","lead_minutes":1,"unit_cost":2,"approved":true}]},"kit@1":{"unit":"ea"}}
	for row in [["store","raw",200],["line","lineside",200],["fg","finished",100],["ret","returns",100],["qa","quarantine",100]]:
		book.zones.append({"id":row[0],"kind":row[1],"capacity":row[2],"cell":[1,1]})
	for row in [["X",100],["Y",50]]:
		Ledger.new_lot(book,{"item":"part@1","quantity":row[1],"state":"available","zone":"store","supplier":"Acme","supplier_lot":row[0],"origin":"opening"})
		Ledger.sources(book,"part@1").opening+=row[1]
	for work in [[0,50],[1,20]]:
		var kit: Dictionary=Ledger.reserve(book,"job-%d" % work[0],"part@1",work[1],0)
		for entry in book.lots.duplicate():
			if int(entry.reservation)==int(kit.reservation.id): Ledger.move(book,int(entry.id),int(entry.quantity),"line",0)
		Ledger.advance(book,100)
		check(Ledger.issue(book,int(kit.reservation.id),work[0],100).is_empty(),"material issued")
	var made: Dictionary=Ledger.complete(book,0,"kit@1",25,100,"r","fg")
	var shipped_lot: Dictionary=Ledger.ship(book,int(made.lot.id),20,"S1",100)
	Ledger.customer_return(book,"S1","kit@1",3,110,"ret")
	var opened: Dictionary=Ledger.open_recall(book,"Acme","X","Cracked casting.","Mara","supplier",120)
	check(opened.has("recall"),"the supplier failure opens a recall")
	var where: Dictionary=Ledger.recall_custody(book,opened.recall)
	check([roundi(where.stock),roundi(where.wip),roundi(where.products),roundi(where.returned),roundi(where.external)]==[30,20,10,6,34],"custody in component units: %s" % str(where))
	check(where.reconciled and roundi(where.total)==100 and int(where.unaffected)==50,"100 affected and 50 unaffected reconcile")
	check(Ledger.reconcile(book).is_empty(),"the ledger still reconciles")
	var left: Dictionary=book.lots.filter(func(entry): return int(entry.id)==int(made.lot.id))[0]
	check(Ledger.ship(book,int(left.id),1,"S2",130).has("error"),"held products cannot ship")
	check(Ledger.complete(book,1,"kit@1",10,130,"r","fg").has("error"),"recalled work in process cannot finish")
	check(Ledger.add_order(book,{"supplier":"Acme","item":"part@1","ordered":5,"unit_cost":2,"window":[0,500]}).has("error"),"the disqualified supplier is refused at order creation")
	check(Ledger.requalify(book,0,"Mara","",140).contains("evidence"),"requalification needs evidence")
	check(Ledger.requalify(book,0,"Mara","Audit and first article passed.",140).is_empty(),"requalified with evidence")
	check(Ledger.add_order(book,{"supplier":"Acme","item":"part@1","ordered":5,"unit_cost":2,"window":[0,500]}).has("order"),"and can be ordered from again")
	check(Ledger.ledger_issue(Save.normalize(JSON.parse_string(JSON.stringify(book)))).is_empty(),"the recall survives a save: "+Ledger.ledger_issue(Save.normalize(JSON.parse_string(JSON.stringify(book)))))
	var drill: Dictionary=Ledger.open_recall(book,"Acme","Y","Scripted drill.","Mara","drill",150)
	check(drill.has("recall") and book.items["part@1"].suppliers[0].approved,"a scripted drill keeps the supplier qualified")
	# A rejection at inspection of a lot already in production starts the recall by itself.
	var model=shipped("revisioned-parts.json")
	var live: Dictionary=model.s[Ledger.KEY]
	var kit: Dictionary=Ledger.reserve(live,"job","drive@1",4,0)
	for entry in live.lots.duplicate():
		if int(entry.reservation)==int(kit.reservation.id): Ledger.move(live,int(entry.id),int(entry.quantity),"lineside",0)
	Ledger.advance(live,100)
	Ledger.issue(live,int(kit.reservation.id),0,100)
	var held: Dictionary=Ledger.hold(live,0,3,"Suspect threads.",100)
	var result: Dictionary=Ledger.disposition(live,int(held.lot.id),0,3,100)
	check(result.has("recall") and result.recall.trigger=="supplier" and result.recall.supplier_lot=="AX-1","inspection failure triggers the recall")
	check(Ledger.on_hand(live,"drive@1",100)==6,"only the unaffected lot stays usable")

func environment() -> void:
	var model=shipped("showcase-small-fabrication.json")
	var plan=model.copy_model()
	var result: Dictionary=EnvRollup.compare(model,plan,60)
	check(result.current.ran==60 and result.current.energy_kwh>0.0,"the hour runs and the working machines use energy: %s" % str(result.current))
	check(is_equal_approx(result.current.energy_kwh,result.option.energy_kwh) and is_equal_approx(result.current.carbon_kg,result.current.energy_kwh*0.5),"same floor, same energy, at the stated factor")
	check(EnvRollup.totals(model).minutes==0,"comparing changes nothing on the live floor")
	var two=Model.new()
	for row in [["hq",40.0,100],["canal",30.0,250]]:
		two.s.sites={"current":row[0]}
		EnvRollup.record(two,row[1]*60.0)
		check(Books.move(two,row[2]/100.0,"materials","raw_inventory","scrap").is_empty(),"scrap written off at %s" % row[0])
	var all: Dictionary=EnvRollup.totals(two)
	var sum_kwh: float=0.0
	var sum_scrap: int=0
	for site in EnvRollup.sites(two):
		sum_kwh+=EnvRollup.totals(two,-1,site).energy_kwh
		sum_scrap+=EnvRollup.totals(two,-1,site).scrap_cents
	check(is_equal_approx(all.energy_kwh,70.0) and is_equal_approx(all.carbon_kg,35.0) and is_equal_approx(sum_kwh,all.energy_kwh) and sum_scrap==350 and all.scrap_cents==350,"two sites add up to the total: %s" % str(all))
	check(EnvRollup.valid_state(JSON.parse_string(JSON.stringify(two.s))) and EnvRollup.valid_state({"environment":{"quarters":[{"quarter":0,"minutes":1,"wh60":5}]}}),"site rows and old rows both validate")

func screens() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle(3)
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/revisioned-parts.json")).is_empty(),"Revisioned Parts starts")
	await settle(2)
	game.inventory_surface.open_ledger()
	await settle(2)
	check(press(game,"Recall drill on lot AX-1"),"the stock terminal offers a recall drill")
	await settle(2)
	check(game.report_text.text.contains("SUPPLIER RECALLS") and game.report_text.text.contains("24 of 24 received units accounted for"),"the recall shows reason, owner and reconciled units")
	check(press(game,"Set what lineside takes…"),"zones offer a material rule")
	await settle(1)
	game.production_surface.set_default("module",2)
	game.production_surface.open(-1)
	await settle(2)
	check(game.report_text.text.contains("ENGINEERING CHANGES"),"the routing page lists the change")
	game.operations_desk.show_environment()
	await settle(2)
	check(game.report_text.text.contains("assumed teaching factor"),"the environment page labels its assumptions")
	game.queue_free()

func press(node: Node, text: String) -> bool:
	if node is Button and node.text==text and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if press(child,text): return true
	return false

func settle(frames: int) -> void:
	for frame in frames: await process_frame
