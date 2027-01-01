extends RefCounted
## #1567: today's situation, one press from the Learn page. The first time the learner picks one of five habits. The window then
## shows one short situation, what the chosen answer leads to, and the lesson it comes from.
const L=preload("res://game/ui/localization.gd")
const Habit=preload("res://game/sim/daily_habit.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Text=preload("res://game/sim/module_text.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")

static func say(words: Dictionary) -> String:
	return Text.pick(words,"es" if L.spanish() else "en")

static func practising() -> bool:
	return not Habit.chosen().is_empty()

## What stands on the card of the Learn page.
static func card_text() -> String:
	var habit: Dictionary=Habit.chosen()
	return L.t("Pick one habit and meet one short situation a day.") if habit.is_empty() else say(habit.title)

static func open(game) -> AcceptDialog:
	var dialog:=AcceptDialog.new()
	dialog.name="DailyHabit"
	dialog.title=L.t("Today's situation")
	dialog.ok_button_text=L.t("Close")
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(640,420)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	dialog.add_child(scroll)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(game,dialog,Vector2i(700,520))
	render({"game":game,"dialog":dialog,"body":body})
	return dialog

static func button(text: String, node_name: String, body: Control, pressed: Callable) -> Button:
	var made: Button=JournalUi.button(text,node_name,body,pressed)
	made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	made.alignment=HORIZONTAL_ALIGNMENT_LEFT
	return made

static func render(ctx: Dictionary, choosing: bool=false, problem: String="") -> void:
	var body: VBoxContainer=ctx.body
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	if problem!="": JournalUi.label(L.t(problem),body).name="Problem"
	var habit: Dictionary=Habit.chosen()
	if choosing or habit.is_empty(): pick_habit(ctx)
	else: show_situation(ctx,habit)
	JournalUi.label(Lessons.page_badge(),body)
	var first: Array=body.find_children("*","Button",true,false)
	first[0].grab_focus()
	body.get_parent().set_deferred("scroll_vertical",0)

static func pick_habit(ctx: Dictionary) -> void:
	JournalUi.label(L.t("Which habit do you want to practise? Each day brings one short situation. Stay with it as long as you like, and change whenever you want. A missed day costs nothing."),ctx.body).name="Intro"
	for habit in Habit.habits():
		var id: String=habit.id
		button(say(habit.title)+"\n"+say(habit.line),"Habit_"+id,ctx.body,func(): render(ctx,false,Habit.choose(id)))

static func show_situation(ctx: Dictionary, habit: Dictionary) -> void:
	var body: VBoxContainer=ctx.body
	var seen: Dictionary=Habit.kept().seen
	var now: Dictionary=Habit.situation(habit,seen)
	var mine: Dictionary=seen.get(now.id,{})
	var done: bool=mine.get("day","")==Habit.Journal.today()
	JournalUi.label(say(habit.title)+". "+say(habit.line),body).name="Habit"
	JournalUi.label(say(now.text),body).name="Situation"
	if done: show_answer(ctx,habit,now,int(mine.pick))
	else:
		if not mine.is_empty(): JournalUi.label(L.t("You have met every situation of this habit. They now come again, the oldest first."),body).name="Again"
		for index in Text.mixed(now.options.size(),[now.id,Habit.Journal.today()]):
			var pick: int=index
			button(say(now.options[index].text),"Answer%d" % index,body,func(): render(ctx,false,Habit.answer(now.id,pick)))
	button(L.t("Choose another habit"),"OtherHabit",body,func(): render(ctx,true))

static func show_answer(ctx: Dictionary, habit: Dictionary, now: Dictionary, pick: int) -> void:
	var body: VBoxContainer=ctx.body
	var option: Dictionary=now.options[pick]
	JournalUi.label(L.f("Your choice: %s",[say(option.text)])+"\n"+say(option.why),body).name="Chosen"
	if not option.get("good",false):
		var better: Dictionary=now.options.filter(func(other): return other.get("good",false))[0]
		JournalUi.label(L.f("This fits the habit better: %s",[say(better.text)])+"\n"+say(better.why),body).name="Better"
	var met: int=habit.situations.filter(func(one): return Habit.kept().seen.has(one.id)).size()
	JournalUi.label(L.f("You have met %d of the %d situations of this habit. The next one comes tomorrow, or on any later day.",[met,habit.situations.size()])+" "+L.t("If you have ten minutes, go on with the lesson it comes from."),body).name="Next"
	var lesson: String=now.from
	button(L.f("Open the lesson: %s",[JournalUi.subject(lesson)]),"OpenLesson",body,func():
		ctx.dialog.queue_free()
		ctx.game.shell.open_learning(CasesUi.opener(lesson)))
