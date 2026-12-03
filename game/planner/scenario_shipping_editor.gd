extends "res://game/planner/scenario_editor_dialog.gd"
const L=preload("res://game/ui/localization.gd")

const Shipping=preload("res://game/sim/shipping.gd")
const Timeline=preload("res://game/sim/scenario_timeline.gd")

const DEFAULT_CONFIG={"staging_slots":6,"carrier_slots":4,"first_pickup":45,"pickup_interval":30}
const MAX_CANCELLATIONS=16
const DEFAULT_PROFILES=[
	{"format":"Carton","max_kg":30,"max_cm":90,"minutes":5},
	{"format":"Pallet","max_kg":600,"max_cm":150,"minutes":10},
	{"format":"Crate","max_kg":320,"max_cm":240,"minutes":14}
]

var draft: Dictionary
var orders: Array[Dictionary]=[]
var order_picker: OptionButton
var order_enabled: CheckBox
var format_picker: OptionButton
var package_fields: Dictionary={}
var profile_fields: Array[Dictionary]=[]
var capacity_fields: Dictionary={}
var carrier_fields: Dictionary={}
var carrier_enabled: CheckBox
var cart_fields: Dictionary={}
var cart_enabled: CheckBox
var fleet_enabled: CheckBox
var fleet_fields: Array[Dictionary]=[]
var cart_deadhead: CheckBox
var cart_corners: CheckBox
var handling_type: OptionButton
var yard_enabled: CheckBox
var yard_fields: Dictionary={}
var yard_corners: CheckBox
var enabled: CheckBox
var tabs: TabContainer
var package_status: Label
var cancelled_pickups: Array
var pickup_picker: OptionButton
var cancelled_list: ItemList
var add_cancellation: Button
var remove_cancellation: Button
var pickup_status: Label

static func open(host, scenario: Dictionary, button: Control) -> void:
	var order_rows=collect_orders(scenario)
	if order_rows.has("error"):
		host.feedback.text=order_rows.error
		return
	var existing=scenario.get("shipping")
	if scenario.has("shipping") and not Shipping.valid_config(existing,Scenario.Model.SHIFT_LENGTH):
		host.feedback.text="Correct the shipping settings in the scenario JSON before opening this editor."
		return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,scenario,button)
	dialog.popup_centered(Vector2i(540,400))
	dialog.enabled.grab_focus()

static func collect_orders(scenario: Dictionary) -> Dictionary:
	var opening=scenario.get("orders")
	var timeline=scenario.get("timeline",[])
	if not opening is Array or opening.is_empty() or not timeline is Array:
		return {"error":"Provide a valid order list and event timeline before editing shipping."}
	var result: Array[Dictionary]=[]
	for index in opening.size():
		var order=opening[index]
		if not order is Dictionary or not Scenario.valid_name(order.get("name")):
			return {"error":"Each opening order needs a name before editing shipping."}
		result.append({"order":order,"label":"%d · %s" % [index+1,order.name]})
	for event in timeline:
		if not event is Dictionary:
			return {"error":"Provide valid timeline events before editing shipping."}
		if event.get("kind")==Timeline.RUSH_ORDER:
			var order=event.get("order")
			if not order is Dictionary or not Scenario.valid_name(order.get("name")):
				return {"error":"Each rush order needs a name before editing shipping."}
			result.append({"order":order,"label":"Rush %sm · %s" % [str(event.get("minute","?")),order.name]})
	return {"orders":result}

static func suggested_package(config: Dictionary) -> Dictionary:
	if not Shipping.valid_config(config,Scenario.Model.SHIFT_LENGTH): return {}
	for profile in config.stations:
		var package={"format":profile.format,"kg":mini(5,int(profile.max_kg)),"cm":mini(30,int(profile.max_cm)),"slots":1}
		if config.has("carrier"):
			package.kg=mini(package.kg,int(config.carrier.payload_kg))
			package.kg=mini(package.kg,int(config.carrier.get("lift_capacity_kg",10000)))
			package.cm=mini(package.cm,int(config.carrier.deck_length_cm))
			package.width_cm=mini(20,mini(int(profile.max_cm),int(config.carrier.door_width_cm)))
			package.height_cm=mini(20,mini(int(profile.max_cm),int(config.carrier.door_height_cm)))
		if config.has("outbound_cart"): package.kg=mini(package.kg,int(config.outbound_cart.capacity_kg))
		if Shipping.fits(config,package): return package
	return {}

