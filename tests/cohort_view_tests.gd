extends "res://tests/test_case.gd"
## #143 cohort aggregation and #144 proposed course rule.

const Cohort=preload("res://game/sim/cohort_view.gd")
const Rubric=preload("res://game/sim/run_rubric.gd")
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

## Ten learners for each record, all with the same results, because a smaller group is never shown.
func tens(records: Array) -> Array:
	var out: Array=[]
	for i in 10: out.append_array(records.map(func(r): return r.merged({"learner_id":"%s-%d" % [r.learner_id,i]},true)))
	return out

## #1790: half of the class came back. Nobody missing is a zero, and the first scores of those who stayed away are shown apart.
func follow_up() -> void:
	var later=func(id: String, score, status: String="completed") -> Dictionary: return att(id,"Repair depot",score,"2027-01-20T09:00:00",status).merged({"follow_up":{"date":"2027-01-20","purpose":"find the limit"}})
	var records: Array=[]
	for i in 6: records.append(rec("r%d" % i,[att("a%d" % i,"The Rush Order",40.0+10.0*i)]))
	for i in 3: records[i].attempts.append(later.call("f%d" % i,80.0))
	records[3].attempts.append(later.call("f3",null,"abandoned"))
	var seen: Dictionary=Cohort.follow_up(tens(records))
	assert([seen.invited,seen.returned,seen.stopped,seen.missing,seen.assessed]==[60,30,10,20,30],str(seen))
	assert(seen.after==80.0 and seen.before==50.0 and seen.before_missing==80.0,"a missing follow-up is not a zero: "+str(seen))
	assert(Cohort.follow_up(tens(records+[records[0].duplicate(true)]))==seen,"a file read twice changes nothing")
	records[4].attempts.append(later.call("f4",null))
	seen=Cohort.follow_up(tens(records))
	assert([seen.returned,seen.missing,seen.assessed]==[40,10,30] and seen.after==80.0,"came back, not assessed")
	seen=Cohort.follow_up(tens([rec("x",[]),rec("y",[att("y1","The Rush Order",50.0)])]))
	assert(seen.invited==10 and seen.after==null and seen.missing==10,"an empty record was not invited")

