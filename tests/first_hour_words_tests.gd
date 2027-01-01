extends "res://tests/test_case.gd"
## ACC-6358 (#1711): a new player's first hour, played in both languages, shows no technical name of the table in
## docs/planning/first-hour-screens.md. ACC-6359: the formal names come in the report after the player has used the ideas.
const L=preload("res://game/ui/localization.gd")
const Floor=preload("res://game/ui/small_floor_ui.gd")
const Words=preload("res://game/ui/first_hour_words.gd")
const Calm=preload("res://game/ui/calm_start.gd")
const PAGE="res://docs/planning/first-hour-screens.md"
var names: Array=[] # the technical names of one language, in small letters
var words: String="" # everything read in one language

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

## The names of the page: column 0 is English, 1 is Spanish.
func listed(column: int) -> Array:
	var table: String=FileAccess.get_file_as_string(PAGE).get_slice("| Technical name |",1).get_slice("\n\n",0)
	return Array(table.split("\n")).slice(2).map(func(row): return row.split("|")[column+1].strip_edges().to_lower()).filter(func(name): return name!="-")

## Every word that can be read now, hints included. `allowed` are the names that the player has earned.
func read(where: String, allowed: Array=[]) -> void:
	await settle()
	var all: Array=[]
	for node in root.find_children("*","Control",true,false):
		if not node.is_visible_in_tree(): continue
		var lines: Array=[node.tooltip_text]
		if node is Label or node is Button or node is RichTextLabel: lines.append(node.text)
		for line in lines:
			if line=="": continue
			all.append(line)
			for name in names:
				if not name in allowed and line.to_lower().contains(name): check(false,"%s: \"%s\" stands in: %s" % [where,name,line.left(300)])
	check(all.size()>5,"%s: there is something to read" % where)
	words+="\n".join(all)+"\n"

func play(game, until: Callable) -> void:
	for tick in 600:
		if until.call(): return
		if not game.running: game.toggle_run()
		game.accumulator=game.SECONDS_PER_TICK
		game._process(0.0)
		game.shell._process(0.0)
	check(false,"the shift goes on")

func run() -> void:
	L.install()
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	for slot in 4:
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)
	check(listed(0).size()>=15 and listed(0).has("ghost") and listed(1).size()==listed(0).size()-1,"the page lists the names")
	for lang in ["en","es"]:
		L.select_locale(lang)
		names=listed(0)+listed(1) if lang=="es" else listed(0)
		words=""
		await the_hour(game,lang)
		if lang=="en": storyboard()
	await who_knows_the_game(game)
	for slot in 4:
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)
	if failures.is_empty(): print("PASS: first hour words %d checks: ACC-6358 ACC-6359 ACC-6360" % checks)
	quit(0 if failures.is_empty() else 1)

