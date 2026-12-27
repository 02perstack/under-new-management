extends Node
## The realistic pictures for a browser build. They would triple the first download, so a zip with them lies beside the game
## (harness/real_pack.py) and is fetched once, when somebody chooses them. The browser keeps it with the saves.
## The zip is named after the picture list in the game, so a newer game never uses older pictures.
const RealArt=preload("res://game/render/real_art.gd")

signal progress(done: int, total: int)
signal finished(ok: bool)

static func file_name() -> String:
	return "real-floor-%s.zip" % FileAccess.get_md5(RealArt.LIST).left(12)

static func offered() -> bool:
	return OS.has_feature("web") and not RealArt.available() and FileAccess.file_exists(RealArt.LIST)

## Adds a zip fetched earlier to the game's files; one of an older version or one that broke off is removed. True when the pictures are there.
static func mount(folder: String="user://") -> bool:
	if RealArt.available(): return true
	for name in DirAccess.get_files_at(folder):
		if name.begins_with("real-floor-") and name!=file_name(): DirAccess.remove_absolute(folder.path_join(name))
	var path:=folder.path_join(file_name())
	if not FileAccess.file_exists(path): return false
	if ProjectSettings.load_resource_pack(path,false) and RealArt.available(): return true
	DirAccess.remove_absolute(path)
	return false

var request: HTTPRequest

func fetch(url: String="") -> void:
	if url.is_empty(): url=str(JavaScriptBridge.eval("new URL('%s',document.baseURI).href" % file_name()))
	request=HTTPRequest.new()
	request.download_file="user://"+file_name()
	add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers, _body):
		var ok:=result==HTTPRequest.RESULT_SUCCESS and code==200 and mount()
		if not ok: DirAccess.remove_absolute(request.download_file)
		finished.emit(ok)
		queue_free())
	if request.request(url)!=OK:
		finished.emit(false)
		queue_free()

func _process(_delta: float) -> void:
	if request!=null: progress.emit(request.get_downloaded_bytes(),request.get_body_size())
