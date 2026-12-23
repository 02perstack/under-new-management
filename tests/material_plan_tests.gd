extends "res://tests/test_case.gd"
## #195: the material plan agrees with what the floor really consumes, and its page leads to the ordinary purchase.
const Model=preload("res://game/sim/simulation.gd")
const Plan=preload("res://game/sim/material_plan.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")

## A business with room for every order at once, whose open orders are exactly `orders`: [due, sheet, electrical, mechanical].
func shop(orders: Array, stock: Array) -> Model:
	var model=Model.new()
	model.start_business(1)
	set_cash(model,100000.0)
	model.s.cap=50
	model.s.jobs.resize(mini(orders.size(),model.s.jobs.size()))
	while model.s.jobs.size()<orders.size(): model.s.jobs.append(model.new_order(model.s.jobs.size(),0))
	for index in orders.size():
		model.s.jobs[index].due=int(orders[index][0])
		model.s.jobs[index].bom=orders[index].slice(1)
	model.ensure_material_lots()
	model.s.supply.lots.clear()
	for kind in 3:
		if int(stock[kind])>0: model.append_material_lot(kind,int(stock[kind]),"Test stock",0)
		model.s.supply.stock[kind]=int(stock[kind])
		model.s.supply.received[kind]=int(stock[kind])
	if not model.s.supply.lots.is_empty(): model.s.supply.lots[0].value_cents=16*Model.MATERIAL_PRICES[0]*100 # the opening stock's book value
	return model

func row(model, key) -> Dictionary:
	for item in Plan.plan(model):
		if is_same(item.key,key): return item
	return {}

func run_until(model, minute: int) -> void:
	while model.s.minute<minute and not model.shift_ended(): model.tick()

## Order ids that did not start by the minute the plan says their material is needed.
func missed(model, needs: Dictionary) -> Array:
	return needs.keys().filter(func(id): return model.s.jobs[id].started<0 or model.s.jobs[id].started>maxi(int(needs[id]),1))

func needs_of(model) -> Dictionary:
	var needs: Dictionary={}
	for entry in Plan.entries(model): needs[int(entry.order)]=int(entry.need_by)
	return needs

func consumption() -> void:
	var orders: Array=[[170,3,0,0],[200,5,0,0],[210,4,0,0],[215,6,0,0]]
	var model=shop(orders,[4,0,0])
	var before: int=model.s.hash()
	var item: Dictionary=row(model,0)
	check(model.s.hash()==before,"reading the plan changes nothing")
	check(item.needed==18 and item.on_hand==4 and item.reserved==4 and item.short==14 and item.orders.size()==4,"four orders share one material: %s" % str(item))
	check(item.buy.name=="Standard" and item.buy.units==16 and item.buy.late.is_empty(),"two lots from the player's supplier: %s" % str(item.buy))
	check(item.buy.buy_by==item.orders.filter(func(o): return o.short>0).map(func(o): return o.need_by).min()-Model.SUPPLY_LEAD,"the latest minute is the need less the real lead time")
	var needs: Dictionary=needs_of(model)
	for case in [[0,item.buy.lots,true,"exactly the plan at the latest minute"],[0,item.buy.lots-1,false,"one lot less"],[1,item.buy.lots,false,"the plan bought one minute later"]]:
		var trial=shop(orders,[4,0,0])
		run_until(trial,int(item.buy.buy_by)+int(case[0]))
		Plan.buy(trial,0,int(item.buy.supplier),int(case[1]))
		run_until(trial,220)
		check(missed(trial,needs).is_empty()==case[2],"%s: orders missed %s" % [case[3],str(missed(trial,needs))])
		check(trial.state_problem().is_empty(),trial.state_problem())
		if case[1]<item.buy.lots: check(trial.s.jobs.any(func(job): return job.status=="Backlog" and trial.material_shortage(job)=="Sheet stock"),"one lot less leaves an order short of sheet stock")

