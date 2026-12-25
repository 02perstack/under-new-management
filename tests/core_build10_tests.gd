extends "res://tests/test_case.gd"
## Core (ACC-070 … ACC-075). Each section is the regression for one review defect
## or decision item:
## ACC-070 crafted station kinds and non-dictionary sites are rejected cleanly by check_state and
##         parse_save_text (both used to raise a script error, which the harness log check
##         fails on, instead of returning false);
## ACC-071 a scenario that names a catalogue machine on the wrong stage is refused by ScenarioIO.parse
##         with a message naming the machine, not the unrelated "Include all three station types…";
## ACC-072 the floor Upgrade button uses equipment_upgrade_cost(), not a flat $500 × level;
## ACC-073 Mk upgrade spend is invested value (carrying cost, 40% dismantle credit); placed site items
##         carry like machines; site purchases, moves and refunds are their own ledger line, appear in
##         the cash outlook and reconcile;
## ACC-074 why the lavish policy failed Functioning shop Hard with $51,350, asserted;
## ACC-075 customer demand and offers follow reputation and the on-time record.
## All saves stay in memory; nothing is written outside the isolated user:// profile.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Balance=preload("res://game/sim/economy_balance.gd")

var game

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	crafted_types_are_rejected_cleanly()
	scenario_names_a_catalogue_machine_on_the_wrong_stage()
	upgrade_button_uses_the_upgrade_price()
	upgrade_spend_is_invested_value()
	site_items_carry_and_reconcile()
	lavish_hard_shop_failure_is_explained()
	demand_follows_reputation()
	if failures.is_empty():
		print("PASS: build 10 core — crafted kinds and sites rejected without script errors, wrong-stage catalogue names refused at import, Upgrade affordability uses the upgrade price, upgrade and site spend tracked through carrying, refunds, outlook and reconciliation, the lavish Hard shop failure explained and fixed, demand follows reputation.")
	quit(1 if not failures.is_empty() else 0)

func envelope(state: Dictionary) -> String:
	return JSON.stringify({"version":1,"build":"crafted","name":"Crafted","current":state,"ghost":null})

func round_trip(model) -> Dictionary:
	return Save.normalize(JSON.parse_string(JSON.stringify(model.s)))

func expect_rejected(state: Dictionary, mutate: Callable, label: String) -> void:
	var crafted: Dictionary=state.duplicate(true)
	mutate.call(crafted)
	check(Save.check_state(crafted)==false,"check_state rejects "+label)
	check(game.parse_save_text(envelope(crafted)).is_empty(),"parse_save_text rejects "+label)

## ---- ACC-070 ----------------------------------------------------------------------------------
func catalogue_model() -> Model:
	var model=Model.new()
	model.start_sandbox(0)
	for kind in [0,1,2]:
		var machine: Dictionary=Catalogue.machines(kind).filter(func(m): return int(m.footprint[0])==1 and int(m.footprint[1])==1)[0]
		check(Balance.place_anywhere(model,machine),"catalogue machine placed for stage %d" % kind)
	for minute in 6: model.tick()
	return model

func crafted_types_are_rejected_cleanly() -> void:
	var state: Dictionary=round_trip(catalogue_model())
	check(Save.check_state(state) and not game.parse_save_text(envelope(state)).is_empty(),"the untouched catalogue build loads")
	var last: int=state.stations.size()-1
	check(state.stations[last].has("name"),"the crafted station carries a catalogue name")
	var kinds: Dictionary={"null":null,"an array":[1],"a dictionary":{"stage":1},"text":"1","a fraction":1.5,"out of range":99}
	for label in kinds:
		var value=kinds[label]
		expect_rejected(state,func(s): s.stations[last].kind=value,"a catalogue-named station whose kind is %s" % label)
	check(Model.valid_station_record({"name":state.stations[last].name,"kind":null})==false,"valid_station_record type-checks kind itself")
	# Placed rooms and walls read site.rooms and site.mask: a non-dictionary site must be refused first.
	var model=Model.new()
	model.s.cash=60000
	check(Placement.place(model,"r10",Vector2i(4,0)).begins_with("Placed"),"a maintenance bay (room item) placed")
	var wall: Vector2i=free_cell(model,"y06")
	check(wall.x>=0 and Placement.place(model,"y06",wall).begins_with("Placed"),"a wall section placed")
	check(model.s.site_items.map(func(i): return i.effect)==["room","wall"],"the layout holds a room and a wall item")
	var placed: Dictionary=round_trip(model)
	check(Save.check_state(placed) and not game.parse_save_text(envelope(placed)).is_empty(),"the untouched room and wall layout loads")
	var sites: Dictionary={"an array":[],"text":"site","a number":4,"null":null,"an array of rooms":[{"rooms":placed.site.get("rooms",[])}]}
	for label in sites:
		var value=sites[label]
		expect_rejected(placed,func(s): s.site=value,"room and wall items with a site that is %s" % label)
	expect_rejected(placed,func(s): s.site.rooms="rooms","room items whose site.rooms is text")
	expect_rejected(placed,func(s): s.site.mask={"row":0},"wall items whose site.mask is a dictionary")

