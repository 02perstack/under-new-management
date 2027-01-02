extends RefCounted
## Module player (ACC-1861): opens a method module from Training/modules/ in a dialog, shows each scenario's data, lets the
## player do the task (numbers, a register table or a decision), marks it with method_module.gd, records the evidence in the
## save section method_modules (method_modules.gd) and shows feedback, the rubric result and the misconceptions found.
## Every control is an ordinary focusable control, 44 pixels or more high, so keyboard and controller work. Text from module
## data is picked by language; screen words go through L.t. No random numbers.
const L=preload("res://game/ui/localization.gd")
const Network=preload("res://game/network_policy.gd")
const Text=preload("res://game/sim/module_text.gd")
const Figures=preload("res://game/sim/figure_labels.gd")
const Module=preload("res://game/sim/method_module.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const RegisterTable=preload("res://game/ui/register_table.gd")
const DiagramBuilder=preload("res://game/ui/diagram_builder.gd")
const TalkPage=preload("res://game/ui/talk_page.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const SharedIdeas=preload("res://game/sim/shared_ideas.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const FloorWalk=preload("res://game/ui/floor_walk.gd")
const FollowUp=preload("res://game/ui/follow_up_ui.gd")
const Glossary=preload("res://game/ui/glossary.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const LessonLink=preload("res://game/ui/lesson_link.gd")
const TARGET=44
const QUESTION=760 # widest question before it wraps beside its answer box
const MARGINS=Vector2i(32,48) # of the screen left free around a lesson
const SIDE=400 # width of the charts beside the work; a table with a rank and two answers still fits next to them
## The desks a floor task sends the player to, by the name it quotes (T-061).
const DESKS={"Safety and quality desk":"operations_desk","Finance desk":"finance_surface","Constraint and flow":"inventory_surface","Inventory ledger":"inventory_surface","Orders":""}

static func lang() -> String:
	return "es" if L.spanish() else "en"

## The report-panel list of modules, reached from the case files.
static func show_list(game) -> void:
	load("res://game/ui/lesson_list.gd").show(game)

static func open(game, id: String, scenario: String="") -> AcceptDialog:
	var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
	if loaded.has("error"):
		game.refuse("This module cannot be opened.")
		return null
	var dialog:=AcceptDialog.new()
	dialog.name="ModulePlayer"
	dialog.title=Module.plain_title(loaded.module,lang())
	dialog.ok_button_text=L.t("Close")
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(820,520)
	scroll.follow_focus=true # a wide register scrolls to the control the keyboard reaches
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	# T-046: the charts that grow with the answers stand beside the work, so they stay in view while it scrolls.
	var beside:=ScrollContainer.new()
	beside.follow_focus=true
	beside.name="Beside"
	beside.custom_minimum_size.x=SIDE
	beside.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var side:=VBoxContainer.new()
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	beside.add_child(side)
	var page:=HBoxContainer.new()
	page.add_child(scroll)
	page.add_child(beside)
	dialog.add_child(page)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(game,dialog,Vector2i(game.get_viewport().get_visible_rect().size)-MARGINS)
	var ctx:={"game":game,"module":loaded.module,"body":body,"side":side,"scenario":scenario if not scenario.is_empty() else str(loaded.module.scenarios[0].id)}
	var stopped: Dictionary=Place.at("module/"+id,loaded.module)
	if not stopped.is_empty():
		if scenario.is_empty(): ctx.scenario=stopped.scenario # a link to one task goes to that task
		ctx.drafts=stopped.drafts
		Modules.resume(game.model,id,stopped.book)
	render(ctx)
	if not stopped.is_empty(): body.move_child(label(L.t("You are back where you stopped, with your answers."),body),1)
	return dialog

## #1689: written after every answer, so that a power cut costs one at most. A check before the lesson promises that nothing is
## saved, and a passed lesson has nothing left to go on with.
static func keep_place(ctx: Dictionary) -> void:
	if ctx.has("check") or not is_instance_valid(ctx.game): return
	var id: String=str(ctx.module.id)
	var book: Dictionary=Modules.book(ctx.game.model,id)
	if Rubric.evaluate(ctx.module,book,lang()).status=="passed": return Place.drop("module/"+id)
	var drafts: Dictionary=ctx.get("drafts",{}).duplicate()
	for name in drafts.keys(): if name.begins_with("check "): drafts.erase(name)
	var unsaved: String=Place.keep("module/"+id,ctx.module,{"scenario":ctx.scenario,"drafts":drafts,"book":book})
	if unsaved!="": ctx.game.set_status(L.t(unsaved))

static func label(text: String, parent: Control, wrap: bool=true) -> Label:
	var l:=Label.new()
	l.text=text
	if wrap:
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x=760
	parent.add_child(l)
	return l

static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

## The name of a figure in the module's data ("fixed_cost" shows as Fixed cost). A short code such as A or H1 names a
## machine, an item or a hazard, and stays as it is.
static func data_name(key: String) -> String:
	if key.length()<=2: return key.to_upper()
	if key=="start": return L.t("Opening level") # "Start" is a button elsewhere
	var words: String=key.replace("_"," ")
	return L.t(words.left(1).to_upper()+words.substr(1))

## One figure as text: numbers in the player's format, true and false as yes and no, a record as its named figures.
static func data_value(value) -> String:
	if value is bool: return L.t("yes") if value else L.t("no")
	if value is int or value is float: return L.num(value)
	if value is Array: return ("; " if value.any(func(x): return x is Array or x is Dictionary) else " · ").join(value.map(data_value))
	if value is Dictionary: return ", ".join(value.keys().map(func(k): return "%s %s" % [data_name(str(k)),data_value(value[k])]))
	return data_name(str(value))

## The data a scenario shows, as plain lines: a list or a record gets one line per entry.
static func data_lines(data: Dictionary) -> Array[String]:
	var out: Array[String]=[]
	for k in data:
		var v=data[k]
		if v is Array or v is Dictionary:
			out.append(data_name(str(k))+":")
			if v is Array: for i in v.size(): out.append("  %d. %s" % [i+1,data_value(v[i])])
			else: for name in v: out.append("  %s: %s" % [data_name(str(name)),data_value(v[name])])
		else: out.append("%s: %s" % [data_name(str(k)),data_value(v)])
	return out

## V13: the title of a page, under the case files' ribbon.
static func heading(ctx: Dictionary, text: String) -> Label:
	var ribbon: Label=label(text,ctx.body)
	ribbon.name="TaskRibbon"
	ribbon.add_theme_font_override("font",UiTheme.heading_font())
	ribbon.add_theme_color_override("font_color",UiTheme.CREAM)
	var family: Array=ctx.game.session_panels.report_family("CASE FILE")
	var band: StyleBoxFlat=UiTheme.panel_style(Color(family[0]),10,UiTheme.INK,0,0)
	band.set_content_margin_all(10)
	band.border_width_left=9
	band.content_margin_left=20
	band.border_color=Color(family[1])
	ribbon.add_theme_stylebox_override("normal",band)
	var focus: StyleBoxFlat=band.duplicate() # a focused label draws this instead of its band
	focus.set_border_width_all(3)
	focus.border_width_left=9
	ribbon.add_theme_stylebox_override("focus",focus)
	return ribbon

static func button(text: String, node_name: String, parent: Control, pressed: Callable) -> Button:
	var made:=Button.new()
	made.name=node_name
	made.text=text
	made.custom_minimum_size.y=TARGET
	made.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	made.pressed.connect(pressed)
	parent.add_child(made)
	return made

## Opens one scenario from the top, with the keyboard on it.
static func go_to(ctx: Dictionary, scenario_id: String) -> void:
	ctx.erase("check")
	ctx.scenario=scenario_id
	keep_place(ctx)
	render(ctx)
	ctx.body.get_parent().scroll_vertical=0
	ctx.body.find_child("scenario_"+scenario_id,true,false).grab_focus()

# ---- the check before a lesson (#542) --------------------------------------------------------------------------------
# The module's own questions without feedback. The answers live in ctx.check until the page closes: no attempt, no score,
# no practice day. The unfamiliar last case is left out, so it stays unfamiliar.

static func check_question(ctx: Dictionary, at: int) -> void:
	ctx.check.at=at
	ctx.scenario=str(ctx.module.scenarios[at].id)
	render(ctx)
	read_from_top(ctx)

## A new page starts at its title: a screen reader reads it, and Tab goes to the first answer.
static func read_from_top(ctx: Dictionary) -> void:
	var ribbon: Label=ctx.body.find_child("TaskRibbon",true,false)
	ribbon.focus_mode=Control.FOCUS_ALL
	ctx.body.get_parent().scroll_vertical=0
	ribbon.grab_focus()

static func answered(response: Dictionary) -> bool:
	return str(response.get("choice",""))!="" or not response.get("said",[]).is_empty() or not response.get("values",{}).is_empty() or not response.get("links",[]).is_empty() or not response.get("state",{}).get("cells",{}).is_empty()

static func check_answer(ctx: Dictionary, response: Dictionary) -> void:
	if answered(response): Rubric.record(ctx.check.book,ctx.scenario,Module.check_task(ctx.module,ctx.scenario,response,lang()).metrics)
	if ctx.check.at+1<ctx.module.scenarios.size(): check_question(ctx,ctx.check.at+1)
	else: show_check(ctx)

static func show_check(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	clear(ctx.body)
	clear(ctx.side)
	ctx.side.get_parent().hide()
	heading(ctx,L.t("What you can already do"))
	label(L.t("This was not an attempt: nothing was saved and no score changed. It looks at one set of answers, so take it as a hint."),ctx.body)
	var score: Dictionary=Rubric.evaluate(m,ctx.check.book,lang())
	for i in score.outcomes.size():
		var line: Dictionary=score.outcomes[i]
		var goal: String=Text.pick(m.outcomes.filter(func(o): return str(o.id)==line.id)[0].text,lang())
		var short: Array=Rubric.held_back(m.rubric.outcomes[i],line.level,ctx.check.book)
		var found: String="You can already do this: %s" if line.level==line.max else ("Not checked: %s" if short.is_empty() else "Look at this part: %s")
		label(L.f(found,[goal]),ctx.body).name="Known_"+line.id
		if not short.is_empty(): button(L.f("Open: %s",[Text.pick(Module.scenario(m,short[0]).title,lang())]),"LookAt_"+line.id,ctx.body,func(): go_to(ctx,short[0]))
	button(L.t("Go to the lesson"),"ToLesson",ctx.body,func(): go_to(ctx,str(m.scenarios[0].id)))
	read_from_top(ctx)

static func render(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	var body: VBoxContainer=ctx.body
	var model=ctx.game.model
	clear(body)
	clear(ctx.side)
	label(Module.review_label(m,lang()),body)
	if m.has("place"): label(Module.Reviews.place_line("module/"+str(m.id),m),body).name="Place"
	if Module.law_label(m,lang())!="": label(Module.law_label(m,lang()),body).name="LawChecked"
	var checking: bool=ctx.has("check")
	var nav:=HFlowContainer.new()
	body.add_child(nav)
	if checking: label(L.f("Check before the lesson, question %d of %d. Leave a question empty to skip it. You see no marks until the end, and nothing is saved.",[ctx.check.at+1,m.scenarios.size()]),body).name="CheckIntro"
	ctx.tabs={}
	for s in [] if checking else m.scenarios+[m.follow_up_case]:
		var b:=Button.new()
		b.name="scenario_"+str(s.id)
		b.text=Text.pick(s.title,lang())
		b.custom_minimum_size.y=TARGET
		b.toggle_mode=true
		b.button_pressed=str(s.id)==ctx.scenario
		var sid: String=str(s.id)
		b.pressed.connect(func():
			ctx.scenario=sid
			keep_place(ctx)
			render(ctx))
		nav.add_child(b)
		ctx.tabs[sid]=b
	mark_tabs(ctx)
	if not checking:
		var aids:=HFlowContainer.new() # optional, so quiet
		body.add_child(aids)
		button(L.t("Check what you already know"),"CheckFirst",aids,func():
			ctx.check={"book":Rubric.new_book(),"at":0}
			check_question(ctx,0)).theme_type_variation="ChipButton"
		button(L.t("My notes"),"MyNotes",aids,func(): JournalUi.open(body.get_window(),"module/"+str(m.id))).theme_type_variation="ChipButton"
	var s: Dictionary=Module.scenario(m,ctx.scenario)
	# V13: the case-file page. The task leads under the case files' ribbon, its facts sit on one card, then the work.
	heading(ctx,Text.pick(s.title,lang()))
	var facts:=PanelContainer.new()
	facts.name="TaskCard"
	facts.theme_type_variation="NoteTint"
	body.add_child(facts)
	var card:=VBoxContainer.new()
	facts.add_child(card)
	label(Figures.mark(Text.pick(s.brief,lang()),m.get("figures",[])),card)
	if s.has("walk"): card.add_child(PageChart.walk(L.t("Your walk"),s.walk.map(func(stop): return [Text.pick(stop.place,lang()),Text.pick(stop.seen,lang())])))
	for one in s.get("tables",[]): facts_table(one,card)
	if s.has("sheet"): label(Figures.mark("\n".join(s.sheet.map(func(line): return Text.pick(line,lang()))),m.get("figures",[])),card) # the facts, in both languages
	elif not s.has("tables") and not s.get("data",{}).is_empty(): label("\n".join(data_lines(s.data)),card)
	if s.get("data",{}).has("readings"): card.add_child(PageChart.readings(L.t("The readings in time order"),s.data.readings))
	label("%s: %s" % [L.t("What is imperfect"),Figures.mark(Text.pick(s.imperfect,lang()),m.get("figures",[]))],card)
	var words: Array=Module.words(m,str(s.id),lang())
	if not words.is_empty():
		label(L.t("Hard words here. Choose one to see what it means."),card)
		var row:=HFlowContainer.new()
		row.name="HardWords"
		card.add_child(row)
		var meaning: Label=label("",card)
		meaning.name="WordMeaning"
		Glossary.show_words(row,meaning,words)
		for b in row.get_children(): b.theme_type_variation="ChipButton"
	label(Figures.legend(m),card).name="Figures"
	if s.has("trial"): show_trial(ctx,s.trial)
	var feedback:=VBoxContainer.new()
	feedback.name="Feedback"
	var task: Dictionary=s.task
	var submit:=func(response: Dictionary):
		if checking:
			check_answer(ctx,response)
			return
		var before: String=Rubric.evaluate(m,Modules.book(model,str(m.id)),lang()).status
		var result: Dictionary=Modules.attempt(model,m,str(s.id),response,lang())
		var unsaved: String=Journal.practise(str(m.id),str(s.id),Modules.book(model,str(m.id)).attempts.back().metrics) if not result.has("error") and answered(response) else ""
		var now: String=Rubric.evaluate(m,Modules.book(model,str(m.id)),lang()).status
		if unsaved=="" and now=="passed": unsaved=Journal.practise(str(m.id),"passed")
		if unsaved=="" and now!=before and now!="pending": unsaved=LearnerRecord.keep_lesson("module",str(m.id),Text.pick(m.title,"en"),"passed" if now=="passed" else "not passed yet",{"ideas":SharedIdeas.of_book(m,Modules.book(model,str(m.id)))})
		if unsaved!="": ctx.game.set_status(L.t(unsaved))
		if not result.has("error"): result.rivals=Module.compared(m,str(s.id),response,lang())
		result.passed=now=="passed" and before!="passed"
		keep_place(ctx)
		show_result(ctx,feedback,result)
	var add_check:=func(answer: Callable):
		var last_question: bool=checking and ctx.check.at+1==m.scenarios.size()
		var check: Button=button(L.t("Check my answer" if not checking else ("See what I can already do" if last_question else "Next question")),"CheckButton",body,func():
			var response: Dictionary=answer.call()
			if response.get("refused","")=="": return submit.call(response)
			clear(feedback)
			label(response.refused,feedback).name="Refused")
		check.size_flags_horizontal=Control.SIZE_FILL
	# What was entered so far stays with its case while the lesson is open; a check before the lesson keeps its own.
	var draft: Dictionary=ctx.get_or_add("drafts",{}).get_or_add(("check " if checking else "")+str(s.id),{})
	var tried: int=Rubric.attempts_of(Modules.book(model,str(m.id)),str(s.id))
	var plots: Array=[] # beside the answer; a fish needs the whole width, and in a small window the table does
	var small: bool=UiTheme.compact_window(UiTheme.window_pixels(ctx.game.get_window()))
	var draw_plots:=func(response: Dictionary):
		var now: Array=Module.charts(m,str(s.id),response,lang())
		for i in now.size(): plots[i].show_plot(now[i])
	for one in Module.charts(m,str(s.id),{"state":Module.Reg.new_state(Module.register_spec(m,str(s.id)))},lang()):
		plots.append(PageChart.plot(one))
		(body if one.kind=="fish" or small else ctx.side).add_child(plots[-1])
	ctx.side.get_parent().visible=ctx.side.get_child_count()>0
	match str(task.type):
		"calculation","chart":
			var boxes: Dictionary={}
			var typed_now:=func() -> Dictionary:
				var values: Dictionary={}
				for id in boxes:
					var typed: Variant=L.typed_number(boxes[id].text)
					if typed!=null: values[id]=typed
				return {"values":values}
			for item in task.items:
				var row:=HBoxContainer.new()
				body.add_child(row)
				var asked:=label(Text.pick(item.label,lang()),row,false)
				if asked.get_combined_minimum_size().x>QUESTION: # a long question wraps beside its box instead of widening the page
					asked.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
					asked.custom_minimum_size.x=QUESTION
				var box:=LineEdit.new()
				box.name="item_"+str(item.id)
				box.custom_minimum_size=Vector2(140,TARGET)
				box.placeholder_text="—"
				box.accessibility_name=Text.pick(item.label,lang())
				row.add_child(box)
				boxes[str(item.id)]=box
				box.text=str(draft.get(str(item.id),""))
				box.text_changed.connect(func(text: String): draft[str(item.id)]=text)
				box.focus_exited.connect(func(): # the player sees what was read
					var read: Variant=L.typed_number(box.text)
					if read!=null: box.text=L.typed_text(read)
					keep_place(ctx))
				if not plots.is_empty(): box.text_changed.connect(func(_text): draw_plots.call(typed_now.call()))
			add_check.call(func():
				for box in boxes.values():
					if box.text.strip_edges()!="" and L.typed_number(box.text)==null: return {"refused":"%s: %s" % [box.accessibility_name,L.number_help(box.text)]}
				return typed_now.call())
		"register":
			if task.has("criteria"): # T-052: the goals give the insight away, so the player decides first
				label(L.t("How your plan is scored" if tried>0 else "Decide first. After your first check you see the goals your plan is scored on."),body).name="Goals"
				if tried>0:
					for c in task.criteria: label("- "+Text.pick(c.text,lang()),body)
			var table:=RegisterTable.new()
			table.name="Register"
			body.add_child(table)
			table.marks=not checking
			table.tries=tried
			table.explains=false # show_result() puts the result before the reasons
			table.setup(Module.register_spec(m,str(s.id)),draft.get_or_add("state",Module.Reg.new_state(Module.register_spec(m,str(s.id)))))
			table.changed.connect(keep_place.bind(ctx))
			table.checked.connect(func(_r): submit.call({"state":table.state}))
			if task.has("stream"): show_stream(ctx,task.stream,table)
			if not plots.is_empty(): table.changed.connect(func(): draw_plots.call({"state":table.state}))
			if checking: add_check.call(func():
				var told: String=table.take_refusal()
				return {"state":table.state} if told=="" else {"refused":told})
			elif task.has("criteria"):
				var keep:=Button.new()
				keep.name="SaveWork"
				keep.text=L.t("Save my plan to a file")
				keep.custom_minimum_size.y=TARGET
				keep.pressed.connect(func(): save_text(ctx,keep,"%s-%s-plan.md" % [m.id,s.id],work_text(m,str(s.id),table.state)))
				body.add_child(keep)
		"diagram":
			var builder:=DiagramBuilder.new()
			builder.name="Diagram"
			body.add_child(builder)
			builder.links=draft.get("links",[])
			builder.setup(task)
			builder.changed.connect(func():
				draft.links=builder.links
				keep_place(ctx))
			add_check.call(func(): return {"links":builder.links})
		"talk":
			var talk:=TalkPage.new()
			talk.name="Talk"
			body.add_child(talk)
			talk.setup(task,draft.get("said",[]))
			talk.spoken.connect(func():
				draft.said=talk.said
				keep_place(ctx))
			talk.restarted.connect(func():
				draft.erase("said")
				keep_place(ctx))
			talk.restarted.connect(func(): clear(feedback))
			if checking: add_check.call(func(): return {"said":talk.said})
			else: talk.finished.connect(func(): submit.call({"said":talk.said})) # the talk marks itself when the last line is said
		"decision":
			var chosen:=[str(draft.get("choice",""))]
			var group:=ButtonGroup.new()
			for at in Text.mixed(task.options.size(),[m.id,s.id,tried]):
				var o: Dictionary=task.options[at]
				var b:=Button.new()
				b.name="option_"+str(o.id)
				b.text=Text.pick(o.label,lang())
				b.toggle_mode=true
				b.button_group=group
				b.custom_minimum_size=Vector2(760,TARGET)
				b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				b.alignment=HORIZONTAL_ALIGNMENT_LEFT
				var oid: String=str(o.id)
				b.button_pressed=oid==chosen[0]
				b.pressed.connect(func():
					chosen[0]=oid
					draft.choice=oid
					keep_place(ctx))
				body.add_child(b)
			add_check.call(func(): return {"choice":chosen[0]})
	var submit_button: Button=body.find_child("CheckButton",true,false)
	if submit_button!=null: submit_button.theme_type_variation="AccentButton"
	body.add_child(feedback)
	if checking:
		if ctx.check.at+1<m.scenarios.size(): button(L.t("Stop and see my result"),"StopCheck",body,func(): show_check(ctx))
		return
	var summary:=VBoxContainer.new()
	summary.name="Summary"
	body.add_child(summary)
	ctx.summary=summary
	show_summary(ctx)
	if not load("res://game/ui/plant_hazard_ui.gd").trainer(ctx.game): return # T-044: a learner never meets the answers
	var pack:=Button.new()
	pack.name="InstructorPack"
	pack.theme_type_variation="ChipButton"
	pack.text=L.t("Instructor pack (contains the answers)")
	pack.custom_minimum_size.y=TARGET
	pack.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	pack.pressed.connect(func(): show_pack(ctx))
	body.add_child(pack)

## T-055: a tick for a part that is right, a ring with a dot for one that was tried, a ring for the rest. The mark always has
## the same width, so no tab moves under the pointer.
static func mark_tabs(ctx: Dictionary) -> void:
	var last: Dictionary=Rubric.latest(Modules.book(ctx.game.model,str(ctx.module.id)))
	for sid in ctx.tabs:
		var state: String="right" if last.has(sid) and last[sid].metrics.get("all_right",false) else ("tried" if last.has(sid) else "")
		var tab: Button=ctx.tabs[sid]
		var shape: String="<path d='M4 12 L9 17 L18 5' fill='none' stroke-width='3' stroke='#%s'/>" if state=="right" else "<circle cx='11' cy='11' r='7' fill='none' stroke-width='2' stroke='#%s'/>"
		if state=="tried": shape+="<circle cx='11' cy='11' r='3.2'/>"
		tab.icon=UiTheme.picture(shape % UiTheme.INK.to_html(false),Vector2i(20,20))
		tab.accessibility_name="%s: %s" % [tab.text,L.t({"right":"all correct","tried":"tried","":"not tried"}[state])]

## T-050: figures in rows and columns, so that the page needs few sentences.
static func facts_table(table: Dictionary, parent: Control) -> void:
	label(Text.pick(table.title,lang()),parent).add_theme_font_override("font",UiTheme.heading_font())
	var grid:=GridContainer.new()
	grid.name="Facts"
	grid.columns=table.columns.size()
	grid.add_theme_constant_override("h_separation",18)
	parent.add_child(grid)
	var long: Array[Label]=[]
	for row in [table.columns]+table.rows:
		for cell in row:
			var l:=Label.new()
			l.text=L.num(cell) if cell is float else Text.pick(cell,lang())
			grid.add_child(l)
			var size: int=l.get_theme_font_size("font_size")
			if row==table.columns: l.add_theme_font_override("font",UiTheme.heading_font())
			l.size_flags_vertical=Control.SIZE_SHRINK_END if row==table.columns else Control.SIZE_SHRINK_BEGIN
			var wide: float=l.get_combined_minimum_size().x
			if row!=table.columns:
				if wide>size*15.0: long.append(l)
			elif wide>size*6.0:
				l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				l.custom_minimum_size.x=size*6.0
	# A table that fits with every text on one line stays as it is. In a wider one, the columns with long texts share the page.
	if grid.get_combined_minimum_size().x<=QUESTION: return
	for l in long:
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x=l.get_theme_font_size("font_size")*10.0
		l.size_flags_horizontal=Control.SIZE_EXPAND_FILL

## Trying a setting before answering: one button for each, and what came of the ones tried, as bars and as text.
static func show_trial(ctx: Dictionary, trial: Dictionary) -> void:
	label(L.t("Try each setting before you answer."),ctx.body)
	var buttons:=HFlowContainer.new()
	ctx.body.add_child(buttons)
	var shown:=VBoxContainer.new()
	shown.name="Trial"
	ctx.body.add_child(shown)
	var tried: Dictionary={} # setting: its figures
	for i in trial.responses.size():
		button(Text.pick(trial.responses[i].label,lang()),"try_%d" % i,buttons,func():
			if not tried.has(i): tried[i]=Module.try_setting(trial,i)
			var order: Array=tried.keys()
			order.sort()
			clear(shown)
			var rows: Array=tried[i].keys().map(func(fact):
				var values: Array=order.map(func(k): return tried[k][fact])
				return {"name":L.t(fact),"values":values,"shown":values.map(func(v): return L.num(snappedf(v,0.01)))})
			var names: Array=order.map(func(k): return Text.pick(trial.responses[k].label,lang()))
			shown.add_child(PageChart.compare(L.t("What each setting did"),names,rows,-1))
			for row in rows: label("%s: %s" % [row.name,"; ".join(range(names.size()).map(func(k): return "%s: %s" % [names[k],row.shown[k]]))],shown)
			label("%s: %s" % [L.t("What this leaves out"),Text.pick(trial.leaves_out,lang())],shown))

## The value stream map: it is drawn from the player's own figures and grows with every one of them. `now` holds the cells of today's
## line, for a map to compare with.
static func show_stream(ctx: Dictionary, stream: Dictionary, table: RegisterTable) -> void:
	if stream.has("now"): stream_page(ctx.body,L.t("The line today"),Module.stream_map(stream,table.spec,stream.now,lang()))
	var mine:=VBoxContainer.new()
	mine.name="StreamMap"
	ctx.body.add_child(mine)
	var redraw:=func():
		clear(mine)
		stream_page(mine,L.t("Your map"),Module.stream_map(stream,table.spec,table.state.cells,lang()))
	table.changed.connect(redraw)
	redraw.call()

static func stream_page(parent: Control, title: String, map: Dictionary) -> void:
	var chart=PageChart.stream(title,map)
	parent.add_child(chart)
	var shown:=func(v) -> String: return "?" if v==null else L.num(snappedf(v,0.01))
	label("%s. %s. %s." % [title,"; ".join(map.steps.map(func(step): return L.f("%s: waits %s days, work %s",[step.name,shown.call(step.days),shown.call(step.work)+" "+map.unit]))),". ".join(chart.legend.map(func(entry): return entry[2]))],parent)

static func show_result(ctx: Dictionary, feedback: VBoxContainer, result: Dictionary) -> void:
	clear(feedback)
	if result.has("error"):
		label(L.t(result.error),feedback)
		return
	result_card(ctx,feedback,result)
	if result.has("talk"):
		ctx.body.find_child("Talk",true,false).outcome(result,feedback)
		if ctx.has("summary") and is_instance_valid(ctx.summary): show_summary(ctx)
		return
	if result.has("criteria"): # a plan is judged by its criteria, not by money alone: cheaper is not acceptable when a rule is broken
		if result.has("consequence"):
			var c: Dictionary=result.consequence
			label(L.f("Expected loss over the period: $%s with your plan, $%s with one acceptable plan, $%s with no planned service.",[L.num(c.mine),L.num(c.reference),L.num(c.none)]),feedback)
	elif result.has("consequence"):
		var c: Dictionary=result.consequence
		label(L.f("What it costs: expected loss over the period is $%s with your work, $%s with the reference work and $%s with no planned service. %s",[L.num(c.mine),L.num(c.reference),L.num(c.none),L.t("Your work is within tolerance of the reference.") if c.ok else L.t("Your work leaves more loss than the reference.")]),feedback)
	for c in result.get("criteria",[]):
		label("%s: %s%s" % [L.t("Met") if c.ok else L.t("Not judged yet") if c.open else L.t("Not met"),c.text,"" if c.ok else " "+c.explain],feedback)
	if result.has("register"): ctx.body.find_child("Register",true,false).show_result(result.register,feedback)
	else:
		var asked: Dictionary={} # each number's question; a decision or a diagram has only one
		for item in Module.scenario(ctx.module,ctx.scenario).task.get("items",[]): asked[item.id]=Text.pick(item.label,lang())+": "
		for item in result.items:
			label("%s%s" % [asked.get(item.id,""),"%s. %s" % [L.t("Correct") if item.ok else L.t("Needs another look"),item.explain]],feedback)
	if not result.get("rivals",{}).is_empty(): # the plan beside a plain rule: the same figures as bars and as text
		feedback.add_child(PageChart.compare(L.t("Your plan beside other plans"),result.rivals.answers,result.rivals.rows,-1))
		for row in result.rivals.rows: label("%s %s" % [row.name,", ".join(range(row.shown.size()).map(func(i): return "%s %s" % [result.rivals.answers[i],row.shown[i]]))],feedback)
	if result.has("floor") and not result.floor.trips.is_empty(): # the plan on the map: drawn, and the same facts written below
		feedback.add_child(PageChart.floor_map(L.t("Your plan on the map"),result.floor))
		for trip in result.floor.trips:
			label(L.f("%s: %s. %s m.",[trip.name,", ".join(trip.stops),L.num(trip.metres)]) if trip.times==1 else L.f("%s: %s. %d trips x %s m = %s m.",[trip.name,", ".join(trip.stops),trip.times,L.num(trip.metres),L.num(trip.times*trip.metres)]),feedback)
	if result.has("refills"): # what the player's own rules did, wave by wave: drawn, and written below for everyone who does not see it
		var loops: bool=not result.refills[0].has("min")
		feedback.add_child(PageChart.refills(L.t("Your loops, day by day" if loops else "Your rules, round by round"),result.refills))
		for row in result.refills:
			var missing: Array=range(row.short.size()).filter(func(i): return row.short[i]>0).map(func(i): return L.f("%s missing on day %d." if loops else "%s missing in round %d.",[L.num(row.short[i]),i+1]))
			label("%s. %s %s. %s" % [row.name,L.t("Left after each day:" if loops else "Left after each round:"),", ".join(row.left.map(func(n): return L.num(n)))," ".join(missing)],feedback)
	if result.has("issued"): # the same for a shipping plan: what each lot holds day by day, and what passed its date
		feedback.add_child(PageChart.issued_lots(L.t("Your plan, day by day"),result.issued))
		for row in result.issued:
			var gone: Array=range(row.short.size()).filter(func(i): return row.short[i]>0).map(func(i): return L.f("%s past the date on day %d.",[L.num(row.short[i]),i+1]))
			label("%s. %s %s. %s" % [L.f("Lot %s",row.name),L.t("Left after each day:"),", ".join(row.left.map(func(n): return L.num(n)))," ".join(gone)],feedback)
	if result.has("network"): # the jobs on the clock, drawn and written: from the player's own links, hours or starts
		var minutes: bool=result.get("minutes",false)
		var chain: Array=result.network.filter(func(bar): return not bar.open).map(func(bar): return bar.name)
		feedback.add_child(PageChart.network(L.t("Your plan on the clock"),result.network,minutes))
		label(L.f("Your plan is done after %s minutes. Steps without spare time: %s." if minutes else "Your plan is done after %s hours. Jobs without spare time: %s.",[L.num(result.network.map(func(bar): return bar.to).max()),", ".join(chain)]),feedback)
		for bar in result.network: label(L.show(L.raw("%s: minute %s to %s." if minutes else "%s: hour %s to %s.") % [bar.name,L.num(bar.from),L.num(bar.to)]),feedback)
	if result.has("line"): # what each station can do with the player's changes: drawn, and written below
		var periods: Array=[]
		for bar in result.line: if not bar.period in periods: periods.append(bar.period)
		for period in periods:
			var bars: Array=result.line.filter(func(bar): return bar.period==period)
			feedback.add_child(PageChart.line("%s: %s" % [L.t("What each station can finish in a day"),period],bars))
			label("%s: %s. %s: %s." % [period,", ".join(bars.map(func(bar): return "%s %s" % [bar.name,L.num(bar.can)])),L.t("Holds up the line"),", ".join(bars.filter(func(bar): return bar.limit).map(func(bar): return bar.name))],feedback)
	if result.has("path"): # what is in the bank week by week, drawn and written
		feedback.add_child(PageChart.readings(L.t("In the bank at the end of each week"),result.path))
		label("%s %s" % [L.t("In the bank at the end of each week:"),", ".join(result.path.map(func(n): return ("-" if n<0 else "")+L.money(absi(roundi(n)))))],feedback)
	if ctx.has("summary") and is_instance_valid(ctx.summary): show_summary(ctx)

## T-045, T-046: what came of the check, first and in view: one word for it, what to do now, and the way on.
static func result_card(ctx: Dictionary, feedback: VBoxContainer, result: Dictionary) -> void:
	var right: bool=result.metrics.all_right
	var done: bool=result.not_done==""
	var card:=PanelContainer.new()
	card.name="ResultCard"
	card.add_theme_stylebox_override("panel",UiTheme.panel_style(UiTheme.LEAF_TINT if done else UiTheme.WARN_TINT,12,UiTheme.INK,2,0))
	feedback.add_child(card)
	var lines:=VBoxContainer.new()
	card.add_child(lines)
	var word: String=L.t("You passed this lesson") if result.passed else Text.pick(Rubric.SCALE[2 if right else (1 if done else 0)],lang())
	if not result.items.is_empty(): word+=" · "+L.f("%d of %d correct",[result.items.filter(func(i): return i.ok).size(),result.items.size()]) # a plan without an answer key is judged by its goals
	var head: Label=label(word,lines)
	head.name="ResultWord"
	head.add_theme_font_override("font",UiTheme.heading_font())
	head.add_theme_font_size_override("font_size",roundi(head.get_theme_font_size("font_size")*1.5))
	head.accessibility_live=AccessibilityServer.LIVE_POLITE
	var say: String=L.t("Read why below, then go on.")
	if result.get("criteria",[]).any(func(c): return not c.ok): say=L.t("Your plan does not pass yet, however cheap it looks. Fix what is not met." if result.has("consequence") else "Your plan does not pass yet. Fix what is not met.")
	elif not done: say=result.not_done
	elif not right: say=L.t("This part is done. Look again at what is marked, or go on.")
	label(say,lines).name="NotDone" if not done else "NextStep"
	if done:
		ctx.game.workshop_audio.play_cue("confirm")
		var last: Dictionary=Rubric.latest(Modules.book(ctx.game.model,str(ctx.module.id)))
		var order: Array=(ctx.module.scenarios+[ctx.module.follow_up_case]).map(func(s): return str(s.id))
		var at: int=order.find(ctx.scenario)
		var left: Array=(order.slice(at+1)+order.slice(0,at)).filter(func(sid): return not last.has(sid) or not last[sid].metrics.get("done",true))
		if not left.is_empty(): button(L.f("Next: %s",[Text.pick(Module.scenario(ctx.module,left[0]).title,lang())]),"NextPart",lines,func(): go_to(ctx,left[0])).theme_type_variation="AccentButton"
		elif str(ctx.module.id)==LessonLink.opened: button(LessonLink.next_caption(),"NextLesson",lines,func(): leave(ctx,func(): LessonLink.go_on(ctx.game))).theme_type_variation="AccentButton"
		else: button(L.t("Choose the next lesson"),"NextLesson",lines,func(): leave(ctx,func(): show_list(ctx.game))).theme_type_variation="AccentButton"
	bring_into_view(ctx.body.get_parent(),card)

## The page has its new height only after it was laid out.
static func bring_into_view(scroll: ScrollContainer, control: Control) -> void:
	for frame in 2: await scroll.get_tree().process_frame
	if is_instance_valid(scroll) and is_instance_valid(control) and scroll.is_ancestor_of(control): scroll.ensure_control_visible(control)

## Closes the lesson and opens something in the game.
static func leave(ctx: Dictionary, then: Callable) -> void:
	var dialog: Window=ctx.body.get_window()
	dialog.hide()
	dialog.queue_free()
	then.call()

## T-061: the desk that a floor task names, or an empty Callable where it sends the player to the floor itself.
static func desk(game, name: String) -> Callable:
	match name:
		"Constraint and flow": return game.inventory_surface.open_flow
		"Inventory ledger": return game.inventory_surface.open_ledger
		"Orders": return game.open_floor_drawer.bind("orders")
	return game.get(DESKS[name]).open_desk

## The learner's own plan as text, for an instructor to read and grade the reasons.
static func work_text(m: Dictionary, scenario_id: String, state: Dictionary) -> String:
	var spec: Dictionary=Module.register_spec(m,scenario_id)
	var out: Array=["# %s: %s" % [Module.plain_title(m,lang()),Text.pick(Module.scenario(m,scenario_id).title,lang())],Module.review_label(m,lang())]
	for r in spec.rows:
		var line: Array=[]
		for c in spec.columns:
			var value=state.cells.get("%s.%s" % [r.id,c.id],"—")
			for choice in c.get("choices",[]):
				if str(choice.id)==str(value): value=Text.pick(choice.label,lang())
			line.append("%s: %s" % [Text.pick(c.label,lang()),value])
		out.append("- %s. %s" % [Text.pick(r.label,lang()),"; ".join(line)])
	var result: Dictionary=Module.check_task(m,scenario_id,{"state":state},lang())
	for c in result.get("criteria",[]): out.append("%s: %s" % [L.t("Met") if c.ok else L.t("Not judged yet") if c.open else L.t("Not met"),c.text])
	return "\n".join(out)+"\n"

static func save_text(ctx: Dictionary, parent: Node, filename: String, text: String) -> void:
	var game=ctx.game
	Exchange.save_text(parent,filename,text,func(r): game.set_status(L.t("File saved.") if r.get("saved",false) else L.t("The file could not be saved.")))

static func show_pack(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	var text: String=Module.export_markdown(m,lang())
	var dialog:=AcceptDialog.new()
	dialog.name="PackDialog"
	dialog.title=L.t("Instructor pack (contains the answers)")
	dialog.ok_button_text=L.t("Close")
	var box:=VBoxContainer.new()
	dialog.add_child(box)
	var view:=RichTextLabel.new()
	view.name="PackText"
	view.bbcode_enabled=true
	view.selection_enabled=true
	view.focus_mode=Control.FOCUS_ALL
	view.custom_minimum_size=Vector2(760,480)
	view.size_flags_vertical=Control.SIZE_EXPAND_FILL
	view.accessibility_name=dialog.title
	box.add_child(view)
	view.text=pack_page(text,view.get_theme_font_size("normal_font_size")+5)
	var told: Label=label("",box)
	told.name="PackSaved"
	told.accessibility_live=AccessibilityServer.LIVE_POLITE
	view.meta_clicked.connect(func(url): told.text=L.t(Network.open_link(str(url))))
	var save: Button=dialog.add_button(L.t("Save to a file"),false,"save")
	save.name="SavePack"
	dialog.custom_action.connect(func(_a): Exchange.save_text(dialog,"%s-instructor-pack.md" % m.id,text,func(r): told.text=L.t("File saved.") if r.get("saved",false) else L.t("The file could not be saved.")))
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(ctx.body.get_window(),dialog,Vector2i(960,720))

## T-059: the pack as a page to read. The file keeps its plain marks.
static func pack_page(text: String, heading: int) -> String:
	var shown: String=text.replace("[","[lb]")
	for pair in [["(?m)^#+ (.+)$","[font_size=%d][b]$1[/b][/font_size]" % heading],["(?m)^( *)- ","$1• "],["\\*\\*(.+?)\\*\\*","[b]$1[/b]"],["(?m)(^|\\s)_(.+?)_$","$1[i]$2[/i]"],["(https?://[^\\s)]+)","[url]$1[/url]"]]:
		shown=RegEx.create_from_string(pair[0]).sub(shown,pair[1],true)
	return shown

## The rubric result and the misconceptions found so far.
static func show_summary(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	var summary: VBoxContainer=ctx.summary
	clear(summary)
	var saved: Dictionary=Modules.book(ctx.game.model,str(m.id))
	if saved.attempts.is_empty(): return show_gaps(ctx)
	var score: Dictionary=Rubric.evaluate(m,saved,lang())
	mark_tabs(ctx)
	var part: Callable=func(sid) -> String: return Text.pick(Module.scenario(m,sid).title,lang())
	label(L.t("Your progress"),summary,false)
	label(L.t("Each goal is not yet, partly or secure. Secure means that you did all of it."),summary).name="Scale"
	var before: Dictionary=Rubric.started(m,saved,lang())
	for i in score.outcomes.size():
		var o: Dictionary=score.outcomes[i]
		var goal: String=Text.pick(m.outcomes.filter(func(x): return str(x.id)==o.id)[0].text,lang())
		if o.level<o.max and not o.waiting_for.is_empty() and Rubric.held_back(m.rubric.outcomes[i],o.level,saved).is_empty(): # work not yet tried is not a poor result (T-056)
			label("%s %s" % [Module.sentence(goal),L.f("Still to do: %s.",[", ".join(o.waiting_for.map(part))])],summary).name="Goal_"+o.id
		else: label("%s %s. %s" % [Module.sentence(goal),o.name,o.descriptor],summary).name="Goal_"+o.id
		if before.has(o.id):
			var was: Dictionary=before[o.id]
			var change: String=L.t("That is better than before.") if o.level>was.level else (L.t("That is weaker than before.") if o.level<was.level else L.t("That is the same as before."))
			label(L.f("First saved try: %s. Latest try: %s. %s",[was.name,o.name,change]),summary).name="Compare_"+str(o.id)
	if not score.missing.is_empty(): label(L.f("Scenarios still to do: %s",[", ".join(score.missing.map(func(sid): return Text.pick(Module.scenario(m,sid).title,lang())))]),summary)
	else: label("%s: %s" % [L.t("Result"),L.t("passed") if score.status=="passed" else (L.t("not passed yet") if score.status=="not_passed" else L.t("the unfamiliar case is still to do"))],summary)
	if not score.undone.is_empty(): label(L.f("Not done yet: %s. A case is done when half of it is right, your answers tell the rows apart and your plan meets its goals.",[", ".join(score.undone.map(func(sid): return Text.pick(Module.scenario(m,sid).title,lang())))]),summary).name="Undone"
	if score.missing.is_empty() and m.has("floor_task"):
		label("%s: %s" % [L.t("Try it on your own floor"),Text.pick(m.floor_task,lang())],summary).name="FloorTask"
		for name in DESKS: if str(m.floor_task.en).contains("\"%s\"" % name):
			button(L.f("Open: %s",[L.t(name)]),"OpenDesk",summary,func(): leave(ctx,desk(ctx.game,name)))
			break
	if score.missing.is_empty(): FloorWalk.offer(m,summary,ctx.body.get_window(),ctx.game,label,button,func(): JournalUi.open(ctx.body.get_window(),"module/"+str(m.id)))
	var weak: Dictionary=Rubric.weakest(m,saved) if score.undone.is_empty() else {} # a part that is not done comes before a weak one
	if not score.undone.is_empty(): button(L.f("Practise again: %s",[Text.pick(Module.scenario(m,score.undone[0]).title,lang())]),"Practise",summary,func(): go_to(ctx,score.undone[0]))
	if not weak.is_empty():
		var goal: Dictionary=m.outcomes.filter(func(x): return str(x.id)==weak.id)[0]
		label(L.f("Weakest so far: %s",[Text.pick(goal.text,lang())]),summary).name="Weakest"
		button(L.f("Practise again: %s",[Text.pick(Module.scenario(m,weak.scenario).title,lang())]),"Practise",summary,func(): go_to(ctx,weak.scenario))
	var named: Array=[] # a mistake met in two cases is explained once
	for x in Rubric.misconceptions(m,{"attempts":Rubric.latest(saved).values()},lang()): # a slip that was put right is over
		if x.id in named: continue
		named.append(x.id)
		label(L.f("You may think: “%s”. In fact: %s",[x.title.trim_suffix("."),x.explain]),summary).name="Slip"
	if score.missing.is_empty(): button(L.t("Agree an action or check a measure"),"AgreeAction",summary,func(): FollowUp.open(ctx.body.get_window(),"module/"+str(m.id)))
	show_gaps(ctx)

## Whether a skill held over a gap: the first try of the latest day beside the first try of the practice day before it.
static func show_held(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	var kept: Dictionary=Journal.then_and_now(str(m.id))
	if kept.is_empty(): return
	var was: Array=Rubric.evaluate(m,kept.then,lang()).outcomes
	var now: Array=Rubric.evaluate(m,kept.now,lang()).outcomes
	for i in was.size():
		var days: Array=[]
		for l in m.rubric.outcomes[i].levels:
			for metric in Rubric.metric_names(l.get("when",{})): if kept.days.has(metric.get_slice(":",0)): days.append(kept.days[metric.get_slice(":",0)])
		if days.is_empty(): continue
		var change: String=L.t("That is better than before.") if now[i].level>was[i].level else (L.t("That is weaker than before.") if now[i].level<was[i].level else L.t("That is the same as before."))
		var goal: String=Text.pick(m.outcomes.filter(func(x): return str(x.id)==str(was[i].id))[0].text,lang())
		label(L.f("%s First try on %s: %s. First try after the gap: %s. %s",[goal,days.max(),was[i].name,now[i].name,change]),ctx.summary).name="Held_"+str(was[i].id)

## How long ago each skill was last practised on this device, in any factory, and the choice to do it again. A skill
## practised today is left out. It says only when: not that the skill was kept or lost.
static func show_gaps(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	show_held(ctx)
	var practised: Dictionary=Journal.read().practised
	for o in m.rubric.outcomes:
		var days: Dictionary={} # scenario: day, for the scenarios this skill is marked on
		for l in o.levels:
			for metric in Rubric.metric_names(l.get("when",{})):
				var sid: String=metric.get_slice(":",0)
				if practised.has("%s/%s" % [m.id,sid]): days[sid]=practised["%s/%s" % [m.id,sid]]
		if days.is_empty() or days.values().max()==Journal.today(): continue
		var oldest: String=days.find_key(days.values().min())
		var goal: String=Text.pick(m.outcomes.filter(func(x): return str(x.id)==str(o.id))[0].text,lang())
		label("%s %s." % [goal,JournalUi.ago(days.values().max())],ctx.summary).name="Gap_"+str(o.id)
		button(L.f("Do it again: %s",[Text.pick(Module.scenario(m,oldest).title,lang())]),"Again_"+str(o.id),ctx.summary,func(): go_to(ctx,oldest))