## Random order books, stock and open deliveries: buy what the plan says when it says, then ask the simulation.
func random_books() -> void:
	var rng=RandomNumberGenerator.new()
	rng.seed=195
	var bought: int=0
	var wrong: int=0
	for book in 60:
		var orders: Array=[]
		for index in rng.randi_range(2,8): orders.append([rng.randi_range(70,215),rng.randi_range(0,6),rng.randi_range(0,4),rng.randi_range(0,1)*2])
		for order in orders: if order[1]+order[2]+order[3]==0: order[1]=1
		var stock: Array=[rng.randi_range(0,12),rng.randi_range(0,8),rng.randi_range(0,4)]
		var model=shop(orders,stock)
		for index in rng.randi_range(0,2): model.buy_material(rng.randi_range(0,2),2)
		var needs: Dictionary=needs_of(model)
		var plan: Array=Plan.plan(model)
		var hopeless: Array=[]
		for item in plan:
			for order in item.orders: if order.status=="late": hopeless.append(order.order)
			if not item.buy.is_empty(): hopeless.append_array(item.buy.late.map(func(r): return r.order))
		var orders_due: Array=plan.filter(func(item): return not item.buy.is_empty())
		var short_copy=model.copy_model()
		while not model.shift_ended():
			for item in orders_due:
				if int(item.buy.buy_by)==int(model.s.minute):
					Plan.buy(model,item.key,int(item.buy.supplier),int(item.buy.lots))
					bought+=1
			model.tick()
		var late: Array=missed(model,needs).filter(func(id): return id not in hopeless and needs[id]>2)
		if not late.is_empty() or model.s.jobs.any(func(job): return job.started<0):
			wrong+=1
			printerr("book %d: %s stock %s late %s hopeless %s needs %s" % [book,str(orders),str(stock),str(late),str(hopeless),str(needs)])
			for item in plan: printerr("   ",item.key," ",item.buy," ",item.orders.map(func(o): return [o.order,o.units,o.short,o.need_by,o.at,o.status])," on ",item.on_order,"@",item.next_at)
		if not orders_due.is_empty():
			for item in orders_due: Plan.buy(short_copy,item.key,int(item.buy.supplier),int(item.buy.lots)-(1 if item==orders_due[0] else 0))
			run_until(short_copy,220)
			if missed(short_copy,needs).size()<=hopeless.size() and orders_due[0].short>0 and not short_copy.s.jobs.any(func(job): return job.started<0):
				wrong+=1
				printerr("book %d: one lot less was enough" % book)
	check(wrong==0 and bought>100,"random books agree with the simulation: %d wrong, %d purchases" % [wrong,bought])

func scenario(file: String, change: Callable) -> Model:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/%s.json" % file))
	change.call(data)
	var result=Scenario.parse(JSON.stringify(data))
	check(not result.has("error"),"%s loads: %s" % [file,str(result.get("error",""))])
	return result.get("model")

## Held lots, a late open order, an empty book, work already started and work agreed for next shift.
func special_cases() -> void:
	var model=shop([[150,4,0,0],[180,4,0,0]],[8,0,0])
	check(row(model,0).buy.is_empty() and row(model,0).orders.all(func(o): return o.status=="stock"),"eight on hand cover two orders of four")
	model.set_material_lot_hold(0,true)
	var item: Dictionary=row(model,0)
	check(item.held==8 and item.on_hand==0 and item.short==8 and item.buy.units==8,"a held lot covers nothing: %s" % str(item))
	model.set_material_lot_hold(0,false)
	check(row(model,0).short==0,"releasing the lot removes the shortage")
	model.tick()
	check(Plan.plan(model).is_empty(),"orders already started no longer need material")
	# An open order that lands too late, with and without a supplier quick enough to help.
	model=shop([[70,4,0,0]],[0,0,0])
	var need: int=needs_of(model)[0]
	check(need>Model.SUPPLIERS[1].lead and need<Model.SUPPLIERS[2].lead,"the case needs material between the Express and Economy lead times: %d" % need)
	model.buy_material(0,2)
	item=row(model,0)
	check(item.on_order==8 and item.next_at==48 and item.short==0 and item.late==4 and item.orders[0].status=="late" and item.orders[0].at==48,"stock on order but late is shown late: %s" % str(item))
	check(item.buy.name=="Express" or item.buy.name=="Standard","a quicker supplier is offered")
	run_until(model,need-int(item.buy.lead)+1)
	model.s.jobs[0].due-=40
	item=row(model,0)
	check(item.buy.is_empty() and item.late==4,"nothing is offered when no supplier can beat the open order: %s" % str(item.buy))
	# Too late from every supplier: the shortage still says what to buy and how late it lands.
	model=shop([[70,4,0,0]],[0,0,0])
	model.s.jobs[0].due-=need-5
	item=row(model,0)
	check(item.buy.too_late and item.buy.name=="Express" and item.buy.late[0].minutes==Model.SUPPLIERS[1].lead-5,"the quickest supplier and the real delay: %s" % str(item.buy))
	model.s.jobs.clear()
	check(Plan.plan(model).is_empty(),"an empty order book has an empty plan")
	# An agreed supplier term changes the date.
	model=shop([[180,4,0,0]],[0,0,0])
	var usual: int=row(model,0).buy.buy_by
	model.SupplierPerformance.negotiate(model,0,100,23,4)
	check(row(model,0).buy.buy_by==usual+5,"a lead time cut by agreement moves the latest minute to buy")
	model.choose_supplier(0,2)
	check(row(model,0).buy.name=="Economy" and row(model,0).buy.buy_by==usual+28-48,"the player's chosen supplier is the one filled in")
	model=Model.new()
	model.start_business(1)
	var booked: String=model.book_bid(0)
	var agreed: Array=row(model,0).orders.filter(func(o): return o.order==-1) if model.s.business.has("booked_bid") else []
	check(agreed.size()==1 and agreed[0].units==2 and agreed[0].need_by>model.next_shift_start()-60,"work agreed for next shift is planned: %s %s" % [booked,str(agreed)])

