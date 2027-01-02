extends "res://tests/test_case.gd"
## ACC-6354 (#1702): the title offers an empty room, four machines and one order, and the result leads to the first lesson.
## ACC-6355: where the machines stand decides whether the order is on time, by mouse or by keyboard, and no save changes.
const L=preload("res://game/ui/localization.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Floor=preload("res://game/ui/small_floor_ui.gd")
const SimpleMode=preload("res://game/ui/simple_mode.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const JobTicket=preload("res://game/ui/job_ticket.gd")
## Where Cutting, Forming, Assembly and Inspection stand.
const CORNERS=[[10,1],[1,1],[10,6],[3,6]]
const SPREAD=[[3,2],[8,2],[3,6],[9,6]]
const LINE=[[3,3],[5,3],[7,3],[9,3]]
## Minutes until the order is delivered; docs/planning/first-hour-screens.md names the same two.
const TOOK={SPREAD:97,LINE:75}

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func build(game, places: Array) -> void:
	for index in 4:
		var said: String=game.model.place(Floor.ROUTE[index],Vector2i(places[index][0],places[index][1]))
		check(said.begins_with("Layout updated"),"the machine fits: "+said)
	game.refresh()

## Plays through the game's own clock until something stops it.
func play(game) -> int:
	if not game.running: game.toggle_run()
	var ticks: int=0
	while game.running and ticks<400:
		game.accumulator=game.SECONDS_PER_TICK
		game._process(0.0)
		ticks+=1
	return ticks

func finish(game, places: Array) -> Dictionary:
	Floor.start(game)
	build(game,places)
	var stops: int=0
	while not Floor.over(game.model) and stops<20:
		play(game)
		stops+=1
	check(stops==1,"nothing interrupts the run: %d %s" % [stops,game.status.text])
	return game.model.s.jobs[0]

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	for slot in 4:
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)
	shell.open_title()
	await settle()
	var door: Button=shell.menu_box.get_node("SmallFloor")
	check(door.text=="Design a small floor" and door.is_visible_in_tree() and door in shell.update_tab_order(),"the title offers it, for the keyboard too")
	door.pressed.emit()
	await settle()
	check(not shell.is_open() and game.build_mode and game.model.s.stations.is_empty() and game.model.s.jobs.size()==1,"an empty room with one order, ready to build")
	var bar: Array=game.hud.bar_tools.filter(func(tool): return tool.is_visible_in_tree() and tool!=game.hud.catalogue_button).map(func(tool): return game.build_tools.find(tool))
	bar.sort()
	check(bar==[0,1,2,3],"four machines in the Build bar: %s" % [bar])
	check(game.build_tools[0].text.begins_with("Cutting $1,800"),"a button names one machine and its price: "+game.build_tools[0].text)
	var goals: Array=JobTicket.objectives(game.model,-1,Callable(),Callable())
	check(goals.size()==1 and JobTicket.line(goals[0]).begins_with("[ ] Deliver the order by "),"one goal: %s" % [goals])
	check(game.simple_prompt.is_visible_in_tree() and game.simple_prompt.text=="Place a machine for: Cutting, Forming, Assembly, Inspection.","one line says what comes next: "+game.simple_prompt.text)
	check(game.status.text.is_empty(),"and it stands there once: "+game.status.text)
	root.size=Vector2i(800,600)
	game.layout_floor_toolbar()
	await settle()
	check(game.simple_prompt.get_theme_font_size("font_size")>=game.hud.least_text,"in a small window it is large enough to read: %d, at least %d" % [game.simple_prompt.get_theme_font_size("font_size"),game.hud.least_text])
	root.size=Vector2i(1440,900)
	game.layout_floor_toolbar()
	await settle()
	game.toggle_run()
	check(not game.running and game.build_mode,"without its machines the clock does not start")
	for places in [CORNERS,SPREAD,LINE]:
		var job: Dictionary=finish(game,places)
		print("small floor: finished %d, due %d, walked %d, status %s, %s" % [int(job.finished),int(job.due),int(game.model.s.travel),job.status,Floor.result(game.model).replace("\n"," ")])
		check(not TOOK.has(places) or int(job.finished)==TOOK[places],"the page names this time: %d" % int(job.finished))
		check((int(job.finished)<=int(job.due))==(places==LINE),"only the short path is on time")
	await the_result(game)
	await by_hand(game)
	await out_of_money(game)
	await what_undo_gives(game)
	await no_undo(game)
	var record=LearnerRecord.new()
	record.load_record()
	check(not LearnerRecord.last_opened([record.data]).has(Floor.NAME),"and it stands in no record")
	check(range(4).all(func(slot): return game.read_slot(slot).is_empty()),"nothing was saved")
	await every_language(game)
	# Last, because this one is saved as usual.
	game.shell.launch(1,true)
	game.set_build_mode(true)
	await settle()
	check(game.build_tools[0].text.begins_with("Cutting from $250"),"elsewhere a button is a family again: "+game.build_tools[0].text)
	game.set_build_mode(false)
	if failures.is_empty(): print("PASS: small floor %d checks: ACC-6354 ACC-6355" % checks)
	quit(0 if failures.is_empty() else 1)

## ACC-6357: a player who bought too much gets the money back with what is on the screen.
func out_of_money(game) -> void:
	Floor.start(game)
	await settle()
	for bought in [[3,Vector2i(5,3)],[3,Vector2i(7,6)],[3,Vector2i(9,6)],[0,Vector2i(3,3)]]:
		check(game.model.place(bought[0],bought[1]).begins_with("Layout updated"),"three Forming machines and one Cutting machine fit")
	game.refresh()
	game.build_tools[1].pressed.emit()
	game.floor_camera.set_keyboard_floor(true)
	game.hover=Vector2i(7,3)
	game.update_placement()
	check(game.placement_error.contains("Press Undo") and not game.build_hint.text.contains("customer payments"),"the preview names a way out: "+game.build_hint.text)
	var enter:=InputEventKey.new()
	enter.keycode=KEY_ENTER
	enter.pressed=true
	game.floor_camera.handle_floor_cursor(enter)
	check(game.status.text.contains("Press Undo") and not game.status.text.contains("customer payments"),"so does the refusal: "+game.status.text)
	var undo: Button=game.hud.rail_button("Undo")
	for left in [3,2,1]:
		await settle()
		check(undo.is_visible_in_tree() and not undo.disabled,"Undo can be seen and pressed")
		undo.pressed.emit()
		check(game.model.s.stations.size()==left,"it takes one machine back: "+game.status.text)
	for kind in [0,1,2]: check(game.model.place(kind,[Vector2i(3,3),Vector2i(7,3),Vector2i(9,3)][kind]).begins_with("Layout updated"),"the money is back")
	game.refresh()
	play(game)
	check(int(game.model.s.jobs[0].finished)==TOOK[LINE],"and the floor runs as if nothing had happened")

## Undo is named when it gives money back: not after Remove, whose credit it would take away, but after a room too.
func what_undo_gives(game) -> void:
	var short: String="Insufficient cash for this change. Wait for customer payments or choose a cheaper option."
	Floor.start(game)
	await settle()
	build(game,LINE)
	check(game.model.dismantle_station(3).begins_with("Dismantled"),"a machine is removed")
	check(Floor.said(game.model,short).contains("Remove a machine"),"Undo would take the credit away: "+Floor.said(game.model,short))
	Floor.start(game)
	await settle()
	var cash: float=game.model.s.cash
	check(Placement.place(game.model,"r10",Vector2i(4,0)).begins_with("Placed") and game.model.layout_history.is_empty() and game.model.s.cash<cash,"a room is bought, no machine")
	check(Floor.said(game.model,short).contains("Press Undo"),"Undo gives its price back: "+Floor.said(game.model,short))
	Placement.undo(game.model)
	check(game.model.s.cash==cash,"and it does")
	check(Placement.place(game.model,"r10",Vector2i(4,0)).begins_with("Placed"),"bought again")
	game.model.tick()
	check(Floor.said(game.model,short).contains("Remove a machine"),"not once the clock has run")

## Undo does nothing once the clock has run or in a loaded floor, so there the game names what works.
func no_undo(game) -> void:
	for loaded in [false,true]:
		Floor.start(game)
		await settle()
		build(game,LINE)
		check(game.model.s.cash<2600 and Floor.can_undo(game.model),"the money is spent, and Undo would work")
		if loaded:
			check(game.save_game(1),"saved")
			game.load_game(1)
			await settle()
		else:
			for tick in 3: game.model.tick()
		for path in game.slot_paths(1): DirAccess.remove_absolute(path)
		check(Floor.on(game.model) and not Floor.can_undo(game.model) and not game.model.undo_layout().contains("undone"),"Undo does nothing here (loaded %s)" % loaded)
		game.set_build_mode(true)
		game.begin_build(3)
		game.hover=Vector2i(3,6)
		game.update_placement()
		check(game.build_hint.text.contains("Remove a machine") and not game.build_hint.text.contains("Undo"),"the preview: "+game.build_hint.text)
		game.cancel_tool()
		for lang in ["en","es"]:
			L.select_locale(lang)
			for said in ["Insufficient cash for this upgrade. Wait for customer payments or choose a cheaper option.",L.t("Insufficient cash for this change. Wait for customer payments or choose a cheaper option.")]:
				game.refuse(said)
				check(game.status.text.contains("Remove a machine" if lang=="en" else "Quita una máquina") and not game.status.text.contains("customer payments") and not game.status.text.contains("clientes"),"every refusal: "+game.status.text)
			game.placement_tool.say("X: "+L.t("Insufficient cash for this change. Wait for customer payments or choose a cheaper option."))
			check(game.build_hint.text.contains("Remove a machine" if lang=="en" else "Quita una máquina"),"and a preview of a room: "+game.build_hint.text)
		L.select_locale("en")
		if loaded:
			var cash: float=game.model.s.cash
			check(game.model.dismantle_station(3).begins_with("Dismantled") and game.model.s.cash>cash and game.model.s.cash<cash+game.Model.PRICES[2],"Remove gives a part of the price")
			game.restart()
			check(Floor.on(game.model) and game.model.s.stations.is_empty() and int(game.model.s.cash)==10000,"Restart gives all of it")

## The four machines with the keyboard alone, and a save that the player makes.
func by_hand(game) -> void:
	Floor.start(game)
	await settle()
	for index in 4:
		var tool: Button=game.build_tools[Floor.ROUTE[index]]
		check(tool.is_visible_in_tree() and tool.focus_mode==Control.FOCUS_ALL,"Tab reaches the machine")
		tool.pressed.emit()
		game.floor_camera.set_keyboard_floor(true)
		game.hover=Vector2i(LINE[index][0],LINE[index][1])
		game.update_placement()
		var enter:=InputEventKey.new()
		enter.keycode=KEY_ENTER
		enter.pressed=true
		game.floor_camera.handle_floor_cursor(enter)
		game.refresh()
		check(game.model.s.stations.size()==index+1,"Enter places machine %d: %s" % [index+1,game.status.text])
	check(game.simple_prompt.text=="Press Run to start the shift clock.","then the line says Run: "+game.simple_prompt.text)
	game.restart()
	check(Floor.on(game.model) and game.model.s.stations.is_empty() and game.save_game(3) and game.read_slot(3).is_empty(),"the game does not save it by itself, also after Restart")
	build(game,LINE)
	check(game.save_game(1),"the player can")
	var kept: Dictionary=game.model.s.duplicate(true)
	game.shell.start_guide()
	game.load_game(1)
	await settle()
	check(Floor.on(game.model) and game.model.s.stations.size()==4 and game.model.s.jobs[0].due==kept.jobs[0].due,"and gets the same floor back")
	for path in game.slot_paths(1): DirAccess.remove_absolute(path)
	game.model.s.workplace.small_floor="yes"
	check(not Floor.on(game.model),"a mark that the game never writes counts for nothing")

func the_result(game) -> void:
	await settle()
	check(game.report_panel.is_visible_in_tree() and game.report_text.text==Floor.result(game.model) and game.report_text.text.contains("on time with"),"the result opens by itself: "+game.report_text.text)
	check(game.report_text.text.length()<200,"and is no wall of text")
	var next: Button=game.session_panels.primary_action
	check(next.visible and next.text=="Next: start your first shift" and next.focus_mode==Control.FOCUS_ALL,"its one big button is the first lesson")
	game.report_links.get_node("BuildAgain").pressed.emit()
	await settle()
	check(Floor.on(game.model) and game.model.s.stations.is_empty() and game.build_mode and not game.report_panel.visible,"it can be built again")
	Floor.show_result(game)
	next.pressed.emit()
	await settle()
	check(game.shell.guiding() and not Floor.on(game.model),"and the next step starts the first shift")
	game.shell.open_door("Play")
	await settle()
	check(game.shell.menu_box.get_children().any(func(card): return card is Button and card.text.begins_with(Floor.NAME)),"who has a save finds it behind Play")

func every_language(game) -> void:
	L.select_locale("es")
	Floor.start(game)
	await settle()
	check(Floor.prompt(game).begins_with("Coloca una máquina para: ") and L.t(Floor.NAME)!=Floor.NAME and not Floor.result(game.model).contains("The"),"in Spanish too")
	L.select_locale("en")
