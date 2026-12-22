extends "res://tests/test_case.gd"
const Scenario=preload("res://game/sim/scenario_io.gd")
const Inventory=preload("res://game/sim/item_inventory.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const InventoryUI=preload("res://game/ui/item_inventory_ui.gd")
const PATH="res://Training/revisioned-parts.json"

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var source=FileAccess.get_file_as_string(PATH)
	assert(game.start_workplace_case(source).is_empty())
	var model=game.model
	var ghost=game.ghost
	for minute in 6:
		model.tick()
		ghost.tick()
	assert(model.s.jobs[0].status=="Backlog" and model.material_shortage(model.s.jobs[0])=="DRIVE@2")
	assert(model.s.item_inventory["HARNESS@1"].stock==4,"No partial issue when a different BOM line is short")
	game.open_inventory()
	var button: Button=game.inventory_panel.find_child("ItemInventory",true,false)
	assert(button.visible)
	button.pressed.emit()
	await process_frame
	var dialog: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Revisioned parts inventory")[0]
	var picker: OptionButton=dialog.find_children("*","OptionButton",true,false)[0]
	for index in picker.item_count:
		if picker.get_item_text(index).begins_with("DRIVE rev 2 "): picker.select(index)
	var before: float=model.s.cash
	dialog.confirmed.emit()
	await process_frame
	assert(model.s.cash==before-52 and model.s.item_inventory["DRIVE@2"].received==0)
	assert(model.s.supply.incoming[0].sku=="DRIVE@2")
	game.save_game(0,"Parts truck inbound")
	game.load_game(0)
	model=game.model
	ghost=game.ghost
	assert(model.s.supply.incoming[0].sku_order==1)
	var saw_handler=false
	while not game.Model.Receiving.ready(model.s.supply.receiving.dock,model.s.minute) and model.s.minute<80:
		model.tick()
		ghost.tick()
		if model.s.supply.receiving.has("handler"): saw_handler=true
	assert(saw_handler and game.Model.Receiving.ready(model.s.supply.receiving.dock,model.s.minute))
	game.show_receiving()
	game.session_panels.primary_action.pressed.emit()
	await process_frame
	var receipt_dialog: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Check in shipment")[0]
	receipt_dialog.confirmed.emit()
	await process_frame
	assert(model.s.supply.receiving.receipts[0].sku_held_lot==1 and model.s.item_inventory["DRIVE@2"].received==1)
	assert(model.s.item_inventory["DRIVE@2"].held==1)
	assert(Inventory.receive(model,"DRIVE@2",2).contains("Truck arrival"))
	var deadline: int=model.s.minute+65
	while not game.Model.Receiving.ready(model.s.supply.receiving.dock,model.s.minute) and model.s.minute<deadline:
		model.tick()
		ghost.tick()
	assert(model.check_in_delivery(2,0).begins_with("Checked in"))
	assert(model.s.item_inventory["DRIVE@2"].held==3)
	InventoryUI.open_lot_controls(func(): return game.model,game.set_status,game,"DRIVE@2")
	await process_frame
	var return_dialog: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="DRIVE rev 2 stock lots")[0]
	var return_before: float=model.s.cash
	return_dialog.custom_action.emit("return")
	await process_frame
	var returned: Dictionary=model.s.item_inventory["DRIVE@2"].lots[2]
	assert(returned.stage=="returned" and returned.returned==2 and returned.return_credit==104)
	assert(model.s.cash==return_before+104 and model.s.item_inventory["DRIVE@2"].held==1)
	assert(Inventory.return_lot(model,"DRIVE@2",2).begins_with("Select"))
	assert(model.s.cash==return_before+104 and model.validate_state())
	model.tick()
	ghost.tick()
	assert(model.s.jobs[0].status=="Backlog" and model.validate_state())
	game.save_game(0,"Held revision")
	assert(game.read_slot(0).current.item_inventory["DRIVE@2"].held==1)
	game.open_inventory()
	button.pressed.emit()
	await process_frame
	dialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Revisioned parts inventory")[0]
	picker=dialog.find_children("*","OptionButton",true,false)[0]
	for index in picker.item_count:
		if picker.get_item_text(index).begins_with("DRIVE rev 2 "): picker.select(index)
	assert(Inventory.move_lot(model,"DRIVE@2",1).contains("released"))
	dialog.custom_action.emit("lots")
	await process_frame
	var lots: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="DRIVE rev 2 stock lots")[0]
	lots.find_children("*","OptionButton",true,false)[0].select(1)
	lots.custom_action.emit("release")
	await process_frame
	assert(model.s.item_inventory["DRIVE@2"].held==0)
	assert(model.s.item_inventory["DRIVE@2"].lots[1].stage=="intake")
	assert(model.material_shortage(model.s.jobs[0])=="DRIVE@2")
	InventoryUI.open_lot_controls(func(): return game.model,game.set_status,game,"DRIVE@2")
	await process_frame
	lots=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="DRIVE rev 2 stock lots")[0]
	lots.find_children("*","OptionButton",true,false)[0].select(1)
	lots.confirmed.emit()
	await process_frame
	assert(model.s.item_inventory["DRIVE@2"].lots[1].stage=="moving")
	game.save_game(0,"Parts moving")
	game.load_game(0)
	model=game.model
	ghost=game.ghost
	assert(model.s.item_inventory["DRIVE@2"].lots[1].stage=="moving")
	var ready: int=model.s.item_inventory["DRIVE@2"].lots[1].ready
	while model.s.minute<ready:
		model.tick()
		ghost.tick()
	var order: Dictionary=model.s.jobs[0]
	assert(order.item_issues=={"DRIVE@2":3,"DRIVE-ALT@2":1,"HARNESS@1":4})
	assert(order.item_lot_issues["DRIVE@2"]==[{"id":0,"units":2},{"id":1,"units":1}])
	assert(order.trace.any(func(line): return line.contains("DRIVE@2 from lot 2")))
	assert(not ghost.s.jobs[0].has("item_issues") and model.s.item_inventory["DRIVE@1"].stock==12)
	assert(model.s.supply.stock[1]==0 and model.validate_state())
	var malformed=model.s.duplicate(true)
	malformed.jobs[0].item_issues["DRIVE@2"]=2
	assert(not Validation.check_state(malformed))
	malformed=model.s.duplicate(true)
	malformed.item_inventory["DRIVE@2"].lots[2].return_credit+=1
	assert(not Validation.check_state(malformed))
	malformed=model.s.duplicate(true)
	malformed.jobs[0].item_lot_issues["DRIVE@2"][1].id=0
	assert(not Validation.check_state(malformed))
	game.save_game(0,"Revisioned BOM")
	game.load_game(0)
	model=game.model
	assert(model.s.jobs[0].item_issues==order.item_issues and model.s.jobs[0].recipe_snapshot.revision==2)
	while not model.shift_ended(): model.tick()
	assert(model.s.jobs[0].get("paid_at",-1)>=model.s.jobs[0].finished and model.s.jobs[0].finished>0)
	assert(model.s.jobs[0].get("dispatched_at",-1)>=0)
	assert(model.s.jobs[0].trace.any(func(line): return line.contains("began loading")))
	assert(model.validate_state())
	print("PASS: revision shortage, lot receiving and inspection, routed putaway through save/reload, FIFO issue and reconciliation, Ghost isolation and payment.")
	quit()
