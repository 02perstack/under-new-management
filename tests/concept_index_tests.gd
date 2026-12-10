extends "res://tests/test_case.gd"
## ACC-313: concept-to-scenario index (#218), computed from the Training scenarios and learning cases.

const ConceptIndex=preload("res://game/ui/concept_index.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	var rows: Array=ConceptIndex.build()
	var data: Dictionary=ConceptIndex.read(ConceptIndex.CONCEPTS)
	check(rows.size()==data.concepts.size() and rows.size()>=6,"every concept is listed")
	var scenario_keys: Dictionary={}
	for keys in ConceptIndex.scenarios().values():
		for key in keys: scenario_keys[key]=true
	var case_keys: Array=ConceptIndex.case_keys()
	for concept in data.concepts:
		for key in concept.scenario_keys: check(scenario_keys.has(key),"%s: scenario key %s matches real metadata" % [concept.id,key])
		for key in concept.case_keys: check(key in case_keys,"%s: case key %s exists in the case files" % [concept.id,key])
	for concept in data.concepts:
		for name in concept.get("scenario_names",[]): check(ConceptIndex.scenarios().has(name),"%s: scenario %s exists" % [concept.id,name])
	for file in ["belt-clearance","cash-commitment","fit-check","late-kit","wrong-bottleneck"]:
		var name: String=ConceptIndex.read("res://Training/%s.json" % file).name
		check(not ConceptIndex.for_scenario(name).is_empty(),"#64: %s lists concepts" % name)
	for row in rows: check(not row.scenarios.is_empty() or not row.cases.is_empty(),"%s is practised somewhere" % row.name)
	check("Your First Shift Away" in rows.filter(func(r): return r.id=="reflection")[0].scenarios,"the first-shift-away scenario practises prediction and explanation")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.toggle_field_guide()
	await process_frame
	game.model.start_business(0,1)
	check(ConceptIndex.for_session(game.model).size()==2,"#64: a campaign shift lists concepts")
	var view: RichTextLabel=game.help_panel.find_child("ConceptIndex",true,false)
	check(view!=null and view.focus_mode==Control.FOCUS_ALL,"the guide shows a keyboard-focusable practice map")
	for row in rows: check(view.text.contains(row.name),"%s appears in the panel" % row.name)
	check(view.text.contains("Scenarios:") and view.text.contains("Cases:"),"meaning is in words, not colour")
	check(Rect2(0,0,1440,900).encloses(game.help_panel.get_global_rect()),"the guide with the practice map fits the 1440x900 canvas (scaled to 640x360)")
	L.select_locale("es")
	var spanish: RichTextLabel=ConceptIndex.panel()
	check(spanish.text.contains("Escenarios") and not spanish.text.contains("Scenarios:"),"the Spanish panel is translated")
	spanish.free()
	for row in rows: check(L.has_spanish(row.name),"%s has Spanish" % row.name)
	L.select_locale("en")
	game.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("PASS: concept index %d checks: %d concepts computed from scenario and case metadata, every key real, shown in the field guide, keyboard focus, words not colour, Spanish, fits." % [checks,rows.size()])
		quit(0)
	else:
		print("FAIL: %d concept index checks failed." % failures.size())
		quit(1)
