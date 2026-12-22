extends "res://tests/test_case.gd"
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	game.shell.close_menu()
	game.launch_business(1)
	var panels=game.session_panels
	var expected={"CREW CLIPBOARD": "70405b", "LEADERSHIP": "70405b", "TRAINING OPTIONS": "0f2c36", "CREW ADVICE": "70405b", "CULTURE": "70405b", "DELEGATION": "70405b", "ORGANISATION CHART": "70405b", "PEOPLE DESK": "70405b", "ROSTER BOARD": "70405b", "SHIFT HUDDLE": "70405b", "SKILLS MATRIX": "70405b", "ALERT BOARD": "833922", "ALERT INBOX": "833922", "SAFETY CLIPBOARD": "833922", "HAZARDS AND EGRESS": "833922", "POWER OUTAGE AND SAFE RESTART": "833922", "RISK REGISTER": "833922", "SAFETY AND QUALITY DESK": "833922", "SAFETY REPORTS": "833922", "CASH OUTLOOK": "245540", "PURCHASING": "245540", "ACTIVITY COSTING": "245540", "BOARD PACK": "245540", "BUDGET AGAINST ACTUAL": "245540", "CAPITAL PLAN": "245540", "CASH FORECAST": "245540", "ENVIRONMENT AGAINST COST": "245540", "FINANCE DESK": "245540", "INVESTMENT APPRAISAL": "245540", "LOANS AND COVENANTS": "245540", "QUOTE VS ACTUAL": "245540", "QUOTES AND BIDS": "245540", "STANDARD COST VARIANCES": "245540", "STATEMENTS": "245540", "TRACE A FIGURE": "245540", "ASSUMPTIONS": "534077", "CALIBRATION FIT": "534077", "FLOOR DIAGNOSIS": "534077", "GHOST EVIDENCE": "534077", "GHOST TRIAL REPORT": "534077", "INVESTIGATION": "534077", "PROMISE COMPARISON": "534077", "REPLAY": "534077", "ROOT-CAUSE EVIDENCE": "534077", "ACTION REVIEW": "534077", "AUDIT TRAIL": "534077", "BALANCED REVIEW": "534077", "KAIZEN EVENT": "534077", "PERFORMANCE TREND": "534077", "PROBLEMS TO SOLVE": "534077", "TWO STRATEGIES": "534077", "COMPONENT TRAVELER": "274c68", "ORDER TRAVELER": "274c68", "DOCK TERMINAL": "274c68", "MATERIAL ROUTES": "274c68", "ORDER TIMELINE": "274c68", "OUTBOUND DESK": "274c68", "SHIPPING TERMINAL": "274c68", "STOCK TERMINAL": "274c68", "ORDER AMPLIFICATION": "274c68", "SITES AND STOCK": "274c68", "TRAFFIC STUDY": "274c68", "BATCH PLANS": "58402d", "LOT INSPECTION": "58402d", "MACHINE BOARD": "58402d", "MAINTENANCE BOARD": "58402d", "PRODUCTION ROUTING": "58402d", "WORK CLIPBOARD": "58402d", "WORK QUEUE": "58402d", "WORKPLACE ORGANISATION": "58402d", "HANDLING AND EQUIPMENT": "58402d", "MAINTENANCE WORK ORDERS": "58402d", "MONTHLY CAPACITY": "58402d", "QUALITY GATES": "58402d", "RELOCATE": "58402d", "SITES": "58402d", "CAMPAIGN PROGRESS": "304b79", "CASE FILE": "304b79", "CASE FILES": "304b79", "CERTIFICATE": "304b79", "COHORT VIEW": "304b79", "COMPLETION RECORD": "304b79", "CURRICULUM TRACKS": "304b79", "HOW THE NUMBERS WORK": "304b79", "LEARNER RECORD": "304b79", "METHOD MODULES": "304b79", "RUN SCORING": "304b79", "TEACHING NOTES": "304b79", "TEAM RESULTS": "304b79", "FLOOR WALK": "304b79", "GEMBA WALK": "304b79", "SITE CASES": "304b79", "SHIFT REPORT": "175653", "SHIFT EVENT LOG": "175653", "WHAT IS HAPPENING": "175653", "BUSINESS CONTINUITY": "175653", "DAILY MANAGEMENT": "175653", "OVERNIGHT HANDOVER": "175653", "SHIFT HANDOVER": "175653"}
	for key in expected:
		panels.set_report_style(key)
		var style=panels.report_header.get_theme_stylebox("normal")
		check(style.bg_color==Color(expected[key]),key)
		check(panels.report_header.get_node("DepartmentIcon").texture!=null,key)
	game.hud_panels.talk_to_worker(1)
	check(panels.briefing.visible,"conversation")
	var live=game.model.s.duplicate(true)
	game.hud_panels.open_training_comparison(1)
	check(panels.briefing.get_child(0).text.contains("Preview only"),"preview is labelled before selection")
	check(panels.briefing.get_child(1).get_child_count()==16,"comparison cells")
	var preview=panels.briefing.get_child(1).get_child(8)
	preview.pressed.emit()
	check(preview.button_pressed,"supervised route selected")
	check(game.model.s==live,"training previews leave the live crew and cash alone")
	check(not panels.briefing.get_child(2).text.contains("Training started"),"preview cannot claim a live start")
	check(panels.finance_level(4,3,0,0)==0,"starter ledger")
	check(panels.finance_level(4,3,1,0)==1,"budget overview")
	check(panels.finance_level(4,3,1,1,true)==2,"costed production with office")
	game.show_report()
	check(not panels.briefing.visible,"no stale training or employee messages")
	check(panels.comparison.has_node("DispatchSummary"),"report separates shipped and overdue orders")
	await titles_once(game)
	await leads(game)
	if failures.is_empty(): print("PASS: ",expected.size()," report heading styles and symbols, worker, training and overview transitions")
	else:
		for f in failures: printerr("FAIL: "+f)
	game.queue_free()
	for i in 4: await process_frame
	quit(0 if failures.is_empty() else 1)

