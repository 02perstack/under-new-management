extends "res://tests/test_case.gd"
## PF-70 and PF-72: the Learn door leads to the guided shift, the case files and the draft method modules,
## and the last two open over the floor, not behind a campaign report link.
const L=preload("res://game/ui/localization.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Player=preload("res://game/ui/module_player.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")
const Days=preload("res://game/ui/role_day_ui.gd")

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
	Hazards.show_list(game)
	await press(game,"Machines and energy")
	await press(game,"The guard that slows the work")
	check(game.report_text.text.contains("Which response would you choose?"),"the hazard lesson opened")
	await tap(KEY_ESCAPE)
	check(game.report_text.text.begins_with("Machines and energy"),"Escape in a hazard lesson goes back to its topic")
	await tap(KEY_ESCAPE)
	check(game.report_text.text.contains("not a task procedure"),"and then to the list of topics")
	Days.show_list(game)
	await press(game,"On the shop floor")
	await press(game,"PRODUCTION OPERATOR")
	check(game.report_text.text.contains("Your goals for the day"),"a role day opens with its goals")
	await tap(KEY_ESCAPE)
	check(game.report_text.text=="On the shop floor","Escape on the first page of a day goes back to its area")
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

## Every lesson says on its own page, in both languages, that no qualified person has checked it (docs/REVIEW_POLICY.md).
func not_reviewed(game) -> void:
	for locale in ["en","es"]:
		L.select_locale(locale)
		var words: Array=["not reviewed","Nobody has reviewed","has checked this","Not reviewed"] if locale=="en" else ["no revisado","Nadie lo ha revisado","ha revisado esta","Sin revisar"]
		var says=func(kind: String) -> void:
			var seen: Array=[game.report_text]+game.session_panels.story.find_children("*","Label",true,false)
			var told: String=" ".join(seen.filter(func(part): return part.is_visible_in_tree()).map(func(part): return part.text))
			check(words.any(func(word): return told.contains(word)),"%s says that nobody qualified has checked it (%s): %s" % [kind,locale,told.left(80)])
		for id in CasesUi.Cases.cases():
			CasesUi.show_case(game,id)
			says.call("case "+id)
		for area in Days.AREAS: for id in Days.playable(Days.RoleDay.roles(),area):
			Days.show_day(game,id,[])
			says.call("role day "+id)
		for id in Days.RoleDay.dilemmas():
			Days.show_day(game,id,[],CasesUi.show_dilemmas.bind(game))
			says.call("dilemma "+id)
		for entry in Hazards.player_cases():
			Hazards.show_case(game,str(entry.id))
			says.call("hazard lesson "+str(entry.id))
		for id in Player.Module.list():
			var m: Dictionary=Player.Module.load_file(Player.Module.DIR+id+".json").module
			check(words.any(func(word): return Player.Module.review_label(m,locale).contains(word)),"module %s has the label (%s)" % [id,locale])
		var page: AcceptDialog=Player.open(game,"sa1-hierarchy-of-controls") # the player writes the label of any module in the same place
		await settle()
		check(page.find_children("*","Label",true,false).any(func(part): return part.is_visible_in_tree() and words.any(func(word): return part.text.contains(word))),"a module's own page shows its label ("+locale+")")
		page.queue_free()
		await settle()
	L.select_locale("en")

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
	await not_reviewed(game)
	if failures.is_empty(): print("PASS: learn path %d checks: PF-70 PF-72 ACC-5733 ACC-5734" % checks)
	quit(0 if failures.is_empty() else 1)
