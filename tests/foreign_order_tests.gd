extends "res://tests/test_case.gd"
## ACC-6134 (#1747): one order in crowns, a rate that moves until the payment, and three ways to share the risk.
const Model=preload("res://game/sim/simulation.gd")
const Foreign=preload("res://game/sim/foreign_order.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func run() -> void:
	rates()
	ways()
	offer()
	for way in Foreign.WAYS: paid(way)
	nobody_signs()
	returned()
	if failures.is_empty(): print("PASS: foreign order %d checks: one order in crowns, a moving rate, three ways to share the risk." % checks)
	quit(1 if not failures.is_empty() else 0)

func shop(run_seed: int=3):
	var model=Model.new()
	model.start_business(1,1,false)
	model.s.class_seed=run_seed
	model.s.business.shift=2
	return model

func rates() -> void:
	var up: int=0
	var down: int=0
	for run_seed in 60:
		var model=shop(run_seed)
		var first: float=Foreign.rate_at(model,3)
		var later: float=Foreign.rate_at(model,5)
		if later>first*1.03: up+=1
		if later<first*0.97: down+=1
		check(first==Foreign.rate_at(model,3),"a reload meets the same rate")
		for shift in range(2,9):
			var step: float=Foreign.rate_at(model,shift+1)/Foreign.rate_at(model,shift)
			if absf(step-1.0)>Foreign.MOVE+0.005: check(false,"run %d: the rate jumps by %.3f" % [run_seed,step])
	check(up>8 and down>8,"it rises in some runs and falls in others: %d up, %d down of 60" % [up,down])

func ways() -> void:
	check(Foreign.price("firm",0.5)==1700 and Foreign.price("half",0.5)==1666 and Foreign.price("customer",0.5)==1632,"who carries less gets less")
	check(Foreign.worth(1700,"firm",0.5,0.45)==1530 and Foreign.worth(1666,"half",0.5,0.45)==1583 and Foreign.worth(1632,"customer",0.5,0.45)==1632,"when the crown falls the fixed price is the best")
	check(Foreign.worth(1700,"firm",0.5,0.55)==1870 and Foreign.worth(1632,"customer",0.5,0.55)==1632,"when it rises the crown price is")

func offer() -> void:
	var model=shop()
	check(Foreign.offered(model),"the order is offered in shift 2")
	Foreign.next_shift(model)
	check(str(model.s.events[0]).contains("Lindqvist Marin"),"and told")
	model.s.business.shift=1
	check(not Foreign.offered(model) and Foreign.sign_order(model,"firm")=="There is no order from abroad to sign.","not in the first shift")
	model.s.business.shift=9
	Foreign.next_shift(model)
	check(not Foreign.offered(model) and str(model.s.events[0]).contains("Halvorsen Verk has signed"),"a rival in that country takes it in the end")
	model.s.business.shift=2
	model.s.business.authored_day="x"
	check(not Foreign.offered(model),"a role day keeps its orders")

func paid(way: String) -> void:
	var model=shop()
	var signed_at: float=Foreign.rate_now(model)
	check(Foreign.sign_order(model,way).begins_with("Signed.") and not Foreign.offered(model),"%s: signed once" % way)
	model.s.business.shift=3
	Foreign.next_shift(model)
	var job: Dictionary=model.s.jobs.back()
	var agreed: int=Foreign.price(way,signed_at)
	check(job.has("foreign") and int(job.price)==agreed and int(job.id)==model.s.jobs.size()-1,"%s: the order is on the book at the rate of the signature" % way)
	Foreign.next_shift(model)
	check(model.s.jobs.back()==job,"%s: once" % way)
	model.deliver_order(job)
	check(int(job.payment_due)==int(model.s.minute)+440 and Ledger.balance(model,"receivables")==agreed*100,"%s: paid two shifts later" % way)
	var saved: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(saved)=="","%s: it loads between delivery and payment: %s" % [way,SaveValidation.problem(saved)])
	model.s.minute=int(job.payment_due)-1
	model.advance_logistics()
	check(not job.has("paid_at"),"%s: not a minute before" % way)
	model.s.business.shift=5
	var cash: float=model.s.cash
	var revenue: int=Ledger.balance(model,"revenue")
	var result: float=model.shift_finances().operating_result
	model.s.minute+=1
	model.advance_logistics()
	var expected: int=Foreign.worth(agreed,way,signed_at,Foreign.rate_at(model,5))
	check(job.has("paid_at") and is_equal_approx(model.s.cash,cash+expected) and int(job.price)==expected,"%s: the till gets %d at the new rate" % [way,expected])
	check((expected==agreed)==(way=="customer"),"%s: only a fixed price stays as agreed: %d and %d" % [way,agreed,expected])
	check(Ledger.balance(model,"receivables")==0 and Ledger.balance(model,"revenue")==revenue-(expected-agreed)*100,"%s: the difference is revenue" % way)
	check(is_equal_approx(model.shift_finances().operating_result,result+expected-agreed),"%s: and part of the result of the shift: %s" % [way,model.shift_finances()])
	var loaded=Model.new()
	loaded.s=saved
	loaded.s.business.shift=5
	loaded.s.minute=int(job.payment_due)
	loaded.advance_logistics()
	check(is_equal_approx(loaded.s.cash,model.s.cash) and loaded.s.ledger.accounts==model.s.ledger.accounts and int(loaded.s.earned)==int(model.s.earned),"%s: a reload before the payment ends in the same books" % way)
	check(model.state_problem()=="" and Ledger.valid_journal(model.s),"%s: the books agree: %s" % [way,model.state_problem()])
	var state: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(state)=="","%s: the save loads: %s" % [way,SaveValidation.problem(state)])
	state.business.abroad.way="nobody"
	check(not Foreign.valid_state(state),"%s: a broken record is refused" % way)

