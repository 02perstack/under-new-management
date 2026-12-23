extends "res://game/ui/desk_page.gd"
## #543: AGREE AN ADJUSTED WORK WINDOW, opened from the roster board. A colleague asks for protected time next
## shift and the player may propose another time. Both are planned against the same work before anyone agrees, and
## only a time that the colleague and a representative both accept is reserved. The player records their answers:
## the game never decides or infers what either person wants.

const People=preload("res://game/sim/people.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const PRACTICE="time-that-was-promised" ## the played negotiation, in which the other side answers for itself
const START_STEP=20
const LENGTHS=[20,40,60,120]
const ANSWERS=["not asked yet","agrees","does not agree"]
const OPTIONS=["the time asked for","the other time"]
const REASONS={
	"distinct_representative_required":"Choose a representative who is someone else on the crew.",
	"consultation_open":"Both people must agree first. Nothing is reserved.",
	"coverage_gap":"The crew cannot cover next shift's work with that time away. Propose another time.",
}

var back: Callable
var worker: int=0
var representative: int=1
var starts: Array=[0,120]       ## minutes into next shift: the time asked for, the other time
var lengths: Array=[40,40]
var choice: int=0
var answers: Array=[0,0]        ## what the colleague and the representative said about `choice`

func window(option: int) -> Array:
	var start: int=int(People.next_shift_window(model())[0])+int(starts[option])
	return [start,start+int(lengths[option])]

## A changed proposal is a new question, so earlier answers no longer count.
func ask_again() -> void:
	answers=[0,0]
	open()

func next_person(current: int, skip: int) -> int:
	var crew: Array=range(model().s.workers.size()).filter(func(index): return index!=skip and not model().s.workers[index].has("departed"))
	return crew[(crew.find(current)+1)%crew.size()] if not crew.is_empty() else -1

func plan_text(plan: Dictionary) -> String:
	var overtime: int=0
	var short: int=0
	for row in plan.rows:
		overtime+=int(row.overtime)
		short+=int(row.gap)
	return L.f("%s · %dm overtime · %dm short",[L.t("within qualified coverage") if plan.within_coverage else L.t("coverage gap"),overtime,short])

func open(note: String="") -> void:
	if worker<0 or worker>=model().s.workers.size() or model().s.workers[worker].has("departed"): worker=next_person(-1,-1)
	if representative==worker or representative<0 or representative>=model().s.workers.size() or model().s.workers[representative].has("departed"): representative=next_person(-1,worker)
	begin("ADJUSTED WORK WINDOW","roster")
	var demand: Dictionary=main.people_surface.labour_demand()
	var lines: Array=[L.t("ADJUSTED WORK WINDOW")]
	if not note.is_empty(): lines.append(note)
	lines.append(L.t("A colleague asks for protected time next shift. They do not have to say why. Compare it with another time, then ask both people."))
	lines.append(L.t("You record their answers: talk it through or let someone play each part. The game does not decide for them."))
	lines.append("")
	var review: Dictionary=People.adjustment_options(model(),worker,window(0),window(1),demand)
	if review.has("error"): lines.append(L.dynamic(str(review.error)))
	else:
		lines.append(L.f("NEXT SHIFT'S WORK · %s",[L.t(main.people_surface.DEMANDS[main.people_surface.demand].name)]))
		lines.append("  "+L.f("No protected time: %s",[plan_text(review.baseline)]))
		for option in 2:
			lines.append("  "+L.f("%s, %dm–%dm: %s · %s can still work %dm",[L.t(["Asked for","Other time"][option]),window(option)[0],window(option)[1],plan_text(review.options[option].plan),worker_name(worker),int(review.options[option].available)]))
	var held: Array=model().s.workers[worker].get("reserved_work",[]) if worker>=0 else []
	if not held.is_empty():
		lines.append("")
		lines.append(L.f("RESERVED TIME · %s",[worker_name(worker)]))
	for entry in held: lines.append("  "+L.f("reserved %dm–%dm: %s",[int(entry.start),int(entry.end),L.dynamic(str(entry.reason))]))
	link(L.f("Colleague: %s (change)",[worker_name(worker)]),func():
		worker=next_person(worker,-1)
		ask_again())
	link(L.f("Representative: %s (change)",[worker_name(representative)]),func():
		representative=next_person(representative,worker)
		ask_again())
	for option in 2:
		var key: int=option
		link(L.f(["Asked for: starts at minute %d (change)","Other time: starts at minute %d (change)"][key],[window(key)[0]]),func():
			starts[key]=int(starts[key])+START_STEP if int(starts[key])+START_STEP+int(lengths[key])<=model().SHIFT_LENGTH else 0
			ask_again())
		link(L.f(["Asked for: lasts %d minutes (change)","Other time: lasts %d minutes (change)"][key],[int(lengths[key])]),func():
			lengths[key]=LENGTHS[(LENGTHS.find(int(lengths[key]))+1)%LENGTHS.size()]
			starts[key]=mini(int(starts[key]),model().SHIFT_LENGTH-int(lengths[key]))
			ask_again())
	link(L.f("Ask both about: %s (change)",[L.t(OPTIONS[choice])]),func():
		choice=1-choice
		ask_again())
	for person in 2:
		var who: int=person
		link(L.f("%s: %s (change)",[worker_name([worker,representative][who]),L.t(ANSWERS[answers[who]])]),func():
			answers[who]=(int(answers[who])+1)%ANSWERS.size()
			open())
	link(L.t("Reserve the agreed time"),func(): agree(demand))
	link(L.t("Practise it first: a negotiation in which the others answer (draft, not reviewed)"),func(): RoleDayUi.show_day(main,PRACTICE,[],func(): CasesUi.show_list(main)))
	if back.is_valid(): link(L.t("Back to roster board"),back)
	finish(lines)

func agree(demand: Dictionary) -> void:
	var result: Dictionary=People.accept_adjustment(model(),worker,representative,window(0),window(1),demand,choice,answers[0]==1,answers[1]==1)
	var reason: String=str(result.get("reason",""))
	if reason=="coverage_gap" and not result.review.baseline.within_coverage: reason="Next shift's work is not covered even without this. Close the gap on the roster board first."
	var said: String=L.f("Agreed: %s has protected time %dm–%dm. %s spoke for the crew.",[worker_name(worker),int(result.window[0]),int(result.window[1]),worker_name(representative)]) if result.ok else L.dynamic(str(REASONS.get(reason,reason)))
	main.answer("" if result.ok else said,said)
	main.refresh()
	if result.ok: answers=[0,0]
	open(said)
