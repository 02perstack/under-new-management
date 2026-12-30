extends "res://tests/test_case.gd"
## ACC-6132 (#1735): the true cost beside the price, a large order below it, and what becomes of the firm that takes it.
const Model=preload("res://game/sim/simulation.gd")
const Losing=preload("res://game/sim/losing_order.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func run() -> void:
	cost()
	offer()
	refused()
	taken()
	if failures.is_empty(): print("PASS: losing order %d checks: true cost, a large poor order, and who took it." % checks)
	quit(1 if not failures.is_empty() else 0)

func shop():
	var model=Model.new()
	model.start_business(1,1,false)
	model.s.class_seed=11
	return model

## Opens the shift `shift` the way next_business_shift does for this feature.
func open_shift(model, shift: int, on_time: int=8) -> void:
	model.s.business.shift=shift
	model.s.business.history=[{"shift":shift-1,"sector":0,"on_time":on_time,"shipped":8,"cash":1000,"defects":0}]
	Losing.next_shift(model)

func cost() -> void:
	var model=shop()
	var job: Dictionary=model.new_order(0,0)
	job.units=2
	var one: Dictionary=Losing.true_cost(model,job)
	check(one.material==2*Model.MATERIAL_PRICES[0] and one.share>0 and one.total==one.material+one.share,"material and a share of the shift: %s" % str(one))
	var shift: float=Losing.wages(model)+model.carrying_cost()
	check(one.share<shift and one.share>shift*0.03,"the share is a part of one shift: %d of %d" % [one.share,shift])
	for worker in model.s.workers: worker.wage=model.worker_wage(worker)*2
	check(int(Losing.true_cost(model,job).share)>int(one.share),"dearer people make every order dearer")
	var rows: Array=Losing.offers(model)
	check(rows.size()>=2 and rows.all(func(row): return row.price>0 and row.total>0),"every offer has a price and a true cost")
	var sandbox=Model.new()
	sandbox.start_sandbox(1)
	check(Losing.offers(sandbox).is_empty(),"offers come in a campaign only")

func offer() -> void:
	var model=shop()
	for shift in [2,3]:
		open_shift(model,shift)
		check(Losing.book(model).is_empty(),"no large order in shift %d" % shift)
	open_shift(model,4)
	var order: Dictionary=Losing.book(model)
	var rows: Array=Losing.offers(model)
	check(order.status=="open" and rows[0].name==Losing.CUSTOMER and rows[0].price==order.price,"in shift 4 it is the first offer")
	check(rows.slice(1).all(func(row): return row.price<rows[0].price),"and the largest sum on the page: %s" % str(rows))
	check(rows[0].price<rows[0].total and rows[0].price>rows[0].material and rows.slice(1).all(func(row): return row.price>row.total),"it alone is priced below its true cost: %s" % str(rows[0]))
	open_shift(model,9)
	check(Losing.book(model)==order,"an open offer waits for an answer")
	model.s.business.erase("large_order")
	model.s.business.authored_day="x"
	open_shift(model,4)
	check(Losing.book(model).is_empty(),"a role day keeps the orders it was written with")
	for run_seed in 40:
		var other=shop()
		other.s.class_seed=run_seed
		open_shift(other,4)
		var made: Dictionary=Losing.book(other)
		if made.price>=made.cost or made.price<made.material: check(false,"run %d is not a losing price: %s" % [run_seed,str(made)])

func refused() -> void:
	var model=shop()
	open_shift(model,4)
	var jobs: int=model.s.jobs.size()
	check(Losing.answer(model,false).begins_with("Refused. Dorn Works takes"),"the rival takes what is refused")
	check(Losing.answer(model,true)=="There is no large order to answer.","one answer")
	for shift in [5,6,7]:
		open_shift(model,shift)
		check(str(model.s.events[0]).contains("Dorn Works"),"shift %d tells about the rival: %s" % [shift,str(model.s.events[0])])
	var order: Dictionary=Losing.book(model)
	check(str(model.s.events[0]).contains("lost %s" % model.dollars(order.cost-order.price)),"the rival lost what the owner would have lost")
	open_shift(model,8)
	check(int(order.told)==Losing.STORY and model.s.jobs.size()==jobs,"then the story is over, and no work came in")
	open_shift(model,9)
	check(Losing.book(model).status=="open","the next offer comes in shift 9")

func taken() -> void:
	var model=shop()
	open_shift(model,4)
	Losing.answer(model,true)
	var jobs: int=model.s.jobs.size()
	open_shift(model,5,8)
	var order: Dictionary=Losing.book(model)
	var made: Array=model.s.jobs.slice(jobs)
	check(made.size()==Losing.BATCHES and made.reduce(func(sum,job): return sum+int(job.price),0)==int(order.price),"the batches add up to the price")
	check(made.all(func(job): return job.customer==Losing.CUSTOMER and model.order_bill(job)[0]==Losing.BATCH_UNITS),"each needs its material")
	check(order.jobs==made.map(func(job): return job.id) and range(model.s.jobs.size()).all(func(id): return int(model.s.jobs[id].id)==id),"the orders are numbered in turn")
	open_shift(model,6,5)
	check(int(order.before)==8 and int(order.after)==5,"orders on time before and with the large order are kept")
	# A real shift: taken work is made, delivered, billed and paid through the books.
	var real=shop()
	Losing.answer(real,true)
	real.s.business.large_order={"price":1800,"cost":2000,"material":1000,"status":"taken","told":0,"before":0}
	while not real.shift_ended(): real.tick()
	real.next_business_shift()
	check(real.s.business.large_order.has("jobs") and real.state_problem()=="","the change of shift adds the order: "+real.state_problem())
	set_stock(real,0,60)
	for minute in 220: real.tick()
	check(real.state_problem()=="" and Ledger.valid_journal(real.s),"the books agree after a shift with it: "+real.state_problem())
	var state: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(real.s)))
	check(SaveValidation.problem(state)=="","the save loads: "+SaveValidation.problem(state))
	state.business.large_order.status="sold"
	check(not Losing.valid_state(state),"a broken record is refused")
