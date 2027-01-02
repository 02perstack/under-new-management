extends "res://tests/test_case.gd"
## The loop that plays every role day with `moments`, shared by the suites below so that they can run side by side.

const RoleDay=preload("res://game/sim/role_day.gd")
const Ui=preload("res://game/ui/role_day_ui.gd")
## tests/role_day_<suite>_tests.gd -> the areas of the business (Ui.AREAS) whose days it plays. role_day_screen_tests.gd
## checks that no day is left out, so a new playable day needs nothing here.
const SUITES={
	"floor":["On the shop floor"],
	"planning":["Planning and engineering"],
	"customers":["Customers and suppliers"],
	"office":["Money, people and environment"],
	"management":["Running the business"],
	"chiefs":["Running the business"],
	"directors":["Running the business"]}
## The longest days, which run in suites of their own; `management` plays the rest of that area.
const APART={
	"chiefs":["chief_people_officer","chief_executive_officer","chief_financial_officer"],
	"directors":["operations_director","chief_commercial_officer","chief_technology_officer","board_director"]}

## Every set of choices that wins, as `python -m harness role-day` found them: a change in the simulation that turns a day is seen here.
var measured: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://harness/role-day-sets.json"))

## The playable days of one suite.
static func days(suite: String) -> Array:
	var ids: Array=[]
	for area in Ui.AREAS: if area[0] in SUITES[suite]: ids.append_array(Ui.playable(RoleDay.roles(),area))
	return ids.filter(func(id): return id in APART[suite] if APART.has(suite) else not APART.values().any(func(apart): return id in apart))

func play_areas(suite: String) -> void:
	for id in days(suite): playable(id,RoleDay.roles()[id])

func finish(suite: String) -> void:
	if failures.is_empty(): print("PASS: role day %s %d checks: every playable day of this area is played to the end." % [suite,checks])
	else: print("FAIL: %d role day %s checks failed." % [failures.size(),suite])
	quit(int(not failures.is_empty()))

## Every role with `moments`, by its data alone: a new playable day needs no code here. `play_best` in its data is a set of picks
## that meets every goal (the first options when absent). The loop plays that day and each day one pick away from it, about a
## dozen days a role; playing every combination would take minutes.
func playable(id: String, role: Dictionary) -> void:
	var started: int=Time.get_ticks_msec()
	var best: Array=[]
	for moment in role.moments.size(): best.append(int(role.play_best[moment]) if role.has("play_best") else 0)
	for answered in best.size():
		var open: Dictionary=RoleDay.play(id,best.slice(0,answered),answered%2==1)
		check(not open.done and open.valid and open.moment==answered and open.options.size()>=2 and open.prompt.find("{")<0,"%s stops for a complete question at moment %d" % [id,answered])
	var results: Dictionary={} # picks -> how many goals they meet
	var different: Dictionary={}
	var wins: Array=measured.get(id,{}).get("wins",[])
	var play=func(picks: Array) -> void:
		var day: Dictionary=RoleDay.play(id,picks)
		check(day.done and day.valid and day.log.size()>=picks.size(),"%s %s finishes in a valid state" % [id,picks])
		check((day.debrief+"".join(day.log)).find("{")<0,"%s %s fills its texts" % [id,picks])
		check(day.bare.is_empty(),"%s %s tells every refusal in its own words, not %s" % [id,picks,day.bare])
		different[JSON.stringify(day.counts)]=true
		results[picks]=day.goals.filter(func(goal): return goal.met).size()
		var harmed: Array=day.harm.map(func(row): return row.kind) # #1633
		check(harmed.is_empty() or results[picks]<day.goals.size(),"%s %s: no day is won at somebody's expense: %s" % [id,picks,day.harm])
		if role.play_goals.any(func(goal): return goal.fact=="unexposed"): check("exposed" in harmed or int(day.counts.exposed_minutes)==0,"%s %s names who worked beside the danger" % [id,picks])
		check(("".join(picks.map(func(pick): return str(pick))) in wins)==(results[picks]==day.goals.size()),"%s %s wins or loses as in harness/role-day-sets.json; else measure it again: python -m harness role-day %s" % [id,picks,id])
	play.call(best)
	var goals: int=role.play_goals.size()
	check(goals>=2 and results[best]==goals,"%s: play_best %s meets every goal: %d of %d" % [id,best,results[best],goals])
	var worst: Array=best
	for moment in best.size():
		for option in role.moments[moment].options.size():
			var picks: Array=best.duplicate()
			picks[moment]=option
			if not results.has(picks): play.call(picks)
			if results[picks]<results[worst]: worst=picks
	check(different.size()>=3,"%s: different picks give different days, not %d" % [id,different.size()])
	# No option may win the day whatever else is picked: each must also be part of a day that misses a goal.
	for moment in best.size():
		for option in role.moments[moment].options.size():
			var misses=func(): return results.keys().any(func(picks): return picks[moment]==option and results[picks]<goals)
			if not misses.call():
				# Start from a day that misses a goal because of another moment; changing the same moment back would rebuild the best day.
				var others: Array=results.keys().filter(func(row): return results[row]<goals and row[moment]==best[moment])
				# With the other option such a day can still be another good route, so go on until one misses.
				for other in [worst] if others.is_empty() else others:
					var picks: Array=other.duplicate()
					picks[moment]=option
					if not results.has(picks): play.call(picks)
					if misses.call(): break
			check(misses.call(),"%s: option %d of moment %d does not meet every goal by itself" % [id,option,moment])
	var spanish: Dictionary=RoleDay.play(id,best,true)
	check((spanish.debrief+"".join(spanish.log)).find("{")<0 and spanish.debrief!=RoleDay.play(id,best).debrief,id+" has a complete Spanish day")
	print("%s: %d days played in %d ms, goals met %s" % [id,results.size(),Time.get_ticks_msec()-started,results])
