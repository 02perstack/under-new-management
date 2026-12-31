extends RefCounted

const ARCHIVE = "user://ghost_experiments"
const Experiment=preload("res://game/sim/experiment.gd")
const Observations=preload("res://game/sim/period_observations.gd")

static func capture(plan, baseline, experiment: Dictionary) -> Dictionary:
	var study=experiment.duplicate(true)
	return Experiment.statement(study).merged({
		"title":study.get("title","Under New Management: A Matter of Process Ghost comparison"),
		"minute":study.get("start",plan.s.minute),
		"hypothesis":study.get("hypothesis",""),
		"decision":study.get("decision",""),
		"follow_up":study.get("follow_up",""),
		"changes":study.get("changes",Experiment.compare_inputs(plan,baseline)),
		"minutes":study.get("minutes",0),
		"staffing_stress":study.get("staffing_stress",false),
		"demand_stress":study.get("demand_stress",false),
		"equipment_stress":study.get("equipment_stress",false),
		"engine_version":study.get("engine_version",Experiment.ENGINE_VERSION),
		"origins":study.get("origins",Experiment.origins()),
		"trials":study.get("trials",[]),
		"order_changes":Experiment.compare_orders(plan,baseline) if study.is_empty() else [],
		"sensitivity":study.get("sensitivity",{}),
		"preference_changes":study.get("preference_changes",[]),
		"plan":study.get("starting_plan",Experiment.metrics(plan)),
		"baseline":study.get("starting_baseline",Experiment.metrics(baseline)),
		"workplace_inputs":plan.s.get("workplace",{}).duplicate(true),
		"scaled_tile_cm":plan.s.get("site",{}).get("tile_cm",0),
		"authored_routes":authored_routes(plan),
		"evidence":Experiment.input_ledger(plan,baseline,int(study.get("minutes",0))),
		"authored_events":authored_replay(plan,baseline),
		"breaks":study.get("breaks",[]),
		"held":study.get("held",[])
	})

static func authored_routes(plan) -> Array[Dictionary]:
	var routes: Array[Dictionary]=[]
	for job in plan.s.jobs:
		if not job.has("route"): continue
		var operations: Array[String]=[]
		for index in job.route.size():
			var operation: String=plan.TYPES[job.route[index]]
			if job.has("operation_minutes"): operation+=" (%d min)" % job.operation_minutes[index]
			operations.append(operation)
		var order_name: String=job.name
		if job.has("recipe_snapshot"):
			order_name+=" (%s rev %d)" % [job.recipe_snapshot.id,job.recipe_snapshot.revision]
		routes.append({"order":order_name,"operations":" → ".join(operations)})
	return routes

static func escape(value) -> String:
	return str(value).replace("&","&amp;").replace("<","&lt;").replace(">","&gt;").replace('"',"&quot;").replace("'","&#39;")

