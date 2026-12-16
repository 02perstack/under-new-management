extends "res://tests/test_case.gd"
## #143 cohort aggregation and #144 proposed course rule.

const Cohort=preload("res://game/sim/cohort_view.gd")
const Curriculum=preload("res://game/sim/curriculum_catalogue.gd")

func rec(lid: String, attempts: Array) -> Dictionary:
	return {"version":1,"learner_id":lid,"display_name":lid,"attempts":attempts}

func att(id: String, case_name: String, score, finished: String="2026-12-01T09:00:00", status: String="completed") -> Dictionary:
	return {"attempt_id":id,"scenario":case_name,"status":status,"process_score":score,"rubric_version":1 if score!=null else null,"finished":finished}

const Model=preload("res://game/sim/simulation.gd")

## #66: ten orders due; A delivers eight, six on time; B delivers nine, seven on time.
func team(delivered: int, on_time: int, cap: int) -> String:
	var model=Model.new()
	model.start_business(1)
	model.s.minute=300
	var orders: Array=model.s.jobs
	while orders.size()<10:
		var extra: Dictionary=orders[0].duplicate(true)
		extra.id=orders.size()
		orders.append(extra)
	for index in orders.size():
		orders[index].due=200 if index<10 else 900
		if index<delivered: orders[index].merge({"status":"Delivered","started":10,"finished":150 if index<on_time else 250},true)
	model.s.completed=delivered
	model.s.late=delivered-on_time
	var ghost=Model.new()
	ghost.s=model.s.duplicate(true)
	model.s.cap=cap
	return Cohort.team_export(model,ghost)

func team_results() -> void:
	var a: Dictionary=Cohort.team_result(team(8,6,3))
	var b: Dictionary=Cohort.team_result(team(9,7,4))
	assert(not a.has("error") and not b.has("error"),str([a.get("error"),b.get("error")]))
	assert(a.due==10 and a.on_time==6 and a.delivered==8 and b.on_time==7 and b.delivered==9)
	assert(a.decisions.any(func(line): return line.begins_with("WIP cap")),str(a.decisions))
	a.team="Alpha"
	b.team="Bravo"
	assert(Cohort.team_problem([a],b)=="")
	var again: Dictionary=a.duplicate()
	again.team="Copy"
	assert(Cohort.team_problem([a],again).contains("already"))
	var other: Dictionary=b.duplicate()
	other.case="Another case"
	assert(Cohort.team_problem([a],other).contains("another case"))
	var plain: Array=Cohort.team_table([b,a],false)
	assert(plain[0].team=="Alpha" and plain[0].attainment==60.0 and plain[0].rank==0)
	var ranked: Array=Cohort.team_table([a,b],true)
	assert(ranked[0].team=="Bravo" and ranked[0].rank==1 and ranked[0].attainment==70.0 and ranked[1].rank==2)
	var tie: Dictionary=b.duplicate()
	tie.team="Charlie"
	assert(Cohort.team_table([tie,b],true).map(func(row): return [row.team,row.rank])==[["Bravo",1],["Charlie",1]])
	assert(Cohort.team_result("{oops").has("error") and Cohort.team_result("{}").has("error"))
	assert(Cohort.team_result('{"format_version":1,"record_type":"trial"}').error.contains("trial"))
	assert(Cohort.team_result('{"format_version":1,"record_type":"shift_snapshot","current":{},"baseline":{}}').has("error"))

func run() -> void:
	team_results()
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
	# #102: whichever attempt the view counts, the row also shows first, latest and best; unassessed is never a zero
	for p in Cohort.POLICIES: assert([picked[p].first,picked[p].latest,picked[p].best]==[40.0,60.0,90.0])
	var none=Cohort.cohort([rec("n",[att("n1","The fit check",null)])]).rows[0]
	assert([none.first,none.latest,none.best,none.score]==[null,null,null,null])
	assert(Cohort.cohort([multi],"mean").has("error"))
	var periods=Cohort.by_period(Cohort.cohort([multi],"latest"))
	assert(periods.has("2026-12") and periods["2026-12"].mean==60.0)
	# different rubric versions are not merged
	var v2=att("v2","The fit check",50.0); v2["rubric_version"]=2
	assert(Cohort.cohort([rec("v",[att("v1","The fit check",80.0),v2])]).rows.size()==2)
	# pass levels: one per track, each asking for the cases that track owns, named the way a real run records them
	var file_rule=Cohort.load_rule()
	assert(file_rule.status.contains("proposed"))
	var catalogue=Curriculum.load_catalogue()
	for level in catalogue.tracks:
		var owned: Array=catalogue.cases.filter(func(c): return c.primary_track==level).map(func(c): return Curriculum.case_name(c.scenario))
		assert(Cohort.level_rule(file_rule,level).mandatory_cases==owned,level+" "+str(owned))
		# #1016: the mark and floor come from game/data/pass_marks.json, not the rule file's single 75
		var marks: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Cohort.MARKS_FILE)).course_level.levels[level]
		assert(Cohort.level_rule(file_rule,level).min_score==marks.min_score and Cohort.level_rule(file_rule,level).case_floor==marks.case_floor)
	assert(Cohort.level_rule(file_rule,"mba").min_score==80 and Cohort.level_rule(file_rule,"frontline").min_score==75)
	# the rule itself: 6 of 8 (75) and every mandatory case completed and assessed
	var rule={"rubric_version":1,"min_score":75,"mandatory_cases":["The Rush Order","The fit check"]}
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
	# the case floor: a mean above the mark does not hide one case below the floor; equal to the floor is enough
	var floored={"rubric_version":1,"min_score":75,"case_floor":50,"mandatory_cases":["The Rush Order","The fit check"]}
	var lopsided=rec("o",[att("o1","The Rush Order",100.0),att("o2","The fit check",49.9)])
	assert(not Cohort.evaluate(lopsided,{"rubric_version":1,"min_score":74,"case_floor":50,"mandatory_cases":["The Rush Order","The fit check"]}).passes)
	assert(Cohort.evaluate(rec("e",[att("e1","The Rush Order",100.0),att("e2","The fit check",50.0)]),floored).passes)
	# both sides of the mark: 74.999 fails, 75 passes
	assert(not Cohort.evaluate(rec("b",[att("b1","The Rush Order",74.998),att("b2","The fit check",75.0)]),floored).passes)
	assert(Cohort.evaluate(rec("c",[att("c1","The Rush Order",75.0),att("c2","The fit check",75.0)]),floored).passes)
	# #102: a pass counts the best attempt, whichever the instructor's view shows; 82 then 60 still passes at 75
	var retried=rec("r",[att("r1","The Rush Order",82.0,"2026-12-01T09:00:00"),att("r2","The Rush Order",60.0,"2026-12-02T09:00:00"),att("r3","The fit check",80.0)])
	assert(Cohort.evaluate(retried,floored).passes and Cohort.evaluate(retried,floored).mean==81.0)
	assert(not Cohort.evaluate(retried,floored,"latest").passes)
	print("PASS: cohort view aggregates once, shows policy and applies the proposed pass levels")
	quit(0)
