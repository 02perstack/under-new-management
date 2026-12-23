extends RefCounted
const Module=preload("res://game/sim/method_module.gd")
## #497-#504 plant hazard lessons, opened from the case files. Reads every case listed in Training/plant-hazards/*.json,
## so new case data appears without code. Each case shows the situation and evidence, then the learner picks a response
## and sees its benefit, cost and debrief, the unfamiliar follow-up and the labelled sources. Draft, not reviewed.

const L=preload("res://game/ui/localization.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const Lesson=preload("res://game/sim/hazard_lesson.gd")
const Workshop3D=preload("res://game/ui/workshop_3d.gd")
const DIR="res://Training/plant-hazards/"
## Lesson id -> the 3D model of the machine, thing or place it is about. Only here, not in the case files, and only where
## one truly fits: a lesson about people, a roster or a machine it does not describe has none.
const MODELS={
	"machine-guarding":"m04","stored-energy":"m18","mobile-plant-and-people":"y08","work-at-height":"world_lamp","heavy-lift":"h01",
	"noise-exposure":"m13","airborne-contaminant":"m27","hazardous-chemical-intake":"kit_drum","repetitive-manual-task":"p00",
	"near-miss-learning":"s00","chemical-spill-contain":"kit_drum","review-skipped-layout":"h03","damaged-racking":"s00","fitness-for-work-concern":"h04",
}

## Every case from every file in the folder, in file then list order.
static func cases() -> Array:
	var out: Array=[]
	for file in DirAccess.get_files_at(DIR):
		if not file.ends_with(".json"): continue
		var doc=JSON.parse_string(FileAccess.get_file_as_string(DIR+file))
		if doc is Dictionary and doc.get("cases") is Array:
			for entry in doc.cases:
				if entry is Dictionary and entry.has("id") and entry.get("responses") is Array:
					entry.run=doc.get("run",{})
					out.append(entry)
	return out

## docs/REVIEW_POLICY.md tier 2: a player sees a lesson only once it records three different sources from a university or
## professional institute, each with a link, a jurisdiction and the date it was checked. Law and regulator sources do not count.
static func sourced(entry: Dictionary) -> bool:
	return Module.sourced(entry)

static func player_cases() -> Array:
	return cases().filter(sourced)

static func find_case(id: String, from: Array) -> Dictionary:
	for entry in from:
		if str(entry.id)==id: return entry
	return {}

## The lesson's 3D model, "" when it has none or this version of the game ships without the models.
static func model_for(id: String) -> String:
	var model: String=MODELS.get(id,"")
	return model if Workshop3D.Scene.available() and Workshop3D.Scene.records().has(model) else ""

## The Spanish text when Spanish is chosen and the case gives one, else the English.
static func text(entry: Dictionary, key: String):
	if L.spanish() and entry.get("es",{}) is Dictionary and entry.get("es",{}).has(key): return entry.es[key]
	return entry.get(key,"")

static func show_list(game, from: Array=player_cases()) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSONS")
	var lines: Array[String]=[L.t("Plant hazard lessons (draft, not reviewed). Each lesson teaches a management decision, not a task procedure. A qualified person has not checked them.")]
	for entry in from:
		var id: String=str(entry.id)
		game.report_link(str(text(entry,"title")),func(): show_case(game,id,-1,from))
	game.report_link(L.t("All case files"),func(): preload("res://game/ui/method_cases_ui.gd").show_list(game))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

## The jurisdictions a lesson rests on (from its sources, in order), with its review status.
static func basis_line(entry: Dictionary) -> String:
	var places: Array[String]=[]
	for source in entry.get("sources",[]):
		var place: String=L.t(str(source.get("jurisdiction","")))
		if not places.has(place): places.append(place)
	var current: String=L.f("Sources, version %d",[LegalBasis.version(entry)]) if LegalBasis.unchanged(entry) else L.t("The sources have changed since they were last recorded. This lesson needs a review.")
	return "%s: %s\n%s\n%s" % [L.t("Rests on"),"; ".join(PackedStringArray(places)),current,L.t(Module.label_for(entry).en)]

## The version of the sources the player last answered this lesson on, 0 when never. Kept with the player's progress.
static func answered(game, entry: Dictionary) -> int:
	return int(game.shell.campaign_progress.get_value("lesson_basis",str(entry.id),0))

static func remember(game, entry: Dictionary) -> void:
	if answered(game,entry)==LegalBasis.version(entry): return
	game.shell.campaign_progress.set_value("lesson_basis",str(entry.id),LegalBasis.version(entry))
	if game.shell.campaign_progress.save(game.shell.CAMPAIGN_PROGRESS_PATH)!=OK: game.set_status(L.t("Could not save which version of this lesson you answered."))

## What the chosen response did on a fresh floor, next to the other two; [] when the lesson is not played.
static func measured_lines(entry: Dictionary, chosen: int) -> Array[String]:
	if not Lesson.playable(entry): return []
	var results: Array=entry.responses.map(func(response): return Lesson.play(entry,response))
	var others: Array=range(results.size()).filter(func(index): return index!=chosen)
	var lines: Array[String]=[L.t("Measured in the simulation")]
	for fact in Lesson.shown(entry):
		var value:=func(index: int) -> String: return L.money(results[index][fact]) if fact=="wages" else str(results[index][fact])
		lines.append(L.f("- %s: %s (the other two responses: %s and %s)",[L.t(Lesson.FACTS[fact]),value.call(chosen),value.call(others[0]),value.call(others[1])]))
	lines.append(L.t("The lesson sets when each step happens. The game counts the rest, on a separate workshop with four people."))
	if entry.has("sim"): lines.append(str(text(entry.sim,"note")))
	return lines

static func show_case(game, id: String, chosen: int=-1, from: Array=player_cases()) -> void:
	var entry: Dictionary=find_case(id,from)
	if entry.is_empty(): return show_list(game,from)
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSON")
	var lines: Array[String]=[str(text(entry,"title")),basis_line(entry),str(text(entry,"situation"))]
	var before: int=answered(game,entry)
	if before>0 and before!=LegalBasis.version(entry): lines.append(L.f("You answered this on version %d of its sources. They are now version %d, so read it again.",[before,LegalBasis.version(entry)]))
	lines.append(L.t("Evidence")+"\n"+"\n".join(Array(text(entry,"evidence_trail")).map(func(fact): return "- "+str(fact))))
	if chosen<0:
		lines.append(L.t("Which response would you choose?"))
		for index in entry.responses.size():
			var pick: int=index
			game.report_link(str(text(entry.responses[index],"label")),func(): show_case(game,id,pick,from))
	else:
		var response: Dictionary=entry.responses[chosen]
		remember(game,entry)
		lines.append("%s\n%s" % [str(text(response,"label")),L.t("A defensible response" if response.defensible else "Not a defensible response")])
		lines.append("%s: %s\n%s: %s\n%s" % [L.t("Benefit"),str(text(response,"benefit")),L.t("Cost"),str(text(response,"cost")),str(text(response,"debrief"))])
		var measured: Array[String]=measured_lines(entry,chosen)
		if not measured.is_empty(): lines.append("\n".join(measured))
		var follow: Dictionary=entry.get("follow_up",{})
		if not follow.is_empty():
			lines.append("%s · %s\n%s\n%s" % [L.t("Follow-up"),str(text(follow,"title")),str(text(follow,"situation")),str(text(follow,"principle"))])
		var sources: Array[String]=[]
		for source in entry.get("sources",[]):
			sources.append("- %s · %s · %s\n  %s · %s" % ["jurisdiction","type","title","version","url"].map(func(key): return L.t(str(source.get(key,""))) if key in ["jurisdiction","type"] else str(source.get(key,""))))
		lines.append(L.t("Sources (not legal advice)")+"\n"+"\n".join(sources))
		game.report_link(L.t("Try another response"),func(): show_case(game,id,-1,from))
	if not model_for(id).is_empty():
		var lesson: Dictionary={"model":model_for(id),"title":str(text(entry,"title")),"situation":str(text(entry,"situation"))}
		lesson.opener=game.report_link(L.t("Look at it in 3D"),func(): Workshop3D.open(game,lesson))
	game.report_link(L.t("My notes"),func(): preload("res://game/ui/practice_journal_ui.gd").open(game,"hazard/"+id))
	game.report_link(L.t("All hazard lessons"),func(): show_list(game,from))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
