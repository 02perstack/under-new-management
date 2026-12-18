extends "res://tests/test_case.gd"
## ACC-1265 (#121): sites with their own stock; transfers conserve units and value, post no money, survive a save.
const Model=preload("res://game/sim/simulation.gd")
const Sites=preload("res://game/sim/site_stock.gd")
const SiteMarket=preload("res://game/sim/site_market.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	conserve()
	site_draws_its_own()
	await desk()
	if failures.is_empty(): print("PASS: %d site checks: transfers, conservation, value, reload, a site issues its own stock first, order book page ACC-1265 ACC-1381." % checks)
	else: print("FAIL: %d of %d checks: %s" % [failures.size(),checks,"; ".join(failures)])
	quit(1 if not failures.is_empty() else 0)

func conserve() -> void:
	var model=Model.new()
	model.start_sandbox(0)
	var opened: String=SiteMarket.open_site(model,"canal")
	check(Sites.ids(model)==["central","canal"],"a second premises has a store: "+opened)
	# 100 units at $5 centrally, then 20 of them stand at Canal Road (the #121 fixture).
	model.ensure_material_lots()
	model.s.supply.lots=[] # start from an empty store, not the sandbox opening stock
	model.s.supply.stock=[0,0,0]
	model.s.supply.received=[0,0,0]
	Ledger.open(model.s)
	model.append_material_lot(0,120,"Test stock",model.s.minute)
	model.s.supply.lots[-1].value_cents=60000
	model.s.supply.stock[0]=120
	model.s.supply.received[0]+=120
	Ledger.move(model,600.0,"raw_inventory","equity","adjust")
	var books: String=Ledger.custody_problem(model.s)
	check(Sites.send(model,"central","canal",0,20)=="Transfer sent.","Canal Road is stocked")
	model.s.minute+=Sites.LEAD
	Sites.advance(model)
	check(Sites.release(model,1)=="Transfer released into stock.","and releases it")
	check(Sites.on_hand(model,"central",0)==100 and Sites.on_hand(model,"canal",0)==20,"A holds 100, B holds 20")
	var cash: float=model.s.cash
	var entries: int=model.s.ledger.entries.size()
	var held: int=Ledger.custody(model.s).raw_inventory
	Sites.send(model,"central","canal",0,30)
	check(Sites.on_hand(model,"central",0)==70 and Sites.pending(model,"canal",0,"transit")==30 and Sites.on_hand(model,"canal",0)==20 and Sites.total(model,0)==120,"A 70, transit 30, B 20, total 120")
	check(int(model.s.site_stock.transfers[-1].value)==15000,"30 units carry $150")
	var loaded=Model.new()
	loaded.s=JSON.parse_string(JSON.stringify(model.s))
	check(Sites.valid_state(loaded.s) and Sites.total(model,0)==120,"a transfer on the road survives a save")
	model.s.minute+=Sites.LEAD
	Sites.advance(model)
	check(Sites.on_hand(model,"canal",0)==20 and Sites.pending(model,"canal",0,"held")==30,"arrived stock is not usable before inspection")
	Sites.release(model,2)
	check(Sites.on_hand(model,"canal",0)==50 and Sites.total(model,0)==120,"B has 50, total still 120")
	var before: String=JSON.stringify(model.s)
	check(Sites.release(model,2).contains("not waiting") and Sites.cancel(model,2).contains("Only") and JSON.stringify(model.s)==before,"a repeat receipt changes nothing")
	Sites.send(model,"central","canal",0,60)
	check(Sites.send(model,"central","canal",0,50).contains("does not hold"),"60 then 50 cannot both leave 70 units")
	check(Sites.cancel(model,3)=="Transfer cancelled." and Sites.on_hand(model,"central",0)==70 and Sites.total(model,0)==120,"cancelling returns the units")
	check(Sites.send(model,"canal","central",0,50)=="Transfer sent.","stock comes home")
	model.s.minute+=Sites.LEAD
	Sites.advance(model)
	Sites.release(model,4)
	check(Sites.on_hand(model,"central",0)==120 and Sites.total(model,0)==120,"all 120 units are home again")
	check(model.s.cash==cash and model.s.ledger.entries.size()==entries and Ledger.custody(model.s).raw_inventory==held,"no cash, journal entry or value change")
	check(Ledger.custody_problem(model.s)==books and model.valid_material_lots() and model.state_problem()=="","books and lots agree: "+model.state_problem())
	var file: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(file)=="","the save loads: "+SaveValidation.problem(file))
	var old=Model.new()
	old.start_sandbox(0)
	check(not old.s.has(Sites.KEY) and old.state_problem()=="","a save without sites is valid")

## ACC-1381: a floor issues its own site's store first, and an order can start on that stock alone.
func site_draws_its_own() -> void:
	var model=Model.new()
	model.start_sandbox(0)
	SiteMarket.open_site(model,"canal")
	set_stock(model,0,10)
	Sites.send(model,"central","canal",0,10)
	model.s.minute+=Sites.LEAD
	Sites.advance(model)
	Sites.release(model,1)
	var job: Dictionary=model.s.jobs[0]
	job.bom=[4,0,0]
	check(model.material_shortage(job)=="Sheet stock","the main site cannot use Canal Road's stock")
	SiteMarket.switch(model,"canal")
	check(model.material_shortage(job)=="","Canal Road can")
	model.issue_material(job)
	check(Sites.on_hand(model,"canal",0)==6 and Sites.total(model,0)==6 and model.s.supply.stock[0]==0,"it issued 4 from its own store and none was made or lost")
	check(model.valid_material_lots() and Ledger.custody_problem(model.s)=="","lots and books agree: "+Ledger.custody_problem(model.s))

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func press(game, text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and node.visible and node.text.begins_with(text):
			node.pressed.emit()
			await settle()
			return
	check(false,"the \"%s\" link is shown" % text)

func desk() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.model.start_sandbox(0)
	SiteMarket.open_site(game.model,"canal")
	set_stock(game.model,0,8)
	game.finance_surface.open_desk()
	await settle()
	await press(game,"Sites and stock")
	await press(game,"Send up to")
	check(game.report_text.text.contains("T-01") and game.report_text.text.contains("the firm holds 8"),"the page shows the transfer: "+game.report_text.text)
	game.queue_free()
	await settle()
