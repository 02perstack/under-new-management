extends RefCounted

const PATH="res://Training/reference-catalogue.json"
const Scenario=preload("res://game/sim/scenario_io.gd")
const Units=preload("res://game/sim/units.gd")

static func load_reference() -> Dictionary:
	return decode(FileAccess.get_file_as_string(PATH))

static func decode(source: String) -> Dictionary:
	var data=JSON.parse_string(source)
	if not data is Dictionary or data.get("version")!=1 or not data.get("items") is Array or not data.get("recipes") is Array:
		return {"error":"Expected a version 1 reference catalogue."}
	var items_by_id: Dictionary={}
	for item in data.items:
		if not item is Dictionary or not Scenario.valid_name(item.get("id")) or items_by_id.has(item.id) or not Scenario.valid_name(item.get("name")):
			return {"error":"Catalogue item IDs and names must be nonempty and IDs must be unique."}
		if not Units.whole(item.get("material"),0,2) or not Scenario.Model.Parts.valid_size(item):
			return {"error":"Catalogue item %s has invalid material, mass or dimensions." % item.id}
		items_by_id[item.id]=item
	var ids: Dictionary={}
	var model=Scenario.Model.new()
	for recipe in data.recipes:
		if not recipe is Dictionary or not Scenario.valid_name(recipe.get("id")) or ids.has(recipe.id) or not Scenario.valid_name(recipe.get("sector")):
			return {"error":"Recipe IDs must be unique and each recipe needs a sector."}
		if not recipe.get("components") is Array or recipe.components.is_empty():
			return {"error":"Recipe %s needs reference items." % recipe.id}
		for id in recipe.components:
			if not items_by_id.has(id): return {"error":"Recipe %s references unknown item %s." % [recipe.id,id]}
		ids[recipe.id]=true
		var error=Scenario.add_order(model,opening_order(recipe))
		if not error.is_empty(): return {"error":"Recipe %s: %s" % [recipe.id,error]}
	return {"items":items_by_id,"recipes":data.recipes}

static func opening_order(recipe: Dictionary) -> Dictionary:
	var bill: Array=recipe.components.map(func(id): return {"approved":[str(id)+"@1"],"units":recipe.units})
	var order={"due":150,"recipe_snapshot":{"id":recipe.id,"revision":1,"items":recipe.components.duplicate(),"bom":bill}}
	for key in ["name","material","units","price","route","operation_minutes","workpiece"]:
		if recipe.has(key): order[key]=recipe[key]
	return order.duplicate(true)
