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
	# #474: two suppliers with one mill behind them are one supplier; a committed price is cheaper on every load.
	var same_mill: Dictionary=RoleDay.play("supply_chain_manager",[0,1,1,0,0])
	var other_mill: Dictionary=RoleDay.play("supply_chain_manager",[0,1,2,0,0])
	check(same_mill.counts.kept_tomorrow<6 and other_mill.counts.kept_tomorrow>=6,"supply chain: a second name with the same mill keeps %d orders, another mill %d" % [same_mill.counts.kept_tomorrow,other_mill.counts.kept_tomorrow])
	check(same_mill.log.any(func(line): return line.contains("It has not come")),"supply chain: the Express load that does not come is told before the choice about it")
	check(RoleDay.play("supply_chain_manager",[1,1,0,0,0]).counts.sheet_cost<RoleDay.play("supply_chain_manager",[0,1,0,0,0]).counts.sheet_cost,"supply chain: the agreed price is paid on the loads that follow")
	finish("customers")
