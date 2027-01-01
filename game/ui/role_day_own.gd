extends RefCounted
## Epic #1493: what a learner does before picking an answer of a role day. For a decision named in `play_own` the answers wait until the
## learner wrote their own or went past the line (#1549). The words go into the private journal and are never marked. Where the day allows
## it, two answers can be joined into one, at the cost of both (#1552). In an open case the learner asks the crew questions (#1562).

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")

static var visit: Dictionary={} # of the day on the screen: {"id", "said": {decision: words}, "asked": [[decision, person, topic,
## question]]}; closing the game forgets it
static var kept: Dictionary={} # the visit that the saved place belongs to; a day started again and left does not replace it
static var staying: bool=false # the page follows from the one on the screen

## A day opened at its first decision starts with an empty page. One opened at a later decision goes on with its kept visit, whatever
## the door (#1562); `asked` is what a day that was cut off had kept (#1689).
static func enter(id: String, picks: Array, asked: Array=[]) -> void:
	if not staying and not picks.is_empty(): visit=kept
	if visit.get("id","")!=id or picks.is_empty() and not staying: visit={"id":id,"said":{},"asked":[] if picks.is_empty() else asked.map(func(row): return [int(row[0]),str(row[1]),int(row[2]),int(row[3])])}
	staying=false

## Shows the decision once more, or the next one, with what the learner did before.
static func again(show: Callable) -> void:
	staying=true
	show.call()

## The own-answer line of this decision, {} when it has none.
static func line_for(role: Dictionary, moment: int) -> Dictionary:
	for line in role.get("play_own",[]): if int(line.moment)==moment: return line
	return {}

## True while the answers of this decision still wait for the learner's own words.
static func waits(role: Dictionary, moment: int) -> bool:
	return not line_for(role,moment).is_empty() and not visit.said.has(moment)

## #1549: the empty line in the place of the answers.
static func ask(game, id: String, role: Dictionary, moment: int, show: Callable) -> void:
	var field: LineEdit=ProjectPanel.add_input(game.report_links,"OwnAnswer",RoleDay.text(line_for(role,moment).ask,L.spanish()))
	field.max_length=Journal.LIMIT
	var go=func(words: String):
		visit.said[moment]=words
		var problem: String="" if words.is_empty() else Journal.add("role_day/"+id,words)
		again(show)
		if not problem.is_empty(): game.set_status(L.t(problem))
	field.text_submitted.connect(func(_text): go.call(field.text.strip_edges()))
	game.report_link(L.t("Compare my answer"),func():
		if field.text.strip_edges().is_empty(): game.set_status(L.t("Write something first."))
		else: go.call(field.text.strip_edges()))
	game.report_link(L.t("Go on without writing"),func(): go.call(""))

## The learner's words beside the examples, "" when this decision has no line. Nothing here says which is better.
static func beside(role: Dictionary, moment: int) -> String:
	var line: Dictionary=line_for(role,moment)
	if line.is_empty(): return ""
	var parts: Array=[]
	if not said(moment).is_empty(): parts.append(L.t("Your answer")+"\n"+said(moment)+"\n"+L.t("It is in your private practice journal on this device. Nobody marks it, and the game does not either."))
	if line.has("answers"):
		parts.append(L.t("How others might answer")+"\n"+"\n".join(line.answers.map(func(answer): return "• %s: %s" % [RoleDay.text(answer.who,L.spanish()),RoleDay.text(answer.text,L.spanish())]))+"\n"+L.t("These are examples that an AI tool wrote for this game. No person who does this job has given or checked them."))
	parts.append(L.t("The day can only go on with one of the answers below. Take the one that comes closest to yours."))
	return "\n\n".join(parts)

static func said(moment: int) -> String:
	return str(visit.get("said",{}).get(moment,""))

## The words leave the journal only when the learner takes them along.
static func offer_copy(game, moment: int) -> void:
	if said(moment).is_empty(): return
	game.report_link(L.t("Copy my answer, to share it"),func():
		if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			game.set_status(L.t("This device cannot copy text. Your answer is in your practice journal."))
			return
		DisplayServer.clipboard_set(said(moment))
		game.set_status(L.t("Copied. Paste it where you want to share it.")))

## #1552: the link to the page where two answers of this decision become one. An option with `join` is such a pair; it is played like any other.
static func offer_join(game, id: String, moment: Dictionary, prompt: String, choose: Callable, show: Callable) -> void:
	if moment.options.any(func(option): return option.has("join")): game.report_link(L.t("Join two of these answers…"),func(): join_page(game,id,moment,prompt,choose,show))

