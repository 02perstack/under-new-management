extends SceneTree

const Flow=preload("res://game/sim/flow_metrics.gd")
const Model=preload("res://game/sim/simulation.gd")

func _initialize() -> void:
	timed_open_wip()
	wip_history()
	published_littles_law()
	task_adapter()
	var model=Model.new()
	model.start_business(1)
	model.s.business.shift_start=220
	model.s.minute=220
	var unopened=Flow.capture(model)
	assert(unopened.elapsed==0 and unopened.deliveries_per_hour==null and unopened.average_wip==null)
	assert(Flow.valid_observation(model.s,220),"Older saves can omit observation history.")
	var orders: Array=model.s.jobs
	orders[0].merge({"status":"Delivered","started":210,"finished":220,"wait":6},true)
	orders[1].merge({"status":"Waiting","started":216,"wait":8},true)
	orders[2].merge({"status":"Blocked output","started":221,"wait":1},true)
	orders[3].merge({"status":"Assigned","started":221},true)
	orders[4].merge({"status":"In transit","started":202},true)
	model.s.minute=221
	Flow.observe(model)
	Flow.observe(model)
	orders[1].merge({"status":"Delivered","finished":222},true)
	orders[2].merge({"status":"Delivered","finished":222},true)
	model.s.minute=222
	Flow.observe(model)
	var report=Flow.capture(model)
	assert(report.sample_count==2 and report.sample_from==221 and report.sample_to==222)
	assert(is_equal_approx(report.average_wip,2.0) and is_equal_approx(report.average_queue,0.5))
	assert(is_equal_approx(report.average_blocked,0.5) and report.current.in_transit==1)
	assert(report.deliveries==2 and report.released_before_shift==1 and report.released_this_shift==1)
	assert(is_equal_approx(report.deliveries_per_hour,60.0) and is_equal_approx(report.release_to_delivery_mean,3.5))
	assert(is_equal_approx(report.queue_wait_mean,4.5))
	assert(Flow.describe(model).contains("across all shifts") and Flow.describe(model).contains("2 of 2 minutes"))
	assert(Flow.valid_observation(model.s,220))

	var ghost=model.copy_model()
	ghost.s.minute=223
	Flow.observe(ghost)
	assert(Flow.capture(ghost).sample_count==3 and Flow.capture(model).sample_count==2)
	ghost.s.flow_observation.blocked_total=99
	assert(not Flow.valid_observation(ghost.s,220))

	model.s.business.shift_start=222
	assert(Flow.capture(model).sample_count==0 and Flow.capture(model).deliveries==0)
	assert(Flow.valid_observation(model.s,222))
	model.s.minute=225
	Flow.observe(model)
	assert(Flow.capture(model).sample_count==1 and Flow.capture(model).elapsed==3)
	assert(Flow.describe(model).contains("Sampled 1 of 3 minutes"))
	assert(Flow.valid_observation(model.s,222))
	print("PASS: shift-window flow counts, carry-in deliveries, sample coverage, reset and Ghost isolation.")
	quit()

## Published: J.D.C. Little and S.C. Graves, "Little's Law", ch. 5 of Building Intuition (Springer, 2008), doughnut
## shop: an average queue of 10 customers and 3 min in and out give 200 customers an hour (L = lambda x W). Here the
## arrivals are 4, 3, 3 a minute, each staying 3 minutes, all waiting, measured over one hour.
func published_littles_law() -> void:
	var model=Model.new()
	model.start_business(1)
	var start: int=220
	model.s.business.shift_start=start
	var template: Dictionary=model.s.jobs[0]
	var arrivals: Array=[]
	for at in range(start-2,start+61):
		for n in (4 if posmod(at-start+2,3)==0 else 3):
			var order: Dictionary=template.duplicate(true)
			order.merge({"status":"Backlog","started":at,"finished":-1,"wait":3},true)
			arrivals.append(order)
	model.s.jobs=arrivals
	for minute in range(start+1,start+61):
		model.s.minute=minute
		for order in arrivals:
			if order.started+3<=minute: order.merge({"status":"Delivered","finished":order.started+3},true)
			elif order.started<=minute: order.status="Waiting"
		Flow.observe(model)
	var before: String=var_to_str(model.s)
	var flow: Dictionary=Flow.capture(model)
	assert(is_equal_approx(flow.deliveries_per_hour,200.0),"throughput: "+str(flow.deliveries_per_hour))
	assert(is_equal_approx(flow.release_to_delivery_mean,3.0),"lead time: "+str(flow.release_to_delivery_mean))
	assert(is_equal_approx(flow.average_wip,10.0),"WIP: "+str(flow.average_wip))
	assert(is_equal_approx(flow.average_queue,10.0) and is_equal_approx(flow.queue_wait_mean,3.0),"queue: "+str(flow.average_queue))
	Flow.describe(model)
	Flow.wip_series(model,model.s.minute)
	Flow.floor_counts(model)
	assert(var_to_str(model.s)==before,"reading the measures leaves the simulation state unchanged")

