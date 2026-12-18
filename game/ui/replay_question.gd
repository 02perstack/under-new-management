extends RefCounted
## #435 (ACC-2975..2978): a finished shift played again toward a different question. The question's gates are fixed
## before the run, the run starts from the same opening, and the report shows each gate and each trade-off on its own.

const L=preload("res://game/ui/localization.gd")
const Objectives=preload("res://game/sim/replay_objectives.gd")

static func figures(model) -> Dictionary:
	var trade: Dictionary=Objectives.trade_offs(model)
	trade.erase("slack")
	var quality: Dictionary=model.quality_metrics()
	trade.merge({"minute":int(model.s.minute),"qualifications":int(model.s.training),"checks":int(quality.first_checks),"passes":int(quality.first_passes)})
	if model.s.has("finance"): trade.owed=int(model.s.finance.receivables)
	return trade

## Only a finished shift whose exact opening is kept. Dated and seeded challenges keep their own rules.
static func offered(main) -> bool:
	return main.session_ended() and not main.opening_shift.is_empty() and not main.model.s.get("workplace",{}).has("seeded_challenge")

## A later question is still set from, and compared with, the first run.
static func first_run(model) -> Dictionary:
	return model.s.replay_objective.first if model.s.has("replay_objective") else figures(model)

## The scenario's own variants, or three whose targets come from the first run of this shift.
static func questions(model) -> Array:
	if not Objectives.variants(model).is_empty(): return Objectives.variants(model)
	var first: Dictionary=first_run(model)
	var list: Array=[]
	if int(first.cash)<1000000: list.append({"id":"less_money","name":"Same deliveries, more cash kept","on_time_min":int(first.on_time),"cash_min":maxi(int(first.cash)+1,0)})
	if int(first.open)+int(first.late)>0: list.append({"id":"recover","name":"Recover a late order","on_time_min":int(first.on_time)+1})
	list.append({"id":"training","name":"Protect training time","training_min":mini(int(first.get("qualifications",0))+1,100),"on_time_min":maxi(int(first.on_time)-1,0)})
	return list

static func targets(item: Dictionary) -> String:
	var parts: Array[String]=[]
	if item.has("on_time_min"): parts.append(L.f("at least %d orders on time",[int(item.on_time_min)]))
	if item.has("cash_min"): parts.append(L.f("at least %s cash at the end",[L.money(int(item.cash_min))]))
	if item.has("training_min"): parts.append(L.f("at least %d new qualification",[int(item.training_min)]))
	return "; ".join(parts)

static func add_link(main) -> void:
	if not offered(main): return
	var link: Button=main.report_dialogs.report_link(L.t("Play it again with a different question"),func(): choose(main))
	main.report_links.move_child(link,0)

static func choose(main) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("A DIFFERENT QUESTION")
	var lines: Array[String]=[L.t("Same opening, same orders, same due dates. Pick what this run is for. The targets are fixed now and cannot be changed after you see the result.")]
	if Objectives.variants(main.model).is_empty(): lines.append(L.t("They are set from your first run, so they are not promised to be reachable. There is no combined score."))
	for item in questions(main.model):
		lines.append("%s: %s" % [L.t(item.name),targets(item)])
		main.report_dialogs.report_link(L.t(item.name),func():
			main.shell.confirm_discard(L.t("Play this shift again?"),start.bind(main,item),L.f("Question: %s. It starts from the same opening and replaces the shift on screen. Your first result is kept for comparison.",[L.t(item.name)])))
	main.report_dialogs.report_link(L.t("Back to the shift report"),main.show_report)
	main.report_text.text="\n\n".join(lines)
	main.session_panels.open_report()

static func start(main, item: Dictionary) -> void:
	var question: Dictionary={"variant":item.duplicate(true),"first":first_run(main.model)}
	if main.session_ended(): main.shell.keep_attempt(main.model)
	var snapshot: Dictionary=main.opening_shift.duplicate(true)
	main.reset_shift(false)
	main.model.s=snapshot
	main.opening_shift=snapshot.duplicate(true)
	main.ghost=main.model.copy_model() if snapshot.has("business") or snapshot.has("workplace") else null
	main.model.set_record("replay_objective",question)
	main.floor_camera.fit_site_camera()
	main.show_report()

static func report_lines(main) -> Array[String]:
	var lines: Array[String]=[]
	if not main.model.s.has("replay_objective"): return lines
	var item: Dictionary=main.model.s.replay_objective.variant
	var first: Dictionary=main.model.s.replay_objective.first
	lines.append(L.f("THIS RUN'S QUESTION: %s",[L.t(item.name)]))
	lines.append(L.f("Targets: %s",[targets(item)]))
	if not main.session_ended():
		lines.append(L.t("Decide how to run it, then close this and start the clock. Each target is checked when the shift ends."))
		return ["\n".join(lines)]
	for row in Objectives.gates(main.model,item):
		var met: String=L.t("Met") if row.met else L.t("Not met")
		match row.gate:
			"on_time_min": lines.append(L.f("%s: orders on time %d, target at least %d",[met,row.value,row.target]))
			"cash_min": lines.append(L.f("%s: cash %s, target at least %s",[met,L.money(row.value),L.money(row.target)]))
			"training_min":
				lines.append(L.f("%s: qualifications %d, target at least %d",[met,row.value,row.target]))
				if not row.met: lines.append(L.t("Training takes a person off the floor. Plan who trains, when, and who covers their work before the queue builds."))
	var now: Dictionary=figures(main.model)
	lines.append(L.t("What it traded, each on its own:"))
	for row in [["On time: first run %d, this run %d","on_time"],["Late: first run %d, this run %d","late"],["Still open: first run %d, this run %d","open"],["Qualifications: first run %d, this run %d","qualifications"],["Walking: first run %d tiles, this run %d tiles","travel"],["Finished at: first run minute %d, this run minute %d","minute"]]:
		lines.append(L.f(row[0],[int(first.get(row[1],0)),int(now[row[1]])]))
	lines.append(L.f("Cash: first run %s, this run %s",[L.money(int(first.get("cash",0))),L.money(int(now.cash))]))
	if now.has("owed"): lines.append(L.f("Owed by customers, not yet cash: first run %s, this run %s",[L.money(int(first.get("owed",0))),L.money(int(now.owed))]))
	lines.append(L.f("Passed first check: first run %d of %d, this run %d of %d",[int(first.get("passes",0)),int(first.get("checks",0)),int(now.passes),int(now.checks)]))
	lines.append(L.t("Held the same: opening floor, people, orders and due dates."))
	return ["\n".join(lines)]
