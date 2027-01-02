extends RefCounted
## #1578: the shift is gone through once more, from decision to decision. Each page stops at one: what was decided and what the floor showed
## just before it. What came later is left out on purpose. The learner marks the clues they missed; the marks and the
## reason for the decision go into the practice journal. A rule of their own that this decision tests is asked about here (#1581).
const L=preload("res://game/ui/localization.gd")
const Film=preload("res://game/sim/decision_film.gd")
const Log=preload("res://game/sim/decision_log.gd")
const Rules=preload("res://game/sim/own_rules.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const Investigation=preload("res://game/ui/investigation.gd")

static func add_link(game) -> void:
	var count: int=game.decision_film.stops.size()
	if count>0: game.report_navigation_link(L.f("Stop at each of my decisions (%d)" if Film.gone(game.decision_film.stops)==0 else "Stop at each of my last %d decisions",[count]),game.show_report,func(): show(game))

static func did_text(one) -> String:
	if one is String: return L.dynamic(one)
	return L.f("Queue rule: %s",[L.t(one[1])]) if one[0]=="policy" else L.f("Work limit: %d orders at once",[int(one[1])])

static func clue_text(clue: Dictionary) -> String:
	match clue.entity:
		"promise": return L.f("Next promise: %s, due at minute %d",[L.job(clue.name),int(clue.issue)])
		"load": return L.f("%d orders on the floor, limit %d, %d open in all",[int(clue.index),int(clue.issue),int(clue.name)])
		"cash": return L.f("Cash: %s",[L.money(int(clue.index))])
	return Investigation.alert_label(clue).trim_prefix("! ")

## What the log calls this shift: the case, or the kind of game.
static func place(game) -> String:
	return str(game.model.s.workplace.name) if game.model.is_workplace() else game.model.mode()

static func show(game, at: int=0) -> void:
	var stops: Array=game.decision_film.stops
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("My decisions").to_upper()
	game.report_text.set_meta("story",true) # read before marking, so a small window never folds it away
	if at>=stops.size(): summary(game,stops)
	else: one(game,stops,at)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func one(game, stops: Array, at: int) -> void:
	var stop: Dictionary=stops[at]
	var gone: int=Film.gone(stops)
	var lines: Array=[L.f("Decision %d of %d, at minute %d",[gone+at+1,gone+stops.size(),int(stop.minute)]),
		L.t("What you decided")+"\n"+"\n".join(stop.did.map(func(line): return "• "+did_text(line))),
		L.t("The list shows what you could see on the floor just before that. What came later is not in it, because you could not know it. Mark each clue that you missed.")]
	if stop.has("more"): lines.insert(2,L.f("%d more lines of the shift log had no room here.",[int(stop.more)]))
	if stop.seen.has("more"): lines.append(L.f("%d more alerts were open and had no room in the list. Orders at risk stand first in it.",[int(stop.seen.more)]))
	game.report_text.text="\n\n".join(lines)
	var row: Dictionary=Log.find(game.run_started,stop)
	for clue in Film.clues(stop):
		var link: Button=game.report_link("",func(): pass)
		link.toggle_mode=true
		link.button_pressed=Log.has_clue(row,clue)
		link.name="Clue_%s_%d_%s" % [clue.entity,int(clue.index),str(clue.issue).validate_node_name()]
		var caption=func(on: bool): link.text=L.f("I missed: %s",[clue_text(clue)]) if on else clue_text(clue)
		caption.call(link.button_pressed)
		link.toggled.connect(func(on: bool):
			var refused: String=Log.mark(game.run_started,place(game),stop,clue,on)
			if refused=="": caption.call(on)
			else:
				link.set_pressed_no_signal(not on)
				game.refuse(refused))
	var why: LineEdit=ProjectPanel.add_input(game.report_links,"Reason",L.t("Why did you decide this? One sentence, if you like."))
	why.max_length=Log.Journal.LIMIT
	why.text=row.get("reason","")
	var run: String=game.run_started # the page may be left because another save opens
	var where: String=place(game)
	var keep:=func(text: String): game.answer(Log.explain(run,where,stop,text),L.t("Saved in your practice journal"))
	why.text_submitted.connect(keep)
	ProjectPanel.keep_typed(why,keep)
	game.report_link(L.t("Save my reason"),func(): keep.call(why.text)).name="SaveReason"
	for rule in Rules.tested(stop,Film.clues(stop)): ask_rule(game,stop,rule)
	game.report_link(L.t("Next decision") if at+1<stops.size() else L.t("The list of my decisions"),func(): show(game,at+1)).name="NextStop"
	if at>0: game.report_link(L.t("The decision before"),func(): show(game,at-1)).name="StopBefore"

## Only the learner can tell whether a rule in their own words was kept.
static func ask_rule(game, stop: Dictionary, rule: Dictionary) -> void:
	ProjectPanel.add_label(game.report_links,L.f("Your rule: %s Did you keep it here?",[rule.text]))
	var given: int=Rules.answer_at(rule,game.run_started,stop)
	var buttons: Array=[]
	for kept in [true,false]:
		var link: Button=game.report_link(L.t("I kept it") if kept else L.t("I did not keep it"),func(): pass)
		link.name=("Kept_" if kept else "Broken_")+rule.kind.replace("/","_")
		link.toggle_mode=true
		link.button_pressed=given>=0 and rule.kept[given].kept==kept
		link.pressed.connect(func():
			for other in buttons: other.set_pressed_no_signal(other==link)
			game.answer(Rules.answer(rule.kind,game.run_started,stop,kept),L.t("Saved in your practice journal")))
		buttons.append(link)

static func summary(game, stops: Array) -> void:
	var lines: Array=[L.t("Your decisions in this shift and the clues you marked as missed. The marks and your reasons are in your private practice journal on this device.")]
	if Film.gone(stops)>0: lines.append(L.f("The first %d decisions of this shift are not here: there is room for the last %d.",[Film.gone(stops),Film.MOST]))
	var rows: Array=Log.rows()
	for index in stops.size():
		var stop: Dictionary=stops[index]
		var missed: Array=Log.find(game.run_started,stop,rows).get("missed",[])
		lines.append(L.f("Minute %d: %s",[int(stop.minute),"; ".join(stop.did.map(did_text))])+"\n"+(L.t("No clue marked") if missed.is_empty() else L.f("Clues you missed: %s",["; ".join(missed.map(clue_text))])))
		game.report_link(L.f("Decision at minute %d",[int(stop.minute)]),func(): show(game,index)).name="Stop%d" % index
	game.report_link(L.t("My decisions and rules"),func(): game.inspector_history.step(game,"MY DECISIONS",func(): show(game,stops.size()),func(): load("res://game/ui/own_rules_ui.gd").show(game))).name="OwnRules"
	lines.append(L.t("Kept are changes that you made while the clock stood or between two minutes: what the shift log wrote down, the queue rule and the work limit. A decision to leave things as they are leaves no mark."))
	game.report_text.text="\n\n".join(lines)
