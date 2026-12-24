extends RefCounted
## Trainer pack: the page where a trainer reads and saves the hazard lesson report of a group, and saves the guides.

const L=preload("res://game/ui/localization.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const Brand=preload("res://game/ui/brand_pack.gd")

## The client or group the trainer typed, for this session only.
static var client: String=""

static func brand() -> Dictionary:
	var pack: Dictionary=Brand.current()
	return {} if pack.is_empty() else {"name":pack.name,"logo":JSON.parse_string(pack.text.trim_prefix("﻿")).logo}

static func show(game, records: Array, back: Callable) -> void:
	var cases: Array=load("res://game/ui/plant_hazard_ui.gd").player_cases()
	var page: Dictionary=Results.report(records,cases,client,brand())
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD TRAINING REPORT")
	game.report_link(L.t("Client or group name"),func(): ask_client(game,records,back))
	if not page.empty:
		game.report_link(L.t("Save printable page"),func(): save(game,"hazard_training_report.html",page.html,false))
		game.report_link(L.t("Save every answer as a spreadsheet (CSV)"),func(): save(game,"hazard_training_answers.csv",Results.csv(records,cases,client),true))
	game.report_link(L.t("Save all facilitator guides (contain the answers)"),func(): save_guides(game,cases,"hazard_facilitator_guides.md"))
	game.report_link(L.t("Back"),back)
	game.report_text.text=page.text
	game.open_detail_report()

static func save_guides(game, cases: Array, filename: String) -> void:
	save(game,filename,"\n---\n\n".join(cases.map(Results.guide)),false)

static func save(game, filename: String, text: String, csv: bool) -> void:
	Exchange.save_text(game,filename,text,func(outcome: Dictionary): game.answer(outcome.get("error",""),L.t("File saved.")),csv)

static func ask_client(game, records: Array, back: Callable) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.name="ClientName"
	dialog.title=L.t("Client or group name")
	var field=LineEdit.new()
	field.name="Name"
	field.max_length=80
	field.text=client
	field.placeholder_text=L.t("Client or group name")
	field.accessibility_name=L.t("Client or group name")
	dialog.add_child(field)
	dialog.register_text_enter(field)
	dialog.confirmed.connect(func():
		client=field.text.strip_edges()
		dialog.queue_free()
		show(game,records,back))
	game.report_dialogs.popup_work_dialog(dialog)
