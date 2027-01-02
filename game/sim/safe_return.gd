extends RefCounted
## #1728: when it is safe to go back to work, as a drill. Up to three machines of the player's own floor need their named checks,
## somebody with the authority must say yes, and a customer rings. Each place and each machine hides one thing that is not in
## order. A start with an open check shows what that check would have found and an example of what can follow. Moves no work,
## money or person. The texts are drafts in game/data/emergency_rehearsal.json.

const Minute=preload("res://game/sim/first_minute.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")

const OUTSIDE=["count","clear"] # in order before anybody goes in
const PLACE=OUTSIDE+["cause"] # once for the building
const MACHINE=["guard","people","tools","told"] # for each machine
const MACHINES=3
const CHECK=1 # minutes
const REPAIR=3
const ASK=1
const OWNER=5
const TALK=1
const RINGS=[0,4,9] # the minutes at which the customer rings
const REPLIES=["honest","atonce"]

static func texts() -> Dictionary:
	return Minute.texts().back

static func start(model) -> String:
	var problem: String=Minute.refusal(model)
	if not problem.is_empty(): return problem
	var d: Dictionary=Minute.data(model)
	var seed_at: int=int(model.s.minute)+int(d.made)
	var all: int=model.s.stations.size()
	var machines: Array=range(mini(MACHINES,all)).map(func(i): return {"name":str(model.station_name(model.s.stations[(seed_at+i)%all])),"fault":MACHINE[(seed_at+i)%MACHINE.size()]})
	# The next promised order that this floor still has to make; "" when nothing is open.
	var order: Dictionary={"name":"","due":0}
	for job in model.floor_jobs():
		if job.status not in OrderStatus.FINISHED and not job.has("component_for") and int(job.due)>=0 and (order.name=="" or int(job.due)<order.due): order={"name":str(job.name),"due":int(job.due)}
	d.made=int(d.made)+1
	d.back={"at":int(model.s.minute),"machines":machines,"fault":PLACE[seed_at%PLACE.size()],"order":order,"early":[],"checked":[],"mended":[],"replies":[],"asked":0,"owner":false,"yes":"","started":[],"closed":false}
	return "The alarm is silent. The machines stand still."

static func open_run(model) -> Dictionary:
	var run: Dictionary=Minute.data(model).get("back",{})
	return {} if run.is_empty() or run.closed else run

## Every check by name: "cause", or "0:guard" for the first machine.
static func checks(run: Dictionary) -> Array:
	var all: Array=PLACE.duplicate()
	for index in run.machines.size(): all.append_array(of_machine(index))
	return all

static func of_machine(index: int) -> Array:
	return MACHINE.map(func(kind): return "%d:%s" % [index,kind])

static func kind_of(id: String) -> String:
	return id.get_slice(":",1) if id.contains(":") else id

static func faulty(run: Dictionary, id: String) -> bool:
	return run.machines[id.to_int()].fault==kind_of(id) if id.contains(":") else run.fault==id

static func done(run: Dictionary, id: String) -> bool:
	return id in run.checked and (not faulty(run,id) or id in run.mended)

## What still stands between this machine and a safe start: the checks of the building and its own.
static func open_checks(run: Dictionary, index: int) -> Array:
	return (PLACE+of_machine(index)).filter(func(id): return not done(run,id))

static func minutes(run: Dictionary) -> int:
	return CHECK*run.checked.size()+REPAIR*run.mended.size()+ASK*int(run.asked)+(OWNER if run.owner else 0)+TALK*run.replies.size()

static func ringing(run: Dictionary) -> bool:
	return RINGS.filter(func(at): return at<=minutes(run)).size()>run.replies.size()

static func started(run: Dictionary, index: int) -> Dictionary:
	for one in run.started: if int(one.machine)==index: return one
	return {}

## Somebody goes in, for a check, a repair or a start. What was still open outside is kept, because the two lists do not tell the order.
static func go_in(run: Dictionary) -> void:
	var kept: Array=run.get("early",[])
	run.early=kept+OUTSIDE.filter(func(id): return id not in kept and not done(run,id))

## What was still open outside when somebody first went in. A drill from an older save has only the order of its checks.
static func early(run: Dictionary) -> Array:
	var inside: Array=range(run.checked.size()).filter(func(at): return run.checked[at] not in OUTSIDE)
	var before: Array=OUTSIDE if inside.is_empty() else run.checked.slice(0,inside[0])
	return OUTSIDE.filter(func(id): return id in run.get("early",[]) or id not in before or run.started.any(func(one): return id in one.open))

static func check(model, id: String) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty(): return "No drill is running."
	if id not in checks(run) or id in run.checked: return "That check is done."
	if id not in OUTSIDE: go_in(run)
	run.checked.append(id)
	return "Checked: this is not in order yet." if faulty(run,id) else "Checked: in order."

static func mend(model, id: String) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty(): return "No drill is running."
	if id not in run.checked or not faulty(run,id) or id in run.mended: return "There is nothing to put right here."
	if id not in OUTSIDE: go_in(run)
	run.mended.append(id)
	return "Put right. It took 3 minutes."

