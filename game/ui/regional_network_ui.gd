extends RefCounted
const L=preload("res://game/ui/localization.gd")
## Screens for the regional network: the dispatch line in the receiving report and its dialog.

const RegionalNetwork=preload("res://game/sim/regional_network.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Model=preload("res://game/sim/simulation.gd")

## `show_receiving` reopens the receiving report after a dispatch; `parent` holds the dialog.
static func add_controls(current_model: Callable, lines: Array[String], report_link: Callable, set_status: Callable, show_receiving: Callable, parent: Node) -> void:
	var model=current_model.call()
	var network: Dictionary=model.s.get("regional_network",{})
	if network.is_empty(): return
	lines.append(L.show("%s · %d %s in stock · transfer %dm / $%d per unit" % [network.name,RegionalNetwork.available(network),Model.MATERIALS[network.kind],network.lead,network.price]))
	if model.s.minute<network.local_due:
		lines.append("Depot local customer needs %d units at minute %d." % [network.local_demand,network.local_due])
	else:
		lines.append("Depot local customer received %d of %d units." % [network.local_filled,network.local_demand])
	var maximum: int=mini(RegionalNetwork.available(network),model.s.supply.receiving.capacity)
	if maximum<=0 or model.shift_ended(): return
	report_link.call(L.f("Dispatch from %s",network.name),func(): open_dispatch(current_model,maximum,set_status,show_receiving,parent))

static func open_dispatch(current_model: Callable, maximum: int, set_status: Callable, show_receiving: Callable, parent: Node) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="Regional transfer"
	dialog.ok_button_text="Dispatch"
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var note=Label.new()
	body.add_child(note)
	var units=SpinBox.new()
	units.min_value=1
	units.max_value=maximum
	units.value=1
	units.get_line_edit().accessibility_name="Units to transfer"
	body.add_child(units)
	var update=func(value: float):
		var network: Dictionary=current_model.call().s.regional_network
		note.text=L.f("%d units for $%d · arrival minute %d",[int(value),int(value)*int(network.price),current_model.call().s.minute+network.lead])
	units.value_changed.connect(update)
	update.call(units.value)
	var original=current_model.call()
	dialog.confirmed.connect(func():
		if current_model.call()==original:
			set_status.call(RegionalNetwork.dispatch(original,int(units.value)))
			show_receiving.call()
		dialog.queue_free()
	)
	Dialogs.present(parent,dialog)
