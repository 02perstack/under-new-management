extends "res://tests/test_case.gd"
## #1588: small projects with a wide range of results, funded, delayed or closed at fixed dates and judged as one set.
const Model=preload("res://game/sim/simulation.gd")
const Bets=preload("res://game/sim/small_bets.gd")

func business():
	var m=Model.new()
	m.start_business(1)
	m.s.cash=20000.0
	return m

## The next shift without playing the minutes between: only the date matters here.
func next_date(m) -> void:
	m.s.business.shift+=1
	m.begin_shift_finances()

func cents(m) -> int: return roundi(float(m.s.cash)*100.0)

func run() -> void:
	# The range, over many saved states (#1836).
	var kinds: Array=[0,0,0]
	var deals: int=2000
	for seed_value in deals:
		for bet in Bets.deal(seed_value*7919):
			kinds[bet.kind]+=1
			var limits: Array=Bets.RETURNS[bet.kind]
			if int(bet.amount)<int(limits[0]) or int(bet.amount)>int(limits[1]): check(false,"%d is outside the range of its class" % bet.amount)
	var total: float=float(deals*Bets.IDEAS.size())
	for kind in 3: check(absf(kinds[kind]*100.0/total-float(Bets.CHANCE[kind]))<2.0,"%s comes in %.1f%% of the ideas, said %d%%" % [Bets.CLASSES[kind],kinds[kind]*100.0/total,Bets.CHANCE[kind]])
	check(Bets.deal(41)==Bets.deal(41) and Bets.deal(41)!=Bets.deal(42),"the same state gives the same results")
	var good: Array=Bets.chances([true,true])
	var weak: Array=Bets.chances([false,false])
	check(good[2]>float(Bets.CHANCE[2]) and weak[2]<2.0 and absf(good[0]+good[1]+good[2]-100.0)<0.001,"a good sign raises the chance of very much, two weak ones all but end it: %s %s" % [good,weak])

	# Fund, wait or close at every date (#1837).
	var m=business()
	check(Bets.view(m,"lid").needed==420 and Bets.view(m,"lid").chances==[60.0,30.0,10.0] and not m.s.has(Bets.KEY),"the range and the costs are known before the money is spent")
	var start: int=cents(m)
	check(Bets.fund(m,"lid").begins_with("Paid.") and start-cents(m)==6000,"the first stage costs $60, once")
	check(Bets.fund(m,"lid").begins_with("You have decided") and start-cents(m)==6000,"one decision at each date")
	check(Bets.view(m,"lid").signs.is_empty(),"what it teaches is not known at once")
	next_date(m)
	var after_one: Dictionary=Bets.view(m,"lid")
	check(after_one.signs.size()==1 and after_one.spent==60 and after_one.needed==360 and after_one.chances!=[60.0,30.0,10.0],"at the next date the lesson is in, and spent and needed stand apart")
	next_date(m) # waited one date
	check(Bets.view(m,"lid").spent==60 and Bets.date(m)==3,"waiting costs nothing but a date")
	Bets.fund(m,"lid")
	next_date(m)
	Bets.fund(m,"lid")
	check(Bets.close(m,"lid").begins_with("You have decided"),"what is fully paid is not closed at the same date")
	var before: int=cents(m)
	next_date(m)
	var amount: int=int(m.s[Bets.KEY].bets.lid.amount)
	check(cents(m)-before==amount*100 and Bets.view(m,"lid").returned==amount,"the result comes in with the next shift")
	next_date(m)
	check(cents(m)-before==amount*100 and Bets.over(m) and Bets.fund(m,"kit").contains("last date"),"once only, and after the last date nothing more is funded")
	for wanted in Bets.IDEAS[0].costs.size():
		var c=business()
		for stage in wanted+1:
			Bets.fund(c,"kit")
			if stage<wanted: next_date(c)
		if wanted<2:
			next_date(c)
			var spent: int=int(Bets.view(c,"kit").spent)
			check(Bets.close(c,"kit").begins_with("Closed.") and Bets.view(c,"kit").state=="closed" and Bets.view(c,"kit").needed==0,"closed after stage %d" % (wanted+1))
			for i in 5: next_date(c)
			check(Bets.view(c,"kit").spent==spent and not Bets.view(c,"kit").has("returned") and Bets.verdict(c).saved==370-spent,"a closed idea costs and brings nothing more")
		else:
			next_date(c)
			check(Bets.close(c,"kit").contains("no longer open"),"a paid out idea cannot be closed")
	check(Bets.close(business(),"kit").begins_with("Nothing is paid"),"nothing to close before the first stage")

	# The whole set (#1838): the ledger agrees, one winner pays for the rest, and a set can fail completely.
	var winner: Dictionary=whole_set(func(b): return b.kinds.count(2)==1)
	check(winner.verdict.final and winner.verdict.paid_off>=1 and winner.verdict.net>0 and winner.verdict.losing>=1,"one winner pays for the others: %s" % winner.verdict)
	check(winner.verdict.net*100==winner.cash,"the verdict is the money that moved: %s, %d" % [winner.verdict,winner.cash])
	check(winner.ledger==winner.cash,"and the ledger says the same")
	var failed: Dictionary=whole_set(func(b): return b.kinds.count(0)==Bets.IDEAS.size())
	check(failed.verdict.final and failed.verdict.returned==0 and failed.verdict.paid_off==0 and failed.verdict.losing==Bets.IDEAS.size() and failed.verdict.net==-failed.verdict.spent,"a set in which every project fails is told as it is")

	# Saving.
	var saved: Dictionary=JSON.parse_string(JSON.stringify(m.s))
	check(Bets.valid_state(preload("res://game/sim/save_validation.gd").normalize(saved)) and Bets.valid_state({}),"a saved set loads, and a save without one too")
	var forged: Dictionary=m.s.duplicate(true)
	forged[Bets.KEY].bets.lid.amount=9000
	check(not Bets.valid_state(forged),"a result that was not drawn is refused")
	var copy=m.copy_model()
	check(copy.s[Bets.KEY]==m.s[Bets.KEY],"a loaded factory keeps the same results")
	await page()
	if failures.is_empty(): print("PASS: small bets %d checks: wide results, fixed dates, and one verdict on the whole set." % checks)
	else: print("FAIL: %d small bets checks failed." % failures.size())
	quit(int(not failures.is_empty()))

