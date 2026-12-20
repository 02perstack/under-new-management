extends "res://tests/test_case.gd"
## #1270 (ACC-3500): one customer's revenue, direct cost, returns and late orders, including open overdue ones.
const Model=preload("res://game/sim/simulation.gd")
const Account=preload("res://game/sim/customer_account.gd")
const L=preload("res://game/ui/localization.gd")

const NAME="Northline Service"

func order(model, price: int, due: int) -> Dictionary:
	var job: Dictionary=model.new_order(model.s.jobs.size(),0)
	job.merge({"customer":NAME,"price":price,"due":due},true)
	model.s.jobs.append(job)
	return job

func run() -> void:
	due_cohort()
	L.select_locale("en")
	if failures.is_empty(): print("PASS: customer account %d checks: ACC-3500" % checks)
	quit(0 if failures.is_empty() else 1)

func due_cohort() -> void:
	var model=Model.new()
	model.start_business(1,1)
	model.s.minute=50
	var shipped: Dictionary=order(model,1000,60)
	model.deliver_order(shipped)
	order(model,700,40)
	order(model,500,400)
	var account: Dictionary=Account.summary(model,NAME)
	check(account.delivered==1 and account.delivered_on_time==1,"delivered-only service reads 1 of 1: %s" % str(account))
	check(account.due==1 and account.due_on_time==0 and account.overdue==1,"the open overdue order is in the due cohort: %s" % str(account))
	model.s.minute=61
	account=Account.summary(model,NAME)
	check(account.due==2 and account.due_on_time==1 and account.overdue==1,"due cohort reads 1 of 2: %s" % str(account))
	check(account.revenue==1000 and account.returns==0,"only delivered work is revenue: %s" % str(account))
	shipped.cogs_cents=25000
	check(model.accept_customer_return(shipped.id).begins_with("Return accepted"),"return accepted")
	account=Account.summary(model,NAME)
	check(account.revenue==0 and account.returns==1 and account.direct_cost_cents==25000,"a return removes revenue and keeps cost: %s" % str(account))
	var text: String=model.bid_summary(0)
	check(text.contains("Account: revenue $0 · direct cost $250 · 1 returned") and text.contains("Due so far: 1 of 2 on time · 1 open and overdue"),"shown on the next offer: %s" % text)
	L.select_locale("es")
	check(L.untranslated_parts(Account.lines(model,NAME)).is_empty(),"Spanish: %s" % str(L.untranslated_parts(Account.lines(model,NAME))))
