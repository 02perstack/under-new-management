extends RefCounted
## #435 (ACC-2975..2978): a finished shift played again toward a different question. The question's gates are fixed
## before the run, the run starts from the same opening, and the report shows each gate and each trade-off on its own.

const L=preload("res://game/ui/localization.gd")
const Objectives=preload("res://game/sim/replay_objectives.gd")
const Model=preload("res://game/sim/simulation.gd")

static func figures(model) -> Dictionary:
	var trade: Dictionary=Objectives.trade_offs(model)
	trade.erase("slack")
	var quality: Dictionary=model.quality_metrics()
	trade.merge({"minute":int(model.s.minute),"qualifications":int(model.s.training),"checks":int(quality.first_checks),"passes":int(quality.first_passes)})
	if model.s.has("finance"): trade.owed=int(model.s.finance.receivables)
	var signed: Dictionary=Objectives.safety_sign_off(model)
	if signed.events>0: trade.merge({"safety_delay":int(signed.delay),"safety_open":int(signed.open)})
	if model.s.has("supply"):
		trade.wear=Objectives.most_wear(model)
		for material in Model.MATERIALS.size(): trade["kept_%d" % material]=int(Objectives.material_orders(model,material).on_time)
	# The first purchase, so a supplier delay can be aimed at a delivery that was really on its way.
	var purchases: Array=model.s.get("supply",{}).get("purchases",[])
	if not purchases.is_empty(): trade.merge({"bought":int(purchases[0].ordered),"bought_lead":int(purchases[0].promised),"bought_material":int(purchases[0].kind)})
	return trade

## Only a finished shift whose exact opening is kept. Dated and seeded challenges keep their own rules.
const LABEL="Play it again with a different question"

static func offered(main) -> bool:
	return main.session_ended() and not main.opening_shift.is_empty() and not ["seeded_challenge","crew_race"].any(func(key): return main.model.s.get("workplace",{}).has(key))

## Why a finished shift, or one that never finishes, has no other question. "" when there is nothing to explain.
static func why_not(main) -> String:
	if main.model.s.get("casual_factory",false): return L.t("Casual Factory has no last minute, so there is no finished shift to play again with a different question.")
	if main.session_ended() and main.opening_shift.is_empty(): return L.t("This shift cannot be played again with a different question. Its exact opening was not kept, so two runs could not be compared fairly.")
	return ""

## A later question is still set from, and compared with, the first run.
static func first_run(model) -> Dictionary:
	return model.s.replay_objective.first if model.s.has("replay_objective") else figures(model)

## The scenario's own variants, or up to seven whose targets come from the first run of this shift.
static func questions(model, opening: Dictionary) -> Array:
	if not Objectives.variants(model).is_empty(): return Objectives.variants(model).filter(func(item): return Objectives.delay_problem(opening,item).is_empty())
	var first: Dictionary=first_run(model)
	var list: Array=[]
	if int(first.cash)<1000000: list.append({"id":"less_money","name":"Same deliveries, more cash kept","on_time_min":int(first.on_time),"cash_min":maxi(int(first.cash)+1,0)})
	if int(first.open)+int(first.late)>0: list.append({"id":"recover","name":"Recover a late order","on_time_min":int(first.on_time)+1})
	var failed: int=int(first.get("checks",0))-int(first.get("passes",0))
	if failed>0: list.append({"id":"quality","name":"Right first time","on_time_min":maxi(int(first.on_time),1),"first_fail_max":failed-1,"first_pass_min":int(first.passes)+1})
	var late_supplier: Dictionary=supplier_question(first,opening)
	if not late_supplier.is_empty(): list.append(late_supplier)
	# Offered once a machine is worn enough to matter: a third of the way to a certain breakdown.
	var wear: int=int(first.get("wear",0))
	if wear*3>=Model.FAILURE_WEAR: list.append({"id":"maintenance","name":"Hand over healthier machines","on_time_min":maxi(int(first.on_time)-1,1),"wear_max":wear*2/3})
	if int(first.get("safety_delay",0))>0: list.append({"id":"safety","name":"Sign off safety controls sooner","on_time_min":maxi(int(first.on_time)-1,0),"safety_delay_max":int(first.safety_delay)/2})
	list.append({"id":"training","name":"Protect training time","training_min":mini(int(first.get("qualifications",0))+1,100),"on_time_min":maxi(int(first.on_time)-1,0)})
	return list

