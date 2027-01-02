extends "res://tests/test_case.gd"
## ACC-6352 (#1699): at a first launch about a third of each main page waits behind one button, and the button brings it
## back for good. ACC-6353: the floor of a new player's first shift has the simple interface. Who knows the game keeps every page.
const L=preload("res://game/ui/localization.gd")
const Calm=preload("res://game/ui/calm_start.gd")
const ActionSearch=preload("res://game/ui/action_search.gd")
const SmallFloor=preload("res://game/ui/small_floor_ui.gd")
const SimpleMode=preload("res://game/ui/simple_mode.gd")
## The same count stands in docs/planning/first-hour-screens.md: page -> [buttons in all, for a new player].
## The floor of a full game, and of a new player in the first shift, in the same table.
const FLOOR=[44,23]
const WAITS={"title":"Create, Load game, Credits","door_Learn":"Role days, Method modules, A part that failed and more","door_Play":"Industry Circuit, Today's challenge, Market and more",
	"door_Train others":"Run a live exercise, Cohort and course view (instructor), Team results (class comparison)","door_Create":"Gallery of finished places, Make a campaign, Brand pack"}
const COUNT={"title":[10,7],"door_Learn":[19,7],"door_Play":[10,5],"door_Train others":[8,5],"door_Create":[6,3]}

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func show_page(shell, page: String) -> void:
	if page=="title": shell.open_title()
	else: shell.open_door(page.trim_prefix("door_"))
	await settle()

func seen(shell) -> Array:
	return shell.menu_box.find_children("*","Button",true,false).filter(func(b): return b.is_visible_in_tree() and b.name!="ShowEverything")

func captions(shell) -> Array: return seen(shell).map(func(b): return b.text.get_slice("\n",0))

func more(shell) -> Button: return shell.menu_box.get_node_or_null("ShowEverything")

func clear_saves(game) -> void:
	for slot in 4:
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	clear_saves(game)
	check(not Calm.on(shell) and not SimpleMode.first_hour(game),"a player who has the game already sees no change")
	shell.start_guide()
	await settle()
	shell.stop_guide()
	game.refresh()
	await settle()
	var whole: Array=floor_controls(game)
	for page in COUNT:
		await show_page(shell,page)
		check(captions(shell).size()==COUNT[page][0] and more(shell)==null,"%s is whole: %d" % [page,captions(shell).size()])
	shell.settings.set_value("player","seen_landing",false)
	shell.open_start()
	await settle()
	check(shell.screen==shell.LANDING and Calm.on(shell),"a first launch is calm")
	var all: int=0
	var few: int=0
	for page in COUNT:
		await pages(shell,page)
		all+=COUNT[page][0]
		few+=COUNT[page][1]
	check(all-few>=all/3.0,"a third of the menu pages waits: %d of %d" % [all-few,all])
	await the_floor(game,whole)
	await settings_page(shell)
	# A saved game: the title is whole, because Load game is what a returning player looks for.
	Calm.turn(shell,true)
	game.save_game(1)
	await show_page(shell,"title")
	check(captions(shell).has("Load game") and more(shell)==null,"with a save the title is whole")
	clear_saves(game)
	Calm.turn(shell,false)
	if failures.is_empty(): print("PASS: calm start %d checks: ACC-6352 ACC-6353 ACC-6356" % checks)
	quit(0 if failures.is_empty() else 1)

func pages(shell, page: String) -> void:
	await show_page(shell,page)
	check(captions(shell).size()==COUNT[page][1],"%s for a new player: %s" % [page,captions(shell)])
	var button: Button=more(shell)
	check(button!=null and button.text.get_slice("\n",0)=="Show everything (%d more)" % (COUNT[page][0]-COUNT[page][1]),"the button says how many wait")
	check(button.text.get_slice("\n",1)==WAITS[page],"and what, before anybody presses it: "+button.text)
	# harness/web_smoke.py walks these two pages by Tab at a first launch.
	if page=="title": check(captions(shell).find("Settings")==5 and captions(shell).find("Play")==3,"web_smoke.py counts the title: %s" % [captions(shell)])
	if page=="door_Play": check(captions(shell).find("Sandbox practice")==4,"web_smoke.py counts Play: %s" % [captions(shell)])
	check(shell.update_tab_order().has(button) and shell.update_tab_order().all(func(c): return c.is_visible_in_tree()),"Tab reaches the button and nothing hidden")
	for caption in Calm.LATER[page]: check(shell.menu_box.find_children("*","Button",true,false).any(func(b): return b.text.get_slice("\n",0)==caption),"%s still has %s" % [page,caption])
	button.grab_focus()
	button.pressed.emit()
	await settle()
	var back: Control=root.gui_get_focus_owner()
	check(captions(shell).size()==COUNT[page][0] and not button.visible and back is Button and back.text.get_slice("\n",0) in Calm.LATER[page],"%s is whole again and the keyboard stands on the first of them" % page)
	check(shell.menu_scroll.get_global_rect().intersects(back.get_global_rect()),"and it is in view")
	shell.open_settings()
	await show_page(shell,page)
	check(captions(shell).size()==COUNT[page][0] and more(shell)==null,"%s stays whole" % page)

func floor_controls(game) -> Array:
	var menu: PopupMenu=game.game_menu.get_popup()
	var entries: Array=range(menu.item_count).filter(func(i): return not menu.is_item_separator(i)).map(func(i): return "Menu: "+menu.get_item_text(i))
	return game.find_children("*","BaseButton",true,false).filter(func(b): return b.is_visible_in_tree() and not game.shell.is_ancestor_of(b)).map(func(b): return str(b.text)+" ("+str(b.name)+")")+entries