func setup(host, scenario: Dictionary, button: Control) -> void:
	editor=host
	opener=button
	draft=scenario.duplicate(true)
	orders=collect_orders(draft).orders
	cancelled_pickups=draft.get("shipping",{}).get("cancelled_pickups",[]).map(func(minute): return int(minute))
	title="Shipping setup"
	ok_button_text="Apply shipping"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	enabled=CheckBox.new()
	enabled.name="EnableShipping"
	enabled.text="Use packing, staging and scheduled carrier pickups"
	enabled.button_pressed=draft.has("shipping")
	body.add_child(enabled)
	tabs=TabContainer.new()
	tabs.custom_minimum_size=Vector2(475,275)
	body.add_child(tabs)
	build_capacity(tabs)
	build_packages(tabs)
	build_pickups(tabs)
	feedback=hint(body,"")
	feedback.name="ShippingFeedback"
	feedback.custom_minimum_size.x=475
	feedback.size.x=475
	enabled.toggled.connect(refresh_enabled)
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	load_order(0)
	refresh_pickups()
	refresh_enabled(enabled.button_pressed)

func page(parent: TabContainer, page_name: String) -> VBoxContainer:
	var scroll=ScrollContainer.new()
	scroll.name=page_name
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	return body

func build_capacity(parent: TabContainer) -> void:
	var body=page(parent,"Capacity")
	var config: Dictionary=draft.get("shipping",DEFAULT_CONFIG)
	var fields=GridContainer.new()
	fields.columns=2
	body.add_child(fields)
	number_field(fields,capacity_fields,"staging_slots","Outbound staging (slots)",1,64,config.staging_slots)
	number_field(fields,capacity_fields,"carrier_slots","Slots per pickup",1,64,config.carrier_slots)
	number_field(fields,capacity_fields,"first_pickup","First pickup (shift minute)",1,Scenario.Model.SHIFT_LENGTH,config.first_pickup)
	number_field(fields,capacity_fields,"pickup_interval","Pickup interval (minutes)",1,Scenario.Model.SHIFT_LENGTH,config.pickup_interval)
	hint(body,"Packing profiles define the maximum load and packing time for each format.")
	var table=GridContainer.new()
	table.columns=4
	body.add_child(table)
	for caption in ["Format","Max kg","Max cm","Minutes"]: hint(table,caption)
	var profiles: Array=config.get("stations",[])
	for defaults in DEFAULT_PROFILES:
		var existing: Dictionary={}
		for profile in profiles:
			if profile.format==defaults.format:
				existing=profile
				break
		var values: Dictionary=existing if not existing.is_empty() else defaults
		var active=CheckBox.new()
		active.text=defaults.format
		active.button_pressed=(defaults.format=="Carton" and not draft.has("shipping")) or not existing.is_empty()
		table.add_child(active)
		var weight=number(table,"MaxKg"+defaults.format,1,10000,values.max_kg)
		var length=number(table,"MaxCm"+defaults.format,1,2000,values.max_cm)
		var time=number(table,"Minutes"+defaults.format,1,Scenario.Model.SHIFT_LENGTH,values.minutes)
		var entry={"format":defaults.format,"active":active,"weight":weight,"length":length,"time":time,"existing":existing}
		profile_fields.append(entry)
		active.toggled.connect(func(_is_on): refresh_profiles())
		for field in [weight,length,time]: field.value_changed.connect(func(_value): refresh_package_status())
	for field in capacity_fields.values(): field.value_changed.connect(func(_value): refresh_package_status())
	for key in ["first_pickup","pickup_interval"]:
		capacity_fields[key].value_changed.connect(func(_value): refresh_pickups())
	carrier_enabled=CheckBox.new()
	carrier_enabled.text="Check vehicle payload and opening"
	carrier_enabled.button_pressed=config.has("carrier")
	carrier_enabled.toggled.connect(refresh_carrier_fields)
	body.add_child(carrier_enabled)
	var dimensions=GridContainer.new()
	dimensions.columns=2
	body.add_child(dimensions)
	var carrier: Dictionary=config.get("carrier",{})
	number_field(dimensions,carrier_fields,"payload_kg","Payload (kg)",1,640000,carrier.get("payload_kg",500))
	number_field(dimensions,carrier_fields,"deck_length_cm","Deck length (cm)",1,2000,carrier.get("deck_length_cm",240))
	number_field(dimensions,carrier_fields,"door_width_cm","Door width (cm)",1,2000,carrier.get("door_width_cm",110))
	number_field(dimensions,carrier_fields,"door_height_cm","Door height (cm)",1,2000,carrier.get("door_height_cm",130))
	number_field(dimensions,carrier_fields,"dock_window","Dock window (min, 0 for instant)",0,220,carrier.get("dock_window",0))
	number_field(dimensions,carrier_fields,"load_minutes_per_slot","Loading per slot (min)",0,30,carrier.get("load_minutes_per_slot",0))
	number_field(dimensions,carrier_fields,"lift_capacity_kg","Dock lift capacity (kg)",1,10000,carrier.get("lift_capacity_kg",10000))
	number_field(dimensions,carrier_fields,"heavy_load_kg","Heavy setup threshold (kg)",1,10000,carrier.get("heavy_load_kg",10000))
	number_field(dimensions,carrier_fields,"heavy_setup_minutes","Heavy setup (min)",0,30,carrier.get("heavy_setup_minutes",0))
	number_field(dimensions,carrier_fields,"dock_skill","Dock qualification (-1 contract, 0 cut, 1 assembly, 2 inspection)",-1,2,carrier.get("dock_skill",-1))
	hint(body,"Loads occupy deck length end to end. Width and height are checked at the opening.")
	hint(body,"Set both loading times above zero to use the contracted dock crew. The truck leaves at its scheduled minute.")
	for field in carrier_fields.values(): field.value_changed.connect(func(_value): refresh_package_status())
	refresh_carrier_fields(carrier_enabled.button_pressed)
	cart_enabled=CheckBox.new()
	cart_enabled.text="Move loads using outbound handling equipment"
	cart_enabled.button_pressed=config.has("outbound_cart")
	cart_enabled.toggled.connect(refresh_cart_fields)
	body.add_child(cart_enabled)
	var cart_controls=GridContainer.new()
	cart_controls.columns=2
	body.add_child(cart_controls)
	var cart: Dictionary=config.get("outbound_cart",{})
	handling_type=OptionButton.new()
	for kind in Shipping.HANDLING_TYPES: handling_type.add_item(kind)
	handling_type.select(Shipping.HANDLING_TYPES.find(cart.get("kind","Hand cart")))
	handling_type.item_selected.connect(func(_index): refresh_package_status())
	body.add_child(handling_type)
	cart_deadhead=CheckBox.new()
	cart_deadhead.text="Cart travels empty to each pickup"
	cart_deadhead.button_pressed=cart.get("track_deadhead",false)
	body.add_child(cart_deadhead)
	cart_corners=CheckBox.new()
	cart_corners.text="Require clear inside corners (tracked movement)"
	cart_corners.button_pressed=cart.get("check_corners",false)
	body.add_child(cart_corners)
	cart_deadhead.toggled.connect(func(_is_on): refresh_cart_fields(cart_enabled.button_pressed))
	number_field(cart_controls,cart_fields,"capacity_kg","Cart capacity (kg)",1,160000,cart.get("capacity_kg",200))
	number_field(cart_controls,cart_fields,"width_cm","Cart width (cm)",1,500,cart.get("width_cm",100))
	number_field(cart_controls,cart_fields,"minutes_per_tile","Cart minutes per tile",1,10,cart.get("minutes_per_tile",1))
	number_field(cart_controls,cart_fields,"turn_clearance_cm","Route clearance (cm)",0,500,cart.get("turn_clearance_cm",0))
	number_field(cart_controls,cart_fields,"operator_skill","Operator qualification (-1 contract, 0 cut, 1 assembly, 2 inspection)",-1,2,cart.get("operator_skill",-1))
	for field in cart_fields.values(): field.value_changed.connect(func(_value): refresh_package_status())
	refresh_cart_fields(cart_enabled.button_pressed)
	fleet_enabled=CheckBox.new()
	fleet_enabled.text="Use a hand cart and forklift fleet"
	fleet_enabled.button_pressed=config.has("outbound_fleet")
	body.add_child(fleet_enabled)
	var fleet_defaults: Array=[{"kind":"Hand cart","capacity_kg":60,"width_cm":70,"minutes_per_tile":1},
		{"kind":"Forklift","capacity_kg":300,"width_cm":110,"minutes_per_tile":1,"turn_clearance_cm":145}]
	for defaults in config.get("outbound_fleet",fleet_defaults):
		var row=GridContainer.new()
		row.columns=2
		body.add_child(row)
		hint(row,defaults.get("kind","Hand cart"))
		hint(row,"Tracked outbound unit")
		var controls: Dictionary={}
		number_field(row,controls,"capacity_kg","Capacity (kg)",1,160000,defaults.capacity_kg)
		number_field(row,controls,"width_cm","Width (cm)",1,500,defaults.width_cm)
		number_field(row,controls,"minutes_per_tile","Minutes per tile",1,10,defaults.minutes_per_tile)
		number_field(row,controls,"turn_clearance_cm","Route clearance (cm)",0,500,defaults.get("turn_clearance_cm",0))
		number_field(row,controls,"operator_skill","Operator qualification (-1 contract, 0 cut, 1 assembly, 2 inspection)",-1,2,defaults.get("operator_skill",-1))
		for control in controls.values(): control.value_changed.connect(func(_value): refresh_package_status())
		fleet_fields.append({"profile":defaults,"controls":controls})
	fleet_enabled.toggled.connect(refresh_fleet_fields)
	refresh_fleet_fields(fleet_enabled.button_pressed)
	yard_enabled=CheckBox.new()
	yard_enabled.text="Route carrier through a yard gate"
	yard_enabled.button_pressed=config.has("yard_gate")
	body.add_child(yard_enabled)
	var yard_controls=GridContainer.new()
	yard_controls.columns=2
	body.add_child(yard_controls)
	var yard: Array=config.get("yard_gate",[0,0])
	var site: Dictionary=draft.get("site",{})
	number_field(yard_controls,yard_fields,"x","Gate column (zero-based)",0,int(site.get("width",Scenario.Model.W))-1,yard[0])
	number_field(yard_controls,yard_fields,"y","Gate row (zero-based)",0,int(site.get("height",Scenario.Model.H))-1,yard[1])
	yard_corners=CheckBox.new()
	yard_corners.text="Require clear inside corners for carrier turns"
	yard_corners.button_pressed=config.get("yard_check_corners",false)
	body.add_child(yard_corners)
	yard_enabled.toggled.connect(refresh_yard_fields)
	refresh_yard_fields(yard_enabled.button_pressed)

