extends PanelContainer
const UiTheme=preload("res://game/ui/ui_theme.gd")

const Catalog=preload("res://game/sim/product_catalog.gd")
const L=preload("res://game/ui/localization.gd")
var game
var module_picker: OptionButton
var quantity_picker: SpinBox
var detail: Label
var simplify_box: CheckBox
var comparison: Label

func setup(owner_game) -> void:
	game=owner_game
	position=Vector2(411,150)
	custom_minimum_size=Vector2(615,230)
	add_theme_stylebox_override("panel",game.box_style(UiTheme.PANEL_DARK,Color("68c8bb")))
	var body=VBoxContainer.new()
	add_child(body)
	var title=Label.new()
	title.name="ProductTitle"
	title.text=L.t("Products")
	title.theme_type_variation="RibbonLabel"
	body.add_child(title)
	detail=Label.new()
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART # #62: a long line in the largest text pushed the window off the screen
	body.add_child(detail)
	module_picker=OptionButton.new()
	body.add_child(module_picker)
	module_picker.item_selected.connect(func(_index): refresh_preview())
	quantity_picker=SpinBox.new()
	quantity_picker.min_value=1
	quantity_picker.max_value=3
	quantity_picker.allow_greater=false
	quantity_picker.allow_lesser=false
	quantity_picker.value_changed.connect(func(_value): refresh_preview())
	body.add_child(quantity_picker)
	simplify_box=CheckBox.new()
	simplify_box.name="SimplifyProduct"
	body.add_child(simplify_box)
	comparison=Label.new()
	comparison.name="SimplifyComparison"
	comparison.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(comparison)
	var save=Button.new()
	save.text="Save configuration for next shift"
	save.pressed.connect(save_plan)
	body.add_child(save)
	var draw=Button.new()
	draw.name="DrawOperations"
	draw.text=L.t("Draw how it is made…")
	draw.tooltip_text=L.t("Opens the operations of the product you sell now, to re-order them or add your own.")
	draw.pressed.connect(func():
		hide()
		game.production_surface.draw_planned_product())
	body.add_child(draw)
	var close=Button.new()
	close.name="ProductBack"
	close.text="Back to floor"
	close.pressed.connect(hide)
	body.add_child(close)
	hide()

func open() -> void:
	var model=game.model
	if not model.is_business():
		game.set_status("Start a campaign business to configure products.")
		return
	var sector: int=model.s.business.sector
	var plan: Dictionary=model.s.business.get("product_plan",{})
	game.running=false
	game.cancel_tool()
	game.help_panel.hide()
	game.report_panel.hide()
	game.business_panel.hide()
	game.inventory_panel.hide()
	game.experiment_panel.hide()
	module_picker.clear()
	for module in Catalog.MODULES.size():
		if Catalog.compatible(sector,module,Catalog.chapter_steps(model.s)):
			module_picker.add_item(Catalog.MODULES[module].name,module)
	var index: int=module_picker.get_item_index(plan.get("module",0)) if plan.get("sector",-1)==sector else 0
	module_picker.select(maxi(0,index))
	quantity_picker.value=plan.get("quantity",1) if plan.get("sector",-1)==sector else 1
	simplify_box.button_pressed=plan.get("sector",-1)==sector and plan.get("simplified",false)
	refresh_preview()
	game.refresh()
	show()

func refresh_preview() -> void:
	quantity_picker.suffix=L.t("unit per order") if quantity_picker.value==1 else L.t("units per order")
	if module_picker.selected<0: return
	var model=game.model
	var sector: int=model.s.business.sector
	var module: int=module_picker.get_selected_id()
	var quantity: int=int(quantity_picker.value)
	var bill: Array=Catalog.bill(sector,module,quantity,2)
	var material_names: Array[String]=[]
	for kind in bill.size():
		if bill[kind]>0:
			material_names.append("%d %s" % [bill[kind],L.t(model.MATERIALS[kind])])
	var operations: Array[String]=[]
	for kind in model.product_route(sector,module,simplify_box.button_pressed):
		operations.append(L.t(model.TYPES[kind]))
	var material_note: String="Complex custom orders use an extra base material per unit." if model.s.business.contract=="Custom" else "Repeat orders share one setup until the design changes."
	detail.text=L.f("%s product configuration\n%s\nBill per order: %s\n%s",[
		L.t(model.SECTORS[sector])," → ".join(operations)," + ".join(material_names),L.t(material_note)])
	if Catalog.MODULES[module].has("components"):
		detail.text+=L.t("\nBuild the frame and controls separately, then join them before inspection.")
	refresh_comparison(module,quantity)

func refresh_comparison(module: int, quantity: int) -> void:
	var preview: Dictionary=Catalog.simplification_preview(game.model,module,quantity)
	simplify_box.visible=not preview.is_empty()
	comparison.visible=simplify_box.visible
	if preview.is_empty():
		simplify_box.set_pressed_no_signal(false)
		comparison.text=""
		return
	var option: Dictionary=Catalog.SIMPLIFICATIONS[module]
	simplify_box.text=L.f("Simplify: %s · engineering %s once · price %s less per unit",[L.t(option.name),L.money(option.cost),L.money(option.penalty)])
	var lines: Array[String]=[L.f("Per repeat order · load on %s, %d orders a shift",[L.t(preview.stage),Catalog.ORDERS_PER_SHIFT])]
	for row in [["Current design","current"],["Simplified","simplified"],["Current + one more machine","machine"]]:
		var values: Dictionary=preview[row[1]]
		lines.append(L.f("%s: %d min · load %d%% · contribution %s · cash now %s · %d-shift cost %s",[L.t(row[0]),values.minutes,values.load,
			L.money(values.contribution),L.money(values.cash_now),Catalog.HORIZON,L.money(values.horizon_cost)]))
	lines.append(L.t("Saving applies to orders released from the next shift. Released orders keep their revision."))
	comparison.text="\n".join(lines)

func save_plan() -> void:
	game.set_status(game.model.set_product_plan(module_picker.get_selected_id(),int(quantity_picker.value),simplify_box.button_pressed))
	hide()
	game.refresh()

