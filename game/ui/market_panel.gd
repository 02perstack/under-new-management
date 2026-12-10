extends RefCounted
## The market screen (#166): the student's firm against three computer rivals, one shift a step.
## It shows Market.report and sends decisions; every market rule lives in game/sim/market.gd.

const Market=preload("res://game/sim/market.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Model=preload("res://game/sim/simulation.gd")
const L=preload("res://game/ui/localization.gd")

const NAMES=["Your firm","Price cutter","Quality leader","Steady follower"]
const COLUMNS=["Firm","Price","New orders","Share","Delivered","Open","Cash"]
const STUDENT=0
const MAX_LOTS=8

static func opening() -> RefCounted:
	var market=Market.new()
	market.add_firm(1)
	for policy in Rivals.POLICIES: market.add_firm(1,1,policy)
	return market

## The market lives on the shell, so leaving the page and coming back keeps it.
## shortcut: not written to disk, add save and load when quarter rounds (#130) make a market long-lived.
static func open(shell, restart: bool=false, notice: String="") -> void:
	if restart or not shell.has_meta("market"): shell.set_meta("market",opening())
	var market=shell.get_meta("market")
	var model=market.firms[STUDENT].model
	shell.show_page("market",L.t("Market"),L.f("Step %d · the market asks for %d orders each shift.",[market.step+1,market.demand]))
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
	var stopped: String=market.report.get("firms",[{}])[STUDENT].get("stopped","")
	for text in [notice,stopped]:
		if not text.is_empty(): label(shell,L.dynamic(text))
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
	shell.add_action(L.t("Run next shift"),func():
		var decision: Dictionary={"price":price.text.to_int() if price.text.is_valid_int() else price.text,"quality_spend":Model.FIXTURE_COST if fixture.button_pressed else 0,
			"capacity_change":[],"material_orders":[]}
		if upgrade.selected>0: decision.capacity_change.append({"action":"upgrade","station":upgrade.get_selected_metadata()})
		for lot in range(lots.selected): decision.material_orders.append({"material":0,"supplier":0})
		var refusal: String=market.submit(STUDENT,market.step,decision)
		if refusal.is_empty(): market.advance(Model.SHIFT_LENGTH)
		open(shell,false,refusal))
	shell.add_action(L.t("Restart from the same opening"),func(): open(shell,true))

static func money(amount) -> String:
	return L.dynamic(Model.dollars(int(amount)))

static func cell(table: GridContainer, text: String) -> void:
	var item=Label.new()
	item.text=text
	table.add_child(item)

static func label(shell, text: String) -> void:
	var item=Label.new()
	item.text=text
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	shell.menu_box.add_child(item)
