extends SceneTree
## Fast path for pull requests that change only Training/modules/*.json (and docs/): runs the game's own module
## checker on each named file. Usage: godot --headless --path . --script res://.github/scripts/check_modules.gd -- FILE...

const Module=preload("res://game/sim/method_module.gd")

func _init() -> void:
	var files: PackedStringArray=OS.get_cmdline_user_args()
	var failed: int=0
	if files.is_empty():
		print("FAIL: no module files named")
		quit(1)
		return
	for file in files:
		var loaded: Dictionary=Module.load_file("res://"+file)
		if loaded.has("error"):
			print("FAIL: %s: %s" % [file, loaded.error])
			failed+=1
		else:
			print("PASS: %s loads and passes the module checker" % file)
	quit(1 if failed>0 else 0)
