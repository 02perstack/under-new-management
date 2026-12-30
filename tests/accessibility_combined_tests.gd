extends "res://tests/keyboard_journey_tests.gd"
## Accessibility combined (HC-30, PX-083, AUD-08): the keyboard-only core loop of keyboard_journey_tests.gd
## (title, Sandbox practice, floor cursor select and inspect, build, run, review, save, resume) with the
## largest menu text, large floor text, reduced motion and muted sound all on, in the smallest supported window
## (Shell.WINDOW_SIZES[0]). At the title, on the floor and on the shift report, every visible button and
## single-line label sits inside the window and its text fits its box.
## Limitation: headless window and injected key events; fonts measured, not seen.

const Shell=preload("res://game/ui/shell.gd")

var clip_counts: Dictionary={}

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Shell.WINDOW_SIZES[0]
	var game=await new_game()
	var shell=game.shell
	shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.back())
	shell.settings.set_value("accessibility","floor_text",true)
	shell.settings.set_value("audio","muted",true) # #42 Stage 73: the combined journey runs with sound muted
	shell.apply_settings()
	game.reduced_motion=true
	await settle()
	check(shell.menu_text_size()==Shell.MENU_TEXT_SIZES.back() and game.floor_text_extra()>0 and game.reduced_motion and AudioServer.is_bus_mute(0),"largest menu text, large floor text, reduced motion and muted sound are all on")
	shell.open_title()
	await settle()
	unclipped(shell,"title")
	await journey(game)
	check(game.reduced_motion and game.floor_text_extra()>0 and AudioServer.is_bus_mute(0),"the settings, muted sound included, hold through the whole loop")
	await screens(game,"")
	for large in Shell.WINDOW_SIZES.slice(3):
		root.size=large
		game.shell.update_menu_layout()
		game.layout_floor_toolbar()
		await screens(game," at %d × %d" % [large.x,large.y])
	await desks_grow(game)
	shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES[0])
	shell.settings.set_value("accessibility","floor_text",false)
	shell.apply_settings()
	game.queue_free()
	await settle()
	no_box_keeps_the_tab_key("res://game")
	if failures.is_empty():
		print("PASS: accessibility combined %d checks: keyboard-only core loop with %d-point menu text, large floor text and reduced motion at %d × %d; nothing clipped on the title, Live floor, Build and shift report there (%d, %d, %d and %d controls) or at the largest window %d × %d." % [
			checks,Shell.MENU_TEXT_SIZES.back(),Shell.WINDOW_SIZES[0].x,Shell.WINDOW_SIZES[0].y,clip_counts.get("title",0),clip_counts.get("floor",0),clip_counts.get("build",0),clip_counts.get("shift report",0),Shell.WINDOW_SIZES.back().x,Shell.WINDOW_SIZES.back().y])
		quit(0)
	else:
		print("FAIL: %d of %d accessibility combined checks failed." % [failures.size(),checks])
		quit(1)

## ACC-6065: the desks grow with the menu text. Every text of up to 16 points on the five panels gets larger with the largest
## setting, and none is cut off, in the smallest and in the standard window. That setting is 150%, less than the 200% of WCAG 1.4.4,
## and the captions under key figures grow by two points only.
func desks_grow(game) -> void:
	for window in [Shell.WINDOW_SIZES[0],Shell.WINDOW_SIZES[2]]: # the standard window last: there the texts are not enlarged already
		root.size=window
		game.layout_floor_toolbar()
		var large: Dictionary=await desk_text(game,Shell.MENU_TEXT_SIZES.back()," at %d × %d" % [window.x,window.y])
		if window!=Shell.WINDOW_SIZES[2]: continue
		var small: Dictionary=await desk_text(game,Shell.MENU_TEXT_SIZES[0],"")
		var both: Array=small.keys().filter(func(key): return small[key][0]<=16 and large.has(key))
		check(both.size()>50,"ACC-6065: the texts of the desks were found: %d" % both.size())
		for key in both: check(large[key][0]>=small[key][0]+(2 if small[key][1]=="Caption" else 4),"ACC-6065: %s grows: %d, then %d" % [key,small[key][0],large[key][0]])

