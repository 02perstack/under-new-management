extends RefCounted
## #1572: the learner's next three cases, each with the reason in one line. They come from the kinds of mistake in the learner record
## and in the daily situations. Nothing is hidden or closed: the lists with every other case stand below.
const L=preload("res://game/ui/localization.gd")
const Kinds=preload("res://game/sim/mistake_kinds.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Habit=preload("res://game/sim/daily_habit.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")
const DailyUi=preload("res://game/ui/daily_habit_ui.gd")

static func events() -> Array:
	var record=LearnerRecord.new()
	record.load_record()
	return Kinds.met(record.data,Habit.kept().get("seen",{}))

## Every case a player may open now.
static func available() -> Array:
	return Hazards.player_cases().map(func(entry): return "hazard/"+str(entry.id))+CasesUi.Cases.cases().keys().map(func(id): return "case/"+id)

static func place(key: String) -> String:
	if not key.begins_with("daily/"): return JournalUi.subject(key)
	return "%s (%s)" % [L.t("Today's situation"),DailyUi.say(Habit.habit(key.get_slice("/",1)).title)]

static func reason(row: Dictionary) -> String:
	return L.f("Why: on %s you thought “%s” in: %s. Here it is tested in another form.",[row.day,DailyUi.say(Kinds.kinds()[row.kind].title),place(row.from)])

static func show(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("My next cases").to_upper()
	game.report_text.set_meta("story",true) # the reasons are the page, so a small window never folds them away
	var found: Array=events()
	var rows: Array=Kinds.suggestions(found,available())
	for row in rows:
		var key: String=row.key
		game.report_link(JournalUi.subject(key)+"\n"+reason(row),func(): game.inspector_history.step(game,"NEXT CASES",func(): show(game),func(): CasesUi.opener(key).call(game))).name="Next_"+key.replace("/","_")
	game.report_link(L.t("All case files"),func(): game.inspector_history.step(game,"NEXT CASES",func(): show(game),func(): CasesUi.show_list(game)))
	game.report_link(L.t("All hazard lessons"),func(): game.inspector_history.step(game,"NEXT CASES",func(): show(game),func(): Hazards.show_list(game)))
	game.report_link(L.t("My progress in one skill"),func(): game.inspector_history.step(game,"NEXT CASES",func(): show(game),func(): load("res://game/ui/skill_curve_ui.gd").show(game))).name="SkillCurve"
	var lines: Array=[]
	if found.is_empty(): lines.append(L.t("Nothing is known yet. Answer a hazard lesson, a case file or a daily situation. A wrong choice there brings the same kind of mistake back here, in another case."))
	else:
		var weak: Array=Kinds.weak(found)
		if weak.is_empty(): lines.append(L.t("No kind of mistake is open. Take any case from the lists below."))
		else:
			lines.append(L.t("These cases test the kinds of mistake you made, each in another form. They are a suggestion: choose any other case if you prefer. A case that goes well takes one mistake off the list."))
			var kinds: Dictionary=Kinds.kinds()
			for row in weak: lines.append("“%s”: %d. %s" % [DailyUi.say(kinds[row.kind].title),row.open,DailyUi.say(kinds[row.kind].explain)])
			if rows.is_empty(): lines.append(L.t("You have met every case that tests them. Choose any case you want to see again."))
	lines.append(L.t("Counted from your learner record and your daily situations on this device. An AI tool sorted the answers into kinds, and no trainer has checked that."))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
