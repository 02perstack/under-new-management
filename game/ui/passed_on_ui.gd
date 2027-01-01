extends RefCounted
## #1580: one learner's shift goes to another with a note. Write the note and save the file; open it on the other computer; at the end compare
## what was written with what was needed.

const Passed=preload("res://game/sim/passed_on.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const L=preload("res://game/ui/localization.gd")

static func subject_name(row: Array) -> String:
	return L.t(row[1]) if not str(row[0]).begins_with("job:") else "%s %s" % [str(row[1]).get_slice(" ",0),L.job(str(row[1]).trim_prefix(str(row[1]).get_slice(" ",0)+" "))]

# ---------------------------------------------------------------- the first learner

static func open_writer(game) -> void:
	game.running=false
	var dialog=ConfirmationDialog.new()
	dialog.name="HandShiftOn"
	dialog.title="Hand this shift to another learner"
	dialog.ok_button_text="Save the shift with this note…"
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var words=Label.new()
	words.name="Explain"
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size=Vector2(760,0)
	words.text=L.t("The next person gets this floor as it is now, and only this note. Write what you would want to know. Nobody tells you here what you have forgotten.")
	body.add_child(words)
	var name_box=LineEdit.new()
	name_box.name="NoteFrom"
	name_box.placeholder_text="Your name"
	name_box.accessibility_name="Your name"
	name_box.max_length=Passed.MAX_NAME
	body.add_child(name_box)
	var subjects: Array=Passed.subjects(game.model)
	var rows: Array=[]
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.custom_minimum_size.y=minf(560,game.get_viewport().get_visible_rect().size.y-420)
	body.add_child(scroll)
	var note=VBoxContainer.new()
	note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(note)
	for index in Passed.MAX_LINES:
		var row=HBoxContainer.new()
		note.add_child(row)
		var about=OptionButton.new()
		about.name="About%d" % index
		about.accessibility_name="What this line is about"
		for subject in subjects: about.add_item(subject_name(subject))
		about.custom_minimum_size.x=260
		about.fit_to_longest_item=false
		row.add_child(about)
		var text=LineEdit.new()
		text.name="Line%d" % index
		text.placeholder_text="What the next person must know"
		text.accessibility_name="What the next person must know"
		text.max_length=Passed.MAX_TEXT
		text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(text)
		rows.append([about,text])
	dialog.confirmed.connect(func():
		var made: Dictionary=file_text(game,name_box.text,rows.map(func(row): return {"about":subjects[row[0].selected][0],"text":row[1].text}))
		if made.has("error"):
			words.text=L.t(made.error)
			return
		Exchange.save_json(dialog,"shift-handover.json",made.text,func(outcome: Dictionary):
			if outcome.has("error"): words.text=L.t(outcome.error)
			else:
				dialog.queue_free()
				game.set_status(L.t("The shift is saved with its note. Give the file to the next learner."))))
	Dialogs.present(game,dialog)
	name_box.grab_focus()

## The portable save of this floor with the note in it; this game itself stays as it is.
static func file_text(game, from: String, lines: Array) -> Dictionary:
	var copy=game.model.copy_model()
	var problem: String=Passed.write(copy,from,lines)
	if not problem.is_empty(): return {"error":problem}
	var data: Dictionary=JSON.parse_string(game.portable_save_text())
	data.current=copy.s
	data.ghost=null
	data.opening_shift={}
	data.tracked_order=-1
	data.erase("run_started") # the next learner's run begins when they take over
	data.name=L.f("Shift left by %s",[copy.s[Passed.KEY].from]).left(40)
	var text: String=JSON.stringify(data)
	return {"text":text} if not game.parse_save_text(text).is_empty() else {"error":"This shift cannot be handed on because its saved state did not validate."}

# ---------------------------------------------------------------- the second learner

static func open_file(game) -> void:
	game.running=false
	Exchange.open_json(game,game.MAX_SAVE_BYTES,func(outcome: Dictionary):
		var problem: String=str(outcome.error) if outcome.has("error") else check_file(game,outcome.text)
		if not problem.is_empty():
			game.refuse(problem)
			return
		game.shell.confirm_discard(L.t("Take over this shift?"),func(): take_over(game,outcome.text),L.t("It replaces the shift on the floor now. Saved games stay.")))

static func check_file(game, text: String) -> String:
	var data: Dictionary=game.parse_save_text(text)
	if data.is_empty(): return game.save_problem if game.save_problem in [game.FileVersion.NEWER,game.FileVersion.OLDER] else "This file is not a shift that this version can open."
	if not data.current.has(Passed.KEY): return "This saved game has no handover note. Open it as a portable save."
	return "" if int(data.current[Passed.KEY].opened)<0 else "Somebody has taken over this shift already. Use the file that the first learner saved."

static func take_over(game, text: String) -> String:
	var problem: String=check_file(game,text)
	if not problem.is_empty(): return problem
	game.restore_save_data(game.parse_save_text(text))
	Passed.open(game.model)
	game.ghost=game.model.copy_model()
	game.opening_shift=game.model.s.duplicate(true)
	if game.shell.is_open(): game.shell.enter_session()
	show_note(game)
	return ""

static func begin(game, style: String, text: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style(style)
	game.session_panels.directory=true
	game.report_text.set_meta("story",true)
	game.report_text.text=text

static func show_note(game) -> void:
	var note: Dictionary=Passed.data(game.model.s)
	var names: Dictionary={}
	for row in Passed.subjects(game.model): names[row[0]]=subject_name(row)
	var lines: Array=note.lines.map(func(row): return "• %s: %s" % [names.get(row.about,L.t("The shop as a whole")),row.text])
	begin(game,"HANDOVER NOTE","\n\n".join([L.f("%s left you this floor at minute %d, with this note:",[note.from,int(note.minute)]),"\n".join(lines) if not lines.is_empty() else L.t("The note is empty."),
		L.t("This is all you are told. Walk the floor before you trust it. The note stays on this page; at the end you compare it with what you needed.")]))
	game.report_link(L.t("The shift is over: compare the note with what was needed"),func():
		game.shell.confirm_discard(L.t("Is your shift over?"),func(): show_comparison(game),L.t("The comparison names everything that the note left out.")))
	game.open_detail_report()

## [what was needed, what the note said, when it was known, when it was over].
static func rows(state: Dictionary) -> Array:
	return Passed.compare(state).facts.map(func(fact): return [L.dynamic(str(fact.text)),L.t("NOT WRITTEN") if fact.lines.is_empty() else " / ".join(fact.lines),
		L.t("not yet") if int(fact.found)<0 else L.f("minute %d",[int(fact.found)]),L.t("still open") if int(fact.over)<0 else L.f("minute %d",[int(fact.over)])])

static func extra(state: Dictionary) -> String:
	var lines: Array=Passed.compare(state).extra
	return "" if lines.is_empty() else L.f("Written, though nothing was wrong with it: %s",[" / ".join(lines)])

const TALK="Talk about it together: which missing line cost the most time, and which line would you write now? The game knows what a line was about, not whether it was right."

static func show_comparison(game) -> void:
	var state: Dictionary=game.model.s
	var all: Array=rows(state)
	var missing: int=Passed.compare(state).facts.filter(func(fact): return fact.lines.is_empty()).size()
	var text: Array=[L.f("%d things were needed, and %d of them were not in the note.",[all.size(),missing])]
	for row in all: text.append("%s\n%s" % [row[0],L.f("In the note: %s. Known: %s. Over: %s.",row.slice(1))])
	if not extra(state).is_empty(): text.append(extra(state))
	text.append(L.t(TALK))
	begin(game,"NOTE AND NEED","\n\n".join(text))
	game.report_link(L.t("Save this comparison to print"),func():
		Exchange.save_text(game,"handover_comparison.html",page(state),func(outcome: Dictionary): game.set_status(outcome.get("error",L.t("Comparison saved. Open the page in a browser to print.")))))
	game.open_detail_report()

static func page(state: Dictionary) -> String:
	return Record.printable(L.f("Shift left by %s",[Passed.data(state).from]),[Record.table(["What was needed","What the note said","Known","Over"],rows(state)),
		"<p>%s</p><p>%s</p>" % [Report.escape(extra(state)),Report.escape(L.t(TALK))]])
