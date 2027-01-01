extends "res://tests/test_case.gd"
## #1633: the days of the game against the rule that no day is won at somebody's expense. Plays every set of choices that wins, as
## harness/role-day-sets.json keeps them: none may leave somebody hurt, exposed or worn out. A new day that can only be won that way fails here.
const RoleDay=preload("res://game/sim/role_day.gd")

var measured: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://harness/role-day-sets.json"))
var played: int=0

func play_wins(id: String, wins: Array, version: int=0) -> void:
	check(not wins.is_empty(),"%s version %d can be won" % [id,version])
	for win in wins:
		var day: Dictionary=RoleDay.play(id,Array(win.split("")).map(func(pick): return int(pick)),false,{},version)
		played+=1
		check(day.goals.all(func(goal): return goal.met),"%s %s version %d still wins as measured" % [id,win,version])
		check(day.harm.is_empty(),"%s %s version %d is won at somebody's expense: %s" % [id,win,version,day.harm])

func finish(what: String) -> void:
	if failures.is_empty(): print("PASS: %d measured wins without harm: %s." % [played,what])
	quit(0 if failures.is_empty() else 1)
