extends SceneTree
## Probe (not part of verify): real-window screenshots for #62 (labels, drawers), #43 (dense Build) and #40 (the five
## machine states at one camera and zoom). Needs a real renderer and an isolated profile under harness/runtime:
## Set all five profile roots per CONTRIBUTING.md, then run:
## godot --path . --script harness/probes/ui_evidence.gd -- <out dir>
const Scenario=preload("res://game/sim/scenario_io.gd")
const TestCase=preload("res://tests/test_case.gd")
const WINDOWS=[Vector2i(640,360),Vector2i(800,600),Vector2i(960,600),Vector2i(1440,900)]
var game: Node
var out: String

func _initialize() -> void:
	if TestCase.isolated_profile(self): call_deferred("run")

func settle(frames: int=8) -> void:
	for frame in frames: await process_frame

func shot(name: String) -> Image:
	game.queue_redraw()
	await settle()
	await RenderingServer.frame_post_draw
	var image: Image=root.get_texture().get_image()
	if not name.is_empty():
		image.save_png(out.path_join(name+".png"))
		print("SHOT ",name," ",image.get_size())
	return image

func run() -> void:
	out=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.enter_session()
	for large in [false,true]:
		game.shell.change_setting("accessibility","floor_text",large)
		game.shell.enter_session()
		for window in WINDOWS:
			var tag: String="%dx%d%s" % [window.x,window.y,"-large" if large else ""]
			root.size=window
			game.restore_save_data({"current":Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
			game.shell.enter_session()
			game.set_build_mode(true)
			game.placement_tool.open_family(1)
			await shot("build-"+tag)
			game.set_build_mode(false)
			game.cancel_tool()
			game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json"))
			game.shell.enter_session()
			var model=game.model
			for index in model.s.stations.size():
				if str(model.s.stations[index].get("name",""))=="Assembly bench": game.selected_station=index
			var at: Vector2i=model.service_cell(game.selected_station)
			model.s.workers[0].cell=[at.x,at.y]
			model.s.jobs[0].status="Waiting"
			model.s.jobs[0].stage=model.s.stations[game.selected_station].kind
			game.selected_worker=0
			game.floor_signals.seen.clear()
			await shot("labels-"+tag)
			game.selected_worker=-1
			game.open_floor_drawer("orders")
			game.hud_panels.open_business()
			await shot("business-"+tag)
			game.business_panel.hide()
	game.shell.change_setting("accessibility","floor_text",false)
	game.shell.enter_session()
	await machine_states()
	quit(0)

## One station, one camera: the model is set to each state and the same rectangle is cut out.
func machine_states() -> void:
	root.size=Vector2i(1440,900)
	game.reset_shift(false)
	game.shell.enter_session()
	game.reduced_motion=true
	game.zoom=1.25
	var station: Dictionary=game.model.s.stations[0]
	var clean: Dictionary=station.duplicate(true)
	var states: Array=[{},{"busy":0},{"stop_work":true},{"broken":true},{"service_left":5}]
	var strip: Image
	for index in states.size():
		station.clear()
		station.merge(clean.duplicate(true))
		station.merge(states[index],true)
		if int(station.busy)>=0:
			game.model.s.workers[0].task="Processing"
			game.model.s.workers[0].job=0
			game.model.s.workers[0].remaining=5
		var image: Image=await shot("")
		var scale: float=image.get_width()/root.get_visible_rect().size.x
		var centre: Vector2=game.iso(Vector2(station.cell[0],station.cell[1]))*scale
		var area:=Rect2i(Vector2i(centre)-Vector2i(80,110),Vector2i(160,170))
		if strip==null: strip=Image.create(area.size.x*states.size(),area.size.y,false,image.get_format())
		strip.blit_rect(image,area,Vector2i(area.size.x*index,0))
		print("STATE ",game.floor_painter.machine_state(0))
	strip.save_png(out.path_join("machine-states.png"))
