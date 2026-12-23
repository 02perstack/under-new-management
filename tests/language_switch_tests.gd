extends "res://tests/test_case.gd"

## ACC-4020 (#1004): changing the language in a running session leaves no text of the other language behind. Each
## panel must read the same as it did before the language was changed away and back, and the same as in a fresh game.
const L=preload("res://game/ui/localization.gd")

func read(node: Node, out: Dictionary) -> void:
	if (node is CanvasItem and not node.is_visible_in_tree()) or (node is Window and not node.visible): return
	for key in ["text","tooltip_text","placeholder_text","title","dialog_text"]:
		var value=node.get(key)
		if value is String:
			for line in node.atr(value).split("\n",false): out[line]=true
	if node is OptionButton:
		for index in node.item_count: out[node.atr(node.get_item_text(index))]=true
	for child in node.get_children(true): read(child,out)

func start(locale: String) -> Node:
	var settings=ConfigFile.new()
	settings.set_value("accessibility","locale",locale)
	settings.set_value("player","seen_landing",true)
	settings.save("user://shell_settings.cfg")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.shell.launch(1,true)
	while int(game.model.s.minute)<90: game.model.tick()
	game.refresh()
	return game

## What the player does: the language button on the settings page, then back to the floor.
func choose(game, locale: String) -> void:
	game.shell.open_pause()
	game.shell.open_settings()
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.store_settings()
	game.shell.enter_session()
	await process_frame

func pages(game) -> Dictionary:
	return {"business":game.hud_panels.open_business,"inventory":game.hud_panels.open_inventory,"people":func(): game.hud_panels.open_people(),"report":game.report_dialogs.show_report,
		"cash":game.hud_panels.open_cash_outlook,"finance":game.finance_surface.open_desk,"people desk":game.people_surface.open_desk,"safety desk":game.operations_desk.open_desk,
		"machines":game.hud_panels.open_machine_overview,"production":func(): game.production_surface.open(0),"products":game.product_panel.open,"field guide":game.help_panel.show,
		"save":func(): game.open_save_panel(false),"catalogue":game.open_build_catalogue,"blueprints":game.blueprint_panel.open_blueprints}

func collect(game) -> Dictionary:
	var out: Dictionary={}
	for name in pages(game):
		game.set_status("")
		pages(game)[name].call()
		for frame in 3: await process_frame
		out[name]={}
		read(game,out[name])
		game.hud.close_panels()
		game.build_catalogue.hide()
		game.blueprint_panel.hide()
		game.placement_tool.set_build_mode(false)
	return out

func same(left: Dictionary, right: Dictionary, what: String) -> void:
	for name in left:
		var extra: Array=right[name].keys().filter(func(line): return not left[name].has(line))
		check(left[name].size()>10 and extra.is_empty(),"%s, %s: %s" % [what,name," | ".join(extra.slice(0,8))])

func run() -> void:
	L.install() # as in a second game of one session, where Spanish is already known while the panels are built
	TranslationServer.set_locale("es")
	var game=await start("es")
	var spanish: Dictionary=await collect(game)
	check(game.business_panel.find_children("Group BUYING","Label",true,false)[0].text=="BUYING","a panel that is built once keeps its English key")
	game.set_status("Your shop is open. Press Run to start the shift, or click a machine to see what it does.")
	game.hud_panels.open_business()
	await choose(game,"en")
	check(not game.business_panel.visible and game.status.text.is_empty(),"a page and a message written in the old language close")
	var english: Dictionary=await collect(game)
	await choose(game,"es")
	same(spanish,await collect(game),"Spanish again")
	await choose(game,"en")
	same(english,await collect(game),"English again")
	game.queue_free()
	await process_frame
	game=await start("en")
	same(await collect(game),english,"English after Spanish")
	await choose(game,"es")
	same(spanish,await collect(game),"Spanish after English")
	L.select_locale("en")
	if failures.is_empty(): print("PASS: ACC-4020 language switch, %d checks." % checks)
	quit(0 if failures.is_empty() else 1)
