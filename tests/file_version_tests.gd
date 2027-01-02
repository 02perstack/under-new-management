extends "res://tests/test_case.gd"
## ACC-6405 (#2165): every file a player can open refuses an older and a newer version number with a way forward,
## and the table in docs/RELEASE_NOTES.md names the numbers the game really reads.

const Model=preload("res://game/sim/simulation.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const Duel=preload("res://game/sim/layout_duel.gd")
const Pack=preload("res://game/sim/content_pack.gd")
const DayPack=preload("res://game/sim/role_day_pack.gd")
const WorkCase=preload("res://game/sim/work_case.gd")
const Session=preload("res://game/sim/workshop_session.gd")
const Brand=preload("res://game/ui/brand_pack.gd")
const Translated=preload("res://game/ui/translation_pack.gd")
const Ghost=preload("res://game/sim/ghost_variants.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const PassedUi=preload("res://game/ui/passed_on_ui.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")

func run() -> void:
	# [row in the table, the version key, the rest of the file, its reader, oldest, newest]
	var kinds: Array=[
		["Scenario","version",{},func(text): return Scenario.parse(text),1,1],
		["Layout","version",{"format":Layout.FORMAT},func(text): return Layout.decode(text),1,Layout.VERSION],
		["Layout challenge","version",{"format":Duel.FORMAT},func(text): return Duel.read(text),1,Duel.VERSION],
		["Scenario pack","version",{"format":Pack.FORMAT,"added_later":true},func(text): return Pack.parse(text),1,Pack.VERSION],
		["Assessed role day","version",{"format":DayPack.FORMAT},func(text): return DayPack.parse(text),1,1],
		["Case from your own work","version",{"format":WorkCase.FORMAT},func(text): return WorkCase.parse(text),1,1],
		["Session pack","version",{"format":Session.FORMAT},func(text): return Session.parse(text),1,Session.VERSION],
		["Brand pack","version",{"format":Brand.FORMAT},func(text): return Brand.parse(text),1,Brand.VERSION],
		["Translation pack","version",{"format":Translated.FORMAT},func(text): return Translated.parse(text),1,Translated.VERSION],
		["Comparison export","format_version",{},func(text): return Ghost.read_comparison(text),1,1],
		["Team result","format_version",{},func(text): return Cohort.team_result(text),1,1],
	]
	var table: String=FileAccess.get_file_as_string("res://docs/RELEASE_NOTES.md")
	for kind in kinds:
		for case in [[kind[4]-1,FileVersion.OLDER],[kind[5]+1,FileVersion.NEWER]]:
			var file: Dictionary=kind[2].duplicate()
			file[kind[1]]=case[0]
			var said: Dictionary=kind[3].call(JSON.stringify(file))
			check(said.get("error","")==case[1],"%s, version %d: %s" % [kind[0],case[0],said.get("error","")])
		check(table.contains("| %s | %s |" % [kind[0],str(kind[4]) if kind[4]==kind[5] else "%d to %d" % [kind[4],kind[5]]]),"the table names %s" % kind[0])
	check(Scenario.parse(FileAccess.get_file_as_string("res://Training/library/who-was-here.json")).get("error","")==Scenario.OTHER_KIND,"a pack opened as a scenario is called another kind of file, not a newer one")
	saves()
	await records()
	check(FileVersion.refusal("2")=="" and FileVersion.refusal(null)=="","a damaged number is left to the reader")
	check(table.contains("| Save | 1, holding a factory in format %d (formats before it are upgraded) |" % Model.SAVE_FORMAT),"the table names the save")
	for text in [FileVersion.NEWER,FileVersion.OLDER,Scenario.OTHER_KIND]:
		check(preload("res://game/ui/localization_es.gd").UI.has(text),"Spanish: "+text)
	if failures.is_empty(): print("PASS: file versions, %d checks" % checks)
	quit(1 if not failures.is_empty() else 0)

func saves() -> void:
	var main=preload("res://main.tscn").instantiate()
	for case in [[0,FileVersion.OLDER],[2,FileVersion.NEWER]]:
		check(main.parse_save_text(JSON.stringify({"version":case[0],"current":{}})).is_empty() and main.save_problem==case[1],"save envelope version %d" % case[0])
		check(PassedUi.check_file(main,JSON.stringify({"version":case[0],"current":{}}))==case[1],"a shift that somebody left, version %d" % case[0])
	check(PassedUi.check_file(main,"{}").contains("not a shift"),"a damaged file keeps its own refusal")
	check(main.parse_save_text(JSON.stringify({"format":Pack.FORMAT,"version":2})).is_empty() and main.save_problem=="","a pack opened as a save is not called newer")
	var state: Dictionary=Model.new().s.duplicate(true)
	state.save_format=Model.SAVE_FORMAT+1
	check(Save.problem(state)==FileVersion.NEWER,"a newer factory format: "+Save.problem(state))
	var later: Dictionary=state.duplicate(true)
	later.mode="a mode of next year"
	later.erase("cash")
	later[Model.Ledger.KEY]={}
	check(Save.problem(later)==FileVersion.NEWER,"a newer factory is named before the records this game does not know: "+Save.problem(later))
	# The older factory format is upgraded, not refused (tests/save_format_tests.gd loads real ones).
	state.save_format=Model.SAVE_FORMAT-1
	state.erase("mode")
	Model.migrate_state(state)
	check(Save.problem(state).is_empty(),"an older factory format is upgraded")
	main.free()

func records() -> void:
	for version in [0,Record.VERSION+1]:
		check(Record.validate({"version":version})=="unsupported version","learner record version %d is refused" % version)
		check(not Journal.valid({"version":version,"notes":[],"practised":{}}),"practice notes version %d are refused" % version)
	var game=preload("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var good: Dictionary=Record.new().data
	for case in [[{"version":0},FileVersion.OLDER],[{"version":Record.VERSION+1},FileVersion.NEWER],
			[{"version":2,"format":Pack.FORMAT},"That file is not a valid learner record."],[good,"Learner record added to the cohort."]]:
		game.report_dialogs.import_cohort_record()
		var dialog: Node=game.get_children().filter(func(child): return child.get_script()==Exchange).back()
		dialog.finish({"text":JSON.stringify(case[0])})
		await process_frame
		check(game.status.text.begins_with(case[1]),"the cohort view answers %s: %s" % [case[0],game.status.text])
	game.queue_free()
	await process_frame
	check(table_has("| Learner record | %d |" % Record.VERSION),"the table names the learner record")

func table_has(row: String) -> bool:
	return FileAccess.get_file_as_string("res://docs/RELEASE_NOTES.md").contains(row)
