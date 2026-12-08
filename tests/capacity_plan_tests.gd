extends SceneTree
## ACC-321: monthly capacity plan; fixtures computed independently in Python
## (Kingman: rho/(1-rho)*(ca^2+cs^2)/2*tau).

const Model=preload("res://game/sim/simulation.gd")
const Capacity=preload("res://game/sim/capacity_plan.gd")
var failures: Array[String]=[]
var checks: int=0

func check(ok: bool, what: String) -> void:
	checks+=1
	if not ok: failures.append(what)

func _initialize() -> void:
	var out: Dictionary=Capacity.plan({0:4200,1:5000,2:2400},{0:4800,1:4800,2:4800},{0:70,2:40})
	var rows: Array=out.rows
	check(is_equal_approx(rows[0].utilisation,0.875) and rows[0].state=="near" and is_equal_approx(rows[0].wait,420.0),"near saturation wait 420")
	check(rows[1].state=="over" and rows[1].shortfall==200 and rows[1].wait==-1.0,"over capacity shortfall 200")
	check(rows[2].state=="ok" and is_equal_approx(rows[2].wait,60.0),"half utilisation wait 60")
	check(out.warnings.size()==2 and out.warnings[0].kind==0 and out.warnings[1].kind==1,"two warnings")
	check(is_equal_approx(Capacity.plan({2:2400},{2:4800},{2:40},1.0,0.5).rows[0].wait,37.5),"lower service variability gives 37.5")
	check(Capacity.plan({0:10},{}).rows[0].state=="over" and Capacity.plan({},{0:10}).rows[0].state=="ok","no hours at all is over capacity; no demand is fine")
	var model=Model.new()
	model.start_business(1)
	var snap: String=JSON.stringify(model.s)
	var live: Dictionary=Capacity.from_model(model,7)
	check(live.rows.size()>0 and JSON.stringify(model.s)==snap,"model adapter reads without writing")
	var week: int=0
	for row in live.rows: week+=row.available
	for worker in model.s.workers: worker.personal_leave=[[0,7*model.MINUTES_PER_DAY]]
	var less: int=0
	for row in Capacity.from_model(model,7).rows: less+=row.available
	check(less<week,"approved leave removes available hours")
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("screens")

func screens() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	game.set_process(false)
	game.running=false
	game.people_surface.show_skills()
	check(game.report_text.text.begins_with("SKILLS MATRIX") and game.report_text.text.contains("qualified"),"skills screen shows")
	game.people_surface.show_capacity()
	check(game.report_text.text.begins_with("MONTHLY CAPACITY") and game.report_text.text.contains("Approximation"),"capacity screen shows")
	# #120: owner fixture. Month 1: stock 20, capacity 70, forecast 100, actual 110. Month 2: capacity 100, forecast 90, actual 80.
	var m1: Dictionary=Capacity.settle(20,70,110,0)
	var m2: Dictionary=Capacity.settle(m1.stock_out,100,80,m1.backlog_out)
	check(m1.fulfilled==90 and m1.backlog_out==20 and m2.fulfilled==100 and m2.backlog_out==0 and m2.stock_out==0,"backlog carries without counting as new demand")
	var measured: Dictionary=Capacity.errors([{"forecast":100,"actual":110},{"forecast":90,"actual":80}])
	check(measured.errors==[10,-10] and measured.mae==10.0 and measured.bias==0.0 and not measured.biased,"errors +10 and -10, MAE 10, bias 0")
	check(Capacity.forecast([100,110])==104 and Capacity.forecast([],77)==77,"exponential smoothing 0.4*110+0.6*100")
	check(Capacity.errors([{"forecast":10,"actual":20},{"forecast":10,"actual":20},{"forecast":10,"actual":20},{"forecast":10,"actual":20},{"forecast":10,"actual":20}]).biased,"one-sided error trips the tracking signal")
	var plan_model=Model.new()
	plan_model.start_business(1)
	check(Capacity.close(plan_model,5).begins_with("Commit"),"cannot close before committing")
	var base: int=0
	for row in Capacity.from_model(plan_model).rows: base+=row.required
	check(Capacity.commit(plan_model,12).contains("forecast 12") and Capacity.commit(plan_model).begins_with("Close"),"commit freezes one open month")
	var frozen: int=int(Capacity.months(plan_model)[0].forecast)
	var cap_units: int=int(Capacity.months(plan_model)[0].capacity)
	Capacity.close(plan_model,cap_units+7)
	var closed: Dictionary=Capacity.months(plan_model)[0]
	check(closed.forecast==frozen and closed.backlog_out==7 and Capacity.backlog(plan_model)==7 and Capacity.close(plan_model,1).begins_with("Commit"),"frozen forecast, backlog 7 recorded once")
	var loaded: int=0
	for row in Capacity.from_model(plan_model).rows: loaded+=row.required
	check(loaded>base,"carried backlog adds required hours next month")
	Capacity.commit(plan_model)
	var second: Dictionary=Capacity.months(plan_model)[1]
	check(second.backlog_in==7 and second.safety==ceili(1.25*absf(cap_units+7-frozen)) and Capacity.valid_state(plan_model.s),"next month plans backlog and error-based safety cover")
	plan_model.s[Capacity.KEY].months[0].forecast=-1
	check(not Capacity.valid_state(plan_model.s),"corrupt record rejected")
	print("Capacity plan: %d checks, %d failures." % [checks,failures.size()])
	for failure in failures: print("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)