static func html(report: Dictionary) -> String:
	var title=escape(report.title)
	var parts: Array[String]=[
		'<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">',
		"<title>"+title+"</title>",
		'<style>body{max-width:62rem;margin:3rem auto;padding:0 1.25rem;font:16px/1.55 system-ui,sans-serif;color:#16282d;background:#f5f8f7}h1,h2{line-height:1.2}table{border-collapse:collapse;width:100%;background:white}th,td{padding:.55rem .7rem;border:1px solid #c4d3d0;text-align:left}thead{background:#e4f1ed}section{margin-block:2rem}.scroll{overflow-x:auto}</style>',
		"<main><h1>"+title+"</h1>",
		"<p>Under New Management: A Matter of Process · Ghost comparison · Minute %d</p>" % report.minute
	]
	if not report.hypothesis.is_empty():
		parts.append("<p><strong>Prediction</strong> "+escape(report.hypothesis)+"</p>")
	var heading="Starting positions" if not report.trials.is_empty() else "Current positions"
	parts.append("<section><h2>"+heading+"</h2>"+comparison_table(report.plan,report.baseline)+"</section>")
	if not report.changes.is_empty():
		parts.append("<section><h2>Detected differences</h2><ul>")
		for change in report.changes: parts.append("<li>"+escape(change)+"</li>")
		parts.append("</ul></section>")
	if not report.trials.is_empty():
		parts.append("<section><h2>Paired stress trials</h2><p>Each pair receives the same enabled stresses. Matched pairs ran %d of the %d minutes asked for; a pair marked unmatched ran its branches for different times and is not ranked.</p>" % [report.minutes,report.get("requested_minutes",report.minutes)])
		if report.get("staffing_stress",false):
			parts.append("<p>The first worker on each roster cannot accept a new assignment during the same interval. Existing assignments continue.</p>")
		if report.get("equipment_stress",false):
			parts.append("<p>The first Assembly station in each layout cannot take new assignments for the listed delay. Existing assignments continue. Layouts without Assembly have no station to block.</p>")
		if report.get("demand_stress",false):
			parts.append("<p>Both timelines receive the same rush orders at the start of each trial. They use the same product design as the baseline's most recent order.</p>")
		parts.append('<div class="scroll"><table><thead><tr><th scope="col">Case</th><th scope="col">Supplier / crew / Assembly delay</th><th scope="col">Rush orders</th><th scope="col">On time (plan measured / Ghost counterfactual)</th><th scope="col">Open (plan measured / Ghost counterfactual)</th><th scope="col">Cash difference (counterfactual)</th><th scope="col">Travel difference (counterfactual)</th></tr></thead><tbody>')
		for trial in report.trials:
			var plan: Dictionary=trial.plan
			var base: Dictionary=trial.baseline
			parts.append("<tr><th scope=\"row\">%s</th><td>%dm / %dm / %dm</td><td>%d</td><td>%d / %d</td><td>%d / %d</td><td>$%+d</td><td>%+d tiles</td></tr>" % [escape(trial.get("case_name","Trial"))+(" (unmatched: %dm / %dm)" % [trial.plan_minutes,trial.baseline_minutes] if trial.get("unmatched",false) else ""),trial.supplier_delay,trial.get("staffing_minutes",0),trial.get("outage_minutes",0),trial.get("rush_orders",0),plan.on_time,base.on_time,plan.open,base.open,plan.cash-base.cash,plan.travel-base.travel])
		parts.append("</tbody></table></div>")
		var ranges: Dictionary=report.sensitivity
		parts.append("<p>Across these %d cases, the plan changed on-time shipments by %+d to %+d and closing cash by $%+d to $%+d.</p>" % [report.trials.size(),ranges.on_time.min,ranges.on_time.max,ranges.cash.min,ranges.cash.max])
		var changes: Array=report.get("preference_changes",[])
		if not changes.is_empty():
			parts.append("<p>Preference changes across tested cases, ranking on-time deliveries first and closing cash second.</p><ul>")
			for line in changes: parts.append("<li>"+escape(line)+"</li>")
			parts.append("</ul>")
		parts.append("</section>")
	var told: Array=Experiment.verdict(report,func(sentence,values): return sentence % values,func(word): return word,func(amount): return "$%+d" % amount)
	if not told.is_empty():
		parts.append("<section><h2>"+("Planned failure" if report.has("teaches") else "A test of my own" if report.has("test") else "What broke" if not report.get("breaks",[]).is_empty() else "Earlier trial")+"</h2>")
		for line in told: parts.append("<p>"+escape(line)+"</p>")
		parts.append("</section>")
	parts.append(order_evidence(report))
	var workplace: Dictionary=report.get("workplace_inputs",{})
	if not workplace.is_empty():
		parts.append("<section><h2>Workplace assumptions</h2><p>Scenario: "+escape(workplace.get("name","Imported case"))+"</p>")
		if workplace.has("process_minutes"):
			var rates: Array=workplace.process_minutes
			parts.append("<p>Base minutes: Cutting %d, Assembly %d, Inspection %d. Setup complexity adds time.</p>" % [rates[0],rates[1],rates[2]])
		parts.append("<p>Staffing and wages: "+("imported roster" if workplace.get("custom_roster",false) else "standard crew")+".</p>")
		if report.get("scaled_tile_cm",0)>0:
			parts.append("<p>Plan scale: %d cm per tile. Simulation routing uses the tile grid.</p>" % report.scaled_tile_cm)
		var routes: Array=report.get("authored_routes",[])
		if not routes.is_empty():
			parts.append("<h3>Authored order routes</h3><ul>")
			for route in routes:
				parts.append("<li>"+escape(route.order)+" — "+escape(route.operations)+"</li>")
			parts.append("</ul>")
		var sources: Dictionary=workplace.get("input_sources",{})
		if not sources.is_empty():
			parts.append("<ul>")
			for field in sources: parts.append("<li>"+escape(field.replace("_"," "))+" — "+escape(sources[field])+"</li>")
			parts.append("</ul><p>Source labels are supplied by the scenario author.</p>")
		parts.append("</section>")
	parts.append(evidence_section(report))
	if not report.get("decision","").is_empty() or not report.get("follow_up","").is_empty():
		parts.append("<section><h2>Decision and follow-up</h2>")
		if not report.get("decision","").is_empty(): parts.append("<p><strong>Decision</strong> "+escape(report.decision)+"</p>")
		if not report.get("follow_up","").is_empty(): parts.append("<p><strong>Follow-up</strong> "+escape(report.follow_up)+"</p>")
		parts.append("</section>")
	var delivery="Delivery is recorded after dispatch and travel. Payment follows separately." if report.plan.finance else "Inspection completion counts as delivery and payment."
	parts.append("<section><h2>How to read this report</h2><p>Counts refer to batches. Travel is measured in tiles. Cash differences are plan minus Ghost. First pass counts show batches that passed their first inspection divided by batches receiving a first inspection. "+delivery+"</p>")
	parts.append("<p>Plan figures are measured in the simulated run. Ghost figures and every plan-minus-Ghost difference are counterfactual: they show what the simulation produces under different decisions, not events that occurred. Engine version %s.</p>" % escape(report.get("engine_version","unknown")))
	if not report.trials.is_empty(): parts.append("<p>The delay cases are deterministic sensitivity checks.</p>")
	parts.append("</section></main></html>")
	return "\n".join(parts)