## Every entry of the Menu as [name, whether it can be used]. ACC-6356: an entry that is not there may not rename another.
func menu(game) -> Dictionary:
	var popup: PopupMenu=game.game_menu.get_popup()
	var out: Dictionary={}
	for at in popup.item_count:
		if not popup.is_item_separator(at) and popup.get_item_submenu_node(at)==null: out[popup.get_item_id(at)]=[L.t(popup.get_item_text(at)),not popup.is_item_disabled(at)]
	return out

func the_menu(game, where: String, calm: bool) -> void:
	game.refresh()
	var now: Dictionary=menu(game)
	var wanted: Dictionary={0:"Save",1:"Load",2:"Restart",17:"Shift report",100:"Main menu",3:"Field guide",19:"Find an action",18:"Full interface" if calm else "Simple guided mode",5:"Motion: reduced" if game.reduced_motion else "Motion: smooth",6:"Grid contrast: high" if game.strong_grid else "Grid contrast: normal"}
	for id in wanted: check(now.get(id)==[L.t(wanted[id]),not (game.shell.guiding() and id in game.shell.GUIDE_BLOCKED_MENU)],"%s: the Menu has %s: %s" % [where,wanted[id],now.get(id)])
	check((now.has(4) or now.has(7))!=calm,"%s: Friday Rush and the next order %s" % [where,"wait" if calm else "are there"])
	if not calm:
		wanted[4]="Friday Rush"
		wanted[7]=""
		for entry in game.GAME_MENU[game.DESK_MENU][1]:
			if game.desk_missing(entry[1]): continue
			wanted[entry[1]]=entry[0]
			check(now.get(entry[1])==[L.t(entry[0]),true],"%s: the Menu has %s: %s" % [where,entry[0],now.get(entry[1])])
		check(now.size()==wanted.size() and wanted.size()>=18,"%s: and nothing else: %s" % [where,now.values()])
	if calm: check(now.size()==wanted.size(),"%s: nothing else stands there: %s" % [where,now.values()])
	else: check(now[4]==[L.t("Friday Rush"),true] and now[7][0].begins_with(L.t("Advance to next scheduled order").left(8)) and now[7][1]==(not game.running and game.next_scheduled_order()>=0),"%s: both have their own name and state: %s %s" % [where,now[4],now[7]])
	var found: Array=ActionSearch.index(game).map(func(row): return row.caption)
	for caption in ["Friday Rush","Advance to next scheduled order"]: check(found.any(func(name): return name.begins_with(L.t(caption))),"%s: Find an action has %s" % [where,caption])

func the_floor(game, whole: Array) -> void:
	game.shell.start_guide()
	await settle()
	check(SimpleMode.enabled(game) and not game.simple_prompt.visible and game.shell.guide_card.visible,"the first shift has the simple interface, and only the guide says what comes next")
	var taught: int=floor_controls(game).size()
	check([whole.size(),taught]==FLOOR and "| %d | %d | The desks" % FLOOR in FileAccess.get_file_as_string("res://docs/planning/first-hour-screens.md"),"the lesson shows %d of %d, as the page says" % [taught,whole.size()])
	check(taught<=whole.size()*2/3.0,"at most two thirds")
	the_menu(game,"first shift",true)
	L.select_locale("es")
	game.localise_toolbar()
	the_menu(game,"first shift in Spanish",true)
	L.select_locale("en")
	game.localise_toolbar()
	game.shell.stop_guide()
	game.refresh()
	await settle()
	var calm: Array=floor_controls(game)
	print("floor: whole %d, lesson %d, lesson closed %d" % [whole.size(),taught,calm.size()])
	check(calm.size()>taught and calm.size()<whole.size() and not game.hud.rail_button("Undo").visible,"with the lesson closed a part comes back: %d" % calm.size())
	check(game.hud.rail_button("Machines").visible and game.play_button.is_visible_in_tree(),"what the lesson needs stays")
	game.handle_game_menu(18)
	await settle()
	check(not SimpleMode.enabled(game) and floor_controls(game).size()>=whole.size(),"the Menu brings the full interface back")
	check(menu(game)[7][0].begins_with("Advance to next scheduled order") and menu(game)[7][1]==(game.next_scheduled_order()>=0),"with the right state at once")
	the_menu(game,"full interface",false)
	game.shell.settings.erase_section_key("interface","simple_mode")
	game.refresh()
	check(SimpleMode.enabled(game),"without a choice it is the simple one")
	SmallFloor.start(game)
	await settle()
	the_menu(game,"small floor",true)
	game.shell.launch(1,true)
	await settle()
	check(not SimpleMode.enabled(game) and game.hud.rail_button("Undo").visible and not game.simple_prompt.visible,"every other game has the full interface at once")
	the_menu(game,"the next game",false)

func settings_page(shell) -> void:
	for calm in [true,false]:
		shell.open_settings()
		await settle()
		var row: Array=seen(shell).filter(func(b): return b.text.begins_with("Menu pages: "))
		check(row.size()==1 and row[0].text=="Menu pages: "+("only what a new player needs" if calm else "everything"),"Settings says what the pages show")
		row[0].pressed.emit()
		await settle()
		check(Calm.on(shell)!=calm,"and changes it")
	check(Calm.shown(shell).is_empty(),"the calmer screen starts folded again")
	L.select_locale("es")
	await show_page(shell,"door_Learn")
	check(more(shell)!=null and more(shell).text=="Mostrar todo (12 más)\nJornadas por puesto, Módulos de método, Una pieza que falló y más","in Spanish the same buttons wait")
	await show_page(shell,"title")
	check(more(shell)!=null and more(shell).text=="Mostrar todo (3 más)\nCrear, Cargar partida, Créditos","on the title too: "+(more(shell).text if more(shell)!=null else "none"))
	L.select_locale("en")
