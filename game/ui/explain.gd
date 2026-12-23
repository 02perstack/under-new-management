extends RefCounted
## #71: three questions about a machine, person, order or key figure, and early signs of trouble.
## Composed from the investigation card, the report arithmetic and the flow record. Reads the model only.

const L=preload("res://game/ui/localization.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const Insights=preload("res://game/ui/report_insights.gd")

const QUESTIONS={"what":"What is this?","why":"Why does it matter?","do":"What can I do?"}
## Key figures of the report arithmetic: why each matters and what the player can do about it.
const FIGURES={
	"On time":["A customer judges you by whether the order arrived when you promised.","Open a late order below, read why it waited, then change priority, cover or capacity."],
	"Cash":["Without cash you cannot buy material, pay people or repair a machine.","Compare money coming in from delivered orders with what you spend before you buy."],
	"Floor now":["Work in production ties up space and people until it is delivered.","Open a waiting order below. Release less, or clear the step it waits for."],
	"Deliveries":["Only delivered orders earn money and keep promises.","If deliveries are low while much work is in production, find the step orders wait for."],
	"First-pass quality":["Each failed first check costs rework time and delays other orders.","Open a reworked order below and read its setup and inspection history."],
}

## The short answer about a machine, person, order or batch.
static func answer(game, entity: String, index: int, question: String) -> String:
	var card: Dictionary=Investigation.card(game,entity,index)
	var text: String
	match question:
		"what":
			var kind: String={"machine":"A machine does one step of an order's route.","person":"A person on your crew carries batches and works at machines.","batch":"A batch is the parts of an order worked and moved together.","order":"An order is what a customer asks for, with a due time."}[entity]
			text=L.t(kind)+" "+L.f("Right now: %s.",card.status)
		"why":
			text=card.cause+" "+(L.f("Affected promise: %s",card.promise) if card.affected>=0 else card.promise)
		_:
			var actions: String=", ".join(card.responses.map(func(response): return response.label))
			text=card.owner+" "+(L.f("Options: %s.",actions) if not actions.is_empty() else L.t("No response is available to you here."))
	# Compact layouts show only the first line until Details is opened, so the answer goes there.
	return "%s: %s\n%s · %s" % [card.name,text,card.heading,card.status]

## The orders behind a key figure, so its source events and affected objects can be opened.
static func figure_orders(model, figure: String) -> Array:
	var start: int=model.shift_start()
	var found: Array=model.s.jobs.filter(func(job):
		var delivered: bool=job.status=="Delivered" and int(job.finished)>start
		match figure:
			"On time": return Insights.counted(model,job) and (job.status=="Delivered" or job.due<model.s.minute)
			"Cash","Deliveries": return not job.has("component_for") and delivered
			"Floor now": return job.status in ["Assigned","Automated transfer","Waiting","Blocked output","Ready to dispatch","In transit"]
			"First-pass quality": return job.get("reworked",false)
		return false)
	# Late orders first, so the listed few are the ones to open.
	if figure=="On time":
		var late: Callable=func(job): return (int(job.finished) if job.status=="Delivered" else int(model.s.minute))>int(job.due)
		return found.filter(late)+found.filter(func(job): return not late.call(job))
	return found

## The last recorded event of an order, or its state when none was kept.
static func source_event(job: Dictionary) -> String:
	var history: Array=job.get("trace",[])
	var last: String=L.dynamic(str(history.back())) if not history.is_empty() else L.t(str(job.status))
	return "#%02d %s · %s" % [int(job.id)+1,L.job(str(job.name)),last]

## Early signs, each with the object to open. Facts are "Seen"; the delivery reading is an "Estimate".
static func warnings(model) -> Array[Dictionary]:
	var found: Array[Dictionary]=[]
	if model.shift_ended(): return found
	var minute: int=model.s.minute
	var series: Array=model.FlowMetrics.wip_series(model,minute)
	var before: Array=series.filter(func(point): return point[0]<=minute-30)
	if not before.is_empty() and series.back()[1]-before.back()[1]>=2:
		var waiting: Dictionary={}
		for job in model.live_jobs():
			if job.status=="Waiting": waiting[int(job.stage)]=int(waiting.get(int(job.stage),0))+1
		var longest: int=-1
		for kind in waiting:
			if longest<0 or waiting[kind]>waiting[longest]: longest=kind
		if longest>=0 and longest<model.TYPES.size() and waiting[longest]>=2:
			found.append(sign_of("queue",longest,L.f("Seen · Work in production grew from %d to %d orders in 30 minutes; %d wait for %s.",[before.back()[1],series.back()[1],waiting[longest],L.t(model.TYPES[longest])])))
	var quality: Dictionary=model.quality_metrics()
	var failed: int=int(quality.first_checks)-int(quality.first_passes)
	# Only while a reworked order is still open: old failures are not something to act on.
	var reworked: Array=model.live_jobs().filter(func(job): return job.get("reworked",false) and job.status!="Delivered")
	if failed>=2 and not reworked.is_empty():
		found.append(sign_of("traveler",int(reworked[0].id),L.f("Seen · Repeat rework: %d of %d first inspections have failed so far.",[failed,int(quality.first_checks)])))
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		# shortcut: 15 tiles is a fixed guess (the starter floor walks up to 10) and clears on arrival; tune it from play.
		if worker.get("path",[]).size()>=15:
			found.append(sign_of("person",index,L.f("Seen · Long walk: %s has %d tiles still to walk.",[str(worker.name),worker.path.size()])))
			break
	if model.s.has("supply"):
		for index in model.s.stations.size():
			var station: Dictionary=model.s.stations[index]
			var left: int=model.SERVICE_INTERVAL-int(station.get("wear",0))
			if station.get("broken",false) or station.has("planned_service") or int(station.get("service_left",0))>0 or left*4>model.SERVICE_INTERVAL: continue
			var name: String=L.dynamic(model.station_name(station))
			found.append(sign_of("machine",index,L.f("Seen · %s is due for service after %s more of work.",[name,L.duration(left)]) if left>0 else L.f("Seen · %s is worn and works slower until serviced.",name)))
	# Customer orders not yet started that fall due soon, before the 30 minute "At risk" alert.
	var soon: Array=model.live_jobs().filter(func(job): return not job.has("component_for") and job.status=="Backlog" and job.due-minute>30 and job.due-minute<=90)
	soon.sort_custom(func(a,b): return a.due<b.due)
	if minute>0 and not soon.is_empty():
		found.append(sign_of("traveler",int(soon[0].id),L.f("Estimate · %s is due in %s and has not started. Orders like this: %d. It may miss its promise.",[L.job(soon[0].name),L.duration(int(soon[0].due)-minute),soon.size()])))
	return found

static func sign_of(entity: String, index: int, text: String) -> Dictionary:
	return {"entity":entity,"index":index,"text":text}
