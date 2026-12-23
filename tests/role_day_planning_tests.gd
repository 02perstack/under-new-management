extends "res://tests/role_day_case.gd"
## #451: the playable role days in planning and engineering.

func run() -> void:
	play_areas("planning")
	# #475: a standstill, a frozen screen and the way back to paper are real minutes at the machines.
	var kept=func(picks: Array) -> Array:
		var counts: Dictionary=RoleDay.play("systems_manager",picks).counts
		return [counts.kept_today,counts.kept_tomorrow]
	var small: Array=kept.call([1,1,2,1,1])
	var at_once: Array=kept.call([0,1,2,1,1])
	var no_paper: Array=kept.call([1,1,0,1,1])
	check(at_once[0]<small[0],"systems: three screens at once keep %d of today's orders, one at a time %d" % [at_once[0],small[0]])
	check(no_paper[1]<small[1],"systems: without a list on paper %d of tomorrow's orders are kept, with one %d" % [no_paper[1],small[1]])
	finish("planning")
