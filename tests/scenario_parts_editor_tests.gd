extends SceneTree

const Editor=preload("res://game/planner/site_editor.gd")
const OrdersEditor=preload("res://game/planner/scenario_parts_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

var editor: VBoxContainer
var source: TextEdit
var opener: Button

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not await verify():
		quit(1)
		return
	print("PASS: Opening orders and components, operation sequence, fit warnings, cancel, package preservation and scenario execution.")
	quit()

func verify() -> bool:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	var setup: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	opener=setup.find_child("OpeningOrdersSetup",true,false)
	editor=opener.get_parent().get_parent()
	source=editor.source
	var imported: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/parts-at-the-bench.json"))
	imported.orders[0].customer_reference="WI-28"
	imported.orders[0].components[0].supplier_part="A12"
	source.text=JSON.stringify(imported)
	editor.draw_grid()
	var before=source.text
	var dialog=open_orders()
	await process_frame
	if DisplayServer.get_name()!="headless":
		assert(dialog.size.x<root.get_visible_rect().size.x and dialog.size.y<root.get_visible_rect().size.y,str(dialog.size))
		assert(dialog.get_ok_button().is_visible_in_tree() and dialog.get_cancel_button().is_visible_in_tree())
	assert(dialog.get_viewport().gui_get_focus_owner()==dialog.order_picker)
	assert(dialog.order_picker.item_count==2 and dialog.component_picker.item_count==3)
	dialog.component_picker.select(1)
	dialog.component_picker.item_selected.emit(1)
	assert(dialog.name_input.text=="Long enclosure" and not dialog.due.visible)
	dialog.name_input.text="Heavy enclosure"
	dialog.dimension.value=1200
	assert(dialog.fit_note.text.contains("No machine fits") and dialog.fit_note.text.contains("Cutting"))
	dialog.dimension.value=147
	assert(dialog.fit_note.text.contains("A machine can fit"))
	dialog.steps.select(0)
	dialog.find_child("AddAssembly",true,false).pressed.emit()
	assert(dialog.route==[0,1,2])
	dialog.find_child("MoveStepUp",true,false).pressed.emit()
	assert(dialog.route==[1,0,2])
	dialog.find_child("RemoveStep",true,false).pressed.emit()
	assert(dialog.route==[0,2])
	dialog.find_child("AddCutting",true,false).pressed.emit()
	assert(dialog.route==[0,0,2])
	dialog.component_picker.select(2)
	dialog.component_picker.item_selected.emit(2)
	dialog.name_input.text=""
	dialog.confirmed.emit()
	assert(source.text==before and dialog.feedback.text.contains("Component for Drive cabinet"))
	dialog.name_input.text="Control harness"
	dialog.add_component_button.pressed.emit()
	dialog.name_input.text="Inspection sample"
	dialog.custom_route.button_pressed=true
	dialog.steps.select(0)
	dialog.find_child("RemoveStep",true,false).pressed.emit()
	dialog.steps.select(0)
	dialog.find_child("RemoveStep",true,false).pressed.emit()
	assert(dialog.route==[2])
	dialog.setup_level.select(2)
	dialog.setup_level.item_selected.emit(2)
	assert(dialog.fit_note.text.contains("needs an Assembly"))
	dialog.confirmed.emit()
	assert(source.text==before and dialog.feedback.text.contains("needs Assembly"))
	dialog.setup_level.select(0)
	dialog.confirmed.emit()
	var saved: Dictionary=JSON.parse_string(source.text)
	assert(saved.orders[0].components[0].name=="Heavy enclosure")
	assert(saved.orders[0].components[0].supplier_part=="A12")
	assert(saved.orders[0].components[0].route==[0.0,0.0,2.0])
	assert(saved.orders[0].components[0].workpiece.cm==147)
	assert(saved.orders[0].components[2].route==[2.0] and not saved.orders[0].components[2].has("package"))
	assert(saved.orders[0].package==imported.orders[0].package and saved.orders[0].customer_reference=="WI-28")
	assert(saved.orders[1]==imported.orders[1] and saved.shipping==imported.shipping and saved.safety_incidents==imported.safety_incidents)
	var parsed=Scenario.parse(source.text)
	assert(parsed.has("model"),str(parsed))
	assert(parsed.model.s.jobs[0].components.size()==3)
	await process_frame
	assert(setup.gui_get_focus_owner()==opener)

	before=source.text
	dialog=open_orders()
	dialog.add_order_button.pressed.emit()
	assert(dialog.order_picker.item_count==3 and dialog.component_index==-1)
	dialog.name_input.text="Dispatch frame"
	dialog.material.select(2)
	dialog.units.value=3
	dialog.due.value=195
	dialog.price.value=1550
	dialog.size_enabled.button_pressed=true
	dialog.weight.value=25
	dialog.dimension.value=100
	dialog.confirmed.emit()
	saved=JSON.parse_string(source.text)
	assert(saved.orders.size()==3 and saved.orders[2].package.format=="Carton")
	assert(saved.orders[2].name=="Dispatch frame" and saved.orders[2].workpiece.kg==25 and not saved.orders[2].has("route"))
	assert(Scenario.parse(source.text).has("model"))
	await process_frame

	before=source.text
	dialog=open_orders()
	dialog.component_picker.select(1)
	dialog.component_picker.item_selected.emit(1)
	dialog.remove_component_button.pressed.emit()
	assert(dialog.component_picker.item_count==3)
	dialog.remove_order_button.pressed.emit()
	assert(dialog.order_picker.item_count==2)
	dialog.canceled.emit()
	assert(source.text==before)
	await process_frame
	dialog=open_orders()
	dialog.remove_order_button.pressed.emit()
	dialog.remove_order_button.pressed.emit()
	assert(dialog.remove_order_button.disabled)
	dialog.confirmed.emit()
	saved=JSON.parse_string(source.text)
	assert(saved.orders.size()==1 and saved.orders[0].name=="Dispatch frame")
	parsed=Scenario.parse(source.text)
	assert(parsed.has("model"),str(parsed))
	for minute in 30: parsed.model.tick()
	assert(parsed.model.validate_state())
	await process_frame
	return true

func open_orders() -> OrdersEditor:
	opener.pressed.emit()
	return editor.get_children().filter(func(node): return node is OrdersEditor and not node.is_queued_for_deletion())[0]