## A set whose hidden results meet `wanted`, funded to the end.
func whole_set(wanted: Callable) -> Dictionary:
	for offset in 4000:
		var kinds: Array=Bets.deal(offset).map(func(bet): return bet.kind)
		if not wanted.call({"kinds":kinds}): continue
		var m=business()
		Bets.open_set(m)
		var dealt: Array=Bets.deal(offset)
		m.s[Bets.KEY].seed=offset
		for i in Bets.IDEAS.size(): m.s[Bets.KEY].bets[Bets.IDEAS[i].id].merge(dealt[i],true)
		check(Bets.valid_state(m.s),"the set is a valid one")
		var start: int=cents(m)
		for stage in 3:
			for row in Bets.IDEAS: Bets.fund(m,row.id)
			next_date(m)
		var booked: int=0
		for entry in m.s.ledger.entries:
			if entry.kind!="small_bet": continue
			for line in entry.lines: if line.account=="cash": booked+=int(line.debit_cents)-int(line.credit_cents)
		return {"verdict":Bets.verdict(m),"cash":cents(m)-start,"ledger":booked}
	check(false,"no such set was found")
	return {"verdict":{"final":false,"paid_off":0,"net":0,"losing":0,"returned":1,"spent":0},"cash":1,"ledger":0}

func page() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 3: await process_frame
	if game.shell.is_open(): game.shell.enter_session()
	game.launch_business(1)
	for i in 3: await process_frame
	var desk=game.finance_surface
	desk.show_bets()
	check(game.report_text.text.contains("nothing (60%)") and game.report_text.text.contains("Never funded")==false,"the page shows the range first")
	Bets.fund(game.model,"lid")
	desk.show_bets()
	check(game.report_text.text.contains("Date 1 of 5") and game.report_text.text.contains("Spent so far $60") and game.report_text.text.contains("THE WHOLE SET"),"and then the date, the money and the set")
	game.queue_free()
	for i in 3: await process_frame
