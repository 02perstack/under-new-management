extends "res://game/planner/scenario_editor_dialog.gd"
const L=preload("res://game/ui/localization.gd")

const Timeline=preload("res://game/sim/scenario_timeline.gd")
const ShippingEditor=preload("res://game/planner/scenario_shipping_editor.gd")
const Nodes=preload("res://game/ui/nodes.gd")

var draft: Dictionary
var entries: Array
var schedule: ItemList
var kind: OptionButton
var fields=GridContainer.new()
var inputs: Dictionary={}
var save_event: Button
var remove_event: Button

static func open(source_editor, scenario: Dictionary, button: Control=null) -> void:
	var validation_error=timeline_error(scenario.get("timeline",[]),scenario.get("shipping"))
	if not validation_error.is_empty():
		source_editor.feedback.text=Sound.refused(source_editor,validation_error+" Correct the timeline in the scenario JSON before opening this editor.")
		return
	var dialog=new()
	source_editor.add_child(dialog)
	dialog.setup(source_editor,scenario,button)
	dialog.popup_centered()
	dialog.schedule.grab_focus()

func setup(source_editor, scenario: Dictionary, button: Control=null) -> void:
	editor=source_editor
	opener=button
	draft=scenario.duplicate(true)
	entries=draft.get("timeline",[])
	title="Supply and demand timeline"
	ok_button_text="Apply timeline"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	var description=Label.new()
	description.text="Schedule a change during the shift. Times are simulated minutes."
	body.add_child(description)
	schedule=ItemList.new()
	schedule.name="Schedule"
	schedule.custom_minimum_size=Vector2(500,128)
	body.add_child(schedule)
	schedule.item_selected.connect(load_event)
	var toolbar=HBoxContainer.new()
	body.add_child(toolbar)
	kind=OptionButton.new()
	kind.name="Kind"
	kind.add_item("Supply delay")
	kind.add_item("Rush order")
	kind.item_selected.connect(func(_index): show_fields({}))
	toolbar.add_child(kind)
	var new_event=Button.new()
	new_event.text="New event"
	new_event.pressed.connect(func(): reset_form())
	toolbar.add_child(new_event)
	remove_event=Button.new()
	remove_event.text="Remove event"
	remove_event.pressed.connect(erase_event)
	toolbar.add_child(remove_event)
	fields.columns=2
	body.add_child(fields)
	save_event=Button.new()
	save_event.name="SaveEvent"
	save_event.pressed.connect(keep_event)
	body.add_child(save_event)
	feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(feedback)
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	refresh_list()
	reset_form()

func reset_form() -> void:
	schedule.deselect_all()
	show_fields({})
	feedback.text=""

func refresh_list() -> void:
	schedule.clear()
	var indices=range(entries.size())
	indices.sort_custom(func(a,b): return a<b if entries[a].minute==entries[b].minute else entries[a].minute<entries[b].minute)
	for index in indices:
		var event: Dictionary=entries[index]
		if event.kind==Timeline.SUPPLY_DELAY:
			schedule.add_item(L.f("%03dm · %s deliveries delayed %dm",[event.minute,L.t(Scenario.Model.MATERIALS[int(event.material)]),event.delay_minutes]))
		else:
			schedule.add_item(L.f("%03dm · %s · due %dm",[event.minute,event.order.name,event.order.due]))
		schedule.set_item_metadata(schedule.item_count-1,index)

func load_event(index: int) -> void:
	var entry: Dictionary=entries[schedule.get_item_metadata(index)]
	kind.select(0 if entry.kind==Timeline.SUPPLY_DELAY else 1)
	show_fields(entry)
	feedback.text=""

func show_fields(entry: Dictionary) -> void:
	Nodes.clear_children(fields)
	inputs.clear()
	var horizon: int=draft.get("run_minutes",Scenario.Model.SHIFT_LENGTH)
	number("minute","Event minute",int(entry.get("minute",30)),1,horizon-1)
	var order: Dictionary=entry.get("order",{})
	var materials=OptionButton.new()
	for material in Scenario.Model.MATERIALS: materials.add_item(material)
	materials.select(int(entry.get("material",order.get("material",0))))
	field("material","Material",materials)
	if kind.selected==0:
		number("delay_minutes","Delay in minutes",int(entry.get("delay_minutes",15)),1,horizon)
		feedback.text="Delays open deliveries of this material, including any due at the event minute."
	else:
		var name_field=LineEdit.new()
		name_field.max_length=60
		name_field.text=order.get("name","")
		name_field.placeholder_text="e.g. Replacement control module"
		field("order_name","Order name",name_field)
		number("units","Units",int(order.get("units",2)),1,100)
		number("due","Due minute",int(order.get("due",120)),2,horizon)
		number("price","Order value",int(order.get("price",900)),0,100000)
		number("setup","Setup complexity",int(order.get("setup",0)),0,2)
		feedback.text="The order joins the backlog at its event minute."
		if draft.has("shipping"):
			feedback.text+=L.t(" Review its package in Shipping after applying the timeline.")
	remove_event.disabled=schedule.get_selected_items().is_empty()
	save_event.text="Add event" if remove_event.disabled else "Update selected event"

func field(key: String, label: String, control: Control) -> void:
	var caption=Label.new()
	caption.text=label
	fields.add_child(caption)
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	control.name=key
	fields.add_child(control)
	inputs[key]=control

func number(key: String, label: String, value: int, minimum: int, maximum: int) -> void:
	var control=SpinBox.new()
	control.min_value=minimum
	control.max_value=maximum
	control.value=value
	field(key,label,control)

func keep_event() -> void:
	var selected=selected_entry()
	var candidate=entries.duplicate(true)
	var event={"minute":int(inputs.minute.value),"material":inputs.material.selected}
	if kind.selected==0:
		event.kind=Timeline.SUPPLY_DELAY
		event.delay_minutes=int(inputs.delay_minutes.value)
	else:
		event.kind=Timeline.RUSH_ORDER
		var order: Dictionary={}
		if selected>=0:
			order=candidate[selected].get("order",{})
		order.merge({"name":inputs.order_name.text.strip_edges(),"material":event.material,
			"units":int(inputs.units.value),"due":int(inputs.due.value),"price":int(inputs.price.value),
			"setup":int(inputs.setup.value)},true)
		if draft.has("shipping") and not order.has("package"):
			order.package=ShippingEditor.suggested_package(draft.shipping)
		event.erase("material")
		event.order=order
	if selected<0: candidate.append(event)
	else: candidate[selected]=event
	if not validate(candidate): return
	entries=candidate
	refresh_list()
	reset_form()

func erase_event() -> void:
	var selected=selected_entry()
	if selected<0: return
	entries.remove_at(selected)
	refresh_list()
	reset_form()

func selected_entry() -> int:
	var selected=schedule.get_selected_items()
	return -1 if selected.is_empty() else int(schedule.get_item_metadata(selected[0]))

static func timeline_error(candidate, shipping=null) -> String:
	var scratch=Scenario.Model.new()
	scratch.s.jobs.clear()
	if shipping!=null:
		var error=Scenario.Model.Shipping.configure(scratch,shipping)
		if not error.is_empty(): return error
	return Scenario.apply_timeline(scratch,candidate)

func validate(candidate: Array) -> bool:
	feedback.text=timeline_error(candidate,draft.get("shipping"))
	if not feedback.text.is_empty(): Sound.refused(self,feedback.text)
	return feedback.text.is_empty()

func apply() -> void:
	if not validate(entries): return
	draft.timeline=entries
	commit_draft(draft)

