extends SceneTree
## #1016 (ACC-2320, ACC-2321): game/data/pass_marks.json holds a draft pass mark per case and per course level.
## Each case's mark is re-derived here from a fresh passive run, so an edited case cannot keep a mark that doing
## nothing would reach. See docs/PASS_MARKS.md for why each rule was chosen.
const Balance=preload("res://game/sim/economy_balance.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const NOT_SCENARIOS=["reference-catalogue.json","glossary.json","concepts.json","course-rule.json","calibration-reference.json","curriculum-catalogue.json"]

var failures: int=0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures+=1
		print("FAIL: "+what)

func _init() -> void:
	var marks: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Cohort.MARKS_FILE))
	check(str(marks.status).begins_with("draft, not reviewed by an assessment specialist"),"labelled draft")
	var outcome: Dictionary=marks.case_outcome
	check(outcome.default==80,"case outcome default is 80")
	var listed: Array=outcome.cases.keys()
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json") or file in NOT_SCENARIOS: continue
		var path: String="res://Training/"+file
		if Scenario.parse(FileAccess.get_file_as_string(path)).has("error"): continue
		var stem: String=file.get_basename()
		listed.erase(stem)
		if not outcome.cases.has(stem):
			check(false,stem+" has no pass mark")
			continue
		var entry: Dictionary=outcome.cases[stem]
		var passive: Dictionary=Balance.run_scenario(path)
		var n: int=int(passive.orders)
		check(int(entry.orders)==n and int(entry.passive_on_time)==int(passive.on_time),"%s: stored orders/passive %s/%s, now %d/%d" % [stem,entry.orders,entry.passive_on_time,n,passive.on_time])
		var needed: int=maxi(ceili(0.8*n),int(passive.on_time)+1)
		if needed>n:
			check(entry.mark==null,stem+": a passive run ships everything on time, so no mark")
			continue
		check(entry.mark==100*needed/n,"%s: mark %s, rule gives %d" % [stem,entry.mark,100*needed/n])
		# both sides of the line: one order fewer fails, the needed count passes, and the passive run fails
		check(100.0*(needed-1)/n<float(entry.mark) and 100.0*needed/n>=float(entry.mark),stem+": the mark sits between needed-1 and needed orders")
		check(100.0*int(passive.on_time)/n<float(entry.mark),stem+": doing nothing does not pass")
	check(listed.is_empty(),"marks for cases that no longer exist: "+str(listed))
	var course: Dictionary=marks.course_level
	for level in Cohort.load_rule().levels:
		check(course.levels.has(level),level+" has a course mark")
		var rule: Dictionary=Cohort.level_rule(Cohort.load_rule(),level)
		check(rule.min_score==course.levels[level].min_score and rule.case_floor<=rule.min_score,level+" rule uses the data")
	check(Cohort.level_rule(Cohort.load_rule(),"no-such-level").min_score==course.default.min_score,"an unlisted level takes the default")
	if failures==0: print("PASS: pass marks are per case and per level, and none is reached by a passive run")
	quit(1 if failures>0 else 0)
