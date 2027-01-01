extends "res://tests/test_case.gd"
## The last chapter has a beginning and an end (G-069, G-070): the evening before says it is next, its shift opens with a
## briefing that names the outage, and winning opens an ending before the shift report.
const Model=preload("res://game/sim/simulation.gd")
const Progress=preload("res://game/ui/campaign_progress_ui.gd")
const L=preload("res://game/ui/localization.gd")
var game: Node

func run() -> void:
	L.install()
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(1440,900)
	await process_frame
	game.shell.launch(1,false)
	game.report_back.pressed.emit()
	await briefing()
	await ending()
	if failures.is_empty(): print("PASS: campaign ending %d checks: the last chapter opens with its briefing and winning it opens an ending." % checks)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

## Ends the shift with every promise of the chapter kept.
func keep_all() -> void:
	var model=game.model
	model.s.minute=model.shift_start()+Model.SHIFT_LENGTH
	for job in model.s.jobs:
		if job.status=="Delivered": continue
		job.status="Delivered"
		job.finished=mini(int(job.due),int(model.s.minute))
		model.s.completed+=1

func briefing() -> void:
	var model=game.model
	model.s.business.sector=2
	model.s.business.chapters.best={"fabrication":1,"electrical":1}
	keep_all()
	game.business_action("next_business_shift") # the industrial chapter
	keep_all()
	check(Progress.finale_line(model).contains("last chapter"),"the evening before says the last chapter is next")
	game.ghost=model.copy_model()
	game.show_report()
	check(game.report_text.text.contains("The next shift is the last chapter"),"on the shift report")
	game.report_back.pressed.emit()
	game.business_action("next_business_shift")
	await process_frame
	check(model.s.business.chapters.current.kind=="finale","the finale has opened: "+str(model.s.business.chapters.current.kind))
	var text: String=game.report_text.text
	check(game.report_panel.visible and not game.running,"its briefing is open and the clock stands still")
	for part in ["THE LAST CHAPTER","replacement drive","BEFORE YOU PRESS RUN"]: check(text.contains(part),"the briefing says: "+part)
	if int(model.s.business.chapters.current.outage_minutes)>0: check(text.contains("outage"),"and names the outage: "+text.right(300))
	check(Progress.finale_line(model)=="","nothing is announced while the finale runs")
	game.report_back.pressed.emit()

func ending() -> void:
	var model=game.model
	var gone: Dictionary=model.s.workers[-1]
	gone.departed={"minute":int(model.s.minute),"shift":4,"cause":"long shift"}
	keep_all()
	game.shell.open_end_report()
	await process_frame
	check(game.session_panels.briefing.find_child("Ending",true,false)!=null,"winning opens the ending, not the shift report")
	var text: String=game.report_text.text
	for part in ["THE DISTRICT","YOUR PEOPLE","WHAT YOUR CHOICES DID","THE SHOP","%s left on shift 4." % gone.name,"On the first morning: $9,000"]: check(text.contains(part),"the ending says: "+part)
	var onward: Array=game.report_links.get_children().filter(func(link): return link is Button and link.text=="Open the next site")
	check(onward.size()==1 and game.shell.next_site()>=0,"G-072 the ending leads to the next open site")
	var here: Array=model.s.workers.filter(func(worker): return not worker.has("departed"))
	check(here.all(func(worker): return text.contains(worker.name)) and game.session_panels.briefing.find_child("Crew",true,false).get_child_count()==here.size(),"everyone who stayed is named and shown")
	game.ghost=model.copy_model()
	game.show_report()
	check(game.report_links.get_children().any(func(link): return link is Button and link.text=="See how the campaign ended"),"the shift report leads back to it")
	game.report_links.get_children().filter(func(link): return link is Button and link.text=="Open the next site")[0].pressed.emit()
	await process_frame
	var asked: Array=game.shell.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())
	check(asked.size()==1 and game.shell.screen!="campaign","it asks before it leaves the shop")
	asked[0].confirmed.emit()
	await process_frame
	check(game.shell.screen=="campaign" and game.shell.campaign_selection==game.shell.next_site(),"and then opens the map on that site: "+game.shell.screen)
	game.shell.enter_session()
	root.size=Vector2i(960,600)
	for page in [Progress.show_brief,Progress.show_ending]:
		page.call(game)
		for frame in 3: await process_frame
		check(game.report_text.is_visible_in_tree(),"the text of the page is open in a small window")
	root.size=Vector2i(1440,900)
	L.select_locale("es")
	Progress.show_ending(game)
	check(game.report_text.text.contains("TU EQUIPO") and not game.report_text.text.contains("first morning"),"the ending reads in Spanish")
	L.select_locale("en")
	# ACC-6252 (#1633): the same ending on a day that wore somebody out names the person first and celebrates nothing.
	game.show_report()
	check(game.session_panels.comparison.has_node("DistrictAward") and game.shift_succeeded(),"fixture: a clean day has its award and its music")
	model.HarmCheck.note(model,0,"worn",-1,"",4)
	var said: String=game.report_dialogs.HarmLines.line(model.HarmCheck.paid(model)[0])
	check(not game.shift_succeeded(),"no success music")
	game.shell.open_end_report()
	await process_frame
	var first: Node=game.session_panels.briefing.get_child(0)
	check(first is Label and first.text.contains(said) and first.text.contains(L.t(game.report_dialogs.HarmLines.NOT_A_WIN)),"the ending begins with the person and the cause: "+str(first.name))
	check(game.report_text.text.contains("THE DISTRICT") and model.business_goal_met(),"the contract stays kept")
	game.show_report()
	check(not game.session_panels.comparison.has_node("DistrictAward") and not game.report_text.text.contains("DISTRICT CONTRACT FULFILLED") and game.report_text.text.contains("The district contract is kept."),"no award in the shift report: "+game.report_text.text.left(600))
	check(game.session_panels.comparison.get_child(0).text.contains(said),"which names the same person first")
	model.Chapters.record_close(model)
	game.business_action("next_business_shift")
	check(int(model.s.business.chapters.get("finale_record",{}).get("shift",99))<int(model.s.business.shift),"fixture: the next shift has opened")
	Progress.show_ending(game)
	check(game.session_panels.briefing.get_child(0) is Label and game.session_panels.briefing.get_child(0).text.contains(said),"a later shift does not wash it off")
