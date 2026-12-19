extends SceneTree
## Probe (not part of verify): saves PNG frames of a running workshop case for README clips and screenshots.
## Needs a real renderer and an isolated profile (set all five roots per CONTRIBUTING.md), because the game autosaves. Run with
## --fixed-fps 30 so every saved frame advances the game by exactly 1/30 s, whatever the disk speed:
## godot --path . --fixed-fps 30 --resolution 1920x1200 --script res://harness/probes/readme_media.gd -- <out dir> <shot json>
## The shot file holds: case (Training file, or @business:N / @sandbox:N), warmup (minutes, run off camera), speed, frames,
## optional zoom (0.7-1.5) with from/to tiles to centre and pan across, rotate (quarter turns),
## view (floor overlay index) and steps: [{"at": frame, "do": "expression on main"}], e.g.
## {"at": 60, "do": "open_people(2)"} or {"at": 90, "do": "self.hud_panels.open_business()"}.
## Optional save: [frame, ...] saves only those frames, for screenshots. The step "@close" closes open dialogs.
## Every simulated minute is audited for physical integrity; the counts are printed as AUDIT.
const Placement=preload("res://game/sim/site_placement.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
var main: Node
var audit_minute: int=-1
var audit_counts: Dictionary={}
var audit_samples: Array=[]

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func run() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	var out_dir: String=args[0]
	var shot: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var frames: int=int(shot.frames)
	var zoom: float=float(shot.get("zoom",0.0))
	var from: Vector2=Vector2(shot.get("from",[0,0])[0],shot.get("from",[0,0])[1])
	var to: Vector2=Vector2(shot.get("to",shot.get("from",[0,0]))[0],shot.get("to",shot.get("from",[0,0]))[1])
	var steps: Array=shot.get("steps",[])
	var save: Array=shot.get("save",[]).map(func(at): return int(at))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main=load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var error: String=""
	if str(shot.case).begins_with("@"):
		# "@business:N" or "@sandbox:N" opens a campaign or sandbox business at origin N instead of a case.
		main.launch_business(int(str(shot.case).get_slice(":",1)),str(shot.case).begins_with("@sandbox"))
		main.shell.enter_session()
	else: error=main.start_workplace_case(FileAccess.get_file_as_string("res://Training/"+shot.case))
	if not error.is_empty():
		push_error(error)
		quit(1)
		return
	for turn in int(shot.get("rotate",0)): main.rotate_camera(1)
	if shot.has("view"): main.set_floor_view(int(shot.view))
	# Warm up off camera so the floor is busy when the capture starts.
	for minute in int(shot.get("warmup",0)):
		main.model.tick()
		if main.ghost!=null: main.ghost.tick()
		audit()
	main.refresh()
	main.set_speed(int(shot.get("speed",2)))
	if bool(shot.get("run",true)): main.toggle_run()
	for i in frames:
		for step in steps:
			if int(step.at)==i: act(str(step.do))
		if zoom>0.0:
			main.zoom=clampf(zoom,0.7,1.5)
			main.pan+=Vector2(720,470)-main.floor_camera.iso(from.lerp(to,float(i)/maxf(1.0,frames-1)))
			main.queue_redraw()
		await RenderingServer.frame_post_draw
		audit()
		if save.is_empty() or save.has(i): root.get_texture().get_image().save_png(out_dir.path_join("f%04d.png" % i))
	print("AUDIT ",JSON.stringify(audit_counts)," SAMPLES ",JSON.stringify(audit_samples))
	print("WROTE %d frames to %s at minute %d" % [frames,out_dir,main.model.s.minute])
	quit(0)

func act(source: String) -> void:
	if source=="@close":
		for window in root.find_children("*","Window",true,false):
			if window.visible: window.hide()
		return
	var expression:=Expression.new()
	if expression.parse(source)!=OK:
		push_error("Shot step does not parse: "+source)
		return
	expression.execute([],main)
	if expression.has_execute_failed(): push_error("Shot step failed: "+source)

## Counts tiles that no person or vehicle should stand on, jumps of more than one tile, steps through
## room walls, and people or vehicles sharing a tile, once per simulated minute.
func audit() -> void:
	var model=main.model
	if model.s.minute==audit_minute: return
	audit_minute=model.s.minute
	var solid: Dictionary=model.belt_occupancy().duplicate()
	for station in model.s.stations:
		for tile in model.station_cells(station): solid[tile]=true
	var objects: Dictionary=Placement.obstacles(model.s)
	var restricted: Dictionary=Safety.restricted_tiles(model.s)
	var people: Dictionary={}
	for w in model.s.workers:
		var here: Vector2i=model.cell_vec(w.cell)
		var before: Vector2i=model.cell_vec(w.get("previous",w.cell))
		if not model.floor_has(here): note("worker_off_floor",w.name,here)
		if solid.has(here): note("worker_in_machine_or_belt",w.name,here)
		if objects.has(here): note("worker_in_placed_object",w.name,here)
		if restricted.has(here) and here!=before: note("worker_entered_restricted",w.name,here)
		if absi(here.x-before.x)+absi(here.y-before.y)>1: note("worker_jump",w.name,here)
		elif here!=before and not model.walking_step_allowed(before,here): note("worker_through_wall",w.name,here)
		people[here]=people.get(here,0)+1
	for tile in people:
		if people[tile]>1: note("workers_sharing_tile","x%d" % people[tile],tile)
	if model.s.has("fleet"):
		var vehicles: Dictionary={}
		for unit in model.s.fleet.units:
			var here: Vector2i=model.cell_vec(unit.cell)
			if solid.has(here) or objects.has(here): note("vehicle_in_obstacle",unit.name,here)
			if vehicles.has(here): note("vehicles_sharing_tile",unit.name,here)
			if people.has(here) and int(unit.get("operator",-1))<0: note("vehicle_on_person_unmanned",unit.name,here)
			elif people.get(here,0)>1: note("vehicle_on_other_person",unit.name,here)
			vehicles[here]=true

func note(kind: String, who: String, tile: Vector2i) -> void:
	audit_counts[kind]=int(audit_counts.get(kind,0))+1
	if audit_samples.size()<12: audit_samples.append([audit_minute,kind,who,[tile.x,tile.y]])
