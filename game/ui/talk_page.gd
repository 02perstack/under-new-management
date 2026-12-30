extends VBoxContainer
## A talk in a lesson (#803, #802): what was said so far as speech bubbles, the other person's face, and what the learner
## can say next. The face follows the trust the talk has earned; the figures stay hidden until the talk is over, so the
## learner reads the person, not a score. Every line is written out and every choice is an ordinary button.
const L=preload("res://game/ui/localization.gd")
const Text=preload("res://game/sim/module_text.gd")
const Conversation=preload("res://game/sim/conversation.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait

## The last line was said.
signal finished
signal restarted
signal spoken

var task: Dictionary={}
var said: Array=[]
## On the player's own floor what is said is said: the talk cannot be started again.
var binding: bool=false

func setup(talk: Dictionary, so_far: Array=[], own_floor: bool=false) -> void:
	task=talk
	said=so_far
	binding=own_floor
	add_theme_constant_override("separation",10)
	refresh()

func pick(text) -> String:
	return Text.pick(text,"es" if L.spanish() else "en")

func bubble(text: String, mine: bool, trust: int=0, who=task.who) -> Control:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	add_child(row)
	var words:=Label.new()
	words.text=(L.t("You") if mine else pick(who))+": "+text
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat=UiTheme.panel_style(UiTheme.TEAL_TINT if mine else UiTheme.CREAM,16,UiTheme.INK,2,2)
	style.set_content_margin_all(12)
	words.add_theme_stylebox_override("normal",style)
	words.add_theme_color_override("font_color",UiTheme.INK)
	var side: Control
	if mine: side=Control.new()
	else:
		side=Portrait.new()
		side.present(task.get("person",{"name":Text.pick(who),"skills":[],"department":task.get("department","logistics")}).merged({"wellbeing":{"morale":trust}},true))
	side.custom_minimum_size=Vector2(72,0) if mine else Vector2(72,72)
	row.add_child(side)
	row.add_child(words)
	return row

func refresh(focus: bool=false) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var played: Dictionary=Conversation.play(task,said)
	var latest: Control=bubble(pick(task.open),false,int(task.start.trust))
	for step in played.steps:
		bubble(pick(step.option.say),true)
		latest=bubble(pick(step.reply.text),false,step.trust,step.reply.get("who",task.who))
	latest.name="Latest"
	if not played.done:
		var ask:=Label.new()
		ask.name="Ask"
		ask.text=pick(played.next.ask)+(" (%d/%d)" % [played.time,int(played.next.times)] if played.next.has("times") else "")
		ask.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		add_child(ask)
	var first: Button=null
	for option in played.options:
		var button:=Button.new()
		button.name="say_"+str(option.id)
		button.text=pick(option.say)
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y=44
		button.pressed.connect(say.bind(str(option.id)))
		add_child(button)
		if first==null: first=button
	if not said.is_empty() and not binding:
		var again:=Button.new()
		again.name="TalkAgain"
		again.theme_type_variation="ChipButton"
		again.text=L.t("Start the talk again")
		again.custom_minimum_size.y=44
		again.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		again.pressed.connect(func():
			said=[]
			refresh(true)
			restarted.emit())
		add_child(again)
		if first==null: first=again
	if focus: show_latest(latest,first)

func say(id: String) -> void:
	said.append(id)
	refresh(true)
	spoken.emit()
	if Conversation.play(task,said).done: finished.emit()

## The keyboard goes to the first choice, and the page to the last thing the other person said.
func show_latest(latest: Control, first: Button) -> void:
	if first!=null: first.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	var page: Node=get_parent()
	while page!=null and not page is ScrollContainer: page=page.get_parent()
	if page!=null and is_instance_valid(latest): page.scroll_vertical+=int(latest.global_position.y-page.global_position.y)-8

## What the talk was worth, after it is marked: what happened next, how things stand, the goals, and each line in turn.
func outcome(result: Dictionary, into: VBoxContainer) -> void:
	var line:=func(text: String) -> Label:
		var l:=Label.new()
		l.text=text
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x=760
		into.add_child(l)
		return l
	var head:=func(text: String): line.call(text).add_theme_font_override("font",UiTheme.heading_font())
	head.call(L.t("What came of it"))
	for text in result.talk.after: line.call(text)
	line.call(" · ".join(result.talk.figures.map(func(f): return L.f("%s: %d, was %d",[L.t(f.name),f.to,f.from]))))
	head.call(L.f("Goals of the talk met: %d of %d",[result.items.filter(func(i): return i.ok).size(),result.items.size()]))
	for i in result.items.size(): line.call("%s: %s%s" % [L.t("Goal met") if result.items[i].ok else L.t("Goal missed"),pick(task.goals[i].text),"" if result.items[i].ok else " "+result.items[i].explain])
	head.call(L.t("Your talk, line by line"))
	for i in result.talk.steps.size(): line.call("%d. “%s” %s" % [i+1,result.talk.steps[i].say,result.talk.steps[i].why])
