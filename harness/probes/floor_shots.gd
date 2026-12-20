extends SceneTree
## Probe (not part of verify): the 50-worker floor at fixed moments and cameras, to compare two revisions pixel by
## pixel. Needs a real renderer and an isolated profile:
## Set all five profile roots per CONTRIBUTING.md, then run:
## godot --path . --script harness/probes/floor_shots.gd -- <out dir>
const Scenario=preload("res://game/sim/scenario_io.gd")
const TestCase=preload("res://tests/test_case.gd")
var game: Node
var out: String

func _initialize() -> void:
	if TestCase.isolated_profile(self): call_deferred("run")

func settle(frames: int=6) -> void:
	for frame in frames: await process_frame

func shot(name: String) -> void:
	game.queue_redraw()
	await settle()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
	print("SHOT ",name)

func run() -> void:
	out=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.reset_shift(false)
	game.shell.enter_session()
	var state: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).model.s
	game.restore_save_data({"current":state,"ghost":null,"opening_shift":{},"guide_progress":{}})
	for i in 240: game.model.tick()
	game.reduced_motion=true
	game.refresh()
	await settle(60)
	await shot("default")
	game.zoom_camera(0.6)
	await shot("zoomed")
	game.rotate_camera(1)
	await shot("turned")
	game.zoom_camera(-1.2)
	game.selected_station=0
	game.selected_worker=0
	game.keyboard_floor=true
	game.refresh()
	await shot("selected")
	game.keyboard_floor=false
	game.build_mode=true
	game.refresh()
	await shot("build")
	quit(0)
