extends SceneTree

const Compare=preload("res://game/ui/ghost_plan_compare.gd")
const GhostVariants=preload("res://game/sim/ghost_variants.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json")).is_empty())
	var opening=game.opening_shift.duplicate(true)
	for index in [0,1]:
		var prediction="Early stock with high-value priority should protect the control module."
		game.show_report()
		await note(game,"Record prediction","Prediction",prediction)
		game.report_panel.hide()
		game.material_buttons[1].pressed.emit()
		var due=game.model.copy_model()
		game.policy_button.pressed.emit()
		var high=game.model.copy_model()
		var comparison=Compare.new()
		game.add_child(comparison)
		comparison.setup(game)
		comparison.popup_centered()
		var before_comparison: Dictionary=game.model.s.duplicate(true)
		comparison.run_comparison(game.ghost,[{"name":"Buy early / due date","model":due},{"name":"Buy early / high value","model":high}],160)
		for frame in 120:
			if not comparison.active: break
			await process_frame
		assert(not comparison.active and comparison.result.plans.size()==2)
		assert(game.model.s==before_comparison,"passive workshop updates must not mutate the live state captured for adoption")
		assert(not game.workshop_guide.prediction_available(),"operating changes still close predictions without mutating the comparison baseline")
		assert(game.model.s==before_comparison,"checking prediction availability is a pure observation")
		comparison.adopt_picker.select(index)
		comparison.adopt_button.pressed.emit()
		await process_frame
		dialog(comparison,"Adopt factory plan").confirmed.emit()
		await process_frame
		assert(GhostVariants.normalize(game.opening_shift.duplicate(true))==GhostVariants.normalize(opening.duplicate(true)))
		assert(game.model.s.policy==["Due date","High value"][index] and game.ghost.s.policy=="Due date",game.status.text)
		game.show_report()
		assert(game.model.s.workshop_guide.notes.prediction==prediction,"adoption preserves the pre-intervention prediction")
		await note(game,"Record decision rationale","Decision",["I bought early and retained due date to protect earlier promises.","I bought early and prioritized the control module, accepting a guard batch risk."][index])
		game.report_panel.hide()
		await advance(game,160)
		assert(game.read_slot(3).current.plan_adoption.has("observed_cash"))
		game.load_game(3)
		assert(game.model.s.minute==160 and game.model.s.plan_adoption.observed_cash==game.model.s.plan_adoption.expected_cash)
		assert(game.model.s.plan_adoption.observed_on_time==game.model.s.plan_adoption.expected_on_time)
		await advance(game)
		assert(game.session_ended() and game.model.s.jobs[0].finished==[210,122][index])
		var follow_up="Check the rush promise and displaced guard batch at the next shift review."
		await note(game,"Record outcome and follow-up","Debrief",follow_up)
		await score(game,"Score the rush exercise",[2,2,1,2])
		game.load_game(3)
		game.show_report()
		var result=await export_record(game,"Export rush assessment","rush-%d.json" % index)
		assert(result.orders[0].finished==[210,122][index] and result.orders[0].due==190)
		assert(result.notes.decision.contains("bought early") and result.notes.debrief==follow_up)
		assert(result.notes.prediction==prediction,"export preserves the original prediction through adoption and save/load")
		assert(result.assumptions.orders=="assumption" and result.rubric==[2,2,1,2])
		assert(result.plan_adoption.observed_cash==result.plan_adoption.expected_cash)
		print("RUSH_EXPORT ",JSON.stringify(result))
		if index==0:
			game.report_replay.pressed.emit()
			await process_frame
			assert(game.model.s.minute==0 and game.model.s.policy=="Due date")
			assert(game.model.s.supply.incoming.is_empty() and not game.model.s.has("plan_adoption"))
	button(game,"Transfer exercise - The revised ETA").pressed.emit()
	dialog(game,"Start The revised ETA?").confirmed.emit()
	await process_frame
	assert(game.model.s.workplace.name=="The revised ETA")
	game.material_buttons[1].pressed.emit()
	game.policy_button.pressed.emit()
	await advance(game)
	assert(game.session_ended() and game.model.s.jobs.size()==4)
	await note(game,"Record transfer rationale","Decision","I bought electrical stock early and prioritized higher-value promises through the ETA disruption.")
	await note(game,"Record transfer follow-up","Debrief","Check finished minutes against the revised commitments and compare another supplier.")
	await score(game,"Score the transfer exercise",[1,2,2,2])
	game.load_game(3)
	game.show_report()
	var transfer=await export_record(game,"Export transfer assessment","rush-transfer.json")
	assert(transfer.original_case=="The Rush Order" and transfer.transfer_case=="The revised ETA")
	assert(transfer.original_evidence.orders[0].finished==122 and transfer.transfer_orders.size()==4)
	assert(transfer.transfer_scores==[1,2,2,2] and transfer.transfer_notes.has("debrief"))
	assert(transfer.transfer_assumptions.timeline=="assumption")
	print("TRANSFER_EXPORT ",JSON.stringify(transfer))
	print("PASS: Rush comparison, losing and winning adoption, follow-up restoration, replay, reports and transfer")
	quit()

func advance(game, target: int=-1) -> void:
	game.set_speed(60)
	if not game.running: game.play_button.pressed.emit()
	for frame in 700:
		if game.session_ended() or (target>=0 and game.model.s.minute>=target): break
		if not game.running: game.play_button.pressed.emit()
		game._process(game.SECONDS_PER_TICK / 60.0)
		await process_frame

func button(game, label: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text==label: return child
	assert(false,"Missing report button "+label)
	return null

func dialog(game, title: String) -> ConfirmationDialog:
	for child in game.get_children():
		if child is ConfirmationDialog and child.title==title: return child
	assert(false,"Missing dialog "+title)
	return null

func note(game, label: String, title: String, value: String) -> void:
	button(game,label).pressed.emit()
	var popup=dialog(game,title)
	popup.get_child(0).get_child(1).text=value
	popup.confirmed.emit()
	await process_frame

func score(game, label: String, scores: Array) -> void:
	button(game,label).pressed.emit()
	var popup=dialog(game,"Score the exercise")
	var index=0
	for field in popup.get_child(0).get_children():
		if field is SpinBox:
			field.value=scores[index]
			index+=1
	popup.confirmed.emit()
	await process_frame

func export_record(game, label: String, filename: String) -> Dictionary:
	button(game,label).pressed.emit()
	var dialogs=game.find_children("*","FileDialog",true,false)
	assert(dialogs.size()==1)
	var path=ProjectSettings.globalize_path("user://"+filename)
	dialogs[0].file_selected.emit(path)
	await process_frame
	return GhostVariants.normalize(JSON.parse_string(FileAccess.get_file_as_string(path)))




