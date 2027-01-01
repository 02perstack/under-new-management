extends "res://tests/finance_surface_tests.gd"
## Epic #1519 on the finance desk: each page opens from the desk by mouse and by keyboard, does what its buttons say, fits
## the supported windows in English and Spanish, and leads back to the desk.
const Ledger=preload("res://game/sim/ledger.gd")
const Losing=preload("res://game/sim/losing_order.gd")
const Foreign=preload("res://game/sim/foreign_order.gd")
const Late=preload("res://game/sim/late_payers.gd")
const Purchases=preload("res://game/sim/small_purchases.gd")

const SIZES=[Vector2i(960,600),Vector2i(1440,900),Vector2i(1920,1080)]
## [desk link, page title]
const PAGES=[["Late customers","LATE CUSTOMERS"],["The next six weeks","THE NEXT SIX WEEKS"],["Price and true cost","PRICE AND TRUE COST"],["Insurance","INSURANCE"],["An order from abroad","AN ORDER FROM ABROAD"],["Small purchases","SMALL PURCHASES"]]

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
	await calendar(game)
	await prices(game)
	await cover(game)
	await abroad(game)
	await purchases(game)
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

func calendar(game) -> void:
	await desk(game)
	check(await click_link(game,"The next six weeks") and page(game).contains("WEEK 6 · in"),"six weeks are on the page: "+page(game))
	check(game.report_scroll.find_children("*","Control",true,false).any(func(node): return node.get_script()==preload("res://game/ui/page_chart.gd") and node.is_visible_in_tree()),"and drawn as a chart")
	check(page(game).contains("wages -$") and page(game).contains("orders on the book $"),"wages, bills and payments are named: "+page(game))
	check(await click_link(game,"Count only agreed money") and page(game).contains("FIRST BAD DAY: week ") and page(game).contains("the wages of "),"without new orders the first bad day has a name: "+page(game))
	var choice: Array=links(game).filter(func(text): return text.ends_with(": 1 week(s) later"))
	check(not choice.is_empty() and await keyboard_link(game,choice[0]) and page(game).contains("comes 1 week(s) later: "),"one payment can come later: "+page(game))
	check(await click_link(game,choice[0].replace(": 1 week",": 2 week")) and page(game).contains("comes 2 week(s) later: "),"one more week with each press")
	check(await click_link(game,"Nothing comes later") and not page(game).contains("comes 2 week(s)"),"and back")
	check(await click_link(game,"Pay a wage tax in this business: 20% of the wages, every 10 shifts") and page(game).contains("WAGE TAX · ") and page(game).contains("The rate is invented for the game."),"the tax can be switched on: "+page(game))
	check(await click_link(game,"Ask the tax office for one more week: costs 5% more") and int(game.model.s.business.wage_tax.next)==16,"and put off once")

func prices(game) -> void:
	var model=game.model
	await desk(game)
	check(await click_link(game,"Price and true cost") and page(game).contains("Northline Service · price $") and page(game).contains("true cost $") and page(game).contains("left over $"),"price and true cost stand side by side: "+page(game))
	model.s.business.shift=4
	Losing.next_shift(model)
	model.s.business.shift=1
	game.finance_surface.guard().show_prices()
	await settle()
	check(page(game).contains("A LARGE ORDER: Grand Union Stores offers") and page(game).contains("left over -$"),"the large order stands beside its loss: "+page(game))
	check(await keyboard_link(game,"Refuse the order of Grand Union Stores") and page(game).contains("WHO TOOK IT: Dorn Works") and page(game).contains("You will hear more next shift."),"refused by keyboard: "+page(game))
	Losing.next_shift(model)
	game.finance_surface.guard().show_prices()
	check(page(game).contains("Dorn Works works for Grand Union Stores now."),"the page follows the rival: "+page(game))
	model.s.business.large_order.status="open"
	model.s.business.large_order.told=0
	game.finance_surface.guard().show_prices()
	await settle()
	check(await click_link(game,"Take the order of Grand Union Stores") and page(game).contains("WHO TOOK IT: you"),"or taken by mouse: "+page(game))
	model.s.business.erase("large_order")

