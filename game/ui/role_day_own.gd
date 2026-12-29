extends RefCounted
## Epic #1493: what a learner does before picking an answer of a role day. For a decision named in `play_own` the answers wait until the
## learner wrote their own or went past the line (#1549). The words go into the private journal and are never marked.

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
