extends "res://game/ui/desk_page.gd"
## Build 16B: build 15A's quote, cash forecast, capital plan and daily management models in the game, on the
## FINANCE DESK clipboard (Business panel "Finance desk", game menu id 14). Every page is report text plus
## focusable link buttons, so it works by mouse and by keyboard (Tab / arrows, Enter).
##
##   PX-057 AUD-09  QUOTES AND BIDS: for each campaign bid the labour, machine load, qualified people,
##                  materials, delivery against the due date with the orders it delays, and the cash (spend
##                  before the receipt, invoice and receipt minutes) and margin; book it with its estimate.
##                  QUOTE VS ACTUAL reconciles a delivered quoted order row by row with explanations.
##   HF-28 MF-032   eligibility, cost and consequence: the two bids' margin, cash timing and constraint use
##                  side by side; whether a rush order, an equipment upgrade or an extra shift improves
##                  service, contribution or cash, and over which period.
##   PX-059         CASH FORECAST: earned revenue, receipts and upcoming payments kept apart; a shortage names
##                  its minute, cause and the available actions (the bridge and a recovery plan act here).
##   PX-056 MF-038  CAPITAL PLAN: repair, replace, buy, lease and a second shift under the cash budget with
##                  capacity, cash now and per shift, when costs hit, resilience, commissioning and the
##                  promise each protects; two options compared with the cost crossover shift.
##   PX-060         commissioning projects: plan with an owner, readiness (dependencies, downtime, acceptance),
##                  launch, proof in operation and a review of the benefit after a later shift.
##   MF-030 MF-031  DAILY MANAGEMENT: the integrated plan with overtime, outsourcing, moving work and
##                  renegotiating compared by cost, qualified coverage and other orders; the daily meeting
##                  splits GM decisions from delegated actions under a limit, and the next review traces each
##                  owned action to its job or floor condition.
##   MF-033         BALANCED REVIEW: the scorecard against the shift-opening baseline, warning when
##                  utilisation rises while work in progress or missed promises grow.

