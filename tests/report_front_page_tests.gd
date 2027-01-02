extends "res://tests/test_case.gd"
## Design review 2026-12. ACC-4640 a kept First Shift leads on, ACC-4641 the Rush Order leads to the player's own shop,
## ACC-4642 the report opens with result, true cause and one action, ACC-4643 the late line is true in a campaign,
## ACC-4644 tools fold away, ACC-4645 one counted label per kind of news at the door.
const L=preload("res://game/ui/localization.gd")
const Insights=preload("res://game/ui/report_insights.gd")

var game

func settle(frames: int=6) -> void:
	for frame in frames: await process_frame

func link(text: String) -> Button:
	for node in game.report_links.get_children():
		if node is Button and node.text==L.t(text): return node
	return null

func dialogs() -> Array: return game.shell.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())

func finish(on_time: bool) -> void:
	for plan in [game.model,game.ghost]:
		plan.s.minute=plan.shift_limit()
		plan.s.completed=plan.s.jobs.size()
		plan.s.late=0
		for job in plan.s.jobs:
			job.status="Delivered"
			job.finished=int(job.due)
	var last: Dictionary=game.model.s.jobs.back()
	if not on_time:
		last.finished=int(last.due)+5
		game.model.s.late=1

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await first_shift()
	await rush()
	await empty_campaign()
	await working_shop()
	await no_material()
	await tools()
	await door()
	for text in ["You kept %d of %d promises.","You kept all %d promises.","The Ghost kept %d.","Next: The Rush Order","Next: run your own shop","More (%d)","Show less","Next shift: place the missing machines","Go on to the next shift and place the missing machines in Build.","Late orders lost most time before %s: %s in all, compared with the quickest order.","The record does not say why.","Save a Ghost, shorten the walk to %s, and compare.","%d orders at risk","The floor has no machine for: %s.","An order that arrives late pays %d%% of its price.","Waiting for %s: the floor has no machine for it.","%d of %d missed orders had no material."]:
		check(L.spanish_entry(text)!="","no Spanish for: "+text)
	if failures.is_empty(): print("PASS: report front page, %d checks" % checks)
	else:
		for failure in failures: print("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)

## #62: at 844x390 the words under the key figures are on the first screen, and so is the result; a larger window keeps its order.
func phone_figures(which: String) -> void:
	var panels=game.session_panels
	for lang in ["en","es"]:
		L.select_locale(lang)
		root.size=Vector2i(844,390)
		await settle()
		game.show_report()
		for frame in 6: await process_frame
		var fold: float=game.report_scroll.get_global_rect().end.y
		var words: Array=panels.report_totals.find_children("Caption","Label",true,false)
		check(words.size()>=3 and words.all(func(word): return word.is_visible_in_tree() and word.get_global_rect().end.y<=fold),"%s, %s: the words under the figures are above the fold (%s): %s" % [which,lang,fold,words.map(func(word): return [word.text,word.get_global_rect().end.y])])
		check(panels.comparison.get_node("ShiftVerdict").get_global_rect().end.y<=fold,"%s, %s: and so is the result (%s): %s" % [which,lang,fold,panels.comparison.get_node("ShiftVerdict").get_global_rect().end.y])
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	await settle()
	game.show_report()
	await settle()
	check(panels.comparison.get_parent()==game.report_scroll.get_child(0) and panels.comparison.get_global_rect().end.y<=panels.report_totals.get_global_rect().position.y,which+": a full window keeps the result above the figures")

## ACC-6252 (#1633): on a phone the names stand above the figures, and the verdict is still on the first screen.
func phone_harm(count: int) -> void:
	var panels=game.session_panels
	var model=game.model
	model.s.workers[0].name="Maximiliane Schneider-Gonzalez"
	for who in count: model.HarmCheck.note(model,who%model.s.workers.size(),"exposed" if who<model.s.workers.size() else "worn",0,"Blocked emergency exit")
	for lang in ["en","es"]:
		L.select_locale(lang)
		root.size=Vector2i(844,390)
		await settle()
		game.show_report()
		for frame in 6: await process_frame
		var named: Label=panels.comparison.get_node("ShiftHarm")
		var fold: float=game.report_scroll.get_global_rect().end.y
		check(named.get_global_rect().end.y<=panels.report_totals.get_global_rect().position.y and named.get_line_count()==named.get_visible_line_count(),"%d, %s: the names stand above the figures: %s, %s" % [count,lang,named.get_global_rect(),panels.report_totals.get_global_rect()])
		check(panels.comparison.get_node("ShiftVerdict").get_global_rect().end.y<=fold,"%d, %s: the result is above the fold (%s): %s" % [count,lang,fold,panels.comparison.get_node("ShiftVerdict").get_global_rect().end.y])
		var said: String=named.text+"\n"+panels.comparison.get_node("ShiftHarmMore").text
		for words in [game.report_dialogs.HarmLines.DRAFT,game.report_dialogs.HarmLines.NOT_A_WIN]: check(said.contains(L.t(words)),"both notes stay")
		check(model.HarmCheck.paid(model).slice(0,6).all(func(row): return said.contains(game.report_dialogs.HarmLines.line(row))),"and every name of a full window: "+said)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	model.s.erase("harm")
	model.s.workers[0].name="Mara"
	await settle()
	game.show_report()
	await settle()

func first_shift() -> void:
	game.shell.start_guide()
	game.fork_baseline()
	await settle()
	check(game.report_dialogs.onward().is_empty(),"a running shift has no next step")
	finish(false)
	game.show_report()
	await settle()
	var panels=game.session_panels
	check(link("Next: The Rush Order")!=null and link("Next: The Rush Order").visible and not panels.primary_action.visible,"a missed promise offers the next shift but does not push it")
	check(game.report_replay.visible and game.report_replay.theme_type_variation=="AccentButton","and Replay stays the main action")
	var total: int=game.model.s.jobs.size()
	check(panels.comparison.get_node("ShiftVerdict").text=="You kept %d of %d promises. The Ghost kept %d." % [total-1,total,total],"the result is one sentence: "+panels.comparison.get_node("ShiftVerdict").text)
	check(not panels.comparison.has_node("ShiftCause"),"no cause is invented for an order that has been delivered")
	var again: String="Play it again with a different question"
	check(link(again)!=null and not link(again).visible and not game.find_child("TryDifferentDecision",true,false).visible,"a missed promise offers one way to play again, not three")
	check(not game.hud.shift_complete_message().contains("orange button"),"the status line does not promise a next step")
	await phone_figures("a missed promise")
	finish(true)
	game.show_report()
	await settle()
	await phone_figures("every promise kept")
	for count in [1,2,8]: await phone_harm(count)
	check(panels.primary_action.visible and panels.primary_action.text=="Next: The Rush Order","every promise kept: the main action leads on, not "+panels.primary_action.text)
	check(game.report_replay.visible and game.report_replay.theme_type_variation!="AccentButton","Replay is still there, quieter")
	check(link(again).visible,"every promise kept: another question is the replay worth having")
	check(Insights.same_run(game.model,game.ghost) and not panels.comparison.get_node("ShiftVerdict").text.contains("Ghost") and panels.report_totals.find_children("*","Label",true,false).all(func(node): return not node.text.contains("Ghost")),"a copy that ran the same shift is not set against it")
	check(panels.comparison.get_child(0).name=="ShiftVerdict" and panels.comparison.get_child(0).text.begins_with("You kept all %d promises." % total),"the result is the first line")
	check(game.hud.shift_complete_message().contains("orange button"),"the status line points at the next step")
	check(game.hud.shift_complete_message().contains("already selected") and root.gui_get_focus_owner()==panels.primary_action,"ACC-6062: nobody needs the colour to find that button: it is selected")
	game.shell.guide_step=5
	game.report_panel.hide()
	game.shell.update_guide()
	check(game.shell.guide_text.text.contains("You kept %d promises" % total) and game.foreman.speech().contains("next step"),"the guide answers its own question: "+game.shell.guide_text.text)
	game.show_report()
	panels.primary_action.pressed.emit()
	check(dialogs().size()==1 and dialogs()[0].dialog_text.contains("11:10") and game.model.s.jobs.size()==total,"it says what the next shift asks and changes nothing yet")
	dialogs()[0].confirmed.emit()
	await settle()
	check(game.report_dialogs.is_rush_workshop() and not game.report_panel.visible and not game.shell.is_open(),"agreeing opens The Rush Order on the floor")

func rush() -> void:
	game.model.s.minute=game.model.shift_limit()
	game.ghost.s.minute=game.ghost.shift_limit()
	game.show_report()
	await settle()
	check(game.session_ended() and not game.session_panels.primary_action.visible and link("Next: run your own shop")!=null,"a missed rush order keeps Replay first")
	game.model.s.jobs[0].status="Delivered"
	game.model.s.jobs[0].finished=int(game.model.s.jobs[0].due)
	game.show_report()
	await settle()
	check(game.session_panels.primary_action.text=="Next: run your own shop","a rush order kept leads to the player's own shop")
	game.session_panels.primary_action.pressed.emit()
	await settle()
	check(game.shell.screen=="campaign" and game.shell.campaign_selection==1,"on the page where the working shop is chosen")

func empty_campaign() -> void:
	game.shell.launch(0,false)
	await settle()
	var model=game.model
	for plan in [model,game.ghost]:
		for minute in plan.shift_limit(): plan.tick()
	check(model.shift_ended() and model.s.stations.is_empty(),"the empty site ran a shift")
	game.show_report()
	await settle()
	var panels=game.session_panels
	var why: String=panels.comparison.get_node("ShiftCause").text
	check(panels.comparison.get_node("ShiftVerdict").text.begins_with("You kept 0 of "),panels.comparison.get_node("ShiftVerdict").text)
	check(game.hud.shift_complete_message().contains("orange button"),"the status line names the same button")
	check(panels.report_totals.find_children("*","Label",true,false).any(func(node): return node.text==L.t("Delivered late")),"the late figure says what it counts")
	check(why.contains("The floor has no machine for: Cutting, Assembly, Inspection.") and why.contains("Go on to the next shift and place the missing machines in Build."),"the cause is the missing machines: "+why)
	check(not game.report_text.text.contains("shorten the walk") and not game.report_text.text.contains("Cutting capacity"),"no advice about a machine that is not there")
	check(not game.report_text.text.contains("charges no late fee") and game.report_text.text.contains("arrives late pays 70% of its price"),"the late line is true for a campaign")
	check(panels.primary_action.text=="Next shift: place the missing machines" and link("Continue to next shift").visible and link("Order what the next shift needs").visible,"building comes first; ordering and Continue stay")
	panels.primary_action.pressed.emit()
	await settle()
	check(game.build_mode and not game.report_panel.visible,"the main action opens Build")
	check(not game.model.shift_ended() and int(game.model.s.business.shift)==2,"and the next shift, because a finished one takes no machines")
	for y in game.model.site_height(): for x in game.model.site_width():
		if game.model.s.stations.is_empty(): game.model.place(0,Vector2i(x,y))
	check(game.model.s.stations.size()==1,"a missing machine can really be placed there")
	game.set_build_mode(false)

## ACC-4647: an untouched working shop, where every machine is there and some late orders have already left.
func working_shop() -> void:
	game.shell.launch(1,false)
	await settle()
	# ACC-4840: a new campaign opens as close as shows the whole shop.
	var ends: Array=[Vector2i(0,0),Vector2i(game.model.site_width()-1,0),Vector2i(0,game.model.site_height()-1),Vector2i(game.model.site_width()-1,game.model.site_height()-1)].map(func(cell): return game.iso(Vector2(cell)))
	check(game.zoom>1.4 and ends.all(func(point): return Rect2(100,95,1240,640).has_point(point)),"the shop opens large and whole: %.2f %s" % [game.zoom,ends])
	var better=game.model.copy_model()
	for plan in [game.model,game.ghost]:
		for minute in plan.shift_limit(): plan.tick()
	game.show_report()
	await settle()
	var why: String=game.session_panels.comparison.get_node("ShiftCause").text
	var waits: Dictionary=Insights.late_waits(game.model)
	check(waits[1]>waits[0] and waits[1]>waits[2],"the late orders' own records put Assembly first: "+str(waits))
	check(why.begins_with("Late orders waited for Assembly while other orders had it: ") and why.contains("still walking there") and why.contains("Try next: Save a Ghost, shorten the walk to Assembly, and compare."),"the front page says so and names one thing to try: "+why)
	# The advice has to be worth trying: the same shift with Assembly beside Cutting keeps more promises.
	better.place(1,Vector2i(1,5),1)
	for minute in better.shift_limit(): better.tick()
	check(better.on_time()>game.model.on_time(),"a shorter walk to Assembly keeps %d promises, not %d" % [better.on_time(),game.model.on_time()])
	# ACC-4983: the pause for a late delivery names the order and its step, from the same record.
	var pause: String=Insights.arrived_late(game.model)
	check(pause.begins_with("Order ") and pause.contains(" late.") and pause.contains("It lost most time before "),"the late order and where it lost its time: "+pause)
	for job in game.model.s.jobs:
		job.trace=[]
		job.erase("held")
	check(not Insights.arrived_late(game.model).contains("lost most time"),"without a record the pause blames no step")
	check(Insights.late_waits(game.model).is_empty() and not Insights.cause(game.model).contains("lost most time"),"without a record no step is blamed")

## ACC-4980: a second shift without sheet stock. Three late orders of the first shift have left, six new ones never started.
func no_material() -> void:
	game.shell.launch(1,false)
	await settle()
	game.model.s.business.authored_day=true # on a role day's fixed promise dates an idle shop has both kinds of late order at once
	for shift in 2:
		for plan in [game.model,game.ghost]:
			while not plan.shift_ended(): plan.tick()
		if shift==0: game.business_action("next_business_shift")
	var model=game.model
	var late: Array=Insights.late_orders(model)
	var starved: Array=Insights.without_material(model)
	check(late.size()==9 and starved.size()==6 and late.any(func(job): return job.status=="Delivered"),"six of the nine late orders never got material: %d of %d" % [starved.size(),late.size()])
	game.show_report()
	await settle()
	var why: String=game.session_panels.comparison.get_node("ShiftCause").text
	check(why=="6 of 9 missed orders had no material. Waiting for Sheet stock.\nTry next: Order what the next shift needs","the cause is the empty shelf, not a walk: "+why)
	check(Insights.cause_kind(model)=="material" and game.session_panels.primary_action.text=="Order what the next shift needs","the lesson and the orange button say the same")

func tools() -> void:
	game.show_report()
	await settle()
	var toggle: Button=game.report_links.get_node("MoreTools")
	var record: Button=link("Learner record and teaching notes")
	check(not record.visible and not link("Open shift event log").visible,"records and exports start folded")
	var shown: int=game.report_links.get_children().filter(func(node): return node is Button and node.visible).size()
	check(shown<=3,"at most three links beside the result, not %d" % shown)
	for name in ["RunExperiment","RecordExperiment"]:
		check(not game.find_child(name,true,false).visible,"%s stays away from a finished shift, where it could only refuse" % name)
	toggle.pressed.emit()
	check(record.visible and toggle.text=="Show less","one press shows them all")
	link("How these numbers are worked out").pressed.emit()
	await settle()
	game.inspector_history.back(game)
	await settle()
	check(link("How these numbers are worked out").visible,"Back returns to the open tools")
	game.shell.open_end_report()
	await settle()
	check(not link("Learner record and teaching notes").visible,"a new end report starts folded")
	var folded: String=game.report_links.get_node("MoreTools").text.get_slice("(",1)
	L.select_locale("es")
	game.shell.open_end_report()
	await settle()
	check(game.report_links.get_node("MoreTools").text=="Más ("+folded,"the same tools fold in Spanish: "+game.report_links.get_node("MoreTools").text)
	L.select_locale("en")
	game.report_panel.hide()

func door() -> void:
	game.shell.launch(1,false)
	game.report_back.pressed.emit() # the campaign opens with its brief; the door is seen from the floor
	await settle()
	var signals=game.floor_signals
	var jobs: Array=game.model.s.jobs
	signals.now_ms=1000
	signals.watch()
	signals.effects=[]
	for index in 4:
		var event: Dictionary={"kind":"risk","job":int(jobs[index].id),"text":"Order %02d at risk" % (index+1),"amount":0,"since":1000,"on_time":false}
		signals.effects.append(event)
	for worker in game.model.s.workers: worker.job=-1
	var news: Array=signals.floor_news()
	check(news.size()==1 and news[0].text=="4 orders at risk","four warnings at the door are one label: "+str(news))
	for index in 3:
		jobs[index].status="Delivered"
		signals.effects.append({"kind":"delivered","job":int(jobs[index].id),"text":"","amount":0,"since":1000,"on_time":index<2})
		signals.effects.append({"kind":"paid","job":int(jobs[index].id),"text":"","amount":100,"since":1000,"on_time":true})
	news=signals.floor_news()
	check(news.map(func(item): return item.text)==["ON TIME ×2","+$300","Order 04 at risk"],"one label each; a delivered order is no longer at risk and a late one gets no stamp: "+str(news))
	signals.effects=[]
	signals.told={}
	for index in range(3,6):
		jobs[index].status="In transit"
		jobs[index].delivery_due=int(game.model.s.minute)+game.model.TRANSIT_TIME
	signals.watch()
	check(game.floor_painter.yard_trucks(game.model,float(game.model.s.minute)).filter(func(truck): return not truck.get("inbound",false)).size()==1,"orders that leave together share one truck")
	game.model.s.business.shift+=1
	signals.watch()
	check(signals.effects.is_empty(),"the next shift starts without yesterday's news")
	for window in [Vector2i(1440,900),Vector2i(960,600),Vector2i(844,390)]:
		root.size=window
		game.layout_floor_toolbar()
		await settle()
		signals.effects=[{"kind":"delivered","job":int(jobs[0].id),"text":"Order 01 delivered","amount":0,"since":1000,"on_time":false}]
		signals.update_notice()
		check(signals.notice.visible and signals.notice.get_rect().end.y<=game.hud.happening_button.position.y,"%s: the notice stands clear of the shortcut row" % window)
		game.hud.show_caption("late","","warning")
		await settle()
		signals.update_notice()
		var bar: Dictionary=game.hud.caption_rows.filter(func(row): return row.cue=="late")[0]
		check(int(bar.shown)>=0 and not signals.notice.get_global_rect().intersects(bar.panel.get_global_rect()),"%s: the notice does not cover the caption (%s, %s)" % [window,signals.notice.get_global_rect(),bar.panel.get_global_rect()])
	# ACC-4982: the line lay over the orange button of the purchase page.
	for panel in game.session_panels.panels():
		panel.show()
		signals.update_notice()
		check(not signals.notice.visible,"no notice over an open page: "+str(panel.name))
		panel.hide()
	signals.update_notice()
	check(signals.notice.visible,"back on the floor it shows again")
	root.size=Vector2i(1440,900)
	signals.now_ms=-1
