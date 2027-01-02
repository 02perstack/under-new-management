extends "res://tests/people_case_tests.gd"
## #1628 (ACC-6801): a colleague helps somebody to report harassment. The scene warns first, can be left on every page at once,
## and leads to a page that says where real help is found.
const MINE=["after-the-evening-shift"]
const CASE="after-the-evening-shift"
const ROW="ACC-6801"
const Place=preload("res://game/sim/lesson_place.gd")
const HardScene=preload("res://game/ui/hard_scene.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")

func mine(id: String) -> bool:
	return id in MINE

func tales() -> void:
	true_on_every_road(CASE,ROW,{
		"It is the day after you talked":func(c): return c.care_first==1,
		"Falk's version has been going round":func(c): return c.care_first==2,
		"A week has gone by since":func(c): return c.care_first==3,
		"Mrs. Adler has put down her pen":func(c): return c.care_path!=3,
		"Nobody is taking notes":func(c): return c.care_path==3,
		"Then I need it in writing":func(c): return c.care_path==3 and c.care_move!=3,
		"Nadia keeps her place and her pay":func(c): return c.care_move!=3,
		"the firm pays for talks":func(c): return c.care_move!=3,
		"for less money every week":func(c): return c.care_move==3 and c.care_path!=3,
		"The firm has never looked into it":func(c): return c.care_move==3 and c.care_path==3,
		"Falk still writes the roster":func(c): return c.care_move==3 and c.care_path==3,
		"2 weeks after the evening":func(c): return c.care_weeks==2,
		"9 weeks after the evening":func(c): return c.care_weeks==9,
		"it happened as Nadia said":func(c): return c.care_nadia<3,
		"How to report:":func(_c): return true,
		"Who must act: the firm":func(_c): return true,
		"What support looks like:":func(_c): return true,
		"No adviser who knows the subject has read it":func(_c): return true})
	true_on_every_road(CASE,ROW,{
		"Nadia conserva su puesto":func(c): return c.care_move!=3,
		"por menos dinero":func(c): return c.care_move==3 and c.care_path!=3,
		"lo necesito por escrito":func(c): return c.care_path==3 and c.care_move!=3,
		"La empresa nunca lo ha investigado":func(c): return c.care_move==3 and c.care_path==3,
		"Ningún asesor que conozca el tema la ha leído":func(_c): return true},true)
	sums(CASE,ROW,[])
	for picks in all_roads(CASE): check(played(CASE,picks).harm.size()==1 and played(CASE,picks).harm[0].who=="Nadia","ACC-6801: no road says that nobody was hurt: "+str(picks))
	var entry: Dictionary=RoleDay.dilemmas()[CASE]
	check(entry.sources.size()==3 and entry.sources.all(func(row): return row.url.begins_with("https://") and row.accessed=="2027-01-01"),"ACC-6801: what the page says about the law has its sources")
	for spanish in [false,true]:
		var said: String=played(CASE,[1,1,1],spanish).debrief
		var superior: int=said.find("un superior" if spanish else "a superior who harasses")
		check(superior>=0 and superior<said.find("compañeros" if spanish else "among colleagues") and said.contains("automáticamente" if spanish else "automatically"),"ACC-6801: Falk leads the shift, so the rule for a superior stands first: "+said)
	check(JSON.stringify(entry).contains("Basta con que Nadia pregunte a una sola persona"),"ACC-6801: Nadia can ask, she does not have to")
	var words: String=JSON.stringify(entry).to_lower()
	for plain in ["touch","breast"," body","naked","toca","pecho","cuerpo","desnud"]: check(not words.contains(plain),"ACC-6801: no graphic words: "+plain)

func button(text: String) -> Button:
	for node in game.report_links.get_children(): if node is Button and not node.is_queued_for_deletion() and node.text==text: return node
	return null

func list_is_open() -> bool:
	return game.report_panel.visible and button(RoleDay.text(RoleDay.dilemmas()[CASE].title,L.spanish()))!=null

