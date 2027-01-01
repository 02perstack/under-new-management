extends "res://tests/test_case.gd"
## ACC-6407 (#1744): a small pattern among honest mistakes, three duties that can be shared, and a talk that can wrong somebody.
const Model=preload("res://game/sim/simulation.gd")
const Purchases=preload("res://game/sim/small_purchases.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func run() -> void:
	closed_book()
	pattern()
	duties()
	for cause in Purchases.CAUSES:
		talk(cause,"ask")
		talk(cause,"accuse")
	supplier()
	leaver()
	never_held()
	real_shift()
	broken()
	if failures.is_empty(): print("PASS: small purchases %d checks: a hidden pattern, shared duties and a fair talk." % checks)
	quit(1 if not failures.is_empty() else 0)

## A run whose book hides this cause.
static func seed_for(cause: String) -> int:
	for run_seed in range(1,200):
		if ("taken" if Purchases.Draws.chance(Purchases.TAKEN_CHANCE,run_seed,"purchase_cause","book",0) else "list")==cause: return run_seed
	return 0

func shop(cause: String="taken", open: bool=true):
	var model=Model.new()
	model.start_business(1,1,false)
	model.s.class_seed=seed_for(cause)
	if open: check(Purchases.start(model).contains("orders, receives and pays"),"the book opens")
	return model

func play(model, shifts: int) -> void:
	for step in shifts:
		model.s.business.shift=int(model.s.business.shift)+1
		Purchases.next_shift(model)

func money(model) -> String:
	return JSON.stringify([model.s.cash,model.s.finance,model.s.ledger])

## Cash, ledger, expenses and the result of the shift all moved by `spent` since `before`.
func books_agree(model, before: Dictionary, spent: int, what: String) -> void:
	var ledger: int=Ledger.balance(model,"upkeep")+int(model.s.ledger.pending.upkeep)/Ledger.MICRO
	check(is_equal_approx(before.cash-model.s.cash,spent) and is_equal_approx(model.s.finance.expenses-before.expenses,spent) and ledger-before.ledger==spent*100 and is_equal_approx(before.result-model.shift_finances().operating_result,spent),
		"%s: %d spent, cash %s, expenses %s, ledger %d, result %s" % [what,spent,before.cash-model.s.cash,model.s.finance.expenses-before.expenses,ledger-before.ledger,before.result-model.shift_finances().operating_result])
	check(model.state_problem()=="","%s: the books agree: %s" % [what,model.state_problem()])

func now(model) -> Dictionary:
	return {"cash":model.s.cash,"expenses":model.s.finance.expenses,"ledger":Ledger.balance(model,"upkeep")+int(model.s.ledger.pending.upkeep)/Ledger.MICRO,"result":model.shift_finances().operating_result}

func closed_book() -> void:
	var model=shop("taken",false)
	var before: String=money(model)
	play(model,12)
	check(money(model)==before and not model.s.business.has("purchases"),"a business that opens no book has the same money as before")
	check(Purchases.talk(model,"accuse").begins_with("Compare") and Purchases.give(model,"pay","").begins_with("Choose") and Purchases.compare(model)=="There are no slips yet.","and nothing to do")
	model.s.business.authored_day="x"
	check(not Purchases.start(model).contains("orders, receives"),"a role day keeps its money")

func pattern() -> void:
	var model=shop()
	check(Purchases.start(model).contains("opened once"),"once")
	var before: Dictionary=now(model)
	play(model,2)
	check(int(model.s.business.purchases.extra)==0,"it starts with ordinary shifts")
	play(model,7)
	var kept: Dictionary=model.s.business.purchases
	var paid: int=kept.rows.reduce(func(sum,row): return sum+int(row[4]),0)
	books_agree(model,before,paid,"nine shifts")
	var one_sided: Array=Purchases.sums(model).filter(func(row): return Purchases.one_sided(row))
	check(one_sided.size()==1 and one_sided[0].item==kept.item,"one kind stands out: %s" % [Purchases.sums(model)])
	check(kept.rows.any(func(row): return row[4]<row[2]) and kept.rows.any(func(row): return row[1]!=kept.item and row[4]>row[2]),"honest mistakes go both ways")
	check(kept.extra>0 and kept.extra<paid/10,"it is small: %d of %d" % [kept.extra,paid])
	check(Purchases.talk(model,"ask").begins_with("Compare the papers") and Purchases.ask_supplier(model).begins_with("Compare the papers"),"no talk without the papers")
	play(model,20)
	check(kept.rows.size()==60,"ten shifts of slips are kept")

func duties() -> void:
	for case in [[{"order":"Jules"},true,"one gives the order, the same person signs and pays"],[{"order":"Jules","receive":"Ren"},false,"three duties, three people"],[{"pay":""},true,"the owner pays by the delivery note"],
			[{"order":"","receive":"","pay":""},false,"the owner does it all"],[{"order":"Jules","receive":"Jules","pay":"Jules"},false,"an honest person does it all"]]:
		var model=shop()
		for duty in case[0]: Purchases.give(model,duty,case[0][duty])
		var before: Dictionary=now(model)
		play(model,9)
		var kept: Dictionary=model.s.business.purchases
		check((int(kept.extra)>0)==case[1],"%s: %d taken" % [case[2],kept.extra])
		books_agree(model,before,kept.rows.reduce(func(sum,row): return sum+int(row[4]),0)+9*Purchases.HANDOVER*(Purchases.holders(model).size()-1),case[2])
	var model=shop("list")
	for pair in [["order","Jules"],["receive","Ren"]]: Purchases.give(model,pair[0],pair[1])
	play(model,9)
	check(int(model.s.business.purchases.extra)>0,"a wrong price list comes through every set of duties")
	check(Purchases.give(model,"pay","Nobody")=="Choose a duty and somebody who works here.","only people who work here")

func morale(model) -> Array:
	return model.s.workers.map(func(worker): return int(worker.wellbeing.morale))

func talk(cause: String, way: String) -> void:
	var what: String="%s, %s" % [cause,way]
	var model=shop(cause)
	model.Wellbeing.ensure(model)
	play(model,9)
	Purchases.compare(model)
	var kept: Dictionary=model.s.business.purchases
	var crew: Array=morale(model)
	check(Purchases.can_talk(model),"%s: there is something to ask" % what)
	var said: String=Purchases.talk(model,way)
	check(not Purchases.can_talk(model) and Purchases.talk(model,way).begins_with("Compare"),"%s: once" % what)
	if way=="accuse":
		var after: Array=morale(model)
		check(range(crew.size()).all(func(at): return after[at]<crew[at]) and after[0]-crew[0]==(-10 if cause=="taken" else -20),"%s: the whole crew minds, and an innocent person most: %s %s" % [what,crew,after])
		check(int(kept.owed)==0 and kept.end==("silent" if cause=="taken" else ""),"%s: no money and no answer" % what)
		var extra: int=int(kept.extra)
		play(model,6)
		check((int(kept.extra)>extra)==(cause=="list") and int(kept.back)==0,"%s: the price list goes on, the taking stops" % what)
		return
	check(morale(model)==crew,"%s: a question in private hurts nobody" % what)
	check(said.contains("nine days late")==(cause=="taken") and said.contains("price list")==(cause=="list"),"%s: %s" % [what,said])
	var owed: int=int(kept.extra)
	check(owed>0 and int(kept.owed)==owed,"%s: all of it is to come back" % what)
	var saved: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(saved)=="","%s: the save loads: %s" % [what,SaveValidation.problem(saved)])
	var before: Dictionary=now(model)
	play(model,4)
	check(int(kept.back)==owed and int(kept.owed)==0 and int(kept.extra)==owed,"%s: to the last dollar, and nothing new is taken: %s" % [what,kept.back])
	books_agree(model,before,kept.rows.slice(-24).reduce(func(sum,row): return sum+int(row[4]),0)-owed,what)
	var loaded=Model.new()
	loaded.s=saved
	play(loaded,4)
	check(is_equal_approx(loaded.s.cash,model.s.cash) and loaded.s.ledger.pending==model.s.ledger.pending and loaded.s.business.purchases==kept,"%s: a reload before the money comes ends in the same books" % what)

