extends "res://tests/test_case.gd"
## ACC-090..094: headless performance benchmark and regression budgets for the mature 50-worker workshop.
## What is measured, honestly labelled:
##  - Simulation tick time is real CPU time of Simulation.tick() (the same call main.gd makes), so it is
##    meaningful headless. At the fastest speed (60x) main.gd runs up to 8 ticks per frame, so a batch of 8
##    ticks is the per-frame simulation cost the player can see.
##  - Floor draw time is wall-clock frame time of main.tscn with a forced redraw. The headless build uses the
##    dummy rendering driver: canvas commands are recorded on the CPU but nothing is rasterised, so this is
##    CPU-side draw-command cost only. It is NOT GPU time, NOT a frame rate and NOT a browser number.
##  - Save/load use main.gd's own save_game(3) (validate, backup, rename) and read_slot/restore_save_data.
##  - Memory comes from Performance monitors and OS.get_static_memory_usage().
## Budgets are baseline x factor with a fixed ceiling, tuned for noisy machines; they guard against
## order-of-magnitude regressions, not small drift. Results are written to user://perf/perf.json.

const Scenario=preload("res://game/sim/scenario_io.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
const Save=preload("res://game/sim/save_validation.gd")
const PATH="res://Training/mature-workshop.json"
const MAX_ZOOM=1.5
const DEFAULT_ZOOM=1.25
const DRAW_FRAMES=40
const BY_ITSELF=-1 # the game lowers its detail as it does for a player
const TICKS_PER_FRAME=8
const GHOST_BASELINE=483000.0 # R2: twice the 8-tick frame baseline; a quiet run measured the Ghost pair at about 2x the live frame

var perf: Dictionary={}

func stats(samples: Array) -> Dictionary:
	if samples.is_empty(): return {"n":0,"median":0.0,"mean":0.0,"p95":0.0,"max":0.0}
	var sorted: Array=samples.duplicate()
	sorted.sort()
	var total: float=0.0
	for s in sorted: total+=float(s)
	var idx: int=mini(sorted.size()-1,int(ceil(0.95*sorted.size()))-1)
	return {"n":sorted.size(),"median":float(sorted[sorted.size()/2]),"mean":snappedf(total/sorted.size(),0.1),"p95":float(sorted[idx]),"max":float(sorted[sorted.size()-1])}

func memory_snapshot() -> Dictionary:
	return {"static_mb":snappedf(float(OS.get_static_memory_usage())/1048576.0,0.01),
		"static_peak_mb":snappedf(float(OS.get_static_memory_peak_usage())/1048576.0,0.01),
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"texture_mem_mb":snappedf(float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))/1048576.0,0.01),
		"video_mem_mb":snappedf(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))/1048576.0,0.01)}

func machine() -> Dictionary:
	var mem: Dictionary=OS.get_memory_info()
	return {"os":OS.get_name(),"os_version":OS.get_version(),"cpu":OS.get_processor_name(),"logical_cpus":OS.get_processor_count(),
		"physical_memory_mb":int(mem.get("physical",0))/1048576,"video_adapter":RenderingServer.get_video_adapter_name(),
		"video_vendor":RenderingServer.get_video_adapter_vendor(),"rendering_method":str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"rendering_driver":str(RenderingServer.get_current_rendering_driver_name()),"headless":DisplayServer.get_name()=="headless",
		"display_server":DisplayServer.get_name(),"godot":Engine.get_version_info().string,"debug_build":OS.is_debug_build()}

