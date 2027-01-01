extends RefCounted
## #1616: tiredness seen in how somebody behaves, before any batch takes longer. On a long stretch of work a person first answers shortly,
## then forgets a step, then avoids a talk. If nobody does anything about it, a step is left out and part of the work is done again.
## A talk that helped or a break is noticing. Kept with the person as wellbeing.signs = {"since", "slip": the minute of the mistake};
## wellbeing.slipped keeps the minute of the last mistake also after a rest, so that one a shift stays one.
## The levels and minutes are game assumptions and say nothing about real people.
const Units=preload("res://game/sim/units.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const KEY="signs"
const ORDER=["short","step","avoid"]
const STARTS={"short":450,"step":500,"avoid":550} ## tenths of a percent; crew_wellbeing.gd slows batches from 600
const CALM=350
const UNNOTICED=45 ## minutes in this shift
const AGAIN=10 ## minutes of work done twice
const NOTES={
	"short":"%s answers with one word today. That is unusual.",
	"step":"%s has gone back twice for a tool that was left behind.",
	"avoid":"%s saw you coming and turned to another job."}

static func on(model) -> bool:
	return model.is_campaign() and not model.s.business.has("authored_day") and not model.s.get("casual_factory",false)

static func since(model, worker: Dictionary) -> int:
	return maxi(int(worker.wellbeing[KEY].since),model.shift_start())

## Once a minute, after the tiredness of this minute is known.
static func follow(model, worker: Dictionary) -> void:
	var state: Dictionary=worker.wellbeing
	if state.has(KEY):
		if int(state.fatigue)<CALM: state.erase(KEY)
	elif int(state.fatigue)>=STARTS.short and on(model): state[KEY]={"since":int(model.s.minute)}

## What can be seen now, the newest sign last.
static func seen(worker: Dictionary) -> Array:
	var state: Dictionary=worker.get("wellbeing",{})
	return ORDER.filter(func(id): return id=="short" or int(state.fatigue)>=STARTS[id]) if state.has(KEY) else []

static func noticed(model, index: int) -> bool:
	var worker: Dictionary=model.s.workers[index]
	var from: int=since(model,worker)
	var rec: Dictionary=model.s.get(Talk.KEY,{}).get("trust",{}).get(str(index),{})
	return int(worker.get("break_until",0))>from or not rec.get("talks",[]).is_empty() and int(rec.talks.back())>=from and int(rec.effect)<0

## The extra minutes of a batch that begins now: one mistake a shift in the whole shop, and one for each stretch of work.
static func mistake(model, index: int, job: Dictionary) -> int:
	var worker: Dictionary=model.s.workers[index]
	if not worker.wellbeing.has(KEY) or not on(model) or model.s.business.has("night") or int(model.s.minute)-since(model,worker)<UNNOTICED or noticed(model,index): return 0
	if model.s.workers.any(func(other): return int(other.get("wellbeing",{}).get("slipped",-1))>=model.shift_start()): return 0
	worker.wellbeing[KEY].slip=int(model.s.minute)
	worker.wellbeing.slipped=int(model.s.minute)
	model.log_f("%s left out a step and did part of the work again: %d minutes more.",[worker.name,AGAIN])
	model.trace_order(job,"%s left out a step and did part of the work again: +%dm processing." % [worker.name,AGAIN])
	return AGAIN

static func notes(worker: Dictionary) -> Array[String]:
	var found: Array[String]=[]
	for id in seen(worker): found.append(NOTES[id] % worker.name)
	if worker.get("wellbeing",{}).get(KEY,{}).has("slip"): found.append("%s: I left out a step. I have not been myself for an hour, and I did not say so." % worker.name)
	return found

static func valid(record: Dictionary, minute: int) -> bool:
	if record.has("slipped") and not Units.whole(record.slipped,0,minute): return false
	if not record.has(KEY): return true
	var signs=record[KEY]
	return signs is Dictionary and Units.whole(signs.get("since"),0,minute) and (not signs.has("slip") or Units.whole(signs.slip,int(signs.since),minute))
