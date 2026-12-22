extends "res://tests/role_day_case.gd"
## #451: the playable role days that deal with customers and suppliers.

## The minutes Jules quotes to the sales representative are the simulation's own projection for that floor.
func quoted_minutes(day: Dictionary) -> void:
	var model=RoleDay.Model.new()
	RoleDay._setup(model,day.play.setup)
	model.s.stations[0].wear=0 # his figures count on a cutting machine that keeps running
	while int(model.s.minute)<int(day.moments[1].at): model.tick()
	var now: Dictionary=RoleDay.Quote.preview(model,0)
	var later: Dictionary=RoleDay.Quote.preview(model,0,true)
	var cedar: Dictionary=RoleDay.Quote.preview(model,1)
	check([now.delivery,now.newly_late,cedar.delivery,cedar.on_time,later.delivery,later.newly_late]==[118,3,187,false,141,2],"sales: Jules quotes the projected minutes: %s" % [[now.delivery,now.newly_late,cedar.delivery,cedar.on_time,later.delivery,later.newly_late]])
	var said: String=RoleDay.play("sales_representative",[2]).prompt
	# The texts count the next shift's regular orders, and demand decides how many there are.
	for expected in [["sales_representative",6],["procurement_officer",8]]:
		var floor=RoleDay.Model.new()
		RoleDay._setup(floor,RoleDay.roles()[expected[0]].play.setup)
		while not floor.shift_ended(): floor.tick()
		floor.next_business_shift()
		check(floor.s.jobs.size()==8+expected[1],"%s: %d orders in the next shift" % [expected[0],floor.s.jobs.size()-8])
	for minute in [now.delivery,cedar.delivery,later.delivery]: check(said.contains("minute %d" % minute),"sales: the prompt says minute %d" % minute)

func run() -> void:
	play_areas("customers")
	quoted_minutes(RoleDay.roles().sales_representative)
	finish("customers")
