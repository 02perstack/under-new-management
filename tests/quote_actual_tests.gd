extends "res://tests/test_case.gd"
## Model acceptance (headless): ACC-220 bid preview and quote versus actual, ACC-221 cash
## forecast, ACC-222 competing investments, ACC-223 commissioning project, ACC-224 integrated plan,
## ACC-225 daily management meeting, ACC-226 order economics, decision effects and balanced review.

const Model=preload("res://game/sim/simulation.gd")
const Quote=preload("res://game/sim/quote_model.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const Save=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func _initialize() -> void:
	preload("res://game/sim/simulation.gd").check_every_minute=true # HC-43: every simulated minute keeps every state rule
	bid_preview_and_actual()
	minutes_per_step()
	cash_forecast()
	investments()
	commissioning()
	baseline_and_stop()
	variation()
	shared_installer()
	open_plan()
	realised_benefit()
	integrated_plan()
	daily_meeting()
	economics_and_review()
	spanish()
	print("Quote and actual: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: bid preview, quote versus actual, cash forecast, competing investments, commissioning projects, integrated plan, daily management, order economics and balanced review.")
	quit(1 if not failures.is_empty() else 0)

## The commercial_tests.gd feasible fixture: enough material, a high WIP cap and one-minute machines.
func prepared():
	var model=Model.new()
	model.start_business(1)
	model.s.cap=24
	set_stock(model,0,80)
	for station in model.s.stations: station.process_minutes=1
	return model

## Every step of a planned route has its own minutes; the quote used the current step's for all of them.
func minutes_per_step() -> void:
	var model=prepared()
	var job: Dictionary=model.new_order(0,0)
	job.merge({"route":[0,1,0],"route_index":0,"stage":0,"operation_minutes":[12,7,4]},true)
	check(Quote.operation_minutes(model,job).map(func(row): return int(row.minutes))==[12,7,4],"each step of a route is quoted at its own minutes")
	job.route_index=1
	job.stage=1
	check(Quote.operation_minutes(model,job).map(func(row): return int(row.minutes))==[7,4],"and only the steps still to do")

func saved_ok(model) -> bool:
	return model.validate_state() and Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s))))

# ---------------------------------------------------------------- ACC-220 (PX-057, AUD-09)

## quote_actual_tests.gd:bid_preview_and_actual
func bid_preview_and_actual() -> void:
	var model=prepared()
	var before: Dictionary=model.s.duplicate(true)
	var estimate: Dictionary=Quote.preview(model,0)
	check(not estimate.has("error"),"the preview runs: "+str(estimate.get("error","")))
	if estimate.has("error"): return
	check(model.s==before,"the preview leaves the business unchanged")
	check(estimate.stages.size()==3 and estimate.labour.minutes==estimate.stages.reduce(func(sum,line): return sum+int(line.minutes),0),"labour is the sum of the operation minutes")
	check(estimate.labour.setup_minutes==3*Model.CHANGEOVER_TIME and estimate.labour.cost==roundi((estimate.labour.minutes+estimate.labour.setup_minutes)*estimate.labour.wage_per_minute),"setups and labour cost at the crew rate")
	for line in estimate.stages:
		check(line.with_bid==line.committed+line.minutes+Model.CHANGEOVER_TIME and line.capacity==Model.SHIFT_LENGTH*model.s.stations.filter(func(st): return st.kind==line.kind).size(),"%s machine load: committed, with the bid and capacity" % line.stage)
		check(line.qualified.size()==model.s.workers.filter(func(w): return line.kind in w.skills).size(),"%s qualified people" % line.stage)
	check(estimate.materials.size()==1 and estimate.materials[0].material=="Sheet stock" and estimate.materials[0].units==2 and estimate.material_cost==2*Model.MATERIAL_PRICES[0],"materials: two units of sheet stock")
	check(estimate.materials[0].short==0 and estimate.purchase==0,"stock covers the bid without a purchase")
	check(estimate.delivery>=0 and estimate.delivery_range==[estimate.delivery,estimate.delivery],"projected delivery with no uncertainty spread")
	check(estimate.cash.receipt_at==estimate.delivery+estimate.term and estimate.cash.spend_before_receipt==estimate.purchase+estimate.labour.cost,"cash: spend before the receipt and the receipt minute")
	check(estimate.margin==estimate.price-estimate.material_cost-estimate.labour.cost,"margin")
	var worn=model.copy_model()
	worn.s.stations[0].wear=Model.SERVICE_INTERVAL
	set_stock(worn,0,0)
	var risky: Dictionary=Quote.preview(worn,0)
	check(not risky.has("error") and risky.risks.any(func(line): return line.contains("due service")),"a worn machine is an uncertainty: "+str(risky.get("risks",[])))
	check(not risky.has("error") and (risky.delivery<0 or risky.delivery_range[1]==risky.delivery_range[0]+Model.REPAIR_TIME),"a worn machine widens the delivery range by a repair")
	check(not risky.has("error") and risky.materials[0].short==2 and risky.purchase==model.material_quote(0,0),"no stock: one lot to buy at the standard quote")
	check(Quote.book(model,0).begins_with("Customer commitment"),"booking with the estimate")
	check(model.s.business.booked_bid.quote.price==estimate.price and model.s.business.booked_bid.quote.delivery==estimate.delivery,"the estimate is kept with the booked bid")
	check(saved_ok(model),"a booked quote saves")
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	var job: Dictionary=model.s.jobs.back()
	check(job.has("quote") and job.quote.released_at==model.shift_start() and job.labour_minutes==0,"the released order carries the estimate")
	var counted: int=0
	while not model.shift_ended() and not job.has("paid_at"):
		for worker in model.s.workers:
			if worker.job==job.id and worker.task=="Processing": counted+=1
		model.tick()
	check(job.status=="Delivered" and job.has("paid_at"),"the quoted order is delivered and paid: "+job.status)
	check(job.labour_minutes==counted and counted>0,"the live tick counts the labour actually spent (%d of %d)" % [job.labour_minutes,counted])
	var actual: Dictionary=Quote.reconcile(model,job)
	check(not actual.has("error") and actual.rows.size()==6,"quote versus actual has six rows")
	if actual.has("error"): return
	for row in actual.rows:
		check(row.estimate+row.variance==row.actual,"%s: estimate + variance = actual" % row.name)
		check(row.variance==0 or row.explanation!="As quoted.","%s variance is explained: %s" % [row.name,row.explanation])
	check(actual.reconciles,"the margin variance is the price change less the labour and material changes")
	check(actual.receipt_at==job.paid_at-job.quote.released_at,"the actual receipt minute")
	check(saved_ok(model),"a delivered quoted order saves")
	var damaged: Dictionary=model.s.duplicate(true)
	damaged.jobs.back().labour_minutes=-1
	check(not Save.check_state(damaged),"negative labour minutes are rejected")
	damaged=model.s.duplicate(true)
	damaged.jobs.back().quote.erase("margin")
	check(not Save.check_state(damaged),"an incomplete estimate is rejected")

