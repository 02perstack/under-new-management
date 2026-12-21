extends RefCounted
const Units=preload("res://game/sim/units.gd")
## Item master (HF-01, HF-07, MF-009). An item has revisions; each revision states its unit, lot
## policy, expected yield, net dimensions and mass, the geometry after the operations that change it,
## its bill of materials (issued by operation, with approved substitutes) and the route it follows.
## Purchased items have no route or bill; consumables are issued but never staged as parts.
## Records are JSON-safe; every check accepts whole floats so saved files validate after a round trip.

const KINDS=["purchased","manufactured","consumable"]
const UNITS=["ea","kg","m","l"]
const LOT_POLICIES=["none","lot","serial"]
const MAX_ITEMS=64
const MAX_REVISIONS=16
const MAX_BOM=16
const MAX_STAGES=8
const MAX_CM=5000
const MAX_KG=100000

static func valid_id(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=40 and value==value.strip_edges()

static func valid_name(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=60

## Three whole centimetre lengths, each 1–5,000.
static func valid_dims(value) -> bool:
	return value is Array and value.size()==3 and value.all(func(v): return Units.whole(v,1,MAX_CM))

## Defaults for fields added after an item record was first written (migration, ACC-136).
static func normalize_revision(record: Dictionary) -> Dictionary:
	for field in [["unit","ea"],["lot_policy","none"],["yield_percent",100],["bom",[]],["stages",[]],["substitutes",{}],["route",""]]:
		if not record.has(field[0]): record[field[0]]=field[1].duplicate() if field[1] is Array or field[1] is Dictionary else field[1]
	return record

static func normalize_item(item: Dictionary) -> Dictionary:
	if not item.has("kind"): item.kind="manufactured"
	var revisions=item.get("revisions")
	for record in revisions if revisions is Array else []:
		if record is Dictionary: normalize_revision(record)
	if not item.has("default_revision") and item.get("revisions") is Array and not item.revisions.is_empty() and item.revisions.back() is Dictionary:
		item.default_revision=item.revisions.back().get("revision",1)
	return item

## Empty when the revision record is complete and consistent with the item's kind.
static func revision_issue(item: Dictionary, record) -> String:
	if not record is Dictionary: return "Each revision must be an object."
	var label: String="%s revision %s" % [item.get("id","?"),str(record.get("revision","?"))]
	if not Units.whole(record.get("revision"),1,100000): return "Revision numbers must be whole numbers from 1."
	if record.get("unit") not in UNITS: return "%s needs a unit (%s)." % [label,", ".join(UNITS)]
	if record.get("lot_policy") not in LOT_POLICIES: return "%s needs a lot policy (%s)." % [label,", ".join(LOT_POLICIES)]
	if not Units.whole(record.get("yield_percent"),1,100): return "%s expected yield must be 1–100%%." % label
	if not valid_dims(record.get("dims_cm")): return "%s needs net dimensions [length, width, height] in cm (1–5,000)." % label
	if not Units.whole(record.get("mass_kg"),1,MAX_KG): return "%s needs a net mass in kg (1–100,000)." % label
	if record.unit!="ea" and record.lot_policy=="serial": return "%s: serial tracking needs a unit of ea." % label
	var bom=record.get("bom")
	if not bom is Array or bom.size()>MAX_BOM: return "%s bill of materials must list at most %d lines." % [label,MAX_BOM]
	var route=record.get("route")
	if not route is String: return "%s route must be a route id or empty." % label
	if item.get("kind")!="manufactured":
		if not bom.is_empty() or not route.is_empty(): return "%s is %s: it has no bill of materials or route." % [label,item.get("kind")]
	for line in bom:
		if not line is Dictionary or not valid_id(line.get("item")) or not Units.whole(line.get("qty"),1,1000) or not line.get("issue_op","") is String:
			return "%s bill lines need an item id, a quantity (1–1,000) and an optional issuing operation." % label
		if line.item==item.get("id"): return "%s cannot consume itself." % label
	var stages=record.get("stages")
	if not stages is Array or stages.size()>MAX_STAGES: return "%s may record geometry after at most %d operations." % [label,MAX_STAGES]
	for stage in stages:
		if not stage is Dictionary or not valid_id(stage.get("after_op")) or not valid_dims(stage.get("dims_cm")) or not Units.whole(stage.get("mass_kg"),1,MAX_KG):
			return "%s stage geometry needs after_op, dims_cm and mass_kg." % label
	var substitutes=record.get("substitutes")
	if not substitutes is Dictionary: return "%s substitutes must map an item id to approved alternates." % label
	for key in substitutes:
		if not bom.any(func(line): return line.item==key): return "%s: a substitute is listed for %s, which is not on the bill." % [label,key]
		if not substitutes[key] is Array or substitutes[key].is_empty() or not substitutes[key].all(func(v): return valid_id(v)): return "%s substitutes for %s must be item ids." % [label,key]
	if record.has("packaging"):
		var issue: String=packaging_issue(record.packaging)
		if not issue.is_empty(): return "%s %s" % [label,issue]
	return ""

## HF-07 packed load: container inner/outer dimensions, tare and the gross packed mass.
static func packaging_issue(value) -> String:
	if not value is Dictionary or not valid_name(value.get("container")) or not valid_dims(value.get("inner_cm")) or not valid_dims(value.get("outer_cm")) \
		or not Units.whole(value.get("tare_kg"),0,MAX_KG) or not Units.whole(value.get("gross_kg"),1,MAX_KG):
		return "packaging needs container, inner_cm, outer_cm, tare_kg and gross_kg."
	for axis in 3:
		if value.inner_cm[axis]>value.outer_cm[axis]: return "packaging inner dimensions must fit inside the outer dimensions."
	return ""

static func item_issue(item) -> String:
	if not item is Dictionary or not valid_id(item.get("id")) or not valid_name(item.get("name")): return "Each item needs an id (1–40 characters) and a name."
	if item.get("kind") not in KINDS: return "%s kind must be %s." % [item.id,", ".join(KINDS)]
	if item.has("family") and not valid_id(item.family): return "%s family is a short name of 1–40 characters." % item.id
	var revisions=item.get("revisions")
	if not revisions is Array or revisions.is_empty() or revisions.size()>MAX_REVISIONS: return "%s needs 1–%d revisions." % [item.id,MAX_REVISIONS]
	var seen: Dictionary={}
	for record in revisions:
		var issue: String=revision_issue(item,record)
		if not issue.is_empty(): return issue
		if seen.has(int(record.revision)): return "%s revision %d is listed twice." % [item.id,int(record.revision)]
		seen[int(record.revision)]=true
	if not Units.whole(item.get("default_revision"),1,100000) or not seen.has(int(item.default_revision)): return "%s default revision must be one of its revisions." % item.id
	return ""

## Empty when every item is valid and every bill line, substitute and route refers to a known record.
static func catalog_issue(items, route_ids: Array=[]) -> String:
	if not items is Array or items.size()>MAX_ITEMS: return "Provide at most %d items." % MAX_ITEMS
	var ids: Dictionary={}
	for item in items:
		var issue: String=item_issue(item)
		if not issue.is_empty(): return issue
		if ids.has(item.id): return "Item id %s is used twice." % item.id
		ids[item.id]=item
	for item in items:
		for record in item.revisions:
			for line in record.bom:
				if not ids.has(line.item): return "%s revision %d uses unknown item %s." % [item.id,int(record.revision),line.item]
				if ids[line.item].kind=="manufactured" and line.item==item.id: return "%s cannot consume itself." % item.id
			for key in record.substitutes:
				for alternate in record.substitutes[key]:
					if not ids.has(alternate): return "%s substitute %s is not a known item." % [item.id,alternate]
			if not str(record.route).is_empty() and not route_ids.is_empty() and record.route not in route_ids:
				return "%s revision %d uses unknown route %s." % [item.id,int(record.revision),record.route]
	return ""

static func find(items: Array, id: String) -> Dictionary:
	for item in items:
		if item is Dictionary and item.get("id")==id: return item
	return {}

static func revision(item: Dictionary, number: int) -> Dictionary:
	for record in item.get("revisions",[]):
		if int(record.revision)==number: return record
	return {}

## A new revision is the next number; it becomes the default for future work orders when `make_default`.
static func add_revision(item: Dictionary, record: Dictionary, make_default: bool=true) -> String:
	var next: int=1
	for existing in item.revisions: next=maxi(next,int(existing.revision)+1)
	var candidate: Dictionary=normalize_revision(record.duplicate(true))
	candidate.revision=next
	var issue: String=revision_issue(item,candidate)
	if not issue.is_empty(): return issue
	if item.revisions.size()>=MAX_REVISIONS: return "%s already has %d revisions." % [item.id,MAX_REVISIONS]
	item.revisions.append(candidate)
	if make_default: item.default_revision=next
	return ""

static func set_default_revision(item: Dictionary, number: int) -> String:
	if revision(item,number).is_empty(): return "%s has no revision %d." % [item.id,number]
	item.default_revision=number
	return ""

## Net geometry, or the geometry recorded after the latest completed operation that changes it.
static func geometry_after(record: Dictionary, completed_ops: Array) -> Dictionary:
	var geometry: Dictionary={"dims_cm":record.dims_cm.duplicate(),"mass_kg":record.mass_kg,"after":""}
	for stage in record.get("stages",[]):
		if stage.after_op in completed_ops: geometry={"dims_cm":stage.dims_cm.duplicate(),"mass_kg":stage.mass_kg,"after":stage.after_op}
	return geometry

## Good pieces expected from a started quantity at the revision's yield (whole pieces, rounded down).
static func expected_good(record: Dictionary, quantity: int) -> int:
	return int(floor(quantity*float(record.yield_percent)/100.0+0.000001))

## Lot sizes for a quantity: whole lots of `lot`, then the remainder; one lot when `lot` is not below the quantity (#1258).
static func lot_split(quantity: int, lot: int) -> Array:
	var lots: Array=[]
	if lot<1 or lot>=quantity: return [quantity]
	for _i in quantity/lot: lots.append(lot)
	if quantity%lot>0: lots.append(quantity%lot)
	return lots

## Good pieces over split lots. Each lot rounds down on its own, so lots never add up to more than the whole run (#1258).
static func expected_good_lots(record: Dictionary, lots: Array) -> int:
	var good: int=0
	for lot in lots: good+=expected_good(record,int(lot))
	return good

## Whether a box (any axis order unless `fixed`) fits inside an opening or interior of three lengths.
static func fits(box: Array, space: Array, fixed: bool=false) -> bool:
	var a: Array=box.duplicate()
	var b: Array=space.duplicate()
	if not fixed:
		a.sort()
		b.sort()
	for axis in 3:
		if a[axis]>b[axis]: return false
	return true

## Whether the packed load passes a doorway of [width, height]: the smallest two outer dimensions
## must pass the opening, in either orientation.
static func passes_opening(outer: Array, door: Array) -> bool:
	var sides: Array=outer.duplicate()
	sides.sort()
	var opening: Array=door.duplicate()
	opening.sort()
	return sides[0]<=opening[0] and sides[1]<=opening[1]
