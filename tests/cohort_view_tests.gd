extends "res://tests/test_case.gd"
## #143 cohort aggregation and #144 proposed course rule.

const Cohort=preload("res://game/sim/cohort_view.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")

func rec(lid: String, attempts: Array) -> Dictionary:
	return {"version":1,"learner_id":lid,"display_name":lid,"attempts":attempts}

func att(id: String, case_name: String, score, finished: String="2026-12-01T09:00:00", status: String="completed") -> Dictionary:
	return {"attempt_id":id,"scenario":case_name,"status":status,"process_score":score,"rubric_version":1 if score!=null else null,"finished":finished}

func run() -> void:
	# fixture: 62.5 (5/8), 87.5 (7/8), unassessed -> mean 75, coverage 2 of 3
	var a=rec("a",[att("a1","The Rush Order",62.5)])
	var b=rec("b",[att("b1","The Rush Order",87.5)])
	var c=rec("c",[att("c1","The Rush Order",null)])
	var view=Cohort.cohort([a,b,c])
	var s=view.by_case["The Rush Order"]
	assert(s.mean==75.0 and s.assessed==2 and s.learners==3,"mean 75, coverage 2 of 3")
	# individual scores match the cohort rows exactly; the unassessed row is null, not zero
	for row in view.rows: assert(row.score==({"a":62.5,"b":87.5,"c":null})[row.learner_id])
	# a duplicate import changes neither value
	var dup=Cohort.cohort([a,b,c,a,b.duplicate(true)])
	assert(dup.by_case["The Rush Order"].mean==75.0 and dup.rows.size()==3 and dup.rows[0].attempts==1)
	# repeated attempts stay identifiable; policy decides which counts
	var multi=rec("m",[att("m1","The fit check",40.0,"2026-11-01T09:00:00"),att("m2","The fit check",90.0,"2026-12-02T09:00:00"),att("m3","The fit check",60.0,"2026-12-03T09:00:00"),att("m4","The fit check",null,"2026-12-04T09:00:00")])
	var picked:={}
	for p in Cohort.POLICIES: picked[p]=Cohort.cohort([multi],p).rows[0]
	assert(picked.latest.score==60.0 and picked.best.score==90.0 and picked.first.score==40.0)
	assert(picked.latest.attempt_ids==["m1","m2","m3","m4"] and picked.latest.attempts==4)
	assert(Cohort.cohort([multi],"mean").has("error"))
	var periods=Cohort.by_period(Cohort.cohort([multi],"latest"))
	assert(periods.has("2026-12") and periods["2026-12"].mean==60.0)
	# different rubric versions are not merged
	var v2=att("v2","The fit check",50.0); v2["rubric_version"]=2
	assert(Cohort.cohort([rec("v",[att("v1","The fit check",80.0),v2])]).rows.size()==2)
	# course rule: 6 of 8 (75) and every mandatory case completed and assessed
	var rule=Cohort.load_rule()
	assert(rule.min_score==75 and rule.mandatory_cases.size()==2 and rule.status.contains("proposed"))
	# the rule must name cases the way a real run records them: the scenario's own name
	for file in ["rush-order.json","fit-check.json"]:
		assert(ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/"+file)).model.s.workplace.name in rule.mandatory_cases)
	var good=rec("g",[att("g1","The Rush Order",75.0),att("g2","The fit check",87.5)])
	assert(Cohort.evaluate(good,rule).passes)
	var missing_case=rec("x",[att("x1","The Rush Order",87.5)]) # 7 of 8 but fit-check never done
	var r=Cohort.evaluate(missing_case,rule)
	assert(not r.passes and r.missing==["The fit check"])
	var unassessed=rec("u",[att("u1","The Rush Order",100.0),att("u2","The fit check",null)])
	assert(not Cohort.evaluate(unassessed,rule).passes)
	var abandoned=rec("z",[att("z1","The Rush Order",100.0),att("z2","The fit check",100.0,"2026-12-01T09:00:00","abandoned")])
	assert(not Cohort.evaluate(abandoned,rule).passes)
	var low=rec("l",[att("l1","The Rush Order",50.0),att("l2","The fit check",87.5)])
	assert(not Cohort.evaluate(low,rule).passes and Cohort.evaluate(low,rule).mean==68.75)
	print("PASS: cohort view aggregates once, shows policy and applies the proposed course rule")
	quit(0)
