extends RefCounted
## The practice journal window (#542): write a short note beside a lesson or case, read earlier ones with their date, change
## and delete them. The store is practice_journal.gd. Notes are shown only here, never in the report panel.
const L=preload("res://game/ui/localization.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Module=preload("res://game/sim/method_module.gd")
const Text=preload("res://game/sim/module_text.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const TARGET=44

## The name of the lesson or case a note is about, in the current language; "" when this version no longer has it.
static func subject(about: String) -> String:
	var id: String=about.get_slice("/",1)
	match about.get_slice("/",0):
		"module":
			var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
			return Module.plain_title(loaded.module,"es" if L.spanish() else "en") if loaded.has("module") else ""
		"case":
			return L.dynamic(str(Cases.cases().get(id,{}).get("title","")))
		"role_day","dilemma","expect":
			var days=load("res://game/sim/role_day.gd")
			return days.text(days.entry_for(id).get("title",""),L.spanish())
		"hazard":
			var hazards=load("res://game/ui/plant_hazard_ui.gd")
			return str(hazards.text(hazards.find_case(id,hazards.cases()),"title"))
	return ""

## How long ago a day was, in plain words, with the day itself.
static func ago(day: String, today: String=Journal.today()) -> String:
	var days: int=Journal.days_between(day,today)
	if days<0: return L.f("Last practised on %s",[day])
	if days==0: return L.t("Last practised today")
	if days==1: return L.f("Last practised yesterday (%s)",[day])
	if days<14: return L.f("Last practised %d days ago (%s)",[days,day])
	if days<60: return L.f("Last practised %d weeks ago (%s)",[days/7,day])
	if days<365: return L.f("Last practised %d months ago (%s)",[days/30,day])
	return L.f("Last practised more than a year ago (%s)",[day])

## `about` "" lists every note.
static func open(parent: Node, about: String="") -> AcceptDialog:
	var dialog:=AcceptDialog.new()
	dialog.name="PracticeJournal"
	dialog.title=L.t("My practice journal")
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

static func label(text: String, parent: Node) -> Label:
	var made:=Label.new()
	made.text=text
	made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x=420
	parent.add_child(made)
	return made

static func button(text: String, node_name: String, parent: Node, pressed: Callable) -> Button:
	var made:=Button.new()
	made.name=node_name
	made.text=text
	made.custom_minimum_size.y=TARGET
	made.pressed.connect(pressed)
	parent.add_child(made)
	return made

## `editing` is the note being changed, {} when a new one is written. `message` says what just happened.
static func render(ctx: Dictionary, editing: Dictionary={}, message: String="") -> void:
	var body: VBoxContainer=ctx.body
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var found: Array=Journal.notes(ctx.about)
	if ctx.about!="": label(L.f("Notes about: %s",[subject(ctx.about)]),body).name="Subject"
	label(L.t("Your notes stay in a file on this device. No report, save, export or shared file contains them. Anyone who can open this game on this device can read them."),body)
	if Journal.kept_aside!="": label(L.f("The journal could not be read. It was kept as %s and a new one was started.",[Journal.kept_aside]),body)
	var field: LineEdit=null
	if ctx.about!="" or not editing.is_empty():
		field=LineEdit.new()
		field.name="NoteText"
		field.max_length=Journal.LIMIT
		field.text=editing.get("text","")
		field.placeholder_text=L.t("One or two sentences")
		field.accessibility_name=L.t("Your note")
		field.custom_minimum_size.y=TARGET
		body.add_child(field)
		var bar:=HFlowContainer.new()
		body.add_child(bar)
		var save:=func():
			var refused: String=Journal.add(ctx.about,field.text) if editing.is_empty() else Journal.change(editing,field.text)
			if refused=="": render(ctx,{},L.t("Note saved on this device."))
			else: body.find_child("Feedback",true,false).text=L.t(refused)
		field.text_submitted.connect(func(_text): save.call())
		button(L.t("Save note"),"SaveNote",bar,save)
		if not editing.is_empty(): button(L.t("Keep the old note"),"KeepNote",bar,func(): render(ctx))
	label(message,body).name="Feedback"
	if found.is_empty(): label(L.t("No notes yet.") if ctx.about!="" else L.t("No notes yet. Open a lesson or a case and choose My notes."),body)
	for index in found.size():
		var note: Dictionary=found[index]
		var card:=PanelContainer.new()
		card.theme_type_variation="NoteTint"
		body.add_child(card)
		var box:=VBoxContainer.new()
		card.add_child(box)
		var when: String=L.f("Written %s",[note.written])
		if note.has("changed"): when=L.f("Written %s, changed %s",[note.written,note.changed])
		if ctx.about=="" and subject(note.about)!="": when="%s · %s" % [subject(note.about),when]
		label(when,box).name="NoteWhen%d" % index
		var shown: Label=label(note.text,box)
		shown.name="Note%d" % index
		shown.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED # a note that happens to be a game word stays as typed
		var row:=HFlowContainer.new()
		box.add_child(row)
		button(L.t("Change"),"ChangeNote%d" % index,row,func(): render(ctx,note)).accessibility_name="%s: %s" % [L.t("Change"),when]
		var remove: Button=button(L.t("Delete"),"DeleteNote%d" % index,row,func(): ask_delete(ctx,note,index))
		remove.accessibility_name="%s: %s" % [remove.text,when]
	if field!=null:
		field.grab_focus()
		field.caret_column=field.text.length()
	else: ctx.dialog.get_ok_button().grab_focus()

## A deleted note is gone, so the button asks once more; moving on puts the question away.
static func ask_delete(ctx: Dictionary, note: Dictionary, index: int) -> void:
	var remove: Button=ctx.body.find_child("DeleteNote%d" % index,true,false)
	if not remove.has_meta("asked"):
		var before: Array=[remove.text,remove.accessibility_name]
		remove.set_meta("asked",true)
		remove.text=L.t("Press again to delete for good")
		remove.accessibility_name=remove.text
		remove.focus_exited.connect(func():
			remove.remove_meta("asked")
			remove.text=before[0]
			remove.accessibility_name=before[1],CONNECT_ONE_SHOT)
		return
	var refused: String=Journal.delete(note)
	render(ctx,{},L.t("Note deleted.") if refused=="" else L.t(refused))
