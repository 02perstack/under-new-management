extends RefCounted
## #448: emergency drills. The player prepares, runs a drill against the crew and floor as they are now,
## and reads a debrief of the gaps with a fix for each. What is missing shows only after a drill.

const Drills=preload("res://game/sim/safety_drills.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Emergency drills"
const STEPS={"alarm_tested":"Test the alarm","contact_posted":"Post the emergency contact","spill_kit":"Stock the spill kit","isolation_marked":"Mark the isolation points"}
const DONE={"alarm_tested":"alarm tested","contact_posted":"emergency contact posted","spill_kit":"spill kit stocked","isolation_marked":"isolation points marked"}
const NEEDS={"alarm":"alarm","warden":"warden on shift","route":"clear emergency route","spill_kit":"spill kit","first_aider":"first aider on shift","contact":"emergency contact","isolation":"marked isolation points"}
const RECENT=6

var scenario: int=0
var who: int=0

## The drills that the player leads (#1517).
var pages=null
func rehearsal(ui):
	if pages==null: pages=load("res://game/ui/emergency_rehearsal_ui.gd").new(ui.main)
	return pages

## Before the page takes its snapshot, so opening it never looks like a change.
func prepare(ui) -> void:
	Drills.data(ui.model())

func build(ui, lines: Array) -> void:
	var model=ui.model()
	var book: Dictionary=Drills.data(model)
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	lines.append(L.t("A game exercise, not an emergency plan for a real site. A drill reads your crew and floor as they are now. It moves no work and costs no money."))
	lines.append("")
	lines.append(L.t("PREPARED SO FAR"))
	for role in ["wardens","first_aiders"]:
		var names: Array=book[role].map(func(worker): return ui.worker_name(int(worker))+("" if Safety.present(model,int(worker)) else L.t(" (not at work now)")))
		lines.append("  "+L.f("Wardens: %s" if role=="wardens" else "First aiders: %s",L.t("nobody") if names.is_empty() else ", ".join(names)))
	var ready: Array=Drills.FLAGS.filter(func(flag): return book[flag]).map(func(flag): return L.t(DONE[flag]))
	lines.append("  "+L.f("Equipment and signs: %s",L.t("nothing yet") if ready.is_empty() else ", ".join(ready)))
	var ids: Array=Drills.SCENARIOS.keys()
	var id: String=ids[scenario%ids.size()]
	lines.append("")
	lines.append(L.f("NEXT DRILL · %s",L.t(Drills.SCENARIOS[id].title)))
	ui.link(L.t("Practise the first minute"),func(): rehearsal(ui).enter(ui.open,rehearsal(ui).first_minute))
	ui.link(L.t("Count everybody outside"),func(): rehearsal(ui).enter(ui.open,rehearsal(ui).headcount))
	ui.link(L.t("Decide when it is safe to return"),func(): rehearsal(ui).enter(ui.open,rehearsal(ui).safe_return))
	ui.link(L.t("Care for people in the week after"),func(): rehearsal(ui).enter(ui.open,rehearsal(ui).week_after))
	ui.link(L.t("Repeat until it holds"),func(): rehearsal(ui).enter(ui.open,rehearsal(ui).repeat_drills))
	ui.link(L.t("Choose another drill"),func():
		scenario+=1
		ui.open())
	ui.link(L.t("Run this drill now"),func():
		var before: int=book.runs.size()
		var message: String=Drills.run(model,id)
		ui.say(message,book.runs.size()==before))
	var found: Dictionary=Drills.debrief(model,id)
	if found.is_empty(): lines.append("  "+L.t("Not run yet. Run it before you feel ready: the gaps are what you are looking for."))
	else:
		lines.append("  "+L.f("DEBRIEF · the last response took %s",L.f("%d seconds",int(found.seconds))))
		for gap in found.gaps:
			lines.append("  "+L.t(gap.found))
			lines.append("    "+L.f("Fix: %s",L.t(gap.fix)))
		if not found.closed.is_empty(): lines.append("  "+L.f("Closed since the drill before: %s",", ".join(found.closed.map(func(need): return L.t(NEEDS[need])))))
		lines.append("  "+L.t(found.summary))
	if not book.runs.is_empty():
		lines.append("")
		lines.append(L.t("DRILL RECORD"))
		for row in book.runs.slice(-RECENT): lines.append("  "+L.f("Minute %d · %s · %d gap(s) · %d seconds",[int(row.minute),L.t(Drills.SCENARIOS[row.scenario].title),row.gaps.size(),int(row.seconds)]))
	var crew: Array=range(model.s.workers.size()).filter(func(index): return not model.s.workers[index].has("departed"))
	if not crew.is_empty():
		var person: int=crew[who%crew.size()]
		ui.link(L.f("Person: %s (change)",ui.worker_name(person)),func():
			who+=1
			ui.open())
		for role in ["wardens","first_aiders"]:
			if person in book[role]: continue
			ui.link(L.f("Name %s as a warden" if role=="wardens" else "Name %s as a first aider",ui.worker_name(person)),func():
				var before: int=book[role].size()
				var message: String=Drills.assign(model,role,person)
				ui.say(message,book[role].size()==before))
	for flag in Drills.FLAGS:
		if not book[flag]: ui.link(L.t(STEPS[flag]),func(): ui.say(Drills.prepare(model,flag,true),false))
	ui.link(L.t("Hazards and egress: mark the emergency route"),func(): ui.main.operations_desk.show_hazards())
