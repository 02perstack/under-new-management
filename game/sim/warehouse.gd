extends RefCounted

const Receipt=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")

static func valid_locations(config, max_size: int, shift_length: int) -> bool:
	if not config is Dictionary or not Units.whole(config.get("intake_capacity"),1,Receipt.MAX_UNITS):
		return false
	if not Units.whole(config.get("transfer_minutes"),1,shift_length): return false
	var racks=config.get("locations")
	if not racks is Array or racks.is_empty() or racks.size()>8: return false
	var names: Dictionary={}
	var cells: Array=[]
	for rack in racks:
		if not rack is Dictionary or not Units.whole(rack.get("capacity"),1,Receipt.MAX_UNITS): return false
		var title=rack.get("name")
		if not title is String or title.strip_edges()!=title or title.is_empty() or title.length()>40 or "\n" in title or "\r" in title:
			return false
		if names.has(title.to_lower()) or title.to_lower()=="receiving": return false
		var cell=rack.get("cell")
		if not cell is Array or cell.size()!=2 or not Units.whole(cell[0],0,max_size-1) or not Units.whole(cell[1],0,max_size-1):
			return false
		if cell in cells: return false
		names[title.to_lower()]=true
		cells.append(cell)
	return true

static func configure(model, spec) -> String:
	if not valid_locations(spec,model.MAX_SITE_SIZE,model.SHIFT_LENGTH):
		return "Warehouse needs 1–8 uniquely named racks on different tiles, positive capacities and 1–220 transfer minutes."
	var origins=spec.get("opening_locations",[-1,-1,-1])
	if not origins is Array or origins.size()!=model.MATERIALS.size():
		return "Use one opening location index per material. Use -1 for receiving."
	for origin in origins:
		if not Units.whole(origin,-1,spec.locations.size()-1): return "An opening stock location does not exist."
	var racks: Array=[]
	for rack in spec.locations:
		racks.append({"name":rack.name,"cell":[int(rack.cell[0]),int(rack.cell[1])],"capacity":int(rack.capacity)})
	if not model.s.supply.has("receiving"):
		Receipt.configure(model.s.supply,{"dock_capacity":model.SUPPLY_LOT,"unload_minutes":4},
			model.MATERIALS.size(),model.SUPPLY_LOT,model.SHIFT_LENGTH)
	model.ensure_material_lots()
	model.s.supply.warehouse={"locations":racks,"transfer_minutes":int(spec.transfer_minutes),
		"intake_capacity":int(spec.intake_capacity),"move":{}}
	for lot in model.s.supply.lots:
		lot.location=int(origins[lot.kind])
	for location in range(-1,racks.size()):
		if model.warehouse_load(location)>model.warehouse_capacity(location):
			return "%s cannot hold its opening stock." % model.warehouse_location_name(location)
	return ""

static func valid_state(state: Dictionary, max_size: int, shift_length: int) -> bool:
	var supply: Dictionary=state.get("supply",{})
	if not supply.has("warehouse"): return true
	var warehouse=supply.warehouse
	if not valid_locations(warehouse,max_size,shift_length): return false
	var lots=supply.get("lots")
	var transfer=warehouse.get("move")
	if not lots is Array or not transfer is Dictionary: return false
	var last: int=warehouse.locations.size()-1
	var loads: Array=[]
	loads.resize(last+2)
	loads.fill(0)
	for lot in lots:
		if not lot is Dictionary or not Units.whole(lot.get("location"),-1,last) or not Units.whole(lot.get("remaining"),0,2147483647):
			return false
		loads[int(lot.location)+1]+=int(lot.remaining)
	if not transfer.is_empty():
		if not Units.whole(transfer.get("lot"),0,lots.size()-1): return false
		var lot: Dictionary=lots[int(transfer.lot)]
		if not Units.whole(transfer.get("from"),-1,last) or transfer.from!=lot.location: return false
		if not Units.whole(transfer.get("to"),-1,last) or transfer.to==transfer.from: return false
		if not Units.whole(transfer.get("units"),1,mini(lot.remaining,Receipt.MAX_UNITS)): return false
		if not Units.whole(transfer.get("ready_at"),int(state.minute)+1,int(state.minute)+shift_length+max_size*max_size): return false
		loads[int(transfer.to)+1]+=int(transfer.units)
	for job in state.jobs:
		if not job.has("warehouse_pickups"): continue
		var pickups=job.warehouse_pickups
		if job.get("status") not in ["Waiting","Assigned"] or not pickups is Array or pickups.is_empty() or pickups.size()>last+1:
			return false
		if not Units.whole(job.get("warehouse_next"),0,pickups.size()-1): return false
		var used: Dictionary={}
		for location in pickups:
			if not Units.whole(location,0,last) or used.has(int(location)): return false
			used[int(location)]=true
		if job.cell!=warehouse.locations[int(pickups[int(job.warehouse_next)])].cell: return false
		var allocations=job.get("material_lots")
		if not allocations is Array or allocations.is_empty(): return false
		var sources: Array=[]
		for allocation in allocations:
			if not allocation is Dictionary or not used.has(allocation.get("source_location")) or not Units.whole(allocation.get("units"),1,2147483647): return false
			var location: int=int(allocation.source_location)
			if location not in sources: sources.append(location)
			if pickups.find(location)>=job.warehouse_next: loads[location+1]+=int(allocation.units)
		if sources!=pickups: return false
	for location in range(-1,last+1):
		var capacity: int=warehouse.intake_capacity if location<0 else warehouse.locations[location].capacity
		if loads[location+1]>capacity: return false
	return true

static func reserved_at(job: Dictionary, location: int) -> int:
	var pickups: Array=job.get("warehouse_pickups",[])
	if pickups.find(location)<job.get("warehouse_next",0): return 0
	var units: int=0
	for allocation in job.material_lots:
		if allocation.source_location==location: units+=int(allocation.units)
	return units
