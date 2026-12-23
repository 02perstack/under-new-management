extends "res://tests/role_day_case.gd"
## #451: the playable role days of the operations director, the chiefs of sales and of technology, and the board.

func run() -> void:
	play_areas("directors")
	# #489: a page for two plants does not show what only the plant knows, and a report that waits leaves people beside the same danger.
	var assumed: Dictionary=RoleDay.play("operations_director",[0,0,1,1,1])
	var asked: Dictionary=RoleDay.play("operations_director",[0,1,1,1,1])
	check(assumed.counts.extra_late==1 and asked.counts.extra_on_time==1 and asked.counts.kept>assumed.counts.kept,"one question to the plant saves the promise and the plant's own customers")
	check(RoleDay.play("operations_director",[1,1,0,1,1]).counts.exposed_minutes>0 and asked.counts.exposed_minutes==0,"what one plant learned about a guard protects the other only if it travels at once")
	check(RoleDay.play("operations_director",[1,1,1,2,1]).counts.gain_held==0 and asked.counts.gain_held==1,"a better bench without an owner does not last")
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
	finish("directors")
