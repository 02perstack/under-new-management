extends RefCounted
## #533: the hazard-hunt safety walk. Starting it hides the floor's hazard marks and evidence lists. The player
## goes back to the floor, looks at machines, notes what they think is wrong and why, then finishes for the debrief.

const Walk=preload("res://game/sim/safety_walk.gd")
const Work=preload("res://game/sim/safety_work.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Safety walk"
const KINDS={"layout":"Layout and access","equipment":"Equipment and energy","materials":"Materials on the floor or in the air","organisation":"How the work is organised","exposure":"Time spent at a hazard"}

var machine: int=0
var on_floor: int=-1
var kind: int=0
var reason: String=""

## Coming back from the floor with another machine selected notes that machine.
func prepare(ui) -> void:
	if ui.main.selected_station!=on_floor:
		on_floor=ui.main.selected_station
		if on_floor>=0: machine=on_floor

func build(ui, lines: Array) -> void:
	var model=ui.model()
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	if model.s.stations.is_empty():
		lines.append(L.t("This floor needs a machine before there is anything to walk."))
		return
	if not Walk.active(model):
		debrief(ui,lines)
		lines.append("")
		lines.append(L.t("Walk the floor and look for hazards. While you walk, the game hides its hazard marks and evidence. There is no clock on this, and noting something that turns out to be fine costs nothing."))
		ui.link(L.t("Start a safety walk"),func():
			ui.main.report_panel.hide() # first: an open page hides the walk's bar
			ui.main.hud.hunt.start())
		return
	var walk: Dictionary=model.s[Walk.KEY]
	machine=machine%model.s.stations.size()
	var at: String=L.dynamic(model.station_name(model.s.stations[machine]))
	var category: String=Work.CATEGORIES[kind%Work.CATEGORIES.size()]
	lines.append("")
	lines.append(L.t("WALK UNDER WAY · look at a machine, the floor around it and the person working there. Then come back and note what you saw."))
	lines.append(L.t("Not every hazard can be seen. Noise and how long someone has worked at a hazard leave nothing on the floor, and waiting batches only hint at the pace: ask the people who work there."))
	if not model.s.get("hazards",{}).get("egress",[]).is_empty() and ui.main.floor_3d.Scene.available(): lines.append(L.t("In 3D, green lines on the floor mark the emergency route."))
	lines.append(L.f("Your notes: %d",walk.notes.size()))
	for row in walk.notes: lines.append("  "+note_text(model,row)+" · "+str(row.reason))
	ui.link(L.t("Go and look at the floor"),func():
		ui.main.report_panel.hide()
		ui.main.focus_station(machine))
	if ui.main.floor_3d.Scene.available():
		ui.link(L.t("Walk the floor in first person"),func():
			ui.main.report_panel.hide()
			ui.main.floor_3d.enter_eyes())
	ui.link(L.f("Machine: %s (change)",at),func():
		machine+=1
		ui.open())
	ui.link(L.f("What kind: %s (change)",L.t(KINDS[category])),func():
		kind+=1
		ui.open())
	ui.field(L.t("What did you see?"),reason,func(text): reason=text)
	ui.link(L.f("Note this at %s",at),func():
		var before: int=walk.notes.size()
		var message: String=Walk.note(model,machine,category,reason)
		if walk.notes.size()>before: reason=""
		ui.say(message,walk.notes.size()==before))
	ui.link(L.t("Finish the walk and see the debrief"),func():
		ui.main.hud.hunt.finish()
		ui.say("Walk finished.",false))

func debrief(ui, lines: Array) -> void:
	var model=ui.model()
	var found: Dictionary=Walk.debrief(model)
	if found.is_empty(): return
	lines.append("")
	lines.append(L.f("DEBRIEF · you found %d of %d · %d of %d points",[found.found,found.total,found.score,found.best]))
	if found.total==0: lines.append("  "+L.t("The game had no evidence of a hazard on this floor. That is not the same as safe."))
	if found.total==0: lines.append("  "+L.t("To practise, open the case Sector: Fabrication Hazards in the Workshop scenario library. Its floor has hazards to find."))
	for row in model.s[Walk.KEY].notes:
		var right: bool=Walk.points(model.s[Walk.KEY],row)>0
		lines.append("  "+(L.f("Found: %s",note_text(model,row)) if right else L.f("No evidence in the game for: %s. Worth asking about all the same.",note_text(model,row))))
	for row in found.missed: lines.append("  "+L.f("Missed: %s. %s",[note_text(model,row),L.t(row.why)]))

func note_text(model, row: Dictionary) -> String:
	return "%s · %s" % [L.dynamic(model.station_name(model.s.stations[int(row.station)])),L.t(KINDS[row.category])]
