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
	surface.show_dock()
	check(game.report_links.get_children().any(func(node): return node is Button and node.text.begins_with("Open the picking shift practice site")),"the dock page offers the same way in")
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
	slotting(book)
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
	surface.open_ledger()
	check("SLOTTING" in game.report_text.text,"the ledger page shows slotting once picks are logged: "+game.report_text.text.substr(maxi(0,game.report_text.text.find("OUTBOUND PICKS")),700))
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

## #1264: picks per item, a slotting preview with current and proposed travel, and a swap whose displaced lot pays the longer walk.
func slotting(book: Dictionary) -> void:
	var slot: Dictionary=book.duplicate(true)
	for count in 3: Ledger.log_move(slot,"pick",3,1,"Far","Bay",0)
	for count in 2: Ledger.log_move(slot,"pick",0,1,"Middle","Bay",0)
	var counts: Dictionary=Ledger.picks_per_item(slot)
	check(int(counts.get("ADHESIVE@1",0))==3 and int(counts.get("SEALANT@1",0))==2,"picks are counted per item from the movement log")
	var easy: Dictionary=Ledger.slotting_preview(slot,"ADHESIVE@1","Near","Bay")
	check(not easy.has("error") and int(easy.travel_new)<int(easy.travel_now) and int(easy.minutes_saved)==3*(int(easy.travel_now)-int(easy.travel_new)) and easy.displaced.is_empty(),"the preview shows travel now and proposed, and the minutes saved")
	Ledger.zone(slot,"Near").capacity=14
	var swap: Dictionary=Ledger.slotting_preview(slot,"ADHESIVE@1","Near","Bay")
	check(not swap.has("error") and swap.displaced.item=="SEALANT@1" and int(swap.displaced.travel_new)>int(swap.displaced.travel_now) and int(swap.minutes_added)>0,"a full zone displaces another item, which pays the longer walk: "+JSON.stringify(swap))
	var applied: Dictionary=Ledger.slot_item(slot,"ADHESIVE@1","Near","Bay",0)
	check(not applied.has("error") and Ledger.lot(slot,int(swap.displaced.lot)).to_zone==swap.from and Ledger.ledger_issue(slot).is_empty(),"the swap goes through move and the ledger still reconciles: "+JSON.stringify(applied))
	check(Ledger.slotting_preview(slot,"NOPE","Near","Bay").has("error"),"an unstocked item is refused")
