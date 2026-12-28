extends "res://tests/test_case.gd"
## ACC-1140 to ACC-1144: guided-shift gating (#57), report headline (#58), concept labels (#64),
## report arithmetic (#70) and the floor summary (#71).

const Explain=preload("res://game/ui/explain.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame

	# ACC-1140: the guided shift starts with Run, Select and Build, states its goal and blocks shift replacement.
	game.shell.start_guide()
	await process_frame
	var hud=game.hud
	var tools: Array=hud.rail.filter(func(button): return button.visible).map(func(button): return button.get_meta("tool"))
	assert(tools==["Select"],str(tools))
	assert(game.play_button.visible and game.mode_button.visible)
	var business: Button=game.optional_toolbar[0]
	for control in [game.crew_toggle,game.orders_toggle,business,hud.overlay_box,hud.crew_box,hud.happening_button]+game.replacing_actions:
		assert(not control.visible,str(control))
	assert(game.replacing_actions.size()==3)
	var menu: PopupMenu=game.game_menu.get_popup()
	assert(menu.is_item_disabled(menu.get_item_index(2)))
	var guided=game.model
	game.handle_game_menu(4)
	assert(game.model==guided,"Friday Rush cannot replace the guided shift")
	assert(game.shell.guide_goal.text.contains("8 orders on time"),game.shell.guide_goal.text)
	game.shell.guide_step=4
	hud.gate_guide()
	assert(not business.visible and not game.crew_toggle.visible)
	# G-023, G-026: the crew and the orders come back when the lesson is done; the comparison tools after the shift.
	game.shell.guide_step=5
	hud.gate_guide()
	assert(game.crew_toggle.visible and game.orders_toggle.visible and hud.crew_box.visible and not business.visible and not hud.overlay_box.visible and not hud.happening_button.visible)
	assert(hud.rail.filter(func(button): return button.visible).map(func(button): return button.get_meta("tool"))==["Select","Machines"])
	game.shell.stop_guide()
	await process_frame
	assert(game.crew_toggle.visible and game.orders_toggle.visible and business.visible)
	assert(hud.rail.all(func(button): return button.visible) and not menu.is_item_disabled(menu.get_item_index(2)))
	assert(game.replacing_actions.all(func(button): return button.visible))

	# ACC-1140: only the first launch opens the landing screen.
	game.shell.settings.set_value("player","seen_landing",false)
	game.shell.open_start()
	assert(game.shell.screen==game.shell.LANDING)
	# ACC-5893: a new player starts on the realistic floor; a later launch leaves the floor as it was.
	assert(game.floor_camera.RealArt.available() and game.floor_camera.floor_look()==2)
	game.floor_camera.set_floor_look(1)
	game.shell.open_start()
	assert(game.shell.screen==game.shell.TITLE and game.floor_camera.floor_look()==1)
	game.shell.visible=false

	# ACC-1141: eight due orders, two on time, three delivered late, three open past due.
	game.reset_shift(false)
	var model=game.model
	model.s.minute=300
	model.s.completed=5
	model.s.late=3
	for index in model.s.jobs.size():
		var job: Dictionary=model.s.jobs[index]
		job.due=100 if index<8 else 900
		job.status="Delivered" if index<5 else "Waiting"
		job.finished=(90 if index<2 else 200) if index<5 else -1
		job.wait=index
	assert(Insights.totals(model)=={"on_time":2,"late":3,"overdue":3,"due":8},str(Insights.totals(model)))
	assert(Insights.headline(model).begins_with("2 of 8 orders on time"))
	assert(Insights.comparison(model,null).contains("nothing to compare"))
	var ghost=model.copy_model()
	ghost.s.late=1
	assert(Insights.comparison(model,ghost).contains("Ghost  "+Insights.bar(4,8)+"  4 on time"),Insights.comparison(model,ghost))
	ghost.s.minute=299
	assert(Insights.comparison(model,ghost).contains("not compared"))
	assert(game.report_text.get_theme_font("font").has_char("|".unicode_at(0)))
	assert(Insights.suggestion(model).contains("Biggest delay") and Insights.suggestion(model).contains("7m"),Insights.suggestion(model))
	for job in model.s.jobs: job.due=900
	model.s.late=0
	for job in model.s.jobs: job.finished=mini(job.finished,90)
	assert(Insights.suggestion(model).contains("No order is late"))
	assert(L.duration(125)=="2h 5m" and L.duration(45)=="45m")

	# ACC-1141 and ACC-1142: the report opens with the headline, keeps details below and links the arithmetic.
	game.reset_shift(false)
	game.fork_baseline()
	for minute in range(120):
		game.model.tick()
		game.ghost.tick()
	game.show_report()
	var text: String=game.report_text.text
	assert(text.begins_with(Insights.headline(game.model)),text)
	assert(text.find("DETAILS")>0 and text.find("FLOW ·")>text.find("DETAILS"))
	var sums: String=Insights.arithmetic(game.model,game.ghost)
	for name in ["On time","Cash","Tiles walked","Throughput","End-of-minute averages","Against Ghost"]:
		assert(sums.contains(name+"\n  "),name)
	assert(sums.count("Units: ")==sums.count("Period: ") and sums.count("From: ")>=6)
	game.report_dialogs.show_arithmetic()
	assert(game.report_text.text==Insights.arithmetic(game.model,game.ghost))

	# ACC-1341: receiving, previous shift, follow-up, rush and campaign figures have arithmetic too.
	game.model.start_business(0,1)
	game.model.s.business.history=[{"shift":1,"sector":0,"on_time":3,"shipped":4,"cash":500.0,"defects":0}]
	game.model.s.plan_adoption={"name":"A","minute":0,"review_at":10,"observed_on_time":1,"observed_cash":10,"expected_on_time":2,"expected_cash":20}
	var more: String=Insights.arithmetic(game.model,null)
	for name in ["Previous shift","Adopted plan follow-up","Customer promise"]: assert(more.contains(name+"\n  "),name)
	game.reset_shift(true)
	assert(Insights.arithmetic(game.model,null).contains("Rush\n  "))
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/two-loads-staffed-receiving.json"))=="")
	assert(Insights.arithmetic(game.model,null).contains("Receiving\n  "))
	game.reset_shift(false)

	# ACC-1143: concept names on controls, on the job ticket and at the end of a scenario.
	assert(ConceptIndex.label("wip")=="Concept: Work-in-progress limit")
	assert(not ConceptIndex.CONTROLS.values().any(func(row): return row[1].contains("Kanban")))
	game.refresh()
	assert(game.cap_button.tooltip_text.ends_with(ConceptIndex.label("wip")))
	game.reset_shift(true)
	assert(ConceptIndex.for_session(game.model).has("First-pass quality and rework"))
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/assurance-release.json"))=="")
	assert(not ConceptIndex.for_session(game.model).is_empty())
	game.hud.sync_goals()
	assert(game.hud.goals_label.text.contains("Practising: "),game.hud.goals_label.text)

	# ACC-1144: two sentences from live state, linking the station behind the queue.
	game.reset_shift(false)
	for job in game.model.s.jobs.slice(0,3):
		job.status="Waiting"
		job.stage=1
	var reading: Dictionary=Insights.happening(game.model)
	assert(reading.text.begins_with("The clock has not started. Most waiting orders need Assembly next: 3 of 3."),reading.text)
	assert(reading.station>=0 and game.model.s.stations[reading.station].kind==1 and reading.job==0)
	game.report_dialogs.show_happening()
	assert(game.selected_station==reading.station and game.report_text.text.begins_with(reading.text))
	# In a small window with large text the answer is on the page, not folded under Details.
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","floor_text",true)
	game.report_dialogs.show_happening()
	for frame in range(6): await process_frame
	# A one-line answer is the page's opening line, so its copy in the text below may hide.
	var answer: String=game.report_text.text.strip_edges()
	var opening: Array=game.session_panels.briefing.get_children().filter(func(part): return part is Label and part.is_visible_in_tree() and part.text==answer)
	assert(game.report_text.is_visible_in_tree() or not opening.is_empty(),"the answer shows at 800x600 with large text")
	game.shell.settings.set_value("accessibility","floor_text",false)
	root.size=Vector2i(1440,900)
	for frame in range(4): await process_frame
	# #71: the summary differs once time has run and once the shift is over.
	game.model.s.minute=5
	assert(Insights.happening(game.model).text.begins_with("Nothing is being worked on."))
	for job in game.model.s.jobs:
		job.status="Assigned"
	assert(Insights.happening(game.model).text.begins_with("Nothing is waiting in a queue. Orders in production: "),Insights.happening(game.model).text)
	for job in game.model.s.jobs:
		job.status="Delivered"
		job.finished=5
	game.model.s.completed=game.model.s.jobs.size()
	game.model.s.late=0
	var won: Dictionary=Insights.happening(game.model)
	assert(won.text.begins_with("The shift is over.") and won.text.contains("Every promise was kept.") and won.job==-1,won.text)
	game.report_dialogs.show_happening()
	var links: Array=game.report_links.get_children().filter(func(node): return node is Button).map(func(node): return node.text)
	assert(links.has("Shift report") and not links.has("Inspect the late order"),str(links))
	game.model.s.jobs[2].finished=int(game.model.s.jobs[2].due)+30
	game.model.s.late=1
	var lost: Dictionary=Insights.happening(game.model)
	assert(lost.text.contains("Look into this late order first: "+L.t(game.model.s.jobs[2].name)) and lost.job==2 and not lost.text.contains("Every promise"),lost.text)
	game.report_dialogs.show_happening()
	links=game.report_links.get_children().filter(func(node): return node is Button).map(func(node): return node.text)
	assert(links.has("Shift report") and links.has("Inspect the late order"),str(links))
	# ACC-2920: a machine, person and order each answer three questions, one step deeper, and Back returns.
	game.report_panel.hide()
	game.reset_shift(false)
	game.selected_station=1
	game.set_floor_drawer("machine",false)
	game.refresh()
	hud=game.hud
	assert(hud.ask_button.visible and hud.ask_button.text=="What is this?")
	hud.ask_button.pressed.emit()
	assert(game.report_text.text.split("\n")[0].contains("A machine does one step"),game.report_text.text)
	for question in ["Why does it matter?","What can I do?"]:
		link(game,question).pressed.emit()
		assert(game.report_text.text.contains("Affected promise" if question.begins_with("Why") else "No "),game.report_text.text)
	link(game,"More detail").pressed.emit()
	assert(game.report_text.text.begins_with("MACHINE"))
	while game.inspector_history.back(game): pass
	assert(not game.report_panel.visible and game.selected_station==1)
	for case in [["person",0,"A person on your crew"],["order",0,"An order is what a customer asks for"]]:
		assert(Explain.answer(game,case[0],case[1],"what").contains(case[2]))
	game.report_panel.hide()
	game.set_floor_drawer("",false)
	game.selected_worker=1
	game.refresh()
	hud.ask_button.pressed.emit()
	link(game,"More detail").pressed.emit()
	while game.inspector_history.back(game): pass
	assert(game.selected_worker==1 and hud.card_kind=="worker" and not game.report_panel.visible)
	game.report_dialogs.inspect_order(0)
	assert(link(game,"What is this?")!=null)

	# ACC-2921: a key figure gives period, unit, source events and the orders it affects.
	game.model.s.minute=300
	game.report_dialogs.show_arithmetic()
	link(game,"Ask about: On time").pressed.emit()
	assert(game.report_text.text.contains("Units: orders") and game.report_text.text.contains("Period: ") and game.report_text.text.contains("#01 "),game.report_text.text)
	link(game,"Why does it matter?").pressed.emit()
	assert(game.report_text.text.contains("A customer judges you"))

	# ACC-2922: early signs come from live state, say whether they are seen or estimated, and vanish after the shift.
	game.reset_shift(false)
	assert(Explain.warnings(game.model).is_empty())
	game.model.s.minute=40
	game.model.s.quality={"first_checks":3,"first_passes":1,"rework_minutes":0}
	game.model.s.workers[0].path=range(16)
	var soon: Dictionary=game.model.s.jobs[0]
	soon.status="Backlog"
	soon.due=100
	for job in game.model.s.jobs.slice(1,4):
		job.status="Waiting"
		job.stage=1
	game.model.s.flow_observation={"shift_start":game.model.shift_start(),"first_minute":1,"last_minute":40,"count":40,"wip_total":0,"queue_total":0,"blocked_total":0,"series":[1,0,30,3]}
	var signs: String="\n".join(Explain.warnings(game.model).map(func(found): return found.text))
	assert(not signs.contains("Repeat rework"),signs)
	game.model.s.jobs[1].reworked=true
	signs="\n".join(Explain.warnings(game.model).map(func(found): return found.text))
	for part in ["grew from 0 to 3 orders","Repeat rework: 2 of 3","Long walk","Estimate · "]:
		assert(signs.contains(part),signs)
	game.report_dialogs.show_happening()
	assert(game.report_text.text.contains("EARLY SIGNS") and link(game,"Look into: Repeat")!=null)
	game.refresh()
	assert(game.hud.happening_button.text.begins_with("What is happening? · "),game.hud.happening_button.text)
	for job in game.model.s.jobs: job.status="Delivered"
	game.model.s.completed=game.model.s.jobs.size()
	assert(game.model.shift_ended() and Explain.warnings(game.model).is_empty())
	print("PASS: shift glance, gating, concepts, arithmetic, floor summary, ACC-2920, ACC-2921 and ACC-2922.")
	quit()

func link(game, prefix: String) -> Button:
	for button in game.report_links.get_children():
		if not button.is_queued_for_deletion() and button.text.begins_with(prefix): return button
	return null
