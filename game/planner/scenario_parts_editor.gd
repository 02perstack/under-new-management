extends "res://game/planner/scenario_editor_dialog.gd"
const LengthBox=preload("res://game/ui/length_box.gd")
const L=preload("res://game/ui/localization.gd")

const Units=preload("res://game/sim/units.gd")

const ShippingEditor=preload("res://game/planner/scenario_shipping_editor.gd")
const ReferenceCatalogue=preload("res://game/sim/reference_catalogue.gd")
const Products=preload("res://game/sim/custom_product.gd")
const MAX_ORDERS=64
const MAX_COMPONENTS=4
const DEFAULT_ROUTE=[0,1,2]
const MAX_ROUTE_STEPS=8

var draft: Dictionary
var orders: Array
var order_index=0
var component_index=-1
var order_picker: OptionButton
var component_picker: OptionButton
var add_order_button: Button
var remove_order_button: Button
var add_component_button: Button
var remove_component_button: Button
var name_input: LineEdit
var material: OptionButton
var setup_level: OptionButton
var units: SpinBox
var due: SpinBox
var price: SpinBox
var units_label: Label
var due_label: Label
var price_label: Label
var detail_note: Label
var size_enabled: CheckBox
var weight: SpinBox
var dimension: SpinBox
var custom_route: CheckBox
var route: Array=[]
var operation_minutes: Array=[]
var timed_route: CheckBox
var step_minutes: SpinBox
var steps: ItemList
var route_actions: Array[Button]=[]
var move_up: Button
var move_down: Button
var remove_step: Button
var fit_note: Label

static func open(host, scenario: Dictionary, button: Control) -> void:
	var entries=scenario.get("orders")
	if not entries is Array or entries.is_empty() or entries.size()>MAX_ORDERS or entries.any(
		func(order): return not order is Dictionary or not order.get("components",[]) is Array or order.get("components",[]).any(func(child): return not child is Dictionary)):
		host.feedback.text=Sound.refused(host,"Provide an opening order list with component records before editing orders.")
		return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,scenario,button)
	dialog.popup_centered(Vector2i(575,445))
	dialog.order_picker.grab_focus()

func setup(host, scenario: Dictionary, button: Control) -> void:
	editor=host
	opener=button
	draft=scenario.duplicate(true)
	orders=draft.orders
	title="Opening orders"
	ok_button_text="Apply orders"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)

	var selection=GridContainer.new()
	selection.columns=4
	body.add_child(selection)
	caption(selection,"Order")
	order_picker=choice(selection,"OpeningOrder","Opening customer order")
	order_picker.item_selected.connect(switch_order)
	add_order_button=action(selection,"AddOrder","Add order",add_order)
	remove_order_button=action(selection,"RemoveOrder","Remove order",remove_order)
	caption(selection,"Work")
	component_picker=choice(selection,"OrderWork","Customer order or component")
	component_picker.item_selected.connect(switch_component)
	add_component_button=action(selection,"AddComponent","Add component",add_component)
	remove_component_button=action(selection,"RemoveComponent","Remove component",remove_component)

	var tabs=TabContainer.new()
	tabs.custom_minimum_size=Vector2(520,265)
	body.add_child(tabs)
	build_details(page(tabs,"Order details"))
	build_operations(page(tabs,"Operation sequence"))
	build_catalogue(page(tabs,"Recipe catalogue"))
	feedback=caption(body,"")
	feedback.name="OrderFeedback"
	feedback.custom_minimum_size.x=520
	feedback.size.x=520
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	refresh_pickers()
	load_current()