## An assembly with its own parts: the parts need their material first, and the assembly waits for them, not for a buyer.
func levels() -> void:
	var make=func(): return scenario("parts-at-the-bench",func(data):
		data.stock=[5,0,4]
		data.wip_cap=8
		data.erase("safety_incidents"))
	var model=make.call()
	var plan: Array=Plan.plan(model)
	var needs: Dictionary={}
	for entry in Plan.entries(model): needs[int(entry.order)]=int(entry.need_by)
	var parent: Dictionary=model.s.jobs.filter(func(job): return job.has("components"))[0]
	check(parent.components.all(func(id): return needs[int(id)]<needs[int(parent.id)]),"parts are needed before their assembly: %s" % str(needs))
	check(row(model,2).orders[0].status in ["stock","parts"] and row(model,2).buy.is_empty(),"the assembly's own kits are in stock")
	check(row(model,0).short==2 and row(model,1).short==2,"parts and loose orders share one sheet stock: %s" % str(plan))
	for less in [0,1]:
		model=make.call()
		for item in plan:
			if item.buy.is_empty(): continue
			for lot in int(item.buy.lots)-(less if item.key==1 else 0): model.buy_material(item.key,int(item.buy.supplier))
		for minute in 200: if not model.shift_ended(): model.tick()
		check((model.s.jobs[int(parent.id)].started>=0)==(less==0),"buying the plan starts the assembly, one lot less does not (%d)" % less)

## Revisioned parts are bought by the unit: exactly the plan is enough, one unit less is not. The same units are never offered twice.
func single_units() -> void:
	for less in [0,1]:
		var model=scenario("revisioned-parts",func(data): data.item_inventory["DRIVE@2"].stock=0)
		var item: Dictionary=row(model,"DRIVE@2")
		check(item.short==3 and item.buy.units==3 and row(model,"DRIVE-ALT@2").needed==1,"four drives less one approved alternative: %s" % str(item))
		var bought: String=Plan.buy(model,"DRIVE@2",0,3-less)
		check(bought.begins_with("Ordered"),bought)
		check(row(model,"DRIVE@2").short==less,"what is on order is not asked for again")
		var record: Dictionary=model.s.item_inventory["DRIVE@2"]
		for minute in 110:
			model.tick()
			var dock: Dictionary=model.s.supply.receiving.dock
			if model.Receiving.ready(dock,model.s.minute):
				model.check_in_delivery(int(dock.units),0)
				item=row(model,"DRIVE@2")
				check(item.short==less and item.on_site==3-less,"units waiting for inspection are not bought twice: %s" % str(item))
			for lot in record.lots:
				if lot.stage=="held": model.ItemInventory.release_lot(model,"DRIVE@2",int(lot.id))
				elif lot.stage=="intake": model.ItemInventory.move_lot(model,"DRIVE@2",int(lot.id))
		check((model.s.jobs[0].started>=0)==(less==0),"exactly the plan starts the order, one unit less leaves it short (%d)" % less)
		if less==1: check(model.material_shortage(model.s.jobs[0])=="DRIVE@2","the order is short of the one unit not bought")

## A dock that unloads and a warehouse that puts away: goods on site count once, and unloading time moves the date.
func dock_and_warehouse() -> void:
	var model=scenario("electrical-reference",func(_data): pass)
	var item: Dictionary=row(model,1)
	check(item.on_order==12 and item.next_at==9+5,"a truck counts from the end of its unloading: %s" % str(item))
	var option: Dictionary=Plan.preview(model,1,1,2)
	check(option.arrives==maxi(12,14)+10,"two loads unload one after the other behind the truck already due: %d" % option.arrives)
	run_until(model,20)
	check(row(model,1).on_order==0 and row(model,1).on_site==12 and row(model,1).short==item.short,"the docked load is on site, not on hand")
	model.check_in_delivery(12,0)
	check(row(model,1).on_site==12 and row(model,1).held==0 and row(model,1).short==item.short,"a load waiting for inspection is still counted once")

func big_book() -> void:
	var orders: Array=[]
	for index in 60: orders.append([90+index*2,index%5+1,index%3,index%4])
	var model=shop(orders,[10,5,5])
	var started: int=Time.get_ticks_msec()
	var plan: Array=Plan.plan(model)
	var spent: int=Time.get_ticks_msec()-started
	print("60 orders planned in %d ms" % spent)
	check(plan.size()==3 and spent<2000,"a book of 60 orders is planned in %d ms" % spent)

var game