## A page beside the decision, under the same heading.
static func page(game, words: String) -> void:
	var header: String=game.session_panels.report_header.text
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.other_floor=true
	game.session_panels.directory=true
	game.session_panels.report_header.text=header
	game.report_text.text=words
	game.report_text.set_meta("story",true)
	game.session_panels.story.hide()
	game.report_scroll.set_deferred("scroll_vertical",0)

static func price_text(price: Dictionary) -> String:
	var parts: Array=[]
	if int(price.dollars)>0: parts.append(L.money(int(price.dollars)))
	if int(price.minutes)>0: parts.append(L.f("%d minutes",[int(price.minutes)]))
	return L.t("nothing extra") if parts.is_empty() else " + ".join(parts)

## What becomes of these two answers: {"index", "price"} of the joined one, or {"why"} they cannot go together.
static func joined(moment: Dictionary, pair: Array) -> Dictionary:
	var parts: Array=[pair.min(),pair.max()]
	for index in moment.options.size():
		if moment.options[index].get("join",[]).map(func(part): return int(part))!=parts: continue
		var prices: Array=parts.map(func(part): return moment.options[part].price)
		return {"index":index,"price":{"dollars":int(prices[0].dollars)+int(prices[1].dollars),"minutes":int(prices[0].minutes)+int(prices[1].minutes)}}
	for pairing in moment.apart: if pairing.options.map(func(part): return int(part))==parts: return {"why":RoleDay.text(pairing.why,L.spanish())}
	return {}

static func join_page(game, id: String, moment: Dictionary, prompt: String, choose: Callable, show: Callable) -> void:
	var plain: Array=range(moment.options.size()).filter(func(index): return not moment.options[index].has("join"))
	page(game,prompt+"\n\n"+L.t("Choose two answers. You get what is useful in both, and you pay for both."))
	var chosen: Array=[]
	var found: Array=[{}]
	var toggles: Dictionary={}
	for index in plain:
		var mark: String=L.t("can be joined") if moment.options.any(func(option): return index in option.get("join",[]).map(func(part): return int(part))) else L.t("stands alone")
		var toggle: Button=game.report_link(RoleDay.text(moment.options[index].text,L.spanish())+"\n"+L.f("Costs %s",[price_text(moment.options[index].price)])+" · "+mark,func(): pass)
		toggle.toggle_mode=true
		toggles[index]=toggle
	var verdict: Label=game.session_panels.note(game.report_links,L.t("Two answers are needed."))
	verdict.name="Verdict"
	var why: LineEdit=ProjectPanel.add_input(game.report_links,"Defend",L.t("Why do these two belong together? One sentence for your private practice journal, if you like."))
	why.max_length=Journal.LIMIT
	var go: Button=game.report_link(L.t("Do both"),func():
		if not why.text.strip_edges().is_empty(): Journal.add("role_day/"+id,why.text.strip_edges())
		choose.call(found[0].index))
	go.disabled=true
	for index in plain:
		toggles[index].toggled.connect(func(on: bool):
			chosen.erase(index)
			if on: chosen.append(index)
			if chosen.size()>2: toggles[chosen[0]].button_pressed=false # the third choice lets the first one go
			if chosen.size()>2: return
			found[0]=joined(moment,chosen) if chosen.size()==2 else {}
			go.disabled=not found[0].has("index")
			verdict.text=L.t("Two answers are needed.") if found[0].is_empty() else L.f("These two cannot go together. %s",[found[0].why]) if found[0].has("why") else L.f("Together they cost %s: %s and %s.",[price_text(found[0].price)]+chosen.map(func(part): return price_text(moment.options[part].price))))
	game.report_link(L.t("Back to the answers"),func(): again(show))
	game.open_detail_report()

## #1562: whom to ask, and what. An `ask` of a decision holds what each person knows and does not know, and questions by topic. A question
## costs one of a few, tells something or nothing, and changes neither the floor nor the answers that can be picked.
static func offer_crew(game, id: String, role: Dictionary, moment: int, show: Callable) -> void:
	if role.moments[moment].has("ask"): game.report_link(L.f("Ask the crew (%d questions left)",[questions_left(role.moments[moment])]),func(): crew_page(game,id,role,moment,show))

static func questions_left(moment: Dictionary) -> int:
	return int(moment.ask.limit)-visit.asked.size()

static func answer(ask: Dictionary, row: Array) -> String:
	var question: Dictionary=ask.topics[row[2]].questions[row[3]]
	return RoleDay.text(question.get("answers",{}).get(row[1],question.get("any",ask.people[row[1]].unknown)),L.spanish())

## What was asked so far, with the answers; "" when nothing was.
static func heard(moment: Dictionary) -> String:
	if not moment.has("ask") or visit.asked.is_empty(): return ""
	return L.t("What you asked")+"\n"+"\n".join(visit.asked.map(func(row): return "• "+L.f("You to %s: %s",[row[1],RoleDay.text(moment.ask.topics[row[2]].questions[row[3]].text,L.spanish())])+"\n   "+answer(moment.ask,row)))

