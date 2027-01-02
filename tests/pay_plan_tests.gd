extends "res://tests/test_case.gd"
## #1638 (ACC-6806 to ACC-6809): wages for a year, a bonus that can go wrong and a share in the profit. Every amount is paid once.
const Model=preload("res://game/sim/simulation.gd")
const Pay=preload("res://game/sim/pay_plan.gd")
const Ui=preload("res://game/ui/pay_ui.gd")
const Calendar=preload("res://game/sim/cash_calendar.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Statements=preload("res://game/sim/statements.gd")
const Sites=preload("res://game/sim/site_market.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Visits=preload("res://game/sim/floor_visits.gd")
const People=preload("res://game/sim/people.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const WageTax=preload("res://game/sim/wage_tax.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const SmallBets=preload("res://game/sim/small_bets.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	off()
	wages()
	bonus()
	share()
	loss()
	absent()
	between_years()
	campaign_end()
	two_sites()
	calendar()
	saves()
	await pages()
	await last_chapter()
	await failed()
	for failure in failures: printerr(failure)
	print(("PASS: pay plan %d checks: ACC-6806 ACC-6807 ACC-6808 ACC-6809" % checks) if failures.is_empty() else ("FAIL: pay plan %d of %d checks" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)

func business(level: int=0, team: String=""):
	var model=Model.new()
	model.start_business(0,1,false)
	set_cash(model,90000)
	Wellbeing.ensure(model)
	if level>0:
		check(Pay.agree(model,level,team)=="Pay is agreed. It begins with the next shift and holds for sixteen shifts.","agreed")
		close(model)
	return model

## Nobody gives notice, so that a year has the same people to its end.
func content(model) -> void:
	Wellbeing.ensure(model)
	for worker in model.s.workers:
		worker.wellbeing.morale=80
		worker.wellbeing.erase("notice")

## The whole change of shift of the game, with the minutes skipped; `done` orders were on time.
func close(model, done: int=0, income: int=0) -> void:
	finish(model,done,income)
	var before: int=int(model.s.business.shift)
	var said: String=model.next_business_shift()
	check(int(model.s.business.shift)==before+1,"the next shift opens: "+said)

func finish(model, done: int=0, income: int=0) -> void:
	model.s.minute=model.shift_limit()
	model.s.completed=done
	if income==0: return
	Ledger.move(model,income,"cash","revenue","test","income:%d" % int(model.s.business.shift))
	model.s.finance.opening_cash+=income # so that the cash rule holds for money without an order

func entries(model, kind: String) -> Array:
	return model.s.ledger.entries.filter(func(entry): return str(entry.ref).begins_with(kind+":"))

func paid(model, kind: String) -> int:
	return entries(model,kind).reduce(func(sum,entry): return sum+entry.lines.reduce(func(more,line): return more+(int(line.debit_cents) if line.account=="wages" else 0),0),0)/100

func sound(model, where: String) -> void:
	check(Ledger.reconciles(model.s) and Ledger.valid_journal(model.s),where+": the cash and the journal agree")
	check(Pay.valid_state(model.s),where+": the record is valid")

## Nobody who agrees nothing sees another figure; an older save has no record.
func off() -> void:
	var model=business()
	var cash: float=model.s.cash
	check(Pay.percent(model)==100 and is_equal_approx(model.worker_wage(model.s.workers[0]),0.5) and Pay.valid_state(model.s),"ACC-6806: without an agreement the wage is the old one")
	for shift in 17: close(model)
	check(is_equal_approx(model.s.cash,cash) and entries(model,"bonus").is_empty() and entries(model,"share").is_empty() and not model.s.business.has("pay") and model.s.workers.all(func(worker): return not worker.has("share")),"ACC-6806: seventeen shifts cost nothing more and record nothing")
	check(Pay.agree(model,500,"none").contains("campaign or sandbox") and Pay.agree(model,100,"gold").contains("campaign or sandbox") and not model.s.business.has("pay"),"ACC-6806: unknown terms are refused")
	model.s.casual_factory=true
	check(not Pay.available(model),"ACC-6806: the Casual Factory has no year of pay")

func wages() -> void:
	var model=business()
	Pay.agree(model,110,"none")
	check(Pay.agree(model,110,"none").begins_with("Pay is agreed") and Pay.percent(model)==100,"ACC-6806: a second click changes nothing, and today is paid as before")
	close(model)
	check(Pay.percent(model)==110 and is_equal_approx(model.worker_wage(model.s.workers[0]),0.55) and int(Pay.current(model).from)==2,"ACC-6806: the next shift has the new wage")
	check(is_equal_approx(model.worker_wage({"wage":0.9,"temporary":{}}),0.9),"ACC-6806: somebody hired for one shift keeps the agreed price")
	check(Pay.agree(model,90,"none")=="The agreement holds until the year is over.","ACC-6806: it holds for the year")
	var cash: float=model.s.cash
	model.spend(0.0,"labor")
	model.pay_crew()
	check(is_equal_approx(cash-model.s.cash,model.wage_per_minute(model.s.minute-1)),"ACC-6806: the floor pays it")
	while int(model.s.business.shift)<17: close(model)
	check(Pay.agree(model,90,"none").begins_with("Pay is agreed"),"ACC-6806: in the last shift the next year can be agreed")
	close(model)
	check(Pay.percent(model)==90 and Pay.book(model).log.size()==1 and int(Pay.book(model).log[0].to)==17 and int(Pay.current(model).from)==18,"ACC-6806: one year follows the other")
	while Pay.current(model).size()>0: close(model)
	close(model)
	check(Pay.percent(model)==90 and Pay.book(model).log.size()==2,"ACC-6806: afterwards the wages stay, and nothing else runs")
	# Two crews, the same year: the wage shows in who stays.
	var morale: Array=[90,110].map(func(level):
		var firm=business(level,"none")
		for shift in 4: close(firm)
		return [firm.s.workers[0].wellbeing.morale,firm.s.workers[0].wellbeing.last_review.reasons,Wellbeing.leavers(firm).size()+firm.s.workers.filter(func(worker): return worker.has("departed")).size()])
	check(morale[0][0]<=morale[1][0]-16 and "paid less than usual" in morale[0][1] and "paid more than usual" in morale[1][1],"ACC-6806: low and high wages do not end alike: %s" % [morale])
	check(morale[0][2]>=morale[1][2],"ACC-6806: nobody more leaves where more is paid: %s" % [morale])

func bonus() -> void:
	var model=business(100,"bonus")
	var goal: int=model.delivery_target()
	var heads: int=model.s.workers.size()
	model.s.crew_rapport={"0:1":4}
	var cash: float=model.s.cash
	var wages_before: int=Ledger.balance(model,"wages")
	close(model,goal)
	check(is_equal_approx(cash-model.s.cash,Pay.BONUS*heads) and paid(model,"bonus")==Pay.BONUS*heads and Ledger.balance(model,"wages")-wages_before==Pay.BONUS*heads*100,"ACC-6807: a good shift pays everybody, as wages")
	check(int(model.s.crew_rapport["0:1"])==5 and "the bonus was earned" in model.s.workers[0].wellbeing.last_review.reasons,"ACC-6807: and brings people closer")
	cash=model.s.cash
	close(model,goal-1)
	check(is_equal_approx(model.s.cash,cash) and int(model.s.crew_rapport["0:1"])==4 and "the bonus was missed" in model.s.workers[0].wellbeing.last_review.reasons,"ACC-6807: a missed one pays nothing, and they blame each other")
	check(int(Talk.state_for(model,0).voice)==50-2*Pay.VOICE,"ACC-6807: both shifts took from the will to speak")
	close(model,goal)
	close(model,goal)
	check(Visits.facts(model).any(func(fact): return fact.kind=="quiet"),"ACC-6807: after some shifts people keep problems to themselves")
	# Somebody ill on that day gets none.
	for worker in model.s.workers: worker.wellbeing.erase("request")
	model.s.workers[0].wellbeing.request={"text":"rest","status":"sick","shift":int(model.s.business.shift),"start":0,"end":99999}
	finish(model,goal)
	check(int(Pay.owed(model).bonus)==Pay.BONUS*(heads-1),"ACC-6807: the bonus is for people at work")
	sound(model,"ACC-6807")
	# The wage tax counts it like every other wage.
	model=business(100,"bonus")
	WageTax.start(model)
	close(model,goal)
	check(is_equal_approx(float(WageTax.book(model).wages),Pay.BONUS*heads),"ACC-6807: the wage tax counts the bonus")

func share() -> void:
	var model=business(100,"share")
	var heads: int=model.s.workers.size()
	for shift in 15:
		content(model)
		close(model,0,1000)
	check(entries(model,"share").is_empty() and int(model.s.workers[0].share)==15,"ACC-6808: nothing is paid within the year")
	model=reloaded(model)
	finish(model,0,1000)
	var due: Dictionary=Pay.owed(model)
	check(due.ends and int(due.profit)==1600000 and int(due.share)==1600/heads*heads,"ACC-6808: a tenth of sixteen thousand: %s" % [due])
	check(due==Pay.owed(model) and entries(model,"share").is_empty(),"ACC-6808: looking pays nothing")
	var cash: float=model.s.cash
	model=reloaded(model)
	model.next_business_shift()
	check(is_equal_approx(cash-model.s.cash,due.share) and paid(model,"share")==due.share,"ACC-6808: paid when the next shift opens")
	check(due.rows.reduce(func(sum,row): return sum+row[2],0)==due.share and due.rows.size()==heads,"ACC-6808: what the people get adds up to what is paid")
	check(Pay.current(model).is_empty() and model.s.workers.all(func(worker): return not worker.has("share")),"ACC-6808: the year is closed")
	var week: Dictionary=Statements.week(model.s,Statements.week_of(int(model.s.minute)))
	check(week.agrees,"ACC-6808: the statements still agree")
	# The same money is in the cash statement and in the cost of wages.
	var without=business(100,"none")
	for shift in 16:
		content(without)
		close(without,0,1000)
	var other: Dictionary=Statements.week(without.s,Statements.week_of(int(without.s.minute)))
	check(other.cash_flow.operating-week.cash_flow.operating==due.share*100 and week.income.expenses.wages-other.income.expenses.wages==due.share*100,"ACC-6808: the cash statement and the accounts both show it, as wages")
	model=reloaded(model)
	cash=model.s.cash
	for shift in 17:
		content(model)
		close(model,0,1000)
	check(entries(model,"share").size()==1 and is_equal_approx(model.s.cash,cash+17000),"ACC-6808: once and only once")
	sound(model,"ACC-6808")
	# A second year begins from nothing and does not pay the first again.
	Pay.agree(model,100,"share")
	close(model)
	for shift in 16:
		content(model)
		close(model,0,500)
	check(entries(model,"share").size()==2 and int(Pay.book(model).log[1].profit)==800000,"ACC-6808: the second year counts its own profit")

func loss() -> void:
	var model=business(100,"share")
	var morale: Array=[]
	for shift in 15: close(model,0,-100)
	finish(model,0,-100)
	var cash: float=model.s.cash
	var same=business(100,"none")
	for shift in 15: close(same,0,-100)
	model.next_business_shift()
	check(is_equal_approx(model.s.cash,cash) and entries(model,"share").is_empty() and int(Pay.book(model).log[0].profit)==-160000 and int(Pay.book(model).log[0].share)==0,"ACC-6808: a loss pays nothing")
	close(same,0,-100)
	for who in model.s.workers.size(): check(int(model.s.workers[who].wellbeing.morale)>=int(same.s.workers[who].wellbeing.morale) and is_equal_approx(model.worker_wage(model.s.workers[who]),same.worker_wage(same.s.workers[who])),"ACC-6808: and takes nothing from the crew")
	check(model.s.events.any(func(line): return str(line).contains("Nobody has to pay anything back")),"ACC-6808: it is said")

func absent() -> void:
	var model=business(100,"share")
	var first: Dictionary=model.s.workers[0]
	for shift in 4: close(model)
	first.wellbeing.request={"text":"rest","status":"sick","shift":int(model.s.business.shift),"start":0,"end":99999}
	for shift in 4: close(model)
	check(int(first.share)==8,"ACC-6808: ill people keep their part")
	content(model)
	Wellbeing.depart(model,0)
	check(People.hire(model).contains("joined"),"ACC-6808: somebody is hired")
	check(model.s.workers.back().name!=first.name,"fixture")
	for shift in 7:
		content(model)
		close(model)
	finish(model,0,20000)
	var due: Dictionary=Pay.owed(model)
	var of: Dictionary={}
	for row in due.rows: of[row[0]]=[row[1],row[2]]
	check(of[first.name][0]==8 and of[model.s.workers.back().name][0]==8 and of[model.s.workers[1].name][0]==16,"ACC-6808: who left and who came has the shifts they were here: %s" % [of])
	check(absi(of[model.s.workers[1].name][1]-2*of[first.name][1])<=1 and of[first.name][1]>0,"ACC-6808: half the shifts, half the share")
	check(Pay.left(model,Pay.years(model).back())==1,"ACC-6809: one person left in the year")
	var cash: float=model.s.cash
	model.next_business_shift()
	check(is_equal_approx(cash-model.s.cash,due.share),"ACC-6808: all of it is paid, also to who left")
	sound(model,"ACC-6808 people")

## A small bet pays between the closing of one year and the opening of the next: no cent falls between two years that follow each other.
func between_years() -> void:
	for team in ["share","bonus"]:
		var model=business(100,team)
		while int(model.s.business.shift)<17:
			content(model)
			if int(model.s.business.shift)>=15: check(SmallBets.fund(model,"kit").begins_with("Paid."),"fixture: the bet is funded")
			close(model,0,1000)
		content(model)
		check(SmallBets.fund(model,"kit").begins_with("Paid."),"fixture: the last stage in the last shift")
		model.s[SmallBets.KEY].bets.kit.amount=5000
		check(Pay.agree(model,100,team).begins_with("Pay is agreed"),"fixture: agreed again")
		close(model,model.delivery_target(),1000)
		var year: Dictionary=Pay.book(model).log[0]
		var fresh: int=int(Pay.owed(model).profit)
		check(int(model.s[SmallBets.KEY].bets.kit.get("returned",0))==5000 and fresh==500000,"ACC-6808: what the bet brings is in the new year (%s): %d" % [team,fresh])
		check(int(year.profit)-int(year.share)*100+fresh==Pay.earned(model)-int(year.open),"ACC-6808: the two years add up to the accounts (%s): %s" % [team,[year.profit,year.share,fresh,Pay.earned(model),year.open]])
		if team=="share": check(int(Pay.owed(model).share)==500/model.s.workers.size()*model.s.workers.size(),"ACC-6808: and the crew gets its tenth of it")
		sound(model,"ACC-6808 between years")

func campaign_end() -> void:
	var model=business(100,"share")
	close(model,0,3000)
	finish(model,0,3000)
	check(not Pay.ends(model),"ACC-6808: the year goes on")
	model.s.business.chapters={"finale_record":{"shift":int(model.s.business.shift)}}
	var due: Dictionary=Pay.owed(model)
	check(due.ends and int(due.profit)==600000 and due.share>0,"ACC-6808: the end of the campaign ends the year")
	Pay.next_shift(model,Pay.close_shift(model))
	check(paid(model,"share")==due.share and Pay.current(model).is_empty(),"ACC-6808: and the share of the shifts so far is paid")
	Pay.next_shift(model,Pay.close_shift(model))
	check(entries(model,"share").size()==1,"ACC-6808: once")

func two_sites() -> void:
	var model=business(110,"bonus")
	var heads: int=model.s.workers.size()
	check(Sites.open_site(model,"canal").contains("Opened"),"fixture: a second site")
	finish(model,model.delivery_target())
	check(int(Pay.owed(model).bonus)==Pay.BONUS*heads,"ACC-6807: the crew out of view earns the bonus too")
	var cash: float=model.s.cash
	model.next_business_shift()
	check(is_equal_approx(cash-model.s.cash,Pay.BONUS*heads) and entries(model,"bonus").size()==1,"ACC-6807: and both crews are paid once")
	check(Pay.crew(model).all(func(worker): return int(worker.share)==1),"ACC-6808: and its shifts count")
	check(Sites.switch(model,"canal").begins_with("Now running"),"fixture: the other site is in view")
	check(is_equal_approx(cash-model.s.cash,Pay.BONUS*heads) and entries(model,"bonus").size()==1,"ACC-6807: a change of view pays nothing again")
	check(Sites.current(model.s)=="canal" and Pay.percent(model)==110 and is_equal_approx(model.worker_wage({}),0.55) and Pay.crew(model).size()==heads and Pay.valid_state(model.s),"ACC-6806: the agreement is one for the business")
	for one in model.s.sites.parked.values(): one.floor.workers[0].share=99
	check(not Pay.valid_state(model.s),"a broken count at the other site is refused")

func calendar() -> void:
	var model=business(100,"share")
	check(Calendar.plan(model,true).rows.all(func(row): return row.kind!="team"),"ACC-6808: no profit, no share in the calendar")
	finish(model,0,5000)
	var heads: int=model.s.workers.size()
	var rows: Array=Calendar.plan(model,true).rows.filter(func(row): return row.kind=="team")
	check(rows.size()==1 and rows[0].day==16 and rows[0].amount==-500/heads*heads,"ACC-6808: the calendar has the day of the share: %s" % [rows])
	model=business(100,"bonus")
	rows=Calendar.plan(model,true).rows.filter(func(row): return row.kind=="team")
	check(rows.size()==16 and rows[0].day==1 and rows[0].amount==-Pay.BONUS*heads and rows.back().day==16,"ACC-6807: and every bonus of the year")
	model=business()
	var usual: Dictionary=Calendar.plan(model,true)
	Pay.agree(model,110,"bonus")
	var higher: Dictionary=Calendar.plan(model,true)
	rows=higher.rows.filter(func(row): return row.kind=="team")
	check(absi(higher.wages-roundi(usual.wages*1.1))<=1 and rows.size()==16 and rows[0].day==2,"ACC-6806: what is agreed for tomorrow is in it already")

func reloaded(model):
	check(model.state_problem()=="","the state is sound: "+model.state_problem())
	var state=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	var loaded=Model.new()
	loaded.s=state
	check(loaded.state_problem()=="" and JSON.stringify(Pay.owed(loaded))==JSON.stringify(Pay.owed(model)),"a save goes on with the same figures: "+loaded.state_problem())
	return loaded

func saves() -> void:
	var model=business(110,"share")
	Pay.book(model).log.append({"percent":100,"team":"bonus","from":1,"to":1,"open":0,"on_time":1,"shipped":2,"wages":10.5,"bonus":60,"share":0,"profit":5,"rows":[["A",1,0]]})
	check(Pay.valid_state(model.s),"a whole record is valid")
	for bad in [["percent",95],["log",{}],["next",{"percent":100}],["now",{"percent":100,"team":"share"}]]:
		var state: Dictionary=model.s.duplicate(true)
		state.business.pay[bad[0]]=bad[1]
		check(not Pay.valid_state(state),"refused: %s" % [bad])
	for bad in [["to",99],["rows",[["A",0,0]]],["profit","much"],["wages",null]]:
		var state: Dictionary=model.s.duplicate(true)
		state.business.pay.log[0][bad[0]]=bad[1]
		check(not Pay.valid_state(state),"refused: %s" % [bad])
	model.s.business.erase("pay")
	model.s.workers[0].share=1
	check(not Pay.valid_state(model.s),"shifts without a year are refused")

## The last chapter ends the year sooner: said before the owner agrees, and named as the reason on the page and in the report.
func last_chapter() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.launch(1,false)
	await settle()
	var model=game.model
	set_cash(model,90000)
	Wellbeing.ensure(model)
	model.s.business.sector=2
	model.s.business.chapters.best={"fabrication":1,"electrical":1}
	fulfil(model)
	model.next_business_shift() # the industrial chapter
	fulfil(model)
	Ui.show(game,game.show_report)
	await settle()
	check(game.report_text.text.contains("fulfils the last chapter of the campaign ends the year sooner"),"ACC-6806: said before the owner agrees: "+game.report_text.text)
	Pay.agree(model,100,"bonus")
	model.next_business_shift()
	check(model.s.business.chapters.current.kind=="finale" and Pay.current(model).team=="bonus","fixture: the last chapter, with a bonus")
	var from: int=int(Pay.current(model).from)
	Ui.show(game,game.show_report)
	await settle()
	check(game.report_text.text.contains("AGREED UNTIL THE END OF SHIFT %d\n" % (from+15)) and game.report_text.text.contains("STILL RUNNING") and not game.report_text.text.contains("fulfilled the last chapter"),"ACC-6806: while it runs nothing has ended")
	fulfil(model)
	model.Chapters.record_close(model) # main.gd does this when the shift ends
	game.ghost=model.copy_model() # the rival has ended its day too, so this is the evening
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale)
		L.select_locale(locale)
		Ui.show(game,game.show_report)
		await settle()
		var text: String=game.report_text.text
		check(text.contains(L.t(Ui.SHORT)) and text.contains(L.f("AGREED UNTIL THE END OF SHIFT %d",[from])+"\n") and not text.contains(L.f("SHIFTS %d TO %d, STILL RUNNING",[from,from])),"ACC-6806: the page names the reason and the real end: "+text)
		game.show_report()
		await settle()
		var told: Node=game.session_panels.comparison.get_node_or_null("PayYear")
		check(told!=null and told.text.contains(L.t(Ui.SHORT)),"ACC-6806: and so does the report")
	check(L.t(Ui.SHORT)!=Ui.SHORT,"ACC-6806: in Spanish")
	game.shell.settings.set_value("accessibility","locale","en")
	L.select_locale("en")
	model.next_business_shift()
	check(Pay.current(model).is_empty() and int(Pay.book(model).log[0].to)==from and Pay.valid_state(model.s),"ACC-6806: the year is closed with that shift")
	Ui.show(game,game.show_report)
	await settle()
	check(game.report_text.text.contains(Ui.SHORT) and not game.report_text.text.contains("ends the year sooner"),"ACC-6806: the reason stays on record, and the next year has its sixteen shifts")
	game.queue_free()
	await settle()

## A failed business has no next shift, so the report promises no money from it.
func failed() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	for origin in [0,1]: # 0 ends with a share, 1 without a cent to pay
		game.model.start_business(0,2,false)
		var model=game.model
		set_cash(model,90000)
		Wellbeing.ensure(model)
		Pay.agree(model,100,"share")
		close(model)
		for shift in 15:
			content(model)
			close(model,0,1000 if origin==0 else -100)
		finish(model,0,1000 if origin==0 else -100)
		set_cash(model,-500)
		game.ghost=model.copy_model()
		check(model.campaign_cash_blocker()=="closed" and Pay.ends(model) and (int(Pay.owed(model).share)>0)==(origin==0),"fixture: failed in the last shift of the year")
		for locale in ["en","es"]:
			game.shell.settings.set_value("accessibility","locale",locale)
			L.select_locale(locale)
			var words: String=L.f("The business has closed. The %s that the crew has earned on top of the wages cannot be paid.",[L.money(Pay.owed(model).share)]) if origin==0 else L.t("The business has closed, so no agreement on pay goes on.")
			game.show_report()
			await settle()
			var told: Node=game.session_panels.comparison.get_node_or_null("PayYear")
			check(told!=null and told.text.contains(words) and not told.text.contains(L.t("Of the cash, %s belongs to the crew. It is paid when the next shift opens.").get_slice("%s",1)),"ACC-6808: the report says that it cannot be paid: "+("" if told==null else told.text))
			Ui.show(game,game.show_report)
			await settle()
			check(game.report_text.text.contains(words) and button(L.t("Agree this for a year"))==null,"ACC-6808: the page too, and nothing can be agreed")
		game.shell.settings.set_value("accessibility","locale","en")
		L.select_locale("en")
	game.queue_free()
	await settle()

func fulfil(model) -> void:
	model.s.minute=model.shift_start()+model.shift_limit()
	for job in model.s.jobs: if job.status!="Delivered":
		job.status="Delivered"
		job.finished=mini(int(job.due),int(model.s.minute))
		model.s.completed+=1

var game
func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func button(text: String) -> Button:
	for node in game.report_links.get_children(): if node is Button and not node.is_queued_for_deletion() and node.text.begins_with(text): return node
	return null

func press(text: String) -> void:
	var found: Button=button(text)
	check(found!=null,"no button: "+text)
	if found!=null: found.pressed.emit()
	await settle()

func pages() -> void:
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.model.start_business(0,1,false)
	var model=game.model
	set_cash(model,90000)
	Wellbeing.ensure(model)
	game.people_surface.open_desk()
	await settle()
	await press(Ui.LINK)
	check(game.report_text.text.contains("No agreement runs. The usual wages.") and game.report_text.text.contains("invented for the game") and game.report_text.text.contains("because a problem can cost the bonus"),"ACC-6806: the page says what each choice does before it is made: "+game.report_text.text)
	await press("Wages a tenth above")
	await press("A share in the profit")
	check(not model.s.business.has("pay"),"ACC-6806: choosing is not agreeing")
	await press("Agree this for a year")
	check(model.s.business.pay.next=={"percent":110,"team":"share"} and game.report_text.text.contains("FROM THE NEXT SHIFT\nWages a tenth above the usual · A share in the profit"),"ACC-6806: agreed on the page")
	await press("Back")
	check(button(Ui.LINK)!=null,"Back leads to the People desk")
	close(model)
	for shift in 15:
		content(model)
		close(model,3,1000)
	finish(model,3,1000)
	var due: Dictionary=Pay.owed(model)
	game.show_report()
	await settle()
	var told: Node=game.session_panels.comparison.get_node_or_null("PayYear")
	check(told!=null and told.text.contains("Of the cash, %s belongs to the crew." % L.money(due.share)),"ACC-6808: the last evening says what of the cash is not the owner's")
	await press(Ui.LINK)
	var text: String=game.report_text.text
	var left: int=Pay.left(model,Pay.years(model).back())
	check(text.contains("People who left: %d\nDeliveries on time: 48 of 48\nWages: $0 · bonus: $0 · share: %s\nProfit before the share, without wear of machines: $16,000.00" % [left,L.money(due.share)]),"ACC-6809: turnover, service and cost stand together: "+text)
	check(text.contains("%s %s" % [due.rows[0][0],L.money(due.rows[0][2])]),"ACC-6808: with the share of each person")
	check(button("Agree this")!=null,"ACC-6806: the next year can be agreed this evening")
	model.next_business_shift()
	Ui.show(game,game.show_report)
	await settle()
	check(game.report_text.text.contains("SHIFTS 2 TO 17\n") and game.report_text.text.contains("share: "+L.money(due.share)),"ACC-6809: the year stays on record")
	Pay.agree(model,90,"bonus")
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	L.select_locale("es")
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		Ui.show(game,game.show_report)
		await settle()
		for english in ["wage","Wage","bonus:","share","SHIFT","CHOICE","People","Profit","invented"]: check(not game.report_text.text.contains(english),"no English left: %s in %s" % [english,game.report_text.text])
		for name in ["Back","The usual wages","Nothing on top","A share in the profit","Agree this for a year"]:
			var link: Button=button(L.t(name))
			if link==null:
				check(false,"no button: "+name)
				continue
			link.grab_focus()
			await settle()
			check(link.has_focus() and game.report_panel.get_global_rect().grow(1).encloses(link.get_global_rect()),"the keys reach %s in %s" % [name,window])
	for message in ["Paid $60 of bonus for the last shift.","Share of the year: $1,600 for the crew.","The new agreement on pay begins.","The year brought no profit, so there is no share. Nobody has to pay anything back.","The agreement holds until the year is over.","the bonus was missed"]: check(L.dynamic(message)!=message,"Spanish: "+message)
	game.queue_free()
	await settle()
