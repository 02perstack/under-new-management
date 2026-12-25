extends RefCounted
## #432: one customer order in everyday words: who asked for what and by when, the stages between material and the
## customer, and the delay it has had. Read-only: every line comes from what the model recorded.

const L=preload("res://game/ui/localization.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")

## Display names for scenario orders that record no customer of their own.
const CUSTOMERS=["Riverside Water","Northgate Clinic","Hillview School"]
## What each core stage adds, in the order of simulation.gd TYPES.
const ADDS=["cuts the sheet to size","fits the cut parts together","checks it works before it leaves"]
## G-065: the same for an electrical order, which is wired here and tested with the power on.
const WIRED={1:"fits the parts into the cabinet",7:"connects the wires",2:"tests it with the power on"}
## The word "queue" is introduced only after the player has watched the order wait this long.
const QUEUE_AFTER=10

static func customer(job: Dictionary) -> String:
	return str(job.get("customer",CUSTOMERS[int(job.id)%CUSTOMERS.size()]))

static func clock(minute: int) -> String:
	var time: String="%02d:%02d" % [(8+minute/60)%24,minute%60]
	var day: int=(minute+8*60)/1440
	return time if day==0 else L.f("%s on day %d",[time,day+1])

static func row(done: int, index: int, name: String, adds: String) -> String:
	var mark: String="[x]" if index<done else ("[>]" if index==done else "[ ]")
	return "%s %s · %s" % [mark,L.t(name),L.t(adds)]

static func text(model, job: Dictionary) -> String:
	if job.has("component_for") or job.status in ["Scheduled","Consumed","Component ready"]: return ""
	var who: String=customer(job)
	var what: String=L.job(job.name)
	var lines: Array[String]=[L.t("Keep a promise to a customer."),
		L.f("%s asked for %d × %s. You promised it by %s.",[who,int(job.get("ordered_units",job.get("units",1))),what,clock(int(job.due))]),""]
	var route: Array=job.get("route",range(model.CORE_STAGES))
	var delivered: bool=job.status=="Delivered"
	var released: bool=not OrderStatus.is_unreleased(job) or int(job.get("route_index",job.stage))>0 # a route may start after Cutting
	# Rows are material, one per stage, then the customer; `done` counts the rows behind the order.
	var done: int=1+int(job.get("route_index",mini(int(job.stage),route.size())))
	if OrderStatus.is_outbound(job): done=route.size()+1
	if delivered: done=route.size()+2
	if OrderStatus.is_unreleased(job) and model.ClaimWalk.hides(model,job): done=-1 # no row is marked: the material row would give the reason away
	elif not released and not model.material_ready(job): done=0
	lines.append(row(done,0,"Material","what the order is made from"))
	var wired: bool=model.ELECTRICAL in route and model.wired_chapter(1)
	for index in route.size():
		var kind: int=int(route[index])
		lines.append(row(done,index+1,model.TYPES[kind],WIRED[kind] if wired and WIRED.has(kind) else ADDS[kind] if kind<ADDS.size() else "the next step on this order's route"))
	lines.append(row(done,route.size()+1,"Customer","gets what you promised"))
	if model.CraneBay.heavy(model.s,job) and not delivered: lines.append(L.t("Its frame is heavy: the crane lifts it out, one order at a time."))
	var waited: int=int(job.get("wait",0))
	if waited>0:
		lines.append("")
		lines.append(L.f("So far this order has waited %s for a person or a machine.",L.duration(waited)))
		if waited>=QUEUE_AFTER: lines.append(L.t("Work waiting its turn like this is called a queue. A queue adds time and adds nothing to the product."))
	if delivered:
		var late: int=int(job.finished)-int(job.due)
		lines.append("")
		lines.append(L.f("%s: \"Our %s arrived %s after you promised it.\"",[who,what,L.duration(late)]) if late>0 else L.f("%s: \"Our %s arrived on time. Thank you.\"",[who,what]))
	return "\n".join(lines)