static func order_evidence(report: Dictionary) -> String:
	var parts: Array[String]=["<section><h2>Order outcomes</h2><p>Open a case to inspect differences in timing, queue wait, rework, or order state. Recent trace entries give context for the result.</p>"]
	if report.trials.is_empty():
		parts.append(order_case("Current comparison",report.get("order_changes",[])))
	else:
		for trial in report.trials:
			var title="%s · %dm supplier / %dm crew / %dm Assembly · %d rush orders" % [trial.get("case_name","Trial"),trial.supplier_delay,trial.get("staffing_minutes",0),trial.get("outage_minutes",0),trial.get("rush_orders",0)]
			parts.append(order_case(title,trial.get("order_changes",[])))
	parts.append("</section>")
	return "\n".join(parts)

static func order_case(title: String, changes: Array) -> String:
	var parts: Array[String]=["<details><summary>%s · %d changed orders</summary>" % [escape(title),changes.size()]]
	if changes.is_empty(): parts.append("<p>No differing outcomes were recorded.</p>")
	for order in changes:
		parts.append("<h3>Order %d · %s</h3>" % [order.id+1,escape(order.name)])
		parts.append("<dl>")
		for side in ["plan","baseline"]:
			var outcome: Dictionary=order[side]
			var timing: String=""
			if outcome.finished>=0: timing=" · finished %dm (due %dm)" % [outcome.finished,outcome.due]
			if outcome.paid_at>=0: timing+=" · paid %dm" % outcome.paid_at
			parts.append("<dt><strong>%s</strong></dt><dd>%s%s · %dm waiting%s<p>%s</p>" % [
				"Plan" if side=="plan" else "Ghost",escape(outcome.status),timing,outcome.wait,
				" · reworked" if outcome.reworked else "",escape(outcome.reason)])
			if not outcome.trace.is_empty():
				parts.append("<ul>")
				for event in outcome.trace: parts.append("<li>"+escape(event)+"</li>")
				parts.append("</ul>")
			parts.append("</dd>")
		parts.append("</dl>")
	parts.append("</details>")
	return "\n".join(parts)

