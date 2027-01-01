extends RefCounted
## #1623: the gap somebody leaves. What nobody else had learned properly goes slower for many shifts, and comes back only in shifts in
## which somebody does that work: a course or a new hire gives a skill, never the experience. Practice beside the person before they go
## keeps it in the shop. Kept with whoever left as workers[i].departed.gap = {process: {"left", "of": shifts of work, "run": shift, "to": name}}.
## The figures are game assumptions; the crew's lines are written for the game.
const Units=preload("res://game/sim/units.gd")
const ALONE=12 ## shifts of work until a process nobody else had mastered goes as before
const SHARED=4 ## the same when somebody else had
const SETTLED=5 ## shifts after which a learned process counts as mastered
const PERCENT=2.5 ## longer batches for each shift of work that is still missing
const LEARNED="learned" ## workers[i].learned = {process: the name of the one who had mastered it and showed it}
const ONBOARDING=1 ## as People.ONBOARDING_SHIFTS
const FOUND=4 ## shifts of work after which the crew finds out what only that person knew
## One for each process, in the order of the workplace catalogue.
const KNACKS=[
	"let the saw run empty for a moment before the first cut",
	"lay out all the parts of a unit before the first screw",
	"let the gauge come to room temperature before the first check",
	"try every new setting on a piece of scrap first",
	"change the drill when the sound changes, and not when it breaks",
	"clean the contact points after every tenth weld",
	"wipe each part again just before it is painted",
	"touch the grounding strap before every board"]

static func on(model) -> bool:
	return model.is_campaign() and not model.s.business.has("authored_day") and not model.s.get("casual_factory",false)

## The name of somebody here who learned this process beside the person who leaves, or "". The name is kept with the learner from the
## sign-off (supervised_practice.gd); an older save knows it from the career of the person who leaves.
static func learner(model, gone: int, kind: int) -> String:
	var workers: Array=model.s.workers
	for worker in workers:
		if not worker.has("departed") and kind in worker.skills and worker.get(LEARNED,{}).get(str(kind),"")==str(workers[gone].name): return str(worker.name)
	for event in workers[gone].get("wellbeing",{}).get("career",[]):
		if event.event=="coached" and int(event.kind)==kind and not workers[int(event.peer)].has("departed") and kind in workers[int(event.peer)].skills: return str(workers[int(event.peer)].name)
	return ""

static func joined(worker: Dictionary) -> int: return int(worker.onboarding.until_shift)-ONBOARDING if worker.has("onboarding") else 0

static func mastered(model, worker: Dictionary, kind: int) -> bool:
	var shift: int=int(model.s.business.shift)
	if worker.has("temporary") or kind not in worker.skills: return false
	if worker.get(LEARNED,{}).has(str(kind)): return true
	if joined(worker)>0 and joined(worker)+SETTLED>shift: return false
	return not worker.get("wellbeing",{}).get("career",[]).any(func(event): return event.event=="qualified" and int(event.kind)==kind and int(event.shift)+SETTLED>shift)

## Whether somebody else keeps this process here. `staying` leaves out colleagues who are under notice themselves.
static func kept(model, index: int, kind: int, staying: bool) -> bool:
	var beside: String=learner(model,index,kind)
	for at in model.s.workers.size():
		var other: Dictionary=model.s.workers[at]
		if at==index or other.has("departed") or staying and other.get("wellbeing",{}).has("notice"): continue
		if str(other.name)==beside or mastered(model,other,kind): return true
	return false

## The processes that this person has mastered and that would go with them.
static func only(model, index: int) -> Array:
	if not on(model): return []
	var worker: Dictionary=model.s.workers[index]
	return worker.skills.filter(func(kind): return mastered(model,worker,int(kind)) and not kept(model,index,int(kind),true))

static func leave(model, index: int) -> void:
	var worker: Dictionary=model.s.workers[index]
	if not on(model) or worker.has("temporary"): return
	worker.departed.gap={}
	for kind in worker.skills:
		if not mastered(model,worker,int(kind)): continue # who had only begun takes no experience along
		var left: int=SHARED if kept(model,index,int(kind),false) else ALONE
		worker.departed.gap[str(int(kind))]={"left":left,"of":left,"run":0,"to":learner(model,index,int(kind))}

static func gone(workers: Array) -> Array: return workers.filter(func(worker): return not worker.get("departed",{}).get("gap",{}).is_empty())

static func percent(missing: int) -> int: return ceili(missing*PERCENT)

## Extra minutes of a batch that begins now.
static func extra_minutes(model, index: int, base: int) -> int:
	var at: int=int(model.s.workers[index].station)
	if at<0: return 0
	var key: String=str(int(model.s.stations[at].kind))
	var worst: int=0
	for worker in gone(model.s.workers):
		if not worker.departed.gap.has(key): continue
		worker.departed.gap[key].run=int(model.s.business.shift)
		worst=maxi(worst,int(worker.departed.gap[key].left))
	return ceili(base*worst*PERCENT/100.0)

