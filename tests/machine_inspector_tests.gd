extends "res://tests/test_case.gd"
## #299: clicking a machine shows its name, state, health, the process it runs and how far through, and any
## issue with the emergency's description, in the shared inspector, in English and Spanish.

const L=preload("res://game/ui/localization.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")

var game

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func select_machine(index: int) -> void:
	game.selected_station=index
	game.set_floor_drawer("machine",false)
	game.refresh()
	await settle()

func maintain() -> Button:
	return game.hud.machine_actions.get_node("InspectMaintain")

## The visible report button with this caption, or null.
func link(caption: String) -> Button:
	for node in game.report_panel.find_children("*","Button",true,false):
		if node.text==caption and node.is_visible_in_tree() and not node.is_queued_for_deletion(): return node
	return null

func press(button: Button, what: String) -> bool:
	check(button!=null and button.visible and not button.disabled,"the player can press "+what)
	if button==null: return false
	button.pressed.emit()
	await settle(6)
	return true

## #1352: the Functioning shop's player path from a breakdown, through the spare part, to a preventive service.
func repair_and_service() -> void:
	var model=game.model
	await select_machine(0)
	check(maintain().text=="Repair…","a broken machine's card names the repair action: "+maintain().text)
	if not await press(maintain(),"Repair on the card"): return
	if not await press(link("Order a spare part"),"Order a spare part on the board"): return
	var spare: Button=game.warehouse_inventory_button.get_parent().get_node("SparePartButton")
	check(spare.text==L.f("Order spare part · %s · %s",[L.money(model.SPARE_COST),L.duration(model.SUPPLY_LEAD)]) and game.hud_panels.main.inventory_panel.get_global_rect().encloses(spare.get_global_rect()),"the first view of the Stock Terminal shows the spare part and its cost")
	var cash: int=model.s.cash
	if not await press(spare,"the spare-part purchase"): return
	check(spare.disabled and model.s.cash==cash-model.SPARE_COST,"one order is charged and a second cannot be placed")
	for minute in model.SUPPLY_LEAD+1: model.tick()
	if not await press(game.inventory_panel.find_child("InventoryBack",true,false),"Back"): return
	if not await press(link("Start repair · 1 spare part"),"Start repair"): return
	for minute in 120:
		if not model.s.stations[0].broken: break
		model.tick()
	check(not model.s.stations[0].broken,"the delivered part repairs the machine")
	var idle: int=-1
	for index in range(1,model.s.stations.size()):
		if model.station_available(model.s.stations[index]): idle=index
	check(idle>=0,"a machine is idle for service")
	if idle<0: return
	game.report_panel.hide()
	game.inspector_history.clear()
	await select_machine(idle)
	check(maintain().text=="Maintenance…","a working machine's card names the maintenance action: "+maintain().text)
	if not await press(maintain(),"Maintenance on the card"): return
	if not await press(link(L.f("Service now · %s",[L.money(model.SERVICE_COST)])),"Service now"): return
	check(model.s.stations[idle].get("service_left",0)==model.SERVICE_TIME,"the preventive service starts at once")
	game.report_panel.hide()
	game.inspector_history.clear()

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	var hud=game.hud
	var model=game.model
	# Health from wear, with the service point it counts down to.
	await select_machine(0)
	var station: Dictionary=model.s.stations[0]
	var health: int=clampi(100-roundi(100.0*int(station.get("wear",0))/model.SERVICE_INTERVAL),0,100)
	check(hud.card_kind=="machine" and hud.worker_name.text==L.t(model.station_name(station)),"a clicked machine fills the inspector with its name")
	check(hud.worker_role.text.begins_with(L.f("Machine · %s","")),"the subtitle gives the machine's state: "+hud.worker_role.text)
	check(hud.worker_energy.text.begins_with(L.f("Health %d%% · service due in %s",[health,L.duration(model.SERVICE_INTERVAL-int(station.get("wear",0)))])) and is_equal_approx(hud.worker_energy_bar.value,health),"health reads from wear: "+hud.worker_energy.text)
	check(not game.inspector.is_visible_in_tree() and hud.worker_now.tooltip_text.contains(model.station_name(station)),"the full drawer readout stays on hover over the cause line")
	# The process it runs now and how far through.
	var running: int=-1
	for minute in 240:
		model.tick()
		for index in model.s.stations.size():
			var busy: int=int(model.s.stations[index].busy)
			if busy>=0 and model.s.workers[busy].task=="Processing" and int(model.s.workers[busy].remaining)<int(model.s.workers[busy].get("processing_total",0)):
				running=index
		if running>=0: break
	check(running>=0,"a machine starts processing within four hours")
	if running>=0:
		await select_machine(running)
		var worker: Dictionary=model.s.workers[model.s.stations[running].busy]
		var job: Dictionary=model.s.jobs[worker.job]
		var total: int=int(worker.processing_total)
		var done: int=total-int(worker.remaining)
		check(hud.worker_mood.text.contains("#%02d" % (int(job.id)+1)) and hud.worker_mood.text.ends_with("%d of %dm" % [done,total]),"the inspector names the order and how far through it is: "+hud.worker_mood.text)
		check(hud.worker_mood_bar.visible and absf(hud.worker_mood_bar.value-100.0*done/total)<=1.0,"a bar shows the process's progress (%.1f, %d of %d)" % [hud.worker_mood_bar.value,done,total])
		check(hud.worker_mood.text.begins_with(L.t(Catalogue.STAGE_NAMES[int(job.stage)])),"the inspector names the process running")
		check(String(hud.worker_mood_bar.get("accessibility_name"))==hud.worker_mood.text and String(hud.worker_energy_bar.get("accessibility_name"))==hud.worker_energy.text,"each bar carries its reading for a screen reader")
	# An idle machine says so, with its queue.
	var idle: int=-1
	for index in model.s.stations.size():
		if int(model.s.stations[index].busy)<0: idle=index
	if idle>=0:
		await select_machine(idle)
		check(hud.worker_mood.text.begins_with(L.f("No work running · %d waiting",0).split("·")[0]) and not hud.worker_mood_bar.visible,"an idle machine says no work is running: "+hud.worker_mood.text)
	# A breakdown shows as the issue, with what is needed.
	station=model.s.stations[0]
	station.broken=true
	station.service_left=0
	await select_machine(0)
	check(hud.worker_energy.text==L.t("Broken · a spare part is needed") and is_equal_approx(hud.worker_energy_bar.value,0.0),"a broken machine reads as broken, with a spare part needed")
	check(hud.worker_notice_box.visible and not hud.worker_notice.text.is_empty(),"the breakdown shows in the issue line: "+hud.worker_notice.text)
	# Escape and a click on empty floor close the inspector.
	var escape=InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape)
	await settle()
	check(not hud.worker_card.visible and not game.shell.is_open(),"Escape closes the machine inspector without opening the pause menu")
	game.select_worker(0)
	await settle()
	root.push_input(escape.duplicate())
	await settle()
	check(not hud.worker_card.visible and game.selected_worker<0 and not game.shell.is_open(),"Escape closes a worker's card before it would pause")
	await select_machine(0)
	var empty: Vector2i=Vector2i(-1,-1)
	for x in range(1,model.site_width()-1):
		for y in range(1,model.site_height()-1):
			var cell=Vector2i(x,y)
			if empty.x<0 and model.floor_has(cell) and game.floor_camera.stacked_objects(cell).is_empty() and model.s.stations.all(func(st): return not cell in model.station_cells(st)) and model.s.workers.all(func(w): return model.cell_vec(w.cell)!=cell) and game.inventory_surface.zone_at(cell).is_empty():
				empty=cell
	check(empty.x>=0,"the floor has an empty tile to click")
	if empty.x>=0:
		game.floor_camera.activate_floor_tile(empty)
		await settle()
		check(not hud.worker_card.visible and game.selected_station<0 and game.active_drawer.is_empty(),"a click on empty floor closes the machine inspector")
	await select_machine(0)
	await repair_and_service()
	await select_machine(0)
	model.s.stations[0].broken=true
	# Spanish.
	L.select_locale("es")
	game.refresh()
	await settle()
	check(hud.worker_role.text.begins_with("Máquina · ") and hud.worker_energy.text==L.t("Broken · a spare part is needed") and hud.worker_energy.text!="Broken · a spare part is needed","the machine details read in Spanish: %s / %s" % [hud.worker_role.text,hud.worker_energy.text])
	check(maintain().text=="Reparar…","the repair action is captioned in Spanish: "+maintain().text)
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: a clicked machine shows its name, state, health, process and progress, and any issue in the shared inspector, with bar readings for screen readers and in Spanish.")
	quit(1 if not failures.is_empty() else 0)
