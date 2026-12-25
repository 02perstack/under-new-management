extends "res://tests/test_case.gd"
const Simulation=preload("res://game/sim/simulation.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	for difficulty in [2,1]:
		game.shell.open_campaign()
		var menu: VBoxContainer=game.shell.menu_box
		menu.get_node("Sites").get_child(0).pressed.emit()
		var picker: OptionButton=menu.get_node("Difficulty")
		picker.select(difficulty)
		picker.item_selected.emit(difficulty)
		menu.get_node("Launch").pressed.emit()
		assert(game.model.s.business.difficulty==difficulty and game.model.s.stations.is_empty())
		var opening_cash: float=game.model.s.cash
		game.open_inventory()
		# Over-purchase with the supplier whose lot price leaves less than one shift of wages
		# from this opening cash (Economy for Hard, Express for Standard).
		var supplier: int=2
		var payroll: float=game.model.wage_per_minute()*game.model.SHIFT_LENGTH
		for candidate in [2,0,1]:
			if fmod(opening_cash,float(game.model.material_quote(0,candidate)))<payroll:
				supplier=candidate
				break
		game.supplier_picker.select(supplier)
		game.supplier_picker.item_selected.emit(supplier)
		var order: Button=game.material_buttons[0]
		var quote: int=game.model.material_quote(0,game.supplier_picker.selected)
		while game.model.s.cash>=quote: order.pressed.emit()
		assert(game.model.s.cash>=0 and game.model.s.cash<440)
		assert(game.model.s.supply.spend>0)
		run_shift(game)
		assert(game.model.shift_ended() and game.model.s.cash<0 and game.model.on_time()==0)
		var opening: String="THE BUSINESS HAS FAILED" if difficulty==2 else "CASH SHORTFALL"
		assert(game.report_text.text.begins_with(opening))
		assert(report_button(game,"Continue to next shift")==null)
		assert(report_button(game,"Load an earlier save")!=null)
		game.load_game(3)
		game.show_report()
		assert(game.report_text.text.begins_with(opening))
		if difficulty==2:
			assert(not game.report_text.text.contains("next shift") and game.session_panels.primary_action.text=="Replay from shift opening" and report_button(game,"Start a new campaign")!=null)
			assert(game.model.campaign_cash_blocker()=="closed")
			var replay=report_button(game,"Replay from shift opening")
			assert(replay!=null)
			replay.pressed.emit()
			replay_prompt(game).canceled.emit()
			await process_frame
			assert(game.model.s.cash<0 and game.model.shift_ended())
			replay.pressed.emit()
			replay_prompt(game).confirmed.emit()
			await process_frame
			assert(game.model.s.minute==0 and game.model.s.cash==opening_cash)
			assert(game.model.s.supply.spend==0 and game.ghost.s==game.model.s)
			run_shift(game)
			assert(game.model.s.cash>0 and game.model.s.business.shift==1)
			print("PASS: Hard empty site over-purchase, cash-shortfall result, save/restore, cancel replay and alternative solvent retry.")
		else:
			assert(game.model.campaign_cash_blocker()=="bridge")
			assert(game.session_panels.primary_action.text=="Request emergency bridge")
			game.session_panels.primary_action.pressed.emit()
			assert(game.model.s.cash>0 and game.model.s.business.bridge_used and game.model.s.business.bridge_due==Simulation.BRIDGE_AMOUNT)
			assert(not game.report_text.text.begins_with("CASH SHORTFALL"))
			print("PASS: Standard campaign shortfall report offers accounted one-time bridge funding.")
		var advance=report_button(game,"Continue to next shift")
		assert(advance!=null)
		# #1211: the end-of-shift status line names the report's enabled button, not Restart.
		# On an empty floor that button is Next shift: place the missing machines, and Continue stays below it.
		assert(game.hud.shift_complete_message().contains("orange button") and game.session_panels.primary_action.text=="Next shift: place the missing machines" and not advance.disabled)
		advance.pressed.emit()
		assert(game.model.s.business.shift==2 and game.ghost.s==game.model.s)
	quit()

func run_shift(game) -> void:
	game.speed_picker.select(3)
	game.speed_picker.item_selected.emit(3)
	game.play_button.pressed.emit()
	# The first Run on an empty campaign floor only points to Build; the second runs the shift.
	if not game.running: game.play_button.pressed.emit()
	for frame in 40:
		if game.session_ended(): break
		if not game.running: game.play_button.pressed.emit() # the clock stops once when the money runs out (G-104)
		game._process(game.SECONDS_PER_TICK)
	assert(game.session_ended())

func report_button(game, label: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text==label: return child
	return null

func replay_prompt(game) -> ConfirmationDialog:
	for child in game.get_children():
		if child is ConfirmationDialog and child.title=="Replay the same starting conditions?": return child
	return null

