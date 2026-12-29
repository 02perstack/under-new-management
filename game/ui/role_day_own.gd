extends RefCounted
## Epic #1493: what a learner does before picking an answer of a role day. For a decision named in `play_own` the answers wait until the
## learner wrote their own or went past the line (#1549). The words go into the private journal and are never marked. Where the day allows
## it, two answers can be joined into one, at the cost of both (#1552).

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")

static var visit: Dictionary={} # of the day on the screen: {"id", "said": {decision: words}}; closing the game forgets it
static var staying: bool=false # the first page is shown again after something was done on it

## A day opened at its first decision starts with an empty page.
static func enter(id: String, picks: Array) -> void:
	if visit.get("id","")!=id or picks.is_empty() and not staying: visit={"id":id,"said":{}}
	staying=false

## Shows the decision once more, with what the learner did on it.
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
	var header: String=game.session_panels.report_header.text
	var plain: Array=range(moment.options.size()).filter(func(index): return not moment.options[index].has("join"))
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.other_floor=true
	game.session_panels.directory=true
	game.session_panels.report_header.text=header
	game.report_text.text=prompt+"\n\n"+L.t("Choose two answers. You get what is useful in both, and you pay for both.")
	game.report_text.set_meta("story",true)
	game.session_panels.story.hide()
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
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
