extends "res://tests/test_case.gd"
## ACC-6320 (#1589): a page of intent before a shift, a crew that does what stands on it and nothing else, and which gap led to what.
const Model=preload("res://game/sim/simulation.gd")
const Intent=preload("res://game/sim/shift_intent.gd")
const Log=preload("res://game/sim/intent_log.gd")
const Ui=preload("res://game/ui/intent_ui.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Control:
	for b in game.report_links.get_children(): if b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func text() -> String: return game.report_text.text

func clean() -> void:
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)

func choose(key: String, value: String) -> void:
	var pick: OptionButton=link(key)
	for index in pick.item_count:
		if pick.get_item_metadata(index)==value:
			pick.select(index)
			pick.item_selected.emit(index)

func run() -> void:
	L.install()
	L.select_locale("en")
	clean()
	crew()
	bad_entries()
	clean()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	await small()
	clean()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d shift intent checks: the crew follows the page word for word, and each gap is named with what it led to." % checks)
	quit(0 if failures.is_empty() else 1)

## A shop with one broken machine, a page given to the crew, and an hour of work.
func hour(told: Dictionary, limit: int=-1, first: String="") -> Model:
	var made: Dictionary=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	var model=made.model
	for index in 2: model.s.workers[index].skills=[0,1]
	model.s.supply.spares=0
	check(Intent.give(model,told,limit,first)=="","the crew takes the page: "+str(told))
	check(Intent.give(model,told,limit,first)=="","which can be given again before the clock runs")
	model.fail_station(0)
	for minute in 60: model.tick()
	check(Intent.fixed(model) and Intent.give(model,told,limit,first)!="","afterwards it holds")
	var state=JSON.parse_string(JSON.stringify(model.s))
	check(Model.broken_system(preload("res://game/sim/save_validation.gd").normalize(state)).is_empty() and model.state_problem().is_empty(),"the game can be saved: %s %s" % [Model.broken_system(state),model.state_problem()])
	return model

func about(model, line: String) -> Dictionary:
	var rows: Array=Intent.review(model).filter(func(row): return row.line==line and row.get("kind","breakdown") in ["breakdown"])
	return {} if rows.is_empty() else rows[0]

func asked(model) -> Array:
	return model.s.event_history.filter(func(event): return str(event.text).begins_with("The crew asks you first") and str(event.text).contains("is broken"))

func crew() -> void:
	var alone=hour({"repair":"alone"},2000)
	check(about(alone,"repair").cause=="done" and (not alone.s.stations[0].get("broken",false) or int(alone.s.stations[0].service_left)>0) and int(alone.s.delegation.roles.floor.limit)==2000,"told to repair, with an amount: it is repaired, and somebody is lead: "+str(Intent.review(alone)))
	var poor=hour({"repair":"alone"})
	check(about(poor,"repair").cause=="no_amount" and poor.s.stations[0].broken and about(poor,"repair").minutes>=55,"without an amount they may spend nothing, and that is the gap: "+str(Intent.review(poor)))
	var silent=hour({})
	check(about(silent,"repair").cause=="empty" and silent.s.stations[0].broken and about(silent,"repair").minutes>=55 and asked(silent).is_empty() and not silent.s.has("delegation"),"nothing written: nothing is done and nobody says so: "+str(Intent.review(silent)))
	var ask=hour({"repair":"ask","other":"ask"})
	check(about(ask,"repair").cause=="ask" and ask.s.stations[0].broken and asked(ask).size()==1,"ask me first: they ask once and wait: "+str(asked(ask)))
	check(Intent.review(silent)[0].minutes>=Intent.review(silent)[-1].minutes,"the longest trouble stands first")
	check(Intent.review(ask).all(func(row): return row.cause!="empty" or row.line in ["service","buy"]),"the last line answers for everything else")
	# A lead who was named before keeps the job, and the limit when no amount is written.
	var made=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json")).model
	for index in 3: made.s.workers[index].skills=[0,1]
	Delegation.appoint(made,"floor",2,1,300)
	Intent.give(made,{"repair":"alone"},-1,"")
	check(int(made.s.delegation.roles.floor.holder)==2 and int(made.s.delegation.roles.floor.limit)==300,"a named lead stays as they were")
	Intent.give(made,{"repair":"alone"},450,"value")
	check(int(made.s.delegation.roles.floor.holder)==2 and int(made.s.delegation.roles.floor.limit)==450 and made.s.policy=="High value","a written amount is the limit, and the order of work follows the page")
	check(Intent.give(made,{},200000,"")!="" ,"an amount out of range is refused")
	for wrong in [{"told":{"sing":"alone"}},{"told":{"other":"alone"}},{"limit":-2},{"first":"luck"},{"shift":0},{"given":5}]:
		check(not Intent.valid_state(made.s.merged({"intent":made.s.intent.merged(wrong,true)},true)),"a wrong page is refused in a save: "+str(wrong))
	# Trouble that comes back counts only while it is there.
	var twice=hour({})
	var before: int=about(twice,"repair").minutes
	twice.s.stations[0].broken=false
	for minute in 30: twice.tick()
	check(about(twice,"repair").minutes<=before+5,"time without the trouble does not count: %d, then %s" % [before,about(twice,"repair")])

