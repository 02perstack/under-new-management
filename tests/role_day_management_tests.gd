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
	finish("management")
