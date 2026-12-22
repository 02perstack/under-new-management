extends "res://tests/test_case.gd"
## #325: a worker and a machine fill the same inspector card (and an order too), which shows only the actions available now and a
## short hint when nothing is selected.

const L=preload("res://game/ui/localization.gd")

var game

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func visible_actions() -> Array:
	return game.hud.machine_proxies.filter(func(button): return button.visible)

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
	var card: Control=hud.worker_card
	# The old Machine Inspector drawer is gone from view; its readout lives in the card.
	check(not hud.drawer_store.visible and card.is_ancestor_of(game.inspector),"the machine readout moved into the shared card")
	# Nothing selected: a hint, no disabled buttons.
	game.selected_station=-1
	game.set_floor_drawer("machine",false)
	game.refresh()
	await settle()
	check(card.visible and hud.card_kind=="empty" and hud.card_hint.visible,"with nothing selected the card shows a hint")
	check(visible_actions().is_empty(),"with nothing selected no machine action shows")
	check(hud.machine_proxies.all(func(button): return not (button.visible and button.disabled)),"no disabled action is shown")
	# A machine fills the card.
	game.selected_station=0
	game.set_floor_drawer("machine",false)
	game.refresh()
	await settle()
	var machine_name: String=L.t(game.model.station_name(game.model.s.stations[0]))
	check(card.visible and hud.card_kind=="machine" and hud.worker_name.text==machine_name,"a machine fills the card with its name: "+hud.worker_name.text)
	check(not game.inspector.is_visible_in_tree() and hud.worker_energy.visible and not hud.card_hint.visible,"the machine card shows its own readouts, not the drawer readout or the hint")
	var shown: Array=visible_actions()
	check(shown.size()>=4,"the machine card shows its available actions (%d)" % shown.size())
	for button in shown:
		check(button.icon!=null and not button.tooltip_text.is_empty(),"%s is an icon with a name on hover" % button.name)
		if button.has_meta("source"):
			var source: Button=button.get_meta("source")
			check(source.visible and not source.disabled,"%s shows only because its action is available" % button.name)
			check(button.text==source.text or button.tooltip_text.begins_with(source.text.strip_edges()),"%s names its action on hover" % button.name)
	check(not shown.any(func(button): return button.name=="InspectSafety"),"the safety stop action hides when there is no safety stop")
	# A long line wraps: it used to push the card, and Close with it, off the right edge.
	hud.worker_mood.text="Assembly · #02 Workshop module · Carrying to the next machine"
	await settle(4)
	check(card.get_global_rect().end.x<=1440.0,"a long work line keeps the card on the screen: "+str(card.get_global_rect()))
	# A proxy runs the real action.
	var ran: Array=[false]
	var queue: Button=hud.machine_proxies.filter(func(button): return button.name=="InspectOrders").front()
	game.station_queue_button.pressed.connect(func(): ran[0]=true, CONNECT_ONE_SHOT)
	queue.pressed.emit()
	await settle()
	check(ran[0],"the queue icon runs the machine's Work queue action")
	game.report_panel.hide()
	# A worker replaces the machine in the same card.
	game.select_worker(0)
	await settle()
	check(card.visible and hud.card_kind=="worker" and hud.worker_name.text==str(game.model.s.workers[0].name),"selecting a worker replaces the machine in the same card")
	check(hud.worker_energy.visible and not game.inspector.is_visible_in_tree() and not hud.machine_actions.visible,"the worker card shows the worker's readouts and actions only")
	check(hud.worker_buttons.all(func(button): return button.icon!=null),"worker actions carry icons")
	# Selecting a machine again replaces the worker; Close clears it.
	game.selected_station=0
	game.set_floor_drawer("machine",false)
	game.refresh()
	await settle()
	check(hud.card_kind=="machine" and hud.worker_name.text==machine_name,"selecting a machine replaces the worker")
	hud.machine_proxies.back().pressed.emit()
	await settle()
	check(not card.visible and game.selected_station==-1 and game.active_drawer.is_empty(),"Close hides the card and clears the selection")
	# An order fills the same card when no worker or machine is selected.
	game.inspect_order(0)
	game.report_panel.hide()
	game.refresh()
	await settle()
	var job: Dictionary=game.model.s.jobs[0]
	check(card.visible and hud.card_kind=="order" and hud.worker_name.text.begins_with("#01"),"inspecting an order fills the card: "+hud.worker_name.text)
	check(hud.worker_role.text.contains("due minute %d" % int(job.due)) and not hud.card_hint.visible and not hud.worker_buttons[0].get_parent().visible,"the order card shows its due time, not worker or machine parts")
	check(visible_actions().size()==1 and visible_actions()[0].name=="InspectClose","the order card offers only Close")
	game.select_worker(0)
	await settle()
	check(hud.card_kind=="worker" and game.inspected_order==-1,"selecting a worker replaces the order for good")
	game.inspect_order(0)
	game.report_panel.hide()
	game.refresh()
	await settle()
	hud.machine_proxies.back().pressed.emit()
	await settle()
	check(not card.visible and game.inspected_order==-1,"Close clears the order card")
	if failures.is_empty():
		print("PASS: a worker and a machine fill the same inspector card, which shows only available actions as icons with names on hover and a hint when nothing is selected.")
	quit(1 if not failures.is_empty() else 0)
