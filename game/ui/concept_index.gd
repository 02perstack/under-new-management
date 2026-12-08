extends RefCounted
## Concept-to-scenario index (#218), computed from existing metadata: top-level keys of Training/*.json
## scenarios and of Training/cases/learning-cases.json, as listed per concept in Training/concepts.json.

const L=preload("res://game/ui/localization.gd")
const CONCEPTS="res://Training/concepts.json"
const CASES="res://Training/cases/learning-cases.json"
const METHOD_CASES="res://Training/cases/method-cases.json"

static func read(path: String) -> Dictionary:
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

## Scenario files that have stations: name -> top-level key list.
static func scenarios() -> Dictionary:
	var found: Dictionary={}
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json"): continue
		var data: Dictionary=read("res://Training/"+file)
		if data.has("stations") and data.has("name"): found[String(data.name)]=data.keys()
	return found

## Case keys: the learning cases plus the method learner cases (whose titles name no method).
static func case_keys() -> Array:
	var keys: Array=read(CASES).keys()
	for key in read(METHOD_CASES).keys():
		if key!="note": keys.append(key)
	return keys

## Rows {id, name, scenarios: [names], cases: [labels]}, in concepts.json order.
static func build() -> Array:
	var rows: Array=[]
	var all: Dictionary=scenarios()
	var case_keys: Array=case_keys()
	for concept in read(CONCEPTS).get("concepts",[]):
		var names: Array=[]
		for name in all:
			for key in concept.scenario_keys:
				if key in all[name]:
					names.append(name)
					break
		names.sort()
		var cases: Array=concept.case_keys.filter(func(key): return key in case_keys).map(func(key): return key.replace("_"," ").capitalize())
		rows.append({"id":concept.id,"name":concept.name,"scenarios":names,"cases":cases})
	return rows

## A keyboard-focusable, scrollable list; the words "Scenarios" and "Cases" carry the meaning, not colour.
static func panel() -> RichTextLabel:
	var view:=RichTextLabel.new()
	view.name="ConceptIndex"
	view.focus_mode=Control.FOCUS_ALL
	view.custom_minimum_size=Vector2(650,92)
	view.accessibility_name=L.t("Practice map: concepts and the scenarios that practise them")
	var lines: Array[String]=[L.t("Practice map")]
	for row in build():
		var cases: String=", ".join(row.cases.map(func(c): return L.t(c)))
		lines.append("%s\n  %s: %s\n  %s: %s" % [L.t(row.name),L.t("Scenarios"),", ".join(row.scenarios) if not row.scenarios.is_empty() else L.t("none yet"),L.t("Cases"),cases if not cases.is_empty() else L.t("none yet")])
	view.text="\n".join(lines)
	return view
