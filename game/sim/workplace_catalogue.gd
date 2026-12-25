extends RefCounted
const Units=preload("res://game/sim/units.gd")
## Data-driven workplace catalogue: 8 production stages, 80 machines, storage, handling, packing,
## rooms with simulation abilities, site items and departments. Source data is versioned JSON so
## players can recreate their own workplace; the simulation reads stages and machines from it.

const PATH="res://Catalogue/workplace_catalogue.json"
const VERSION=1
## E3: one row per production stage. Every per-stage list (names, standard minutes, station price, floor
## colour, motion, default machine and audio cue) is a column of this table, so a stage is added in one place.
## The catalogue JSON must agree with name, minutes and price (workplace_catalogue_tests.gd).
const STAGES=[
	{"name":"Cutting","minutes":8,"price":1800,"color":"e6ae66","motion":"saw","machine":"Cold saw","cue":"saw"},
	{"name":"Assembly","minutes":14,"price":2400,"color":"71cbb8","motion":"press","machine":"Assembly bench","cue":"bench"},
	{"name":"Inspection","minutes":6,"price":1200,"color":"86abe1","motion":"scan","machine":"Gauge bench","cue":"inspect"},
	{"name":"Forming","minutes":10,"price":2600,"color":"e8c35a","motion":"form","machine":"Punch press","cue":"press"},
	{"name":"Machining","minutes":16,"price":3200,"color":"6f9fd8","motion":"spindle","machine":"Drill and tap station","cue":"drill"},
	{"name":"Welding","minutes":18,"price":2800,"color":"d9785a","motion":"weld","machine":"Spot welder","cue":"weld"},
	{"name":"Finishing","minutes":20,"price":3000,"color":"7fbf86","motion":"spray","machine":"Deburr station","cue":"grinder"},
	{"name":"Electrical","minutes":15,"price":2200,"color":"8fd6cc","motion":"solder","machine":"ESD bench","cue":"hum"},
]
## Stage ids with a fixed role: assembly and inspection drive holds, changeovers and rework.
const CUTTING=0
const ASSEMBLY=1
const INSPECTION=2
const ELECTRICAL=7
static var STAGE_NAMES: Array=stage_column("name")

## One column of the stage table, read-only. `table` is only for tests that add a stage.
static func stage_column(key: String, table: Array=STAGES) -> Array:
	var column: Array=table.map(func(stage): return stage[key])
	column.make_read_only()
	return column
const ROLES=["cut","assembly","inspection","process"]
const SECTIONS={"storage":12,"handling":10,"packing":8,"rooms":16,"site":9}

static var _cache: Dictionary={}


static func data() -> Dictionary:
	if _cache.is_empty():
		var parsed=decode(FileAccess.get_file_as_string(PATH))
		if parsed.has("error"): push_error("Workplace catalogue: "+str(parsed.error)); return {}
		_cache=parsed
	return _cache


static func decode(source: String) -> Dictionary:
	var parsed=JSON.parse_string(source)
	if not parsed is Dictionary: return {"error":"Catalogue is not a JSON object."}
	var error: String=validate(parsed)
	return {"error":error} if not error.is_empty() else parsed



static func number(value, low: float, high: float) -> bool:
	return (value is int or value is float) and value>=low and value<=high


static func text(value, limit: int=120) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=limit and not "\n" in value