## ---- ACC-071 ----------------------------------------------------------------------------------
func scenario_names_a_catalogue_machine_on_the_wrong_stage() -> void:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	var assembly_machine: String=str(Catalogue.machines(1)[0].name)
	var cutting_machine: String=str(Catalogue.machines(0)[0].name)
	var wrong: Dictionary=data.duplicate(true)
	wrong.stations[0].name=assembly_machine   # stations[0] is a Cutting station
	var refused: Dictionary=Scenario.parse(JSON.stringify(wrong))
	check(refused.has("error"),"a catalogue Assembly machine on a Cutting station is refused at import")
	var message: String=str(refused.get("error",""))
	check(message.contains(assembly_machine) and message.contains("Assembly") and message.contains("Cutting"),"the error names the machine and both stages: "+message)
	check(not message.contains("Include all three station types"),"the error is not the unrelated station-types message")
	var right: Dictionary=data.duplicate(true)
	right.stations[0].name=cutting_machine
	var parsed: Dictionary=Scenario.parse(JSON.stringify(right))
	check(not parsed.has("error") and parsed.model.s.stations[0].name==cutting_machine,"the same machine on its own stage imports")
	var free_text: Dictionary=data.duplicate(true)
	free_text.stations[0].name="Chassis preparation"
	check(not Scenario.parse(JSON.stringify(free_text)).has("error"),"free-text scenario names stay valid")

## ---- ACC-072 ----------------------------------------------------------------------------------
func upgrade_button_uses_the_upgrade_price() -> void:
	var model=Model.new()
	model.start_sandbox(0)
	var cheap: Dictionary=Balance.band_machine(0,"low")
	var dear: Dictionary=Balance.band_machine(0,"high")
	check(Balance.place_anywhere(model,cheap) and Balance.place_anywhere(model,dear),"a cheap and a premium Cutting machine placed")
	var cheap_index: int=model.s.stations.size()-2
	var dear_index: int=model.s.stations.size()-1
	var cheap_cost: int=model.equipment_upgrade_cost(model.s.stations[cheap_index])
	var dear_cost: int=model.equipment_upgrade_cost(model.s.stations[dear_index])
	check(cheap_cost<500 and dear_cost>1000,"the upgrade price differs from the flat $500 (bench $%d, premium $%d)" % [cheap_cost,dear_cost])
	check(model.station_available(model.s.stations[cheap_index]) and model.station_available(model.s.stations[dear_index]),"precondition: both machines are available, so only cash decides")
	game.model=model
	model.s.cash=cheap_cost+1
	game.selected_station=cheap_index
	game.refresh_station_details()
	check(not game.upgrade_button.disabled,"a $%d bench upgrade is offered with $%d, below the old flat $500" % [cheap_cost,int(model.s.cash)])
	check(not game.upgrade_button.tooltip_text.contains("More cash"),"no false shortage tooltip")
	model.s.cash=dear_cost-1
	game.selected_station=dear_index
	game.refresh_station_details()
	check(game.upgrade_button.disabled,"a $%d premium upgrade is not offered with $%d, above the old flat $500" % [dear_cost,int(model.s.cash)])
	check(game.upgrade_button.tooltip_text.contains("More cash"),"the shortage tooltip uses the upgrade price")
	check(model.upgrade_equipment(dear_index)=="Insufficient cash for this upgrade. Wait for customer payments or choose a cheaper option.","the model agrees with the button")

