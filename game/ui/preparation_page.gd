extends "res://game/ui/desk_page.gd"
## Epic #1516: BEFORE THE SHIFT, the pages on which the manager prepares a shift with the crew (shift_preparation.gd).
## Opened from the morning page, the shift huddle and the People desk; the evening report repeats what came of it.

const Prep=preload("res://game/sim/shift_preparation.gd")

func desk_title() -> String: return "PEOPLE DESK"

func back() -> void:
	if page!="preparation": link(L.t("Back to before the shift"),open)
	link(L.t("People desk"),func(): main.people_surface.open_desk())
	link(L.t("Close"),func(): main.report_panel.hide())

func names(people: Array) -> String:
	return ", ".join(people.map(func(at): return worker_name(int(at))))

func done(result: String, changed: bool, reopen: Callable) -> void:
	main.answer("" if changed else result,result)
	main.refresh()
	reopen.call(result)

## Runs one command of the model and shows its answer on the page it came from.
func command(action: Callable, reopen: Callable) -> void:
	var before: int=model().s.hash()
	var result: String=action.call()
	done(result,model().s.hash()!=before,reopen)

## BEFORE THE SHIFT. preparation_page.gd:open
func open(note: String="") -> void:
	begin("BEFORE THE SHIFT","preparation")
	var lines: Array=[L.f("BEFORE THE SHIFT · shift %d · %s",[Prep.shift(model()),model().clock_at(int(model().s.minute))])]
	if not note.is_empty(): lines.append(L.dynamic(note))
	var no: String=Prep.opening_refusal(model())
	lines.append(L.t("A few minutes now are cheaper than an hour later. Whoever talks with you is off the floor for that time, and still paid.") if no.is_empty() else L.t(no))
	var today: Array=summary(model())
	if not today.is_empty(): lines.append(L.t("THIS SHIFT")+"\n"+"\n".join(today))
	link(L.t("Imagine that the shift has failed"),show_failure)
	back()
	finish(lines)

## What the preparations of this shift came to, for the overview and for the evening report.
static func summary(sim) -> Array:
	var lines: Array=[]
	var failure: Dictionary=Prep.today(sim,"failures")
	if not failure.is_empty(): lines.append(failure_line(sim,failure))
	return lines

# ---------------------------------------------------------------- the failure imagined first (#1717)

static func person(sim, at: int) -> String: return str(sim.s.workers[at].name)

static func order(at: int) -> String: return L.f("Order %02d",[at+1])

static func machine_of(sim, reason: Dictionary) -> String:
	var at: int=int(reason.ref)
	return L.dynamic(sim.station_name(sim.s.stations[at])) if at<sim.s.stations.size() and int(sim.s.stations[at].kind)==int(reason.step) else L.t(sim.TYPES[int(reason.step)])

static func reason_text(sim, reason: Dictionary) -> String:
	var a: int=int(reason.a)
	var b: int=int(reason.b)
	match reason.kind:
		"machine":
			if reason.sure=="known": return L.f("%s was broken all day.",[machine_of(sim,reason)])
			return L.f("%s broke down. It has worked %d minutes since its last service, and it can fail after %d minutes.",[machine_of(sim,reason),a,b])
		"away":
			if a==0: return L.f("%s was not here. Nobody else can run %s.",[person(sim,int(reason.ref)),L.t(sim.TYPES[int(reason.step)])])
			return L.f("%s was not here, and %d other(s) had to run %s.",[person(sim,int(reason.ref)),a,L.t(sim.TYPES[int(reason.step)])])
		"material": return L.f("%s ran out. The waiting orders need %d, and we have or expect %d.",[L.t(sim.MATERIALS[int(reason.ref)]),a,b])
		"late":
			if a<0: return L.f("%s was late. The forecast ends %d minutes after its promise.",[order(int(reason.ref)),-a])
			return L.f("%s was late. The forecast leaves it %d minutes to spare.",[order(int(reason.ref)),a])
		"rework": return L.f("An order came back from the last check. %d order(s) today need a complex setup.",[a])
	return ""

static func action_text(sim, reason: Dictionary, plan: Dictionary) -> String:
	var cost: String=L.money(int(plan.cost))
	match plan.action:
		"service": return L.f("Service %s now: %s, and it stands for %d minutes",[machine_of(sim,reason),cost,int(plan.value)])
		"repair": return L.f("Start the repair of %s with the part on the shelf: %d minutes",[machine_of(sim,reason),int(plan.value)])
		"spare": return L.f("Order a spare part for %s: %s",[machine_of(sim,reason),cost])
		"train": return L.f("Teach %s to run %s: %s and 30 minutes",[person(sim,int(plan.value)),L.t(sim.TYPES[int(reason.step)]),cost])
		"buy": return L.f("Buy one lot of %s: %s",[L.t(sim.MATERIALS[int(reason.ref)]),cost])
		"policy": return L.t("Take the orders by due date: free")
		"cap": return L.f("Work on fewer orders at once, %d instead of %d: free",[int(plan.value),int(plan.value)+1])
		"later": return L.f("Ask the customer for %s instead: %s less",[sim.clock_at(int(plan.value)),cost])
		"coach": return L.f("Let an Assembly worker show the setup first: %d minutes",[int(plan.value)])
	return ""

