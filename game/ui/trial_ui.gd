extends RefCounted
## Epic #1491: the pages and dialogs of a fair trial. A follow-up some weeks later (#1531), results by a group that learners named
## themselves (#1540), and the study file a volunteer can save (#1543). The rules are in cohort_view.gd, learner_record.gd and study_file.gd.

const L=preload("res://game/ui/localization.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const CohortView=preload("res://game/sim/cohort_view.gd")
const StudyFile=preload("res://game/sim/study_file.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const QUESTIONS=[["first_language","First language"],["years_in_job","Years in this kind of job"]]
const WIDE=520
const BESIDE="Beside another page, or the same page before somebody joined or left, a figure can still give away one person's score. Do not pass on two such figures."

static func form(dialog_name: String, title: String, intro: String) -> ConfirmationDialog:
	var dialog=ConfirmationDialog.new()
	dialog.name=dialog_name
	dialog.title=title
	var body=VBoxContainer.new()
	body.name="Body"
	dialog.add_child(body)
	add_label(body,intro)
	return dialog

static func add_label(body: Control, text: String) -> void:
	var label=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=WIDE
	body.add_child(label)

static func add_field(dialog: ConfirmationDialog, key: String, label: String, value: String, most: int) -> LineEdit:
	var body: Control=dialog.get_node("Body")
	add_label(body,label)
	var field=LineEdit.new()
	field.name=key
	field.max_length=most
	field.text=value
	field.accessibility_name=label
	body.add_child(field)
	dialog.register_text_enter(field)
	return field

## #1783: optional, in the learner's own words, and taken out again when the field is emptied.
static func edit_about(game, back: Callable) -> void:
	var record=LearnerRecord.new()
	record.load_record()
	var about: Dictionary=record.data.get("about",{})
	var dialog=form("AboutYou",L.t("Questions about you (optional)"),L.t("You can leave every question empty. Your answers go into your learner record, and your trainer can read them when you hand over that file. They are used only to see whether the lessons work as well for one group as for another."))
	var language=add_field(dialog,"Language",L.t("First language"),str(about.get("first_language","")),LearnerRecord.LANGUAGE_MAX)
	add_label(dialog.get_node("Body"),L.t("Years in this kind of job"))
	var years=OptionButton.new()
	years.name="Years"
	years.accessibility_name=L.t("Years in this kind of job")
	years.add_item(L.t("No answer"))
	for choice in LearnerRecord.YEARS: years.add_item(L.t(choice))
	years.select(LearnerRecord.YEARS.find(about.get("years_in_job",""))+1)
	dialog.get_node("Body").add_child(years)
	dialog.confirmed.connect(func():
		record.set_about(language.text,"" if years.selected<1 else LearnerRecord.YEARS[years.selected-1])
		game.answer("" if record.save_record() else "Could not save the learner record.",L.t("Your answers are saved in your learner record."))
		dialog.queue_free()
		back.call())
	game.report_dialogs.popup_work_dialog(dialog)

## #1787: an assessor says that a run is a follow-up, on which day it was done and what it checks. No purpose takes the mark away.
static func mark_follow_up(game, record, attempt: Dictionary, back: Callable) -> void:
	var known=attempt.get("follow_up")
	var dialog=form("FollowUp",L.t("Follow-up attempt"),L.t("Use this for a new but similar problem some weeks after the session. Leave the purpose empty when this is not a follow-up."))
	if LearnerRecord.met_before(record.data.attempts,record.data.get("opened",{}),attempt): add_label(dialog.get_node("Body"),L.t("This learner had met this case before, so the score may show memory and not the skill. Choose a case they have not opened next time."))
	var day=add_field(dialog,"Day",L.t("Day of the attempt (YYYY-MM-DD)"),str(attempt.get("finished","")).left(10) if known==null else known.date,10)
	var purpose=add_field(dialog,"Purpose",L.t("What does it check?"),"" if known==null else known.purpose,LearnerRecord.PURPOSE_MAX)
	dialog.confirmed.connect(func():
		var mark=null if purpose.text.strip_edges().is_empty() else {"date":day.text.strip_edges(),"purpose":purpose.text.strip_edges()}
		game.answer(record.update_attempt(attempt.attempt_id,{"follow_up":mark}),L.t("Follow-up saved." if mark!=null else "This attempt is not a follow-up."))
		dialog.queue_free()
		back.call())
	game.report_dialogs.popup_work_dialog(dialog)

static func begin(game, title: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("COHORT VIEW")
	game.session_panels.report_header.text=title.to_upper()

static func points(value: float) -> String:
	return L.num(snappedf(value,0.1))

## #1790: who came back stands beside the scores, so a good mean of the few who returned is not read as the result of all.
static func show_follow_up(game, records: Array, back: Callable) -> void:
	begin(game,L.t("Follow-up some weeks later"))
	var seen: Dictionary=CohortView.follow_up(records)
	var lines: Array=[L.f("Invited: %d. Came back: %d. Stopped before the end: %d. Did not come back: %d.",[seen.invited,seen.returned,seen.stopped,seen.missing]),
		L.t("Invited means every learner with an attempt in this list. Learners whose record you never received are not counted, so add them yourself."),
		L.t("Stopped means that somebody opened a follow-up case, on or after the day the first learner took it, and did not finish it.")]
	if seen.unmarked>0: lines.append(L.f("%d of those who came back finished a follow-up case, but the run is not marked as a follow-up, so its score is not used. Mark it under Score this run.",[seen.unmarked]))
	if seen.assessed==0: lines.append(L.t("No follow-up has been assessed yet. After a run of a new but similar case, turn on Trainer controls and mark it under Score this run on the shift report."))
	else:
		lines.append(L.f("Learners with an assessed follow-up: %d. Those who also have an earlier score: %d.",[seen.assessed,seen.paired]))
		lines.append(L.f("Scores from fewer than %d learners are never shown here, and no two figures on this page that would give away so few.",[CohortView.MIN_GROUP])+" "+L.t(BESIDE))
		if seen.after!=null: lines.append(L.f("Mean score at the follow-up: %s, from %d learners.",[points(seen.after),seen.assessed]))
		if seen.familiar>0: lines.append(L.f("%d of them had met the case before, so their scores may show memory and not the skill.",[seen.familiar]))
		if seen.before!=null and seen.paired==seen.assessed: lines.append(L.f("The same learners before: %s.",points(seen.before)))
		elif seen.before!=null: lines.append(L.f("%d of them also have an earlier score: %s before and %s at the follow-up.",[seen.paired,points(seen.before),points(seen.after_paired)]))
		if seen.criteria_from>0: lines.append(L.f("What lasted and what faded, from %d learners with both assessments. Each criterion goes from 0 to 2.",[seen.criteria_from])+" "+L.t("What faded most comes first." if seen.criteria[0].after<seen.criteria[0].before else "No criterion fell, and the one that rose least comes first.")+"\n"+
			"\n".join(seen.criteria.map(func(row): return L.f("%s: %s before, %s at the follow-up",[L.t(game.report_dialogs.LEVEL_WORDS[row.criterion][0]),points(row.before),points(row.after)]))))
		if seen.before_missing!=null: lines.append(L.f("Learners without an assessed follow-up scored %s before. If that differs, the people who came back are not typical.",points(seen.before_missing)))
		lines.append(L.t("The cases differ, so a small change in the score says little. A learner who did not come back is never counted as zero."))
	game.report_link(L.t("Back"),back)
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

## #1785 and #1789: only groups that are large enough, and the difference with its uncertainty in plain words.
static func show_groups(game, records: Array, policy: String, question: String, back: Callable) -> void:
	begin(game,L.t("Results by group"))
	var found: Dictionary=CohortView.groups(records,question,policy)
	var lines: Array=[L.f("Question: %s. Each learner with an assessed case counts once, with the mean of their cases.",[L.t(QUESTIONS.filter(func(row): return row[0]==question)[0][1])]),
		L.f("A group of fewer than %d learners is never shown here.",[CohortView.MIN_GROUP])+" "+L.t(BESIDE)]
	for row in found.shown: row.name=L.t(row.name) if question=="years_in_job" else row.name
	for row in found.shown: lines.append(L.f("%s: mean %s from %d learners, range %s to %s",[row.name,points(row.mean),row.n,points(row.low),points(row.high)]))
	if found.shown.is_empty(): lines.append(L.f("No group is large enough to show. Learners with an assessed case: %d.",[found.learners]))
	elif found.rest>0: lines.append(L.f("Not shown, because the group is too small or the question was not answered: %d learners.",[found.rest]))
	for index in found.differences.size():
		var gap: Dictionary=found.differences[index]
		var pair: Array=[found.shown[0].name,found.shown[index+1].name]
		lines.append(L.f("%s and %s: the difference in the mean score is %s points, and anything from %s to %s fits the data.",pair+[points(gap.gap),points(gap.low),points(gap.high)])+" "+
			(L.t("That is too uncertain to say which group did better.") if not gap.clear else L.f("%s scored higher in this class. The figures do not say why: the groups can differ in other ways, such as the cases they took.",[pair[0] if gap.gap>0 else pair[1]])))
	if found.shown.size()==1: lines.append(L.t("One group alone cannot be compared."))
	for row in QUESTIONS:
		var other: Array=row
		if other[0]!=question: game.report_link(L.f("Group by: %s",[L.t(other[1])]),func(): show_groups(game,records,policy,other[0],back))
	game.report_link(L.t("Back"),back)
	game.report_text.text="\n\n".join(lines)
	if not found.shown.is_empty(): game.session_panels.add_chart(PageChart.ranges(L.t("Mean score of each group"),found.shown))
	game.open_detail_report()

## #1786 and #1788: everything the file holds is shown first. It is written only after the volunteer has chosen a place for it.
static func open_study(game) -> void:
	var record=LearnerRecord.new()
	record.load_record()
	var text: String=StudyFile.text(record.data)
	var dialog=form("StudyFile",L.t("Take part in a study (optional)"),L.t("If somebody who runs a study has asked you, you can give them this file. It holds the figures below and nothing else: no name, date, score or text of yours. You can use the whole game without it. Nothing is sent; you choose where the file goes."))
	dialog.ok_button_text=L.t("Save study file…")
	var preview=TextEdit.new()
	preview.name="Preview"
	preview.text=StudyFile.preview(text)
	Exchange.read_only(preview)
	preview.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	preview.custom_minimum_size=Vector2(WIDE,250)
	preview.accessibility_name=L.t("Contents of the study file")
	dialog.get_node("Body").add_child(preview)
	dialog.confirmed.connect(func():
		Exchange.save_json(game,"under-new-management-study.json",text,func(outcome: Dictionary): game.answer(outcome.get("error",""),L.t("Study file saved. Nothing was sent.")))
		dialog.queue_free())
	game.report_dialogs.popup_work_dialog(dialog)
