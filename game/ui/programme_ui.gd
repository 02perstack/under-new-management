extends RefCounted
## #441 criteria 3-6: the stage checks, the closing challenge, the closing account and what to play next, opened from
## the campaign progress board. Answers go through campaign_chapters.gd; the text is authored in
## Training/cases/programme-checks.json.

const L=preload("res://game/ui/localization.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const Checks=preload("res://game/sim/programme_checks.gd")
const Text=preload("res://game/sim/module_text.gd")
const ReplayQuestion=preload("res://game/ui/replay_question.gd")

static func pick(value) -> String:
	return Text.pick(value,"es" if L.spanish() else "en")

static func progress(game) -> Dictionary:
	return game.model.s.business.chapters

static func board(game) -> void:
	preload("res://game/ui/campaign_progress_ui.gd").show_board(game,true)

## The board's links for the stage the player stands on, and for the end of the path.
static func links(game, rows: Array) -> void:
	for row in rows:
		if not row.current: continue
		game.report_link(L.f("Practise this stage: %s",[L.t(row.title)]),practise.bind(game,row.id))
		game.report_link(L.t("I already know this: two questions"),show_check.bind(game,row.id))
	final_link(game)

## Also on the shift report, so a finished campaign leads to its ending without a search.
static func final_link(game) -> void:
	if Chapters.final_open(game.model):
		game.report_link(L.t("Your account so far" if Checks.finished(progress(game),Checks.FINAL) else "Take the final challenge"),
			show_account.bind(game) if Checks.finished(progress(game),Checks.FINAL) else show_check.bind(game,Checks.FINAL))

static func practise(game, id: String) -> void:
	preload("res://game/ui/method_cases_ui.gd").show_case(game,str(Checks.sheet(id).practice))

static func show_check(game, id: String) -> void:
	var sheet: Dictionary=Checks.sheet(id)
	var final: bool=id==Checks.FINAL
	var book: Dictionary=progress(game)
	game.clear_report_links()
	game.session_panels.set_report_style("FINAL CHALLENGE" if final else "STAGE CHECK")
	var lines: Array[String]=[]
	if final: lines.append(pick(sheet.title)+"\n"+L.t("A business you have not run. Five decisions, one for each stage. The account at the end uses your answers."))
	else: lines.append(L.t("Two questions. A pass moves you to the next stage. It is recorded as answered here, not as shown in the business."))
	lines.append(pick(sheet.situation))
	var given: Array=Checks.entry(book,id).answers
	var got: Array=Checks.scores(id,given)
	for index in given.size():
		var question: Dictionary=sheet.questions[index]
		var option: Dictionary=question.options[int(given[index])]
		lines.append("%s\n%s\n%s (%d/2)" % [pick(question.prompt),pick(option.text),pick(option.why),got[index]])
	if not Checks.finished(book,id):
		var next: Dictionary=sheet.questions[given.size()]
		lines.append(pick(next.prompt))
		for index in next.options.size():
			game.report_link(pick(next.options[index].text),func():
				var refused: String=Chapters.answer_check(game.model,id,index)
				show_check(game,id)
				if not refused.is_empty(): game.set_status(L.t(refused)))
	else:
		var passed: bool=Checks.passed(book,id)
		var result: String=L.f("Score %d of %d · %s",[got.reduce(func(a,b): return a+b,0),got.size()*2,L.t("passed" if passed else "not passed yet")])
		if not passed:
			result+="\n"+L.t("Every answer needs to be at least partly right, with three quarters of the points.")
			game.report_link(L.t("Try again"),func():
				Chapters.retry_check(game.model,id)
				show_check(game,id))
			if not final: game.report_link(L.t("Practise with a case file"),practise.bind(game,id))
		if final: game.report_link(L.t("See your account"),show_account.bind(game))
		lines.push_front(result)
		game.report_scroll.set_deferred("scroll_vertical",0)
	game.report_link(L.t("Back to campaign progress"),board.bind(game))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

static func show_account(game) -> void:
	var book: Dictionary=progress(game)
	var rows: Array=Chapters.programme(game.model)
	var account: Dictionary=Checks.account(book,rows)
	var titles: Dictionary={}
	for row in rows: titles[row.id]=L.t(row.title)
	game.clear_report_links()
	game.session_panels.set_report_style("YOUR ACCOUNT")
	var lines: Array[String]=[L.t("From your recorded shifts and answers. It is not a qualification.")]
	lines.append(L.t("The final challenge: passed.") if Checks.passed(book,Checks.FINAL) else L.t("The final challenge: not passed yet. You can try it again."))
	var part: Array[String]=[L.t("WHAT WAS HARD AT FIRST")]
	for row in account.hard: part.append("· %s: %s" % [titles[row.stage],pick(row.prompt)])
	var setbacks: Array=Chapters.history(game.model).filter(func(row): return row.kind=="commitment" and row.tag=="setback")
	if not setbacks.is_empty(): part.append(L.f("· Commitments broken along the way: %d, the first on shift %d",[setbacks.size(),int(setbacks[0].shift)]))
	if part.size()==1: part.append(L.t("· Nothing on record: every first answer was right and no commitment was broken."))
	lines.append("\n".join(part))
	part=[L.t("WHAT YOU NOW HANDLE, AND THE EVIDENCE")]
	for row in account.handled:
		var evidence: String=L.t("not shown yet")
		if row.kind=="business": evidence=L.f("shown in the business on shift %d",[int(row.shift)])
		elif row.kind=="check": evidence=L.f("two questions answered on shift %d, not yet shown in the business",[int(row.shift)])
		if row.final: evidence+=" · "+L.t("right in the final challenge")
		part.append("· %s: %s" % [titles[row.stage],evidence])
	lines.append("\n".join(part))
	part=[L.t("WHAT TO PRACTISE NEXT")]
	for row in account.next:
		part.append("· %s: %s" % [titles[row.stage],L.t("your final answer missed something" if row.why=="final" else "show it in a running business")])
		game.report_link(L.f("Practise this stage: %s",[titles[row.stage]]),practise.bind(game,row.stage))
	if account.next.is_empty(): part.append(L.t("· No weak stage on record. Try the same decisions in a different business."))
	lines.append("\n".join(part))
	lines.append(L.t("KEEP PLAYING\nA stable, capable business is an achievement. You do not have to grow it."))
	if not Checks.passed(book,Checks.FINAL): game.report_link(L.t("Try the final challenge again"),func():
		Chapters.retry_check(game.model,Checks.FINAL)
		show_check(game,Checks.FINAL))
	if ReplayQuestion.offered(game): game.report_link(L.t("Play it again with a different question"),ReplayQuestion.choose.bind(game))
	for offer in [["Start another business",game.shell.open_campaign],["Experiment in free play",game.shell.launch.bind(1,true)]]:
		game.report_link(L.t(offer[0]),func():
			game.shell.confirm_discard(L.t(offer[0])+"?",offer[1],L.t("It replaces the business on screen. Save first if you want to keep it.")))
	game.report_link(L.t("Keep running this business"),board.bind(game))
	game.report_text.text="\n\n".join(lines)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
