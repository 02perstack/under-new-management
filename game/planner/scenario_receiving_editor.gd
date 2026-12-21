extends "res://game/planner/scenario_editor_dialog.gd"
const L=preload("res://game/ui/localization.gd")

const Receiving=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")
const MAX_SHIPMENTS=16

var draft: Dictionary
var config: Dictionary
var shipments: Array
var selected=-1
var enabled: CheckBox
var content: ScrollContainer
var capacity: SpinBox
var unload: SpinBox
var picker: OptionButton
var add_control: Button
var remove_control: Button
var details: GridContainer
var material: OptionButton
var supplier: LineEdit
var arrival: SpinBox
var expected: SpinBox
var actual: SpinBox
var inspection: CheckBox
var credit: SpinBox
var discrepancy: Label
var dock_skill: SpinBox
var inbound_yard: CheckBox
var inbound_x: SpinBox
var inbound_y: SpinBox

static func open(host, scenario: Dictionary, button: Control) -> void:
	var existing=scenario.get("receiving",{})
	var entries=existing.get("shipments",[]) if existing is Dictionary else null
	if not entries is Array or entries.size()>MAX_SHIPMENTS or entries.any(func(shipment): return not shipment is Dictionary):
		host.feedback.text=Sound.refused(host,"Provide a receiving object with up to 16 shipment records.")
		return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,scenario,button)
	dialog.popup_centered(Vector2i(550,440))
	dialog.enabled.grab_focus()

func setup(host, scenario: Dictionary, button: Control):
	editor=host
	opener=button
	draft=scenario.duplicate(true)
	config=draft.get("receiving",{})
	shipments=config.get("shipments",[])
	title="Receiving setup"
	ok_button_text="Apply receiving"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	enabled=CheckBox.new()
	enabled.name="EnableReceiving"
	enabled.text="Customize receiving and schedule deliveries"
	enabled.button_pressed=draft.has("receiving")
	enabled.toggled.connect(refresh_enabled)
	body.add_child(enabled)

	content=ScrollContainer.new()
	content.custom_minimum_size=Vector2(500,322)
	content.follow_focus=true
	content.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(content)
	var form=VBoxContainer.new()
	form.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_child(form)
	var dock=GridContainer.new()
	dock.columns=2
	form.add_child(dock)
	capacity=number(dock,"DockCapacity","Dock capacity (units)",Scenario.Model.SUPPLY_LOT,Receiving.MAX_UNITS,config.get("dock_capacity",16))
	unload=number(dock,"UnloadMinutes","Unloading time (minutes)",1,Scenario.Model.SHIFT_LENGTH,config.get("unload_minutes",6))
	dock_skill=number(dock,"InboundDockSkill","Dock qualification (-1 contract, 0 cut, 1 assembly, 2 inspection)",-1,2,config.get("dock_skill",-1))
	inbound_yard=CheckBox.new()
	inbound_yard.text="Route inbound truck from a yard gate"
	inbound_yard.button_pressed=config.has("yard_gate")
	form.add_child(inbound_yard)
	var gate: Array=config.get("yard_gate",[0,0])
	inbound_x=number(dock,"InboundGateX","Inbound gate column (zero-based)",0,int(draft.site.width)-1,gate[0])
	inbound_y=number(dock,"InboundGateY","Inbound gate row (zero-based)",0,int(draft.site.height)-1,gate[1])
	capacity.value_changed.connect(func(_value): refresh_discrepancy())

	var selection=HBoxContainer.new()
	form.add_child(selection)
	picker=OptionButton.new()
	picker.name="IncomingShipment"
	picker.accessibility_name="Scheduled inbound shipment"
	picker.fit_to_longest_item=false
	picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	picker.item_selected.connect(select_shipment)
	selection.add_child(picker)
	add_control=action(selection,"AddShipment","Add shipment",add_shipment)
	remove_control=action(selection,"RemoveShipment","Remove selected",remove_shipment)

	details=GridContainer.new()
	details.columns=2
	form.add_child(details)
	caption(details,"Supplier")
	supplier=LineEdit.new()
	supplier.name="ShipmentSupplier"
	supplier.accessibility_name="Supplier"
	supplier.max_length=60
	supplier.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	details.add_child(supplier)
	caption(details,"Material")
	material=OptionButton.new()
	material.name="ShipmentMaterial"
	material.accessibility_name="Shipment material"
	for value in Scenario.Model.MATERIALS: material.add_item(value)
	details.add_child(material)
	var horizon=draft.get("run_minutes",Scenario.Model.SHIFT_LENGTH)
	var last_arrival: int=int(horizon)-1 if Units.whole(horizon,Scenario.Model.SHIFT_LENGTH,Scenario.Model.MINUTES_PER_WEEK) else Scenario.Model.SHIFT_LENGTH-1
	arrival=number(details,"ShipmentArrival","Arrival (scenario minute)",1,last_arrival,20)
	expected=number(details,"ShipmentExpected","Expected quantity",1,Receiving.MAX_UNITS,Scenario.Model.SUPPLY_LOT)
	actual=number(details,"ShipmentActual","Quantity delivered",1,Receiving.MAX_UNITS,Scenario.Model.SUPPLY_LOT)
	credit=number(details,"ShipmentCredit",L.show("Full shipment return credit ($)"),0,1000000,0)
	credit.tooltip_text="The credit is prorated for any unissued portion of the shipment that is returned. Zero disables returns."
	caption(details,"Incoming inspection")
	inspection=CheckBox.new()
	inspection.name="ShipmentInspection"
	inspection.text="Hold for sampling at check-in"
	details.add_child(inspection)
	discrepancy=caption(form,"")
	discrepancy.name="ShipmentDiscrepancy"
	discrepancy.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for field in [expected,actual]: field.value_changed.connect(func(_value): refresh_discrepancy())

	feedback=caption(body,"")
	feedback.name="ReceivingFeedback"
	feedback.custom_minimum_size.x=500
	feedback.size.x=500
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	selected=0 if not shipments.is_empty() else -1
	refresh_picker()
	load_shipment()
	refresh_enabled(enabled.button_pressed)

