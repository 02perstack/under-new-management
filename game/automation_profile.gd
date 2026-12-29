extends RefCounted
## PX-098: ensure the actual Godot save path belongs to this automated run.
const KEYS=["APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"]

static func normalized(path: String) -> String:
	var cleaned: String=path.replace("\\","/").simplify_path().trim_suffix("/")
	return cleaned.to_lower() if OS.get_name()=="Windows" else cleaned

static func permits(runtime: String, env: Dictionary, user_dir: String) -> bool:
	var base:=normalized(runtime)
	if not base.is_absolute_path() or not base.ends_with("/harness/runtime"): return false
	for key in KEYS:
		if not normalized(env.get(key,"")).begins_with(base+"/"): return false
	var data_key: String="APPDATA" if OS.get_name()=="Windows" else "XDG_DATA_HOME"
	return normalized(user_dir).begins_with(normalized(env[data_key])+"/")

## Do not follow a link out of the checkout through runtime or a nested profile folder.
static func direct_path(runtime: String, path: String) -> bool:
	var base:=runtime.get_base_dir().get_base_dir()
	var current:=path.replace("\\","/").simplify_path().trim_suffix("/")
	while normalized(current)!=normalized(base):
		var parent:=current.get_base_dir()
		if parent==current or parent.is_empty(): return false
		var directory:=DirAccess.open(parent)
		if directory!=null and directory.is_link(current.get_file()): return false
		current=parent
	return true

static func check(tree: SceneTree) -> bool:
	var runtime:=ProjectSettings.globalize_path("res://harness/runtime")
	if not OS.has_feature("editor"):
		# artifacts.py extracts to harness/runtime/<temporary directory>/<session folder>.
		runtime=OS.get_executable_path().get_base_dir().get_base_dir().get_base_dir()
	var env: Dictionary={}
	for key in KEYS: env[key]=OS.get_environment(key)
	var user_dir:=OS.get_user_data_dir()
	if permits(runtime,env,user_dir) and direct_path(runtime,user_dir):
		var safe:=true
		for key in KEYS:
			if not direct_path(runtime,env[key]): safe=false
		if safe: return true
	printerr("FAIL: refusing automated play outside an isolated profile. Run a test suite with python -m harness suite NAME, which isolates it, or set all five profile roots under harness/runtime.")
	tree.quit(1)
	return false
