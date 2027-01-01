extends RefCounted
## #1731: the week after an accident, as an exercise. Six people react in six ways. The leader has one hour on the next morning
## and one on day 4, answers the crew's question on day 2 and plans the first ordinary week on day 5; then a month has passed.
## Moves no work, money, morale or person, and measures nobody. The texts are drafts in game/data/emergency_rehearsal.json.

const Minute=preload("res://game/sim/first_minute.gd")
const Units=preload("res://game/sim/units.gd")

const ROLES=["hurt","cause","busy","quiet","angry","steady"] # one person each, in this order
const SAYS=["listen","offer","work","promise"]
const PROMISES=["comfort","honest"]
const PLANS=["news","call","pair","meal","silence"]
const VISITS=3 # in one hour
const VISIT=20 # minutes
const PLANNED=2
const DAYS=[1,2,4,5,30] # the day of each step
const HOURS=[0,2] # the steps with an hour for visits
const PLAN_STEP=3
const END=4
const INVENTED=["Mara Lindt","Jon Abel","Priya Nair","Luis Ortega","Ewa Nowak","Sam Doyle"]

static func texts() -> Dictionary:
	return Minute.texts().week

static func start(model) -> String:
	var problem: String=Minute.refusal(model)
	if not problem.is_empty(): return problem
	var d: Dictionary=Minute.data(model)
	var turn: int=int(model.s.minute)+int(d.made)
	var crew: Array=model.s.workers.filter(func(worker): return Minute.on_site(model,worker)).map(func(worker): return str(worker.name))
	var names: Array=range(mini(crew.size(),ROLES.size())).map(func(i): return crew[(turn+i)%crew.size()])
	for name in INVENTED: if names.size()<ROLES.size() and name not in names: names.append(name)
	d.made=int(d.made)+1
	d.week={"at":int(model.s.minute),"machine":str(model.station_name(model.s.stations[turn%model.s.stations.size()])),"people":names,"step":0,"visits":[],"promise":"","plan":[]}
	return "It is the next morning. You have one hour."

static func open_run(model) -> Dictionary:
	var run: Dictionary=Minute.data(model).get("week",{})
	return {} if run.is_empty() or int(run.step)==END else run

static func visits_at(run: Dictionary, step: int) -> Array:
	return run.visits.filter(func(visit): return int(visit.step)==step)

static func minutes_left(run: Dictionary) -> int:
	return VISIT*(VISITS-visits_at(run,int(run.step)).size())

static func visited(run: Dictionary, person: int, step: int) -> bool:
	return visits_at(run,step).any(func(visit): return int(visit.person)==person)

static func visit(model, person: int, say: String) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty() or int(run.step) not in HOURS: return "There is no hour for visits now."
	if person<0 or person>=ROLES.size() or say not in SAYS: return "Choose a person and a sentence."
	if visited(run,person,int(run.step)): return "You have been there today."
	run.visits.append({"step":int(run.step),"person":person,"say":say})
	if minutes_left(run)==0: run.step=int(run.step)+1
	return "You took 20 minutes."

## An hour may end early.
static func go_on(model) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty() or int(run.step) not in HOURS: return "There is no hour for visits now."
	run.step=int(run.step)+1
	return "The hour is over."

static func answer(model, promise: String) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty() or int(run.step)!=1 or promise not in PROMISES: return "Nobody has asked you that now."
	run.promise=promise
	run.step=2
	return "The crew heard your answer."

static func put_in_plan(model, item: String) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty() or int(run.step)!=PLAN_STEP or item not in PLANS: return "There is no week to plan now."
	if item in run.plan: return "That is in the plan already."
	run.plan.append(item)
	if run.plan.size()==PLANNED: run.step=END
	return "It is in the plan."

## The key of the answer to one visit: whoever was heard before says more the second time.
static func reply(run: Dictionary, at: int) -> String:
	var now: Dictionary=run.visits[at]
	return "again" if now.say=="listen" and heard(run.visits.slice(0,at),int(now.person)) else str(now.say)

## A visit that was about the person: somebody listened or offered help.
static func heard(visits: Array, person: int) -> bool:
	return visits.any(func(visit): return int(visit.person)==person and visit.say in ["listen","offer"])

static func result(run: Dictionary) -> Dictionary:
	var called: bool="call" in run.plan # the call to the one at home is contact too
	var left: Array=range(ROLES.size()).filter(func(person): return not heard(run.visits,person) and not (called and ROLES[person]=="hurt")).map(func(person): return ROLES[person])
	var rushed: bool=range(run.visits.size()).any(func(at): return run.visits[at].say=="work" and not heard(run.visits.slice(0,at),int(run.visits[at].person)))
	var next: String="good"
	if not left.is_empty(): next="others"
	if "silence" in run.plan: next="silence"
	if not run.visits.any(func(visit): return visit.say=="offer"): next="offer"
	var waited: bool=run.promise=="honest" and "news" not in run.plan # day 5 came without a word
	if waited: next="day5"
	if run.promise=="comfort": next="promise"
	if rushed: next="work"
	for role in ["quiet","hurt","cause"]: if role in left: next=role
	return {"left":left,"rushed":rushed,"waited":waited,"next":next}

static func valid(run, minute: int) -> bool:
	if not run is Dictionary or not Units.whole(run.get("at"),0,minute) or not Minute.name_ok(run.get("machine")) or not Units.whole(run.get("step"),0,END): return false
	if not run.get("people") is Array or run.people.size()!=ROLES.size() or not run.people.all(Minute.name_ok): return false
	var step: int=int(run.step)
	if run.get("promise") not in (PROMISES if step>1 else [""]): return false
	if not run.get("plan") is Array or not run.plan.all(func(item): return item in PLANS and run.plan.count(item)==1): return false
	if run.plan.size()!=PLANNED if step==END else run.plan.size()>=PLANNED or step<PLAN_STEP and not run.plan.is_empty(): return false
	if not run.get("visits") is Array or run.visits.size()>VISITS*HOURS.size(): return false
	var before: int=0
	var seen: Array=[]
	for visit in run.visits:
		if not visit is Dictionary or not Units.whole(visit.get("step"),before,mini(step,HOURS.back())) or int(visit.step) not in HOURS: return false
		if not Units.whole(visit.get("person"),0,ROLES.size()-1) or visit.get("say") not in SAYS or [int(visit.step),int(visit.person)] in seen: return false
		before=int(visit.step)
		seen.append([before,int(visit.person)])
	return HOURS.all(func(at): return visits_at(run,at).size()<=(VISITS-1 if at==step else VISITS))

static func valid_state(state: Dictionary) -> bool:
	var d=state.get(Minute.KEY)
	return not d is Dictionary or not d.has("week") or valid(d.week,int(state.minute))
