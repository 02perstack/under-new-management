extends RefCounted

const LABELS={"wall":"Wall","column":"Column","door":"Door"}
const SYMBOLS={"wall":"W","column":"C","door":"+"}

static func parse(site: Dictionary) -> Dictionary:
	var records=site.get("structure",[])
	if not records is Array: return {"error":"Site structure must be a list of tiles."}
	var width: int=int(site.width)
	var height: int=int(site.height)
	var mask: Array=site.get("mask",[])
	var tiles: Dictionary={}
	if records.size()>width*height: return {"error":"Too many structure tiles for the floor plan."}
	for record in records:
		if not record is Dictionary or record.get("kind") not in LABELS:
			return {"error":"Structure tiles must be walls, columns or doors."}
		var point=record.get("tile")
		if not point is Array or point.size()!=2 or not whole_coordinate(point[0],width) or not whole_coordinate(point[1],height):
			return {"error":"Structure tiles need whole coordinates inside the site."}
		var cell=Vector2i(int(point[0]),int(point[1]))
		if tiles.has(cell): return {"error":"A tile can contain only one structure."}
		if not mask.is_empty() and (cell.y>=mask.size() or not mask[cell.y] is String or cell.x>=mask[cell.y].length()):
			return {"error":"Repair the mask before placing a structure."}
		var passable=mask.is_empty() or mask[cell.y][cell.x]=="."
		if passable!=(record.kind=="door"):
			return {"error":"Walls and columns must block their tiles. Doors must be on passable floor."}
		tiles[cell]=record.kind
	return {"tiles":tiles}

static func whole_coordinate(value, extent: int) -> bool:
	return (value is int or value is float) and value>=0 and value<extent and value==floor(value)

static func set_tile(site: Dictionary, cell: Vector2i, kind: String) -> void:
	# The records are not parsed here: the mask changes one tile before or after them, and meanwhile the plan is not valid.
	var records: Array=site.get("structure",[])
	var at: int=records.find_custom(func(record): return Vector2i(int(record.tile[0]),int(record.tile[1]))==cell)
	if kind.is_empty():
		if at>=0: records.remove_at(at)
	elif at>=0: records[at].kind=kind
	else: records.append({"tile":[cell.x,cell.y],"kind":kind})
	if records.is_empty(): site.erase("structure")
	else: site.structure=records

static func crop(site: Dictionary) -> void:
	if not site.has("structure"): return
	site.structure=site.structure.filter(func(record): return record.tile[0]<site.width and record.tile[1]<site.height)
	if site.structure.is_empty(): site.erase("structure")