# ---------------------------------------------------------------- ACC-221 (PX-059)

## quote_actual_tests.gd:cash_forecast
func cash_forecast() -> void:
	var model=Model.new()
	model.start_business(1)
	model.toggle_release_pause()
	model.tick()
	var first: Dictionary=model.s.jobs[0]
	first.payment_term=150
	model.deliver_order(first)
	var station: Dictionary=model.s.stations[0]
	check(model.schedule_station_service(0,model.s.minute+5).contains("planned"),"a planned service")
	set_cash(model,260.0)
	var forecast: Dictionary=CashOutlook.forecast(model)
	check(forecast.earned==first.price and forecast.invoices.size()==1 and not forecast.invoices[0].paid,"earned revenue counts the invoice raised on delivery")
	check(forecast.received==0 and forecast.scheduled_receipts.size()==1 and forecast.scheduled_receipts[0].minute==first.payment_due,"receipts are separate: none yet, one scheduled")
	var kinds: Array=forecast.payments.map(func(row): return row.kind)
	check("payroll" in kinds and "carrying" in kinds and "service" in kinds,"upcoming payments: payroll, carrying and the planned service")
	var shortage: Dictionary=forecast.shortage
	check(not shortage.is_empty(),"a shortage is forecast")
	if shortage.is_empty(): return
	var replay=model.copy_model()
	while replay.s.cash>=0.0 and not replay.shift_ended(): replay.tick()
	check(replay.s.minute==shortage.minute,"the shortage date matches the simulation (%d vs %d)" % [shortage.minute,replay.s.minute])
	# By minute ~50 the $120 service outweighs about $100 of payroll: the largest outflow leads the cause.
	check(shortage.cause.begins_with("planned service of $%d" % Model.SERVICE_COST) and shortage.cause.contains("receipt ($%d) arrives at minute %d" % [first.price,first.payment_due]),"the cause names the outflow and the late receipt: "+shortage.cause)
	var actions: Array=shortage.actions.map(func(row): return row.kind)
	check("bridge" in actions and "defer_service" in actions and "terms" in actions,"actions: bridge, defer the service, payment terms: "+str(actions))
	check(shortage.actions.any(func(row): return row.kind=="defer_service" and row.text.contains(model.station_name(station))),"the service action names the machine")
	check(shortage.actions.any(func(row): return row.kind=="bridge" and row.covers),"the bridge covers the shortfall")
	model.s.business.bridge_used=true
	check(not CashOutlook.forecast(model).shortage.actions.any(func(row): return row.kind=="bridge"),"a used bridge is no longer offered")
	set_cash(model,20000.0)
	check(CashOutlook.forecast(model).shortage.is_empty(),"no shortage with enough cash")
	# Audit B: the forecast offers the bridge exactly when request_bridge_funding would grant it.
	model.s.business.bridge_used=false
	var cases: Dictionary={"workplace":[260.0,"workplace",false],"campaign $3000":[3000.0,"campaign",false],"campaign $2000":[2000.0,"campaign",false],
		"sandbox":[260.0,"sandbox",false],"bridge used":[260.0,"campaign",true]}
	for name in cases:
		var variant=model.copy_model()
		set_cash(variant,cases[name][0])
		variant.s.mode=cases[name][1]
		variant.s.business.bridge_used=cases[name][2]
		var offered: bool=CashOutlook.bridge_offered(variant)
		check(offered==variant.copy_model().request_bridge_funding().begins_with("Received"),"%s: the bridge offer matches acceptance" % name)
		check(offered==(name=="campaign $2000"),"%s: offered only to a campaign below the reserve" % name)
	var workplace=model.copy_model()
	set_cash(workplace,260.0)
	workplace.s.mode="workplace"
	check(not CashOutlook.forecast(workplace).shortage.actions.any(func(row): return row.kind=="bridge"),"a workplace shortage offers no bridge")