static func crew_page(game, id: String, role: Dictionary, moment: int, show: Callable) -> void:
	var ask: Dictionary=role.moments[moment].ask
	page(game,"\n\n".join([L.f("Whom do you ask? You have %d of %d questions left.",[questions_left(role.moments[moment]),int(ask.limit)]),heard(role.moments[moment])]).strip_edges())
	for person in ask.people:
		var link: Button=game.report_link(L.f("%s (%s)\nKnows: %s\nDoes not know: %s",[person,RoleDay.text(role.cast[person],L.spanish()),RoleDay.text(ask.people[person].knows,L.spanish()),RoleDay.text(ask.people[person]["not"],L.spanish())]),func(): person_page(game,id,role,moment,show,person))
		link.disabled=questions_left(role.moments[moment])<=0
	game.report_link(L.t("Back to the decision"),func(): again(show))
	game.open_detail_report()

static func person_page(game, id: String, role: Dictionary, moment: int, show: Callable, person: String) -> void:
	var ask: Dictionary=role.moments[moment].ask
	page(game,L.f("What do you ask %s? You have %d of %d questions left.",[person,questions_left(role.moments[moment]),int(ask.limit)]))
	for topic in ask.topics.size():
		game.session_panels.note(game.report_links,RoleDay.text(ask.topics[topic].name,L.spanish()))
		for index in ask.topics[topic].questions.size():
			var row: Array=[moment,person,topic,index]
			var link: Button=game.report_link(RoleDay.text(ask.topics[topic].questions[index].text,L.spanish()),func():
				visit.asked.append(row)
				crew_page(game,id,role,moment,show))
			link.disabled=row in visit.asked
	var own: LineEdit=ProjectPanel.add_input(game.report_links,"OwnQuestion",L.t("A question that is missing here. The game cannot answer it; it goes into your private practice journal, for your own workplace."))
	own.max_length=Journal.LIMIT-40
	var keep=func():
		var problem: String="Write something first." if own.text.strip_edges().is_empty() else Journal.add("role_day/"+id,L.f("My question for %s: %s",[person,own.text.strip_edges()]))
		if problem.is_empty(): own.clear()
		game.set_status(L.t("Saved in your practice journal" if problem.is_empty() else problem))
	own.text_submitted.connect(func(_text): keep.call())
	game.report_link(L.t("Keep my question"),keep)
	game.report_link(L.t("Ask somebody else"),func(): crew_page(game,id,role,moment,show))
	game.open_detail_report()

## After the day: which questions that lead somewhere were asked, asked of somebody who could not know, or never asked; "" without `ask`.
static func questions(role: Dictionary, asked: Array) -> String:
	var lines: Array=[]
	for moment in role.moments:
		if not moment.has("ask"): continue
		for topic in moment.ask.topics.size(): for index in moment.ask.topics[topic].questions.size():
			var question: Dictionary=moment.ask.topics[topic].questions[index]
			var to: Array=asked.filter(func(row): return row[2]==topic and row[3]==index).map(func(row): return row[1])
			var words: String=RoleDay.text(question.text,L.spanish())
			if question.has("assumes") and not to.is_empty(): lines.append(L.f("You asked: %s It assumes %s",[words,RoleDay.text(question.assumes,L.spanish())]))
			if not question.has("matters"): continue
			var why: String=RoleDay.text(question.matters,L.spanish())
			var knows: Array=question.get("tells",question.answers.keys()) # `tells`: whose answer holds the fact, when not everybody's does
			var who: String=", ".join(knows)
			if to.any(func(person): return person in knows): lines.append(L.f("You asked: %s %s",[words,why]))
			elif not to.is_empty(): lines.append(L.f("You asked somebody who could not know: %s To ask: %s. %s",[words,who,why]))
			else: lines.append(L.f("You never asked: %s To ask: %s. %s",[words,who,why]))
	return "" if lines.is_empty() else L.t("Your questions")+"\n"+"\n".join(lines.map(func(line): return "• "+line))

## #1568: whether this choice shows that the learner saw what a routine task hid.
static func noticed(moment: Dictionary, pick: int) -> bool:
	return pick in moment.quiet.options.map(func(option): return int(option))

static func unnoticed(role: Dictionary, picks: Array) -> String:
	for index in picks.size():
		if role.moments[index].has("quiet"):
			var quiet: Dictionary=role.moments[index].quiet
			return "\n".join([L.t("What nobody pointed out"),RoleDay.text(quiet.seen if noticed(role.moments[index],int(picks[index])) else quiet.missed,L.spanish()),L.f("Where it was: decision %d. %s",[index+1,RoleDay.text(quiet.where,L.spanish())])])
	return ""
