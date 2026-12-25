extends "res://tests/test_case.gd"
## Design review 2026-12 no. 10: from the fourth campaign shift on, one known problem a shift, announced the evening before.
## ACC-4660 rules of the forecast, ACC-4661 save and load, ACC-4662 where it never applies, ACC-4663 the card.
const Model=preload("res://game/sim/simulation.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
const Save=preload("res://game/sim/save_store.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const Card=preload("res://game/ui/shift_problem_card.gd")
const L=preload("res://game/ui/localization.gd")

## The evenings of one campaign, one model per closed shift.
func evenings(origin: int, run_seed: int, shifts: int) -> Array:
	var kept: Array=[]
	Balance.run_campaign(origin,1,"sensible",false,Callable(),func(model): kept.append(model.copy_model()),shifts,run_seed)
	return kept

func play(model) -> void:
	Balance.order_to_target(model,int(model.s.business.sector),18) # a shift's orders and a rush order
	while not model.shift_ended():
		Balance.maintain(model)
		model.tick()

## `evening` with tomorrow's problem replaced by this kind, or null when that shop has no such problem.
func with_kind(evening, kind: String):
	var model=evening.copy_model()
	var problem: Dictionary=Problems.draw(model,kind,func(_purpose,_size): return 0)
	if problem.is_empty(): return null
	model.s.business.get_or_add(Problems.KEY,{}).next=problem.merged({"shift":int(model.s.business.shift)+1,"answer":""})
	return model

func run() -> void:
	L.install()
	L.select_locale("en")
	var nights: Array=evenings(1,7,7)
	rules(nights)
	elsewhere(nights)
	saving(nights)
	stop(nights[2])
	away(nights[2])
	late(nights[2])
	rush(nights[2])
	pieces(nights[2])
	for kind in Problems.KINDS: worth_it(nights[2],kind)
	await card(nights[2])
	for kind in Problems.KINDS:
		check(Card.ANSWERS[kind].keys().slice(1)==Problems.ANSWERS[kind].keys() and Problems.ANSWERS[kind].size()>=2,kind+" has at least two answers, each with words")
		for answer in Card.ANSWERS[kind].values():
			for text in answer: check(L.spanish_entry(text)!="","no Spanish for: "+text)
	if failures.is_empty(): print("PASS: shift problems, %d checks" % checks)
	else:
		for failure in failures: print("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)

func rules(nights: Array) -> void:
	var last: String=""
	for model in nights:
		var shift: int=int(model.s.business.shift)
		var next: Dictionary=Problems.record(model).get("next",{})
		check(shift>=3 or next.is_empty(),"shift %d is taught without a problem" % (shift+1))
		check(next.is_empty() or (int(next.shift)==shift+1 and next.kind!=last),"never the same kind two shifts in a row: shift %d %s" % [shift+1,str(next)])
		last=str(next.get("kind",""))
		check(Problems.forecast(model)==Problems.forecast(model.copy_model()),"the same evening gives the same forecast")
		check(model.state_problem().is_empty(),model.state_problem())
	check(not Problems.tomorrow(nights[2]).is_empty(),"the third evening announces the first problem")
	var kinds: Dictionary={}
	for run_seed in 40:
		var model=nights[2].copy_model()
		model.s.business[Problems.KEY]={"seed":run_seed}
		var problem: Dictionary=Problems.forecast(model)
		kinds[str([problem.kind,problem.get("station",-1),problem.from])]=true
	check(kinds.size()>=4,"another run meets another problem: %d different first problems in 40 runs" % kinds.size())

func elsewhere(nights: Array) -> void:
	var finale=nights[2].copy_model()
	finale.s.business.chapters.finale_ready=true
	check(Problems.tomorrow(finale).is_empty(),"the finale has its own disruption, so nothing is announced")
	var replay=nights[2].copy_model()
	replay.s.business.chapters.replay_next="fabrication"
	check(Problems.tomorrow(replay).is_empty(),"nothing is announced for a replayed chapter")
	Problems.choose(nights[2].copy_model(),"")
	replay.next_business_shift()
	check(replay.s.business.chapters.current.get("replay",false) and Problems.record(replay).get("now",{}).is_empty() and not replay.s.stations.any(func(station): return station.has("outages") and not station.outages.is_empty()),"a replayed chapter opens without the problem")
	var supported=nights[2].copy_model()
	check(not Problems.forecast(supported).is_empty(),"Standard announces a problem for shift 4")
	supported.s.business.difficulty=0
	check(Problems.forecast(supported).is_empty(),"ACC-4662: Supported announces none, because it forgives a costly start")
	for mode in ["sandbox","no chapters"]:
		var model=Model.new()
		if mode=="sandbox": model.start_sandbox(1)
		else: model.start_business(1,1,false)
		model.s.business.shift=5
		for minute in 230: model.tick()
		check(not model.s.business.has(Problems.KEY),"no problem in a business of the kind: "+mode)

func saving(nights: Array) -> void:
	var evening=nights[2].copy_model()
	var middle=evening.copy_model()
	middle.next_business_shift()
	for minute in 60: middle.tick()
	for model in [evening,middle]:
		var loaded=Model.new()
		loaded.s=Save.SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
		check(loaded.state_problem().is_empty(),"a saved shift problem loads: "+loaded.state_problem())
		check(Problems.record(loaded)==Problems.record(model),"and is the same problem")
	var old=evening.copy_model()
	old.s.business.erase(Problems.KEY)
	check(old.state_problem().is_empty() and Problems.tomorrow(old).is_empty(),"an older save has no announcement and loads")
	old.next_business_shift()
	check(Problems.record(old).get("now",{}).is_empty(),"so its next shift holds no surprise")
	play(old)
	check(not Problems.record(old).get("next",{}).is_empty(),"and its first problem is announced that evening")
	for damage in [{"kind":"meteor"},{"shift":9},{"answer":"bribe"},{"minutes":-1}]:
		var broken=evening.copy_model()
		broken.s.business[Problems.KEY].next.merge(damage,true)
		check(not broken.state_problem().is_empty(),"a damaged record is refused: "+str(damage))
	# The card looks names up with these numbers, so one past the end must not load.
	for damage in [["stop","step",Model.TYPES.size()],["away","step",Model.TYPES.size()],["away","worker",evening.s.workers.size()],["away","pupil",evening.s.workers.size()],["late","supplier",Model.SUPPLIERS.size()],["late","material",Model.MATERIALS.size()],["late","worker",evening.s.workers.size()],["rush","order",evening.s.jobs.size()]]:
		var broken=with_kind(evening,damage[0])
		check(broken.state_problem().is_empty(),"the undamaged one loads: "+broken.state_problem())
		Problems.tomorrow(broken)[damage[1]]=damage[2]
		check(not broken.state_problem().is_empty(),"a number past the end of its list is refused: "+str(damage))

func stop(evening) -> void:
	var results: Dictionary={}
	for answer in ["","later","tonight"]:
		var model=with_kind(evening,"stop")
		var cash: float=model.s.cash
		Problems.choose(model,answer)
		check(model.s.cash==cash,"a choice is not paid in the evening")
		model.next_business_shift()
		var now: Dictionary=Problems.record(model).now
		check(cash-model.s.cash==Problems.ANSWERS.stop.get(answer,0),"it is paid as the shift opens")
		var windows: Array=model.s.stations[int(now.station)].get("outages",[])
		check(windows.size()==(0 if answer=="tonight" else 1),"the stop is on the machine unless it was done overnight")
		if answer=="later": check(windows[0][1]==model.shift_limit(),"a moved stop ends with the shift")
		play(model)
		results[answer]=Problems.result(model)
		check(model.state_problem().is_empty(),model.state_problem())
	check(results[""].hit>results.later.hit and results.tonight.hit==0,"fewer orders still need the machine at the end: "+str(results))
	check(results.tonight.late==0,"nothing is late because of a stop that did not happen")
	var poor=with_kind(evening,"stop")
	Problems.choose(poor,"tonight")
	set_cash(poor,100)
	poor.next_business_shift()
	check(poor.s.cash==100 and Problems.record(poor).now.answer=="","without the cash the problem stands as announced")
	set_cash(poor,0)

func away(evening) -> void:
	for answer in ["","early","teach"]:
		var model=with_kind(evening,"away")
		Problems.choose(model,answer)
		model.next_business_shift()
		var now: Dictionary=Problems.record(model).now
		var full: int=Problems.AWAY_MINUTES[1]
		check(int(now.minutes)==(full/3 if answer=="early" else full),"a taxi brings the person back after a third of the time")
		for minute in full:
			check(model.within_worker_calendar(model.s.workers[int(now.worker)])==(minute>=int(now.minutes)),"away until the announced minute, not longer: %s minute %d" % [answer,minute])
			model.tick()
		check((int(now.step) in model.s.workers[int(now.pupil)].skills)==(answer=="teach"),"only the course teaches the step, and it stays learned")
	var gone=with_kind(evening,"away")
	gone.s.workers[int(Problems.tomorrow(gone).worker)].departed={"minute":1,"shift":3,"cause":"test"}
	gone.next_business_shift()
	check(int(Problems.record(gone).now.minutes)==0,"somebody who has left the company cannot be away")

func late(evening) -> void:
	var arrivals: Dictionary={}
	for answer in ["","fetch","other"]:
		var model=with_kind(evening,"late")
		var problem: Dictionary=Problems.tomorrow(model)
		model.buy_material(int(problem.material),int(problem.supplier)) # ordered this evening
		var cash: float=model.s.cash
		var price: int=Problems.price(model,problem,answer)
		Problems.choose(model,answer)
		model.next_business_shift()
		check(cash-model.s.cash==price and (price>0)==(answer=="other"),"the other supplier is paid as the shift opens: "+answer)
		model.buy_material(int(problem.material),int(problem.supplier)) # and one more as the shift opens
		arrivals[answer]=model.s.supply.incoming.map(func(delivery): return int(delivery.arrival)-model.shift_start())
		check(model.s.supply.incoming.any(func(delivery): return delivery.supplier!=problem.name)==(answer=="other"),"only that answer buys elsewhere")
		var driver: Dictionary=model.s.workers[int(problem.worker)]
		check(model.within_worker_calendar(driver)==(answer!="fetch"),"who collects the material is off the floor")
		check(model.state_problem().is_empty(),model.state_problem())
	var delay: int=Problems.LATE_MINUTES[1]
	# What was ordered this evening is there at the opening, unless its supplier is late.
	check(arrivals[""]==[delay,evening.SUPPLY_LEAD+delay] and arrivals.fetch==[evening.SUPPLY_LEAD],"both deliveries come later by the announced time: "+str(arrivals))
	var stocked=evening.copy_model()
	stocked.s.supply.stock[int(stocked.s.business.sector)]=Problems.SHIFT_UNITS
	check(Problems.draw(stocked,"late",func(_purpose,_size): return 0).is_empty(),"a shop with a shift of stock has no problem with a late lorry")

func rush(evening) -> void:
	var first_out: Dictionary={}
	for answer in ["","first","refuse"]:
		var model=with_kind(evening,"rush")
		var cash: float=model.s.cash
		Problems.choose(model,answer)
		model.next_business_shift()
		var now: Dictionary=Problems.record(model).now
		check(model.s.cash==cash and now.has("order")==(answer!="refuse"),"saying no brings no order and costs nothing: "+answer)
		play(model)
		check(model.state_problem().is_empty(),model.state_problem())
		if answer=="refuse": continue
		var order: Dictionary=model.s.jobs[int(now.order)]
		var opened: Array=model.s.jobs.filter(func(job): return int(job.started)>=model.shift_start())
		first_out[answer]=opened.all(func(job): return int(job.started)>=int(order.started))
		var on_time: bool=order.status=="Delivered" and int(order.finished)<=int(order.due)
		check(on_time==(answer=="first") and order.has("breach_paid")!=on_time,"the rush order is on time when it goes first, and late and paid for when it waits: "+answer)
	check(first_out=={"":false,"first":true},"only that answer sends it to the floor before the others: "+str(first_out))

## The card plays the trial between frames; cut up as small as it goes, it must give the same counts.
func pieces(evening) -> void:
	var model=with_kind(evening,"stop")
	var before: int=model.s.hash()
	var job: Dictionary=Problems.trials(model)
	var turns: int=1
	while not Problems.work(job,0): turns+=1
	check(turns>3*Model.SHIFT_LENGTH,"three shifts take many small turns: %d" % turns)
	check(job.kept==trials(model),"and end as in one go: "+str(job.kept))
	check(job.kept.size()==3 and model.s.hash()==before,"every answer is tried and the shop stays as it was")

## Every answer to tomorrow's problem, tried in one go.
func trials(model) -> Dictionary:
	var job: Dictionary=Problems.trials(model)
	while not Problems.work(job,1000000): pass
	return job.kept

## On the third evening of an ordinary run, the best answer must keep more promises than leaving the problem alone.
func worth_it(evening, kind: String) -> void:
	var kept: Dictionary={}
	var money: Dictionary={}
	var tried: Dictionary=trials(with_kind(evening,kind))
	for answer in tried:
		kept[answer]=tried[answer][0]
		money[answer]=tried[answer][1]
	var best: int=kept.values().max()
	print(kind," on a copy: ",tried)
	check(money.values().max()>int(money[""]),"and the shift ends with more money: "+str(money))
	check(best>int(kept[""]),"preparing for %s keeps more promises than leaving it: %s" % [kind,str(kept)])
	check(int(kept[""])>0,"and leaving it still keeps some: "+str(kept))

func card(evening) -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.launch(1,false)
	check(game.model.s.business[Problems.KEY].has("seed"),"a new campaign gets its own run seed")
	game.model=with_kind(evening,"stop")
	game.ghost=game.model.copy_model()
	game.show_report()
	for frame in 6: await process_frame
	var page=game.session_panels.comparison
	var shown: Control=page.get_node("TomorrowCard")
	check(shown.find_child("Announcement",true,false).text.begins_with("NEXT SHIFT: "),"the card says what comes")
	check(shown.get_global_rect().end.y<=game.report_scroll.get_global_rect().end.y,"the whole card is in view at 1440x900 without scrolling: %s in %s" % [shown.get_global_rect(),game.report_scroll.get_global_rect()])
	var before: float=game.model.s.cash
	shown.find_child("TryTomorrow",true,false).pressed.emit()
	await process_frame
	check(shown.find_child("TryTomorrow",true,false).text.begins_with("Trying") and not Card.job.left.is_empty(),"the page goes on while the copies are played")
	game.show_report() # another page of the same evening takes the trial over
	shown=page.get_node("TomorrowCard")
	for frame in 3000:
		if Card.job.left.is_empty(): break
		await process_frame
	await process_frame
	check(shown.find_child("TryTomorrow",true,false).text=="Try each on a copy","and says when it is done")
	check(shown.find_child("Answer_none",true,false).text.contains("On a copy: ") and shown.find_child("Answer_later",true,false).text.contains("On a copy: ") and game.model.s.cash==before and game.model.shift_ended(),"one press tries every answer, on copies only")
	shown.find_child("Answer_tonight",true,false).pressed.emit()
	await process_frame
	shown=page.get_node("TomorrowCard")
	check(Problems.tomorrow(game.model).answer=="tonight" and shown.find_child("Answer_tonight",true,false).button_pressed and shown.find_child("Answer_none",true,false).text.contains("On a copy: "),"the choice is marked and the trial is remembered")
	game.business_action("next_business_shift")
	check(game.mission.text.contains("serviced before this shift") and game.status.text.contains("serviced before this shift"),"the new shift opens with the problem in its briefing: "+game.status.text)
	while not game.model.shift_ended():
		game.model.tick()
		game.ghost.tick()
	game.show_report()
	await process_frame
	check(game.session_panels.primary_action.visible and game.hud.shift_complete_message().contains("orange button"),"ACC-4665: the status line and the report name the same next step: "+game.hud.shift_complete_message())
	check(page.get_node("ProblemResult").text.contains("serviced before this shift"),"the next evening says what the preparation did: "+page.get_node("ProblemResult").text)
	game.queue_free()
