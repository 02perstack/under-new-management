extends "res://tests/finance_surface_tests.gd"
## Epic #1519 on the finance desk: each page opens from the desk by mouse and by keyboard, does what its buttons say, fits
## the supported windows in English and Spanish, and leads back to the desk.
const Ledger=preload("res://game/sim/ledger.gd")
const Late=preload("res://game/sim/late_payers.gd")

const SIZES=[Vector2i(960,600),Vector2i(1440,900),Vector2i(1920,1080)]
## [desk link, page title]
const PAGES=[["Late customers","LATE CUSTOMERS"]]

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.launch(1,false)
	await settle()
	check(game.model.is_campaign(),"a campaign is open")
	await late(game)
	await every_page(game)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: cash guard pages %d checks: mouse, keyboard, Spanish and three window sizes." % checks)
	quit(1 if not failures.is_empty() else 0)

func desk(game) -> void:
	game.finance_surface.open_desk()
	await settle()

func every_page(game) -> void:
	for spec in PAGES:
		await desk(game)
		check(await keyboard_link(game,spec[0]) and header(game)==spec[1],"%s opens by keyboard: %s" % [spec[0],header(game)])
		check(await keyboard_link(game,"Finance desk") and header(game)=="FINANCE DESK","and leads back by keyboard")
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.localise_toolbar()
		for window in SIZES:
			root.size=window
			await settle(3)
			await desk(game)
			await fit(game,"the desk %s %s" % [str(window),locale])
			for spec in PAGES:
				await desk(game)
				find_link(game,L.t(spec[0])).pressed.emit()
				await settle(4)
				await fit(game,"%s %s %s" % [spec[0],str(window),locale])
				check(game.report_close.is_visible_in_tree() if "report_close" in game else true,"%s can be closed" % spec[0])
	L.select_locale("en")
	game.localise_toolbar()
	root.size=Vector2i(1440,900)
	await settle(3)

## An order of a named customer, delivered in shift 4 and late for `reason`.
func make_late(game, reason: String) -> Dictionary:
	var model=game.model
	model.s.business.shift=4
	var job: Dictionary=model.s.jobs[0]
	job.customer="Cedar Works"
	for run_seed in 500:
		model.s.class_seed=run_seed
		if Late.reason_for(model,job)==reason: break
	model.deliver_order(job)
	while int(model.s.minute)<int(job.payment_due): model.tick()
	return job

func late(game) -> void:
	await desk(game)
	check(await click_link(game,"Late customers") and page(game).contains("No customer is late now."),"the page opens by mouse and says that nobody is late")
	var job: Dictionary=make_late(game,"trouble")
	await desk(game)
	check(page(game).contains("Late payments: 1 · %s missing" % L.money(int(job.price))),"the desk names the missing money: "+page(game))
	await click_link(game,"Late customers")
	check(page(game).contains("CASH · in the till") and page(game).contains("without a date %s" % L.money(int(job.price))) and page(game).contains("RELATIONSHIP · goodwill +0"),"cash and relationship are shown: "+page(game))
	await click_link(game,"Send a firm letter")
	check(page(game).contains("A hard letter does not fill our account.") and page(game).contains("goodwill -2") and page(game).contains("by -4%"),"the answer and the lost goodwill are shown: "+page(game))
	check(find_link(game,"Send a friendly reminder")==null and find_link(game,"Stop new work until it pays")==null,"the customer gets time to answer")
	while int(game.model.s.minute)<int(job.overdue.next_at): game.model.tick()
	game.finance_surface.guard().show_late()
	await settle()
	check(await keyboard_link(game,"Offer three instalments") and page(game).contains("It promised the money for"),"instalments are offered by keyboard: "+page(game))
	check(page(game).contains("Instalments: $0 of"),"the plan is on the page")
	check(Ledger.balance(game.model,"receivables")==int(game.model.s.finance.receivables)*100,"the books agree")
	L.select_locale("es")
	game.finance_surface.guard().show_late()
	check(page(game).contains("Gracias. Eso sí podemos cumplirlo") and page(game).contains("RELACIÓN"),"the page reads in Spanish: "+page(game))
	L.select_locale("en")
