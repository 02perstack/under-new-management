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
	link(L.t("Hear the plan said back"),show_repeat)
	link(L.t("Agree a signal to stop"),show_signal)
	back()
	finish(lines)

## What the preparations of this shift came to, for the overview and for the evening report.
static func summary(sim) -> Array:
	var lines: Array=[]
	var failure: Dictionary=Prep.today(sim,"failures")
	if not failure.is_empty(): lines.append(failure_line(sim,failure))
	var said: Dictionary=Prep.today(sim,"repeats")
	if not said.is_empty(): lines.append(repeat_line(sim,said))
	var agreed: Dictionary=Prep.today(sim,"signals")
	if not agreed.is_empty(): lines.append(signal_line(sim,agreed))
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

# ---------------------------------------------------------------- the plan said back (#1723)

var listeners: Array=[] ## the two who say the plan back

const HEARD={"right":"as planned","wrong":"heard differently","open":"not in the plan","mended":"put right"}
const AGAIN={"first":"Say again which order goes first","limit":"Say again how many orders we work on at once","who":"Settle who runs which step","after":"Show who waits for whose work","stop":"Tell them the stop signal"}
const ABOUT={"first":"which order goes first","limit":"how many orders we work on at once","who":"who runs which step","after":"who waits for whose work","stop":"when we stop"}

## One point in the words of the person who says it back: what the plan says, or what they made of it.
static func said_text(sim, row: Dictionary, told: int) -> String:
	var step: String=L.t(sim.TYPES[int(row.step)])
	match row.key:
		"first": return L.f("%s goes first.",[order(told)])
		"limit": return L.f("We work on %d orders at once, no more.",[told])
		"who":
			if told<0: return L.f("Whoever is free runs %s.",[step])
			return L.f("I run %s.",[step]) if told==int(row.who) else L.f("%s runs %s.",[person(sim,told),step])
		"after":
			if told==-2: return L.t("Nobody waits for my work.")
			return L.t("After me the order goes to the customer.") if told<0 else L.f("After me, %s waits for my work.",[L.t(sim.TYPES[told])])
	var agreed: Dictionary=Prep.today(sim,"signals")
	return L.t("I know when we stop.") if agreed.is_empty() else L.f("We stop when this happens: %s.",[signal_text(sim,agreed.kind,int(agreed.value))])

static func repeat_row(sim, row: Dictionary) -> String:
	var text: String=said_text(sim,row,int(row.value))
	if row.heard=="wrong": text=said_text(sim,row,int(row.other))+" "+L.f("The plan says: %s",[text])
	elif row.heard=="open": text=L.t("Nobody told me when we stop.") if row.key=="stop" else L.f("Nobody told me who runs %s.",[L.t(sim.TYPES[int(row.step)])])
	elif row.heard=="mended" and row.key=="who" and int(row.value)<0: text=said_text(sim,row,sim.preferred_worker(int(row.step)))
	return "  [%s] %s" % [L.t(HEARD[row.heard]),text]

static func repeat_line(sim, record: Dictionary) -> String:
	var missed: Array=Prep.gaps(record)
	var line: String=L.f("%s said the plan back.",[" + ".join(record.people.map(func(at): return person(sim,int(at))))])
	if record.corrected!="": line+=" "+L.f("You put one point right: %s.",[L.t(ABOUT[record.corrected])])
	return line+" "+(L.t("No gap is left.") if missed.is_empty() else L.f("Still open: %s.",[", ".join(missed.map(func(key): return L.t(ABOUT[key])))]))

