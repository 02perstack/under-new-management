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
	await press(game,"Stand by the plan on cash")
	check(page(game).contains("BOARD QUESTIONS") and page(game).contains("Answered on cash: you stood by the plan"),"a board question is answered on the page")
	await press(game,"Show evidence")
	check(page(game).contains("EVIDENCE"),"drill-down shows the ledger evidence")
	check(page(game).contains("Environment (electricity of machines and working equipment only") and page(game).contains("Trade-off per delivered order"),"energy, carbon and scrap sit next to cost and delivery, with the partial scope stated")
	check(find_link(game,"Export board pack")!=null,"an export link is offered")
	var exported: String=game.finance_surface.BoardPack.export_text(game.model,0)
	check(JSON.parse_string(exported).quarter==0 and JSON.parse_string(exported).has("energy_kwh"),"the export is the pack as JSON, environment included")
	# The export opens the real save dialog and writes the same pack to the chosen file.
	await press(game,"Export board pack")
	var dialogs: Array=game.find_children("*","FileDialog",true,false)
	check(dialogs.size()==1 and dialogs[0].file_mode==FileDialog.FILE_MODE_SAVE_FILE and dialogs[0].current_file=="board_pack_quarter_1.json","the export link opens a save dialog named for the quarter")
	if dialogs.size()==1:
		var path: String=ProjectSettings.globalize_path("user://board-pack-desk-test.json")
		dialogs[0].file_selected.emit(path)
		await settle()
		var saved=JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved is Dictionary and saved.quarter==0 and saved.has("scrap_cents"),"the chosen file holds the board pack")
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
	# Standard cost (#137), activity costing (#138) and period observations (#140) pages.
	game.finance_surface.open_desk()
	await settle()
	await press(game,"Standard cost variances")
	check(page(game).contains("No order has a frozen standard yet"),"the standard cost page starts empty")
	await press(game,"Freeze the standard for order")
	check(page(game).contains("standard frozen at minute 0, not delivered yet") and game.model.s.standard_costs.orders.size()==1,"freezing records a standard and the page lists it")
	game.finance_surface.open_desk()
	await settle()
	await press(game,"Activity costing")
	check(page(game).contains("No activity pools were declared"),"the activity page asks for pools")
	var fields: Array=game.report_links.get_children().filter(func(node): return node is SpinBox)
	check(fields.size()==2,"the pool amounts are editable")
	if fields.size()==2: fields[0].value=750
	await press(game,"Declare this week's pools")
	check(page(game).contains("Pools: setups $750, inspections $400") and game.model.s.activity_pools.weeks.size()==1,"the chosen pools are declared and shown")
	game.finance_surface.show_statements()
	await settle()
	check(find_link(game,"Export period observations")!=null,"the statements page offers the observations export")
	await press(game,"Trace a figure")
	await press(game,"Cash")
	check(page(game).contains("Cash, week 1:") and find_link(game,"Export these entries")!=null,"a statement figure opens its journal entries")
	# Department measure (#1292): preview first, adoption beside it.
	game.finance_surface.show_measures()
	await settle()
	check(page(game).contains("Preview of the next") and not game.model.s.has("department_measure"),"the paired preview shows before adoption")
	await press(game,"Adopt: Orders delivered on time")
	check(game.model.s.department_measure=="on_time","the adopted measure is recorded")
	# Turnaround plan (#1294): dated items, a bounded action, the recalculated low point.
	game.model.schedule_station_service(0,int(game.model.s.minute)+30)
	game.finance_surface.show_turnaround()
	await settle()
	check(page(game).contains("DATED PAYMENTS AND RECEIPTS") and page(game).contains("Wages and safety spending cannot be cut"),"the page lists dated items and the protected spending")
	await press(game,"Defer planned service")
	check(page(game).contains("Turnaround plan from minute"),"the chosen plan is shown with its low points")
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
	check(page(game).contains("Realised from the ledger, minutes"),"realised return is read from the ledger")
	await press(game,"Review realised return")
	check(page(game).contains("Review at minute"),"a dated review snapshot is shown")
	check(page(game).contains("this project's own epoch"),"the return is shown for the project's own epoch")
	# Investment portfolio (#1293): select, see the set, remove.
	game.finance_surface.show_portfolio()
	await settle()
	check(page(game).contains("One budget, one installer"),"the portfolio page states the shared limits")
	await press(game,"Add: ")
	check(page(game).contains("1. ") and find_link(game,"Approve the selected set")!=null,"a chosen proposal is listed in order")
	await press(game,"Remove: ")
	check(game.finance_surface.portfolio.is_empty(),"a proposal can be removed")
	# Risk trial.
	game.finance_surface.show_risks()
	await settle()
	check(page(game).contains("PAIRED TRIAL") and page(game).contains("event(s) occurred"),"the paired risk trial is shown")
	await press(game,"Record supplier delay risk")
	check(page(game).contains("20% a period x $1,500") and page(game).contains("No period has closed yet"),"a quantified risk shows its probability, impact and expected value")
	await press(game,"Put the control on R-01 in force")
	check(page(game).contains("control starts in period") or find_link(game,"Put the control")==null,"the control is put in force")
	game.model.s.minute=3*220
	game.model.advance_site_systems()
	game.finance_surface.show_risks()
	await settle()
	check(page(game).contains("period(s): ") and page(game).contains("realised from the ledger"),"after periods close the page shows forecast, realised and the no-control comparison")
	# ACC-1123: the other two operating risks of #126.
	await press(game,"Record key-person risk")
	await press(game,"Record power outage risk")
	check(page(game).contains("Key person away") and page(game).contains("Power outage") and find_link(game,"Record supplier delay risk")==null and game.model.s.risk_register.entries.size()==3,"supplier, key-person and outage risks are each recorded once")
	await press(game,"Put the control on R-02 in force")
	await press(game,"Put the control on R-03 in force")
	# Spanish.
	L.select_locale("es")
	game.localise_toolbar()
	for show in [game.finance_surface.show_board,game.finance_surface.show_appraisal,game.finance_surface.show_risks,game.finance_surface.show_budget,game.finance_surface.show_standard,game.finance_surface.show_activity]:
		show.call()
		await settle()
		check(not page(game).contains("Realised") and not page(game).contains("PAIRED TRIAL") and not page(game).contains("EVIDENCE:") and not page(game).contains("On-time share") and not page(game).contains("Budget version") and not page(game).contains("Activity pools") and not page(game).contains("Standard cost variances"),"Spanish page has no English executive text: "+page(game).left(50))
	L.select_locale("en")
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: executive desk %d checks: ACC-363 " % checks)
		quit(0)
	else:
		for f in failures: printerr(f)
		quit(1)
