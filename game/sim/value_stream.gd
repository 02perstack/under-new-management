extends RefCounted
## Value stream map (#237): a current-state map and a future-state comparison built only from FlowMetrics.timed_flow output.
## Processing share is not called customer value without activity evidence; open batches and unexplained time stay visible.

## window: minutes the batches were observed over (defaults to the horizon).
static func current_state(flow: Dictionary, window: int=-1) -> Dictionary:
	if flow.has("error"): return {"error":flow.error}
	var t: Dictionary=flow.totals
	var n: int=flow.batches.size()
	if n==0 or t.elapsed<=0: return {"error":"No batch has started before the horizon; there is nothing to map."}
	if window<0: window=int(flow.horizon)
	var lead: float=float(t.elapsed)/n
	return {"batches":n,"open":flow.open_count,"elapsed":t.elapsed,"processing":t.processing,"queue":t.queue,"handling":t.handling,"other":t.other,
		"mean_lead":lead,"process_ratio":float(t.processing)/t.elapsed,"window":window,
		# Little's law, L = lambda x W: arrival rate (batches per minute) times mean lead time.
		"average_wip":float(n)/window*lead if window>0 else 0.0,"reconciled":flow.reconciled}

## Remove `removed` minutes of queue (a target to be tested with a comparable run, not a result).
static func future_state(current: Dictionary, removed: int) -> Dictionary:
	if current.has("error"): return current
	if removed<0 or removed>int(current.queue): return {"error":"A future state can remove only queue time that was observed."}
	var elapsed: int=int(current.elapsed)-removed
	return {"elapsed":elapsed,"queue":int(current.queue)-removed,"process_ratio":float(current.processing)/elapsed,
		"reduction":float(removed)/current.elapsed,"mean_lead":float(elapsed)/current.batches}

static func describe(current: Dictionary, future: Dictionary) -> String:
	var lines: Array[String]=["VALUE STREAM MAP · current state from timed flow"]
	if current.has("error"): return "\n".join(lines+[current.error])
	lines.append("%d batches (%d still open): elapsed %d = processing %d + queue %d + handling %d + other %d min%s." % [current.batches,current.open,current.elapsed,current.processing,current.queue,current.handling,current.other,"" if current.reconciled else " (DOES NOT RECONCILE)"])
	lines.append("Mean lead time %.1f min · processing ÷ lead time %.1f%% (value-added only where activity evidence says so) · average WIP %.2f by Little's law over %d min." % [current.mean_lead,current.process_ratio*100.0,current.average_wip,current.window])
	if future.has("error"): lines.append("Future state: "+future.error)
	else: lines.append("Future state if half the observed queue time is removed (a target to test, not a result): elapsed %d min, lead time %.1f, processing share %.1f%%, %.1f%% shorter." % [future.elapsed,future.mean_lead,future.process_ratio*100.0,future.reduction*100.0])
	lines.append("Process time, queue and handling are measured per batch; parallel routes are never added as serial lead time.")
	return "\n".join(lines)
