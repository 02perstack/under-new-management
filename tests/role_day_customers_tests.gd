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
	# #477: a second fitting is real work on the floor, and knowing the setting beforehand saves it and the date.
	var blind: Dictionary=RoleDay.play("estimator",[0,1,1,0,1]).counts
	var tried: Dictionary=RoleDay.play("estimator",[2,1,1,0,1]).counts
	check(blind.quoted_minutes==tried.quoted_minutes and blind.took_minutes-tried.took_minutes==blind.refit_minutes and tried.refit_minutes==0,"estimator: the same estimate, and %d minutes of second fitting only for the lid nobody tried" % blind.refit_minutes)
	check(tried.regular_on_time>blind.regular_on_time and tried.extra_on_time==1 and blind.extra_on_time==0,"estimator: the second fitting costs the date, and %d regular orders on time instead of %d" % [blind.regular_on_time,tried.regular_on_time])
	check([1,2].map(func(next): return RoleDay.play("estimator",[0,1,1,0,next]).counts.next_right)==[1,0] and [1,2].map(func(next): return RoleDay.play("estimator",[1,1,1,0,next]).counts.next_right)==[1,0],"estimator: while nobody knows the setting, the second fitting belongs in the next estimate")
	# #1830: the bold date holds after yesterday's trial of the lid, and neither without one nor with one on the day itself.
	var early=func(picks: Array): return RoleDay.play("estimator",picks)
	check(early.call([2,0,2,0,1]).goals.all(func(goal): return goal.met),"estimator: minute 92 for more money wins when the lid was tried first")
	check([[0,0,2,0,1],[1,0,2,0,1],[0,0,2,1,1],[1,0,2,1,1]].all(func(picks): return early.call(picks).counts.extra_on_time==0),"estimator: minute 92 is missed without that trial, also when the lid is tried on the day itself")
	check(early.call([2,0,2,0,1]).debrief.contains("the check that a bold date needs"),"estimator: the explanation names the check")
	finish("customers")
