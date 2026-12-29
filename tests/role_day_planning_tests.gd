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
	# #1830: the machine can be fitted this morning, as the owners were told, by somebody who asked Mara first.
	var morning=func(spot: int): return RoleDay.play("project_manager",[spot,0,1,1,1])
	check(morning.call(1).goals.all(func(goal): return goal.met) and morning.call(1).debrief.contains("ten minutes with Mara"),"project manager: fitting this morning wins after the walk with Mara, and the explanation says why")
	check([0,2].all(func(spot): return morning.call(spot).counts.kept_today<7 and morning.call(spot).debrief.contains("nobody had asked")),"project manager: the same morning costs today's orders when nobody asked Mara")
	finish("planning")
