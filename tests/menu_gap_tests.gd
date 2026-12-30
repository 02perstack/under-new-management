extends "res://tests/test_case.gd"
## ACC-1560..1564 (PX-010, PX-016, PX-018, PX-019, PX-089): the previous attempt, the grouped Business desk,
## the searchable workshop library, the save thumbnail and the shift-to-shift score.
const L=preload("res://game/ui/localization.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const Desk=preload("res://game/ui/business_desk.gd")
const Library=preload("res://game/ui/workshop_library.gd")
const Thumbnail=preload("res://game/ui/save_thumbnail.gd")
const Audio=preload("res://game/audio/workshop_audio.gd")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures.append(message)

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.close_menu()
	replay_keeps_previous(game)
	await business_by_decision(game)
	library_search(game)
	await thumbnail_matches_save(game)
	shift_variety()
	if failures.is_empty(): print("PASS: %d menu checks (previous attempt, desk groups, library, thumbnail, score)." % checks)
	else:
		for failure in failures: printerr("FAIL: "+failure)
	quit(1 if not failures.is_empty() else 0)

func play_out(game) -> void:
	while not game.session_ended():
		game.model.tick()
		if game.ghost!=null: game.ghost.tick()

func replay_keeps_previous(game) -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/late-kit.json")).is_empty(),"the case starts")
	play_out(game)
	game.show_report()
	var first: Dictionary=Insights.attempt(game.model)
	check(game.report_text.text.contains("Promises kept: ") and game.report_replay.visible,"the result names the promises and offers a replay")
	check(game.report_text.text.contains("Trade-off against Ghost"),"a first run states its trade-off against Ghost")
	check(not game.report_text.text.contains("PREVIOUS ATTEMPT"),"a first run has no previous attempt")
	game.report_replay.pressed.emit()
	check(game.model.s.minute==0 and game.shell.previous_attempt(game.model).cash==first.cash and game.model.s==game.ghost.s,"the replay keeps the finished result without changing the opening state")
	var progress=ConfigFile.new()
	check(progress.load(game.shell.CAMPAIGN_PROGRESS_PATH)==OK and progress.get_value("attempts",Insights.attempt_key(game.model),{}).get("on_time",-1)==first.on_time,"the previous result is written to disk")
	game.restart()
	check(game.shell.previous_attempt(game.model).get("cash",-1)==first.cash,"restarting an unfinished replay keeps it")
	play_out(game)
	game.show_report()
	check(game.report_text.text.contains("PREVIOUS ATTEMPT (%s)" % L.clock(int(first.minute))) and game.report_text.text.contains("Trade-off against your previous attempt"),"the replayed result shows the previous one, labelled")

func business_by_decision(game) -> void:
	game.launch_business(1)
	await process_frame
	game.hud_panels.open_business()
	var buttons: Array=game.business_panel.find_children("*","",true,false)
	var order: Array=[]
	var group: String=""
	var found: Dictionary={}
	for node in buttons:
		if node is Label and str(node.name).begins_with("Group "):
			group=str(node.name).trim_prefix("Group ")
			order.append(group)
		elif node is Button and node.has_meta("note"): found[node.get_meta("note").get_meta("key")]=[group,node.get_meta("note")]
	check(order==["BUYING","HIRING AND CREW","BIDS AND CONTRACTS","PROJECTS AND SITES","FINANCE","HOLDS ON THE FLOOR","THE SHIFT","THIS GAME"],"the desk is headed by decision: "+str(order))
	for pair in [["MaterialsAndPurchasing","BUYING"],["HireAndTrain","HIRING AND CREW"],["Review customer bids for next shift","BIDS AND CONTRACTS"],
			["Plan quick-change tooling for selected machine…","PROJECTS AND SITES"],["Request emergency bridge funding","FINANCE"],["Toggle Assembly quality hold","HOLDS ON THE FLOOR"],["Advance to next shift","THE SHIFT"],["Workplace scenario import","THIS GAME"]]:
		check(found.get(pair[0],[""])[0]==pair[1],"%s sits under %s" % pair)
	var bridge: Label=found["Request emergency bridge funding"][1]
	check(bridge.text.contains("cash arrives now") and bridge.text.contains("Not now: "),"an action states its consequence and why it is not available: "+bridge.text)
	# G-180: a switch says whether it is on.
	var hold: Label=found["Toggle Assembly quality hold"][1]
	check(hold.text.begins_with("Now: Off · "),"the quality hold is off: "+hold.text)
	game.model.toggle_quality_hold()
	Desk.refresh(game)
	check(hold.text.begins_with("Now: On · "),"and then on: "+hold.text)
	game.model.toggle_quality_hold()
	await desks_with_headings(game)
	game.model.s.business.lead=-1
	check(Desk.blocked(game,"Change lead purchasing limit")==game.model.change_purchase_limit(),"the desk gives the model's own reason")
	game.business_panel.find_child("HireAndTrain",true,false).pressed.emit()
	check(game.people_panel.visible,"hiring opens the crew panel")
	game.people_panel.hide()

## G-181, G-182, G-184, G-186 to G-188, G-191, G-192: what the desks of a campaign offer.
func desks_with_headings(game) -> void:
	game.business_panel.hide()
	game.refresh()
	var menu: PopupMenu=game.game_menu.get_popup()
	check([8,9,12].all(func(id): return game.desk_missing(id) and menu.get_item_index(id)<0) and menu.get_item_index(10)>=0,"desks this workplace does not have are not in the Menu")
	var grid: GridContainer=game.report_links
	var names=func(): return grid.get_children().filter(func(node): return node is Button and node.visible).map(func(node): return node.text)
	for desk in [[game.finance_surface.open_desk,["Can I pay?","What can go wrong?","What earns?","What next?"]],[game.people_surface.open_desk,["Who works here","This shift","Who decides"]],
			[game.operations_desk.open_desk,["Safety","Quality","Machines and power","The whole business","Another way to look at it"]]]:
		desk[0].call()
		for frame in 6: await process_frame
		var scroll: ScrollContainer=game.report_scroll
		var first: Control=root.gui_get_focus_owner()
		check(first!=null and grid.is_ancestor_of(first) and first.get_global_rect().end.y<=scroll.get_global_rect().end.y+1,"the first button is in view")
		check(scroll.scroll_vertical==0 or first.get_global_rect().end.y>scroll.get_global_rect().end.y-20,"and the page is scrolled no further than that: %d" % scroll.scroll_vertical)
		var shown: Array=grid.get_children().filter(func(node): return node.visible and not node.is_queued_for_deletion())
		var heads: Array=shown.filter(func(node): return node.has_meta("group"))
		check(heads.map(func(node): return node.text)==desk[1],"the desk is in named groups: "+str(heads.map(func(node): return node.text)))
		check(heads.all(func(node): return shown.find(node)%grid.columns==0 and shown[shown.find(node)+grid.columns] is Button),"each heading has a row of its own over its buttons")
	var offered: Array=names.call()
	check(offered.has("Traffic study") and offered.has("Order amplification"),"a page has the name of its button")
	check(not offered.has("Maintenance work orders") and not offered.has("Public crisis (draft)"),"closed and unreviewed pages are left out: "+str(offered))
	var stations: Array=game.model.s.stations
	stations[0].broken=true
	game.operations_desk.open_desk()
	check(game.report_text.text.contains("machines: 1 broken, 0 stopped for safety"),"a broken machine is counted as broken: "+game.report_text.text.left(200))
	stations[0].erase("broken")
	stations.append(stations[0].duplicate(true))
	check(game.operations_desk.station_name(0).ends_with(" #1") and game.operations_desk.station_name(stations.size()-1).ends_with(" #%d" % stations.size()),"machines with one name are numbered: "+game.operations_desk.station_name(0))
	stations.pop_back()
	check(stations.size()<2 or stations[0].kind==stations[1].kind or not game.operations_desk.station_name(0).contains("#"),"a machine with a name of its own is not")
	game.inventory_surface.open_flow()
	check(game.session_panels.report_header.text=="CONSTRAINT AND FLOW","the room has the name of its door: "+game.session_panels.report_header.text)
	game.inventory_surface.open_rules()
	check(not game.report_text.text.contains("teaching fixture") and names.call().has("Release policy: a worked example"),"the worked example has a page of its own")
	game.report_panel.hide()

func library_search(game) -> void:
	game.open_workshop_library()
	var dialog: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Workshop scenario library").back()
	var picker: ItemList=dialog.find_child("CasePicker",true,false)
	var search: LineEdit=dialog.find_child("CaseSearch",true,false)
	var role: OptionButton=dialog.find_child("CaseRole",true,false)
	var all: int=picker.item_count
	var shown=func(): return " ".join(dialog.find_children("*","Label",true,false).map(func(label): return label.text))
	check(shown.call().contains("min with a group of up to ") and shown.call().contains("Focus: ") and shown.call().contains("For: "),"the card states duration, difficulty, focus and role before launch")
	var late: String=range(all).map(func(i): return picker.get_item_text(i)).filter(func(text): return text.begins_with("The late kit\n"))[0]
	check(all>40 and range(all).all(func(i): return picker.get_item_text(i).count("\n")==1) and late.contains("up to 3 people") and late.contains("30 min · "),"ACC-5745: every case shows its group and planned minutes in the list: "+late)
	search.text="late kit"
	search.text_changed.emit(search.text)
	check(picker.item_count<all and picker.item_count>0 and picker.get_item_text(0).get_slice("\n",0)=="The late kit","searching the problem finds the case")
	search.text="zzzz"
	search.text_changed.emit(search.text)
	check(picker.item_count==0 and dialog.get_ok_button().disabled,"no match cannot be launched")
	search.text=""
	role.select(1+Library.ROLES.find("frontline"))
	role.item_selected.emit(role.selected)
	var names: Array=range(picker.item_count).map(func(i): return picker.get_item_text(i).get_slice("\n",0))
	check(names.has("The fit check") and not names.has("The late kit"),"the role filter keeps only that role's cases")
	dialog.canceled.emit()
	var levels: Dictionary={}
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json"): continue
		var data=JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+file))
		if data is Dictionary and data.has("orders"): levels[Library.card(file.get_basename(),data).difficulty]=true
	check(levels.size()==3,"the shipped cases spread over three difficulties: "+str(levels.keys()))

