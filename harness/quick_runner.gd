extends SceneTree
## Runs the suites named after "--" one after another in this process, for harness/quick.py.
const LIMIT_MS=60000

func _initialize() -> void: call_deferred("run")

func run() -> void:
	if not preload("res://game/automation_profile.gd").check(self): return
	for suite in OS.get_cmdline_user_args():
		print("QUICK BEGIN ",suite)
		var kept: Array[Node]=root.get_children()
		var script: GDScript=load("res://harness/runtime/quick/suites/"+suite)
		if script==null or not script.can_instantiate(): continue # no END line: it runs alone
		var node: Node=script.new()
		if not node.has_method("run"): # starts in its own way: it runs alone
			node.free()
			continue
		root.add_child(node)
		var ended: Array[int]=[]
		node.connect("finished",func(code: int) -> void: ended.append(code),CONNECT_ONE_SHOT)
		var started: int=Time.get_ticks_msec()
		node.call("run")
		while ended.is_empty() and Time.get_ticks_msec()-started<LIMIT_MS: await process_frame
		for child in root.get_children():
			if child not in kept: child.queue_free()
		await process_frame
		await process_frame
		# The next suite starts like a new process would: no files, no pause, English.
		clear("user://")
		paused=false
		Engine.time_scale=1.0
		root.size=Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),ProjectSettings.get_setting("display/window/size/viewport_height"))
		TranslationServer.set_locale("en")
		if not ended.is_empty(): print("QUICK END ",ended[0])
	quit()

## Only ever the throw-away profile: check() above refuses any other.
func clear(folder: String) -> void:
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if child=="logs": continue
		clear(folder.path_join(child))
		DirAccess.remove_absolute(folder.path_join(child))
