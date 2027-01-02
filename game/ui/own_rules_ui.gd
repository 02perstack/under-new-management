extends RefCounted
## #1581: the learner's decisions with their reasons, a pattern once it came back in three cases, and the rules the learner wrote against
## it (own_rules.gd). Nothing is scored, and no day is counted.
const L=preload("res://game/ui/localization.gd")
const Rules=preload("res://game/sim/own_rules.gd")
const Log=preload("res://game/sim/decision_log.gd")
const Kinds=preload("res://game/sim/mistake_kinds.gd")
const NextCases=preload("res://game/ui/next_cases_ui.gd")
const FilmUi=preload("res://game/ui/decision_film_ui.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const SHOWN=30

static func kind_text(kind: String) -> String:
	if kind.begins_with("clue/"): return L.f("a missed clue about: %s",[L.t(kind.trim_prefix("clue/"))])
	return "“%s”" % NextCases.DailyUi.say(Kinds.kinds().get(kind.trim_prefix("mistake/"),{"title":{"en":"","es":""}}).title)

static func tally_text(rule: Dictionary, events: Array) -> String:
	if rule.kind.begins_with("mistake/") and not Rules.mine(rule): return L.t("It was written with another learner record, so the lessons of the record that is open now are not counted for it.")
	var found: Dictionary=Rules.tally(rule,events)
	if found.times==0: return L.t("It has not been tested yet.")
	return L.f("Kept in %d of %d later decisions, by the learner's own word.",[found.kept,found.times]) if rule.kind.begins_with("clue/") else L.f("The mistake stayed away in %d of %d new lessons and case files since then.",[found.kept,found.times])

static func decision_text(row: Dictionary) -> String:
	var lines: Array=[L.f("%s, %s, minute %d: %s",[row.day,L.dynamic(Rules.Journal.LearnerRecord.MODES.get(row.case,row.case)),int(row.minute),"; ".join(row.did.map(FilmUi.did_text))]),
		L.f("Reason: %s",[row.reason]) if row.get("reason","")!="" else L.t("No reason written")]
	if not row.missed.is_empty(): lines.append(L.f("Missed clues: %s",["; ".join(row.missed.map(FilmUi.clue_text))]))
	return "\n".join(lines)

static func show(game, problem: String="") -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("My decisions and rules").to_upper()
	game.report_text.set_meta("story",true)
	var decisions: Array=Log.rows()
	var events: Array=NextCases.events()
	var rules: Array=Rules.rules()
	var patterns: Array=Rules.patterns(decisions,events,rules.filter(Rules.mine))
	var lines: Array=[]
	if problem!="": lines.append(L.t(problem))
	if patterns.is_empty(): lines.append(L.f("No new pattern. A pattern is the same kind of mistake in %d cases.",[Rules.REPEATS]))
	for row in patterns:
		var kind: String=row.kind
		lines.append(L.f("This came back in %d cases on this computer: %s. What would you tell yourself the next time? Write it as a rule.",[row.count,kind_text(kind)]))
		var field: LineEdit=ProjectPanel.add_input(game.report_links,"Rule_"+kind.replace("/","_"),L.f("Your rule against %s",[kind_text(kind)]))
		field.max_length=Rules.Journal.LIMIT
		field.placeholder_text=L.t("For example: before I change a limit, I read the alerts.")
		var keep:=func(): show(game,Rules.write(kind,field.text))
		field.text_submitted.connect(func(_text): keep.call())
		ProjectPanel.keep_typed(field,func(text: String): if text.strip_edges()!="": game.answer(Rules.write(kind,text),L.t("Saved in your practice journal")))
		game.report_link(L.t("Keep this rule"),keep).name="Keep_"+kind.replace("/","_")
	if not rules.is_empty(): lines.append(L.t("Rules on this computer")+"\n"+"\n".join(rules.map(func(rule): return "• %s\n   %s %s" % [rule.text,L.f("Against %s, since %s.",[kind_text(rule.kind),rule.at.left(10)]),tally_text(rule,events)])))
	for rule in rules:
		var kind: String=rule.kind
		var remove: Button=game.report_link(L.f("Delete the rule: %s",[rule.text]),func(): pass)
		remove.name="Delete_"+kind.replace("/","_")
		remove.pressed.connect(func(): if ProjectPanel.confirmed(remove): show(game,Rules.delete(rule)))
	var newest: Array=decisions.slice(-SHOWN)
	newest.reverse()
	var listed: Array=newest.map(decision_text) if not newest.is_empty() else [L.t("None yet. After a shift, open the shift report and choose Stop at each of my decisions. There you write your reason and mark the clues you missed.")]
	listed[0]=L.t("Decisions on this computer")+"\n"+listed[0]
	lines.append_array(listed)
	if decisions.size()>SHOWN: lines.append(L.f("%d earlier decisions are not listed. They still count.",[decisions.size()-SHOWN]))
	lines.append(L.t("All of this is in the practice journal on this device, and everybody who uses the game here adds to it and can read it. Nobody marks it, and no export contains it."))
	game.report_text.text="\n\n".join(lines)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
