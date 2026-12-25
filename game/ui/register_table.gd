extends VBoxContainer
## REG screen: an editable register table for a method module. Built from a register spec (register_builder.gd); holds
## the player's state, shows computed columns as they fill in, lets the player rank rows with buttons, and shows the
## checked result with the data's explanations. Every control is a normal focusable Godot control, so keyboard and
## controller work with the engine's focus navigation; targets are at least 44 pixels high. Marks use words as well as
## colour (Correct / Needs another look). Text from the data is picked by language; screen words go through L.t.
const L=preload("res://game/ui/localization.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Text=preload("res://game/sim/module_text.gd")
const TARGET=44
const ROW_TEXT=360 # widest row text before it wraps

signal changed
signal checked(result: Dictionary)

var spec: Dictionary={}
var state: Dictionary={}
var lang: String="en"
var last_result: Dictionary={}
var refused: String="" ## why the last entry was not taken; the check says it once instead of marking the old value
var grid: GridContainer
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
	grid=GridContainer.new()
	grid.name="Grid"
	grid.columns=1+cols.size()+(1 if ranked else 0)
	# A wide table scrolls by itself, so the text above it stays inside the window.
	var scroll:=ScrollContainer.new()
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	scroll.add_child(grid)
	add_child(scroll)
	grid.add_child(header(L.t("Row")))
	for c in cols: grid.add_child(header(tx(c.label)))
	if ranked: grid.add_child(header(L.t("Rank")))
	var rows_by_id: Dictionary={}
	for r in Reg.rows(spec): rows_by_id[str(r.id)]=r
	for position in state.order.size():
		var id: String=str(state.order[position])
		var row_label:=Label.new()
		row_label.text=tx(rows_by_id[id].label)
		row_label.custom_minimum_size.y=TARGET
		row_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		grid.add_child(row_label)
		if row_label.get_minimum_size().x>ROW_TEXT: # a long row text wraps, so the answer boxes stay in the window
			row_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			row_label.custom_minimum_size.x=ROW_TEXT
		for c in cols: grid.add_child(cell_control(id,c,tx(rows_by_id[id].label)))
		if ranked: grid.add_child(rank_buttons(id,position,tx(rows_by_id[id].label)))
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
	if last_result.is_empty()==false: show_result(last_result)
	if focus_name!="" and controls.has(focus_name): controls[focus_name].grab_focus.call_deferred()

func header(text: String) -> Label:
	var label:=Label.new()
	label.text=text
	return label

func cell_control(row: String, col: Dictionary, row_text: String) -> Control:
	var col_id: String=str(col.id)
	var name_text: String="cell_%s_%s" % [row,col_id]
	var current=state.cells.get(Reg.key(row,col_id),null)
	var control: Control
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
	control.custom_minimum_size=Vector2(int(col.get("width",96)),TARGET)
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	control.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	control.tooltip_text="%s: %s" % [row_text,tx(col.label)]
	control.accessibility_name=control.tooltip_text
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
		clear_message()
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
	show_result(last_result)
	checked.emit(last_result)

func clear_message() -> void:
	if not feedback: return
	for child in feedback.get_children():
		feedback.remove_child(child)
		child.queue_free()

func show_message(text: String) -> void:
	clear_message()
	add_line(text)

func add_line(text: String) -> void:
	var label:=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=360
	feedback.add_child(label)

func show_result(result: Dictionary) -> void:
	clear_message()
	var rows_by_id: Dictionary={}
	for r in Reg.rows(spec): rows_by_id[str(r.id)]=r
	if result.total>0: add_line(L.f("%d of %d entries correct",[result.correct,result.total]))
	for cell in result.cells:
		var head: String="%s · %s" % [tx(rows_by_id[cell.row].label),tx(Reg.column(spec,cell.col).label)]
		if cell.ok: add_line("%s: %s" % [head,L.t("Correct")])
		else: add_line("%s: %s. %s" % [head,L.t("Needs another look"),cell.explain])
	if result.rank.checked and result.rank.explain!="": add_line("%s: %s" % [L.t("Ranking"),result.rank.explain])
	elif result.rank.checked: add_line("%s: %s" % [L.t("Ranking"),L.t("Correct")])
