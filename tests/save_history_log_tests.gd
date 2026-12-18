extends "res://tests/test_case.gd"
## Issue 1034: settled orders live in an append-only log beside the save. Every existing save must load exactly as
## before (the fixtures are pinned to the digests the pre-log loader produced), and a save, an append and a reload
## must give back the same orders, with each order written to the log once.

const FIXTURES=["baseline-2026-11-18-campaign-save.json","build4-crew-r2-campaign-save.json","format2-sandbox-save.json","format2-training-save.json","format2-workplace-save.json"]
## sha256 of JSON.stringify(read_candidate(fixture)) on the loader before the order log (origin/main 7a66167),
## re-pinned for ACC-3056, whose opening-stock migration is the only change to the four saves that keep books.
const PINNED={"baseline-2026-11-18-campaign-save.json":"dc905f2c758cf914920085f42d48572e52b6ff6af486e0af2f1b547d6c85080d","build4-crew-r2-campaign-save.json":"bca93a2ccb8a069ef4f8b11601b230d4a83806385c923e9f111bc6559c29f415","format2-sandbox-save.json":"d1fa2be3ae3cfbea6631952aa1bba818d66aac733e1aaa96b100b8677a3d1352","format2-training-save.json":"c712c9ae0b5c9bb068e9952c665459039226511dcaf0ab5d47251a6a26a6130f","format2-workplace-save.json":"10dddec0ef54f1fdf469eff6cac8ea1dfae79f6c81797801bad6afec3402cb44"}
const SLOT=7

var game

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	fixtures_load_unchanged()
	history_round_trip()
	if failures.is_empty():
		print("PASS: every fixture save loads unchanged, and a save, an append and a reload give back the same orders with each order logged once.")
	quit(1 if not failures.is_empty() else 0)

func fixtures_load_unchanged() -> void:
	for name in FIXTURES:
		var data: Dictionary=game.read_candidate("res://fixtures/"+name)
		var digest: String=JSON.stringify(data).sha256_text()
		print("DIGEST %s %s" % [name,digest])
		check(not data.is_empty() and digest==PINNED.get(name,""),"fixture %s loads unchanged" % name)

func history_round_trip() -> void:
	var paths=game.slot_paths(SLOT)
	for path in paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.fork_baseline()
	settle(game.model,[0,1,2])
	settle(game.ghost,[0])
	check(game.save_game(SLOT,"History"),"the first save with settled orders succeeds")
	var log_name: String=game.read_slot(SLOT).history_ref.log
	check(log_lines(log_name)==4,"the first save writes each settled order once (3 current, 1 Ghost)")
	settle(game.model,[3,4])
	check(game.save_game(SLOT,"History"),"the second save succeeds")
	check(log_lines(log_name)==6,"the second save appends only the two new orders")
	check(game.save_game(SLOT,"History") and log_lines(log_name)==6,"a save with nothing new appends nothing")
	var jobs_before: String=JSON.stringify(game.model.s.jobs)
	var ghost_before: String=JSON.stringify(game.ghost.s.jobs)
	var data: Dictionary=game.read_slot(SLOT)
	check(JSON.stringify(data.current.jobs)==jobs_before and JSON.stringify(data.ghost.jobs)==ghost_before,"reload gives back every order, current and Ghost")
	check(data.history_ref.current==5 and data.history_ref.ghost==1,"the snapshot keeps only the orders after the log")
	game.load_game(SLOT)
	check(JSON.stringify(game.model.s.jobs)==jobs_before and JSON.stringify(game.ghost.s.jobs)==ghost_before,"loading the save restores every order")
	check(game.save_game(SLOT,"History") and log_lines(log_name)==6,"a save after loading continues the same log")
	settle(game.model,[5])
	check(game.save_game(SLOT,"History") and log_lines(log_name)==7,"a save after loading appends the order that settled")
	check(JSON.stringify(game.read_slot(SLOT).current.jobs)==JSON.stringify(game.model.s.jobs),"the reloaded history matches the live one")
	torn_append_starts_new_log(log_name)
	for path in paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## A failed append (disk full) leaves a torn line past the length this session recorded. The next save must not
## append after it, or the save passes the length check and then cannot be read back.
func torn_append_starts_new_log(log_name: String) -> void:
	check(int(game.history_log.get("bytes",-1))==game.log_length(log_name),"the session records the log's full length after a good append")
	var file=FileAccess.open("user://"+log_name,FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("{\"k\":\"current\",\"i\":6,\"jo")
	file.close()
	settle(game.model,[6])
	check(game.save_game(SLOT,"History"),"a save after a torn append succeeds")
	var data: Dictionary=game.read_slot(SLOT)
	check(data.history_ref.log!=log_name,"a save after a torn append starts a new log")
	check(JSON.stringify(data.current.jobs)==JSON.stringify(game.model.s.jobs),"a save after a torn append reads back every order")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://"+log_name))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://"+data.history_ref.log))

## Marks orders as delivered and fully paid: settled, so the log takes them and they never change again.
func settle(model, indexes: Array) -> void:
	for index in indexes:
		var job=model.s.jobs[index]
		job.status="Delivered"
		job.finished=model.s.minute
	model.s.completed=model.s.jobs.filter(func(job): return job.status=="Delivered").size()

func log_lines(name: String) -> int:
	return FileAccess.get_file_as_string("user://"+name).split("\n",false).size()