func refresh_yard_fields(is_on: bool) -> void:
	for field in yard_fields.values(): field.editable=is_on
	yard_corners.disabled=not is_on

func refresh_cart_fields(is_on: bool) -> void:
	for field in cart_fields.values(): field.editable=is_on
	cart_fields.operator_skill.editable=is_on and cart_deadhead.button_pressed
	cart_deadhead.disabled=not is_on
	cart_corners.disabled=not is_on or not cart_deadhead.button_pressed
	handling_type.disabled=not is_on
	refresh_package_status()

func refresh_fleet_fields(is_on: bool) -> void:
	if is_on: cart_enabled.set_pressed_no_signal(false)
	cart_enabled.disabled=is_on
	refresh_cart_fields(cart_enabled.button_pressed)
	for row in fleet_fields:
		for control in row.controls.values(): control.editable=is_on
	refresh_package_status()

func refresh_carrier_fields(is_on: bool) -> void:
	for field in carrier_fields.values(): field.editable=is_on
	refresh_package_status()

func build_packages(parent: TabContainer) -> void:
	var body=page(parent,"Order packages")
	hint(body,"Enter dimensions and weight for each identical package. Multi-package orders send one package per pickup and complete after the final delivery.")
	order_picker=OptionButton.new()
	order_picker.name="ShippingOrder"
	order_picker.fit_to_longest_item=false
	order_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(order_picker)
	order_picker.item_selected.connect(load_order)
	for row in orders:
		order_picker.add_item(row.label)
		order_picker.set_item_tooltip(order_picker.item_count-1,row.label)
	order_enabled=CheckBox.new()
	order_enabled.name="AssignPackage"
	order_enabled.text="Assign a package to this order"
	order_enabled.toggled.connect(toggle_package)
	body.add_child(order_enabled)
	var fields=GridContainer.new()
	fields.columns=2
	body.add_child(fields)
	hint(fields,"Package format")
	format_picker=OptionButton.new()
	format_picker.name="PackageFormat"
	for value in Shipping.FORMATS: format_picker.add_item(value)
	format_picker.item_selected.connect(func(_index): keep_package())
	fields.add_child(format_picker)
	number_field(fields,package_fields,"kg","Packed weight (kg)",1,10000,5)
	number_field(fields,package_fields,"cm","Length (cm)",1,2000,30)
	number_field(fields,package_fields,"width_cm","Width (cm, 0 if unknown)",0,2000,0)
	number_field(fields,package_fields,"height_cm","Height (cm, 0 if unknown)",0,2000,0)
	number_field(fields,package_fields,"slots","Staging and carrier slots",1,64,1)
	number_field(fields,package_fields,"count","Identical packages",1,16,1)
	for field in package_fields.values(): field.value_changed.connect(func(_value): keep_package())
	var fill=Button.new()
	fill.name="SuggestPackages"
	fill.text="Assign suggested packages to unassigned orders"
	fill.pressed.connect(fill_missing)
	body.add_child(fill)
	package_status=hint(body,"")
	package_status.name="PackageStatus"

