extends "res://tests/harm_days_case.gd"
## ACC-6253 (#1633): the numbered versions of the days, and each answer of the days that have no goals.

func run() -> void:
	for id in measured: for version in measured[id].get("versions",{}): play_wins(id,measured[id].versions[version],int(version))
	# A dilemma or an open case cannot be won, but its result is checked as well, with a complete row for everybody who paid.
	for data in [RoleDay.dilemmas(),RoleDay.open_cases()]:
		for id in data:
			for option in data[id].moments.map(func(moment): return moment.options.size()).max():
				var picks: Array=[]
				var day: Dictionary=RoleDay.play(id,picks)
				while not day.done:
					picks.append(mini(option,day.options.size()-1))
					day=RoleDay.play(id,picks)
				check(day.valid and day.harm.all(func(row): return not str(row.who).is_empty() and row.kind in ["hurt","exposed","worn"]),"%s %s: %s" % [id,picks,day.harm])
				if not day.harm.is_empty(): print(id," ",picks," ",day.harm)
	finish("the versions, and every answer of the days without goals")
