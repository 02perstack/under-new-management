extends SceneTree
## Build 13C probe: where floor drawing spends its time (headless CPU side). Not part of verify.
const Scenario=preload("res://game/sim/scenario_io.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
func _initialize():
	call_deferred("run")
func run():
	root.size=Vector2i(1440,900)
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.restore_save_data({"current":parsed.model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
	var model=game.model
	game.speed=60
	for i in 240:
		Balance.maintain(model)
		model.tick()
	game.zoom=1.25
	for i in 5:
		game.queue_redraw()
		await process_frame
	var FP=preload("res://game/render/floor_painter.gd")
	var instrumented: bool="PROF" in FP
	if instrumented: FP.PROF.clear()
	var samples=[]
	for i in 60:
		game.queue_redraw()
		var a=Time.get_ticks_usec()
		await process_frame
		samples.append(Time.get_ticks_usec()-a)
	samples.sort()
	var total=0
	for v in samples: total+=v
	print("FRAME mean_us ",total/samples.size()," min_us ",samples[0]," median_us ",samples[samples.size()/2])
	var rows=[]
	for k in (FP.PROF if instrumented else {}): rows.append([FP.PROF[k]/60,k])
	rows.sort(); rows.reverse()
	for r in rows: print("SECTION %-14s %6d us/frame" % [r[1],r[0]])
	quit(0)
