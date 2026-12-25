extends RefCounted
## Core plant measures per shift, each with an explicit window and "unavailable" (null) instead of a perfect default (#113).
## Window = [shift_start, minute]. OEE inputs come from machine minutes (Maintenance.oee); throughput and lead time reuse
## FlowMetrics.capture; first-pass yield and schedule adherence are order-level counts, not parts.

const KEY="performance_trend"
const KEEP=12
const Flow=preload("res://game/sim/flow_metrics.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Units=preload("res://game/sim/units.gd")

## Once a minute: a machine that is broken, under repair or service, or out of use loses availability (T-007).
## Where work orders are in use they keep their own downtime.
static func advance(model) -> void:
	if model.s.has(Maintenance.KEY): return
	for station in model.s.stations:
		if station.get("broken",false) or int(station.get("service_left",0))>0 or model.station_outage_active(station): station.down=int(station.get("down",0))+1

## Running totals the next window is measured against.
static func totals(model) -> Dictionary:
	var s: Dictionary=model.s
	var quality: Dictionary=model.quality_metrics()
	var downtime: int=0
	var slow: int=0
	if s.has(Maintenance.KEY):
		for order in s[Maintenance.KEY].orders: downtime+=int(order.downtime)
		slow=int(Maintenance.hazard(model).slow)
	else: downtime=s.stations.reduce(func(sum, machine): return sum+int(machine.get("down",0)),0)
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
	var down: int=now.downtime-was.downtime
	if planned>0 and (run>0 or down>0):
		oee=Maintenance.oee(planned,down,run,now.slow-was.slow,now.rework-was.rework)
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
	var counts: Dictionary=open_counts(model)
	row.checks=counts.checks
	row.fails=counts.fails
	var base: Dictionary=chart_base(book+[row])
	if not base.is_empty(): row.base=base
	book.append(row)
	if book.size()>KEEP: book.pop_front()
	model.s[KEY]=book

## First inspections, and how many failed, since the last recorded shift.
static func open_counts(model) -> Dictionary:
	var now: Dictionary=totals(model)
	var was: Dictionary=baseline(model)
	var checks: int=int(now.checks)-int(was.checks)
	return {"checks":checks,"fails":checks-(int(now.passes)-int(was.passes))}

## Control chart baseline (#114): the first shifts that together hold enough checks with some, not all, failing.
## Every later row carries it, so it never moves, even after old shifts drop out of the book.
static func chart_base(rows: Array) -> Dictionary:
	if rows.size()>1 and rows[-2].has("base"): return rows[-2].base.duplicate()
	var checks: int=0
	var fails: int=0
	for row in rows:
		checks+=int(row.get("checks",0))
		fails+=int(row.get("fails",0))
	# Limit: a floor with no failures yet has no spread, so the baseline waits; a first change there is absorbed.
	if checks<Gates.MIN_BASELINE or fails<=0 or fails>=checks: return {}
	return {"checks":checks,"fails":fails,"shift":int(rows[-1].shift)}

## p-chart of first-pass failures (#244 limits): one point per shift after the baseline, plus this shift so far.
static func chart(model) -> Dictionary:
	var book: Array=model.s.get(KEY,[])
	var base: Dictionary=book.back().get("base",{}) if not book.is_empty() else {}
	if base.is_empty(): return {"valid":false,"need":Gates.MIN_BASELINE}
	var center: float=float(base.fails)/float(base.checks)
	var live: Dictionary=open_counts(model)
	live.shift=0
	var points: Array=[]
	for row in book.filter(func(r): return int(r.shift)>int(base.shift))+[live]:
		if int(row.get("checks",0))<=0: continue
		var point: Dictionary=Gates.p_chart(int(row.checks),int(row.fails),center)
		point.merge({"shift":int(row.shift),"checks":int(row.checks),"fails":int(row.fails)})
		points.append(point)
	return {"valid":true,"center":center,"base":base,"points":points}

static func valid(state: Dictionary) -> bool:
	if state.stations.any(func(station): return not Units.whole(station.get("down",0),0,2147483647)): return false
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
