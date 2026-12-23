extends "res://tests/role_day_case.gd"
## #451: the playable role days of the people who run the business.

func run() -> void:
	play_areas("management")
	# #486, #494: what the owner and the chief executive are not told, and what nobody may do for them, comes from the simulation.
	var pressed: Dictionary=RoleDay.play("chief_executive_officer",[0,1,2,0,1,2])
	var listened: Dictionary=RoleDay.play("chief_executive_officer",[0,1,2,1,1,2])
	check(pressed.counts.exposed_minutes>0 and not "\n".join(pressed.log).contains("guard") and pressed.debrief.contains("Jules knew"),"a crew under pressure keeps the loose guard to itself until the debrief")
	check(listened.counts.exposed_minutes==0 and "\n".join(listened.log).contains("loose guard"),"an hour of listening brings the loose guard to light")
	var waiting: Dictionary=RoleDay.play("small_business_owner",[1,0,2,1,1])
	check(waiting.counts.loads_by_others==0 and waiting.log.any(func(line): return line.contains("had to wait")),"nobody orders material while only the owner may")
	# #491: cover that nobody prepared lands on one person, and a name needs finished work behind it.
	var alone: Dictionary=RoleDay.play("chief_people_officer",[2,0,1,1,1])
	var covered: Dictionary=RoleDay.play("chief_people_officer",[2,2,1,1,1])
	check(alone.counts.rested==0 and covered.counts.rested==1 and covered.counts.kept>alone.counts.kept,"a second assembler keeps orders moving and the weight off one person")
	check(alone.counts.proven==0 and alone.log.any(func(line): return line.contains("nothing to read")) and covered.counts.proven==1,"nobody is named on a reputation alone")
	# #489: a page for two plants does not show what only the plant knows, and a report that waits leaves people beside the same danger.
	var assumed: Dictionary=RoleDay.play("operations_director",[0,0,1,1,1])
	var asked: Dictionary=RoleDay.play("operations_director",[0,1,1,1,1])
	check(assumed.counts.extra_late==1 and asked.counts.extra_on_time==1 and asked.counts.kept>assumed.counts.kept,"one question to the plant saves the promise and the plant's own customers")
	check(RoleDay.play("operations_director",[1,1,0,1,1]).counts.exposed_minutes>0 and asked.counts.exposed_minutes==0,"what one plant learned about a guard protects the other only if it travels at once")
	check(RoleDay.play("operations_director",[1,1,1,2,1]).counts.gain_held==0 and asked.counts.gain_held==1,"a better bench without an owner does not last")
	# #490: the cheaper machine at the wrong step does worse than waiting, and a cushion is only there when it was agreed before.
	var saw: Dictionary=RoleDay.play("chief_financial_officer",[0,1,1,1,1])
	var waited: Dictionary=RoleDay.play("chief_financial_officer",[2,2,1,1,1])
	var bench: Dictionary=RoleDay.play("chief_financial_officer",[1,2,1,1,1])
	check(saw.counts.kept_today==4 and waited.counts.kept_today==6 and bench.counts.kept_today==8,"the first day under each of the two forecasts, and with nothing bought yet")
	check(bench.counts.low_cash<1000 and RoleDay.play("chief_financial_officer",[1,1,1,1,1]).counts.low_cash>=1000,"a loan agreed beforehand holds the reserve that the good purchase breaks")
	check(waited.goals.all(func(goal): return goal.met),"working out the forecasts first is a second way to do the job well")
	# #492: an early hour pushes the regular customers back and is missed all the same; the later one can be kept, on a day that is followed by another.
	var north: Dictionary=RoleDay.play("chief_commercial_officer",[0,2,1,2,2])
	var cedar: Dictionary=RoleDay.play("chief_commercial_officer",[1,2,1,2,2])
	check(north.counts.extra_late==1 and cedar.counts.promise_kept==1 and cedar.counts.extra_late==0,"a new customer's order of day 2 is judged by its own due minute on day 3")
	check(RoleDay.play("chief_commercial_officer",[2,2,1,2,2]).counts.kept_tomorrow==8 and cedar.counts.kept_tomorrow<8 and north.counts.kept_tomorrow<cedar.counts.kept_tomorrow,"every new customer costs regular orders their place")
	check(RoleDay.play("chief_commercial_officer",[1,2,0,2,2]).counts.late_untold>0 and cedar.counts.late_untold==0,"who is not rung finds out alone")
	# #493: a new machine at the wrong step, and a sensor that people taped over.
	var newest: Dictionary=RoleDay.play("chief_technology_officer",[0,2,1,2,2])
	var known: Dictionary=RoleDay.play("chief_technology_officer",[1,2,1,2,2])
	check(newest.counts.kept_today<known.counts.kept_today and RoleDay.play("chief_technology_officer",[2,1,1,2,2]).goals.all(func(goal): return goal.met),"the newest machine helps least, and the small bet is a second way to do the job well")
	var warned: Dictionary=RoleDay.play("chief_technology_officer",[1,2,1,0,2])
	check(warned.counts.exposed_minutes>0 and warned.counts.voice_2<50 and known.counts.exposed_minutes==0 and known.counts.voice_2>50,"a written rule leaves the tape in place and costs the next warning")
	# #495: what is not in the papers comes to the board only when somebody has asked for bad news.
	var policy: Dictionary=RoleDay.play("board_director",[1,1,0,1,1])
	var bad_news: Dictionary=RoleDay.play("board_director",[1,2,0,1,1])
	check(policy.counts.exposed_minutes>0 and not "\n".join(policy.log).contains("guard") and policy.debrief.contains("Sam had seen it"),"the loose guard stays out of the papers when the board asks about the policy")
	check(bad_news.counts.exposed_minutes==0 and "\n".join(bad_news.log).contains("guard"),"asking for bad news brings the loose guard to the board")
	check(RoleDay.play("board_director",[0,2,0,1,2]).counts.low_cash<1000 and RoleDay.play("board_director",[2,2,0,1,2]).counts.low_cash>=1000,"the same purchase breaks the reserve in the morning and keeps it in the evening")
	# #466: the shorter way, not the faster people, brings the orders out; one-way traffic needs two ways.
	var cleared: Dictionary=RoleDay.play("warehouse_manager",[0,0,1,1,1])
	var blocked: Dictionary=RoleDay.play("warehouse_manager",[0,1,1,1,1])
	check(cleared.counts.steps<blocked.counts.steps and cleared.counts.on_time>blocked.counts.on_time,"warehouse: with the opening free %d steps and %d orders on time, blocked %d and %d" % [cleared.counts.steps,cleared.counts.on_time,blocked.counts.steps,blocked.counts.on_time])
	var one_way: Dictionary=RoleDay.play("warehouse_manager",[0,1,1,0,1])
	check(one_way.log.any(func(line): return line.contains("Only the south opening is free")) and one_way.counts.nobody_hurt==0,"warehouse: one-way traffic is refused while only one opening is free, and the danger stays")
	finish("management")
