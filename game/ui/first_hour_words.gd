extends RefCounted
## #1711: a new player's first two shifts are told in everyday words, and the formal name of an idea comes after the
## player has used it with success. docs/planning/first-hour-screens.md lists the names. Only calm_start.gd's new player gets it.
const L=preload("res://game/ui/localization.gd")
const CalmStart=preload("res://game/ui/calm_start.gd")
const GuideState=preload("res://game/sim/workshop_guide_state.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const ReplayQuestion=preload("res://game/ui/replay_question.gd")

const RUSH_GOAL="Deliver the rush order on time. One machine will stop, one person will be away, and faster parts cost more."
## Kind of shift -> [the idea in everyday words, its formal name].
const NAMES={
	GuideState.FIRST_SHIFT:[["Machines that stand closer together save walking.","Layout and walking distance"],
		["Running the same shift twice, with one difference, shows what the difference did.","Controlled comparison against the Ghost"]],
	GuideState.RUSH:[["Work can only start when its parts are there.","Material receiving and flow"],
		["The work goes on while somebody is away.","People, cover and cross-training"]]}

static func kind(game) -> String:
	if game.model==null or not CalmStart.on(game.shell): return ""
	var found: String=str(game.model.s.get("workshop_guide",{}).get("kind",""))
	return found if NAMES.has(found) else ""

## Where an order stands.
static func status(game, job: Dictionary) -> String:
	return L.t("Not started") if str(job.status)=="Backlog" and not kind(game).is_empty() else L.dynamic(str(job.status))

static func succeeded(game) -> bool:
	return game.session_ended() and bool(game.report_dialogs.onward().get("earned",false))

## The names of what the player has just done, or "" before the shift went well.
static func names(game) -> String:
	if kind(game).is_empty() or not succeeded(game): return ""
	return "\n".join([L.t("WHAT YOU DID HAS A NAME")]+NAMES[kind(game)].map(func(row): return L.f("%s Its name: %s.",[L.t(row[0]),L.t(row[1])])))

## The short report: what happened, the question of a shift played again, which promises were kept and the names.
## `lead` is the shift's own first lines; in the middle of a shift without them it says how the shift stands.
static func report(game, lead: String) -> String:
	var parts: Array=[lead]+ReplayQuestion.report_lines(game)
	if game.session_ended(): parts.append(Insights.promises(Insights.attempt(game.model)))
	elif lead.is_empty(): parts.append_array([Insights.headline(game.model),Insights.suggestion(game.model)])
	parts.append(names(game))
	return "\n\n".join(parts.filter(func(part): return not part.is_empty()))