func build_catalogue(body: VBoxContainer) -> void:
	var catalogue=ReferenceCatalogue.load_reference()
	if catalogue.has("error"):
		caption(body,catalogue.error)
		return
	var picker=choice(body,"ReferenceRecipe","Reference product recipe")
	for recipe in catalogue.recipes: picker.add_item("%s · %s" % [recipe.sector,recipe.name])
	var details=caption(body,"")
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var describe=func(index: int):
		var recipe: Dictionary=catalogue.recipes[index]
		var entries: Array=recipe.components.map(func(id): return catalogue.items[id].name)
		details.text=L.f("%d kg · %d cm · %d operations\nReference items: %s\nSites with revisioned inventory issue these components. Other sites issue the order's material category.",[
			recipe.workpiece.kg,recipe.workpiece.cm,recipe.route.size(),", ".join(entries)])
	picker.item_selected.connect(describe)
	describe.call(0)
	action(body,"AddReferenceRecipe","Add recipe as opening order",func():
		if orders.size()>=MAX_ORDERS:
			feedback.text=Sound.refused(self,"This scenario already has the maximum number of orders.")
			return
		var recipe: Dictionary=catalogue.recipes[picker.selected]
		var order: Dictionary=ReferenceCatalogue.opening_order(recipe)
		if draft.get("shipping") is Dictionary:
			var package=ShippingEditor.suggested_package(draft.shipping)
			if not package.is_empty(): order.package=package
		write_current()
		orders.append(order)
		order_index=orders.size()-1
		component_index=-1
		refresh_pickers()
		load_current()
		feedback.text=L.f("Added %s. Check its route and outbound package against this site's limits.",order.name)
	)

func build_details(body: VBoxContainer) -> void:
	var form=GridContainer.new()
	form.columns=2
	body.add_child(form)
	caption(form,"Name")
	name_input=LineEdit.new()
	name_input.name="WorkName"
	name_input.accessibility_name="Order or component name"
	name_input.max_length=60
	name_input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	form.add_child(name_input)
	caption(form,"Material")
	material=choice(form,"WorkMaterial","Material")
	for value in Scenario.Model.MATERIALS: material.add_item(value)
	units_label=caption(form,"Batch quantity")
	units=number(form,"WorkUnits","Batch quantity",1,100)
	due_label=caption(form,"Due minute")
	due=number(form,"WorkDue","Due minute",1,int(draft.get("run_minutes",Scenario.Model.SHIFT_LENGTH)))
	price_label=caption(form,L.show("Order value ($)"))
	price=number(form,"WorkPrice","Order value in dollars",0,100000)
	caption(form,"Setup complexity")
	setup_level=choice(form,"WorkSetup","Setup complexity")
	for text in ["Standard","Intermediate","Complex"]:
		setup_level.add_item(text)
	setup_level.item_selected.connect(func(_index): refresh_route(steps.get_selected_items()))
	size_enabled=CheckBox.new()
	size_enabled.name="UseWorkpieceSize"
	size_enabled.text="Specify workpiece size"
	size_enabled.toggled.connect(func(_on): refresh_size())
	body.add_child(size_enabled)
	var dimensions=GridContainer.new()
	dimensions.columns=4
	body.add_child(dimensions)
	caption(dimensions,"Weight (kg)")
	weight=number(dimensions,"WorkpieceKg","Workpiece weight in kilograms",1,10000)
	caption(dimensions,LengthBox.caption("Length (cm)"))
	dimension=LengthBox.apply(number(dimensions,"WorkpieceCm",LengthBox.caption("Longest workpiece dimension in centimetres"),1,2000))
	weight.value_changed.connect(func(_value): refresh_fit())
	dimension.value_changed.connect(func(_value): refresh_fit())
	detail_note=caption(body,"")
	detail_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func build_operations(body: VBoxContainer) -> void:
	custom_route=CheckBox.new()
	custom_route.name="UseCustomRoute"
	custom_route.text="Customize operation sequence"
	custom_route.toggled.connect(func(_on): refresh_route(steps.get_selected_items()))
	body.add_child(custom_route)
	var hint=caption(body,"Add Cutting and Assembly in the required order. Inspection always comes last.")
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	steps=ItemList.new()
	steps.name="WorkRoute"
	steps.accessibility_name="Operation sequence"
	steps.custom_minimum_size.y=100
	steps.item_selected.connect(func(index): refresh_route_actions(index))
	body.add_child(steps)
	timed_route=CheckBox.new()
	timed_route.name="UseOperationMinutes"
	timed_route.text="Set processing time per operation"
	timed_route.toggled.connect(func(_enabled): refresh_route(steps.get_selected_items()))
	body.add_child(timed_route)
	var timing_row=HBoxContainer.new()
	body.add_child(timing_row)
	caption(timing_row,"Selected operation minutes")
	step_minutes=number(timing_row,"OperationMinutes","Selected operation processing time in minutes",1,220)
	step_minutes.value_changed.connect(func(value):
		var selected=selected_step()
		if selected<0 or selected>=operation_minutes.size(): return
		operation_minutes[selected]=int(value)
		refresh_route(steps.get_selected_items())
	)
	var add_row=HBoxContainer.new()
	body.add_child(add_row)
	route_actions.append(action(add_row,"AddCutting","Add Cutting",func(): add_step(0)))
	route_actions.append(action(add_row,"AddAssembly","Add Assembly",func(): add_step(1)))
	move_up=action(add_row,"MoveStepUp","Move up",func(): move_step(-1))
	move_down=action(add_row,"MoveStepDown","Move down",func(): move_step(1))
	remove_step=action(add_row,"RemoveStep","Remove",erase_step)
	fit_note=caption(body,"")
	fit_note.name="RouteFit"
	fit_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func caption(parent: Control, text: String) -> Label:
	var label=Label.new()
	label.text=text
	parent.add_child(label)
	return label

