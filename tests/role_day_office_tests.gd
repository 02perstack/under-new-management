extends "res://tests/role_day_case.gd"
## #451: the playable role days in money, people and the environment.

func run() -> void:
	play_areas("office")
	# #482: what each answer to the false message costs, and money found in time that pays for metal.
	var bank=func(picks: Array) -> int: return RoleDay.play("accounts_officer",picks).counts.bank
	var rang: int=bank.call([1,2,1,1,0])
	check(rang-bank.call([1,0,1,1,0])==1280-25,"accounts: paying the false account costs the whole bill once more, less the late fee")
	check(rang-bank.call([1,1,1,1,0])==640-25,"accounts: saying nothing to Mara costs her deposit, less the late fee")
	var slow: Dictionary=RoleDay.play("accounts_officer",[1,2,2,1,0]).counts
	var quick: Dictionary=RoleDay.play("accounts_officer",[1,2,2,1,1]).counts
	check(quick.kept_tomorrow>slow.kept_tomorrow,"accounts: $270 found in time pays for metal: %d orders on time, not %d" % [quick.kept_tomorrow,slow.kept_tomorrow])
	finish("office")
