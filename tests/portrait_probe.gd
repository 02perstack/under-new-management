extends "res://tests/test_case.gd"
## Manual visual probe, not a test suite: harness/config.json does not run it. Images go to user://, not the project folder.
## Paused visual fixture only. Synthetic workers are never saved.

const L=preload("res://game/ui/localization.gd")

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale(OS.get_environment("PROBE_LANG"))
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	L.select_locale(OS.get_environment("PROBE_LANG"))
	await settle()
	game.shell.close_menu()
	await settle()
	await settle()
	game.shell.launch(1,false)
	check(TranslationServer.get_locale()==OS.get_environment("PROBE_LANG"),"active locale")
	await settle()
	await capture(game,"floor")
	game.floor_camera.zoom_camera(1.0)
	game.floor_camera.centre_floor(Vector2i(3,5))
	await capture(game,"close")
	for turn in range(1,4):
		game.floor_camera.rotate_camera(1)
		await capture(game,"turn"+str(turn))
	game.floor_camera.rotate_camera(1)
	var workers: Array=game.model.s.workers
	game.select_worker(0)
	await capture(game,"portrait")
	check(game.hud.worker_now.text.contains("En turno" if OS.get_environment("PROBE_LANG")=="es" else "On shift"),"roster status distinct from task")
	game.hud.crew_portrait.hide()
	game.hud.sync_worker_card()
	check(game.hud.crew_portrait.visible,"portrait restored on refresh")
	for i in range(workers.size(),24):
		var worker: Dictionary=workers[i%4].duplicate(true)
		worker.name="Alexandra Martinez %d" % i
		worker.cell=[2+i%6,2+floori(i/6.0)]
		workers.append(worker)
	game.select_worker(23)
	await capture(game,"dense")
	check(game.hud.crew_scroll.get_global_rect().grow(1).encloses(game.hud.avatars[23].get_global_rect()),"first selection after roster expansion")
	for index in workers.size():
		game.select_worker(index)
		await settle(4)
		var card=game.hud.worker_card
		var portrait=game.hud.crew_portrait
		check(portrait.visible and portrait.portrait_mesh==portrait.Look.figure_mesh(workers[index],"stand",{},2.3),"portrait matches appearance")
		check(card.get_global_rect().encloses(portrait.get_global_rect()),"portrait inside card")
		var heading=game.hud.worker_name
		check(not heading.get_global_rect().intersects(portrait.get_global_rect()),"name clears portrait")
		var avatar=game.hud.avatars[index]
		check(avatar.chosen and avatar.initial=="%02d" % (index+1),"matching crew badge %d" % index)
		check(game.hud.crew_scroll.get_global_rect().grow(1).encloses(avatar.get_global_rect()),"selected avatar in view %d" % index)
		var previous=Rect2()
		for button in game.hud.worker_buttons:
			var bounds: Rect2=button.get_global_rect()
			check(button.is_visible_in_tree() and card.get_global_rect().encloses(bounds),"visible action "+button.name)
			check(not previous.intersects(bounds),"separate action "+button.name)
			previous=bounds
		check(heading.is_visible_in_tree() and heading.text==workers[index].name,"full identity for row %d" % index)
		check(heading.get_visible_line_count()==heading.get_line_count(),"all name lines for row %d" % index)
		check(Rect2(Vector2.ZERO,game.ui.size).encloses(card.get_global_rect()),"card inside UI for row %d" % index)
	print("Checked ",workers.size()," selections, failures ",failures.size())
	game.queue_free()
	await settle(6)
	quit(0 if failures.is_empty() else 1)

func capture(game,label):
	await settle(10)
	game.floor_signals.seen.clear()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	print("names ",game.floor_painter.name_rects.size())
	var names: Array=game.floor_painter.name_rects
	var occupied: Array=[game.hud.goals_box.get_global_rect(),game.hud.camera_box.get_global_rect()]
	for shortcut in [game.hud.ghost_button,game.hud.happening_button,game.alerts_button]:
		if not shortcut.is_visible_in_tree(): continue
		var area: Rect2=shortcut.get_global_rect()
		for other in occupied: check(not area.intersects(other),"shortcut clearance "+label)
		for plate in names: check(not area.intersects(plate),"plate clear of shortcut "+label)
		occupied.append(area)
	if label!="dense": check(names.size()==4,"all four names at "+label)
	for i in names.size():
		for zone in game.floor_painter.dock_labels:
			check(not names[i].grow(2).intersects(zone),"dock label clearance")
		for j in range(i):
			check(not names[i].grow(2).intersects(names[j].grow(2)),"worker plate clearance")
	var picture = root.get_texture().get_image()
	print(label, picture.get_size(), picture.save_png("user://crew_"+OS.get_environment("PROBE_LANG")+"_"+str(picture.get_width())+"_"+label+".png"))

