extends SceneTree

const ReceivingEditor=preload("res://game/planner/scenario_receiving_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

var editor: VBoxContainer
var source: TextEdit
var opener: Button

func _initialize() -> void:
	call_deferred("run")

func run():
	if not await verify():
		quit(1)
		return
	print("PASS: Visual receiving enable, capacity, shipments, inspection and return credit, cancel, and warehouse dock defaults.")
	quit()

func verify() -> bool:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	var setup: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	opener=setup.find_child("ReceivingSetup",true,false)
	editor=opener.get_parent().get_parent()
	source=editor.source
	var before=source.text
	var dialog=open_receiving()
	await process_frame
	assert(not dialog.enabled.button_pressed and not dialog.content.visible)
	assert(dialog.get_viewport().gui_get_focus_owner()==dialog.enabled)
	dialog.enabled.button_pressed=true
	assert(dialog.content.visible)
	if DisplayServer.get_name()!="headless":
		assert(dialog.size.x<root.get_visible_rect().size.x and dialog.size.y<root.get_visible_rect().size.y,str(dialog.size))
		assert(dialog.get_ok_button().is_visible_in_tree() and dialog.get_cancel_button().is_visible_in_tree())
	dialog.capacity.value=12
	dialog.unload.value=3
	dialog.add_control.pressed.emit()
	dialog.supplier.text="Harbour Controls"
	dialog.material.select(1)
	dialog.arrival.value=10
	dialog.expected.value=15
	dialog.actual.value=13
	assert(dialog.discrepancy.text.contains("Short delivery by 2") and dialog.discrepancy.text.contains("exceeds"))
	dialog.confirmed.emit()
	assert(source.text==before and dialog.feedback.text.contains("exceeds dock capacity"))
	dialog.actual.value=8
	dialog.credit.value=960
	dialog.inspection.button_pressed=true
	dialog.add_control.pressed.emit()
	dialog.supplier.text="West Yard Metals"
	dialog.arrival.value=4
	dialog.expected.value=6
	dialog.actual.value=9
	assert(dialog.discrepancy.text.contains("Over delivery by 3"))
	assert(source.text==before)
	dialog.confirmed.emit()
	var parsed=Scenario.parse(source.text)
	assert(parsed.has("model"),str(parsed))
	var dock=parsed.model.s.supply.receiving
	assert(dock.capacity==12 and dock.unload_minutes==3)
	var pending=parsed.model.s.supply.incoming
	assert(pending.size()==2 and pending[0].arrival==4 and pending[1].arrival==10)
	assert(pending[1].expected_units==15 and pending[1].units==8 and pending[1].return_credit==960)
	assert(pending[1].requires_inspection)
	for minute in 7: parsed.model.tick()
	assert(dock.dock.supplier=="West Yard Metals")
	assert(parsed.model.check_in_delivery(0,0).contains("Checked in"))
	for minute in 6: parsed.model.tick()
	assert(dock.dock.supplier=="Harbour Controls")
	assert(parsed.model.check_in_delivery(8,0).contains("Checked in"))
	var lot_id: int=dock.receipts[-1].held_lot
	assert(parsed.model.supplier_return_quote(lot_id)==960)
	await process_frame
	assert(setup.gui_get_focus_owner()==opener)
	before=source.text
	dialog=open_receiving()
	dialog.remove_control.pressed.emit()
	dialog.enabled.button_pressed=false
	dialog.canceled.emit()
	assert(source.text==before)
	await process_frame

	var imported: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	imported.receiving.intake_notes="Day shift only"
	imported.receiving.shipments[0].supplier_reference="HC-9"
	source.text=JSON.stringify(imported)
	editor.draw_grid()
	dialog=open_receiving()
	assert(dialog.capacity.value==12 and dialog.picker.item_count==2)
	dialog.picker.select(1)
	dialog.picker.item_selected.emit(1)
	dialog.remove_control.pressed.emit()
	assert(dialog.picker.item_count==1 and dialog.supplier.text=="Harbour Controls")
	dialog.add_control.pressed.emit()
	dialog.supplier.text="Central Stock"
	dialog.credit.value=310
	dialog.picker.select(0)
	dialog.picker.item_selected.emit(0)
	dialog.supplier.text="Harbour Controls West"
	dialog.confirmed.emit()
	var saved: Dictionary=JSON.parse_string(source.text)
	assert(saved.receiving.intake_notes=="Day shift only" and saved.receiving.shipments[0].supplier=="Harbour Controls West")
	assert(saved.receiving.shipments[0].supplier_reference=="HC-9")
	assert(saved.receiving.shipments[1].return_credit==310)
	assert(saved.warehouse==imported.warehouse and saved.shipping==imported.shipping and saved.safety_incidents==imported.safety_incidents)
	assert(Scenario.parse(source.text).has("model"))
	await process_frame
	imported.receiving.erase("shipments")
	source.text=JSON.stringify(imported)
	dialog=open_receiving()
	assert(dialog.enabled.button_pressed and dialog.picker.disabled)
	dialog.enabled.button_pressed=false
	assert(dialog.feedback.text.contains("default receiving dock"))
	dialog.confirmed.emit()
	saved=JSON.parse_string(source.text)
	assert(not saved.has("receiving") and saved.warehouse==imported.warehouse)
	parsed=Scenario.parse(source.text)
	assert(parsed.has("model") and parsed.model.s.supply.receiving.capacity==Scenario.Model.SUPPLY_LOT)
	assert(parsed.model.s.supply.receiving.unload_minutes==4 and parsed.model.s.supply.incoming.is_empty())
	await process_frame
	source.text=FileAccess.get_file_as_string("res://Training/night-shift-fabrication.json")
	dialog=open_receiving()
	assert(dialog.arrival.value==7202 and dialog.arrival.max_value==7499)
	dialog.arrival.value=7203
	dialog.confirmed.emit()
	assert(JSON.parse_string(source.text).receiving.shipments[0].arrival==7203)
	assert(Scenario.parse(source.text).has("model"))
	return true

func open_receiving() -> ReceivingEditor:
	opener.pressed.emit()
	return editor.get_children().filter(func(node): return node is ReceivingEditor and not node.is_queued_for_deletion())[0]