## Also on the sites out of view, which work on the same clock.
static func close_shift(model) -> void:
	var everybody: Array=model.s.workers.duplicate()
	for site in model.SiteMarket.data(model.s).get("parked",{}).values(): everybody.append_array(site.floor.workers)
	for worker in gone(everybody):
		for key in worker.departed.gap:
			var row: Dictionary=worker.departed.gap[key]
			if int(row.left)==0 or int(row.run)!=int(model.s.business.shift): continue
			row.left=int(row.left)-1
			if row.left==0: model.log_f("%s goes as well again as it did with %s. It took %d shifts.",[model.TYPES[int(key)],worker.name,int(model.s.business.shift)-int(worker.departed.shift)+1])

static func can(model, kind: int) -> Array: return model.s.workers.filter(func(worker): return not worker.has("departed") and kind in worker.skills)

## Hired help and people who came later never worked with whoever left.
static func knew(worker: Dictionary, left: Dictionary) -> bool:
	return not worker.has("departed") and not worker.has("temporary") and joined(worker)<int(left.departed.shift)

## What the others say, shift after shift, for as long as something is missing.
static func notes(model) -> Array[String]:
	var found: Array[String]=[]
	for worker in gone(model.s.workers):
		var gap: Dictionary=worker.departed.gap
		var open: Array=gap.keys().filter(func(key): return int(gap[key].left)>0)
		if open.is_empty(): continue
		var at: int=model.s.workers.find(worker)
		var others: Array=range(model.s.workers.size()).filter(func(who): return knew(model.s.workers[who],worker))
		if others.is_empty(): continue
		# Whoever worked most with the person speaks first; the next in the row asks about the work.
		others.sort_custom(func(a,b): return a<b if model.Wellbeing.rapport(model,a,at)==model.Wellbeing.rapport(model,b,at) else model.Wellbeing.rapport(model,a,at)>model.Wellbeing.rapport(model,b,at))
		var near: String=model.s.workers[others[0]].name
		var next: String=model.s.workers[others[1%others.size()]].name
		var ago: int=int(model.s.business.shift)-int(worker.departed.shift)
		var bare: Array=open.filter(func(key): return can(model,int(key)).is_empty())
		var run: Array=open.filter(func(key): return key not in bare)
		if ago==0:
			var notice: Dictionary=worker.get("wellbeing",{}).get("notice",{})
			found.append(("%s: You agreed something with %s and did not keep it. We all know that." if notice.has("commitment") else "%s: %s handed in notice, and nobody agreed anything. That is what we talk about today." if not notice.is_empty() else "%s: It is strange here without %s.") % [near,worker.name])
		for key in bare:
			if ago in [1,2]: found.append("%s: Who does the work of %s now? Nobody here can do %s." % [next,worker.name,model.TYPES[int(key)]])
			elif ago>0 and ago%3==0: found.append("%s: %s has been gone for %d shifts, and still nobody here can do %s." % [next,worker.name,ago,model.TYPES[int(key)]])
		if ago==1 and bare.is_empty(): found.append("%s: Who does the work of %s now? We can share it, but something will be left undone." % [next,worker.name])
		# One sentence about it is enough: the work that is missed most.
		var worst: String=run.reduce(func(a,b): return b if a=="" or int(gap[b].of)>int(gap[a].of) else a,"")
		for key in run:
			var mine: Array=can(model,int(key)).filter(func(other): return knew(other,worker))
			if ago==2 and key==worst: found.append("%s: I do %s now, and I keep wondering how %s did it. It takes longer." % [mine[0].name,model.TYPES[int(key)],worker.name] if not mine.is_empty()
				else "%s: They keep asking me how %s did %s, and I do not know." % [near,worker.name,model.TYPES[int(key)]])
			if int(gap[key].of)==ALONE and int(gap[key].of)-int(gap[key].left)==FOUND:
				found.append("%s: Now I see what %s always did in %s: %s. Nobody had asked." % [near if mine.is_empty() else mine[0].name,worker.name,model.TYPES[int(key)],KNACKS[int(key)]])
		if ago==9: found.append("%s: I still look up when the door opens, as if %s were late." % [near,worker.name])
	return found

static func valid(departed: Dictionary, state: Dictionary) -> bool:
	if not departed.has("gap"): return true
	if not departed.gap is Dictionary or not state.get("business") is Dictionary: return false
	for key in departed.gap:
		var row=departed.gap[key]
		if not key is String or not key.is_valid_int() or str(int(key))!=key or int(key)<0 or int(key)>=KNACKS.size() or not row is Dictionary: return false
		if row.get("of") not in [ALONE,SHARED] or not Units.whole(row.get("left"),0,int(row.of)) or not Units.whole(row.get("run"),0,int(state.business.get("shift",1))) or not row.get("to","") is String or str(row.get("to","")).length()>100: return false
	return true

static func valid_learned(worker: Dictionary) -> bool:
	if not worker.has(LEARNED): return true
	return worker[LEARNED] is Dictionary and worker[LEARNED].size()<=KNACKS.size() and worker[LEARNED].keys().all(func(key): return key is String and key.is_valid_int() and str(int(key))==key and int(key)>=0 and int(key)<KNACKS.size() and worker[LEARNED][key] is String and worker[LEARNED][key].length()<=100)
