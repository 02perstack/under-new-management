extends "res://tests/test_case.gd"
## ACC-102: proof for AUD-01 (one defensive save resolver) and PX-098 (destructive and invalid paths on disposable data).
## The parent run builds disposable slots, then starts a SEPARATE Godot process (same isolated profile) that resolves them
## with a fresh main.tscn and reports what Continue / Load would do. Safety: the suite refuses to touch saves unless user://
## lives under harness/runtime (the isolated profile the harness gives every suite). Test-only; no source is edited.

const Model=preload("res://game/sim/simulation.gd")
const Market=preload("res://game/sim/market.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Packs=preload("res://game/ui/translation_pack.gd")
const Brand=preload("res://game/ui/brand_pack.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const Record=preload("res://game/sim/learner_record.gd")

var game

func write_text(path: String, text: String) -> void:
	var file=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()

func write_save(path: String, payload: Dictionary) -> void:
	write_text(path,JSON.stringify(payload))

func remove(path: String) -> void:
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func clear_slot(slot: int) -> void:
	for path in game.slot_paths(slot): remove(path)

func run() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	if "child" in args:
		await child()
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for slot in 4: clear_slot(slot)
	recover_good_backup_in_separate_process()
	invalid_data_is_never_usable()
	interrupted_writes()
	await destructive_confirmations()
	a_long_game_still_saves()
	a_version_written_as_text_is_refused()
	for slot in 4: clear_slot(slot)
	if failures.is_empty():
		print("PASS: separate-process recovery of a good backup after malformed nested data, rejected primary never replaces the backup, Continue picks the newest usable save, malformed, truncated, oversized and misaligned saves are refused, interrupted writes keep the previous save, and replace/load confirmations can be cancelled, and a 70-shift game still saves and a text version number is refused: ACC-1277 ACC-1278 (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

# AUD-01 -----------------------------------------------------------------------------------------

func recover_good_backup_in_separate_process() -> void:
	var slot: int=1
	var paths: Array[String]=game.slot_paths(slot)
	game.fork_baseline()
	game.save_game(slot,"Usable backup")
	for i in range(12):
		game.model.tick()
		game.ghost.tick()
	game.save_game(slot,"Newest")
	var backup: String=FileAccess.get_file_as_string(paths[1])
	check(not backup.is_empty(),"second save created a backup")
	check(game.read_slot(slot).name=="Newest" and not game.read_slot(slot).recovered,"primary is used while it is valid")
	# Valid JSON with malformed nested data.
	var primary: Dictionary=game.read_candidate(paths[0])
	primary.current.stations[0].rotation=75
	write_save(paths[0],primary)
	var rejected: String=FileAccess.get_file_as_string(paths[0])
	check(JSON.parse_string(rejected) is Dictionary,"the damaged primary is still valid JSON")
	# A second slot: good save written later, so it is the newest usable save.
	OS.delay_msec(1200)
	game.save_game(3,"Autosave newest")
	var report: Dictionary=run_child(slot)
	check(not report.is_empty(),"child process reported")
	if report.is_empty(): return
	check(report.recovered==true and report.name=="Usable backup" and int(report.minute)==0,"child resolves the good backup, not the damaged primary")
	check(report.load_minute==0 and report.ghost_minute==0,"child Load restores the backup without error")
	check(report.latest==3,"child Continue selects the newest usable save (slot 3)")
	check(report.backup_untouched==true,"child: saving after recovery leaves the backup bytes unchanged")
	check(FileAccess.get_file_as_string(paths[1])==backup,"parent re-reads the same backup after the child exited")
	check(game.read_slot(slot).name=="Recovered","the recovered state became the new primary")
	# Now the newest slot is damaged with no backup: Continue falls back to the next usable one.
	var autosave: Array[String]=game.slot_paths(3)
	var damaged: Dictionary=game.read_candidate(autosave[0])
	damaged.current.workers[0].station=90
	write_save(autosave[0],damaged)
	remove(autosave[1])
	check(game.read_slot(3).is_empty(),"damaged only copy is not offered")
	var fallback: Dictionary=run_child(slot)
	check(not fallback.is_empty() and fallback.latest==1,"Continue skips an unusable newest slot and selects slot 2")
	# Ghost alignment and invariants.
	var aligned: Dictionary=game.read_candidate(paths[0])
	aligned.ghost.minute+=1
	write_save(paths[0],aligned)
	check(game.read_slot(slot).recovered,"misaligned Ghost primary is rejected for the backup")
	for path in paths: remove(path)
	clear_slot(3)

func run_child(slot: int) -> Dictionary:
	var output: Array=[]
	var code: int=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://tests/proof_save_tests.gd","--","child",str(slot)],output,true)
	check(code==0,"child process exits cleanly (%d)" % code)
	for chunk in output:
		for line in String(chunk).split("\n"):
			if line.begins_with("CHILD_RESULT "):
				var parsed=JSON.parse_string(line.trim_prefix("CHILD_RESULT ").strip_edges())
				if parsed is Dictionary: return parsed
	printerr(String("\n").join(output))
	return {}

func child() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	var slot: int=int(args[args.find("child")+1])
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var paths: Array[String]=game.slot_paths(slot)
	var data: Dictionary=game.read_slot(slot)
	var result: Dictionary={"recovered":data.get("recovered",false),"name":data.get("name",""),"minute":int(data.current.minute) if data.has("current") else -1,
		"latest":game.shell.latest_slot()}
	var backup: String=FileAccess.get_file_as_string(paths[1])
	game.load_game(slot)
	result.load_minute=int(game.model.s.minute)
	result.ghost_minute=int(game.ghost.s.minute) if game.ghost!=null else -1
	if result.recovered:
		game.save_game(slot,"Recovered")
		result.backup_untouched=FileAccess.get_file_as_string(paths[1])==backup
	print("CHILD_RESULT "+JSON.stringify(result))
	quit()

# PX-098 -----------------------------------------------------------------------------------------

func valid_text() -> String:
	return game.portable_save_text()

func invalid_data_is_never_usable() -> void:
	var good: String=valid_text()
	check(not game.parse_save_text(good).is_empty(),"the control save parses")
	check(game.parse_save_text(good.left(good.length()/2)).is_empty(),"a truncated save is refused")
	check(game.parse_save_text("").is_empty() and game.parse_save_text("   ").is_empty(),"an empty save is refused")
	check(game.parse_save_text("[]").is_empty() and game.parse_save_text("null").is_empty() and game.parse_save_text("42").is_empty(),"non-object JSON is refused")
	var data: Dictionary=JSON.parse_string(good)
	var wrong_version: Dictionary=data.duplicate(true)
	wrong_version.version=2
	check(game.parse_save_text(JSON.stringify(wrong_version)).is_empty(),"an unknown version is refused")
	var named: Dictionary=data.duplicate(true)
	named.name=["x"]
	check(game.parse_save_text(JSON.stringify(named)).is_empty(),"a non-text name is refused")
	var no_current: Dictionary=data.duplicate(true)
	no_current.erase("current")
	check(game.parse_save_text(JSON.stringify(no_current)).is_empty(),"a save without the current shift is refused")
	var nested: Dictionary=data.duplicate(true)
	nested.current.jobs[0].stage="two"
	check(game.parse_save_text(JSON.stringify(nested)).is_empty(),"malformed nested job data is refused")
	var cash: Dictionary=data.duplicate(true)
	cash.current.cash="rich"
	check(game.parse_save_text(JSON.stringify(cash)).is_empty(),"malformed cash is refused")
	check(game.parse_save_text(good+" ".repeat(game.MAX_SAVE_BYTES)).is_empty(),"a save over the size limit is refused")
	var ghost: Dictionary=data.duplicate(true)
	ghost.ghost.minute=int(ghost.current.minute)+5
	check(game.parse_save_text(JSON.stringify(ghost)).is_empty(),"a Ghost on a different clock is refused")
	var bad_guide: Dictionary=data.duplicate(true)
	bad_guide.guide_progress={"step":"one"}
	var tolerant: Dictionary=game.parse_save_text(JSON.stringify(bad_guide))
	check(not tolerant.is_empty() and not tolerant.has("guide_progress"),"malformed optional guide progress is dropped, not trusted")

## ACC-1277: history grows every shift. Past 64 shifts the energy record, and past 4 MiB the size limit, once
## refused every save. A market firm is the quickest way to a busy factory with many shifts. A market puts its books
## away after each shift (G-174) and a campaign does not, so the diary lines and entries are added here.
func a_long_game_still_saves() -> void:
	var market=Market.new()
	market.add_firm(1,1,"steady follower")
	for shift in 70: market.advance(Model.SHIFT_LENGTH)
	var model=market.firms[0].model
	for job in model.s.jobs:
		for line in 25: model.trace_order(job,"%s picked up the batch." % model.s.workers[0].name)
	for n in 3500: Ledger.post(model,[{"account":"upkeep","debit_cents":100},{"account":"equity","credit_cents":100}],{"minute":int(model.s.minute),"kind":"spend","ref":"history:%d" % n})
	var state: Dictionary=model.s
	var text: String=JSON.stringify({"version":1,"current":state,"ghost":state,"opening_shift":state})
	check(text.length()>4194304,"the long game is past the old 4 MiB limit (%d bytes)" % text.length())
	var data: Dictionary=game.parse_save_text(text)
	check(not data.is_empty() and data.has("opening_shift"),"a 70-shift game with all three copies is accepted: "+game.save_problem)

## ACC-1278: "version": "1" once crashed each loader, which then reported neither success nor an error.
func a_version_written_as_text_is_refused() -> void:
	var scenario: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/first-shift-away.json"))
	scenario.version="1"
	var before=game.model
	check(not game.start_workplace_case(JSON.stringify(scenario)).is_empty() and game.model==before,"a scenario with a text version is refused and the shift is kept")
	var pack: String=JSON.stringify({"format":Packs.FORMAT,"version":"1","locale":"fr","name":"F","messages":{"Save":"S"}})
	check(Packs.parse(pack).has("error"),"a translation pack with a text version is refused")
	check(Brand.parse(JSON.stringify({"format":Brand.FORMAT,"version":"1","name":"a","logo":"AAAA"})).has("error"),"a brand pack with a text version is refused")
	check(Cohort.team_result(JSON.stringify({"format_version":"1"})).has("error"),"a team result with a text version is refused")
	check(not Record.validate({"version":"1"}).is_empty(),"a learner record with a text version is refused")

func interrupted_writes() -> void:
	var slot: int=2
	var paths: Array[String]=game.slot_paths(slot)
	game.save_game(slot,"Stable")
	var stable: String=FileAccess.get_file_as_string(paths[0])
	var good: String=valid_text()
	write_text(paths[2],good.left(good.length()/3))
	check(game.read_slot(slot).name=="Stable" and FileAccess.get_file_as_string(paths[0])==stable,"a half-written pending file never replaces or hides the primary")
	check(game.read_candidate(paths[2]).is_empty(),"the interrupted pending file is not a usable save")
	game.save_game(slot,"After crash")
	check(game.read_slot(slot).name=="After crash" and not FileAccess.file_exists(paths[2]),"the next save completes and clears the pending file")
	check(game.read_slot(slot).get("recovered",false)==false and game.read_candidate(paths[1]).name=="Stable","the earlier save is kept as the backup")
	# Zero-byte primary with a good backup.
	write_text(paths[0],"")
	var recovered: Dictionary=game.read_slot(slot)
	check(recovered.recovered and recovered.name=="Stable","an empty primary falls back to the backup")
	# Everything unusable: Load keeps the current shift.
	write_text(paths[1],"{not json")
	check(game.read_slot(slot).is_empty(),"no usable copy means the slot reads as empty")
	var before=game.model
	game.load_game(slot)
	check(game.model==before,"loading an unreadable slot retains the current shift")
	for path in paths: remove(path)

func destructive_confirmations() -> void:
	var slot: int=0
	var paths: Array[String]=game.slot_paths(slot)
	game.save_game(slot,"Keep me")
	var kept: String=FileAccess.get_file_as_string(paths[0])
	game.open_save_panel(true)
	game.save_selector.select(slot)
	game.save_name.text="Overwrite"
	game.confirm_save_action()
	var dialog=null
	for node in game.get_children():
		if node is ConfirmationDialog and node.dialog_text.begins_with("Replace"): dialog=node
	check(dialog!=null,"replacing an existing save asks for confirmation")
	if dialog==null: return
	dialog.canceled.emit()
	await process_frame
	check(FileAccess.get_file_as_string(paths[0])==kept,"cancelling the replace leaves the save byte-identical")
	# Loading over an unsaved shift also asks, and cancelling keeps the shift.
	for i in 5: game.model.tick()
	var live=game.model
	var minute: int=int(game.model.s.minute)
	game.open_save_panel(false)
	game.save_selector.select(slot)
	game.confirm_save_action()
	var load_dialog=null
	for node in game.get_children():
		if node is ConfirmationDialog and node.dialog_text.begins_with("Load this save"): load_dialog=node
	check(load_dialog!=null,"loading over unsaved work asks for confirmation")
	if load_dialog!=null:
		load_dialog.canceled.emit()
		await process_frame
	check(game.model==live and int(game.model.s.minute)==minute,"cancelling the load keeps the unsaved shift")
	for path in paths: remove(path)
