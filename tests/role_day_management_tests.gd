extends "res://tests/role_day_case.gd"
## #451: the playable role days of the people who run the business, up to the plant manager.

func run() -> void:
	play_areas("management")
	# #486: what nobody may do for the owner comes from the simulation.
	var waiting: Dictionary=RoleDay.play("small_business_owner",[1,0,2,1,1])
	check(waiting.counts.loads_by_others==0 and waiting.log.any(func(line): return line.contains("had to wait")),"nobody orders material while only the owner may")
	# #466: the shorter way, not the faster people, brings the orders out; one-way traffic needs two ways.
	var cleared: Dictionary=RoleDay.play("warehouse_manager",[0,0,1,1,1])
	var blocked: Dictionary=RoleDay.play("warehouse_manager",[0,1,1,1,1])
	check(cleared.counts.steps<blocked.counts.steps and cleared.counts.on_time>blocked.counts.on_time,"warehouse: with the opening free %d steps and %d orders on time, blocked %d and %d" % [cleared.counts.steps,cleared.counts.on_time,blocked.counts.steps,blocked.counts.on_time])
	var one_way: Dictionary=RoleDay.play("warehouse_manager",[0,1,1,0,1])
	check(one_way.log.any(func(line): return line.contains("Only the south opening is free")) and one_way.counts.nobody_hurt==0,"warehouse: one-way traffic is refused while only one opening is free, and the danger stays")
	finish("management")
