extends RefCounted
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")

const VERSION=1
const DEFAULT_ROUTES=[[0,1,2],[0,1,2],[0,1,0,2]]
const NAMES=[
	["Field enclosure","Mounting plate","Guard panel"],
	["Control cabinet","Sensor harness","Terminal module"],
	["Pump skid","Drive mount","Service frame"]
]
# Each module defines a compatible sector, additional BOM quantities, and operations.
const MODULES=[
	{"name":"Standard","sectors":[0,1,2],"extra":[0,0,0],"route":[],"premium":0},
	{"name":"Reinforcement","sectors":[0,2],"extra":[1,0,0],"route":[0,1,0,2],"premium":210},
	{"name":"Controls","sectors":[1,2],"extra":[0,1,0],"route":[0,1,2],"premium":260},
	{"name":"Pre-cut hardware","sectors":[0,1],"extra":[0,0,1],"route":[1,2],"premium":125},
	{"name":"Twin subassemblies","sectors":[1,2],"extra":[1,1,0],"route":[0,1,0,1,1,2],"premium":590,"components":["Frame","Controls"]},
	# Build 8 (ACC-017): one module per process stage added in build 7. Premiums cover the extra
	# operation time and repay a stage station within about one shift of eight orders.
	{"name":"Formed housing","sectors":[0,2],"extra":[1,0,0],"route":[0,3,1,2],"premium":360},
	{"name":"Machined fittings","sectors":[0,2],"extra":[0,0,1],"route":[0,4,1,2],"premium":520},
	{"name":"Welded frame","sectors":[0,2],"extra":[1,0,0],"route":[0,5,1,2],"premium":480},
	{"name":"Powder-coated finish","sectors":[0,1,2],"extra":[0,0,0],"route":[0,1,6,2],"premium":440},
	{"name":"Wired control panel","sectors":[1,2],"extra":[0,1,0],"route":[0,1,7,2],"premium":400}
]

## Process stages a module adds beyond Cutting, Assembly and Inspection.
static func added_stages(module: int) -> Array:
	if module<0 or module>=MODULES.size(): return []
	return MODULES[module].route.filter(func(step): return step>2)

static func compatible(sector: int, module: int) -> bool:
	return module>=0 and module<MODULES.size() and sector in MODULES[module].sectors

static func bill(sector: int, module: int, quantity: int, base_units: int) -> Array:
	var units: Array=MODULES[module].extra.duplicate()
	units[sector]+=base_units
	for kind in units.size():
		units[kind]*=quantity
	return units

static func route_for(sector: int, module: int) -> Array:
	var route: Array=MODULES[module].route
	return (DEFAULT_ROUTES[sector] if route.is_empty() else route).duplicate()


## Build 12A (ACC-130): a catalogue product as an item-master revision with its linear route, so the
## existing modules validate in the production definition model. The three materials are purchased
## items issued at the first operation; Inspection is a check whose rework returns to the last
## Assembly (or repeats the check when the route has none). Times are the assumed stage defaults.
const MATERIAL_ITEMS=[["sheet-stock","Sheet stock"],["electrical-kit","Electrical kits"],["mechanical-kit","Mechanical kits"]]

static func item_definition(sector: int, module: int, revision: int, stage_names: Array, stage_minutes: Array) -> Dictionary:
	var product_id: String="%s-%d-%d" % [MODULES[module].name.to_lower().replace(" ","-"),sector,module]
	var ops: Array=[]
	var last_assembly: String=""
	var steps: Array=route_for(sector,module)
	for index in steps.size():
		var kind: int=int(steps[index])
		var name: String=stage_names[kind]
		var op: Dictionary={"id":"%s-%d" % [name.to_lower(),index+1],"name":name,"capability":name.to_lower(),
			"predecessors":[] if ops.is_empty() else [ops.back().id],"time":{"cycle":int(stage_minutes[kind]),"source":"assumed"}}
		if kind==Catalogue.ASSEMBLY: last_assembly=op.id
		if kind==Catalogue.INSPECTION:
			op.check=true
			op.rework_to=last_assembly if not last_assembly.is_empty() else op.id
		ops.append(op)
	var bom: Array=[]
	var units: Array=bill(sector,module,1,1)
	for kind in units.size():
		if units[kind]>0: bom.append({"item":MATERIAL_ITEMS[kind][0],"qty":units[kind],"issue_op":ops[0].id})
	var items: Array=[]
	for material in MATERIAL_ITEMS:
		items.append({"id":material[0],"name":material[1],"kind":"purchased","default_revision":1,"revisions":[{"revision":1,"unit":"ea","lot_policy":"lot",
			"yield_percent":100,"dims_cm":[100,50,10],"mass_kg":20,"bom":[],"stages":[],"substitutes":{},"route":""}]})
	items.append({"id":product_id,"name":NAMES[sector][0],"kind":"manufactured","default_revision":revision,"revisions":[{"revision":revision,"unit":"ea",
		"lot_policy":"lot","yield_percent":100,"dims_cm":[120,80,60],"mass_kg":45,"bom":bom,"stages":[],"substitutes":{},"route":product_id+"-route"}]})
	return {"items":items,"routes":[{"id":product_id+"-route","revision":revision,"ops":ops}],"machines":[],"work_orders":[],"staging":{},"tasks":[]}
