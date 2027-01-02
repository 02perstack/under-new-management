extends RefCounted
## The market screen (#166): the student's firm against three computer rivals, one shift a step.
## It shows Market.report and sends decisions; every market rule lives in game/sim/market.gd.

const Market=preload("res://game/sim/market.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Model=preload("res://game/sim/simulation.gd")
const Round=preload("res://game/sim/market_round.gd")
const Standings=preload("res://game/sim/market_standings.gd")
const Session=preload("res://game/sim/market_session.gd")
const Season=preload("res://game/sim/market_season.gd")
const Replay=preload("res://game/sim/market_replay.gd")
const L=preload("res://game/ui/localization.gd")

const NAMES=["Your firm","Price cutter","Quality leader","Steady follower"]
const COLUMNS=["Firm","Price","New orders","Share","Delivered","Open","Cash"]
const STUDENT=0
## The pages that show a round being played: the front page (market_year.gd) and this one.
const PAGES=["market","market_year"]
const MAX_LOTS=8

const MEASURE_NAMES={"profit":"Profit","cash":"Cash","delivery":"On time","quality":"First pass"}

## Where the market is saved. Tests point it at a folder of their own.
static var folder: String="user://market"

static func opening(class_seed: int=0) -> RefCounted:
	var market=Market.new()
	market.class_seed=class_seed
	market.add_firm(1)
	for policy in Rivals.POLICIES: market.add_firm(1,1,policy)
	return market

## G-006: the saved market for the title's Continue card, like a slot's data, when it is newer than `than`; else {}.
static func latest(than: int) -> Dictionary:
	var path: String=folder.path_join("market.save")
	if not FileAccess.file_exists(path) or FileAccess.get_modified_time(path)<=than: return {}
	var saved=Session.read(path)
	if saved==null or not saved.has_all(["firms","step"]) or saved.firms.is_empty(): return {}
	var modified: int=FileAccess.get_modified_time(path)
	var state: Dictionary=Model.migrate_state(saved.firms[STUDENT].model)
	return {"market":true,"modified":modified,"shift":int(saved.step)+1,"saved_at":Time.get_datetime_string_from_unix_time(modified+int(Time.get_time_zone_from_system().bias)*60),"current":state}

## The market lives on the shell, so leaving the page and coming back keeps it. Its store writes it to disk after
## every finished shift step or round, and the first visit after a restart offers it back.
static func ready_market(shell, restart: bool, class_seed: int, then: Callable):
	if not shell.has_meta("market_store"): shell.set_meta("market_store",Session.open_local(folder))
	var store=shell.get_meta("market_store")
	if not restart and not shell.has_meta("market") and store.market!=null:
		offer(shell,store,then)
		return null
	if restart or not shell.has_meta("market"):
		store.market=opening(class_seed)
		store.last={}
		store.rounds=0
		store.running={}
		shell.set_meta("market",store.market)
	return shell.get_meta("market")

static func open(shell, restart: bool=false, notice: String="", class_seed: int=0) -> void:
	var market=ready_market(shell,restart,class_seed,func(): open(shell))
	if market==null: return
	var store=shell.get_meta("market_store")
	var model=market.firms[STUDENT].model
	var busy: bool=shell.has_meta("market_busy")
	# In the page's note, not rows of their own: the shell keeps keyboard focus by row number.
	var note: Array[String]=damage(store)
	note.append(L.f("Shift %d · the market asks for %d orders each shift.",[market.step+1,market.demand]))
	# Said in the note too: it is always in view, the tables scroll.
	if market.step==0: note.append(L.t("Set your price and stock, then press Run next shift."))
	elif not busy and not store.last.is_empty(): note.append(L.f("Last round: you won %d orders, delivered %d and have %s. The full result is at the top of the page.",[store.last.firms[STUDENT].orders,store.last.firms[STUDENT].sales,money(store.last.firms[STUDENT].cash)]))
	elif not busy and market.report.has("firms"):
		var mine: Dictionary=market.report.firms[STUDENT]
		note.append(L.f("Last shift: you won %d orders, delivered %d and have %s. The rivals' results are at the top of the page.",[mine.orders,mine.sales,money(mine.cash)]))
	if busy: note.append(L.f("Round %d is in progress. If the game closes before it ends, the market goes back to the end of shift %d.",[store.rounds+1,store.running.from]))
	elif not store.save_problem.is_empty(): note.append(L.t("This market could not be saved on this computer. You can keep playing, but closing the game loses it."))
	elif market.step>0: note.append(L.f("Saved after shift %d. Finished rounds: %d.",[market.step,store.rounds]))
	shell.show_page("market",L.t("Market"),"\n".join(note))
	shell.page_scroll["market"]=0 # a new result shows its tables
	if not shell.page_focus.has("market"): shell.page_focus["market"]=[-1,1] # the page opens on Run
	# In the bar, always in view (G-171, G-172, G-174): why a decision was refused or how far a round is, and the buttons.
	var said: Label=label(shell,L.dynamic(notice),shell.page_bar)
	said.name="Said"
	said.visible=not notice.is_empty()
	if busy:
		var stop: Button=shell.add_action(L.t("Stop the round after this shift"),func(): shell.set_meta("market_stop",true),false,shell.page_bar)
		stop.pressed.connect(func(): stop.disabled=true)
	var table=GridContainer.new()
	table.name="MarketTable"
	table.columns=COLUMNS.size()
	table.add_theme_constant_override("h_separation",14)
	for column in COLUMNS: cell(table,L.t(column))
	for index in range(market.firms.size()):
		var row: Dictionary=market.report.get("firms",[{},{},{},{}])[index]
		cell(table,L.t(NAMES[index]))
		cell(table,money(row.get("price",market.firms[index].price)))
		cell(table,str(row.get("orders","–")))
		cell(table,"%d%%" % roundi(row.share*100) if row.has("share") else "–")
		cell(table,str(row.get("sales","–")))
		cell(table,str(row.get("open",market.firms[index].model.open_orders())))
		cell(table,money(row.get("cash",market.firms[index].model.s.cash)))
	shell.menu_box.add_child(table)
	# Stage 55/65: unmet at allocation is not later unfulfilled orders, and demand does not move with price.
	if market.report.has("unmet"): label(shell,L.f("Last shift the market asked for %d orders and %d went to no firm. Orders still open are shown under Open.",[market.report.demand,market.report.unmet]))
	if market.report.has("cheap"): label(shell,L.f("Orders from trade accounts that went to the small workshop: %d.",[market.report.cheap]))
	label(shell,L.t("Total demand is fixed each shift: price moves orders between firms, it does not bring more customers. New orders and Share are demand won; Delivered is sales."))
	label(shell,L.t("Customers look at the last three weeks. A firm that is often late loses new orders, and some of them go to no firm."))
	if market.report.has("events"):
		var world: Dictionary=market.report.events
		var late: String=", ".join(world.late.map(func(supplier): return L.t(supplier)))
		if market.class_seed!=0: label(shell,L.f("Class seed %d · last shift: demand %d%% of normal, late suppliers: %s.",[market.class_seed,world.demand_percent,L.t("none") if late.is_empty() else late]))
	if not busy and not store.last.is_empty(): round_table(shell,store.last)
	var stopped: String=market.report.get("firms",[{}])[STUDENT].get("stopped","")
	if not stopped.is_empty(): label(shell,L.dynamic(stopped))
	label(shell,L.t("Your price per order"))
	# A text field and a list, not SpinBox: Tab does not reach a SpinBox. The market refuses a bad price.
	var price=LineEdit.new()
	price.accessibility_name=L.t("Your price per order")
	price.text=str(market.firms[STUDENT].price)
	shell.menu_box.add_child(price)
	label(shell,L.f("Sheet stock to order, in lots of %d (in stock: %d)",[Model.SUPPLY_LOT,model.s.supply.stock[0]]))
	var lots=OptionButton.new()
	lots.accessibility_name=L.t("Lots of sheet stock")
	for count in range(MAX_LOTS+1): lots.add_item(str(count))
	lots.select(Rivals.lots_needed(model))
	shell.menu_box.add_child(lots)
	var fixture=CheckBox.new()
	fixture.text=L.f("Fit a fixture at Assembly (%s)",money(Model.FIXTURE_COST))
	fixture.disabled=not model.s.stations.any(func(station): return station.kind==Model.ASSEMBLY and not station.get("fixture",false))
	shell.menu_box.add_child(fixture)
	var upgrade=OptionButton.new()
	upgrade.accessibility_name=L.t("Machine upgrade")
	upgrade.add_item(L.t("No machine upgrade"))
	for index in range(model.s.stations.size()):
		var station: Dictionary=model.s.stations[index]
		if model.station_level(station)<3:
			upgrade.add_item(L.f("Upgrade %s (%s)",[L.dynamic(model.station_name(station)),money(model.equipment_upgrade_cost(station))]))
			upgrade.set_item_metadata(upgrade.item_count-1,index)
	shell.menu_box.add_child(upgrade)
	label(shell,L.t("Customer markets to pursue. Dropping one stops new orders; orders already taken stay."))
	var results: Array=Market.market_results(model)
	var boxes: Array=[]
	for m in range(Market.MARKETS.size()):
		var terms: Dictionary=Market.MARKETS[m]
		var box=CheckBox.new()
		box.text=L.f("%s · pays %d%% of your price",[L.t(terms.name),terms.percent])
		box.button_pressed=m in market.firms[STUDENT].markets
		boxes.append(box)
		shell.menu_box.add_child(box)
	var strategy=grid(shell,"MarketChoices",["Customer market","Demand last shift","Your orders","Delivered","Sales value","Cost of sales","Contribution"])
	for m in range(Market.MARKETS.size()):
		var row: Dictionary=results[m]
		for text in [L.t(Market.MARKETS[m].name),str(market.report.markets[m].demand) if market.report.has("markets") else "–",str(row.orders),str(row.sold),money(row.revenue),money(row.cost),money(row.contribution)]:
			cell(strategy,text)
	label(shell,L.t("Supplier for a quarter or year round (each shift orders the stock the open orders need)"))
	var supplier=OptionButton.new()
	supplier.accessibility_name=L.t("Supplier for rounds")
	for terms in Model.SUPPLIERS: supplier.add_item(L.t(terms.name))
	shell.menu_box.add_child(supplier)
	# Read the controls when a button is pressed, not now.
	var choices=func() -> Dictionary:
		var asked: Variant=L.typed_whole(price.text)
		var chosen: Dictionary={"price":price.text if asked==null else asked,"quality_spend":Model.FIXTURE_COST if fixture.button_pressed else 0,
			"capacity_change":[],"markets":range(boxes.size()).filter(func(m): return boxes[m].button_pressed)}
		if upgrade.selected>0: chosen.capacity_change.append({"action":"upgrade","station":upgrade.get_selected_metadata()})
		return chosen
	# A refused decision leaves the page as it is, with everything the player chose.
	var refuse=func(why: String):
		said.text=L.dynamic(why)
		said.show()
		shell.update_menu_layout()
	if not busy: shell.add_action(L.t("Run next shift"),func():
		var decision: Dictionary=choices.call()
		decision.material_orders=[]
		for lot in range(lots.selected): decision.material_orders.append({"material":0,"supplier":0})
		var refusal: String=market.submit(STUDENT,market.step,decision)
		if not refusal.is_empty():
			refuse.call(refusal)
			return
		store.last={}
		market.advance(Model.SHIFT_LENGTH)
		Season.count(market)
		store.save_local()
		open(shell),false,shell.page_bar).theme_type_variation="AccentButton"
	for round_kind in [["Play a quarter (%d shifts)",Round.QUARTER_SHIFTS],["Play a year (%d shifts)",Round.YEAR_SHIFTS]]:
		shell.add_action(L.f(round_kind[0],round_kind[1]),func():
			var chosen: Dictionary=choices.call()
			chosen.supplier=supplier.selected
			var refusal: String=Round.problem(market,STUDENT,chosen)
			if not refusal.is_empty():
				refuse.call(refusal)
				return
			play_round(shell,market,chosen,round_kind[1]),busy)
	shell.add_action(L.t("League table"),func(): standings(shell,"profit"),busy)
	shell.add_action(L.t("Restart from the same opening"),func():
		if market.step==0: open(shell,true,"",market.class_seed)
		else: start_over(shell,market.class_seed),busy)

## Nothing on disk changes until the new market runs, so closing the game first still offers the old one.
static func start_over(shell, class_seed: int=0, then: Callable=Callable()) -> void:
	shell.confirm_discard(L.t("Start a new market?"),then if then.is_valid() else func(): open(shell,true,"",class_seed),L.t("The new market replaces the saved one when you run its first shift or round."))

## What happened to a saved market that could not be read. Said once.
static func damage(store) -> Array[String]:
	var lines: Array[String]=[]
	if store.locked: lines.append(L.t("A saved market could not be read or moved aside, so this market will not be saved. Close other programs that use the file, then start the game again."))
	for file in store.kept: lines.append(L.f("A saved market could not be read. The damaged file was kept as %s.",[file]))
	if store.recovered: lines.append(L.t("The backup of your market was loaded. It may be one shift or one round older than your last save."))
	elif not store.kept.is_empty(): lines.append(L.t("There was no backup to load, so this is a new market."))
	store.kept.clear()
	store.recovered=false
	return lines

## The first visit after a restart: the saved market, where it stands, and the choice.
static func offer(shell, store, then: Callable) -> void:
	var note: Array[String]=damage(store)
	note.append(L.f("A saved market is on this computer. Shifts played: %d. Rounds finished: %d.",[store.market.step,store.rounds]))
	if not store.running.is_empty():
		note.append(L.f("The game closed during a round of %d shifts, so that round was not finished. The market is back at the end of shift %d, before that round. Play the round again when you are ready.",[store.running.shifts,store.running.from]))
	shell.show_page("market",L.t("Market"),"\n".join(note))
	shell.add_action(L.t("Resume the saved market"),func():
		store.running={}
		shell.set_meta("market",store.market)
		then.call()).theme_type_variation="AccentButton"
	shell.add_action(L.t("Start a new market"),func(): start_over(shell,0,func():
		ready_market(shell,true,0,then)
		then.call()))

## One shift a frame, so the screen stays live while a round plays. A shift can take over a second, so the round
## waits while any other page or the floor is showing.
static func play_round(shell, market, choices: Dictionary, shifts: int, purchases: bool=true) -> void:
	var store=shell.get_meta("market_store")
	shell.set_meta("market_busy",true)
	shell.remove_meta("market_stop")
	# Written before the round, so a game closed in the middle reopens here and can say a round was lost.
	store.running={"shifts":shifts,"from":market.step}
	store.save_local()
	refresh(shell)
	var before: Array=Round.totals(market)
	var orders: Array=market.firms.map(func(_firm): return 0)
	var asked: int=0
	var refusal: String=""
	var played: int=0
	for n in range(shifts):
		if shell.has_meta("market_replay"): Replay.follow(market,shell.get_meta("market_replay").market,Season.seat(market))
		refusal=Round.shift(market,Season.seat(market),choices,n==0 and purchases)
		if not refusal.is_empty(): break
		asked+=Round.count(market,orders)
		Season.count(market,Season.seat(market))
		played=n+1
		var said: Label=shell.page_bar.get_node_or_null("Said") if shell.screen in PAGES else null
		if said!=null:
			said.text=L.f("Playing the round: shift %d of %d.",[n+1,shifts])
			said.show()
		await shell.get_tree().process_frame
		while not (shell.is_open() and shell.screen in PAGES): await shell.get_tree().process_frame
		if shell.has_meta("market_stop"): break
	shell.remove_meta("market_busy")
	store.running={}
	if refusal.is_empty():
		store.last=Round.result(market,before,orders,asked,played)
		store.rounds+=1
	elif played>0: store.last={}
	store.save_local()
	if shell.screen in PAGES: refresh(shell,refusal)

static func refresh(shell, notice: String="") -> void:
	if shell.screen=="market": open(shell,false,notice)
	else: load("res://game/ui/market_year.gd").open(shell,notice) # it preloads this file

static func round_table(shell, round: Dictionary) -> void:
	label(shell,L.f("Result of the last round, %d shifts:",round.shifts))
	var table=grid(shell,"MarketRound",["Firm","Orders won","Share","Delivered","On time","Sales value","Cost of sales","Cash"])
	for i in range(round.firms.size()):
		var row: Dictionary=round.firms[i]
		for text in [L.t(NAMES[i]),str(row.orders),percent(row.share),str(row.sales),percent(row.on_time),money(row.revenue),money(row.cost),money(row.cash)]:
			cell(table,text)

## The league table (#133): ranked on the measure the course picks, with the others beside it.
static func standings(shell, measure: String) -> void:
	var market=shell.get_meta("market")
	var played: int=market.report.get("rules",market.first_rules)
	var ranked: String=L.f("Ranked on %s after %d shifts, rules version %d, class seed %d. Equal results share a rank.",[L.t(MEASURE_NAMES[measure]),market.step,played,market.class_seed])
	if played!=market.first_rules: ranked=L.f("Ranked on %s after %d shifts, class seed %d. Equal results share a rank. The rules changed from version %d to version %d during this market, so do not compare it with a market played under one version.",[L.t(MEASURE_NAMES[measure]),market.step,market.class_seed,market.first_rules,played])
	shell.show_page("market_standings",L.t("League table"),ranked)
	var table=grid(shell,"MarketStandings",["Rank","Firm","Profit","Cash","On time","First pass"])
	for row in Standings.rank(Standings.rows(market),measure):
		for text in [str(row.rank) if row.rank>0 else "–",L.t(NAMES[row.firm]),money(row.profit),money(row.cash),percent(row.delivery),percent(row.quality)]:
			cell(table,text)
	for other in Standings.MEASURES:
		shell.add_action(L.f("Rank by %s",L.t(MEASURE_NAMES[other]).to_lower()),func(): standings(shell,other),other==measure)
	shell.add_action(L.t("Back to the market"),func(): open(shell))

static func percent(value) -> String:
	return "–" if value==null else "%d%%" % roundi(value*100)

static func grid(shell, name: String, columns: Array) -> GridContainer:
	var table=GridContainer.new()
	table.name=name
	table.columns=columns.size()
	table.add_theme_constant_override("h_separation",14)
	for column in columns: cell(table,L.t(column))
	shell.menu_box.add_child(table)
	for heading in table.get_children(): # a long heading wraps, or the page is wider than a small window in Spanish
		var most: float=heading.get_theme_font_size("font_size")*7.0
		if heading.get_combined_minimum_size().x<=most: continue
		heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		heading.custom_minimum_size.x=most
	return table

static func money(amount) -> String:
	return L.dynamic(Model.dollars(int(amount)))

static func cell(table: GridContainer, text: String) -> void:
	var item=Label.new()
	item.text=text
	table.add_child(item)

static func label(shell, text: String, into: Container=null) -> Label:
	var item=Label.new()
	item.text=text
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	(shell.menu_box if into==null else into).add_child(item)
	return item
