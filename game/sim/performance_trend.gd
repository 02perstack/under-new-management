extends RefCounted
## Core plant measures per shift, each with an explicit window and "unavailable" (null) instead of a perfect default (#113).
## Window = [shift_start, minute]. OEE inputs come from machine minutes (Maintenance.oee); throughput and lead time reuse
## FlowMetrics.capture; first-pass yield and schedule adherence are order-level counts, not parts.

const KEY="performance_trend"
const KEEP=12
const Flow=preload("res://game/sim/flow_metrics.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")

## Running totals the next window is measured against.
static func totals(model) -> Dictionary:
	var s: Dictionary=model.s
	var quality: Dictionary=model.quality_metrics()
	var downtime: int=0
	var slow: int=0
	if s.has(Maintenance.KEY):
		for order in s[Maintenance.KEY].orders: downtime+=int(order.downtime)
		slow=int(Maintenance.hazard(model).slow)
	return {"worked":s.stations.reduce(func(sum, machine): return sum+int(machine.worked),0),"downtime":downtime,"slow":slow,
		"rework":int(quality.get("rework_minutes",0)),"checks":int(quality.get("first_checks",0)),"passes":int(quality.get("first_passes",0))}

static func baseline(model) -> Dictionary:
	var book: Array=model.s.get(KEY,[])
	if book.is_empty(): return {"worked":0,"downtime":0,"slow":0,"rework":0,"checks":0,"passes":0}
	return book.back().totals

## The five measures for the current shift so far.
static func measure(model) -> Dictionary:
	var flow: Dictionary=Flow.capture(model)
	var now: Dictionary=totals(model)
	var was: Dictionary=baseline(model)
	var planned: int=model.s.stations.size()*int(flow.elapsed)
	var run: int=now.worked-was.worked
	var oee=null
	if planned>0 and run>0:
		oee=Maintenance.oee(planned,now.downtime-was.downtime,run,now.slow-was.slow,now.rework-was.rework)
	var checks: int=now.checks-was.checks
	var due: int=0
	var met: int=0
	for job in model.s.jobs:
		if job.has("component_for") or int(job.due)<=flow.start or int(job.due)>flow.minute: continue
		due+=1
		if job.status=="Delivered" and int(job.finished)<=int(job.due): met+=1
	return {"oee":oee,"throughput":flow.deliveries_per_hour,"lead":flow.release_to_delivery_mean,
		"yield":float(now.passes-was.passes)/checks if checks>0 else null,
		"adherence":float(met)/due if due>0 else null,"deliveries":flow.deliveries,"due":due,"met":met,"planned":planned,"run":run}

static func record(model, shift: int) -> void:
	var book: Array=model.s.get(KEY,[])
	var row: Dictionary=measure(model)
	row.shift=shift
	row.totals=totals(model)
	book.append(row)
	if book.size()>KEEP: book.pop_front()
	model.s[KEY]=book

static func valid(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	if not state[KEY] is Array or state[KEY].size()>KEEP: return false
	for row in state[KEY]:
		if not row is Dictionary or not row.get("totals") is Dictionary or not (row.get("shift") is int or row.get("shift") is float): return false
		for name in ["oee","throughput","lead","yield","adherence"]:
			if row.get(name)!=null and not (row[name] is float or row[name] is int or row[name] is Dictionary): return false
	return true

static func percent(value) -> String:
	return "n/a" if value==null else "%d%%" % roundi(100.0*float(value))

static func fmt(row: Dictionary, name: String) -> String:
	var value=row.get(name)
	if name=="oee": return percent(value.oee if value is Dictionary else null)
	if name in ["yield","adherence"]: return percent(value)
	if value==null: return "n/a"
	return "%.1f/h" % float(value) if name=="throughput" else "%.1f min" % float(value)

## Better, worse or flat against the previous shift ("up" is good for every measure except lead time).
static func trend(row: Dictionary, previous: Dictionary, name: String) -> String:
	var a=row.get(name)
	var b=previous.get(name)
	if a is Dictionary: a=a.oee
	if b is Dictionary: b=b.oee
	if a==null or b==null or is_equal_approx(float(a),float(b)): return "flat"
	return "better" if (float(a)<float(b))==(name=="lead") else "worse"
