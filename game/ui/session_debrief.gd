extends RefCounted
## #436: the instructor's debrief timeline for one shift, saved as a text file: game and case version, what was on the
## floor at the start, what was expected if the game recorded it, the shift log in order, and the result. Trainer only.

const L=preload("res://game/ui/localization.gd")
const Track=preload("res://game/sim/shift_track.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const Moment=preload("res://game/ui/decision_moment_ui.gd")
const LiveUi=preload("res://game/ui/live_exercise_ui.gd")
## The cases of the introductory session (docs/INTRO_SESSION.md lists their versions).
const SESSION=["shifts/shift-1-busy-machine","shifts/shift-2-same-late-orders","shifts/shift-3-everyone-qualified","short-delivery"]

## Floor handling lines left out of the timeline, so the decisions and order results can be found.
const ROUTINE=[" reserved "," picked up the batch"," issued from inventory","Released to production"]

## A case file's version: the first 12 characters of the SHA-256 of its text, the same on every checkout.
static func version_of(source: String) -> String:
	return source.replace("\r\n","\n").sha256_text().left(12)

static func routine(event: String, stages: Array) -> bool:
	# "began <process>" is handling; supervised practice and disruptions also say "began".
	return ROUTINE.any(func(part): return event.contains(part)) or stages.any(func(stage): return event.contains(" began %s." % stage))

static func case_version(name: String) -> String:
	for file in SESSION:
		var source: String=FileAccess.get_file_as_string("res://Training/%s.json" % file)
		var data=JSON.parse_string(source)
		if data is Dictionary and data.get("name")==name: return version_of(source)
	return ""

static func add_link(main) -> void:
	if not main.model.is_workplace() or main.opening_shift.is_empty(): return
	main.report_link(L.t("Export debrief timeline"),func():
		Exchange.save_text(main,"debrief_%s.md" % str(main.model.s.workplace.name).to_snake_case().replace(":","").validate_filename(),text(main),func(outcome: Dictionary):
			main.set_status(outcome.get("error",L.t("Debrief timeline exported.")))))

static func text(main) -> String:
	var opening: Dictionary=main.opening_shift
	var state: Dictionary=main.model.s
	var name: String=str(state.workplace.name)
	var lines: Array[String]=["# "+L.t("Session debrief timeline"),"",
		L.f("Game version: %s",str(ProjectSettings.get_setting("application/config/version"))),
		L.f("Case: %s",L.t(name)),L.f("Case version: %s",case_version(name) if not case_version(name).is_empty() else L.t("not a case of the introductory session")),L.f("Exported at minute %d.",int(state.minute)),
		"","## "+L.t("What was known at the start"),L.t(str(opening.workplace.get("brief",""))),L.f("Cash: %s",L.money(int(opening.cash)))]
	for worker in opening.workers:
		lines.append("- %s: %s" % [worker.name,", ".join(worker.skills.map(func(kind): return L.t(main.model.TYPES[int(kind)])))])
	lines.append(L.f("Machines: %s",", ".join(opening.stations.map(func(station): return L.t(main.model.TYPES[int(station.kind)])))))
	var stock: Array=[]
	for kind in opening.supply.stock.size(): stock.append("%s %d" % [L.t(main.model.MATERIALS[kind]),int(opening.supply.stock[kind])])
	lines.append(L.f("Stock: %s",", ".join(stock)))
	for job in opening.jobs: lines.append("- "+L.f("%s: due at minute %d",[L.job(job.name),int(job.due)]))
	lines.append_array(["","## "+L.t("What was expected")])
	var expected: Array[String]=[]
	var note: String=str(state.get("workshop_guide",{}).get("notes",{}).get("prediction",""))
	if not note.is_empty(): expected.append(L.f("Prediction recorded in the workshop: %s",note))
	var mark: Dictionary=Moment.read()
	# Only a mark of this case. The file stays on the computer, so it may be an earlier learner's.
	if mark.has("moment") and not mark.expectation.is_empty() and str(mark.moment.state.get("workplace",{}).get("name",""))==name:
		expected.append(L.f("Written at the decision mark at minute %d on this computer (check it is this learner's): %s",[int(mark.moment.minute),mark.expectation]))
	if expected.is_empty(): expected.append(L.t("Not recorded in the game. Copy it from the learner's prediction sheet:")+" ______")
	lines.append_array(expected)
	lines.append_array(["","## "+L.t("Shift log, in order"),L.t("What is above a line had happened before it; what is below followed it. Routine handling lines are left out. The log does not say why a decision was made.")])
	var before: Array=opening.get("event_history",[])
	var last: int=int(before.back().get("id",0)) if not before.is_empty() else 0
	var events: Array=state.get("event_history",[]).filter(func(event): return int(event.get("id",0))>last)
	# The game keeps a limited number of log lines.
	if not events.is_empty() and int(events[0].id)>last+1: lines.append(L.t("Earlier lines are no longer kept."))
	for event in events:
		if routine(str(event.text),main.model.TYPES): continue
		lines.append("- "+L.f("minute %d, %s",[int(event.minute),L.t(str(event.text))]))
	for part in LiveUi.sections(main.model): lines.append_array(["","## "+part[0]]+part[1].map(func(line): return "- "+line))
	lines.append_array(["","## "+L.t("What followed"),
		L.f("Orders on time: %d of %d",[main.model.on_time(),state.jobs.size()]),L.f("Cash: %s",L.money(int(state.cash))),
		L.f("Changed from the start: %s",", ".join(Track.did(opening,state).map(func(d): return L.t(d)))),
		"",L.t("Evidence that changed the learner's view:")+" ______","",L.t("A practice record, not an assessment or proof of learning.")])
	return "\n".join(lines)+"\n"
