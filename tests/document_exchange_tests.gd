extends SceneTree

const Exchange=preload("res://game/ui/document_exchange.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const GhostVariants=preload("res://game/sim/ghost_variants.gd")

var paths: Array[String]=[]

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	call_deferred("verify")

func verify() -> void:
	var folder=Control.new()
	root.add_child(folder)
	var filename="document-exchange-%d.json" % Time.get_ticks_usec()
	var scenario_path="user://"+filename
	paths.append(scenario_path)
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.name="Café & fabrication"
	draft.timeline=[{"kind":"supply_delay","minute":30,"material":1,"delay_minutes":15}]
	var scenario=JSON.stringify(draft)
	var saved: Dictionary={}
	Exchange.save_json(folder,filename,scenario,func(result): saved.merge(result))
	var picker=folder.get_child(0).get_child(0)
	picker.file_selected.emit(scenario_path)
	await process_frame
	assert(saved.get("saved",false))
	var loaded: Dictionary={}
	Exchange.open_json(folder,Scenario.MAX_TEXT,func(result): loaded.merge(result))
	picker=folder.get_child(0).get_child(0)
	picker.file_selected.emit(scenario_path)
	await process_frame
	assert(loaded.get("text","")==scenario)
	var parsed=Scenario.parse(loaded.text)
	assert(parsed.has("model") and parsed.model.s.workplace.name==draft.name and parsed.model.s.timeline.size()==1)
	var model=parsed.model
	var baseline=model.copy_model()
	model.s.cap=2
	var export=JSON.stringify({"format_version":1,"current":model.s,"baseline":baseline.s,"experiment":{}})
	var comparison_path=scenario_path.get_basename()+"-comparison.json"
	paths.append(comparison_path)
	assert(Exchange.write_text(comparison_path,export).get("saved",false))
	assert(Exchange.write_text(comparison_path,"\uFEFF"+export).get("saved",false))
	var replay=GhostVariants.read_comparison(Exchange.read_text(comparison_path,GhostVariants.MAX_BYTES).text)
	assert(replay.has("plan") and replay.plan.s.cap==2 and replay.baseline.s.cap==baseline.s.cap)
	assert(Exchange.read_text(scenario_path,8).has("error"))
	assert(Exchange.read_text("user://nonexistent-document-exchange.json",1024).has("error"))
	Exchange.open_json(folder,Scenario.MAX_TEXT,func(result): loaded.merge(result,true))
	picker=folder.get_child(0).get_child(0)
	picker.canceled.emit()
	await process_frame
	assert(folder.get_child_count()==0 and loaded.get("text","")==scenario,"Cancel leaves the imported text unchanged.")
	for path in paths: DirAccess.remove_absolute(path)
	print("PASS: scenario and comparison files round-trip, native dialog signal flow, byte limit, and cancel.")
	quit()
