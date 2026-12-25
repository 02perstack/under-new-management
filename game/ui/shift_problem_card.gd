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
		"tonight":["Have it done tonight","A crew services the machine before the next shift, so nothing stops."],
	},
	"away":{
		"":["Leave it","It costs nothing tonight. The work waits, or somebody else covers it."],
		"early":["Pay for a taxi back","A taxi brings them back after a third of the time."],
		"teach":["Teach %s tonight","A course after this shift. From the next shift on, one more person can run this step."],
	},
	"late":{
		"":["Leave it","It costs nothing tonight. Work starts when the material comes."],
		"fetch":["Send %s to collect it","The material comes at the usual time, but this person is off the floor for the first hour."],
		"other":["Buy from %s tonight","This supplier has its own price and is not late. What you already ordered still comes late."],
	},
	"rush":{
		"":["Take it","It goes to the floor after your regular orders, so it will probably be late."],
		"first":["Make it first","It goes to the floor before your regular orders, so one of them may be late instead."],
		"refuse":["Say no","No order, and no penalty."],
	},
}

static func name_of(problem: Dictionary) -> String: return L.dynamic(str(problem.name))

static func step_of(model, problem: Dictionary) -> String: return L.t(model.TYPES[int(problem.step)])

## What is coming, in two short lines: what and when, then whom it hits.
static func announcement(model, problem: Dictionary) -> Array[String]:
	var step: String=step_of(model,problem) if problem.has("step") else ""
	match problem.kind:
		"stop":
			var machines: int=model.s.stations.filter(func(station): return int(station.kind)==int(problem.step)).size()
			return [L.f("%s stops for %s of maintenance, %s into the shift.",[name_of(problem),L.duration(int(problem.minutes)),L.duration(int(problem.from))]),
				L.f("It is your only machine for %s.",[step]) if machines==1 else L.f("It does most of the work of your %d machines for %s.",[machines,step])]
		"away":
			var others: Array=model.s.workers.filter(func(worker): return worker.name!=problem.name and not worker.has("departed") and int(problem.step) in worker.skills)
			return [L.f("%s is away for the first %s of the shift.",[problem.name,L.duration(int(problem.minutes))]),
				L.f("Nobody else can run %s.",[step]) if others.is_empty() else L.f("Then only %s can run %s.",[others[0].name,step])]
		"late":
			return [L.f("Everything from %s comes %d minutes late.",[name_of(problem),int(problem.minutes)]),
				L.f("You have %d %s. A shift needs about %d.",[model.usable_stock(int(problem.material)),L.t(model.MATERIALS[int(problem.material)]),Problems.SHIFT_UNITS])]
		"rush":
			return [L.f("Sales promised %s a rush order by minute %d.",[problem.name,int(problem.due)]),
				L.f("It pays %s. If it is late, you pay them %s. You can still change it tonight.",[L.money(int(problem.price)),L.money(int(problem.credit))])]
	return ["",""]

## The time on the wall clock this many minutes into the running shift.
static func clock(model, into_shift: int) -> String:
	var at: int=(model.shift_start()+into_shift+model.OPENING_CLOCK_MINUTE)%model.MINUTES_PER_DAY
	return L.clock_time(at/60,at%60)

## Today's problem while the shift runs; "" when there is none.
static func today(model) -> String:
	var problem: Dictionary=Problems.record(model).get("now",{})
	if problem.is_empty(): return ""
	match problem.kind:
		"stop":
			if int(problem.minutes)==0: return L.f("Today: %s was serviced before this shift, so it does not stop.",[name_of(problem)])
			return L.f("Today: %s stops from %s to %s.",[name_of(problem),clock(model,int(problem.from)),clock(model,int(problem.from)+int(problem.minutes))])
		"away":
			var line: String=L.f("Today: %s is away until %s.",[problem.name,clock(model,int(problem.minutes))])
			return line+(" "+L.f("%s learned %s before this shift.",[model.s.workers[int(problem.pupil)].name,step_of(model,problem)]) if problem.answer=="teach" else "")
		"late":
			if problem.answer=="fetch": return L.f("Today: %s collects the material and is back at minute %d.",[model.s.workers[int(problem.worker)].name,Problems.FETCH_MINUTES])
			return L.f("Today: everything from %s comes %d minutes late.",[name_of(problem),int(problem.minutes)])
		"rush":
			if problem.answer=="refuse": return L.f("Today: you said no to the rush order of %s.",[problem.name])
			return L.f("Today: the rush order of %s goes first and is due at minute %d." if problem.answer=="first" else "Today: the rush order of %s is due at minute %d.",[problem.name,int(problem.due)])
	return ""

