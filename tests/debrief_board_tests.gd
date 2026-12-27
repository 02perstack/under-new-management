extends "res://tests/test_case.gd"
## #321: one debrief board with the learner's prediction, the outcome and the unchanged Ghost in three columns for
## delivery, cash, quality and travel, small charts, a floor link per difference, and a full-screen toggle. Its values
## equal the shift report's figures.

const L=preload("res://game/ui/localization.gd")

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func button_named(node: Node, text: String) -> Button:
	for button in node.find_children("*","Button",true,false):
		if button.text==text and button.is_visible_in_tree(): return button
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	var kept=game.ghost
	game.ghost=null
	game.show_report()
	await settle()
	game.ghost=kept
	check(button_named(game.report_panel,"Debrief board")==null,"no board link without a Ghost baseline")
	game.report_panel.hide()
	game.fork_baseline()
	for minute in 40:
		game.model.tick()
		game.ghost.tick()
	game.model.s.cash+=500
	game.model.s.completed+=2
	game.model.s.late+=1
	game.model.log_event("Order 01 delivered late.")
	game.model.s.workshop_guide={"notes":{"prediction":"We will ship two on time."}}
	game.refresh()
	game.show_report()
	await settle()
	game.report_links.get_node("MoreTools").pressed.emit()
	await settle()
	var link: Button=button_named(game.report_panel,"Debrief board")
	check(link!=null,"the report links to the debrief board when a Ghost exists")
	if link==null:
		quit(1)
		return
	var totals: Array=game.session_panels.report_totals.get_children().map(func(tile): return [tile.get_child(0).get_child(0).text,tile.get_child(0).get_child(1).text])
	link.pressed.emit()
	await settle()
	var board=game.debrief_board
	check(board.visible and not game.report_panel.visible,"the board opens in place of the report")
	var rows: Array=board.data.rows
	check(rows.map(func(row): return row.id)==["delivery","cash","quality","travel"],"the board covers delivery, cash, quality and travel")
	check(board.find_child("Board",true,false).get_child_count()==4*(rows.size()+1),"three columns plus the label column for every row")
	var text: String=" ".join(board.find_children("*","Label",true,false).map(func(label): return label.text))
	check(text.contains("We will ship two on time."),"the learner's recorded prediction is on the board")
	var delivery: Dictionary=rows[0]
	var report_ontime: String=totals[0][0]
	check(delivery.outcome_text=="%s of %d" % [report_ontime,game.model.s.completed] and delivery.outcome==int(report_ontime),"the delivery outcome equals the report's on-time figure (%s vs %s)" % [delivery.outcome_text,report_ontime])
	check(totals[3][0]==str(game.model.s.completed) and totals[4][0]==L.signed_money(int(rows[1].outcome-rows[1].ghost)),"the cash difference equals the report's Cash vs Ghost (%s)" % [totals])
	check(rows[3].outcome==game.model.s.travel and rows[3].ghost==game.ghost.s.travel,"travel is each branch's own tiles walked")
	check(board.find_child("Chart_cash",true,false)!=null and board.find_child("Chart_cash",true,false).values==[rows[1].outcome,rows[1].ghost],"each row carries a small chart of the same values")
	check(rows[1].differs and board.find_child("Moment_cash",true,false)!=null,"a difference carries a floor link")
	var moment_button: Button=board.find_child("Moment_delivery",true,false)
	check(moment_button!=null and not moment_button.disabled,"the delivery difference links to a recorded event")
	check(not rows[0].moment.is_empty() and str(rows[0].moment.text).contains("late"),"the linked moment is the late delivery: %s" % [rows[0].moment])
	check(board.find_child("ExportPage",true,false)!=null,"the board offers the one-page debrief")
	var level=load("res://game/sim/simulation.gd").new()
	level.s=game.ghost.s.duplicate(true)
	level.s.minute=game.model.s.minute-1
	var page: String=board.page(game.model,game.ghost,"We will ship <two>.")
	check(board.page(game.model,level,"").contains("No Ghost covering the same period"),"a Ghost at another minute is not compared")
	var points: Array=load("res://game/sim/flow_metrics.gd").wip_series(game.model,int(game.model.s.minute))
	check(points.size()==40 and page.contains("40 minutes recorded"),"the page charts the 40 recorded minutes (%d)" % points.size())
	check(page.contains("<svg") and page.contains("Order timeline") and page.contains(rows[1].ghost_text) and page.contains("&lt;two&gt;"),"the page holds the chart, the timeline, the Ghost comparison and the escaped prediction")
	check(board.page(game.model,null,"").contains("No Ghost covering the same period"),"without a Ghost the page says so")
	L.select_locale("es")
	page=board.page(game.model,game.ghost,"We will ship <two>.")
	check(page.contains('lang="es"') and page.contains("Cronología de los pedidos") and page.contains("40 minutos registrados") and page.contains("Ghost (sin cambios)"),"#1004: the printed debrief is in Spanish")
	for english in ["Shift debrief","Order timeline","Comparison with Ghost","minutes recorded","Your shift","Released","still open","not released","Delivery on time","(simulated)"," of ","Measure"]:
		check(not page.contains(english),"#1004: no English on the printed debrief: "+english)
	L.select_locale("en")
	# ACC-3744: the board fits the window at each size, with its buttons in view and the floor's own panels out of the way.
	var before: Vector2i=root.size
	for window in [Vector2i(1440,900),Vector2i(960,600),Vector2i(800,600)]:
		for locale in ["en","es"]:
			root.size=window
			L.select_locale(locale)
			board.open()
			await settle()
			await settle()
			var view: Rect2=game.get_viewport_rect()
			check(view.encloses(board.get_global_rect()),"the board fits %s %s: %s in %s" % [window,locale,board.get_global_rect(),view])
			for button in ["FullScreen","BoardBack","ExportPage"]:
				check(board.get_global_rect().encloses(board.find_child(button,true,false).get_global_rect()),"%s stays on the board at %s %s" % [button,window,locale])
			check(board.position.y>=game.hud.strip_under and (game.alert_inbox.stack==null or not game.alert_inbox.stack.visible),"the board clears the top strip and the alerts at %s %s" % [window,locale])
	root.size=before
	L.select_locale("en")
	board.open()
	await settle()
	moment_button=board.find_child("Moment_delivery",true,false)
	var normal: Vector2=board.size
	board.full_button.pressed.emit()
	await settle()
	check(board.fullscreen and board.size.x>normal.x and board.position==Vector2.ZERO,"the board shows full screen for a room (%s -> %s at %s, ui %s)" % [normal,board.size,board.position,game.ui.size])
	board.full_button.pressed.emit()
	if moment_button!=null:
		board.find_child("Moment_delivery",true,false).pressed.emit()
		await settle()
		check(not board.visible,"following a link returns to the floor")
	# #66 and #77 screens, fed with this game's own comparison export.
	game.launch_business(1)
	await settle()
	game.fork_baseline()
	for minute in 30:
		game.model.tick()
		game.ghost.tick()
	var dialogs=game.report_dialogs
	for file in dialogs.team_results().map(func(row): return row.file): DirAccess.remove_absolute(dialogs.TEAM_DIR+"/"+file)
	game.show_report()
	await settle()
	check(button_named(game.report_panel,"Save team result file")!=null,"the shift report saves the team result file")
	var export: String=load("res://game/sim/cohort_view.gd").team_export(game.model,game.ghost)
	var added: String=dialogs.add_team_result("Alpha",export)
	check(added=="","a real comparison export is a team result (%s)" % added)
	check(dialogs.add_team_result("Beta",export).contains("already"),"the same attempt is refused")
	dialogs.show_team_results()
	await settle()
	check(game.report_text.text.contains("Alpha") and game.report_text.text.contains("cash "+L.money(int(game.model.s.cash))),"the class view shows the team's own cash: "+game.report_text.text)
	button_named(game.report_panel,"Rank by on-time orders").pressed.emit()
	await settle()
	check(game.report_text.text.contains("1. Alpha"),"the ranking switch ranks")
	button_named(game.report_panel,"Remove Alpha").pressed.emit()
	await settle()
	check(dialogs.team_results().is_empty(),"a team can be removed")
	dialogs.show_learner_record()
	await settle()
	button_named(game.report_panel,"Completion record").pressed.emit()
	await settle()
	check(game.report_text.text.contains("Completion record") and button_named(game.report_panel,"Save printable page")!=null,"the learner record opens the printable completion record")
	if failures.is_empty(): print("PASS: the debrief board shows prediction, outcome and Ghost with charts and floor links, matching the report.")
	else:
		for f in failures: printerr("FAIL: "+f)
	quit(1 if not failures.is_empty() else 0)
