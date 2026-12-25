extends "res://tests/test_case.gd"
## G-065, chapter 2: electrical orders are wired instead of cut, only a person trained in both Electrical and Inspection
## tests a finished cabinet with the power on, and a campaign started before this keeps its old steps to the end.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const Progress=preload("res://game/ui/campaign_progress_ui.gd")
const OrderPath=preload("res://game/ui/order_path.gd")
const SectorArt=preload("res://game/render/sector_art.gd")
const L=preload("res://game/ui/localization.gd")
var game: Node

func run() -> void:
	routes()
	old_campaigns()
	before_it_opens()
	who_may_test()
	training_order()
	await the_screens()
	if failures.is_empty(): print("PASS: wiring chapter %d checks: electrical orders are wired, the live test needs both skills, and older campaigns keep their steps." % checks)
	quit(0 if failures.is_empty() else 1)

## A working shop whose electrical chapter is open, with a wiring bench.
func opened(old: bool=false) -> Model:
	var model=Model.new()
	model.start_business(1,1,true)
	if old: model.s.business.chapters.erase("steps")
	model.s.cash=20000.0
	model.s.business.sector=1
	model.s.business.chapters.current.kind="electrical"
	model.s.supply.stock[1]=40
	if not old: check(model.place(Model.ELECTRICAL,Vector2i(4,6)).begins_with("Layout updated"),"the wiring bench can be placed")
	return model

func order(model: Model) -> Dictionary:
	var job: Dictionary=model.new_order(model.s.jobs.size(),0)
	job.merge({"name":"Test cabinet","sector":1,"units":2,"due":model.s.minute+230},true)
	model.configure_product(job)
	return job

func routes() -> void:
	check(Catalog.route_for(1,0,false,2)==[1,7,2],"an electrical order is assembled, wired and inspected")
	check(Catalog.route_for(0,0,false,2)==[0,1,2] and Catalog.route_for(2,0,false,2)==Catalog.route_for(2,0),"the other chapters keep their steps")
	for module in Catalog.MODULES.size():
		if not Catalog.compatible(1,module,2): continue
		var made: Array=Catalog.route_for(1,module,false,2)
		check(made.back()==2 and made[made.size()-2]==7 and made.count(7)==1,"%s is wired once, right before Inspection: %s" % [Catalog.MODULES[module].name,made])
	var twin: Array=Catalog.route_for(1,4,false,2)
	check(twin.slice(0,5)==Catalog.route_for(1,4).slice(0,5),"subassemblies keep the steps their own counting relies on")
	check(not Catalog.compatible(1,3,2) and not Catalog.compatible(1,9,2) and Catalog.compatible(1,3) and Catalog.compatible(1,9),"two modules would be the plain product under another name")

func old_campaigns() -> void:
	check(Catalog.unit_price(opened().s,1)-Catalog.unit_price(opened(true).s,1)==Catalog.WIRING_PAY and Catalog.unit_price(opened().s,0)==Catalog.unit_price(opened(true).s,0),"a wired and tested cabinet pays more; an old campaign keeps its price")
	var fresh=Model.new()
	fresh.start_business(0,1,true)
	check(fresh.s.business.chapters.steps>=2 and Save.check_state(fresh.s),"a new campaign has the wiring chapter")
	check(Save.check_state(JSON.parse_string(JSON.stringify(fresh.s))),"and keeps it through a save")
	fresh.s.business.chapters.steps=1
	check(not Save.check_state(fresh.s),"an unknown number of steps is not a save of this game")
	var old: Model=opened(true)
	check(old.product_route(1,0,false)==[0,1,2],"an older campaign keeps cutting electrical orders")
	check(Model.ELECTRICAL not in old.workplace_stages() and old.training_gaps(old.s.workers[0])==old.workplace_stages().filter(func(kind): return kind not in old.s.workers[0].skills),"and asks for no new skill")
	check(Progress.wiring_bench(old)==-1 and Save.check_state(old.s),"nor shows the new bench area")

func before_it_opens() -> void:
	var model=Model.new()
	model.start_business(1,1,true)
	model.s.business.check_commissioning=true
	var texts: Array=model.commissioning_readiness().map(func(entry): return entry.evidence)
	check(texts.any(func(text): return text.begins_with("Electrical equipment")) and texts.any(func(text): return text.begins_with("Live test")),"the wiring needs are named before the money is spent: %s" % [texts])
	check(Model.ELECTRICAL not in model.workplace_stages(),"nobody trains for wiring before the expansion is funded")
	model.s.cash=20000.0
	model.s.business.trust=2
	check(model.fund_expansion().begins_with("Expansion funded"),"funding")
	check(Model.ELECTRICAL in model.workplace_stages(),"then the crew can learn it")
	var live=func(): return model.commissioning_readiness().filter(func(entry): return entry.has("crew"))[0]
	check(not live.call().ready,"nobody is ready for the live test yet")
	model.s.workers[2].skills=[1,2,7]
	check(live.call().ready,"one person with both skills is enough")
	model.s.workers[2].departed=1
	check(not live.call().ready,"somebody who has left does not count")
	model.s.workers[2].erase("departed")
	var crew=func(): return model.commissioning_readiness().filter(func(entry): return entry.evidence.begins_with("Electrical crew"))[0]
	check(not crew.call().ready and crew.call().evidence=="Electrical crew: 1 of 2 qualified","one person cannot wire and test every cabinet: "+crew.call().evidence)
	model.s.workers[0].skills=[0,7]
	check(crew.call().ready,"two can")
	model.s.workers[0].departed=1
	check(not crew.call().ready,"somebody who has left is not on the crew")
	model.s.workers[0].erase("departed")
	model.s.business.sector=1
	check(not model.commissioning_readiness().any(func(entry): return entry.evidence.begins_with("Electrical ")),"the industrial chapter does not wait for the wiring bench")

