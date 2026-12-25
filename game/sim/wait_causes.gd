extends RefCounted
## What each order waited for, noted once a minute on the order itself (job.held = {"1:broken": 42}), so that the shift report
## can name a cause that is over by the time the shift ends (T-001). The number is the step, the word is one of KINDS.
const Units=preload("res://game/sim/units.gd")
## Things that go wrong come first; the rest is the normal working of the floor.
const FAULTS=["broken","stopped","away","material"]
const KINDS=["broken","stopped","away","material","missing","people","queue","walk","buffer"]

static func advance(model) -> void:
	var here: Dictionary={} # step -> cause this minute, worked out once for all orders
	var short: Dictionary={} # the same for the materials an order needs: a long market has many orders and stock lots
	for job in model.floor_jobs():
		if job.status=="Backlog":
			if not model.s.has("supply"): continue
			var needs=job.id if model.ItemInventory.enabled(model.s,job) else model.order_bill(job)
			if not short.has(needs): short[needs]=not model.material_shortage(job).is_empty()
			if short[needs]: note(job,int(model.remaining_operations(job)[0]),"material")
		elif job.status=="Waiting" and not job.has("vehicle") and not job.has("gate_due"):
			var route: Array=model.remaining_operations(job)
			if route.is_empty(): continue
			var step: int=int(route[0])
			if not here.has(step): here[step]=cause(model,step)
			if here[step]!="": note(job,step,here[step])
	# An order that already has its machine still waits when the machine stops or the person leaves.
	for worker in model.s.workers:
		if int(worker.job)<0 or int(worker.station)<0: continue
		var station: Dictionary=model.s.stations[int(worker.station)]
		if model.station_outage_active(station): note(model.s.jobs[int(worker.job)],int(station.kind),"stopped")
		elif gone(model,worker): note(model.s.jobs[int(worker.job)],int(station.kind),"away")

static func note(job: Dictionary, step: int, kind: String) -> void:
	var held: Dictionary=job.get_or_add("held",{})
	var key: String="%d:%s" % [step,kind]
	held[key]=int(held.get(key,0))+1

## Away for longer than a break: on leave, hurt, or no longer with the company.
static func gone(model, worker: Dictionary) -> bool:
	return not model.within_worker_calendar(worker) and not model.calendar_break_active(worker)

## Why no order can start this step now; "" when one can.
static func cause(model, step: int) -> String:
	var machines: Array=model.s.stations.filter(func(station): return int(station.kind)==step)
	if machines.is_empty(): return "missing"
	var up: Array=machines.filter(func(station): return not station.get("broken",false) and not model.station_outage_active(station) \
		and int(station.get("service_left",0))==0 and int(station.get("fixture_ready",0))<=int(model.s.minute) and int(station.get("control_until",0))<=int(model.s.minute))
	if up.is_empty(): return "broken" if machines.any(func(station): return station.get("broken",false)) else "stopped"
	var crew: Array=model.s.workers.filter(func(worker): return step in worker.skills and not worker.has("departed"))
	if up.any(func(station): return model.station_available(station)):
		return "away" if not crew.is_empty() and crew.all(func(worker): return gone(model,worker)) else "people"
	if up.all(func(station): return station.has("blocked_job")): return "buffer"
	# The machine is taken: its person is on the way to it with the order, or at work.
	var walking: bool=up.any(func(station): return int(station.busy)>=0 and int(station.busy)<model.s.workers.size() and model.s.workers[int(station.busy)].task!="Processing")
	return "walk" if walking else "queue"

static func valid_state(state: Dictionary) -> bool:
	return state.jobs.all(func(job):
		var held=job.get("held",{})
		return held is Dictionary and held.size()<=200 and held.keys().all(func(key): return key is String and key.get_slice(":",0).is_valid_int() and key.get_slice(":",1) in KINDS and Units.whole(held[key],1,100000000)))
