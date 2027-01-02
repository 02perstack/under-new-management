extends RefCounted
## #1666: fifteen minutes standing up before a shift: one of the three live scenes, one question, one action, on one page.

const LiveUi=preload("res://game/ui/live_scene_ui.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const L=preload("res://game/ui/localization.gd")
## Minutes and what happens in them; nobody has timed them with a crew.
const STEPS=[
	[2,"Read the scene aloud. Ask the question. Nobody answers yet."],
	[1,"Hand out the cards. Everybody else watches."],
	[5,"Play the scene."],
	[4,"Those who watched speak first. Then everybody answers the question."],
	[3,"Agree one action: what, who and by when. Write it down."]]
const DRAFT="This plan is a draft. Nobody has reviewed it or timed it with a crew."

static func lines(id: String) -> Array:
	var scene: Dictionary=LiveUi.scenes()[id]
	var out: Array=[L.f("The question: %s",[LiveUi.words(scene.ask)])]
	for step in STEPS: out.append(L.f("%d min: %s",[step[0],L.t(step[1])]) if step[0]!=1 else L.f("1 min: %s",[L.t(step[1])]))
	return out

static func page(id: String) -> String:
	var scene: Dictionary=LiveUi.scenes()[id]
	var body: Array=([LiveUi.words(scene.scene)]+lines(id)).map(func(line): return "<p style=\"font-size:15px\">%s</p>" % Report.escape(line))
	body.append("<h2>%s</h2>%s" % [Report.escape(L.t("Our one action")),"<div style=\"border-bottom:1px solid #999;height:34px\"></div>".repeat(4)])
	body.append("<p>%s</p>" % Report.escape(L.t(DRAFT)))
	return Record.printable(LiveUi.words(scene.title),body)

static func show_list(game) -> void:
	LiveUi.begin(game,"\n\n".join([L.t("Fifteen minutes, standing up, with a few people and one screen. Choose one scene: it has one question and ends with one action. Print its cards before you start."),L.t(DRAFT)]))
	for id in LiveUi.scenes():
		game.report_link(LiveUi.words(LiveUi.scenes()[id].title),func():
			game.inspector_history.push(game,func(): show_list(game))
			show_plan(game,id))
	game.open_detail_report()

static func show_plan(game, id: String) -> void:
	LiveUi.begin(game,"\n\n".join([LiveUi.words(LiveUi.scenes()[id].title)]+lines(id)+[L.t(DRAFT)]))
	game.report_link(L.t("Open the scene and its cards"),func():
		game.inspector_history.push(game,func(): show_plan(game,id))
		LiveUi.show_scene(game,id))
	game.report_link(L.t("Save the one-page plan to print"),func():
		Exchange.save_text(game,"fifteen_minutes.html",page(id),func(outcome: Dictionary): game.set_status(L.t("File saved. Open it in a browser to print.") if outcome.get("saved",false) else L.t("The file could not be saved."))))
	game.open_detail_report()
