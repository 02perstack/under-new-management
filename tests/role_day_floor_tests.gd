extends "res://tests/role_day_case.gd"
## #451: the playable role days on the shop floor.

func run() -> void:
	play_areas("floor")
	# #453, #457, #458: what these three may not do is refused by the simulation or the day itself, not only by the text.
	check("Record an incoming inspection before releasing this lot." in RoleDay.play("storeperson",[0,0,0,0,2]).refusals,"a storeperson cannot release kits nobody has inspected")
	var vans: Dictionary=RoleDay.play("dispatch_coordinator",[1,1,0,0,1])
	check(vans.counts.van_empty==1 and "No earlier collection can be booked for this shift." in vans.refusals,"the van leaves without a boxed order, and there is no second one")
	check(RoleDay.play("new_starter",[0,2,1,1,1]).counts.exposed_minutes>0 and RoleDay.play("new_starter",[1,2,1,1,1]).counts.exposed_minutes==0,"only a starter who was shown the stop button can stop the machine at once")
	finish("floor")