func desk_text(game, size: int, screen: String) -> Dictionary:
	game.shell.settings.set_value("accessibility","menu_text_size",size)
	game.shell.apply_settings()
	game.refresh()
	var out: Dictionary={}
	for entry in [["report","show_report",game.report_panel],["business","open_business",game.business_panel],["materials","open_inventory",game.inventory_panel],
			["crew","open_people",game.people_panel],["experiment","open_experiment",game.experiment_panel]]:
		game.call(entry[1])
		await settle()
		for text in entry[2].find_children("*","Control",true,false):
			if (text is Label or text is Button) and text.is_visible_in_tree() and not text.text.strip_edges().is_empty(): out["%s: %s" % [entry[0],text.text.left(50)]]=[text.get_theme_font_size("font_size"),str(text.name)]
		if screen!="": unclipped(entry[2],entry[0]+screen)
		entry[2].hide()
	return out

## #1564, WCAG 2.1.2: a TextEdit writes a tab when Tab is pressed, unless it is told not to. A keyboard could never leave it.
func no_box_keeps_the_tab_key(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder): no_box_keeps_the_tab_key(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd"): continue
		var source: String=FileAccess.get_file_as_string(folder.path_join(file))
		var made: int=source.count("TextEdit.new()")
		var free: int=source.count(".tab_input_mode=false")+source.count("Exchange.read_only(")
		if made>0: check(free>=made,"%s: %d text boxes, %d of them let the Tab key go on" % [file,made,free])

## PX-083: title, Live floor, Build and Review at the current window, with the settings still on.
func screens(game, suffix: String) -> void:
	game.report_panel.hide()
	game.shell.open_title()
	await settle()
	if suffix!="": unclipped(game.shell,"title"+suffix)
	game.shell.enter_session()
	await settle()
	game.refresh()
	await settle()
	unclipped(game,"floor"+suffix)
	game.set_build_mode(true)
	game.refresh()
	await settle()
	check(game.build_mode,"Build opens"+suffix)
	unclipped(game,"build"+suffix)
	game.set_build_mode(false)
	game.report_dialogs.show_report()
	await settle()
	unclipped(game,"shift report"+suffix)

## Every visible button and single-line label under `node` is inside the window and wide enough for its text.
func unclipped(node: Node, screen: String) -> void:
	var window: Rect2=Rect2(Vector2.ZERO,root.get_visible_rect().size).grow(1.0)
	var count: int=0
	for control in node.find_children("*","Control",true,false):
		if not (control is Button or control is Label) or not control.is_visible_in_tree() or control.text.strip_edges().is_empty(): continue
		var rect: Rect2=control.get_global_rect()
		if rect.size.x<1.0 or rect.size.y<1.0: continue
		count+=1
		# Inside a scroll area only the area itself must fit; its content scrolls to the focused control.
		var scroller: Node=control.get_parent()
		while scroller!=null and not scroller is ScrollContainer: scroller=scroller.get_parent()
		if scroller!=null:
			check(window.encloses(scroller.get_global_rect()) and scroller.follow_focus,"%s: the scroll area holding \"%s\" fits the window and follows focus" % [screen,control.text.left(40)])
			rect=rect.intersection(scroller.get_global_rect())
			if rect.size.x<1.0 or rect.size.y<1.0: continue
		check(window.encloses(rect),"%s: \"%s\" is inside the %s window (%s)" % [screen,control.text.left(40),root.size,rect])
		if control is Label and control.autowrap_mode!=TextServer.AUTOWRAP_OFF: continue
		if control is Button and control.clip_text: continue
		var font: Font=control.get_theme_font("font")
		var size: int=control.get_theme_font_size("font_size")
		var widest: float=0.0
		for line in control.text.split("\n"): widest=maxf(widest,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)
		var room: float=rect.size.x
		if control is Button:
			var box: StyleBox=control.get_theme_stylebox("normal")
			room-=box.get_margin(SIDE_LEFT)+box.get_margin(SIDE_RIGHT)
			if control.icon!=null and control.vertical_icon_alignment==VERTICAL_ALIGNMENT_CENTER: room-=control.icon.get_width()+control.get_theme_constant("h_separation")
		if control is Button and control.autowrap_mode!=TextServer.AUTOWRAP_OFF: # it may break into lines, all of them inside the box
			var lines: float=font.get_multiline_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,room,size).y
			widest=0.0
			for word in control.text.replace("\n"," ").split(" "): widest=maxf(widest,font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)
			check(lines<=control.size.y+1.0,"%s: the lines of \"%s\" fit its box (%.0f of %.0f px)" % [screen,control.text.left(40),lines,control.size.y])
		check(widest<=room+1.0,"%s: \"%s\" fits its box (%.0f of %.0f px; box %.0f, font %d, %s)" % [screen,control.text.left(40),widest,room,rect.size.x,size,control.get_path()])
	clip_counts[screen]=count
	check(count>0,"%s: controls were measured" % screen)