## A reserved task queues until it starts; only credited minutes of a timed task count as processing.
func task_adapter() -> void:
	var task: Dictionary={"id":0,"reserved_at":0,"actual_start":5,"actual_finish":15,"pauses":[],"worked_minutes":6}
	var waiting: Dictionary={"id":1,"reserved_at":11,"actual_start":-1,"actual_finish":-1,"pauses":[],"worked_minutes":0}
	var tasks: Array=[task,waiting]
	var before: String=var_to_str(tasks)
	var rows: Dictionary={}
	for row in Flow.timed_flow(Flow.batches_from_tasks(tasks),15).batches: rows[row.id]=row
	assert(rows["task 1"]=={"id":"task 1","open":false,"elapsed":15,"processing":6,"queue":5,"handling":0,"other":4},str(rows))
	assert(rows["task 2"].open and rows["task 2"].queue==4 and rows["task 2"].processing==0,"an unstarted reservation is open queue time: "+str(rows))
	assert(var_to_str(tasks)==before)
	# #986 worked example (MV08): two batches to minute 12, one still open. 16 batch-minutes over 12 minutes.
	var one: Dictionary={"id":"A","started":0,"finished":8,"intervals":[{"kind":"processing","from":0,"to":3},{"kind":"queue","from":3,"to":5},{"kind":"handling","from":5,"to":6},{"kind":"processing","from":6,"to":8}]}
	var two: Dictionary={"id":"B","started":4,"finished":-1,"intervals":[{"kind":"queue","from":4,"to":7},{"kind":"processing","from":7,"to":10},{"kind":"handling","from":10,"to":15}]}
	var pair: Dictionary=Flow.timed_flow([one,two,{"id":"C","started":12,"finished":-1,"intervals":[]}],12)
	assert(pair.totals=={"processing":8,"queue":5,"handling":3,"other":0,"elapsed":16} and pair.open_ids==["B"] and pair.finished_count==1,str(pair))
	assert(Flow.timed_flow([one,two,two],12).has("error"),"one batch listed twice is refused, not counted twice")
	assert(Flow.timed_flow([{"id":"Bad","started":8,"finished":3,"intervals":[]}],20).has("error"),"a batch finished before it started is refused, not counted as negative time")

