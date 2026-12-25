extends RefCounted
const Module=preload("res://game/sim/method_module.gd")
## #497-#504 plant hazard lessons, opened from the case files. Reads every case listed in Training/plant-hazards/*.json,
## so new case data appears without code. Each case shows the situation and evidence, then the learner picks a response
## and sees its benefit, cost and debrief, the unfamiliar follow-up and the labelled sources. Draft, not reviewed.

const L=preload("res://game/ui/localization.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const Lesson=preload("res://game/sim/hazard_lesson.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Scorm=preload("res://game/ui/scorm.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Workshop3D=preload("res://game/ui/workshop_3d.gd")
const ReportUi=preload("res://game/ui/hazard_report_ui.gd")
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
	return Results.text(entry,key)

static func show_list(game, from: Array=player_cases()) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSONS")
	var lines: Array[String]=[L.t("Each lesson teaches a management decision, not a task procedure.")+"\n"+preload("res://game/ui/lesson_list.gd").badge()]
	for entry in from:
		var id: String=str(entry.id)
		game.report_link(str(text(entry,"title")),func(): game.inspector_history.step(game,"HAZARD LESSONS",func(): show_list(game,from),func(): show_case(game,id,-1,from)))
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

## Lesson id -> true when the latest answer is in the learner record.
static var kept: Dictionary={}

## Each answer the player presses goes to the learner record on this device, and tells a learning platform the lesson is done.
static func keep(game, entry: Dictionary, chosen: int) -> void:
	var record=LearnerRecord.new()
	var note: String=record.load_record()
	if not note.is_empty(): game.set_status(note)
	kept[str(entry.id)]=record.add_attempt(Results.attempt(entry,entry.responses[chosen])).is_empty() and record.save_record()
	if not kept[str(entry.id)]: game.refuse("Could not save the learner record.")
	var sent: String=Scorm.lesson_done(str(entry.id))
	if not sent.is_empty(): game.set_status(sent)

static func trainer(game) -> bool:
	return game.shell.settings.get_value("gameplay","trainer_controls",false) or game.has_node("WorkshopSession")

## Results already played in this session, by the lesson's own content.
static var played: Dictionary={}

## The lesson being played while the player reads it, and how much of each frame that may take, in microseconds.
static var job: Dictionary={}
const FRAME_SHARE=5000

## Plays the lesson a little each frame for as long as its page is open, then calls `ready`. Leaving the page stops the
## work, and coming back goes on from there.
static func prepare(game, entry: Dictionary, ready: Callable=Callable()) -> void:
	if not Lesson.playable(entry) or played.has(entry.hash()): return
	if job.get("entry")!=entry: job=Lesson.job(entry)
	var mine: Dictionary=job
	var page: Button=game.report_links.get_child(-1) # every page makes its own links, so this one lives as long as the page
	var tree: SceneTree=game.get_tree()
	while true:
		await tree.process_frame
		if not is_instance_valid(page) or page.is_queued_for_deletion() or not is_same(job,mine): return
		if not page.is_visible_in_tree(): continue # behind a menu for a moment: the open page still promises its figures
		if Lesson.work(mine,FRAME_SHARE): break
	played[entry.hash()]=Lesson.means(mine)
	job={}
	if ready.is_valid(): ready.call()

## Every response played on its own fresh floor: one row per fact, as the chart draws it; [] when it has not been played.
static func measured(entry: Dictionary) -> Array:
	if not played.has(entry.hash()): return []
	var results: Array=played[entry.hash()]
	return Lesson.shown(entry).map(func(fact):
		var values: Array=results.map(func(out): return int(out[fact]))
		return {"name":L.t(Lesson.FACTS[fact]),"values":values,"shown":values.map(func(value): return L.money(value) if fact=="wages" else str(value))})

## The chosen response's results in words, next to the other two in the order they were offered.
static func measured_lines(entry: Dictionary, chosen: int, rows: Array) -> Array[String]:
	var others: Array=range(entry.responses.size()).filter(func(index): return index!=chosen)
	var lines: Array[String]=[L.t("Measured in the simulation")]
	for row in rows: lines.append(L.f("- %s: %s (the other two responses: %s and %s)",[row.name,row.shown[chosen],row.shown[others[0]],row.shown[others[1]]]))
	lines.append(L.t("The lesson sets when each step happens. The game counts the rest on a separate workshop with four people, and shows the average of three starts."))
	if entry.has("sim"): lines.append(str(text(entry.sim,"note")))
	return lines

## Lesson id -> the response the player expected to measure the most risk, -1 when they skipped the question. Asked once
## for each lesson in a session, before its figures are first shown. It is never saved or scored.
static var guesses: Dictionary={}

## A response's name short enough for one line on a phone. The player has just read it in full.
static func short_name(response: Dictionary) -> String:
	return PageChart.short(str(text(response,"label")))

## Between the player's choice and its result: one optional guess.
static func ask_guess(game, id: String, chosen: int, from: Array) -> void:
	var entry: Dictionary=find_case(id,from)
	keep(game,entry,chosen)
	if guesses.has(id) or not Lesson.playable(entry): return show_case(game,id,chosen,from)
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSON")
	game.report_text.set_meta("story",true)
	for index in range(entry.responses.size())+[-1]:
		var label: String=L.t("Skip this and show the result") if index<0 else L.f("My guess: %s",[short_name(entry.responses[index])])
		game.report_link(label,func():
			guesses[id]=index
			show_case(game,id,chosen,from))
	game.report_text.text="%s\n\n%s\n\n%s\n%s" % [str(text(entry,"title")),
		L.f("Before you see the figures: which response will come out highest here?\n“%s”",[L.t(Lesson.FACTS[Lesson.shown(entry)[0]])]),
		L.f("Your choice: %s",[short_name(entry.responses[chosen])]),L.t("Just a guess: it is not scored or saved.")]
	game.open_detail_report()
	game.report_links.get_children().filter(func(part): return not part.is_queued_for_deletion())[0].grab_focus() # one press answers, with keys or a controller too
	prepare(game,entry)

## What the player expected next to what was measured; "" without a guess. No right or wrong: the figures speak.
static func guess_line(entry: Dictionary, rows: Array) -> String:
	var guess: int=guesses.get(str(entry.id),-1)
	if guess<0 or rows.is_empty(): return ""
	var highest: int=rows[0].values.max()
	if rows[0].values[guess]==highest: return L.f("Just as you guessed. The highest figure came with: %s",[short_name(entry.responses[guess])]) # also when two share it
	var most: int=rows[0].values.find(highest)
	return L.f("You guessed: %s\nThe highest figure came with: %s",[short_name(entry.responses[guess]),short_name(entry.responses[most])])

static func show_case(game, id: String, chosen: int=-1, from: Array=player_cases()) -> void:
	var entry: Dictionary=find_case(id,from)
	if entry.is_empty(): return show_list(game,from)
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSON")
	game.report_text.set_meta("story",true) # the case is read before choosing, so a small window never folds it away
	game.report_text.set_meta("links_first",chosen>=0)
	var lines: Array[String]=[str(text(entry,"title"))]
	var before: int=answered(game,entry)
	if before>0 and before!=LegalBasis.version(entry): lines.append(L.f("You answered this on version %d of its sources. They are now version %d, so read it again.",[before,LegalBasis.version(entry)]))
	var case: Array[String]=[str(text(entry,"situation")),L.t("Evidence")+"\n"+"\n".join(Array(text(entry,"evidence_trail")).map(func(fact): return "- "+str(fact)))]
	var rows: Array=[]
	var verdict: String=""
	if chosen<0:
		lines.insert(1,basis_line(entry))
		lines.append_array(case)
		lines.append(L.t("Which response would you choose?"))
		for index in entry.responses.size():
			var pick: int=index
			game.report_link(str(text(entry.responses[index],"label")),func(): ask_guess(game,id,pick,from))
	else:
		var response: Dictionary=entry.responses[chosen]
		remember(game,entry)
		rows=measured(entry)
		verdict=L.t("A defensible response" if response.defensible else "Not a defensible response")
		lines.append("%s\n%s" % [str(text(response,"label")),verdict])
		if kept.get(id,false): lines.append(L.t("Your answer is in your learner record on this device. It has no score."))
		lines.append("%s: %s\n%s: %s\n%s" % [L.t("Benefit"),str(text(response,"benefit")),L.t("Cost"),str(text(response,"cost")),str(text(response,"debrief"))])
		if not rows.is_empty(): lines.append("\n".join(measured_lines(entry,chosen,rows)))
		elif Lesson.playable(entry): verdict+="\n"+L.t("Still playing the three responses. The figures appear here in a moment.")
		var follow: Dictionary=entry.get("follow_up",{})
		if not follow.is_empty():
			lines.append("%s · %s\n%s\n%s" % [L.t("Follow-up"),str(text(follow,"title")),str(text(follow,"situation")),str(text(follow,"principle"))])
		lines.append_array(case+[basis_line(entry)]) # already read before choosing, so it comes after the answer
		var sources: Array[String]=[]
		for source in entry.get("sources",[]):
			sources.append("- %s · %s · %s\n  %s · %s" % ["jurisdiction","type","title","version","url"].map(func(key): return L.t(str(source.get(key,""))) if key in ["jurisdiction","type","version"] else str(source.get(key,""))))
		lines.append(L.t("Sources (not legal advice)")+"\n"+"\n".join(sources))
		game.report_link(L.t("Try another response"),func(): show_case(game,id,-1,from))
	if not model_for(id).is_empty():
		var lesson: Dictionary={"model":model_for(id),"title":str(text(entry,"title")),"situation":str(text(entry,"situation"))}
		lesson.opener=game.report_link(L.t("Look at it in 3D"),func(): Workshop3D.open(game,lesson))
	game.report_link(L.t("My notes"),func(): preload("res://game/ui/practice_journal_ui.gd").open(game,"hazard/"+id))
	if trainer(game): game.report_link(L.t("Save the facilitator guide (contains the answers)"),func(): ReportUi.save_guides(game,[entry],"facilitator_guide_%s.md" % id))
	game.report_link(L.t("All hazard lessons"),func(): game.inspector_history.up(game,"HAZARD LESSONS",func(): show_list(game,from)))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
	if chosen>=0 and Lesson.playable(entry): # the verdict and the guess stand above the chart, so a phone shows them first
		game.session_panels.note(game.session_panels.briefing,"\n".join([verdict,guess_line(entry,rows)]).strip_edges())
		game.session_panels.briefing.show()
	prepare(game,entry,func():
		if chosen<0: return
		var held=game.get_viewport().gui_get_focus_owner()
		var name_held: String=held.text if held is Button else ""
		show_case(game,id,chosen,from)
		for link in game.report_links.get_children(): # a player already on their way to a link stays on it
			if link.text==name_held and not link.is_queued_for_deletion(): link.grab_focus())
	if not rows.is_empty(): game.session_panels.add_chart(PageChart.compare(L.t("What each response measured"),entry.responses.map(func(response): return str(text(response,"label"))),rows,chosen,guesses.get(id,-1)))
