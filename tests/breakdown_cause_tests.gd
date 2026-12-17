extends "res://tests/test_case.gd"
## ACC-2700 (#1212): a late order behind a broken machine names the breakdown and the missing spare part, not capacity.

const Model=preload("res://game/sim/simulation.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var model=Model.new()
	model.start_business(1)
	var kind: int=Model.ASSEMBLY
	var stations: Array=model.s.stations.filter(func(station): return station.kind==kind)
	assert(not stations.is_empty() and not model.s.jobs.is_empty())
	var job: Dictionary=model.s.jobs[0]
	job.status="Waiting"
	job.stage=kind
	job.due=10
	model.s.minute=120
	assert(model.breakdown_reason(kind)=="")
	for station in stations: station.broken=true
	model.s.supply.spares=0
	assert(model.reason(job)=="Assembly has broken down. Repair needs a spare part and none is in stock.",model.reason(job))
	var advice: String=Insights.suggestion(model)
	assert(advice.contains("none is in stock") and advice.contains("spare part in stock") and not advice.contains("add a machine"),advice)
	assert(Insights.recovery(model,false).contains("none is in stock"))
	var seen: Array[String]=[model.reason(job)]
	model.s.supply.spare_due=200
	assert(model.reason(job).contains("arrives at minute 200"))
	seen.append(model.reason(job))
	model.s.supply.spares=1
	assert(model.reason(job).contains("repair has not started"))
	seen.append(model.reason(job))
	stations[0].service_left=12
	assert(model.reason(job).contains("Repair is underway: 12m left"))
	seen.append(model.reason(job))
	for text in seen: assert(L.untranslated_parts(text).is_empty(),"no Spanish for: "+text)
	assert(L.untranslated_parts("Keep a spare part in stock and repair the machine as soon as it fails. More capacity will not help while it is down.").is_empty())
	# An order never released for lack of material is a material problem, whatever is broken further on.
	model.s.supply.spares=0
	model.s.supply.spare_due=0
	stations[0].service_left=0
	var stage: int=job.stage
	job.status="Backlog"
	job.stage=0
	job.wait=190
	model.s.supply.stock=[0,0,0]
	var short: String=Insights.suggestion(model)
	assert(short.contains("buy the missing material") and not short.contains("broken down"),short)
	job.status="Waiting"
	job.stage=stage
	for station in stations:
		station.broken=false
		station.erase("service_left")
	assert(not model.reason(job).contains("broken down"),model.reason(job))
	print("PASS: breakdown cause")
	quit()
