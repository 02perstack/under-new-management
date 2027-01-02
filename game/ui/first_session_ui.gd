extends RefCounted
## "Run your first session" (T-090): what a trainer needs, how long it takes, the steps, and the tools that belong to it.
## The times are those of Training/Workshop.md.

const L=preload("res://game/ui/localization.gd")

static func show(game) -> void:
	var settings=game.shell.settings
	var trainer: bool=settings.get_value("gameplay","trainer_controls",false)
	game.clear_report_links()
	game.session_panels.set_report_style("YOUR FIRST SESSION")
	game.session_panels.directory=true
	game.report_text.set_meta("story",true)
	game.report_text.text="\n\n".join([
		L.t("A session is one case that a group plays and then talks about. The talk is where people learn. Plan 45 minutes, and 20 more to play the case yourself first."),
		L.t("What you need")+"\n"+"\n".join(["One computer with a keyboard and a mouse for every group of up to four people.","Paper and a pen for each person, to write down a prediction.","A screen that everybody can see for the debrief."].map(func(line): return "• "+L.t(line))),
		L.t("The session")+"\n"+"\n".join(["1. Brief, 5 minutes. Read the case aloud. Agree what you will measure.","2. Predict, 5 minutes. Everybody writes what they expect, and why.","3. Run, 10 minutes. The group decides and plays the shift.",
			"4. Compare and try again, 15 minutes. What was different? Change one decision and run it again.","5. Discuss, 10 minutes. What would you do at your own work, who decides, and when?"].map(func(line): return L.t(line))),
		L.t("The timer in Run a workshop leads the group through these steps. The Rush Order is a good first case."),
		L.t("The written guide is docs/TRAINING.md in the game's project, with the workshop pack in Training/Workshop.md. No group has tested this plan yet, so note what took longer.")])
	game.session_panels.pin_report_action(game.report_link(L.t("Run a workshop"),func(): preload("res://game/ui/workshop_session_ui.gd").open(game)))
	game.report_link(L.t("Only fifteen minutes? Stand up before a shift"),func():
		game.inspector_history.push(game,func(): show(game))
		preload("res://game/ui/short_session.gd").show_list(game))
	game.report_link(L.t("Rehearse with a pretend class"),func(): preload("res://game/ui/trainer_tools.gd").rehearse(game))
	game.report_link(L.t("Teaching notes by case"),game.report_dialogs.show_teaching_notes)
	game.report_link(L.f("Trainer controls: %s",L.t("On" if trainer else "Off"))+"\n"+L.t("Scoring, teaching notes and facilitator guides. Turn them off on the learners' computers."),func():
		settings.set_value("gameplay","trainer_controls",not trainer)
		game.shell.store_settings()
		show(game))
	game.open_detail_report()
