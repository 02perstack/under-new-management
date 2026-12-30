extends "res://tests/role_day_case.gd"
## #451: the playable role days of the chief executive and of the chiefs of people and of finance.

func run() -> void:
	play_areas("chiefs")
	# #494: what the chief executive is not told comes from the simulation.
	var pressed: Dictionary=RoleDay.play("chief_executive_officer",[0,1,2,0,1,2])
	var listened: Dictionary=RoleDay.play("chief_executive_officer",[0,1,2,1,1,2])
	check(pressed.counts.exposed_minutes>0 and not "\n".join(pressed.log).contains("guard") and pressed.debrief.contains("Jules knew"),"a crew under pressure keeps the loose guard to itself until the debrief")
	check(listened.counts.exposed_minutes==0 and "\n".join(listened.log).contains("loose guard"),"an hour of listening brings the loose guard to light")
	# #491: cover that nobody prepared lands on one person, and a name needs finished work behind it.
	var alone: Dictionary=RoleDay.play("chief_people_officer",[2,0,1,1,1])
	var covered: Dictionary=RoleDay.play("chief_people_officer",[2,2,1,1,1])
	check(alone.counts.rested==0 and covered.counts.rested==1 and covered.counts.kept>alone.counts.kept,"a second assembler keeps orders moving and the weight off one person")
	check(alone.counts.proven==0 and alone.log.any(func(line): return line.contains("nothing to read")) and covered.counts.proven==1,"nobody is named on a reputation alone")
	# #490: the cheaper machine at the wrong step does worse than waiting, and a cushion is only there when it was agreed before.
	var saw: Dictionary=RoleDay.play("chief_financial_officer",[0,1,1,1,1])
	var waited: Dictionary=RoleDay.play("chief_financial_officer",[2,2,1,1,1])
	var bench: Dictionary=RoleDay.play("chief_financial_officer",[1,2,1,1,1])
	check(saw.counts.kept_today==4 and waited.counts.kept_today==6 and bench.counts.kept_today==8,"the first day under each of the two forecasts, and with nothing bought yet")
	check(bench.counts.low_cash<1000 and RoleDay.play("chief_financial_officer",[1,1,1,1,1]).counts.low_cash>=1000,"a loan agreed beforehand holds the reserve that the good purchase breaks")
	check(waited.goals.all(func(goal): return goal.met),"working out the forecasts first is a second way to do the job well")
	# #1830: all eight is a true number for day 2 after the bench came at once and the upkeep was raised, and not without either.
	var eight: Dictionary=RoleDay.play("chief_financial_officer",[1,1,3,0,1])
	check(eight.goals.all(func(goal): return goal.met) and eight.counts.kept==24 and eight.debrief.contains("The upkeep made the difference"),"every order of three days leaves on time after a bold day that was prepared")
	check([[1,1,1,0,1],[1,1,2,0,1],[2,1,3,0,1]].all(func(picks): return RoleDay.play("chief_financial_officer",picks).counts.promise_true==0),"all eight does not come true with the usual upkeep, or when the bench comes a day later")
	check(RoleDay.play("chief_financial_officer",[1,2,3,0,1]).counts.low_cash<1000,"the same plan without the lender's yes breaks the owners' reserve")
	finish("chiefs")
