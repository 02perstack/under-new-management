extends RefCounted
## Method case files (#32 #232-#234 #236 #237 #239 #245), opened from the campaign progress board. Each file shows the
## problem first and names no method; the name appears only on the debrief of a passed case (method_cases.gd).

const L=preload("res://game/ui/localization.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const ModulePlayer=preload("res://game/ui/module_player.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Text=preload("res://game/sim/module_text.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")

static func status(model, id: String) -> String:
	if Cases.passed(model,id): return L.t("passed")
	if Cases.finished(model,id): return L.t("not passed yet")
	return L.f("%d of %d answered",[Cases.answers(model,id).size(),Cases.QUESTIONS])

static func show_list(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	var lines: Array[String]=[L.t("Case files: a problem from the floor, four decisions, then the method behind them. Pass with every answer at least partly right and 6 of 8 points; the method is named only after that.")]
	for id in Cases.cases():
		var data: Dictionary=Cases.cases()[id]
		var shown: String=L.dynamic(data.title)
		lines.append("%s · %s" % [shown,status(game.model,id)])
		game.report_link(shown,func(): show_case(game,id))
	var dilemmas: Dictionary=RoleDay.dilemmas()
	for id in dilemmas: game.report_link(L.f("Dilemma: %s (draft, not reviewed)",[RoleDay.text(dilemmas[id].title,L.spanish())]),func(): RoleDayUi.show_day(game,id,[],func(): show_list(game)))
	game.report_link(L.t("My practice journal"),func(): JournalUi.open(game))
	game.report_link(L.t("Method modules (draft, not reviewed)"),func(): ModulePlayer.show_list(game))
	var hazards=preload("res://game/ui/plant_hazard_ui.gd")
	if not hazards.player_cases().is_empty(): game.report_link(L.t("Plant hazard lessons (draft, not reviewed)"),func(): hazards.show_list(game))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

static func show_case(game, id: String) -> void:
	var model=game.model
	var data: Dictionary=Cases.cases()[id]
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILE")
	var lines: Array[String]=[L.dynamic(data.title),L.dynamic(data.situation)]
	var given: Array=Cases.answers(model,id)
	for index in given.size():
		var question: Dictionary=data.questions[index]
		var option: Dictionary=question.options[given[index]]
		lines.append("%s: %s\n%s\n%s (%d/2)" % [L.dynamic(question.criterion),L.dynamic(question.prompt),L.dynamic(option.text),L.dynamic(option.why),int(option.score)])
	if given.size()<Cases.QUESTIONS:
		var next: Dictionary=data.questions[given.size()]
		lines.append("%s: %s" % [L.dynamic(next.criterion),L.dynamic(next.prompt)])
		for index in Text.mixed(next.options.size(),[id,given.size(),int(model.s.get(Cases.KEY,{}).get(id,{}).get("tries",0))]):
			var choice: int=index
			game.report_link(L.dynamic(next.options[index].text),func():
				var said: String=Cases.answer(game.model,id,choice)
				if said.is_empty() and Cases.finished(game.model,id): said=LearnerRecord.keep_lesson("case",id,str(data.title),"%s, %d of 8" % ["passed" if Cases.passed(game.model,id) else "not passed yet",Cases.total(game.model,id)])
				game.set_status(L.t(said))
				show_case(game,id))
	else:
		# The result goes first (a compact window shows only the first line until Details is opened) and the page returns to the top, so it is read without scrolling (#1222).
		var result: Array[String]=[L.f("Score %d of 8 · %s",[Cases.total(model,id),status(model,id)])]
		if Cases.passed(model,id):
			result.append("%s\n%s" % [L.dynamic(Cases.method_name(model,id)),L.dynamic(data.reveal)])
		else:
			result.append(L.t("The method is not named yet. Every answer needs to be at least partly right, and the total needs to reach 6."))
			game.report_link(L.t("Try the case again"),func():
				Cases.retry(game.model,id)
				show_case(game,id))
		lines=result.slice(0,1)+lines.slice(0,1)+result.slice(1)+lines.slice(1)
		game.report_scroll.set_deferred("scroll_vertical",0)
	game.report_link(L.t("My notes"),func(): JournalUi.open(game,"case/"+id))
	game.report_link(L.t("All case files"),func(): show_list(game))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