## THE PLAN SAID BACK. preparation_page.gd:show_repeat
func show_repeat(note: String="") -> void:
	begin("THE PLAN SAID BACK","repeat")
	var lines: Array=[L.t("Do not ask whether everybody understood. Let two people say the plan in their own words. Their gaps are the gaps in your plan.")]
	if not note.is_empty(): lines.append(L.dynamic(note))
	var record: Dictionary=Prep.today(model(),"repeats")
	var no: String=Prep.opening_refusal(model())
	if record.is_empty() and no.is_empty(): repeat_form(lines)
	elif record.is_empty(): lines.append(L.t(no))
	else:
		lines.append(L.f("%d person-minutes away from the floor.",[int(record.minutes)]))
		for at in record.people:
			lines.append(person(model(),int(at)))
			for row in record.said: if int(row.who)==int(at): lines.append(repeat_row(model(),row))
		var missed: Array=Prep.gaps(record)
		if record.corrected!="": lines.append(repeat_line(model(),record))
		elif missed.is_empty(): lines.append(L.t("No gap is left."))
		elif no.is_empty():
			lines.append(L.t("There is time to put one point right. It takes a minute for everybody who missed it, and what they have said themselves stays with them."))
			for each in missed:
				var key: String=each
				if key=="stop" and Prep.today(model(),"signals").is_empty(): link(L.t("The plan has no stop signal yet: agree one"),show_signal)
				else: link(L.t(AGAIN[key]),func(): command(func(): return Prep.correct(model(),key),show_repeat))
		else: lines.append(repeat_line(model(),record))
	var earlier: Array=Prep.read(model()).get("repeats",[]).filter(func(each): return int(each.shift)<Prep.shift(model()))
	if not earlier.is_empty(): lines.append(L.t("EARLIER SHIFTS"))
	for each in earlier.slice(-5): lines.append(L.f("Shift %d",[int(each.shift)])+" · "+repeat_line(model(),each))
	back()
	finish(lines)

func repeat_form(lines: Array) -> void:
	var here: Array=Prep.speakers(model())
	if here.size()<2:
		lines.append(L.t("Two people must be here for this."))
		return
	if listeners.size()!=2 or not listeners.all(func(at): return at in here): listeners=here.slice(0,2)
	lines.append(L.f("%s and %s say it back. The list starts with those who have the least to go on, because a senior's answer would only be repeated. It takes %d minutes each.",[worker_name(listeners[0]),worker_name(listeners[1]),Prep.REPEAT_MINUTES]))
	if here.size()>2:
		for place in 2:
			link(L.f("Somebody else instead of %s",[worker_name(listeners[place])]),func():
				var next: int=here.find(listeners[place])
				while here[next] in listeners: next=(next+1)%here.size()
				listeners[place]=here[next]
				show_repeat())
	link(L.t("Let them say the plan"),func(): command(func(): return Prep.repeat_plan(model(),listeners.duplicate()),show_repeat))

# ---------------------------------------------------------------- the signal to stop (#1720)

var plan: String="floor"
var kind: String="late"
var value: int=2
var holder: int=-1
var everybody: bool=false

static func plan_text(sim, id: String) -> String:
	if id=="floor": return L.f("the way we run the floor (WIP limit %d, dispatch by %s, crew plan)",[int(sim.s.cap),L.t(sim.s.policy)])
	return L.f("the operating rule for %s",[L.t(sim.MATERIALS[int(id.get_slice(":",1))])])

static func signal_text(sim, id: String, number: int) -> String:
	match id:
		"late": return L.f("%d order(s) of this shift are late",[number])
		"cash": return L.f("cash falls below %s",[L.money(number)])
		"behind": return L.f("fewer than %d order(s) are delivered by %s",[number,sim.clock_at(sim.shift_start()+Prep.TURNING_POINT)])
		"rework": return L.f("%d order(s) come back from the last check",[number])
		"broken": return L.t("a machine breaks down")
	return L.t("a machine is stopped for safety")

static func signal_line(sim, record: Dictionary) -> String:
	var lines: Array=[L.f("Stop signal, held by %s: %s.",[person(sim,int(record.holder)),signal_text(sim,record.kind,int(record.value))])]
	var gap: int=int(record.stopped)-int(record.reached)
	match record.state:
		"open": lines.append(L.t("It has not come yet.") if int(record.reached)<0 else L.f("It came at %s, and the plan still runs.",[sim.clock_at(int(record.reached))]))
		"unused": lines.append(L.t("It never came. You did not have to stop."))
		"short": lines.append(L.f("It came at %s, and the shift ended before you had to choose.",[sim.clock_at(int(record.reached))]))
		"kept": lines.append(L.f("It came at %s and you stopped %d minutes later. You kept your word.",[sim.clock_at(int(record.reached)),gap]))
		"late": lines.append(L.f("It came at %s. You stopped, but only %d minutes later.",[sim.clock_at(int(record.reached)),gap]))
		"broken": lines.append(L.f("It came at %s and you went on. %d people heard you promise otherwise.",[sim.clock_at(int(record.reached)),record.told.size()]))
	return " ".join(lines)

