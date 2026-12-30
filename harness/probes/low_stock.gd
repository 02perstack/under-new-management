extends SceneTree
## #1598: the same careful campaign played with four ways of buying material. One JSON line for each run.
## godot --headless --script res://harness/probes/low_stock.gd -- ORIGIN FIRST_SEED LAST_SEED
const Balance=preload("res://game/sim/economy_balance.gd")
## Units ordered up to at the opening, then all through the shift.
const RULES={"plenty":[24,0],"normal":[16,0],"low, topped up":[8,8],"none kept":[0,1]}
const SHIFTS=8

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func run() -> void:
	var args: Array=Array(OS.get_cmdline_user_args()).map(func(a): return int(a))
	for run_seed in range(args[1],args[2]+1):
		for rule in RULES:
			var played: Dictionary=Balance.run_campaign(args[0],1,"sensible",false,Callable(),Callable(),SHIFTS,run_seed,RULES[rule])
			var total: Dictionary={}
			for key in ["on_time","delivered","invoiced","materials","labor","upkeep","carrying"]:
				total[key]=played.chapters.reduce(func(sum,chapter): return sum+chapter[key],0)
			print("STOCK "+JSON.stringify({"rule":rule,"origin":args[0],"seed":run_seed,"shifts":played.shifts,"valid":not played.invalid,"goal":played.goal,"start":played.start_cash,"end":played.end_cash,
				"low":played.min_cash,"dry":played.dry_minutes,"left":played.stock_units}.merged(total)))
	quit()
