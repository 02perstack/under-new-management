extends "res://tests/test_case.gd"

const FIXTURE="res://Training/night-shift-fabrication.json"
const SLOT=2

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var result: String=game.start_workplace_case(FileAccess.get_file_as_string(FIXTURE))
	assert(result.is_empty(),result)
	game.play_button.pressed.emit()
	for tick in range(12): game._process(game.SECONDS_PER_TICK)
	game.play_button.pressed.emit()
	assert(not game.running and game.model.s.minute==12)
	game.focus_station(0)
	assert(not game.handover_button.visible and game.model.station_activity(0)=="Interrupted","G-052: cover is not offered while nobody can take it")
	var progress: int=game.model.s.workers[0].remaining
	game.handover_button.pressed.emit()
	assert(game.model.s.workers[0].remaining==progress and game.status.text.contains("No available"))
	game.play_button.pressed.emit()
	for tick in range(8): game._process(game.SECONDS_PER_TICK)
	game.play_button.pressed.emit()
	assert(game.handover_button.visible,"it is once somebody can")
	game.handover_button.pressed.emit()
	assert(game.model.s.stations[0].busy==1 and game.model.s.workers[1].remaining==progress)
	game.save_game(SLOT,"Calendar handover integration")
	var saved: Dictionary=game.read_slot(SLOT)
	assert(saved.get("name")=="Calendar handover integration" and not saved.recovered)
	var live_model=game.model
	game.load_game(SLOT)
	assert(game.model!=live_model and game.model.s.minute==20)
	assert(game.model.s.workers[1].remaining==progress and game.ghost.s.stations[0].busy==0)
	var plan=game.model.copy_model()
	var baseline=game.ghost.copy_model()
	game.speed_picker.select(3)
	game.speed_picker.item_selected.emit(3)
	game.play_button.pressed.emit()
	for frame in range(118): game._process(1.0/20.0)
	while plan.s.minute<game.model.s.minute:
		plan.tick()
		baseline.tick()
	assert(game.model.s.minute>=960 and game.model.s.minute<1000)
	assert(game.model.calendar_snapshot().weekday=="Tuesday")
	assert(game.model.s==plan.s and game.ghost.s==baseline.s,"60x and one-minute stepping must match.")
	for frame in range(20):
		if game.model.s.jobs[0].finished>=0: break
		game._process(1.0/20.0)
	assert(game.model.s.jobs[0].finished>=960)
	game.play_button.pressed.emit()
	plan=game.model.copy_model()
	baseline=game.ghost.copy_model()
	assert(game.next_scheduled_order()==7205)
	game.game_menu.get_popup().id_pressed.emit(7)
	assert(game.running and game.advance_until==7205)
	for frame in range(1100):
		if not game.running: break
		game._process(1.0/60.0)
	assert(not game.running and game.advance_until==-1 and game.model.s.minute==7205)
	while plan.s.minute<7205:
		plan.tick()
		baseline.tick()
	assert(game.model.s==plan.s and game.ghost.s==baseline.s,"Fast-forward must follow the normal minute-by-minute rules.")
	assert(game.model.calendar_snapshot().weekday=="Saturday")
	assert(game.model.s.jobs[1].status!="Scheduled")
	assert(game.model.s.supply.receiving.dock.unloaded_at==7207)
	assert(game.read_slot(3).current.minute==7205)
	game.speed_picker.select(0)
	game.speed_picker.item_selected.emit(0)
	game.play_button.pressed.emit()
	for minute in range(2): game._process(game.SECONDS_PER_TICK)
	game.play_button.pressed.emit()
	game.receiving_button.pressed.emit()
	var receipt_button: Button=null
	for child in game.find_children("*","Button",true,false):
		if child.text.contains("Check in unloaded") and child.is_visible_in_tree(): receipt_button=child
	assert(receipt_button!=null and receipt_button.is_visible_in_tree())
	receipt_button.pressed.emit()
	var receipt: ConfirmationDialog=null
	for child in game.get_children():
		if child is ConfirmationDialog and child.title=="Check in shipment": receipt=child
	assert(receipt!=null)
	receipt.confirmed.emit()
	assert(game.model.s.supply.receiving.receipts[0].checked_at==7207 and game.model.s.supply.stock[0]==2)
	await process_frame
	game.speed_picker.select(3)
	game.speed_picker.item_selected.emit(3)
	game.play_button.pressed.emit()
	for frame in range(50):
		if not game.running: break
		game._process(1.0/20.0)
	assert(game.session_ended() and game.model.s.minute==7500)
	assert(game.model.s.jobs[1].finished>=7207 and game.model.s.jobs[1].finished<=7330)
	print("PASS: Night Shift UI controls, staffed handover, actual save/reload, midnight and Saturday fast-forward parity, dock check-in, and final delivery.")
	await process_frame
	game.queue_free()
	await process_frame
	quit()
