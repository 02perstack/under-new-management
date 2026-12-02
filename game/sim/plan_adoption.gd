extends RefCounted

## PX-069 (sweep): disclose the cost and downtime of adopting a Ghost plan before the player
## confirms. Compares the live factory state with the plan's opening state:
## - cost: cash the plan spent before its opening (installs, relocations, fixtures, training);
## - downtime: per changed station, a relocation or install of SERVICE_TIME minutes, plus
##   fixture install time and any worker still in training in the plan's opening;
## - changes: readable lines for the confirmation dialog.
## Also builds the stored adoption record with the disclosed figures and a later review minute.

const SERVICE_TIME := 16
const FIXTURE_INSTALL_TIME := 12

static func disclose(live: Dictionary, plan: Dictionary) -> Dictionary:
	var cost: int=maxi(0,int(round(float(live.get("cash",0))-float(plan.get("cash",0)))))
	var changes: PackedStringArray=[]
	var station_minutes := 0
	var live_stations: Array=live.get("stations",[])
	var plan_stations: Array=plan.get("stations",[])
	var affected: Array=[]
	for i in plan_stations.size():
		var next: Dictionary=plan_stations[i]
		var name: String=str(next.get("name","Station %d" % (i+1)))
		if i>=live_stations.size():
			changes.append("Install %s" % name)
			station_minutes+=SERVICE_TIME
			affected.append(i)
			continue
		var now: Dictionary=live_stations[i]
		if now.get("cell")!=next.get("cell") or int(now.get("rotation",0))!=int(next.get("rotation",0)):
			changes.append("Relocate %s" % name)
			station_minutes+=SERVICE_TIME
			affected.append(i)
		elif int(now.get("equipment_level",1))!=int(next.get("equipment_level",1)):
			changes.append("Upgrade %s to Mk %d" % [name,int(next.get("equipment_level",1))])
			station_minutes+=SERVICE_TIME
			affected.append(i)
		if bool(now.get("quick_setup",false))!=bool(next.get("quick_setup",false)) or now.get("fixture",false)!=next.get("fixture",false):
			changes.append("Fit fixture on %s" % name)
			station_minutes+=FIXTURE_INSTALL_TIME
			if i not in affected: affected.append(i)
	for i in range(plan_stations.size(),live_stations.size()):
		changes.append("Remove %s" % str(live_stations[i].get("name","Station %d" % (i+1))))
		affected.append(i)
	var training_minutes := 0
	for worker in plan.get("workers",[]):
		if int(worker.get("training",0))>0:
			training_minutes+=int(worker.training)
			changes.append("%s in training for %dm" % [worker.get("name","Worker"),int(worker.training)])
	var live_links: int=live.get("links",[]).size()
	var plan_links: int=plan.get("links",[]).size()
	if live_links!=plan_links: changes.append("Links %d → %d" % [live_links,plan_links])
	if changes.is_empty(): changes.append("No layout or staffing changes")
	return {"cost":cost,"downtime_minutes":station_minutes,"training_minutes":training_minutes,
		"affected_stations":affected,"changes":changes}

static func confirmation_text(name: String, disclosure: Dictionary) -> String:
	var lines: PackedStringArray=["Adopt %s?" % name,
		"Cost: $%d" % int(disclosure.cost),
		"Machine downtime: %dm across %d station(s)" % [int(disclosure.downtime_minutes),disclosure.affected_stations.size()],
		"Staff time in training: %dm" % int(disclosure.training_minutes)]
	for change in disclosure.changes: lines.append("· "+change)
	lines.append("The trial outcome and baseline are kept for a later review.")
	return "\n".join(lines)

## Adoption record to store on the live state (extends the plan_adoption record save_validation
## already checks: name, minute, review_at, expected_on_time, expected_cash) with the disclosure.
static func record(name: String, minute: int, review_after: int, metrics: Dictionary, baseline: Dictionary, disclosure: Dictionary) -> Dictionary:
	return {"name":name,"minute":minute,"review_at":minute+maxi(1,review_after),
		"expected_on_time":int(metrics.get("on_time",0)),"expected_cash":int(metrics.get("cash",0)),
		"baseline_on_time":int(baseline.get("on_time",0)),"baseline_cash":int(baseline.get("cash",0)),
		"disclosed_cost":int(disclosure.cost),"disclosed_downtime":int(disclosure.downtime_minutes)}

## Later review of an adopted plan against its baseline and expectation.
static func review(entry: Dictionary, observed_on_time: int, observed_cash: int) -> Dictionary:
	var held: bool=observed_on_time>=int(entry.get("baseline_on_time",entry.get("expected_on_time",0)))
	return {"held":held,"on_time_vs_expected":observed_on_time-int(entry.expected_on_time),
		"cash_vs_expected":observed_cash-int(entry.expected_cash),
		"on_time_vs_baseline":observed_on_time-int(entry.get("baseline_on_time",observed_on_time)),
		"cash_vs_baseline":observed_cash-int(entry.get("baseline_cash",observed_cash))}

static func valid_extension(entry: Dictionary) -> bool:
	for key in ["baseline_on_time","baseline_cash","disclosed_cost","disclosed_downtime"]:
		if entry.has(key) and not ((entry[key] is int or entry[key] is float) and floor(entry[key])==entry[key]): return false
	for key in ["disclosed_cost","disclosed_downtime"]:
		if entry.has(key) and entry[key]<0: return false
	return true
