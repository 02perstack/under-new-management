extends "res://tests/test_case.gd"
## #1706: ten numbers of a small factory can be changed, each moves the factory, before and after stand side by side, a machine shows
## its steps, and everything that comes from a changed rule says so.

const Rule=preload("res://game/sim/change_rule.gd")
const Page=preload("res://game/ui/change_rule_ui.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const L=preload("res://game/ui/localization.gd")

var game

func run() -> void:
	rules()
	marks()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for locale in ["en","es"]:
		L.select_locale(locale)
		await screens()
	L.select_locale("en")
	await played()
	if failures.is_empty(): print("PASS: change one rule, %d checks: ten rules move the factory, before and after, inside a machine, changed results are marked (ACC-6080)" % checks)
	game.queue_free()
	await process_frame
	quit(1 if not failures.is_empty() else 0)

func rules() -> void:
	check(Rule.RULES.size()==10,"ten rules are open")
	var usual: Dictionary=Rule.run()
	check(usual==Rule.run(),"the same factory always gives the same shift")
	check(usual.on_time>0 and usual.on_time<usual.orders,"the usual factory can get better and worse")
	for id in Rule.RULES:
		var rule: Dictionary=Rule.RULES[id]
		check(rule.usual in rule.values and Rule.run(id,rule.usual)==usual,id+": its usual number is the factory as it comes")
		var results: Array=[]
		for value in rule.values:
			var parsed: Dictionary=Rule.Scenario.parse(JSON.stringify(Rule.factory(id,value)))
			check(not parsed.has("error"),"%s %d passes the checks of every case: %s" % [id,value,parsed.get("error","")])
			var result: Dictionary=Rule.run(id,value)
			check(result.machines.all(func(row): return row.work+row.fetch+row.stopped+row.people+row.empty==Rule.MINUTES),"%s %d: every minute of a machine is told once" % [id,value])
			if result!=usual: results.append(result)
		check(not results.is_empty(),id+": changing it changes the factory")
	check(Rule.run("stop",80).machines[1].stopped==80,"a stopped bench is told as stopped")
	check(Rule.run("people",2).machines[0].people>0,"with two people an order waits for somebody")

func marks() -> void:
	check(Page.mark("cutting",30).contains("CHANGED RULE. Minutes to cut one order: 30 instead of 8.") and not Page.mark("cutting",8).contains("CHANGED"),"only a changed rule carries the mark")
	var model=Rule.Scenario.parse(JSON.stringify(Rule.factory("cutting",30))).model
	check(model.validate_state() and Page.note(model).is_empty(),"a shift without the record has no mark")
	model.set_record(Rule.KEY,{"id":"cutting","value":30})
	check(model.validate_state(),"the mark is a valid part of a save")
	for bad in [{"id":"cutting","value":31},{"id":"wages","value":8},{"id":"cutting"},{"id":4,"value":8},[],{"id":"cutting","value":"30"}]:
		model.s[Rule.KEY]=bad
		check(not model.validate_state(),"a damaged mark is refused: "+str(bad))

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node is OptionButton and not node.is_queued_for_deletion())

func press(text: String) -> void:
	for node in links():
		if node.text.begins_with(L.t(text)):
			node.pressed.emit()
			return
	check(false,"no button %s in %s" % [text,links().map(func(node): return node.text)])

func chart():
	return game.session_panels.briefing.get_children().filter(func(node): return node.name.begins_with("PageChart") and not node.is_queued_for_deletion())[0]

