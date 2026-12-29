extends RefCounted
## Epic #1522, what a trainer uses around a session: the wrong ideas a class shares, each with a short activity (#1756), and
## a rehearsal with a pretend class (#1762). The ideas are in shared_ideas.gd, the class in game/data/trainer_rehearsal.json.

const L=preload("res://game/ui/localization.gd")
const Ideas=preload("res://game/sim/shared_ideas.gd")
const Text=preload("res://game/sim/module_text.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const ModulePlayer=preload("res://game/ui/module_player.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const REHEARSAL="res://game/data/trainer_rehearsal.json"
## The page shows this many ideas, most shared first: a session has time for one or two.
const SHOWN=5
## A trainer who answers a silence sooner than this is told so.
const WAIT_SECONDS=10
const WIDE=700

static func lang() -> String:
	return "es" if L.spanish() else "en"

static func begin(game, title: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("COHORT VIEW")
	game.session_panels.report_header.text=title.to_upper()

static func show_ideas(game, records: Array, back: Callable) -> void:
	begin(game,L.t("Wrong ideas that learners share"))
	var found: Array=Ideas.shared(records)
	var lines: Array=[L.t("Wrong answers are grouped here by the idea behind them. Each learner counts once, with the first answer to each task. No names are shown.")]
	if found.is_empty(): lines.append(L.t("No idea is shared by two learners yet. Import the records of learners who answered hazard lessons or finished method lessons. Lessons finished in an older version of the game do not name their ideas."))
	else: lines.append(L.t("Guess first which idea is the most common, and then read on."))
	for row in found.slice(0,SHOWN): lines.append(row.title+"\n"+L.f("%d of %d learners who met it · %s",[row.learners,row.asked,row.lesson]))
	if found.size()>SHOWN: lines.append(L.f("%d more shared ideas are less common.",[found.size()-SHOWN]))
	for row in found.slice(0,SHOWN):
		var idea: Dictionary=row
		game.report_link(L.f("Activity, %d min: %s",[idea.minutes,idea.title]),func(): show_activity(game,idea,func(): show_ideas(game,records,back)))
	game.report_link(L.t("Back"),back)
	game.report_text.text="\n\n".join(lines)
	if not found.is_empty():
		var chart=PageChart.chances(L.t("Learners who share each idea"),found.slice(0,SHOWN).map(func(row): return {"name":row.title,"count":row.learners}),found.reduce(func(most,row): return maxi(most,row.asked),1))
		chart.legend=[[0,1,L.t("Shares the idea")],[1,5,L.t("Does not, or has not met it")]]
		game.session_panels.add_chart(chart)
	game.open_detail_report()

static func show_activity(game, idea: Dictionary, back: Callable) -> void:
	begin(game,L.f("Activity, %d min",[idea.minutes]))
	var lines: Array=[L.f("The idea: %s",[idea.title])]
	for index in idea.steps.size(): lines.append("%d. %s" % [index+1,idea.steps[index]])
	lines.append(L.f("The correction: %s",[idea.explain]))
	lines.append(L.t("A draft activity. No trainer has tried it yet."))
	if not idea.module.is_empty(): game.report_link(L.t("Open the task in the lesson"),func(): ModulePlayer.open(game,idea.module,idea.scenario))
	game.report_link(L.t("Back"),back)
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

static func rehearsal() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(REHEARSAL))

## The advice after the rehearsal: one line per moment. `chosen` is {moment id: choice id}, `waited` the seconds of silence the trainer allowed.
static func advice(data: Dictionary, chosen: Dictionary, waited: int) -> Array:
	var kept: int=0
	var lines: Array=[]
	for moment in data.moments:
		var choice: Dictionary=moment.choices.filter(func(c): return c.id==chosen.get(moment.id))[0]
		kept+=int(choice.works)
		lines.append("%s · %s: %s" % [Text.pick(moment.title,lang()),L.t("Keep this") if choice.works else L.t("Try another way"),Text.pick(choice.advice,lang())])
		if moment.has("silence"): lines.append(L.f("You let the silence last %d seconds.",[waited])+" "+(L.t("That gave people time to think.") if waited>=WAIT_SECONDS else L.f("Count to %d in your head before you speak. It feels longer to you than to the class.",[WAIT_SECONDS])))
	lines.push_front(L.f("In %d of %d moments the class went on thinking.",[kept,data.moments.size()]))
	for line in data.closing: lines.append(Text.pick(line,lang()))
	return lines

## #1762: one moment at a time. The trainer says a sentence aloud, chooses, and sees what the pretend class does.
static func rehearse(game) -> AcceptDialog:
	var data: Dictionary=rehearsal()
	var dialog=AcceptDialog.new()
	dialog.name="Rehearsal"
	dialog.title=L.t("Rehearse with a pretend class")
	dialog.ok_button_text=L.t("Close")
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(WIDE+40,470)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	dialog.add_child(scroll)
	var body=VBoxContainer.new()
	body.name="Body"
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var clock=Timer.new()
	clock.name="Silence"
	dialog.add_child(clock)
	dialog.confirmed.connect(dialog.queue_free)
	var margins:=Vector2(32,48)
	Dialogs.present(game,dialog,Vector2i((game.get_viewport().get_visible_rect().size-margins).min(Vector2(WIDE+80,640))))
	var run: Dictionary={"data":data,"body":body,"scroll":scroll,"clock":clock,"chosen":{},"waited":0}
	clock.timeout.connect(func():
		run.waited+=1
		body.get_node("Waiting").text=L.f("Silence: %d seconds",[run.waited]))
	page(run,[L.t("Eight short moments with six invented learners who have just played The Rush Order. Read the scene, say your sentence aloud, and then choose what comes closest. Nothing is saved and nobody is scored."),
		"\n".join(data["class"].map(func(who): return "• %s %s" % [who.name,Text.pick(who.about,lang())])),
		L.t("The class and its answers are invented, and the advice is a draft that no trainer has tried yet.")],
		[["Begin",L.t("Begin the rehearsal"),func(): show_moment(run,0)]])
	return dialog

static func show_moment(run: Dictionary, index: int) -> void:
	var moment: Dictionary=run.data.moments[index]
	var names:={}
	for who in run.data["class"]: names[who.id]=who.name
	var lines: Array=[L.f("Moment %d of %d · %s",[index+1,run.data.moments.size(),Text.pick(moment.title,lang())]),Text.pick(moment.scene,lang())]
	if not moment.said.is_empty(): lines.append("\n".join(moment.said.map(func(line): return "%s: “%s”" % [names[line.who],Text.pick(line.text,lang())])))
	var buttons: Array=moment.choices.map(func(choice): return ["Choice_"+choice.id,Text.pick(choice.text,lang()),func(): show_answer(run,index,choice)])
	page(run,lines,buttons)
	if not moment.has("silence"): return
	run.waited=0
	var waiting: Label=paragraph(run.body,L.f("Silence: %d seconds",[0]))
	waiting.name="Waiting"
	run.body.move_child(waiting,2)
	run.clock.start(1.0)

static func show_answer(run: Dictionary, index: int, choice: Dictionary) -> void:
	run.clock.stop()
	run.chosen[run.data.moments[index].id]=choice.id
	var last: bool=index+1==run.data.moments.size()
	page(run,[L.f("You: %s",[Text.pick(choice.text,lang())]),Text.pick(choice.then,lang())],
		[["Next",L.t("Read the advice") if last else L.t("Next moment"),func():
			if last: page(run,[L.t("After the rehearsal")]+advice(run.data,run.chosen,run.waited),[["Again",L.t("Rehearse once more"),func(): show_moment(run,0)]])
			else: show_moment(run,index+1)]])

## Fills the dialog with paragraphs and puts the keyboard on the first button.
static func page(run: Dictionary, lines: Array, buttons: Array) -> void:
	for child in run.body.get_children():
		run.body.remove_child(child)
		child.queue_free()
	for line in lines: paragraph(run.body,line)
	for row in buttons:
		var made=Button.new()
		made.name=row[0]
		made.text=row[1]
		made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		made.alignment=HORIZONTAL_ALIGNMENT_LEFT
		made.custom_minimum_size=Vector2(WIDE,44)
		made.pressed.connect(row[2])
		run.body.add_child(made)
	run.scroll.scroll_vertical=0
	run.body.get_node(str(buttons[0][0])).grab_focus()

static func paragraph(body: Control, text: String) -> Label:
	var label=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=WIDE
	body.add_child(label)
	return label
