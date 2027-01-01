extends RefCounted
## #72: the shift's three timed goals, worked out from order results alone. Nothing is stored, so goals cannot
## change balance or determinism, and they read the same after a save, a reload or in a Ghost copy (epic #67).

const Model=preload("res://game/sim/simulation.gd")
const DELIVER_TARGET=2

## Casual Factory has no shift end, and Sandbox and the small floor (#1702) have their own goal, so none of them shows shift goals.
static func enabled(model) -> bool:
	return not model.s.get("casual_factory",false) and not model.is_sandbox() and not model.s.get("workplace",{}).get("small_floor") is bool

## The goals shown so far this shift, in the order they appeared: {"id","text","args","progress","target","state"},
## where state is "active", "met" or "missed". The text is a template for L.f with args.
static func goals(model) -> Array:
	if not enabled(model): return []
	var start: int=model.shift_start()
	var finish: int=Model.RUSH_CLOSE if model.s.get("friday",false) else model.shift_limit()
	var mid: int=start+(finish-start)/2
	var last_quarter: int=start+(finish-start)*3/4
	var now: int=int(model.s.minute)
	var ended: bool=now>=finish or model.shift_ended()
	var orders: Array=model.s.jobs.filter(func(job): return not job.has("component_for"))
	var shown: Array=[]
	var target: int=mini(DELIVER_TARGET,orders.size())
	if target>0:
		var delivered: int=finished_in(orders,start,mid).size()
		shown.append(goal("deliver_by_mid","Deliver %d orders before mid-shift",[target],delivered,target,
			"met" if delivered>=target else ("missed" if now>mid or ended else "active")))
	if now>=mid:
		var late: int=finished_in(orders,mid+1,finish).filter(func(job): return int(job.finished)>int(job.due)).size()
		# At the close an order still open past its due minute is a missed promise, so the goal is not ticked (#1221).
		if ended: late+=orders.filter(func(job): return int(job.finished)<0 and int(job.due)<mini(now,finish)).size()
		shown.append(goal("no_late_after_mid","No late deliveries for the rest of the shift",[],late,0,
			"missed" if late>0 else ("met" if ended else "active")))
	if now>=last_quarter:
		var shipped: int=finished_in(orders,last_quarter,finish).size()
		shown.append(goal("ship_in_last_quarter","Ship one more order before the shift ends",[],shipped,1,
			"met" if shipped>=1 else ("missed" if ended else "active")))
	return shown

## Orders delivered from minute `from` to minute `to`, both included; undelivered orders have finished -1.
static func finished_in(orders: Array, from: int, to: int) -> Array:
	return orders.filter(func(job): return int(job.finished)>=maxi(from,0) and int(job.finished)<=to)

static func goal(id: String, text: String, args: Array, progress: int, target: int, state: String) -> Dictionary:
	return {"id":id,"text":text,"args":args,"progress":progress,"target":target,"state":state}
