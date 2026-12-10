extends SceneTree
## #113: the five plant measures per shift against a hand-calculated reference run, with unavailable instead of defaults.

const Trend=preload("res://game/sim/performance_trend.gd")
const Model=preload("res://game/sim/simulation.gd")

func _initialize() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.business.shift_start=220
	model.s.minute=220
	var empty: Dictionary=Trend.measure(model)
	assert(empty.oee==null and empty.throughput==null and empty.lead==null and empty.yield==null and empty.adherence==null,"No window, no figures.")
	# Reference: 100 minutes, N machines each worked 40 min (run 40N of planned 100N), rework 4N, 10 first checks with 9 passes.
	var n: int=model.s.stations.size()
	model.s.minute=320
	for machine in model.s.stations: machine.worked=40
	model.s.quality={"first_checks":10,"first_passes":9,"rework_minutes":4*n}
	for job in model.s.jobs: job.due=9999
	var plan=[[250,"Delivered",200,240],[260,"Delivered",230,255],[270,"Delivered",240,265],[280,"Waiting",-1,0]]
	for i in plan.size():
		model.s.jobs[i].merge({"due":plan[i][0],"status":plan[i][1],"started":plan[i][2],"finished":plan[i][3],"wait":0},true)
	model.s.completed=3
	var m: Dictionary=Trend.measure(model)
	assert(is_equal_approx(m.oee.availability,1.0) and is_equal_approx(m.oee.performance,1.0),"No downtime or slowing recorded.")
	assert(is_equal_approx(m.oee.quality,0.9) and is_equal_approx(m.oee.oee,0.9),"OEE 36N/40N.")
	assert(is_equal_approx(m.yield,0.9),"9 of 10 first checks.")
	assert(m.due==4 and m.met==3 and is_equal_approx(m.adherence,0.75),"3 of 4 promises kept, orders not parts.")
	assert(is_equal_approx(m.throughput,1.8),"3 deliveries in 100 min = 1.8/h.")
	assert(is_equal_approx(m.lead,30.0),"(40+25+25)/3 minutes.")
	assert(Trend.fmt(m,"throughput")=="1.8/h" and Trend.fmt(m,"oee")=="90%" and Trend.fmt(empty,"yield")=="n/a")
	Trend.record(model,1)
	assert(Trend.valid(model.s) and model.state_problem().is_empty(),model.state_problem())
	# Next shift is measured against the closed shift, not cumulatively.
	model.s.business.shift_start=320
	model.s.minute=380
	for machine in model.s.stations: machine.worked=70
	model.s.quality={"first_checks":10,"first_passes":9,"rework_minutes":4*n}
	var next: Dictionary=Trend.measure(model)
	assert(next.run==30*n and next.yield==null and next.due==0 and next.adherence==null and is_equal_approx(next.oee.quality,1.0))
	assert(Trend.trend(next,m,"oee")=="better" and Trend.trend(next,m,"lead")=="flat")
	chart()
	print("PASS: performance trend measures match the hand-calculated reference (ACC-700).")
	quit()

## One shift of first inspections through the call the floor makes, then the shift-end record.
func shift(model, number: int, checks: int, fails: int) -> void:
	for i in checks: model.record_inspection({},i<fails)
	Trend.record(model,number)

## ACC-1121 (#114): the chart stays quiet on a stable plant and signals on an injected shift.
func chart() -> void:
	var model=Model.new()
	model.start_business(1)
	shift(model,1,10,0)
	assert(not Trend.chart(model).valid,"Too few checks and no failure yet: no limits.")
	shift(model,2,10,2)
	assert(Trend.chart(model).valid and is_equal_approx(Trend.chart(model).center,0.1),"Baseline 2 of 20.")
	for number in range(3,17): shift(model,number,20,1+number%3)
	var stable: Dictionary=Trend.chart(model)
	assert(stable.points.size()==Trend.KEEP and stable.points.all(func(p): return p.signal=="none"),"Ordinary variation raises no signal.")
	assert(is_equal_approx(stable.center,0.1) and int(stable.base.shift)==2,"The baseline survives old shifts dropping out.")
	for i in 20: model.record_inspection({},i<10)
	var live: Dictionary=Trend.chart(model).points.back()
	assert(live.shift==0 and live.signal=="above","An injected change signals in the running shift, before it closes.")
	Trend.record(model,17)
	assert(Trend.chart(model).points.back().signal=="above" and Trend.valid(model.s) and model.state_problem().is_empty(),model.state_problem())
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(model.s))
	assert(Trend.chart(copy).points.back().signal=="above","The chart survives save and reload.")
