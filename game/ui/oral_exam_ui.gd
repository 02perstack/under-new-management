extends RefCounted
## #1575: the page for questioning a learner aloud: every decision with its three questions, to read or to print, and a form for the judgement.

const Exam=preload("res://game/sim/oral_exam.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const L=preload("res://game/ui/localization.gd")
const NOTE="The learner answers aloud, without the screen. Ask one question at a time and wait. A judgement is one instructor's opinion, not a certificate."

## The shift on the floor. `attempt` is its entry in the learner record, or "" while it is not finished.
static func of_shift(game, attempt: String) -> void:
	show(game,{"title":L.t(str(game.model.s.workplace.name)) if game.model.is_workplace() else L.f("Shift %d",[int(game.model.s.get("business",{}).get("shift",1))]),
		"decisions":Exam.of_shift(game.model,game.opening_shift),"attempt":attempt,"expected":str(game.model.s.get("workshop_guide",{}).get("notes",{}).get("prediction",""))})

## A finished role day or dilemma: the latest attempt of that case on this device.
static func of_case(game, id: String, title: String, picks: Array, dilemma: bool) -> void:
	var record=Record.new()
	record.load_record()
	var found: Array=record.data.attempts.filter(func(a): return a.scenario==("dilemma/" if dilemma else "role_day/")+id)
	show(game,{"title":title,"decisions":Exam.of_case(id,picks,L.spanish()),"attempt":found[-1].attempt_id if not found.is_empty() else "","expected":""})

static func begin(game, text: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("ORAL QUESTIONS")
	game.session_panels.directory=true
	game.report_text.set_meta("story",true)
	game.report_text.text=text

static func words(decision: Dictionary) -> String:
	var kind: String=L.t(decision.kind) # in Spanish the same words also stand inside a sentence, without a capital
	return kind[0].to_upper()+kind.substr(1)+("" if str(decision.detail).is_empty() else ": "+L.dynamic(str(decision.detail)))

static func attempt_of(id: String) -> Dictionary:
	var record=Record.new()
	record.load_record()
	for a in record.data.attempts: if a.attempt_id==id: return a
	return {}

static func verdict(row: Dictionary) -> String:
	return L.f("%s, says %s: %s",[L.t(Exam.JUDGEMENTS[row.judgement]),row.by,row.reason])

static func show(game, talk: Dictionary) -> void:
	var attempt: Dictionary=attempt_of(talk.attempt)
	var lines: Array=[talk.title,L.t(NOTE)]
	if not str(talk.expected).is_empty(): lines.append(L.f("Before the case the learner wrote: %s",[talk.expected]))
	for decision in talk.decisions:
		var judged: Dictionary=Exam.latest(attempt,decision)
		lines.append("\n".join([words(decision)]+range(3).map(func(index): return "  %d. %s" % [index+1,L.t(Exam.QUESTIONS[decision.kind][index])])+([] if judged.is_empty() else [verdict(judged)])))
	if attempt.is_empty(): lines.append(L.t("Finish the case first: there is no attempt to keep the judgement with."))
	begin(game,"\n\n".join(lines))
	if not attempt.is_empty():
		for decision in talk.decisions: game.report_link(L.f("Judge the answers: %s",[words(decision)]),func():
			game.inspector_history.push(game,func(): show(game,talk))
			ask_judgement(game,talk,decision))
	game.report_link(L.t("Save the decisions and questions to print"),func():
		Exchange.save_text(game,"oral_questions.html",page(talk),func(outcome: Dictionary): game.set_status(outcome.get("error",L.t("Questions saved. Open the page in a browser to print.")))))
	game.open_detail_report()

static func ask_judgement(game, talk: Dictionary, decision: Dictionary) -> void:
	begin(game,"\n\n".join([words(decision)]+Exam.QUESTIONS[decision.kind].map(func(question): return "• "+L.t(question))+[L.t("Write the reason first, then choose. The reason is what the learner takes home.")]))
	var reason: LineEdit=ProjectPanel.add_input(game.report_links,"Reason",L.t("The reason for your judgement"))
	reason.max_length=Exam.MAX_TEXT
	var by: LineEdit=ProjectPanel.add_input(game.report_links,"Judge",L.t("Who judges"))
	by.max_length=Exam.MAX_NAME
	by.text=str(talk.get("by",""))
	for judgement in Exam.JUDGEMENTS:
		game.report_link(L.t(Exam.JUDGEMENTS[judgement]),func():
			var record=Record.new()
			record.load_record()
			var problem: String=Exam.judge(record,talk.attempt,decision,judgement,reason.text,by.text)
			if not problem.is_empty():
				game.refuse(problem)
				return
			talk.by=by.text
			game.set_status(L.t("Judgement saved in the learner record."))
			if game.inspector_history.has_entries(game): game.inspector_history.entries.pop_back()
			show(game,talk))
	game.open_detail_report()
	reason.grab_focus()

## The decisions on the left, the questions with room for notes beside them.
static func page(talk: Dictionary) -> String:
	var rows: Array=talk.decisions.map(func(decision): return "<tr><td>%s</td><td><ol>%s</ol></td><td></td></tr>" % [Report.escape(words(decision)),"".join(Exam.QUESTIONS[decision.kind].map(func(question): return "<li>%s<br><br></li>" % Report.escape(L.t(question))))])
	return Record.printable(L.f("Oral questions: %s",[talk.title]),["<p>%s</p>" % Report.escape(L.t(NOTE)),
		"" if str(talk.expected).is_empty() else "<p>%s</p>" % Report.escape(L.f("Before the case the learner wrote: %s",[talk.expected])),
		"<table><thead><tr>%s</tr></thead><tbody>%s</tbody></table>" % ["".join(["What the learner decided","Questions","Judgement and reason"].map(func(head): return '<th scope="col">%s</th>' % Report.escape(L.t(head)))),"".join(rows)]])

## The judgements of an attempt as lines for the learner record.
static func record_lines(attempt: Dictionary) -> Array:
	return attempt.get("oral",[]).map(func(row): return L.f("  Asked aloud. %s. %s",[words(row),verdict(row)]))