## The first run's orders on time, in total and among the orders the late material feeds, kept although a supplier is late.
## Those orders need at least one on time, and one more than the first run if it bought none of that material. {} when no late delivery can matter, or the shift already has a supplier delay of its own.
static func supplier_question(first: Dictionary, opening: Dictionary) -> Dictionary:
	if opening.get("timeline",[]).any(func(event): return event.kind==Objectives.DELAY): return {}
	var bought: int=int(first.get("bought_material",-1))
	var material: int=Objectives.short_material(opening,bought)
	if material<0: return {}
	# Halfway through the first run's own delivery; otherwise the minute and length used by The revised ETA.
	var minute: int=maxi(1,int(first.get("bought",0))+maxi(1,int(first.get("bought_lead",0))/2)) if material==bought else 18
	var item: Dictionary={"id":"late_supplier","name":"Keep promises when a supplier is late","on_time_min":maxi(int(first.on_time),1),
		"delayed_on_time_min":maxi(int(first.get("kept_%d" % material,0))+int(material!=bought),1),
		"supply_delay":{"minute":minute,"material":material,"delay_minutes":36}}
	return item if Objectives.delay_problem(opening,item).is_empty() else {}

static func delay_text(item: Dictionary) -> String:
	if not item.has(Objectives.DELAY): return ""
	var delay: Dictionary=item[Objectives.DELAY]
	return L.f("Changed on purpose, and stated before the start: any %s delivery still on its way at minute %d comes %d minutes later. The first run did not have this delay.",[L.t(Model.MATERIALS[int(delay.material)]),int(delay.minute),int(delay.delay_minutes)])

static func targets(item: Dictionary) -> String:
	var parts: Array[String]=[]
	if item.has("on_time_min"): parts.append(L.f("at least %d orders on time",[int(item.on_time_min)]))
	if item.has("cash_min"): parts.append(L.f("at least %s cash at the end",[L.money(int(item.cash_min))]))
	if item.has("training_min"): parts.append(L.f("at least %d new qualifications",[int(item.training_min)]))
	if item.has("first_fail_max"): parts.append(L.f("no more than %d failed first checks",[int(item.first_fail_max)]))
	if item.has("first_pass_min"): parts.append(L.f("at least %d passed first checks",[int(item.first_pass_min)]))
	if item.has("wear_max"): parts.append(L.f("no machine more than %d minutes of work past its last service",[int(item.wear_max)]))
	if item.has("safety_delay_max"): parts.append(L.f("every safety event signed off within %d minutes of its checks being ready",[int(item.safety_delay_max)]))
	if item.has("delayed_on_time_min"): parts.append(L.f("at least %d on time among the orders that need %s",[int(item.delayed_on_time_min),L.t(Model.MATERIALS[int(item[Objectives.DELAY].material)])]))
	return "; ".join(parts)

static func add_link(main) -> void:
	if not offered(main): return
	var link: Button=main.report_dialogs.report_link(L.t(LABEL),func(): choose(main))
	main.report_links.move_child(link,0)
	if int(figures(main.model).late)==0: link.set_meta("lead",true) # G-200: every promise kept leaves this as the replay worth having

static func choose(main) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("A DIFFERENT QUESTION")
	var lines: Array[String]=[L.t("Same opening, same orders, same due dates. Pick what this run is for. The targets are fixed now and cannot be changed after you see the result.")]
	if Objectives.variants(main.model).is_empty(): lines.append(L.t("They are set from your first run, so they are not promised to be reachable. There is no combined score."))
	for item in questions(main.model,main.opening_shift):
		lines.append(("%s: %s\n%s" % [L.t(item.name),targets(item),delay_text(item)]).strip_edges())
		main.report_dialogs.report_link(L.t(item.name),func():
			main.shell.confirm_discard(L.t("Play this shift again?"),start.bind(main,item),L.f("Question: %s. It starts from the same opening and replaces the shift on screen. Your first result is kept for comparison.",[L.t(item.name)])))
	main.report_dialogs.report_link(L.t("Back to the shift report"),main.show_report)
	main.report_text.text="\n\n".join(lines)
	main.session_panels.open_report()

