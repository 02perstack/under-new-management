extends "res://tests/test_case.gd"
## #433 and #435 (ACC-2130..2136): a saved decision moment replayed against one alternative, and objective variants
## met by two different strategies, on the Stage 57 UNM-RP-01 fixture mapped to this simulation.

const ScenarioIO=preload("res://game/sim/scenario_io.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Replay=preload("res://game/sim/decision_replay.gd")
const Objectives=preload("res://game/sim/replay_objectives.gd")
const HORIZON=120

## UNM-RP-01 (draft): one cutter, one assembly bench, separate qualified people, A cut12/assemble16 due44, B cut16/
## assemble12 due52, equal prices, opening cash 200, reserve 80. Mapping to this simulation, declared: inspection is
## 1 minute, wages are 0, and both due minutes are moved +66 for the measured pickup, walk and 8-minute delivery
## (A 110, B 118). B is listed first, so "Highest value first" breaks the price tie B-first and "Due date" runs A-first.
static func fixture(b_cut: int=16) -> Dictionary:
	var worker=func(name: String, skill: int, x: int, y: int): return {"name":name,"skills":[skill],"x":x,"y":y,"hourly_wage":0}
	return {"version":1,"name":"UNM-RP-01","cash":200,"wip_cap":4,"stock":[16,0,0],
		"site":{"width":12,"height":10,"receiving":[0,5]},"process_minutes":[8,14,6],
		"workers":[worker.call("Cutter",0,2,3),worker.call("Assembler",1,8,3),worker.call("Inspector",2,8,6)],
		"stations":[{"kind":0,"x":2,"y":2},{"kind":1,"x":8,"y":2},{"kind":2,"x":8,"y":7}],
		"orders":[{"name":"B batch","material":0,"units":4,"due":118,"price":100,"route":[0,1,2],"operation_minutes":[b_cut,12,1]},
			{"name":"A batch","material":0,"units":4,"due":110,"price":100,"route":[0,1,2],"operation_minutes":[12,16,1]}],
		"objective_variants":[{"id":"deliver_both","name":"Both on time, reserve kept","on_time_min":2,"cash_min":80},
			{"id":"cash_only","name":"Reserve kept","cash_min":80}]}

func load_case(doc: Dictionary):
	var parsed: Dictionary=ScenarioIO.parse(JSON.stringify(doc))
	expect(not parsed.has("error"),"UNM-RP-01 loads: %s" % parsed.get("error",""))
	return parsed.get("model")

func run() -> void:
	objective_variants()
	shipped_variants()
	quality_gate()
	supplier_delay()
	maintenance_gate()
	safety_gate()
	decision_replay()
	if failures.is_empty(): print("PASS: %d replay objective checks" % checks)
	else:
		for failure in failures: printerr("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)

func expect(condition: bool, message: String) -> void:
	checks+=1
	if not condition: failures.append(message)

## #435: the variants come from the scenario, are refused when malformed, survive a save, and one objective is met by
## two strategies that differ in which order finishes first and in slack.
func objective_variants() -> void:
	var model=load_case(fixture())
	expect(Objectives.variants(model).size()==2 and Objectives.variant(model,"deliver_both").on_time_min==2,"ACC-2133: variants are read from the scenario")
	for bad in [[],[{"id":"x","name":"No gate"}],[{"id":"x","name":"A","cash_min":1},{"id":"x","name":"B","cash_min":2}],
		[{"id":"x","name":"Score","cash_min":1,"score":5}],[{"id":"x","name":"Neg","on_time_min":-1}]]:
		var doc: Dictionary=fixture()
		doc.objective_variants=bad
		expect(ScenarioIO.parse(JSON.stringify(doc)).has("error"),"ACC-2133: malformed variants are refused: %s" % JSON.stringify(bad))
	var saved=JSON.parse_string(JSON.stringify(model.s))
	expect(SaveValidation.check_state(saved),"ACC-2133: a scenario with variants saves and loads")
	saved.workplace.objective_variants=[{"id":"x","name":"Broken"}]
	expect(not SaveValidation.check_state(saved),"ACC-2133: a save with a broken variant is refused")

	var moment: Dictionary=Replay.bookmark(model,"hold",HORIZON)
	var a_first=Replay.branch(moment,"hold").model
	var b_first=Replay.branch(moment,"value").model
	var objective: Dictionary=Objectives.variant(model,"deliver_both")
	expect(Objectives.met(a_first,objective) and Objectives.met(b_first,objective),"ACC-2134: A-first and B-first both meet one objective: %s / %s" % [Objectives.gates(a_first,objective),Objectives.gates(b_first,objective)])
	var a_trade: Dictionary=Objectives.trade_offs(a_first)
	var b_trade: Dictionary=Objectives.trade_offs(b_first)
	expect(a_trade.slack["A batch"]>b_trade.slack["A batch"] and b_trade.slack["B batch"]>a_trade.slack["B batch"],"ACC-2134: the strategies differ in slack: %s / %s" % [a_trade.slack,b_trade.slack])
	expect(not a_trade.has("score") and a_trade.keys()==["on_time","late","open","cash","travel","slack"],"ACC-2135: trade-offs are separate figures, never one score")
	expect(model.s.minute==0 and model.s.completed==0,"ACC-2134: replaying leaves the loaded scenario untouched")

	# Stage 57 sensitivity: B cut +5 minutes. A-first still meets the objective; B-first now finishes A late.
	var slow=load_case(fixture(21))
	var slow_moment: Dictionary=Replay.bookmark(slow,"hold",HORIZON)
	var slow_a=Replay.branch(slow_moment,"hold").model
	var slow_b=Replay.branch(slow_moment,"value").model
	expect(Objectives.met(slow_a,objective) and not Objectives.met(slow_b,objective),"ACC-2135: a slower B cut separates the strategies: %s / %s" % [Objectives.trade_offs(slow_a),Objectives.trade_offs(slow_b)])
	expect(Objectives.met(slow_b,Objectives.variant(slow,"cash_only")),"ACC-2135: the same run can meet another variant while missing this one")

## Plays a scenario to its end; actions are {minute: [Callable(model), ...]} taken before that minute's tick.
func play(model, actions: Dictionary={}):
	while not model.shift_ended():
		for action in actions.get(int(model.s.minute),[]): action.call(model)
		model.tick()
	return model

func revised_eta(): return ScenarioIO.parse(FileAccess.get_file_as_string("res://Training/revised-eta.json")).model

## #435: a shipped scenario authors its questions. Doing nothing meets none of them; paying for speed and re-ordering the
## work without paying more both meet the first, and each of the other two is met by one of them and missed by the other.
func shipped_variants() -> void:
	var goal=func(id: String): return Objectives.variant(revised_eta(),id)
	expect(Objectives.variants(revised_eta()).size()==3,"#435: The revised ETA ships three objective variants")
	var passive=play(revised_eta())
	for item in Objectives.variants(passive): expect(not Objectives.met(passive,item),"#435: doing nothing misses %s: %s" % [item.id,Objectives.gates(passive,item)])
	var buy_only=play(revised_eta(),{0:[func(m): m.buy_material(1,0)]})
	expect(not Objectives.met(buy_only,goal.call("three_promises")),"#435: only buying at the usual price misses it: %s" % [Objectives.gates(buy_only,goal.call("three_promises"))])
	var express=play(revised_eta(),{0:[func(m): m.buy_material(1,1)]})
	var priority=play(revised_eta(),{0:[func(m): m.buy_material(1,0),func(m): m.set_dispatch_policy("High value")]})
	for run_model in [express,priority]:
		expect(Objectives.met(run_model,goal.call("three_promises")),"#435: two strategies meet one shipped objective: %s" % [Objectives.gates(run_model,goal.call("three_promises"))])
	expect(Objectives.met(express,goal.call("every_order")) and not Objectives.met(priority,goal.call("every_order")),"#435: only the premium supplier keeps every order on time")
	expect(Objectives.met(priority,goal.call("no_premium")) and not Objectives.met(express,goal.call("no_premium")),"#435: only the usual supplier keeps the extra cash")
	var waited=play(revised_eta(),{20:[func(m): m.buy_material(1,1)]})
	expect(Objectives.met(waited,goal.call("every_order")),"#435: buying Express after the delay also keeps every order on time")

## #435: the quality gate counts failures and passes, so checking fewer orders cannot meet it.
func quality_gate() -> void:
	var refused=func(variant: Dictionary): return not Objectives.problem([variant.merged({"id":"q","name":"Q"})]).is_empty()
	expect(refused.call({"first_fail_max":0}) and refused.call({"first_fail_max":0,"on_time_min":1}),"#435: a failure limit without a pass minimum is refused")
	expect(refused.call({"first_fail_max":-1,"first_pass_min":1}) and refused.call({"first_pass_min":0}) and refused.call({"first_pass_min":1.5}),"#435: out of range quality gates are refused")
	expect(not refused.call({"first_fail_max":0,"first_pass_min":4}),"#435: a complete quality gate is accepted")
	var item: Dictionary={"first_fail_max":0,"first_pass_min":4,"on_time_min":1}
	var passive=play(ScenarioIO.parse(ScenarioIO.template()).model)
	expect(int(passive.quality_metrics().first_checks)==4 and not Objectives.met(passive,item),"#435: the untouched run fails a first check: %s" % [Objectives.gates(passive,item)])
	var coached=play(ScenarioIO.parse(ScenarioIO.template()).model,{0:[func(m): m.coach_setup()]})
	expect(Objectives.met(coached,item),"#435: teaching the setup first meets the gate: %s" % [Objectives.gates(coached,item)])
	var fewer=ScenarioIO.parse(ScenarioIO.template()).model
	while int(fewer.quality_metrics().first_checks)==0: fewer.tick()
	var rows: Array=Objectives.gates(fewer,item)
	expect(rows.any(func(row): return row.gate=="first_fail_max" and row.met) and not Objectives.met(fewer,item),"#435: one good check and no more does not meet it: %s" % [rows])

## #435: a declared supplier delay uses the scenario timeline, is refused where it cannot apply, and must stay in a save.
func supplier_delay() -> void:
	var item: Dictionary={"id":"late","name":"Late","on_time_min":2,"supply_delay":{"minute":14,"material":1,"delay_minutes":36}}
	expect(Objectives.problem([item]).is_empty(),"#435: a declared supplier delay is accepted")
	for bad in [{},{"minute":0,"material":1,"delay_minutes":36},{"minute":14,"material":3,"delay_minutes":36},{"minute":14,"material":1,"delay_minutes":0},{"minute":14,"material":1},{"minute":14,"material":1,"delay_minutes":36,"extra":1},5]:
		expect(not Objectives.problem([item.merged({"supply_delay":bad},true)]).is_empty(),"#435: a damaged supplier delay is refused: %s" % [bad])
	expect(not Objectives.problem([{"id":"late","name":"Late","delayed_on_time_min":1}]).is_empty(),"#435: a gate on delayed orders needs the delay")
	expect(not Objectives.problem([{"id":"late","name":"Late","supply_delay":item.supply_delay}]).is_empty(),"#435: a delay is a condition, not a gate")
	var model=ScenarioIO.parse(FileAccess.get_file_as_string("res://Training/late-kit.json")).model
	expect(Objectives.short_material(model.s)==1 and Objectives.short_material(ScenarioIO.parse(ScenarioIO.template()).model.s)==-1,"#435: a delivery matters only when the orders need more than is in stock")
	var plain=play(model.copy_model(),{0:[func(m): m.buy_material(1,0)]})
	expect(Objectives.apply_delay(model,item).is_empty() and model.s.timeline.size()==1,"#435: the delay joins the scenario timeline")
	model.s.replay_objective={"variant":item,"first":{"on_time":2}}
	var saved=JSON.parse_string(JSON.stringify(model.s))
	expect(SaveValidation.check_state(saved),"#435: a shift with a declared delay saves and loads")
	saved.timeline=[]
	expect(not SaveValidation.check_state(saved),"#435: a save whose declared delay was removed from the shift is refused")
	play(model,{0:[func(m): m.buy_material(1,0)]})
	var result: Dictionary=Objectives.delay_result(model,item)
	expect(result.moved==1 and int(model.s.supply.purchases[0].arrived)==64 and int(plain.s.supply.purchases[0].arrived)==28,"#435: the delay moves the delivery that was on its way: %s" % [result])
	expect(result.on_time+result.late+result.open==3 and result.last>14,"#435: the result follows the orders that need that material: %s" % [result])
	var asked: Dictionary=item.merged({"delayed_on_time_min":1})
	var ahead=ScenarioIO.parse(FileAccess.get_file_as_string("res://Training/late-kit.json")).model
	Objectives.apply_delay(ahead,asked)
	var after=ahead.copy_model()
	play(ahead,{0:[func(m): m.buy_material(1,1)]})
	play(after,{0:[func(m): m.train(0)],14:[func(m): m.buy_material(1,1)]})
	expect(Objectives.met(ahead,asked) and Objectives.met(after,asked) and not Objectives.met(model,asked),"#435: getting ahead of the delay, or buying after it, keeps an affected order; repeating the usual purchase does not: %s / %s / %s" % [Objectives.gates(ahead,asked),Objectives.gates(after,asked),Objectives.gates(model,asked)])
	var campaign=ScenarioIO.Model.new()
	campaign.start_business(1)
	expect(not Objectives.apply_delay(campaign,item).is_empty() and not campaign.s.has("timeline"),"#435: a mode without a timeline refuses the delay and is unchanged")

## #435: the maintenance gate reads wear at the end, needs deliveries beside it, and is met by servicing a machine.
func maintenance_gate() -> void:
	var refused=func(variant: Dictionary): return not Objectives.problem([variant.merged({"id":"m","name":"M"})]).is_empty()
	expect(refused.call({"wear_max":10}) and refused.call({"wear_max":10,"on_time_min":0}),"#435: a wear limit without a delivery is refused, because an idle machine never wears")
	expect(refused.call({"wear_max":-1,"on_time_min":1}) and not refused.call({"wear_max":10,"on_time_min":1}),"#435: an out of range wear limit is refused, a complete one accepted")
	var passive=play(ScenarioIO.parse(ScenarioIO.template()).model)
	var worn: int=Objectives.most_wear(passive)
	var item: Dictionary={"wear_max":worn*2/3,"on_time_min":1}
	expect(worn>0 and not Objectives.met(passive,item),"#435: the untouched run misses it: %s" % [Objectives.gates(passive,item)])
	var machine: int=range(passive.s.stations.size()).reduce(func(best,index): return index if int(passive.s.stations[index].get("wear",0))>int(passive.s.stations[best].get("wear",0)) else best,0)
	var early=play(ScenarioIO.parse(ScenarioIO.template()).model,{int(passive.s.minute)/2:[func(m): m.schedule_station_service(machine,int(m.s.minute)+1)]})
	expect(Objectives.met(early,item),"#435: a planned service meets it: %s" % [Objectives.gates(early,item)])
	var idle=ScenarioIO.parse(ScenarioIO.template()).model
	expect(not Objectives.met(idle,item),"#435: machines that ran nothing do not meet it")
	early.s.stations[machine].broken=true
	expect(Objectives.most_wear(early)==early.FAILURE_WEAR,"#435: a broken machine counts as fully worn")

## #435: the safety gate counts minutes after the checks are ready, never the checks themselves, and needs a real event.
func safety_gate() -> void:
	var event_case=func(): return ScenarioIO.parse(FileAccess.get_file_as_string("res://Training/parts-at-the-bench.json")).model
	var item: Dictionary={"id":"s","name":"S","safety_delay_max":3}
	expect(Objectives.problem([item]).is_empty() and not Objectives.problem([item.merged({"safety_delay_max":-1},true)]).is_empty(),"#435: safety sign-off gates are checked")
	expect(not Objectives.delay_problem(ScenarioIO.parse(ScenarioIO.template()).model.s,item).is_empty() and Objectives.delay_problem(event_case.call().s,item).is_empty(),"#435: only a shift with a safety event can ask it")
	expect(not Objectives.met(event_case.call(),item),"#435: before the event nothing has been met")
	var passive=play(event_case.call())
	var signed: Dictionary=Objectives.safety_sign_off(passive)
	expect(signed.events==1 and signed.open==1 and signed.delay==int(passive.s.minute)-27 and not Objectives.met(passive,item),"#435: an event nobody signs off misses it: %s" % [signed])
	var sign_off=func(m): expect(m.close_safety_incident(0,"Spill cleared and floor dry").contains("verified controls"),"#435: the event is signed off at minute %d" % int(m.s.minute))
	var prompt=play(event_case.call(),{27:[sign_off]})
	expect(Objectives.met(prompt,item) and Objectives.safety_sign_off(prompt)=={"events":1,"open":0,"delay":0},"#435: signing off when the checks are ready meets it: %s" % [Objectives.gates(prompt,item)])
	var slow=play(event_case.call(),{40:[sign_off]})
	expect(not Objectives.met(slow,item) and Objectives.safety_sign_off(slow).delay==13,"#435: a late sign-off misses it by its own minutes: %s" % [Objectives.gates(slow,item)])

## #433: save a decision moment, load it, replay the recorded decision against one alternative.
func decision_replay() -> void:
	var model=load_case(fixture())
	var live: String=Replay.identity(model.s)
	expect(Replay.bookmark(model,"teleport",HORIZON).has("error") and Replay.bookmark(model,"hold",0).has("error"),"ACC-2130: unsupported decisions and horizons are refused")
	var loaded: Dictionary=Replay.from_text(Replay.to_text(Replay.bookmark(model,"hold",HORIZON)))
	expect(loaded.has("bookmark"),"ACC-2130: a saved moment loads back: %s" % loaded.get("error",""))
	if not loaded.has("bookmark"): return
	var moment: Dictionary=loaded.bookmark
	expect(moment.identity==live and Replay.identity(moment.state)==live,"ACC-2130: the loaded moment has the same facts and random state")

	var same: Dictionary=Replay.replay(moment,"hold")
	expect(same.comparable and same.identical and same.first_divergence.is_empty(),"ACC-2131: repeating the recorded decision reproduces the run exactly")
	var changed: Dictionary=Replay.replay(moment,"value")
	expect(changed.comparable and not changed.identical and changed.recorded.elapsed==HORIZON and changed.alternative.elapsed==HORIZON,"ACC-2131: the alternative runs the same horizon")
	var first: Dictionary=changed.first_divergence
	expect(not first.is_empty() and first.minute>=moment.minute and first.recorded!=first.alternative,"ACC-2131: the first divergent event is reported: %s" % first)
	var earlier: Array=changed.recorded.events.slice(0,first.get("index",0))
	expect(earlier==changed.alternative.events.slice(0,first.get("index",0)),"ACC-2131: every event before it matches")
	expect(Replay.identity(model.s)==live,"ACC-2131: the live model is unchanged")

	var refused: Dictionary=Replay.replay(moment,"teleport")
	expect(not refused.comparable and refused.alternative.has("refused") and not refused.has("first_divergence"),"ACC-2132: a refused branch is kept and nothing is compared")
	var tampered: Dictionary=Replay.bookmark(model,"hold",HORIZON)
	tampered.state.cash=999
	expect(Replay.from_text(Replay.to_text(tampered)).has("error"),"ACC-2132: a moment edited after saving is refused")
	var stale: Dictionary=Replay.bookmark(model,"hold",HORIZON)
	stale.engine_version="ghost-engine-0"
	expect(Replay.from_text(Replay.to_text(stale)).has("error"),"ACC-2132: a moment from another engine version is refused")
	expect(Replay.from_text("{}").has("error") and Replay.from_text("not json").has("error"),"ACC-2132: other text is refused")

	for minute in 200: model.tick()
	var late: Dictionary=Replay.replay(Replay.bookmark(model,"hold",60),"value")
	expect(late.comparable and late.ended_early and late.recorded.elapsed==20,"ACC-2132: a branch cut short by the shift end reports the minutes it actually ran: %s" % late.recorded.get("elapsed"))
