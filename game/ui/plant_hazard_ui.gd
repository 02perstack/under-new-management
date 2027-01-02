extends RefCounted
const Challenge=preload("res://game/ui/answer_challenge.gd")
const Figures=preload("res://game/sim/figure_labels.gd")
const Module=preload("res://game/sim/method_module.gd")
## #497-#504 plant hazard lessons, opened from the case files. Reads every case listed in Training/plant-hazards/*.json,
## so new case data appears without code. Each case shows the situation and evidence, then the learner picks a response
## and sees its benefit, cost and debrief, the unfamiliar follow-up and the labelled sources. Draft, not reviewed.

const L=preload("res://game/ui/localization.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const Lesson=preload("res://game/sim/hazard_lesson.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Reviews=preload("res://game/sim/review_register.gd")
const Scorm=preload("res://game/ui/scorm.gd")
const LessonLink=preload("res://game/ui/lesson_link.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Workshop3D=preload("res://game/ui/workshop_3d.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Text=preload("res://game/sim/module_text.gd")
const HardScene=preload("res://game/ui/hard_scene.gd")
const ReportUi=preload("res://game/ui/hazard_report_ui.gd")
const DIR="res://Training/plant-hazards/"
## Lesson id -> the 3D model of the machine, thing or place it is about. Only here, not in the case files, and only where
## one truly fits: a lesson about people, a roster or a machine it does not describe has none.
const MODELS={
	"machine-guarding":"m04","stored-energy":"m18","mobile-plant-and-people":"y08","work-at-height":"world_lamp","heavy-lift":"h01",
	"noise-exposure":"m13","airborne-contaminant":"m27","hazardous-chemical-intake":"kit_drum","repetitive-manual-task":"p00",
	"near-miss-learning":"s00","chemical-spill-contain":"kit_drum","review-skipped-layout":"h03","damaged-racking":"s00","fitness-for-work-concern":"h04",
}

## Where the danger of a lesson is on its model, in metres on the model, and what the lesson itself says about that place
## (T-084). The words add nothing the lesson does not say.
static var DANGERS: Dictionary={
	"machine-guarding":[[AABB(Vector3(-1.4,0.8,-0.2),Vector3(2.8,0.6,0.8))],"Here the machine cuts. The guard stands between this and the operator's hands, and the operator reaches past it."],
	"stored-energy":[[AABB(Vector3(-0.35,0.9,-0.25),Vector3(0.7,1.2,0.5))],"The ram. The work request names a fault but no isolation plan, so nothing says that it cannot move."],
	"mobile-plant-and-people":[[AABB(Vector3(-1.0,0,-1.6),Vector3(2.0,0.05,3.2))],"The middle of the crossing. Forklifts and people on their way to the break room need it at the same time."],
	"work-at-height":[[AABB(Vector3(-0.88,0.3,-0.15),Vector3(0.24,0.66,0.3)),AABB(Vector3(0.64,0.3,-0.15),Vector3(0.24,0.66,0.3))],"The mounting. Somebody has to be up here to change it, and nobody has planned how they get there."],
	"heavy-lift":[[AABB(Vector3(-0.4,0,0.0),Vector3(0.8,0.3,0.95))],"The forks. The new machine rests on these, and nobody has recorded what it weighs."],
	"noise-exposure":[[AABB(Vector3(-0.78,1.6,-0.6),Vector3(1.56,0.8,0.75))],"The drive. It rattles when the press runs fast, and people shout to be heard beside it."],
	"airborne-contaminant":[[AABB(Vector3(-0.38,1.05,0.1),Vector3(0.6,0.65,0.4))],"The grinding wheel. The dust starts here, and the hood catches the least when the batches are large."],
	"hazardous-chemical-intake":[[AABB(Vector3(-0.15,0.33,0.24),Vector3(0.3,0.28,0.06))],"The label. Nobody here has used this product, and its data sheet lists two hazards that the old one does not have."],
	"repetitive-manual-task":[[AABB(Vector3(-0.93,1.6,-0.46),Vector3(1.86,0.26,0.46))],"The shelf above the shoulder. Every carton means this reach."],
	"near-miss-learning":[[AABB(Vector3(-1.35,2.0,-0.55),Vector3(2.7,3.4,1.1))],"The pallets high up. One of them nearly fell from here onto the walkway."],
	"chemical-spill-contain":[[AABB(Vector3(-0.3,0,-0.3),Vector3(0.6,0.08,0.6))],"The seam at the foot. The liquid runs out here and towards the door."],
	"review-skipped-layout":[[AABB(Vector3(-0.4,0.05,0.25),Vector3(0.8,1.0,1.35))],"The forks at the front. On the new route, people on foot now cross in front of them."],
	"damaged-racking":[[AABB(Vector3(-1.4,0,0.3),Vector3(0.25,2.0,0.3)),AABB(Vector3(1.15,0,0.3),Vector3(0.25,2.0,0.3))],"The upright at the height of a truck. It is bent, and it holds up everything above it."],
	"fitness-for-work-concern":[[AABB(Vector3(-0.55,0.7,-1.1),Vector3(1.1,1.0,1.1))],"The driver's place. The danger is not the truck but who drives it today."],
}

## The lessons by topic (T-086). Every lesson belongs to exactly one.
const TOPICS=[
	["Machines and energy",["machine-guarding","refuse-pressure-to-skip","stored-energy","electrical-hazard","radiation-source-control","noise-exposure"]],
	["Vehicles, loads and heights",["mobile-plant-and-people","review-skipped-layout","damaged-racking","heavy-lift","work-at-height","repetitive-manual-task","slip-hazard-source"]],
	["Substances, fire and closed spaces",["hazardous-chemical-intake","airborne-contaminant","biological-exposure","chemical-spill-contain","flammable-storage","hot-work","confined-space","protective-equipment-fit"]],
	["People and working time",["fatigue-in-roster","heat-and-deadline","lone-work-arrangement","fitness-for-work-concern","young-worker-induction","bullying-report"]],
	["Emergencies and learning from them",["fire-evacuation-lead","injury-response","severe-weather-plan","near-miss-learning","contractor-onboarding"]]]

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

## #1541: each lesson as the learner's place has it. #1533: only signed ones where the group asked for that.
static func player_cases() -> Array:
	return cases().filter(func(entry): return sourced(entry) and (not Reviews.only or signed(entry))).map(func(entry): return LegalBasis.version_for(entry,Reviews.place_for("hazard/"+str(entry.id),entry)))

static func signed(entry: Dictionary) -> bool:
	var subject: String="hazard/"+str(entry.id)
	return not Reviews.signed(subject,entry,Reviews.place_for(subject,entry)).is_empty()

## What stands above a list of lessons: how many are held back and why, or how many are drafts.
static func list_note(from: Array) -> String:
	var held: int=cases().filter(func(entry): return sourced(entry) and not signed(entry)).size()
	if Reviews.only and held>0: return L.f("Only reviewed lessons are open on this device. %d of %d are held back, because no qualified person has signed them.",[held,cases().filter(sourced).size()])
	var done: int=from.filter(signed).size()
	return preload("res://game/ui/lesson_list.gd").badge() if done==0 else L.f("%d of %d lessons here were reviewed by a named person. The others are drafts.",[done,from.size()])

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
	var lines: Array[String]=[L.t("Each lesson teaches a management decision, not a task procedure.")+"\n"+L.t("Some answers end with somebody hurt. One sentence says so, without details.")+"\n"+list_note(from)]
	game.session_panels.directory=true
	for index in TOPICS.size():
		var topic: int=index
		var entries: Array=in_topic(index,from)
		if entries.is_empty(): continue
		game.report_link(L.t(TOPICS[index][0])+"\n"+L.f("%d done of %d",[entries.filter(func(entry): return answered(game,entry)>0).size(),entries.size()]),func(): game.inspector_history.step(game,"HAZARD LESSONS",func(): show_list(game,from),func(): show_topic(game,topic,from)))
	game.report_link(L.t("All case files"),func(): preload("res://game/ui/method_cases_ui.gd").show_list(game))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

static func leave(game, from: Array) -> Callable:
	return func(): game.inspector_history.up(game,"HAZARD LESSONS",func(): show_list(game,from))

## #1641: the same ways out as in a painful scene of a role day.
static func ways_out(game, entry: Dictionary, from: Array, again: Callable) -> void:
	if entry.has("warning"): HardScene.ways_out(game,leave(game,from),again)

static func in_topic(topic: int, from: Array) -> Array:
	return from.filter(func(entry): return str(entry.id) in TOPICS[topic][1])

static func show_topic(game, topic: int, from: Array=player_cases()) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSONS")
	game.session_panels.directory=true
	for entry in in_topic(topic,from):
		var id: String=str(entry.id)
		game.report_link(str(text(entry,"title"))+("\n"+L.t("Done") if answered(game,entry)>0 else ""),func(): game.inspector_history.step(game,"HAZARD TOPIC",func(): show_topic(game,topic,from),func(): show_case(game,id,-1,from)))
	game.report_link(L.t("All hazard lessons"),leave(game,from))
	game.report_text.text=L.t(TOPICS[topic][0])+"\n"+list_note(in_topic(topic,from))
	game.open_detail_report()

## The jurisdictions a lesson rests on (from its sources, in order), with its review status.
static func basis_line(entry: Dictionary) -> String:
	var places: Array[String]=[]
	for source in entry.get("sources",[]):
		var place: String=L.t(str(source.get("jurisdiction","")))
		if not places.has(place): places.append(place)
	var current: String=L.f("Sources, version %d",[LegalBasis.version(entry)]) if LegalBasis.unchanged(entry) else L.t("The sources have changed since they were last recorded. This lesson needs a review.")
	return "%s\n%s: %s\n%s\n%s" % [Reviews.place_line("hazard/"+str(entry.get("id","")),entry),L.t("Rests on"),"; ".join(PackedStringArray(places)),current,Results.status(entry)]

## The version of the sources the player last answered this lesson on, 0 when never. Kept with the player's progress.
static func answered(game, entry: Dictionary) -> int:
	return int(game.shell.campaign_progress.get_value("lesson_basis",str(entry.get("id","")),0))

static func remember(game, entry: Dictionary) -> void:
	if answered(game,entry)==LegalBasis.version(entry): return
	game.shell.campaign_progress.set_value("lesson_basis",str(entry.id),LegalBasis.version(entry))
	if game.shell.campaign_progress.save(game.shell.CAMPAIGN_PROGRESS_PATH)!=OK: game.set_status(L.t("Could not save which version of this lesson you answered."))

## Lesson id -> true when the latest answer is in the learner record.
static var kept: Dictionary={}

## Each answer the player presses goes to the learner record on this device, and tells a learning platform the lesson is done.
static func keep(game, entry: Dictionary, chosen: int, cost_named: bool) -> void:
	var record=LearnerRecord.new()
	var note: String=record.load_record()
	if not note.is_empty(): game.set_status(note)
	kept[str(entry.id)]=record.add_attempt(Results.attempt(entry,entry.responses[chosen],cost_named)).is_empty() and record.save_record()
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
	var lines: Array[String]=[L.t("An illustration from the simulation"),L.t("These figures show what each choice does to one practice hour. They are not measurements of this hazard: lessons with the same steps show the same figures. The hour ends before anybody is hurt, so the work that an injury would stop is not in them.")]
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

## Lesson id -> true when the player picked out what their latest answer costs.
static var cost_named: Dictionary={}

## Right after the choice (T-082): two of three responses are defensible, so a blind pick is not yet an answer. The player
## says what their choice costs; the three costs are the lesson's own.
static func ask_cost(game, id: String, chosen: int, from: Array) -> void:
	var entry: Dictionary=find_case(id,from)
	var shown: Dictionary=Figures.marked(entry)
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSON")
	game.session_panels.directory=true
	game.report_text.set_meta("story",true)
	for index in Text.mixed(entry.responses.size(),[id,chosen]):
		var pick: int=index
		game.report_link(str(text(shown.responses[index],"cost")),func(): ask_guess(game,id,chosen,from,pick==chosen))
	ways_out(game,entry,from,func(): ask_cost(game,id,chosen,from))
	game.report_text.text="%s\n%s\n\n%s\n\n%s" % [str(text(entry,"title")),Results.status(entry),L.f("Your choice: %s",[str(text(shown.responses[chosen],"label"))]),
		L.t("Every choice here has a price. What does yours cost? Your answer goes to your learner record with your choice.")]
	game.open_detail_report()
	prepare(game,entry)

## Between the player's choice and its result: one optional guess.
static func ask_guess(game, id: String, chosen: int, from: Array, named: bool=true) -> void:
	var entry: Dictionary=find_case(id,from)
	cost_named[id]=named
	revealed.erase(id)
	keep(game,entry,chosen,named)
	if guesses.has(id) or not Lesson.playable(entry): return show_case(game,id,chosen,from)
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSON")
	game.session_panels.directory=true
	game.report_text.set_meta("story",true)
	for index in range(entry.responses.size())+[-1]:
		var label: String=L.t("Skip this and show the result") if index<0 else L.f("My guess: %s",[short_name(entry.responses[index])])
		game.report_link(label,func():
			guesses[id]=index
			show_case(game,id,chosen,from))
	ways_out(game,entry,from,func(): ask_guess(game,id,chosen,from,named))
	game.report_text.text="%s\n%s\n\n%s\n\n%s\n%s" % [str(text(entry,"title")),Results.status(entry),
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

## Lesson id -> true once the player asked to compare their own answer to the follow-up question (T-085).
static var revealed: Dictionary={}

## The follow-up question stands on its own; what to look for comes when the player asks for it.
static func follow_up(game, parent: Control, id: String, follow: Dictionary) -> void:
	game.session_panels.note(parent,"%s · %s\n%s\n%s" % [L.t("Follow-up"),str(text(follow,"title")),str(text(follow,"situation")),L.t("Answer it for yourself first.")])
	var show_answer:=Button.new()
	show_answer.name="FollowUpAnswer"
	show_answer.text=L.t("Show what to look for")
	show_answer.custom_minimum_size.y=UiTheme.TARGET
	parent.add_child(show_answer)
	var answer: Label=game.session_panels.note(parent,str(text(follow,"principle")))
	answer.visible=revealed.get(id,false)
	show_answer.visible=not answer.visible
	show_answer.pressed.connect(func():
		revealed[id]=true
		answer.show()
		show_answer.hide()
		game.report_back.grab_focus())

static func show_case(game, id: String, chosen: int=-1, from: Array=player_cases(), warned: bool=false) -> void:
	var entry: Dictionary=find_case(id,from)
	if entry.is_empty(): return show_list(game,from)
	if chosen<0 and entry.has("warning") and not warned: return HardScene.warn(game,entry,[],func(_picks): show_case(game,id,-1,from,true),leave(game,from))
	game.clear_report_links()
	game.session_panels.set_report_style("HAZARD LESSON")
	game.report_text.set_meta("story",true) # the case is read before choosing, so a small window never folds it away
	game.report_text.set_meta("links_first",chosen>=0)
	game.session_panels.directory=chosen<0
	var foot: Control=game.session_panels.story # under the page: what is read last
	game.session_panels.empty_panel(foot)
	var basis: String=basis_line(entry)+"\n\n"+Figures.legend(entry)
	var shown: Dictionary=Figures.marked(entry)
	var lines: Array[String]=[str(text(entry,"title"))+"\n"+Results.status(entry)] # the full basis is at the foot
	var before: int=answered(game,entry)
	if before>0 and before!=LegalBasis.version(entry): lines.append(L.f("You answered this on version %d of its sources. They are now version %d, so read it again.",[before,LegalBasis.version(entry)]))
	var case: Array[String]=[str(text(shown,"situation")),L.t("Evidence")+"\n"+"\n".join(Array(text(shown,"evidence_trail")).map(func(fact): return "- "+str(fact)))]
	var rows: Array=[]
	var verdict: String=""
	if chosen<0:
		lines.append_array(case)
		lines.append(L.t("Which response would you choose?"))
		game.session_panels.note(foot,basis)
		for index in entry.responses.size():
			var pick: int=index
			game.report_link(str(text(shown.responses[index],"label")),func(): ask_cost(game,id,pick,from))
	else:
		var response: Dictionary=shown.responses[chosen]
		remember(game,entry)
		rows=measured(entry)
		verdict=L.t(Results.judgement(response))
		if cost_named.has(id): verdict+="\n"+(L.t("You also named what it costs.") if cost_named[id] else L.f("You expected another cost. It is this one: %s",[str(text(response,"cost"))]))
		lines.append("%s\n%s" % [str(text(response,"label")),verdict])
		if kept.get(id,false): lines.append(L.t("Your answer is in your learner record on this device. It has no score."))
		lines.append("%s: %s\n%s: %s\n%s" % [L.t("Benefit"),str(text(response,"benefit")),L.t("Cost"),str(text(response,"cost")),str(text(response,"debrief"))])
		if not Results.outcome(response).is_empty(): lines.append(L.t(Results.OUTCOME)+" "+Results.outcome(response))
		if not rows.is_empty(): lines.append("\n".join(measured_lines(shown,chosen,rows)))
		elif Lesson.playable(entry): verdict+="\n"+L.t("Still playing the three responses. The figures appear here in a moment.")
		if not Challenge.decision(entry).is_empty(): lines.append(Challenge.decision(entry))
		var follow: Dictionary=shown.get("follow_up",{})
		if not follow.is_empty(): follow_up(game,foot,id,follow)
		lines.append_array(case) # already read before choosing, so it comes after the answer
		var sources: Array[String]=[]
		for source in entry.get("sources",[]):
			sources.append("- %s · %s · %s\n  %s · %s" % ["jurisdiction","type","title","version","url"].map(func(key): return L.t(str(source.get(key,""))) if key in ["jurisdiction","type","version"] else str(source.get(key,""))))
		game.session_panels.note(foot,basis+"\n\n"+L.t("Sources (not legal advice)")+"\n"+"\n".join(sources))
		LessonLink.finish(game,id)
		game.report_link(L.t("Try another response"),func(): show_case(game,id,-1,from))
		game.report_link(L.t(Challenge.LINK),func(): Challenge.open(game,Challenge.fields("hazard/"+id,entry,str(text(entry,"title")),[str(text(entry.responses[chosen],"label"))]),func(): show_case(game,id,chosen,from),leave(game,from) if entry.has("warning") else Callable()))
	if not model_for(id).is_empty():
		var lesson: Dictionary={"model":model_for(id),"title":str(text(shown,"title")),"situation":str(text(shown,"situation")),"danger":DANGERS[id]}
		lesson.opener=game.report_link(L.t("Look at it in 3D"),func(): Workshop3D.open(game,lesson))
	game.report_link(L.t("My notes"),func(): preload("res://game/ui/practice_journal_ui.gd").open(game,"hazard/"+id))
	ways_out(game,entry,from,func(): show_case(game,id,chosen,from,true))
	if trainer(game): game.report_link(L.t("Save the facilitator guide (contains the answers)"),func(): ReportUi.save_guides(game,[entry],"facilitator_guide_%s.md" % id))
	game.report_link(L.t("All hazard lessons"),func(): game.inspector_history.up(game,"HAZARD LESSONS",func(): show_list(game,from)))
	foot.show()
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
	if chosen>=0 and Lesson.playable(entry): # the verdict and the guess stand above the chart, so a phone shows them first
		game.session_panels.note(game.session_panels.briefing,"\n".join([verdict,"" if Results.outcome(shown.responses[chosen]).is_empty() else L.t(Results.OUTCOME)+" "+Results.outcome(shown.responses[chosen]),guess_line(entry,rows)].filter(func(line): return not line.is_empty())))
		game.session_panels.briefing.show()
	prepare(game,entry,func():
		if chosen<0: return
		var held=game.get_viewport().gui_get_focus_owner()
		var name_held: String=held.text if held is Button else ""
		show_case(game,id,chosen,from)
		for link in game.report_links.get_children(): # a player already on their way to a link stays on it
			if link.text==name_held and not link.is_queued_for_deletion(): link.grab_focus())
	if not rows.is_empty(): game.session_panels.add_chart(PageChart.compare(L.t("Illustration: one practice hour with each response"),entry.responses.map(func(response): return str(text(response,"label"))),rows,chosen,guesses.get(id,-1)))