## The evening after: what the problem did to the orders and what the preparation cost.
static func outcome(model) -> String:
	var found: Dictionary=Problems.result(model)
	if found.is_empty(): return ""
	var problem: Dictionary=found.problem
	var about: String=""
	match problem.kind:
		"stop":
			about=L.f("Today's stop of %s",[name_of(problem)])
			var broke: String=" "+L.f("It still broke down later, at %s.",[clock(model,int(problem.broke))]) if problem.has("broke") else ""
			if int(problem.minutes)==0: return L.f("%s did not happen: the machine was serviced before this shift, for %s.",[about,L.money(found.paid)])+broke
		"away": about=L.f("Today's absence of %s",[problem.name])
		"late":
			about=L.f("Today's late lorry of %s",[name_of(problem)])
			if problem.answer=="fetch": return L.f("%s held nothing up: %s collected the material.",[about,model.s.workers[int(problem.worker)].name])
		"rush":
			if not problem.has("order"): return L.f("You said no to the rush order of %s. It cost you nothing.",[problem.name])
			var job: Dictionary=model.s.jobs[int(problem.order)]
			if job.status=="Delivered" and job.finished<=job.due: about=L.f("The rush order of %s was on time and pays %s.",[problem.name,L.money(int(job.price))])
			else: about=L.f("The rush order of %s was late, so you paid them %s.",[problem.name,L.money(int(problem.credit))])
			return about+(" "+L.f("Regular orders that may be late because of it: %d.",[found.late]) if found.late>0 else "")
	var line: String=L.f("%s: no late order can be traced to it.",[about])
	# An order late by more than the problem lasted would have been late anyway.
	if found.late>0: line=L.f("%s may have caused late orders: %d. None was later than the problem was long. Lost: %s.",[about,found.late,L.money(found.lost)])
	return line+(" "+L.f("You had paid %s to prepare.",[L.money(found.paid)]) if found.paid>0 else "")

## The words of one answer's button.
static func label_of(model, problem: Dictionary, answer: String) -> String:
	var text: String=L.t(ANSWERS[problem.kind][answer][0])
	if not text.contains("%s"): return text
	return text % (L.dynamic(model.SUPPLIERS[Problems.other_supplier(problem)].name) if answer=="other" else model.s.workers[int(problem.pupil if answer=="teach" else problem.worker)].name)

## Tomorrow tried on copies (Problems.trials). Forgotten when anything but the choice changes in the shop.
static var job: Dictionary={}
static var tried_for: int=0
## The part of each frame the trial may take, in microseconds: four whole shifts at once would hold the page.
const FRAME_SHARE=10000

static func fingerprint(model, problem: Dictionary) -> int:
	var chosen: String=problem.answer
	problem.answer=""
	var stamp: int=model.s.hash()
	problem.answer=chosen
	return stamp

## Writes what is known so far on the buttons.
static func fill(test: Button, captions: Dictionary) -> void:
	var kept: Dictionary=job.get("kept",{})
	for answer in captions:
		captions[answer][0].text=captions[answer][1]+("\n"+L.f("On a copy: %d on time, result %s",[int(kept[answer][0]),L.signed_money(int(kept[answer][1]))]) if kept.has(answer) else "")
	test.text=L.t("Trying each on a copy…" if not job.get("left",[]).is_empty() else "Try each on a copy")

## Plays the trial a little each frame while this card is on screen.
static func keep_trying(test: Button, captions: Dictionary) -> void:
	var mine: Dictionary=job
	while not mine.get("left",[]).is_empty():
		await Engine.get_main_loop().process_frame
		if not is_instance_valid(test) or test.is_queued_for_deletion() or not is_same(job,mine): return
		if not test.is_visible_in_tree(): continue
		Problems.work(mine,FRAME_SHARE)
		fill(test,captions)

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
	if fingerprint(main.model,problem)!=tried_for: job={}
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
	var news: Array[String]=announcement(main.model,problem)
	var headline: Label=add.call(L.f("NEXT SHIFT: %s",[news[0]]))
	headline.name="Announcement"
	headline.add_theme_font_override("font",UiTheme.heading_font())
	headline.add_theme_font_size_override("font_size",main.hud.figure_body+2)
	add.call(news[1]).name="WhomItHits"
	var row=HFlowContainer.new()
	body.add_child(row)
	var again=func(name: String):
		main.report_dialogs.show_report()
		var button=panels.comparison.find_child(name,true,false)
		if button!=null: button.grab_focus()
	var captions: Dictionary={} # answer button -> its words without the result
	for answer in ANSWERS[problem.kind]:
		var button=Button.new()
		button.name="Answer_"+(answer if answer!="" else "none")
		button.toggle_mode=true
		button.button_pressed=problem.answer==answer
		var cost: int=Problems.price(main.model,problem,answer)
		button.text=label_of(main.model,problem,answer)+(" · "+L.money(cost) if cost>0 else "")
		captions[answer]=[button,button.text]
		button.tooltip_text=L.t(ANSWERS[problem.kind][answer][1])
		button.pressed.connect(func():
			var said: String=Problems.choose(main.model,answer)
			again.call(str(button.name))
			if problem.answer==answer: main.set_status(L.t(said))
			else: main.refuse(L.t(said)))
		row.add_child(button)
	var test=Button.new()
	test.name="TryTomorrow"
	test.tooltip_text=L.t("Runs the next shift on a copy for each answer, with the material it needs and nobody stepping in. Your shop does not change.")
	test.pressed.connect(func():
		if not job.is_empty(): return
		tried_for=fingerprint(main.model,problem)
		job=Problems.trials(main.model)
		keep_trying(test,captions))
	row.add_child(test)
	# G-106: a step with every machine down ships nothing whatever the answer, so the trial names it.
	var down: Array=main.model.workplace_stages().filter(func(kind):
		var machines: Array=main.model.s.stations.filter(func(station): return int(station.kind)==int(kind))
		return not machines.is_empty() and machines.all(func(station): return station.get("broken",false)))
	if not down.is_empty(): add.call(L.f("%s is broken down, so no answer can show its worth on a copy until it is repaired.",", ".join(down.map(func(kind): return L.t(main.model.TYPES[int(kind)]))))).name="TrialBlocked"
	fill(test,captions)
	keep_trying(test,captions) # goes on where the last page left off
	add.call(L.t(ANSWERS[problem.kind][problem.answer][1])).name="AnswerMeans"
