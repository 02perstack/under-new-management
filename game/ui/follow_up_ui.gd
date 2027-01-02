extends RefCounted
## Epic #1507: what a team leader does at work after a lesson or case. An action agreed with the own manager, a date and who
## will ask (#1669). One measure before a change, after it and sixty days later (#1672). All of it is kept in the private practice journal (practice_journal.gd) and shown only here.
const L=preload("res://game/ui/localization.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")

## `about` names the lesson or case a new action comes from, as for a note; "" when opened from the journal.
static func open(parent: Node, about: String="") -> AcceptDialog:
	var dialog:=AcceptDialog.new()
	dialog.name="FollowUp"
	dialog.title=L.t("Follow up at work")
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
	Dialogs.present(parent,dialog,Vector2i(700,520))
	render({"dialog":dialog,"body":body,"about":about})
	return dialog

static func render(ctx: Dictionary, message: String="") -> void:
	var body: VBoxContainer=ctx.body
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	JournalUi.label(L.t("This stays in your private practice journal on this device. Only the page you save yourself leaves the game."),body)
	JournalUi.label(message,body).name="Feedback"
	actions(ctx)
	measures(ctx)
	(body.find_child("ActionWhat",true,false) if message.is_empty() else ctx.dialog.get_ok_button()).grab_focus()

static func field(text: String, node_name: String, body: VBoxContainer, value: String="") -> LineEdit:
	JournalUi.label(text,body)
	var made:=LineEdit.new()
	made.name=node_name
	made.max_length=Journal.LIMIT
	made.text=value
	made.accessibility_name=text
	made.custom_minimum_size.y=JournalUi.TARGET
	body.add_child(made)
	return made

## A label that shows the player's own words as typed, never translated.
static func own_words(text: String, node_name: String, parent: Node) -> void:
	var made: Label=JournalUi.label(text,parent)
	made.name=node_name
	made.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED

static func actions(ctx: Dictionary) -> void:
	var body: VBoxContainer=ctx.body
	JournalUi.label(L.t("One action, agreed with your manager"),body).theme_type_variation="HeadingLabel"
	var what: LineEdit=field(L.t("The one action you will take"),"ActionWhat",body)
	var due: LineEdit=field(L.t("On which date will it be asked about? (year-month-day)"),"ActionDue",body,
		Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(Journal.today()))+30*86400))
	var who: LineEdit=field(L.t("Who will ask about it?"),"ActionWho",body)
	JournalUi.button(L.t("Save the action"),"SaveAction",body,func():
		var refused: String=Journal.agree(ctx.about,what.text,who.text,due.text.strip_edges())
		if refused=="": render(ctx,L.t("Action saved on this device."))
		else: body.find_child("Feedback",true,false).text=L.t(refused))
	var rows: Array=Journal.read().get("actions",[])
	var waiting: Array=Journal.due_actions()
	var order: Array=waiting+rows.filter(func(row): return row not in waiting)
	for index in order.size():
		var row: Dictionary=order[index]
		var card:=PanelContainer.new()
		card.theme_type_variation="NoteTint"
		body.add_child(card)
		var box:=VBoxContainer.new()
		card.add_child(box)
		var state: String=L.f("%s asks about it on %s.",[row.who,row.due])
		if row.has("asked"): state=L.f("Talked about with %s on %s.",[row.who,row.asked])
		elif row in waiting: state=L.f("Due now: %s was to ask about it on %s.",[row.who,row.due])
		own_words(state,"ActionState%d" % index,box)
		own_words(row.what,"Action%d" % index,box)
		if JournalUi.subject(row.about)!="": JournalUi.label(L.f("From: %s",[JournalUi.subject(row.about)]),box)
		var bar:=HFlowContainer.new()
		box.add_child(bar)
		if not row.has("asked"): JournalUi.button(L.t("We talked about it"),"AskedAction%d" % index,bar,func(): change(ctx,"actions",row,{"asked":Journal.today()}))
		JournalUi.button(L.t("Save a page for my manager"),"PrintAction%d" % index,bar,func():
			Exchange.save_text(ctx.dialog,"agreed_action.html",page(row),func(outcome: Dictionary):
				body.find_child("Feedback",true,false).text=L.t("File saved." if outcome.get("saved",false) else "The file could not be saved.")))
		var remove: Button=JournalUi.button(L.t("Delete"),"DeleteAction%d" % index,bar,func(): pass)
		remove.pressed.connect(func(): if ProjectPanel.confirmed(remove): change(ctx,"actions",row,{}))

