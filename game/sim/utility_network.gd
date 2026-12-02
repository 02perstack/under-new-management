extends RefCounted
const Maintenance=preload("res://game/sim/maintenance.gd")

## MF-029 (sweep, roadmap 18A, kept unless the owner defers it): layout-linked utilities and waste.
## A site has utility networks (power, compressed air, extraction), each serving a rectangle of the
## floor; a machine is on a network when any tile of its footprint lies inside. An outage of one
## network schedules a maintenance.gd utilities disruption for exactly the machines on it, so only
## the affected assets go offline and the existing hold, response and recovery rules apply.
## Waste staging is a set of floor tiles with a unit capacity; scrapped units fill it, a full
## staging area blocks further scrap, and disposal empties it at a cost per unit (safe disposal
## costs more; unsafe disposal is cheaper but logs a compliance finding). State: s.utilities.

const KEY := "utilities"
const KINDS := ["power","compressed_air","extraction"]
const LABELS := {"power":"Power","compressed_air":"Compressed air","extraction":"Extraction"}
const MAX_NETWORKS := 12
const SAFE_DISPOSAL_PER_UNIT := 6
const UNSAFE_DISPOSAL_PER_UNIT := 2

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value

static func name_ok(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=40 and not value.contains("\n")

## spec: {"networks":[{"name","kind","bounds":[x,y,w,h]}], "waste":{"cells":[[x,y]...],"capacity":units}}
static func configure(model, spec) -> String:
	if not spec is Dictionary: return "Utilities need networks and optional waste staging."
	var networks=spec.get("networks",[])
	if not networks is Array or networks.size()>MAX_NETWORKS: return "Use at most %d utility networks." % MAX_NETWORKS
	var out: Dictionary={"networks":[],"waste":{}}
	var names: Dictionary={}
	for row in networks:
		if not row is Dictionary or not name_ok(row.get("name")) or row.get("kind") not in KINDS: return "Each network needs a name and a kind: %s." % ", ".join(KINDS)
		if names.has(row.name.to_lower()): return "Network names must be distinct."
		names[row.name.to_lower()]=true
		var bounds=row.get("bounds")
		if not bounds is Array or bounds.size()!=4 or not whole(bounds[0],0,model.site_width()-1) or not whole(bounds[1],0,model.site_height()-1) \
			or not whole(bounds[2],1,model.site_width()-int(bounds[0])) or not whole(bounds[3],1,model.site_height()-int(bounds[1])):
			return "Network %s bounds must be [x, y, width, height] inside the site." % row.name
		out.networks.append({"name":row.name.strip_edges(),"kind":row.kind,"bounds":bounds.map(func(v): return int(v))})
	if spec.has("waste"):
		var waste=spec.waste
		if not waste is Dictionary or not waste.get("cells") is Array or waste.cells.is_empty() or waste.cells.size()>16: return "Waste staging needs 1–16 floor tiles."
		for cell in waste.cells:
			if not cell is Array or cell.size()!=2 or not whole(cell[0],0,model.site_width()-1) or not whole(cell[1],0,model.site_height()-1): return "Waste staging tiles must be inside the site."
			if not model.floor_has(Vector2i(int(cell[0]),int(cell[1]))): return "Waste staging must be on floor tiles."
		if not whole(waste.get("capacity"),1,10000): return "Waste staging capacity must be 1–10,000 units."
		out.waste={"cells":waste.cells.map(func(c): return [int(c[0]),int(c[1])]),"capacity":int(waste.capacity),"units":0,"disposed":0,"disposal_cost":0,"unsafe":0}
	model.s[KEY]=out
	return ""

static func inside(bounds: Array, cell: Vector2i) -> bool:
	return cell.x>=int(bounds[0]) and cell.y>=int(bounds[1]) and cell.x<int(bounds[0])+int(bounds[2]) and cell.y<int(bounds[1])+int(bounds[3])

## Station indices whose footprint touches the network's area.
static func affected(model, network: int) -> Array:
	var nets: Array=model.s.get(KEY,{}).get("networks",[])
	if network<0 or network>=nets.size(): return []
	var bounds: Array=nets[network].bounds
	var result: Array=[]
	for index in model.s.stations.size():
		for tile in model.station_cells(model.s.stations[index]):
			if inside(bounds,tile):
				result.append(index)
				break
	return result

## Networks a station depends on, by name.
static func networks_for(model, station: int) -> Array:
	var names: Array=[]
	var nets: Array=model.s.get(KEY,{}).get("networks",[])
	for i in nets.size():
		if station in affected(model,i): names.append("%s (%s)" % [nets[i].name,LABELS[nets[i].kind]])
	return names

## Schedule an outage of one network through the continuity model.
static func outage(model, network: int, start: int, minutes: int, response: String="shift_work") -> String:
	var nets: Array=model.s.get(KEY,{}).get("networks",[])
	if network<0 or network>=nets.size(): return "Choose a utility network."
	var stations: Array=affected(model,network)
	if stations.is_empty(): return "%s serves no machines; nothing would stop." % nets[network].name
	var message: String=Maintenance.disrupt(model,"utilities",start,minutes,response,stations)
	if message.begins_with("Utilities disruption"):
		var names: Array=stations.map(func(i): return model.station_name(model.s.stations[i]))
		message+=" %s %s outage stops %s." % [nets[network].name,LABELS[nets[network].kind].to_lower(),", ".join(names)]
	return message

## Scrapped units go to waste staging. Returns false when staging is full (the scrap must wait).
static func add_waste(model, units: int) -> bool:
	var waste: Dictionary=model.s.get(KEY,{}).get("waste",{})
	if waste.is_empty(): return true
	if int(waste.units)+units>int(waste.capacity):
		model.log_event("Waste staging is full (%d of %d units). Dispose of waste before scrapping more." % [int(waste.units),int(waste.capacity)])
		return false
	waste.units=int(waste.units)+units
	return true

static func dispose(model, safe: bool=true) -> String:
	var waste: Dictionary=model.s.get(KEY,{}).get("waste",{})
	if waste.is_empty(): return "No waste staging is configured."
	if int(waste.units)==0: return "Waste staging is empty."
	var rate: int=SAFE_DISPOSAL_PER_UNIT if safe else UNSAFE_DISPOSAL_PER_UNIT
	var cost: int=int(waste.units)*rate
	if model.s.cash<cost: return "Disposal needs $%d." % cost
	model.spend(cost)
	waste.disposed=int(waste.disposed)+int(waste.units)
	waste.disposal_cost=int(waste.disposal_cost)+cost
	var units: int=int(waste.units)
	waste.units=0
	if not safe:
		waste.unsafe=int(waste.unsafe)+1
		model.log_event("Compliance finding: %d waste units disposed of without a licensed carrier." % units)
	var message="Disposed of %d waste units for $%d%s." % [units,cost,"" if safe else " (unsafe route)"]
	model.log_event(message)
	return message

## Waste tiles occupy floor space while they hold waste.
static func waste_blocks(model, cell: Vector2i) -> bool:
	var waste: Dictionary=model.s.get(KEY,{}).get("waste",{})
	if waste.is_empty() or int(waste.units)==0: return false
	return waste.cells.any(func(c): return int(c[0])==cell.x and int(c[1])==cell.y)

static func summary(model) -> PackedStringArray:
	var out: PackedStringArray=[]
	var nets: Array=model.s.get(KEY,{}).get("networks",[])
	for i in nets.size():
		out.append("%s · %s · %d machine(s)" % [nets[i].name,LABELS[nets[i].kind],affected(model,i).size()])
	var waste: Dictionary=model.s.get(KEY,{}).get("waste",{})
	if not waste.is_empty(): out.append("Waste staging %d of %d units · disposed %d for $%d" % [int(waste.units),int(waste.capacity),int(waste.disposed),int(waste.disposal_cost)])
	return out

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or not data.get("networks") is Array or data.networks.size()>MAX_NETWORKS: return false
	for row in data.networks:
		if not row is Dictionary or not name_ok(row.get("name")) or row.get("kind") not in KINDS: return false
		var bounds=row.get("bounds")
		if not bounds is Array or bounds.size()!=4 or not bounds.all(func(v): return whole(v,0,64)): return false
	var waste=data.get("waste",{})
	if not waste is Dictionary: return false
	if waste.is_empty(): return true
	if not waste.get("cells") is Array or waste.cells.is_empty() or waste.cells.size()>16: return false
	if not whole(waste.get("capacity"),1,10000) or not whole(waste.get("units"),0,int(waste.capacity)): return false
	for key in ["disposed","disposal_cost","unsafe"]:
		if not whole(waste.get(key),0,2147483647): return false
	return true