static func validate(cat: Dictionary) -> String:
	if cat.get("version")!=VERSION and not Units.whole(cat.get("version"),VERSION,VERSION): return "Unsupported catalogue version."
	if not number(cat.get("tile_m"),0.5,5.0): return "Tile size must be 0.5 to 5 m."
	var stages=cat.get("stages")
	if not stages is Array or stages.size()!=STAGE_NAMES.size(): return "Catalogue needs exactly %d stages." % STAGE_NAMES.size()
	for i in stages.size():
		var stage_entry=stages[i]
		if not stage_entry is Dictionary or not Units.whole(stage_entry.get("id"),i,i) or stage_entry.get("name")!=STAGE_NAMES[i]: return "Stage %d must be %s." % [i,STAGE_NAMES[i]]
		if stage_entry.get("role") not in ROLES or not Units.whole(stage_entry.get("minutes"),1,240) or not Units.whole(stage_entry.get("station_cost"),1,1000000) or not text(stage_entry.get("long"),40):
			return "Stage %s has invalid role, minutes, cost or label." % STAGE_NAMES[i]
	if stages[1].role!="assembly" or stages[2].role!="inspection": return "Stages 1 and 2 must keep the assembly and inspection roles."
	var machine_list=cat.get("machines")
	if not machine_list is Array or machine_list.size()<STAGE_NAMES.size(): return "Catalogue needs machines."
	var ids: Dictionary={}; var names: Dictionary={}; var per_stage: Dictionary={}
	for machine in machine_list:
		if not machine is Dictionary or not text(machine.get("id"),16) or ids.has(machine.id): return "Machine IDs must be unique."
		if not text(machine.get("name"),48) or names.has(machine.name): return "Machine names must be unique: %s." % str(machine.get("name"))
		ids[machine.id]=true; names[machine.name]=true
		if not Units.whole(machine.get("stage"),0,STAGE_NAMES.size()-1) or not Units.whole(machine.get("skill"),0,STAGE_NAMES.size()-1): return "%s has an invalid stage." % machine.name
		var size=machine.get("size_m"); var footprint=machine.get("footprint")
		if not size is Array or size.size()!=3 or not size.all(func(v): return number(v,0.0,60.0)) or float(size[0])<=0 or float(size[1])<=0: return "%s needs a real size in metres." % machine.name
		if not footprint is Array or footprint.size()!=2 or not footprint.all(func(v): return Units.whole(v,1,12)): return "%s needs a footprint of 1 to 12 tiles." % machine.name
		for axis in 2:
			if absf(float(footprint[axis])*float(cat.tile_m)-float(size[axis]))>float(cat.tile_m): return "%s footprint does not match its size." % machine.name
		if not Units.whole(machine.get("minutes"),1,240) or not Units.whole(machine.get("max_kg"),1,100000) or not Units.whole(machine.get("max_cm"),1,2000): return "%s has invalid cycle or workpiece limits." % machine.name
		if not Units.whole(machine.get("service_tiles",1),1,3): return "%s service clearance is 1 to 3 tiles." % machine.name
		if not Units.whole(machine.get("output_buffer"),0,12) or not number(machine.get("power_kw"),0,500) or not Units.whole(machine.get("cost"),1,10000000) or not text(machine.get("capability"),120):
			return "%s has invalid buffer, power, cost or capability." % machine.name
		per_stage[int(machine.stage)]=int(per_stage.get(int(machine.stage),0))+1
	for i in STAGE_NAMES.size():
		if int(per_stage.get(i,0))<1: return "Stage %s has no machines." % STAGE_NAMES[i]
	for section in SECTIONS:
		var rows=cat.get(section)
		if not rows is Array or rows.is_empty(): return "Catalogue section %s is missing." % section
		var seen: Dictionary={}
		for row in rows:
			if not row is Dictionary or not text(row.get("id"),16) or not text(row.get("name"),48) or seen.has(row.id): return "Section %s has an invalid or duplicate row." % section
			seen[row.id]=true
	for room_row in cat.rooms:
		if not text(room_row.get("ability"),32) or not number(room_row.get("multiplier"),0.1,10.0): return "Room %s needs an ability and multiplier." % room_row.name
	var departments=cat.get("departments")
	if not departments is Array or departments.size()<1: return "Catalogue needs departments."
	for stage_entry in stages:
		if not departments.any(func(d): return d is Dictionary and d.get("id")==stage_entry.get("department")): return "Stage %s names an unknown department." % stage_entry.name
	return ""


static func stage(index: int) -> Dictionary:
	var stages: Array=data().get("stages",[])
	return stages[index] if index>=0 and index<stages.size() else {}


static func role(index: int) -> String:
	return str(stage(index).get("role",""))


static func machines(stage_index: int=-1) -> Array:
	var all: Array=data().get("machines",[])
	return all if stage_index<0 else all.filter(func(m): return int(m.stage)==stage_index)


static func room(ability: String) -> Dictionary:
	for row in data().get("rooms",[]):
		if row.ability==ability: return row
	return {}


## In-game price: a quarter of the real reference cost, rounded to $50, never below $150.
## One figure is shown on cards, in the detail panel, and charged on placement.
static func game_price(machine: Dictionary) -> int:
	return maxi(150,roundi(float(machine.cost)*0.25/50.0)*50)

## Planner template rows in the PROCESS format: [name, kind, w, h, minutes, kg, cm, output buffer, price].
## Clear tiles a machine needs on one side for servicing (a game rule, not a manufacturer figure).
static func service_tiles(name: String) -> int:
	for machine in machines():
		if str(machine.name)==name: return int(machine.get("service_tiles",1))
	return 1

static func process_templates() -> Array:
	return machines().map(func(m): return [m.name,int(m.stage),int(m.footprint[0]),int(m.footprint[1]),int(m.minutes),int(m.max_kg),int(m.max_cm),int(m.output_buffer),game_price(m)])
