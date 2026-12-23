extends "res://tests/test_case.gd"
## #207 criterion 1: a player names a product, sets what one needs, takes orders for it and plays the shift that makes it.
const Editor=preload("res://game/planner/scenario_product_editor.gd")
const OrdersEditor=preload("res://game/planner/scenario_parts_editor.gd")
const Product=preload("res://game/sim/custom_product.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Packs=preload("res://game/sim/content_pack.gd")

var game
var editor
var opener: Button

func run() -> void:
	if not isolated_profile(self): return
	refusals()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await design()
	print("PASS: a custom product is named and set within checked limits, its orders follow it, an order changed on its own stays changed, bad product data is refused, and a shift makes and delivers it (ACC-4310 to ACC-4312).")
	quit()

func gate() -> Dictionary:
	return {"id":"product-1","name":"Garden gate","material":0,"units":2,"price":500,"route":[0,1,1,2],"operation_minutes":[4,6,3,2]}

func with_gate() -> Dictionary:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.products=[gate()]
	var order: Dictionary={"product":{"id":"product-1","quantity":3},"due":200}
	Product.fill(order,gate())
	draft.orders=[order]
	return draft

func refusals() -> void:
	var draft: Dictionary=with_gate()
	assert(Scenario.parse(JSON.stringify(draft)).has("model"))
	assert(Product.most(gate())==36 and Product.most({"units":1,"price":60000,"operation_minutes":[1]})==1)
	for change in [["id",""],["id",3],["name"," "],["name","x".repeat(51)],["name",7],["material",3],["units",0],["units","2"],["units",{}],["price",-1],["price",100001],
		["setup",4],["route",[0,1]],["route",[]],["route","cut"],["operation_minutes",[4,6,3]],["operation_minutes",[4,6,3,0]],["operation_minutes",9],["workpiece",{"kg":0,"cm":1}],["script","x"]]:
		var broken: Dictionary=draft.duplicate(true)
		broken.products[0][change[0]]=change[1]
		assert(Scenario.parse(JSON.stringify(broken)).get("error","").begins_with("Product 1 "),str(change))
	for bad in ["gate",{},[3],range(17).map(func(i): return gate().merged({"id":"p%d" % i},true)),[gate(),gate()]]:
		var broken: Dictionary=draft.duplicate(true)
		broken.products=bad
		assert(Scenario.parse(JSON.stringify(broken)).has("error"),str(bad))
	for link in ["product-1",{"id":"gone","quantity":1},{"id":"product-1"},{"id":"product-1","quantity":0},{"id":"product-1","quantity":37},{"id":"product-1","quantity":1,"url":1},null]:
		var broken: Dictionary=draft.duplicate(true)
		broken.orders[0].product=link
		assert(Scenario.parse(JSON.stringify(broken)).get("error","").begins_with("Order 1 "),str(link))
	# In a pack the same checks apply, and an exported pack keeps the product.
	var pack: Dictionary={"format":Packs.FORMAT,"version":1,"id":"gates","name":"Gates","scenarios":[{"id":"one","name":"One","scenario":draft}]}
	assert(Packs.parse(JSON.stringify(pack)).pack.scenarios[0].scenario.products[0].name=="Garden gate")
	draft.products[0].name="res://x"
	assert(Packs.parse(JSON.stringify(pack)).has("error"))

func dialog(script: GDScript, button: String):
	opener=editor.find_child(button,true,false)
	opener.pressed.emit()
	return editor.get_children().filter(func(node): return is_instance_of(node,script) and not node.is_queued_for_deletion() and node.get_script()==script).back()

func press(window, key: String) -> void:
	window.find_child(key,true,false).pressed.emit()

func saved() -> Dictionary:
	return JSON.parse_string(editor.source.text)

func design() -> void:
	game.open_site_setup()
	await process_frame
	var setup: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	editor=setup.find_child("ProductSetup",true,false).get_parent().get_parent()
	var before: Array=saved().orders
	var products=dialog(Editor,"ProductSetup")
	assert(not products.due.visible and products.order_picker.item_count==1)
	products.name_input.text="Garden gate"
	products.units.value=2
	products.price.value=500
	products.steps.select(1)
	press(products,"AddAssembly")
	assert(products.route==[0,1,1,2])
	for minutes in [[0,4],[1,6],[2,3],[3,2]]:
		products.steps.select(minutes[0])
		products.steps.item_selected.emit(minutes[0])
		products.step_minutes.value=minutes[1]
	products.quantity.value=37
	press(products,"OrderProduct")
	assert(products.feedback.text=="One order holds at most 36 of this product." and products.draft.orders.size()==4,products.feedback.text)
	products.quantity.value=3
	products.order_due.value=200
	press(products,"OrderProduct")
	products.quantity.value=1
	press(products,"OrderProduct")
	assert(products.detail_note.text.contains(": 2."),products.detail_note.text)
	assert(saved().orders==before,"Nothing is written before Apply.")
	products.confirmed.emit()
	await process_frame
	var draft: Dictionary=saved()
	assert(draft.orders.slice(0,4)==before and draft.products.size()==1)
	assert(draft.orders[4]=={"product":{"id":"product-1","quantity":3.0},"due":200.0,"name":"Garden gate × 3","material":0.0,"units":6.0,"price":1500.0,"setup":0.0,"route":[0.0,1.0,1.0,2.0],"operation_minutes":[12.0,18.0,9.0,6.0]},str(draft.orders[4]))
	# One of its orders is changed on its own: it leaves the product. The other follows the next change.
	var orders=dialog(OrdersEditor,"OpeningOrdersSetup")
	orders.order_picker.select(5)
	orders.order_picker.item_selected.emit(5)
	assert(orders.detail_note.text.contains("made from one of your products"))
	orders.price.value=650
	orders.confirmed.emit()
	await process_frame
	assert(saved().orders[4].has("product") and not saved().orders[5].has("product"))
	products=dialog(Editor,"ProductSetup")
	assert(products.name_input.text=="Garden gate" and products.route==[0,1,1,2] and products.operation_minutes==[4,6,3,2])
	products.name_input.text="Tall gate"
	products.price.value=600
	products.confirmed.emit()
	await process_frame
	draft=saved()
	assert(draft.orders[4].name=="Tall gate × 3" and draft.orders[4].price==1800 and draft.orders[4].due==200 and draft.orders[5].name=="Garden gate" and draft.orders[5].price==650)
	# A change its order cannot carry is refused with the reason, and the draft stays as it was.
	products=dialog(Editor,"ProductSetup")
	products.units.value=40
	products.confirmed.emit()
	assert(products.feedback.text.contains("One order holds at most 2 of it") and saved()==draft,products.feedback.text)
	# Removing the only product keeps its orders.
	press(products,"RemoveProduct")
	assert(not products.tabs.visible and products.order_picker.item_count==0)
	products.confirmed.emit()
	await process_frame
	assert(not saved().has("products") and saved().orders[4].name=="Tall gate × 3" and not saved().orders[4].has("product"))
	editor.restore_draft(editor.undo_drafts,editor.redo_drafts,false)
	assert(saved().products[0].name=="Tall gate","Undo brings the product back.")
	# The shift with only the product's order makes and delivers it.
	draft=saved()
	draft.orders=[draft.orders[4]]
	editor.write_draft(draft)
	setup.confirmed.emit()
	await process_frame
	var job: Dictionary=game.model.s.jobs[0]
	assert(job.name=="Tall gate × 3" and job.units==6 and job.route==[0,1,1,2] and job.operation_minutes==[12,18,9,6] and job.price==1800)
	var stock: int=game.model.s.supply.stock[0]
	while not game.model.shift_ended(): game.model.tick()
	job=game.model.s.jobs[0]
	assert(job.status=="Delivered" and job.finished<=job.due and game.model.s.supply.stock[0]==stock-6 and game.model.validate_state(),str(job))
	# A route with other machines survives the Orders dialog.
	game.open_site_setup()
	await process_frame
	setup=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup" and not node.is_queued_for_deletion()).back()
	editor=setup.find_child("ProductSetup",true,false).get_parent().get_parent()
	draft=saved()
	draft.orders[0].route=[0,5,1,2]
	editor.write_draft(draft)
	orders=dialog(OrdersEditor,"OpeningOrdersSetup")
	assert(orders.route==[0,5,1,2] and orders.steps.get_item_text(1).contains(Scenario.Model.TYPES[5]),str(orders.route))
	game.queue_free()
	await process_frame
