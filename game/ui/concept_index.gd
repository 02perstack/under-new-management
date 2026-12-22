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
			if practises(concept,name,all[name]): names.append(name)
		names.sort()
		var cases: Array=concept.case_keys.filter(func(key): return key in case_keys).map(func(key): return key.replace("_"," ").capitalize())
		rows.append({"id":concept.id,"name":concept.name,"scenarios":names,"cases":cases})
	return rows

static func practises(concept: Dictionary, name: String, keys: Array) -> bool:
	return name in concept.get("scenario_names",[]) or concept.scenario_keys.any(func(key): return key in keys)

## #64: controls that already work as the concept they name. The cap is a work-in-progress limit, not Kanban:
## it holds back release but sends no replenishment signal.
const CONTROLS={
	"wip":["WIP limit","Work-in-progress limit"],
	"release":["Release rule","Release paced by the constraint"],
	"buffer":["Station output buffer","Buffer limit between steps"],
	"baseline":["Fork baseline","Controlled comparison against a baseline"],
	"hold":["Quality hold","Containment of suspect work"],
	"tooling":["Quick-change tooling","Setup reduction"],
	"coaching":["Coach the setup","Training and cross-training"],
}

static func label(control: String) -> String:
	return L.f("Concept: %s",L.t(CONTROLS[control][1]))

## The HUD asks on every sync, so the Training folder is read once per scenario.
static var practised: Dictionary={}

static func for_scenario(name: String) -> Array:
	if not practised.has(name):
		var keys: Array=scenarios().get(name,[])
		practised[name]=read(CONCEPTS).get("concepts",[]).filter(func(concept): return practises(concept,name,keys)).map(func(concept): return concept.name)
	return practised[name]

## #64: the mechanisms each campaign chapter is built around, by sector; the finale has its own.
const CAMPAIGN=[["Layout and walking distance","Cash timing and commitments"],
	["Material receiving and flow","Constraint and bottleneck"],
	["Constraint and bottleneck","Cash timing and commitments"]]
const CAMPAIGN_FINALE=["People, cover and cross-training","Constraint and bottleneck"]

## #64: what this session practises, for its opening and its end. Workshop scenarios read the index above;
## the built-in shifts name the mechanisms they are built around.
static func for_session(model) -> Array:
	var names: Array=[]
	if model.is_workplace():
		names=for_scenario(String(model.s.workplace.get("name","")))
	elif model.is_campaign():
		var finale: bool=model.s.business.get("chapters",{}).get("current",{}).get("kind","")=="finale"
		names=CAMPAIGN_FINALE if finale else CAMPAIGN[int(model.s.business.sector)]
	elif model.s.get("friday",false): names=["Delivery priorities under a rush order","First-pass quality and rework"]
	elif model.s.get("workshop_guide",{}).get("kind","")=="first_shift": names=["Layout and walking distance","Controlled comparison against a baseline"]
	return names.map(func(name): return L.t(name))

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
		lines.append("%s\n  %s: %s\n  %s: %s" % [L.t(row.name),L.t("Scenarios"),", ".join(row.scenarios.map(func(name): return L.t(name))) if not row.scenarios.is_empty() else L.t("none yet"),L.t("Cases"),cases if not cases.is_empty() else L.t("none yet")])
	lines.append(L.t("Controls that practise a concept"))
	for id in CONTROLS: lines.append("  %s: %s" % [L.t(CONTROLS[id][0]),L.t(CONTROLS[id][1])])
	view.text="\n".join(lines)
	return view
