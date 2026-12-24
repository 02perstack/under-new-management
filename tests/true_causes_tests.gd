extends "res://tests/test_case.gd"
## The report names what really held the late orders up, also when it was put right before the shift ended (T-001), and a paid
## service really services the machine (G-094, T-002).
const Model=preload("res://game/sim/simulation.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const Card=preload("res://game/ui/shift_problem_card.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	causes()
	records()
	service()
	for kind in Insights.STORIES:
		for text in Insights.STORIES[kind]: check(L.spanish_entry(text)!="","no Spanish for: "+text)
	for text in ["The record does not say why.","It still broke down later, at %s."]: check(L.spanish_entry(text)!="","no Spanish for: "+text)
	if failures.is_empty(): print("PASS: true causes %d checks: the report names the fault that held late orders up, and a paid service resets the wear." % checks)
	quit(0 if failures.is_empty() else 1)

## The working shop played to the end, with something wrong from minute 40 to 110 and put right again.
func played(wrong: Callable) -> Model:
	var model=Model.new()
	model.start_business(1,1,true)
	while not model.shift_ended():
		wrong.call(model,int(model.s.minute)>=40 and int(model.s.minute)<110)
		model.tick()
	return model

func assembly(model) -> Array: return model.s.stations.filter(func(station): return int(station.kind)==Model.ASSEMBLY)

func causes() -> void:
	var broken=played(func(model,on): for station in assembly(model): station.broken=on)
	check(Insights.cause_kind(broken)=="breakdown" and Insights.cause(broken).contains("Assembly while it was broken down"),"a repaired breakdown is still the cause: "+Insights.cause(broken))
	var stopped=played(func(model,on): for station in assembly(model): station.outages=[[40,110]] if on else [])
	check(Insights.cause_kind(stopped)=="stopped" and Insights.cause(stopped).contains("while it was stopped"),"so is a planned stop: "+Insights.cause(stopped))
	var away=played(func(model,on):
		for worker in model.s.workers:
			if Model.ASSEMBLY in worker.skills: worker.personal_leave=[[40,110]] if on else [])
	check(Insights.cause_kind(away)=="people" and Insights.cause(away).contains("nobody who can run it was there"),"so is an absence: "+Insights.cause(away))
	var empty=played(func(model,on):
		if model.s.minute==0: model.set_meta("stock",model.s.supply.stock.duplicate())
		model.s.supply.stock=[0,0,0] if model.s.minute<110 else model.get_meta("stock").duplicate())
	check(Insights.cause_kind(empty)=="material" and Insights.cause(empty).contains("material"),"so is late stock: "+Insights.cause(empty))
	for model in [broken,stopped,away,empty]:
		check(not Insights.cause(model).contains("shorten the walk") and not Insights.suggestion(model).contains("shorten the walk"),"no walking advice for a fault, at the top or lower down")
		check(Insights.suggestion(model).contains(Insights.cause(model).get_slice("\n",0)) or Insights.cause(model)==Insights.suggestion(model),"the page tells one story: "+Insights.suggestion(model))
	var plain=played(func(_model,_on): pass)
	check(Insights.cause_kind(plain)=="wait" and Insights.cause(plain).contains("shorten the walk to Assembly"),"without a fault, a wait that is largely walking still says so: "+Insights.cause(plain))
	for job in plain.s.jobs: job.erase("held")
	check(Insights.cause(plain).contains("The record does not say why.") and not Insights.cause(plain).contains("Try next") and Insights.cause_kind(plain)=="","an order book from before the record says that the cause is not known: "+Insights.cause(plain))

func records() -> void:
	var model=played(func(_model,_on): pass)
	check(model.state_problem().is_empty(),"a shift with the record is valid: "+model.state_problem())
	for damage in [{"1:gossip":3},{"x:walk":3},{"1:walk":-1},[]]:
		var copy=model.copy_model()
		copy.s.jobs[0].held=damage
		check(not copy.state_problem().is_empty(),"a damaged record is refused: "+str(damage))

## An evening whose problem is a stop of Assembly, a machine that is nearly worn out.
func evening(answer: String) -> Model:
	var model=Model.new()
	model.start_business(1,1,true)
	for shift in 3:
		while not model.shift_ended(): model.tick()
		if shift<2: model.next_business_shift()
	var at: int=model.s.stations.find_custom(func(station): return int(station.kind)==Model.ASSEMBLY)
	for station in model.s.stations: station.broken=false
	model.s.stations[at].wear=150
	model.s.business.get_or_add(Problems.KEY,{}).next={"kind":"stop","station":at,"step":Model.ASSEMBLY,"name":model.station_name(model.s.stations[at]),"from":20,"minutes":60,"shift":int(model.s.business.shift)+1,"answer":""}
	Problems.choose(model,answer)
	model.next_business_shift()
	return model

func service() -> void:
	var paid=evening("tonight")
	var at: int=int(Problems.record(paid).now.station)
	check(int(paid.s.stations[at].wear)==0,"a service done tonight resets the wear, it is %d" % int(paid.s.stations[at].wear))
	for answer in ["","later"]:
		var model=evening(answer)
		check(int(model.s.stations[at].wear)==150,"'%s': nothing is serviced before the stop" % answer)
		model.s.stations[at].wear=0 # so that it lasts until its stop
		var stop: Dictionary=Problems.record(model).now
		while int(model.s.minute)-model.shift_start()<int(stop.from): model.tick()
		model.s.stations[at].wear=90
		while int(model.s.minute)-model.shift_start()<int(stop.from)+int(stop.minutes): model.tick()
		check(int(model.s.stations[at].wear)==0,"'%s': the announced stop is maintenance, so it resets the wear too, it is %d" % [answer,int(model.s.stations[at].wear)])
	check(not Card.outcome(paid).contains("still broke down"),"a machine that kept running is not said to have failed")
	while int(paid.s.minute)-paid.shift_start()<97: paid.tick()
	paid.s.stations[at].broken=true
	paid.tick()
	paid.s.stations[at].broken=false
	check(Card.outcome(paid).contains("It still broke down later, at %s." % Card.clock(paid,98)),"a breakdown after the service is told, also when it has been repaired: "+Card.outcome(paid))
	check(paid.state_problem().is_empty(),"and the save stays valid: "+paid.state_problem())