func build_pickups(parent: TabContainer) -> void:
	var body=page(parent,"Pickup exceptions")
	hint(body,"Cancel a scheduled pickup to test how staged freight and customer delivery respond.")
	var actions=HBoxContainer.new()
	body.add_child(actions)
	pickup_picker=OptionButton.new()
	pickup_picker.name="PickupMinute"
	pickup_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(pickup_picker)
	add_cancellation=Button.new()
	add_cancellation.name="CancelPickup"
	add_cancellation.text="Cancel this pickup"
	add_cancellation.pressed.connect(func():
		if pickup_picker.selected<0: return
		cancelled_pickups.append(pickup_picker.get_selected_id())
		refresh_pickups()
	)
	actions.add_child(add_cancellation)
	cancelled_list=ItemList.new()
	cancelled_list.name="CancelledPickups"
	cancelled_list.custom_minimum_size.y=95
	cancelled_list.item_selected.connect(func(_index): remove_cancellation.disabled=false)
	body.add_child(cancelled_list)
	remove_cancellation=Button.new()
	remove_cancellation.name="RestorePickup"
	remove_cancellation.text="Restore selected pickup"
	remove_cancellation.pressed.connect(func():
		var selected=cancelled_list.get_selected_items()
		if selected.is_empty(): return
		cancelled_pickups.erase(cancelled_list.get_item_metadata(selected[0]))
		refresh_pickups()
	)
	body.add_child(remove_cancellation)
	pickup_status=hint(body,"")