# ---------------------------------------------------------------- ACC-222 (PX-056, MF-038)

## quote_actual_tests.gd:investments
func investments() -> void:
	var model=Model.new()
	model.start_business(1)
	var rows: Array=Capital.options(model)
	check(rows.map(func(row): return row.id)==Capital.KINDS,"repair, replace, buy, lease and second shift are compared")
	var kind: int=rows[0].kind
	var buy: Dictionary=Capital.option(rows,"buy")
	var lease: Dictionary=Capital.option(rows,"lease")
	check(buy.spend=="capital" and buy.cash_now==Model.PRICES[kind] and buy.capacity_minutes==Model.SHIFT_LENGTH and buy.machines_after==2,"buying is capital spending that adds a shift of capacity and a second machine")
	check(lease.spend=="operating" and lease.cash_now==lease.per_shift and lease.capacity_minutes==Model.SHIFT_LENGTH,"leasing is an operating expense each shift")
	check(Capital.option(rows,"second_shift").cash_now==0 and Capital.option(rows,"second_shift").per_shift>0 and Capital.option(rows,"second_shift").machines_after==1,"a second shift costs wages each shift without adding machines")
	check(Capital.option(rows,"repair").spend=="operating" and Capital.option(rows,"replace").spend=="capital","repair is operating expense, replacement is capital")
	for row in rows:
		check(row.protects.begins_with("Order") and not row.resilience.is_empty() and row.commissioning.has("downtime") and not row.hits.is_empty(),"%s names its protected promise, resilience, commissioning and cost timing" % row.id)
	var compared: Dictionary=Capital.compare(model,"buy","lease",4000)
	check(compared.viable==[true,true],"both are viable under a $4,000 budget")
	var expected: int=-1
	for shift in range(1,25):
		if (buy.cash_now<lease.cash_now)!=(buy.cash_now+buy.per_shift*shift<lease.cash_now+lease.per_shift*(shift-1)) and expected<0: expected=shift
	check(compared.crossover_shift==expected and expected>1,"the lease is cheaper now and dearer from shift %d" % expected)
	check(compared.lines.size()==3 and compared.lines[0].contains("capital") and compared.lines[1].contains("operating"),"the comparison explains both options and the crossover")
	check(Capital.compare(model,"buy","lease",buy.cash_now-1).viable==[false,true],"a smaller budget rules out the purchase")

# ---------------------------------------------------------------- ACC-223 (PX-060)

