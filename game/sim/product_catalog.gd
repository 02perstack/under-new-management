extends RefCounted
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Quote=preload("res://game/sim/quote_model.gd")
const Routes=preload("res://game/sim/route_model.gd")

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
	# ACC-017: one module per process stage. Premiums cover the extra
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

## G-065: which steps a campaign's chapters use. 0: Cutting, Assembly, Inspection everywhere, as in campaigns started
## before the wiring chapter; they keep those steps to their end. 2: electrical orders are wired instead of cut.
## 3: a heavy frame arrives cut, and leaves through the crane bay (crane_bay.gd).
const WIRED_CHAPTER=2
const WIRING_MINUTES=10 # a cabinet of that chapter; at the 15 of a general Electrical job one bench cannot follow eight orders a shift
const CRANE_CHAPTER=3
const ELECTRICAL_SECTOR=1
const INDUSTRIAL_SECTOR=2
const CRANE_ROUTE=[1,2]
## In the wiring chapter these two are the plain product under another name.
const NOT_WHEN_WIRED=["Pre-cut hardware","Wired control panel"]
## What a customer pays for the wiring and the live test on top of a plain cabinet.
const WIRING_PAY=50
## The price of one unit before its module, the size of the order and the terms.
static func unit_price(state: Dictionary, sector: int) -> int:
	return 820+sector*180+(WIRING_PAY if sector==ELECTRICAL_SECTOR and chapter_steps(state)>=WIRED_CHAPTER else 0)

static func chapter_steps(state: Dictionary) -> int:
	return int(state.get("business",{}).get("chapters",{}).get("steps",0))

static func compatible(sector: int, module: int, steps: int=0) -> bool:
	if module<0 or module>=MODULES.size() or sector not in MODULES[module].sectors: return false
	return steps<WIRED_CHAPTER or sector!=ELECTRICAL_SECTOR or MODULES[module].name not in NOT_WHEN_WIRED

static func bill(sector: int, module: int, quantity: int, base_units: int) -> Array:
	var units: Array=MODULES[module].extra.duplicate()
	units[sector]+=base_units
	for kind in units.size():
		units[kind]*=quantity
	return units

## #1257: authored design-for-manufacture revisions, keyed by module. "cost" is the one-off engineering
## charge; "penalty" comes off each unit's price because customers value the simpler design less.
const SIMPLIFICATIONS={1:{"name":"One-piece reinforcement","route":[0,1,2],"cost":400,"penalty":30}}
const ORDERS_PER_SHIFT=8
const HORIZON=4

static func route_for(sector: int, module: int, simplified: bool=false, steps: int=0) -> Array:
	var route: Array=SIMPLIFICATIONS[module].route if simplified and SIMPLIFICATIONS.has(module) else MODULES[module].route
	var made: Array=((CRANE_ROUTE if steps>=CRANE_CHAPTER and sector==INDUSTRIAL_SECTOR else DEFAULT_ROUTES[sector]) if route.is_empty() else route).duplicate()
	if steps>=WIRED_CHAPTER and sector==ELECTRICAL_SECTOR and Catalogue.ELECTRICAL not in made:
		if not MODULES[module].has("components"): made.erase(Catalogue.CUTTING) # the cabinet arrives cut; a frame made here is still cut
		made.insert(made.rfind(Catalogue.INSPECTION),Catalogue.ELECTRICAL)
	return made

static func product_id(sector: int, module: int) -> String:
	return "%s-%d-%d" % [MODULES[module].name.to_lower().replace(" ","-"),sector,module]

## #989: the stages a drawn route sends a customer order through, one at a time, or [] when the floor cannot run it:
## it must still hold every operation the customer pays for and end in an inspection. A product joined from
## subassemblies keeps its own order.
static func steps_of(route: Dictionary, sector: int, module: int, simplified: bool, stage_names: Array, chapter: int=0) -> Array:
	if MODULES[module].has("components"): return []
	var capabilities: Array=stage_names.map(func(name): return str(name).to_lower())
	var steps: Array=[]
	var own: Array=[]
	var index: Dictionary=Routes.op_index(route)
	for id in Routes.order(route):
		var kind: int=capabilities.find(str(index[id].capability))
		if kind<0: return []
		steps.append(kind)
		if not index[id].get("added",false): own.append(kind)
	var sold: Array=route_for(sector,module,simplified,chapter)
	sold.sort()
	own.sort()
	return steps if own==sold and steps.back()==Catalogue.INSPECTION and Catalogue.ASSEMBLY in steps else []

## The drawn route new customer orders follow, or [] when the player drew none for this product.
static func drawn_steps(state: Dictionary, sector: int, module: int, simplified: bool, stage_names: Array) -> Array:
	var definition: Dictionary=state.get(Routes.KEY,{})
	for item in definition.get("items",[]):
		if item.id!=product_id(sector,module): continue
		for record in item.revisions:
			if int(record.revision)!=int(item.default_revision): continue
			var route: Dictionary=Routes.find_route(definition,str(record.route))
			if route.get("drawn",false): return steps_of(route,sector,module,simplified,stage_names,chapter_steps(state))
	return []


