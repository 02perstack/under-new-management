extends "res://game/planner/scenario_parts_editor.gd"
## #207: the products of a scenario. A product is set up with the same fields as an opening order, for one piece;
## orders made here follow the product when it changes.

const CustomProduct=preload("res://game/sim/custom_product.gd")

var tabs: TabContainer
var order_row: HBoxContainer
var quantity: SpinBox
var order_due: SpinBox

static func open(host, scenario: Dictionary, button: Control) -> void:
	var problem: String=Scenario.products_error(scenario.get("products",[]),scenario.get("orders"))
	if not problem.is_empty():
		host.feedback.text=Sound.refused(host,problem)
		return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,scenario,button)
	dialog.popup_centered(Vector2i(600,560))
	dialog.name_input.grab_focus()

func setup(host, scenario: Dictionary, button: Control) -> void:
	editor=host
	opener=button
	draft=scenario.duplicate(true)
	CustomProduct.keep_links(draft)
	orders=draft.get("products",[])
	if orders.is_empty(): orders.append(blank())
	title="Products"
	ok_button_text="Apply products"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	var selection=GridContainer.new()
	selection.columns=4
	body.add_child(selection)
	caption(selection,"Product")
	order_picker=choice(selection,"ProductPicker","Product")
	order_picker.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	order_picker.item_selected.connect(switch_order)
	add_order_button=action(selection,"AddProduct","New product",add_product)
	remove_order_button=action(selection,"RemoveProduct","Remove product",remove_product)
	tabs=TabContainer.new()
	tabs.custom_minimum_size=Vector2(520,265)
	tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(tabs)
	build_details(page(tabs,"What one needs"))
	build_operations(page(tabs,"Operation sequence"))
	name_input.max_length=CustomProduct.MAX_NAME
	name_input.accessibility_name="Product name"
	units_label.text="Material units for one"
	units.get_line_edit().accessibility_name="Material units for one"
	price_label.text=L.show("Price for one ($)")
	price.get_line_edit().accessibility_name="Price for one in dollars"
	for control in [due,due_label,custom_route,timed_route]: control.hide()
	order_row=HBoxContainer.new()
	body.add_child(order_row)
	caption(order_row,"Order")
	quantity=number(order_row,"ProductQuantity","How many the customer orders",1,100)
	caption(order_row,"Due minute")
	order_due=number(order_row,"ProductDue","Due minute",1,int(due.max_value))
	order_due.value=150
	action(order_row,"OrderProduct","Add an order for it",order_product)
	feedback=caption(body,"")
	feedback.name="ProductFeedback"
	feedback.custom_minimum_size.x=520
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	refresh_pickers()
	load_current()

func blank() -> Dictionary:
	var number_used: int=1
	while not CustomProduct.find(orders,"product-%d" % number_used).is_empty(): number_used+=1
	return {"id":"product-%d" % number_used,"name":L.t("New product"),"material":0,"units":1,"price":400,"route":DEFAULT_ROUTE.duplicate(),
		"operation_minutes":DEFAULT_ROUTE.map(func(kind): return Scenario.Model.DURATIONS[kind])}

func made() -> Array:
	return draft.orders.filter(func(order): return order.get("product",{}).get("id")==current_record().id)

func refresh_pickers() -> void:
	order_picker.clear()
	for index in orders.size(): order_picker.add_item("%d · %s" % [index+1,orders[index].name])
	if not orders.is_empty(): order_picker.select(order_index)
	add_order_button.disabled=orders.size()>=CustomProduct.MAX_PRODUCTS
	remove_order_button.disabled=orders.is_empty()
	tabs.visible=not orders.is_empty()
	order_row.visible=tabs.visible

func load_current() -> void:
	if orders.is_empty(): return
	super()
	for control in [due,due_label]: control.hide()
	show_made()

func show_made() -> void:
	detail_note.text=L.f("Opening orders for this product: %d. They follow it when you change it.",[made().size()])

func write_current() -> void:
	if orders.is_empty(): return
	super()
	current_record().erase("due")

func add_product() -> void:
	write_current()
	orders.append(blank())
	order_index=orders.size()-1
	refresh_pickers()
	load_current()
	name_input.grab_focus()
	name_input.select_all()
	feedback.text=""

func remove_product() -> void:
	for order in made(): order.erase("product")
	orders.remove_at(order_index)
	order_index=clampi(order_index,0,maxi(0,orders.size()-1))
	refresh_pickers()
	load_current()
	feedback.text="Product removed. Its orders stay as ordinary orders. Cancel to discard this change."

func order_product() -> void:
	write_current()
	refresh_pickers()
	var product: Dictionary=current_record()
	var most: int=CustomProduct.most(product)
	if draft.orders.size()>=MAX_ORDERS:
		feedback.text=Sound.refused(self,"This scenario already has the maximum number of orders.")
		return
	if int(quantity.value)>most:
		feedback.text=Sound.refused(self,L.f("One order holds at most %d of this product.",[most]))
		return
	var order: Dictionary={"product":{"id":product.id,"quantity":int(quantity.value)},"due":int(order_due.value)}
	if draft.get("shipping") is Dictionary:
		var package=ShippingEditor.suggested_package(draft.shipping)
		if not package.is_empty(): order.package=package
	CustomProduct.fill(order,product)
	draft.orders.append(order)
	show_made()
	feedback.text=L.f("Added: %s, due minute %d. The scenario now has %d opening orders.",[order.name,order.due,draft.orders.size()])

func apply() -> void:
	write_current()
	var changed: Dictionary=draft.duplicate(true)  # a refused change must not reach the orders kept in this dialog
	if orders.is_empty(): changed.erase("products")
	else: changed.products=orders
	for order in changed.orders:
		if order.has("product"): CustomProduct.fill(order,CustomProduct.find(orders,order.product.id))
	commit_draft(changed)
