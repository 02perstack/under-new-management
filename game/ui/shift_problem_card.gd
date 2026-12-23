extends RefCounted
## The known problem of a campaign shift (shift_problems.gd) in words: one line on what today's problem did and the
## "Tomorrow" card in the evening report, and one line in the order ticket while the shift runs.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Problems=preload("res://game/sim/shift_problems.gd")

## Each answer's button, and what it means for the shift. "" is doing nothing.
const ANSWERS={
	"stop":{
		"":["Leave it","It costs nothing tonight. The machine stops as announced."],
		"later":["Move it to the end of the shift","The machine stops for the last part of the shift. Orders still open then will wait."],
		"tonight":["Have it done tonight","A crew services the machine overnight, so nothing stops tomorrow."],
	},
}

static func name_of(problem: Dictionary) -> String: return L.dynamic(str(problem.name))

## What is coming, when, for how long and whom it hits.
static func announcement(model, problem: Dictionary) -> String:
	var step: String=L.t(model.TYPES[int(problem.step)])
	var line: String=L.f("%s stops for planned maintenance from minute %d of the shift, for %d minutes.",[name_of(problem),int(problem.from),int(problem.minutes)])
	var machines: int=model.s.stations.filter(func(station): return int(station.kind)==int(problem.step)).size()
	return line+" "+(L.f("It is your only machine for %s.",[step]) if machines==1 else L.f("It does most of the work of your %d machines for %s.",[machines,step]))

## Today's problem while the shift runs; "" when there is none.
static func today(model) -> String:
	var problem: Dictionary=Problems.record(model).get("now",{})
	if problem.is_empty(): return ""
	if int(problem.minutes)==0: return L.f("Today: %s was serviced last night, so it does not stop.",[name_of(problem)])
	return L.f("Today: %s stops from minute %d to minute %d.",[name_of(problem),int(problem.from),int(problem.from)+int(problem.minutes)])

## The evening after: what the problem cost, or that it cost nothing, and what the player had paid.
static func outcome(model) -> String:
	var found: Dictionary=Problems.result(model)
	if found.is_empty(): return ""
	var problem: Dictionary=found.problem
	if int(problem.minutes)==0: return L.f("Today's stop of %s cost you no order: it was serviced last night, for %s.",[name_of(problem),L.money(found.paid)])
	var line: String=""
	if found.hit==0: line=L.f("Today's stop of %s cost you no order: none still needed it when it stopped.",[name_of(problem)])
	elif found.late==0: line=L.f("Today's stop of %s cost you no order: %d still needed it, and none was late because of it.",[name_of(problem),found.hit])
	else: line=L.f("Today's stop of %s: %d orders still needed it, and %d of them were late by no more than the stop took. Late orders lost %s.",[name_of(problem),found.hit,found.late,L.money(found.lost)])
	return line+(" "+L.f("You had paid %s to prepare.",[L.money(found.paid)]) if found.paid>0 else "")

## The evening's results of trying tomorrow on a copy: answer -> orders on time. Forgotten when anything else in the shop changes.
static var tried: Dictionary={}
static var tried_for: int=0

static func fingerprint(model, problem: Dictionary) -> int:
	var chosen: String=problem.answer
	problem.answer=""
	var stamp: int=model.s.hash()
	problem.answer=chosen
	return stamp

static func show(main) -> void:
	var panels=main.session_panels
	var at: int=1 if panels.comparison.has_node("ShiftVerdict") else 0
	if panels.comparison.has_node("ShiftCause"): at+=1
	var line: String=outcome(main.model)
	if not line.is_empty():
		var past: Label=panels.note(panels.comparison,line,UiTheme.TEAL_TINT)
		past.name="ProblemResult"
		panels.comparison.move_child(past,at)
		at+=1
	var problem: Dictionary=Problems.tomorrow(main.model)
	if problem.is_empty(): return
	if fingerprint(main.model,problem)!=tried_for: tried={}
	var card=PanelContainer.new()
	card.name="TomorrowCard"
	var paper=UiTheme.panel_style(UiTheme.CREAM,9,UiTheme.INK,2,0)
	paper.set_content_margin_all(9)
	card.add_theme_stylebox_override("panel",paper)
	panels.comparison.add_child(card)
	panels.comparison.move_child(card,at)
	var body=VBoxContainer.new()
	card.add_child(body)
	var add=func(text: String) -> Label:
		var label=Label.new()
		label.text=text
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color",UiTheme.INK)
		label.add_theme_font_size_override("font_size",main.hud.figure_body)
		body.add_child(label)
		return label
	add.call(L.f("TOMORROW: %s",[announcement(main.model,problem)])).name="Announcement"
	var row=HFlowContainer.new()
	body.add_child(row)
	var again=func(name: String):
		main.report_dialogs.show_report()
		var button=panels.comparison.find_child(name,true,false)
		if button!=null: button.grab_focus()
	for answer in ANSWERS[problem.kind]:
		var button=Button.new()
		button.name="Answer_"+(answer if answer!="" else "none")
		button.toggle_mode=true
		button.button_pressed=problem.answer==answer
		var cost: int=int(Problems.ANSWERS[problem.kind].get(answer,0))
		button.text=L.t(ANSWERS[problem.kind][answer][0])+(" · "+L.money(cost) if cost>0 else "")
		if tried.has(answer): button.text+="\n"+L.f("On a copy: %d on time",[tried[answer]])
		button.tooltip_text=L.t(ANSWERS[problem.kind][answer][1])
		button.pressed.connect(func():
			var said: String=Problems.choose(main.model,answer)
			again.call(str(button.name))
			if problem.answer==answer: main.set_status(L.t(said))
			else: main.refuse(L.t(said)))
		row.add_child(button)
	var test=Button.new()
	test.name="TryTomorrow"
	test.text=L.t("Try it on a copy")
	test.tooltip_text=L.t("Runs tomorrow's shift on a copy, with nobody stepping in. Your shop does not change.")
	test.pressed.connect(func():
		tried_for=fingerprint(main.model,problem)
		tried[problem.answer]=int(Problems.trial(main.model).on_time)
		again.call("TryTomorrow"))
	row.add_child(test)
	add.call(L.t(ANSWERS[problem.kind][problem.answer][1] if tried.get(problem.answer,1)>0 else "The copy kept no promise. Order tomorrow's materials first, then try again.")).name="AnswerMeans"
