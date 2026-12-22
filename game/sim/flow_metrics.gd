extends RefCounted

const OrderStatus=preload("res://game/sim/order_status.gd")
const STATE_KEY="flow_observation"
## #63: end-of-minute WIP as flat [minute, wip, ...] change points, which keeps saves small; wip -1 starts a gap.
## Limit: keeps the latest 2000 changes; a longer run loses its start from the chart.
const SERIES_MAX=2000

static func floor_counts(model) -> Dictionary:
	var counts={"wip":0,"queued":0,"blocked":0,"dispatch":0,"in_transit":0}
	for order in model.live_jobs():
		if OrderStatus.is_wip(order): counts.wip+=1
		match order.status:
			"Waiting": counts.queued+=1
			"Blocked output": counts.blocked+=1
			"Ready to dispatch": counts.dispatch+=1
			"In transit": counts.in_transit+=1
	return counts

static func observe(model) -> void:
	var start: int=model.shift_start()
	var minute: int=model.s.minute
	if minute<=start: return
	var sample: Dictionary=model.s.get(STATE_KEY,{})
	if sample.get("shift_start",-1)!=start:
		sample={"shift_start":start,"first_minute":minute,"last_minute":start,
			"count":0,"wip_total":0,"queue_total":0,"blocked_total":0}
		model.s[STATE_KEY]=sample
	if minute<=sample.last_minute: return
	var counts=floor_counts(model)
	var series: Array=sample.get_or_add("series",[])
	if not series.is_empty() and minute>sample.last_minute+1 and series[-1]!=-1: series.append_array([sample.last_minute+1,-1])
	if series.is_empty() or series[-1]!=counts.wip: series.append_array([minute,counts.wip])
	while series.size()>SERIES_MAX*2:
		series.pop_front()
		series.pop_front()
	sample.last_minute=minute
	sample.count+=1
	sample.wip_total+=counts.wip
	sample.queue_total+=counts.queued
	sample.blocked_total+=counts.blocked

## The recorded WIP series of the current shift as [minute, wip] pairs; minutes nobody observed are left out.
static func wip_series(model, horizon: int) -> Array:
	var sample: Dictionary=model.s.get(STATE_KEY,{})
	var points: Array=[]
	if sample.get("shift_start",-1)!=model.shift_start(): return points
	var series: Array=sample.get("series",[])
	for index in range(0,series.size(),2):
		if int(series[index+1])<0: continue
		var until: int=int(series[index+2]) if index+2<series.size() else int(sample.last_minute)+1
		for minute in range(int(series[index]),mini(until,horizon+1)): points.append([minute,int(series[index+1])])
	return points

static func capture(model) -> Dictionary:
	var start: int=model.shift_start()
	var minute: int=model.s.minute
	var summary={"start":start,"minute":minute,"elapsed":maxi(0,minute-start),"current":floor_counts(model),
		"sample_count":0,"sample_from":null,"sample_to":null,
		"average_wip":null,"average_queue":null,"average_blocked":null,
		"deliveries":0,"released_this_shift":0,"released_before_shift":0,"release_unknown":0,
		"deliveries_per_hour":null,"release_to_delivery_mean":null,"lead_count":0,"queue_wait_mean":null,
		"open_customer_work":0,"released_open_customer_work":0,"oldest_open_minutes":0,"open_customer_wait_minutes":0,
		"open_component_work":0}
	var sample: Dictionary=model.s.get(STATE_KEY,{})
	if sample.get("shift_start",-1)==start and sample.get("count",0)>0:
		var n: int=sample.count
		summary.sample_count=n
		summary.sample_from=sample.first_minute
		summary.sample_to=sample.last_minute
		summary.average_wip=float(sample.wip_total)/n
		summary.average_queue=float(sample.queue_total)/n
		summary.average_blocked=float(sample.blocked_total)/n
	var lead_minutes: int=0
	var wait_minutes: int=0
	for order in model.s.jobs:
		if order.has("component_for"):
			if order.status!="Consumed": summary.open_component_work+=1
			continue
		if order.status!="Delivered":
			summary.open_customer_work+=1
			if order.started>=0:
				summary.released_open_customer_work+=1
				summary.oldest_open_minutes=maxi(summary.oldest_open_minutes,minute-order.started)
				summary.open_customer_wait_minutes+=order.wait
			continue
		if order.finished<=start or order.finished>minute: continue
		summary.deliveries+=1
		wait_minutes+=order.wait
		if order.started<0 or order.started>order.finished:
			summary.release_unknown+=1
			continue
		if order.started<=start: summary.released_before_shift+=1
		else: summary.released_this_shift+=1
		summary.lead_count+=1
		lead_minutes+=order.finished-order.started
	if summary.deliveries>0: summary.queue_wait_mean=float(wait_minutes)/summary.deliveries
	if summary.lead_count>0: summary.release_to_delivery_mean=float(lead_minutes)/summary.lead_count
	if summary.elapsed>0: summary.deliveries_per_hour=60.0*summary.deliveries/summary.elapsed
	return summary

