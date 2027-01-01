extends RefCounted

const KINDS=["storage","handoff","aisle"]
const LABELS={"storage":"Storage","handoff":"Handoff","aisle":"Aisle"}
const SYMBOLS={"storage":"S","handoff":"H","aisle":"A"}
const DIRECTIONS={"east":Vector2i.RIGHT,"west":Vector2i.LEFT,"north":Vector2i.UP,"south":Vector2i.DOWN}

static func parse(site: Dictionary) -> Dictionary:
	var zones=site.get("zones",{})
	if not zones is Dictionary: return {"error":"Site zones must be an object."}
	var normalized: Dictionary={}
	var assigned: Dictionary={}
	var width: int=int(site.get("width",0))
	var height: int=int(site.get("height",0))
	var mask=site.get("mask",[])
	if not mask is Array or (not mask.is_empty() and mask.size()!=height):
		return {"error":"Repair the site mask before editing zones."}
	for kind in zones:
		if kind not in KINDS: return {"error":"Use storage, handoff or aisle for site zones."}
		var points=zones[kind]
		if not points is Array or points.size()>width*height:
			return {"error":"Each zone must contain a list of floor tiles."}
		var cells: Array=[]
		for point in points:
			if not point is Array or point.size()!=2 or not coordinate(point[0],width) or not coordinate(point[1],height):
				return {"error":"Zone tiles must use whole [x, y] coordinates inside the site."}
			var cell=Vector2i(int(point[0]),int(point[1]))
			if not mask.is_empty():
				var row=mask[cell.y]
				if not row is String or cell.x>=row.length() or row[cell.x]!=".":
					return {"error":"Zone tiles must be on the factory floor."}
			if assigned.has(cell): return {"error":"Each floor tile can belong to one zone."}
			assigned[cell]=true
			cells.append([cell.x,cell.y])
		if not cells.is_empty(): normalized[kind]=cells
	var rules=site.get("aisle_rules",[])
	var aisles: Array=normalized.get("aisle",[])
	if not rules is Array or rules.size()>aisles.size():
		return {"error":"Use at most one rule for each marked aisle tile."}
	var valid_rules: Array=[]
	var seen: Dictionary={}
	for rule in rules:
		if not rule is Dictionary: return {"error":"An aisle rule needs a tile, direction and width."}
		var point=rule.get("tile")
		if not point is Array or point.size()!=2 or not coordinate(point[0],width) or not coordinate(point[1],height):
			return {"error":"Aisle rules need whole [x, y] tile coordinates inside the site."}
		var cell=Vector2i(int(point[0]),int(point[1]))
		var normalized_point=[cell.x,cell.y]
		if normalized_point not in aisles or seen.has(cell):
			return {"error":"Aisle rules must refer to different marked aisle tiles."}
		var direction=rule.get("direction")
		var lanes=rule.get("width")
		if not direction is String or (direction!="both" and not DIRECTIONS.has(direction)) or not coordinate(lanes,7) or lanes==0:
			return {"error":"Choose both directions or one cardinal direction and a width from 1 to 6 lanes."}
		seen[cell]=true
		if direction!="both" or lanes!=1:
			valid_rules.append({"tile":normalized_point,"direction":direction,"width":int(lanes)})
	return {"zones":normalized,"aisle_rules":valid_rules}

static func coordinate(value, extent: int) -> bool:
	return (value is int or value is float) and value>=0 and value<extent and value==floor(value)

static func set_tile(site: Dictionary, cell: Vector2i, kind: String) -> void:
	var zones: Dictionary=site.get("zones",{})
	var point=[cell.x,cell.y]
	for old_kind in zones.keys():
		zones[old_kind].erase(point)
		zones[old_kind].erase([float(cell.x),float(cell.y)]) # a list read from a text has decimals, and [1.0,5.0] never equals [1,5]
		if zones[old_kind].is_empty(): zones.erase(old_kind)
	if not kind.is_empty():
		if not zones.has(kind): zones[kind]=[]
		zones[kind].append(point)
	if zones.is_empty(): site.erase("zones")
	else: site.zones=zones
	if kind!="aisle": set_rule(site,cell,"both",1)

static func rule_at(site: Dictionary, cell: Vector2i) -> Dictionary:
	for rule in site.get("aisle_rules",[]):
		if int(rule.tile[0])==cell.x and int(rule.tile[1])==cell.y: return rule
	return {"direction":"both","width":1}

static func set_rule(site: Dictionary, cell: Vector2i, direction: String, width: int) -> void:
	var point=[cell.x,cell.y]
	var rules: Array=site.get("aisle_rules",[]).filter(func(rule): return int(rule.tile[0])!=cell.x or int(rule.tile[1])!=cell.y)
	if direction!="both" or width!=1:
		rules.append({"tile":point,"direction":direction,"width":width})
	if rules.is_empty(): site.erase("aisle_rules")
	else: site.aisle_rules=rules

static func direction_map(site: Dictionary) -> Dictionary:
	var directions: Dictionary={}
	for rule in site.get("aisle_rules",[]):
		if rule.direction!="both":
			directions[Vector2i(int(rule.tile[0]),int(rule.tile[1]))]=DIRECTIONS[rule.direction]
	return directions

static func allows_step(directions: Dictionary, from: Vector2i, to: Vector2i) -> bool:
	var step=to-from
	return directions.get(from,step)==step and directions.get(to,step)==step

static func entry_limits(site: Dictionary) -> Dictionary:
	var rate: int=site.get("aisle_capacity",0)
	var limits: Dictionary={}
	if rate==0: return limits
	for point in site.get("zones",{}).get("aisle",[]):
		limits[Vector2i(int(point[0]),int(point[1]))]=rate
	for rule in site.get("aisle_rules",[]):
		limits[Vector2i(int(rule.tile[0]),int(rule.tile[1]))]=rate*int(rule.width)
	return limits

static func tiles(site: Dictionary) -> Dictionary:
	var result: Dictionary={}
	var zones: Dictionary=site.get("zones",{})
	for kind in zones:
		for point in zones[kind]:
			result[Vector2i(int(point[0]),int(point[1]))]=kind
	return result

static func crop(site: Dictionary) -> void:
	var zones: Dictionary=site.get("zones",{})
	for kind in zones.keys():
		zones[kind]=zones[kind].filter(func(point): return point[0]<site.width and point[1]<site.height)
		if zones[kind].is_empty(): zones.erase(kind)
	if zones.is_empty(): site.erase("zones")
	if site.has("aisle_rules"):
		var aisles: Array=zones.get("aisle",[])
		var rules: Array=site.aisle_rules.filter(func(rule): return [int(rule.tile[0]),int(rule.tile[1])] in aisles)
		if rules.is_empty(): site.erase("aisle_rules")
		else: site.aisle_rules=rules

