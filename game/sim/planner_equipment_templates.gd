extends RefCounted

const Scenario=preload("res://game/sim/scenario_io.gd")
const WorkplaceCatalogue=preload("res://game/sim/workplace_catalogue.gd")

# Example balance profiles, with footprint in tiles and workpiece limits in kg/cm.
const PROCESS=[
	["Bench shear",0,1,1,8,35,75,1],["Panel shear",0,2,1,7,100,150,2],
	["CNC router",0,2,2,10,120,180,2],["Tube saw",0,2,1,9,90,240,1],
	["Frame saw",0,3,1,14,250,360,2],["Laser table",0,3,2,11,180,300,2],
	["Plasma table",0,3,2,17,450,420,2],["Heavy profile cutter",0,4,2,22,600,450,3],
	["Hand assembly bench",1,1,1,10,30,90,1],["Wiring bench",1,1,2,12,55,140,2],
	["Panel assembly bench",1,2,1,15,110,170,2],["Harness assembly cell",1,2,2,14,80,210,3],
	["Cabinet integration bay",1,2,2,20,180,240,2],["Pump assembly bay",1,3,2,23,380,300,2],
	["Frame assembly cell",1,3,2,25,600,390,3],["Heavy fit-up bay",1,4,2,29,950,450,3],
	["Gauge bench",2,1,1,6,35,90,1],["Electrical test bench",2,1,2,8,90,140,1],
	["Dimensional check station",2,2,1,9,110,190,2],["Harness test rack",2,2,1,10,80,240,2],
	["Panel inspection table",2,2,2,12,180,300,2],["Pump test bay",2,3,2,15,400,320,1],
	["Frame inspection bay",2,3,2,17,600,410,2],["Heavy acceptance bay",2,4,2,21,950,480,3]
]

# Slots use the simulation stock unit; capacities are examples, not equipment ratings.
const SUPPORT=[
	["Hardware bins","rack",12],["Kit rack","rack",20],["Sheet rack","rack",36],["Panel rack","rack",28],
	["Tubing rack","rack",32],["Tool rack","rack",16],["Pallet rack","rack",64],["Heavy stock bay","rack",96],
	["Compact outbound trolley","cart",65,60,2],["Fast tote trolley","cart",100,70,1],
	["Panel trolley","cart",180,85,2],["Heavy platform cart","cart",500,100,3],
	["Electric platform cart","cart",800,105,1],["Compact pallet mover","cart",1000,100,2],
	["Powered pallet mover","cart",2000,120,1],["Heavy transfer cart","cart",3000,145,3],
	["Small carton packing","packing","Carton",18,60,4],["Standard carton packing","packing","Carton",35,95,6],
	["Oversize carton packing","packing","Carton",80,160,9],["Light pallet packing","packing","Pallet",250,140,9],
	["Standard pallet packing","packing","Pallet",600,180,12],["Heavy pallet packing","packing","Pallet",1250,240,18],
	["Light crate packing","packing","Crate",300,220,14],["Heavy crate packing","packing","Crate",1750,360,22]
]

## The original 24 balance profiles keep their indices; the 80 catalogue machines follow them.
static func all_process() -> Array:
	return PROCESS+WorkplaceCatalogue.process_templates()

static func apply(draft: Dictionary, index: int, support: bool, cell: Vector2i, rotation: int) -> Dictionary:
	var list=SUPPORT if support else all_process()
	if index<0 or index>=list.size(): return {"error":"Choose a template."}
	var candidate=draft.duplicate(true)
	var spec: Array=list[index]
	if not support:
		candidate.stations.append({
			"name":spec[0],"kind":spec[1],"x":cell.x,"y":cell.y,"rotation":rotation,
			"footprint":[spec[2],spec[3]],"process_minutes":spec[4],"max_workpiece":{"kg":spec[5],"cm":spec[6]},
			"output_buffer":spec[7]
		})
	elif spec[1]=="rack":
		if not candidate.has("warehouse"):
			var initial_units: int=0
			for units in candidate.stock: initial_units+=int(units)
			candidate.warehouse={"intake_capacity":maxi(16,initial_units),"transfer_minutes":4,"locations":[]}
		candidate.warehouse.locations.append({"name":spec[0],"capacity":spec[2],"cell":[cell.x,cell.y]})
	else:
		if not candidate.has("shipping"):
			return {"error":"Enable shipping and assign order packages before changing shipping equipment."}
		if spec[1]=="cart":
			candidate.shipping.outbound_cart={"capacity_kg":spec[2],"width_cm":spec[3],"minutes_per_tile":spec[4]}
		else:
			var profiles: Array=candidate.shipping.stations
			var replacement={"format":spec[2],"max_kg":spec[3],"max_cm":spec[4],"minutes":spec[5]}
			var old=profiles.find_custom(func(profile): return profile.format==spec[2])
			if old>=0: profiles[old]=replacement
			else: profiles.append(replacement)
	var checked=Scenario.parse(JSON.stringify(candidate))
	if checked.has("error"): return checked
	return {"draft":candidate}