static func comparison_table(plan: Dictionary, baseline: Dictionary) -> String:
	var table='<table><thead><tr><th scope="col">Metric</th><th scope="col">Plan (measured)</th><th scope="col">Ghost (counterfactual)</th></tr></thead><tbody>' \
		+"<tr><th scope=\"row\">On-time shipments</th><td>%d</td><td>%d</td></tr>" % [plan.on_time,baseline.on_time] \
		+"<tr><th scope=\"row\">Open orders</th><td>%d</td><td>%d</td></tr>" % [plan.open,baseline.open] \
		+"<tr><th scope=\"row\">Cash</th><td>$%d</td><td>$%d</td></tr>" % [plan.cash,baseline.cash] \
		+"<tr><th scope=\"row\">Worker travel</th><td>%d tiles</td><td>%d tiles</td></tr>" % [plan.travel,baseline.travel] \
		+"<tr><th scope=\"row\">First pass</th><td>%d / %d</td><td>%d / %d</td></tr>" % [
			plan.quality.first_passes,plan.quality.first_checks,baseline.quality.first_passes,baseline.quality.first_checks]
	if plan.has("receivables") and baseline.has("receivables"):
		table+="<tr><th scope=\"row\">Receivables</th><td>$%d</td><td>$%d</td></tr>" % [plan.receivables,baseline.receivables]
	return table+"</tbody></table>"

static func write(path: String, report: Dictionary) -> bool:
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_string(html(report))
	file.flush()
	var success=file.get_error()==OK
	file.close()
	return success

static func write_csv(path: String, report: Dictionary) -> bool:
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_csv_line(PackedStringArray(["Snapshot","Supplier delay (min)","Timeline","On-time orders","Open orders",
		"Cash","Travel (tiles)","First inspections","First-pass inspections","Receivables","Rush orders","Case","Crew delay (min)","Assembly delay (min)"]))
	for timeline in ["plan","baseline"]:
		write_metrics(file,"Starting state","",timeline,report[timeline])
	for trial in report.trials:
		for timeline in ["plan","baseline"]:
			write_metrics(file,"Trial",str(trial.supplier_delay),timeline,trial[timeline],trial)
	file.flush()
	var success=file.get_error()==OK
	file.close()
	return success

static func write_metrics(file: FileAccess, snapshot: String, delay: String, timeline: String, metrics: Dictionary, trial: Dictionary={}) -> void:
	file.store_csv_line(PackedStringArray([snapshot,delay,timeline,str(metrics.on_time),str(metrics.open),
		str(metrics.cash),str(metrics.travel),str(metrics.quality.first_checks),str(metrics.quality.first_passes),
		str(metrics.get("receivables","")),str(trial.get("rush_orders","")),Observations.safe(str(trial.get("case_name",""))),
		str(trial.get("staffing_minutes","")),str(trial.get("outage_minutes",""))]))

static func archive(report: Dictionary) -> String:
	var folder=ProjectSettings.globalize_path(ARCHIVE)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return ""
	var safe_name: String=report.title.validate_filename().strip_edges()
	if safe_name.is_empty(): safe_name="Experiment"
	var stamp=Time.get_datetime_string_from_system().replace(":","-")
	var stem="%s %s" % [stamp,safe_name.left(60)]
	var path=ARCHIVE.path_join(stem+".html")
	var suffix=2
	while FileAccess.file_exists(path):
		path=ARCHIVE.path_join("%s (%d).html" % [stem,suffix])
		suffix+=1
	return path if write(path,report) else ""

# ---------------------------------------------------------------- Ghost evidence

