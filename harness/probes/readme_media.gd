extends SceneTree
## Probe (not part of verify): saves PNG frames of a running workshop case for README clips and screenshots.
## Needs a real renderer and an isolated profile (set APPDATA), because the game autosaves:
## godot --path . --script res://harness/probes/readme_media.gd -- <out dir> <case json> <speed> <frames> <every>
var main: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	var out_dir: String=args[0]
	var speed: int=int(args[2])
	var frames: int=int(args[3])
	var every: int=int(args[4])
	DirAccess.make_dir_recursive_absolute(out_dir)
	main=load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var error: String=main.start_workplace_case(FileAccess.get_file_as_string("res://Training/"+args[1]))
	if not error.is_empty():
		push_error(error)
		quit(1)
		return
	main.set_speed(speed)
	main.running=true
	for i in frames*every:
		await RenderingServer.frame_post_draw
		if i%every==0:
			root.get_texture().get_image().save_png(out_dir.path_join("f%04d.png" % (i/every)))
	print("WROTE %d frames to %s at minute %d" % [frames,out_dir,main.model.s.minute])
	quit(0)
