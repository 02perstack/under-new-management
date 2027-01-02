extends "res://game/ui/desk_page.gd"
## #544: the PUBLIC CRISIS pages of the safety and quality desk: the records system outage and its paper slips, the
## questions people outside ask about real events in the save, and what is left before the business has recovered.

const Crisis=preload("res://game/sim/public_crisis.gd")
const Recall=preload("res://game/sim/recall_notice.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const People=preload("res://game/sim/people.gd")
const Manual=preload("res://game/sim/manual_work.gd")
const Neighbours=preload("res://game/sim/neighbours.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const DRAFT="Draft: nobody who does this work has reviewed it. Fictional game rules, not legal or professional advice."
const OUTAGE_MINUTES=60
const OPINIONS={"friendly":"friendly","watchful":"watchful","upset":"upset"}
const ANSWER_NAMES={"facts":"Say what the records show","unknown":"Say what is not known and promise an update","claim":"Give a firm assurance","decline":"Decline to answer"}
const STATE_NAMES={"said":"on the record","open":"waiting to be checked","held":"the records agree","contradicted":"the records say otherwise","due":"the promised update is due","closed":"followed up"}

func desk_title() -> String:
	return "SAFETY AND QUALITY DESK"

func s() -> Dictionary:
	return main.model.s

## A small window folds the page to its first line, so that line carries the draft mark too.
func headed(text: String) -> String:
	return L.f("%s · draft, not reviewed",text)

func desk_links() -> void:
	if page!="crisis": link(L.t("Public crisis"),open).set_meta("way_back",true)
	link(L.t("Safety and quality desk"),main.operations_desk.open_desk).set_meta("way_back",true)

func open() -> void:
	begin("PUBLIC CRISIS","crisis")
	var lines: Array=[headed(L.f("PUBLIC CRISIS · minute %d",int(s().minute))),L.t(DRAFT),""]
	var waiting: int=Crisis.topics(model()).filter(func(topic): return Crisis.has_question(model(),topic)).size()
	lines.append(L.t("Nobody outside is asking anything now.") if waiting==0 else L.f("Questions from outside waiting for an answer: %d",waiting))
	lines.append("")
	lines.append(L.t("BACK TO NORMAL"))
	var steps: Array=Crisis.recovery(model())
	if steps.is_empty(): lines.append("  "+L.t("No serious event to recover from."))
	for step in steps: lines.append("  "+L.f("%s · %s",[L.t("done") if step.done else L.t("still to do"),L.f(step.text,step.values)]))
	if not steps.is_empty(): lines.append("  "+L.t("Each step is read from the records. Time and money do not tick it off."))
	link(L.t("Records system outage"),show_records)
	link(L.t("Questions from outside"),show_questions)
	if model().is_business(): link(L.t("The neighbours"),show_neighbours)
	desk_links()
	finish(lines)

## Where an alert leads: a statement by its number, or the outage page for a negative one.
func open_alert(index: int) -> void:
	var said: Array=Crisis.statements(s())
	if index>=0 and index<said.size(): show_topic(said[index].kind,int(said[index].ref))
	elif index==Crisis.MANUAL_PAGE: show_manual()
	else: show_records()

# ---------------------------------------------------------------- records system outage

func show_records() -> void:
	begin("RECORDS SYSTEM OUTAGE","crisis_records")
	var lines: Array=[headed(L.t("RECORDS SYSTEM OUTAGE · orders, lots and labels cannot be looked up")),L.t(DRAFT),""]
	lines.append(L.t("Stop: no order starts and none ships. Work already on the floor goes on."))
	lines.append(L.f("Paper: orders start one at a time and finished orders ship, at %s a minute. Each start and each shipment leaves a slip. Afterwards somebody leaves the floor for %d minutes a slip to enter them, and an order started on paper cannot ship before that.",[L.money(Maintenance.FALLBACK_COST),Crisis.SLIP_MINUTES]))
	lines.append(L.f("Somebody who is sure of the paper way needs %d minutes a slip, and while such a person is at work an order can start every minute.",[Manual.SLIP_MINUTES.sure]))
	lines.append("")
	if s().has("business"): link(L.t("Work without the system"),show_manual)
	var found: Array=Crisis.outages(s())
	if found.is_empty(): lines.append(L.t("The records system is working."))
	if found.all(func(event): return event.state=="recovered"):
		link(L.f("Records system goes down now for %d minutes: stop starting and shipping",OUTAGE_MINUTES),func(): start("shift_work"))
		link(L.f("Records system goes down now for %d minutes: work on paper",OUTAGE_MINUTES),func(): start("manual_fallback"))
		link(L.t("Compare the answers on copies of this floor"),func(): compare(lines))
	for event in found:
		var id: int=int(event.id)
		var slips: Array=event.get("slips",[])
		lines.append(L.f("Outage %d · minute %d to %d · %s · %s",[id,int(event.start),int(event.end),L.t(event.state),L.t({"manual_fallback":"on paper","shift_work":"starting and shipping stopped","controlled_shutdown":"everything stopped"}[event.response])]))
		if not slips.is_empty(): lines.append("  "+L.f("Orders on paper slips: %s",", ".join(slips.map(func(order): return "%02d" % (int(order)+1)))))
		if event.has("entry"): lines.append("  "+(L.f("%s entered the slips by minute %d.",[writer(int(event.entry.by)),int(event.entry.until)]) if Crisis.caught_up(s(),event) else L.f("%s is entering the slips until minute %d.",[writer(int(event.entry.by)),int(event.entry.until)])))
		var running: bool=event.state in ["scheduled","active"]
		if running and event.response=="shift_work": link(L.f("Outage %d: start working on paper",id),func(): act(Crisis.respond(model(),id,"manual_fallback"),show_records))
		if running and event.response=="manual_fallback": link(L.f("Outage %d: stop starting and shipping",id),func(): act(Crisis.respond(model(),id,"shift_work"),show_records))
		if event.state!="ended": continue
		if not slips.is_empty() and not event.has("entry"):
			var who: int=Crisis.clerk(model())
			for index in ([who]+range(s().workers.size()).filter(func(i): return i!=who)):
				if index<0 or s().workers[index].has("departed") or not Safety.present(model(),index): continue
				var by: int=index
				link(L.f("%s enters the slips (%d minutes away from the floor)",[worker_name(by),slips.size()*Manual.slip_minutes(model(),by)]),func(): act(Crisis.enter_slips(model(),id,by),show_records))
		elif Crisis.caught_up(s(),event):
			var boss: int=main.operations_desk.person(func(index): return Safety.has_authority(model(),index))
			link(L.f("Outage %d: check the records and close it (%s)",[id,worker_name(boss)]),func(): act(Maintenance.recover(model(),id,boss),show_records))
	desk_links()
	finish(lines)

func writer(by: int) -> String: return worker_name(by) if by>=0 else L.t("Someone now at another site")

func start(response: String) -> void:
	act(Maintenance.disrupt(model(),"systems",int(s().minute),OUTAGE_MINUTES,response),show_records)

## Copies of this floor under each answer, for the outage and the hour after it. Nothing happens to the real floor.
func compare(lines: Array) -> void:
	var rows: Dictionary=Maintenance.compare_responses(model(),"systems",int(s().minute),OUTAGE_MINUTES,OUTAGE_MINUTES*2)
	if rows.has("error"):
		act(rows.error,show_records)
		return
	lines=lines.duplicate()
	lines.append("")
	lines.append(L.f("COPIES OF THIS FLOOR · the next %d minutes",OUTAGE_MINUTES*2))
	for answer in ["shift_work","manual_fallback"]:
		var row: Dictionary=rows[answer]
		lines.append("  "+L.f("%s: %d orders started, %d delivered, %d of them on time, cash %s",[L.t("Stop starting and shipping" if answer=="shift_work" else "Work on paper"),int(row.released),int(row.completed),int(row.on_time),L.signed_money(roundi(row.cash))]))
	main.report_text.text="\n".join(lines)
	main.report_dialogs.open_detail_report()

# ---------------------------------------------------------------- practice without the system (#1734)

func show_manual() -> void:
	begin("WORK WITHOUT THE SYSTEM","crisis_manual")
	var lines: Array=[L.t("WORK WITHOUT THE SYSTEM · the paper way, kept alive by practice"),
		L.f("Nobody keeps what they never use. After a practice a person is sure of the paper way for %d shifts, then slow for %d more, and then it is forgotten.",[Manual.SURE_SHIFTS,Manual.SURE_SHIFTS]),
		L.f("Minutes to enter a paper slip: sure %d, slow %d, otherwise %d.",[Manual.SLIP_MINUTES.sure,Manual.SLIP_MINUTES.slow,Manual.SLIP_MINUTES.never]),""]
	for index in s().workers.size():
		var worker: Dictionary=s().workers[index]
		if worker.has("departed"): continue
		var gone: int=Manual.since(model(),worker)
		var text: String=L.t("never practised")
		match Manual.level(model(),worker):
			"sure": text=L.t("sure, last shift of it") if gone==Manual.SURE_SHIFTS-1 else L.f("sure, for %d more shifts",Manual.SURE_SHIFTS-1-gone)
			"slow": text=L.f("slow, practised %d shifts ago",gone)
			"forgotten": text=L.f("forgotten, practised %d shifts ago",gone)
		lines.append("  • "+worker_name(index)+": "+text)
	lines.append("")
	lines.append(L.f("At work with nothing to do: %d of %d. %s",[Manual.idle(model()).size(),Manual.at_work(model()).size(),L.t("It is quiet." if Manual.quiet(model()) else "It is not quiet.")]))
	var away: int=Manual.practising(model()).size()
	if away>0: lines.append(L.f("Practising now, and counted as free: %d.",[away]))
	var no: String=Manual.refusal(model())
	var people: int=Manual.learners(model()).size()
	if not no.is_empty(): lines.append(L.t(no))
	else: link(L.f("Practise now with one person who is free (%d minutes)",Manual.PRACTICE_MINUTES) if people==1 else L.f("Practise now with the %d people who are free (%d minutes)",[people,Manual.PRACTICE_MINUTES]),func(): act(Manual.practise(model()),show_manual))
	lines.append(L.f("Price of a stop: %s, and work afterwards. For every order started or shipped on paper somebody leaves the floor for %d to %d minutes to enter the slip, and an order started on paper cannot ship before that.",[L.money(Manual.price(model())),Manual.SLIP_MINUTES.sure,Manual.SLIP_MINUTES.never]))
	var open: Dictionary=Manual.unclosed(model())
	if not open.is_empty():
		lines.append(L.f("Outage %d is still open. No stop can come before it is closed with the recovery check.",[int(open.id)]))
		link(L.f("Go to outage %d",int(open.id)),show_records)
	if Manual.armed(model()):
		lines.append(L.t(Manual.promise(model())))
		link(L.t("Do not stop the system"),func(): act(Manual.arm(model(),false),show_manual))
	else: link(L.f("Stop the system for %d minutes on a busy day, without a warning (%s)",[Manual.STOP_MINUTES,L.money(Manual.price(model()))]),func(): act(Manual.arm(model(),true),show_manual))
	var last: Dictionary=s().get(Manual.KEY,{}).get("last",{})
	if not last.is_empty():
		lines.append("")
		lines.append(L.f("LAST STOP · shift %d, minute %d · at work and sure of the paper way: %d of %d",[int(last.shift),int(last.minute),int(last.sure),int(last.crew)]))
		var event: Dictionary=Crisis.find_event(s(),int(last.id))
		if not event.is_empty(): lines.append("  "+L.f("Paper slips: %d · cost %s",[event.get("slips",[]).size(),L.money(int(event.cost))]))
	link(L.t("Records system outage"),show_records)
	link(L.t("Business continuity"),main.operations_desk.show_continuity).set_meta("way_back",true)
	finish(lines)

# ---------------------------------------------------------------- questions

func label(kind: String, ref: int) -> String:
	var name: String=L.dynamic(Crisis.subject(model(),kind,ref))
	return name.left(1).to_upper()+name.substr(1)

func show_questions() -> void:
	begin("QUESTIONS FROM OUTSIDE","crisis_questions")
	var lines: Array=[headed(L.t("QUESTIONS FROM OUTSIDE · journalists and neighbours")),L.t(DRAFT),""]
	var topics: Array=Crisis.topics(model())
	if topics.is_empty(): lines.append(L.t("Nobody outside is asking anything now."))
	for topic in topics:
		var kind: String=topic.kind
		var ref: int=topic.ref
		lines.append(("• " if Crisis.has_question(model(),topic) else "")+L.f("%s asks about: %s",[L.t("A neighbour") if kind=="night" else L.t("A journalist"),label(kind,ref)]))
		link(L.f("Answer: %s",label(kind,ref)),func(): show_topic(kind,ref))
	var said: Array=Crisis.statements(s())
	lines.append("")
	lines.append(L.t("WHAT YOU HAVE SAID"))
	if said.is_empty(): lines.append("  "+L.t("Nothing yet."))
	for index in range(said.size()-1,-1,-1): lines.append_array(statement_lines(said[index]))
	lines.append_array(gate_line())
	quiet_link(show_questions)
	desk_links()
	finish(lines)

## What the people next door have noticed, what follows from it, and the two things the player can do.
func show_neighbours() -> void:
	begin("THE NEIGHBOURS","crisis_neighbours")
	var opinion: String=Neighbours.opinion(model())
	var lines: Array=[headed(L.f("THE NEIGHBOURS · %s",L.t(OPINIONS[opinion]))),L.t(DRAFT),"",L.t("WHAT THEY HAVE NOTICED IN THE LAST FIVE DAYS")]
	var rows: Array=Neighbours.noticed(model())
	if rows.is_empty(): lines.append("  "+L.t("Nothing special. They hear the machines and wonder what you make."))
	for row in rows: lines.append("  %s %s" % ["+" if row.points>0 else ("−" if row.points<0 else "·"),L.f(row.text,row.values)])
	lines.append_array(["",L.t("WHAT FOLLOWS")])
	lines.append("  "+L.f("A new hire costs %s here. %s",[L.money(People.hire_cost(model())),L.t({"friendly":"People speak well of the place, so candidates come by themselves.","watchful":"Friendly neighbours would lower it, upset ones would raise it.","upset":"People warn each other about the place, so you have to search longer."}[opinion])]))
	lines.append_array(gate_line())
	lines.append_array(["",L.t("WHAT YOU CAN DO")])
	var warning: String=Neighbours.warn_issue(model())
	lines.append("  "+(L.t("Warn them before a loud night: tonight's loads will not count against you.") if warning.is_empty() else L.dynamic(warning)))
	if warning.is_empty(): link(L.t("Warn them about tonight"),func(): act(Neighbours.warn(model()),show_neighbours))
	var guide: int=Crisis.clerk(model())
	var closed: String=Neighbours.visit_issue(model(),guide)
	lines.append("  "+(L.f("Open the doors for an afternoon: %s, and one person is away from the work for %d minutes.",[L.money(Neighbours.VISIT_COST),Neighbours.VISIT_MINUTES]) if closed.is_empty() else L.dynamic(closed)))
	if closed.is_empty(): link(L.f("Open afternoon with %s",worker_name(guide)),func(): act(Neighbours.visit(model(),guide),show_neighbours))
	quiet_link(show_neighbours)
	link(L.t("Questions from outside"),show_questions)
	desk_links()
	finish(lines)

func gate_line() -> Array:
	if not Crisis.gate_shut(s()): return []
	var until: int=int(s()[Crisis.KEY].gate)
	return ["",L.t("The landlord shuts the gate from 22:00 to 06:00, because the neighbours were promised quiet nights and did not get them. It stays so until you have told them the facts.") if until==Crisis.GATE_SHUT else L.f("The neighbours have heard the facts. The gate opens at night again from minute %d.",until)]

func quiet_link(reopen: Callable) -> void:
	if model().s.has("shipping") or not (model().is_business() or Crisis.night_loads(s())>0): return
	var on: bool=Crisis.quiet_hours(s())
	link(L.t("Let loads leave at any hour") if on else L.t("Keep loads in from 22:00 to 06:00"),func(): act(Crisis.set_quiet_hours(model(),not on),reopen))

func statement_lines(entry: Dictionary) -> Array:
	var rows: Array=["  "+L.f("Minute %d · %s · %s",[int(entry.minute),label(entry.kind,int(entry.ref)),L.t(STATE_NAMES[entry.state])])]
	rows.append("    "+L.f("“%s”",words(entry.kind,int(entry.ref),entry.answer,entry.facts,int(entry.check_at))))
	if entry.state=="contradicted": rows.append("    "+L.f("The records now: %s",known_words(entry.kind,int(entry.ref),Crisis.facts(model(),entry.kind,int(entry.ref)))))
	return rows

func show_topic(kind: String, ref: int) -> void:
	begin("QUESTIONS FROM OUTSIDE","crisis_topic")
	var known: Dictionary=Crisis.facts(model(),kind,ref)
	var minute: int=int(s().minute)
	var lines: Array=[headed(label(kind,ref)),L.t(DRAFT),"",L.t("WHAT YOUR RECORDS SHOW"),"  "+known_words(kind,ref,known),L.t("WHAT THEY DO NOT SHOW"),"  "+L.f("We do not yet know %s.",gap(kind,known)),"",L.t("WHAT YOU COULD SAY")]
	var refused: Array=[]
	for answer in Crisis.ANSWERS:
		var chosen: String=answer
		var issue: String=Crisis.answer_issue(model(),kind,ref,answer)
		if not issue.is_empty():
			if issue not in refused and not (answer=="claim" and known.get("delivered",false)): refused.append(issue)
			continue
		lines.append("  "+L.f("%s: “%s”",[L.t(ANSWER_NAMES[answer]),words(kind,ref,answer,known,Crisis.check_minute(kind,answer,minute))]))
		link(L.t(ANSWER_NAMES[answer]),func():
			var problem: String=Crisis.speak(model(),kind,ref,chosen)
			act(problem if not problem.is_empty() else L.t("Your answer is on the record."),func(): show_topic(kind,ref)))
	for issue in refused: lines.append("  "+L.t(issue))
	lines.append(L.t("An assurance is compared with the records later, and a promised update falls due. People who find out that an assurance was not true remember it."))
	var said: Array=Crisis.statements(s()).filter(func(entry): return entry.kind==kind and int(entry.ref)==ref)
	if not said.is_empty():
		lines.append("")
		lines.append(L.t("WHAT YOU HAVE SAID"))
		for index in range(said.size()-1,-1,-1): lines.append_array(statement_lines(said[index]))
	if kind=="night":
		lines.append_array(gate_line())
		quiet_link(func(): show_topic(kind,ref))
	link(L.t("Questions from outside"),show_questions)
	desk_links()
	finish(lines)

## The sentence for an answer, from the facts kept with it, so an old statement reads as it was said.
func words(kind: String, ref: int, answer: String, known: Dictionary, check_at: int) -> String:
	match answer:
		"facts": return known_words(kind,ref,known)
		"unknown": return known_words(kind,ref,known)+" "+L.f("We do not yet know %s.",gap(kind,known))+" "+L.f("We will give an update by minute %d.",check_at)
		"decline": return L.t("We have no comment at the moment.")
	match kind:
		"lot","recall": return L.f("Every unit we shipped from lot %s is back with us or has been replaced.",Recall.label(model(),kind,ref))
		"incident": return L.t("The machine has been checked and is safe to use.")
		"late": return L.f("The customer will have the order by minute %d.",check_at)
	return L.t("From now on no load will leave between 22:00 and 06:00.")

func gap(kind: String, known: Dictionary) -> String:
	match kind:
		"lot","recall": return L.t("which of the units with customers have a fault")
		"incident": return L.t("why it happened")
		"late": return L.t("why it was late") if known.delivered else L.t("when it will arrive")
	return L.t("whether we can send them in the daytime")

func known_words(kind: String, ref: int, known: Dictionary) -> String:
	match kind:
		"lot","recall":
			var name: String=Recall.label(model(),kind,ref)
			var first: String=L.f("Lot %s is on hold.",name) if known.held else L.f("Lot %s is no longer on hold.",name)
			var checks: String=L.t("No unit has been checked yet.") if known.checked==0 else L.f("%d of %d checked units failed.",[int(known.failures),int(known.checked)])
			return first+" "+L.f("We shipped %d units of it and %d are still with customers.",[int(known.shipped),int(known.out)])+" "+checks
		"incident":
			var incident: Dictionary=s().safety_incidents[ref]
			return L.f("We stopped %s at minute %d after a safety incident: %s.",[L.dynamic(model().station_name(s().stations[int(incident.station)])),int(incident.minute),L.dynamic(str(incident.hazard)).to_lower()])+" "+(L.t("The controls have been checked.") if known.controlled else L.t("It stays stopped until the controls are checked."))
		"late": return L.f("Order %02d arrived %d minutes after the promised time.",[ref+1,int(known.late)]) if known.delivered else L.f("Order %02d is %d minutes past the promised time and has not arrived.",[ref+1,int(known.late)])
	return L.f("%d loads have left between 22:00 and 06:00.",int(known.loads))