## quote_actual_tests.gd:commissioning
func commissioning() -> void:
	var model=Model.new()
	model.start_business(1)
	var kind: int=Capital.constraint(model).kind
	var owner: String=model.s.workers.filter(func(w): return kind in w.skills)[0].name
	check(Capital.plan_project(model,"repair",owner).has("error"),"a repair is not a commissioning project")
	var project: Dictionary=Capital.plan_project(model,"buy",owner)
	check(project.get("state","")=="planned" and project.owner==owner and project.acceptance.trial_minutes==Capital.TRIAL_MINUTES,"a planned capability project with an owner and acceptance criteria")
	var ready: Array=Capital.readiness(model,project)
	check(ready.map(func(row): return row.check)==["owner","funds","equipment","operator","installation","downtime"],"readiness: owner, funds, equipment, operator, installation and downtime")
	check(not ready[2].ready and Capital.launch(model,project.id).contains("machines working"),"launch waits for the new machine")
	var placed: bool=false
	for y in range(model.site_height()):
		for x in range(model.site_width()):
			if placed: break
			var count: int=model.s.stations.size()
			model.place(kind,Vector2i(x,y))
			placed=model.s.stations.size()>count
	check(placed,"a second machine is placed")
	install(model,project)
	check(Capital.readiness(model,project).all(func(row): return row.ready),"every readiness check is met")
	check(Capital.launch(model,project.id).contains("launched") and project.state=="proving","the project launches and starts proving")
	prove(model,project,"accept")
	check(project.state=="proven" and project.proven_at>=project.launched_at,"the capability is proven in operation")
	check(Capital.review(model,project.id).has("error"),"the benefit is reviewed after a later shift")
	check(saved_ok(model),"a proven project saves")
	while not model.shift_ended(): model.tick()
	if model.s.cash<0: model.request_bridge_funding()
	model.next_business_shift()
	for minute in 60: model.tick()
	var review: Dictionary=Capital.review(model,project.id)
	check(not review.has("error") and project.state=="reviewed" and review.after>0.0 and review.text.contains("after"),"the post-launch review compares worked minutes: "+str(review))
	check(saved_ok(model),"a reviewed project saves")
	var damaged: Dictionary=model.s.duplicate(true)
	damaged.capital.projects[0].state="finished"
	check(not Save.check_state(damaged),"an unknown project state is rejected")

# ---------------------------------------------------------------- ACC-3520 (#1274)

## A planned "buy" project of the constraint stage with its machine placed.
func project_with_machine(model) -> Dictionary:
	var kind: int=Capital.constraint(model).kind
	var project: Dictionary=Capital.plan_project(model,"buy",model.s.workers.filter(func(w): return kind in w.skills)[0].name)
	place_machine(model,kind)
	install(model,project)
	return project

## The first qualified worker installs, through the ticks it takes.
func install(model, project: Dictionary) -> void:
	for index in model.s.workers.size():
		if int(project.kind) in model.s.workers[index].skills:
			Capital.book_installer(model,project.id,index,int(model.s.minute))
			break
	while Capital.install_open(project) and not model.shift_ended(): model.tick()

func place_machine(model, kind: int) -> void:
	for y in range(model.site_height()):
		for x in range(model.site_width()):
			var count: int=model.s.stations.size()
			model.place(kind,Vector2i(x,y))
			if model.s.stations.size()>count: return

## quote_actual_tests.gd:baseline_and_stop
func baseline_and_stop() -> void:
	var model=Model.new()
	model.start_business(1)
	var project: Dictionary=project_with_machine(model)
	check(Capital.asset(model,project).get("project","")==project.id,"the placed machine belongs to the project")
	check(Capital.decide(model,project.id,"stop").begins_with("Only a running"),"a planned project has nothing to stop")
	Capital.launch(model,project.id)
	var approved: Dictionary=project.approved.duplicate()
	check(approved.cost==project.cash_needed and approved.finish==int(model.s.minute)+Capital.TRIAL_MINUTES and approved.gain==Model.SHIFT_LENGTH,"launch freezes cost, finish and gain: "+str(approved))
	check(project.spent==Model.PRICES[project.kind],"spent is what was paid for the machine")
	model.tick()
	check(Capital.decide(model,project.id,"continue").contains("continues"),"continue is recorded")
	Capital.decide(model,project.id,"reapprove")
	check(project.approved==approved and project.forecast.finish>=approved.finish,"re-approval leaves the baseline unchanged")
	check(Capital.decide(model,project.id,"stop").contains("stopped") and project.state=="stopped","stopped")
	for minute in 60: model.tick()
	check(project.state=="stopped" and project.spent==Model.PRICES[project.kind],"a stopped project never proves and keeps its spent cost")
	check(saved_ok(model),"a stopped project saves")
	var loaded: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(int(loaded.capital.projects[0].spent)==project.spent and int(loaded.capital.projects[0].approved.finish)==approved.finish and loaded.capital.projects[0].decisions.size()==3,"baseline, spent cost and decisions survive the load")
	var damaged: Dictionary=model.s.duplicate(true)
	damaged.capital.projects[0].erase("approved")
	check(not Save.check_state(damaged),"a stopped project without its baseline is rejected")

# ---------------------------------------------------------------- ACC-3521 (#1275)

