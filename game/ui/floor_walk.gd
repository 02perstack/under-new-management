extends RefCounted
## #1661: one thing to look for in the learner's own workplace after a lesson: a task, a page to print and the way back to the private journal.
## The texts are drafts in game/data/floor_walks.json.

const Module=preload("res://game/sim/method_module.gd")
const Text=preload("res://game/sim/module_text.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const L=preload("res://game/ui/localization.gd")
const PATH="res://game/data/floor_walks.json"
const HOW="Go within the hour. Stand in one safe place for ten minutes and only look."
const SAFE="Do not touch, stop or open anything. If you see danger, tell the person in charge at once. Write no names."
const DRAFT="This task is a draft. No qualified person has checked it."

static func tasks() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PATH)).tasks

static func lang() -> String: return "es" if L.spanish() else "en"

static func page(m: Dictionary) -> String:
	var lines: Array=[Module.plain_title(m,lang()),L.t(HOW),Text.pick(tasks()[m.id],lang()),L.t(SAFE),L.t(DRAFT)]
	var body: Array=lines.map(func(line): return "<p style=\"font-size:15px\">%s</p>" % Report.escape(line))
	body.append("<h2>%s</h2>%s" % [Report.escape(L.t("What I saw")),"<div style=\"border-bottom:1px solid #999;height:34px\"></div>".repeat(14)])
	body.append("<p style=\"font-size:15px\">%s</p>" % Report.escape(L.t("Back at the game, open this lesson and choose My notes.")))
	return Record.printable(L.t("Your floor sheet"),body)

## At the end of a lesson that has a task. `host` is the lesson's window, so that both buttons open over it.
static func offer(m: Dictionary, parent: Control, host: Node, game, label: Callable, button: Callable, notes: Callable) -> void:
	if not tasks().has(m.id): return
	var said: Label=label.call("%s\n%s %s\n%s %s" % [L.t("At your own workplace, within the hour"),L.t(HOW),Text.pick(tasks()[m.id],lang()),L.t(SAFE),L.t(DRAFT)],parent)
	said.name="FloorWalk"
	button.call(L.t("Print the floor sheet"),"PrintWalk",parent,func(): Exchange.save_text(host,"floor-sheet-%s.html" % m.id,page(m),func(r): game.set_status(L.t("File saved. Open it in a browser to print.") if r.get("saved",false) else L.t("The file could not be saved."))))
	button.call(L.t("Write what you saw"),"WalkNotes",parent,notes)
