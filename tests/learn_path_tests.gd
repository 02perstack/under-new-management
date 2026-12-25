extends "res://tests/test_case.gd"
## PF-70 and PF-72: the Learn door leads to the guided shift, the case files and the draft method modules,
## and the last two open over the floor, not behind a campaign report link.
const L=preload("res://game/ui/localization.gd")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func tap(code: Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event)
		await settle(2)

func press(game, start: String) -> void:
	for button in game.report_links.get_children():
		if button is Button and not button.is_queued_for_deletion() and button.text.begins_with(start):
			button.pressed.emit()
			await settle()
			return
	check(false,"no button: "+start)

func question(game) -> ConfirmationDialog:
	for dialog in game.shell.find_children("*","ConfirmationDialog",true,false): if dialog.visible: return dialog
	return null

## ACC-5734: Escape goes up one page, not to the Learn menu, and asks in the middle of a day. ACC-5733: the floor is covered.
func one_step_back(game) -> void:
	const CasesUi=preload("res://game/ui/method_cases_ui.gd")
	const RoleDay=preload("res://game/sim/role_day.gd")
	game.floor_camera.left_at=-1000
	game.shell.open_learning(CasesUi.show_list)
	await settle()
	check(game.session_panels.backdrop!=null and game.session_panels.backdrop.is_visible_in_tree() and game.session_panels.backdrop.get_index()==game.report_panel.get_index()-1,"a lesson covers the floor, right under its page")
	await press(game,"The faster machine")
	check(game.report_text.text.contains("Question 1 of 4"),"the case opened")
	await tap(KEY_ESCAPE)
	check(game.report_panel.visible and not game.shell.visible and game.report_text.text.contains("of 8 passed"),"Escape in a case goes back to the list of cases")
	await press(game,"Dilemmas")
	var id: String=RoleDay.dilemmas().keys()[0]
	var first: Dictionary=RoleDay.dilemmas()[id].moments[0]
	await press(game,RoleDay.text(RoleDay.dilemmas()[id].title,false))
	await press(game,RoleDay.text(first.options[0].text,false))
	game.floor_camera.left_at=-1000
	await tap(KEY_ESCAPE)
	var asked: ConfirmationDialog=question(game)
	check(asked!=null and asked.title=="Leave this dilemma?" and game.report_text.text.contains(RoleDay.text(RoleDay.dilemmas()[id].moments[1].prompt,false).left(40)),"Escape in the middle of a dilemma asks first")
	if asked==null: return
	asked.confirmed.emit()
	await settle()
	check(game.report_text.text.contains("There is no score.") and game.report_panel.visible,"and then goes back to the list of dilemmas")
	game.report_panel.hide()
	await settle()
	check(not game.session_panels.backdrop.visible,"without a lesson the floor is there again")
	game.finance_surface.open_desk()
	await settle()
	check(not game.session_panels.backdrop.visible,"a page about the player's own factory leaves its floor in view")
	game.report_panel.hide()

## ACC-5734: every kind of lesson has a card that says how much of it is done and how long it takes.
func learn_cards(shell) -> void:
	for wanted in [["Plant hazard lessons","0 of 32 done"],["Safety walk","about 5 minutes"],["Case files","of 8 done"],["Dilemmas","in all"],["Method modules","done"],["Role days","done"]]:
		var card: Array=shell.menu_box.get_children().filter(func(c): return c is Button and c.text.begins_with(wanted[0]))
		var words: String=(card[0].text+" "+" ".join(card[0].find_children("*","Label",true,false).map(func(l): return l.text))) if not card.is_empty() else ""
		check(words.contains(wanted[1]) and words.contains("minutes"),"the card says how much and how long: %s: %s" % [wanted[0],words])

func cards(shell) -> Array[String]:
	var found: Array[String]=[]
	for child in shell.menu_box.get_children():
		if child is Button: found.append(child.text.split("\n")[0])
	return found

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	shell.open_door("Learn")
	await settle()
	var learn: Array[String]=cards(shell)
	check(learn.has("Guided First Shift") and learn.has("Case files") and learn.has("Method modules"),"Learn lists the guided shift, case files and method modules: %s" % str(learn))
	learn_cards(shell)
	shell.open_learning(preload("res://game/ui/method_cases_ui.gd").show_list)
	await settle()
	check(not shell.visible and game.report_panel.visible,"Case files open over the floor, with the menu closed.")
	check(game.report_text.text.contains("Case files"),"The report is the case file list.")
	shell.open_door("Learn")
	await settle()
	L.select_locale("es")
	shell.open_door("Learn")
	await settle()
	check(cards(shell).has("Casos prácticos"),"Spanish names the case files card.")
	L.select_locale("en")
	shell.launch(1,false)
	await settle(6)
	await one_step_back(game)
	if failures.is_empty(): print("PASS: learn path %d checks: PF-70 PF-72 ACC-5733 ACC-5734" % checks)
	quit(0 if failures.is_empty() else 1)
