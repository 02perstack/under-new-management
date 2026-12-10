extends RefCounted
const L=preload("res://game/ui/localization.gd")
## Screens for the revisioned parts inventory: the inventory button, receiving and lot dialogs.

const ItemInventory=preload("res://game/sim/item_inventory.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")

static func add_controls(game,parent: Control) -> void:
	var button=Button.new()
	button.name="ItemInventory"
	button.text="Revisioned parts inventory"
	button.pressed.connect(func(): open_controls(game))
	parent.add_child(button)
	button.hide()

static func refresh_controls(game,parent: Control) -> void:
	parent.get_node("ItemInventory").visible=game.model.s.has("item_inventory")

static func open_controls(game) -> void:
	var inventory: Dictionary=game.model.s.item_inventory
	var dialog=ConfirmationDialog.new()
	dialog.title="Revisioned parts inventory"
	dialog.ok_button_text="Order supplier delivery" if game.model.s.supply.has("receiving") else "Buy and receive"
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
	var original=game.model
	if keys.any(func(key): return inventory[key].has("held") and not inventory[key].has("lots")):
		dialog.add_button("Release inspected",true,"release")
	if keys.any(func(key): return inventory[key].has("lots")):
		dialog.add_button("Review lots",false,"lots")
	dialog.custom_action.connect(func(action):
		if game.model==original:
			if action=="release": game.set_status(ItemInventory.release_inspected(game.model,keys[picker.selected],int(quantity.value)))
			if action=="lots":
				dialog.hide()
				open_lot_controls(game,keys[picker.selected])
		dialog.queue_free()
	)
	dialog.confirmed.connect(func():
		if game.model==original:
			game.set_status(ItemInventory.receive(game.model,keys[picker.selected],int(quantity.value)))
		dialog.queue_free()
	)
	Dialogs.present(game,dialog)

static func open_lot_controls(game,key: String) -> void:
	var model=game.model
	var record: Dictionary=model.s.item_inventory[key]
	if record.get("lots",[]).is_empty():
		game.set_status("No physical lots are recorded for "+key+".")
		return
	var dialog=ConfirmationDialog.new()
	dialog.title=key+" stock lots"
	dialog.ok_button_text="Put away"
	dialog.add_button("Release inspected",true,"release")
	var return_button=dialog.add_button("Return to supplier",false,"return")
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var picker=OptionButton.new()
	picker.get_popup().max_size=Vector2i(550,300)
	body.add_child(picker)
	for lot in record.lots:
		picker.add_item("Lot %d · %s · %d of %d units" % [lot.id+1,lot.stage,lot.remaining,lot.quantity],lot.id)
	picker.select(picker.item_count-1)
	var update_return=func(index: int):
		var credit: int=ItemInventory.return_credit(record,record.lots[picker.get_item_id(index)])
		return_button.disabled=credit<=0 or model.shift_ended()
		return_button.text=L.show("Return for $%d" % credit if credit>0 else "Return to supplier")
	picker.item_selected.connect(update_return)
	update_return.call(picker.selected)
	dialog.confirmed.connect(func():
		if game.model==model: game.set_status(ItemInventory.move_lot(model,key,picker.get_selected_id()))
		dialog.queue_free()
	)
	dialog.custom_action.connect(func(action):
		if game.model==model and action=="release": game.set_status(ItemInventory.release_lot(model,key,picker.get_selected_id()))
		if game.model==model and action=="return": game.set_status(ItemInventory.return_lot(model,key,picker.get_selected_id()))
		dialog.queue_free()
	)
	Dialogs.present(game,dialog)