## Runs a launched project to proven, answering its variation.
func prove(model, project: Dictionary, choice: String) -> void:
	while project.state=="proving" and not model.shift_ended():
		model.tick()
		if project.get("variation",{}).get("state","")=="open": Capital.answer_variation(model,project.id,choice,project.owner,"Guard is required")

## quote_actual_tests.gd:variation
func variation() -> void:
	for choice in Capital.VARIATION_CHOICES:
		var model=Model.new()
		model.start_business(1)
		var project: Dictionary=project_with_machine(model)
		Capital.launch(model,project.id)
		var approved: Dictionary=project.approved.duplicate()
		check(Capital.answer_variation(model,project.id,choice,project.owner,"x").begins_with("There is no open"),"nothing to answer before the trigger")
		while not project.has("variation") and not model.shift_ended(): model.tick()
		check(project.has("variation") and project.state=="proving","the variation arrives midway")
		if not project.has("variation"): continue
		for minute in 40: model.tick()
		check(project.state=="proving","the trial waits for an answer")
		var option: Dictionary=Capital.variation_options(model,project)[Capital.VARIATION_CHOICES.find(choice)]
		check(Capital.answer_variation(model,project.id,choice,project.owner," ").begins_with("Give a reason"),"a reason is required")
		var spent: int=project.spent
		Capital.answer_variation(model,project.id,choice,project.owner,"Guard is required")
		check(project.approved==approved,choice+": the original baseline is unchanged")
		check(project.variation.approver==project.owner and project.variation.reason=="Guard is required" and project.variation.cost==option.cost and project.variation.finish==option.finish,choice+": approver, reason, cost and finish are recorded")
		check(project.spent==spent+option.extra and saved_ok(model),choice+": paid and saved")
		if choice=="stop": check(project.state=="stopped","stop ends the project")
		else:
			check(project.forecast.cost==approved.cost+option.extra and project.forecast.finish==approved.finish+option.delay,choice+": new authorised cost and finish")
			prove(model,project,choice)
			check(project.state=="proven",choice+": the project still proves")

# ---------------------------------------------------------------- ACC-3522 (#1276)

## Lesson PJ1 on the player's own projects, from nothing to the last trial minute.
func open_plan() -> void:
	var model=Model.new()
	model.start_business(1)
	check(Capital.schedule(model).is_empty(),"without a project there is no plan")
	var project: Dictionary=project_with_machine(model)
	var plan: Dictionary=Capital.schedule(model)
	check(plan.tasks.size()==1 and plan.net.critical==[project.id+" trial"] and plan.net.finish==Capital.TRIAL_MINUTES,"once installed, the trial is the only step: "+str(plan))
	var other: Dictionary=Capital.plan_project(model,"lease",project.owner)
	plan=Capital.schedule(model)
	check(plan.net.critical==[other.id+" install",other.id+" trial"] and plan.net.tasks[project.id+" trial"].float==Capital.INSTALL_MINUTES,"a project without an installer stands at its earliest: "+str(plan))
	other.install={"worker":0,"start":int(model.s.minute)+30,"done":0,"after":""}
	plan=Capital.schedule(model)
	check(plan.net.critical==[other.id+" wait",other.id+" install",other.id+" trial"] and plan.net.finish==30+Capital.INSTALL_MINUTES+Capital.TRIAL_MINUTES,"a late booking is a step of its own: "+str(plan))
	model.s.capital.projects.erase(other)
	Capital.launch(model,project.id)
	project.launch_worked-=10
	check(Capital.schedule(model).net.finish==Capital.TRIAL_MINUTES-10,"minutes the stage has worked are off the trial")
	var twin: Dictionary=project.duplicate(true)
	twin.id="CP-009"
	model.s.capital.projects.append(twin)
	check(Capital.schedule(model).net.critical.size()==2,"two equal steps both hold up the finish")
	for row in model.s.capital.projects: row.state="proven"
	check(Capital.schedule(model).is_empty(),"proven projects leave the plan")

