extends "res://tests/test_case.gd"
## ACC-363: the executive Finance desk pages in the real game (main.tscn): quarterly board pack with drill-down and
## export, investment appraisal with realised return from the ledger, and the paired risk trial. Pushed through the
## page links, in English and Spanish.
const L=preload("res://game/ui/localization.gd")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func page(game) -> String:
	return game.report_text.text

func find_link(game, text: String) -> Button:
	for node in game.report_links.get_children():
		if node is Button and node.visible and node.text.begins_with(text): return node
	return null

func press(game, text: String) -> bool:
	var button: Button=find_link(game,text)
	check(button!=null,"the \"%s\" link is shown" % text)
	if button==null: return false
	button.pressed.emit()
	await settle()
	return true

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.open_campaign()
	var menu: VBoxContainer=game.shell.menu_box
	menu.get_node("Sites").get_child(1).pressed.emit()
	menu.get_node("Difficulty").select(1)
	menu.get_node("Difficulty").item_selected.emit(1)
	menu.get_node("Launch").pressed.emit()
	await settle()
	check(game.model.s.has("finance"),"a business starts")
	game.finance_surface.open_desk()
	await settle()
	for name in ["Investment appraisal","Risk register","Board pack","Budget against actual"]: check(find_link(game,name)!=null,"the desk offers "+name)
	# Board pack: commit, evidence, export.
	await press(game,"Board pack")
	check(page(game).contains("Quarter 1") and page(game).contains("On-time share (orders delivered this quarter)"),"the board pack opens with a windowed on-time line")
	await press(game,"Commit targets")
	check(page(game).contains("Frozen targets"),"committing freezes the targets on the page")
	await press(game,"Show evidence")
	check(page(game).contains("EVIDENCE"),"drill-down shows the ledger evidence")
	check(find_link(game,"Export board pack")!=null,"an export link is offered")
	var exported: String=game.finance_surface.BoardPack.export_text(game.model,0)
	check(JSON.parse_string(exported).quarter==0,"the export is the pack as JSON")
	# Budget against actual (#117): no budget this month, freeze next month's, read the page in both states.
	game.finance_surface.open_desk()
	await settle()
	await press(game,"Budget against actual")
	check(page(game).contains("No budget was frozen before this month") and page(game).contains("Month 2 has no budget yet"),"the budget page says there is nothing to compare yet")
	await press(game,"Set month 2 budget")
	check(page(game).contains("Month 2 budget version 1") and game.model.s.budget_book.months.size()==1,"setting next month's budget records version 1")
	game.model.s.minute=game.finance_surface.Budget.MONTH_MINUTES+3
	game.finance_surface.show_budget()
	await settle()
	check(page(game).contains("Budget version 1, frozen when the month began") and page(game).contains("materials: budget $2,000.00"),"the budget page compares the frozen budget with ledger actuals")
	game.model.s.minute=0
	# Appraisal: approve, let time pass, review realised return from the ledger.
	game.finance_surface.show_appraisal()
	await settle()
	var approve: Button=find_link(game,"Approve")
	check(approve!=null,"an approve link is shown")
	approve.pressed.emit()
	await settle()
	check(page(game).contains("Realised return: none yet"),"no realised return before time passes")
	for i in 300: game.model.tick()
	game.finance_surface.show_appraisal()
	await settle()
	check(page(game).contains("Realised from the ledger since minute"),"realised return is read from the ledger")
	await press(game,"Review realised return")
	check(page(game).contains("Review at minute"),"a dated review snapshot is shown")
	# Risk trial.
	game.finance_surface.show_risks()
	await settle()
	check(page(game).contains("PAIRED TRIAL") and page(game).contains("event(s) occurred"),"the paired risk trial is shown")
	# Spanish.
	L.select_locale("es")
	game.localise_toolbar()
	for show in [game.finance_surface.show_board,game.finance_surface.show_appraisal,game.finance_surface.show_risks,game.finance_surface.show_budget]:
		show.call()
		await settle()
		check(not page(game).contains("Realised") and not page(game).contains("PAIRED TRIAL") and not page(game).contains("EVIDENCE:") and not page(game).contains("On-time share") and not page(game).contains("Budget version"),"Spanish page has no English executive text: "+page(game).left(50))
	L.select_locale("en")
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: executive desk %d checks: ACC-363 " % checks)
		quit(0)
	else:
		for f in failures: printerr(f)
		quit(1)