## The whole scene on the screen: the warning, each page left, the page with real help, and a phone held sideways.
func from_the_roster() -> void:
	var services: Dictionary=HardScene.services()
	check(services.regions.size()>=5 and services.regions.all(func(region): return not region.services.is_empty() and region.services.all(func(row): return row.url.begins_with("https://") and not row.contact.is_empty() and RoleDay._both(row.what))),"ACC-6801: services by region, each with a number and an address")
	var crisis: Dictionary={"United States":"988","Canada":"9-8-8","United Kingdom":"116 123","Ireland":"116 123","Spain":"024","Australia":"13 11 14"}
	check(services.regions.size()==crisis.size() and services.regions.all(func(region): return region.services.any(func(row): return row.contact==crisis[region.place.en])),"ACC-6801: each region has a line for a crisis")
	check(services.regions.all(func(region): return not region.has("missing") or RoleDay._both(region.missing)) and services.regions.any(func(region): return region.has("missing") and region.place.en=="Spain"),"ACC-6801: and says what was not found")
	check(services.regions[1].services[0].what.en.contains("federal") and services.regions[1].services[0].what.en.contains("your province"),"ACC-6801: most workers in Canada belong to their province")
	var entry: Dictionary=RoleDay.dilemmas()[CASE]
	for locale in ["en","es"]:
		L.select_locale(locale)
		var spanish: bool=locale=="es"
		var scene: String=RoleDay.text(entry.moments[0].prompt,spanish)
		for pages in range(0,5): # left after so many answers; 3 is the result and 4 the explanation
			Place.drop("dilemma/"+CASE)
			CasesUi.show_dilemmas(game)
			press(RoleDay.text(entry.title,spanish))
			check(game.report_text.text==HardScene.warning(entry) and game.report_text.text.begins_with(RoleDay.text(entry.warning,spanish)) and not whole_page().contains(scene.to_lower()),"ACC-6801: the warning comes first and alone: "+locale)
			press(L.t("Go on to the scene"))
			check(game.report_text.text.contains(scene),"ACC-6801: then the scene: "+locale)
			for at in mini(pages,3): press(RoleDay.text(entry.moments[at].options[0].text,spanish))
			if pages==4: press(L.t("Skip this question"))
			await process_frame
			var before: String=game.report_text.text
			press(L.t(HardScene.HELP))
			for region in services.regions: for row in region.services: check(game.report_text.text.contains(row.contact) and game.report_text.text.contains(row.url),"ACC-6801: the page names %s (%s)" % [row.name,locale])
			for region in services.regions: if region.has("missing"): check(game.report_text.text.contains(RoleDay.text(region.missing,spanish)),"ACC-6801: the page says what it does not have: "+locale)
			check(game.report_text.text.contains(L.t("No line in this list is only for people after an accident at work: we found none. Tell a doctor as well if an accident stays with you.")),"ACC-6801: nor for an accident: "+locale)
			if spanish: check(not game.report_text.text.contains("This page") and not game.report_text.text.contains("No line in") and game.report_text.text.contains("1/1/2027"),"ACC-6801: real help in Spanish")
			press(L.t("Back to where you were"))
			check(game.report_text.text==before,"ACC-6801: real help leads back to the same page: %s %d" % [locale,pages])
			var saved: Dictionary=game.model.s.duplicate(true)
			press(L.t("Leave this scene now"))
			await process_frame
			check(list_is_open() and game.model.s==saved,"ACC-6801: one press leaves the scene without a question or a cost: %s %d" % [locale,pages])
			check(CasesUi.stopped(game).is_empty(),"ACC-6801: nothing asks the player back into it: %s %d" % [locale,pages])
	# Stopped in the middle: the warning comes again, and the player may go on or begin anew. Escape asks nothing either.
	CasesUi.show_dilemmas(game)
	press(RoleDay.text(entry.title,true))
	press(L.t("Go on to the scene"))
	press(entry.moments[0].options[1].text.es)
	check(game.inspector_history.back(game) and list_is_open(),"ACC-6801: Back and Escape leave it without a question")
	press(RoleDay.text(entry.title,true))
	check(game.report_text.text==HardScene.warning(entry) and button(L.t("Start the scene again"))!=null,"ACC-6801: the warning stands there every time")
	press(L.f("Go on with decision %d of %d",[2,3]))
	check(game.report_text.text.contains("Nadia lo ha decidido"),"ACC-6801: and the player can go on")
	press(L.t("Leave this scene now"))
	press(RoleDay.text(entry.title,true))
	press(L.t("Not today: back to the list"))
	check(list_is_open(),"ACC-6801: the warning can be declined")
	# Small windows, in Spanish with the largest text, with the keys alone.
	var text_before: int=int(game.shell.settings.get_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES[0]))
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	L.select_locale("es") # the settings of this profile say English
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		for frame in 4: await process_frame
		CasesUi.show_dilemmas(game)
		press(RoleDay.text(entry.title,true))
		await reached("Hoy no: volver a la lista",window)
		await reached("Dónde encontrar ayuda real",window)
		press(L.t("Start the scene again"))
		await reached("Salir ya de esta escena",window)
		press(L.t("Leave this scene now"))
		await process_frame
		check(list_is_open(),"ACC-6801: and it leads out in a small window as well: %s" % window)
	game.shell.settings.set_value("accessibility","menu_text_size",text_before)
	game.shell.apply_settings()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	Place.drop("dilemma/"+CASE)

func reached(text: String, window: Vector2i) -> void:
	for frame in 4: await process_frame
	var link: Button=button(text)
	if link==null: return check(false,"ACC-6801: no button: "+text)
	link.grab_focus()
	for frame in 4: await process_frame
	check(link.has_focus() and game.report_panel.get_global_rect().grow(1).encloses(link.get_global_rect()),"ACC-6801: the keys reach \"%s\" in %s: %s in %s" % [text,window,link.get_global_rect(),game.report_panel.get_global_rect()])
