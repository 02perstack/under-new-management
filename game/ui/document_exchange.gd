extends Node

const Localization=preload("res://game/ui/localization.gd")
const PICTURE_TOO_LARGE="Choose a local PNG or JPEG under 8 MiB."

var result: Callable
var max_bytes: int
var browser_dialog
var browser_previous_focus
var browser_picker
var browser_reader
var browser_callbacks: Array=[]
var csv: bool=false
var picture: bool=false

static func open_json(parent: Node, limit: int, callback: Callable) -> void:
	var exchange=new()
	exchange.result=callback
	exchange.max_bytes=limit
	parent.add_child(exchange)
	if OS.has_feature("web"):
		exchange.open_browser()
	else:
		exchange.open_desktop(false)

## #1953, browser only: a PNG or JPEG as {"name","bytes"}. The page reads it in place; it is sent nowhere.
static func open_picture(parent: Node, limit: int, callback: Callable) -> void:
	var exchange=new()
	exchange.picture=true
	exchange.result=callback
	exchange.max_bytes=limit
	parent.add_child(exchange)
	exchange.open_browser()

## Calls `answer` with whether the file at `path` will still be there next time. A browser copies files to its storage
## after the frame, where a full or blocked storage fails without a word, so that storage is looked into (#1948).
static func when_kept(tree: SceneTree, path: String, answer: Callable) -> void:
	if not OS.has_feature("web"):
		answer.call(FileAccess.file_exists(path))
		return
	if not OS.is_userfs_persistent():
		answer.call(false)
		return
	await tree.create_timer(4.0,true,false,true).timeout
	JavaScriptBridge.eval(KEPT_JS,true)
	var held: Array=[]
	held.append(JavaScriptBridge.create_callback(func(said: Array):
		held.clear()
		if answer.is_valid(): answer.call(said[0]==true))) # the page that asked may be closed
	JavaScriptBridge.get_interface("window").unmKept("/"+path.trim_prefix("user://"),held[0])

const KEPT_JS="""window.unmKept = function (name, answer) {
  var no = function () { answer(false); };
  try {
    var open = indexedDB.open('/userfs');
    open.onerror = no;
    open.onsuccess = function () {
      try {
        var keys = open.result.transaction('FILE_DATA').objectStore('FILE_DATA').getAllKeys();
        keys.onerror = no;
        keys.onsuccess = function () {
          open.result.close();
          answer(keys.result.some(function (key) { return String(key).endsWith(name); }));
        };
      } catch (error) { no(); }
    };
  } catch (error) { no(); }
};"""

## Desktop only: a browser gives no folder. `callback` gets the path.
static func open_folder(parent: Node, callback: Callable) -> void:
	var dialog=FileDialog.new()
	dialog.name="FolderPicker"
	dialog.title=Localization.t("Choose a folder")
	dialog.file_mode=FileDialog.FILE_MODE_OPEN_DIR
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog=DisplayServer.get_name()!="headless"
	parent.add_child(dialog)
	dialog.dir_selected.connect(func(path: String):
		dialog.queue_free()
		callback.call(path))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(760,480))

static func save_json(parent: Node, filename: String, text: String, callback: Callable) -> void:
	save_text(parent,filename,text,callback)

## Saves text under a name; `csv` swaps the file type of the dialog and download (#140).
static func save_text(parent: Node, filename: String, text: String, callback: Callable, csv: bool=false) -> void:
	if OS.has_feature("web"):
		var mime: String="text/html" if filename.ends_with(".html") else ("text/csv" if csv else ("text/markdown" if filename.ends_with(".md") else "application/json"))
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(),filename,mime)
		callback.call({"saved":true})
		return
	var exchange=new()
	exchange.csv=csv
	exchange.result=callback
	parent.add_child(exchange)
	exchange.open_desktop(true,filename,text)

