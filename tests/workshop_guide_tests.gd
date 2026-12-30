extends SceneTree

const GuideState=preload("res://game/sim/workshop_guide_state.gd")
const L=preload("res://game/ui/localization.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const AWAY="res://Training/first-shift-away.json"

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	call_deferred("verify")

func verify() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await verify_first_shift(game)
	await verify_prediction_integrity(game)
	await verify_misconception(game)
	await verify_upgrade_trial(game)
	await verify_changeover_practice(game)
	var opening=FileAccess.get_file_as_string(AWAY)
	assert(game.start_workplace_case(opening).is_empty())
	var guide=game.workshop_guide
	assert(guide.guide().kind==GuideState.FIRST_SHIFT_AWAY)
	assert(game.opening_shift.workshop_guide.notes.is_empty() and game.ghost.s.workshop_guide.notes.is_empty())
	await process_frame
	assert(guide.visible and guide.note_button.text=="Record prediction")
	await spanish_card(guide,"No hay kits eléctricos disponibles.","Registrar la predicción")
	guide.note_button.pressed.emit()
	var dialog=find_dialog(game,"Prediction")
	assert(dialog!=null)
	var entry=dialog.get_child(0).get_child(1)
	entry.text="Delegate $1,600 so the lead can buy kits while the owner is away."
	dialog.confirmed.emit()
	await process_frame
	assert(guide.guide().notes.has("prediction") and game.ghost.s.workshop_guide.notes.is_empty())
	assert(guide.note_button.text=="Record decision")
	game.model.s.business.lead=2
	game.model.change_purchase_limit()
	game.model.change_purchase_limit()
	guide.note_button.pressed.emit()
	dialog=find_dialog(game,"Decision")
	dialog.get_child(0).get_child(1).text="Give Ren the purchase limit to protect the electrical orders."
	dialog.confirmed.emit()
	await process_frame
	game.running=true
	game.speed=12
	for frame in range(40):
		game._process(0.2)
		if not game.running: break
	assert(game.model.s.minute==72 and game.ghost.s.minute==72 and not game.running,"Outage pause fires even during fast-forward.")
	await process_frame
	assert(guide.heading.text=="Assembly outage" and guide.note_button.text=="Record recovery")
	await spanish_card(guide,"El montaje está parado hasta las 09:32.","Registrar la recuperación")
	guide.note_button.pressed.emit()
	dialog=find_dialog(game,"Recovery")
	dialog.get_child(0).get_child(1).text="Watch the Assembly queue and keep kit purchasing delegated."
	dialog.confirmed.emit()
	await process_frame
	var stored=JSON.parse_string(JSON.stringify(game.model.s))
	assert(SaveValidation.check_state(stored),"Recorded notes survive save validation.")
	assert(SaveValidation.normalize(stored).workshop_guide.notes==guide.guide().notes)
	stored.workshop_guide.outage[0]="broken"
	assert(not SaveValidation.check_state(stored))
	game.running=true
	for frame in range(20):
		game._process(0.2)
		if not game.running: break
	assert(game.model.s.minute==92 and game.ghost.s.minute==92 and not game.running,"Recovery has its own pause.")
	while not game.session_ended():
		game.model.tick()
		game.ghost.tick()
	var real_cash: int=game.model.s.cash
	game.model.s.cash=12000
	game.show_report()
	assert(game.report_text.text.begins_with("YOUR FIRST SHIFT AWAY") and game.report_text.text.contains("Ghost ·"))
	assert(game.report_text.text.contains("Prediction · Delegate $1,600") and game.report_text.text.contains("Measured · ") and game.report_text.text.contains("Explain the difference"),"Debrief shows the prediction, the measured result and a prompt.")
	assert(game.report_text.text.contains("on time · $12,000 closing cash") and not game.report_text.text.contains("$12000"),"Debrief measured text groups money.")
	game.model.s.cash=real_cash
	game.show_report()
	var debrief=find_button(game.report_links,"Record debrief")
	assert(debrief!=null)
	debrief.pressed.emit()
	dialog=find_dialog(game,"Debrief")
	dialog.get_child(0).get_child(1).text="Track delivery after the Assembly outage on the next shift."
	dialog.confirmed.emit()
	await process_frame
	assert(game.report_text.text.contains("Track delivery after the Assembly outage"))
	find_button(game.report_links,"Score the exercise").pressed.emit()
	dialog=find_dialog(game,"Score the exercise")
	for input in dialog.get_child(0).get_children():
		if input is SpinBox: input.value=2
	dialog.confirmed.emit()
	await process_frame
	assert(game.report_text.text.contains("Total 8/8"))
	assert(game.read_slot(3).current.workshop_guide.rubric==[2,2,2,2])
	var scored=game.model.s.duplicate(true)
	var replay=find_button(game.report_links,"Replay from shift opening")
	assert(replay!=null)
	replay.pressed.emit()
	dialog=find_dialog(game,"Replay the same starting conditions?")
	dialog.confirmed.emit()
	await process_frame
	assert(game.model.s.minute==0 and guide.guide().notes.is_empty() and game.model.s==game.ghost.s)
	guide.start_transfer()
	assert(game.model.s.workplace.name=="The revised ETA" and guide.guide().is_empty())
	game.model.s=scored
	guide.start_transfer()
	assert(guide.guide().prior_rubric==[2,2,2,2])
	# #33 ACC-3010: the transfer case is unhinted until the learner asks, and every hint asked for is counted
	await process_frame
	assert(guide.visible and not guide.instruction.text.contains("Which orders use electrical kits") and guide.note_button.text=="Ask for a hint (3 left)")
	assert(game.opening_shift.guidance.used==0)
	guide.note_button.pressed.emit()
	await process_frame
	assert(guide.instruction.text.contains("Which orders use electrical kits") and guide.note_button.text=="Ask for a hint (2 left)")
	guide.dismiss_button.pressed.emit()
	await process_frame
	assert(guide.visible and not guide.instruction.visible and guide.dismiss_button.text=="Show help","transfer help folds away and can be asked for again")
	guide.dismiss_button.pressed.emit()
	while not game.session_ended():
		game.model.tick()
		game.ghost.tick()
	game.show_report()
	find_button(game.report_links,"Score the transfer exercise").pressed.emit()
	dialog=find_dialog(game,"Score the exercise")
	for input in dialog.get_child(0).get_children():
		if input is SpinBox: input.value=1
		if input is OptionButton:
			assert(input.selected==0 and input.get_item_text(0)=="No facilitator watched")
			input.select(2)
		if input is LineEdit: input.text="Named the delay first, after one hint."
	dialog.confirmed.emit()
	await process_frame
	assert(game.report_text.text.contains("transfer score 4/8"))
	for line in ["Rubric version 1","Hints used in this attempt: 1","Facilitator judgement: Applied it with help","Named the delay first, after one hint.","not proof of transfer"]:
		assert(game.report_text.text.contains(line),line)
	var recorded=SaveValidation.normalize(JSON.parse_string(JSON.stringify(game.model.s)))
	assert(SaveValidation.check_state(recorded) and recorded.workshop_guide.judgement.verdict==2 and recorded.guidance.used==1)
	recorded.workshop_guide.judgement.verdict=9
	assert(not SaveValidation.check_state(recorded),"a judgement outside the offered choices is rejected")
	assert(game.read_slot(3).current.workshop_guide.rubric==[1,1,1,1])
	if DisplayServer.get_name()=="headless":
		find_button(game.report_links,"Export transfer assessment").pressed.emit()
		var dialogs=game.find_children("*","FileDialog",true,false)
		assert(dialogs.size()==1)
		var export_path:=ProjectSettings.globalize_path("user://transfer-assessment-test.json")
		dialogs[0].file_selected.emit(export_path)
		var exported=SaveValidation.normalize(JSON.parse_string(FileAccess.get_file_as_string(export_path)))
		assert(exported.original_scores==[2,2,2,2] and exported.transfer_scores==[1,1,1,1])
		# #33: the export names its rubric, records the hints and the judgement given, and never claims transfer
		var raw=JSON.parse_string(FileAccess.get_file_as_string(export_path))
		assert(raw.rubric_version==1 and raw.hints_used==1 and raw.facilitator_judgement.verdict=="Applied it with help")
		assert(raw.facilitator_judgement.note=="Named the delay first, after one hint.")
		assert(String(raw.claim).contains("not proof of transfer"))
		# a score saved before judgement was asked exports none, never "No facilitator watched"
		await process_frame
		guide.guide().erase("judgement")
		guide.export_transfer_assessment()
		dialogs=game.find_children("*","FileDialog",true,false)
		assert(dialogs.size()==1)
		dialogs[0].file_selected.emit(export_path)
		assert(JSON.parse_string(FileAccess.get_file_as_string(export_path)).facilitator_judgement==null)
	print("PASS: guided workshop prediction, decision, outage and recovery pauses, save validation, debrief, replay and transfer.")
	quit()

func verify_first_shift(game) -> void:
	game.shell.start_guide()
	game.selected_station=1
	await process_frame
	game.fork_baseline()
	await process_frame
	assert(game.shell.guide_prediction.visible)
	game.shell.guide_prediction.pressed.emit()
	var dialog=find_dialog(game,"Prediction")
	dialog.get_child(0).get_child(1).text="A shorter Assembly handoff should reduce travel."
	dialog.confirmed.emit()
	await process_frame
	assert(game.model.place(1,Vector2i(4,3),1).begins_with("Layout updated"))
	while game.model.s.minute<120 and (game.model.s.jobs[0].stage<2 or game.ghost.s.jobs[0].stage<2):
		game.model.tick()
		game.ghost.tick()
	await process_frame
	game.show_report()
	assert(game.report_text.text.contains("A shorter Assembly handoff should reduce travel."))
	assert(find_button(game.report_links,"Record layout debrief")!=null)
	assert(game.shell.guide_step==5)

func find_dialog(parent: Node, title: String) -> ConfirmationDialog:
	for child in parent.get_children():
		if child is ConfirmationDialog and child.title==title: return child
	return null

func find_button(parent: Node, label: String) -> Button:
	for child in parent.find_children("*","Button",true,false):
		if child.text==label: return child
	return null

func verify_prediction_integrity(game) -> void:
	assert(game.start_workplace_case(FileAccess.get_file_as_string(AWAY)).is_empty())
	var guide=game.workshop_guide
	assert(guide.prediction_available(),"prediction starts open")
	guide.open_note("prediction")
	var dialog=find_dialog(game,"Prediction")
	assert(dialog!=null)
	dialog.get_child(0).get_child(1).text="Recorded before a purchase."
	dialog.confirmed.emit()
	await process_frame
	assert(guide.prediction_available(),"saving a note does not count as an operating change")
	guide.open_note("prediction")
	dialog=find_dialog(game,"Prediction")
	assert(dialog!=null)
	dialog.get_child(0).get_child(1).text="Rewritten after a purchase."
	game.model.buy_material(1)
	assert(not guide.prediction_available(),"minute-zero purchases close prediction window")
	dialog.confirmed.emit()
	assert(guide.guide().notes.prediction=="Recorded before a purchase.","already-open dialog cannot overwrite prediction after intervention")
	dialog.canceled.emit()
	await process_frame
	var saved=SaveValidation.normalize(JSON.parse_string(JSON.stringify(game.model.s)))
	assert(SaveValidation.check_state(saved))
	assert(not GuideState.prediction_matches_opening(saved,game.opening_shift),"saved operating change keeps the prediction closed")
	var malformed: Dictionary=saved.duplicate(true)
	malformed.workshop_guide.prediction_locked="false"
	assert(not SaveValidation.check_state(malformed),"malformed prediction lock is rejected")
	game.model.s=saved
	assert(not guide.prediction_available(),"saved and restored intervention keeps prediction locked")
	guide.open_note("prediction")
	assert(find_dialog(game,"Prediction")==null,"locked prediction cannot open for rewriting")
	assert(game.start_workplace_case(FileAccess.get_file_as_string(AWAY)).is_empty())
	game.model.tick()
	guide.open_note("prediction")
	assert(find_dialog(game,"Prediction")==null,"elapsed time closes prediction even without purchase")

func verify_upgrade_trial(game) -> void:
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/wrong-bottleneck.json")).is_empty())
	game.show_report()
	var action=find_button(game.report_links,"Compare equipment upgrades")
	assert(action!=null,"comparison is reachable from the case report")
	var before: Dictionary=game.model.s.duplicate(true)
	action.pressed.emit()
	await process_frame
	var dialog: AcceptDialog=null
	for child in game.get_children():
		if child is AcceptDialog and child.title=="Compare equipment upgrades": dialog=child
	assert(dialog!=null and dialog.get_node("Comparison/Body/Results").text.contains("Cutting process"))
	assert(game.model.s==before,"visible comparison leaves player's current factory unchanged")
	var export_button=find_button(dialog.get_node("Comparison/Body"),"Export upgrade comparison")
	assert(export_button!=null and export_button.has_focus())
	if DisplayServer.get_name()=="headless":
		export_button.pressed.emit()
		var dialogs=game.find_children("*","FileDialog",true,false)
		assert(dialogs.size()==1)
		var path:=ProjectSettings.globalize_path("user://upgrade-comparison-test.json")
		dialogs[0].file_selected.emit(path)
		var exported=JSON.parse_string(FileAccess.get_file_as_string(path))
		assert(exported.rows.size()==4 and exported.minutes==240 and exported.case=="The wrong bottleneck")
	dialog.confirmed.emit()
	await process_frame

func verify_misconception(game) -> void:
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/late-kit.json")).is_empty())
	game.show_report()
	var action=find_button(game.report_links,"Why the obvious move fails")
	assert(action!=null,"the explanation is reachable from the case report")
	var before: Dictionary=game.model.s.duplicate(true)
	action.pressed.emit()
	await process_frame
	var results=game.find_child("Misconception",true,false).find_child("Results",true,false)
	assert(results.text.contains("Why the instinct failed") and results.text.contains("What worked instead"))
	assert(game.model.s==before,"explanation leaves the player's factory unchanged")
	var chart=results.get_parent().get_child(0)
	assert(chart.data.rows.size()==5 and chart.data.rows.all(func(row): return row.values.size()==chart.data.answers.size()),"T-102: five causes, one bar for each run")
	var most: int=chart.data.rows.map(func(row): return row.values.max()).max()
	assert(most>0 and chart.data.most==most,"one scale, so the longest bar is the real cause")
	game.find_child("Misconception",true,false).get_parent().confirmed.emit()
	await process_frame

func verify_changeover_practice(game) -> void:
	var before: Dictionary=game.model.s.duplicate(true)
	var ghost_before: Dictionary=game.ghost.s.duplicate(true)
	var spec: Dictionary=GuideState.load_learning().smed_preparer
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.open_workshop_library()
		await process_frame
		var library=find_dialog(game,"Workshop scenario library")
		assert(library!=null)
		var launch=find_button(library.get_child(0),L.t("Changeover preparation practice…"))
		assert(launch!=null,"authored case is reachable in both locales")
		launch.pressed.emit()
		await process_frame
		var dialog: AcceptDialog=null
		for child in library.get_children():
			if child is AcceptDialog and child.title==L.t("Changeover preparation practice"): dialog=child
		assert(dialog!=null)
		var body=dialog.get_node("Practice/Body")
		var result=body.get_node("Results")
		assert(result.text==L.t("Unassessed — choose a preparation policy."))
		var baseline=find_button(body,L.t("Stopped-machine setup"))
		var prepared=find_button(body,L.t("Prepare during production"))
		assert(baseline!=null and prepared!=null and baseline.has_focus())
		assert(baseline.tooltip_text==L.t(spec.options[0].label) and prepared.tooltip_text==L.t(spec.options[1].label))
		baseline.pressed.emit()
		assert(result.text.contains(L.t("Objective not met")))
		assert(result.text.contains(L.raw("Urgent batch: finishes at minute %d (due %d; stopped-setup baseline %d).") % [70,65,70]))
		assert(result.text.contains(L.f("Machine occupied: %d min (baseline %d). Person-minutes: %d (baseline %d).",[115,115,115,115])))
		prepared.pressed.emit()
		assert(result.text.contains(L.t("Objective met")))
		assert(result.text.contains(L.raw("Urgent batch: finishes at minute %d (due %d; stopped-setup baseline %d).") % [61,65,70]))
		assert(result.text.contains(L.f("Machine occupied: %d min (baseline %d). Person-minutes: %d (baseline %d).",[97,115,115,115])))
		assert(result.text.contains(L.f("Stopped setup: %d min. External preparation: %d person-minutes.",[27,18])))
		assert(result.text.contains(L.raw("External preparation: minute %d to %d.") % [36,45]) and result.text.contains(L.raw("External preparation: minute %d to %d.") % [52,61]))
		assert(not result.text.contains(L.t(spec.question)))
		var reflection=body.get_children().filter(func(node): return node is CheckButton)[0]
		reflection.button_pressed=true
		assert(result.text.contains(L.t(spec.question)))
		reflection.button_pressed=false
		assert(not result.text.contains(L.t(spec.question)))
		if locale=="es":
			assert(result.text.contains("Evaluación de la secuencia: Objetivo alcanzado") and result.text.contains("Ocupación de la máquina: 1h 37m") and result.text.contains("Minutos-persona: 115"))
			assert(result.text.contains("Primer lote de chapa gruesa") and result.text.contains("Lote urgente de chapa fina") and result.text.contains("Segundo lote de chapa gruesa"))
			assert(not result.text.contains("Machine occupied") and not result.text.contains("long-a") and not result.text.contains("long-b"))
		assert(game.model.s==before and game.ghost.s==ghost_before,"practice does not mutate live or Ghost factory")
		dialog.confirmed.emit()
		await process_frame
		library.canceled.emit()
		await process_frame
	L.select_locale("en")

## The card is written by the game, not read from the case, so it needs its own Spanish (17B).
func spanish_card(guide, start: String, button: String) -> void:
	L.select_locale("es")
	await process_frame
	assert(guide.instruction.text.begins_with(start) and guide.note_button.text==button,guide.instruction.text+" | "+guide.note_button.text)
	for english in ["Predict","kits are","is due","Inspect","offline"]: assert(not guide.instruction.text.contains(english),guide.instruction.text)
	L.select_locale("en")
	await process_frame
