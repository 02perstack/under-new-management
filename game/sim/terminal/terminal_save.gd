extends RefCounted
## #2239, #2240: one shift of the terminal on disk, in a folder of its own. The same site, shift number and choices always give
## the same yard, so the file holds only those and the time, and reading it plays the choices again. Nothing impossible can
## stand in a yard that was read, and what a later build adds to the state is there as well. `check` covers the file and
## everything that happened: it differs for a damaged file and also when the rules are no longer those of the save.
const Yard=preload("res://game/sim/terminal/yard.gd")
const FORMAT=1
const LARGEST=4*1024*1024 # bytes
const DAMAGED="The saved shift is damaged."

## Tests point it at a folder of their own.
static var folder: String="user://terminal"

static func path() -> String: return folder.path_join("shift.json")

static func text_of(yard) -> String:
	var s: Dictionary=yard.s
	return JSON.stringify({"format":FORMAT,"build":ProjectSettings.get_setting("application/config/version"),"number":s.number,"time":s.time,"orders":s.orders,"check":check_of(yard),"site":s.site},"",false)

static func check_of(yard) -> String: return JSON.stringify([yard.s.site,yard.s.number,yard.s.time,yard.s.orders,yard.s.log]).md5_text()

## {"yard"}, {"problem"} with one sentence, or {} when nothing is saved. The file is never changed.
static func read(from: String=path()) -> Dictionary:
	if not FileAccess.file_exists(from): return {}
	var file:=FileAccess.open(from,FileAccess.READ)
	if file==null: return {"problem":"The saved shift could not be read."}
	if file.get_length()>LARGEST: return {"problem":DAMAGED}
	return parse(file.get_as_text())

static func parse(text: String) -> Dictionary:
	var json:=JSON.new()
	if json.parse(text)!=OK: return {"problem":DAMAGED}
	var data=Yard.Site.whole(json.data)
	if not data is Dictionary or not data.get("format") is int: return {"problem":DAMAGED}
	if data.format!=FORMAT: return {"problem":"The saved shift was made by another version of the game."}
	if not Yard.Site.is_whole(data.get("number"),1) or not Yard.Site.is_whole(data.get("time")) or not data.get("orders") is Array or not data.get("site") is Dictionary: return {"problem":DAMAGED}
	var yard=Yard.new()
	if not yard.start(data.get("site"),data.number).is_empty(): return {"problem":DAMAGED}
	for order in data.orders:
		if not order is Dictionary or not Yard.Site.is_whole(order.get("time"),yard.s.time,data.time): return {"problem":DAMAGED}
		if order.time>yard.s.time: yard.advance(order.time-yard.s.time)
		if not yard.act(order).is_empty(): return refused(data)
	if data.time>yard.s.time: yard.advance(data.time-yard.s.time)
	return {"yard":yard} if check_of(yard)==str(data.get("check")) else refused(data)

## A sound file of another build may fail only because the rules have changed since.
static func refused(data: Dictionary) -> Dictionary:
	return {"problem":DAMAGED if data.get("build")==ProjectSettings.get_setting("application/config/version") else "The saved shift is damaged, or the rules have changed since it was saved."}

## Written beside the file, read back and renamed over it: when anything fails, the shift saved before stays. A file that
## cannot be read is never written over; it stays beside the new one under another name.
static func write(yard) -> bool:
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
	var pending: String=path()+".tmp"
	var file:=FileAccess.open(pending,FileAccess.WRITE)
	if file==null: return false
	file.store_string(text_of(yard))
	file.flush()
	var ok: bool=file.get_error()==OK
	file.close()
	ok=ok and read(pending).has("yard")
	if ok and read().has("problem"): ok=DirAccess.rename_absolute(path(),"%s.corrupt-%d" % [path(),int(Time.get_unix_time_from_system())])==OK
	ok=ok and DirAccess.rename_absolute(pending,path())==OK
	if not ok: DirAccess.remove_absolute(pending)
	return ok

## The shift is over or was given up. A file that cannot be read stays.
static func clear() -> void:
	if not read().has("yard"): return
	DirAccess.remove_absolute(path())
	if OS.has_feature("web"): # a browser stores the folder after a file was written, not after one was removed
		FileAccess.open(path()+".tmp",FileAccess.WRITE)
		DirAccess.remove_absolute(path()+".tmp")
