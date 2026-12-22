extends RefCounted
## Module player (ACC-1861): opens a method module from Training/modules/ in a dialog, shows each scenario's data, lets the
## player do the task (numbers, a register table or a decision), marks it with method_module.gd, records the evidence in the
## save section method_modules (method_modules.gd) and shows feedback, the rubric result and the misconceptions found.
## Every control is an ordinary focusable control, 44 pixels or more high, so keyboard and controller work. Text from module
## data is picked by language; screen words go through L.t. No random numbers.
const L=preload("res://game/ui/localization.gd")
const Text=preload("res://game/sim/module_text.gd")
const Module=preload("res://game/sim/method_module.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const RegisterTable=preload("res://game/ui/register_table.gd")
const DiagramBuilder=preload("res://game/ui/diagram_builder.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const TARGET=44

static func lang() -> String:
	return "es" if L.spanish() else "en"

## The report-panel list of modules, reached from the case files.
static func show_list(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("METHOD MODULES")
	var lines: Array[String]=[L.t("Method modules: a scenario, the work itself, then feedback. Every module here is a draft that no subject expert has reviewed.")]
	for id in Module.list():
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		if loaded.has("error") or loaded.module.kind=="framework_example": continue # the example is for authors, not players
		var m: Dictionary=loaded.module
		var shown: String=Text.pick(m.title,lang())
		lines.append("%s · %s" % [shown,status_line(game.model,m)])
		game.report_link(shown,func(): open(game,id))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

static func status_line(model, m: Dictionary) -> String:
	var score: Dictionary=Rubric.evaluate(m,Modules.book(model,str(m.id)),lang())
	var state: String=L.t("passed") if score.status=="passed" else (L.t("not passed yet") if score.status=="not_passed" else L.f("%d scenarios left",[score.missing.size()]))
	return "%s · %s" % [Module.review_label(m,lang()),state]

static func open(game, id: String) -> AcceptDialog:
	var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
	if loaded.has("error"):
		game.refuse("This module cannot be opened.")
		return null
	var dialog:=AcceptDialog.new()
	dialog.name="ModulePlayer"
	dialog.title=Text.pick(loaded.module.title,lang())
	dialog.ok_button_text=L.t("Close")
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(820,520)
	scroll.follow_focus=true # a wide register scrolls to the control the keyboard reaches
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	dialog.add_child(scroll)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(game,dialog,Vector2i(1220,700))
	var ctx:={"game":game,"module":loaded.module,"body":body,"scenario":str(loaded.module.scenarios[0].id)}
	render(ctx)
	return dialog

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

## The data a scenario shows, as plain lines: lists of records become one line per record.
static func data_lines(data: Dictionary) -> Array[String]:
	var out: Array[String]=[]
	for k in data:
		var v=data[k]
		if v is Array:
			out.append(str(k).capitalize()+":")
			for i in v.size():
				if v[i] is Dictionary: out.append("  %d. %s" % [i+1,", ".join(v[i].keys().map(func(f): return "%s %s" % [f,L.num(v[i][f]) if v[i][f] is int or v[i][f] is float else str(v[i][f])]))])
				else: out.append("  %d. %s" % [i+1,str(v[i])])
		else: out.append("%s: %s" % [str(k).capitalize(),str(v)])
	return out

static func render(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	var body: VBoxContainer=ctx.body
	var model=ctx.game.model
	clear(body)
	label("%s · %s %s" % [Module.review_label(m,lang()),L.t("Method"),m.get("method_id","")],body)
	var nav:=HFlowContainer.new()
	body.add_child(nav)
	var last: Dictionary=Rubric.latest(Modules.book(model,str(m.id)))
	for s in m.scenarios+[m.follow_up_case]:
		var b:=Button.new()
		b.name="scenario_"+str(s.id)
		b.text="%s%s" % [Text.pick(s.title,lang()),(" ✓" if last.has(str(s.id)) else "")]
		b.custom_minimum_size.y=TARGET
		b.toggle_mode=true
		b.button_pressed=str(s.id)==ctx.scenario
		var sid: String=str(s.id)
		b.pressed.connect(func():
			ctx.scenario=sid
			render(ctx))
		nav.add_child(b)
	var s: Dictionary=Module.scenario(m,ctx.scenario)
	# V13: the case-file page. The task leads under the case files' ribbon, its facts sit on one card, then the work.
	var ribbon: Label=label(Text.pick(s.title,lang()),body)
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
	var facts:=PanelContainer.new()
	facts.name="TaskCard"
	facts.theme_type_variation="NoteTint"
	body.add_child(facts)
	var card:=VBoxContainer.new()
	facts.add_child(card)
	label(Text.pick(s.brief,lang()),card)
	if s.has("sheet"): label("\n".join(s.sheet.map(func(line): return Text.pick(line,lang()))),card) # the facts, in both languages
	elif not s.get("data",{}).is_empty(): label("\n".join(data_lines(s.data)),card)
	if s.get("data",{}).has("readings"): card.add_child(PageChart.readings(L.t("The readings in time order"),s.data.readings))
	label("%s: %s" % [L.t("What is imperfect"),Text.pick(s.imperfect,lang())],card)
	var feedback:=VBoxContainer.new()
	feedback.name="Feedback"
	var task: Dictionary=s.task
	var submit:=func(response: Dictionary):
		var result: Dictionary=Modules.attempt(model,m,str(s.id),response,lang())
		show_result(ctx,feedback,result)
	match str(task.type):
		"calculation","chart":
			var boxes: Dictionary={}
			for item in task.items:
				var row:=HBoxContainer.new()
				body.add_child(row)
				label(Text.pick(item.label,lang()),row,false)
				var box:=LineEdit.new()
				box.name="item_"+str(item.id)
				box.custom_minimum_size=Vector2(140,TARGET)
				box.placeholder_text="—"
				box.accessibility_name=Text.pick(item.label,lang())
				row.add_child(box)
				boxes[str(item.id)]=box
			var check:=Button.new()
			check.name="CheckButton"
			check.text=L.t("Check my answer")
			check.custom_minimum_size.y=TARGET
			check.pressed.connect(func():
				var values: Dictionary={}
				for id in boxes:
					var text: String=boxes[id].text.strip_edges().replace(",",".")
					if text.is_valid_float(): values[id]=float(text)
				submit.call({"values":values}))
			body.add_child(check)
		"register":
			if task.has("criteria"):
				label(L.t("How your plan is scored"),body,false)
				for c in task.criteria: label("- "+Text.pick(c.text,lang()),body)
			var table:=RegisterTable.new()
			table.name="Register"
			body.add_child(table)
			table.setup(Module.register_spec(m,str(s.id)))
			table.checked.connect(func(_r): submit.call({"state":table.state}))
			if task.has("criteria"):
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
			builder.setup(task)
			var check:=Button.new()
			check.name="CheckButton"
			check.text=L.t("Check my answer")
			check.custom_minimum_size.y=TARGET
			check.pressed.connect(func(): submit.call({"links":builder.links}))
			body.add_child(check)
		"decision":
			var chosen:=[""]
			var group:=ButtonGroup.new()
			for o in task.options:
				var b:=Button.new()
				b.name="option_"+str(o.id)
				b.text=Text.pick(o.label,lang())
				b.toggle_mode=true
				b.button_group=group
				b.custom_minimum_size.y=TARGET
				var oid: String=str(o.id)
				b.pressed.connect(func(): chosen[0]=oid)
				body.add_child(b)
			var check:=Button.new()
			check.name="CheckButton"
			check.text=L.t("Check my answer")
			check.custom_minimum_size.y=TARGET
			check.pressed.connect(func(): submit.call({"choice":chosen[0]}))
			body.add_child(check)
	var submit_button: Button=body.find_child("CheckButton",true,false)
	if submit_button!=null: submit_button.theme_type_variation="AccentButton"
	body.add_child(feedback)
	var summary:=VBoxContainer.new()
	summary.name="Summary"
	body.add_child(summary)
	ctx.summary=summary
	show_summary(ctx)
	# The answers come last and quietly, after the work.
	var pack:=Button.new()
	pack.name="InstructorPack"
	pack.theme_type_variation="ChipButton"
	pack.text=L.t("Instructor pack (contains the answers)")
	pack.custom_minimum_size.y=TARGET
	pack.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	pack.pressed.connect(func(): show_pack(ctx))
	body.add_child(pack)

static func show_result(ctx: Dictionary, feedback: VBoxContainer, result: Dictionary) -> void:
	clear(feedback)
	if result.has("error"):
		label(L.t(result.error),feedback)
		return
	var right: int=result.items.filter(func(i): return i.ok).size()
	label(L.f("%d of %d correct",[right,result.items.size()]),feedback)
	if result.has("criteria"): # a plan is judged by its criteria, not by money alone: cheaper is not acceptable when a rule is broken
		if result.has("consequence"):
			var c: Dictionary=result.consequence
			label(L.f("Expected loss over the period: $%s with your plan, $%s with one acceptable plan, $%s with no planned service.",[L.num(c.mine),L.num(c.reference),L.num(c.none)]),feedback)
		if not result.criteria.all(func(x): return x.ok): label(L.t("Your plan does not pass yet, however cheap it looks. Fix what is not met."),feedback)
	elif result.has("consequence"):
		var c: Dictionary=result.consequence
		label(L.f("What it costs: expected loss over the period is $%s with your work, $%s with the reference work and $%s with no planned service. %s",[L.num(c.mine),L.num(c.reference),L.num(c.none),L.t("Your work is within tolerance of the reference.") if c.ok else L.t("Your work leaves more loss than the reference.")]),feedback)
	for c in result.get("criteria",[]):
		label("%s: %s%s" % [L.t("Met") if c.ok else L.t("Not met"),c.text,"" if c.ok else " "+c.explain],feedback)
	if not result.has("register"): # a register shows its own marks
		for item in result.items:
			label("%s: %s" % [str(item.id),L.t("Correct") if item.ok else "%s. %s" % [L.t("Needs another look"),item.explain]],feedback)
	if ctx.has("summary") and is_instance_valid(ctx.summary): show_summary(ctx)

## The learner's own plan as text, for an instructor to read and grade the reasons.
static func work_text(m: Dictionary, scenario_id: String, state: Dictionary) -> String:
	var spec: Dictionary=Module.register_spec(m,scenario_id)
	var out: Array=["# %s: %s" % [Text.pick(m.title,lang()),Text.pick(Module.scenario(m,scenario_id).title,lang())],Module.review_label(m,lang())]
	for r in spec.rows:
		var line: Array=[]
		for c in spec.columns:
			var value=state.cells.get("%s.%s" % [r.id,c.id],"—")
			for choice in c.get("choices",[]):
				if str(choice.id)==str(value): value=Text.pick(choice.label,lang())
			line.append("%s: %s" % [Text.pick(c.label,lang()),value])
		out.append("- %s. %s" % [Text.pick(r.label,lang()),"; ".join(line)])
	var result: Dictionary=Module.check_task(m,scenario_id,{"state":state},lang())
	for c in result.get("criteria",[]): out.append("%s: %s" % [L.t("Met") if c.ok else L.t("Not met"),c.text])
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
	var view:=TextEdit.new()
	view.name="PackText"
	view.text=text
	view.editable=false
	view.add_theme_color_override("font_readonly_color",ctx.body.get_theme_color("font_color","Label"))
	view.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	view.custom_minimum_size=Vector2(760,480)
	view.accessibility_name=dialog.title
	dialog.add_child(view)
	var save: Button=dialog.add_button(L.t("Save to a file"),false,"save")
	save.name="SavePack"
	dialog.custom_action.connect(func(_a): save_text(ctx,dialog,"%s-instructor-pack.md" % m.id,text))
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(ctx.body.get_window(),dialog,Vector2i(820,600))

## The rubric result and the misconceptions found so far.
static func show_summary(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	var summary: VBoxContainer=ctx.summary
	clear(summary)
	var saved: Dictionary=Modules.book(ctx.game.model,str(m.id))
	if saved.attempts.is_empty(): return
	var score: Dictionary=Rubric.evaluate(m,saved,lang())
	label(L.t("Your progress"),summary,false)
	var before: Dictionary=Rubric.started(m,saved,lang())
	for o in score.outcomes:
		var bloom: String=str(o.id)
		for wanted in m.outcomes:
			if str(wanted.id)==str(o.id): bloom=L.t(str(wanted.bloom).capitalize())
		if o.evidence.is_empty() and not o.waiting_for.is_empty(): # untried work is not a poor result
			label("%s: %s" % [bloom,L.t("Not tried yet.")],summary)
			continue
		label("%s: %s %d/%d. %s" % [bloom,o.name if o.name!="" else L.t("level"),o.level,o.max,o.descriptor],summary)
		if before.has(o.id):
			var was: Dictionary=before[o.id]
			var change: String=L.t("That is better than before.") if o.level>was.level else (L.t("That is weaker than before.") if o.level<was.level else L.t("That is the same as before."))
			label(L.f("First saved try: %s. Latest try: %s. %s",[was.name,o.name,change]),summary).name="Compare_"+str(o.id)
	if score.pending: label(L.f("Scenarios still to do: %s",[", ".join(score.missing.map(func(sid): return Text.pick(Module.scenario(m,sid).title,lang())))]),summary)
	else: label("%s: %s" % [L.t("Result"),L.t("passed") if score.status=="passed" else (L.t("not passed yet") if score.status=="not_passed" else L.t("the unfamiliar case is still to do"))],summary)
	var weak: Dictionary=Rubric.weakest(m,saved)
	if not weak.is_empty():
		var goal: Dictionary=m.outcomes.filter(func(x): return str(x.id)==weak.id)[0]
		label(L.f("Weakest so far: %s",[Text.pick(goal.text,lang())]),summary).name="Weakest"
		var again:=Button.new()
		again.name="Practise"
		again.text=L.f("Practise again: %s",[Text.pick(Module.scenario(m,weak.scenario).title,lang())])
		again.custom_minimum_size.y=TARGET
		again.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		again.pressed.connect(func():
			ctx.scenario=weak.scenario
			render(ctx)
			ctx.body.get_parent().scroll_vertical=0
			ctx.body.find_child("scenario_"+weak.scenario,true,false).grab_focus())
		summary.add_child(again)
	for x in Rubric.misconceptions(m,saved,lang()): label("%s: %s" % [x.title,x.explain],summary)