func choice(parent: Control, key: String, description: String) -> OptionButton:
	var control=OptionButton.new()
	control.name=key
	control.accessibility_name=description
	control.fit_to_longest_item=false
	control.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(control)
	return control

func number(parent: Control, key: String, description: String, low: int, high: int) -> SpinBox:
	var control=SpinBox.new()
	control.name=key
	control.get_line_edit().accessibility_name=description
	control.min_value=low
	control.max_value=high
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(control)
	return control

func current_components() -> Array:
	return orders[order_index].get("components",[])

func current_record() -> Dictionary:
	return orders[order_index] if component_index<0 else current_components()[component_index]

func refresh_pickers() -> void:
	order_picker.clear()
	for index in orders.size():
		var label="%d · %s" % [index+1,orders[index].get("name","Unnamed order")]
		order_picker.add_item(label)
		order_picker.set_item_tooltip(index,label)
	order_picker.select(order_index)
	component_picker.clear()
	component_picker.add_item("Customer order")
	var components=current_components()
	for index in components.size():
		var label="%d · %s" % [index+1,components[index].get("name","Unnamed component")]
		component_picker.add_item(label)
		component_picker.set_item_tooltip(index+1,label)
	component_picker.select(component_index+1)
	add_order_button.disabled=orders.size()>=MAX_ORDERS
	remove_order_button.disabled=orders.size()<=1
	add_component_button.disabled=components.size()>=MAX_COMPONENTS
	remove_component_button.disabled=component_index<0

func load_current() -> void:
	var record=current_record()
	name_input.text=str(record.get("name",""))
	material.select(integer(record,"material",0,2,0))
	units.set_value_no_signal(integer(record,"units",1,100,1))
	setup_level.select(integer(record,"setup",0,2,0))
	var is_customer: bool=component_index<0
	due_label.visible=is_customer
	due.visible=is_customer
	price_label.visible=is_customer
	price.visible=is_customer
	due.set_value_no_signal(integer(orders[order_index],"due",1,int(due.max_value),120))
	price.set_value_no_signal(integer(record,"price",0,100000,0))
	if is_customer:
		detail_note.text=L.f("%d of %d components. They are produced and staged before this customer order starts.",[current_components().size(),MAX_COMPONENTS])
		if draft.has("shipping"): detail_note.text+=L.t(" Edit its outbound package in Shipping.")
		if record.has("product"): detail_note.text+=L.t(" It is made from one of your products. If you change what it needs here, it stops following that product.")
	else:
		detail_note.text=L.f("This component is due with its customer order at minute %d.",int(due.value))
	var workpiece=record.get("workpiece")
	var has_size: bool=Scenario.Model.Parts.valid_size(workpiece)
	size_enabled.set_pressed_no_signal(has_size)
	weight.set_value_no_signal(int(workpiece.kg) if has_size else 1)
	LengthBox.set_cm(dimension,int(workpiece.cm) if has_size else 1)
	var existing=record.get("route")
	var has_route: bool=existing is Array
	custom_route.set_pressed_no_signal(has_route)
	route=DEFAULT_ROUTE.duplicate()
	if has_route and existing.size()>=1 and existing.size()<=MAX_ROUTE_STEPS and existing.back()==2 and existing.slice(0,-1).all(func(step): return Units.whole(step,0,Scenario.Model.TYPES.size()-1) and int(step)!=2):
		route=existing.map(func(step): return int(step))
	var times=record.get("operation_minutes")
	var valid_times: bool=times is Array and times.size()==route.size() and times.all(func(minutes): return Units.whole(minutes,1,220))
	operation_minutes=times.map(func(minutes): return int(minutes)) if valid_times else route.map(func(kind): return Scenario.Model.DURATIONS[kind])
	timed_route.set_pressed_no_signal(valid_times)
	refresh_size()
	refresh_route()

