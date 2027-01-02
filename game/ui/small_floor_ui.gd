extends "res://game/sim/small_floor.gd"
## #1702: an empty room, four machines and one order, before any lesson. The player builds, presses Run and sees what
## happens; the result leads to the first lesson. It keeps nothing: no autosave, no record and no score.
## The order and the room are in the file it extends.
const L=preload("res://game/ui/localization.gd")
const Model=preload("res://game/sim/simulation.gd")

static func start(game) -> void:
	var error: String=game.start_workplace_case(JSON.stringify(source()),false)
	if not error.is_empty(): return game.refuse(error)
	empty(game.model)
	game.ghost=null
	game.opening_shift=game.model.s.duplicate(true)
	game.set_build_mode(true)
	game.set_status("") # the line over the floor says what comes next, and goes on saying it

static func prompt(game) -> String:
	var left: Array=missing(game.model)
	if not left.is_empty(): return L.f("Place a machine for: %s.",[", ".join(left.map(func(kind): return L.t(Model.TYPES[kind])))])
	return L.t("Watch the floor. Pause any time to plan." if game.running else "Press Run to start the shift clock.")

## No customer pays before the order is delivered, so the usual advice to wait for payments is wrong here.
## It names Undo only while Undo works. `message` may hold the refusal in English or in the player's language.
static func said(model, message: String) -> String:
	if not on(model): return message
	var way: String="Not enough cash for this. Press Undo to take your last purchase back and get its full price." if can_undo(model) else "Not enough cash for this. Remove a machine for a part of its price, or choose Restart in the Menu to start again with all the money."
	var refusal: RegExMatch=RegEx.create_from_string("Insufficient cash[^.]*\\. Wait for customer payments or choose a cheaper option\\.").search(message)
	if refusal!=null: return message.replace(refusal.get_string(),way)
	return message.replace(L.t("Insufficient cash for this change. Wait for customer payments or choose a cheaper option."),L.t(way))

## What happened, in facts: why it took that long is for the player to find out.
static func result(model) -> String:
	var job: Dictionary=model.s.jobs[0]
	var gap: int=int(job.due)-int(job.finished)
	var lines: Array=[L.t("The order did not reach the customer before the shift ended.")]
	if job.status=="Delivered": lines=[L.f("Delivered at %s, on time with %s to spare.",[model.clock_at(int(job.finished)),L.duration(gap)]) if gap>=0 else L.f("Delivered at %s, %s late.",[model.clock_at(int(job.finished)),L.duration(-gap)])]
	lines.append(L.f("The machines worked for %s. The crew walked %d tiles.",[L.duration(model.s.stations.reduce(func(sum,station): return sum+int(station.worked),0)),int(model.s.travel)]))
	return "\n".join(lines)

static func show_result(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("YOUR FLOOR")
	game.report_text.text=result(game.model)
	game.session_panels.pin_report_action(game.report_link(L.t("Next: start your first shift"),game.shell.start_guide))
	game.report_link(L.t("Build it again"),start.bind(game)).name="BuildAgain"
	game.report_link(L.t("All lessons"),func():
		game.report_panel.hide()
		game.shell.open_title()
		game.shell.open_door("Learn"))
	game.open_detail_report()