func hint(parent: Control, caption: String) -> Label:
	var label=Label.new()
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.text=caption
	parent.add_child(label)
	return label

func number(parent: Control, field_name: String, low: int, high: int, initial) -> SpinBox:
	var control=SpinBox.new()
	control.name=field_name
	control.min_value=low
	control.max_value=high
	control.value=initial
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(control)
	return control

func number_field(parent: Control, fields: Dictionary, key: String, caption: String, low: int, high: int, initial) -> void:
	hint(parent,caption)
	fields[key]=number(parent,key,low,high,initial)

func config_from_form() -> Dictionary:
	var config: Dictionary=draft.get("shipping",{}).duplicate(true)
	for key in capacity_fields: config[key]=int(capacity_fields[key].value)
	if carrier_enabled.button_pressed:
		config.carrier={}
		for key in carrier_fields: config.carrier[key]=int(carrier_fields[key].value)
	else: config.erase("carrier")
	if cart_enabled.button_pressed:
		config.outbound_cart={}
		for key in cart_fields: config.outbound_cart[key]=int(cart_fields[key].value)
		config.outbound_cart.track_deadhead=cart_deadhead.button_pressed
		if not cart_deadhead.button_pressed: config.outbound_cart.operator_skill=-1
		config.outbound_cart.check_corners=cart_deadhead.button_pressed and cart_corners.button_pressed
		config.outbound_cart.kind=Shipping.HANDLING_TYPES[handling_type.selected]
	else: config.erase("outbound_cart")
	if fleet_enabled.button_pressed:
		config.outbound_fleet=[]
		for row in fleet_fields:
			var unit: Dictionary=row.profile.duplicate()
			unit.track_deadhead=true
			for key in row.controls: unit[key]=int(row.controls[key].value)
			config.outbound_fleet.append(unit)
	else: config.erase("outbound_fleet")
	if yard_enabled.button_pressed:
		config.yard_gate=[int(yard_fields.x.value),int(yard_fields.y.value)]
		config.yard_check_corners=yard_corners.button_pressed
	else:
		config.erase("yard_gate")
		config.erase("yard_check_corners")
	config.stations=[]
	for row in profile_fields:
		if not row.active.button_pressed: continue
		var profile: Dictionary=row.existing.duplicate(true)
		profile.merge({"format":row.format,"max_kg":int(row.weight.value),"max_cm":int(row.length.value),"minutes":int(row.time.value)},true)
		config.stations.append(profile)
	if not cancelled_pickups.is_empty() or config.has("cancelled_pickups"):
		config.cancelled_pickups=cancelled_pickups.duplicate()
	return config