static func describe(model) -> String:
	var flow=capture(model)
	var counts: Dictionary=flow.current
	var lines: Array[String]=[
		"FLOW · Minute %d to %d (%d simulated min)" % [flow.start,flow.minute,flow.elapsed],
		"Now: %d in production · %d queued · %d blocked at output · %d awaiting dispatch · %d in transit" %
			[counts.wip,counts.queued,counts.blocked,counts.dispatch,counts.in_transit],
		"%d deliveries (%d released this shift, %d carried in%s)" % [
			flow.deliveries,flow.released_this_shift,flow.released_before_shift,
			", %d release time unknown" % flow.release_unknown if flow.release_unknown>0 else ""],
	]
	if flow.deliveries_per_hour!=null:
		lines.append("Throughput: %.2f deliveries per simulated hour." % flow.deliveries_per_hour)
	if flow.lead_count>0:
		lines.append("Mean latest release to delivery: %.1f min (%d deliveries with release times)." %
			[flow.release_to_delivery_mean,flow.lead_count])
	if flow.queue_wait_mean!=null:
		lines.append("Delivered orders accumulated %.1f min on average waiting or blocked at output, across all shifts." % flow.queue_wait_mean)
	if flow.open_customer_work>0:
		lines.append("Open commitments: %d · %d already released · oldest released %dm · %d recorded queue/blocked minutes." % [
			flow.open_customer_work,flow.released_open_customer_work,flow.oldest_open_minutes,flow.open_customer_wait_minutes])
	if flow.open_component_work>0:
		lines.append("Open internal component work: %d." % flow.open_component_work)
	if flow.sample_count>0:
		lines.append("End-of-minute averages: %.1f in production, %.1f queued, %.1f blocked at output." %
			[flow.average_wip,flow.average_queue,flow.average_blocked])
		lines.append("Sampled %d of %d minutes (%d–%d). Production WIP includes waiting, assigned, belt transfers and blocked output." %
			[flow.sample_count,flow.elapsed,flow.sample_from,flow.sample_to])
	else:
		lines.append("No end-of-minute production samples recorded this shift.")
	return "\n".join(lines)

static func valid_observation(state: Dictionary, shift_start: int) -> bool:
	if not state.has(STATE_KEY): return true
	var sample=state[STATE_KEY]
	if not sample is Dictionary: return false
	for key in ["shift_start","first_minute","last_minute","count","wip_total","queue_total","blocked_total"]:
		if not sample.get(key) is int: return false
	if sample.has("series"): # saves from before #63 have none
		var series=sample.series
		if not series is Array or series.size()%2!=0 or series.size()>SERIES_MAX*2: return false
		var previous: int=sample.first_minute-1
		for index in range(0,series.size(),2):
			var at=series[index]
			var wip=series[index+1]
			if not at is int or not wip is int or at<=previous or at>sample.last_minute or wip< -1 or wip>state.jobs.size(): return false
			previous=at
	return sample.shift_start>=0 and sample.shift_start<=shift_start and sample.first_minute>sample.shift_start \
		and sample.last_minute>=sample.first_minute and sample.last_minute<=state.minute \
		and (sample.shift_start==shift_start or sample.last_minute<=shift_start) \
		and sample.count>0 and sample.count<=sample.last_minute-sample.first_minute+1 \
		and sample.wip_total>=0 and sample.wip_total<=sample.count*state.jobs.size() \
		and sample.queue_total>=0 and sample.blocked_total>=0 \
		and sample.queue_total+sample.blocked_total<=sample.wip_total