func who_may_test() -> void:
	var model: Model=opened()
	model.s.jobs=model.s.jobs.slice(0,2)
	var job: Dictionary=order(model)
	model.s.jobs.append(job)
	check(job.route==[1,7,2],"the order carries the new route: %s" % [job.route])
	var wiring: Dictionary=job.duplicate(true)
	wiring.stage=Model.ELECTRICAL
	var elsewhere: Dictionary=wiring.duplicate(true)
	elsewhere.sector=0
	check(model.processing_time(elsewhere)-model.processing_time(wiring)==Model.DURATIONS[Model.ELECTRICAL]-Model.Catalog.WIRING_MINUTES,"a cabinet is wired faster than a general Electrical job")
	for worker in model.s.workers: worker.skills=[0,1,2]
	model.s.workers[0].skills=[0,1,7]
	for minute in 150: model.tick()
	check(job.status=="Waiting" and int(job.stage)==2,"without a trained tester the finished cabinet waits: %s at %s" % [job.status,job.stage])
	check(model.reason(job).begins_with("Waiting for a live test"),"and the order says why: "+model.reason(job))
	model.s.workers[1].skills=[1,2,7]
	for minute in 40:
		model.tick()
		for index in model.s.workers.size():
			if int(model.s.workers[index].job)==int(job.id) and int(job.stage)==2: check(index==1,"only the trained person tests it")
	check(int(job.route_index)==3 or job.status in ["Ready to dispatch","In transit","Delivered"],"with one the cabinet leaves: %s" % job.status)
	check(Save.check_state(model.s),"the shop saves")

func training_order() -> void:
	var model: Model=opened()
	model.s.workers[0].skills=[0]
	model.s.workers[1].skills=[0,1]
	model.s.workers[2].skills=[1,2]
	check(model.training_gaps(model.s.workers[2])[0]==7,"an inspector learns wiring first while nobody can do the live test")
	check(model.compare_development(2).process=="Electrical","the course card names the same step")
	model.s.workers[2].skills=[1,2,7]
	check(model.training_gaps(model.s.workers[1])[0]==7,"then a second person learns wiring")
	model.s.workers[0].skills=[0,7]
	check(model.training_gaps(model.s.workers[1])==[2,7],"afterwards the order is the usual one")

func the_screens() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(1440,900)
	await process_frame
	game.model=opened()
	game.refresh()
	Progress.show_brief(game)
	await process_frame
	check(game.report_text.text.contains("NEW IN THIS CHAPTER") and game.report_text.text.contains("no safety professional has reviewed it"),"the brief explains the new step and says who has not reviewed it")
	var link: Array=game.report_links.get_children().filter(func(node): return node is Button and node.text=="Show me the wiring bench")
	check(link.size()==1,"and leads to the bench")
	if link.size()==1:
		link[0].pressed.emit()
		await process_frame
		check(not game.report_panel.visible and game.selected_station==Progress.wiring_bench(game.model),"the bench is selected on the floor")
	var bench: Dictionary=game.model.s.stations[Progress.wiring_bench(game.model)]
	check(SectorArt.wiring_area(game.model,bench) and SectorArt.has_topper(game.model,bench),"the bench has its own floor and lamp")
	check(not SectorArt.wiring_area(game.model,game.model.s.stations[0]),"the other machines do not")
	game.model.s.business.sector=0
	check(not SectorArt.wiring_area(game.model,bench),"nor does the bench before the chapter opens")
	game.model.s.business.sector=1
	var text: String=OrderPath.text(game.model,order(game.model))
	check(text.contains("connects the wires") and text.contains("tests it with the power on") and not text.contains("cuts the sheet"),"the order's story names the new steps: "+text)
	TranslationServer.set_locale("es")
	for line in ["Qualify someone for Electrical.","Provide a working Electrical station out of maintenance, commissioning and stop-work.","Live test: 0 trained in both Electrical and Inspection","Electrical crew: 1 of 2 qualified","Qualify 2 people for Electrical: one alone cannot wire and test every cabinet.","Waiting for a live test: nobody is trained in both Electrical and Inspection."]:
		check(L.dynamic(line)!=line and not L.dynamic(line).contains("Electrical"),"Spanish: "+L.dynamic(line))
	TranslationServer.set_locale("en")
	game.queue_free()
	await process_frame