## #1531, #1782: the same people are compared, a case that was not new is counted, and one opened but not finished is a person who stopped.
func follow_up_fairly() -> void:
	var levels=func(level: float, special: Dictionary={}) -> Dictionary: # as a file gives them: numbers are floats
		var out:={}
		for c in Rubric.CRITERIA: out[c]=special.get(c,level)
		return {"assessments":[{"levels":out,"total":50.0,"assessed":9.0}]}
	var later=func(id: String, score, day: String="2027-01-20", case: String="Repair depot") -> Dictionary:
		return att(id,case,score,day+"T09:30:00").merged({"started":day+"T09:00:00","follow_up":{"date":day,"purpose":"find the limit"}},true)
	var one: Dictionary=rec("one",[att("o1","The Rush Order",40.0).merged(levels.call(1.0)),later.call("o2",80.0).merged(levels.call(1.0,{"measurement":0.0,"interpretation":2.0})),
		att("o3","The fit check",100.0,"2027-02-10T09:00:00")])
	var two: Dictionary=rec("two",[later.call("t1",20.0)])
	var seen: Dictionary=Cohort.follow_up(tens([one,two]))
	assert(seen.before==40.0,"a score from after the follow-up is not a score before it: "+str(seen))
	assert(seen.after==50.0 and seen.assessed==20 and seen.paired==10 and seen.after_paired==80.0,"the means before and after are of the same people: "+str(seen))
	assert(seen.criteria.size()==9 and seen.criteria_from==10 and seen.criteria[0]=={"criterion":"measurement","before":1.0,"after":0.0} and seen.criteria[-1].criterion=="interpretation","what faded most comes first: "+str(seen.criteria))
	var broken: Dictionary=one.duplicate(true)
	broken.attempts[0].assessments=[{"levels":{"measurement":"high"}}]
	assert(Cohort.follow_up(tens([broken])).criteria.is_empty(),"levels that a file does not give properly are left out")
	assert(seen.familiar==0,"nobody had met the case")
	one.opened={"Repair depot":"2027-01-20"}
	assert(Cohort.follow_up(tens([one])).familiar==0,"opened on the day of the follow-up is the follow-up itself")
	one.opened={"Repair depot":"2026-12-02"}
	assert(Cohort.follow_up(tens([one])).familiar==10,"opened weeks earlier, never finished: not new")
	two.attempts.append(att("t0","Repair depot",null))
	assert(Cohort.follow_up(tens([two])).familiar==10,"finished before: not new")
	var stopped: Dictionary=rec("stopped",[att("s1","The Rush Order",50.0)]).merged({"opened":{"Repair depot":"2027-01-21"}})
	var early: Dictionary=rec("early",[att("e1","The Rush Order",50.0)]).merged({"opened":{"Repair depot":"2026-12-20"}})
	seen=Cohort.follow_up(tens([stopped,one,early]))
	assert([seen.invited,seen.returned,seen.stopped,seen.missing]==[30,10,10,10],"opened with the class and not finished is stopped; opened before the first follow-up is not: "+str(seen))
	stopped.attempts.append(att("s2","Repair depot",null,"2027-01-21T09:30:00"))
	stopped.attempts.append(att("s3","The fit check",90.0,"2027-02-10T09:00:00"))
	for score in [null,75.0]:
		stopped.attempts[1].process_score=score
		seen=Cohort.follow_up(tens([stopped,one]))
		assert([seen.returned,seen.stopped,seen.missing,seen.unmarked]==[20,0,0,10],"a follow-up that was finished and not marked came back: "+str(seen))
		assert(seen.before_missing==50.0 and seen.after==80.0,"its score is not a score from before, nor is a later one: "+str(seen))
	stopped.attempts.pop_back()
	stopped.attempts.pop_back()
	# met in December, finished then or not, and left unfinished again at the follow-up
	var quitter: Dictionary=rec("quitter",[att("q1","The Rush Order",50.0)]).merged({"opened":{"Repair depot":"2026-12-02"},"reopened":{"Repair depot":"2027-01-21"}})
	assert(Cohort.follow_up(tens([quitter,one])).stopped==10,"opened again with the class and not finished is stopped")
	assert(Cohort.follow_up(tens([quitter,quitter.merged({"opened":{"Repair depot":"2026-12-01"},"reopened":{}},true),one])).stopped==10,"two files of one learner keep the last day")
	quitter.attempts.append(att("q2","Repair depot",60.0,"2026-12-02T09:30:00"))
	assert(Cohort.follow_up(tens([quitter,one])).stopped==10,"finished in December does not mean finished at the follow-up")
	var latest: Dictionary=rec("latest",[later.call("l1",60.0,"2027-02-01")])
	assert(Cohort.follow_up(tens([stopped,one,latest])).stopped==10 and Cohort.follow_up(tens([stopped,latest,one])).stopped==10,"the class began on the first day that anybody took the case, whatever the order of the files")
	var newer: Dictionary=one.duplicate(true)
	newer.opened={"Repair depot":"2027-01-20"}
	assert(Cohort.follow_up(tens([one,newer])).familiar==10 and Cohort.follow_up(tens([newer,one])).familiar==10,"two files of one learner keep the earlier day")

## #1531: the scores of a few people are never shown, and no two shown means give them away.
func follow_up_hides_few() -> void:
	var full:={}
	for c in Rubric.CRITERIA: full[c]=1.0
	# `both` learners have an earlier score, `levels` of them have the nine criteria too, `only` have the follow-up alone, `away` the first score alone
	var some=func(both: int, levels: int, only: int, away: int) -> Dictionary:
		var out: Array=[]
		for i in both+only+away:
			var tries: Array=[] if i>=both and i<both+only else [att("a","The Rush Order",40.0+i)]
			if i<both+only: tries.append(att("b","Repair depot",70.0-i,"2027-01-20T09:00:00").merged({"follow_up":{"date":"2027-01-20","purpose":"x"}}))
			if i<levels: for one in tries: one.assessments=[{"levels":full}]
			out.append(rec("p%d" % i,tries))
		return Cohort.follow_up(out)
	var shows=func(seen: Dictionary) -> Array: return [seen.before!=null,seen.after_paired!=null,seen.after!=null,seen.criteria_from,seen.criteria.size(),seen.before_missing!=null]
	for row in [[[1,1,0,1],[false,false,false,0,0,false]],[[9,9,0,9],[false,false,false,0,0,false]],[[10,10,0,10],[true,true,true,10,9,true]],
		[[11,10,0,0],[true,true,true,0,0,false]],[[20,10,0,0],[true,true,true,10,9,false]],
		[[10,10,1,0],[true,true,false,10,9,false]],[[10,10,10,0],[true,true,true,10,9,false]],[[5,5,6,0],[false,false,true,0,0,false]],[[9,9,1,0],[false,false,true,0,0,false]]]:
		var seen: Dictionary=some.callv(row[0])
		assert(shows.call(seen)==row[1],"%s: %s" % [row[0],seen])
		assert(seen.assessed==row[0][0]+row[0][2] and seen.paired==row[0][0],"how many people came back is always shown: "+str(seen))