func screens() -> void:
	game.shell.open_door("Create")
	await process_frame
	game.shell.menu_box.get_children().filter(func(node): return node is Button and node.text.begins_with(L.t("Change one rule")))[0].pressed.emit()
	await process_frame
	check(game.report_back.text=="Back to Create" and L.t(game.report_back.text)==("Volver a Crear" if L.spanish() else "Back to Create"),"Back names the door, and the screen translates it: "+game.report_back.text)
	check(links().size()==10 and links()[0].text==L.t("Orders on the floor at the same time")+"\n"+L.f("It is %d now.",[4]),"the page lists the ten rules with their numbers")
	press("Minutes to assemble one order")
	await process_frame
	check(game.report_text.text.contains(L.t("No rule is changed. This is the factory as it comes.")),"it opens unchanged")
	var pick: OptionButton=game.session_panels.briefing.find_child("RuleValue",true,false)
	var at: int=range(pick.item_count).filter(func(index): return pick.get_item_metadata(index)==60)[0]
	pick.select(at)
	pick.item_selected.emit(at)
	await process_frame
	await process_frame
	check(game.session_panels.briefing.get_children().filter(func(node): return node is Label and not node.is_queued_for_deletion())[0].text.begins_with(Page.mark("assembly",60)),"the mark stands above the figures")
	check(game.report_text.text.begins_with(L.f("CHANGED RULE. %s: %d instead of %d. Do not compare this result with a shift under the usual rules, your own or anybody else's.",[L.t("Minutes to assemble one order"),60,14])),"a new number is run at once and marked: "+game.report_text.text)
	var before: Dictionary=Rule.run()
	var after: Dictionary=Rule.run("assembly",60)
	check(chart().data.rows[0].values==[before.on_time,after.on_time] and chart().data.rows.size()==5 and after.on_time<before.on_time,"before and after stand side by side")
	check(root.gui_get_focus_owner()!=null and str(root.gui_get_focus_owner().name).begins_with("RuleValue"),"the keyboard stays on the number")
	game.report_links.get_children().filter(func(node): return node is Button and node.text==L.f("Look inside: %s",[L.t("Assembly bench")]))[0].pressed.emit()
	await process_frame
	check(game.report_text.text.contains(L.f("5. The machine works on it for %d minutes, one after the other.",[60])) and chart().data.rows[0].values==[before.machines[1].work,after.machines[1].work],"the open machine names its own numbers")
	check(game.report_text.text.begins_with(Page.mark("assembly",60)),"the inside of a machine carries the mark too")
	game.inspector_history.back(game)
	await process_frame
	check(game.report_text.text.contains("60") and chart().data.rows.size()==5,"Back returns to the rule with its number")
	press("Choose another rule")
	await process_frame
	check(links().size()==10,"and from there to the list")

func played() -> void:
	Page.show_rule(game,"sheets",4)
	press("Play this factory yourself")
	await process_frame
	check(game.model.s.get(Rule.KEY)=={"id":"sheets","value":4} and not game.report_panel.visible,"the changed factory opens on the floor")
	check(game.mission.text.contains("CHANGED RULE") and str(game.model.s.workplace.name)=="The example factory, one rule changed","the floor and the name of the shift carry the mark")
	check(game.save_game(1,"Changed"),game.save_problem)
	game.launch_business(1)
	game.load_game(1)
	check(game.model.s.has(Rule.KEY) and game.model.validate_state(),"the mark is kept in a save")
	check(game.shell.save_description(game.read_slot(1)).contains("one rule changed"),"the list of saves says it")
	var key: String=Insights.attempt_key(game.model)
	while not game.session_ended():
		game.model.tick()
		game.ghost.tick()
	game.show_report()
	check(game.report_text.text.contains("CHANGED RULE. Metal sheets on the shelf in the morning: 4 instead of 12.") and game.report_text.text.contains("This shift is not kept in the learner record."),"the report carries the mark: "+game.report_text.text.left(300))
	check(game.model.on_time()==Rule.run("sheets",4).on_time,"the played shift gives the result that the page showed")
	var record=Record.new()
	record.load_record()
	check(record.data.attempts.is_empty(),"a changed shift proves nothing, so it is not in the learner record")
	Page.play(game,"sheets",12)
	check(not game.model.s.has(Rule.KEY) and not game.mission.text.contains("CHANGED RULE") and Insights.attempt_key(game.model)!=key,"the usual number is the usual factory, and the two are never compared")
	while not game.session_ended():
		game.model.tick()
		game.ghost.tick()
	game.show_report()
	record.load_record()
	check(record.data.attempts.size()==1,"a shift under the usual rules is kept as ever")
