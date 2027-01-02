extends RefCounted
## #1734: the paper way of working, kept alive by practice. A person who practised is sure of it for SURE_SHIFTS shifts, then
## slow for as long again, then back at the start (worker.manual_shift, which goes with the person to another site). Sure people
## enter paper slips faster, and with one of them at work an order can start every minute of a records outage (maintenance.gd).
## A crew that never practised works on paper as before. On request the system stops on a busy day without a warning.
## Stored in the optional state.manual_work = {armed, last: {} or {id, shift, minute, sure, crew}}, with until (the minute a practice ends) after the first one. Fictional balance numbers.

const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const KEY="manual_work"
const SURE_SHIFTS=5
const PRACTICE_MINUTES=10
const STOP_MINUTES=60
## A busy minute brings the stop with this chance, so nobody can tell the minute beforehand.
const STOP_CHANCE=0.05
const LEVELS=["sure","slow","forgotten","never"]
const SLIP_MINUTES={"sure":2,"slow":3,"forgotten":4,"never":4}

## Shifts since the last practice, or -1.
static func since(model, worker: Dictionary) -> int:
	return model.ShiftPreparation.shift(model)-int(worker.manual_shift) if worker.has("manual_shift") else -1

static func level(model, worker: Dictionary) -> String:
	var gone: int=since(model,worker)
	if gone<0: return "never"
	return "sure" if gone<SURE_SHIFTS else ("slow" if gone<SURE_SHIFTS*2 else "forgotten")

static func slip_minutes(model, at: int) -> int:
	return SLIP_MINUTES[level(model,model.s.workers[at])]

static func at_work(model) -> Array:
	return range(model.s.workers.size()).filter(func(at): return Safety.present(model,at))

static func sure(model) -> Array:
	return at_work(model).filter(func(at): return level(model,model.s.workers[at])=="sure")

static func idle(model) -> Array:
	return at_work(model).filter(func(at): return int(model.s.workers[at].job)<0 and model.delegation_available(model.s.workers[at]))

## Away from the floor for a practice: it can be broken off, so they count as free.
static func practising(model) -> Array:
	var until: int=int(model.s.get(KEY,{}).get("until",0))
	if int(model.s.minute)>=until: return []
	return range(model.s.workers.size()).filter(func(at): return not model.s.workers[at].has("departed") and since(model,model.s.workers[at])==0 and not Safety.present(model,at) \
		and model.s.workers[at].get("incident_absences",[]).any(func(window): return int(window[1])==until))

## Quiet: at least half of the people at work have nothing to do. Everybody is free while a shift opens, so that does not count.
static func quiet(model) -> bool:
	var away: int=practising(model).size()
	return settled(model) and at_work(model).size()+away>0 and (idle(model).size()+away)*2>=at_work(model).size()+away

static func settled(model) -> bool:
	return int(model.s.minute)-model.shift_start()>model.ShiftPreparation.OPENING_MINUTES

static func left(model) -> int:
	return model.shift_limit()-int(model.s.minute)

## Free people who have not practised in this shift yet.
static func learners(model) -> Array:
	return idle(model).filter(func(at): return since(model,model.s.workers[at])!=0)

static func refusal(model) -> String:
	if not model.s.has("business"): return "Practice belongs to a running business."
	if model.shift_ended() or left(model)<PRACTICE_MINUTES: return "This shift is too short for a practice now."
	if not settled(model): return "The shift has just opened. See first how much work there is."
	if system_down(model): return "The records system is down. This is no practice."
	if not quiet(model): return "It is busy now. Practise when at least half of the people have nothing to do."
	return "" if not learners(model).is_empty() else "Everybody who is free has practised in this shift."

static func system_down(model) -> bool:
	return model.PublicCrisis.outages(model.s).any(func(event): return event.state in ["scheduled","active"])

static func section(model) -> Dictionary:
	return model.s.get_or_add(KEY,{"armed":false,"last":{}})

