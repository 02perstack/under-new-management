extends SceneTree
## ACC-138: the 15% bid floor caps the whole quoted cut. Weak demand (-4%), a customer at the
## relationship floor (-15%) and relaxed terms (-5%) used to stack to 22.5%; the quote now stops at
## 85% of list. Smaller combinations keep their exact product, and a booked bid carries the floor.
## ACC-138 also checks a customer at the floor, who books only relaxed terms, under every demand level.
## ACC-139: simulation events, traces and action results with money use grouped "$1,250" text and
## translate to Spanish locale money ("1250 $", "12.000 $") through L.dynamic, with no untranslated part.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const L=preload("res://game/ui/localization.gd")

var failures: Array[String]=[]

func _initialize() -> void:
	bid_floor_caps_the_combined_cut()
	money_events_are_grouped_and_translated()
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: bid floor caps weak demand + floor standing + relaxed terms at 15%; simulation money events are grouped and translate to Spanish money.")
	quit(1 if not failures.is_empty() else 0)

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func bid_floor_caps_the_combined_cut() -> void:
	for index in Model.BID_CUSTOMERS.size():
		var list: int=int(Model.BID_CUSTOMERS[index].price)
		var floor_price: int=roundi(list*0.85)
		for level in ["weak","steady","strong"]:
			var model=Model.new()
			model.start_business(1)
			model.s.business.demand_level=level
			var customer: String=Model.BID_CUSTOMERS[index].name
			# Six late deliveries: the standing cut is at the -15% floor and only relaxed terms book.
			model.s.business.customer_delivery={customer:{"delivered":6,"on_time":0}}
			var standing: Dictionary=Wellbeing.customer_standing(model,customer)
			check(int(standing.price_percent)==Wellbeing.PRICE_FLOOR_PERCENT and standing.relaxed_only,"precondition: %s at the floor, relaxed only" % customer)
			var relaxed: Dictionary=model.quoted_bid(index,true)
			check(relaxed.price==floor_price,"%s %s demand, floor standing, relaxed: $%d is the 15%% floor $%d" % [customer,level,relaxed.price,floor_price])
			check(int(relaxed.due)==int(Model.BID_CUSTOMERS[index].due)+int(standing.due_change)+25,"%s relaxed terms still add 25m" % customer)
			var strict: Dictionary=model.quoted_bid(index,false)
			check(strict.price>=floor_price,"%s %s strict quote never below the floor" % [customer,level])
			check(model.book_bid(index,true).contains("booked") and int(model.s.business.booked_bid.price)==floor_price,"%s booked bid carries the floored price" % customer)
			check(Save.check_state(model.s) and model.validate_state(),"%s %s booked state validates" % [customer,level])
		# Below the floor the cuts keep their product: weak demand and relaxed terms for a new customer.
		var fresh=Model.new()
		fresh.start_business(1)
		fresh.s.business.demand_level="weak"
		var expected: int=roundi(roundi(list*0.96)*0.95)
		check(fresh.quoted_bid(index,true).price==expected,"new customer, weak demand, relaxed: $%d (cut under 15%% unchanged)" % expected)
		check(expected>floor_price,"control: that combination is above the floor")

func money_events_are_grouped_and_translated():
	check(Model.dollars(12000)=="$12,000" and Model.dollars(1250)=="$1,250" and Model.dollars(-300)=="-$300" and Model.dollars(0)=="$0","grouped dollar text")
	var model=Model.new()
	model.start_business(1)
	var samples: Array=[]
	samples.append(model.buy_material(0))
	model.s.cash=100
	samples.append(model.request_bridge_funding())
	samples.append(model.schedule_station_service(0,model.s.minute+5))
	samples.append_array(model.s.events.slice(0,3))
	var composed: Array=[
		"Lead purchasing limit: %s per shift." % Model.dollars(1600),
		"Scrapped 8 unissued units from lot 3. Standard material value: %s." % Model.dollars(1240),
		"Returned 6 units from lot 2 to Express. Supplier credit: %s." % Model.dollars(1050),
		"Delivered on time. Invoiced %s, payable at 180m." % Model.dollars(1550),
		"Delivered late. Invoiced %s, payable at 210m." % Model.dollars(12400),
		"Customer return accepted. Refunded %s. Returned goods are written off." % Model.dollars(980),
		"Customer return accepted. Cancelled %s receivable. Returned goods are written off." % Model.dollars(2350),
		"Customer paid %s." % Model.dollars(1318),
		"Riley ordered Sheet stock for %s to cover booked work." % Model.dollars(1200),
		"Riley ordered Electrical kits for %s to cover booked work. Purchasing backup for Sam." % Model.dollars(640),
		"Bridge funding requires cash below %s." % Model.dollars(Model.BRIDGE_RESERVE),
		"Repaid %s of emergency funding." % Model.dollars(3100),
		"Expansion benefits reviewed: 7 on time, %s closing cash." % Model.dollars(18450),
		"Expansion needs trust 2/6 and %s." % Model.dollars(12000),
		"Relocated station (%s)." % Model.dollars(100),
		"Installed Welding (%s)." % Model.dollars(1250),
		"Installed Cutting ($12000).",
		"Dismantled Assembly. Resale credit: %s." % Model.dollars(300),
		"Northline Service · %s · due 95m into next shift · paid 10m after delivery" % Model.dollars(1318),
	]
	samples.append_array(composed)
	for text in samples:
		check(text.contains("$"),"sample carries money: "+text)
		check(not RegEx.create_from_string("\\$\\d{4}").search(text) or text.contains("$12000"),"English money is grouped: "+text)
		var misses: Array[String]=L.untranslated_parts(text)
		misses.erase("Northline Service")  # a customer name stays as written
		check(misses.is_empty(),"Spanish covers \"%s\" (missing %s)" % [text,str(misses)])
	L.install()
	L.select_locale("es")
	var money_shape=RegEx.create_from_string("\\$\\d|\\d,\\d{3}")
	for text in samples:
		var spanish: String=L.dynamic(text)
		check(spanish!=text and not money_shape.search(spanish),"Spanish money for \"%s\": %s" % [text,spanish])
	check(L.dynamic("Received $5,000 emergency funding. Surplus cash repays it at shift close.")=="Recibidos %s de financiación de emergencia. El excedente de caja la devuelve al cerrar el turno." % L.money(5000),"emergency funding line in Spanish")
	check(L.dynamic("012m  Installed Welding ($12,000).")=="012m  Instalado: %s (%s)." % [L.t("Welding"),L.money(12000)],"event prefix and five-digit grouping: "+L.dynamic("012m  Installed Welding ($12,000)."))
	check(L.dynamic("Customer paid $1,250.")=="El cliente pagó %s." % L.money(1250) and L.money(1250).begins_with("1250"),"four digits stay ungrouped in Spanish")
	check(L.dynamic("Installed Cutting ($12000).").ends_with("(%s)." % L.money(12000)),"ungrouped site placement money is grouped in Spanish")
	check(L.dynamic("Repaid $1,234,567 of emergency funding.").contains(L.money(1234567)),"seven digits group twice")
	for amount in [0,7,950,1250,9999,12000,250000,1234567]:
		check(L.dynamic("Customer paid %s." % Model.dollars(amount))=="El cliente pagó %s." % L.money(amount),"pattern money equals L.money for %d" % amount)
