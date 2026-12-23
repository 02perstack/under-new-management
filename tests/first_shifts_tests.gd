extends "res://tests/test_case.gd"
## ACC-5010 to ACC-5012: the first three shifts are winnable for somebody who only does what the game asks for (buys what the
## evening lists, has a broken machine repaired when it stops), better for somebody who also shortens the line, and still
## lost for somebody who does nothing.

const Insights=preload("res://game/ui/report_insights.gd")
const Model=preload("res://game/sim/simulation.gd")

func run() -> void:
	for origin in 3:
		for difficulty in 3:
			var label: String="start %d %s" % [origin,Model.DIFFICULTIES[difficulty]]
			var follows: Array=play(origin,difficulty,true,false)
			check(follows.min()>=3,"%s: doing what the game asks for keeps at least three promises in each shift %s" % [label,follows])
			var idle: Array=play(origin,difficulty,false,false)
			check(idle[1]<=1 and idle[2]==0,"%s: doing nothing still loses the second and third shift %s" % [label,idle])
			if origin==1:
				var better: Array=play(origin,difficulty,true,true)
				check(better.reduce(func(a,b): return a+b)>=follows.reduce(func(a,b): return a+b)+5,"%s: a shorter line is worth more than following %s %s" % [label,better,follows])
	overnight()
	promises()
	if failures.is_empty(): print("PASS: first shifts (%d checks)" % checks)
	quit(0 if failures.is_empty() else 1)

## Promises kept in shifts 1 to 3.
func play(origin: int, difficulty: int, follows: bool, shorter_line: bool) -> Array:
	var model=Model.new()
	model.start_business(origin,difficulty,true)
	if origin==0: for kind in 3: model.place(kind,Vector2i(1+2*kind,4))
	if shorter_line: for kind in 3: model.place(kind,Vector2i(1+2*kind,4),kind)
	var kept: Array=[]
	for shift in 3:
		while not model.shift_ended():
			model.tick()
			if follows: repair(model)
		kept.append(model.on_time())
		if follows: buy(model)
		check(model.next_business_shift().begins_with("New shift") and model.validate_state(),"shift %d opens" % (shift+2))
	return kept

func repair(model) -> void:
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if not station.get("broken",false) or int(station.get("service_left",0))>0: continue
		if int(model.s.supply.get("spares",0))>0: model.service_station(index)
		else: model.buy_spare() # refused while one is on its way

func buy(model) -> void:
	for lot in 6:
		var short: Dictionary=Insights.shortages(model)
		if short.lines.is_empty(): return
		if short.kinds.is_empty():
			model.buy_spare()
			return
		for kind in short.kinds: model.buy_material(kind)

func evening() -> Model:
	var model=Model.new()
	model.start_business(1,1,true)
	while not model.shift_ended(): model.tick()
	return model

func overnight() -> void:
	var model=evening()
	model.s.supply.stock[0]=0
	var said: Array=[model.buy_material(0,0),model.buy_material(0,2),model.buy_spare()]
	check(said[0].ends_with("Here when the next shift opens.") and said[1].ends_with("Arrival 20m into the next shift.") and said[2].ends_with("Here when the next shift opens."),"the evening says when it arrives "+str(said))
	model.next_business_shift()
	check(model.s.supply.stock[0]==Model.SUPPLY_LOT and model.s.supply.spares==1 and model.s.supply.spare_due==0,"what was ordered in the evening is there at the opening")
	check(model.s.supply.incoming.size()==1 and model.s.supply.incoming[0].arrival==model.s.minute+20,"the cheaper, slower supplier still costs time")
	model.tick()
	check(model.s.supply.spares==1 and model.validate_state(),"the part is counted once")
	check(model.buy_material(0,0).ends_with("Arrival in 28m."),"during a shift a delivery takes its full time")

func promises() -> void:
	for difficulty in 3:
		var model=evening()
		model.s.business.difficulty=difficulty
		var clear=model.copy_model()
		for job in clear.s.jobs: job.status="Delivered"
		var open: int=model.open_orders()
		var first: int=model.s.jobs.size()
		model.next_business_shift()
		clear.next_business_shift()
		var wait: int=open*Model.SHIFT_LENGTH/Model.PROMISED_A_SHIFT[difficulty]
		check(open>0 and range(first+2,first+6).all(func(id): return model.s.jobs[id].due==clear.s.jobs[id].due+wait),"%d open orders move the new promises back by %d minutes" % [open,wait])
		check(range(first,first+2).all(func(id): return model.s.jobs[id].due>=clear.s.jobs[id].due and model.s.jobs[id].due<=model.shift_start()+Model.SHIFT_LENGTH),"the chapter's promises stay inside the shift")
	# A role day was written and measured on fixed terms, and keeps them.
	var day=evening()
	day.s.business.authored_day=true
	day.s.supply.stock[0]=0
	var plain=day.copy_model()
	for job in plain.s.jobs: job.status="Delivered"
	var count: int=day.s.jobs.size()
	check(day.buy_material(0,0).ends_with("Arrival in 28m."),"a role day's purchase takes its full time")
	day.next_business_shift()
	plain.next_business_shift()
	check(day.s.supply.stock[0]==0 and range(count,count+6).all(func(id): return day.s.jobs[id].due==plain.s.jobs[id].due) and day.validate_state(),"and its promises do not wait for open orders")
