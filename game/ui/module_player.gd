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
const Dialogs=preload("res://game/ui/dialog_fit.gd")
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
		game.set_status(L.t("This module cannot be opened."))
		return null
	var dialog:=AcceptDialog.new()
	dialog.name="ModulePlayer"
	dialog.title=Text.pick(loaded.module.title,lang())
	dialog.ok_button_text=L.t("Close")
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(820,520)
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	dialog.add_child(scroll)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(game,dialog,Vector2i(900,640))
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
	label(Text.pick(s.brief,lang()),body)
	if s.has("sheet"): label("\n".join(s.sheet.map(func(line): return Text.pick(line,lang()))),body) # the facts, in both languages
	elif not s.get("data",{}).is_empty(): label("\n".join(data_lines(s.data)),body)
	label("%s: %s" % [L.t("What is imperfect"),Text.pick(s.imperfect,lang())],body)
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
			var table:=RegisterTable.new()
			table.name="Register"
			body.add_child(table)
			table.setup(Module.register_spec(m,str(s.id)))
			table.checked.connect(func(_r): submit.call({"state":table.state}))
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
	body.add_child(feedback)
	var summary:=VBoxContainer.new()
	summary.name="Summary"
	body.add_child(summary)
	ctx.summary=summary
	show_summary(ctx)

static func show_result(ctx: Dictionary, feedback: VBoxContainer, result: Dictionary) -> void:
	clear(feedback)
	if result.has("error"):
		label(L.t(result.error),feedback)
		return
	var right: int=result.items.filter(func(i): return i.ok).size()
	label(L.f("%d of %d correct",[right,result.items.size()]),feedback)
	if result.has("consequence"):
		var c: Dictionary=result.consequence
		label(L.f("What it costs: expected loss over the period is $%s with your work, $%s with the reference work and $%s with no planned service. %s",[L.num(c.mine),L.num(c.reference),L.num(c.none),L.t("Your work is within tolerance of the reference.") if c.ok else L.t("Your work leaves more loss than the reference.")]),feedback)
	if not result.has("register"): # a register shows its own marks
		for item in result.items:
			label("%s: %s" % [str(item.id),L.t("Correct") if item.ok else "%s. %s" % [L.t("Needs another look"),item.explain]],feedback)
	if ctx.has("summary") and is_instance_valid(ctx.summary): show_summary(ctx)

## The rubric result and the misconceptions found so far.
static func show_summary(ctx: Dictionary) -> void:
	var m: Dictionary=ctx.module
	var summary: VBoxContainer=ctx.summary
	clear(summary)
	var saved: Dictionary=Modules.book(ctx.game.model,str(m.id))
	if saved.attempts.is_empty(): return
	var score: Dictionary=Rubric.evaluate(m,saved,lang())
	label(L.t("Your progress"),summary,false)
	for o in score.outcomes:
		label("%s: %s %d/%d. %s" % [o.id,o.name if o.name!="" else L.t("level"),o.level,o.max,o.descriptor],summary)
	if score.pending: label(L.f("Scenarios still to do: %s",[", ".join(score.missing)]),summary)
	else: label("%s: %s" % [L.t("Result"),L.t("passed") if score.status=="passed" else (L.t("not passed yet") if score.status=="not_passed" else L.t("the unfamiliar case is still to do"))],summary)
	for x in Rubric.misconceptions(m,saved,lang()): label("%s: %s" % [x.title,x.explain],summary)
