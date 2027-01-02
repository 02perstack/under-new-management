extends SceneTree
## #2158, not part of verify: the three compared screens (title, floor, shift report) at one size, seed, language
## and text size, with the fonts the project ships. Needs a real renderer and an isolated profile:
## Set all five profile roots per CONTRIBUTING.md, then run:
## godot --path . --fixed-fps 30 --script harness/probes/visual_shots.gd -- <out dir>
## Then compare with: python -m harness.visual compare <out dir>
const Scenario=preload("res://game/sim/scenario_io.gd")
const TestCase=preload("res://tests/test_case.gd")
const SIZE=Vector2i(1440,900)
const SCREENS=["title","floor","report"]
var game: Node
var out: String

func _initialize() -> void:
	if TestCase.isolated_profile(self): call_deferred("run")

func settle(frames: int=60) -> void:
	for frame in frames: await process_frame

## Ends the capture without capture.json, and harness/visual.py does not compare pictures without it.
func stop(why: String) -> void:
	printerr("NO CAPTURE: ",why)
	quit(1)

func shot(name: String) -> bool:
	game.queue_redraw()
	await settle()
	if TranslationServer.get_locale()!="en":
		stop("%s is in the language %s, not en." % [name,TranslationServer.get_locale()])
		return false
	if DisplayServer.get_name()=="headless": # no frame is ever drawn, so the next line would wait for ever
		stop("%s needs a real renderer, not --headless." % name)
		return false
	await RenderingServer.frame_post_draw
	var picture: Image=root.get_texture().get_image()
	if picture==null or picture.is_empty() or picture.get_size()!=SIZE:
		stop("%s is %s, not %s. The screen needs room for the window." % [name,"empty" if picture==null or picture.is_empty() else str(picture.get_size()),SIZE])
		return false
	var error: int=picture.save_png(out.path_join(name+".png"))
	if error!=OK:
		stop("%s.png could not be written: %s." % [name,error_string(error)])
		return false
	print("SHOT ",name)
	return true

func run() -> void:
	out=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	# What an earlier capture left here must not pass as this one.
	for old in SCREENS.map(func(screen): return screen+".png")+["capture.json"]:
		var path: String=out.path_join(old)
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK: return stop("The old %s could not be deleted." % old)
	var revision: Array=[]
	if OS.execute("git",["-C",ProjectSettings.globalize_path("res://"),"describe","--always","--dirty","--exclude=*","--abbrev=40"],revision)!=0: return stop("git does not say which revision this is.")
	seed(2158)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	# Only now: when it starts, the shell applies the saved or the system's language, text size and window size.
	game.shell.settings.clear()
	game.shell.settings.set_value("accessibility","locale","en")
	game.shell.apply_settings()
	root.size=SIZE
	game.reduced_motion=true
	if not await shot("title"): return
	game.shell.enter_session()
	var state: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).model.s
	game.restore_save_data({"current":state,"ghost":null,"opening_shift":{},"guide_progress":{}})
	game.shell.enter_session()
	for minute in 240: game.model.tick()
	game.refresh()
	if not await shot("floor"): return
	game.show_report()
	if not await shot("report"): return
	var file:=FileAccess.open(out.path_join("capture.json"),FileAccess.WRITE)
	if file==null: return stop("capture.json could not be written.")
	file.store_string(JSON.stringify({"revision":str(revision[0]).strip_edges(),"engine":Engine.get_version_info().string,"renderer":"%s, %s" % [RenderingServer.get_current_rendering_method(),RenderingServer.get_current_rendering_driver_name()]}))
	file.close()
	quit(0)
