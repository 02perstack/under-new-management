extends "res://tests/test_case.gd"
## Problem report (#76) through the real pause menu and settings page, headless.
##
## ACC-975  Settings and the pause menu offer it; the player sees the contents before choosing where to save.
## ACC-976  one local file holds the save, the recent log and the build version; an invalid save is labelled.
## ACC-977  the file holds only what it lists: sentinel secrets elsewhere never appear, and no code sends it.

const Exchange=preload("res://game/ui/document_exchange.gd")
const SECRET="SENTINEL-SECRET-7731"

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func button_named(text: String) -> Button:
	for button in game.shell.menu_box.find_children("*","Button",true,false):
		if button.text==text: return button
	return null

func report_dialog() -> ConfirmationDialog:
	return game.shell.get_node_or_null("ProblemReport")

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	OS.set_environment("PROBLEM_REPORT_TEST_TOKEN",SECRET)
	FileAccess.open("user://credentials.txt",FileAccess.WRITE).store_string(SECRET)

	game.shell.enter_session()
	game.shell.open_pause()
	await settle()
	check(button_named("Save problem report…")!=null,"the pause menu offers a problem report")
	button_named("Save problem report…").pressed.emit()
	await settle()
	var dialog=report_dialog()
	check(dialog!=null,"a preview opens before anything is saved")
	var preview: String=dialog.find_child("Preview",true,false).text
	for key in Exchange.REPORT_CONTENTS:
		check(preview.contains(key+": "+Exchange.REPORT_CONTENTS[key]),"the preview lists "+key)
	check(preview.contains("\"stations\""),"the preview shows the save itself")
	check(game.shell.find_children("*","FileDialog",true,false).is_empty(),"nothing is written until the player agrees")
	dialog.get_ok_button().pressed.emit()
	await settle()
	var path: String="user://problem-report-test.json"
	game.shell.find_children("*","FileDialog",true,false)[0].file_selected.emit(path)
	await settle()
	var text: String=FileAccess.get_file_as_string(path)
	var data: Dictionary=JSON.parse_string(text)
	check(data.keys()==Exchange.REPORT_CONTENTS.keys() and data.contains.keys()==data.keys(),"the file holds exactly the keys it lists: "+str(data.keys()))
	check(data.build==ProjectSettings.get_setting("application/config/version"),"it carries the build version")
	check(data.save_status=="Readable by this build." and not game.parse_save_text(data.save).is_empty(),"it carries a loadable current save")
	check(not str(data.log).is_empty() and data.log!="No log file on this platform.","it carries the desktop log")
	check(not text.contains(SECRET),"secrets outside the save and log are absent")

	for slot in range(4):
		for old in game.slot_paths(slot): DirAccess.remove_absolute(old)
	FileAccess.open(game.slot_paths(0)[0],FileAccess.WRITE).store_string("{broken")
	game.shell.open_title()
	game.shell.open_settings()
	await settle()
	check(button_named("Save problem report…")!=null,"Settings offers a problem report")
	var broken: Dictionary=game.shell.report_save()
	check(broken.text=="{broken" and broken.status.begins_with("Invalid."),"an unreadable save is included and labelled as not loadable: "+broken.status)
	button_named("Save problem report…").pressed.emit()
	await settle()
	check(report_dialog().find_child("Preview",true,false).text.contains("{broken"),"the preview of an invalid save shows its raw text")
	report_dialog().canceled.emit()
	await settle()

	var log_path: String="user://sample.log"
	var lines: PackedStringArray=["too old"]
	for index in Exchange.LOG_TAIL_LINES: lines.append("line %d" % index)
	lines.append("at C:\\Users\\Jo Bloggs\\game\\x.gd and /home/jbloggs/y")
	FileAccess.open(log_path,FileAccess.WRITE).store_string("\n".join(lines))
	var tail: String=Exchange.recent_log(log_path)
	check(not tail.contains("too old") and tail.contains("line %d" % (Exchange.LOG_TAIL_LINES-1)),"only the recent log lines are kept")
	check(not tail.to_lower().contains("bloggs") and tail.contains("<home>"),"account names are removed from log paths: "+tail.right(60))

	for source in ["res://game/ui/document_exchange.gd","res://game/ui/shell.gd"]:
		var code: String=FileAccess.get_file_as_string(source)
		for sender in ["HTTPRequest","HTTPClient","StreamPeer","PacketPeer","WebSocket","shell_open","fetch(","XMLHttpRequest","sendBeacon"]:
			check(not code.contains(sender),"%s has no %s" % [source,sender])

	for old in [path,log_path,"user://credentials.txt",game.slot_paths(0)[0]]: DirAccess.remove_absolute(old)
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: problem report, %d checks." % checks)
		quit(0)
	else:
		quit(1)
