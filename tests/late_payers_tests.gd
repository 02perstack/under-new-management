extends "res://tests/test_case.gd"
## ACC-6130 (#1732): customers pay late for different reasons; reminders, instalments and a stop change when the money
## comes and what the customer thinks of the firm. The books agree every minute, and old saves load.
const Model=preload("res://game/sim/simulation.gd")
const Late=preload("res://game/sim/late_payers.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const CashTiming=preload("res://game/sim/cash_timing.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func run() -> void:
	reasons()
	nobody_asks()
	steps()
	instalments()
	stop()
	relationship()
	returned()
	saves()
	if failures.is_empty(): print("PASS: late payers %d checks: three reasons, reminders, instalments, a stop, cash and goodwill." % checks)
	quit(1 if not failures.is_empty() else 0)

## A campaign in its fourth shift with one delivered order whose customer pays late for `reason` (or on time for "").
func shop(reason: String, price: int=900):
	var model=Model.new()
	model.start_business(1,1,false)
	model.s.business.shift=4
	var job: Dictionary=model.s.jobs[0]
	job.customer="Cedar Works"
	job.price=price
	for run_seed in 500:
		model.s.class_seed=run_seed
		if Late.reason_for(model,job)==reason: break
	check(Late.reason_for(model,job)==reason,"a run where the customer is '%s'" % reason)
	model.deliver_order(job)
	return model

func pass_minutes(model, minutes: int) -> void:
	for minute in minutes:
		model.s.minute+=1
		model.advance_logistics()
		var problem: String=model.state_problem()
		if not problem.is_empty():
			check(false,"minute %d keeps the books: %s" % [int(model.s.minute),problem])
			return

func to_due(model) -> Dictionary:
	pass_minutes(model,int(model.s.jobs[0].payment_due)-int(model.s.minute))
	return model.s.jobs[0]

func reasons() -> void:
	var found: Dictionary={}
	var probe=Model.new()
	probe.start_business(1,1,false)
	probe.s.business.shift=4
	var job: Dictionary=probe.s.jobs[0]
	job.customer="Cedar Works"
	for run_seed in 400:
		probe.s.class_seed=run_seed
		var reason: String=Late.reason_for(probe,job)
		found[reason]=int(found.get(reason,0))+1
	check(Late.REASONS.all(func(reason): return found.get(reason,0)>20) and found.get("",0)>200,"three reasons occur and most customers pay on time: %s" % str(found))
	job.erase("customer")
	check(Late.reason_for(probe,job)=="","an order without a named customer is paid on time")
	job.customer="Cedar Works"
	probe.s.class_seed=range(400).filter(func(run_seed):
		probe.s.class_seed=run_seed
		return Late.reason_for(probe,job)!="")[0]
	probe.s.business.shift=2
	check(Late.reason_for(probe,job)=="","the first two shifts are calm")
	probe.s.business.shift=4
	probe.s.business.authored_day="x"
	check(Late.reason_for(probe,job)=="","a role day keeps the payments it was written with")

func nobody_asks() -> void:
	var on_time=shop("")
	check(to_due(on_time).has("paid_at"),"a customer that pays on time pays on the due minute")
	for reason in Late.REASONS:
		var model=shop(reason)
		var cash: float=model.s.cash
		var job: Dictionary=to_due(model)
		check(Late.is_late(job) and is_equal_approx(model.s.cash,cash) and CashTiming.owed(model)==900,"%s: no money on the due minute, and it is still owed" % reason)
		check(CashOutlook.project(model).events.is_empty() and CashTiming.slips(model).is_empty(),"%s: the forecast counts no money without a date" % reason)
		check(str(model.s.events[0]).contains("Cedar Works has not paid order 01"),"%s: the owner is told" % reason)
		pass_minutes(model,int(Late.ALONE[reason])-1)
		check(not job.has("paid_at"),"%s: still nothing a minute before" % reason)
		pass_minutes(model,1)
		check(job.has("paid_at") and is_equal_approx(model.s.cash,cash+900) and Ledger.balance(model,"receivables")==0,"%s: pays by itself in the end" % reason)

## Minutes from the step until the money is in.
func wait_after(reason: String, step: String, wait_first: int=Late.SOON) -> Array:
	var model=shop(reason)
	var job: Dictionary=to_due(model)
	pass_minutes(model,wait_first)
	var said: String=Late.take(model,0,step)
	check(said.begins_with("Cedar Works answers: "),"%s to %s is answered: %s" % [step,reason,said])
	var minutes: int=0
	while not job.has("paid_at") and minutes<900:
		pass_minutes(model,1)
		minutes+=1
	return [minutes,Late.goodwill(model,"Cedar Works")]

func steps() -> void:
	check(wait_after("careless","friendly")==[20,0],"a friendly word is enough for a careless customer")
	check(wait_after("careless","firm")==[20,-1],"a firm letter is as fast and costs goodwill")
	check(wait_after("careless","firm",0)==[20,-2],"a firm letter at once costs more")
	check(wait_after("trouble","firm")==[660-Late.SOON,-1],"a firm letter brings no money from a customer that has none")
	check(wait_after("testing","friendly")==[440-Late.SOON,0],"a friendly word does not move a customer that tests you")
	check(wait_after("testing","firm")==[40,0],"a firm letter does, at no cost")
	var model=shop("testing")
	var job: Dictionary=to_due(model)
	Late.take(model,0,"friendly")
	check(CashOutlook.project(model).events==[{"minute":int(model.s.minute)+Late.PROMISE_MINUTES,"amount":900}],"the promise is in the forecast")
	check(Late.take(model,0,"firm")=="Give Cedar Works time to answer first." and job.overdue.steps.size()==1,"one step at a time")
	pass_minutes(model,Late.PROMISE_MINUTES)
	check(str(model.s.events[0]).contains("has not kept the date it promised") and CashOutlook.project(model).events.is_empty(),"the broken promise is told and leaves the forecast")
	check(Late.can(model,job,"firm"),"now a firm letter can follow")
	Late.take(model,0,"ask")
	check(job.overdue.known,"a visit finds the reason out")
	# The moment: a note before the date.
	var early=shop("careless")
	check(Late.can_note(early,early.s.jobs[0]) and Late.note(early,0)=="Cedar Works knows the date and the amount.","a note can go out before the date")
	check(not Late.can_note(early,early.s.jobs[0]),"once")
	check(to_due(early).has("paid_at"),"and whoever would have forgotten pays on time")
	var poor=shop("trouble")
	Late.note(poor,0)
	check(not to_due(poor).has("paid_at"),"a note does not fill an empty account")

func instalments() -> void:
	var model=shop("trouble",1000)
	var cash: float=model.s.cash
	var job: Dictionary=to_due(model)
	Late.take(model,0,"plan")
	check(not Late.can(model,job,"plan"),"a plan is offered once")
	pass_minutes(model,Late.FIRST_PART)
	check(is_equal_approx(model.s.cash,cash+333) and Late.owed(job)==667 and int(model.s.finance.receivables)==667 and Ledger.balance(model,"receivables")==66700,"the first part is in and the rest is owed")
	pass_minutes(model,Late.PART_MINUTES*2)
	check(job.has("paid_at") and is_equal_approx(model.s.cash,cash+1000) and Late.goodwill(model,"Cedar Works")==1,"all three parts came to the last dollar, and the customer is grateful")
	check(Ledger.valid_journal(model.s),"the journal is sound")
	var tester=shop("testing")
	job=to_due(tester)
	Late.take(tester,0,"plan")
	pass_minutes(tester,Late.FIRST_PART+Late.PART_MINUTES*2)
	check(Late.part_paid(job)==300 and not job.has("paid_at"),"a customer that tests you stops after the first part")

func stop() -> void:
	var model=shop("trouble")
	var job: Dictionary=to_due(model)
	var next: Dictionary=model.s.jobs[1]
	next.customer="Cedar Works"
	Late.take(model,0,"stop")
	check(Late.stopped(model,next) and not Late.stopped(model,model.s.jobs[2]),"new work for this customer waits, other work does not")
	check(model.reason(next)=="You stopped new work for Cedar Works until it pays.","the order says why it waits")
	model.release_work()
	check(next.status=="Backlog" and model.s.jobs[2].status!="Backlog","the floor starts the next order instead")
	Late.take(model,0,"resume")
	check(not Late.stopped(model,next),"the owner can start work again")
	model.release_work()
	model.s.cap=20
	model.release_work()
	check(next.status!="Backlog","and the order starts")
	check(not job.has("paid_at"),"the stop brought no money from an empty account")
	check(wait_after("testing","stop")==[20,-1],"a stop moves a customer that tests you, at a price")

func relationship() -> void:
	var model=shop("careless")
	to_due(model)
	var before: int=int(model.quoted_bid(1,false).price)
	pass_minutes(model,Late.SOON)
	Late.take(model,0,"stop")
	var after: int=int(model.quoted_bid(1,false).price)
	check(after==before-roundi(int(Model.BID_CUSTOMERS[1].price)*0.04),"lost goodwill lowers the next offer by 4%%: %d to %d" % [before,after])

func returned() -> void:
	var model=shop("trouble")
	var cash: float=model.s.cash
	to_due(model)
	Late.take(model,0,"plan")
	pass_minutes(model,Late.FIRST_PART)
	check(model.accept_customer_return(0).begins_with("Return accepted"),"a late order can be returned")
	pass_minutes(model,300)
	check(is_equal_approx(model.s.cash,cash) and int(model.s.finance.receivables)==0,"the part that was paid goes back and nothing is owed")

func saves() -> void:
	var model=shop("trouble")
	to_due(model)
	Late.take(model,0,"plan")
	pass_minutes(model,Late.FIRST_PART)
	var loaded=Model.new()
	loaded.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(loaded.s)=="","a save with a late customer loads: "+SaveValidation.problem(loaded.s))
	pass_minutes(loaded,Late.PART_MINUTES*2)
	check(loaded.s.jobs[0].has("paid_at"),"and the plan goes on")
	loaded.s.jobs[0].overdue.parts[0][1]=5000
	check(not Late.valid_state(loaded.s),"an impossible instalment is refused")
	var old=Model.new()
	old.start_business(1,1,false)
	check(Late.valid_state(old.s) and not old.s.business.has("goodwill"),"a business without late customers needs no record")
