extends "res://tests/test_case.gd"
## ACC-312: optional end-of-shift reflection (#216). Offered only for a trainer-run workshop shift that has
## ended; skippable; length-validated; stored in an optional state section that old saves lack; never scored.

const Reflection=preload("res://game/sim/reflection.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func dialog_of(game) -> ConfirmationDialog:
	for child in game.get_children():
		if child is ConfirmationDialog and child.title=="Reflection (optional)": return child
	return null

func button_of(game, text: String) -> Button:
	for node in game.report_links.get_children():
		if node is Button and node.text==text: return node
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json")).is_empty(),"the workshop shift starts")
	var model=game.model
	check(SaveValidation.check_state(JSON.parse_string(JSON.stringify(model.s))) and not model.s.has("reflection"),"a save without a reflection stays valid and unchanged")
	check(not Reflection.offered(model),"not offered before the shift ends")
	check(not model.s.workshop_guide.get("reflection_on",false),"the trainer switch starts off")
	game.show_report()
	check(button_of(game,"Write a reflection (optional)")==null,"no prompt during play")
	while not model.shift_ended(): model.tick()
	check(not Reflection.offered(model),"a workshop run alone does not enable the prompt")
	game.show_report()
	check(button_of(game,"Write a reflection (optional)")==null,"no prompt link while the trainer switch is off")
	var switch: Button=button_of(game,"Trainer: reflection prompt is off (turn on)")
	check(switch!=null,"the report offers the trainer switch")
	switch.pressed.emit()
	check(Reflection.offered(model) and button_of(game,"Trainer: reflection prompt is on (turn off)")!=null,"the trainer switch enables the prompt")
	check(SaveValidation.check_state(JSON.parse_string(JSON.stringify(model.s))),"the switch survives save validation")
	game.show_report()
	var link: Button=button_of(game,"Write a reflection (optional)")
	check(link!=null and link.focus_mode==Control.FOCUS_ALL,"a keyboard-reachable link is on the report")
	check(not model.s.has("reflection"),"showing the report records nothing: skipping is the default")
	var before: Array=[model.on_time(),model.s.cash,model.s.late,model.s.completed]
	link.pressed.emit()
	await process_frame
	var dialog: ConfirmationDialog=dialog_of(game)
	check(dialog!=null,"the dialog opens")
	var field: LineEdit=dialog.find_child("ReflectionText",true,false)
	check(dialog.get_cancel_button().text=="Skip","the skip button is labelled Skip")
	field.text="   "
	dialog.confirmed.emit()
	await process_frame
	check(not model.s.has("reflection") and dialog.find_child("ReflectionFeedback",true,false).text!="","an empty answer is refused with a message")
	check(Reflection.record(model,"x".repeat(Reflection.LIMIT+1)).length()>0 and not model.s.has("reflection"),"an over-long answer is refused")
	var answer: String="Assembly waited for kits; next time I will check receiving first."
	field.text=answer
	dialog.confirmed.emit()
	await process_frame
	check(model.s.get("reflection",{}).get("text","")==answer,"a valid answer is stored with the shift")
	var stored=JSON.parse_string(JSON.stringify(model.s))
	check(SaveValidation.check_state(stored) and stored.reflection.text==answer,"it survives save validation and a JSON round trip")
	stored.reflection.text="y".repeat(Reflection.LIMIT+1)
	check(not SaveValidation.check_state(stored),"an oversized stored reflection fails validation")
	game.show_report()
	check(game.report_text.text.contains("Reflection (%s): %s" % [L.clock(int(model.s.reflection.minute)),answer]),"the debrief report shows the reflection")
	check(before==[model.on_time(),model.s.cash,model.s.late,model.s.completed],"the reflection changes no result")
	var sandbox=load("res://game/sim/simulation.gd").new()
	check(not Reflection.offered(sandbox),"a model without a workshop guide is never asked")
	game.queue_free()
	if failures.is_empty():
		print("PASS: reflection %d checks: offered only for an ended workshop shift, skippable, validated to %d characters, optional state section, no effect on results." % [checks,Reflection.LIMIT])
		quit(0)
	else:
		print("FAIL: %d reflection checks failed." % failures.size())
		quit(1)
