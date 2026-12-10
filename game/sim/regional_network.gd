extends RefCounted

const Receiving=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")

static func configure(model, spec) -> String:
	if not spec is Dictionary or not model.s.get("supply",{}).has("receiving"):
		return "A regional network needs a receiving dock and a depot record."
	var candidate={
		"name":spec.get("name"),"kind":spec.get("kind"),"opening_stock":spec.get("opening_stock"),
		"local_demand":spec.get("local_demand"),"local_due":spec.get("local_due"),
		"lead":spec.get("lead"),"price":spec.get("price"),"transfers":[],"local_filled":0
	}
	model.s.regional_network=candidate
	if not valid(model.s):
		model.s.erase("regional_network")
		return "Check the depot name, inventory, local demand and due time, transfer lead and unit price."
	for key in ["kind","opening_stock","local_demand","local_due","lead","price"]:
		candidate[key]=int(candidate[key])
	return ""

static func available(network: Dictionary) -> int:
	var shipped: int=0
	for transfer in network.transfers: shipped+=int(transfer.units)
	return int(network.opening_stock)-int(network.local_filled)-shipped

static func valid(state: Dictionary) -> bool:
	if not state.has("regional_network"): return true
	var network=state.regional_network
	var supply=state.get("supply",{})
	var workplace=state.get("workplace",{})
	if not network is Dictionary or not supply is Dictionary or not supply.get("receiving") is Dictionary or not workplace is Dictionary or workplace.is_empty(): return false
	var horizon: int=int(workplace.get("run_minutes",220))
	var name=network.get("name")
	if not name is String or name.strip_edges().is_empty() or name.length()>40 or "\n" in name or "\r" in name: return false
	if not Units.whole(network.get("kind"),0,2) or not Units.whole(network.get("opening_stock"),1,1000): return false
	if not Units.whole(network.get("local_demand"),1,int(network.opening_stock)) or not Units.whole(network.get("local_filled"),0,int(network.local_demand)): return false
	if not Units.whole(network.get("local_due"),1,horizon-1) or not Units.whole(network.get("lead"),1,horizon-1) or not Units.whole(network.get("price"),1,10000): return false
	if not network.get("transfers") is Array or network.transfers.size()>16: return false
	var recent: int=0
	var local_stock: int=int(network.opening_stock)
	var minute: int=int(state.minute)
	var awaiting=supply.get("incoming")
	var receiving: Dictionary=supply.receiving
	if not awaiting is Array or not receiving.get("dock") is Dictionary or not receiving.get("receipts") is Array: return false
	var custody: Array=awaiting+[receiving.dock]+receiving.receipts
	for i in network.transfers.size():
		var transfer=network.transfers[i]
		if not transfer is Dictionary or not Units.whole(transfer.get("departed"),recent,minute): return false
		if not Units.whole(transfer.get("units"),1,local_stock) or transfer.get("arrival")!=int(transfer.departed)+int(network.lead) or transfer.arrival>=horizon: return false
		recent=int(transfer.departed)
		local_stock-=int(transfer.units)
		var source=transfer_name(network,i+1)
		var found=custody.filter(func(unit_load): return unit_load is Dictionary and unit_load.get("supplier")==source)
		if found.size()!=1 or found[0].get("units")!=transfer.units or found[0].get("arrival")!=transfer.arrival or found[0].get("kind")!=network.kind or found[0].get("requires_inspection")!=true: return false
	if available(network)<0: return false
	var early_units: int=0
	for transfer in network.transfers:
		if transfer.departed<network.local_due: early_units+=int(transfer.units)
	var expected: int=mini(network.local_demand,int(network.opening_stock)-early_units) if minute>=network.local_due else 0
	return network.local_filled==expected

static func transfer_name(network: Dictionary, index: int) -> String:
	return "%s / transfer %02d" % [network.name,index]

static func advance(model) -> void:
	var network: Dictionary=model.s.get("regional_network",{})
	if network.is_empty() or model.s.minute!=network.local_due: return
	network.local_filled=mini(available(network),network.local_demand)
	model.log_event("%s supplied %d of %d units to its local customer." % [network.name,network.local_filled,network.local_demand])

static func dispatch(model, units: int) -> String:
	var network: Dictionary=model.s.get("regional_network",{})
	if network.is_empty() or model.shift_ended(): return "Regional transfers are unavailable."
	if units<=0 or units>available(network) or units>int(model.s.supply.receiving.capacity): return "The requested quantity exceeds depot stock or receiving capacity."
	if network.transfers.size()>=16: return "This shift already has 16 regional loads."
	var arrival: int=model.s.minute+network.lead
	if arrival+int(model.s.supply.receiving.unload_minutes)>=int(model.s.workplace.get("run_minutes",model.SHIFT_LENGTH)):
		return "The transfer cannot unload before the scenario closes."
	var price: int=units*int(network.price)
	if model.s.cash<price: return "Insufficient cash for this transfer. Wait for customer payments or choose a cheaper option."
	var source: String=transfer_name(network,network.transfers.size()+1)
	network.transfers.append({"units":units,"departed":model.s.minute,"arrival":arrival})
	model.spend_to(price,"raw_inventory","transfer:%d:" % (network.transfers.size()-1))
	model.s.supply.spend+=price
	model.s.supply.incoming.append({"kind":network.kind,"units":units,"expected_units":units,"arrival":arrival,"supplier":source,"requires_inspection":true,"cost":price})
	model.s.supply.incoming.sort_custom(func(a,b): return a.arrival<b.arrival)
	var message="Dispatched %d units from %s for $%d. Arrival minute %d." % [units,network.name,price,arrival]
	model.log_event(message)
	return message
