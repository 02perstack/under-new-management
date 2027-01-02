extends RefCounted
## #1583: the learner's attempts at different cases of one skill, with what can and cannot be said about them. The measure is one that
## every case of the skill gives in the same way: did it go well, yes or no. Points, stars and orders on time are not used, because they
## depend on how hard the case is. Only the first answer to a case counts; the same case again tests memory.
## Skills: all hazard lessons (one answer each) and all case files (four answers each) apart, each kind of mistake (mistake_kinds.gd) and
## each daily habit (daily_habit.gd).
const Kinds=preload("res://game/sim/mistake_kinds.gd")
const Habit=preload("res://game/sim/daily_habit.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const EACH=5 # the fewest attempts that one point may rest on
const POINTS=4
const Z=1.96 # 95 percent

## The title of a skill in both languages.
static func title(key: String) -> Dictionary:
	if key=="all/hazard": return {"en":"All hazard lessons","es":"Todas las lecciones de peligros"}
	if key=="all/case": return {"en":"All case files","es":"Todos los casos"}
	if key.begins_with("habit/"): return Habit.habit(key.trim_prefix("habit/")).title
	return Kinds.kinds()[key.trim_prefix("kind/")].title

## Skill -> {"cases": how many different cases the game has for it, "tries": [{"key", "at", "right", "state": "first", "again",
## "unsorted" or "stopped"}], in the order they were given}. Of an unsorted one nobody kept whether this mistake was made. A stopped one
## has neither a time nor a result, so it stands at the end.
static func skills(record: Dictionary, daily: Dictionary={}, stopped: Array=Place.read().keys()) -> Dictionary:
	var tests: Dictionary=Kinds.tested()
	var out:={}
	for form in ["hazard","case"]: out["all/"+form]={"cases":tests.keys().filter(func(key): return key.begins_with(form+"/")).size(),"tries":[]}
	for kind in Kinds.kinds(): out["kind/"+kind]={"cases":tests.values().filter(func(kinds): return kind in kinds).size(),"tries":[]}
	var add=func(skill: String, key: String, at: String, right: bool, known: bool=true):
		var tries: Array=out[skill].tries
		tries.append({"key":key,"at":at,"right":right,"state":"again" if tries.any(func(old): return old.key==key) else "first" if known else "unsorted"})
	for event in Kinds.met(record): # without the daily answers: a good one there names no kind, so only the mistakes would count
		add.call("all/"+event.key.get_slice("/",0),event.key,event.at,event.right)
		# An unpassed case stays in: the question is only whether this mistake was made.
		for kind in tests[event.key]+event.missed.filter(func(id): return not id in tests[event.key]): add.call("kind/"+kind,event.key,event.at,not kind in event.missed,event.sorted)
	for habit in Habit.habits():
		var skill: String="habit/"+habit.id
		out[skill]={"cases":habit.situations.size(),"tries":[]}
		var given: Array=[]
		for one in habit.situations:
			var latest: Dictionary=daily.get(one.id,{})
			if latest.is_empty(): continue
			var first: Dictionary=latest.get("first",latest)
			for answer in [first] if first.day==latest.day else [first,latest]: given.append([Kinds.maxs(first.day,answer.day),one.id,int(answer==latest),answer.day,one.options[int(answer.pick)].get("good",false)])
		given.sort() # the first answer stays the first when the clock was put back
		for row in given: add.call(skill,row[1],row[3],row[4])
	for key in stopped:
		for skill in (["all/"+key.get_slice("/",0)]+tests[key].map(func(kind): return "kind/"+kind) if tests.has(key) else []): out[skill].tries.append({"key":key,"at":"","right":false,"state":"stopped"})
	return out

static func counted(tries: Array) -> Array:
	return tries.filter(func(one): return one.state=="first")

## The share of `right` in `n` and the range that fits it (Wilson, 95 percent). It never leaves 0 to 1 and never closes on a few tries.
static func share(right: int, n: int) -> Dictionary:
	var p: float=float(right)/n
	var wide: float=1.0+Z*Z/n
	var middle: float=(p+Z*Z/(2.0*n))/wide
	var half: float=Z*sqrt(p*(1.0-p)/n+Z*Z/(4.0*n*n))/wide
	return {"right":right,"n":n,"share":p,"low":maxf(0.0,middle-half),"high":minf(1.0,middle+half)}

## The points of the curve in order, each on EACH attempts or more; [] when there are too few for two points.
static func points(tries: Array) -> Array:
	var used: Array=counted(tries)
	var count: int=mini(used.size()/EACH,POINTS)
	if count<2: return []
	var out: Array=[]
	for i in count:
		var part: Array=used.slice(used.size()*i/count,used.size()*(i+1)/count)
		out.append(share(part.filter(func(one): return one.right).size(),part.size()).merged({"from":used.size()*i/count,"to":used.size()*(i+1)/count-1}))
	return out

## "few", "unclear", "higher" or "lower". A difference counts only when the ranges of the first and the last point do not meet.
static func verdict(found: Array) -> String:
	if found.is_empty(): return "few"
	if found[-1].low>found[0].high: return "higher"
	return "lower" if found[-1].high<found[0].low else "unclear"
