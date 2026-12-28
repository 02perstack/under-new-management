extends SceneTree
## Plays every set of choices of one role day, or one part of them: `python -m harness role-day <role>` starts the parts
## side by side and adds them up. The last number, 0 when left out, is the version of the day (#1547).
## godot --headless --path . --script res://harness/probes/role_day_sets.gd -- <role> <part> <parts> [version]
const RoleDay=preload("res://game/sim/role_day.gd")

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func run() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	var version: int=int(args[3]) if args.size()>3 else 0
	var goals: Array=RoleDay.roles()[args[0]].play_goals
	var sizes: Array=RoleDay.roles()[args[0]].moments.map(func(moment): return moment.options.size())
	for number in range(int(args[1]),sizes.reduce(func(product,size): return product*size,1),int(args[2])):
		var picks: Array=[]
		var rest: int=number
		for size in sizes:
			picks.append(rest%size)
			@warning_ignore("integer_division")
			rest/=size
		var started: int=Time.get_ticks_msec()
		var day: Dictionary=RoleDay.play(args[0],picks,false,{},version)
		var told: Array=day.log+[day.debrief]
		print("SET ",JSON.stringify({"picks":picks,"met":day.goals.map(func(goal): return goal.met),"had":goals.map(func(goal): return int(day.counts.get(goal.fact,0))),"valid":day.valid,"bare":day.bare,"ms":Time.get_ticks_msec()-started,"holes":told.filter(func(line): return line.contains("{"))}))
	quit()