## `sizes` is {answer: number of learners}; the scores go up and down around `middle`.
func class_of(sizes: Dictionary, middle: Dictionary={}) -> Array:
	var records: Array=[]
	for answer in sizes:
		for i in sizes[answer]:
			var one: Dictionary=rec("%s%d" % [answer,i],[att("%s%d" % [answer,i],"The Rush Order",middle.get(answer,50.0)+(4.0 if i%2==0 else -4.0))])
			if answer!="": one.about={"first_language":answer if i%2==0 else answer.to_upper()+" "}
			records.append(one)
	return records

## #1785: small groups are hidden, and nothing that is shown lets anybody work one out.
func groups() -> void:
	var names=func(found: Dictionary) -> Array: return found.shown.map(func(row): return row.name.to_lower())
	var found: Dictionary=Cohort.groups(class_of({"english":14,"spanish":12,"polish":10}),"first_language")
	assert(names.call(found)==["english","spanish","polish"] and found.rest==0 and found.learners==36,"the same answer in other letters is one group: "+str(found))
	# one group of 3 would be the total minus the others, so the smallest shown group is hidden with it
	found=Cohort.groups(class_of({"english":14,"spanish":12,"basque":3}),"first_language")
	assert(names.call(found)==["english"] and found.rest==15,str(found))
	assert(not JSON.stringify(found).to_lower().contains("basque") and found.differences.is_empty(),"a hidden group is not even named")
	# two people who gave no answer could be worked out in the same way
	found=Cohort.groups(class_of({"english":14,"spanish":12,"":2}),"first_language")
	assert(names.call(found)==["english"] and found.rest==14,str(found))
	# several small groups that are large together hide each other
	found=Cohort.groups(class_of({"english":14,"spanish":12,"basque":6,"polish":5}),"first_language")
	assert(names.call(found)==["english","spanish"] and found.rest==11,str(found))
	assert(Cohort.groups(class_of({"english":9}),"first_language").shown.is_empty() and Cohort.groups(class_of({"english":10}),"first_language").shown.size()==1,"ten is the smallest group")
	for size in range(1,14): # whatever the sizes, the hidden people are none or at least ten, unless nothing is shown
		for other in range(0,14):
			found=Cohort.groups(class_of({"english":12,"spanish":size,"":other}),"first_language")
			assert(found.shown.is_empty() or found.rest==0 or found.rest>=Cohort.MIN_GROUP,"%d and %d: %s" % [size,other,found])
	assert(Cohort.groups([],"first_language").learners==0 and Cohort.groups([rec("u",[att("u1","The fit check",null)])],"first_language").learners==0,"unassessed is not a zero")

## #1789: equal groups, clearly different ones, and the figures checked by hand.
func differences() -> void:
	var gap: Dictionary=Cohort.groups(class_of({"english":12,"spanish":12}),"first_language").differences[0]
	assert(gap.gap==0.0 and not gap.clear and gap.low<0.0 and gap.high>0.0,str(gap))
	gap=Cohort.groups(class_of({"english":12,"spanish":10},{"english":70.0}),"first_language").differences[0]
	# every spread is 16*n/(n-1): sqrt(16/11+16/9)=1.7979, t at 9 degrees of freedom 2.262, so 20 plus or minus 4.067
	assert(gap.clear and is_equal_approx(gap.gap,20.0) and absf(gap.high-24.067)<0.001 and absf(gap.low-15.933)<0.001,str(gap))
	gap=Cohort.groups(class_of({"english":12,"spanish":10},{"english":53.0}),"first_language").differences[0]
	assert(not gap.clear and gap.low<0.0,"a small gap in a small class is not clear: "+str(gap))
	assert(Cohort.t95(9)==2.262 and Cohort.t95(11)==2.228 and Cohort.t95(5000)==1.980,"between two rows the wider one is used")

func run() -> void:
	follow_up()
	follow_up_fairly()
	follow_up_hides_few()
	groups()
	differences()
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
