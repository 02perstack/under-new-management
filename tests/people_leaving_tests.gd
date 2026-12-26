extends "res://tests/test_case.gd"
## Nobody leaves in silence (G-080 to G-082): a notice is an alert, comes first on the crew page and stands in the evening
## report, an exhausted crew stands beside the result, and somebody who goes is said goodbye to.
const Farewell=preload("res://game/ui/farewell.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Investigation=preload("res://game/ui/investigation.gd")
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
	Wellbeing.ensure(game.model)
	await notice()
	await evening()
	await goodbye()
	spanish()
	if failures.is_empty(): print("PASS: people leaving %d checks: a notice, an exhausted crew and a goodbye are said where the player looks." % checks)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func give_notice(index: int, leave: int) -> Dictionary:
	var worker: Dictionary=game.model.s.workers[index]
	worker.wellbeing.notice={"given_shift":maxi(1,leave-Wellbeing.NOTICE_SHIFTS),"leave_shift":leave,"cause":"finished exhausted"}
	return worker

func said() -> Array:
	return Investigation.alerts(game).filter(func(alert): return alert.issue=="Handed in notice").map(func(alert): return alert.name)

func notice() -> void:
	check(said().is_empty(),"no alert while nobody leaves")
	var worker: Dictionary=give_notice(0,3)
	check(game.model.state_problem().is_empty(),"the test state is one the game can save: "+game.model.state_problem())
	check(said()==[worker.name],"a notice is an alert: %s" % [said()])
	var card: Dictionary=Investigation.person_card(game,0)
	check(card.cause.contains("leaves when shift 3 starts") and card.owner.contains(worker.name),"its card says when, and who can act: %s · %s" % [card.cause,card.owner])
	game.talk_to_worker(0)
	await process_frame
	var first=game.session_panels.briefing.get_child(0)
	check(first is Label and first.name=="NoticeFirst" and first.text.contains("leaves when shift 3 starts") and first.text.contains("Agree something now."),"the crew page opens with the leaving date and what can be done")
	check(not first.text.contains("last shift"),"there is still a shift after this one")
	worker.wellbeing.notice.leave_shift=2
	check(Farewell.notice_line(game.model,worker).contains("This is the last shift to change that."),"the last chance is said while it is one")
	worker.wellbeing.fatigue=900
	check(game.session_panels.employee_voice(game.model,worker).contains("handed in my notice"),"somebody who resigned talks about that first, not about a break")
	Wellbeing.retention_talk(game.model,0,"rest")
	check(said().is_empty() and Farewell.notice_line(game.model,worker).contains("below 50% fatigue"),"an agreement settles the alert, and the line says what it takes")
	game.report_back.pressed.emit()

func evening() -> void:
	var model=game.model
	model.s.minute=model.shift_start()+model.SHIFT_LENGTH
	give_notice(0,2).wellbeing.fatigue=950
	give_notice(1,3).wellbeing.fatigue=0
	for index in range(2,model.s.workers.size()): model.s.workers[index].wellbeing.fatigue=0
	game.ghost=model.copy_model()
	game.show_report()
	await process_frame
	var page=game.session_panels.comparison
	var crew=page.find_child("CrewState",false,false)
	check(crew!=null and crew.text.contains("1 of %d people ended the shift exhausted: %s." % [model.s.workers.size(),model.s.workers[0].name]),"the crew's state stands beside the result")
	check(crew!=null and crew.get_index()<=1,"at the top, not below the figures")
	var lines: Array=page.find_children("Leaver*","Label",false,false)
	check(lines.size()==2 and lines[0].text.contains("time to talk is over") and lines[1].text.contains("last chance"),"everyone who is leaving is named, with how long there is: %s" % [lines.map(func(line): return line.text)])
	check(game.report_links.get_children().filter(func(link): return link is Button and link.text.begins_with("Talk to ")).size()==2,"with a way to each of them")
	# T-012: the same crew every day is not made to look normal.
	var opened: Dictionary=model.s.business.duplicate(true)
	for shift in [4,5,6]:
		model.s.business.shift=shift
		Farewell.report(game)
		var hours: Array=page.get_children().filter(func(node): return str(node.name).begins_with("LongRun") and not node.is_queued_for_deletion())
		check(hours.size()==(0 if shift==4 else 1),"days off are named on the fifth evening in a row: shift %d, %d notes" % [shift,hours.size()])
	model.s.business=opened

func goodbye() -> void:
	var model=game.model
	game.report_back.pressed.emit()
	var gone: Dictionary=model.s.workers[0]
	for skill in gone.skills:
		for other in model.s.workers.slice(1): other.skills.erase(skill)
	game.business_action("next_business_shift")
	await process_frame
	check(gone.has("departed"),"the person with a due notice has left")
	var dialogs: Array=game.find_children("Farewell*","AcceptDialog",false,false)
	check(dialogs.size()==1 and dialogs[0].visible and dialogs[0].title.contains(gone.name),"one goodbye, for the one who left: %d" % dialogs.size())
	if dialogs.size()==1:
		var words: String=dialogs[0].find_child("Words",true,false).text
		check(words.contains("finished exhausted") and words.contains("Nobody talked to them") and words.contains("Nobody else on your crew can."),"it says why, what was tried and what the shop loses: "+words)
		dialogs[0].confirmed.emit()
		await process_frame
		check(game.find_children("Farewell*","AcceptDialog",false,false).is_empty(),"one button closes it")
	var helper: Dictionary=model.s.workers[1]
	helper.temporary=true
	helper.departed={"minute":model.s.minute,"shift":2,"cause":"end of hire"}
	Farewell.show(game,game.model,int(model.s.minute))
	check(game.find_children("Farewell*","AcceptDialog",false,false).filter(func(dialog): return dialog.title.contains(helper.name)).is_empty(),"hired help whose time is over gets no farewell")

func spanish() -> void:
	L.select_locale("es")
	var worker: Dictionary=give_notice(2,9)
	var line: String=Farewell.notice_line(game.model,worker)
	check(line.contains("renuncia") and not line.contains("exhausted"),"the notice reads in Spanish: "+line)
	L.select_locale("en")
