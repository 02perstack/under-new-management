extends Node

var result: Callable
var max_bytes: int
var browser_dialog
var browser_previous_focus
var browser_picker
var browser_reader
var browser_callbacks: Array=[]
var csv: bool=false

static func open_json(parent: Node, limit: int, callback: Callable) -> void:
	var exchange=new()
	exchange.result=callback
	exchange.max_bytes=limit
	parent.add_child(exchange)
	if OS.has_feature("web"):
		exchange.open_browser()
	else:
		exchange.open_desktop(false)

static func save_json(parent: Node, filename: String, text: String, callback: Callable) -> void:
	save_text(parent,filename,text,callback)

## Saves text under a name; `csv` swaps the file type of the dialog and download (#140).
static func save_text(parent: Node, filename: String, text: String, callback: Callable, csv: bool=false) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(),filename,"text/csv" if csv else "application/json")
		callback.call({"saved":true})
		return
	var exchange=new()
	exchange.csv=csv
	exchange.result=callback
	parent.add_child(exchange)
	exchange.open_desktop(true,filename,text)

func open_desktop(save: bool, filename: String="", text: String="") -> void:
	var dialog=FileDialog.new()
	dialog.title=("Save CSV" if csv else "Save JSON") if save else "Open JSON"
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog=DisplayServer.get_name()!="headless"
	dialog.filters=PackedStringArray(["*.csv ; CSV files"] if csv else ["*.json ; JSON files"])
	add_child(dialog)
	if save:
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
		finish({"error":"The browser file picker is unavailable. Paste JSON into the text box."})
		return
	browser_previous_focus=document.activeElement
	browser_dialog=document.createElement("dialog")
	browser_dialog.setAttribute("aria-label","Open JSON file")
	browser_dialog.setAttribute("style","background:#12252b;color:#edf5f2;border:1px solid #6ad1bc;border-radius:12px;padding:24px;font:16px system-ui;max-width:calc(100vw - 64px)")
	var heading=document.createElement("h2")
	heading.textContent="Open JSON file"
	browser_dialog.appendChild(heading)
	browser_picker=document.createElement("input")
	browser_picker.type="file"
	browser_picker.accept=".json,application/json"
	browser_picker.setAttribute("aria-label","Choose a JSON file")
	browser_dialog.appendChild(browser_picker)
	var close=document.createElement("button")
	close.type="button"
	close.textContent="Cancel"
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
		finish({"error":"File exceeds the %d-byte import limit." % max_bytes})
		return
	browser_reader=JavaScriptBridge.create_object("FileReader")
	var on_load=JavaScriptBridge.create_callback(finish_browser_read)
	var on_error=JavaScriptBridge.create_callback(fail_browser_read)
	browser_callbacks.append_array([on_load,on_error])
	browser_reader.addEventListener("load",on_load)
	browser_reader.addEventListener("error",on_error)
	browser_reader.readAsText(file,"utf-8")

func finish_browser_read(_args: Array) -> void:
	finish({"text":str(browser_reader.result).trim_prefix("\uFEFF")})

func fail_browser_read(_args: Array) -> void:
	finish({"error":"The browser could not read this file."})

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

static func read_text(path: String, limit: int) -> Dictionary:
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null: return {"error":"Could not open the selected file."}
	var length=file.get_length()
	if length>limit: return {"error":"File exceeds the %d-byte import limit." % limit}
	var data=file.get_buffer(length)
	if data.size()!=length: return {"error":"Could not read the selected file."}
	return {"text":data.get_string_from_utf8().trim_prefix("\uFEFF")}

static func write_text(path: String, text: String) -> Dictionary:
	var pending=path+".%d.tmp" % Time.get_ticks_usec()
	var file=FileAccess.open(pending,FileAccess.WRITE)
	if file==null: return {"error":"Could not write in the selected folder."}
	file.store_string(text)
	file.flush()
	var error=file.get_error()
	file.close()
	if error==OK: error=DirAccess.rename_absolute(pending,path)
	if error==OK: return {"saved":true}
	DirAccess.remove_absolute(pending)
	return {"error":"Could not save the JSON file. The original was kept."}
