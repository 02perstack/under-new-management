extends RefCounted
## #497-#504 plant hazard lessons, opened from the case files. Reads every case listed in Training/plant-hazards/*.json,
## so new case data appears without code. Each case shows the situation and evidence, then the learner picks a response
## and sees its benefit, cost and debrief, the unfamiliar follow-up and the labelled sources. Draft, not reviewed.

const L=preload("res://game/ui/localization.gd")
const DIR="res://Training/plant-hazards/"

## Every case from every file in the folder, in file then list order.
static func cases() -> Array:
	var out: Array=[]
	for file in DirAccess.get_files_at(DIR):
		if not file.ends_with(".json"): continue
		var doc=JSON.parse_string(FileAccess.get_file_as_string(DIR+file))
		if doc is Dictionary and doc.get("cases") is Array:
			for entry in doc.cases:
				if entry is Dictionary and entry.has("id") and entry.get("responses") is Array: out.append(entry)
	return out

## docs/REVIEW_POLICY.md tier 2: a player sees a lesson only once it records three different sources from a university or
## professional institute, each with a link, a jurisdiction and the date it was checked. Law and regulator sources do not count.
static func sourced(entry: Dictionary) -> bool:
	var sources=entry.get("sources",[])
	if not sources is Array: return false
	var found: Dictionary={}
	var date:=RegEx.create_from_string("^\\d{4}-\\d{2}-\\d{2}$")
	for source in sources:
		if not source is Dictionary or str(source.get("type","")) not in ["university","professional institute"]: continue
		var url: String=str(source.get("url",""))
		url=url.get_slice("#",0).trim_suffix("/")
		if not url.begins_with("https://") or url.length()<12: continue
		if str(source.get("jurisdiction") if source.get("jurisdiction") is String else "").strip_edges().to_lower() in ["","to be confirmed"]: continue
		if date.search(str(source.get("checked","")))==null: continue
		found[url]=true
	return found.size()>=3

static func player_cases() -> Array:
	return cases().filter(sourced)

static func find_case(id: String, from: Array) -> Dictionary:
	for entry in from:
		if str(entry.id)==id: return entry
	return {}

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
		if not places.has(str(source.get("jurisdiction",""))): places.append(str(source.get("jurisdiction","")))
	return "%s: %s\n%s" % [L.t("Rests on"),"; ".join(PackedStringArray(places)),L.t("Research-based, not reviewed by a qualified person")]

static func show_case(game, id: String, chosen: int=-1, from: Array=player_cases()) -> void:
	var entry: Dictionary=find_case(id,from)
	if entry.is_empty(): return show_list(game,from)
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSON")
	var lines: Array[String]=[str(text(entry,"title")),basis_line(entry),str(text(entry,"situation"))]
	lines.append(L.t("Evidence")+"\n"+"\n".join(Array(text(entry,"evidence_trail")).map(func(fact): return "- "+str(fact))))
	if chosen<0:
		lines.append(L.t("Which response would you choose?"))
		for index in entry.responses.size():
			var pick: int=index
			game.report_link(str(text(entry.responses[index],"label")),func(): show_case(game,id,pick,from))
	else:
		var response: Dictionary=entry.responses[chosen]
		lines.append("%s\n%s" % [str(text(response,"label")),L.t("A defensible response" if response.defensible else "Not a defensible response")])
		# Benefit and cost have no Spanish in the case data yet; they show in English.
		lines.append("%s: %s\n%s: %s\n%s" % [L.t("Benefit"),str(response.benefit),L.t("Cost"),str(response.cost),str(text(response,"debrief"))])
		var follow: Dictionary=entry.get("follow_up",{})
		if not follow.is_empty():
			lines.append("%s · %s\n%s\n%s" % [L.t("Follow-up"),str(text(follow,"title")),str(text(follow,"situation")),str(text(follow,"principle"))])
		var sources: Array[String]=[]
		for source in entry.get("sources",[]):
			sources.append("- %s · %s · %s\n  %s · %s" % ["jurisdiction","type","title","version","url"].map(func(key): return str(source.get(key,""))))
		lines.append(L.t("Sources (not legal advice)")+"\n"+"\n".join(sources))
		game.report_link(L.t("Try another response"),func(): show_case(game,id,-1,from))
	game.report_link(L.t("All hazard lessons"),func(): show_list(game,from))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
