extends RefCounted
## #1296 (ACC-3581): the manager's conditional operating rule. "When free stock of a material is below N, order up
## to $X." It buys only through Delegation.act on the Dock lead, so the role's limit and audit apply; anything over
## either limit is escalated to the general manager's attention and nothing is bought.
## state.delegation.rules = {"<material>": {below, limit, on, waiting, firings [{minute, result, cost, note}]}}

const Delegation=preload("res://game/sim/delegation.gd")
const ShiftEvents=preload("res://game/sim/shift_events.gd")
const Units=preload("res://game/sim/units.gd")
const ShiftIntent=preload("res://game/sim/shift_intent.gd")
const ROLE="dock"
const MAX_BELOW=1000
const MAX_FIRINGS=12

static func rule(model, kind: int) -> Dictionary:
	return model.s.get(Delegation.KEY,{}).get("rules",{}).get(str(kind),{})

static func set_rule(model, kind: int, below: int, limit: int) -> String:
	if not model.s.has("supply") or kind<0 or kind>=model.MATERIALS.size(): return "Choose a material."
	if below<1 or below>MAX_BELOW: return "Choose a stock level from 1 to 1,000."
	if limit<0 or limit>Delegation.MAX_LIMIT: return "Spending limits run from $0 to $100,000 per shift."
	var state: Dictionary=Delegation.ensure(model)
	if not state.has("rules"): state.rules={}
	state.rules[str(kind)]={"below":below,"limit":limit,"on":true,"waiting":false,"firings":rule(model,kind).get("firings",[])}
	return ""

static func switch_off(model, kind: int) -> String:
	var entry: Dictionary=rule(model,kind)
	if entry.is_empty() or not entry.on: return "That rule is already off."
	entry.on=false
	return ""

## Live tick. An order on its way holds the rule; a refused firing waits until stock recovers, so it logs once.
static func advance(model) -> void:
	var rules: Dictionary=model.s.get(Delegation.KEY,{}).get("rules",{})
	for key in rules:
		var entry: Dictionary=rules[key]
		var kind: int=int(key)
		if not entry.on or not model.s.has("supply"): continue
		if int(model.s.supply.stock[kind])>=int(entry.below):
			entry.waiting=false
		elif not entry.waiting and Delegation.incoming(model,kind)==0:
			if ShiftIntent.asks(model,"buy"): ShiftIntent.ask(model,kind) # #1589
			else: fire(model,kind,entry)

static func fire(model, kind: int, entry: Dictionary) -> void:
	var cost: int=model.material_quote(kind,0)
	var note: String=""
	if cost>int(entry.limit): note="%s is over the rule's limit of %s." % [model.dollars(cost),model.dollars(int(entry.limit))]
	else:
		var outcome: Dictionary=Delegation.act(model,ROLE,"purchase",kind)
		if not outcome.ok: note=str(outcome.record.reason)
	var result: String="ordered" if note.is_empty() else "escalated"
	entry.waiting=not note.is_empty()
	entry.firings.append({"minute":int(model.s.minute),"result":result,"cost":cost,"note":note.left(400)})
	if entry.firings.size()>MAX_FIRINGS: entry.firings.pop_front()
	if note.is_empty(): return
	Delegation.audit(model,{"role":ROLE,"actor":"Operating rule","actor_index":-1,"authority":"escalation","action":"escalate","target":model.MATERIALS[kind],
		"before":"rule fired","after":"owner gm","amount":0,"result":"done","reason":note.left(400)})
	var text: String="Operating rule for %s escalated to the general manager." % model.MATERIALS[kind]
	model.log_event(text)
	ShiftEvents.append(model.s,text)

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.get(Delegation.KEY) is Dictionary or not state[Delegation.KEY].has("rules"): return true
	var rules=state[Delegation.KEY].rules
	if not rules is Dictionary: return false
	for key in rules:
		var entry=rules[key]
		if not str(key).is_valid_int() or int(key)<0 or int(key)>2 or not entry is Dictionary or not entry.get("on") is bool or not entry.get("waiting") is bool \
			or not Units.whole(entry.get("below"),1,MAX_BELOW) or not Units.whole(entry.get("limit"),0,Delegation.MAX_LIMIT) or not entry.get("firings") is Array or entry.firings.size()>MAX_FIRINGS: return false
		for row in entry.firings:
			if not row is Dictionary or row.get("result") not in ["ordered","escalated"] or not row.get("note") is String or row.note.length()>400 \
				or not Units.whole(row.get("minute"),0,int(state.minute)) or not Units.whole(row.get("cost"),0,Delegation.MAX_LIMIT): return false
	return true