# ---------------------------------------------------------------- Timed flow with open WIP (PX-067, ACC-169)
## Batches: [{id, started, finished (-1 open), intervals [{kind, from, to (-1 open)}]}]
## with kind processing, queue or handling. Each batch's elapsed time at the horizon reconciles exactly:
## processing + queue + handling + other, where other is time no interval explains. Open batches
## (unfinished at the horizon) are counted and identified, not left out.
const TIMED_KINDS=["processing","queue","handling"]

static func timed_flow(batches: Array, horizon: int) -> Dictionary:
	var rows: Array=[]
	var totals: Dictionary={"processing":0,"queue":0,"handling":0,"other":0,"elapsed":0}
	var open_ids: Array=[]
	var done_count: int=0
	var seen: Dictionary={}
	for batch in batches:
		# Counted twice, one batch still adds up, so the totals alone would not show it.
		if seen.has(batch.id): return {"error":"Batch %s is listed twice." % str(batch.id)}
		seen[batch.id]=true
		var started: int=int(batch.started)
		if started<0 or started>=horizon: continue
		var finished: int=int(batch.get("finished",-1))
		if finished>=0 and finished<started: return {"error":"Batch %s finishes before it starts." % str(batch.id)}
		var open: bool=finished<0 or finished>horizon
		var end: int=horizon if open else finished
		var row: Dictionary={"id":batch.id,"open":open,"elapsed":end-started,"processing":0,"queue":0,"handling":0,"other":0}
		var spans: Array=[]
		for interval in batch.get("intervals",[]):
			if interval.kind not in TIMED_KINDS: continue
			var to: int=mini(int(interval.to) if int(interval.to)>=0 else end,end)
			var from: int=maxi(int(interval.from),started)
			if to<=from: continue
			row[interval.kind]+=to-from
			spans.append([from,to])
		# Half-open [from,to): any span starting before the previous one ends is overlap, even with time left over.
		spans.sort_custom(func(a,b): return a[0]<b[0])
		for i in range(1,spans.size()):
			if spans[i][0]<spans[i-1][1]: return {"error":"Batch %s has overlapping intervals." % str(batch.id)}
		# A timed task counts only the minutes it was credited with work; the rest of its running time is unexplained.
		# shortcut: the count is not dated, so at a past horizon it is an upper bound; record loss spans to tighten it.
		if batch.has("worked"): row.processing=mini(row.processing,int(batch.worked))
		row.other=row.elapsed-row.processing-row.queue-row.handling
		for key in totals: totals[key]+=row[key]
		if open: open_ids.append(batch.id)
		else: done_count+=1
		rows.append(row)
	var reconciled: bool=rows.all(func(row): return row.processing+row.queue+row.handling+row.other==row.elapsed)
	var text: String="Flow at minute %d: %d open and %d finished batches; processing %d, queue %d, handling %d, other %d of %d min." % [
		horizon,open_ids.size(),done_count,totals.processing,totals.queue,totals.handling,totals.other,totals.elapsed]
	return {"horizon":horizon,"batches":rows,"open_count":open_ids.size(),"open_ids":open_ids,"finished_count":done_count,"totals":totals,"reconciled":reconciled,"text":text}

## Timed batches from route_model tasks: running time is processing (at most `worked_minutes` when the task records
## them), pauses are queue time and a reserved task waits in queue from its reservation (`reserved_at`, when
## recorded) to its start, started or not.
static func batches_from_tasks(tasks: Array) -> Array:
	var rows: Array=[]
	for task in tasks:
		var actual: int=int(task.get("actual_start",-1))
		var start: int=int(task.get("reserved_at",actual))
		if start<0: continue
		var finish: int=int(task.get("actual_finish",-1))
		var intervals: Array=[{"kind":"queue","from":start,"to":actual}]
		var cursor: int=actual
		for pause in task.get("pauses",[]):
			intervals.append({"kind":"processing","from":cursor,"to":int(pause.from)})
			intervals.append({"kind":"queue","from":int(pause.from),"to":int(pause.to)})
			cursor=int(pause.to)
		if cursor>=0: intervals.append({"kind":"processing","from":cursor,"to":finish})
		var row: Dictionary={"id":"task %d" % (int(task.id)+1),"started":start,"finished":finish,"intervals":intervals}
		if task.has("worked_minutes"): row.worked=int(task.worked_minutes)
		rows.append(row)
	return rows