static func practise(model) -> String:
	var no: String=refusal(model)
	if not no.is_empty(): return no
	var people: Array=learners(model)
	section(model).until=int(model.s.minute)+PRACTICE_MINUTES
	model.ShiftPreparation.leave_floor(model,people,PRACTICE_MINUTES)
	for at in people: model.s.workers[at].manual_shift=model.ShiftPreparation.shift(model)
	var text: String="%s practises the paper way for %d minutes." % [model.s.workers[people[0]].name,PRACTICE_MINUTES] if people.size()==1 else "%d people practise the paper way for %d minutes." % [people.size(),PRACTICE_MINUTES]
	model.log_event(text)
	return text

static func armed(model) -> bool: return model.s.get(KEY,{}).get("armed",false)

## The outage that keeps the next stop from coming, or {}.
static func unclosed(model) -> Dictionary:
	var open: Array=model.PublicCrisis.outages(model.s).filter(func(event): return event.state!="recovered")
	return {} if open.is_empty() else open[0]

static func promise(model) -> String:
	return "The system will stop once, on a busy day. Nobody hears when." if unclosed(model).is_empty() else "The system will stop once, on a busy day after the open outage is closed with the recovery check."

## The stop begins with the minute after it is announced, so one minute of the hour costs nothing.
static func price(model) -> int:
	return (STOP_MINUTES-1)*model.Maintenance.FALLBACK_COST

static func arm(model, on: bool) -> String:
	if not model.s.has("business"): return "Practice belongs to a running business."
	if armed(model)==on: return "That is already so."
	section(model).armed=on
	return promise(model) if on else "The system will not be stopped."

## Once a minute: the stop that was asked for, in a busy minute with room for the whole outage in this shift.
## Never while somebody practises, nor at night, when only the leads are here.
static func advance(model) -> void:
	if not armed(model) or not settled(model) or model.shift_ended() or left(model)<=STOP_MINUTES: return
	if int(model.s.minute)<int(model.s[KEY].get("until",0)) or model.s.business.has("night"): return
	if at_work(model).is_empty() or quiet(model) or not unclosed(model).is_empty(): return
	var minute: int=int(model.s.minute)
	if Draws.unit(model.LatePayers.run_seed(model),"manual_stop",model.SiteMarket.current(model.s),minute)>=STOP_CHANCE: return
	if not model.Maintenance.disrupt(model,"systems",minute,STOP_MINUTES,"manual_fallback").contains("scheduled"): return
	var knew: int=sure(model).size()
	model.s[KEY]={"armed":false,"last":{"id":int(model.s.continuity.events.back().id),"shift":model.ShiftPreparation.shift(model),"minute":minute,"sure":knew,"crew":at_work(model).size()}}
	model.log_event("The records system stopped without a warning. At work and sure of the paper way: %d of %d." % [knew,at_work(model).size()])

## Somebody knew the paper way, and nobody here is sure of it any more.
static func fading(model) -> bool:
	var crew: Array=model.s.workers.filter(func(worker): return not worker.has("departed"))
	return crew.any(func(worker): return worker.has("manual_shift")) and not crew.any(func(worker): return level(model,worker)=="sure")

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.get("workers") is Array: return true
	var shift: int=int(state.get("business",{}).get("shift",1))
	if not state.workers.all(func(worker): return not worker.has("manual_shift") or Units.whole(worker.manual_shift,1,shift)): return false
	if not state.has(KEY): return true
	var data=state[KEY]
	if data is Dictionary and data.has("until") and not Units.whole(data.until,0,int(state.minute)+PRACTICE_MINUTES): return false
	if not data is Dictionary or data.size()!=(3 if data.has("until") else 2) or not data.get("armed") is bool or not data.get("last") is Dictionary: return false
	var last: Dictionary=data.last
	return last.is_empty() or (last.size()==5 and Units.whole(last.get("id"),1,100000) and Units.whole(last.get("shift"),1,shift) and Units.whole(last.get("minute"),0,int(state.minute)) \
		and Units.whole(last.get("crew"),1,1000) and Units.whole(last.get("sure"),0,int(last.crew)))
