extends RefCounted
## #1590: the weekly review on one screen. A row per measure: its owner, the figure, what the owner says, the last action, help and the next action.
## The page is one dialog that the group reads together; everything typed is kept in the saved game.

const Review=preload("res://game/sim/weekly_review.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const NAMES={"delivery":"Deliveries","quality":"Quality","safety":"Safety","machines":"Machines","material":"Material","cash":"Cash"}
const FIGURES={"delivery":"%d of %d on time","quality":"%d of %d right the first time","safety":"%d machines stopped for safety","machines":"%d of %d machines run","material":"%d orders wait for material"}

static func open(game) -> void:
	game.running=false
	var dialog=AcceptDialog.new()
	dialog.name="WeeklyReview"
	dialog.title="Weekly review"
	dialog.ok_button_text="Close"
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.custom_minimum_size=game.get_viewport().get_visible_rect().size-Vector2(80,170) # the whole review on one screen
	dialog.add_child(scroll)
	var body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	fill(game,body)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(game,dialog)

static func label(text: String, width: float=0.0) -> Label:
	var made=Label.new()
	made.text=text
	made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x=width
	made.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return made

static func field(node_name: String, caption: String, text: String, limit: int, change: Callable) -> LineEdit:
	var made=LineEdit.new()
	made.name=node_name
	made.text=text
	made.max_length=limit
	made.accessibility_name=caption
	made.placeholder_text=caption
	made.custom_minimum_size.x=150
	made.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	made.text_changed.connect(change)
	return made

static func figure(measure: String, numbers: Array) -> String:
	if measure=="cash": return L.money(int(numbers[0]))
	return L.f(FIGURES[measure],numbers.map(func(number): return int(number)))

static func fill(game, body: VBoxContainer, note: String="", focus: String="") -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var model=game.model
	var button=func(parent: Control, node_name: String, text: String, action: Callable) -> void:
		var made=Button.new()
		made.name=node_name
		made.text=L.t(text)
		made.pressed.connect(action)
		parent.add_child(made)
	if not note.is_empty(): body.add_child(label(note))
	var review: Dictionary=Review.data(model.s)
	var grid=GridContainer.new()
	grid.name="Lines"
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",6)
	if review.open.is_empty():
		body.add_child(label(L.t("Give each measure one owner. One person speaks for a line; nobody owns a line together. Leave a measure empty to keep it out of this review.")))
		grid.columns=3
		body.add_child(grid)
		for measure in Review.MEASURES:
			grid.add_child(label(L.t(NAMES[measure]),130))
			grid.add_child(field("Owner_"+measure,L.f("Owner of %s",[L.t(NAMES[measure])]),str(review.owners.get(measure,"")),Review.MAX_NAME,func(text: String): Review.assign(model,measure,text)))
			var left: Dictionary=Review.pending(model.s,measure)
			grid.add_child(label(L.f("Action from the last review: %s",[left.action]) if not left.is_empty() else "",420))
		button.call(body,"OpenReview","Open the review",func():
			var problem: String=Review.begin(model)
			fill(game,body,L.t(problem),"" if problem.is_empty() else "OpenReview"))
	else:
		var asked: bool=review.open.asked
		body.add_child(label(L.t("The chair asks each owner in turn. Green or red, what helps, one action." if asked else "Who has a red line? Say it now, before the chair asks. It earns credit.")))
		grid.columns=5
		body.add_child(grid)
		for head in ["Measure, owner and figure","The owner says","Last action","Help I need","My one action"]: grid.add_child(label(L.t(head)))
		for measure in review.open.lines:
			var row: Dictionary=review.open.lines[measure]
			# The owner speaks first: the figure appears beside what was said.
			var shown: String=L.t("after you speak") if str(row.says).is_empty() else figure(measure,row.figure)
			if row.bad and row.says=="green": shown+="\n"+L.t("The figure is red.")
			if row.first: shown+="\n"+L.t("said first")
			grid.add_child(label("%s: %s\n%s" % [L.t(NAMES[measure]),row.owner,shown],290))
			var says=HBoxContainer.new()
			grid.add_child(says)
			for colour in ["green","red"]:
				var word: String="Green" if colour=="green" else "Red"
				button.call(says,"Say_%s_%s" % [measure,colour],("● " if row.says==colour else "")+L.t(word),func():
					Review.say(model,measure,colour)
					fill(game,body,"","Say_%s_%s" % [measure,colour]))
			var last=HBoxContainer.new()
			grid.add_child(last)
			if not str(row.last).is_empty():
				last.add_child(label(row.last+(L.f(" (carried %d times)",[int(row.carried)]) if int(row.carried)>1 else ""),200))
				for done in [true,false]: button.call(last,"Done_%s_%s" % [measure,done],("● " if int(row.done)==int(done) else "")+L.t("Done" if done else "Not done"),func():
					Review.answer(model,measure,done)
					fill(game,body,"","Done_%s_%s" % [measure,done]))
			for part in [["help","Help I need"],["action","My one action"]]:
				grid.add_child(field("%s_%s" % [part[0].capitalize(),measure],"%s: %s" % [L.t(part[1]),L.t(NAMES[measure])],str(row[part[0]]),Review.MAX_TEXT,func(text: String): Review.write(model,measure,part[0],text)))
		var before: Dictionary=Review.last_lesson(model.s)
		if not before.is_empty():
			var used=HBoxContainer.new()
			body.add_child(used)
			used.add_child(label(L.f("Did %s use your last lesson? %s",[before.to,before.lesson]),500))
			for yes in [true,false]: button.call(used,"Used_%s" % yes,("● " if int(review.open.used)==int(yes) else "")+L.t("Yes" if yes else "No"),func():
				review.open.used=int(yes)
				fill(game,body,"","Used_%s" % yes))
		var lesson=HBoxContainer.new()
		body.add_child(lesson)
		lesson.add_child(label(L.t("One lesson for another team"),200))
		lesson.add_child(field("Lesson",L.t("The lesson"),str(review.open.lesson),Review.MAX_TEXT,func(text: String): Review.send_lesson(model,text,review.open.to)))
		lesson.add_child(field("LessonTo",L.t("Which team"),str(review.open.to),Review.MAX_NAME,func(text: String): Review.send_lesson(model,review.open.lesson,text)))
		var end=HBoxContainer.new()
		body.add_child(end)
		if not asked: button.call(end,"AskLines","The chair asks for the lines",func():
			Review.ask(model)
			fill(game,body,"","CloseReview"))
		button.call(end,"CloseReview","Close the review",func():
			var problem: String=Review.finish(model)
			fill(game,body,L.t("The review is closed. Its actions come back in the next one.") if problem.is_empty() else L.t(problem),"" if problem.is_empty() else "CloseReview"))
	var totals: Dictionary=Review.totals(model.s)
	var sums: Array=totals.credit.keys().map(func(name): return "%s %d" % [name,int(totals.credit[name])])
	if not sums.is_empty(): body.add_child(label(L.f("Said it was red before anybody asked: %s",[", ".join(sums)])))
	if totals.sent>0: body.add_child(label(L.f("Lessons sent to another team: %d. Used there: %d.",[totals.sent,totals.used])))
	var target: Control=body.find_child(focus,true,false) if not focus.is_empty() else null
	if target==null: target=body.find_children("*","LineEdit",true,false).front()
	if target!=null and target.is_inside_tree(): target.grab_focus()