## #62 (ACC-3694): the header names the page, the note carries the opening line without that name, and the text below
## starts at the next line although the stored text keeps every line.
func titles_once(game) -> void:
	var panels=game.session_panels
	var open_page=func(title: String, text: String) -> void:
		game.report_dialogs.clear_report_links()
		panels.set_report_style(title)
		game.report_dialogs.report_link("Back",func(): pass)
		game.report_text.text=text
		panels.open_report()
	open_page.call("PEOPLE DESK","PEOPLE DESK · shift 2\n\nFirst fact\nSecond fact")
	for i in 4: await process_frame
	check(panels.briefing.visible and panels.briefing.get_child(0).text=="shift 2","the note leaves the title to the header")
	check(game.report_text.lines_skipped==2 and game.report_text.text.begins_with("PEOPLE DESK · shift 2"),"the text is drawn from its next fact and still holds every line: %d" % game.report_text.lines_skipped)
	open_page.call("SUCCESSION PLAN","SUCCESSION PLAN\nFirst fact\nSecond fact")
	for i in 4: await process_frame
	check(not panels.briefing.visible and game.report_text.lines_skipped==1,"a line that is only the title is not printed under the header")
	var long: String="A long opening line about the whole site. ".repeat(5).strip_edges()
	open_page.call("SITES",long+"\nFirst fact")
	for i in 4: await process_frame
	check(game.report_text.lines_skipped>1 and game.report_text.get_line_count()==game.report_text.lines_skipped+1,"an opening line that wraps is skipped whole, and no more: %d of %d" % [game.report_text.lines_skipped,game.report_text.get_line_count()])
	open_page.call("SITES","x".repeat(241)+"\nFirst fact")
	for i in 4: await process_frame
	check(game.report_text.lines_skipped==0,"a line cut short in the note stays whole in the text")
	open_page.call("SITES","SITES · one\nFirst fact")
	game.report_text.text="Refused: no money\nWhy"
	for i in 4: await process_frame
	check(game.report_text.lines_skipped==0,"new text on the same page is never hidden")
	game.hud_panels.open_campaign_progress()
	for i in 4: await process_frame
	check(game.report_text.lines_skipped>=1 and panels.briefing.visible,"campaign progress shows its milestone in the ribbon only")

