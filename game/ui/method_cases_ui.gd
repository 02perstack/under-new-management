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
const Lessons=preload("res://game/ui/lesson_list.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const HardScene=preload("res://game/ui/hard_scene.gd")
const LessonLink=preload("res://game/ui/lesson_link.gd")
const Mistakes=preload("res://game/sim/mistake_kinds.gd")

static func status(model, id: String) -> String:
	if Cases.passed(model,id): return L.t("passed")
	if Cases.finished(model,id): return L.t("not passed yet")
	return L.f("%d of %d answered",[Cases.answers(model,id).size(),Cases.QUESTIONS])

## How many cases this factory has passed, of how many.
static func passed_line(model) -> String:
	var all: Array=Cases.cases().keys()
	return L.f("%d of %d passed",[all.filter(func(id): return Cases.passed(model,id)).size(),all.size()])

## The first case after `id` that is not passed, "" when all are.
static func next_case(model, id: String) -> String:
	var all: Array=Cases.cases().keys()
	var after: Array=(all.slice(all.find(id)+1)+all).filter(func(other): return other!=id and not Cases.passed(model,other))
	return "" if after.is_empty() else after[0]

static func show_list(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	for id in Cases.cases():
		game.report_link("%s\n%s" % [L.dynamic(Cases.cases()[id].title),status(game.model,id)],func(): game.inspector_history.step(game,"CASE FILES",func(): show_list(game),func(): show_case(game,id)))
	game.report_link(L.t("Dilemmas"),func(): show_dilemmas(game))
	game.report_link(L.t("Method modules"),func(): ModulePlayer.show_list(game))
	var hazards=preload("res://game/ui/plant_hazard_ui.gd")
	if hazards.cases().any(hazards.sourced): game.report_link(L.t("Plant hazard lessons"),func(): hazards.show_list(game))
	game.report_link(L.t("My practice journal"),func(): JournalUi.open(game))
	game.report_text.text="\n\n".join([passed_line(game.model),L.t("Case files: a problem from the floor, four decisions, then the method behind them. Pass with every answer at least partly right and 6 of 8 points; the method is named only after that."),Lessons.badge()])
	game.open_detail_report()

## T-020: the dilemmas have a list of their own, not a place under the case files.
static func show_dilemmas(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("Dilemmas").to_upper()
	var all: Dictionary=RoleDay.dilemmas()
	for id in all: game.report_link(RoleDay.text(all[id].title,L.spanish()),func(): game.inspector_history.step(game,"DILEMMAS",func(): show_dilemmas(game),func(): open_dilemma(game,id)))
	game.report_link(L.t(HardScene.HELP),func(): HardScene.show_help(game,func(): show_dilemmas(game)))
	game.report_link(L.t("All case files"),func(): show_list(game))
	game.report_text.text="\n\n".join([L.t("People want something from you that you should perhaps not give. There is no score."),Lessons.badge()])
	game.open_detail_report()

static func open_dilemma(game, id: String) -> void:
	var back: Callable=func(): game.inspector_history.up(game,"DILEMMAS",func(): show_dilemmas(game))
	var picks: Array=RoleDayUi.place("dilemma/"+id,id).get("picks",[])
	var begin: Callable=func(from: Array): RoleDayUi.show_day(game,id,from,back)
	if RoleDay.dilemmas()[id].has("warning"): HardScene.warn(game,RoleDay.dilemmas()[id],picks,begin,back)
	else: begin.call(picks)

## #1689: the lesson the learner stopped in last, whatever its kind: {"title", "open"}, {} when there is none.
static func stopped(game) -> Dictionary:
	var keys: Array=Place.read().keys()
	keys.reverse()
	for key in keys:
		var id: String=key.substr(key.find("/")+1)
		match key.get_slice("/",0):
			"case": if Cases.cases().has(id) and not Place.at(key,Cases.cases()[id]).is_empty(): return {"title":L.dynamic(Cases.cases()[id].title),"open":func(_game): game.inspector_history.step(game,"CASE FILES",func(): show_list(game),func(): show_case(game,id))}
			"module":
				var loaded: Dictionary=ModulePlayer.Module.load_file(ModulePlayer.Module.DIR+id+".json") if ModulePlayer.Module.list().has(id) else {"error":""}
				if not loaded.has("error") and not Place.at(key,loaded.module).is_empty(): return {"title":ModulePlayer.Module.plain_title(loaded.module,ModulePlayer.lang()),"open":func(_game): Lessons.show(game,id)}
			"dilemma": if not RoleDayUi.place(key,id).is_empty() and not RoleDay.entry_for(id).has("warning"): # #1628: nobody is asked back into a painful scene
				return {"title":RoleDay.text(RoleDay.entry_for(id).title,L.spanish()),"open":func(_game): game.inspector_history.step(game,"DILEMMAS",func(): show_dilemmas(game),func(): open_dilemma(game,id))}
			"role_day":
				var kept: Dictionary=RoleDayUi.place(key,id)
				if not kept.is_empty(): return {"title":RoleDay.text(RoleDay.entry_for(id).title,L.spanish()),"open":func(_game): RoleDayUi.show_day(game,id,kept.picks,Callable(),"",{},int(kept.version))}
			"career":
				var career=load("res://game/ui/career_ui.gd")
				if not career.place(game,id).is_empty(): return {"title":L.t("Your career")+": "+career.title(id),"open":func(_game): career.open_job(game)}
	return {}

## Opens the lesson that a key such as "hazard/<id>", "case/<id>" or "module/<id>" names.
static func opener(key: String) -> Callable:
	var id: String=key.get_slice("/",1)
	match key.get_slice("/",0):
		"hazard": return func(game): load("res://game/ui/plant_hazard_ui.gd").show_case(game,id)
		"case": return func(game): show_case(game,id)
	return func(game): Lessons.show(game,id)

## The figures of the situation as bars, so that they are seen beside each other (T-031).
static func picture(chart: Dictionary):
	var marks: Array=range(chart.labels.size()).map(func(i): return {"label":L.t(chart.labels[i]),"value":float(chart.values[i]),"out":false})
	var limits: Array=[{"name":L.t(chart.line.name),"at":float(chart.line.at),"side":""}] if chart.has("line") else []
	return PageChart.plot({"kind":"bars","title":L.t(chart.title),"x":"","y":L.t(chart.title),"marks":marks,"lines":limits})

static func answer_text(data: Dictionary, given: Array, index: int) -> String:
	var question: Dictionary=data.questions[index]
	var option: Dictionary=question.options[given[index]]
	return "%s: %s\n%s\n%s (%d/2)" % [L.dynamic(question.criterion),L.dynamic(question.prompt),L.dynamic(option.text),L.dynamic(option.why),int(option.score)]

## One question on a page (T-032). `told`: the page after an answer says what it was worth, before the next question.
static func show_case(game, id: String, told: bool=false) -> void:
	var model=game.model
	var data: Dictionary=Cases.cases()[id]
	if Cases.answers(model,id).is_empty(): Cases.resume(model,id,Place.at("case/"+id,data))
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILE")
	game.report_text.set_meta("story",true) # read before choosing, so a small window never folds it away
	var lines: Array[String]=[L.dynamic(data.title)]
	var given: Array=Cases.answers(model,id)
	var chart: bool=false
	var review: String="" # your four answers: under the buttons, so a small window reaches the next case without scrolling
	if given.size()<Cases.QUESTIONS and told:
		lines.append(answer_text(data,given,given.size()-1))
		game.report_link(L.t("Next question"),func(): show_case(game,id)).name="NextQuestion"
	elif given.size()<Cases.QUESTIONS:
		var next: Dictionary=data.questions[given.size()]
		chart=true
		lines.append(L.dynamic(data.situation))
		lines.append("%s\n%s: %s" % [L.f("Question %d of %d",[given.size()+1,Cases.QUESTIONS]),L.dynamic(next.criterion),L.dynamic(next.prompt)])
		for index in Text.mixed(next.options.size(),[id,given.size(),int(model.s.get(Cases.KEY,{}).get(id,{}).get("tries",0))]):
			var choice: int=index
			game.report_link(L.dynamic(next.options[index].text),func():
				var said: String=Cases.answer(game.model,id,choice)
				var mistakes: Array=Mistakes.of_answers(id,Cases.answers(game.model,id))
				if said.is_empty() and Cases.finished(game.model,id): said=LearnerRecord.keep_lesson("case",id,str(data.title),"%s, %d of 8" % ["passed" if Cases.passed(game.model,id) else "not passed yet",Cases.total(game.model,id)],{} if Cases.passed(game.model,id) else {"mistakes":mistakes}) # an empty list says that no answer was a known mistake
				if Cases.finished(game.model,id): Place.drop("case/"+id)
				elif said.is_empty(): said=Place.keep("case/"+id,data,{"book":game.model.s[Cases.KEY][id]})
				game.set_status(L.t(said))
				show_case(game,id,true))
	else:
		# The result goes first (a compact window shows only the first line until Details is opened) and the page returns to the top, so it is read without scrolling (#1222).
		review="\n\n".join(range(given.size()).map(func(index): return answer_text(data,given,index)))
		var result: Array[String]=[L.f("Score %d of 8 · %s",[Cases.total(model,id),status(model,id)])]
		if Cases.passed(model,id):
			result.append("%s\n%s" % [L.dynamic(Cases.method_name(model,id)),L.dynamic(data.reveal)])
			result.append(passed_line(model))
			var following: String=next_case(model,id)
			if not following.is_empty(): game.report_link(L.f("Next case: %s",[L.dynamic(Cases.cases()[following].title)]),func(): show_case(game,following)).name="NextCase"
		else:
			result.append(L.t("The method is not named yet. Every answer needs to be at least partly right, and the total needs to reach 6."))
			game.report_link(L.t("Try the case again"),func():
				Cases.retry(game.model,id)
				show_case(game,id))
		lines=result.slice(0,1)+lines+result.slice(1)
		LessonLink.finish(game,id)
		game.report_scroll.set_deferred("scroll_vertical",0)
	game.report_link(L.t("My notes"),func(): JournalUi.open(game,"case/"+id))
	game.report_link(L.t("All case files"),func(): game.inspector_history.up(game,"CASE FILES",func(): show_list(game)))
	lines.append(Lessons.page_badge())
	game.report_text.text="\n\n".join(lines)
	var under: Control=game.session_panels.story # the foot of the page; the next page hides it
	game.session_panels.empty_panel(under)
	if chart: under.add_child(picture(data.chart))
	if not review.is_empty(): game.session_panels.note(under,review)
	under.visible=chart or not review.is_empty()
	game.open_detail_report()
