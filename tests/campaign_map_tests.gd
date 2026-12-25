extends "res://tests/test_case.gd"
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	recommended_first(game)
	game.shell.open_door("Play")
	game.shell.open_campaign()
	assert(game.shell.screen=="campaign")
	var menu: VBoxContainer=game.shell.menu_box
	await opens_on_the_working_shop(game)
	var buttons: HBoxContainer=menu.get_child(1)
	buttons.get_child(3).pressed.emit()
	assert(menu.get_node("Brief").text.contains("11:10"))
	assert(not menu.get_node("Difficulty").visible)
	assert(menu.get_node("District").selected_site==3)
	menu.get_node("Launch").pressed.emit()
	assert(game.model.s.workplace.name=="The Rush Order")
	assert(game.ghost.s==game.model.s)
	var progress_path: String=game.shell.CAMPAIGN_PROGRESS_PATH
	var existed=FileAccess.file_exists(progress_path)
	var original=FileAccess.get_file_as_bytes(progress_path) if existed else PackedByteArray()
	game.shell.campaign_progress.clear()
	game.shell.record_rush_result(false,false)
	var incomplete: String=game.shell.rush_progress_text()
	game.shell.record_rush_result(true,false)
	var completed: String=game.shell.rush_progress_text()
	game.shell.record_rush_result(true,true)
	game.shell.record_rush_result(true,false)
	var reloaded=ConfigFile.new()
	var result=reloaded.load(progress_path)
	if existed:
		var restore=FileAccess.open(progress_path,FileAccess.WRITE)
		restore.store_buffer(original)
		restore.close()
	else:
		DirAccess.remove_absolute(progress_path)
	assert(incomplete.begins_with("Main goal:"))
	assert(completed.begins_with("Completed"))
	assert(result==OK and reloaded.get_value("rush_order","mastery",false),"Best mastery survives replay and reload.")
	assert(game.shell.session_open and not game.shell.is_open())
	game.shell.open_title()
	game.shell.open_door("Play")
	game.shell.open_campaign()
	assert(game.shell.campaign_selection==3)
	assert(menu.get_node("Brief").text.contains("Mastered"))
	game.shell.close_menu()
	assert(game.shell.screen=="door_Play")
	game.shell.open_campaign()
	menu.get_child(1).get_child(2).pressed.emit()
	assert(menu.get_node("Difficulty").visible)
	menu.get_node("Launch").pressed.emit()
	assert(game.model.s.business.origin==2)
	assert(game.shell.session_open and not game.shell.is_open())
	var business: Dictionary=game.model.s.business
	assert(business.has("chapters"))
	game.CampaignProgressUI.show_history(game)
	assert(game.report_text.text.contains("No history yet"),"the history page opens, empty for a new company")
	business.erase("chapters") # Exercise the legacy contract ending as well.
	business.sector=2
	game.model.s.minute=game.model.shift_start()+game.Model.SHIFT_LENGTH
	for index in game.model.delivery_target():
		var job: Dictionary=game.model.s.jobs[index]
		job.status="Delivered"
		job.finished=job.due
	game.model.s.completed=game.model.delivery_target()
	game.ghost=game.model.copy_model()
	game.show_report()
	assert(game.report_text.text.contains("DISTRICT CONTRACT FULFILLED"))
	assert(game.report_text.text.contains("Industrial equipment"))
	assert(game.report_links.get_children().any(func(c): return c is Button and c.text=="Continue to next shift"))

	# #219: the mouse and the keyboard launch the same scenario with the same brief.
	var launched: Array[Dictionary]=[]
	for by_keyboard in [false,true]:
		game.shell.open_title()
		game.shell.open_door("Play")
		game.shell.open_campaign()
		await process_frame
		var site: Button=game.shell.menu_box.get_node("District").hotspots[3]
		if by_keyboard:
			site.grab_focus()
			await tap(KEY_ENTER)
		else: site.pressed.emit()
		await process_frame
		assert(game.shell.campaign_selection==3 and site.button_pressed)
		var brief: String=game.shell.menu_box.get_node("BriefHeading").text+"|"+menu.get_node("Brief").text
		var launch: Button=menu.get_node("Launch")
		if by_keyboard:
			var steps:=0
			while root.gui_get_focus_owner()!=launch and steps<40:
				await tap(KEY_TAB)
				steps+=1
			assert(root.gui_get_focus_owner()==launch,"Tab reaches Start")
			await tap(KEY_ENTER)
		else: launch.pressed.emit()
		await process_frame
		assert(not game.shell.is_open())
		launched.append({"brief":brief,"name":game.model.s.workplace.name,"jobs":JSON.stringify(game.model.s.jobs),"cash":game.model.s.cash})
	assert(launched[0]==launched[1],"Mouse and keyboard open the same scenario with the same brief.")

	print("PASS: district selection, Rush Order briefing and launch, Back, and campaign origin launch.")
	quit()

