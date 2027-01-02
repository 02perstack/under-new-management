extends RefCounted

const Units=preload("res://game/sim/units.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const PlayerCampaign=preload("res://game/sim/player_campaign.gd")
const Season=preload("res://game/sim/season.gd")
const FORMAT="work-in-motion-content-pack"
## Version 1 is a list of scenarios. Version 2 (#207) adds the order a campaign plays them in.
const VERSION=2
const LIBRARY_VERSION=1
const FileVersion=preload("res://game/sim/file_version.gd")
const STORAGE_PATH="user://content-packs.json"
const MAX_BYTES=2097152
const MAX_PACKS=16
const MAX_SCENARIOS=16
const MAX_LINE=600
const MAX_NOTES=64
const FORBIDDEN_KEYS=["script","scripts","resource","resources","scene","extends","autoload","executable","command","url","path","file"]

static func valid_id(value) -> bool:
	if not value is String or value.length()<1 or value.length()>48: return false
	if value.begins_with("-") or value.ends_with("-"): return false
	for character in value:
		if not character in "abcdefghijklmnopqrstuvwxyz0123456789-": return false
	return true

static func valid_name(value) -> bool:
	if not value is String or value.strip_edges().is_empty() or value.length()>80: return false
	for character in value:
		if character.unicode_at(0)<32: return false
	return true

static func only_keys(value: Dictionary, allowed: Array) -> bool:
	for key in value:
		if not key in allowed: return false
	return true

## A line, or the same line as {"en","es"}.
static func valid_text(value) -> bool:
	if value is Dictionary: return not value.is_empty() and only_keys(value,["en","es"]) and value.values().all(func(line): return line is String and valid_text(line))
	return value is String and not value.strip_edges().is_empty() and value.length()<=MAX_LINE

## The same field with new words in the language shown; the other language of a text in two languages is kept.
static func worded(old, words: String, spanish: bool):
	if old is Dictionary: return old.merged({"es" if spanish else "en":words},true)
	return words

static func data_only(value, depth: int=0) -> bool:
	if depth>24: return false
	if value is Dictionary:
		for key in value:
			if not key is String or key.to_lower() in FORBIDDEN_KEYS or not data_only(value[key],depth+1): return false
	elif value is Array:
		for item in value:
			if not data_only(item,depth+1): return false
	elif value is String:
		var lower: String=value.to_lower()
		if lower.contains("res://") or lower.contains("user://") or lower.contains("file://") or lower.contains("http://") or lower.contains("https://"): return false
	return true

static func parse(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>MAX_BYTES: return {"error":"Content pack exceeds the 2 MiB limit."}
	var json=JSON.new()
	if json.parse(text.trim_prefix("\uFEFF"))!=OK: return {"error":"Content pack is not valid JSON."}
	var checked: Dictionary=validate_pack(json.data)
	var unfit: String="" if checked.has("error") else notes_unfit(checked.pack.get("notes",[]))
	return checked if unfit.is_empty() else {"error":unfit}

static func validate_pack(value) -> Dictionary:
	var wrong_version: String=FileVersion.refusal(value.get("version"),1,VERSION) if value is Dictionary and str(value.get("format"))==FORMAT else ""
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if not value is Dictionary or not only_keys(value,["format","version","id","name","scenarios","campaign","about","season","notes"]): return {"error":"This file is not a scenario pack. Choose a file that was saved with Save pack to a file."}
	if str(value.get("format"))!=FORMAT or not Units.whole(value.get("version"),1,VERSION): return {"error":"Unsupported content pack format or version."}
	if value.has("campaign")!=(int(value.version)==2): return {"error":"A version 2 pack holds a campaign, and a version 1 pack does not."}
	if not valid_id(value.get("id")) or not valid_name(value.get("name")): return {"error":"Pack needs a safe lowercase identifier and a readable name."}
	var entries=value.get("scenarios")
	if not entries is Array or entries.is_empty() or entries.size()>MAX_SCENARIOS: return {"error":"A pack must contain 1–16 scenarios."}
	var ids: Dictionary={}
	for entry in entries:
		if not entry is Dictionary or not only_keys(entry,["id","name","scenario"]): return {"error":"Each scenario needs only id, name and scenario data."}
		if not valid_id(entry.get("id")) or not valid_name(entry.get("name")): return {"error":"Scenario needs a safe lowercase identifier and a readable name."}
		if ids.has(entry.id): return {"error":"Scenario identifiers must be unique within a pack."}
		ids[entry.id]=true
		if not entry.get("scenario") is Dictionary or not data_only(entry.scenario): return {"error":"Scenario entries must contain data only; scripts, resources and paths are not accepted."}
		var checked: Dictionary=Scenario.parse(JSON.stringify(entry.scenario))
		if checked.has("error"): return {"error":"Scenario %s: %s" % [entry.id,checked.error]}
	if value.has("campaign"):
		var campaign_error: String=PlayerCampaign.problem(value.campaign,ids.keys())
		if not campaign_error.is_empty(): return {"error":campaign_error}
	if value.has("season"):
		var season_error: String=Season.problem(value.season,value.campaign.stages) if value.has("campaign") else "Only a campaign can be a season."
		if season_error.is_empty() and not data_only(value.season): season_error="A season holds texts only: no scripts, files or web addresses."
		if not season_error.is_empty(): return {"error":season_error}
	if value.has("about"):
		var about_error: String=about_problem(value.about)
		if not about_error.is_empty(): return {"error":about_error}
	if value.has("notes"):
		var notes_error: String=notes_problem(value.notes)
		if not notes_error.is_empty(): return {"error":notes_error}
	return {"pack":value.duplicate(true)}

## #1703: what a shared case says about itself, or why that is refused. `made_with` names the people who took part (#1716).
static func about_problem(about) -> String:
	if not about is Dictionary or not only_keys(about,["setting","minutes","licence","maintainer","made_with","agreed"]) or not data_only(about): return "What the pack says about itself is damaged or holds a web address."
	if not valid_text(about.get("setting")): return "Say in one or two sentences where the case happens and what it is about."
	if not Units.whole(about.get("minutes"),5,1200): return "Say how many minutes it takes, from 5 to 1200."
	if not valid_name(about.get("maintainer")): return "Name who looks after the case, in up to 80 characters."
	if not about.get("licence") is String or not load("res://game/sim/case_library.gd").LICENCES.has(about.licence): return "Choose one of the licences of the shared library."
	var people=about.get("made_with",[])
	if not people is Array or people.size()>12 or not people.all(func(line): return line is String and not line.strip_edges().is_empty() and line.length()<=120): return "The people who took part are up to 12 lines of up to 120 characters."
	if about.has("agreed") and not about.agreed is bool or not people.is_empty() and not about.get("agreed",false): return "Name people only when each of them has agreed to the words."
	return ""

## #1678: what a company says about decisions of the built-in role days and dilemmas: [{"day","decision","mark","text","option"?}].
## Decisions and options count from 1. This checks the shape only, so that a day that changed never closes an installed library.
static func notes_problem(notes) -> String:
	if not notes is Array or notes.is_empty() or notes.size()>MAX_NOTES: return "A pack holds 1 to 64 company notes."
	for index in notes.size():
		var note=notes[index]
		if not note is Dictionary or not only_keys(note,["day","decision","mark","text","option"]) or not note.get("day") is String or not valid_id(note.day.replace("_","-")) \
			or not Units.whole(note.get("decision"),1,99) or not Units.whole(note.get("option",1),1,99) or not note.get("mark","") is String:
			return "Company note %d holds only a day, a decision, its mark, a text and, if you like, one option." % (index+1)
		if not note.get("text") is String or not valid_text(note.text) or not range(note.text.length()).all(func(at): return note.text.unicode_at(at)>=32) or not data_only(note):
			return "The text of company note %d must be one line of 1 to 600 characters, without a web address or file path." % (index+1)
	return ""

## Why a new file of notes does not fit the days of this game, or "". The refusal names the mark that the author needs.
static func notes_unfit(notes: Array) -> String:
	if notes.is_empty(): return ""
	var source=load("res://game/sim/role_day.gd")
	var days: Dictionary=source.roles().merged(source.dilemmas())
	for index in notes.size():
		var note: Dictionary=notes[index]
		var moments: Array=days.get(note.day,{}).get("moments",[])
		if moments.is_empty(): return "Company note %d names a day that this game does not have: %s" % [index+1,note.day]
		var decision: int=int(note.decision)
		if decision>moments.size(): return "Company note %d names decision %d, but the day %s has decisions 1 to %d." % [index+1,decision,note.day,moments.size()]
		var moment: Dictionary=moments[decision-1]
		if int(note.get("option",1))>moment.options.size(): return "Company note %d names option %d, but decision %d of %s has options 1 to %d." % [index+1,int(note.option),decision,note.day,moment.options.size()]
		var mark: String=decision_mark(moment)
		if note.get("mark","")!=mark: return "Company note %d needs the mark %s, which decision %d of %s has in this version of the game. Read the decision again, then write this mark in the note." % [index+1,mark,decision,note.day]
	return ""

## The version of one decision: it changes with the English words of its question or of an answer.
static func decision_mark(moment: Dictionary) -> String:
	var source=load("res://game/sim/role_day.gd")
	return PlayerCampaign.digest({"prompt":source.text(moment.prompt),"options":moment.options.map(func(option): return source.text(option.text))}).left(8)

## The notes of installed packs on the decision `at` (from 0) of a day, after the answer `pick`: [{"pack","text"}].
## Read at each page, so the scenarios of the packs are not checked again here.
static func notes_after(day: String, at: int, moment: Dictionary, pick: int) -> Array:
	var found: Array=[]
	for pack in read_library().packs:
		if not pack is Dictionary or not pack.has("notes") or not valid_name(pack.get("name")) or not notes_problem(pack.notes).is_empty(): continue
		for note in pack.notes:
			if note.day==day and int(note.decision)==at+1 and int(note.get("option",pick+1))==pick+1 and note.get("mark","")==decision_mark(moment): found.append({"pack":pack.name,"text":note.text})
	return found

## The packs as they stand in the file, not checked yet.
static func read_library() -> Dictionary:
	if not FileAccess.file_exists(STORAGE_PATH): return {"packs":[],"errors":[]}
	var file=FileAccess.open(STORAGE_PATH,FileAccess.READ)
	if file==null: return {"packs":[],"errors":["Could not open installed content packs."]}
	if file.get_length()>MAX_BYTES:
		file.close()
		return {"packs":[],"errors":["Installed content pack library exceeds the 2 MiB limit."]}
	var text: String=file.get_as_text()
	file.close()
	var json=JSON.new()
	if json.parse(text)!=OK or not json.data is Dictionary: return {"packs":[],"errors":["Installed content pack library is damaged."]}
	var library: Dictionary=json.data
	if not only_keys(library,["version","packs"]) or not Units.whole(library.get("version"),LIBRARY_VERSION,LIBRARY_VERSION) or not library.get("packs") is Array or library.packs.size()>MAX_PACKS:
		return {"packs":[],"errors":["Installed content pack library has an unsupported format."]}
	return {"packs":library.packs,"errors":[]}

static func load_installed() -> Dictionary:
	var library: Dictionary=read_library()
	if not library.errors.is_empty(): return library
	var packs: Array=[]
	var ids: Dictionary={}
	for pack in library.packs:
		var checked: Dictionary=validate_pack(pack)
		if checked.has("error") or ids.has(pack.get("id")): return {"packs":[],"errors":["Installed content pack library contains invalid or duplicate packs."]}
		ids[pack.id]=true
		packs.append(checked.pack)
	return {"packs":packs,"errors":[]}

## What installing a checked pack would do: {"kind": "new", "same" or "update"}; an update names the old pack and its
## scenarios that come, change or go. Unchanged is by content, changed by name, because an edited campaign numbers its identifiers again.
static func changes(pack: Dictionary) -> Dictionary:
	var before: Array=load_installed().packs.filter(func(row): return row.id==pack.id)
	if before.is_empty(): return {"kind":"new"}
	var old: Dictionary=before[0]
	if PlayerCampaign.digest(old)==PlayerCampaign.digest(pack): return {"kind":"same"}
	var marks=func(rows: Array) -> Array: return rows.map(func(row): return PlayerCampaign.digest(row.scenario))
	var names=func(rows: Array) -> Array: return rows.map(func(row): return row.name)
	var played=func(from: Dictionary) -> Array: return marks.call(PlayerCampaign.stages(from)) if from.has("campaign") else []
	var fresh: Array=pack.scenarios.filter(func(row): return PlayerCampaign.digest(row.scenario) not in marks.call(old.scenarios))
	var gone: Array=old.scenarios.filter(func(row): return PlayerCampaign.digest(row.scenario) not in marks.call(pack.scenarios))
	return {"kind":"update","old":old.name,"order":played.call(old)!=played.call(pack),
		"added":names.call(fresh).filter(func(name): return name not in names.call(old.scenarios)),
		"changed":names.call(fresh).filter(func(name): return name in names.call(old.scenarios)),
		"removed":names.call(gone).filter(func(name): return name not in names.call(pack.scenarios))}

static func install(text: String) -> Dictionary:
	var checked: Dictionary=parse(text)
	if checked.has("error"): return checked
	var installed: Dictionary=load_installed()
	if not installed.errors.is_empty(): return {"error":"Existing library could not be validated. It was kept unchanged."}
	var packs: Array=installed.packs
	var replaced: bool=false
	for index in packs.size():
		if packs[index].id==checked.pack.id:
			packs[index]=checked.pack
			replaced=true
			break
	if not replaced:
		if packs.size()>=MAX_PACKS: return {"error":"Library already contains 16 packs."}
		packs.append(checked.pack)
	var error: String=store(packs)
	if not error.is_empty(): return {"error":error}
	checked.installed=true
	return checked

## #207: takes one pack out of the library. A save holds its own copy of the shift, so no save is touched.
static func remove(id: String) -> String:
	var installed: Dictionary=load_installed()
	if not installed.errors.is_empty(): return "Existing library could not be validated. It was kept unchanged."
	var kept: Array=installed.packs.filter(func(pack): return pack.id!=id)
	if kept.size()==installed.packs.size(): return "That pack is not in the library."
	return store(kept)

static func store(packs: Array) -> String:
	var contents: String=JSON.stringify({"version":LIBRARY_VERSION,"packs":packs})
	if contents.to_utf8_buffer().size()>MAX_BYTES: return "Installed library would exceed the 2 MiB limit. Previous library retained."
	var pending: String=STORAGE_PATH+".pending"
	var file=FileAccess.open(pending,FileAccess.WRITE)
	if file==null: return "Could not write content pack library. Previous library retained."
	file.store_string(contents)
	file.flush()
	var error: Error=file.get_error()
	file.close()
	if error==OK:
		var reread=FileAccess.get_file_as_string(pending)
		if reread!=contents: error=ERR_FILE_CORRUPT
	if error==OK: error=DirAccess.rename_absolute(pending,STORAGE_PATH)
	if error!=OK:
		DirAccess.remove_absolute(pending)
		return "Could not commit content pack library. Previous library retained."
	return ""

static func scenarios(packs: Array=load_installed().packs) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for pack in packs:
		for entry in pack.scenarios:
			result.append({"pack_id":pack.id,"id":entry.id,"name":entry.name,"scenario":entry.scenario.duplicate(true)})
	return result