## ---- ACC-073 ----------------------------------------------------------------------------------
func shop() -> Model:
	var model=Model.new()
	model.start_business(1,1,false)
	return model

func upgrade_spend_is_invested_value() -> void:
	var model=shop()
	var station: Dictionary=model.s.stations[0]
	var price: int=int(station.get("cost",Model.PRICES[int(station.kind)]))
	var carrying_before: int=model.machine_carrying_cost()
	var cost: int=model.equipment_upgrade_cost(station)
	check(model.upgrade_equipment(0).contains("Mk 2"),"Mk 2 upgrade bought")
	check(int(station.get("upgrade_spend",0))==cost and Model.station_invested(station)==price+cost,"upgrade spend recorded as invested value ($%d + $%d)" % [price,cost])
	check(model.machine_carrying_cost()-carrying_before==roundi((price+cost)*Model.CARRY_PERCENT/100.0)-roundi(price*Model.CARRY_PERCENT/100.0),"carrying cost includes the upgrade")
	var credit: int=-1
	for minute in 240:
		var cash: float=model.s.cash
		var message: String=model.dismantle_station(0)
		if message.begins_with("Dismantled"):
			credit=roundi(model.s.cash-cash)
			break
		model.tick()
	check(credit==int((price+cost)*0.4),"the dismantle credit is 40%% of price plus upgrades: $%d" % credit)
	model.undo_layout()
	check(model.s.stations.size()==shop().s.stations.size() and model.validate_state(),"undoing the dismantle restores the machine and keeps the ledger valid")
	var state: Dictionary=round_trip(model)
	for label in ["upgrade spend as text","negative upgrade spend","fractional upgrade spend"]:
		var value=["lots",-50,12.5][["upgrade spend as text","negative upgrade spend","fractional upgrade spend"].find(label)]
		expect_rejected(state,func(s): s.stations[0].upgrade_spend=value,label)

func free_cell(model, id: String) -> Vector2i:
	for y in model.site_height():
		for x in model.site_width():
			if Placement.check(model,id,Vector2i(x,y)).is_empty(): return Vector2i(x,y)
	return Vector2i(-1,-1)

func reconciles(model) -> bool:
	var ledger: Dictionary=model.shift_finances()
	return model.validate_state() and is_equal_approx(float(ledger.cash_change),float(ledger.collections-ledger.spending+ledger.funding))

func site_items_carry_and_reconcile() -> void:
	var model=shop()
	model.Ledger.move(model,60000-model.s.cash,"cash","equity","adjust")
	model.begin_shift_finances()
	model.s.finance.opening_cash=model.s.cash-model.s.finance.collected+model.s.finance.expenses-model.s.finance.get("recovery_funding",0)
	check(reconciles(model),"the shop reconciles before any site item")
	var machines_only: int=model.machine_carrying_cost()
	var outlook_before: Dictionary=model.cash_outlook()
	var cell: Vector2i=free_cell(model,"s00")
	check(cell.x>=0 and Placement.place(model,"s00",cell).begins_with("Placed"),"a rack placed in a campaign business")
	var item: Dictionary=model.s.site_items[0]
	var price: int=int(item.cost)
	var carry: int=roundi(price*Model.CARRY_PERCENT/100.0)
	check(model.site_item_carrying_cost()==carry and model.carrying_cost()==machines_only+carry and model.machine_carrying_cost()==machines_only,"the bay carries 3%% of its price ($%d a shift), like a machine" % carry)
	check(int(model.shift_finances().site_items)==price,"the purchase is the ledger's site line: $%d" % price)
	check(reconciles(model),"the purchase reconciles")
	var outlook: Dictionary=model.cash_outlook()
	check(int(outlook.site_carrying)==carry and int(outlook.site_items)==price,"the cash outlook shows site carrying and this shift's site spend")
	check(int(outlook.carrying)>int(outlook_before.carrying),"projected carrying includes the site item ($%d → $%d)" % [outlook_before.carrying,outlook.carrying])
	var spent: int=price
	var target: Vector2i=Vector2i(-1,-1)
	for y in model.site_height():
		for x in model.site_width():
			if target.x<0 and Vector2i(x,y)!=cell and Placement.check(model,"s00",Vector2i(x,y)).is_empty(): target=Vector2i(x,y)
	if target.x>=0 and Placement.move(model,int(item.uid),target).begins_with("Moved"):
		spent+=Placement.MOVE_COST
		check(int(model.shift_finances().site_items)==spent and reconciles(model),"a move adds $%d to the site line and reconciles" % Placement.MOVE_COST)
	var refund: int=Placement.refund(model.s.site_items[0])
	check(Placement.dismantle(model,int(model.s.site_items[0].uid)).begins_with("Dismantled"),"the bay dismantled")
	spent-=refund
	check(int(model.shift_finances().site_items)==spent and reconciles(model),"the refund ($%d) comes off the site line and reconciles" % refund)
	check(model.site_item_carrying_cost()==0,"a dismantled item no longer carries")
	check(Placement.undo(model).length()>0 and int(model.shift_finances().site_items)==spent+refund and reconciles(model),"undoing the dismantle reverses the refund on the site line")
	# Carrying accrues on site items during the shift like machines, booked to the carrying line.
	var carried_before: int=int(model.shift_finances().carrying)
	var expected: int=0
	for minute in 30:
		expected+=model.carrying_charge(model.s.minute)
		model.tick()
	check(int(model.shift_finances().carrying)-carried_before==expected and reconciles(model),"site carrying accrues minute by minute and reconciles")
	var state: Dictionary=round_trip(model)
	check(Save.check_state(state),"a shift ledger with a site line validates")
	expect_rejected(state,func(s): s.finance.shift.site_items="lots","a site ledger line as text")

