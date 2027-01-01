extends "res://tests/test_case.gd"
## A breakdown gives a sign first and more than one part can be on its way (G-092), a part costs less than a new machine (G-093),
## the announced stop is news and not an alarm (G-095), the evening warning knows booked work and every machine (G-096), and the
## screens say what a part costs, when it comes and that it is coming (G-097, G-098).
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Model=preload("res://game/sim/simulation.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const Operations=preload("res://game/ui/operations_ui.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	parts()
	signs()
	evening()
	dead_machines()
	await screens()
	for text in ["Order spare part · %s · %s","%s supplier · materials in %s","A spare part is on its way. It arrives at %s.","A spare part is on its way. It is here when the next shift opens."]: check(L.spanish_entry(text)!="","no Spanish for: "+text)
	if failures.is_empty(): print("PASS: breakdown choices %d checks: a sign first, parts for every broken machine, honest warnings" % checks)
	quit(int(not failures.is_empty()))

func shop():
	var model=Model.new()
	model.start_business(1,1,true)
	return model

func parts() -> void:
	check(Model.SPARE_COST*3<=Model.PRICES.min()*2,"a part costs at most two thirds of the cheapest new machine")
	var model=shop()
	set_cash(model,5000)
	for index in 2: model.s.stations[index].broken=true
	check(model.buy_spare().begins_with("Spare part ordered") and model.buy_spare().begins_with("Spare part ordered"),"two broken machines can each have a part ordered")
	check(model.buy_spare()=="A spare part is already on order." and model.spares_coming()==2 and int(model.s.cash)==5000-2*Model.SPARE_COST,"a third part is not ordered by mistake")
	check(model.validate_state(),"two parts on their way are a valid save")
	var damaged=model.copy_model()
	damaged.s.supply.spare_later=["soon"]
	check(not SaveValidation.check_state(damaged.s),"a damaged delivery list is refused")
	for minute in Model.SUPPLY_LEAD+1: model.tick()
	check(int(model.s.supply.get("spares",0))==2 and model.spares_coming()==0 and not model.s.supply.has("spare_later"),"both parts arrive: %d" % int(model.s.supply.get("spares",0)))
	var night=shop()
	set_cash(night,5000)
	night.tick()
	for index in 2: night.s.stations[index].broken=true
	for n in 2: night.buy_spare()
	night.travel_overnight()
	night.receive_overnight()
	check(int(night.s.supply.get("spares",0))==2,"parts ordered in the evening are both there in the morning")

func signs() -> void:
	var model=shop()
	var said:=func() -> int: return model.s.events.filter(func(line): return str(line).contains("is worn: it works slower now")).size()
	for station in model.s.stations: station.wear=Model.SERVICE_INTERVAL-2
	for minute in 120: model.tick()
	check(said.call()>=1,"a worn machine is told before it fails")
	check(said.call()<=model.s.stations.size(),"and told once for each machine")

func evening() -> void:
	var model=shop()
	while not model.shift_ended(): model.tick()
	model.s.supply.spares=0
	model.s.supply.spare_due=0
	for station in model.s.stations:
		station.broken=false
		station.wear=0
		station.worked=0
	check(not Insights.before_next_shift(model).contains("has run"),"machines that will last are not named")
	model.s.stations[0].wear=Model.FAILURE_WEAR/2-10
	model.s.stations[0].worked=(Model.FAILURE_WEAR/2+20)*int(model.s.business.shift)
	check(Insights.before_next_shift(model).contains("has run %d of the" % (Model.FAILURE_WEAR/2-10)),"a machine that will not last the next shift is named: "+Insights.before_next_shift(model))
	model.s.stations[0].worked=0
	model.s.stations[0].wear=Model.FAILURE_WEAR-5
	check(Insights.before_next_shift(model).contains("has run"),"a worn machine is named")
	var station: Dictionary=model.s.stations[0]
	model.s.business[Problems.KEY]={"seed":1,"next":{"kind":"stop","station":0,"step":int(station.kind),"name":model.station_name(station),"from":30,"minutes":30,"shift":int(model.s.business.shift)+1,"answer":"tonight"}}
	check(not Insights.before_next_shift(model).contains("has run"),"a machine that is serviced tonight is not: "+Insights.before_next_shift(model))

## G-093: a broken machine left standing or thrown away costs more than its repair.
func dead_machines() -> void:
	var model=shop()
	set_cash(model,5000)
	var running: int=model.machine_carrying_cost()
	var dead: Dictionary=model.s.stations[0]
	check(model.resale(dead)>0,"a working machine has a resale value")
	dead.broken=true
	check(model.machine_carrying_cost()==running+Model.DEAD_FLOOR_COST,"a broken machine costs floor space")
	dead.service_left=10
	check(model.machine_carrying_cost()==running,"a machine under repair does not")
	dead.service_left=0
	var said: String=model.dismantle_station(0)
	check(said=="Dismantled Cutting. Haulage of a broken machine: $%d." % Model.REMOVAL_COST and int(model.s.cash)==5000-Model.REMOVAL_COST,"taking it away costs haulage: "+said)
	L.select_locale("es")
	check(L.dynamic(said).begins_with("Desmontado: ") and L.dynamic(said).contains("Retirada de una máquina averiada"),"the message is Spanish in Spanish: "+L.dynamic(said))
	L.select_locale("en")
	model.undo_layout()
	check(int(model.s.cash)==5000 and model.s.stations[0].get("broken",false),"undo brings back the machine and the money")
	check(Model.PRICES.min()+Model.REMOVAL_COST>Model.SPARE_COST*2,"a new cheap machine costs at least twice a repair")
	set_cash(model,Model.REMOVAL_COST-1)
	check(model.dismantle_station(0).begins_with("Insufficient cash"),"haulage has to be paid")
	var debt=shop()
	set_cash(debt,-5000)
	check(debt.dismantle_station(0).begins_with("Dismantled Cutting. Resale credit"),"a business in debt can still sell a working machine")
	set_cash(model,5000)
	while not model.shift_ended(): model.tick()
	model.s.stations[0].broken=true
	model.s.supply.spares=0
	check(Insights.before_next_shift(model).contains("One broken machine stands on the floor. It costs "),"the evening report says what a dead machine costs: "+Insights.before_next_shift(model))
	model.s.stations[1].broken=true
	check(Insights.before_next_shift(model).contains("2 broken machines stand on the floor. Each costs "),"and what two cost: "+Insights.before_next_shift(model))
	L.select_locale("es")
	check(Insights.before_next_shift(model).contains("Hay 2 máquinas averiadas en la planta."),"in Spanish too: "+Insights.before_next_shift(model))
	model.s.stations[1].broken=false
	check(Insights.before_next_shift(model).contains("Hay una máquina averiada en la planta."),"and for one: "+Insights.before_next_shift(model))
	L.select_locale("en")

func screens() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	var model=game.model
	# The announced stop does not stop the clock; another machine stop still does.
	var minute: int=int(model.s.minute)
	model.s.business[Problems.KEY]={"seed":1,"now":{"kind":"stop","station":0,"step":int(model.s.stations[0].kind),"name":model.station_name(model.s.stations[0]),"from":0,"minutes":30,"shift":int(model.s.business.shift),"answer":"later","hit":[]}}
	var before: Dictionary=game.alert_snapshot()
	model.s.stations[0].outages=[[minute,minute+30]]
	check(game.alert_snapshot().holds==before.holds,"the announced stop is no alarm")
	model.s.stations[1].outages=[[minute,minute+30]]
	check(game.alert_snapshot().holds==before.holds+[1],"another machine that stops is")
	for index in 2: model.s.stations[index].erase("outages")
	# The board and the button.
	model.s.stations[0].broken=true
	Operations.maintenance_report(game,0)
	var offers:=func(words: String) -> bool: return game.report_links.get_children().any(func(link): return link is Button and link.text==words and not link.is_queued_for_deletion())
	check(offers.call("Order a spare part"),"without a part the board offers to order one")
	model.s.cash=5000
	model.buy_spare()
	Operations.maintenance_report(game,0)
	check(not offers.call("Order a spare part") and game.report_text.text.contains("It arrives at %s." % Model.clock_at(int(model.s.supply.spare_due))),"with a part on its way the board says when it comes: "+game.report_text.text)
	game.hud_panels.refresh_inventory()
	var spare: Button=game.inventory_panel.find_child("SparePartButton",true,false)
	check(spare.disabled and spare.text=="Spare part on order","one broken machine needs one part")
	model.s.stations[1].broken=true
	game.hud_panels.refresh_inventory()
	check(not spare.disabled and spare.text.contains(L.money(Model.SPARE_COST)) and spare.text.contains(L.duration(Model.SUPPLY_LEAD)),"a second broken machine can have its own; the button says price and time: "+spare.text)
	check(range(game.supplier_picker.item_count).all(func(i): return game.supplier_picker.get_item_text(i).contains("materials in")),"the supplier list says that it is for materials")