## ACC-169 PX-067 (model only): processing, queue, handling and other time reconcile at the
## horizon for finished and open batches; open batches are counted and identified.
func timed_open_wip() -> void:
	var batches: Array=[
		{"id":"B1","started":0,"finished":50,"intervals":[{"kind":"queue","from":0,"to":10},{"kind":"handling","from":10,"to":15},{"kind":"processing","from":15,"to":45}]},
		{"id":"B2","started":20,"finished":-1,"intervals":[{"kind":"queue","from":20,"to":40},{"kind":"processing","from":40,"to":-1}]},
		{"id":"B3","started":30,"finished":90,"intervals":[{"kind":"handling","from":30,"to":34},{"kind":"queue","from":34,"to":-1}]},
		{"id":"Later","started":70,"finished":-1,"intervals":[]},
	]
	var flow: Dictionary=Flow.timed_flow(batches,60)
	assert(flow.open_count==2 and flow.open_ids==["B2","B3"] and flow.finished_count==1,"open batches are counted and identified: "+str(flow))
	var rows: Dictionary={}
	for row in flow.batches: rows[row.id]=row
	assert(rows.B1=={"id":"B1","open":false,"elapsed":50,"processing":30,"queue":10,"handling":5,"other":5},str(rows.B1))
	assert(rows.B2.elapsed==40 and rows.B2.queue==20 and rows.B2.processing==20 and rows.B2.other==0,"an open interval is clipped at the horizon: "+str(rows.B2))
	assert(rows.B3.open and rows.B3.elapsed==30 and rows.B3.handling==4 and rows.B3.queue==26,"work finishing after the horizon is still open: "+str(rows.B3))
	assert(not rows.has("Later") and flow.reconciled and flow.totals.elapsed==120 and flow.totals.processing+flow.totals.queue+flow.totals.handling+flow.totals.other==120)
	assert(flow.text=="Flow at minute 60: 2 open and 1 finished batches; processing 50, queue 56, handling 9, other 5 of 120 min.",flow.text)
	var later: Dictionary=Flow.timed_flow(batches,100)
	assert(later.open_ids==["B2","Later"] and later.finished_count==2 and later.reconciled)
	assert(Flow.timed_flow([{"id":"X","started":0,"finished":10,"intervals":[{"kind":"queue","from":0,"to":10},{"kind":"processing","from":0,"to":10}]}],20).has("error"),"overlapping time is rejected, not double counted")
	# WIM-VSM-REF-002: a partial overlap with slack left over must still be rejected.
	var vsm: Dictionary={"id":"B1","started":0,"finished":20,"intervals":[{"kind":"processing","from":0,"to":8},{"kind":"queue","from":6,"to":10},{"kind":"handling","from":12,"to":14}]}
	assert(Flow.timed_flow([vsm],20).has("error"),"partial overlap is rejected even when time is left over")
	vsm.intervals[1].from=8
	var vsm_row: Dictionary=Flow.timed_flow([vsm],20).batches[0]
	assert(vsm_row.processing==8 and vsm_row.queue==2 and vsm_row.handling==2 and vsm_row.other==8 and vsm_row.elapsed==20,"adjacent half-open intervals reconcile")
	var tasks: Array=[{"id":0,"actual_start":10,"actual_finish":-1,"pauses":[{"from":20,"to":25,"reason":"Die change"},{"from":30,"to":-1,"reason":"No operator"}]}]
	var from_tasks: Dictionary=Flow.timed_flow(Flow.batches_from_tasks(tasks),40)
	assert(from_tasks.open_ids==["task 1"] and from_tasks.batches[0].processing==15 and from_tasks.batches[0].queue==15 and from_tasks.reconciled,"route-model tasks feed the measure: "+str(from_tasks.batches))

## #63: the recorded series equals what was on the floor, gaps stay gaps and older saves invent nothing.
func wip_history() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.minute=model.shift_start()
	var base: int=model.s.minute
	var wip: Array=[2,4,3,1]
	for step in wip.size():
		model.s.minute=base+step+1
		for index in model.s.jobs.size(): model.s.jobs[index].status="Waiting" if index<wip[step] else "Backlog"
		Flow.observe(model)
	var points: Array=Flow.wip_series(model,model.s.minute)
	assert(points==[[base+1,2],[base+2,4],[base+3,3],[base+4,1]],str(points))
	assert(is_equal_approx(Flow.capture(model).average_wip,2.5))
	assert(Flow.valid_observation(model.s,model.shift_start()))
	model.s.minute=base+7
	Flow.observe(model)
	assert(Flow.wip_series(model,model.s.minute).map(func(p): return p[0]-base)==[1,2,3,4,7],"unobserved minutes are gaps")
	assert(Flow.valid_observation(model.s,model.shift_start()))
	assert(model.s[Flow.STATE_KEY].series.size()==12,"only changes and the gap are stored: "+str(model.s[Flow.STATE_KEY].series))
	model.s[Flow.STATE_KEY].series.pop_back()
	assert(not Flow.valid_observation(model.s,model.shift_start()),"a series that disagrees with the sample is refused")
	var old: Dictionary=model.s[Flow.STATE_KEY]
	old.erase("series")
	assert(Flow.valid_observation(model.s,model.shift_start()) and Flow.wip_series(model,model.s.minute).is_empty(),"an older save has no history")
	model.s.minute=base+8
	Flow.observe(model)
	assert(Flow.wip_series(model,model.s.minute)==[[base+8,1]] and Flow.valid_observation(model.s,model.shift_start()))