## ---- ACC-074 ----------------------------------------------------------------------------------
func distance(run_entry: Dictionary, name: String, planned: Vector2i) -> int:
	var best: int=999
	for row in run_entry.layout:
		if row.name==name: best=mini(best,absi(row.cell.x-planned.x)+absi(row.cell.y-planned.y))
	return best

func lavish_hard_shop_failure_is_explained() -> void:
	# The lavish policy buys a 6-tile Tube laser for the second cutter at (2,3). It covers the planned
	# second-Assembly cell (4,3), so the Lift-assist station that follows needs a fallback tile. Before
	# this the fallback was the first free tile from the top-left corner: (1,1), five tiles from the
	# line. The line then fell behind in the expansion shift and, with eight orders a shift against a
	# line that makes about eight, never cleared that backlog: every later delivery was late, customer
	# trust fell to 0 and the expansion never commissioned, while cash piled up to $51,350.
	var fixed: Dictionary=Balance.run_campaign(1,2,"lavish")
	var corner: Dictionary=Balance.run_campaign(1,2,"lavish",true)
	var lift: String="Lift-assist station"
	print("BALANCE lavish shop Hard: nearest-tile fallback goal %s in %d shifts, close $%d; corner fallback goal %s in %d shifts, close $%d" % [
		fixed.goal,fixed.shifts,fixed.end_cash,corner.goal,corner.shifts,corner.end_cash])
	check("Tube laser $6500" in corner.catalogue_bought and "Tube laser $6500" in fixed.catalogue_bought,"both runs buy the premium Tube laser")
	check(distance(corner,lift,Vector2i(4,3))>=5,"cause: the corner fallback puts the second Assembly station %d tiles from its planned cell" % distance(corner,lift,Vector2i(4,3)))
	check(distance(fixed,lift,Vector2i(4,3))<=2,"fix: the nearest-tile fallback keeps it beside the line (%d tiles)" % distance(fixed,lift,Vector2i(4,3)))
	# Since ACC-5012 new promises are quoted behind the open orders, so the backlog costs promises but no longer all later ones.
	# Since G-065 the first wiring shift is the worst one for both layouts, so the backlog at a close is compared, not the worst shift.
	var backlog=func(run_entry): return run_entry.chapters.map(func(c): return int(c.open)).max()
	check(backlog.call(corner)>backlog.call(fixed),"cause: the corner layout falls further behind (%d orders open at a close against %d)" % [backlog.call(corner),backlog.call(fixed)])
	check(fixed.goal and fixed.shifts<=12,"the lavish policy now fulfils Functioning shop Hard (%d shifts)" % fixed.shifts)
	check(corner.shifts>fixed.shifts,"the corner layout is slower (%d vs %d shifts)" % [corner.shifts,fixed.shifts])
	check(corner.goal,"even the corner layout reaches the goal instead of idling on cash (%d shifts)" % corner.shifts)
	# ACC-075: a missed shift brings fewer orders, the carryover clears and the business still wins. The Hard turnaround
	# misses its first shift.
	var missed: Dictionary=Balance.run_campaign(2,2,"sensible")
	var weak: Array=missed.chapters.filter(func(c): return c.demand=="weak")
	check(int(missed.chapters[0].on_time)<Model.DELIVERY_TARGETS[2] and not weak.is_empty() and int(weak[0].open)==0 and missed.goal,"after a missed shift weak demand clears the carryover and the business wins (%d shifts)" % missed.shifts)

