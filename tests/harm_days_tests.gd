extends "res://tests/harm_days_case.gd"
## ACC-6253 (#1633): every winning set of choices of every role day, as written, harms nobody.

func run() -> void:
	var days: Array=RoleDay.roles().keys().filter(func(id): return RoleDay.roles()[id].has("moments"))
	check(days.all(func(id): return measured.has(id)) and days.size()==measured.size(),"no day is left out")
	for id in days: play_wins(id,measured[id].wins)
	finish("the days as written")
