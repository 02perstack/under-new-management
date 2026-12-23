extends SceneTree
## Bots for the known problem of each shift (game/sim/shift_problems.gd, ACC-4664). One start (0 to 2) per run:
##   godot --headless --path . --script harness/probes/shift_problem_bots.gd -- <start> [run seeds, 1 when left out]
## Runs: ten shifts by an idle player, a competent one who leaves every problem alone, and a competent one who takes the
## answer that did best on a copy. Pairs: every evening of the competent run once more with each kind and each answer.
const Balance=preload("res://game/sim/economy_balance.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const Card=preload("res://game/ui/shift_problem_card.gd")
const SHIFTS=10

## What the player on the card's button would take: the answer with the most orders on time, then the cheapest.
static func best_answer(model) -> String:
	var problem: Dictionary=Problems.tomorrow(model)
	var best: String=""
	var most: int=-1
	for answer in Card.ANSWERS[problem.kind]:
		var kept: int=Problems.trial(model,answer)
		if kept>most:
			most=kept
			best=answer
	return best

static func worth(model) -> int: return int(model.s.cash)+int(model.s.finance.receivables)

static func play(model) -> void:
	Balance.order_to_target(model,int(model.s.business.sector),16)
	if Problems.record(model).get("now",{}).has("order"): Balance.order_to_target(model,int(model.s.business.sector),18)
	while not model.shift_ended():
		Balance.maintain(model)
		model.tick()

func _initialize() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	var origin: int=int(args[0]) if not args.is_empty() else int(get_script().resource_path.get_file().get_basename().right(1))
	var seeds: int=int(args[1]) if args.size()>1 else 1
	for difficulty in 3:
		for run_seed in range(1,seeds+1):
			for bot in ["idle","leaves it","prepares"]: whole_run(origin,difficulty,run_seed,bot)
		pairs(origin,difficulty)
	quit()

func whole_run(origin: int, difficulty: int, run_seed: int, bot: String) -> void:
	var seen: Array=[]
	var evening=func(model):
		if Problems.tomorrow(model).is_empty(): return
		if bot=="prepares": Problems.choose(model,best_answer(model))
		var next: Dictionary=Problems.tomorrow(model)
		seen.append("%d %s%s" % [int(next.shift),next.kind,":"+next.answer if next.answer!="" else ""])
	var result: Dictionary=Balance.run_campaign(origin,difficulty,"passive" if bot=="idle" else "sensible",false,Callable(),evening,SHIFTS,run_seed)
	var on_time: Array=result.chapters.map(func(chapter): return int(chapter.on_time))
	print("PASS RUN|%d|%d|%d|%s|%d shifts|%d on time from shift 4|cash %d, lowest %d|%s|%s%s" % [origin,difficulty,run_seed,bot,result.shifts,on_time.slice(3).reduce(func(sum,kept): return sum+kept,0),result.end_cash,result.min_cash,str(on_time),", ".join(seen),"|INVALID" if result.invalid else ""])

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
				line+="|%s %d %d %d" % [answer if answer!="" else "leave",next.on_time(),worth(next),int(Problems.result(next).get("late",0))]
			print("PASS PAIR|%d|%d|%d|%s%s" % [origin,difficulty,int(model.s.business.shift)+1,kind,line])
	Balance.run_campaign(origin,difficulty,"sensible",false,Callable(),evening,SHIFTS,1)
