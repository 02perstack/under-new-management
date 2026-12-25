extends RefCounted

const Receipt=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")
const STAGES=[
	{"file":"packaging-changeover","name":"Market Quay · Food Packaging","on_time":2,"commitment":"Protect at least two customer promises through a scheduled line clearance."},
	{"file":"plastics-tooling","name":"Industrial Row · Plastics Moulding","on_time":3,"commitment":"Deliver every customer order on time by managing press tooling and fit."},
	{"file":"assurance-release","name":"Aviation Park · High-Assurance Assembly","on_time":2,"commitment":"Deliver both customer orders on time and collect payment after independent test."}
]

## T-014: what the stop of the filling line is, in the first district. Not reviewed by a food safety expert.
const CLEARANCE="Line clearance: between two products the line stops, so that the last product, its packs and its labels are taken away and the line is checked clean. Skip it, and an allergen or a wrong label can reach the next pack, where the person who eats it cannot see it. No food safety expert has checked this text."

static func clearing(model, station: Dictionary) -> bool:
	return int(model.s.get("industry_circuit",{}).get("stage",-1))==0 and model.window_active(station.get("outages",[]))

static func start(game) -> void:
	open_stage(game,0,8500,[])

## G-164: the districts passed so far, kept on this device so the map can show them and go on from them.
const PROGRESS="user://industry_circuit.cfg"

static func passed_districts() -> Array:
	var file:=ConfigFile.new()
	file.load(PROGRESS)
	var saved=file.get_value("circuit","history",[])
	if not saved is Array or saved.size()>STAGES.size(): return []
	for index in saved.size():
		var record=saved[index]
		if not record is Dictionary or record.get("stage")!=index or not Units.whole(record.get("cash"),0,1000000) \
			or not Units.whole(record.get("on_time"),STAGES[index].on_time,3) or not Units.whole(record.get("paid"),0,3): return []
	return saved

static func keep(model, result: Dictionary) -> void:
	var history: Array=model.s.industry_circuit.history.duplicate(true)
	history.append({"stage":int(model.s.industry_circuit.stage),"cash":result.cash,"on_time":model.on_time(),"paid":result.paid})
	if history.size()<passed_districts().size(): return
	var file:=ConfigFile.new()
	file.set_value("circuit","history",history)
	file.save(PROGRESS)

## Opens a district with the cash and results of the ones before it.
static func open_district(game, index: int) -> void:
	var before: Array=passed_districts().slice(0,index)
	if before.size()==index: open_stage(game,index,8500 if index==0 else int(before.back().cash),before)

static func open_stage(game, index: int, cash: int, history: Array) -> bool:
	var stage: Dictionary=STAGES[index]
	var source=JSON.parse_string(FileAccess.get_file_as_string("res://Training/%s.json" % stage.file))
	if not source is Dictionary:
		game.refuse("The district scenario could not be opened.")
		return false
	source.cash=cash
	var error: String=game.start_workplace_case(JSON.stringify(source))
	if not error.is_empty():
		game.refuse(error)
		return false
	game.model.s.industry_circuit={"stage":index,"history":history.duplicate(true),"opening_cash":cash}
	game.ghost=game.model.copy_model()
	game.opening_shift=game.model.s.duplicate(true)
	game.save_game(3)
	game.set_status("%s. %s" % [stage.name,stage.commitment])
	game.refresh()
	return true

static func eligibility(model) -> Dictionary:
	var context: Dictionary=model.s.get("industry_circuit",{})
	if context.is_empty(): return {}
	var stage: Dictionary=STAGES[int(context.stage)]
	var orders: Array=model.s.jobs.filter(func(job): return not job.has("component_for"))
	var paid: int=orders.filter(func(job): return job.get("paid_at",-1)>=0).size()
	var closing_cash: int=floori(model.s.cash)
	return {"orders":orders.size(),"paid":paid,"cash":closing_cash,
		"passed":model.shift_ended() and model.on_time()>=stage.on_time and paid==orders.size() and closing_cash>=0 and closing_cash<=1000000}

static func advance(game) -> void:
	if not game.session_ended(): return
	var model=game.model
	var context: Dictionary=model.s.get("industry_circuit",{})
	var result: Dictionary=eligibility(model)
	if result.is_empty() or not result.passed or int(context.stage)>=STAGES.size()-1: return
	var cash: int=result.cash
	var history: Array=context.history.duplicate(true)
	history.append({"stage":int(context.stage),"cash":cash,"on_time":model.on_time(),"paid":result.paid})
	open_stage(game,int(context.stage)+1,cash,history)

static func append_report(game,lines: Array[String]) -> void:
	var model=game.model
	var context: Dictionary=model.s.get("industry_circuit",{})
	if context.is_empty(): return
	var index: int=int(context.stage)
	var stage: Dictionary=STAGES[index]
	var result: Dictionary=eligibility(model)
	lines.insert(1,"Industry Circuit %d/%d · %s\n%s" % [index+1,STAGES.size(),stage.name,stage.commitment])
	for record in context.history:
		lines.append("%s: %d on time, %d paid, $%d carried forward." % [STAGES[int(record.stage)].name,record.on_time,record.paid,record.cash])
	if not game.session_ended(): return
	game.report_link("Back to the circuit map",func(): game.shell.open_circuit())
	if result.passed:
		keep(model,result)
		if index==STAGES.size()-1:
			lines.insert(2,"Industry Circuit complete. %d paid orders in this district and $%d closing cash." % [result.paid,result.cash])
			var whole: Array=context.history+[{"on_time":model.on_time(),"paid":result.paid}]
			lines.insert(3,"The whole circuit: %d districts, %d orders on time, %d paid. Your cash went from $8500 to $%d." % [whole.size(),whole.reduce(func(total,entry): return total+int(entry.on_time),0),whole.reduce(func(total,entry): return total+int(entry.paid),0),result.cash])
		else:
			lines.insert(2,"District complete. Carry $%d into the next shop." % result.cash)
			game.session_panels.pin_report_action(game.report_link("Continue to "+STAGES[index+1].name,func(): advance(game)))
	else:
		lines.insert(2,"District commitment missed: %d/%d on-time target and %d/%d payments received. Replay the district to try another plan." % [model.on_time(),stage.on_time,result.paid,result.orders])

static func valid(state: Dictionary) -> bool:
	if not state.has("industry_circuit"): return true
	var context=state.industry_circuit
	if not context is Dictionary or not Units.whole(context.get("stage"),0,STAGES.size()-1) or not Units.whole(context.get("opening_cash"),0,1000000):
		return false
	if not context.get("history") is Array or context.history.size()!=context.stage: return false
	var workplace=state.get("workplace")
	if not workplace is Dictionary or not workplace.get("name") is String or not state.get("finance") is Dictionary: return false
	if workplace.name!=str(STAGES[int(context.stage)].name).get_slice(" · ",1): return false
	for index in context.history.size():
		var record=context.history[index]
		if not record is Dictionary or record.get("stage")!=index or not Units.whole(record.get("cash"),0,1000000):
			return false
		if not Units.whole(record.get("on_time"),STAGES[index].on_time,3) or not Units.whole(record.get("paid"),3,3): return false
	var expected: int=8500 if context.history.is_empty() else int(context.history.back().cash)
	return context.opening_cash==expected and state.finance.get("opening_cash")==expected