static func measures(ctx: Dictionary) -> void:
	var body: VBoxContainer=ctx.body
	JournalUi.label(L.t("One measure: before, after and sixty days later"),body).theme_type_variation="HeadingLabel"
	var rows: Array=Journal.read().get("checks",[])
	for index in rows.size():
		var row: Dictionary=rows[index]
		var card:=PanelContainer.new()
		card.theme_type_variation="NoteTint"
		body.add_child(card)
		var box:=VBoxContainer.new()
		card.add_child(box)
		own_words(row.what,"Measure%d" % index,box)
		JournalUi.label(L.t("Less is better.") if row.better=="less" else L.t("More is better."),box)
		draw(row,box,index)
		var count: int=row.readings.size()
		if count==1: reading(ctx,box,row,index,L.t("The figure after the change"))
		elif count==2:
			var from: String=Journal.day_after(row.readings[1].day,Journal.FADE_DAYS)
			JournalUi.label(L.f("The third figure is due on %s.",[from]),box).name="Due%d" % index
			if Journal.days_between(from,Journal.today())>=0: reading(ctx,box,row,index,L.t("The figure sixty days later"))
		else:
			JournalUi.label(verdict(row),box).name="Verdict%d" % index
			if row.has("why"): own_words(L.f("What kept or lost the gain: %s",[row.why]),"Why%d" % index,box)
			else:
				var why: LineEdit=field(L.t("What kept or lost the gain?"),"WhyText%d" % index,box)
				JournalUi.button(L.t("Save the answer"),"SaveWhy%d" % index,box,func():
					if why.text.strip_edges().is_empty(): body.find_child("Feedback",true,false).text=L.t("Write something first.")
					else: change(ctx,"checks",row,{"why":why.text}))
		var remove: Button=JournalUi.button(L.t("Delete"),"DeleteMeasure%d" % index,box,func(): pass)
		remove.pressed.connect(func(): if ProjectPanel.confirmed(remove): change(ctx,"checks",row,{}))
	JournalUi.label(L.t("A new measure"),body)
	var what: LineEdit=field(L.t("What do you measure? For example: minutes for a changeover"),"MeasureWhat",body)
	var better:=OptionButton.new()
	better.name="MeasureBetter"
	better.add_item(L.t("Less is better."))
	better.add_item(L.t("More is better."))
	better.accessibility_name=L.t("Which way is better?")
	better.custom_minimum_size.y=JournalUi.TARGET
	body.add_child(better)
	var value: LineEdit=field(L.t("The figure before the change"),"MeasureValue",body)
	var day: LineEdit=field(L.t("On which day was it measured? (year-month-day)"),"MeasureDay",body,Journal.today())
	JournalUi.button(L.t("Save the figure"),"SaveMeasure",body,func():
		save_reading(ctx,{},what.text,["less","more"][better.selected],value.text,day.text))

static func reading(ctx: Dictionary, box: VBoxContainer, row: Dictionary, index: int, text: String) -> void:
	var value: LineEdit=field(text,"NextValue%d" % index,box)
	var day: LineEdit=field(L.t("On which day was it measured? (year-month-day)"),"NextDay%d" % index,box,Journal.today())
	JournalUi.button(L.t("Save the figure"),"SaveNext%d" % index,box,func(): save_reading(ctx,row,row.what,row.better,value.text,day.text))

static func save_reading(ctx: Dictionary, row: Dictionary, what: String, better: String, value: String, day: String) -> void:
	var refused: String=Journal.measure(row,ctx.about,what,better,L.typed_number(value),day.strip_edges())
	if refused=="": render(ctx,L.t("Saved on this device."))
	else: ctx.body.find_child("Feedback",true,false).text=L.t(refused)

## The figures as bars from 0, each with its day and value in words.
static func draw(row: Dictionary, box: VBoxContainer, index: int) -> void:
	var most: float=row.readings.reduce(func(top,one): return maxf(top,one.value),0.0)
	for at in row.readings.size():
		var one: Dictionary=row.readings[at]
		JournalUi.label(L.f(["Before (%s): %s","After (%s): %s","Sixty days later (%s): %s"][at],[one.day,L.num(one.value)]),box).name="Reading%d_%d" % [index,at]
		var bar:=ProgressBar.new()
		bar.name="Bar%d_%d" % [index,at]
		bar.show_percentage=false
		bar.max_value=most if most>0 else 1.0
		bar.step=0.0
		bar.value=one.value
		bar.custom_minimum_size.y=14
		box.add_child(bar)

## What the third figure says about the gain, without softening a loss.
static func verdict(row: Dictionary) -> String:
	var way: float=-1.0 if row.better=="less" else 1.0
	var gain: float=way*(row.readings[1].value-row.readings[0].value)
	var kept: float=way*(row.readings[2].value-row.readings[0].value)
	if gain<=0: return L.t("The change did not improve this measure, so there was no gain to keep.")
	if kept>=gain: return L.t("The gain held. One figure on one day can still be luck.")
	if kept>0: return L.f("Part of the gain faded: %s of the %s gained is left.",[L.num(kept),L.num(gain)])
	return L.t("The gain is gone: the figure is back where it started, or worse.")

## Adds `more` to one kept row, or deletes the row when `more` is empty.
static func change(ctx: Dictionary, key: String, row: Dictionary, more: Dictionary) -> void:
	var data: Dictionary=Journal.read()
	var at: int=data.get(key,[]).find(row)
	if at<0: return
	if more.is_empty(): data[key].remove_at(at)
	else: data[key][at].merge(more,true)
	var refused: String=Journal.store(data)
	render(ctx,L.t(refused if refused!="" else "Saved on this device."))

## One page to print in a browser.
static func page(row: Dictionary) -> String:
	var lines: Array=[[L.t("Action"),row.what],[L.t("Date"),row.due],[L.t("Who asks"),row.who]]
	if JournalUi.subject(row.about)!="": lines.append([L.t("Lesson or case"),JournalUi.subject(row.about)])
	return "<!DOCTYPE html>\n<html lang=\"%s\"><meta charset=\"utf-8\"><title>%s</title><body><h1>%s</h1>%s<p>%s</p></body></html>\n" % ["es" if L.spanish() else "en",L.t("One agreed action").xml_escape(),L.t("One agreed action").xml_escape(),
		"".join(lines.map(func(line): return "<h2>%s</h2><p>%s</p>" % [line[0].xml_escape(),line[1].xml_escape()])),L.t("Written by the player of a learning game. Nobody else has checked it.").xml_escape()]