func caption(parent: Control, title_text: String) -> Label:
	var control=Label.new()
	control.text=title_text
	parent.add_child(control)
	return control

func number(parent: Control, field_name: String, label: String, low: int, high: int, initial) -> SpinBox:
	caption(parent,label)
	var control=SpinBox.new()
	control.name=field_name
	control.get_line_edit().accessibility_name=label
	control.min_value=low
	control.max_value=high
	control.value=initial if Units.whole(initial,low,high) else low
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(control)
	return control

func refresh_enabled(is_enabled: bool) -> void:
	content.visible=is_enabled
	if is_enabled:
		feedback.text=""
	elif draft.has("warehouse"):
		feedback.text="The warehouse uses its default receiving dock. Applying clears any custom dock settings and scheduled shipments."
	else:
		feedback.text="Deliveries use the standard flow. Applying clears any custom dock settings and scheduled shipments."

func refresh_picker() -> void:
	picker.clear()
	if shipments.is_empty(): picker.add_item("No scheduled shipments")
	for index in shipments.size():
		var record: Dictionary=shipments[index]
		var label="%02d · %sm · %s" % [index+1,str(record.get("arrival","?")),str(record.get("supplier","Supplier"))]
		picker.add_item(label)
		picker.set_item_tooltip(index,label)
	picker.select(maxi(0,selected))
	picker.disabled=shipments.is_empty()
	add_control.disabled=shipments.size()>=MAX_SHIPMENTS
	remove_control.disabled=selected<0
	details.visible=selected>=0
	discrepancy.visible=selected>=0