static func reply(model, answer: String) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty(): return "No drill is running."
	if answer not in REPLIES or not ringing(run): return "The telephone is silent."
	run.replies.append(answer)
	return "You answered the customer."

static func somebody_may(model) -> bool:
	return range(model.s.workers.size()).any(func(index): return Safety.has_authority(model,index))

## The yes belongs to a person with the authority to restart, as on the real floor (safety_incidents.gd:has_authority).
static func ask(model, worker: int) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty(): return "No drill is running."
	if run.yes!="" or run.owner: return "Somebody with the authority is already with you."
	if not Safety.present(model,worker): return "Choose somebody who is at work now."
	if int(run.asked)>=100: return "You have asked often enough."
	run.asked=int(run.asked)+1
	if not Safety.has_authority(model,worker): return "%s knows the floor, but may not decide on a restart." % str(model.s.workers[worker].name)
	run.yes=str(model.s.workers[worker].name)
	return "%s may decide, and says yes only to a machine without an open check." % run.yes

static func ask_owner(model) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty(): return "No drill is running."
	if run.yes!="" or run.owner: return "Somebody with the authority is already with you."
	if somebody_may(model): return "Somebody at work may decide. Ask them."
	run.owner=true
	return "The owner says yes on the telephone, but only to a machine without an open check."

static func start_machine(model, index: int) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty(): return "No drill is running."
	if index<0 or index>=run.machines.size() or not started(run,index).is_empty(): return "That machine is running already."
	var missing: Array=open_checks(run,index)
	go_in(run)
	run.started.append({"machine":index,"open":missing,"yes":missing.is_empty() and (run.yes!="" or run.owner)})
	if run.started.size()==run.machines.size(): finish(model)
	return "The machine runs." if missing.is_empty() else "The machine runs, with an open check."

## Ends the drill; a machine that was not started stays off, which is always allowed.
static func finish(model) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty(): return "No drill is running."
	run.closed=true
	var found: Dictionary=result(run)
	var d: Dictionary=Minute.data(model)
	Minute.keep(d,{"part":"restart","at":int(run.at),"people":run.machines.size(),"missed":found.missed.size(),"words":0,"seconds":found.minutes*60,"next":found.next})
	return "The drill is over."

static func result(run: Dictionary) -> Dictionary:
	var missed: Array=[] # the checks that were open at a start, each once
	for one in run.started: for id in one.open: if id not in missed: missed.append(id)
	var unasked: int=run.started.filter(func(one): return not one.yes).size()
	var hurt: Array=missed.filter(func(id): return faulty(run,id))
	var hurried: bool="atonce" in run.replies
	var too_early: Array=early(run)
	var next: String="clear" if not too_early.is_empty() else "missed" if not hurt.is_empty() else "luck" if not missed.is_empty() else "yes" if unasked>0 else "promise" if hurried else "off" if run.started.is_empty() else "good"
	return {"early":too_early,"missed":missed,"hurt":hurt,"unasked":unasked,"hurried":hurried,"next":next,"minutes":minutes(run),
		"whole":CHECK*checks(run).size()+REPAIR*(1+run.machines.size())+(OWNER if run.owner else ASK)}

static func valid(run, minute: int) -> bool:
	if not run is Dictionary or not Units.whole(run.get("at"),0,minute) or not run.get("closed") is bool or not run.get("owner") is bool or not Units.whole(run.get("asked"),0,100): return false
	if not run.get("yes") is String or run.yes.length()>120 or run.get("fault") not in PLACE: return false
	if not run.get("machines") is Array or run.machines.is_empty() or run.machines.size()>MACHINES: return false
	for one in run.machines: if not one is Dictionary or not Minute.name_ok(one.get("name")) or one.get("fault") not in MACHINE: return false
	if not run.get("order") is Dictionary or not run.order.get("name") is String or run.order.name.length()>200 or not Units.whole(run.order.get("due"),0,100000000): return false
	if not run.get("replies") is Array or run.replies.size()>RINGS.size() or not run.replies.all(func(one): return one in REPLIES): return false
	var outside=run.get("early",[]) # older saves have none
	if not outside is Array or not outside.all(func(id): return id in OUTSIDE and outside.count(id)==1): return false
	var all: Array=checks(run)
	for list in ["checked","mended"]:
		if not run.get(list) is Array or not run[list].all(func(id): return id in all and run[list].count(id)==1): return false
	if not run.mended.all(func(id): return id in run.checked and faulty(run,id)): return false
	if not run.get("started") is Array or run.started.size()>run.machines.size(): return false
	var seen: Array=[]
	for one in run.started:
		if not one is Dictionary or not Units.whole(one.get("machine"),0,run.machines.size()-1) or int(one.machine) in seen or not one.get("yes") is bool: return false
		if not one.get("open") is Array or not one.open.all(func(id): return id in PLACE+of_machine(int(one.machine)) and one.open.count(id)==1): return false
		if one.yes and not one.open.is_empty(): return false
		seen.append(int(one.machine))
	return true

static func valid_state(state: Dictionary) -> bool:
	var d=state.get(Minute.KEY)
	return not d is Dictionary or not d.has("back") or valid(d.back,int(state.minute))