## THE SIGNAL TO STOP. preparation_page.gd:show_signal
func show_signal(note: String="") -> void:
	begin("THE SIGNAL TO STOP","signal")
	var lines: Array=[L.t("Decide now what will end the plan. Later there will always be a reason to go on.")]
	if not note.is_empty(): lines.append(L.dynamic(note))
	var record: Dictionary=Prep.today(model(),"signals")
	if not record.is_empty(): signal_agreed(record,lines)
	elif not model().s.has("business") or model().shift_ended(): lines.append(L.t("Agree a stop signal in an open shift."))
	else: signal_form(lines)
	var earlier: Array=Prep.read(model()).get("signals",[]).filter(func(each): return int(each.shift)<Prep.shift(model()))
	if not earlier.is_empty(): lines.append(L.t("EARLIER SHIFTS"))
	for each in earlier.slice(-5): lines.append(L.f("Shift %d",[int(each.shift)])+" · "+signal_line(model(),each))
	back()
	finish(lines)

func signal_agreed(record: Dictionary, lines: Array) -> void:
	if record.state!="open" or int(record.reached)<0:
		lines.append(signal_line(model(),record))
		lines.append(L.f("It ends %s. Heard by: %s.",[plan_text(model(),record.plan),names(record.told)]))
		if record.state=="open": lines.append(L.t("You will be reminded when it comes. You cannot move it before the shift ends."))
		elif int(record.stopped)>=0 and record.plan=="floor" and model().s.get("release_paused",false): lines.append(L.t("No new order goes to the floor. When you have a new plan, let orders in again under Business."))
		return
	lines.append(L.f("%s: \"This is the signal we agreed: %s.\"",[worker_name(int(record.holder)),signal_text(model(),record.kind,int(record.value))]))
	lines.append(L.t("Would you start this plan today, if it did not run yet? What it has cost so far is spent either way, so it is not shown here."))
	lines.append(L.f("You keep your word if you stop before %s: hold back new orders, or change the plan itself.",[model().clock_at(int(record.reached)+Prep.GRACE_MINUTES)]) if record.plan=="floor" else L.f("You keep your word if you switch the rule off before %s.",[model().clock_at(int(record.reached)+Prep.GRACE_MINUTES)]))
	link(L.t("Stop the plan now"),func(): command(func(): return Prep.stop_plan(model()),show_signal))
	link(L.t("Go on all the same"),func(): main.report_panel.hide())

func signal_form(lines: Array) -> void:
	var running: Array=Prep.plans(model())
	if running.is_empty():
		lines.append(L.t("No plan is running: new orders are held back and no operating rule is on."))
		return
	if plan not in running: plan=running[0]
	if value not in Prep.SIGNALS[kind]: value=Prep.SIGNALS[kind][0]
	var here: Array=Prep.crew(model())
	if holder not in here: holder=here[0] if not here.is_empty() else -1
	lines.append(L.f("This ends %s.",[plan_text(model(),plan)]))
	lines.append(L.f("The signal: %s.",[signal_text(model(),kind,value)]))
	lines.append(L.f("%s holds it and says so when it comes. You cannot move it before the shift ends.",[worker_name(holder)]))
	lines.append(L.t("The whole crew hears it. A kept word is worth more then, and a broken one costs more.") if everybody else L.t("Nobody else hears it."))
	if running.size()>1: link(L.t("Another plan"),func():
		plan=running[(running.find(plan)+1)%running.size()]
		show_signal())
	link(L.t("Another signal"),func():
		var all: Array=Prep.SIGNALS.keys()
		kind=all[(all.find(kind)+1)%all.size()]
		show_signal())
	if Prep.SIGNALS[kind].size()>1: link(L.t("Another number"),func():
		var numbers: Array=Prep.SIGNALS[kind]
		value=numbers[(numbers.find(value)+1)%numbers.size()]
		show_signal())
	link(L.t("Another holder"),func():
		holder=here[(here.find(holder)+1)%here.size()]
		show_signal())
	link(L.t("Tell only the holder") if everybody else L.t("Tell the whole crew"),func():
		everybody=not everybody
		show_signal())
	link(L.t("Agree this signal"),func(): command(func(): return Prep.set_signal(model(),plan,kind,value,holder,everybody),show_signal))
