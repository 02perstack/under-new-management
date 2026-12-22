extends "res://tests/test_case.gd"
## #319: floor problems show as safety-sign pictograms only while they are happening; the word shows on hover,
## and a click selects the machine and explains the problem and what usually helps.

const L=preload("res://game/ui/localization.gd")

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func pictogram_for(surface, index: int) -> Dictionary:
	for mark in surface.pictogram_marks():
		if int(mark.index)==index: return mark
	return {}

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.reset_shift(false)
	await settle()
	var surface=game.inventory_surface
	surface.sync()
	var shapes: Array=surface.PICTOGRAMS.values().map(func(entry): return entry.shape)
	check(shapes.size()==4 and shapes.all(func(shape): return shapes.count(shape)==1),"each cause has its own sign shape, not only its own colour")
	# Before any work starts, nothing warns, even with evidence sampled.
	for minute in 5: surface.sample_stations()
	check(surface.pictogram_marks().is_empty(),"no pictogram shows before any work has started")
	# Run until some machine is starved right now.
	var starved: int=-1
	for minute in 120:
		game.model.tick()
		surface.sample_stations()
		for index in game.model.s.stations.size():
			if game.model.s.minute>0 and surface.station_state(index)=="starved": starved=index
		if starved>=0: break
	check(starved>=0,"some machine waits for input within two hours")
	if starved<0:
		quit(1)
		return
	# Make starvation that machine's sampled cause, so its mark reads "starved".
	surface.samples[starved]={"busy":0,"starved":surface.sampled,"blocked":0,"unstaffed":0}
	var mark: Dictionary=pictogram_for(surface,starved)
	check(not mark.is_empty() and mark.cause=="starved","a machine starved right now shows the empty-tray pictogram")
	for shown in surface.pictogram_marks():
		var state: String=surface.station_state(int(shown.index))
		check(shown.cause!="starved" or state=="starved","%s only shows starved while it waits for input" % shown.text)
	if mark.is_empty():
		quit(1)
		return
	var rect: Rect2=surface.pictogram_rect(mark)
	var machine: Vector2=game.iso(Vector2(int(mark.cell[0]),int(mark.cell[1])))
	check(rect.size.x>=24.0 and rect.end.y<machine.y,"the pictogram is at least 24 pixels and sits above its machine")
	check(surface.pictogram_at(rect.get_center()).get("index",-1)==starved,"the pictogram is found under the pointer")
	# A click selects the machine and explains the problem with a usual fix.
	game.selected_station=-1
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=rect.get_center()
	game.floor_camera._gui_input(click)
	await settle()
	check(game.selected_station==starved,"clicking the pictogram selects its machine")
	check(game.status.text.contains("starved") and game.status.text.contains("Usually helps"),"clicking explains the problem and what usually helps: "+game.status.text)
	# Once the machine has work, the pictogram goes, although the shift's evidence still says starved.
	var station: Dictionary=game.model.s.stations[starved]
	var worker: Dictionary=game.model.s.workers[0]
	station.busy=0
	worker.task="Processing"
	worker.job=0
	check(surface.station_state(starved)=="busy" and pictogram_for(surface,starved).is_empty(),"a working machine shows no pictogram")
	var tagged: bool=surface.floor_marks().any(func(entry): return entry.kind in ["constraint","symptom"] and int(entry.index)==starved and entry.text=="waiting for work")
	check(tagged,"the diagnosis still records the machine's cause for the inspector and report")
	if failures.is_empty(): print("PASS: floor problems show as pictograms only while they happen, and a click explains them.")
	quit(1 if not failures.is_empty() else 0)
