extends "res://tests/test_case.gd"
## #1292: two departmental measures previewed on equal capacity; only claims the run supports.
const Model=preload("res://game/sim/simulation.gd")
const Strategies=preload("res://game/sim/strategy_ledger.gd")

func text(claim: Array) -> String:
	return claim[0] % claim[1] if not claim[1].is_empty() else claim[0]

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	var cap: int=int(m.s.cap)
	var before: String=JSON.stringify(m.s)
	var result: Dictionary=Strategies.preview(m)
	check(result.rows.size()==2 and result.rows[0].id=="releases" and result.rows[1].id=="on_time","both measures run")
	check(JSON.stringify(m.s)==before,"the live floor is untouched")
	check(Strategies.preview(m).rows==result.rows,"the paired run repeats on the same demand")
	check(result.rows[0].due==result.rows[1].due,"both saw the same orders due")
	print(result.rows)
	var same: Array=[{"released":3,"wip":2.0,"on_time":1},{"released":3,"wip":2.0,"on_time":1}]
	check(Strategies.claims(same).size()==1 and text(Strategies.claims(same)[0]).contains("same"),"no difference is said as no difference")
	var hurt: Array=Strategies.claims([{"released":6,"wip":5.0,"on_time":1},{"released":4,"wip":3.0,"on_time":2}])
	check(hurt.size()==4 and text(hurt[3]).contains("hurts"),"more releases with less service is called out")
	var fine: Array=Strategies.claims([{"released":6,"wip":5.0,"on_time":2},{"released":4,"wip":3.0,"on_time":2}])
	check(fine.size()==2 and not fine.any(func(c): return text(c).contains("hurts") or text(c).contains("Promises")),"equal service is not claimed as harm")
	check(Strategies.adopt(m,"nothing")=="Choose a listed measure." and m.s.cap==cap,"unknown measure refused")
	Strategies.adopt(m,"releases")
	check(m.s.cap==8 and m.s.department_measure=="releases" and Model.valid_systems(m.s),"adoption sets the release limit and saves")
	m.s.department_measure="bogus"
	check(not Model.valid_systems(m.s),"a bad saved measure is rejected")
	if failures.is_empty(): print("PASS: department measure %d checks" % checks)
	quit(1 if not failures.is_empty() else 0)