func open_desktop(save: bool, filename: String="", text: String="") -> void:
	var dialog=FileDialog.new()
	dialog.title=(Localization.t("Save CSV") if csv else Localization.t("Save JSON")) if save else Localization.t("Open JSON")
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog=DisplayServer.get_name()!="headless"
	dialog.filters=PackedStringArray(["*.csv ; CSV files"] if csv else ["*.json ; JSON files"])
	if save and filename.ends_with(".html"):
		dialog.title="Save printable page"
		dialog.filters=PackedStringArray(["*.html ; Web pages"])
	elif save and filename.ends_with(".md"):
		dialog.title=Localization.t("Save text file")
		dialog.filters=PackedStringArray(["*.md ; Text files"])
	add_child(dialog)
	if save:
		dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS) # not the folder of the program (T-059)
		dialog.current_file=filename
		dialog.file_selected.connect(func(path: String): finish(write_text(path,text)))
	else:
		dialog.file_selected.connect(func(path: String): finish(read_text(path,max_bytes)))
	dialog.canceled.connect(queue_free)
	dialog.close_requested.connect(queue_free)
	dialog.popup_centered(Vector2i(760,480))

func open_browser() -> void:
	var document=JavaScriptBridge.get_interface("document")
	if document==null:
		finish({"error":Localization.t("The browser file picker is unavailable." if picture else "The browser file picker is unavailable. Paste JSON into the text box.")})
		return
	browser_previous_focus=document.activeElement
	browser_dialog=document.createElement("dialog")
	var caption: String=Localization.t("Load PNG or JPEG" if picture else "Open JSON file")
	browser_dialog.setAttribute("aria-label",caption)
	browser_dialog.setAttribute("style","background:#12252b;color:#edf5f2;border:1px solid #6ad1bc;border-radius:12px;padding:24px;font:16px system-ui;max-width:calc(100vw - 64px)")
	var heading=document.createElement("h2")
	heading.textContent=caption
	browser_dialog.appendChild(heading)
	browser_picker=document.createElement("input")
	browser_picker.type="file"
	browser_picker.accept=".png,.jpg,.jpeg,image/png,image/jpeg" if picture else ".json,application/json"
	browser_picker.setAttribute("aria-label",caption if picture else Localization.t("Choose a JSON file"))
	browser_dialog.appendChild(browser_picker)
	var close=document.createElement("button")
	close.type="button"
	close.textContent=Localization.t("Cancel")
	close.setAttribute("style","margin:12px 0 0;padding:8px 14px;display:block")
	browser_dialog.appendChild(close)
	var change=JavaScriptBridge.create_callback(read_browser_selection)
	var cancel=JavaScriptBridge.create_callback(cancel_browser_selection)
	browser_callbacks=[change,cancel]
	browser_picker.addEventListener("change",change)
	browser_dialog.addEventListener("cancel",cancel)
	close.addEventListener("click",cancel)
	document.body.appendChild(browser_dialog)
	browser_dialog.showModal()
	browser_picker.focus()

func read_browser_selection(_args: Array) -> void:
	var file=browser_picker.files.item(0)
	if file==null:
		queue_free()
		return
	if file.size>max_bytes:
		finish({"error":PICTURE_TOO_LARGE if picture else Localization.f("File exceeds the %d-byte import limit.",[max_bytes])})
		return
	browser_reader=JavaScriptBridge.create_object("FileReader")
	var on_load=JavaScriptBridge.create_callback(finish_browser_read)
	var on_error=JavaScriptBridge.create_callback(fail_browser_read)
	browser_callbacks.append_array([on_load,on_error])
	browser_reader.addEventListener("load",on_load)
	browser_reader.addEventListener("error",on_error)
	if picture: browser_reader.readAsArrayBuffer(file)
	else: browser_reader.readAsText(file,"utf-8")

func finish_browser_read(_args: Array) -> void:
	if picture:
		finish({"name":str(browser_picker.files.item(0).name),"bytes":JavaScriptBridge.js_buffer_to_packed_byte_array(browser_reader.result)})
		return
	finish({"text":str(browser_reader.result).trim_prefix("\uFEFF")})

