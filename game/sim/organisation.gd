extends RefCounted
## #124 (ACC-1270): reporting lines over the delegated roles (delegation.gd) and the time a decision takes to travel
## them. A floor interruption is answered after one review by the owning role and one at each level above it, unless that
## role is allowed to decide alone. A manager with more than SPAN_FREE direct reports reviews more slowly. The minutes
## are fictional teaching figures. Optional state.organisation section: without it decisions are instant, as before.
const KEY="organisation"
const TOP="gm"
const ROLES=["dock","floor","quality","gm"]
const REVIEW=5
const SPAN_FREE=2
const SPAN_MINUTES=2

static func empty() -> Dictionary:
	return {"manager":{"dock":TOP,"floor":TOP,"quality":TOP},"alone":[]}

static func book(model) -> Dictionary:
	return model.s.get(KEY,empty())

static func ensure(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]=empty()
	return model.s[KEY]

static func manager_of(data: Dictionary, role: String) -> String:
	return str(data.manager.get(role,""))

## True when following the reporting lines from every role reaches the general manager.
static func sound(manager: Dictionary) -> bool:
	for role in manager:
		var at: String=role
		for step in ROLES.size():
			at=str(manager.get(at,""))
			if at==TOP or at=="": break
		if at!=TOP: return false
	return true

static func set_manager(model, role: String, over: String) -> String:
	if role==TOP or role not in ROLES or over not in ROLES or role==over: return "Choose a role and a different role to report to."
	var trial: Dictionary=book(model).manager.duplicate()
	trial[role]=over
	if not sound(trial): return "That would make a reporting loop."
	ensure(model).manager[role]=over
	return "Reporting line changed."

static func set_alone(model, role: String, alone: bool) -> String:
	if role==TOP or role not in ROLES: return "Choose a role and a different role to report to."
	var data: Dictionary=ensure(model)
	data.alone.erase(role)
	if alone: data.alone.append(role)
	return "Authority changed."

static func reports(data: Dictionary, role: String) -> int:
	return data.manager.values().count(role)

static func review_minutes(data: Dictionary, role: String) -> int:
	return REVIEW+SPAN_MINUTES*maxi(0,reports(data,role)-SPAN_FREE)

## The roles that review a decision owned by `role`, in order.
static func path(data: Dictionary, role: String) -> Array:
	var out: Array=[role]
	if role in data.alone: return out
	var at: String=manager_of(data,role)
	while at!="" and at not in out:
		out.append(at)
		at=manager_of(data,at)
	return out

static func decision_minutes(model, role: String) -> int:
	if not model.s.has(KEY): return 0
	var data: Dictionary=model.s[KEY]
	var total: int=0
	for level in path(data,role): total+=review_minutes(data,level)
	return total

## A manager in the path is appointed but nobody is there to act; an unappointed level is reviewed by the owner.
static func blocked(model, role: String) -> bool:
	if not model.s.has(KEY): return false
	for level in path(model.s[KEY],role).slice(1):
		if model.s.get("delegation",{}).get("roles",{}).has(level) and model.Delegation.acting(model,level).is_empty(): return true
	return false

## The reviews of this case are done.
static func ready(model, record: Dictionary) -> bool:
	return int(model.s.minute)>=int(record.get("escalated_at",record.get("fired_at",0)))+decision_minutes(model,record.owner)

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or not data.get("manager") is Dictionary or not data.get("alone") is Array or data.manager.size()!=ROLES.size()-1: return false
	for role in data.manager:
		if role==TOP or role not in ROLES or data.manager[role] not in ROLES or data.manager[role]==role: return false
	return sound(data.manager) and data.alone.all(func(role): return role in ROLES and role!=TOP)