static func failure_line(sim, record: Dictionary) -> String:
	var chosen: Dictionary=record.reasons[int(record.choice)] if int(record.choice)>=0 else {}
	var lines: Array=[]
	if record.judged:
		var real: Array=record.reasons.filter(func(reason): return reason.happened)
		lines.append(L.t("None of the reasons that the crew named came true.") if real.is_empty() else L.t("Came true:")+" "+" ".join(real.map(func(reason): return "%s (%s)" % [L.t(SHORT[reason.kind]),person(sim,int(reason.who))])))
		if not chosen.is_empty():
			lines.append(L.f("Your precaution was against %s, and it cost %s. Ask %s first how it went.",[L.t(SHORT[chosen.kind]),L.money(int(record.cost)),person(sim,int(chosen.who))]))
			lines.append(L.t("The reason came true all the same.") if chosen.happened else L.t("It did not come true. Nobody can say whether that was your precaution or luck."))
	elif chosen.is_empty(): lines.append(L.f("The crew named %d reasons why this shift could fail. No precaution is taken yet.",[record.reasons.size()]))
	else: lines.append(L.f("One precaution is taken, against %s. %s watches it today.",[L.t(SHORT[chosen.kind]),person(sim,int(chosen.who))]))
	return " ".join(lines)

const SHORT={"machine":"a machine that breaks down","away":"somebody who is missing","material":"material that runs out","late":"an order with too little time","rework":"a setup that fails the check"}
const SURE={"known":"known","guessed":"guessed","hoped":"only hoped against"}

## THE SHIFT HAS FAILED. preparation_page.gd:show_failure
func show_failure(note: String="") -> void:
	begin("THE SHIFT HAS FAILED","failure")
	var lines: Array=[L.t("Suppose that it is evening and that this shift has failed. Why?")]
	if not note.is_empty(): lines.append(L.dynamic(note))
	var record: Dictionary=Prep.today(model(),"failures")
	if record.is_empty():
		var no: String=Prep.opening_refusal(model())
		if no.is_empty():
			lines.append(L.f("Everybody whom you ask names one reason from their own place. That takes %d minutes each, away from the floor.",[Prep.ASK_MINUTES]))
			link(L.t("Ask the crew for reasons"),func(): command(func(): return Prep.ask(model()),show_failure))
		else: lines.append(L.t(no))
	else:
		lines.append(L.f("%d person-minutes away from the floor.",[int(record.minutes)]))
		for at in record.reasons.size():
			var reason: Dictionary=record.reasons[at]
			var tail: String="" if not record.judged else " · "+(L.t("CAME TRUE") if reason.happened else L.t("did not happen"))
			lines.append("%s %s: %s [%s]%s" % ["[x]" if at==int(record.choice) else "[ ]",person(model(),int(reason.who)),reason_text(model(),reason),L.t(SURE[reason.sure]),tail])
		if record.judged or int(record.choice)>=0: lines.append(failure_line(model(),record))
		elif Prep.opening_refusal(model()).is_empty():
			lines.append(L.t("Known is so already. Guessed has a number behind it. Only hoped against: nothing points to it, and nothing stands in its way."))
			lines.append(L.t("Which reason is the most likely? You can take one precaution. The others stay open."))
			for at in record.reasons.size():
				var reason: Dictionary=record.reasons[at]
				var plan: Dictionary=Prep.precaution(model(),reason)
				if plan.is_empty(): lines.append(L.f("Nothing cheap helps now against %s.",[L.t(SHORT[reason.kind])]))
				else: link(action_text(model(),reason,plan),func(): command(func(): return Prep.choose(model(),at),show_failure))
		else: lines.append(L.t("The work has started without a precaution. The evening shows which reason came true."))
	var earlier: Array=Prep.read(model()).get("failures",[]).filter(func(each): return int(each.shift)<Prep.shift(model()))
	if not earlier.is_empty(): lines.append(L.t("EARLIER SHIFTS"))
	for each in earlier.slice(-5): lines.append(L.f("Shift %d",[int(each.shift)])+" · "+failure_line(model(),each))
	back()
	finish(lines)
