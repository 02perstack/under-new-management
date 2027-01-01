extends "res://tests/test_case.gd"
## Issue #1544: a doubted answer becomes a public form without anything about the learner, and the newest decision stands with the lesson.
const Challenge=preload("res://game/ui/answer_challenge.gd")
const Network=preload("res://game/network_policy.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const End=preload("res://game/ui/role_day_end.gd")
const Ui=preload("res://game/ui/plant_hazard_ui.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const L=preload("res://game/ui/localization.gd")
const NAME="Invented Learner"
var opened: Array=[]

func link(game, words: String) -> Button:
	for button in game.report_links.get_children(): if button is Button and button.text==words and not button.is_queued_for_deletion(): return button
	return null

func decision(date: String, issue: int, words: String) -> Dictionary:
	return {"date":date,"issue":issue,"decision":{"en":words,"es":words+" (es)"}}

func decisions() -> void:
	check(Challenge.decision({})=="" and Challenge.decision({"challenges":[]})=="","no decision, no line")
	var one: String=Challenge.decision({"challenges":[decision("2027-01-31",123,"Made-up reason.")]})
	check(one.contains("2027-01-31") and one.contains("#123") and one.contains("Made-up reason."),"one decision shows its date, issue and reason: "+one)
	var many: Array=[decision("2027-01-31",123,"Old."),decision("2027-03-02",130,"Newest."),decision("2027-02-02",125,"Middle.")]
	check(Challenge.decision({"challenges":many}).contains("Newest.") and not Challenge.decision({"challenges":many}).contains("Old."),"of several the newest one shows")
	L.select_locale("es")
	check(Challenge.decision({"challenges":many}).contains("Newest. (es)") and Challenge.decision({"challenges":many}).contains("Decidido el 2027-03-02"),"in Spanish too")
	L.select_locale("en")

## What the browser gets is what the page shows, and the page shows nothing about the learner.
func form(game, chosen: String, what: String) -> void:
	var before: String=JSON.stringify(game.model.s)
	var kept: String=game.shell.settings.encode_to_text()
	link(game,L.t(Challenge.LINK)).pressed.emit()
	check(game.report_text.text.contains(chosen) and opened.is_empty(),what+": the page shows the answer before any browser opens")
	check(game.report_text.text.contains(L.t("Empty. You write it in the form: what seems wrong, and how the work is really done.")),what+": the reason is empty")
	link(game,L.t("Open the public form in the browser")).pressed.emit()
	check(opened.size()==1 and opened[0].begins_with("https://github.com/02perstack/under-new-management/issues/new?template=answer_challenge.yml&"),what+": the browser opens the form")
	if opened.is_empty(): return
	var sent: Dictionary={}
	for part in opened[0].split("?")[1].split("&"): sent[part.split("=")[0]]=part.split("=")[1].uri_decode()
	check(sent.keys()==["template","title","lesson","version","chosen"],what+": the form gets the lesson, the version and the answer: %s" % [sent.keys()])
	for key in ["lesson","version","chosen"]: check(game.report_text.text.contains(sent[key]) and not sent[key].is_empty(),"%s: the page shows the whole %s: %s" % [what,key,sent[key]])
	check(not opened[0].uri_decode().contains(NAME) and not opened[0].uri_decode().contains("My private words"),what+": no name and nothing the learner wrote")
	check(JSON.stringify(game.model.s)==before and game.shell.settings.encode_to_text()==kept,what+": nothing is kept")
	opened.clear()

func run() -> void:
	L.install()
	L.select_locale("en")
	Network.opener=func(address): opened.append(address)
	decisions()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	game.shell.settings.set_value("player","name",NAME)
	for id in ["estimator"]:
		var role: Dictionary=RoleDay.roles()[id]
		for spanish in [false,true]:
			L.select_locale("es" if spanish else "en")
			game.shell.settings.set_value("accessibility","locale","es" if spanish else "en") # the page reads its settings again
			var picks: Array=role.moments.map(func(_moment): return 1)
			var ctx: Dictionary={"game":game,"id":id,"picks":picks,"version":0,"role":role,"dilemma":false,"job":{},"back":Callable(),"home":"","said":"My private words","day":RoleDay.play(id,picks,spanish)}
			End.explain(ctx)
			form(game,RoleDay.text(role.moments[0].options[1].text,spanish),id)
			var kept: String=game.shell.settings.encode_to_text()
			link(game,L.t("Back to the result")).pressed.emit()
			check(L.spanish()==spanish and game.shell.settings.encode_to_text()==kept,"back records nothing twice")
			check(link(game,L.t(Challenge.LINK))!=null and game.report_text.text.contains(ctx.day.debrief),"back leads to the same result")
		L.select_locale("en")
		game.shell.settings.set_value("accessibility","locale","en")
		var decided: Dictionary=role.duplicate(true)
		decided.challenges=[decision("2027-01-31",123,"Made-up reason.")]
		var again: Array=role.moments.map(func(_moment): return 1)
		End.explain({"game":game,"id":id,"picks":again,"version":0,"role":decided,"dilemma":false,"job":{},"back":Callable(),"home":"","day":RoleDay.play(id,again,false)})
		check(game.report_text.text.contains("Made-up reason."),"the next learner reads the decision on the result page")
	var entry: Dictionary=Ui.cases()[0]
	Ui.show_case(game,str(entry.id))
	check(link(game,L.t(Challenge.LINK))==null,"a hazard lesson offers it only after the answer")
	Ui.show_case(game,str(entry.id),0)
	form(game,str(entry.responses[0].label),"hazard")
	link(game,L.t("Back to the result")).pressed.emit()
	check(link(game,L.t("Try another response"))!=null,"back leads to the hazard result")
	Network.opener=OS.shell_open # a static that still holds this script crashes Godot on the way out
	if failures.is_empty(): print("PASS: answer challenge %d checks: a doubted answer becomes a public form without the learner in it." % checks)
	quit(int(not failures.is_empty()))
