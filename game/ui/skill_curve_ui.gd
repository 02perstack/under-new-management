extends RefCounted
## #1583: the page with the learner's own curve of one skill (skill_curve.gd): every attempt, the points with their ranges, and in plain
## words what they do not show. Only the learner sees it, and nobody is compared with anybody.
const L=preload("res://game/ui/localization.gd")
const Skills=preload("res://game/sim/skill_curve.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Text=preload("res://game/sim/module_text.gd")

static func name_of(skill: String) -> String:
	return Text.pick(Skills.title(skill),"es" if L.spanish() else "en")

static func skills() -> Dictionary:
	var record=LearnerRecord.new()
	record.load_record()
	return Skills.skills(record.data,Skills.Habit.kept().get("seen",{}))

static func show(game, skill: String="all") -> void:
	var all: Dictionary=skills()
	var tries: Array=all[skill].tries
	var points: Array=Skills.points(tries)
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("My progress in one skill").to_upper()
	game.report_text.set_meta("story",true)
	var lines: Array=[L.f("Skill: %s",[name_of(skill)]),"\n".join(verdict_lines(tries,points,int(all[skill].cases)))]
	if not tries.is_empty(): lines.append(numbers(tries,points))
	lines.append(L.t("The measure is the same in every case: was it answered without this mistake, yes or no. Points, stars and orders on time are left out, because they depend on how hard a case is. Only your first answer to a case counts, because the same case again tests your memory."))
	if skill.begins_with("habit/"): lines.append(L.t("Daily situations are kept for this computer, so answers of somebody else who used it are in here too."))
	lines.append(L.t("This is yours alone. It is not a mark, it compares you with nobody, and it does not show that the game caused a change: the cases differ, and you also learn elsewhere."))
	game.report_text.text="\n\n".join(lines)
	var under: Control=game.session_panels.story
	game.session_panels.empty_panel(under)
	under.visible=not tries.is_empty()
	if under.visible: under.add_child(PageChart.curve(L.f("Your attempts: %s",[name_of(skill)]),tries,points))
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
	return L.f("%d of %d without the mistake (%s); the range that fits is %s to %s",[point.right,point.n,PageChart.percent(point.share),PageChart.percent(point.low),PageChart.percent(point.high)])

## The chart in words: every attempt, those that do not count too.
static func numbers(tries: Array, points: Array) -> String:
	var used: Array=Skills.counted(tries)
	var lines: Array=[]
	if points.is_empty() and not used.is_empty(): lines.append(L.f("So far: %s.",[point_text(Skills.share(used.filter(func(one): return one.right).size(),used.size()))]))
	for point in points: lines.append(L.f("Cases %d to %d: %s.",[point.from+1,point.to+1,point_text(point)]))
	var again: int=tries.filter(func(one): return one.state=="again").size()
	var stopped: int=tries.filter(func(one): return one.state=="stopped").size()
	if again>0: lines.append(L.f("Answers to a case you knew already: %d, drawn and not counted.",[again]))
	if stopped>0: lines.append(L.f("Cases you started and have not finished: %d, drawn and not counted.",[stopped]))
	return "\n".join(lines)
