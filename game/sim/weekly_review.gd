extends RefCounted
## #1590: a weekly review in which every measure has one owner. The owner says whether the line is green or red, asks for help and leaves
## with one agreed action. An action comes back in the next review until its owner says that it is done. The figure is the shop's own at the
## moment the review opens. Whoever calls a line red before the chair asks gets the credit, so that bad news pays.
## state.weekly_review = {"owners": {measure: name}, "open": {} or a review, "past": [reviews]}
## review = {"minute", "asked", "lines": {measure: line}, "lesson", "to", "used": -1 not asked | 0 no | 1 yes}
## line = {"owner", "figure": [whole numbers], "bad", "says": "" | green | red, "first": red before the chair asked, "help", "action",
##   "last": the action it came in with, "done": -1 | 0 | 1, "carried": how many reviews that action is old}

const Units=preload("res://game/sim/units.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const KEY="weekly_review"
const MEASURES=["delivery","quality","safety","machines","material","cash"]
const FIRST_PASS_GOAL=95
const MAX_PAST=26
const MAX_NAME=40
const MAX_TEXT=160

static func data(state: Dictionary) -> Dictionary:
	return state.get(KEY,{"owners":{},"open":{},"past":[]})

static func ensure(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]=data({})
	return model.s[KEY]

## [the numbers of the line, whether they are bad].
static func figure(model, measure: String) -> Array:
	var card: Dictionary=Daily.scorecard(model)
	match measure:
		"delivery": return [[int(card.delivery.due)-int(card.delivery.missed),int(card.delivery.due)],int(card.delivery.missed)>0]
		"quality":
			var checks: Dictionary=model.quality_metrics()
			return [[int(checks.first_passes),int(checks.first_checks)],int(checks.first_passes)*100<int(checks.first_checks)*FIRST_PASS_GOAL]
		"safety":
			var stopped: int=int(card.safety.open_incidents)+int(card.safety.stop_work)
			return [[stopped],stopped>0]
		"machines": return [[model.s.stations.size()-int(card.losses.breakdown),model.s.stations.size()],int(card.losses.breakdown)>0]
		"material":
			var waits: int=0 if not model.s.has("supply") else model.s.jobs.filter(func(job): return job.status in Daily.BLOCKABLE and not model.material_shortage(job).is_empty()).size()
			return [[waits],waits>0]
	return [[int(model.s.cash)],int(model.s.cash)<0 or Daily.meeting(model).items.any(func(item): return item.kind=="cash")]

## What the last review left on this line: {} without an action.
static func pending(state: Dictionary, measure: String) -> Dictionary:
	var past: Array=data(state).past
	return past[-1].lines.get(measure,{}) if not past.is_empty() else {}

static func assign(model, measure: String, name: String) -> void:
	var owners: Dictionary=ensure(model).owners
	name=name.strip_edges().left(MAX_NAME)
	if name.is_empty() or measure not in MEASURES: owners.erase(measure)
	else: owners[measure]=name

static func begin(model) -> String:
	var review: Dictionary=ensure(model)
	if not review.open.is_empty(): return "A review is open already."
	if review.owners.is_empty(): return "Give at least one measure an owner."
	if not review.past.is_empty() and int(review.past[-1].minute)>=int(model.s.minute): return "Play on before the next review: nothing has happened since the last one."
	for measure in MEASURES:
		if not pending(model.s,measure).is_empty() and not review.owners.has(measure): return "An action of the last review has no owner now. Give its measure an owner."
	var lines: Dictionary={}
	for measure in MEASURES:
		if not review.owners.has(measure): continue
		var now: Array=figure(model,measure)
		var before: Dictionary=pending(model.s,measure)
		lines[measure]={"owner":review.owners[measure],"figure":now[0],"bad":now[1],"says":"","first":false,"help":"","action":"",
			"last":before.get("action",""),"done":-1,"carried":int(before.get("carried",0))+1 if not before.is_empty() else 0}
	review.open={"minute":int(model.s.minute),"asked":false,"lines":lines,"lesson":"","to":"","used":-1}
	return ""

static func line(model, measure: String) -> Dictionary:
	return data(model.s).open.get("lines",{}).get(measure,{})

static func say(model, measure: String, colour: String) -> void:
	var row: Dictionary=line(model,measure)
	if row.is_empty() or colour not in ["green","red"]: return
	row.says=colour
	row.first=colour=="red" and (row.first or not data(model.s).open.asked)

## The chair asks for the lines: from here on red is an answer and earns no credit.
static func ask(model) -> void:
	if not data(model.s).open.is_empty(): data(model.s).open.asked=true

static func write(model, measure: String, field: String, text: String) -> void:
	var row: Dictionary=line(model,measure)
	if not row.is_empty() and field in ["help","action"]: row[field]=text.strip_edges().left(MAX_TEXT)

## Whether the action of the last review is done. One that is not stays the action until its owner agrees another.
static func answer(model, measure: String, done: bool) -> void:
	var row: Dictionary=line(model,measure)
	if row.is_empty() or str(row.last).is_empty(): return
	row.done=1 if done else 0
	if not done and str(row.action).is_empty(): row.action=row.last
	elif done and row.action==row.last: row.action=""

## One lesson for another team, and whether they used the one of the last review.
static func send_lesson(model, lesson: String, to: String) -> void:
	data(model.s).open.merge({"lesson":lesson.strip_edges().left(MAX_TEXT),"to":to.strip_edges().left(MAX_NAME)},true)

static func last_lesson(state: Dictionary) -> Dictionary:
	var past: Array=data(state).past
	return past[-1] if not past.is_empty() and not str(past[-1].lesson).is_empty() else {}

static func finish(model) -> String:
	var review: Dictionary=data(model.s)
	if review.open.is_empty(): return "Open the review first."
	for row in review.open.lines.values():
		if str(row.says).is_empty(): return "Every owner says green or red first."
		if not str(row.last).is_empty() and int(row.done)<0: return "Say for every action of the last review whether it is done."
		if str(row.action).is_empty(): return "Every owner leaves with one agreed action."
	if str(review.open.lesson).is_empty()!=str(review.open.to).is_empty(): return "Name the lesson and the team that gets it, or leave both empty."
	if not last_lesson(model.s).is_empty() and int(review.open.used)<0: return "Say whether the other team used the last lesson."
	for row in review.open.lines.values(): if int(row.done)!=0 or row.action!=row.last: row.carried=0
	review.past.append(review.open)
	if review.past.size()>MAX_PAST: review.past.pop_front()
	review.open={}
	return ""

## {"credit": {name: lines called red before anybody asked}, "sent": lessons, "used": lessons that another team used}
static func totals(state: Dictionary) -> Dictionary:
	var review: Dictionary=data(state)
	var credit: Dictionary={}
	var sent: int=0
	var used: int=0
	for one in review.past+([] if review.open.is_empty() else [review.open]):
		for row in one.lines.values(): if row.first: credit[row.owner]=int(credit.get(row.owner,0))+1
		if int(one.used)==1: used+=1
	for one in review.past: if not str(one.lesson).is_empty(): sent+=1
	return {"credit":credit,"sent":sent,"used":used}

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var review=state[KEY]
	if not review is Dictionary or review.size()!=3 or not review.get("owners") is Dictionary or not review.get("open") is Dictionary or not review.get("past") is Array: return false
	if not review.owners.keys().all(func(key): return key in MEASURES and short(review.owners[key],MAX_NAME)): return false
	return review.past.size()<=MAX_PAST and (review.past+([] if review.open.is_empty() else [review.open])).all(func(one): return valid_review(one,int(state.minute)))

static func short(text, limit: int) -> bool:
	return text is String and text.length()<=limit

static func valid_review(one, minute: int) -> bool:
	if not one is Dictionary or not Units.whole(one.get("minute"),0,minute) or not one.get("asked") is bool or not one.get("lines") is Dictionary or one.lines.is_empty(): return false
	if not short(one.get("lesson"),MAX_TEXT) or not short(one.get("to"),MAX_NAME) or not Units.whole(one.get("used"),-1,1): return false
	return one.lines.keys().all(func(key):
		var row=one.lines[key]
		return key in MEASURES and row is Dictionary and short(row.get("owner"),MAX_NAME) and row.get("figure") is Array and row.figure.size()==(1 if key in ["safety","material","cash"] else 2) \
			and row.figure.all(func(part): return Units.whole(part,-2147483647,2147483647)) and row.get("bad") is bool and row.get("says") in ["","green","red"] and row.get("first") is bool \
			and short(row.get("help"),MAX_TEXT) and short(row.get("action"),MAX_TEXT) and short(row.get("last"),MAX_TEXT) and Units.whole(row.get("done"),-1,1) and Units.whole(row.get("carried"),0,1000))
