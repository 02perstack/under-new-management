extends RefCounted
## #1587: a case played by people in the room. Each player reads one role card, the others watch with questions, and what was decided aloud is
## entered as the first choice of the case, which goes on from there. One card of every scene carries a silence that the others should notice.
## The texts are drafts in game/data/live_scenes.json, one scene per dilemma of Training/cases/dilemmas.json.

const RoleDay=preload("res://game/sim/role_day.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const L=preload("res://game/ui/localization.gd")
const PATH="res://game/data/live_scenes.json"
const PAGE="LIVE SCENES"
const PARTS=[["who","Who you are"],["want","What you want"],["know","What you know"],["play","How you play it"]]

static func scenes() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PATH)).scenes

static func words(value) -> String:
	return RoleDay.text(value,L.spanish())

static func begin(game, page_text: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style(PAGE)
	game.session_panels.directory=true
	game.report_text.set_meta("story",true)
	game.report_text.text=page_text

static func show_list(game) -> void:
	begin(game,"\n\n".join([L.t("Three cases for people in the room. Each player reads one card and shows it to nobody. The others watch and get questions. Speak aloud for five minutes, then enter what was decided: the case goes on from there."),
		L.t("These cards are drafts. Nobody has reviewed them or tried them with a group.")]))
	var all: Dictionary=scenes()
	for id in all:
		game.report_link("%s\n%s" % [words(all[id].title),L.f("%d players, and everybody else watches",[all[id].cards.size()])],func():
			game.inspector_history.push(game,func(): show_list(game))
			show_scene(game,id))
	game.open_detail_report()

static func show_scene(game, id: String) -> void:
	var scene: Dictionary=scenes()[id]
	var back: Callable=func(): show_scene(game,id)
	begin(game,"\n\n".join([words(scene.title),words(scene.scene),
		L.t("1. Print the cards, or let each player read one here while the others look away. 2. Give the questions to the people who watch. 3. Play for five minutes. 4. Let the people who watched speak first. 5. Enter below what was decided.")]))
	game.session_panels.link_heading("Before you play")
	game.report_link(L.t("Save the cards and questions to print"),func():
		Exchange.save_text(game,"role_cards.html",page(id),func(outcome: Dictionary): game.set_status(outcome.get("error",L.t("Role cards saved. Open the page in a browser to print.")))))
	for index in scene.cards.size():
		game.report_link(L.f("Card %d: %s",[index+1,words(scene.cards[index].name)]),func():
			game.inspector_history.push(game,back)
			begin(game,"\n\n".join([words(scene.title),L.t("Only you read this card."),card_text(scene.cards[index])]))
			game.open_detail_report())
	game.report_link(L.t("Questions for the people who watch"),func():
		game.inspector_history.push(game,back)
		begin(game,"\n\n".join([words(scene.title),L.t("Questions for the people who watch")]+scene.watch.map(func(line): return "• "+words(line))))
		game.open_detail_report())
	game.session_panels.link_heading("What was decided aloud?")
	var options: Array=RoleDay.play(id,[],L.spanish()).options
	for index in options.size():
		game.report_link(options[index],func():
			game.inspector_history.push(game,back)
			RoleDayUi.show_day(game,id,[index],back,words(scene.title)))
	game.open_detail_report()

static func card_text(card: Dictionary) -> String:
	return "\n\n".join([words(card.name).to_upper()]+PARTS.map(func(part): return L.t(part[1])+"\n"+words(card[part[0]])))

## One sheet per card, so that nobody reads another player's, and one for the people who watch.
static func page(id: String) -> String:
	var scene: Dictionary=scenes()[id]
	var sheets: Array=scene.cards.map(func(card):
		return '<section style="break-after:page;font-size:16px"><p>%s</p><h2>%s</h2>%s</section>' % [Report.escape(words(scene.title)),Report.escape(words(card.name)),
			"".join(PARTS.map(func(part): return "<h3>%s</h3><p>%s</p>" % [Report.escape(L.t(part[1])),Report.escape(words(card[part[0]]))]))])
	sheets.append('<section style="font-size:16px"><h2>%s</h2><p>%s</p><ol>%s</ol><p>%s</p></section>' % [Report.escape(L.t("Questions for the people who watch")),Report.escape(words(scene.scene)),
		"".join(scene.watch.map(func(line): return "<li>%s<br><br><br></li>" % Report.escape(words(line)))),Report.escape(L.t("These cards are drafts. Nobody has reviewed them or tried them with a group."))])
	return Record.printable(words(scene.title),sheets)
