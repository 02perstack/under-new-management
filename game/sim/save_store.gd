extends RefCounted

## #230, #151: one class's learner codes and each learner's latest portable save, on the provider's own
## computer. No network here: game/save_host.gd carries requests to handle(). Every request is untrusted.
## A code is the only authority: it names one learner, so no request can reach another learner's save.
## A save replaces the one on file only if it was based on that revision, so a stale browser never
## overwrites a newer save. Nothing is merged: the learner chooses which save to keep.

const SaveValidation=preload("res://game/sim/save_validation.gd")
const Model=preload("res://game/sim/simulation.gd")
const Session=preload("res://game/sim/market_session.gd")
const VERSION=1 # Session.read accepts this version only
const MAX_LEARNERS=500
const MAX_ADD=50
const MAX_ID=40
const KEPT_RECEIPTS=20
## shortcut: the whole save travels in one request held in memory; raise it (and stream to disk) if real saves outgrow it.
const MAX_SAVE_BYTES=2097152

var folder: String
var host_code: String=""
## Learner code to {"n": file number, "revoked": bool}.
var learners: Dictionary={}
## Upload ids the class server refused as stale. Only a Replace (replace: true) may reuse one of them.
var conflicted: Dictionary={}
var save_problem: String=""

## Opens the class saved in `path`, or starts one there. Returns the store, or why it could not (a String).
static func open(path: String):
	var store=new()
	store.folder=path
	if FileAccess.file_exists(path.path_join("roster.save")):
		var roster=read(path.path_join("roster.save"))
		if roster==null or not roster.get("host") is String or not roster.get("learners") is Dictionary:
			return "The saved class cannot be read. Choose another folder to start a new one."
		store.host_code=roster.host
		store.learners=roster.learners
		return store
	if DirAccess.make_dir_recursive_absolute(path)!=OK: return "The class folder cannot be made."
	store.host_code=new_code(8)
	return store if store.save_roster() else store.save_problem

static func new_code(bytes: int) -> String:
	return Crypto.new().generate_random_bytes(bytes).hex_encode()

static func refuse(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}

## The host polls this every frame; a store has no clock of its own.
func step() -> void:
	pass

## {"code", "action"}: the instructor code may "roster", "add" {"count"} and "revoke" {"learner"};
## a learner code may "load" and "save" {"id", "revision", "save"}. Returns {"ok": true, ...} or {"ok": false, "reason"}.
func handle(request) -> Dictionary:
	if not request is Dictionary or not request.get("code") is String or not request.get("action") is String:
		return refuse("The request needs a code and an action.")
	var code: String=request.code
	if code==host_code:
		match request.action:
			"roster": return roster()
			"add": return add(request.get("count"))
			"revoke": return revoke(request.get("learner"))
		return refuse("The instructor code can list, add and revoke learner codes.")
	# A revoked code is refused like an unknown one, so a guess learns nothing.
	if not learners.has(code) or learners[code].revoked: return refuse("This learner code is not in this class.")
	match request.action:
		"load": return load_save(code)
		"save": return store_save(code,request)
	return refuse("A learner code can load and save.")

func roster() -> Dictionary:
	var rows: Array=[]
	for code in learners: rows.append({"code":code,"revoked":learners[code].revoked,"revision":int(saved(code).get("revision",0))})
	return {"ok":true,"instructor":true,"learners":rows}

func add(count) -> Dictionary:
	if (not count is float and not count is int) or int(count)!=count or count<1 or count>MAX_ADD: return refuse("Add 1 to 50 learner codes at a time.")
	if learners.size()+int(count)>MAX_LEARNERS: return refuse("A class holds at most 500 learner codes.")
	for i in int(count): learners[new_code(5)]={"n":learners.size()+1,"revoked":false}
	return roster() if save_roster() else refuse("The class could not be saved.")

## The learner's save stays on file for the instructor's backups; only the code stops working.
func revoke(code) -> Dictionary:
	if not code is String or not learners.has(code): return refuse("That learner code is not in this class.")
	learners[code].revoked=true
	return roster() if save_roster() else refuse("The class could not be saved.")

func load_save(code: String) -> Dictionary:
	var file: Dictionary=saved(code)
	return {"ok":true,"revision":int(file.get("revision",0)),"save":file.get("text","")}

## {"id": unique per upload, "revision": the one this save replaces, "save": portable save text}.
func store_save(code: String, request: Dictionary) -> Dictionary:
	var id=request.get("id")
	var text=request.get("save")
	if not id is String or id.is_empty() or id.length()>MAX_ID or not text is String:
		return refuse("A save needs an id and the save itself.")
	var file: Dictionary=saved(code)
	var revision: int=int(file.get("revision",0))
	var receipts: Dictionary=file.get("receipts",{})
	var digest: String=text.sha256_text()
	# An upload sent again after a lost reply gets its first reply and has no second effect.
	if receipts.has(id):
		return {"ok":true,"revision":receipts[id].revision} if receipts[id].digest==digest else refuse("This upload id was already used for another save.")
	var expected=request.get("revision")
	# A retry of a refused upload gets the newer revision from the refusal, so it is refused again unless the learner chose Replace.
	if (not expected is float and not expected is int) or expected!=revision or (conflicted.has(id) and request.get("replace")!=true):
		conflicted[id]=true
		while conflicted.size()>KEPT_RECEIPTS: conflicted.erase(conflicted.keys()[0])
		return {"ok":false,"conflict":true,"revision":revision,"reason":"A newer save is on the class server. Download it, or choose to replace it with yours."}
	if text.to_utf8_buffer().size()>MAX_SAVE_BYTES: return refuse("This save is too large for the class server.")
	if not valid(text): return refuse("This is not a portable save this version of the game can open. The save on the class server was kept.")
	receipts[id]={"revision":revision+1,"digest":digest}
	while receipts.size()>KEPT_RECEIPTS: receipts.erase(receipts.keys()[0])
	# Text, revision and receipts are one file, so they commit together.
	if not write("learner-%d.save" % learners[code].n,{"version":VERSION,"revision":revision+1,"text":text,"receipts":receipts}):
		return refuse("The class server could not store the save. Keep your downloaded copy and tell your instructor.")
	conflicted.erase(id)
	return {"ok":true,"revision":revision+1}

## The same checks a portable save import makes before it may replace a shift.
static func valid(text: String) -> bool:
	var json=JSON.new()
	if json.parse(text)!=OK: return false
	var data=json.data
	if not data is Dictionary or data.get("version")!=1 or not data.get("current") is Dictionary: return false
	var state=SaveValidation.normalize(data.current.duplicate(true))
	Model.migrate_state(state)
	if not SaveValidation.check_state(state): return false
	var candidate=Model.new()
	candidate.s=state
	return candidate.validate_state()

func saved(code: String) -> Dictionary:
	var file=read(folder.path_join("learner-%d.save" % learners[code].n))
	return file if file!=null else {}

func save_roster() -> bool:
	return write("roster.save",{"version":VERSION,"host":host_code,"learners":learners})

## Written beside the file and renamed over it, so a stopped host never leaves half a file.
func write(name: String, data: Dictionary) -> bool:
	var path: String=folder.path_join(name)
	var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	var ok: bool=file!=null
	if ok:
		file.store_var(data) # no objects are encoded, and get_var() below decodes none
		file.flush()
		ok=file.get_error()==OK
		file.close()
	ok=ok and DirAccess.rename_absolute(path+".tmp",path)==OK
	save_problem="" if ok else "The class could not be saved."
	if not ok: printerr(save_problem+" "+path)
	return ok

static func read(path: String):
	return Session.read(path)