## ACC-4646: the page opens on the working shop, says so, and shows Start at every window size; the empty site still starts.
func opens_on_the_working_shop(game) -> void:
	var menu: VBoxContainer=game.shell.menu_box
	for locale in ["en","es"]:
		L.select_locale(locale)
		for window in [Vector2i(1440,900),Vector2i(960,600),Vector2i(844,390)]:
			root.size=window
			game.shell.open_door("Play")
			game.shell.open_campaign()
			for frame in 8: await process_frame
			var shown: Rect2=game.shell.menu_scroll.get_global_rect()
			var start: Rect2=menu.get_node("Launch").get_global_rect()
			assert(start.position.y>=shown.position.y and start.end.y<=shown.end.y,"%s %s: Start %s is in view %s" % [locale,window,start,shown])
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game.shell.open_door("Play")
	game.shell.page_focus.erase("campaign")
	game.shell.open_campaign()
	for frame in 4: await process_frame
	var sites: Array[Button]=menu.get_node("District").hotspots
	assert(game.shell.campaign_selection==1 and menu.get_node("Sites").get_child(1).button_pressed and menu.get_node("Launch").text=="Start Functioning shop campaign")
	assert(menu.get_node("BriefHeading").text=="Functioning shop · Start here" and sites[1].accessibility_name=="Functioning shop. Start here")
	assert(root.gui_get_focus_owner()==sites[1],"the keyboard starts on the chosen site")
	assert(L.spanish_entry("Start here")!="")
	# G-009: one line says what each difficulty changes, and The Rush Order says why it has none.
	var choice: OptionButton=menu.get_node("Difficulty")
	var terms: Label=menu.get_node("DifficultyNote")
	for level in 3:
		choice.select(level)
		choice.item_selected.emit(level)
		assert(terms.is_visible_in_tree() and terms.text.contains("need %d orders on time" % [3,4,5][level]) and terms.text.contains(["$11,000","$9,000","$8,000"][level]) and terms.text.contains("the business closes")==(level==2),terms.text)
		var opened=game.Model.new()
		opened.start_business(1,level)
		assert(terms.text.contains(L.money(int(opened.s.cash))) and terms.text.contains("need %d orders" % opened.delivery_target()),"the line says what the campaign opens with: "+terms.text)
	choice.select(1)
	choice.item_selected.emit(1)
	game.shell.select_campaign_site(3)
	assert(not choice.visible and terms.text.contains("the same for everyone"),terms.text)
	game.shell.select_campaign_site(1)
	# G-008: Start here moves to the next site whose contract is open, and goes when all are fulfilled.
	for step in [[1,0],[0,2],[2,-1]]:
		game.shell.campaign_progress.set_value("origin_%d" % step[0],"completed",true)
		game.shell.open_campaign()
		for frame in 2: await process_frame
		assert(menu.get_node("District").first_site==step[1],"after site %d the mark is on %d" % [step[0],menu.get_node("District").first_site])
	assert(not menu.get_node("BriefHeading").text.contains("Start here"))
	for origin in 3: game.shell.campaign_progress.erase_section_key("origin_%d" % origin,"completed")
	game.shell.open_campaign()
	for frame in 4: await process_frame
	menu.get_node("Launch").pressed.emit()
	assert(game.model.s.business.origin==1 and not game.model.s.stations.is_empty(),"Start opens a shop with machines")
	game.shell.open_title()
	game.shell.open_door("Play")
	game.shell.open_campaign()
	menu.get_node("Sites").get_child(0).pressed.emit()
	assert(menu.get_node("BriefHeading").text=="Empty site" and menu.get_node("Launch").text=="Start Empty site campaign")
	menu.get_node("Launch").pressed.emit()
	assert(game.model.s.business.origin==0 and game.model.s.stations.is_empty(),"the empty site is still there")
	game.shell.open_title()
	game.shell.open_door("Play")
	game.shell.open_campaign()

## ACC-4669: the Play page puts the next step this player has not taken first, larger than the rest.
func recommended_first(game) -> void:
	var shell=game.shell
	var seen=shell.settings.get_value("player","first_promise_seen",false)
	var kept: String=shell.campaign_progress.encode_to_text()
	shell.campaign_progress.clear()
	for step in [["Guided First Shift",false],["The Rush Order",true],["Campaign",true]]:
		shell.settings.set_value("player","first_promise_seen",step[1])
		if step[0]=="Campaign": shell.campaign_progress.set_value("rush_order","last",["Order 01"])
		shell.open_door("Play")
		var cards: Array=shell.menu_box.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())
		assert(cards[0].name=="Recommended" and cards[0].text.begins_with(step[0]),str([step,cards[0].text]))
		assert(cards.slice(1).all(func(card): return card.custom_minimum_size.y<cards[0].custom_minimum_size.y),"the recommended card is the largest")
		assert(cards.filter(func(card): return card.text.begins_with("Campaign")).size()==1,"the campaign is offered once")
	shell.settings.set_value("player","first_promise_seen",seen)
	shell.campaign_progress.clear()
	shell.campaign_progress.parse(kept)

func tap(code: Key) -> void:
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		root.push_input(event)
	await process_frame
	await process_frame
