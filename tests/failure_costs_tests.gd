extends "res://tests/test_case.gd"
## Failing costs something and is said in time: three bad shifts in a row drive customers away (G-090), a business that runs out of
## money on Hard ends on a page that says so (G-104), and money below zero reads as money below zero (G-036).
const Model=preload("res://game/sim/simulation.gd")
const Progress=preload("res://game/ui/campaign_progress_ui.gd")
const L=preload("res://game/ui/localization.gd")
var game: Node

func run() -> void:
	customers_leave()
	doing_nothing_loses()
	L.install()
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(1440,900)
	await process_frame
	await out_of_money()
	money()
	if failures.is_empty(): print("PASS: failure costs %d checks: a run of bad shifts costs customers and money, one good shift ends it, and running out of money has a clear end." % checks)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func shop(difficulty: int) -> Model:
	var model=Model.new()
	model.start_business(1,difficulty,true)
	return model

## Ends the running shift with every order delivered and this many of them on time, so that no backlog moves the next promises.
func close(model, on_time: int) -> void:
	for job in model.s.jobs:
		if job.status=="Delivered": continue
		job.status="Delivered"
		job.finished=int(job.due)+1
		model.s.completed+=1
	model.s.minute=model.shift_start()+Model.SHIFT_LENGTH
	model.s.late=model.s.completed-on_time

func customers_leave() -> void:
	for difficulty in 3:
		var model=shop(difficulty)
		var name: String=Model.DIFFICULTIES[difficulty]
		for shift in 3:
			close(model,0)
			check((Progress.crisis_line(model)!="")==(shift>0),"%s: the warning comes with the second bad shift, not the first: %s" % [name,Progress.crisis_line(model)])
			model.next_business_shift()
			check(model.s.business.demand_level==("leaving" if shift==2 else "weak"),"%s: after bad shift %d demand is %s" % [name,shift+1,model.s.business.demand_level])
		var orders: Array=model.s.jobs.filter(func(job): return int(job.id)>=int(model.s.business.chapters.current.first_order))
		check(orders.size()==model.demand_orders("leaving") and orders.size()>model.delivery_target(),"%s: fewer orders, but enough to meet the target: %d" % [name,orders.size()])
		check(orders.all(func(job): return int(job.breach_credit)==Model.LEAVING_CREDIT[difficulty]),"%s: each has its credit" % name)
		check(Progress.crisis_line(model).contains("leaving"),"%s: the ticket says so while the shift runs" % name)
		check(model.state_problem().is_empty(),"%s: the state is valid: %s" % [name,model.state_problem()])
		var twin=model.copy_model()
		for job in twin.s.jobs: job.erase("breach_credit")
		for minute in Model.SHIFT_LENGTH-1:
			model.tick()
			twin.tick()
		var late: int=orders.filter(func(job): return job.has("breach_paid")).size()
		check(late>0 and roundi(twin.s.cash-model.s.cash)==late*Model.LEAVING_CREDIT[difficulty],"%s: %d late orders cost their credit once each: $%d" % [name,late,roundi(twin.s.cash-model.s.cash)])
		close(model,model.delivery_target())
		model.next_business_shift()
		check(model.s.business.demand_level!="leaving" and Progress.crisis_line(model)=="","%s: one shift on target ends it" % name)
	var sandbox=Model.new()
	sandbox.start_sandbox(1)
	for shift in 4:
		sandbox.s.minute=sandbox.shift_start()+Model.SHIFT_LENGTH
		sandbox.s.completed=0
		sandbox.next_business_shift()
	check(sandbox.s.business.get("demand_level","")!="leaving","nobody leaves in Sandbox, which has no targets")

## The review earned money with 0 orders on time, and could do nothing for some twelve shifts more.
func doing_nothing_loses() -> void:
	var model=shop(2)
	for shift in 12:
		while not model.shift_ended(): model.tick()
		if model.s.cash<0: break
		model.next_business_shift()
	check(model.s.cash<0 and int(model.s.business.shift)<=10,"a Hard shop nobody runs is out of money by shift 10, it was shift %d with $%d" % [model.s.business.shift,int(model.s.cash)])

func out_of_money() -> void:
	game.next_difficulty=2
	game.shell.launch(1,false)
	game.report_back.pressed.emit()
	await process_frame
	var before: Dictionary=game.alert_snapshot()
	var spent: float=game.model.s.cash+513.0
	game.model.spend(spent,"upkeep")
	check(game.pause_reason(before).contains("no money left"),"the clock stops when the money runs out")
	check(game.pause_reason(before)=="","once in a shift, not each time the balance crosses zero")
	game.refresh()
	check(game.hud.cash_value.text=="-$513" and game.hud.cash_value.get_parent().get_parent().has_theme_stylebox_override("panel"),"the cash box turns red and reads -$513: "+game.hud.cash_value.text)
	game.model.s.minute=game.model.shift_start()+Model.SHIFT_LENGTH
	game.ghost=game.model.copy_model()
	game.show_report()
	await process_frame
	var text: String=game.report_text.text
	check(text.begins_with("THE BUSINESS HAS FAILED") and text.contains("$513.00 below zero"),"the end of the business says so first: "+text.left(120))
	var page: Array=game.report_panel.find_children("*","Label",true,false).filter(func(label): return label.is_visible_in_tree()).map(func(label): return label.text)
	check(not page.any(func(line): return line.contains("Go on to the next shift") or line.contains("BEFORE THE NEXT SHIFT")),"nothing on the page points at a next shift")
	check(game.session_panels.primary_action.visible and game.session_panels.primary_action.text=="Replay from shift opening","the main button plays the shift again")
	for name in ["Load an earlier save","Start a new campaign"]: check(game.report_links.get_children().any(func(link): return link is Button and link.text==name),"and there is a way out: "+name)
	game.next_difficulty=1

func money() -> void:
	check(L.money(-513)=="-$513" and L.money(-1960)=="-$1,960" and L.money(0)=="$0" and L.signed_money(-513)=="-$513","money below zero has its sign in front: "+L.money(-513))
	L.select_locale("es")
	check(L.money(-513).begins_with("-513"),"also in Spanish: "+L.money(-513))
	for text in ["THE BUSINESS HAS FAILED","Start a new campaign","Customers are leaving. Each new order that is late costs you %s. %d orders on time end it."]: check(L.spanish_entry(text)!="","no Spanish for: "+text)
	L.select_locale("en")