func bad_entries() -> void:
	var page: Dictionary={"purpose":"x".repeat(3000),"result":"","amount":"","first":"","told":{"repair":"ask"}}
	for shift in range(1,260): check(Log.put("run",shift,page)=="","page %d is kept" % shift)
	check(Log.rows().size()==259 and Log.mine("run",1).purpose==page.purpose,"no page makes room for a new one, whatever its length")
	var data: Dictionary=Journal.read()
	data.intents=[data.intents[0],{"run":5}]
	FileAccess.open(Journal.PATH,FileAccess.WRITE).store_string(JSON.stringify(data))
	check(Log.rows().size()==1 and Log.mine("run",1).purpose==page.purpose,"a bad entry costs only itself")
	DirAccess.remove_absolute("user://"+Journal.kept_aside)
	Journal.kept_aside=""

func screen() -> void:
	game.launch_business(0)
	game.model=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json")).model # a shop with machines
	await settle()
	var plan: AcceptDialog=game.get_children().filter(func(child): return child is AcceptDialog and child.get_script()==game.ShiftPlanUi)[0]
	plan.open_plan()
	await settle()
	plan.custom_action.emit("intent")
	await settle()
	check(not plan.visible and link("Purpose")!=null and text().contains("they do nothing") and text().contains("cannot read your two sentences"),"the shift plan opens the page: "+text())
	check(link("Tell_repair").item_count==3 and link("Tell_other").item_count==2 and link("GiveIntent").alignment==HORIZONTAL_ALIGNMENT_LEFT,"each line can be left empty, and nobody is told that the crew can settle everything")
	link("Purpose").grab_focus()
	check(link("Purpose").has_focus(),"the keys reach the page")
	link("Purpose").text="Keep the pump customer for $5"
	choose("Tell_repair","ask")
	link("Amount").text="a lot"
	game.inspector_history.leave(game,game.report_panel)
	await settle()
	var run: String=game.run_started
	check(Log.mine(run,1).purpose=="Keep the pump customer for $5" and Log.mine(run,1).amount=="a lot" and Log.mine(run,1).told=={"repair":"ask"},"what was filled in stays when the page is closed: "+str(Log.rows()))
	Ui.open(game)
	await settle()
	check(link("Amount").text=="a lot" and link("Tell_repair").get_selected_metadata()=="ask","and stands there again")
	link("GiveIntent").pressed.emit()
	await settle()
	check(Intent.data(game.model.s).is_empty() and text().contains("Enter a number") and link("Amount").text=="a lot","an amount that is no number is refused, and stays as typed: "+text())
	link("Amount").text="250"
	link("GiveIntent").pressed.emit()
	await settle()
	check(Intent.data(game.model.s).limit==250 and text().contains("The crew has this page.") and link("GiveIntent")!=null,"the crew has it: "+text())
	check(not JSON.stringify(game.model.s).contains("pump customer"),"no sentence goes into the save")
	game.model.fail_station(0)
	for minute in 40: game.model.tick()
	Ui.show(game)
	await settle()
	for part in ["Keep the pump customer for $5","You wrote no result","Repair a machine that breaks. You wrote “Ask me first”. They told you and waited.","nothing was written. They kept the queue rule"]:
		check(text().contains(part),"the page says: "+part+" in "+text())
	check(link("Purpose")==null,"and cannot be changed while the crew works with it")
	game.show_report()
	await settle()
	check(game.report_links.get_children().any(func(b): return b is Button and b.text=="What came of my intent"),"the shift report leads to it")
	L.select_locale("es")
	Ui.show(game)
	await settle()
	check(text().contains("Reparar una máquina que se avería. Escribiste «Preguntarme antes»") and not text().contains("GAP") and not text().contains("is broken"),"in Spanish too: "+text())
	for event in game.model.s.event_history.filter(func(event): return str(event.text).begins_with("The crew asks")): check(L.dynamic(str(event.text)).begins_with("El equipo te pregunta antes") and not L.dynamic(str(event.text)).contains(" is "),"and in the log: "+L.dynamic(str(event.text)))
	L.select_locale("en")

## The form in the smallest window, with the largest text, in Spanish: every control is whole once it is scrolled to.
func small() -> void:
	game.launch_business(0)
	L.select_locale("es")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	game.layout_floor_toolbar()
	var plan: AcceptDialog=game.get_children().filter(func(child): return child is AcceptDialog and child.get_script()==game.ShiftPlanUi)[0]
	plan.open_plan()
	await settle()
	check(plan.size.x<=root.get_visible_rect().size.x,"the shift plan with its new button fits the window: %s in %s" % [plan.size,root.get_visible_rect().size])
	plan.hide()
	Ui.open(game)
	await settle()
	check(link("GiveIntent")!=null,"the form is there")
	for control in game.report_links.get_children():
		game.report_scroll.ensure_control_visible(control)
		await process_frame
		var room: Rect2=game.report_scroll.get_global_rect()
		check(room.grow(1).encloses(control.get_global_rect()),"%s is reached and whole at 800x600: %s in %s" % [control.name,control.get_global_rect(),room])
	L.select_locale("en")
