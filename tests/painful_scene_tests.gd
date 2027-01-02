extends "res://tests/test_case.gd"
## #1641 (ACC-6802): every scene about serious harm warns first, whatever door leads to it, and can be left on every page at once. Leaving
## changes nothing, is recorded nowhere, and nobody is asked why. tests/hard_scene_tests.gd plays the scene that this began with (#1628).
const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")
const HardScene=preload("res://game/ui/hard_scene.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const L=preload("res://game/ui/localization.gd")
const RECORD="user://learner_record.json"
const LEAVE="Leave this scene now"
## The list, as docs/ROLE_DAYS.md gives it. A scene that is added to the data stands here and there as well.
const DILEMMAS=["past-the-limit","the-best-pair-of-hands","a-copy-please","after-the-evening-shift","the-table-at-the-gate"]
const DAYS=["warehouse_manager"]
const LESSONS=["bullying-report","injury-response"]
var game

func run() -> void:
	L.install()
	L.select_locale("en")
	the_list()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle(4)
	game.launch_business(1)
	await settle(3)
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.shell.settings.set_value("accessibility","locale",locale) # a stored result applies the settings again
		for id in DILEMMAS: await scene(id,func(): CasesUi.show_dilemmas(game),"dilemma/")
		for id in DAYS: await scene(id,func(): Days.show_area(game,area(id)),"role_day/")
		for id in LESSONS: await lesson(id)
	game.shell.settings.set_value("accessibility","locale","en")
	await out_of_help()
	await other_doors()
	await small_windows()
	await one_press()
	for failure in failures: printerr(failure)
	print(("PASS: painful_scene %d checks: ACC-6802" % checks) if failures.is_empty() else ("FAIL: painful_scene %d of %d checks" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func button(text: String) -> Button:
	for node in game.report_links.get_children(): if node is Button and not node.is_queued_for_deletion() and node.text==text: return node
	return null

func press(text: String) -> void:
	var found: Button=button(text)
	check(found!=null,"no button: "+text)
	if found!=null: found.pressed.emit()

func said(entry) -> String: return RoleDay.text(entry,L.spanish())
func page() -> String: return game.report_text.text
func area(id: String) -> Array: return Days.AREAS.filter(func(one): return id in one[1])[0]
func record() -> String: return FileAccess.get_file_as_string(RECORD) if FileAccess.file_exists(RECORD) else ""

## Everything that leaving could have changed: the floor, the kept results and the learner record.
func all_that_is_kept(id: String) -> Array:
	return [game.model.s.duplicate(true),record(),game.shell.settings.get_value(Days.SECTION,id,-1),game.shell.settings.get_value("role_days_later",id,-1),game.shell.campaign_progress.get_value("lesson_basis",id,0)]

func the_list() -> void:
	var guide: String=FileAccess.get_file_as_string("res://docs/ROLE_DAYS.md")
	var found: Array=[]
	for data in [RoleDay.dilemmas(),RoleDay.roles(),RoleDay.open_cases()]: for id in data: if data[id].has("warning"):
		found.append(id)
		check(guide.contains("*%s*" % data[id].title.en),"ACC-6802: the guide lists the scene: "+id)
		check(RoleDay._both(data[id].warning),"ACC-6802: the warning is in both languages: "+id)
		check(not data[id].play_goals.any(func(goal): return goal.has("later")),"ACC-6802: no result of a painful day comes back by itself on another day: "+id)
	check(found==DILEMMAS+DAYS,"ACC-6802: these days and dilemmas warn: "+str(found))
	var lessons: Array=Hazards.cases().filter(func(entry): return entry.has("warning"))
	check(lessons.map(func(entry): return str(entry.id))==LESSONS,"ACC-6802: these lessons warn: "+str(lessons.map(func(entry): return entry.id)))
	for entry in lessons: check(RoleDay._both(entry.warning) and guide.contains("*%s*" % entry.title),"ACC-6802: the guide lists the lesson: "+str(entry.id))

## The warning stands alone; then the help page leads back to it, and the scene begins.
func warned(entry: Dictionary, scene_words: String, where: String) -> void:
	check(page()==HardScene.warning(entry) and page().begins_with(said(entry.warning)) and not page().contains(scene_words),"ACC-6802: the warning comes first and alone: "+where)
	if L.spanish(): check(not page().contains("You can leave") and not page().contains("An AI tool"),"ACC-6802: the whole warning is in Spanish: "+where)

## Help leads back to the same page; leaving is one press without a question, changes nothing and is not offered again.
func left(id: String, where: String, out: Callable) -> void:
	await settle(1)
	var before: String=page()
	press(L.t(HardScene.HELP))
	check(page().contains(HardScene.services().regions[0].services[0].contact),"ACC-6802: real help is named: "+where)
	press(L.t("Back to where you were"))
	check(page()==before,"ACC-6802: and leads back to the same page: %s: %s / %s" % [where,page().left(300),before.left(300)])
	var kept: Array=all_that_is_kept(id)
	press(L.t(LEAVE))
	await settle(1)
	check(out.call() and game.get_children().all(func(node): return not node is AcceptDialog or not node.visible),"ACC-6802: one press leads out and asks nothing: %s: %s" % [where,page().left(80)])
	check(all_that_is_kept(id)==kept,"ACC-6802: leaving changes nothing and is recorded nowhere: "+where)
	check(CasesUi.stopped(game).is_empty(),"ACC-6802: the menu does not ask anybody back into it: "+where)

func opens(id: String, title: String) -> void:
	for node in game.report_links.get_children(): if node is Button and not node.is_queued_for_deletion() and node.text.to_upper().begins_with(title.to_upper()):
		node.pressed.emit()
		return
	check(false,"no way into "+id)

## One walk: each page is left and the scene opened again, where it goes on with the next decision. In English the walk ends by leaving the
## result, in Spanish by leaving the explanation after "Play the day again", because each walk plays the whole day many times.
func scene(id: String, list: Callable, kind: String) -> void:
	var entry: Dictionary=RoleDay.entry_for(id)
	var prompt: String=said(entry.moments[0].prompt).get_slice("{",0)
	var outside: Callable=func(): return button(L.t(LEAVE))==null and not page().contains(prompt) and page()!=HardScene.warning(entry)
	Place.drop(kind+id)
	for at in entry.moments.size():
		var where: String="%s %d" % [id,at]
		var on: String=L.t("Go on to the scene") if at==0 else L.f("Go on with decision %d of %d",[at+1,entry.moments.size()])
		list.call()
		opens(id,said(entry.title))
		if kind=="role_day/": press(L.t("Start the day") if at==0 else on)
		warned(entry,prompt,where)
		press(on)
		check(page().contains(said(entry.moments[at].prompt).get_slice("{",0)),"ACC-6802: then the scene, where it was left: "+where)
		await left(id,where,outside)
		list.call()
		opens(id,said(entry.title))
		if kind=="role_day/": press(L.t("Start the day") if at==0 else on)
		press(on)
		press(said(entry.moments[at].options[0].text))
		if at==0:
			check(game.inspector_history.back(game) and outside.call(),"ACC-6802: Back and Escape lead out without a question: "+id)
		elif at<entry.moments.size()-1: press(L.t(LEAVE))
	if not L.spanish():
		await left(id,"result of "+id,outside)
		return
	press(L.t("Skip this question"))
	var before: String=page()
	press(L.t("Play the day again"))
	warned(entry,prompt,"played again: "+id)
	press(L.t("Go on to the scene"))
	check(page().contains(prompt),"ACC-6802: and then the scene again: "+id)
	press(L.t(LEAVE))
	Days.after().explain({"game":game,"id":id,"picks":entry.moments.map(func(_moment): return 0),"back":Callable(),"home":"All dilemmas","job":{},"version":0,"day":RoleDay.play(id,entry.moments.map(func(_moment): return 0),true),"role":entry,"dilemma":kind=="dilemma/"})
	check(before.contains(page().left(60)),"ACC-6802: the explanation: "+id)
	await settle(1)
	before=page()
	press(L.t(HardScene.HELP))
	press(L.t("Back to where you were"))
	check(page()==before and button(L.t(LEAVE))!=null,"ACC-6802: the explanation has both ways out: "+id)

func lesson(id: String) -> void:
	var entry: Dictionary=Hazards.find_case(id,Hazards.player_cases())
	var story: String=str(Hazards.text(entry,"situation"))
	for pages in 4: # the case, the question about its cost, the guess, the result
		var where: String="%s %d" % [id,pages]
		Hazards.guesses.erase(id)
		Hazards.show_list(game)
		check(page().contains(L.t("Some answers end with somebody hurt. One sentence says so, without details.")),"ACC-6802: the list says what the lessons can tell")
		for topic in Hazards.TOPICS.size(): if id in Hazards.TOPICS[topic][1]: Hazards.show_topic(game,topic)
		opens(id,str(Hazards.text(entry,"title")))
		warned(entry,story,where)
		press(L.t("Go on to the scene"))
		check(page().contains(story),"ACC-6802: then the lesson: "+where)
		if pages>0: press(str(Hazards.text(Hazards.Figures.marked(entry).responses[0],"label")))
		if pages>1: press(str(Hazards.text(Hazards.Figures.marked(entry).responses[0],"cost")))
		if pages>2:
			if button(L.t("Skip this and show the result"))!=null: press(L.t("Skip this and show the result"))
			press(L.t("Try another response"))
			warned(entry,story,"tried again: "+where)
			Hazards.show_case(game,id,0)
		await left(id,where,func(): return button(L.t("All case files"))!=null)

## The page with real help and the page "Challenge this answer" lead out as well, so nobody has to see the scene again to leave it.
func out_of_help() -> void:
	L.select_locale("en")
	var opened: Array=DILEMMAS.map(func(id): return [id,func(): Days.show_day(game,id,[],func(): CasesUi.show_dilemmas(game),"All dilemmas",{},0,true)])
	opened.append_array(DAYS.map(func(id): return [id,func():
		Days.show_list(game)
		Days.show_day(game,id,[],Callable(),"All dilemmas",{},0,true)]))
	opened.append_array(LESSONS.map(func(id): return [id,func(): Hazards.show_case(game,id,-1,Hazards.player_cases(),true)]))
	opened.append_array(LESSONS.map(func(id): return [id+" challenged",func():
		Hazards.show_case(game,id,0)
		press("Challenge this answer")]))
	opened.append_array(DAYS.map(func(id): return [id+" challenged",func():
		var picks: Array=RoleDay.entry_for(id).moments.map(func(_moment): return 0)
		Days.show_list(game)
		Days.show_day(game,id,picks,Callable(),"All dilemmas",{},0,true)
		for step in 4: for skip in ["Almost sure","Skip this question"]: if button(skip)!=null: press(skip)
		press("Challenge this answer")]))
	for row in opened:
		game.inspector_history.clear()
		row[1].call()
		await settle(1)
		var before: String=page()
		if not row[0].ends_with("challenged"): press(HardScene.HELP)
		check(button(LEAVE)!=null,"ACC-6802: a way out on the page with help or the challenge: "+row[0])
		var kept: Array=all_that_is_kept(row[0].get_slice(" ",0))
		if button(LEAVE)!=null: press(LEAVE)
		await settle(1)
		check(button(LEAVE)==null and page()!=before and button("Open the public form in the browser")==null,"ACC-6802: and it leads to the list, not into the scene: %s: %s" % [row[0],page().left(80)])
		check(all_that_is_kept(row[0].get_slice(" ",0))==kept,"ACC-6802: it changes nothing: "+row[0])
		game.inspector_history.back(game)
		check(button(LEAVE)==null,"ACC-6802: and Back does not lead into it again: "+row[0])
	CasesUi.show_dilemmas(game)
	press(HardScene.HELP)
	check(button(LEAVE)==null,"ACC-6802: from the list there is no scene to leave")

## The same scene from the shift report and from the live link of a day: the gate is in the page itself, not in the list.
func other_doors() -> void:
	L.select_locale("en")
	Days.show_day(game,"past-the-limit",[],game.show_report,"Back to shift results")
	warned(RoleDay.entry_for("past-the-limit"),"Eight minutes past eight","from the shift report")
	press("Not today: back to the list")
	check(button(LEAVE)==null and game.report_panel.visible and not page().contains("Eight minutes past eight"),"ACC-6802: the warning can be declined")
	Days.show_day(game,"team_leader",[])
	check(button("Go on to the scene")==null and button(LEAVE)==null and page().contains(said(RoleDay.entry_for("team_leader").moments[0].prompt).get_slice("{",0)),"ACC-6802: an ordinary day begins at once")
	Hazards.show_case(game,"stored-energy")
	check(button("Go on to the scene")==null and button(LEAVE)==null,"ACC-6802: an ordinary lesson too")

## A phone held sideways and a small window, in Spanish with the largest text, with the keys alone.
func small_windows() -> void:
	var text_before: int=int(game.shell.settings.get_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES[0]))
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	L.select_locale("es")
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		await settle(4)
		for open in [func(): Days.show_day(game,"warehouse_manager",[]),func(): Hazards.show_case(game,"injury-response")]:
			open.call()
			await reached(L.t("Go on to the scene"),window)
			await reached(L.t("Not today: back to the list"),window)
			press(L.t("Go on to the scene"))
			await in_sight(window)
			await reached(L.t(HardScene.HELP),window)
			press(L.t(HardScene.HELP))
			await in_sight(window)
			press(L.t("Back to where you were"))
		Hazards.show_case(game,"injury-response",0)
		await in_sight(window)
	game.shell.settings.set_value("accessibility","menu_text_size",text_before)
	game.shell.apply_settings()
	L.select_locale("en")
	root.size=Vector2i(1440,900)

## A lesson opened by its address pins the next step to the same place. The way out takes it, and one press does one thing.
func one_press() -> void:
	var link=load("res://game/ui/lesson_link.gd")
	link.opened="injury-response"
	Hazards.show_case(game,"injury-response",0)
	await in_sight(root.size)
	var next: Button=button(link.next_caption())
	check(game.session_panels.primary_action.pressed.get_connections().size()==1 and next!=null and next.visible,"ACC-6802: leaving does not start the next step as well, which stands in the list")
	link.opened=""

## The way out stands in the bottom bar: on the screen in full before anybody scrolls, and it does what its link does.
func in_sight(window: Vector2i) -> void:
	await settle(4)
	var way: Button=game.session_panels.primary_action
	var source: Button=button(L.t(LEAVE))
	check(way.is_visible_in_tree() and way.text==L.t(LEAVE) and source!=null and way.pressed.is_connected(source.pressed.emit),"ACC-6802: the way out stands beside Back at %s" % window)
	check(Rect2(Vector2.ZERO,game.ui.size).grow(1.0).encloses(way.get_global_rect()) and not game.report_scroll.is_ancestor_of(way),"ACC-6802: and no text pushes it out of sight at %s: %s" % [window,way.get_global_rect()])

func reached(text: String, window: Vector2i) -> void:
	await settle(4)
	var link: Button=button(text)
	if link==null: return check(false,"ACC-6802: no button: "+text)
	link.grab_focus()
	await settle(4)
	check(link.has_focus() and game.report_panel.get_global_rect().grow(1).encloses(link.get_global_rect()),"ACC-6802: the keys reach \"%s\" in %s: %s" % [text,window,link.get_global_rect()])
