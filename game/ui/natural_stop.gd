extends RefCounted
## #1616: after a finished shift the report says that this is a place to stop, and one button saves the shop and leaves it for today.
const L=preload("res://game/ui/localization.gd")
const TEXT="A GOOD PLACE TO STOP\n\nThis shift is over, and nothing goes on here until you start the next one. Get up, open a window, talk to somebody. Or leave it for today."

static func report(game) -> void:
	if game.has_node("WorkshopSession"): return # there the trainer says when to stop
	var page: Node=game.session_panels.comparison
	game.session_panels.note(page,L.t(TEXT)).name="NaturalStop"
	var stop:=Button.new()
	stop.name="StopForToday"
	stop.text=L.t("Save and stop for today")
	stop.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stop.pressed.connect(func(): # a save that fails says so and the shop stays open
		if not game.has_unsaved_progress() or game.save_game(3): game.shell.open_title())
	page.add_child(stop)
