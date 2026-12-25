extends "res://tests/test_case.gd"
## ACC-2703 (#1217): the finished shift warns of stock and spares the next one lacks, and a purchase shows in cash at once.

const Insights=preload("res://game/ui/report_insights.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.launch(1,false)
	await process_frame
	var model=game.model
	assert(Insights.before_next_shift(model)=="","no warning while the shift is running")
	var minutes: int=0
	while not model.shift_ended() and minutes<3000:
		model.tick()
		minutes+=1
	model.s.supply.stock=[0,0,0]
	model.s.supply.incoming=[]
	for station in model.s.stations:
		station.broken=false
		station.wear=0
	model.s.stations[0].wear=140
	var before: String=JSON.stringify(model.s)
	var warning: String=Insights.before_next_shift(model)
	assert(JSON.stringify(model.s)==before,"reading the warning changed the shift")
	assert(warning.contains("BEFORE THE NEXT SHIFT") and warning.contains("next shift's orders need"),warning)
	assert(warning.contains("has run 140 of the 165 minutes"),warning)
	model.s.stations[0].broken=true
	assert(Insights.before_next_shift(model).contains("has broken down and you have no spare part"))
	# A repair already underway has used the spare: nothing to order.
	model.s.stations[0].service_left=12
	assert(not Insights.before_next_shift(model).contains("spare"),Insights.before_next_shift(model))
	model.s.stations[0].erase("service_left")
	model.s.supply.spares=1
	assert(not Insights.before_next_shift(model).contains("spare"))
	model.s.supply.stock=[999,999,999]
	assert(Insights.before_next_shift(model)=="",Insights.before_next_shift(model))
	# The report leads with ordering while something is short, and with Continue once nothing is.
	game.ghost=null # the test ran the plan alone
	model.s.supply.stock=[0,0,0]
	game.show_report()
	assert(game.session_panels.primary_action.text=="Order what the next shift needs",game.session_panels.primary_action.text)
	assert(game.report_links.get_child(0).text=="Continue to next shift" and game.report_links.get_child(0).visible)
	model.s.supply.stock=[999,999,999]
	game.show_report()
	assert(game.session_panels.primary_action.text=="Continue to next shift",game.session_panels.primary_action.text)
	# ACC-4982: the purchase page says what is short and marks the button that covers it, until enough is on order.
	game.hud_panels.open_inventory()
	assert(game.inventory_text.text.begins_with("The next shift has what it needs"),game.inventory_text.text)
	var way_on: Button=game.inventory_panel.find_child("InventoryBack",true,false)
	assert(way_on.theme_type_variation=="AccentButton" and game.material_buttons[0].theme_type_variation=="")
	model.s.supply.stock=[0,999,999]
	model.s.cash=99999
	game.hud_panels.refresh_inventory()
	assert(game.inventory_stock.text.contains("Sheet stock: next shift's orders need"),game.inventory_stock.text)
	assert(game.inventory_text.text.begins_with("BEFORE THE NEXT SHIFT · $") and not game.inventory_text.text.contains("\n"),"G-100 the total stands first, on one line: "+game.inventory_text.text)
	assert(way_on.theme_type_variation=="" and game.material_buttons[1].theme_type_variation=="")
	# #62: with every material short and a machine down, the orange buttons are in view on a phone when the page opens.
	model.s.stations[0].broken=true
	model.s.supply.spares=0
	model.s.supply.stock=[0,0,0]
	var full: Vector2i=root.size
	for window in [Vector2i(844,390),Vector2i(1440,900)]:
		root.size=window
		for frame in 4: await process_frame
		for locale in ["en","es"]:
			L.select_locale(locale)
			game.inventory_panel.hide()
			game.hud_panels.open_inventory()
			for frame in 8: await process_frame
			var orange: Array=game.material_buttons.filter(func(button): return button.theme_type_variation=="AccentButton")
			var view: Rect2=game.session_panels.inventory_scroll.get_global_rect()
			assert(not orange.is_empty() and game.session_panels.inventory_scroll.scroll_vertical==0,"%s %s: %d orange" % [window,locale,orange.size()])
			for button in orange: assert(view.grow(1.0).encloses(button.get_global_rect()),"%s %s: '%s' at %s is outside %s" % [window,locale,button.text,button.get_global_rect(),view])
			assert(game.inventory_stock.visible and game.inventory_stock.get_index()==orange[-1].get_index()+1 and game.inventory_stock.text.contains(L.t("Sheet stock")),game.inventory_stock.text)
	L.select_locale("en")
	root.size=full
	model.s.stations[0].broken=false
	model.s.supply.spares=1
	model.s.supply.stock=[0,0,999]
	game.hud_panels.open_inventory()
	var lots: int=0
	var places: Array=game.material_buttons.map(func(button): return button.get_index())
	while game.material_buttons[1].theme_type_variation=="AccentButton": game.material_buttons[1].pressed.emit()
	while game.material_buttons[0].theme_type_variation=="AccentButton" and lots<20:
		game.material_buttons[0].pressed.emit()
		lots+=1
		assert(game.material_buttons.map(func(button): return button.get_index())==places,"G-100 a purchase moves no button")
	assert(lots>0 and lots<20 and way_on.theme_type_variation=="AccentButton","%d lots" % lots)
	model.s.supply.incoming=[]
	model.s.supply.stock=[999,999,999]
	# The purchase message and the cash on screen change together.
	game.hud_panels.open_inventory()
	var shown: Label=game.hud.cash_value
	game.refresh()
	var cash: float=model.s.cash
	game.material_buttons[0].pressed.emit()
	assert(model.s.cash<cash)
	assert(shown.text==L.money(int(model.s.cash)),"HUD shows %s, cash is %s" % [shown.text,str(model.s.cash)])
	# One spare part does not cover two machines that are down.
	model.s.supply.stock=[999,999,999]
	model.s.supply.spares=1
	model.s.supply.spare_due=0
	model.s.stations[0].broken=true
	assert(not Insights.before_next_shift(model).contains("spare"),Insights.before_next_shift(model))
	model.s.stations[1].broken=true
	assert(Insights.before_next_shift(model).contains("2 machines have broken down and you have 1"),Insights.before_next_shift(model))
	game.hud_panels.refresh_inventory()
	assert(game.inventory_panel.find_child("SparePartButton",true,false).theme_type_variation=="AccentButton")
	model.s.stations[0].broken=false
	# ACC-4984: a machine that broke yesterday stays down until somebody presses Repair, so the new shift opens on its card.
	game.hud.close_panels()
	model.s.stations[1].broken=true
	model.s.supply.spares=1
	game.business_action("next_business_shift")
	await process_frame
	assert(not model.shift_ended() and game.selected_station==1,str(game.selected_station))
	assert(game.status.text.contains("Press Repair… on its card"),game.status.text)
	var repair: Button=game.hud.machine_actions.get_node("InspectMaintain")
	assert(repair.is_visible_in_tree() and repair.text=="Repair…",repair.text)
	assert(model.service_station(1).begins_with("Repair started"))
	# The part for a second machine comes during the shift: its card opens then.
	model.s.stations[0].broken=true
	model.s.supply.spare_due=model.s.minute+2
	game.set_status("")
	game.running=true
	for frame in 20:
		if int(model.s.supply.spares)==0: game._process(0.31)
	assert(int(model.s.supply.spares)==1 and game.selected_station==0 and game.status.text.contains("Press Repair… on its card"),"%d %s" % [game.selected_station,game.status.text])
	# A page the player has open stays open: only the status line speaks then.
	game.selected_station=1
	game.inventory_panel.show()
	game.set_status("")
	game.point_at_repair(false)
	assert(game.inventory_panel.visible and game.selected_station==1 and game.status.text.contains("Press Repair… on its card"),"%d %s" % [game.selected_station,game.status.text])
	game.running=false
	for key in ["%d machines have broken down and you have %d of the spare parts they need.","%s has broken down and your spare part is here. Press Repair… on its card.","BEFORE THE NEXT SHIFT","%s: next shift's orders need %d. You have %d and %d on order.","%s has broken down and you have no spare part. It stays stopped until you order one and repair it.","%s has run %d of the %d minutes after which it can break down, and you have no spare part.","Order from Materials and purchasing before you continue.","The next shift has what it needs. Go back and continue."]:
		assert(L.spanish_entry(key)!="","no Spanish for: "+key)
	print("PASS: next shift warning")
	quit()