## quote_actual_tests.gd:shared_installer
func shared_installer() -> void:
	for order in [[0,1],[1,0]]:
		var model=Model.new()
		model.start_business(1)
		var kind: int=Capital.constraint(model).kind
		var who: int=model.s.workers.find(model.s.workers.filter(func(w): return kind in w.skills)[0])
		var owner: String=model.s.workers[who].name
		var projects: Array=[Capital.plan_project(model,"buy",owner),Capital.plan_project(model,"buy",owner)]
		var first: Dictionary=projects[order[0]]
		var second: Dictionary=projects[order[1]]
		var start: int=int(model.s.minute)
		check(Capital.book_installer(model,first.id,who,start).contains(" reserved "),"the first project books the installer")
		check(model.s.workers[who].reserved_work.size()==1,"the booking is a People reservation")
		Capital.book_installer(model,second.id,who,start)
		var plan: Dictionary=Capital.schedule(model)
		check(plan.net.finish==2*Capital.INSTALL_MINUTES+Capital.TRIAL_MINUTES and plan.net.critical==[first.id+" install",second.id+" install",second.id+" trial"],"one installer for two projects: both installations and the last trial hold up the finish: "+str(plan.net))
		check(plan.net.tasks[first.id+" trial"].float==Capital.INSTALL_MINUTES,"the first trial can wait as long as the second installation takes")
		check(second.install.after==first.id and Capital.wait_reason(model,second)=="Waits for the installation of %s." % first.id,"the second waits for the first and says why: "+str(order))
		check(Capital.book_installer(model,second.id,who,start).contains("already has"),"one installer per project")
		check(Capital.installing(model,model.s.workers[who]) and not model.available_for_assignment(model.s.workers[who],kind) or model.s.workers[who].job>=0,"the installer takes no new production work")
		while Capital.install_open(first) and not model.shift_ended(): model.tick()
		check(not Capital.install_open(first) and Capital.install_open(second) and int(second.install.done)==0,"first installed, second not started")
		check(saved_ok(model),"installations save")
		while Capital.install_open(second) and not model.shift_ended(): model.tick()
		check(not Capital.install_open(second),"the second installs after the first")
		check(not Capital.installing(model,model.s.workers[who]),"the installer returns to production")

# ---------------------------------------------------------------- ACC-3523 (#1277)

## Ends the shift, then runs an hour of the next one so launched projects can be reviewed.
func next_shift(model) -> void:
	while not model.shift_ended():
		model.tick()
		for project in model.s.capital.projects:
			if project.get("variation",{}).get("state","")=="open": Capital.answer_variation(model,project.id,"accept",project.owner,"Guard is required")
	if model.s.cash<0: model.request_bridge_funding()
	model.next_business_shift()
	for minute in 60: model.tick()

## quote_actual_tests.gd:realised_benefit
func realised_benefit() -> void:
	# idle: the new machine is held, so the old one does the trial. busy: the old one is held instead.
	for held in ["new","old"]:
		var model=Model.new()
		model.start_business(1)
		var project: Dictionary=project_with_machine(model)
		var kind: int=int(project.kind)
		var new_machine: Dictionary=Capital.asset(model,project)
		var old_machine: Dictionary=model.s.stations.filter(func(st): return st.kind==kind and not is_same(st,new_machine))[0]
		(new_machine if held=="new" else old_machine).stop_work=true
		Capital.launch(model,project.id)
		next_shift(model)
		var review: Dictionary=Capital.review(model,project.id)
		check(not review.has("error"),"reviewed: "+str(review))
		if review.has("error"): continue
		if held=="new": check(not review.proven and project.review.own==0 and review.reason.contains("other machines did the work") and review.text.contains("not proven"),"an idle new machine proves nothing: "+review.text)
		else: check(project.review.own>=Capital.TRIAL_MINUTES,"the busy new machine's own minutes are counted: "+str(project.review))
		check(saved_ok(model),"the verdict saves")
	var model=Model.new()
	model.start_business(1)
	var kind: int=Capital.constraint(model).kind
	var owner: String=model.s.workers.filter(func(w): return kind in w.skills)[0].name
	var first: Dictionary=Capital.plan_project(model,"buy",owner)
	var second: Dictionary=Capital.plan_project(model,"buy",owner)
	place_machine(model,kind)
	install(model,first)
	install(model,second)
	Capital.launch(model,first.id)
	Capital.launch(model,second.id)
	next_shift(model)
	Capital.review(model,first.id)
	var claim: Dictionary=Capital.review(model,second.id)
	check(not claim.get("proven",true) and claim.get("reason","")=="%s already claims the new machine." % first.id,"one claim per machine: "+str(claim))

# ---------------------------------------------------------------- ACC-224 (MF-030)