func cover(game) -> void:
	await desk(game)
	check(await click_link(game,"Insurance") and page(game).contains("No rare loss happens until you decide."),"nothing happens before a decision: "+page(game))
	check(page(game).contains("Fire · one loss costs $24,000") and page(game).contains("would END THE FIRM") and page(game).contains("would survive"),"a loss that ends the firm is told from one it survives: "+page(game))
	check(page(game).contains("TEN EXAMPLE YEARS with every cover") and page(game).contains("quiet year(s)"),"ten years stand side by side")
	check(await keyboard_link(game,"Insure: Fire") and page(game).contains("TEN EXAMPLE YEARS with your covers") and links(game).has("End the cover: Fire"),"cover is chosen by keyboard: "+page(game))
	var before: String=page(game)
	check(await click_link(game,"Show ten other years") and page(game)!=before,"ten other years can be looked at")
	game.model.Insurance.strike(game.model,"fire")
	game.finance_surface.guard().show_cover()
	check(page(game).contains("Fire · cost $24,000 · the insurer paid $20,000"),"what happened is listed: "+page(game))
	set_cash(game.model,20000)
	game.model.s.business.erase("insurance")

func abroad(game) -> void:
	var model=game.model
	var before: Dictionary=model.s.duplicate(true)
	await desk(game)
	check(await click_link(game,"An order from abroad") and page(game).contains("from shift 2 to shift 8"),"before shift 2 the page says when the order comes: "+page(game))
	model.s.business.shift=2
	game.finance_surface.guard().show_abroad()
	await settle()
	check(page(game).contains("The crown falls by 15% · You $") and page(game).contains("The crown rises by 15%") and page(game).contains("Halvorsen Verk"),"three ways at three rates are compared before the signature: "+page(game))
	check(await keyboard_link(game,"Sign: Half each: half in crowns, half in dollars") and page(game).contains("SIGNED in shift 2"),"signed by keyboard: "+page(game))
	model.s.business.shift=3
	Foreign.next_shift(model)
	var job: Dictionary=model.s.jobs.back()
	game.finance_surface.guard().show_abroad()
	check(page(game).contains("today it is worth $") and page(game).contains("It is not delivered yet."),"the page follows the value of the order: "+page(game))
	model.deliver_order(job)
	model.s.business.shift=5
	model.s.minute=int(job.payment_due)
	model.advance_logistics()
	game.finance_surface.guard().show_abroad()
	check(page(game).contains("PAID at ") and page(game).contains("The three ways at the rate that came, for the same delivery:") and page(game).contains("(your choice)"),"after the payment the three ways are compared at the real rate: "+page(game))
	check(not page(game).contains("You signed for"),"delivered on time, nothing was deducted: "+page(game))
	model.s=before.duplicate(true) # the clock of this check ran past the shift
	# ACC-6417: delivered late, the page explains the deduction, and the chosen way is what really came in.
	for way in Foreign.WAYS:
		model.s.business.shift=2
		Foreign.sign_order(model,way)
		var signed: int=Foreign.price(way,Foreign.rate_now(model))
		model.s.business.shift=3
		Foreign.next_shift(model)
		job=model.s.jobs.back()
		model.s.minute=int(job.due)+1
		model.deliver_order(job)
		var billed: int=int(job.price)
		var told: String="You signed for %s. The invoice is for %s, because the order came late or its date was moved." % [L.money(signed),L.money(billed)]
		game.finance_surface.guard().show_abroad()
		check(billed<signed and page(game).contains(told),"%s: the page explains the invoice: %s" % [way,page(game)])
		model.s.business.shift=5
		model.s.minute=int(job.payment_due)
		model.advance_logistics()
		game.finance_surface.guard().show_abroad()
		var chosen: Array=Array(page(game).split("\n")).filter(func(line): return line.contains("(your choice)"))
		check(page(game).contains(told) and page(game).contains("PAID at ") and chosen.size()==1 and chosen[0].contains(" %s (your choice)" % L.money(int(job.price))),"%s: paid %s: %s" % [way,L.money(int(job.price)),page(game)])
		model.s=before.duplicate(true)