static func start(main, item: Dictionary) -> void:
	var question: Dictionary={"variant":item.duplicate(true),"first":first_run(main.model)}
	var refusal: String=Objectives.delay_problem(main.opening_shift,item)
	if not refusal.is_empty():
		main.refuse(refusal)
		return
	if main.session_ended(): main.shell.keep_attempt(main.model)
	var snapshot: Dictionary=main.opening_shift.duplicate(true)
	main.reset_shift(false)
	main.model.s=snapshot
	main.opening_shift=snapshot.duplicate(true) # without the delay, so the next question starts clean
	Objectives.apply_delay(main.model,item)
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
	if item.has(Objectives.DELAY): lines.append(delay_text(item))
	if not main.session_ended():
		lines.append(L.t("Decide how to run it, then close this and start the clock. Each target is checked when the shift ends."))
		return ["\n".join(lines)]
	for row in Objectives.gates(main.model,item):
		var met: String=L.t("Met") if row.met else L.t("Not met")
		match row.gate:
			"on_time_min": lines.append(L.f("%s: orders on time %d, target at least %d",[met,row.value,row.target]))
			"cash_min": lines.append(L.f("%s: cash %s, target at least %s",[met,L.money(row.value),L.money(row.target)]))
			"first_fail_max": lines.append(L.f("%s: failed first checks %d, target no more than %d",[met,row.value,row.target]))
			"first_pass_min": lines.append(L.f("%s: passed first checks %d, target at least %d",[met,row.value,row.target]))
			"delayed_on_time_min": lines.append(L.f("%s: on time among the orders that need %s: %d, target at least %d",[met,L.t(Model.MATERIALS[int(item[Objectives.DELAY].material)]),row.value,row.target]))
			"wear_max":
				lines.append(L.f("%s: most worn machine %d minutes since service, target no more than %d",[met,row.value,row.target]))
				if not row.met: lines.append(L.t("A service puts a machine's wear back to zero and takes it out of use for a while. Plan it for a minute with little work waiting."))
			"safety_delay_max":
				lines.append(L.f("%s: longest wait for a safety sign-off %d minutes after the checks were ready, target no more than %d",[met,row.value,row.target]))
				if row.open>0: lines.append(L.f("Safety events never signed off: %d",[row.open]))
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
	if now.has("wear") and first.has("wear"): lines.append(L.f("Most worn machine: first run %d minutes since service, this run %d",[int(first.wear),int(now.wear)]))
	if now.has("safety_delay") and first.has("safety_delay"): lines.append(L.f("Longest wait for a safety sign-off: first run %d minutes, this run %d minutes",[int(first.safety_delay),int(now.safety_delay)]))
	if item.has(Objectives.DELAY): lines.append_array(delay_lines(main.model,item))
	lines.append(L.t("Held the same: opening floor, people, orders and due dates."))
	return ["\n".join(lines)]

static func delay_lines(model, item: Dictionary) -> Array[String]:
	var delay: Dictionary=item[Objectives.DELAY]
	var result: Dictionary=Objectives.delay_result(model,item)
	var lines: Array[String]=[L.f("Orders that need %s: %d on time, %d late, %d not delivered",[L.t(Model.MATERIALS[int(delay.material)]),result.on_time,result.late,result.open])]
	if result.moved==0: lines.append(L.t("The delay moved nothing you had bought."))
	else:
		lines.append(L.f("Your deliveries the delay moved: %d",[result.moved]))
		if result.open>0: lines.append(L.t("Not caught up: some of these orders were still open at the end."))
		elif result.last>int(delay.minute): lines.append(L.f("Caught up: the last of these orders was delivered at minute %d, %d minutes after the delay.",[result.last,result.last-int(delay.minute)]))
	return lines