## ACC-130: a catalogue product as an item-master revision with its linear route, so the
## existing modules validate in the production definition model. The three materials are purchased
## items issued at the first operation; Inspection is a check whose rework returns to the last
## Assembly (or repeats the check when the route has none). Times are the assumed stage defaults.
const MATERIAL_ITEMS=[["sheet-stock","Sheet stock"],["electrical-kit","Electrical kits"],["mechanical-kit","Mechanical kits"]]

static func item_definition(sector: int, module: int, revision: int, stage_names: Array, stage_minutes: Array, simplified: bool=false, chapter: int=0) -> Dictionary:
	var made: String=product_id(sector,module)
	var ops: Array=[]
	var last_assembly: String=""
	var steps: Array=route_for(sector,module,simplified,chapter)
	var wired: bool=chapter>=WIRED_CHAPTER and sector==ELECTRICAL_SECTOR
	for index in steps.size():
		var kind: int=int(steps[index])
		var name: String=stage_names[kind]
		var op: Dictionary={"id":"%s-%d" % [name.to_lower(),index+1],"name":name,"capability":name.to_lower(),
			"predecessors":[] if ops.is_empty() else [ops.back().id],"time":{"cycle":WIRING_MINUTES if wired and kind==Catalogue.ELECTRICAL else int(stage_minutes[kind]),"source":"assumed"}}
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
	items.append({"id":made,"name":NAMES[sector][0]+(" · "+MODULES[module].name if module>0 else ""),"kind":"manufactured","default_revision":revision,"revisions":[{"revision":revision,"unit":"ea",
		"lot_policy":"lot","yield_percent":100,"dims_cm":[120,80,60],"mass_kg":45,"bom":bom,"stages":[],"substitutes":{},"route":made+"-route"}]})
	return {"items":items,"routes":[{"id":made+"-route","revision":revision,"ops":ops}],"machines":[],"work_orders":[],"staging":{},"tasks":[]}

## Per-order minutes, constraint load and contribution of the current design, the simplified revision and
## the current design with one more machine at the constraint. A repeat order at list terms; side-effect free.
## The constraint is the busiest stage of the current design. "horizon_cost" is the cash given up over
## HORIZON shifts: the one-off spend plus lost price or machine carrying.
static func simplification_preview(model, module: int, quantity: int) -> Dictionary:
	if not SIMPLIFICATIONS.has(module): return {}
	var option: Dictionary=SIMPLIFICATIONS[module]
	var sector: int=model.s.business.sector
	var current: Dictionary=_design(model,sector,module,quantity,false)
	var simple: Dictionary=_design(model,sector,module,quantity,true)
	var kind: int=-1
	var worst: float=-1.0
	for stage in current.stage_minutes:
		var per_machine: float=float(current.stage_minutes[stage])/_machines(model,stage)
		if per_machine>worst:
			worst=per_machine
			kind=stage
	var price: int=model.PRICES[kind]
	var carry: int=roundi(price*model.CARRY_PERCENT/100.0)
	var rows: Array=[current,simple,current.duplicate()]
	for index in 3:
		var row: Dictionary=rows[index]
		var machines: int=_machines(model,kind)+int(index==2)
		row.load=roundi(100.0*ORDERS_PER_SHIFT*int(row.stage_minutes.get(kind,0))/(machines*model.SHIFT_LENGTH))
	rows[2].contribution-=roundi(carry/float(ORDERS_PER_SHIFT))
	current.merge({"cash_now":0,"horizon_cost":0})
	simple.merge({"cash_now":option.cost,"horizon_cost":option.cost+HORIZON*ORDERS_PER_SHIFT*quantity*option.penalty},true)
	rows[2].merge({"cash_now":price,"horizon_cost":price+HORIZON*carry},true)
	return {"stage":model.TYPES[kind],"current":rows[0],"simplified":rows[1],"machine":rows[2]}

static func _machines(model, kind: int) -> int:
	return maxi(1,model.s.stations.filter(func(station): return int(station.kind)==kind).size())

static func _design(model, sector: int, module: int, quantity: int, simplified: bool) -> Dictionary:
	var job: Dictionary=model.new_order(0,0)
	job.merge({"sector":sector,"units":2,"spec":0,"product":{"module":module,"quantity":quantity},
		"route":route_for(sector,module,simplified,chapter_steps(model.s)),"route_index":0,"bom":bill(sector,module,quantity,2)},true)
	job.stage=job.route[0]
	var stage_minutes: Dictionary={}
	var minutes: int=0
	for row in Quote.operation_minutes(model,job):
		var spent: int=int(row.minutes)+model.CHANGEOVER_TIME
		stage_minutes[row.kind]=int(stage_minutes.get(row.kind,0))+spent
		minutes+=spent
	var price: int=(unit_price(model.s,sector)+MODULES[module].premium-(SIMPLIFICATIONS[module].penalty if simplified else 0))*quantity
	return {"minutes":minutes,"stage_minutes":stage_minutes,"contribution":price-Quote.bill_cost(model,job)-roundi(minutes*Quote.average_wage(model))}
