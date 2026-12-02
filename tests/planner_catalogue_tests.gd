extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const AreaTemplates=preload("res://game/sim/planner_area_templates.gd")
const Equipment=preload("res://game/sim/planner_equipment_templates.gd")

func _initialize() -> void:
	var base: Dictionary=JSON.parse_string(Scenario.template())
	base.site.width=24
	base.site.height=24
	var freight: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	check_names(AreaTemplates.AREAS,30)
	check_names(Equipment.PROCESS,24)
	check_names(Equipment.SUPPORT,24)
	for index in AreaTemplates.AREAS.size():
		var spec: Array=AreaTemplates.AREAS[index]
		var result=AreaTemplates.apply(base,index,Vector2i(15,12),index%2==0)
		assert(result.has("draft"),"%s: %s" % [spec[0],result.get("error","missing draft")])
		assert(result.draft.site.zones[spec[3]].size()==spec[1]*spec[2])
	assert(AreaTemplates.apply(base,0,Vector2i(2,2),false).get("error","").contains("machine"))
	for index in Equipment.PROCESS.size():
		var spec: Array=Equipment.PROCESS[index]
		var result=Equipment.apply(base,index,false,Vector2i(15,12),index%4)
		assert(result.has("draft"),"%s: %s" % [spec[0],result.get("error","missing draft")])
		var model=Scenario.parse(JSON.stringify(result.draft)).model
		var station: Dictionary=model.s.stations.back()
		assert(station.kind==spec[1] and station.process_minutes==spec[4])
		assert(station.max_workpiece=={"kg":spec[5],"cm":spec[6]} and station.output_buffer==spec[7])
	for index in Equipment.SUPPORT.size():
		var spec: Array=Equipment.SUPPORT[index]
		var draft: Dictionary=base if spec[1]=="rack" else freight
		if spec[1]=="cart":
			draft=freight.duplicate(true)
			for order in draft.orders: order.package.kg=1
		if spec[1]=="packing":
			draft=freight.duplicate(true)
			var package={"format":spec[2],"kg":1,"cm":1,"width_cm":1,"height_cm":1,"slots":1}
			for order in draft.orders: order.package=package.duplicate()
		var result=Equipment.apply(draft,index,true,Vector2i(15,12),0)
		assert(result.has("draft"),"%s: %s" % [spec[0],result.get("error","missing draft")])
		var model=Scenario.parse(JSON.stringify(result.draft)).model
		match spec[1]:
			"rack": assert(model.s.supply.warehouse.locations.back().capacity==spec[2])
			"cart":
				var cart: Dictionary=model.s.shipping.outbound_cart
				assert(cart.capacity_kg==spec[2] and cart.width_cm==spec[3] and cart.minutes_per_tile==spec[4])
			"packing":
				assert(model.s.shipping.stations.any(func(profile):
					return profile.format==spec[2] and profile.max_kg==spec[3] and profile.max_cm==spec[4] and profile.minutes==spec[5]
				))
	print("PASS: all 78 named planner profiles apply and enter their canonical operating state.")
	quit()

func check_names(profiles: Array, count: int) -> void:
	assert(profiles.size()==count)
	var names: Dictionary={}
	for profile in profiles:
		assert(not names.has(profile[0]))
		names[profile[0]]=true
