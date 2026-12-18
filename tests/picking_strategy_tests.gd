extends "res://tests/test_case.gd"
## ACC-3060 (#1261): in the real game the manager compares oldest first, earliest expiry first and nearest
## first, picks the shift's orders with the chosen one, and the shift report shows what expired.
const Ledger=preload("res://game/sim/inventory_policy.gd")
const L=preload("res://game/ui/localization.gd")

func press(game, text: String) -> bool:
	for node in game.report_links.get_children():
		if node is Button and node.text==text and not node.is_queued_for_deletion():
			node.pressed.emit()
			return true
	return false

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	if game.shell.is_open(): game.shell.enter_session()
	var surface=game.inventory_surface
	surface.open_ledger()
	check(press(game,"Open the picking shift practice site…"),"a normal game's ledger page offers the picking shift")
	for frame in 3: await process_frame
	if not surface.wave().has("ends"):
		# A running game asks before it is replaced.
		for dialog in game.find_children("*","ConfirmationDialog",true,false):
			if dialog.visible: dialog.confirmed.emit()
		for frame in 3: await process_frame
	check(surface.wave().has("ends"),"the picking shift loads")
	if surface.wave().has("ends"): await play(game,surface)
	L.select_locale("en")
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("PASS: picking strategy %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

func play(game, surface) -> void:
	var page: String=game.report_text.text
	for row in ["oldest first: 18 travel minutes, 4 units expire","earliest expiry first: 22 travel minutes, 0 units expire","nearest first: 6 travel minutes, 10 units expire"]:
		check(row in page,"the preview shows "+row)
	var book: Dictionary=surface.ledger()
	var near: Array=Ledger.pick_order(book,"SEALANT@1",0,"nearest")
	check(near[0].zone=="Near" and near[-1].zone=="Far","nearest first orders lots by walking distance to the outbound bay")
	check(press(game,"Choose nearest first"),"the strategy is a choice on the page")
	check(book.pick_policy=="nearest","the choice is stored")
	var kit: Dictionary=book.duplicate(true)
	var taken: Dictionary=Ledger.reserve(kit,"Kit","SEALANT@1",1,0)
	check(kit.lots[int(taken.reservation.lots[0])].zone=="Near","every reservation follows the stored strategy")
	check(Ledger.ledger_issue(JSON.parse_string(JSON.stringify(book))).is_empty(),"the choice and picks survive a save")
	check(press(game,"Pick the shift's orders: nearest first"),"the picks are made from the page")
	check(int(book.wave.done.travel)==6 and Ledger.ledger_issue(book).is_empty(),"actual travel is recorded and stock reconciles")
	check(not surface.pick_wave().is_empty() and int(book.wave.done.travel)==6,"picks cannot be made twice")
	for minute in 120: game.model.tick()
	check(game.model.s.minute>=120,"the shift runs to the end of the picking window")
	game.report_dialogs.show_report()
	check("10 units expired" in game.report_text.text and "date codes" in game.report_text.text,"the shift report shows what expired and why")
	L.select_locale("es")
	game.report_dialogs.show_report()
	check("10 unidades caducaron" in game.report_text.text,"the result reads in Spanish")
	check(L.dynamic("Picked nearest first: 6 travel minutes, 10 units expire this shift.")=="Surtido lo más cercano primero: 6 minutos de recorrido, 10 unidades caducan en este turno.","action results read in Spanish")
	for message in ["Picking strategy set to nearest first.","This shift's picks are already made.","The picking shift is over.","This site has no outbound picks."]:
		check(L.dynamic(message)!=message,"Spanish for "+message)
