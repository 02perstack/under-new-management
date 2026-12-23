extends "res://tests/role_day_case.gd"
## #451: the playable role days of the people who run the business, up to the plant manager.

func run() -> void:
	play_areas("management")
	# #486: what nobody may do for the owner comes from the simulation.
	var waiting: Dictionary=RoleDay.play("small_business_owner",[1,0,2,1,1])
	check(waiting.counts.loads_by_others==0 and waiting.log.any(func(line): return line.contains("had to wait")),"nobody orders material while only the owner may")
	finish("management")