## Inputs that differ, inputs held fixed, the horizon, and each input labelled observed, estimated or assumed
## (PX-062, AUD-07, HF-31). experiment_report.gd:evidence_section
static func evidence_section(report: Dictionary) -> String:
	var evidence: Dictionary=report.get("evidence",{})
	if evidence.is_empty(): return ""
	var parts: Array[String]=["<section><h2>Inputs, horizon and provenance</h2>"]
	parts.append("<p><strong>Horizon</strong> %s: minute %d to %d (%d min).</p>" % [escape(evidence.horizon.kind),int(evidence.horizon.start),int(evidence.horizon.end),int(evidence.horizon.minutes)])
	parts.append("<p><strong>Calibration</strong> "+escape(evidence.calibration)+"</p>")
	parts.append("<p><strong>Differs between plan and Ghost</strong> "+escape(", ".join(evidence.differing) if not evidence.differing.is_empty() else "nothing")+"</p>")
	parts.append("<p><strong>Held fixed</strong> "+escape(", ".join(evidence.held_fixed))+"</p>")
	parts.append("<table><thead><tr><th scope=\"col\">Input</th><th scope=\"col\">Source</th><th scope=\"col\">Run</th></tr></thead><tbody>")
	for row in evidence.provenance:
		parts.append("<tr><th scope=\"row\">%s</th><td>%s</td><td>%s</td></tr>" % [escape(row.input),escape(row.source),"held fixed" if row.held_fixed else "differs"])
	parts.append("</tbody></table>")
	var events: Array=report.get("authored_events",[])
	if not events.is_empty():
		parts.append("<h3>Authored events replayed on both branches</h3><ul>")
		for event in events: parts.append("<li>"+escape("minute %d · %s · plan: %s · Ghost: %s" % [int(event.minute),event.kind,event.plan,event.ghost])+"</li>")
		parts.append("</ul>")
	parts.append("</section>")
	return "\n".join(parts)

## The scenario's authored timeline (supply delays, rush orders) and the matching event each branch logged,
## so a report shows the same incidents replayed in plan and Ghost (AUD-07). experiment_report.gd:authored_replay
static func authored_replay(plan, baseline) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	for event in plan.s.get("timeline",[]):
		var prefix: String="Supplier delay" if event.kind=="supply_delay" else "Rush order received"
		var found=func(model) -> String:
			for entry in model.s.get("event_history",[]):
				if int(entry.minute)==int(event.minute) and str(entry.text).begins_with(prefix): return str(entry.text)
			return "pending" if int(event.minute)>int(model.s.minute) else "not replayed"
		rows.append({"minute":int(event.minute),"kind":str(event.kind),"plan":found.call(plan),"ghost":found.call(baseline)})
	return rows


static func event_kind(text: String) -> String:
	var lower: String=text.to_lower()
	for word in ["supplier delay","short","starved","waiting for material"]:
		if lower.contains(word): return "shortage"
	for word in ["shipped","delivered","delivery"]:
		if lower.contains(word): return "delivery"
	for word in ["outage","broke","fault","offline","breakdown","stopped","repair","failed"]:
		if lower.contains(word): return "outage"
	for word in ["picked up","hand","carried","dropped","moved the batch"]:
		if lower.contains(word): return "handoff"
	for word in ["out of stock","no stock","awaiting material"]:
		if lower.contains(word): return "shortage"
	return "other"