func refresh_enabled(is_on: bool) -> void:
	tabs.visible=is_on
	if is_on:
		feedback.text=""
	else:
		feedback.text="Dispatch uses the standard flow. Applying clears this scenario’s packing settings and package assignments."
	refresh_profiles()

func refresh_profiles() -> void:
	for row in profile_fields:
		var active: bool=row.active.button_pressed
		for field in [row.weight,row.length,row.time]: field.editable=active
	refresh_package_status()

func load_order(index: int) -> void:
	var current=orders[index].order.get("package")
	var assigned: bool=Shipping.valid_load(current)
	if not assigned: current=suggested_package(packing_config())
	if current.is_empty(): current={"format":"Carton","kg":5,"cm":30,"slots":1}
	order_enabled.set_pressed_no_signal(assigned)
	format_picker.select(Shipping.FORMATS.find(current.format))
	for key in package_fields: package_fields[key].set_value_no_signal(current.get(key,1 if key=="count" else 0))
	refresh_package_status()

func toggle_package(assigned: bool) -> void:
	if assigned: keep_package()
	else:
		orders[order_picker.selected].order.erase("package")
		refresh_package_status()

func keep_package() -> void:
	if not order_enabled.button_pressed: return
	var order: Dictionary=orders[order_picker.selected].order
	var current=order.get("package",{})
	var updated: Dictionary=current.duplicate(true) if current is Dictionary else {}
	updated.format=Shipping.FORMATS[format_picker.selected]
	for key in package_fields:
		var value: int=int(package_fields[key].value)
		if value==0: updated.erase(key)
		else: updated[key]=value
	order.package=updated
	refresh_package_status()