func purchases(game) -> void:
	var model=game.model
	var before: Dictionary=model.s.duplicate(true)
	model.s.class_seed=preload("res://tests/small_purchases_tests.gd").seed_for("taken")
	await desk(game)
	check(await click_link(game,"Small purchases") and page(game).begins_with("Draft: nobody who does this work has reviewed it."),"the page is a draft and says so: "+page(game))
	check(page(game).contains("You cannot close it again."),"that it stays open is said before it is opened: "+page(game))
	check(await click_link(game,"Open a book of small purchases") and page(game).contains("Ordering: Mara") and page(game).contains("Mara can pay for something that never came"),"one person has the three duties, and the page says what that allows: "+page(game))
	for shift in range(2,11):
		model.s.business.shift=shift
		Purchases.next_shift(model)
	game.finance_surface.guard().show_purchases()
	await settle()
	check(page(game).contains("SLIPS OF SHIFT 10") and page(game).contains("paid by Mara") and not page(game).contains("ALWAYS ONE WAY") and find_link(game,"Accuse Mara in front of the crew")==null,"the slips look ordinary, and nobody is under suspicion: "+page(game))
	check(await keyboard_link(game,"Slips of another shift") and page(game).contains("SLIPS OF SHIFT 9"),"older slips open by keyboard")
	check(await keyboard_link(game,"Compare order, delivery note and payment") and page(game).count("ALWAYS ONE WAY")==1 and page(game).contains("a reason to ask, not a proof"),"side by side one kind is always too dear: "+page(game))
	check(await keyboard_link(game,"Ordering: give it to Jules") and page(game).contains("Mara can sign for more than came and pay it."),"two people share three duties, and a gap is left: "+page(game))
	game.finance_surface.guard().show_calendar()
	check(page(game).contains("small purchases -$1,180"),"the calendar counts a whole week of it: "+page(game))
	game.finance_surface.guard().show_purchases()
	await settle()
	check(await keyboard_link(game,"Ask the supplier for its copy") and page(game).contains("The difference arose in the firm."),"the supplier is asked: "+page(game))
	check(await keyboard_link(game,"Ask Mara alone how the slips came about") and page(game).contains("Mara took it. A wage that came nine days late was there first.") and page(game).contains("Paid back: $0."),"the talk finds the wage behind it: "+page(game))
	L.select_locale("es")
	game.finance_surface.guard().show_purchases()
	check(page(game).contains("Lo cogió Mara") and page(game).contains("QUÉ PUEDE SALIR MAL") and not page(game).contains("Ordering"),"the page reads in Spanish: "+page(game))
	L.select_locale("en")
	# ACC-6414: Mara gave the duties away before the first slip and is not named, neither as a suspect nor as cleared.
	model.s.business.erase("purchases")
	model.s.class_seed=preload("res://tests/small_purchases_tests.gd").seed_for("list")
	Purchases.start(model)
	for duty in Purchases.DUTIES: Purchases.give(model,duty,"Jules")
	for shift in range(11,20):
		model.s.business.shift=shift
		Purchases.next_shift(model)
	Purchases.compare(model)
	game.finance_surface.guard().show_purchases()
	await settle()
	check(page(game).contains("ALWAYS ONE WAY") and not page(game).contains("Mara") and not links(game).any(func(text): return text.contains("Mara alone") or text.contains("Accuse")),"nobody who never had the papers is named: "+page(game))
	check(await click_link(game,"Ask the supplier for its copy") and page(game).contains("Nobody in the firm did anything wrong.") and not page(game).contains("Mara"),"the supplier clears everybody: "+page(game))
	model.s=before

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