## A linked event timeline for one branch: every logged event with its kind, order, resource (the named
## worker or station) and floor cell, so a result row can jump to the matching order, resource and place.
## experiment_report.gd:event_timeline
static func event_timeline(model) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	var order_number=RegEx.create_from_string("^Order (\\d+) ")
	for entry in model.s.get("event_history",[]):
		var text: String=str(entry.text)
		var order: int=int(entry.get("order",-1))
		var numbered: RegExMatch=order_number.search(text)
		if order<0 and numbered!=null: order=int(numbered.get_string(1))-1
		if order>=model.s.jobs.size(): order=-1
		var row: Dictionary={"minute":int(entry.minute),"text":text,"kind":event_kind(text),"order":order,
			"order_name":str(model.s.jobs[order].name) if order>=0 else "","resource":"","worker":-1,"station":-1,"cell":[]}
		for index in model.s.workers.size():
			if text.begins_with(str(model.s.workers[index].name)+" "):
				row.resource=str(model.s.workers[index].name)
				row.worker=index
				row.cell=model.s.workers[index].cell.duplicate()
		for index in model.s.stations.size():
			if row.station>=0: break
			var station: Dictionary=model.s.stations[index]
			var name: String=model.station_name(station)
			if text.contains(name) or text.contains(model.TYPES[station.kind]):
				row.station=index
				if row.resource.is_empty(): row.resource=name
				if row.cell.is_empty() or row.kind!="handoff": row.cell=station.cell.duplicate()
		if row.order<0 and row.kind in ["shortage","outage"]: link_disruption(model,row)
		if row.cell.is_empty() and row.kind=="delivery" and model.s.get("site",{}).has("dispatch"): row.cell=model.s.site.dispatch.duplicate()
		if row.cell.is_empty() and order>=0: row.cell=model.s.jobs[order].cell.duplicate()
		# Prefer the resource and floor location recorded when the event occurred.
		if entry.has("resource"):
			row.resource=entry.resource
			row.cell=entry.cell.duplicate()
		rows.append(row)
	return rows

## PX-063: a shortage or outage row with no order in its text links to the order it holds
## up and the resource that caused it. A shortage names a material: the order is the earliest-due
## open order that uses it, the resource is the receiving dock (or the supplier when the text names
## one) and the cell is receiving. An outage names a machine: the order is the job blocked on it,
## being worked there, or the earliest-due open job waiting for that stage.
static func link_disruption(model, row: Dictionary) -> void:
	var text: String=str(row.text)
	if row.kind=="shortage":
		var material: int=-1
		for kind in model.MATERIALS.size():
			if text.contains(model.MATERIALS[kind]): material=kind
		if material<0: return
		var best: int=-1
		for job in model.s.jobs:
			if job.status in ["Delivered","Consumed","In transit","Ready to dispatch"] or job.has("component_for"): continue
			var bill: Array=model.order_bill(job)
			if material>=bill.size() or bill[material]<=0: continue
			if best<0 or int(job.due)<int(model.s.jobs[best].due): best=int(job.id)
		if best>=0:
			row.order=best
			row.order_name=str(model.s.jobs[best].name)
		if row.resource.is_empty():
			row.resource="Receiving dock · "+model.MATERIALS[material]
			for supplier in model.SUPPLIERS:
				if text.contains(str(supplier.name)): row.resource=str(supplier.name)+" · "+model.MATERIALS[material]
		var dock: Vector2i=model.receiving_cell()
		row.cell=[dock.x,dock.y]
		row.material=material
	elif row.kind=="outage" and row.station>=0:
		var station: Dictionary=model.s.stations[row.station]
		var order: int=int(station.get("blocked_job",-1))
		if order<0 and int(station.get("busy",-1))>=0: order=int(model.s.workers[int(station.busy)].get("job",-1))
		if order<0:
			for job in model.s.jobs:
				if job.status!="Waiting" or int(job.get("stage",-1))!=int(station.kind): continue
				if order<0 or int(job.due)<int(model.s.jobs[order].due): order=int(job.id)
		# Nothing queued there yet: the outage holds up the earliest-due open order that still needs this machine.
		if order<0:
			for job in model.s.jobs:
				if model.OrderStatus.is_finished(job) or job.has("component_for") or int(job.get("stage",0))>int(station.kind): continue
				if order<0 or int(job.due)<int(model.s.jobs[order].due): order=int(job.id)
		if order>=0 and order<model.s.jobs.size():
			row.order=order
			row.order_name=str(model.s.jobs[order].name)

static func filter_timeline(rows: Array, kinds: Array) -> Array:
	if kinds.is_empty(): return rows.duplicate()
	return rows.filter(func(row): return row.kind in kinds)