const Quote=preload("res://game/sim/quote_model.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const Handover=preload("res://game/sim/handover.gd")
var handover_pick: Dictionary={}
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Appraisal=preload("res://game/sim/investment_appraisal.gd")
const Risks=preload("res://game/sim/risk_register.gd")
const BoardPack=preload("res://game/sim/board_pack.gd")
const LIMITS=[0,300,500,1500]
const PAIRS=[["buy","lease"],["repair","replace"],["lease","second_shift"],["buy","second_shift"]]

var bid: int=0
var relaxed: bool=false
var pair: int=0
var baseline: Dictionary={}  ## balanced review baseline: {"shift","card"}

func available() -> bool:
	return model().s.has("finance") and model().is_business()

func back_links() -> void:
	if page!="desk": link(L.t("Finance desk"),open_desk)
	link(L.t("Back to Business"),func():
		main.report_panel.hide()
		main.hud_panels.open_business())

## The balanced review compares against the first scorecard taken this shift of this business (shift opening
## when the desk is opened at minute 0), or a baseline the player sets.
func ensure_baseline() -> void:
	var shift: int=int(model().s.get("business",{}).get("shift",1))
	if baseline.is_empty() or int(baseline.shift)!=shift or baseline.model!=model().get_instance_id() or int(baseline.card.minute)>int(model().s.minute):
		baseline={"shift":shift,"model":model().get_instance_id(),"card":Daily.scorecard(model())}

# ---------------------------------------------------------------- desk index

## FINANCE DESK. finance_surface.gd:open_desk
func open_desk() -> void:
	begin("FINANCE DESK","desk")
	if not available():
		finish([L.t("The finance desk opens in a campaign or sandbox business. Start a business to quote bids, forecast cash and plan capital.")])
		return
	ensure_baseline()
	var forecast: Dictionary=CashOutlook.forecast(model())
	var lines: Array=[L.f("FINANCE DESK · shift %d · minute %d · cash %s",[int(model().s.business.shift),int(model().s.minute),L.money(int(model().s.cash))])]
	if not forecast.is_empty():
		lines.append(L.f("Forecast close %s · earned %s · received %s",[L.money(int(forecast.close)),L.money(int(forecast.earned)),L.money(int(forecast.received))]))
		if not forecast.shortage.is_empty(): lines.append(L.dynamic(forecast.shortage.text))
	var limit: Dictionary=Capital.constraint(model())
	if not limit.is_empty(): lines.append(L.f("Constraint: %s · %dm committed on %d machine(s)",[L.t(limit.stage),int(limit.committed),int(limit.machines)]))
	link(L.t("Quotes and bids"),func(): show_quotes())
	link(L.t("Cash forecast"),show_cash)
	link(L.t("Capital plan"),show_capital)
	link(L.t("Daily management"),show_daily)
	link(L.t("Balanced review"),show_review)
	link(L.t("Investment appraisal"),show_appraisal)
	link(L.t("Risk register"),show_risks)
	link(L.t("Board pack"),show_board)
	back_links()
	finish(lines)

# ---------------------------------------------------------------- quotes and bids (PX-057, HF-28, MF-032, AUD-09)

func eligibility(index: int) -> String:
	if not model().campaign_bids_available(): return L.t("Not eligible: customer bids are for campaign businesses.")
	if model().s.business.has("booked_bid"): return L.f("Not eligible: %s is already booked for next shift.",str(model().s.business.booked_bid.name))
	var standing: Dictionary=Wellbeing.customer_standing(model(),model().BID_CUSTOMERS[index].name)
	if standing.get("relaxed_only",false) and not relaxed: return L.t("Eligible only with the longer lead time: this customer recalls late deliveries.")
	return L.t("Eligible: you can book this bid for next shift.")

## QUOTES AND BIDS. finance_surface.gd:show_quotes
func show_quotes(index: int=-1) -> void:
	if index>=0: bid=index
	begin("QUOTES AND BIDS","quotes")
	var lines: Array=[]
	var estimate: Dictionary=Quote.preview(model(),bid,relaxed)
	if estimate.has("error"):
		lines.append(L.dynamic(str(estimate.error)))
		lines.append(eligibility(bid))
	else:
		lines.append_array(estimate_lines(estimate))
		lines.append(eligibility(bid))
		var other: Dictionary=Quote.preview(model(),(bid+1)%model().BID_CUSTOMERS.size(),relaxed)
		if not other.has("error"):
			lines.append("")
			lines.append(L.t("ORDER ECONOMICS"))
			for line in Quote.compare_orders(Quote.economics(estimate),Quote.economics(other)): lines.append("· "+L.dynamic(line))
		lines.append("")
		lines.append(L.t("DECISION EFFECTS"))
		for effect in Capital.decision_effects(model(),bid):
			lines.append(L.f("%s · service: %s · contribution %s · cash %s · %s",[L.t(effect.decision),L.dynamic(effect.service),
				L.signed_money(int(effect.contribution)),L.signed_money(int(effect.cash)),L.dynamic(effect.period)]))
		var count: int=model().BID_CUSTOMERS.size()
		link(L.f("Next bid: %s",model().BID_CUSTOMERS[(bid+1)%count].name),func(): show_quotes((bid+1)%count))
		link(L.t("Quote the standard lead time") if relaxed else L.t("Quote 25m more lead time for a 5% discount"),func():
			relaxed=not relaxed
			show_quotes())
		if not model().s.business.has("booked_bid"):
			var chosen: int=bid
			link(L.f("Book %s with this estimate",estimate.customer),func(): act(Quote.book(model(),chosen,relaxed),show_quotes))
	var quoted: Array=model().s.jobs.filter(func(job): return job.has("quote"))
	if not quoted.is_empty():
		lines.append("")
		lines.append(L.t("QUOTED ORDERS"))
	for job in quoted:
		lines.append(L.f("Order %02d %s · %s",[int(job.id)+1,job.name,L.t(job.status)]))
		if job.status=="Delivered":
			var id: int=int(job.id)
			link(L.f("Quote vs actual · Order %02d",id+1),func(): show_actual(id))
	back_links()
	finish(lines)

func estimate_lines(estimate: Dictionary) -> Array:
	var lines: Array=[L.f("%s · price %s · due minute %d · paid %dm after delivery",[estimate.customer,L.money(int(estimate.price)),int(estimate.due),int(estimate.term)])]
	lines.append(L.f("Labour: %dm of operations + %dm of setups = %s at %s a minute",[int(estimate.labour.minutes),int(estimate.labour.setup_minutes),
		L.money(int(estimate.labour.cost)),L.money_cents(float(estimate.labour.wage_per_minute))]))
	for line in estimate.stages:
		lines.append(L.f("  %s load: %dm committed + this bid = %dm of %dm (%d%%) · qualified %s",[L.t(line.stage),int(line.committed),int(line.with_bid),int(line.capacity),
			int(line.percent),", ".join(line.qualified) if not line.qualified.is_empty() else L.t("nobody")]))
	for row in estimate.materials:
		lines.append(L.f("  %s: %d needed, %d free, %d short · buy %d lot(s) for %s",[L.t(row.material),int(row.units),int(row.free),int(row.short),int(row.lots),L.money(int(row.purchase))]))
	var delivery: String=L.t("no projected delivery") if int(estimate.delivery)<0 else L.f("minute %d to %d",[int(estimate.delivery_range[0]),int(estimate.delivery_range[1])])
	lines.append(L.f("Delivery %s against due %d · %s · %d other order(s) delayed, %d newly late",[delivery,int(estimate.due),L.t("on time") if estimate.on_time else L.t("late"),
		estimate.delayed.size(),int(estimate.newly_late)]))
	lines.append(L.f("Cash: %s spent before the receipt · invoice at minute %d · receipt %s at minute %d",[L.money(int(estimate.cash.spend_before_receipt)),
		int(estimate.cash.invoice_at),L.money(int(estimate.cash.receipt)),int(estimate.cash.receipt_at)]))
	lines.append(L.f("Margin %s = price %s − materials %s − labour %s",[L.signed_money(int(estimate.margin)),L.money(int(estimate.price)),L.money(int(estimate.material_cost)),L.money(int(estimate.labour.cost))]))
	for risk in estimate.risks: lines.append("  ! "+L.dynamic(risk))
	return lines

## QUOTE VS ACTUAL. finance_surface.gd:show_actual
func show_actual(id: int) -> void:
	begin("QUOTE VS ACTUAL","actual")
	var job: Dictionary=model().s.jobs[id] if id>=0 and id<model().s.jobs.size() else {}
	var result: Dictionary=Quote.reconcile(model(),job) if not job.is_empty() else {"error":"Quote versus actual is available after a quoted order is delivered."}
	var lines: Array=[]
	if result.has("error"):
		lines.append(L.dynamic(result.error))
	else:
		lines.append(L.f("Order %02d %s · %s",[id+1,job.name,L.t("on time") if result.on_time else L.t("late")]))
		for row in result.rows:
			lines.append(L.f("%s: quoted %d · actual %d · variance %+d · %s",[L.t(row.name),int(row.estimate),int(row.actual),int(row.variance),L.dynamic(row.explanation)]))
		lines.append(L.f("Receipt: quoted at minute %d of the order, paid at minute %d",[int(result.quoted_receipt_at),int(result.receipt_at)]))
		lines.append(L.t("The margin variance equals the price change less the labour and material changes.") if result.reconciles else L.t("The margin variance does not reconcile."))
	link(L.t("Quotes and bids"),func(): show_quotes())
	back_links()
	finish(lines)

# ---------------------------------------------------------------- cash forecast (PX-059, HC-06)

## CASH FORECAST. finance_surface.gd:show_cash
func show_cash() -> void:
	begin("CASH FORECAST","cash")
	var forecast: Dictionary=CashOutlook.forecast(model())
	var lines: Array=[]
	if forecast.is_empty():
		lines.append(L.t("A cash forecast needs a business with finance."))
	else:
		lines.append(L.f("Minutes %d to %d · opening %s",[int(forecast.start),int(forecast.end),L.money(int(forecast.opening))]))
		lines.append(L.f("EARNED (invoiced on delivery): %s on %d invoice(s)",[L.money(int(forecast.earned)),forecast.invoices.size()]))
		for invoice in forecast.invoices:
			lines.append(L.f("  Order %02d %s invoiced at minute %d · %s",[int(invoice.order)+1,L.money(int(invoice.amount)),int(invoice.invoiced_at),L.t("paid") if invoice.paid else L.t("awaiting payment")]))
		lines.append(L.f("RECEIVED this shift: %s · receivable %s",[L.money(int(forecast.received)),L.money(int(forecast.receivable))]))
		for receipt in forecast.scheduled_receipts:
			lines.append(L.f("  Receipt %s due at minute %d",[L.money(int(receipt.amount)),int(receipt.minute)]))
		lines.append(L.t("UPCOMING PAYMENTS"))
		for payment in forecast.payments:
			var when: String=L.f(" at minute %d",int(payment.minute)) if payment.has("minute") else ""
			lines.append(L.f("  %s %s",[L.t(payment.kind),L.money(int(payment.amount))])+when)
		lines.append(L.f("Forecast close %s · after bridge repayment %s",[L.money(int(forecast.close)),L.money(int(forecast.after_bridge))]))
		if forecast.shortage.is_empty():
			lines.append(L.t("No cash shortage is forecast before close."))
		else:
			lines.append(L.dynamic(forecast.shortage.text))
			lines.append(L.t("AVAILABLE ACTIONS"))
			for action in forecast.shortage.actions:
				lines.append("  · "+L.dynamic(action.text)+(" "+L.t("(covers the shortfall)") if action.covers else ""))
				if action.kind=="bridge": link(L.t("Request emergency bridge"),func(): act(model().request_bridge_funding(),show_cash))
	if model().campaign_cash_blocker()=="recovery":
		lines.append(L.t("Cash is negative after the bridge. A recovery plan covers the deficit."))
		link(L.t("Agree a recovery plan"),func():
			main.business_action("agree_recovery_plan")
			show_cash())
	back_links()
	finish(lines)

# ---------------------------------------------------------------- capital plan (PX-056, MF-038, PX-060)

func owner_name() -> String:
	var lead: int=int(model().s.business.get("lead",-1))
	if lead>=0 and lead<model().s.workers.size(): return str(model().s.workers[lead].name)
	var crew: Array=Quote.crew(model())
	return str(crew[0].name) if not crew.is_empty() else ""

func option_line(row: Dictionary, budget: int) -> String:
	var hits: Array=row.hits.map(func(hit): return L.f("%s %s %s",[L.money(int(hit.amount)),L.t(hit.type),L.t(hit.when)]))
	return L.f("%s · %s · %s now, %s a shift · +%dm capacity · %s · commissioning %dm: %s · protects %s · costs: %s · %s",[L.dynamic(row.label),L.t(row.spend),
		L.money(int(row.cash_now)),L.money(int(row.per_shift)),int(row.capacity_minutes),L.dynamic(row.resilience),int(row.commissioning.downtime),
		"; ".join(row.commissioning.steps.map(func(step): return L.dynamic(step))),L.dynamic(row.protects),"; ".join(hits),
		L.t("within budget") if int(row.cash_now)<=budget else L.t("over budget")])

## CAPITAL PLAN. finance_surface.gd:show_capital
func show_capital() -> void:
	begin("CAPITAL PLAN","capital")
	var budget: int=maxi(0,int(model().s.cash))
	var limit: Dictionary=Capital.constraint(model())
	var lines: Array=[L.f("Budget: %s cash · constraint %s",[L.money(budget),L.t(limit.get("stage",""))])]
	for row in Capital.options(model()): lines.append(option_line(row,budget))
	var chosen: Array=PAIRS[pair%PAIRS.size()]
	var compared: Dictionary=Capital.compare(model(),chosen[0],chosen[1],budget)
	lines.append("")
	lines.append(L.t("COMPARE"))
	if compared.has("error"): lines.append(L.dynamic(compared.error))
	else:
		for line in compared.lines: lines.append("· "+L.dynamic(line))
		for index in 2:
			lines.append(L.f("%s: %s",[L.dynamic(compared.options[index].label),L.t("viable within the budget") if compared.viable[index] else L.t("not affordable now")]))
	var next: Array=PAIRS[(pair+1)%PAIRS.size()]
	link(L.f("Compare %s and %s",[L.t(next[0]),L.t(next[1])]),func():
		pair=(pair+1)%PAIRS.size()
		show_capital())
	var owner: String=owner_name()
	for option_id in ["buy","lease","replace"]:
		var id: String=option_id
		link(L.f("Plan a commissioning project: %s",L.t(id)),func():
			var project: Dictionary=Capital.plan_project(model(),id,owner)
			act(project.error if project.has("error") else L.f("%s planned: %s, owner %s.",[project.id,L.dynamic(project.capability),project.owner]),show_capital))
	var projects: Array=model().s.get(Capital.KEY,{}).get("projects",[])
	if not projects.is_empty():
		lines.append("")
		lines.append(L.t("COMMISSIONING PROJECTS"))
	for project in projects:
		lines.append(L.f("%s · %s · %s · owner %s · downtime %dm · accept: %dm trial on %d machine(s)",[project.id,L.dynamic(project.capability),L.t(project.state),project.owner,
			int(project.downtime),int(project.acceptance.trial_minutes),int(project.acceptance.machines)]))
		if project.state=="planned":
			for check in Capital.readiness(model(),project):
				lines.append(L.f("  %s %s: %s",[L.t("Ready") if check.ready else L.t("Open"),L.t(check.check),L.dynamic(check.evidence)]))
		if project.has("review"): lines.append(L.f("  Review: %.2f worked minutes per minute before launch, %.2f after",[float(project.review.before),float(project.review.after)]))
		var id: String=project.id
		if project.state=="planned": link(L.f("Launch %s",id),func(): act(Capital.launch(model(),id),show_capital))
		elif project.state=="proven": link(L.f("Review %s",id),func():
			var review: Dictionary=Capital.review(model(),id)
			act(review.error if review.has("error") else review.text,show_capital))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- daily management (MF-030, MF-031)

## DAILY MANAGEMENT. finance_surface.gd:show_daily
func show_daily() -> void:
	begin("DAILY MANAGEMENT","daily")
	var schedule: Dictionary=Daily.plan(model())
	var lines: Array=[L.f("INTEGRATED PLAN · minute %d",int(schedule.minute))]
	for row in schedule.demand:
		lines.append(L.f("  Order %02d %s · due %d · projected %d%s",[int(row.id)+1,row.name,int(row.due),int(row.finish)," · "+L.t("LATE") if row.late else ""]))
	for row in schedule.capacity:
		lines.append(L.f("  %s: %d machine(s), %dm left · present %s%s",[L.t(row.stage),int(row.machines),int(row.minutes),", ".join(row.qualified) if not row.qualified.is_empty() else L.t("nobody"),
			(" · "+L.f("absent %s",", ".join(row.absent))) if not row.absent.is_empty() else ""]))
	if schedule.at_risk.is_empty(): lines.append(L.t("Every open order is projected on time."))
	else:
		var target: Dictionary=schedule.at_risk
		lines.append(L.f("AT RISK: Order %02d %s projected at minute %d, due %d",[int(target.id)+1,target.name,int(target.finish),int(target.due)]))
		for option in schedule.options:
			lines.append(L.f("  %s · cost %s · coverage %s · %s · makes late %s · helps %s · %s",[L.t(option.kind),L.money(int(option.cost)),", ".join(option.coverage.map(func(name): return L.t(name))) if not option.coverage.is_empty() else L.t("nobody"),
				L.t("order on time") if option.target_on_time else L.t("order still late"),orders(option.made_late),orders(option.helped),L.dynamic(option.note)]))
	var held: Dictionary=Daily.meeting(model())
	lines.append("")
	lines.append(L.f("DAILY MEETING · delegation limit %s",L.money(int(held.limit))))
	for item in held.items:
		lines.append(L.f("  %s %s · %s · owner %s · due %d · %s · %s",[item.id,L.t("GM DECISION") if item.requires_gm else L.t("delegated"),L.dynamic(item.condition),item.owner,int(item.due),L.dynamic(item.action),L.money(int(item.cost))]))
	if held.items.is_empty(): lines.append(L.t("  Nothing on the floor needs intervention."))
	var actions: Array=model().s.business.get("daily_actions",[])
	if not actions.is_empty():
		lines.append("")
		lines.append(L.t("OWNED ACTIONS"))
		for action in actions:
			lines.append(L.f("  %s · shift %d · %s · %s · %s",[action.id,int(action.shift),action.owner,L.dynamic(action.action),L.t(action.state)]))
	var cap: int=Daily.limit(model())
	var next_limit: int=LIMITS[(LIMITS.find(cap)+1)%LIMITS.size()] if cap in LIMITS else LIMITS[0]
	link(L.f("Set delegation limit to %s",L.money(next_limit)),func(): act(Daily.set_limit(model(),next_limit),show_daily))
	link(L.t("Hold the daily meeting"),func():
		var meeting: Dictionary=Daily.hold_meeting(model())
		act(L.f("Daily meeting held: %d GM decision(s), %d delegated.",[meeting.gm_decisions.size(),meeting.delegated.size()]),show_daily))
	if not actions.is_empty(): link(L.t("Review owned actions"),show_actions)
	var today: Dictionary=Huddle.board(model())
	var floor_crew: Array=[]
	for index in model().s.workers.size():
		if model().within_worker_calendar(model().s.workers[index]): floor_crew.append(index)
	var agenda: Array=Huddle.keys(today)
	var minutes: int=maxi(1,Huddle.needed_minutes(agenda.size(),true))
	for record in model().s.get(Huddle.KEY,{}).get("records",[]):
		lines.append(L.f("HUDDLE %d - minute %d - %d min x %d people = %d person-minutes - %d item(s)%s",[int(record.id),int(record.minute),int(record.minutes),record.participants.size(),int(record.person_minutes),record.shared.size(),L.t(" - listened") if record.listened else ""]))
	link(L.f("Huddle: share %d board item(s) and listen (%d min, everyone on the floor)",[agenda.size(),minutes]),func(): act(Huddle.hold(model(),floor_crew,agenda,minutes,true).text,show_daily))
	link(L.f("Huddle: the same, but talk for %d min",[minutes+10]),func(): act(Huddle.hold(model(),floor_crew,agenda,minutes+10,true).text,show_daily))
	lines.append("")
	lines.append(L.t("HANDOVER CHECKLIST (tick what you will write; unticked facts are recorded as omitted)"))
	for fact in Handover.facts(model()):
		var key: String=fact.key
		link(("[x] " if handover_pick.get(key,true) else "[ ] ")+L.dynamic(fact.text),func():
			handover_pick[key]=not handover_pick.get(key,true)
			show_daily())
	var author: int=maxi(0,int(model().s.business.get("lead",0)))
	link(L.t("Write the handover"),func(): act(Handover.create(model(),author,Handover.facts(model()).map(func(f): return f.key).filter(func(k): return handover_pick.get(k,true))).text,show_daily))
	for record in Handover.records(model()):
		if not record.has("ack"):
			var id: int=int(record.id)
			link(L.f("Take over handover %d as the incoming lead",[id]),func():
				var taker: int=0
				for index in model().s.workers.size():
					if index!=int(record.author) and model().within_worker_calendar(model().s.workers[index]):
						taker=index
						break
				act(Handover.take_over(model(),id,taker).text,show_daily))
		else:
			for row in Handover.problems(model(),int(record.id)): lines.append("  "+L.dynamic(row.line))
	back_links()
	finish(lines)

func orders(ids: Array) -> String:
	return ", ".join(ids.map(func(id): return "%02d" % (int(id)+1))) if not ids.is_empty() else L.t("none")

## OWNED ACTIONS review: each action traced to its job or floor condition. finance_surface.gd:show_actions
func show_actions() -> void:
	begin("ACTION REVIEW","actions")
	var lines: Array=[L.f("ACTION REVIEW · shift %d · minute %d",[int(model().s.business.shift),int(model().s.minute)])]
	for row in Daily.review_actions(model()):
		lines.append(L.f("%s · %s · owner %s (%s) · traced to %s · due %d · %s",[row.id,L.dynamic(row.action),row.owner,row.assignee,L.dynamic(row.trace),int(row.due),L.t(row.state)]))
	link(L.t("Daily management"),show_daily)
	back_links()
	finish(lines)

# ---------------------------------------------------------------- balanced review (MF-033)

func card_line(card: Dictionary) -> String:
	return L.f("safety %d open · first pass %d%% · attainment %d%% (%d missed) · throughput %d · cost per delivery %s · utilisation %d%% · WIP %d · queue %dm · losses: %d broken, %d servicing, %d idle",[
		int(card.safety.open_incidents),roundi(100*float(card.quality.first_pass_yield)),roundi(100*float(card.delivery.schedule_attainment)),int(card.delivery.missed),
		int(card.delivery.throughput),L.money(roundi(float(card.cost.per_delivery))),roundi(100*float(card.utilisation)),int(card.wip),int(card.queue_minutes),
		int(card.losses.breakdown),int(card.losses.service),int(card.losses.idle)])

## BALANCED REVIEW. finance_surface.gd:show_review
func show_review() -> void:
	begin("BALANCED REVIEW","review")
	ensure_baseline()
	var now: Dictionary=Daily.scorecard(model())
	var lines: Array=[L.f("Baseline (minute %d): ",int(baseline.card.minute))+card_line(baseline.card),L.f("Now (minute %d): ",int(now.minute))+card_line(now)]
	var warnings: Array=Daily.compare(baseline.card,now)
	if warnings.is_empty(): lines.append(L.t("No utilisation gain is hiding growing inventory or missed promises."))
	for warning in warnings: lines.append("! "+L.dynamic(warning))
	link(L.t("Set the baseline to now"),func():
		baseline={"shift":int(model().s.business.shift),"model":model().get_instance_id(),"card":now}
		show_review())
	back_links()
	finish(lines)

# ---------------------------------------------------------------- executive pages (#122, #126, #128; post-v1)

## INVESTMENT APPRAISAL: NPV, IRR and payback for each capital option from a stated receipt forecast and discount rate.
func show_appraisal() -> void:
	begin("INVESTMENT APPRAISAL","appraisal")
	var lines: Array=[L.t("Assumptions you choose: 10% yearly discount rate, three equal year-end receipts of 40% of the outlay. No tax or salvage.")]
	for row in Capital.options(model()):
		var id: String=row.id
		var outlay: int=int(row.cash_now)
		if outlay<=0: continue
		var receipts: Array=[outlay*4/10,outlay*4/10,outlay*4/10]
		var r: Dictionary=Appraisal.appraise(Appraisal.flows_for(model(),id,receipts),1000)
		var irr_text: String=L.f("%.1f%%",float(r.irr.rate)*100.0) if r.irr.status=="ok" else L.t("no IRR")
		lines.append(L.f("%s · outlay %s · NPV %s (at 8%% %s, at 12%% %s) · IRR %s · payback %s",[L.dynamic(row.label),L.money(outlay),L.money(roundi(r.npv)),
			L.money(roundi(r.sensitivity.npv_low)),L.money(roundi(r.sensitivity.npv_high)),irr_text,L.f("year %d",int(r.payback.year)) if int(r.payback.year)>0 else L.t("not within the forecast")]))
		link(L.f("Approve %s on these assumptions",L.t(id)),func(): act(Appraisal.decide(model(),id,receipts,1000,true),show_appraisal))
	for d in model().s.get(Appraisal.KEY,{}).get("decisions",[]):
		lines.append(L.f("Recorded: %s %s at minute %d, discount %.1f%%, NPV %s",[L.t(d.option),L.t("approved") if d.approved else L.t("declined"),int(d.minute),int(d.rate_bp)/100.0,L.money(int(d.npv_cents)/100)]))
	back_links()
	finish(lines)

## RISK REGISTER: ordinal ratings with the linked supplier, hazard or maintenance evidence read from the live state.
func show_risks() -> void:
	begin("RISK REGISTER","risks")
	var lines: Array=[L.t("Ratings are ordinal (low, medium, high), not probabilities.")]
	for e in model().s.get(Risks.KEY,{}).get("entries",[]):
		lines.append(L.f("R-%02d %s · owner %s · inherent %s, residual %s · %s",[int(e.id),L.dynamic(e.title),L.dynamic(e.owner),Risks.rating(int(e.likelihood),int(e.impact)),
			Risks.rating(int(e.residual_likelihood),int(e.residual_impact)),L.dynamic(Risks.evidence(model(),e))]))
		lines.append(L.f("  If %s then %s. Controls: %s",[L.dynamic(e.event),L.dynamic(e.consequence),L.dynamic(", ".join(e.controls))]))
	var owner: String=owner_name()
	link(L.t("Record supplier delay risk"),func(): act(Risks.add(model(),{"title":"Supplier delay","cause":"Single supplier","event":"a delivery arrives late","consequence":"stages wait for material",
		"owner":owner,"controls":["Second supplier"],"likelihood":4,"impact":4,"residual_likelihood":2,"residual_impact":4,"link":{"kind":"supplier","ref":"Standard"}}),show_risks))
	back_links()
	finish(lines)

## BOARD PACK: this quarter's ledger sums against the frozen targets, with any executive conflict the numbers show.
func show_board() -> void:
	begin("BOARD PACK","board")
	var quarter: int=int(model().s.minute)/BoardPack.QUARTER_MINUTES
	var p: Dictionary=BoardPack.pack(model(),quarter)
	var lines: Array=[L.f("Quarter %d (minutes %d-%d%s) from the ledger: revenue %s, expenses %s, result %s, cash change %s",[quarter+1,int(p.from),int(p.to),"" if p.complete else L.t(", in progress"),
		L.money(int(p.revenue_cents)/100),L.money(int(p.expense_cents)/100),L.money(int(p.result_cents)/100),L.money(int(p.cash_change_cents)/100)])]
	lines.append(L.t("On-time share (run to date): ")+(L.f("%.0f%%",float(p.on_time_percent)) if float(p.on_time_percent)>=0.0 else L.t("no completed orders")))
	if p.target.is_empty():
		link(L.t("Commit targets: revenue $2,000, 90% on time"),func(): act(BoardPack.commit(model(),quarter,2000,90),show_board))
	else:
		lines.append(L.f("Frozen targets: revenue %s, on time %d%% · revenue gap %s",[L.money(int(p.target.revenue)),int(p.target.on_time_percent),L.money(int(p.revenue_gap_cents)/100)]))
		if p.has("on_time_gap_points"): lines.append(L.f("On-time gap: %.1f points",float(p.on_time_gap_points)))
	for c in p.conflicts: lines.append(L.dynamic(c))
	back_links()
	finish(lines)