## A business that never signs has the same orders and money as before.
func nobody_signs() -> void:
	var model=shop()
	var books: String=JSON.stringify([model.s.jobs,model.s.cash,model.s.finance,model.s.ledger])
	for shift in range(1,11):
		model.s.business.shift=shift
		Foreign.next_shift(model)
	check(JSON.stringify([model.s.jobs,model.s.cash,model.s.finance,model.s.ledger])==books and not model.s.business.has("abroad"),"without a signature nothing but the news changes")

## A return before the payment cancels the invoice; one after it refunds what really came in. A late one is billed at less.
func returned() -> void:
	for after in [false,true]:
		var model=shop()
		Foreign.sign_order(model,"firm")
		model.s.business.shift=3
		Foreign.next_shift(model)
		var job: Dictionary=model.s.jobs.back()
		var opening: float=model.s.cash
		var revenue: int=Ledger.balance(model,"revenue")
		model.s.minute=int(job.due)+1
		model.deliver_order(job)
		check(int(job.price)<Foreign.price("firm",model.s.business.abroad.rate),"a late delivery is billed at less")
		# ACC-6417: the other two ways carry the same deduction, so the three stay comparable.
		check(Foreign.billed(model.s.business.abroad,"firm",int(job.price))==int(job.price) and Foreign.billed(model.s.business.abroad,"half",int(job.price))==roundi(Foreign.price("half",model.s.business.abroad.rate)*int(job.price)/float(Foreign.price("firm",model.s.business.abroad.rate))),"each way is billed at less")
		if after:
			model.s.business.shift=5
			model.s.minute=int(job.payment_due)
			model.advance_logistics()
			check(job.has("paid_at") and int(model.s.business.abroad.agreed)!=int(job.price),"paid at another rate")
		check(model.accept_customer_return(int(job.id)).begins_with("Return accepted"),"the goods come back")
		var kept: int=Ledger.balance(model,"revenue")+int(model.s.ledger.pending.revenue)/Ledger.MICRO
		check(is_equal_approx(model.s.cash,opening) and kept==revenue and Ledger.balance(model,"receivables")==0,"nothing is left of it, after payment %s: %s and %s cash, %s and %s revenue" % [after,opening,model.s.cash,revenue,kept])
		check(model.state_problem()=="","the books agree: "+model.state_problem())
