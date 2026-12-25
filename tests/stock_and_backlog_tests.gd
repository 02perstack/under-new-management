extends "res://tests/test_case.gd"
## G-099 to G-107: what the next shift lacks is said once and before it starts, a floor without material stops the clock,
## a late order can be moved in time, and a finished shift can be run through.
const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const L=preload("res://game/ui/localization.gd")
var game: Node

func run() -> void:
	L.install()
	L.select_locale("en")
	later_dates()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(1440,900)
	await process_frame
	await evening()
	await starving()
	await nothing_left()
	await dear_machine()
	if failures.is_empty(): print("PASS: stock and backlog %d checks" % checks)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func press(prefix: String) -> bool:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text.begins_with(prefix):
			node.pressed.emit()
			return true
	return false

func dialog(named: String) -> ConfirmationDialog:
	for node in game.get_children():
		if node is ConfirmationDialog and str(node.name).begins_with(named) and not node.is_queued_for_deletion(): return node
	return null

## G-103.
func later_dates() -> void:
	var model=Model.new()
	model.start_business(1,1,true)
	var protected: int=int(model.s.business.chapters.current.first_order)
	check(model.ask_later_date(protected).contains("chapter depends"),"the chapter's order keeps its date")
	check(model.ask_later_date(protected+3).contains("no date to move"),"an order without a named customer has nobody to ask")
	model.s.business.booked_bid=Model.BID_CUSTOMERS[0].duplicate()
	model.release_booked_bid()
	var job: Dictionary=model.s.jobs.back()
	var id: int=int(job.id)
	job.due=model.shift_limit()+5000
	check(model.ask_later_date(id).contains("expected on time"),"an order that will be on time needs no new date")
	job.due=model.s.minute+1
	var price: int=job.price
	var said: String=model.ask_later_date(id)
	check(said.contains("accepts a later date") and int(job.due)>model.s.minute+1 and int(job.price)<price and job.renegotiated,"the customer accepts, for less: "+said)
	check(L.spanish_entry("%s accepts a later date for order %02d, for %s less.")!="","the answer has Spanish")
	var kept: Array=[job.due,job.price]
	check(model.ask_later_date(id).contains("once") and [job.due,job.price]==kept,"once only")
	check(Save.check_state(JSON.parse_string(JSON.stringify(model.s))),"a moved date is kept in a save")
	job.erase("renegotiated")
	job.due=model.s.minute
	check(model.ask_later_date(id).contains("has passed") and int(job.due)==model.s.minute,"a broken promise stays broken")

func evening() -> void:
	game.shell.launch(1,false)
	await process_frame
	var model=game.model
	model.s.minute=model.shift_limit()
	model.s.supply.stock=[0,0,0]
	model.s.supply.incoming=[]
	model.s.supply.spares=0
	for station in model.s.stations: station.wear=0
	var first: Dictionary=model.s.stations[0]
	for extra in 3: model.s.stations.append(first.duplicate(true))
	for station in model.s.stations: station.broken=model.station_name(station)==model.station_name(first)
	var same: int=model.s.stations.filter(func(station): return station.broken).size()
	var lines: Array=Insights.shortages(model).lines.filter(func(line): return line.contains("no spare part"))
	check(lines.size()==1 and lines[0].begins_with("%d × " % same),"G-099 many machines of one sort are one line: %s" % [lines])
	model.s.supply.spares=same
	model.s.supply.stock=[999,999,999]
	game.hud_panels.open_inventory()
	check(game.inventory_text.text.begins_with("The next shift has what it needs") and game.inventory_stock.text.contains("Still broken: "),"G-099 a machine that waits for Repair is named: "+game.inventory_stock.text)
	check(game.supplier_label(Model.SUPPLIERS[1]).contains("when the next shift opens") and game.supplier_label(Model.SUPPLIERS[1]).contains("25% dearer"),"G-101 the price of speed, and that it buys nothing overnight: "+game.supplier_label(Model.SUPPLIERS[1]))
	model.s.stations=model.s.stations.slice(0,model.s.stations.size()-3)
	for station in model.s.stations: station.broken=false
	# G-102: starting with nothing asks first.
	model.s.supply.stock=[0,0,0]
	game.ghost=null
	game.show_report()
	await process_frame
	var shift: int=model.s.business.shift
	check(press("Continue to next shift"),"continue is there")
	var asked: ConfirmationDialog=dialog("StartWithoutStock")
	check(asked!=null and int(game.model.s.business.shift)==shift,"the shift does not start without an answer")
	if asked!=null:
		asked.get_cancel_button().pressed.emit()
		check(not asked.visible,"the question is gone before the shift opens a window of its own")
		await process_frame
	check(int(game.model.s.business.shift)==shift+1,"start anyway starts it")

## G-102: with no material and none ordered the clock stops, once.
func starving() -> void:
	var model=game.model
	model.s.supply.stock=[0,0,0]
	model.s.supply.incoming=[]
	for worker in model.s.workers: check(int(worker.job)<0,"nobody has work")
	check(game.starved_of()!="","the floor starves")
	game.running=true
	for frame in 40:
		if game.running: game._process(0.31)
	check(not game.running and game.status.text.contains("no order can start without"),"the clock stops and says why: "+game.status.text)
	model.s.cash=99999
	for kind in 3: model.buy_material(kind)
	check(game.starved_of()=="","a delivery on its way is no reason to stop")

## G-107.
func nothing_left() -> void:
	var model=game.model
	check(dialog("NothingLeft")==null,"no offer while orders are open")
	for job in model.s.jobs: job.status="Delivered"
	model.s.completed=3
	game.offer_the_end()
	var offer: ConfirmationDialog=dialog("NothingLeft")
	check(offer!=null,"the rest of the shift is offered")
	game.offer_the_end()
	check(game.get_children().filter(func(node): return str(node.name).begins_with("NothingLeft")).size()==1,"once a shift")
	if offer!=null:
		game.running=false
		offer.confirmed.emit()
		check(game.running and game.speed==int(game.speed_picker.get_item_id(game.speed_picker.item_count-1)),"it runs on at the fastest clock")
	game.running=false
	await process_frame
	game.idle_offered_shift=-1
	game.offer_the_end()
	check(dialog("NothingLeft")!=null,"the offer is open")
	model.s.minute=model.shift_limit()
	game.refresh()
	check(dialog("NothingLeft")==null,"an unanswered offer goes when the shift ends, so the report can be used")
	await process_frame

## G-105.
func dear_machine() -> void:
	game.shell.launch(0,false)
	await process_frame
	game.open_build_catalogue()
	await process_frame
	var book=game.build_catalogue
	game.model.s.stations=[]
	var needed: int=book.rest_of_line(2)
	check(needed==int(Model.PRICES[0])+int(Model.PRICES[1]),"the rest of the line is priced: %d" % needed)
	game.model.s.cash=needed+100
	var at: int=-1
	for index in book.entries.size():
		if book.entries[index].has("machine") and book.entries[index].has("template"):
			at=index
			break
	check(at>=0,"the book has a machine")
	var spec: Array=book.Templates.all_process()[book.entries[at].template]
	game.model.s.cash=book.install_cost(spec)+book.rest_of_line(int(spec[1]))-1
	book.selected=at
	book.show()
	book.place_selected()
	check(book.visible and book.feedback.text.contains("Press again to buy it anyway"),"the first press warns: "+book.feedback.text)
	book.place_selected()
	check(not book.visible,"the second press buys")
