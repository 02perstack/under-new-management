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
	print("Capacity plan: %d checks, %d failures." % [checks,failures.size()])
	for failure in failures: print("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)