## ---- ACC-075 ----------------------------------------------------------------------------------
## A Functioning shop that runs its first shift on a sensible line: two extra machines, cap 4.
func first_shift(trust: int, missed: bool) -> Model:
	var model=shop()
	for kind in 3: model.place(kind,[Vector2i(1,4),Vector2i(3,4),Vector2i(5,4)][kind],kind)
	model.place(0,Vector2i(2,3)); model.place(1,Vector2i(4,3))
	model.s.cap=4
	Balance.order_to_target(model,0,16)
	while not model.shift_ended():
		Balance.maintain(model)
		model.tick()
	model.s.business.trust=trust
	if missed: model.s.late=model.s.completed-2   # a record of two on-time deliveries
	return model

func open_next(model) -> Dictionary:
	var first: int=model.s.jobs.size()
	var message: String=model.next_business_shift()
	var orders: Array=model.s.jobs.slice(first)
	var regular: Array=orders.filter(func(j): return not j.has("component_for") and not j.has("customer")).map(func(j): return int(j.price))
	return {"message":message,"level":str(model.s.business.get("demand_level","")),"orders":orders.size(),
		"prices":regular,"bid":int(model.quoted_bid(0,false).price),"valid":model.validate_state()}

func demand_follows_reputation() -> void:
	var clean: Model=first_shift(3,false)
	check(clean.open_orders()==0 and clean.on_time()==8,"precondition: a full on-time first shift with nothing carried (%d open, %d on time)" % [clean.open_orders(),clean.on_time()])
	var strong: Dictionary=open_next(clean)
	var steady: Dictionary=open_next(first_shift(0,false))
	var weak: Dictionary=open_next(first_shift(3,true))
	print("BALANCE demand: strong %d orders, bid $%d; steady %d orders, bid $%d; weak %d orders, bid $%d" % [strong.orders,strong.bid,steady.orders,steady.bid,weak.orders,weak.bid])
	check(strong.level=="strong" and steady.level=="steady" and weak.level=="weak","trust 4 with a full record is strong, trust 1 steady, a missed target weak")
	check(strong.orders>steady.orders and steady.orders>weak.orders,"more orders with good standing, fewer with poor (%d / %d / %d)" % [strong.orders,steady.orders,weak.orders])
	check(strong.bid>steady.bid and steady.bid>weak.bid,"better bid offers with good standing, worse with poor ($%d / $%d / $%d)" % [strong.bid,steady.bid,weak.bid])
	var strong_total: int=strong.prices.slice(0,steady.prices.size()).reduce(func(a,b): return a+b,0)
	var steady_total: int=steady.prices.reduce(func(a,b): return a+b,0)
	check(strong_total>steady_total,"the same slots pay more with good standing ($%d vs $%d)" % [strong_total,steady_total])
	check(strong.valid and steady.valid and weak.valid,"each shift opens in a valid state")
	# A business already carrying work never gets the extra order, so good standing cannot snowball
	# into a permanent backlog.
	var carrying: Model=first_shift(4,false)
	carrying.s.business.history=[{"on_time":8}]
	check(carrying.demand_level()=="strong","control: trust 4 and a full record with nothing open is strong")
	carrying.s.jobs.back().status="Waiting"; carrying.s.jobs.back().stage=0
	check(carrying.demand_level()=="steady","no extra order while work is carried over")
	var state: Dictionary=round_trip(clean)
	check(Save.check_state(state),"a saved demand level validates")
	expect_rejected(state,func(s): s.business.demand_level="booming","an unknown demand level")
	expect_rejected(state,func(s): s.business.demand_level=3,"a numeric demand level")