func links() -> Array: return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

func link(prefix: String) -> Button:
	for button in links(): if button.text.begins_with(prefix): return button
	check(false,"link %s in %s" % [prefix,str(links().map(func(button): return button.text))])
	return null

func dialog() -> ConfirmationDialog:
	var found: Array=game.get_children().filter(func(node): return node is ConfirmationDialog and node.visible and not node.is_queued_for_deletion() and node.find_child("PlanNote",true,false)!=null)
	return null if found.is_empty() else found[0]

func page() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=shop([[150,5,0,0],[200,6,0,0],[210,0,3,0]],[4,8,0])
	game.ghost=null
	game.refresh()
	game.open_inventory()
	var before: int=game.model.s.hash()
	game.inventory_panel.find_child("MaterialPlan",true,false).pressed.emit()
	await process_frame
	await process_frame
	var text: String=game.report_text.text
	check(game.model.s.hash()==before,"opening the page changes nothing")
	check(text.contains("SHEET STOCK · needed 11") and text.contains("SHORT 7. Buy 8 from Standard by minute") and text.contains("ELECTRICAL KITS") and text.contains("Enough for every order."),text)
	check(text.begins_with("Materials short or late: 1 of 2. Buy first: Sheet stock, by minute"),"the page opens with the answer: "+text.get_slice("\n",0))
	var buy: Button=link("Buy 8 Sheet stock from Standard by minute")
	check(buy.has_focus(),"the first shortage has keyboard focus")
	buy.pressed.emit()
	await process_frame
	var asked=dialog()
	check(asked!=null and asked.find_child("PlanSupplier",true,false).selected==0 and int(asked.find_child("PlanQuantity",true,false).value)==1,"the purchase opens with supplier and quantity filled in")
	check(asked.find_child("PlanSupplier",true,false).has_focus(),"the dialog starts on its first field")
	var note: Label=asked.find_child("PlanNote",true,false)
	check(note.text.contains("8 units for $640. Ready at minute 28.") and note.text.contains("Every order gets it in time."),note.text)
	asked.find_child("PlanSupplier",true,false).select(1)
	asked.find_child("PlanSupplier",true,false).item_selected.emit(1)
	check(note.text.contains("$800") and note.text.contains("minute 12"),"another supplier shows its own price and date: %s" % note.text)
	asked.canceled.emit()
	await process_frame
	check(game.model.s.hash()==before and buy.has_focus(),"cancelling buys nothing and returns to the shortage")
	buy.pressed.emit()
	await process_frame
	var cash: float=game.model.s.cash
	dialog().confirmed.emit()
	await process_frame
	check(game.model.s.cash==cash-640 and game.model.s.supply.incoming.size()==1,"confirming places one ordinary purchase")
	check(game.report_text.text.contains("on order 8, next at minute 28") and not game.report_text.text.contains("SHORT"),game.report_text.text)
	# Not enough cash for the whole purchase: nothing is bought.
	game.model=shop([[150,20,0,0]],[0,0,0])
	set_cash(game.model,700.0)
	before=game.model.s.hash()
	check(Plan.buy(game.model,0,0,3).begins_with("Insufficient cash") and game.model.s.hash()==before,"three lots with cash for one buys none")
	# Spanish, with every case on the page.
	L.select_locale("es")
	game.model=shop([[70,4,0,0],[62,0,4,0],[150,0,0,9],[180,0,0,1]],[0,0,0])
	game.model.buy_material(0,2)
	game.model.buy_material(2,2)
	game.model.set_material_lot_hold(0,true) if not game.model.s.supply.lots.is_empty() else ""
	game.inventory_surface.open_plan()
	text=game.report_text.text
	var english: RegEx=RegEx.create_from_string("(?i)\\b(the|needed|order|orders|held|short|late|buy|arrives|minute|hand|stock|supplier|from)\\b")
	check(english.search(text)==null,"Spanish page has English in it: %s" % text)
	for button in links(): check(english.search(button.text)==null,"Spanish link: "+button.text)
	link("Comprar 8").pressed.emit()
	await process_frame
	check(english.search(dialog().find_child("PlanNote",true,false).text+dialog().title+L.t(dialog().ok_button_text))==null,"Spanish purchase: "+dialog().find_child("PlanNote",true,false).text)
	dialog().canceled.emit()
	game.model.s.jobs.clear()
	game.inventory_surface.open_plan()
	check(game.report_text.text.contains("no hay que comprar nada"),"the empty plan says so in Spanish")
	L.select_locale("en")

func run() -> void:
	L.install()
	L.select_locale("en")
	consumption()
	random_books()
	special_cases()
	levels()
	single_units()
	dock_and_warehouse()
	big_book()
	await page()
	if failures.is_empty(): print("PASS: material plan (%d checks)" % checks)
	quit(0 if failures.is_empty() else 1)