func thumbnail_matches_save(game) -> void:
	game.launch_business(1)
	game.save_game(0,"Thumb")
	var state: Dictionary=game.read_slot(0).current
	var picture: Control=Thumbnail.node(state)
	root.add_child(picture)
	picture.size=Vector2(132,78)
	picture.fit()
	check(picture.model.s==state and not state.stations.is_empty(),"the picture draws the saved shop itself")
	var frame: Rect2=Rect2(Vector2.ZERO,picture.size)
	var far: Vector2=Vector2(picture.model.site_width(),picture.model.site_height())-Vector2(0.5,0.5)
	for corner in [Vector2(-0.5,-0.5),Vector2(far.x,-0.5),far,Vector2(-0.5,far.y)]:
		check(frame.has_point(picture.iso(corner)),"the whole site fits in the picture: %s at %s" % [corner,picture.iso(corner)])
	check(picture.iso(far).y-picture.iso(Vector2(-0.5,-0.5)).y>picture.size.y*0.4,"the shop fills the picture")
	picture.queue_free()
	root.size=Vector2i(1440,900)
	game.shell.open_title()
	check(game.shell.find_child("SaveThumbnail",true,false)!=null,"Continue shows the picture")
	for tick in 6: await process_frame
	var note: Label=game.shell.find_child("SaveSummary",true,false)
	check(note.text.contains("Thumb") and note.get_visible_line_count()==note.get_line_count(),"Continue shows the whole name of a short save: %d of %d lines" % [note.get_visible_line_count(),note.get_line_count()])

func shift_variety() -> void:
	var audio=Audio.new()
	root.add_child(audio)
	audio.set_music_context("calm")
	var first: AudioStreamPlaylist=audio.score_stream("calm")
	var length: float=0.0
	for index in first.stream_count: length+=first.get_list_stream(index).get_length()
	check(length>=60.0,"the floor music takes over a minute to repeat (%.0fs)" % length)
	audio.set_music_context("pressure")
	check(audio.score_stream("calm").get_list_stream(0)==first.get_list_stream(0),"pressure inside a shift is the same shift")
	audio.set_music_context("results")
	audio.set_music_context("planning")
	check(audio.score_stream("calm").get_list_stream(0)!=first.get_list_stream(0),"the next shift opens on another loop")
	audio.queue_free()