func load_shipment() -> void:
	if selected<0: return
	var record: Dictionary=shipments[selected]
	supplier.text=str(record.get("supplier",""))
	material.select(integer(record,"kind",0,Scenario.Model.MATERIALS.size()-1,0))
	arrival.set_value_no_signal(integer(record,"arrival",1,int(arrival.max_value),20))
	actual.set_value_no_signal(integer(record,"units",1,Receiving.MAX_UNITS,Scenario.Model.SUPPLY_LOT))
	expected.set_value_no_signal(integer(record,"expected_units",1,Receiving.MAX_UNITS,int(actual.value)))
	credit.set_value_no_signal(integer(record,"return_credit",0,1000000,0))
	inspection.set_pressed_no_signal(record.get("requires_inspection",false)==true)
	refresh_discrepancy()

func integer(record: Dictionary, key: String, low: int, high: int, fallback: int) -> int:
	var value=record.get(key)
	return int(value) if Units.whole(value,low,high) else fallback

func write_shipment() -> void:
	if selected<0: return
	var record: Dictionary=shipments[selected]
	record.merge({"supplier":supplier.text.strip_edges(),"kind":material.selected,"arrival":int(arrival.value),"units":int(actual.value)},true)
	if expected.value!=actual.value or record.has("expected_units"): record.expected_units=int(expected.value)
	if inspection.button_pressed or record.has("requires_inspection"): record.requires_inspection=inspection.button_pressed
	if credit.value>0 or record.has("return_credit"): record.return_credit=int(credit.value)

func select_shipment(index: int) -> void:
	write_shipment()
	selected=index
	refresh_picker()
	load_shipment()
	feedback.text=""

func add_shipment() -> void:
	if shipments.size()>=MAX_SHIPMENTS: return
	write_shipment()
	shipments.append({"supplier":"New supplier","kind":0,"arrival":20,"units":Scenario.Model.SUPPLY_LOT})
	selected=shipments.size()-1
	refresh_picker()
	load_shipment()
	supplier.grab_focus()
	supplier.select_all()
	feedback.text="Shipment added to the draft."

func remove_shipment() -> void:
	if selected<0: return
	shipments.remove_at(selected)
	selected=mini(selected,shipments.size()-1)
	refresh_picker()
	load_shipment()
	if selected>=0: picker.grab_focus()
	else: add_control.grab_focus()
	feedback.text="Shipment removed from the draft. Cancel to discard this change."

func refresh_discrepancy() -> void:
	if not is_instance_valid(discrepancy) or selected<0: return
	var variance: int=int(actual.value-expected.value)
	var text="Delivered quantity matches the order."
	if variance<0: text=L.f("Short delivery by %d units.",-variance)
	elif variance>0: text=L.f("Over delivery by %d units.",variance)
	if actual.value>capacity.value:
		text+=L.f(" Delivered quantity exceeds the dock capacity of %d units.",[int(capacity.value)])
	discrepancy.text=text

func apply():
	write_shipment()
	if enabled.button_pressed:
		for index in shipments.size():
			var shipment: Dictionary=shipments[index]
			if not Scenario.valid_name(shipment.get("supplier")):
				return show_error(index,"Enter a supplier name.")
			if Units.whole(shipment.get("units"),1,Receiving.MAX_UNITS) and shipment.units>capacity.value:
				return show_error(index,"Delivered quantity exceeds dock capacity.")
		config.dock_capacity=int(capacity.value)
		config.unload_minutes=int(unload.value)
		if dock_skill.value>=0: config.dock_skill=int(dock_skill.value)
		else: config.erase("dock_skill")
		if inbound_yard.button_pressed: config.yard_gate=[int(inbound_x.value),int(inbound_y.value)]
		else: config.erase("yard_gate")
		if not shipments.is_empty() or config.has("shipments"): config.shipments=shipments
		draft.receiving=config
	else:
		draft.erase("receiving")
	commit_draft(draft)

func show_error(index: int, message: String):
	select_shipment(index)
	feedback.text=Sound.refused(self,L.f("Shipment %d · %s",[index+1,message]))