## ACC-3740 to ACC-3743: a page leads with one thing, is as tall as its content, and a desk keeps one ribbon and paper.
func leads(game) -> void:
	var panels=game.session_panels
	var dialogs=game.report_dialogs
	root.size=Vector2i(1440,900)
	for i in 4: await process_frame
	var open_page=func(text: String, actions: Array) -> void:
		dialogs.clear_report_links()
		panels.set_report_style("SITES")
		for label in actions: dialogs.report_link(label,func(): pass)
		dialogs.report_link("Back to the floor",func(): pass)
		game.report_text.text=text
		panels.open_report()
		for i in 6: await process_frame
	var orange=func() -> Array: return game.report_links.get_children().filter(func(link): return link is Button and link.theme_type_variation=="AccentButton").map(func(link): return link.text)
	await open_page.call("One gate is due\nA fact",["Set up a gate"])
	check(orange.call()==["Set up a gate"],"the one action on a page is its orange button: %s" % [orange.call()])
	check(game.report_links.get_child(1).theme_type_variation=="ChipButton","the way back is quieter than the action")
	var lead: Label=panels.briefing.get_child(0)
	check(lead.text=="One gate is due" and lead.get_theme_font_size("font_size")>=game.report_text.get_theme_font_size("font_size")+6,"the opening line is set larger than the text")
	var short: float=game.report_panel.size.y
	check(game.report_scroll.get_child(0).size.y<=game.report_scroll.size.y+1.0,"a short page shows everything without scrolling")
	check(short<panels.report_room*0.75,"a short page ends after its content: %d of %d" % [short,panels.report_room])
	await open_page.call("One gate is due\nA fact",["First answer","Second answer"])
	check(orange.call().is_empty(),"two choices get no favourite")
	await open_page.call("SITES · nothing yet",["Set up a gate"])
	check(not game.report_text.is_visible_in_tree() and game.report_text.text=="SITES · nothing yet","a one-line page says its line once")
	await open_page.call("Head\n"+"A line of facts\n".repeat(80),["Set up a gate"])
	check(is_equal_approx(game.report_panel.size.y,panels.report_room),"a long page uses its room and scrolls")
	root.size=Vector2i(800,600)
	for locale in ["en","es"]:
		load("res://game/ui/localization.gd").select_locale(locale)
		game.hud_panels.open_campaign_progress()
		for i in 6: await process_frame
		check(game.get_viewport_rect().encloses(game.report_panel.get_global_rect()) and game.report_scroll.get_child(0).size.y>game.report_scroll.size.y,"campaign progress fits an 800x600 window and scrolls (%s)" % locale)
	load("res://game/ui/localization.gd").select_locale("en")
	root.size=Vector2i(1440,900)
	for desk in [[game.finance_surface,["show_cash","show_turnaround","show_risks","show_review","show_strategies"],"ledger"],[game.people_surface,["open_desk","show_audit","show_walk","show_capacity","show_cases"],""]]:
		var looks: Dictionary={}
		for page in desk[1]:
			desk[0].call(page)
			await process_frame
			looks["%s %s" % [panels.report_header.get_theme_stylebox("normal").bg_color.to_html(),panels.surface_kind]]=page
			check(panels.surface_kind==desk[2],"%s keeps the desk's paper: %s" % [page,panels.surface_kind])
		check(looks.size()==1,"one ribbon and paper per desk: %s" % [looks])