## quote_actual_tests.gd:integrated_plan
func integrated_plan() -> void:
	var model=Model.new()
	model.start_business(1)
	for job in model.s.jobs: job.due=model.s.minute+40+int(job.id)*12
	model.s.workers[3].personal_leave=[[0,Model.SHIFT_LENGTH]]
	var plan: Dictionary=Daily.plan(model)
	var dues: Array=plan.demand.map(func(row): return row.due)
	var sorted: Array=dues.duplicate()
	sorted.sort()
	check(dues==sorted and plan.demand.size()==8,"demand and promises are planned in due order")
	check(plan.capacity.size()==3 and plan.capacity.all(func(row): return row.has("qualified") and row.has("absent")),"capacity and staffing per stage")
	check(plan.capacity.any(func(row): return model.s.workers[3].name in row.absent),"an absence is visible in staffing")
	check(not plan.at_risk.is_empty() and plan.at_risk.late,"an order misses its promise")
	check(plan.options.map(func(row): return row.kind)==["overtime","outsource","move_shift","renegotiate"],"overtime, outsourcing, moving work and renegotiation are compared")
	for option in plan.options:
		check(option.cost>=0 and option.coverage is Array and option.target_on_time is bool and option.made_late is Array and option.helped is Array,"%s shows cost, coverage and consequences" % option.kind)
	var outsource: Dictionary=plan.options[1]
	check(outsource.cost==roundi(plan.at_risk.price*Daily.OUTSOURCE_PERCENT/100.0) and outsource.coverage==["subcontractor"],"outsourcing cost and coverage")
	check(plan.options[3].cost==roundi(plan.at_risk.price*Daily.RENEGOTIATE_PERCENT/100.0) and plan.options[3].new_due==plan.at_risk.finish,"renegotiation cost and new date")
	var move: Dictionary=plan.options[2]
	check(move.note.begins_with("Move order") and (move.made_late.size()<=1),"moving another order names it")
	check(plan.options[0].coverage==Daily.present(model,plan.at_risk.stages[0]).present,"overtime coverage is the qualified people present")

# ---------------------------------------------------------------- ACC-225 (MF-031)

## quote_actual_tests.gd:daily_meeting
func daily_meeting() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.stations[0].wear=Model.SERVICE_INTERVAL
	model.s.stations[1].broken=true
	model.s.quality_hold=true
	check(Daily.set_limit(model,140).contains("$140"),"a delegation limit between a service and a spare part")
	var meeting: Dictionary=Daily.meeting(model)
	var by_kind: Dictionary={}
	for item in meeting.items: by_kind[item.kind]=item
	check(by_kind.has("service_due") and by_kind.service_due.delegated and by_kind.service_due.owner!="GM","routine service inside the limit is delegated to %s" % by_kind.get("service_due",{}).get("owner",""))
	check(by_kind.has("breakdown") and by_kind.breakdown.requires_gm and by_kind.breakdown.cost==Model.SPARE_COST,"a repair above the limit is the GM's decision")
	check(by_kind.has("quality_hold") and by_kind.quality_hold.requires_gm,"a quality hold is never delegated")
	check(meeting.gm_decisions.size()+meeting.delegated.size()==meeting.items.size() and meeting.gm_decisions.size()<meeting.items.size(),"the GM sees only the decisions that need intervention")
	check(meeting.items.all(func(item): return not item.owner.is_empty() and item.due>=0 and not item.action.is_empty() and item.ref.contains(":")),"each exception has an owner, a due minute, an action and a job or floor reference")
	Daily.hold_meeting(model)
	check(model.s.business.daily_actions.size()==meeting.items.size(),"the actions are recorded")
	check(saved_ok(model),"recorded actions save")
	model.s.stations[1].broken=false
	model.s.quality_hold=false
	var review: Array=Daily.review_actions(model)
	var states: Dictionary={}
	for row in review: states[row.action]=row
	check(review.any(func(row): return row.state=="closed" and row.trace==model.station_name(model.s.stations[1])),"the repaired machine's action closes and traces to the station")
	check(review.any(func(row): return row.state=="open" and row.trace==model.station_name(model.s.stations[0])),"the unserviced machine stays open")
	model.s.minute=Model.SHIFT_LENGTH
	model.next_business_shift()
	review=Daily.review_actions(model)
	check(review.any(func(row): return row.state=="carried"),"an open action is carried into the next shift's review")
	check(saved_ok(model),"reviewed actions save")
	var damaged: Dictionary=model.s.duplicate(true)
	damaged.business.daily_actions[0].kind="gossip"
	check(not Save.check_state(damaged),"an unknown exception kind is rejected")
	delegated_work()