func the_hour(game, lang: String) -> void:
	var shell=game.shell
	for slot in 4:
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)
	game.reset_shift(false)
	shell.settings.set_value("player","seen_landing",false)
	shell.open_start()
	Calm.turn(shell,true)
	await read("landing")
	shell.open_title()
	await read("title")
	Floor.start(game)
	await read("small floor")
	for index in 4: game.model.place(Floor.ROUTE[index],Vector2i(3+2*index,3))
	game.refresh()
	await read("small floor, ready")
	play(game,func(): return game.model.s.minute>20)
	await read("small floor, running")
	play(game,func(): return Floor.over(game.model))
	await read("small floor, result")
	shell.start_guide()
	await read("first shift, step 1")
	for machine in ["Cutting","Assembly"]:
		game.selected_station=game.foreman.station_index(machine)
		game.refresh()
		await read("first shift, "+machine)
	game.begin_move()
	await read("first shift, moving")
	check(game.model.place(1,Vector2i(4,3),1).begins_with("Layout updated"),"the move of the lesson")
	game.cancel_tool()
	game.refresh()
	shell._process(0.0)
	await read("first shift, step 3")
	play(game,func(): return shell.guide_step==4)
	var card: String=shell.guide_text.text
	check(card.find("Ghost")>card.find("3 min") and card.find("3 min")>0,"the saving comes first, then the name: "+card)
	await read("first shift, step 4",["ghost"])
	game.show_report()
	await read("first shift, comparison",["ghost"])
	check(not game.session_panels.comparison.is_visible_in_tree() and not game.session_panels.report_totals.is_visible_in_tree() and game.report_text.is_visible_in_tree() and game.report_text.text.begins_with(shell.assembly_gain()),"no row of zeros stands above the saving")
	check(Words.names(game)=="","no name before the shift has gone well")
	game.report_panel.hide()
	shell._process(0.0)
	await read("first shift, the extra order",["ghost"])
	shell.guide_refuse.pressed.emit()
	await read("first shift, the box",["ghost"])
	shell.guide_take.pressed.emit()
	await read("first shift, the lamp is in",["ghost"])
	play(game,func(): return game.session_ended())
	shell.open_end_report()
	var first: Array=Words.NAMES.first_shift.map(func(row): return row[1])
	check(game.session_panels.comparison.is_visible_in_tree() and game.session_panels.report_totals.is_visible_in_tree(),"at the end the figures are there")
	await the_names(game,first,["ghost"])
	await all_figures(game)
	shell.campaign_selection=3
	shell.open_campaign()
	var known: Array=["ghost"]+earned(first)
	await read("The Rush Order, before",known)
	shell.launch_campaign_selection()
	check(Words.kind(game)=="rush_order" and game.hud.goals_label.text.contains(L.t(Words.RUSH_GOAL)),"the goal in everyday words: "+game.hud.goals_label.text)
	await read("The Rush Order, opening",known)
	play(game,func(): return game.model.s.minute>90)
	await read("The Rush Order, running",known)
	play(game,func(): return game.session_ended())
	shell.open_end_report()
	check(not Words.succeeded(game) and Words.names(game)=="","who did nothing lost the rush order and hears no name")
	await read("The Rush Order, report",known)
	game.model.s.jobs[0].merge({"status":"Delivered","finished":int(game.model.s.jobs[0].due)},true)
	game.show_report()
	await the_names(game,Words.NAMES.rush_order.map(func(row): return row[1]),known)

## ACC-6360 (#1705): the storyboard tells the game as it is. Every scene has a feeling and a reason, and its buttons exist.
func storyboard() -> void:
	var table: String=FileAccess.get_file_as_string("res://docs/planning/first-hour-storyboard.md").get_slice("## The scenes",1).get_slice("\n\n",1)
	var scenes: Array=Array(table.split("\n")).slice(2).map(func(row): return Array(row.split("|")).map(func(cell): return cell.strip_edges()))
	check(scenes.size()==16,"sixteen scenes: %d" % scenes.size())
	var bold:=RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	for scene in scenes:
		check(scene.size()==7 and scene.slice(2,6).all(func(cell): return cell!=""),"scene %s says what happens, the feeling and the reason" % scene[1])
		for found in bold.search_all(scene[3]): check(("\n"+words).contains("\n"+found.get_string(1)+"\n"),"scene %s: the button %s is on the screen" % [scene[1],found.get_string(1)])

func earned(keys: Array) -> Array:
	return keys.map(func(key): return L.t(key).to_lower())+keys.map(func(key): return L.t(key).to_lower().get_slice(" ghost",0).trim_suffix(" against the").trim_suffix(" con el"))

func the_names(game, keys: Array, known: Array) -> void:
	var text: String=game.report_text.text
	for key in keys: check(text.contains(L.t(key)),"the report names %s: %s" % [key,text])
	check(keys.all(func(key): return earned([key]).any(func(name): return name in names)),"both names stand in the table: %s" % [earned(keys)])
	check(text.length()<900,"the report is short: %d" % text.length())
	await read("report",known+earned(keys))

func all_figures(game) -> void:
	var button: Array=game.report_links.get_children().filter(func(link): return link is Button and link.text==L.t("All figures of this shift"))
	check(button.size()==1,"one button has the rest")
	button[0].pressed.emit()
	await settle()
	check(game.report_text.text.contains(L.t("DETAILS")) and game.report_text.text.length()>1500 and game.report_panel.visible,"it shows every line that stood there before")
	game.report_panel.hide()

## Without the calm start nothing changes.
func who_knows_the_game(game) -> void:
	L.select_locale("en")
	Calm.turn(game.shell,false)
	game.shell.campaign_selection=3
	game.shell.launch_campaign_selection()
	await settle()
	check(Words.kind(game)=="" and game.hud.goals_label.text.contains("Practising: ") and game.hud.goals_label.text.contains("Backlog"),"who knows the game keeps the whole ticket")
	game.show_report()
	check(game.report_text.text.contains("DETAILS"),"and the whole report")
