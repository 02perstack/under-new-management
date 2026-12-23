extends SceneTree
## Probe (not part of verify) for #1354: runs a floor at a fast speed in a real window and prints how long the picture
## ever stood still while the clock moved. Needs an isolated profile (all five roots, see CONTRIBUTING.md):
## godot --path . --script res://harness/probes/repaint_gap.gd -- <Training file or @business:N> <speed> <seconds>
var main: Node
var drawn: Array[int]=[]

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func run() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	main=load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	if args[0].begins_with("@business"): main.launch_business(int(args[0].get_slice(":",1)))
	else:
		var problem=main.start_workplace_case(FileAccess.get_file_as_string("res://Training/"+args[0]))
		if problem is String and not problem.is_empty(): print("CASE ",problem)
	main.shell.enter_session()
	for i in 10: await process_frame
	main.draw.connect(func(): drawn.append(Time.get_ticks_msec()))
	main.speed=float(args[1])
	main.running=true
	var began: int=Time.get_ticks_msec()
	var first_minute: int=int(main.model.s.minute)
	var frames: int=0
	var pauses: int=0
	var worst_frame: int=0
	var worst_gap: int=0
	var worst_minutes: int=0
	var last: int=began
	var drawn_at: int=began
	var drawn_minute: int=first_minute
	var count: int=0
	while Time.get_ticks_msec()-began<int(args[2])*1000:
		await process_frame
		var now: int=Time.get_ticks_msec()
		frames+=1
		worst_frame=maxi(worst_frame,now-last)
		last=now
		if drawn.size()>count:
			count=drawn.size()
			worst_gap=maxi(worst_gap,int(drawn[-1])-drawn_at)
			worst_minutes=maxi(worst_minutes,int(main.model.s.minute)-drawn_minute)
			drawn_at=drawn[-1]
			drawn_minute=int(main.model.s.minute)
		if main.session_ended(): break
		if not main.running: # an alert paused the clock, as it would for a player
			pauses+=1
			main.running=true
	var seconds: float=(Time.get_ticks_msec()-began)/1000.0
	print("REPAINT ",JSON.stringify({"case":args[0],"speed":int(args[1]),"seconds":snappedf(seconds,0.1),"minutes":int(main.model.s.minute)-first_minute,"fps":snappedf(frames/seconds,0.1),
		"floor_pictures_per_second":snappedf(count/seconds,0.1),"longest_still_ms":worst_gap,"most_minutes_between_pictures":worst_minutes,"longest_frame_ms":worst_frame,"alert_pauses":pauses}))
	quit(0)