func run() -> void:
	var headless: bool=DisplayServer.get_name()=="headless"
	perf={"schema":1,"scenario":PATH,"machine":machine(),"build":ProjectSettings.get_setting("application/config/version"),"speed":60,"notes":[
		"Headless run: the dummy renderer rasterises nothing, so draw numbers are CPU-side canvas command cost only." if headless else "Rendered run: frame intervals include waiting for the display refresh; draw numbers are CPU-side only.",
		"One machine. Not a phone, not a low-end PC. Input delay is not measured."],"memory":{"start":memory_snapshot()}}
	if not OS.is_debug_build(): perf.notes.append("Release builds do not count static memory, so the static memory figures read 0 and prove nothing.")
	root.size=Vector2i(1440,900)
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string(PATH))
	check(not parsed.has("error"),"template parses: "+str(parsed.get("error","")))
	if parsed.has("error"):
		quit(1)
		return
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	var t0: int=Time.get_ticks_usec()
	game.restore_save_data({"current":parsed.model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
	perf.load_template_ms=snappedf((Time.get_ticks_usec()-t0)/1000.0,0.1)
	var model=game.model
	check(model.s.workers.size()==50,"50 workers loaded into main.tscn")
	perf.memory.loaded=memory_snapshot()
	perf.viewport="%dx%d" % [root.size.x,root.size.y]
	if not headless:
		perf.frames=[]
		# Paused first: it shows the pace the display allows. Then each step of detail (#1698), and last the game choosing it.
		var rows: Array=[[0,0]]+range(game.detail.STEPS.size()).map(func(step): return [1,step])+[[60,0],[1,BY_ITSELF]]
		var look: int=game.floor_camera.floor_look()
		game.floor_camera.set_floor_look(0) # the browser's first floor, and the only one that has every step
		for row in rows:
			game.restore_save_data({"current":Scenario.parse(FileAccess.get_file_as_string(PATH)).model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
			await measure_frames(game,row[0],row[1])
		game.floor_camera.set_floor_look(look)
		game.restore_save_data({"current":Scenario.parse(FileAccess.get_file_as_string(PATH)).model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
		model=game.model
	perf.workers=model.s.workers.size()
	perf.stations=model.s.stations.size()

	# Fastest speed is 60x: main.gd runs up to 8 ticks a frame. Time single ticks and 8-tick frames.
	game.speed=60
	var tick_us: Array=[]
	var tick_minutes: Array=[]
	var frame_us: Array=[]
	var batch: int=0
	var batch_us: int=0
	var mid_shift_done: bool=false
	var draw: Dictionary={}
	# R2: main.gd ticks the Ghost copy in the same frame as the live floor, so time that pair too.
	var ghost=model.copy_model()
	var ghost_frame_us: Array=[]
	var ghost_batch_us: int=0
	while not model.shift_ended():
		Balance.maintain(model) # test automation (keeps the workshop supplied); deliberately not timed
		var a: int=Time.get_ticks_usec()
		model.tick()
		var d: int=Time.get_ticks_usec()-a
		tick_us.append(d)
		tick_minutes.append(int(model.s.minute))
		batch_us+=d
		var g: int=Time.get_ticks_usec()
		if not ghost.shift_ended(): ghost.tick()
		ghost_batch_us+=d+Time.get_ticks_usec()-g
		batch+=1
		if batch==TICKS_PER_FRAME:
			frame_us.append(batch_us)
			ghost_frame_us.append(ghost_batch_us)
			batch=0
			batch_us=0
			ghost_batch_us=0
		if not mid_shift_done and tick_us.size()>=240:
			mid_shift_done=true
			draw=await measure_draw(game)
	perf.shift_ticks=tick_us.size()
	perf.tick_us=stats(tick_us)
	var order: Array=range(tick_us.size())
	order.sort_custom(func(x,y): return tick_us[x]>tick_us[y])
	perf.slowest_ticks=order.slice(0,8).map(func(i): return {"minute":tick_minutes[i],"us":tick_us[i]})
	perf.frame8_us=stats(frame_us)
	perf.frame8_with_ghost_us=stats(ghost_frame_us)
	perf.draw=draw
	perf.memory.after_shift=memory_snapshot()
	check(model.validate_state() and Save.check_state(model.s),"a full shift keeps the state valid")
	perf.delivered="%d/%d" % [model.s.completed,model.s.jobs.size()]

	# Save and load through main.gd's real slot path (isolated user:// under the harness profile).
	DirAccess.make_dir_recursive_absolute("user://perf")
	var save_us: Array=[]
	for i in 5:
		var s0: int=Time.get_ticks_usec()
		game.save_game(3)
		save_us.append(Time.get_ticks_usec()-s0)
	var path: String=game.slot_paths(3)[0]
	var size_bytes: int=FileAccess.get_file_as_bytes(path).size()
	var load_us: Array=[]
	for i in 5:
		var l0: int=Time.get_ticks_usec()
		var data: Dictionary=game.read_slot(3)
		check(not data.is_empty(),"save reads back")
		game.restore_save_data(data)
		load_us.append(Time.get_ticks_usec()-l0)
	var j0: int=Time.get_ticks_usec()
	var _text: String=JSON.stringify(game.model.s)
	perf.stringify_us=Time.get_ticks_usec()-j0
	perf.save_us=stats(save_us)
	perf.load_us=stats(load_us)
	perf.save_bytes=size_bytes
	perf.save_limit_bytes=game.MAX_SAVE_BYTES
	perf.memory.after_save_load=memory_snapshot()
	game.queue_free()
	await process_frame

	budgets()
	var dir: String="user://perf"
	DirAccess.make_dir_recursive_absolute(dir)
	var f=FileAccess.open(dir+"/perf.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(perf,"\t"))
	f.close()
	print("PERFJSON ",JSON.stringify(perf))
	print("PERF ",JSON.stringify({"tick_us":perf.tick_us,"frame8_us":perf.frame8_us,"frame8_with_ghost_us":perf.frame8_with_ghost_us,"draw":perf.draw,"save_us":perf.save_us,"load_us":perf.load_us,"save_bytes":perf.save_bytes,"mem_static_peak_mb":perf.memory.after_save_load.static_peak_mb}))
	if failures.is_empty():
		print("PASS: mature 50-worker workshop full shift at 60x: tick mean %.0f us, p95 %.0f us, max %.0f us; 8-tick frame p95 %.0f us (with Ghost %.0f us); floor draw (headless CPU-side) default zoom p95 %.0f us, max zoom p95 %.0f us; save %.0f us / %d bytes, load %.0f us; peak static memory %.1f MB." % [
			perf.tick_us.mean,perf.tick_us.p95,perf.tick_us.max,perf.frame8_us.p95,perf.frame8_with_ghost_us.p95,perf.draw.default_zoom.p95,perf.draw.max_zoom.p95,
			perf.save_us.mean,perf.save_bytes,perf.load_us.mean,perf.memory.after_save_load.static_peak_mb])
	quit(1 if not failures.is_empty() else 0)

## Forced redraw of the whole floor through main.tscn. Each sample runs from the node's draw signal to a deferred
## call queued there, so it covers main._draw and not the headless frame pacing (about 16.7 ms) a frame wait adds.
func measure_draw(game) -> Dictionary:
	var out: Dictionary={}
	var mark: Dictionary={"start":0,"us":-1}
	var timer: Callable=func():
		mark.start=Time.get_ticks_usec()
		(func(): mark.us=Time.get_ticks_usec()-mark.start).call_deferred()
	game.draw.connect(timer)
	for entry in [["default_zoom",DEFAULT_ZOOM],["max_zoom",MAX_ZOOM]]:
		game.zoom=entry[1]
		game.queue_redraw()
		await process_frame
		var samples: Array=[]
		for i in DRAW_FRAMES:
			mark.us=-1
			game.queue_redraw()
			await process_frame
			await process_frame
			check(mark.us>=0,"the floor redraws when asked")
			samples.append(mark.us)
		var s: Dictionary=stats(samples)
		s.zoom=entry[1]
		out[entry[0]]=s
	game.draw.disconnect(timer)
	game.zoom=DEFAULT_ZOOM
	out.draw_calls_reported=int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	out.meaning="CPU-side canvas command cost only; no GPU time, no frame rate"
	return out

## The game running itself for 15 seconds (speed 0 is paused): the time from one frame to the next, as the player
## gets it.
func measure_frames(game, speed: int, detail: int) -> void:
	while not game.floor_3d.loading.is_empty(): await process_frame
	game.detail.set_automatic(detail==BY_ITSELF)
	if detail!=BY_ITSELF: game.detail.move(detail)
	game.speed=maxi(speed,1)
	game.running=speed>0
	for i in 30: await process_frame
	var samples: Array=[]
	var first: int=game.model.s.minute
	var last: int=Time.get_ticks_usec()
	var stop: int=last+15000000
	while Time.get_ticks_usec()<stop and (speed==0 or game.running):
		await process_frame
		var now: int=Time.get_ticks_usec()
		samples.append(now-last)
		last=now
	game.running=false
	var s: Dictionary=stats(samples)
	s.detail=detail
	s.detail_at_end=game.detail.level
	s.floor="3D" if game.floor_3d.on else "flat"
	s.draw_calls=int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	s.speed=speed
	s.minutes=game.model.s.minute-first
	perf.frames.append(s)

## Regression budgets. "baseline" is the slowest of four local runs of this suite on the reference machine
## (headless, other work running alongside, so the numbers are noisy by about 20%); "budget" is that baseline
## times a factor with clear headroom: 2x for means, p95 and sizes that are stable, 2.5x for single-sample maxima,
## 1.5x for the deterministic save size and memory. They catch order-of-magnitude regressions, not drift.
## Owner approved 2026-12-10: save size and memory baselines raised to 80000 bytes and 160 MB after feature growth.
## They are regression ceilings, not the 60 fps target: the baseline is currently far above 16.7 ms per
## frame at 60x, which the evidence file lists as the main hotspot.
## #47: thresholds are recorded per build. "editor" rows are the local runs above; "headless release" rows are the slowest
## of three headless Windows release-export runs of this suite in CI on main (0ac491f, d371b50, 35bf0f8, 2026-12-15,
## shared runner, Xeon Platinum 8370C, 4 logical CPUs, no GPU), same factors. -1 means not recorded for that build:
## release builds count no static memory, and the CI report did not print the Ghost frame. Web and rendered release
## builds have no recorded thresholds: they are reported, never held to another build's numbers.
## Owner decision 2026-12-17 (#1093): the editor build's peak static memory is mostly the transient of compiling every
## script at startup, not what a player's build uses, so it warns instead of failing. Release-build memory is measured
## from outside the engine and held to its own limits by harness/perf_release.py (MEMORY_LIMITS).
const EDITOR_WARNINGS=["peak static memory (MB)"]
const RELEASE_SOURCE="slowest of 3 CI headless Windows release runs on main 0ac491f, d371b50, 35bf0f8 (2026-12-15, Xeon 8370C, 4 CPUs, no GPU)"
func budgets() -> void:
	var build: String="editor" if OS.is_debug_build() else ("web release" if OS.has_feature("web") else ("headless release" if DisplayServer.get_name()=="headless" else "rendered release"))
	var table: Array=[ # name, measured, editor baseline, headless release baseline, factor
		["tick mean (us)",perf.tick_us.mean,6500.0,5200.0,2.0],
		["tick p95 (us)",perf.tick_us.p95,32000.0,9850.0,2.0],
		["tick max (us)",perf.tick_us.max,44500.0,21840.0,2.5],
		["8-tick frame p95 (us)",perf.frame8_us.p95,241500.0,52740.0,2.0],
		["8-tick frame with Ghost p95 (us)",perf.frame8_with_ghost_us.p95,GHOST_BASELINE,-1.0,2.0],
		["floor draw default zoom p95 (us)",perf.draw.default_zoom.p95,97000.0,17310.0,2.0],
		["floor draw max zoom p95 (us)",perf.draw.max_zoom.p95,89000.0,18820.0,2.0],
		["save mean (us)",perf.save_us.mean,181000.0,27980.0,2.0],
		["load mean (us)",perf.load_us.mean,92000.0,65610.0,2.0],
		["save size (bytes)",float(perf.save_bytes),80000.0,107602.0,1.5],
		# Re-based 2026-12-09 (owner decision): features had grown the peak to 205.7 MB, limit 225.
		# Re-based 2026-12-13 (owner decision): the Workshop visual overhaul raised the peak from 238.4 to 242.5 MB; baseline 166, limit 249.
		["peak static memory (MB)",perf.memory.after_save_load.static_peak_mb,166.0,-1.0,1.5]]
	var sources: Dictionary={"editor":"slowest of four local headless editor runs (see the comment above budgets())","headless release":RELEASE_SOURCE}
	perf.thresholds={"build":build,"source":sources.get(build,"none recorded for this build yet")}
	perf.budgets=[]
	for row in table:
		var baseline: float=row[2] if build=="editor" else (row[3] if build=="headless release" else -1.0)
		if baseline<0.0:
			perf.budgets.append({"name":row[0],"measured":row[1],"build":build,"budget":null})
			continue
		var limit: float=baseline*row[4]
		perf.budgets.append({"name":row[0],"measured":row[1],"build":build,"baseline":baseline,"factor":row[4],"budget":limit})
		if build=="editor" and row[0] in EDITOR_WARNINGS:
			if float(row[1])>limit: print("WARNING: %s %s: measured %s exceeds %s; not failed, see EDITOR_WARNINGS" % [build,row[0],str(row[1]),str(limit)])
			perf.budgets.back().warning=true
			continue
		check(float(row[1])<=limit,"%s budget %s: measured %s exceeds %s (baseline %s x %s)" % [build,row[0],str(row[1]),str(limit),str(baseline),str(row[4])])
	check(perf.save_bytes<1048576,"a mature-shift save stays under 1 MiB")
