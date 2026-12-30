extends RefCounted
## Epic #1494: one page for instructors who lead a demanding exercise with people in the room, with every tool that belongs to it.

const WeeklyReview=preload("res://game/ui/weekly_review_ui.gd")
const PassedOn=preload("res://game/ui/passed_on_ui.gd")
const L=preload("res://game/ui/localization.gd")

static func show(game) -> void:
	PassedOn.begin(game,"LIVE EXERCISE",L.t("Tools for an instructor with people in the room. Each works alone."))
	var again: Callable=func(): show(game)
	var add=func(title: String, about: String, action: Callable, opens_page: bool=true) -> void:
		game.report_link(L.t(title)+"\n"+L.t(about),func():
			if opens_page: game.inspector_history.push(game,again)
			action.call())
	game.session_panels.link_heading("While a team plays")
	add.call("Weekly review","One owner for each measure of the shop on the floor now, and one action each.",func(): WeeklyReview.open(game),false)
	game.session_panels.link_heading("From one learner to the next")
	add.call("Hand this shift on","Write a note, and save the floor as it is now for a second learner.",func(): PassedOn.open_writer(game),false)
	add.call("Open a shift that somebody left you","Start from another learner's real floor, with only the note.",func(): PassedOn.open_file(game),false)
	if game.model.s.has(PassedOn.Passed.KEY): add.call("The note I was left","Read it again, or compare it at the end of your shift.",func(): PassedOn.show_note(game))
	game.open_detail_report()
