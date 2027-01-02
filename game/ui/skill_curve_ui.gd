extends RefCounted
## #1583: the page with the learner's own curve of one skill (skill_curve.gd): every attempt, the points with their ranges, and in plain
## words what they do not show. Only the learner sees it, and nobody is compared with anybody.
const L=preload("res://game/ui/localization.gd")
const Skills=preload("res://game/sim/skill_curve.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Text=preload("res://game/sim/module_text.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")

## What "went well" means for a skill.
const WELL={"all/hazard":"Went well means here: the answer was defensible. Every hazard lesson asks for one answer.",
	"all/case":"Went well means here: the case was passed. Every case file asks four questions.",
	"kind":"Went well means here: answered without this mistake. A hazard lesson asks for one answer and a case file for four, so a case file leaves more room for a mistake.",
	"habit":"Went well means here: the answer fits the habit. Every situation asks for one answer."}

static func name_of(skill: String) -> String:
	return Text.pick(Skills.title(skill),"es" if L.spanish() else "en")

static func skills() -> Dictionary:
	var record=LearnerRecord.new()
	record.load_record()
	return Skills.skills(record.data,Skills.Habit.kept().get("seen",{}))

static func show(game, skill: String="all/hazard") -> void:
	var all: Dictionary=skills()
	var tries: Array=all[skill].tries
	var points: Array=Skills.points(tries)
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("My progress in one skill").to_upper()
	game.report_text.set_meta("story",true)
	var lines: Array=[L.f("Skill: %s",[name_of(skill)]),"\n".join(verdict_lines(tries,points,int(all[skill].cases)))]
	if not tries.is_empty(): lines.append(numbers(tries,points))
	lines.append(L.t(WELL[skill.get_slice("/",0) if not WELL.has(skill) else skill])+" "+L.t("Points, stars and orders on time are left out, because they depend on how hard a case is. Only the first answer to a case counts, because the same case again tests memory."))
	if skill.begins_with("habit/"): lines.append(L.t("Daily situations are kept for this computer, so answers of somebody else who used it are in here too."))
	lines.append(L.t("This is not a mark, it compares you with nobody, and it does not show that the game caused a change: the cases differ, and you also learn elsewhere."))
	if not tries.is_empty(): lines.append(L.t("Attempts, the oldest first")+"\n"+"\n".join(attempts(tries)))
	game.report_text.text="\n\n".join(lines)
	if not tries.is_empty(): game.session_panels.briefing.add_child(PageChart.curve(L.f("Attempts: %s",[name_of(skill)]),tries,points)) # above the text, so that it is seen whole
	game.session_panels.briefing.visible=not tries.is_empty()
	# Skills with the most attempts first; those without any are not offered.
	var order: Array=all.keys().filter(func(other): return other!=skill and not all[other].tries.is_empty())
	order.sort_custom(func(a,b): return Skills.counted(all[a].tries).size()>Skills.counted(all[b].tries).size())
	for other in order: game.report_link("%s (%d)" % [name_of(other),Skills.counted(all[other].tries).size()],func(): show(game,other)).name="Skill_"+other.replace("/","_")
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func verdict_lines(tries: Array, points: Array, cases: int) -> Array:
	var n: int=Skills.counted(tries).size()
	match Skills.verdict(points):
		"few":
			var out: Array=[L.f("Too little evidence: %d different cases so far. A curve needs at least %d, so no trend is drawn and none should be read into the single attempts.",[n,2*Skills.EACH])]
			if cases<2*Skills.EACH: out.append(L.f("The game has only %d cases for this skill, so it cannot show a curve for it yet.",[cases]))
			return out
		"unclear": return [L.f("No clear change in %d different cases. The ranges of the first and the last point meet, so the difference between them can be chance.",[n])]
		"higher": return [L.f("The later cases went better than the first ones, and the ranges do not meet. That is unlikely to be chance alone in %d cases.",[n])]
	return [L.t("The later cases went worse than the first ones, and the ranges do not meet. Harder cases can be the reason as well as less attention.")]

static func point_text(point: Dictionary) -> String:
	return L.f("%d of %d went well (%s); the range that fits is %s to %s",[point.right,point.n,PageChart.percent(point.share),PageChart.percent(point.low),PageChart.percent(point.high)])

## Every attempt on the chart in words, those that do not count too.
static func attempts(tries: Array) -> Array:
	var situations: Dictionary={}
	for habit in Skills.Habit.habits(): for one in habit.situations: situations[one.id]=one.text
	return tries.map(func(one):
		var name: String=Text.pick(situations[one.key],"es" if L.spanish() else "en") if situations.has(one.key) else JournalUi.subject(one.key)
		return ("" if one.at=="" else one.at.left(10)+", ")+name+": "+L.t(PageChart.CURVE[PageChart.attempt_kind(one)][2]))

## The figures of the chart in words.
static func numbers(tries: Array, points: Array) -> String:
	var used: Array=Skills.counted(tries)
	var lines: Array=[]
	if points.is_empty() and not used.is_empty(): lines.append(L.f("So far: %s.",[point_text(Skills.share(used.filter(func(one): return one.right).size(),used.size()))]))
	for point in points: lines.append(L.f("Cases %d to %d: %s.",[point.from+1,point.to+1,point_text(point)]))
	var again: int=tries.filter(func(one): return one.state=="again").size()
	var stopped: int=tries.filter(func(one): return one.state=="stopped").size()
	if again>0: lines.append(L.f("Answers to a case that was known already: %d, drawn and not counted.",[again]))
	var unsorted: int=tries.filter(func(one): return one.state=="unsorted").size()
	if unsorted>0: lines.append(L.f("Failed attempts of which the kind of mistake was not kept: %d, drawn under the line and not counted.",[unsorted]))
	if stopped>0: lines.append(L.f("Cases started and not finished: %d, drawn under the line and not counted. This computer remembers the last %d unfinished lessons, whoever began them.",[stopped,Skills.Place.KEPT]))
	return "\n".join(lines)
