extends RefCounted
const L=preload("res://game/ui/localization.gd")
## Screens for the revisioned parts inventory: the inventory button, receiving and lot dialogs.

const ItemInventory=preload("res://game/sim/item_inventory.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")

## `model_now` returns the session's current model, so a dialog left over from another session does nothing.
static func add_controls(model_now: Callable,set_status: Callable,screen: Node,parent: Control) -> void:
	var button=Button.new()
	button.name="ItemInventory"
	button.text="Revisioned parts inventory"
	button.pressed.connect(func(): open_controls(model_now,set_status,screen))
	parent.add_child(button)
	button.hide()

static func refresh_controls(model,parent: Control) -> void:
	parent.get_node("ItemInventory").visible=model.s.has("item_inventory")

static func open_controls(model_now: Callable,set_status: Callable,screen: Node) -> void:
	var original=model_now.call()
	var inventory: Dictionary=original.s.item_inventory
	var dialog=ConfirmationDialog.new()
	dialog.title="Revisioned parts inventory"
	dialog.ok_button_text="Order supplier delivery" if original.s.supply.has("receiving") else "Buy and receive"
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var picker=OptionButton.new()
	picker.get_popup().max_size=Vector2i(550,300)
	body.add_child(picker)
	var keys: Array=inventory.keys()
	keys.sort()
	for key in keys:
		picker.add_item(L.show("%s · %d in stock · $%d each" % [key,inventory[key].stock,inventory[key].price]))
	var quantity=SpinBox.new()
	quantity.min_value=1
	quantity.max_value=1000
	quantity.get_line_edit().accessibility_name="Parts received"
	body.add_child(quantity)
	var note=Label.new()
	note.text="Items requiring inspection go into quarantine. Release only quantities you inspected."
	body.add_child(note)
	if keys.any(func(key): return inventory[key].has("held") and not inventory[key].has("lots")):
		dialog.add_button("Release inspected",true,"release")
	if keys.any(func(key): return inventory[key].has("lots")):
		dialog.add_button("Review lots",false,"lots")
	dialog.custom_action.connect(func(action):
		if model_now.call()==original:
			if action=="release": set_status.call(ItemInventory.release_inspected(original,keys[picker.selected],int(quantity.value)))
			if action=="lots":
				dialog.hide()
				open_lot_controls(model_now,set_status,screen,keys[picker.selected])
		dialog.queue_free()
	)
	dialog.confirmed.connect(func():
		if model_now.call()==original:
			set_status.call(ItemInventory.receive(original,keys[picker.selected],int(quantity.value)))
		dialog.queue_free()
	)
	Dialogs.present(screen,dialog)

static func open_lot_controls(model_now: Callable,set_status: Callable,screen: Node,key: String) -> void:
	var model=model_now.call()
	var record: Dictionary=model.s.item_inventory[key]
	if record.get("lots",[]).is_empty():
		set_status.call("No physical lots are recorded for "+key+".")
		return
	var dialog=ConfirmationDialog.new()
	dialog.title=L.f("%s stock lots",[key])
	dialog.ok_button_text="Put away"
	dialog.add_button("Release inspected",true,"release")
	var return_button=dialog.add_button("Return to supplier",false,"return")
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var picker=OptionButton.new()
	picker.get_popup().max_size=Vector2i(550,300)
	body.add_child(picker)
	for lot in record.lots:
		picker.add_item(L.f("Lot %d · %s · %d of %d units",[lot.id+1,L.t(str(lot.stage)),lot.remaining,lot.quantity]),lot.id)
	picker.select(picker.item_count-1)
	var update_return=func(index: int):
		var credit: int=ItemInventory.return_credit(record,record.lots[picker.get_item_id(index)])
		return_button.disabled=credit<=0 or model.shift_ended()
		return_button.text=L.show("Return for $%d" % credit if credit>0 else "Return to supplier")
	picker.item_selected.connect(update_return)
	update_return.call(picker.selected)
	dialog.confirmed.connect(func():
		if model_now.call()==model: set_status.call(ItemInventory.move_lot(model,key,picker.get_selected_id()))
		dialog.queue_free()
	)
	dialog.custom_action.connect(func(action):
		if model_now.call()==model and action=="release": set_status.call(ItemInventory.release_lot(model,key,picker.get_selected_id()))
		if model_now.call()==model and action=="return": set_status.call(ItemInventory.return_lot(model,key,picker.get_selected_id()))
		dialog.queue_free()
	)
	Dialogs.present(screen,dialog)