func integer(record: Dictionary, key: String, low: int, high: int, fallback: int) -> int:
	var value=record.get(key)
	return int(value) if Units.whole(value,low,high) else fallback

func write_current() -> void:
	var record=current_record()
	record.name=name_input.text.strip_edges()
	record.material=material.selected
	record.units=int(units.value)
	if setup_level.selected!=0 or record.has("setup"): record.setup=setup_level.selected
	if component_index<0:
		record.due=int(due.value)
		record.price=int(price.value)
	if custom_route.button_pressed: record.route=route.duplicate()
	else: record.erase("route")
	if custom_route.button_pressed and timed_route.button_pressed: record.operation_minutes=operation_minutes.duplicate()
	else: record.erase("operation_minutes")
	if size_enabled.button_pressed:
		var previous=record.get("workpiece",{})
		var workpiece: Dictionary=previous.duplicate(true) if previous is Dictionary else {}
		workpiece.merge({"kg":int(weight.value),"cm":LengthBox.cm(dimension)},true)
		record.workpiece=workpiece
	else:
		record.erase("workpiece")

func switch_order(index: int) -> void:
	write_current()
	order_index=index
	component_index=-1
	refresh_pickers()
	load_current()
	feedback.text=""

func switch_component(index: int) -> void:
	write_current()
	component_index=index-1
	refresh_pickers()
	load_current()
	feedback.text=""

func add_order() -> void:
	if orders.size()>=MAX_ORDERS: return
	write_current()
	var record={"name":"New customer order","material":0,"units":1,"due":150,"price":800}
	if draft.get("shipping") is Dictionary:
		var package=ShippingEditor.suggested_package(draft.shipping)
		if not package.is_empty(): record.package=package
	orders.append(record)
	order_index=orders.size()-1
	component_index=-1
	refresh_pickers()
	load_current()
	name_input.grab_focus()
	name_input.select_all()
	feedback.text="New order added to the draft."

func remove_order() -> void:
	if orders.size()<=1: return
	orders.remove_at(order_index)
	order_index=mini(order_index,orders.size()-1)
	component_index=-1
	refresh_pickers()
	load_current()
	order_picker.grab_focus()
	feedback.text="Order and its components removed from the draft. Cancel to discard this change."

func add_component() -> void:
	var parts=current_components()
	if parts.size()>=MAX_COMPONENTS: return
	write_current()
	parts.append({"name":"New component","material":0,"units":1})
	orders[order_index].components=parts
	component_index=parts.size()-1
	refresh_pickers()
	load_current()
	name_input.grab_focus()
	name_input.select_all()
	feedback.text="Component added to the draft."

func remove_component() -> void:
	if component_index<0: return
	var parts=current_components()
	parts.remove_at(component_index)
	if parts.is_empty(): orders[order_index].erase("components")
	component_index=-1
	refresh_pickers()
	load_current()
	component_picker.grab_focus()
	feedback.text="Component removed from the draft. Cancel to discard this change."

func refresh_size() -> void:
	weight.editable=size_enabled.button_pressed
	dimension.editable=size_enabled.button_pressed
	refresh_fit()

