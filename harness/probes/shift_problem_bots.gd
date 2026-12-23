extends SceneTree
## Bots for the known problem of each shift (game/sim/shift_problems.gd, ACC-4664). One part per run, each under about a minute:
##   godot --headless --path . --script harness/probes/shift_problem_bots.gd -- <runs|pairs> <start 0-2> <difficulty 0-2> [run seeds, 3]
## A copy named <any>_runs_0_1.gd needs no arguments. docs/planning/shift-problems-playtest.md holds the results.
## Runs: ten shifts by an idle player, a competent one who leaves every problem alone, a competent one who takes the
## answer that did best on a copy, and two who only answer an absence, always the same way.
## Pairs: every evening of the competent run once more with each kind and each answer.
const Balance=preload("res://game/sim/economy_balance.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const Card=preload("res://game/ui/shift_problem_card.gd")
const SHIFTS=10

## What the player on the card's button would take: the answer with the most orders on time, then the best result.
static func best_answer(model) -> String:
	var problem: Dictionary=Problems.tomorrow(model)
	var job: Dictionary=Problems.trials(model)
	while not Problems.work(job,1000000): pass
	return Card.ANSWERS[problem.kind].keys().reduce(func(best,answer): return answer if job.kept[answer]>job.kept[best] else best,"")

static func play(model) -> void:
	Balance.order_to_target(model,int(model.s.business.sector),16)
	if Problems.record(model).get("now",{}).has("order"): Balance.order_to_target(model,int(model.s.business.sector),18)
	while not model.shift_ended():
		Balance.maintain(model)
		model.tick()

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func run() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	if args.is_empty(): args=get_script().resource_path.get_file().get_basename().split("_").slice(1)
	if args[0]=="pairs": pairs(int(args[1]),int(args[2]))
	else:
		for run_seed in range(1,(int(args[3]) if args.size()>3 else 3)+1):
			for bot in ["idle","leaves it","prepares","only taxis","only teaches"]: whole_run(int(args[1]),int(args[2]),run_seed,bot)
	quit()

func whole_run(origin: int, difficulty: int, run_seed: int, bot: String) -> void:
	var seen: Array=[]
	var opening=func(model): if bot!="idle" and Problems.record(model).get("now",{}).has("order"): Balance.order_to_target(model,int(model.s.business.sector),18)
	var evening=func(model):
		if Problems.tomorrow(model).is_empty() or int(model.s.business.shift)>=SHIFTS: return
		var kind: String=Problems.tomorrow(model).kind
		if bot=="prepares": Problems.choose(model,best_answer(model))
		elif bot.begins_with("only") and kind=="away": Problems.choose(model,"early" if bot=="only taxis" else "teach")
		var next: Dictionary=Problems.tomorrow(model)
		seen.append("%d %s%s" % [int(next.shift),kind,":"+next.answer if next.answer!="" else ""])
	var result: Dictionary=Balance.run_campaign(origin,difficulty,"passive" if bot=="idle" else "sensible",false,opening,evening,SHIFTS,run_seed)
	var on_time: Array=result.chapters.map(func(chapter): return int(chapter.on_time))
	print("PASS RUN|%d|%d|%d|%s|%d|%d|%d|%d|%s|%s%s" % [origin,difficulty,run_seed,bot,result.shifts,on_time.slice(3).reduce(func(sum,kept): return sum+kept,0),result.chapters.back().cash,result.min_cash,str(on_time),", ".join(seen),"|INVALID" if result.invalid else ""])

func pairs(origin: int, difficulty: int) -> void:
	var evening=func(model):
		if int(model.s.business.shift)<Problems.FIRST_SHIFT-1: return
		for kind in Problems.KINDS:
			var problem: Dictionary=Problems.draw(model,kind,func(_purpose,size): return int(model.s.business.shift)%size)
			if problem.is_empty(): continue
			var line: String=""
			for answer in ["none"]+Card.ANSWERS[kind].keys():
				var next=model.copy_model()
				var kept: Dictionary=next.s.business.get_or_add(Problems.KEY,{})
				kept.erase("next")
				if answer!="none": kept.next=problem.duplicate().merged({"shift":int(model.s.business.shift)+1,"answer":answer})
				next.next_business_shift()
				if next.s.business.chapters.current.kind==next.Chapters.FINALE: return
				play(next)
				line+="|%s %d %d %d" % [answer if answer!="" else "leave",next.on_time(),Problems.worth(next),int(Problems.result(next).get("late",0))]
			print("PASS PAIR|%d|%d|%d|%s%s" % [origin,difficulty,int(model.s.business.shift)+1,kind,line])
	Balance.run_campaign(origin,difficulty,"sensible",false,Callable(),evening,SHIFTS,1)
