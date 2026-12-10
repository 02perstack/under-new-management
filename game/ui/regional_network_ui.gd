extends RefCounted
const L=preload("res://game/ui/localization.gd")
## Screens for the regional network: the dispatch line in the receiving report and its dialog.

const RegionalNetwork=preload("res://game/sim/regional_network.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")

static func add_controls(game, lines: Array[String]) -> void:
	var network: Dictionary=game.model.s.get("regional_network",{})
	if network.is_empty(): return
	lines.append(L.show("%s · %d %s in stock · transfer %dm / $%d per unit" % [network.name,RegionalNetwork.available(network),game.Model.MATERIALS[network.kind],network.lead,network.price]))
	if game.model.s.minute<network.local_due:
		lines.append("Depot local customer needs %d units at minute %d." % [network.local_demand,network.local_due])
	else:
		lines.append("Depot local customer received %d of %d units." % [network.local_filled,network.local_demand])
	var maximum: int=mini(RegionalNetwork.available(network),game.model.s.supply.receiving.capacity)
	if maximum<=0 or game.model.shift_ended(): return
	game.report_link("Dispatch from "+network.name,func(): open_dispatch(game,maximum))

static func open_dispatch(game, maximum: int) -> void:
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
		var network: Dictionary=game.model.s.regional_network
		note.text=L.show("%d units for $%d · arrival minute %d" % [int(value),int(value)*int(network.price),game.model.s.minute+network.lead])
	units.value_changed.connect(update)
	update.call(units.value)
	var original=game.model
	dialog.confirmed.connect(func():
		if game.model==original:
			game.set_status(RegionalNetwork.dispatch(game.model,int(units.value)))
			game.show_receiving()
		dialog.queue_free()
	)
	Dialogs.present(game,dialog)
