extends SceneTree
## #2158, not part of verify: the three compared screens (title, floor, shift report) at one size, seed, language
## and text size, with the fonts the project ships. Needs a real renderer and an isolated profile:
## Set all five profile roots per CONTRIBUTING.md, then run:
## godot --path . --fixed-fps 30 --script harness/probes/visual_shots.gd -- <out dir>
## Then compare with: python -m harness.visual compare <out dir>
const Scenario=preload("res://game/sim/scenario_io.gd")
const TestCase=preload("res://tests/test_case.gd")
const SIZE=Vector2i(1440,900)
var game: Node
var out: String

func _initialize() -> void:
	if TestCase.isolated_profile(self): call_deferred("run")

func settle(frames: int=60) -> void:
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
	seed(2158)
	TranslationServer.set_locale("en")
	root.size=SIZE
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.reduced_motion=true
	await shot("title")
	game.shell.enter_session()
	var state: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).model.s
	game.restore_save_data({"current":state,"ghost":null,"opening_shift":{},"guide_progress":{}})
	game.shell.enter_session()
	for minute in 240: game.model.tick()
	game.refresh()
	await shot("floor")
	game.show_report()
	await shot("report")
	quit(0)