func fail_browser_read(_args: Array) -> void:
	finish({"error":Localization.t("The browser could not read this file.")})

func cancel_browser_selection(_args: Array) -> void:
	queue_free()

func finish(outcome: Dictionary) -> void:
	if result.is_valid(): result.call(outcome)
	queue_free()

func _exit_tree() -> void:
	if browser_dialog!=null:
		browser_dialog.remove()
		browser_dialog=null
		browser_picker=null
		if browser_previous_focus!=null and browser_previous_focus.isConnected:
			browser_previous_focus.focus()

## Problem report (#76). These keys are the whole file; "contains" says what each one is.
const REPORT_CONTENTS={
	"contains":"This list.",
	"build":"The game build version.",
	"save_status":"Whether the save below can be loaded.",
	"save":"The save: factory layout, orders, money, crew and any names you typed.",
	"log":"The last lines of this game's own log, with your home folder name removed."
}
const LOG_TAIL_LINES=200

static func problem_report(build: String, save: String, save_status: String, log_text: String) -> String:
	return JSON.stringify({"contains":REPORT_CONTENTS,"build":build,"save_status":save_status,"save":save,"log":log_text},"\t",false)

## A text box for reading only. Tab goes on to the next control, so the keyboard is never stuck in it.
static func read_only(box: TextEdit) -> void:
	box.editable=false
	box.tab_input_mode=false

## The report as the player reads it before saving: the same values, with the save laid out line by line.
static func report_preview(report: String) -> String:
	var data: Dictionary=JSON.parse_string(report)
	var lines: Array[String]=[]
	for key in data.contains: lines.append("%s: %s" % [key,data.contains[key]])
	for key in ["build","save_status","log"]: lines.append("\n[%s]\n%s" % [key,data[key]])
	var parser=JSON.new()
	lines.append("\n[save]\n"+(JSON.stringify(parser.data,"  ",false) if parser.parse(data.save)==OK else str(data.save)))
	return "\n".join(lines)

## The tail of Godot's log file. A browser build keeps none.
static func recent_log(path: String="") -> String:
	if path.is_empty(): path=str(ProjectSettings.get_setting("debug/file_logging/log_path","user://logs/godot.log"))
	if not FileAccess.file_exists(path): return "No log file on this platform."
	var lines: PackedStringArray=FileAccess.get_file_as_string(path).split("\n")
	return redact("\n".join(lines.slice(maxi(0,lines.size()-LOG_TAIL_LINES))))

## Removes the account name that file paths in a log would otherwise carry.
static func redact(text: String) -> String:
	for variable in ["USERPROFILE","HOME"]:
		var home: String=OS.get_environment(variable).replace("\\","/")
		if home.length()>3: text=text.replace(home,"<home>").replace(home.replace("/","\\"),"<home>")
	var pattern=RegEx.create_from_string("(?i)([a-z]:)?[\\\\/]+(users|home)[\\\\/]+[^\\\\/\\n\"']+")
	return pattern.sub(text,"<home>",true)

static func read_text(path: String, limit: int) -> Dictionary:
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null: return {"error":Localization.t("Could not open the selected file.")}
	var length=file.get_length()
	if length>limit: return {"error":"File exceeds the %d-byte import limit." % limit}
	var data=file.get_buffer(length)
	if data.size()!=length: return {"error":Localization.t("Could not read the selected file.")}
	return {"text":data.get_string_from_utf8().trim_prefix("\uFEFF")}

static func write_text(path: String, text: String) -> Dictionary:
	var pending=path+".%d.tmp" % Time.get_ticks_usec()
	var file=FileAccess.open(pending,FileAccess.WRITE)
	if file==null: return {"error":Localization.t("Could not write in the selected folder.")}
	file.store_string(text)
	file.flush()
	var error=file.get_error()
	file.close()
	if error==OK: error=DirAccess.rename_absolute(pending,path)
	if error==OK: return {"saved":true}
	DirAccess.remove_absolute(pending)
	return {"error":Localization.t("Could not save the JSON file. The original was kept.")}
