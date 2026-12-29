extends "res://game/ui/desk_page.gd"
## #1597 and #1611: the pages of the safety and quality desk for what no report shows. "Go and see" sends the manager to a place
## while the clock runs; the routine check of the standards takes one person ten minutes; the evening page lists what stayed unseen.

const Visits=preload("res://game/sim/floor_visits.gd")
const Standards=preload("res://game/sim/standards_drift.gd")
const SlowChange=preload("res://game/sim/slow_change.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const PLACES={"machines":"The machines","store":"The store","dock":"The loading dock","handover":"The shift handover","crew":"The crew"}

func desk_title() -> String: return "SAFETY AND QUALITY DESK"

func ways_back() -> void:
	if page!="visits": link(L.t("Go and see"),open).set_meta("way_back",true)
	link(L.t("Safety and quality desk"),main.operations_desk.open_desk).set_meta("way_back",true)

static func fact_text(fact: Dictionary) -> String:
	if fact.kind=="lapse": return L.t(Standards.LAPSES[str(fact.id).get_slice(":",1).to_int()][1])
	return L.f(Visits.SEEN[fact.kind],[L.dynamic(fact.who)])

func clock(minute: int) -> String: return L.dynamic(model().clock_at(minute))

func open() -> void:
	begin("GO AND SEE","visits")
	var lines: Array=[L.t("Some things are in no report. You see them only when you go there, and some of them only at the right moment."),
		L.t("The floor goes on while you walk. Nobody waits for you, and you cannot decide anything on the way.")]
	var held: Dictionary=Visits.book(model())
	if held.has("now"):
		lines.append(L.f("You are on your way: %s. You arrive at %s.",[L.t(PLACES[held.now.place]),clock(int(held.now.arrive))]))
		link(L.t("Walk on (the clock runs)"),walk)
	elif model().shift_ended(): lines.append(L.t("The shift is over. There is nobody left to visit."))
	else:
		lines.append(L.t("If you announce a visit, people have time to tidy up. If you do not, you see an ordinary day, and the crew trusts you a little less."))
		for place in PLACES:
			heading(PLACES[place])
			for announced in [false,true]:
				link(L.f("Go now without a word (%d minutes)" if not announced else "Send word first, then go (%d minutes)",[Visits.WALK[place]]),func(): set_off(place,announced)).set_meta("place",place)
	var today: Array=held.get("visits",[]) if int(held.get("shift",0))==Standards.shift(model()) else []
	if not today.is_empty():
		lines.append("")
		lines.append(L.t("WHAT YOU SAW THIS SHIFT"))
	var offered: Array=[]
	for visit in today:
		lines.append("%s · %s · %s" % [clock(int(visit.minute)),L.t(PLACES[visit.place]),L.t("announced" if visit.announced else "unannounced")])
		if not visit.there: lines.append("  "+L.t("Nobody is handing over now. That can only be seen in the first and the last half hour of a shift."))
		elif visit.seen.is_empty(): lines.append("  "+L.t("Everything is tidy, and everybody has a friendly answer." if visit.announced else "Nothing that the reports do not say as well."))
		for fact in visit.seen:
			lines.append("  • "+fact_text(fact))
			var kind: int=str(fact.id).get_slice(":",1).to_int()
			if fact.kind!="lapse" or fact.id in offered or not Standards.open_lapses(model()).any(func(lapse): return int(lapse.kind)==kind): continue
			offered.append(fact.id)
			link(L.f("Put it right with the crew: %s",[fact_text(fact)]),func(): put_right(kind))
	link(L.t("Routine check of the standards"),open_standards)
	if model().shift_ended(): link(L.t("What the desk never saw"),open_evening)
	ways_back()
	finish(lines)

func put_right(kind: int) -> void:
	Standards.put_right(model(),kind)
	act("Put right together. The crew knows again why it was agreed.",open)

func set_off(place: String, announced: bool) -> void:
	var said: String=Visits.start(model(),place,announced)
	if not Visits.book(model()).has("now"): act(said,open)
	else: walk()

## Lets the clock run until the arrival, then opens this page again. A stop on the way, such as a breakdown, keeps the walk open.
func walk() -> void:
	main.report_panel.hide()
	if not main.running: main.toggle_run()
	main.set_status(L.t("You are on your way. The page opens again when you arrive."))
	while main.running and Visits.book(model()).has("now"): await main.get_tree().process_frame
	if not is_instance_valid(main) or Visits.book(model()).has("now") or model().shift_ended(): return
	if main.running: main.toggle_run()
	open()

func open_standards() -> void:
	begin("STANDARDS CHECK","standards")
	var held: Dictionary=Standards.book(model())
	var lines: Array=[L.t("The crew agreed how the work is done. Small lapses creep in, and each of them looks harmless. No figure shows them."),
		L.f("One person who is free walks through the standards for %d minutes, once a shift.",[Standards.CHECK_MINUTES])]
	if not Standards.applies(model()): lines.append(L.t("On this floor the standards hold by themselves."))
	elif Standards.checked(model()): lines.append(L.t("The standards were checked this shift."))
	elif not model().shift_ended():
		for index in model().s.workers.size():
			if Safety.present(model(),index) and int(model().s.workers[index].job)<0:
				link(L.f("%s checks the standards (%d minutes)",[str(model().s.workers[index].name),Standards.CHECK_MINUTES]),func(): act(Standards.check(model(),index),open_standards))
	lines.append("")
	lines.append(L.t("FOUND SO FAR"))
	var found: Array=held.get("lapses",[]).filter(func(lapse): return lapse.has("closed"))
	if found.is_empty(): lines.append("  "+L.t("Nothing yet."))
	for lapse in found: lines.append("  • "+L.f("%s Began in shift %d, put right in shift %d.",[L.t(Standards.LAPSES[int(lapse.kind)][1]),int(lapse.shift),int(lapse.closed)]))
	var finds: int=held.get("checks",[]).filter(func(entry): return int(entry.found)>=0).size()
	if not held.get("checks",[]).is_empty(): lines.append(L.f("Checks: %d. Lapses found in time: %d. The person who finds one is thanked, not blamed.",[held.checks.size(),finds]))
	for failure in held.get("failures",[]):
		lines.append("")
		lines.append(L.f("Shift %d: %s failed. The drift had begun in shift %d, %d shifts earlier.",[int(failure.shift),L.dynamic(failure.station),int(failure.began),int(failure.shift)-int(failure.began)]))
		lines.append(L.f("No single one of the %d lapses would have done it.",[int(failure.count)]))
	ways_back()
	finish(lines)

const CHANGES={"product":"Customers are moving from one product to another","hurry":"Customers want their orders sooner","suppliers":"Our suppliers are getting slower","nothing":"Nothing is changing, it only looks like it"}

## #1604: the player says what may be changing. The answer is noted and not judged; the coming orders do that.
func open_change() -> void:
	begin("WHAT IS CHANGING?","change")
	var named: Dictionary=SlowChange.book(model()).get("named",{})
	var lines: Array=[L.t("Something may be changing slowly, or nothing at all. Nobody will tell you. The signs are in the reports you read every day: order names, the shift report, the event log.")]
	if not named.is_empty(): lines.append(L.f("In shift %d you said: %s.",[int(named.shift),L.t(CHANGES[named.answer])]))
	for answer in CHANGES: link(L.t(CHANGES[answer]),func(): act(SlowChange.say(model(),answer),open_change))
	ways_back()
	finish(lines)

## The trail of the slow change, for the ending of the campaign: every shift, every sign, and what the player said when.
static func trail(model) -> String:
	var rows: Array=SlowChange.book(model).get("rows",[])
	if rows.is_empty() or int(rows.back().shift)<SlowChange.BEGINS: return ""
	var lines: Array=[L.t("THE SLOW CHANGE"),L.f("Little by little your customers moved to another product. It began in shift %d, and nobody announced it.",[SlowChange.BEGINS])]
	for row in rows: lines.append("• "+L.f("Shift %d: %d of %d orders were for %s.",[int(row.shift),int(row.count),int(row.of),L.job(row.name)])+(" "+L.t("A customer asked about it.") if row.asked else ""))
	var named: Dictionary=SlowChange.book(model).get("named",{})
	if named.is_empty(): lines.append(L.t("You never said what you thought was changing. The first signs were there all the same."))
	elif named.answer==SlowChange.RIGHT: lines.append(L.f("You named it in shift %d, %d shifts after it began. From then on the wanted product sold for %d%% more.",[int(named.shift),int(named.shift)-SlowChange.BEGINS,SlowChange.BETTER_PERCENT]))
	else: lines.append(L.f("In shift %d you said: %s. The orders said something else.",[int(named.shift),L.t(CHANGES[named.answer])]))
	return "\n".join(lines)

## The evening page: what was there all the same.
func open_evening() -> void:
	begin("WHAT THE DESK NEVER SAW","unseen")
	var missed: Array=Visits.missed(model())
	var seen: int=Visits.seen_ids(model()).size()
	var lines: Array=[L.f("You saw %d such things yourself this shift.",[seen]) if seen>0 else L.t("You saw nothing of the kind yourself this shift.")]
	lines.append(L.t("There was nothing else that a visit would have shown.") if missed.is_empty() else L.t("This was there to see, and no report said so:"))
	for fact in missed: lines.append("  • %s: %s" % [L.t(PLACES[fact.place]),fact_text(fact)])
	if not missed.is_empty(): lines.append(L.t("Nobody can see everything. Which of these would you have wanted to know, and where would you go tomorrow?"))
	lines.append_array(preload("res://game/ui/message_page.gd").evening_lines(model()))
	link(L.t("See the shift report"),main.report_dialogs.show_report)
	ways_back()
	finish(lines)
