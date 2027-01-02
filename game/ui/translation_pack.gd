extends RefCounted
## Translation pack (#154): a language beside English and Spanish, as data only. English source text is the key,
## exactly as for Spanish; anything absent or empty stays English. Saves and measurements are never translated.
## Imported packs are untrusted: bounded, and format placeholders must match the English so no screen can break.

const Units=preload("res://game/sim/units.gd")
const Pack=preload("res://game/sim/content_pack.gd")
const Es=preload("res://game/ui/localization_es.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Interface=preload("res://game/ui/interface_strings.gd")
const FORMAT="work-in-motion-translation"
const VERSION=1
const FileVersion=preload("res://game/sim/file_version.gd")
const FOLDER="user://translations"
const MAX_BYTES=8388608 # a full pack holds the English and the translation, which may take two bytes or more a letter
const MAX_MESSAGES=25000
const MAX_LENGTH=4000
const MAX_PACKS=8

static func placeholders(text: String) -> Array:
	var pattern=RegEx.create_from_string("%(%|[-+ ]?0?\\d*(\\.\\d+)?[sdifxXocv])")
	return pattern.search_all(text).map(func(found): return found.get_string())

## Numbered placeholders are compiled once. Never pass their indexes to Godot's % operator.
static func numbered(key: String, value: String) -> Dictionary:
	if not value.contains("$"): return {}
	var original=placeholders(key)
	if original.size()+original.count("%%")!=key.count("%"): return {}
	var arguments=original.filter(func(token): return token!="%%")
	var pattern=RegEx.create_from_string("%%|%([1-9][0-9]?)\\$([-+ ]?0?\\d*(?:\\.\\d+)?[sdifxXocv])")
	var matches=pattern.search_all(value)
	if matches.size()!=original.size(): return {}
	var order: Array=[]
	var text=""
	var at=0
	for token in matches:
		if token.get_string()=="%%": continue
		var index=int(token.get_string(1))-1
		if index>=arguments.size() or index in order or arguments[index]!="%"+token.get_string(2): return {}
		order.append(index)
		text+=value.substr(at,token.get_start()-at)+arguments[index]
		at=token.get_end()
	if order.is_empty() or order.size()!=arguments.size(): return {}
	return {"text":text+value.substr(at),"order":order}

static func valid_message(key: String, value: String) -> bool:
	return value.length()<=MAX_LENGTH and value.count("%")==key.count("%") and (placeholders(value)==placeholders(key) or not numbered(key,value).is_empty()) \
		and value.count("[")<=key.count("[") and Pack.data_only(value)

## #1002: a catalogue key is an id, so its translation is checked against the English it stands for. Catalogue text
## is only ever passed as an argument, never used as a format, so a % in it ("50% faster") is literal.
static func valid_catalogue(english: String, value: String) -> bool:
	return value.length()<=MAX_LENGTH and value.count("[")<=english.count("[") and Pack.data_only(value)

static func parse(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>MAX_BYTES: return {"error":"Translation pack exceeds the 8 MiB limit."}
	var json=JSON.new()
	if json.parse(text.trim_prefix("﻿"))!=OK or not json.data is Dictionary: return {"error":"Translation pack is not valid JSON."}
	var data: Dictionary=json.data
	var wrong_version: String=FileVersion.refusal(data.get("version") if str(data.get("format"))==FORMAT else null)
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if not Pack.only_keys(data,["format","version","locale","name","messages","formats"]) or str(data.get("format"))!=FORMAT or not Units.whole(data.get("version"),VERSION,VERSION):
		return {"error":"Expected a version 1 translation pack."}
	var locale=data.get("locale")
	if not locale is String or RegEx.create_from_string("^[a-z]{2,3}(_[A-Z][a-z]{3})?(_([A-Z]{2}|[0-9]{3}))?\\z").search(locale)==null or locale in ["en","es"]:
		return {"error":"Use a language code such as fr or pt_BR. English and Spanish are built in."}
	if not Pack.valid_name(data.get("name")) or data.name.length()>40: return {"error":"The language needs a name of up to 40 characters."}
	var messages=data.get("messages")
	if not messages is Dictionary or messages.size()>MAX_MESSAGES: return {"error":"A pack holds up to 25000 messages."}
	var kept: Dictionary={}
	for key in messages:
		var value=messages[key]
		if not value is String or key.length()>MAX_LENGTH: return {"error":"Every message is text."}
		if value.is_empty(): continue
		var valid: bool=valid_catalogue(catalogue_english(key),value) if key.begins_with("catalogue.") else valid_message(key,value)
		if not valid: return {"error":"Check the placeholders, brackets and links in the translation of: "+key.left(80)}
		kept[key]=value
	if kept.is_empty(): return {"error":"The pack has no translated messages."}
	var formats=data.get("formats",{})
	if not formats is Dictionary or not Pack.only_keys(formats,["decimal","group","symbol","position"]):
		return {"error":"Invalid number formats."}
	var decimal=formats.get("decimal",".")
	var group=formats.get("group",",")
	if decimal not in [".",",","\u066b"] or group not in [",","."," ","\u00a0","\u202f","'","","\u066c"] or decimal==group:
		return {"error":"Choose different decimal and grouping marks."}
	var symbol=formats.get("symbol","$")
	if not symbol is String or not RegEx.create_from_string("^(?:\\p{Sc}|[A-Z]{3})\\z").search(symbol) or formats.get("position","before") not in ["before","after"]:
		return {"error":"Use a currency symbol or three-letter code and before or after."}
	return {"locale":locale,"name":data.name.strip_edges(),"messages":kept,"formats":formats}

## Installed packs, skipping any file that no longer validates.
static func installed() -> Array:
	var out: Array=[]
	if not DirAccess.dir_exists_absolute(FOLDER): return out
	for file in DirAccess.get_files_at(FOLDER):
		if not file.ends_with(".json") or out.size()>=MAX_PACKS: continue
		var handle=FileAccess.open(FOLDER+"/"+file,FileAccess.READ)
		if handle==null or handle.get_length()>MAX_BYTES: continue
		var parsed: Dictionary=parse(handle.get_as_text())
		if not parsed.has("error") and file==parsed.locale+".json": out.append(parsed)
	return out

static func install(text: String) -> Dictionary:
	var parsed: Dictionary=parse(text)
	if parsed.has("error"): return parsed
	var path: String=FOLDER+"/%s.json" % parsed.locale
	if not FileAccess.file_exists(path) and installed().size()>=MAX_PACKS: return {"error":"Eight languages are already installed."}
	DirAccess.make_dir_recursive_absolute(FOLDER)
	if Exchange.write_text(path,text).has("error"): return {"error":"Could not write the translation pack."}
	return parsed

static func remove(locale: String) -> void:
	if installed().any(func(pack): return pack.locale==locale): DirAccess.remove_absolute(FOLDER+"/%s.json" % locale)

## A blank pack for a translator: every interface string, plus the texts of the case on the floor.
## Catalogue rows are keyed by id, so they start with the catalogue's English (#1002), which is also their fallback.
static func template(tables: Array, case_texts: Array=[]) -> String:
	var messages: Dictionary={}
	for table in tables:
		for key in table: messages[key]=catalogue_english(key) if str(key).begins_with("catalogue.") else key
	for day in ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]: messages[day]=day
	for text in Interface.TEXTS: messages[text]=text
	for text in case_texts:
		if not str(text).is_empty(): messages[str(text)]=str(text)
	return JSON.stringify({"format":FORMAT,"version":VERSION,"locale":"fr","name":"Français","messages":messages},"\t")

## #1002: the English a catalogue key stands for (catalogue.<id>.<field>, catalogue.stage.<n>.<field>,
## catalogue.department.<id>.name or a named value such as catalogue.ability.<value>), as L.catalogue falls back to it.
static func catalogue_english(key: String) -> String:
	var parts: PackedStringArray=key.trim_prefix("catalogue.").split(".")
	if parts.size()<2: return ""
	if parts[0] in ["ability","kind","field","direction"]: return parts[1].replace("_"," ").capitalize()
	var data: Dictionary=Catalogue.data()
	var lists: Array=[data.stages] if parts[0]=="stage" else ([data.departments] if parts[0]=="department" else data.values())
	var id: String=parts[1] if parts[0] in ["stage","department"] else parts[0]
	var field: String=parts[parts.size()-1]
	for list in lists:
		if not list is Array: continue
		for row in list:
			if row is Dictionary and str(row.get("id","")).trim_suffix(".0")==id: return str(row.get(field,row.get("name","")))
	return ""

static func case_texts(model) -> Array:
	var workplace: Dictionary=model.s.get("workplace",{})
	var out: Array=[workplace.get("brief","")]
	out.append_array(workplace.get("hints",[]))
	for job in model.s.jobs: out.append(job.name)
	return out
