extends SceneTree
## Probe (not part of verify): #61 redraws the title backdrop from the game's own floor renderer, so the title
## and the floor share one art style. Needs a real renderer and an isolated profile under harness/runtime:
## Set all five profile roots per CONTRIBUTING.md, then run:
## godot --path . --script harness/probes/title_art.gd
## Writes harness/runtime/title_capture.webp (a capture only; the shipped backdrop is Art/Menu/backdrop.webp from harness/art_source/brand.py).
const Scenario=preload("res://game/sim/scenario_io.gd")
const TestCase=preload("res://tests/test_case.gd")
const SIZE=Vector2i(1672,941)

func _initialize() -> void:
	if TestCase.isolated_profile(self): call_deferred("run")

func settle(frames: int=10) -> void:
	for frame in frames: await process_frame

func run() -> void:
	root.size=SIZE
	var game: Node=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restore_save_data({"current":Scenario.parse(FileAccess.get_file_as_string("res://Training/first-shift-away.json")).model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
	game.shell.enter_session()
	for minute in 30: game.model.tick()
	# Staged for the picture: a finished order waiting at the dock and the owner out of shot.
	game.model.s.jobs[game.model.s.jobs.size()-1].status="Ready to dispatch"
	game.owner_pos=Vector2(-99,-99)
	game.running=false
	game.reduced_motion=true
	game.selected_station=-1
	game.selected_worker=-1
	game.selected_item=-1
	for child in game.get_children():
		if child is CanvasItem and child!=game.floor_backdrop: child.visible=false
		elif child is CanvasLayer or child is Window: child.visible=false
	game.zoom=1.7
	game.pan=Vector2.ZERO
	await settle()
	# Centre the building in the right two thirds, leaving the left for the logo and menu.
	var middle: Vector2=game.iso(Vector2(game.model.site_width(),game.model.site_height())*0.5)
	game.pan=Vector2(game.size.x*0.64,game.size.y*0.52)-middle
	game.queue_redraw()
	game.floor_backdrop.queue_redraw()
	# Worker names fade out once nothing is hovered or selected.
	await create_timer(4.0).timeout
	game.queue_redraw()
	await settle()
	await RenderingServer.frame_post_draw
	var image: Image=root.get_texture().get_image()
	image.save_webp(ProjectSettings.globalize_path("res://harness/runtime/title_capture.webp"),true,0.9)
	print("TITLE ART ",image.get_size())
	quit(0)
