extends RefCounted

const Units=preload("res://game/sim/units.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Model=preload("res://game/sim/simulation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const LIBRARY="user://ghost_variants"
# A comparison holds the same two factories as a save, so it takes the same limit (main.gd MAX_SAVE_BYTES).
const MAX_BYTES=67108864

static func save_variant(title: String, plan_model, baseline_model) -> String:
	title=title.strip_edges()
	if not valid_title(title): return "Enter a variant name of 1–60 characters on one line."
	if plan_model==null or baseline_model==null: return "Save a Ghost before saving a variant."
	var payload={"version":1,"engine_version":Experiment.ENGINE_VERSION,"title":title,"plan":plan_model.s,"baseline":baseline_model.s}
	var validated=restore_models(payload.duplicate(true))
	if validated.has("error"): return validated.error
	var source=JSON.stringify(payload)
	if source.to_utf8_buffer().size()>MAX_BYTES: return "This comparison exceeds the variant file size limit."
	if DirAccess.make_dir_recursive_absolute(LIBRARY)!=OK: return "Could not create the variant library."
	var path=variant_path(title)
	var pending=path+".pending"
	var file=FileAccess.open(pending,FileAccess.WRITE)
	if file==null: return "Could not open the variant file."
	file.store_string(source)
	file.flush()
	var write_error=file.get_error()
	file.close()
	if write_error!=OK: return "Could not write the variant. The previous copy was kept."
	if read_file(path).get("title","")==title:
		if DirAccess.copy_absolute(path,path+".backup")!=OK: return "Could not back up the previous variant."
	if DirAccess.rename_absolute(pending,path)!=OK: return "Could not replace the variant. The previous copy was kept."
	return ""

static func list_variants() -> Array[String]:
	var titles: Array[String]=[]
	if not DirAccess.dir_exists_absolute(LIBRARY): return titles
	for file in DirAccess.get_files_at(LIBRARY):
		if not (file.ends_with(".json") or file.ends_with(".json.backup")): continue
		var data=read_file(LIBRARY.path_join(file))
		var title: String=data.get("title","")
		if title.is_empty() or title in titles: continue
		if not file.trim_suffix(".backup")==variant_path(title).get_file(): continue
		titles.append(title)
	titles.sort_custom(func(a: String,b: String): return a.naturalnocasecmp_to(b)<0)
	return titles

static func load_variant(title: String) -> Dictionary:
	title=title.strip_edges()
	if not valid_title(title): return {"error":"Choose a named variant."}
	var path=variant_path(title)
	for candidate in [path,path+".backup"]:
		var data=read_file(candidate)
		if data.get("title","")!=title: continue
		return data
	return {"error":"No readable copy of this variant was found."}

static func read_file(path: String) -> Dictionary:
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_BYTES: return {}
	var parser=JSON.new()
	if parser.parse(file.get_as_text())!=OK: return {}
	var payload=parser.data
	if not payload is Dictionary or not Units.whole(payload.get("version"),1,1): return {}
	var title=payload.get("title")
	if not title is String or not valid_title(title): return {}
	var models=restore_models(payload)
	if models.has("error"): return {}
	models.title=title
	models.stale=Experiment.is_stale(payload)
	return models

static func restore_models(payload: Dictionary) -> Dictionary:
	Model.migrate_state(payload.get("plan")); Model.migrate_state(payload.get("baseline"))
	if not SaveValidation.check_state(payload.get("plan")) or not SaveValidation.check_state(payload.get("baseline")):
		return {"error":"The plan or the Ghost has invalid factory data."}
	var plan=Model.new()
	plan.s=SaveValidation.normalize(payload.plan)
	var baseline=Model.new()
	baseline.s=SaveValidation.normalize(payload.baseline)
	var problem: String=plan.state_problem()
	if problem.is_empty(): problem=baseline.state_problem()
	if not problem.is_empty():
		return {"error":"The plan or the Ghost has an invalid factory state: %s" % problem}
	if plan.s.minute!=baseline.s.minute or plan.shift_start()!=baseline.shift_start():
		return {"error":"The plan and the Ghost must share the same shift and minute."}
	for field in ["business","workplace","friday"]:
		if plan.s.has(field)!=baseline.s.has(field):
			return {"error":"The plan and the Ghost must come from the same game mode."}
	return {"plan":plan,"baseline":baseline}

## Saves, comparisons and scenarios share one reader: see save_validation.gd.
static func valid_title(title: String) -> bool:
	return not title.is_empty() and title.length()<=60 and not ("\n" in title or "\r" in title)

static func variant_path(title: String) -> String:
	return LIBRARY.path_join(title.sha256_text()+".json")

static func read_comparison(source: String) -> Dictionary:
	if source.to_utf8_buffer().size()>MAX_BYTES: return {"error":"Comparison exceeds the size limit."}
	var parser=JSON.new()
	if parser.parse(source)!=OK: return {"error":"Expected an Under New Management comparison export."}
	var data=parser.data
	var wrong_version: String=FileVersion.refusal(data.get("format_version")) if data is Dictionary else ""
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if not data is Dictionary or not Units.whole(data.get("format_version"),1,1): return {"error":"Expected an Under New Management comparison export."}
	var stale: bool=Experiment.is_stale(data)
	data=SaveValidation.normalize(data)
	var saved=restore_models({"plan":data.get("current"),"baseline":data.get("baseline")})
	if saved.has("error"): return saved
	var trial=data.get("experiment",{})
	if not trial is Dictionary: return {"error":"Invalid experiment settings."}
	if trial.is_empty() and (saved.plan.shift_ended() or saved.baseline.shift_ended()):
		return {"error":"This file records a completed shift. For replay, export the results of a Ghost experiment run before shift close."}
	if not trial.is_empty():
		var minutes=trial.get("minutes")
		if not minutes is int or minutes<1 or minutes>Model.SHIFT_LENGTH or trial.get("start")!=saved.plan.s.minute:
			return {"error":"Invalid trial horizon."}
		if saved.plan.shift_ended() or saved.baseline.shift_ended() or saved.plan.s.minute+minutes>saved.plan.shift_start()+Model.SHIFT_LENGTH:
			return {"error":"Invalid trial horizon."}
		var rows=trial.get("trials")
		if not rows is Array or rows.is_empty() or rows.size()>6: return {"error":"Invalid trial cases."}
		var cases: Array[Dictionary]=[]
		for row in rows:
			if not row is Dictionary or not row.get("case_name","") is String: return {"error":"Invalid trial case."}
			var item={"case_name":row.get("case_name","Trial")}
			for key in Experiment.STRESS_LIMITS:
				var value=row.get(key)
				if not value is int or value<0 or value>Experiment.STRESS_LIMITS[key]: return {"error":"Invalid trial stress."}
				item[key]=value
			cases.append(item)
		saved.cases=cases
	saved.trial=trial
	saved.stale=stale
	return saved