func refresh_route(previous: PackedInt32Array=PackedInt32Array()) -> void:
	steps.clear()
	var sequence=route if custom_route.button_pressed else DEFAULT_ROUTE
	for index in sequence.size():
		steps.add_item("%d · %s" % [index+1,L.t(Scenario.Model.TYPES[sequence[index]])])
		if custom_route.button_pressed and timed_route.button_pressed:
			steps.set_item_text(index,steps.get_item_text(index)+" · %d min" % operation_minutes[index])
	steps.set_item_selectable(steps.item_count-1,custom_route.button_pressed and timed_route.button_pressed)
	var selected=-1 if previous.is_empty() else previous[0]
	if selected>=0 and selected<steps.item_count and steps.is_item_selectable(selected): steps.select(selected)
	else: selected=-1
	refresh_route_actions(selected)
	refresh_fit()

func selected_step() -> int:
	var selected=steps.get_selected_items()
	return -1 if selected.is_empty() else selected[0]

func refresh_route_actions(selected: int) -> void:
	var custom: bool=custom_route.button_pressed
	var movable: bool=custom and selected>=0 and selected<route.size()-1
	timed_route.disabled=not custom
	step_minutes.editable=custom and timed_route.button_pressed and selected>=0
	if selected>=0 and selected<operation_minutes.size(): step_minutes.set_value_no_signal(operation_minutes[selected])
	for button in route_actions: button.disabled=not custom or route.size()>=MAX_ROUTE_STEPS
	move_up.disabled=not movable or selected<=0
	move_down.disabled=not movable or selected>=route.size()-2
	remove_step.disabled=not movable

func add_step(kind: int) -> void:
	if not custom_route.button_pressed or route.size()>=MAX_ROUTE_STEPS: return
	var selected=selected_step()
	var spot=route.size()-1 if selected<0 else mini(selected+1,route.size()-1)
	route.insert(spot,kind)
	operation_minutes.insert(spot,Scenario.Model.DURATIONS[kind])
	refresh_route(PackedInt32Array([spot]))

func move_step(offset: int) -> void:
	var selected=selected_step()
	var target=selected+offset
	if not custom_route.button_pressed or selected<0 or selected>=route.size()-1 or target<0 or target>=route.size()-1: return
	var operation=route[selected]
	route[selected]=route[target]
	route[target]=operation
	var minutes=operation_minutes[selected]
	operation_minutes[selected]=operation_minutes[target]
	operation_minutes[target]=minutes
	refresh_route(PackedInt32Array([target]))

func erase_step() -> void:
	var selected=selected_step()
	if not custom_route.button_pressed or selected<0 or selected>=route.size()-1: return
	route.remove_at(selected)
	operation_minutes.remove_at(selected)
	var next=mini(selected,route.size()-2)
	refresh_route(PackedInt32Array([next]) if next>=0 else PackedInt32Array())

func refresh_fit() -> void:
	if not is_instance_valid(fit_note): return
	var sequence=route if custom_route.button_pressed else DEFAULT_ROUTE
	if setup_level.selected==2 and 1 not in sequence:
		fit_note.text="Complex setup needs an Assembly step."
		return
	if not size_enabled.button_pressed:
		fit_note.text="Add workpiece size to check it against machine limits."
		return
	var missing: Array[String]=[]
	var stations=draft.get("stations",[])
	if not stations is Array: return
	var workpiece={"workpiece":{"kg":int(weight.value),"cm":LengthBox.cm(dimension)}}
	for kind in Scenario.Model.TYPES.size():
		if kind not in sequence: continue
		var supported=stations.any(func(machine):
			return machine is Dictionary and machine.get("kind")==kind and fits(machine,workpiece))
		if not supported: missing.append(L.t(Scenario.Model.TYPES[kind]))
	fit_note.text="A machine can fit each operation." if missing.is_empty() else L.f("No machine fits this workpiece for %s.",[", ".join(missing)])

func fits(machine: Dictionary, workpiece: Dictionary) -> bool:
	if machine.has("max_workpiece") and not Scenario.Model.Parts.valid_size(machine.max_workpiece): return false
	return Scenario.Model.Parts.compatible(machine,workpiece)

func apply() -> void:
	write_current()
	if Scenario.products_error(draft.get("products",[]),draft.orders).is_empty(): Products.keep_links(draft)
	commit_draft(draft)

