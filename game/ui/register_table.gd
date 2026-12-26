extends VBoxContainer
## REG screen: an editable register table for a method module. Built from a register spec (register_builder.gd); holds
## the player's state, shows computed columns as they fill in, lets the player rank rows with buttons, and shows the
## checked result with the data's explanations. The row names stay in view while a wide table scrolls. Every control is a normal focusable Godot control, so keyboard and
## controller work with the engine's focus navigation; targets are at least 44 pixels high. Marks use words as well as
## colour (Correct / Look again). Text from the data is picked by language; screen words go through L.t.
const L=preload("res://game/ui/localization.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Text=preload("res://game/sim/module_text.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const TARGET=44
const ROW_TEXT=360 # widest row text before it wraps
const HEAD=120 # narrowest column under a long heading, which wraps
const PICKER=300 # widest list of answers; a longer answer wraps
const GAP=12
const FEW=3 # reasons for right answers that are shown at once

signal changed
signal checked(result: Dictionary)

var spec: Dictionary={}
var state: Dictionary={}
var lang: String="en"
var last_result: Dictionary={}
var refused: String="" ## why the last entry was not taken; the check says it once instead of marking the old value
var grid: GridContainer
var scroll: ScrollContainer
var stacked: bool=false
var names: Dictionary={} ## row id: [its name cell, the name]
var reasons: Array=[] ## the full-width boxes under the rows
var explains: bool=true ## false: the page around the table says what was wrong, under a result of its own
var feedback: VBoxContainer
var controls: Dictionary={}
var tries: int=0 ## how often this case was tried: lists marked "mixed" stand in another order each time
var marks: bool=true ## false: no check button and no marks, for a check before the lesson

func setup(register_spec: Dictionary, existing_state: Dictionary={}) -> void:
	spec=register_spec
	lang="es" if L.spanish() else "en"
	state=existing_state if not existing_state.is_empty() else Reg.new_state(spec)
	rebuild()

func tx(value) -> String:
	return Text.pick(value,lang)

func rebuild(focus_name: String="") -> void:
	for child in get_children():
		remove_child(child) # leave the tree now, so the new nodes keep their names
		child.queue_free()
	controls.clear()
	var title:=Label.new()
	title.text=tx(spec.get("title",""))
	title.name="Title"
	add_child(title)
	var cols: Array=Reg.columns(spec)
	var ranked: bool=not spec.get("rank",{}).is_empty()
	stacked=Reg.rows(spec).size()==1 # one row is a list of questions, not a table (T-048)
	names.clear()
	reasons.clear()
	grid=GridContainer.new()
	grid.name="Grid"
	grid.columns=2 if stacked else 1+(1 if ranked else 0)+cols.filter(func(c): return str(c.kind)!="text").size()
	grid.add_theme_constant_override("h_separation",GAP)
	# A wide table scrolls by itself, so the text above it stays inside the window.
	scroll=ScrollContainer.new()
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	scroll.add_child(grid)
	add_child(scroll)
	grid.sort_children.connect(hold)
	scroll.resized.connect(hold)
	scroll.get_h_scroll_bar().value_changed.connect(func(_v): hold())
	var rows_by_id: Dictionary={}
	for r in Reg.rows(spec): rows_by_id[str(r.id)]=r
	if stacked: stack(rows_by_id.values()[0],cols)
	else:
		grid.add_child(name_cell("",L.t("Row"),0))
		if ranked: grid.add_child(header(L.t("Rank"),0))
		for c in cols: if str(c.kind)!="text": grid.add_child(header(tx(c.label),int(c.get("width",96))))
		for position in state.order.size():
			var id: String=str(state.order[position])
			var row_text: String=tx(rows_by_id[id].label)
			grid.add_child(name_cell(id,row_text,TARGET))
			if ranked: grid.add_child(rank_buttons(id,position,row_text)) # beside the row's name, so that a wide table never hides them
			for c in cols: if str(c.kind)!="text": grid.add_child(cell_control(id,c,row_text))
			for c in cols: if str(c.kind)=="text": add_reason(id,c,row_text)
	var bar:=HBoxContainer.new()
	add_child(bar)
	if ranked:
		var sort_button:=Button.new()
		sort_button.name="SortButton"
		sort_button.text=L.f("Sort by %s",[tx(Reg.column(spec,str(spec.rank.by)).get("label",""))])
		sort_button.custom_minimum_size.y=TARGET
		sort_button.pressed.connect(sort_rows)
		bar.add_child(sort_button)
	if marks:
		var check_button:=Button.new()
		check_button.name="CheckButton"
		check_button.text=L.t("Check my register")
		check_button.custom_minimum_size.y=TARGET
		check_button.pressed.connect(check_now)
		bar.add_child(check_button)
	feedback=VBoxContainer.new()
	feedback.name="Feedback"
	add_child(feedback)
	if focus_name!="" and controls.has(focus_name): controls[focus_name].grab_focus.call_deferred()

func header(text: String, width: int) -> Label:
	var label:=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	label.custom_minimum_size.x=maxi(width,HEAD) if text.length()>12 else 0
	return label

## The first cell of a row. It stays in view while the other columns scroll, so it needs a ground of its own.
func name_cell(row: String, text: String, tall: int) -> Label:
	var label:=Label.new()
	label.text=text
	label.custom_minimum_size.y=tall
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER if tall>0 else VERTICAL_ALIGNMENT_BOTTOM
	if label.get_theme_font("font").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x>ROW_TEXT: # a long row text wraps, so the answer boxes stay in the window
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x=ROW_TEXT
	var ground:=StyleBoxFlat.new()
	ground.bg_color=UiTheme.CREAM # as the lesson behind it
	ground.set_content_margin_all(2)
	label.add_theme_stylebox_override("normal",ground)
	label.z_index=1
	if row!="": names[row]=[label,text]
	return label

## The questions of a table with one row, one under the other.
func stack(row: Dictionary, cols: Array) -> void:
	grid.add_child(name_cell(str(row.id),tx(row.label),TARGET))
	grid.add_child(Control.new())
	for c in cols:
		var asked: Label=header(tx(c.label),ROW_TEXT)
		asked.custom_minimum_size.x=ROW_TEXT
		asked.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		grid.add_child(asked)
		grid.add_child(cell_control(str(row.id),c,tx(row.label)))

## T-049: what the player writes gets the whole width under its row, not a column of its own.
func add_reason(row: String, col: Dictionary, row_text: String) -> void:
	grid.add_child(name_cell("",tx(col.label),TARGET))
	var box: Control=cell_control(row,col,row_text)
	box.custom_minimum_size.x=0
	reasons.append(box)
	grid.add_child(box)
	for i in grid.columns-2: grid.add_child(Control.new())

## T-048: puts the row names and the reason boxes back in view after the grid has laid itself out or was scrolled.
func hold() -> void:
	if stacked: return
	var from: float=scroll.scroll_horizontal
	var wide: float=0.0
	for i in range(0,grid.get_child_count(),grid.columns):
		grid.get_child(i).position.x=from
		wide=grid.get_child(i).size.x
	for box in reasons:
		box.position.x=from+wide+GAP
		box.size.x=maxf(scroll.size.x-wide-GAP,120.0)

## A cell the keyboard reaches must not stand behind the row names.
func uncover(control: Control) -> void:
	if stacked or control in reasons or not is_instance_valid(control): return
	var wide: float=grid.get_child(0).size.x+GAP
	var left: float=control.global_position.x-grid.global_position.x
	if left-wide<scroll.scroll_horizontal: scroll.scroll_horizontal=int(left-wide)

func cell_control(row: String, col: Dictionary, row_text: String) -> Control:
	var col_id: String=str(col.id)
	var name_text: String="cell_%s_%s" % [row,col_id]
	var current=state.cells.get(Reg.key(row,col_id),null)
	var control: Control
	var wide: int=0
	match str(col.kind):
		"computed":
			var label:=Label.new()
			var value=Reg.computed(spec,state,row,col_id)
			label.text="—" if value==null else L.num(value)
			label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			control=label
		"score","choice":
			var picker:=OptionButton.new()
			picker.add_item("—")
			picker.set_item_metadata(0,null)
			var options: Array=[]
			if str(col.kind)=="score":
				var scale: Dictionary=Reg.scale_of(spec,col)
				for n in range(int(scale.get("min",1)),int(scale.get("max",5))+1):
					options.append({"value":n,"text":"%d · %s" % [n,tx(scale.get("labels",{}).get(str(n),""))] if scale.get("labels",{}).has(str(n)) else str(n)})
			else:
				for at in Text.mixed(col.choices.size(),[spec.get("id",""),col_id,tries]) if col.get("mixed",false) else range(col.choices.size()):
					var ch: Dictionary=col.choices[at]
					options.append({"value":str(ch.id),"text":tx(ch.label)})
			for o in options:
				picker.add_item(o.text)
				picker.set_item_metadata(picker.item_count-1,o.value)
				if current!=null and str(current)==str(o.value): picker.select(picker.item_count-1)
			# The chosen answer wraps, so one long answer does not push the next column off a small window.
			picker.fit_to_longest_item=false
			picker.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			wide=mini(PICKER,60+9*options.reduce(func(most,o): return maxi(most,str(o.text).length()),1))
			picker.item_selected.connect(func(index: int): enter(row,col_id,picker.get_item_metadata(index)))
			control=picker
		"number":
			var box:=LineEdit.new()
			box.text="" if current==null else L.typed_text(current)
			box.placeholder_text="—"
			box.text_submitted.connect(func(text: String): enter_number(row,col_id,text,box))
			box.focus_exited.connect(func(): enter_number(row,col_id,box.text,box))
			control=box
		_:
			var box:=LineEdit.new()
			box.text="" if current==null else str(current)
			box.max_length=Reg.MAX_TEXT
			box.text_changed.connect(func(text: String): enter(row,col_id,text))
			control=box
	control.name=name_text
	control.custom_minimum_size=Vector2(maxi(int(col.get("width",96)),wide),TARGET)
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	control.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	control.tooltip_text="%s: %s" % [row_text,tx(col.label)]
	control.accessibility_name=control.tooltip_text
	control.focus_entered.connect(func(): uncover.call_deferred(control))
	controls[name_text]=control
	return control

func rank_buttons(row: String, position: int, row_text: String) -> Control:
	var box:=HBoxContainer.new()
	for step in [-1,1]:
		var button:=Button.new()
		button.name=("rank_up_" if step<0 else "rank_down_")+row
		button.text=L.t("Move up") if step<0 else L.t("Move down")
		button.tooltip_text="%s: %s" % [row_text,button.text]
		button.accessibility_name=button.tooltip_text
		button.custom_minimum_size=Vector2(TARGET,TARGET)
		button.disabled=(step<0 and position==0) or (step>0 and position==state.order.size()-1)
		var direction: int=step
		button.pressed.connect(func(): move(row,direction,button.name))
		controls[button.name]=button
		box.add_child(button)
	return box

## Enters a value; refused entries are shown in the feedback area and the cell keeps its old value.
func enter(row: String, col_id: String, value) -> void:
	refused=L.t(Reg.set_cell(spec,state,row,col_id,value))
	if refused!="": show_message(refused)
	else:
		for other in Reg.only_here(spec,state,row,col_id): controls["cell_%s_%s" % [other,col_id]].select(0)
		clear_message()
		clear_marks() # they belong to the answer that was checked
		refresh_computed()
		changed.emit()

func enter_number(row: String, col_id: String, text: String, box: LineEdit) -> void:
	var value: Variant=L.typed_number(text)
	if text.strip_edges()!="" and value==null:
		refused=L.number_help(text)
		show_message(refused)
		box.text=""
		Reg.set_cell(spec,state,row,col_id,null)
		return
	if value!=null: box.text=L.typed_text(value) # the player sees what was read
	if state.cells.get(Reg.key(row,col_id),null)==value: return
	enter(row,col_id,value)

func refresh_computed() -> void:
	for r in Reg.rows(spec):
		for c in Reg.columns(spec):
			if str(c.kind)!="computed": continue
			var label: Label=controls.get("cell_%s_%s" % [r.id,c.id])
			var value=Reg.computed(spec,state,str(r.id),str(c.id))
			if label: label.text="—" if value==null else L.num(value)

func move(row: String, step: int, focus_name: String) -> void:
	if Reg.move_row(state,row,step):
		rebuild(focus_name)
		changed.emit()

func sort_rows() -> void:
	state.order=Reg.sorted_order(spec,state)
	rebuild()
	changed.emit()

## The refusal to show, once.
func take_refusal() -> String:
	var told: String=refused
	refused=""
	return told

func check_now() -> void:
	var told: String=take_refusal()
	if told!="": return show_message(told)
	last_result=Reg.check(spec,state,lang)
	clear_message()
	mark_rows(last_result)
	if explains: show_result(last_result,feedback)
	checked.emit(last_result)

func clear_message() -> void:
	if not feedback: return
	for child in feedback.get_children():
		feedback.remove_child(child)
		child.queue_free()

func show_message(text: String) -> void:
	clear_message()
	add_line(text)

func add_line(text: String, into: VBoxContainer=feedback) -> void:
	var label:=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=360
	into.add_child(label)

func clear_marks() -> void:
	for id in names: names[id][0].text=names[id][1]
	for control in controls.values():
		control.remove_theme_color_override("font_color")
		control.accessibility_description=""

## T-045: each row says in the table itself whether it is right, and names what to look at again.
func mark_rows(result: Dictionary) -> void:
	clear_marks()
	for id in names:
		var cells: Array=result.cells.filter(func(cell): return cell.row==id)
		if cells.is_empty(): continue
		var wrong: Array=cells.filter(func(cell): return not cell.ok)
		names[id][0].text+="\n"+("✓ "+L.t("Correct") if wrong.is_empty() else "✗ "+L.f("Look again: %s",[", ".join(wrong.map(func(cell): return tx(Reg.column(spec,cell.col).label)))]))
		for cell in wrong:
			var control: Control=controls["cell_%s_%s" % [cell.row,cell.col]]
			control.add_theme_color_override("font_color",UiTheme.WARN_INK)
			control.accessibility_description=L.t("Needs another look")

## The wrong entries in full. A right one gives its reason too (T-054): somebody may be right by luck. Many reasons wait
## behind a button, so that they do not bury what is wrong.
func show_result(result: Dictionary, into: VBoxContainer) -> void:
	var rows_by_id: Dictionary={}
	for r in Reg.rows(spec): rows_by_id[str(r.id)]=r
	if explains and result.total>0: add_line(L.f("%d of %d entries correct",[result.correct,result.total]),into)
	var head: Callable=func(cell) -> String: return "%s · %s" % [tx(rows_by_id[cell.row].label),tx(Reg.column(spec,cell.col).label)]
	for cell in result.cells:
		if not cell.ok: add_line("%s: %s. %s" % [head.call(cell),L.t("Needs another look"),cell.explain],into)
	if result.rank.checked and result.rank.explain!="": add_line("%s: %s" % [L.t("Ranking"),result.rank.explain],into)
	elif result.rank.checked: add_line("%s: %s" % [L.t("Ranking"),L.t("Correct")],into)
	var right: Array=result.cells.filter(func(cell): return cell.ok)
	if right.is_empty(): return
	var why:=VBoxContainer.new()
	why.name="WhyRight"
	for cell in right: add_line(("%s: %s. %s" % [head.call(cell),L.t("Correct"),cell.explain]).strip_edges(),why)
	if right.size()>FEW:
		why.hide()
		var more:=Button.new()
		more.name="ShowWhyRight"
		more.text=L.f("Why the other %d are right",[right.size()])
		more.toggle_mode=true
		more.custom_minimum_size.y=TARGET
		more.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		more.toggled.connect(func(on: bool): why.visible=on)
		into.add_child(more)
	into.add_child(why)
