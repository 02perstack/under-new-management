extends "res://game/planner/layout_study_dialog.gd"
## #1743: the designer, or somebody who has not seen the notes, chooses ten bad days; the plan runs through them one by one.
const BadDays=preload("res://game/sim/layout_bad_days.gd")
## The choice stays for the next version, so two plans meet the same days.
static var chosen: Array=[]
var usual: Dictionary
var boxes: Dictionary={}
var count: Label
var go: Button
var outcome=VBoxContainer.new()

func _init(owner_editor, from: Control, result: Dictionary) -> void:
	super(owner_editor,from,"Ten bad days",Vector2(820,560))
	name="BadDays"
	usual=result
	if chosen.is_empty(): chosen=BadDays.DAYS.slice(0,BadDays.CHOSEN).map(func(day): return day[0])
	words("Choose ten bad days. The plan runs through them in this order, from mild to hard.")
	words("Better still: let somebody choose who has not heard what you worry about.")
	var list=GridContainer.new()
	list.columns=2
	body.add_child(list)
	for day in BadDays.DAYS:
		var box=CheckBox.new()
		box.name="Day_"+day[0]
		box.text=day[1]
		box.button_pressed=day[0] in chosen
		box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		box.toggled.connect(func(_on: bool): recount())
		list.add_child(box)
		boxes[day[0]]=box
	var row=HFlowContainer.new()
	body.add_child(row)
	go=editor.tool_button(row,"RunBadDays","Run the ten days")
	go.theme_type_variation="AccentButton"
	go.pressed.connect(run)
	count=Label.new()
	row.add_child(count)
	body.add_child(HSeparator.new())
	outcome.name="Outcome"
	body.add_child(outcome)
	recount()
	if editor.test.days.get("plan","")==usual.plan: show_rows(editor.test.days.rows)

func recount() -> void:
	chosen=BadDays.DAYS.map(func(day): return day[0]).filter(func(id): return boxes[id].button_pressed)
	count.text=L.f("%d of %d chosen",[chosen.size(),BadDays.CHOSEN])
	go.disabled=chosen.size()!=BadDays.CHOSEN

func run() -> void:
	var days: Array=chosen.duplicate()
	var rows: Array=[]
	go.disabled=true
	for box in boxes.values(): box.disabled=true
	for id in days:
		Nodes.clear_children(outcome)
		words(L.f("Day %d of %d: %s",[rows.size()+1,days.size(),L.t(BadDays.name_of(id))]),outcome)
		await get_tree().process_frame
		if not is_inside_tree() or not visible: return # closed meanwhile
		rows.append(BadDays.run_day(id,usual))
	for box in boxes.values(): box.disabled=false
	recount()
	editor.test.days={"plan":usual.plan,"rows":rows}
	show_rows(rows)
	scroller.grab_focus() # the arrow keys read on through the ten days
	await get_tree().process_frame
	if is_inside_tree(): scroller.ensure_control_visible(outcome.get_child(0))

func show_rows(rows: Array) -> void:
	Nodes.clear_children(outcome)
	var broken: Dictionary=BadDays.first_break(rows)
	var headline: Label=words(L.t("This plan stands all ten days.") if broken.is_empty() else L.f("The first day that breaks this plan: %s. %s",[L.t(BadDays.name_of(broken.id)),broken.brief]),outcome,true)
	headline.name="FirstBreak"
	if usual.on_time<usual.orders: words(L.f("On an ordinary day %d of %d orders leave on time. A bad day breaks the plan when it is worse than that.",[usual.on_time,usual.orders]),outcome)
	if broken.has("cell"): editor.tool_button(outcome,"ShowBreak","Show me where").pressed.connect(func(): show_on_plan(broken.cell))
	for index in rows.size():
		var row: Dictionary=rows[index]
		var line: Label=words("%d. %s: %s" % [index+1,L.t(BadDays.name_of(row.id)),L.t("Breaks") if row.breaks else L.t("Stands")],outcome,row.breaks)
		line.text+=" · "+(L.dynamic(row.error) if row.has("error") else L.f("%d of %d orders on time",[row.on_time,row.orders]))
		line.text+="\n"+row.brief
