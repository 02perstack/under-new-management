extends RefCounted
## #450: psychosocial risk as a work-design problem. Shows the five team factors, lets the player try a
## design control against a projected pressure index over ten shifts, then put it in place. No person is rated.

const Psy=preload("res://game/sim/safety_psychosocial.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Work design"

const SHIFTS=10
const CHECKPOINTS=[1,3,5,10]
const NAMES={"demands":"Demands","control":"Lack of control","support":"Lack of support","clarity":"Unclear roles","change":"Poorly handled change"}

var choice: int=0

func build(ui, lines: Array) -> void:
	var model=ui.model()
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	lines.append(L.t(Psy.NOTE))
	lines.append(L.t("What is real here: demands are read from this floor now, from how tired the people at work are and how many orders are waiting. What is not: the other four factors start at a teaching value, controls change nothing on the floor, and the pressure index is a projection."))
	lines.append(L.t("At a real workplace: ask the team as a group what makes the work harder than it needs to be, change one thing about the work, and ask again after a few weeks. Do not try to work out who is struggling. If someone tells you they are unwell or not safe, help them reach proper support; that is not something to score."))
	var now: Dictionary=Psy.factors(model)
	lines.append("")
	lines.append(L.f("THE TEAM'S WORK · factor total %d; pressure builds above %d and eases below it",[Psy.total(now),Psy.BALANCE]))
	for factor in Psy.FACTORS:
		lines.append("  "+L.f("%s: %d of 4",[L.t(NAMES[factor]),now[factor]]))
	var placed: Array=Psy.controls(model)
	lines.append("  "+L.f("Controls in place: %s",L.t("none") if placed.is_empty() else ", ".join(placed.map(func(c): return L.t(Psy.CONTROLS[c].title)))))
	var options: Array=Psy.CONTROLS.keys().filter(func(c): return c not in placed)
	var key: String="" if options.is_empty() else options[choice%options.size()]
	var rows: Array=Psy.projection(model,SHIFTS,[] if key.is_empty() else [key])
	lines.append("")
	lines.append(L.t("THE NEXT SHIFTS · projection of a team work-pressure index, 0 to 100, if today's factors hold"))
	if not key.is_empty(): lines.append("  "+L.f("The control shown is one you have not put in place yet: %s",L.t(Psy.CONTROLS[key].title)))
	for shift in CHECKPOINTS:
		var row: Dictionary=rows[shift-1]
		lines.append("  "+L.f("After %d shifts, as it is:  %s %d",[shift,bar(row.current),row.current]))
		if not key.is_empty(): lines.append("  "+L.f("After %d shifts, with the control:  %s %d",[shift,bar(row.proposed),row.proposed]))
	if key.is_empty():
		lines.append(L.t("Every control here is in place. Ask the team whether the work is any different."))
		return
	ui.link(L.f("Try: %s (change)",L.t(Psy.CONTROLS[key].title)),func():
		choice+=1
		ui.open())
	ui.link(L.f("Put in place: %s",L.t(Psy.CONTROLS[key].title)),func(): put(ui,key))

## Puts the control in place and says what it did to the projection; one that missed says where to look.
func put(ui, key: String) -> void:
	var model=ui.model()
	var before: int=Psy.projection(model,SHIFTS).back().current
	var total: int=Psy.total(Psy.factors(model))
	var message: String=Psy.put_in_place(model,key)
	var after: int=Psy.projection(model,SHIFTS).back().current
	var extra: Array=[L.f("Projected pressure after %d shifts: %d before this control, %d after.",[SHIFTS,before,after])]
	var now: Dictionary=Psy.factors(model)
	var worst: String=Psy.FACTORS[0]
	for factor in Psy.FACTORS:
		if int(now[factor])>int(now[worst]): worst=factor
	if Psy.total(now)==total: extra.append(L.f("That changed nothing: it works on a factor that was not a problem here. The highest factor is: %s. Find what is pressing on the work before you pick the fix.",L.t(NAMES[worst])))
	elif Psy.total(now)>Psy.BALANCE: extra.append(L.f("It helps, but pressure still builds. The highest factor left is: %s. One control is rarely the whole answer.",L.t(NAMES[worst])))
	ui.say(message,false,extra)

func bar(value: int) -> String:
	return "█".repeat(value/5)+"░".repeat(20-value/5)