func fill_missing() -> void:
	var package=suggested_package(packing_config())
	if package.is_empty():
		package_status.text="Enable a packing profile before assigning packages."
		return
	for row in orders:
		if not row.order.has("package"): row.order.package=package.duplicate()
	load_order(order_picker.selected)

func refresh_package_status() -> void:
	if not is_instance_valid(package_status): return
	var config=packing_config()
	for field in package_fields.values(): field.editable=order_enabled.button_pressed
	format_picker.disabled=not order_enabled.button_pressed
	if not Shipping.valid_config(config,Scenario.Model.SHIFT_LENGTH):
		package_status.text="Enable at least one packing profile in Capacity."
		return
	var incompatible: int=0
	for row in orders:
		var load_spec=row.order.get("package")
		if not Shipping.valid_load(load_spec) or not Shipping.fits(config,load_spec): incompatible+=1
	var selected=orders[order_picker.selected].order.get("package")
	var detail="Selected order has no package."
	if Shipping.valid_load(selected):
		detail="Selected package fits." if Shipping.fits(config,selected) else Shipping.fit_issue(config,selected)
	package_status.text=L.f("%s %d of %d orders need attention.",[detail,incompatible,orders.size()])

func packing_config() -> Dictionary:
	var config=config_from_form()
	config.erase("cancelled_pickups")
	return config

func scheduled_pickups() -> Array:
	return range(int(capacity_fields.first_pickup.value),Scenario.Model.SHIFT_LENGTH+1,int(capacity_fields.pickup_interval.value))

func refresh_pickups() -> void:
	if not is_instance_valid(pickup_status): return
	var scheduled=scheduled_pickups()
	pickup_picker.clear()
	for minute in scheduled:
		if minute not in cancelled_pickups: pickup_picker.add_item(L.f("Minute %d",minute),minute)
	if pickup_picker.item_count>0: pickup_picker.select(0)
	add_cancellation.disabled=pickup_picker.item_count==0 or cancelled_pickups.size()>=MAX_CANCELLATIONS
	pickup_picker.disabled=add_cancellation.disabled
	cancelled_pickups.sort()
	cancelled_list.clear()
	var conflicts: int=0
	for minute in cancelled_pickups:
		var exists: bool=minute in scheduled
		if not exists: conflicts+=1
		cancelled_list.add_item(L.f("Minute %d · %s",[minute,"cancelled" if exists else "outside current pickup schedule"]))
		cancelled_list.set_item_metadata(cancelled_list.item_count-1,minute)
	remove_cancellation.disabled=true
	pickup_status.text=L.f("%d of %d cancellations used.",[cancelled_pickups.size(),MAX_CANCELLATIONS])
	if conflicts>0: pickup_status.text="Restore cancellations outside the current pickup schedule before applying."

func apply() -> void:
	var candidate=draft.duplicate(true)
	if enabled.button_pressed:
		var scheduled=scheduled_pickups()
		if cancelled_pickups.any(func(minute): return minute not in scheduled):
			tabs.current_tab=2
			feedback.text="Restore cancellations outside the current pickup schedule before applying."
			return
		candidate.shipping=config_from_form()
	else:
		candidate.erase("shipping")
		for row in collect_orders(candidate).orders: row.order.erase("package")
	var result=Scenario.parse(JSON.stringify(candidate))
	if result.has("error"):
		feedback.text=result.error
		return
	editor.write_draft(candidate)
	close()

