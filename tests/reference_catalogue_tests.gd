extends SceneTree
const Catalogue=preload("res://game/sim/reference_catalogue.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var catalogue=Catalogue.load_reference()
	assert(not catalogue.has("error"),str(catalogue))
	assert(catalogue.items.size()==64 and catalogue.recipes.size()==24)
	var sectors: Dictionary={}
	for recipe in catalogue.recipes:
		sectors[recipe.sector]=int(sectors.get(recipe.sector,0))+1
		var scenario: Dictionary=JSON.parse_string(Scenario.template())
		scenario.orders=[Catalogue.opening_order(recipe)]
		scenario.stock=[0,0,0]
		scenario.item_inventory={}
		for line in scenario.orders[0].recipe_snapshot.bom:
			scenario.item_inventory[line.approved[0]]={"stock":line.units,"price":12}
		var parsed=Scenario.parse(JSON.stringify(scenario))
		assert(parsed.has("model"),str(parsed))
		var model=parsed.model
		assert(model.s.jobs[0].recipe_snapshot.id==recipe.id and model.s.jobs[0].recipe_snapshot.items==recipe.components)
		assert(SaveValidation.check_state(model.s))
		for minute in range(model.SHIFT_LENGTH): model.tick()
		assert(model.s.completed==1 and model.s.jobs[0].paid_at>=model.s.jobs[0].finished,recipe.name)
		assert(model.s.jobs[0].item_issues.size()==recipe.components.size() and model.validate_state(),recipe.name)
	assert(sectors.values().all(func(count): return count==8))
	var broken: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Catalogue.PATH))
	broken.recipes[0].components.append("NOT AN ITEM")
	assert(Catalogue.decode(JSON.stringify(broken)).has("error"))
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	var setup: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	var opener: Button=setup.find_child("OpeningOrdersSetup",true,false)
	var editor=opener.get_parent().get_parent()
	opener.pressed.emit()
	await process_frame
	var picker: OptionButton=setup.find_child("ReferenceRecipe",true,false)
	assert(picker!=null and picker.item_count==24)
	picker.select(1)
	setup.find_child("AddReferenceRecipe",true,false).pressed.emit()
	await process_frame
	var order_editor=picker.get_window()
	assert(order_editor.name_input.text==catalogue.recipes[1].name)
	order_editor.confirmed.emit()
	var authored: Dictionary=JSON.parse_string(editor.source.text)
	assert(authored.orders.back().route==[0.0,1.0,2.0] and authored.orders.back().operation_minutes==[11.0,9.0,5.0])
	assert(authored.orders.back().recipe_snapshot.id==catalogue.recipes[1].id)
	print("PASS: 64 item records, 24 recipes shipped and paid, bad reference rejected, recipe added through Opening orders.")
	quit()
