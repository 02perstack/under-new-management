extends "res://tests/test_case.gd"
## Manual visual probe, not a test suite: harness/config.json does not run it. Images go to user://, not the project folder.
const L=preload("res://game/ui/localization.gd")
var game
func snap(id):
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var path="user://%s_%s_%d_%s.png"%[OS.get_environment("PASS_ID"),OS.get_environment("PROBE_LANG"),root.size.x,id]
	check(root.get_texture().get_image().save_png(path)==OK,"saved "+id)
func run():
	L.install()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	L.select_locale(OS.get_environment("PROBE_LANG"))
	game.shell.open_landing()
	await snap("opening")
	game.shell.open_title()
	await snap("title")
	game.shell.open_door("Play")
	await snap("modes")
	game.shell.open_settings()
	await snap("settings")
	game.shell.launch(1,false)
	game.hud_panels.open_people(1)
	game.hud_panels.talk_to_worker(1)
	await snap("talk")
	game.hud_panels.open_training_comparison(1)
	await snap("training")
	game.inspect_order(0)
	await snap("order")
	game.report_panel.hide()
	game.report_dialogs.show_report()
	await snap("report")
	game.report_panel.hide()
	for i in 100: game.model.tick()
	game.refresh()
	game.hud_panels.open_cash_outlook()
	check(game.report_panel.visible and game.session_panels.briefing.visible,"cash outlook")
	await snap("cash")
	game.queue_free()
	for i in 6: await process_frame
	quit(0 if failures.is_empty() else 1)
