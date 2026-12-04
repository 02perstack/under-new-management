extends SceneTree
## Probe (not part of verify): saves PNG frames of a running workshop case for README clips and screenshots.
## Needs a real renderer and an isolated profile (set APPDATA), because the game autosaves:
## godot --path . --script res://harness/probes/readme_media.gd -- <out dir> <case json> <speed> <frames> <every> \
##     [warmup minutes] [zoom 0.7-1.5] [from x] [from y] [to x] [to y]
## With a zoom, the camera centres on the "from" tile and pans to the "to" tile across the capture.
var main: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	var out_dir: String=args[0]
	var speed: int=int(args[2])
	var frames: int=int(args[3])
	var every: int=int(args[4])
	var warmup: int=int(args[5]) if args.size()>5 else 0
	var zoom: float=float(args[6]) if args.size()>6 else 0.0
	var from: Vector2=Vector2(float(args[7]),float(args[8])) if args.size()>8 else Vector2.ZERO
	var to: Vector2=Vector2(float(args[9]),float(args[10])) if args.size()>10 else from
	DirAccess.make_dir_recursive_absolute(out_dir)
	main=load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var error: String=main.start_workplace_case(FileAccess.get_file_as_string("res://Training/"+args[1]))
	if not error.is_empty():
		push_error(error)
		quit(1)
		return
	# Warm up off camera so the floor is busy when the capture starts.
	for minute in warmup:
		main.model.tick()
		if main.ghost!=null: main.ghost.tick()
	main.refresh()
	main.set_speed(speed)
	main.running=true
	var total: int=frames*every
	for i in total:
		if zoom>0.0:
			main.zoom=clampf(zoom,0.7,1.5)
			main.pan+=Vector2(720,470)-main.floor_camera.iso(from.lerp(to,float(i)/maxf(1.0,total-1)))
			main.queue_redraw()
		await RenderingServer.frame_post_draw
		if i%every==0:
			root.get_texture().get_image().save_png(out_dir.path_join("f%04d.png" % (i/every)))
	print("WROTE %d frames to %s at minute %d" % [frames,out_dir,main.model.s.minute])
	quit(0)
