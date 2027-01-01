extends RefCounted
## #433 (ACC-2130..2132): a decision moment saved with its whole model state (every random seed and keyed-draw
## record lives in that state), and a replay of the recorded decision against one alternative over the same horizon.
## Both branches start from copies of the saved state and use StrategyLedger's decisions, so this is the Ghost fork
## path, not a second engine. The first event where the branches differ is reported; why they differ is not inferred.

const Model=preload("res://game/sim/simulation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const StrategyLedger=preload("res://game/sim/strategy_ledger.gd")
const FORMAT=1
const MAX_HORIZON=Model.MINUTES_PER_WEEK

## Stage 58 identity of a model state: a JSON round trip turns numbers into floats, so the digest is taken over the
## normalised, key-sorted form. Equal identities mean equal saved facts; save metadata and wall-clock are not in it.
static func identity(state: Dictionary) -> String:
	return JSON.stringify(SaveValidation.normalize(JSON.parse_string(JSON.stringify(state))),"",true).sha256_text()

## The moment to save: the model as it is, the decision the learner took here and how far to replay.
static func bookmark(model, decision: String, horizon: int) -> Dictionary:
	if not StrategyLedger.NAMES.has(decision): return {"error":"This decision cannot be replayed."}
	if horizon<1 or horizon>MAX_HORIZON: return {"error":"Replay 1 to %d minutes." % MAX_HORIZON}
	return {"format":FORMAT,"engine_version":Experiment.ENGINE_VERSION,"minute":int(model.s.minute),"decision":decision,
		"horizon":horizon,"state":model.s.duplicate(true),"identity":identity(model.s)}

static func to_text(saved: Dictionary) -> String:
	return JSON.stringify(saved)

## Reads a saved moment back. Refuses another engine version, an unknown decision, an invalid state or a state whose
## facts no longer match the identity it was saved with.
static func from_text(text: String) -> Dictionary:
	var json=JSON.new()
	if json.parse(text)!=OK: return {"error":"This is not a saved decision moment."}
	var saved=json.data
	if not saved is Dictionary or not Model.Units.whole(saved.get("format"),FORMAT,FORMAT): return {"error":"This is not a saved decision moment."}
	if str(saved.get("engine_version",""))!=Experiment.ENGINE_VERSION: return {"error":"This moment was saved by another simulation version. Replay it from a new save."}
	if not StrategyLedger.NAMES.has(saved.get("decision")) or not Model.Units.whole(saved.get("horizon"),1,MAX_HORIZON): return {"error":"This decision cannot be replayed."}
	if not saved.get("state") is Dictionary: return {"error":"The saved factory data is invalid."}
	saved=SaveValidation.normalize(saved)
	# The identity belongs to the state as it was written, so it is checked before an older state is brought up to date (#1538).
	if identity(saved.state)!=str(saved.get("identity","")): return {"error":"The saved moment was changed after it was saved."}
	Model.migrate_state(saved.state)
	if not SaveValidation.check_state(saved.state): return {"error":"The saved factory data is invalid."}
	saved.identity=identity(saved.state)
	var check=Model.new()
	check.s=saved.state.duplicate(true)
	var problem: String=check.state_problem()
	if not problem.is_empty(): return {"error":"The saved factory state is invalid: %s" % problem}
	if int(saved.state.minute)!=int(saved.get("minute",-1)): return {"error":"The saved moment was changed after it was saved."}
	return {"bookmark":saved}

## Runs one decision from the saved moment for up to its horizon. A refused decision runs nothing.
static func branch(saved: Dictionary, decision: String) -> Dictionary:
	if not StrategyLedger.NAMES.has(decision): return {"decision":decision,"refused":"This decision cannot be replayed."}
	var fork=Model.new()
	fork.s=saved.state.duplicate(true)
	var history: Array=fork.s.get("event_history",[])
	var start_id: int=int(history.back().get("id",0)) if not history.is_empty() else 0
	var refused: String=StrategyLedger.apply(fork,decision)
	if not refused.is_empty(): return {"decision":decision,"refused":refused}
	var elapsed: int=0
	while elapsed<int(saved.horizon) and not fork.shift_ended():
		fork.tick()
		elapsed+=1
	# shortcut: event_history keeps 320 events; a branch logging more inside the horizon loses its oldest, fine for one shift.
	var events: Array=fork.s.get("event_history",[]).filter(func(event): return int(event.get("id",0))>start_id)
	return {"decision":decision,"elapsed":elapsed,"events":events,"identity":identity(fork.s),"model":fork}

## The recorded decision and one alternative over the same horizon. Unequal exposure (a branch ended early) and
## refusals are reported, never compared.
static func replay(saved: Dictionary, alternative: String) -> Dictionary:
	var recorded: Dictionary=branch(saved,str(saved.decision))
	var other: Dictionary=branch(saved,alternative)
	var result: Dictionary={"minute":int(saved.minute),"horizon":int(saved.horizon),"recorded":recorded,"alternative":other}
	if recorded.has("refused") or other.has("refused"):
		result.comparable=false
		return result
	result.comparable=recorded.elapsed==other.elapsed
	result.ended_early=recorded.elapsed<int(saved.horizon)
	result.identical=recorded.identity==other.identity
	result.first_divergence=first_divergence(recorded.events,other.events)
	return result

## The first event, by position after the saved moment, that is not the same minute, text and order in both
## branches; {} when every event matches.
static func first_divergence(a: Array, b: Array) -> Dictionary:
	for index in maxi(a.size(),b.size()):
		var left: Dictionary=a[index] if index<a.size() else {}
		var right: Dictionary=b[index] if index<b.size() else {}
		if key(left)!=key(right):
			return {"index":index,"minute":mini(int(left.get("minute",1<<30)),int(right.get("minute",1<<30))),"recorded":left,"alternative":right}
	return {}

static func key(event: Dictionary) -> Array:
	return [event.get("minute"),event.get("text"),event.get("order",-1)] if not event.is_empty() else []
