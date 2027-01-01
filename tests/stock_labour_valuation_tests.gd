extends "res://tests/test_case.gd"
## ACC-3056 (#101, audit A12): opening stock enters the books at its declared cost and routed-task labour is capitalised
## to work in progress. One non-zero fixture on the bundled changeover floor: opening value, routed work, WIP, completion,
## shipment and wages, with every cent reconciled.
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Statements=preload("res://game/sim/statements.gd")
const Items=preload("res://game/sim/item_inventory.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Replay=preload("res://game/sim/decision_replay.gd")
const Moment=preload("res://game/ui/decision_moment_ui.gd")

var game

func run() -> void:
	Model.check_every_minute=true
	var campaign=Model.new()
	campaign.start_business(1)
	check(Ledger.balance(campaign,"raw_inventory")==16*80*100,"a campaign's 16 opening sheets open at $80 each")
	var sandbox=Model.new()
	sandbox.start_sandbox(1)
	check(Ledger.balance(sandbox,"raw_inventory")==16*80*100 and sandbox.state_problem()=="","a sandbox opens with the same declared stock: "+sandbox.state_problem())
	var parts=Model.new()
	parts.start_business(1)
	check(Items.configure(parts,{"BOLT@1":{"stock":7,"price":10}})=="" and Ledger.balance(parts,"raw_inventory")==128000+7000,"opening parts open at their declared unit price")
	check(parts.state_problem()=="","opening parts agree with their records: "+parts.state_problem())
	migration()
	await fixture()
	await week_boundary()
	await components_at_week_end()
	await unjoined_at_week_end()
	if failures.is_empty(): print("PASS: opening stock at declared cost and routed labour in work in progress reconcile through shipment.")
	quit(0 if failures.is_empty() else 1)

func migration() -> void:
	# A save from before the policy: stock on hand, no declared value, no posting for it.
	var old=Model.new()
	old.start_business(1)
	old.s.supply.erase("opening_cents")
	Ledger.open(old.s)
	check(Ledger.balance(old,"raw_inventory")==0 and old.state_problem()=="","the old save's stock is at zero: "+old.state_problem())
	var state: Dictionary=Model.migrate_state(old.s.duplicate(true))
	check(int(state.ledger.accounts.raw_inventory)==128000 and state.ledger.entries[-1].kind=="migration" and Ledger.custody_problem(state)=="","loading it values the opening stock once, against equity: "+Ledger.custody_problem(state))
	var again: Dictionary=Model.migrate_state(state.duplicate(true))
	check(JSON.stringify(again.ledger)==JSON.stringify(state.ledger),"migrating twice changes nothing")
	# The same, after some of the opening sheets were already in a lot and partly issued at zero.
	var lots=Model.new()
	lots.start_business(1)
	lots.s.supply.erase("opening_cents")
	Ledger.open(lots.s)
	lots.ensure_material_lots()
	lots.s.supply.stock[0]-=6
	lots.s.supply.used[0]+=6
	lots.s.supply.lots[0].remaining-=6
	state=Model.migrate_state(lots.s.duplicate(true))
	check(int(state.ledger.accounts.raw_inventory)==10*80*100 and int(state.supply.lots[0].value_cents)==80000,"only the sheets still on hand are valued")

func fixture() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var error: String=game.start_workplace_case(FileAccess.get_file_as_string("res://Training/floors/changeover-floor.json"))
	check(error.is_empty(),"the bundled floor starts: "+error)
	game.running=false
	var model=game.model
	var surface=game.production_surface
	check(Ledger.balance(model,"raw_inventory")==4*80*100,"the floor's 4 declared sheets open at $320")
	var opening: Dictionary=Statements.week(model.s,0)
	check(opening.balance.opening_stock==32000 and opening.balance.equity.contributed==650000+32000 and opening.agrees,"the opening balance sheet shows $320 of stock funded by the owner")

	# Routed work: ten thick panels on the saw. Its operator's $0.40 minutes belong to work order 1, not to wages.
	var order_id: int=int(surface.release("thick",10,200).id)
	var reserved: Dictionary=surface.reserve(order_id,"cut")
	check(reserved.has("task"),"the routed operation is reserved: "+str(reserved.get("reason","")))
	if not reserved.has("task"): return
	var task: Dictionary=reserved.task
	check(surface.act(int(task.id),"start").is_empty(),"the routed operation starts")
	var work: Dictionary=surface.orders()[order_id]
	for minute in int(task.required_minutes):
		model.tick()
		check(Ledger.custody_problem(model.s)=="","custody agrees at minute %d: %s" % [model.s.minute,Ledger.custody_problem(model.s)])
	check(int(task.worked_minutes)==int(task.required_minutes),"the operation worked its minutes")
	var routed: int=(int(task.required_minutes)-1)*40
	check(int(work.get("labour_paid_micro",0))==routed*Ledger.MICRO,"every paid routed minute is on the work order (the last is paid next minute): %s" % work.get("labour_paid_micro",0))
	var running: Dictionary=Statements.week(model.s,0)
	check(running.balance.assets.wip>=routed and running.balance.wip_labour>=routed and running.agrees,"the statements show the routed labour in work in progress before completion: %d" % running.balance.wip_labour)
	check(surface.act(int(task.id),"finish").is_empty(),"the work order completes")
	model.tick()
	routed+=40
	check(int(work.get("labour_paid_micro",0))==routed*Ledger.MICRO,"the last minute is paid to the work order too")
	check(int(work.get("cost_cents",0))>=routed-1 and int(work.fg_cents)==int(work.cost_cents),"completion moves the work order's labour to finished goods: %s" % str(work.get("fg_cents",0)))

	# Shipment: the floor's sheet order runs on the same books until it is delivered.
	var job: Dictionary=model.s.jobs[0]
	for minute in 400:
		if job.status=="Delivered" or model.shift_ended(): break
		model.tick()
		check(Ledger.custody_problem(model.s)=="","custody agrees at minute %d: %s" % [model.s.minute,Ledger.custody_problem(model.s)])
	check(job.status=="Delivered","the sheet order shipped (%s)" % job.status)
	model.tick()
	var direct: int=int(job.get("labour_paid_micro",0))/Ledger.MICRO
	check(int(job.material_cents)==2*80*100,"the order carried two opening sheets at their declared cost: %s" % job.get("material_cents",0))
	check(direct>0 and absi(int(job.cogs_cents)-16000-direct)<=1,"cost of sales is opening material plus direct labour: %d vs 16000+%d" % [int(job.cogs_cents),direct])
	var report: Dictionary=Statements.week(model.s,0)
	check(report.income.cost_of_sales==int(job.cogs_cents),"the income statement's cost of sales is the shipped order's cost")
	check(report.income.gross_profit==int(job.price)*100-int(job.cogs_cents),"the gross margin is price less that cost")
	check(report.balance.assets.raw_inventory==16000,"two declared sheets remain in raw materials")
	check(report.balance.assets.finished_goods==int(work.fg_cents),"finished goods hold the completed work order")
	check(report.agrees,"assets equal liabilities plus equity and cash flow ends at cash")
	# Wages: every minute paid is in the wages expense, work in progress or what has left it.
	var paid: int=0
	for worker in model.s.workers: paid+=roundi(model.worker_wage(worker)*100)*int(model.s.minute)
	var booked: int=int(report.income.expenses.wages)+int(report.balance.wip_labour)
	check(absi(paid-booked)<=2,"wages paid equal wages expensed plus labour capitalised: %d vs %d+%d" % [paid,int(report.income.expenses.wages),int(report.balance.wip_labour)])
	check(Ledger.valid_journal(model.s) and Ledger.reconciles(model.s),"every entry balances and replays to the accounts")
	check(model.state_problem()=="","the final state is valid: "+model.state_problem())
	var saved=JSON.parse_string(JSON.stringify(model.s))
	var loaded: Dictionary=Model.migrate_state(saved)
	check(Ledger.custody_problem(loaded)=="" and int(loaded.ledger.accounts.finished_goods)==Ledger.balance(model,"finished_goods"),"the valuation survives a save and reload: "+Ledger.custody_problem(loaded))

func week_boundary() -> void:
	var floor_game=load("res://main.tscn").instantiate()
	root.add_child(floor_game)
	await process_frame
	check(floor_game.start_workplace_case(FileAccess.get_file_as_string("res://Training/floors/changeover-floor.json")).is_empty(),"the floor starts again")
	floor_game.running=false
	var model=floor_game.model
	var surface=floor_game.production_surface
	var order_id: int=int(surface.release("thick",10,200).id)
	var task: Dictionary=surface.reserve(order_id,"cut").task
	check(surface.act(int(task.id),"start").is_empty(),"a routed operation is left running over the week end")
	for minute in 10: model.tick()
	var work: Dictionary=surface.orders()[order_id]
	var labour: int=Statements.week(model.s,0).balance.wip_labour
	check(labour>0,"week 1 carries routed labour")
	# A shift stops at its end, so jump to the week's last minute instead of ticking a week.
	model.s.minute=Ledger.WEEK_MINUTES-1
	model.advance_routed_tasks()
	model.s.minute=Ledger.WEEK_MINUTES
	check(Statements.week(model.s,0).balance.wip_labour==labour,"the closed week keeps the unfinished labour: %d vs %d" % [Statements.week(model.s,0).balance.wip_labour,labour])
	check(int(work.get("fg_cents",0))==0 and Ledger.custody_problem(model.s)=="","the unfinished order stays in work in progress: "+Ledger.custody_problem(model.s))

## #1538: a component's labour follows it into the order it joins, so a save made after the week closes can be opened again:
## in a new run, in an older save whose joined components still hold their labour, when that order had left before the save, and in an
## older marked decision moment that is carried on with.
func components_at_week_end() -> void:
	for older in ["","joined","delivered","marked"]:
		var bench=load("res://main.tscn").instantiate()
		root.add_child(bench)
		await process_frame
		var source: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/parts-at-the-bench.json"))
		source.run_minutes=Ledger.WEEK_MINUTES
		check(bench.start_workplace_case(JSON.stringify(source))=="","the bench floor runs a week")
		bench.running=false
		var model=bench.model
		var parent: Dictionary=model.s.jobs[0]
		var parts: Array=parent.components.map(func(id): return model.s.jobs[int(id)])
		var held: Array=[0,0]
		while model.s.minute<400 and (parent.status=="Backlog" or older not in ["joined","marked"] and parent.status!="Delivered"):
			if older!="" and parent.status=="Backlog":
				# An older version left this labour behind on the component, so it is out of the way while the parts join.
				for at in parts.size():
					held[at]+=int(parts[at].get("labor_micro",0))
					parts[at].labor_micro=0
			model.tick()
		check(parts.all(func(part): return part.status=="Consumed"),"both components joined the order (%s)" % older)
		if older!="":
			for at in parts.size(): parts[at].labor_micro+=held[at]
			check(held.min()>0,"the older save holds labour on both joined components")
		if older=="marked":
			var waiting=func(state): return parent.components.any(func(id): return int(state.jobs[int(id)].get("labor_micro",0))>0)
			check(Moment.write({"moment":Replay.bookmark(model,"hold",10),"choices":[],"expectation":"","ghost":model.s,"opening_shift":model.s}),"the older moment is on the disk")
			for reading in 2: # the second time from what the screen itself wrote
				var record: Dictionary=Moment.read()
				check(not record.has("error"),"the older moment opens: %s" % record.get("error",""))
				if record.has("error"): break
				check(not [record.moment.state,record.ghost,record.opening_shift].any(waiting),"all three factories of the moment are brought up to date")
				check(Moment.write(record),"the moment is written again")
				model=Replay.branch(record.moment,"hold").model
			DirAccess.remove_absolute(Moment.PATH)
		elif older!="":
			var opened: Dictionary=bench.parse_save_text(JSON.stringify({"version":1,"current":model.s,"ghost":null}))
			check(not opened.is_empty(),"the older save opens (%s): %s" % [older,bench.save_problem])
			if opened.is_empty(): continue
			model=Model.new()
			model.s=opened.current
		while model.s.jobs[0].status!="Delivered" and model.s.minute<400: model.tick()
		model.s.minute=Ledger.WEEK_MINUTES-20 # nothing is left to make, so the quiet days are skipped
		while not model.shift_ended(): model.tick()
		var again: Dictionary=bench.parse_save_text(JSON.stringify({"version":1,"current":model.s,"ghost":null}))
		check(not again.is_empty(),"a save after the week's end opens (%s): %s" % [older,bench.save_problem])
		var family: Array=[model.s.jobs[0]]+model.s.jobs[0].components.map(func(id): return model.s.jobs[int(id)])
		var labour: int=family.reduce(func(sum,job): return sum+int(job.get("labour_paid_micro",0)),0)/Ledger.MICRO
		var material: int=family.reduce(func(sum,job): return sum+int(job.get("material_cents",0)),0)
		check(labour>0 and absi(int(family[0].get("cogs_cents",0))-material-labour)<=1,"the order's cost of sales is the material and labour of all its parts (%s): %d vs %d+%d" % [older,int(family[0].get("cogs_cents",0)),material,labour])
		check(int(model.s.ledger.accounts.wip)==0 and int(model.s.ledger.pending.wip)<3*Ledger.MICRO,"no labour of a delivered order waits in work in progress (%s): %d, %d" % [older,model.s.ledger.accounts.wip,model.s.ledger.pending.wip])
		check(Statements.week(model.s,0).agrees and Ledger.valid_journal(model.s) and Ledger.reconciles(model.s),"cash, work in progress, ledger and profit agree (%s)" % older)
		bench.queue_free()

## #1538: the week closes while the components are still being made, so their labour goes into their own cost.
func unjoined_at_week_end() -> void:
	var bench=load("res://main.tscn").instantiate()
	root.add_child(bench)
	await process_frame
	var source: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/parts-at-the-bench.json"))
	source.run_minutes=Ledger.WEEK_MINUTES
	check(bench.start_workplace_case(JSON.stringify(source))=="","the bench floor runs a week")
	bench.running=false
	var model=bench.model
	var parent: Dictionary=model.s.jobs[0]
	var parts: Array=parent.components.map(func(id): return model.s.jobs[int(id)])
	while model.s.minute<400 and not parts.any(func(part): return int(part.get("labor_micro",0))>0): model.tick()
	model.s.minute=Ledger.WEEK_MINUTES-2
	while not model.shift_ended(): model.tick()
	check(parent.status=="Backlog" and parts.all(func(part): return part.status!="Consumed"),"no component has joined when the week closes")
	check(parts.any(func(part): return int(part.get("labor_posts",0))>0) and parts.all(func(part): return int(part.get("labor_micro",0))<Ledger.MICRO*100),"the closed week holds the labour of the unfinished components")
	var again: Dictionary=bench.parse_save_text(JSON.stringify({"version":1,"current":model.s,"ghost":null}))
	check(not again.is_empty(),"a save with unjoined components opens after the week's end: "+bench.save_problem)
	check(Statements.week(model.s,0).agrees and Ledger.valid_journal(model.s) and Ledger.reconciles(model.s),"its cash, work in progress and ledger agree")
	bench.queue_free()