## G-084: what the meeting hands out is done without another press, once, inside the limit; the rest waits for the player.
func delegated_work() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.stations[1].broken=true
	Daily.set_limit(model,500)
	var cash: float=model.s.cash
	Daily.hold_meeting(model)
	check(int(model.s.supply.get("spare_due",0))>0 and is_equal_approx(model.s.cash,cash-Model.SPARE_COST),"the owner orders the missing part")
	Daily.hold_meeting(model)
	check(model.s.supply.get("spare_later",[]).is_empty(),"a second meeting orders no second part")
	var kept: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	check(Save.check_state(kept),"work under way is kept in a save")
	for minute in Model.SUPPLY_LEAD+Daily.RETRY_MINUTES+1: model.tick()
	check(int(model.s.stations[1].get("service_left",0))>0,"and repairs the machine when the part is there")
	check(Daily.done_this_shift(model).size()==1 and Daily.done_this_shift(model)[0].kind=="breakdown","the evening can say who did it: %s" % [Daily.done_this_shift(model)])
	for minute in Model.REPAIR_TIME+10: model.tick()
	check(not model.s.stations[1].get("broken",false),"the machine runs again")
	# Above the limit nothing is spent, and after the shift nothing is started.
	for case in [{"limit":0,"ended":false},{"limit":500,"ended":true}]:
		var other=Model.new()
		other.start_business(1)
		other.s.stations[1].broken=true
		Daily.set_limit(other,case.limit)
		if case.ended: other.s.minute=other.shift_limit()
		var before: float=other.s.cash
		Daily.hold_meeting(other)
		check(other.s.cash==before and int(other.s.supply.get("spare_due",0))==0 and Daily.done_this_shift(other).is_empty(),"nothing happens by itself: %s" % [case])

# ---------------------------------------------------------------- ACC-226 (MF-032, HF-28, MF-033)

## quote_actual_tests.gd:economics_and_review
func economics_and_review() -> void:
	var model=prepared()
	var northline: Dictionary=Quote.economics(Quote.preview(model,0))
	var cedar: Dictionary=Quote.economics(Quote.preview(model,1))
	check(not northline.has("error") and not cedar.has("error"),"both bids have economics")
	if northline.has("error") or cedar.has("error"): return
	check(cedar.margin>northline.margin and cedar.cash_back_at>northline.cash_back_at,"the better margin is paid later")
	var lines: Array=Quote.compare_orders(northline,cedar)
	check(lines[0].begins_with("Cedar Works earns the larger margin") and lines[1].begins_with("Northline Service returns cash sooner"),"margin and cash timing are explained: "+str(lines))
	check(lines[2].contains("per") and lines[2].contains("minute"),"contribution per constraint minute")
	var effects: Array=Capital.decision_effects(model)
	check(effects.map(func(row): return row.decision)==["rush order","upgrade equipment","add a shift"],"rush order, upgrade and extra shift are explained")
	for row in effects:
		check(not row.service.is_empty() and row.has("contribution") and row.has("cash") and not row.period.is_empty(),"%s: service, contribution, cash and period" % row.decision)
	var steady=Model.new()
	steady.start_business(1)
	var flooded=steady.copy_model()
	flooded.s.cap=12
	for minute in 90:
		steady.tick()
		flooded.tick()
	var before: Dictionary=Daily.scorecard(steady)
	var after: Dictionary=Daily.scorecard(flooded)
	for key in ["safety","quality","delivery","cost","people","utilisation","wip","queue_minutes","losses"]:
		check(before.has(key),"the balanced review has %s" % key)
	check(before.quality.has("first_pass_yield") and before.delivery.has("schedule_attainment") and before.delivery.has("throughput"),"first-pass yield, schedule attainment and throughput")
	check(after.wip>before.wip,"releasing more work raises WIP (%d vs %d)" % [after.wip,before.wip])
	var warnings: Array=Daily.compare(before,after)
	check(after.utilisation<=before.utilisation or warnings.any(func(line): return line.contains("work in progress grew")),"higher utilisation with more WIP is flagged: "+str(warnings))
	var synthetic: Array=Daily.compare({"utilisation":0.5,"wip":3,"queue_minutes":10,"delivery":{"missed":0}},{"utilisation":0.7,"wip":6,"queue_minutes":30,"delivery":{"missed":2}})
	check(synthetic.size()==3 and synthetic[1].contains("missed promises grew from 0 to 2"),"utilisation gains that miss promises or grow queues are flagged")

func spanish() -> void:
	L.install()
	L.select_locale("es")
	var samples: Dictionary={
		"Routine responses up to $200 are delegated.":"Las respuestas rutinarias de hasta 200 $ se delegan.",
		"Cash is negative. Agree a recovery plan before advancing.":"La caja está en negativo. Acuerda un plan de recuperación antes de avanzar.",
		"CP-001 launched: Cutting capacity proves itself after 30 minutes of production.":"CP-001 en marcha: capacidad de Corte se demuestra tras 30 minutos de producción.",
		"Complete a chapter before replaying it.":"Completa un capítulo antes de repetirlo.",
	}
	for english in samples:
		check(L.dynamic(english)==samples[english],"Spanish: %s -> %s" % [english,L.dynamic(english)])
	L.select_locale("en")
