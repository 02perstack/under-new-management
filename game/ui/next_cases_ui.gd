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

## Every case a player can answer now. A case file that was passed in this game stays as it is.
static func available(model) -> Array:
	return Hazards.player_cases().map(func(entry): return "hazard/"+str(entry.id))+CasesUi.Cases.cases().keys().filter(func(id): return not CasesUi.Cases.passed(model,id)).map(func(id): return "case/"+id)

static func place(key: String) -> String:
	if not key.begins_with("daily/"): return JournalUi.subject(key)
	return "%s (%s)" % [L.t("Today's situation"),DailyUi.say(Habit.habit(key.get_slice("/",1)).title)]

## Where the kind (MistakeKinds.weak) was met last.
static func last_place(row: Dictionary) -> String:
	# The record is the learner's own. The daily situations are in the journal, which everybody at this computer shares.
	var who: String="On %s somebody at this computer thought so in: %s." if row.key.begins_with("daily/") else "On %s you thought so in: %s."
	return " "+L.f(who,[row.day,place(row.key)])

## Why no case can be offered for this open kind (MistakeKinds.weak), "" when one can.
static func nothing_left(row: Dictionary, model) -> String:
	if not Kinds.fits(row,available(model)).is_empty(): return ""
	var held: Array=Hazards.cases().filter(func(entry): return Hazards.Reviews.only and Hazards.sourced(entry) and not Hazards.signed(entry)).map(func(entry): return "hazard/"+str(entry.id))
	held=Kinds.fits(row,held)
	if not held.is_empty(): return " "+L.f("%d lessons that test this are held back, because only reviewed lessons are open on this device. Nothing else can be answered now.",[held.size()])
	return " "+L.t("Nothing is left that can test this: each of its cases was answered already, and the same case again tests your memory.")

static func show(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("My next cases").to_upper()
	game.report_text.set_meta("story",true) # the reasons are the page, so a small window never folds them away
	var found: Array=events()
	var rows: Array=Kinds.suggestions(found,available(game.model))
	var kinds: Dictionary=Kinds.kinds()
	for row in rows:
		var key: String=row.key
		var next: Button=game.report_link(JournalUi.subject(key)+"\n"+L.f("Why: “%s”",[DailyUi.say(kinds[row.kind].title)]),func(): game.inspector_history.step(game,"NEXT CASES",func(): show(game),func(): CasesUi.opener(key).call(game)))
		next.name="Next_"+key.replace("/","_")
		next.alignment=HORIZONTAL_ALIGNMENT_LEFT
	game.report_link(L.t("All case files"),func(): game.inspector_history.step(game,"NEXT CASES",func(): show(game),func(): CasesUi.show_list(game)))
	game.report_link(L.t("All hazard lessons"),func(): game.inspector_history.step(game,"NEXT CASES",func(): show(game),func(): Hazards.show_list(game)))
	game.report_link(L.t("My progress in one skill"),func(): game.inspector_history.step(game,"NEXT CASES",func(): show(game),func(): load("res://game/ui/skill_curve_ui.gd").show(game))).name="SkillCurve"
	var lines: Array=[]
	if found.is_empty(): lines.append(L.t("Nothing is known yet. Answer a hazard lesson, a case file or a daily situation. A wrong choice there brings the same kind of mistake back here, in another case."))
	else:
		var weak: Array=Kinds.weak(found)
		if weak.is_empty(): lines.append(L.t("No kind of mistake is open. Take any case from the lists below."))
		else:
			if not rows.is_empty(): lines.append(L.t("These cases test the kinds of mistake below, each in another form. They are a suggestion: choose any other case if you prefer. A case that goes well takes one mistake off the list, and the same case counts only once."))
			for row in weak: lines.append("“%s”: %d. %s%s%s" % [DailyUi.say(kinds[row.kind].title),row.open,DailyUi.say(kinds[row.kind].explain),last_place(row),nothing_left(row,game.model)])
	lines.append(L.t("Counted from your learner record and from the daily situations on this device, whoever answered them. An AI tool sorted the answers into kinds, and no trainer has checked that."))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
