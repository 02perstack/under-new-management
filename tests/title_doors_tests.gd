extends "res://tests/test_case.gd"
## #318: the title offers four doors, each with its own short list; Start here marks the first-shift button for a new player;
## Continue only with a save; Load, Settings and Credits stay on the first screen; keyboard order follows the doors.
const L=preload("res://game/ui/localization.gd")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func names(shell) -> Array[String]:
	var found: Array[String]=[]
	# Load, Settings, Credits and Quit sit together in the utility row.
	for child in shell.menu_box.get_children():
		if child is Button: found.append(child.text.split("\n")[0])
		elif child.name=="UtilityRow":
			for small in child.get_children(): found.append(small.text)
	return found

## Every title button, including the utility row (Load, Settings, Credits, Quit), sits inside the menu's visible area.
func rows_in_view(shell) -> bool:
	var visible_area: Rect2=shell.menu_scroll.get_global_rect()
	var rows: Array=[]
	for child in shell.menu_box.get_children():
		if child is Button: rows.append(child)
		elif child.name=="UtilityRow": rows.append_array(child.get_children().filter(func(c): return c is Button))
	return rows.all(func(row): return visible_area.encloses(row.get_global_rect().grow(-1)))

func clear_saves(game) -> void:
	for slot in range(4):
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	clear_saves(game)
	shell.open_title()
	await settle()
	var title: Array[String]=names(shell)
	check(title.slice(0,6)==["Start your first shift","Design a small floor","Learn","Play","Train others","Create"] and title.slice(6)==["Load game","Settings","Credits","Quit"],"new player title: four doors then Load, Settings, Credits, Quit: "+str(title))
	check(not title.has("Continue"),"no Continue without a save")
	check(shell.menu_box.find_children("StartHere","Label",true,false).size()==1,"a new player sees one Start here mark")
	var learn: Button=shell.menu_box.get_children().filter(func(c): return c is Button and c.text.begins_with("Learn"))[0]
	check(shell.menu_box.get_node("FirstShift").find_children("StartHere","Label",true,false).size()==1,"Start here sits on Start your first shift")
	check(learn.get_children().any(func(c): return c is Control and c.get_script()!=null),"Learn carries its drawn door art")
	# Everything the title promises is on screen without scrolling.
	for window in [Vector2i(1440,900),Vector2i(1280,800)]:
		root.size=window
		shell.open_title()
		await settle()
		check(rows_in_view(shell),"every title button is visible without scrolling at %s" % str(window))
	# The mark never covers the words of its button, in the longer language and the largest menu text.
	root.size=Vector2i(960,600)
	L.select_locale("es")
	shell.open_title()
	await settle(6)
	var first: Button=shell.menu_box.get_node("FirstShift")
	var words: float=first.get_theme_font("font").get_string_size(L.t("Start your first shift"),HORIZONTAL_ALIGNMENT_LEFT,-1,first.get_theme_font_size("font_size")).x+first.get_theme_stylebox("normal").content_margin_left
	check(first.alignment==HORIZONTAL_ALIGNMENT_LEFT and words<=first.get_node("StartHere").position.x,"Start here leaves its button's words clear: %.0f, mark at %.0f" % [words,first.get_node("StartHere").position.x])
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	# Keyboard order: Tab follows the visual order.
	shell.open_title()
	await settle()
	var order: Array[Control]=shell.update_tab_order()
	var texts: Array[String]=[]
	for control in order: if control is Button and control!=shell.back_button: texts.append(control.text.split("\n")[0])
	check(texts==["Start your first shift","Design a small floor","Learn","Play","Train others","Create","Load game","Settings","Credits","Quit"],"Tab order follows the doors: "+str(texts))
	# Each door's contents. ACC-4669: for a player who has kept no promise yet, Play begins with the guided first shift.
	var contents={"Learn":["Guided First Shift","Plant hazard lessons","Safety walk","Case files","The same bench, ten times","An ordinary day or a change","A visit before the design","A part that failed","Seconds out of a line","A lid that does not leak","A door and odd parts","Dilemmas","Method modules","Role days","Today's situation","My next cases","My decisions and rules","A method for somebody else","My practice journal"],"Play":["Guided First Shift","Casual Factory","Design a small floor","Campaign","Industry Circuit","Today's challenge","Sandbox practice","Market","Container terminal","Play together"],
		"Train others":["Run your first session","Workshop scenarios","Run a workshop","Run a live exercise","One request, three levels","Learner record","Cohort and course view (instructor)","Team results (class comparison)"],"Create":["Design a site","Gallery of finished places","Scenario packs","Make a campaign","Change one rule","Brand pack"]}
	for door in contents:
		shell.open_title()
		await settle()
		var card: Button=shell.menu_box.get_children().filter(func(c): return c is Button and c.text.begins_with(door))[0]
		card.pressed.emit()
		await settle()
		check(shell.screen=="door_"+door and names(shell)==contents[door],"%s opens its own list: %s" % [door,str(names(shell))])
		check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text.begins_with(contents[door][0]),"%s opens focused on its first choice" % door)
		shell.back_button.pressed.emit()
		await settle()
		check(shell.screen==shell.TITLE,"Back from %s reaches the title" % door)
	# T-117: the Create entries have a picture each.
	shell.open_door("Create")
	await settle()
	var icons: Array=shell.menu_box.get_children().filter(func(c): return c is Button and c.icon!=null).map(func(c): return c.icon.get_image().get_data())
	check(icons.size()==6 and range(6).all(func(i): return icons.count(icons[i])==1),"each Create entry has an icon of its own")
	# T-090: a trainer's first page says what is needed and how long it takes, and leads on.
	shell.open_door("Train others")
	await settle()
	shell.menu_box.get_children().filter(func(c): return c is Button and c.text.begins_with("Run your first session"))[0].pressed.emit()
	await settle()
	var links=func() -> Array: return game.report_links.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion()).map(func(c): return c.text.get_slice("\n",0))
	for needed in ["What you need","3. Run, 10 minutes.","docs/TRAINING.md"]: check(game.report_text.text.contains(needed),"the first session page has "+needed)
	check(links.call().has("Run a workshop") and links.call().has("Trainer controls: Off"),"it leads to the workshop and the trainer controls: "+str(links.call()))
	game.report_links.get_children().filter(func(c): return c is Button and c.text.begins_with("Trainer controls: Off"))[0].pressed.emit()
	await settle()
	check(links.call().has("Trainer controls: On") and shell.settings.get_value("gameplay","trainer_controls",false),"the controls are turned on here")
	shell.settings.set_value("gameplay","trainer_controls",false)
	# Guided First Shift starts from the Learn door.
	shell.open_door("Learn")
	await settle()
	shell.menu_box.get_children().filter(func(c): return c is Button and c.text.begins_with("Guided First Shift"))[0].pressed.emit()
	await settle()
	check(shell.guide_step==0 and not shell.is_open(),"Learn starts the guided first shift")
	# A save adds Continue above the doors and removes Start here.
	game.save_game(1)
	shell.open_title()
	await settle()
	title=names(shell)
	check(title[0]=="Continue" and title.slice(1,5)==["Learn","Play","Train others","Create"],"Continue sits above the doors once a save exists: "+str(title))
	check(shell.menu_box.find_children("StartHere","Label",true,false).is_empty(),"no Start here for a returning player")
	var open: int=game.model.open_orders()
	check(open>0 and shell.menu_box.find_child("SaveUnfinished",true,false).text==L.f("%d promises kept, %d orders still open.",[game.model.on_time(),open]),"ACC-4670: Continue says what was left open")
	check(shell.unfinished({"jobs":[{"status":"Delivered"}],"completed":1})=="","and nothing when no order is open")
	# #1351: a long saved-shift name wraps into the Continue card; Settings, Credits and Quit must stay in view at the smallest tested size.
	game.save_game(1,"Overnight packaging line for the north sector pilot with every extra station and a long customer name")
	for long_window in [Vector2i(1152,720),Vector2i(1440,900)]:
		root.size=long_window
		shell.open_title()
		await settle()
		var note: Label=shell.menu_box.get_node("ContinueCard").find_children("*","Label",true,false).back()
		check(note.max_lines_visible==4 and note.text_overrun_behavior==TextServer.OVERRUN_TRIM_ELLIPSIS,"#1351 the Continue summary is capped at four lines with an ellipsis at %s" % str(long_window))
		check(rows_in_view(shell),"#1351 Continue, Settings, Credits and Quit stay in view with a long save at %s" % str(long_window))
	# The smallest window, in the longer language: the save's name shows and the bottom row still fits.
	root.size=Vector2i(960,600)
	L.select_locale("es")
	shell.open_title()
	await settle(6)
	var small_note: Label=shell.menu_box.find_child("SaveSummary",true,false)
	check(small_note.get_visible_line_count()==2 and small_note.size.y>=2*small_note.get_line_height(),"the save summary shows two lines at 960x600: %d" % small_note.get_visible_line_count())
	check(rows_in_view(shell),"every title button stays in view with a save at 960x600 in Spanish")
	# #1799: however many lines it has, the version stands beside the menu, whole and inside the window.
	shell.title_note.text="\n".join([shell.version_mark("build20-dev"),L.f("Development preview %s, not a release","0123456789"),L.t("Network switched off by the administrator")])
	await settle(6)
	var note_area: Rect2=shell.title_note.get_global_rect()
	check(rows_in_view(shell) and shell.get_global_rect().encloses(note_area) and not shell.shell_panel.get_global_rect().intersects(note_area),"the version note leaves the menu alone at 960x600: %s" % note_area)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	# G-004: the doors stand in the same place whatever the save card says.
	for window in [Vector2i(1440,900),Vector2i(1152,720),Vector2i(960,600)]:
		root.size=window
		var places: Array=[]
		for save_name in ["","Overnight packaging line for the north sector pilot with every extra station and a long customer name"]:
			game.save_game(1,save_name)
			shell.open_title()
			await settle(6)
			places.append(shell.menu_box.get_children().filter(func(c): return c is Button).map(func(c): return roundi(c.global_position.y)))
		check(places[0]==places[1],"G-004 no button moves with the save card at %s: %s" % [window,places])
	root.size=Vector2i(1440,900)
	# G-006: a market saved after the last shift is what Continue shows and opens; an older one is not.
	const Panel=preload("res://game/ui/market_panel.gd")
	Panel.folder="user://title_market_test"
	var path: String=Panel.folder.path_join("market.save")
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	var store=Panel.Session.open_local(Panel.folder)
	store.market=Panel.opening()
	store.market.advance(Panel.Model.SHIFT_LENGTH)
	check(store.save_local(),"the market is saved")
	var written: int=FileAccess.get_modified_time(path)
	check(Panel.latest(written).is_empty() and not Panel.latest(written-1).is_empty(),"G-006 only a newer market takes the card")
	for slot in 4:
		for file in game.slot_paths(slot):
			if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	shell.open_title()
	await settle()
	check(shell.menu_box.find_child("SaveShift",true,false).text==L.f("Shift %d",2) and shell.menu_box.find_child("SaveSummary",true,false).text.contains("Market"),"G-006 the card names the market and its shift: "+shell.menu_box.find_child("SaveSummary",true,false).text)
	shell.menu_box.get_children().filter(func(c): return c is Button and c.text=="Continue")[0].pressed.emit()
	await settle()
	check(shell.screen=="market","G-006 Continue opens the market")
	shell.menu_box.get_children().filter(func(c): return c is Button and c.text=="Resume the saved market")[0].pressed.emit()
	await settle()
	check(shell.screen=="market_year","Resuming it opens the year (G-175)")
	DirAccess.remove_absolute(path)
	Panel.folder="user://market"
	# G-007: no line repeats the Play buttons, and the Start here mark is whole.
	shell.open_door("Play")
	await settle(6)
	check(shell.message.text.is_empty(),"G-007 Play has no footer: "+shell.message.text)
	var mark: Control=shell.menu_box.find_child("StartHere",true,false)
	check(shell.menu_scroll.get_global_rect().encloses(mark.get_global_rect()),"G-007 the Start here mark is not cut off: %s in %s" % [mark.get_global_rect(),shell.menu_scroll.get_global_rect()])
	game.save_game(1)
	# #1351: a returning player can read their shift and still reach the bottom row.
	for window in [Vector2i(1440,900),Vector2i(1152,720)]:
		root.size=window
		for locale in ["en","es"]:
			L.select_locale(locale)
			shell.open_title()
			var original: Control=shell.menu_box.get_node("ContinueCard")
			var pos:=original.get_index()
			shell.menu_box.remove_child(original)
			original.queue_free()
			var card: Control=shell.continue_card({"name":"Test factory ".repeat(80),"current":{"business":{"shift":17}}})
			shell.menu_box.add_child(card)
			shell.menu_box.move_child(card,pos)
			await settle(6)
			var note: Label=card.find_child("SaveSummary",true,false)
			var shift: Label=card.find_child("SaveShift",true,false)
			var thumbnail: Control=card.find_child("SaveThumbnail",true,false)
			check(thumbnail!=null and thumbnail.size.y>=48 and thumbnail.is_visible_in_tree(),"An empty saved floor still has its actual thumbnail")
			check(note!=null and note.max_lines_visible==4 and note.text_overrun_behavior==TextServer.OVERRUN_TRIM_ELLIPSIS and note.tooltip_text==note.text,"Continue caps long text and preserves full details")
			check(shift!=null and shift.text==L.f("Shift %d",17) and shift.is_visible_in_tree(),"An empty floor still identifies its saved shift")
			var area: Rect2=shell.menu_scroll.get_global_rect()
			var utility: Control=shell.menu_box.get_node("UtilityRow")
			check(area.encloses(utility.get_global_rect().grow(-1)),"Utility row fits at %s %s: %s in %s" % [window,locale,utility.get_global_rect(),area])
			utility.get_child(2).pressed.emit()
			await settle()
			var body: Label=shell.menu_box.get_node_or_null("CreditsBody")
			check(body!=null and body.is_visible_in_tree() and body.text.contains("Godot") and body.text.contains("licencia" if locale=="es" else "licence"),"Credits are visible in "+locale)
			shell.back_button.pressed.emit()
			await settle()
			check(shell.screen==shell.TITLE,"Back returns from Credits")
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	clear_saves(game)
	# #61: the backdrop is one whole miniature workshop in the space the menu leaves free.
	var daybreak: Script=load("res://game/render/daybreak.gd")
	var methods: Array=daybreak.get_script_method_list().map(func(m): return m.name)
	check("diorama_bounds" in methods,"ACC-2885 the title backdrop is a measured miniature workshop")
	if "diorama_bounds" in methods:
		var bounds: Rect2=daybreak.call("diorama_bounds")
		check(Rect2(1440*0.40,0,1440*0.60,900).encloses(bounds),"ACC-2885 the whole diorama fits right of the menu: "+str(bounds))
		check(bounds.size.x>=700 and bounds.size.y>=600,"ACC-2885 the diorama fills its space: "+str(bounds))
	check(shell.menu_art.texture is ViewportTexture,"ACC-2885 the backdrop is drawn in the engine from the game's own sprites")
	for page in [shell.open_landing,shell.open_title,shell.open_settings]:
		page.call()
		await settle()
		check(shell.menu_art.visible,"ACC-2885 the workshop backdrop shows on "+shell.screen)
		var dimmed: bool=shell.screen=="settings"
		check(shell.background.color.a>=0.6 if dimmed else shell.background.color.a<=0.1,"ACC-2885 the backdrop is %s on %s" % ["dimmed" if dimmed else "bright",shell.screen])
	# #46: only the public preview says what it is, on the first screen and on the title, without pushing a button out of view.
	shell.open_landing()
	check(shell.preview.is_empty() and shell.preview_mark().is_empty() and not shell.landing_preview.visible,"an ordinary build carries no preview mark")
	shell.preview="abc1234"
	for locale in ["en","es"]:
		L.select_locale(locale)
		shell.open_landing()
		await settle()
		check(shell.landing_preview.is_visible_in_tree() and shell.landing_preview.text.contains("abc1234"),"the first screen names the preview in "+locale)
		check(shell.landing_preview.text.contains("Versión preliminar" if locale=="es" else "Development preview"),"the mark is in the player's language: "+shell.landing_preview.text)
		shell.open_title()
		await settle(6)
		check(shell.title_note.is_visible_in_tree() and shell.title_note.text.contains(shell.preview_mark()),"the title names the preview in "+locale)
		check(root.get_visible_rect().encloses(shell.message.get_global_rect()) and rows_in_view(shell),"the title still fits with the mark in "+locale)
	shell.preview=""
	L.select_locale("en")
	# At the largest menu text size (a 640x360 window crowds the title the same way), no utility label may break mid-word.
	shell.settings.set_value("accessibility","menu_text_size",shell.MENU_TEXT_SIZES.max())
	shell.open_title()
	await settle(4)
	for small in shell.menu_box.get_node("UtilityRow").get_children():
		var font: Font=small.get_theme_font("font")
		var font_size: int=small.get_theme_font_size("font_size")
		var widest: float=0.0
		for word in small.text.split(" "): widest=maxf(widest,font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
		var needed: float=widest+small.get_theme_stylebox("normal").get_minimum_size().x
		check(needed<=small.size.x,"utility label '%s' keeps whole words at a short window (%d of %d px)" % [small.text,needed,small.size.x])
	shell.settings.set_value("accessibility","menu_text_size",16)
	if failures.is_empty():
		print("PASS: four title doors, Start here, Continue above, Load/Settings/Credits visible, keyboard order and door contents.")
		quit()
	else:
		print("FAIL: %d of %d title door checks failed." % [failures.size(),checks])
		quit(1)
