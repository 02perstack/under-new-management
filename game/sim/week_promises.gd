extends RefCounted
## #1729: the week, here the next five shifts, planned with the people who will do it. Each person promises how many
## steps they can really finish, says what stands in the way, and gains a better number when the manager removes that
## first. The manager cannot raise a number. At the end the finished steps are counted, and a broken promise names the
## trouble that took the most minutes. Stored in the optional state.week_promises. Fictional balance numbers.

const Units=preload("res://game/sim/units.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const People=preload("res://game/sim/people.gd")
const Quote=preload("res://game/sim/quote_model.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const WaitCauses=preload("res://game/sim/wait_causes.gd")
const KEY="week_promises"
const SHIFTS=5
const TALK_MINUTES=2
const MAX_WEEKS=12
## Share of a shift that a person works at a machine; the rest is walking, carrying and waiting.
const WORK_PERCENT=60
## People promise a little less than the work that is planned for them: nobody knows the whole week.
const CAREFUL_PERCENT=80
## What each obstacle takes from the number a person can promise, in percent.
const OBSTACLES={"broken":40,"worn":15,"tired":15,"alone":10}
## Why a promise was broken. "pace": the person worked all week, and the number was still too high.
const REASONS=["machine","away","material","work","pace"]
const COUNTED_MINUTES=30

static func weeks(model) -> Array: return model.s.get(KEY,{}).get("weeks",[])

## The week that is running, or {}.
static func running(model) -> Dictionary:
	return weeks(model).back() if not weeks(model).is_empty() and not weeks(model).back().closed else {}

static func steps_of(model, at: int) -> Array:
	return model.workplace_stages().filter(func(step): return step in model.s.workers[at].skills)

static func able(model, step: int) -> int:
	return maxi(1,range(model.s.workers.size()).filter(func(at): return step in model.s.workers[at].skills and not model.s.workers[at].has("departed") and not model.s.workers[at].has("temporary")).size())

## What stands in this person's way now: {kind, ref, cost, how}; `how` is empty when nothing here removes it.
static func obstacles(model, at: int) -> Array:
	var found: Array=[]
	var steps: Array=steps_of(model,at)
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if int(station.kind) not in steps or not model.s.has("supply") or int(station.get("service_left",0))>0: continue
		if model.s.stations.any(func(other): return other!=station and int(other.kind)==int(station.kind) and Prep.worn(other)<Prep.worn(station)): continue # another machine does the step meanwhile
		if station.get("broken",false):
			var part: bool=int(model.s.supply.get("spares",0))>0
			found.append({"kind":"broken","ref":index,"cost":0 if part else model.SPARE_COST,"how":"repair" if part else ("spare" if Prep.needs_part(model) else "")})
		elif int(station.get("wear",0))>=model.SERVICE_INTERVAL/2 and not station.has("planned_service"): found.append({"kind":"worn","ref":index,"cost":model.SERVICE_COST,"how":"service"})
	if int(model.s.workers[at].get("wellbeing",{}).get("fatigue",0))>=Wellbeing.TIRED and int(model.s.workers[at].get("break_until",0))<=int(model.s.minute): found.append({"kind":"tired","ref":at,"cost":0,"how":"break"})
	for step in steps:
		if able(model,step)>1 or model.s.workers.any(func(worker): return int(worker.training)>0 and int(worker.get("train_kind",-1))==step): continue
		found.append({"kind":"alone","ref":step,"cost":300,"how":"train" if Prep.pupil_for(model,step)>=0 else ""})
		break
	return found

## Steps this person can really finish in the coming five shifts: what they finished last week, else their share of the
## orders on the book and expected, within the minutes they can work; less what stands in their way.
static func offer(model, at: int) -> int:
	var number: float=-1.0
	for week in weeks(model):
		for each in week.promises: if week.closed and int(each.who)==at: number=float(each.done)
	if number<0.0:
		number=0.0
		var jobs: Array=Prep.open_jobs(model)
		var coming: int=(SHIFTS-1)*model.demand_orders(str(model.s.business.get("demand_level","steady")))
		var minutes: float=0.0
		var rows: Array=[]
		for job in jobs: rows.append_array(Quote.operation_minutes(model,job))
		for step in steps_of(model,at):
			var here: Array=rows.filter(func(row): return row.kind==step)
			var share: float=float(here.size()+coming)/able(model,step)
			number+=share
			minutes+=share*(here.reduce(func(sum,row): return sum+int(row.minutes),0)/float(here.size()) if not here.is_empty() else 0.0)
		var room: float=SHIFTS*model.SHIFT_LENGTH*WORK_PERCENT/100.0
		if minutes>room: number*=room/minutes
		number*=CAREFUL_PERCENT/100.0
	var lost: int=obstacles(model,at).reduce(func(sum,each): return sum+int(OBSTACLES[each.kind]),0)
	return maxi(1,floori(number*(100-mini(lost,60))/100.0))

static func remove(model, at: int, kind: String) -> String:
	var no: String=Prep.opening_refusal(model)
	if not no.is_empty(): return no
	if not running(model).is_empty(): return "The week has started. Obstacles are cleared before it."
	if at not in Prep.crew(model): return "Choose somebody who is here."
	for each in obstacles(model,at):
		if each.kind!=kind: continue
		match each.how:
			"repair","service":
				var before: int=model.s.hash()
				var result: String=model.service_station(int(each.ref))
				return model.schedule_station_service(int(each.ref),int(model.s.minute)+1) if model.s.hash()==before and each.how=="service" else result
			"spare": return model.buy_spare()
			"break": return People.start_break(model,at)
			"train": return model.train(Prep.pupil_for(model,int(each.ref)))
		return "Nothing here removes this obstacle now."
	return "This does not stand in the way."

## Everybody who is here and does a step.
static func asked(model) -> Array: return Prep.crew(model).filter(func(at): return not steps_of(model,at).is_empty())

## Each person gives their own number, and the week starts. Everybody is off the floor for the talk.
static func start(model) -> String:
	var no: String=Prep.opening_refusal(model)
	if not no.is_empty(): return no
	if not running(model).is_empty(): return "A week is running. Count it first."
	var people: Array=asked(model)
	if people.is_empty(): return "Nobody is here who could promise work."
	var promises: Array=people.map(func(at): return {"who":at,"promised":offer(model,at),"done":0,"open":obstacles(model,at).map(func(each): return each.kind),"lost":{},"state":"open","reason":""})
	Prep.leave_floor(model,people,TALK_MINUTES)
	var list: Array=model.s.get_or_add(KEY,{}).get_or_add("weeks",[])
	list.append({"from":Prep.shift(model),"closed":false,"promises":promises})
	if list.size()>MAX_WEEKS: list.pop_front()
	model.log_event("%d people promised their work for the next %d shifts." % [people.size(),SHIFTS])
	return "The week has started. Everybody has given their own number."

## Called when a person finishes a step (simulation.gd:advance_crew).
static func finished(model, at: int) -> void:
	for each in running(model).get("promises",[]): if int(each.who)==at: each.done=int(each.done)+1

## Once a minute: what kept each person with a promise from working, and the count after the fifth shift.
static func advance(model) -> void:
	var week: Dictionary=running(model)
	if week.is_empty(): return
	week.promises=week.promises.filter(func(each): return not model.s.workers[int(each.who)].has("departed")) # who left is not counted
	if week.promises.is_empty():
		weeks(model).erase(week)
		return
	var last: int=int(week.from)+SHIFTS-1
	if Prep.shift(model)>last:
		close(model,week)
		return
	var next: Array=waiting(model)
	for each in week.promises:
		var word: String=trouble(model,int(each.who),next)
		if not word.is_empty(): each.lost[word]=int(each.lost.get(word,0))+1
	if Prep.shift(model)==last and model.shift_ended(): close(model,week)

## The next step of every order that waits on the floor.
static func waiting(model) -> Array:
	return model.floor_jobs().filter(func(job): return job.status=="Waiting").map(func(job): return model.remaining_operations(job)).filter(func(left): return not left.is_empty()).map(func(left): return int(left[0]))

static func trouble(model, at: int, floor_steps: Array=waiting(model)) -> String:
	var worker: Dictionary=model.s.workers[at]
	if Prep.absent_now(model,worker): return "away"
	if int(worker.job)>=0 or worker.task!="Available" or not model.within_worker_calendar(worker): return ""
	var steps: Array=steps_of(model,at)
	var next: Array=floor_steps.filter(func(step): return step in steps)
	if next.any(func(step): return WaitCauses.cause(model,step) in ["broken","stopped"]): return "machine"
	if not next.is_empty(): return ""
	if model.s.has("supply") and Prep.open_jobs(model).any(func(job): return job.status=="Backlog" and not model.material_shortage(job).is_empty()): return "material"
	return "work"

static func close(model, week: Dictionary) -> void:
	week.closed=true
	for each in week.promises:
		each.state="kept" if int(each.done)>=int(each.promised) else "broken"
		if each.state=="kept": continue
		each.reason="pace"
		var most: int=COUNTED_MINUTES-1
		for word in REASONS: if int(each.lost.get(word,0))>most:
			most=int(each.lost[word])
			each.reason=word
	model.log_event("The week is over: %d of %d promises were kept." % [kept(week),week.promises.size()])

static func kept(week: Dictionary) -> int: return week.promises.filter(func(each): return each.state=="kept").size()

## How often each reason broke a promise in the weeks counted so far, the most frequent first: [[reason, count], ...].
static func reasons(model) -> Array:
	var count: Dictionary={}
	for week in weeks(model): for each in week.promises: if each.reason!="": count[each.reason]=int(count.get(each.reason,0))+1
	var rows: Array=count.keys().map(func(word): return [word,count[word]])
	rows.sort_custom(func(a,b): return a[1]>b[1] if a[1]!=b[1] else REASONS.find(a[0])<REASONS.find(b[0]))
	return rows

## Somebody who goes to another site takes their number out of every week.
static func drop_worker(state: Dictionary, index: int) -> void:
	if not state.has(KEY): return
	for week in state[KEY].weeks: week.promises=week.promises.filter(func(each): return int(each.who)!=index)
	state[KEY].weeks=state[KEY].weeks.filter(func(week): return not week.promises.is_empty())

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or not state.has("business") or data.keys()!=["weeks"] or not data.weeks is Array or data.weeks.size()>MAX_WEEKS: return false
	for at in data.weeks.size():
		var week=data.weeks[at]
		if not week is Dictionary or not Units.whole(week.get("from"),1,int(state.business.shift)) or not week.get("closed") is bool or (not week.closed and at<data.weeks.size()-1): return false
		if not week.get("promises") is Array or week.promises.is_empty() or week.promises.size()>state.workers.size(): return false
		for each in week.promises:
			if not each is Dictionary or not Units.whole(each.get("who"),0,state.workers.size()-1) or not Units.whole(each.get("promised"),1,100000) or not Units.whole(each.get("done"),0,100000): return false
			if each.get("state") not in ["open","kept","broken"] or (each.state=="open")==week.closed or not each.get("reason") is String or (each.reason!="" and each.reason not in REASONS): return false
			if not each.get("open") is Array or each.open.size()>state.stations.size()+2 or not each.open.all(func(kind): return OBSTACLES.has(kind)): return false
			if not each.get("lost") is Dictionary or not each.lost.keys().all(func(word): return word in REASONS and Units.whole(each.lost[word],0,1000000)): return false
	return true