func supplier() -> void:
	var model=shop("list")
	play(model,9)
	Purchases.compare(model)
	check(Purchases.ask_supplier(model).contains("Nobody in the firm did anything wrong.") and model.s.business.purchases.end=="credited" and not Purchases.can_talk(model),"the supplier's copy clears the person before any talk")
	model=shop("taken")
	play(model,9)
	Purchases.compare(model)
	check(Purchases.ask_supplier(model).contains("arose in the firm") and Purchases.can_talk(model),"or it leaves the question open")
	check(Purchases.ask_supplier(model).begins_with("Compare"),"the supplier is asked once")

func leaver() -> void:
	var model=shop()
	play(model,5)
	var extra: int=int(model.s.business.purchases.extra)
	model.s.workers[0].departed=int(model.s.minute)
	play(model,4)
	check(Purchases.holders(model)==[""] and int(model.s.business.purchases.extra)==extra and not Purchases.can_talk(model),"when the person leaves, the owner stands in")

## ACC-6414: only somebody who had a duty on the slips that were too dear can be asked or accused.
func never_held() -> void:
	for who in ["Jules",""]:
		var model=shop("list")
		for duty in Purchases.DUTIES: Purchases.give(model,duty,who)
		play(model,9)
		Purchases.compare(model)
		model.Wellbeing.ensure(model)
		var crew: Array=morale(model)
		check(Purchases.open_question(model) and not Purchases.can_talk(model),"held by '%s' from the start: there is a question, but not for %s" % [who,model.s.business.purchases.person])
		check(Purchases.talk(model,"accuse").begins_with("Compare") and morale(model)==crew,"and nobody is accused")
		check(Purchases.ask_supplier(model).contains("price list") and model.s.business.purchases.end=="credited","the supplier still answers it")
	var model=shop("list")
	play(model,9)
	for duty in Purchases.DUTIES: Purchases.give(model,duty,"Jules")
	play(model,2)
	Purchases.compare(model)
	check(Purchases.can_talk(model),"somebody who held the papers of older slips can be asked")
	play(model,10)
	check(Purchases.open_question(model) and not Purchases.can_talk(model),"until those slips are gone")

## Through the real change of shift, with the wages and the other costs around it.
func real_shift() -> void:
	var model=shop()
	model.s.minute=model.shift_start()+model.SHIFT_LENGTH
	model.next_business_shift()
	var kept: Dictionary=model.s.business.purchases
	check(kept.rows.size()==6 and int(kept.rows[0][0])==2 and model.shift_finances().upkeep>=200,"the slips are part of the new shift's costs: %s" % [model.shift_finances()])
	check(model.state_problem()=="","the books agree: "+model.state_problem())

func broken() -> void:
	for change in [["end","fled"],["owed",-1],["duties",{}],["item","gold"],["rows",[[1]]],["person",3],["compared","yes"]]:
		var model=shop()
		play(model,1)
		check(Purchases.valid_state(model.s),"valid")
		model.s.business.purchases[change[0]]=change[1]
		check(not Purchases.valid_state(model.s),"a broken %s is refused" % change[0])
