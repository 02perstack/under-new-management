extends "res://game/ui/desk_page.gd"
## The quote, cash forecast, capital plan and daily management models in the game, on the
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
const Module=preload("res://game/sim/method_module.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Hoshin=preload("res://game/sim/hoshin.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const Strategies=preload("res://game/sim/strategy_ledger.gd")
var strategy_pair: int=0
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Appraisal=preload("res://game/sim/investment_appraisal.gd")
const SmallBets=preload("res://game/sim/small_bets.gd")
const Risks=preload("res://game/sim/risk_register.gd")
const Budget=preload("res://game/sim/budget_variance.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const StandardCost=preload("res://game/sim/standard_cost.gd")
const Activity=preload("res://game/sim/activity_costing.gd")
const Observations=preload("res://game/sim/period_observations.gd")
const BoardPack=preload("res://game/sim/board_pack.gd")
const Turnaround=preload("res://game/sim/turnaround_plan.gd")
const DocumentExchange=preload("res://game/ui/document_exchange.gd")
const Statements=preload("res://game/sim/statements.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Financing=preload("res://game/sim/financing.gd")
const SitesPage=preload("res://game/ui/sites_page.gd")
var sites_page
const CashGuard=preload("res://game/ui/cash_guard_ui.gd")
var cash_guard
const DateTalkUi=preload("res://game/ui/date_talk_ui.gd")
var talk_page
const LIMITS=[1500,500,300,0]
const PAIRS=[["buy","lease"],["repair","replace"],["lease","second_shift"],["buy","second_shift"]]

var bid: int=0
var statement_week: int=-1  ## -1 follows the current week
var relaxed: bool=false
var pair: int=0
var portfolio: Array=[]  ## chosen proposal keys in install order; nothing is saved until approval
var baseline: Dictionary={}  ## balanced review baseline: {"shift","card"}

func available() -> bool:
	return model().s.has("finance") and model().is_business()

func desk_title() -> String:
	return "FINANCE DESK"

func back_links() -> void:
	if page!="desk": link(L.t("Finance desk"),open_desk).set_meta("way_back",true)
	link(L.t("Back to Business"),func():
		main.report_panel.hide()
		main.hud_panels.open_business())

## The balanced review compares against the first scorecard taken this shift of this business (shift opening
## when the desk is opened at minute 0), or a baseline the player sets.
func ensure_baseline() -> void:
	var shift: int=int(model().s.get("business",{}).get("shift",1))
	if baseline.is_empty() or int(baseline.shift)!=shift or baseline.model!=model().get_instance_id() or int(baseline.card.minute)>int(model().s.minute):
		baseline={"shift":shift,"model":model().get_instance_id(),"card":Daily.scorecard(model())}

## The page of a talk about a later date (#1671), built when a late order first offers it.
func date_talks():
	if talk_page==null: talk_page=DateTalkUi.new(main)
	return talk_page

## The pages of epic #1519, built when the desk first opens.
func guard():
	if cash_guard==null:
		cash_guard=CashGuard.new(main)
		cash_guard.back=open_desk
	return cash_guard

# ---------------------------------------------------------------- desk index

## FINANCE DESK. finance_surface.gd:open_desk
func open_desk() -> void:
	begin("FINANCE DESK","desk")
	if not available():
		finish([L.t("The finance desk opens in a campaign or sandbox business. Start a business to quote bids, forecast cash and plan capital.")])
		return
	ensure_baseline()
	var forecast: Dictionary=CashOutlook.forecast(model())
	var cash: Dictionary=model().cash_outlook()
	if not cash.is_empty():
		main.session_panels.desk_snapshot([[L.t("Opening cash"),L.money_cents(cash.opening),false],
			[L.f("Lowest balance · minute %d",cash.low_minute),L.money_cents(cash.low),cash.low<0],
			[L.t("Projected close"),L.money_cents(cash.close),cash.close<0]])
	var lines: Array=[L.f("FINANCE DESK · shift %d · minute %d · cash %s",[int(model().s.business.shift),int(model().s.minute),L.money(int(model().s.cash))])]
	if not forecast.is_empty():
		lines.append(L.f("Forecast close %s · earned %s · received %s",[L.money(roundi(forecast.close)),L.money(int(forecast.earned)),L.money(int(forecast.received))]))
		if not forecast.shortage.is_empty():
			lines.append(L.dynamic(forecast.shortage.text))
			lines.append_array(tied_lines(forecast))
	if not guard().Late.late_orders(model()).is_empty(): lines.append(guard().late_line())
	# T-008: the Machine board's own finding; before the clock has run, only the plan can be told.
	var measured: Dictionary=main.inventory_surface.diagnosis()
	var limit: Dictionary=Capital.constraint(model())
	if not measured.is_empty(): lines.append(L.dynamic(measured.constraint.text))
	elif not limit.is_empty(): lines.append(L.f("Most work planned per machine: %s · %dm on %d machine(s)",[L.t(limit.stage),int(limit.committed),int(limit.machines)]))
	heading("Can I pay?")
	link(L.t("Cash forecast"),show_cash)
	link(L.t("Loans and covenants"),show_financing)
	link(L.t("Statements"),show_statements)
	link(L.t("Budget against actual"),show_budget)
	link(L.t("Turnaround plan"),show_turnaround)
	heading("What can go wrong?")
	link(L.t("The next six weeks"),guard().show_calendar)
	link(L.t("Late customers"),guard().show_late)
	link(L.t("Price and true cost"),guard().show_prices)
	link(L.t("An order from abroad"),guard().show_abroad)
	link(L.t("Insurance"),guard().show_cover)
	link(L.t("Small purchases"),guard().show_purchases)
	heading("What earns?")
	link(L.t("Quotes and bids"),func(): show_quotes())
	link(L.t("Activity costing"),show_activity)
	link(L.t("Standard cost variances"),show_standard)
	link(L.t("Department measure"),show_measures)
	link(L.t("Balanced review"),show_review)
	heading("What next?")
	link(L.t("Sites and stock"),func():
		if sites_page==null: sites_page=SitesPage.new(main)
		sites_page.back=open_desk
		sites_page.open())
	link(L.t("Capital plan"),show_capital)
	link(L.t("Investment portfolio"),show_portfolio)
	link(L.t("Small bets"),show_bets)
	link(L.t("Compare two strategies"),show_strategies)
	link(L.t("Daily management"),show_daily)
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
		for effect in Capital.decision_effects(model(),bid,int(main.inventory_surface.limit().get("kind",-1))):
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
		lines.append(L.f("Order %02d %s · %s",[int(job.id)+1,L.job(job.name),L.t(job.status)]))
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
	lines.append(L.f("Delivery %s against due minute %d · %s · %d other order(s) delayed, %d newly late",[delivery,int(estimate.due),L.t("on time") if estimate.on_time else L.t("late"),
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
		lines.append(L.f("Order %02d %s · %s",[id+1,L.job(job.name),L.t("on time") if result.on_time else L.t("late")]))
		for row in result.rows:
			lines.append(L.f("%s: quoted %d · actual %d · variance %+d · %s",[L.t(row.name),int(row.estimate),int(row.actual),int(row.variance),L.dynamic(row.explanation)]))
		lines.append(L.f("Receipt: quoted at minute %d of the order, paid at minute %d",[int(result.quoted_receipt_at),int(result.receipt_at)]))
		lines.append(L.t("The margin variance equals the price change less the labour and material changes.") if result.reconciles else L.t("The margin variance does not reconcile."))
	link(L.t("Quotes and bids"),func(): show_quotes())
	back_links()
	finish(lines)

# ---------------------------------------------------------------- cash forecast (PX-059, HC-06)

## Why a shortage can come while money exists: the journal's balances outside cash (#34).
const TIED_NAMES={"receivables":"unpaid invoices","stock":"stock not yet sold","wip":"work in progress","payables":"bills still to pay"}
func tied_lines(forecast: Dictionary) -> Array:
	var held: Dictionary=forecast.get("tied",{})
	if held.is_empty(): return []
	var lines: Array=[L.f("Cash now %s · owed to you %s · in stock %s · in work in progress %s · payable %s",[L.money(int(forecast.opening)),
		L.money(held.receivables),L.money(held.stock),L.money(held.wip),L.money(held.payables)])]
	if not held.largest.is_empty(): lines.append(L.f("Largest cause outside cash: %s.",L.t(TIED_NAMES[held.largest])))
	return lines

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
		lines.append(L.t("RECEIVABLES BY AGE (most customers pay on the due minute)"))
		for row in CashOutlook.ageing(model()):
			lines.append(L.f("  %s: %s on %d invoice(s)",[L.t(row.label),L.money(int(row.amount)),int(row.count)]))
		lines.append(L.t("UPCOMING PAYMENTS"))
		for payment in forecast.payments:
			var when: String=L.f(" at minute %d",int(payment.minute)) if payment.has("minute") else ""
			lines.append(L.f("  %s %s",[L.t(payment.kind),L.money(int(payment.amount))])+when)
		lines.append(L.f("Forecast close %s · after bridge repayment %s",[L.money(roundi(forecast.close)),L.money(roundi(forecast.after_bridge))]))
		if forecast.shortage.is_empty():
			lines.append(L.t("No cash shortage is forecast before close."))
		else:
			lines.append(L.dynamic(forecast.shortage.text))
			lines.append_array(tied_lines(forecast))
			lines.append(L.t("AVAILABLE ACTIONS"))
			for action in forecast.shortage.actions:
				lines.append("  · "+L.dynamic(action.text)+(" "+L.t("(covers the shortfall)") if action.covers else ""))
				if action.kind=="bridge": link(L.t("Request emergency bridge"),func(): act(model().request_bridge_funding(),show_cash))
	if model().campaign_cash_blocker()=="recovery":
		lines.append(L.t("Cash is negative after the bridge. A recovery plan covers the deficit."))
		link(L.t("Agree a recovery plan"),func():
			main.business_action("agree_recovery_plan")
			show_cash())
	if not forecast.is_empty(): link(L.t("Turnaround plan"),show_turnaround)
	back_links()
	finish(lines)

# ---------------------------------------------------------------- turnaround plan (#1294)

func action_label(id: String) -> String:
	match id.get_slice(":",0):
		"defer_service": return L.f("Defer planned service on %s",[L.dynamic(model().station_name(model().s.stations[int(id.get_slice(":",1))]))])
		"stop_purchasing": return L.t("Stop the lead's purchasing")
		"early_terms": return L.t("Ask customers for early payment on new orders")
		"bridge": return L.t("Request emergency bridge")
	return L.t("Agree a recovery plan")

func turnaround_review_lines(lines: Array) -> void:
	var review: Dictionary=Turnaround.review(model())
	if review.is_empty(): return
	lines.append(L.f("Turnaround plan from minute %d to %d: low point %s before, %s planned, %s reached so far.",[int(review.start),int(review.until),L.money_cents(int(review.before_low)/100.0),L.money_cents(int(review.planned_low)/100.0),L.money_cents(int(review.actual_low)/100.0)]))
	if review.done: lines.append(L.t("The planned low point held.") if review.held else L.t("The planned low point did not hold."))

func show_turnaround() -> void:
	begin("TURNAROUND PLAN","turnaround")
	var forecast: Dictionary=CashOutlook.forecast(model())
	var lines: Array=[]
	if forecast.is_empty(): lines.append(L.t("A cash forecast needs a business with finance."))
	else:
		lines.append(L.f("Lowest forecast balance this shift: %s · close %s",[L.money_cents(float(forecast.low)),L.money_cents(float(forecast.close))]))
		lines.append(L.t("DATED PAYMENTS AND RECEIPTS"))
		for row in Turnaround.obligations(model()): lines.append(L.f("  minute %d · %s · %s",[int(row.minute),L.t(row.kind),L.money_cents(float(row.amount))]))
		lines.append(L.t("Wages and safety spending cannot be cut. New payment terms and stopped purchasing do not move this shift's dated receipts."))
		turnaround_review_lines(lines)
		for id in Turnaround.actions(model()):
			var chosen: String=id
			link(action_label(chosen),func(): act(Turnaround.choose(model(),chosen),show_turnaround))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- weekly statements (#172)

func statement_row(label: String, cents: int) -> String:
	return "  %s  %s" % [label,L.money_cents(cents/100.0)]

## STATEMENTS. finance_surface.gd:show_statements; the journal's weekly income statement, balance sheet and cash flow.
func show_statements() -> void:
	begin("STATEMENTS","statements")
	var lines: Array=[]
	if not available():
		lines.append(L.t("The statements open in a campaign or sandbox business."))
		back_links()
		finish(lines)
		return
	var current: int=Statements.week_of(maxi(int(model().s.minute)-1,0))
	var index: int=current if statement_week<0 or statement_week>current else statement_week
	var report: Dictionary=Statements.week(model().s,index)
	lines.append(L.f("Week %d · minutes %d to %d",[index+1,index*Ledger.WEEK_MINUTES,(index+1)*Ledger.WEEK_MINUTES-1]))
	if not report.available:
		lines.append(L.t("No statements: the journal does not cover this week."))
	else:
		main.session_panels.statements_card(report,index)
		var income: Dictionary=report.income
		lines.append(L.t("INCOME STATEMENT"))
		lines.append(statement_row(L.t("Revenue"),income.revenue))
		lines.append(statement_row(L.t("Cost of sales"),-int(income.cost_of_sales)))
		lines.append(statement_row(L.t("Gross profit"),income.gross_profit))
		for pair in [["wages",L.t("Wages")],["materials",L.t("Materials")],["upkeep",L.t("Upkeep")],["carrying",L.t("Carrying cost")],["site_items",L.t("Site items")],["interest",L.t("Interest")]]:
			if int(income.expenses[pair[0]])!=0: lines.append(statement_row(pair[1],-int(income.expenses[pair[0]])))
		lines.append(statement_row(L.t("Depreciation"),-int(income.depreciation)))
		lines.append(statement_row(L.t("Profit"),income.profit))
		var balance: Dictionary=report.balance
		lines.append(L.t("BALANCE SHEET"))
		for pair in [["cash",L.t("Cash")],["receivables",L.t("Receivables")],["raw_inventory",L.t("Raw materials")],["wip",L.t("Work in progress")],["finished_goods",L.t("Finished goods")],["equipment",L.t("Equipment, net")]]:
			lines.append(statement_row(pair[1],balance.assets[pair[0]]))
		lines.append(statement_row(L.t("Total assets"),balance.total_assets))
		lines.append(statement_row(L.t("Payables"),balance.liabilities.payables))
		lines.append(statement_row(L.t("Loans"),balance.liabilities.loans))
		lines.append(statement_row(L.t("Owner contributions"),balance.equity.contributed))
		lines.append(statement_row(L.t("Retained profit"),balance.equity.retained))
		lines.append(statement_row(L.t("Total liabilities and equity"),balance.total_claims))
		if int(balance.opening_stock)>0: lines.append(statement_row(L.t("Opening stock at declared cost"),balance.opening_stock))
		if int(balance.wip_labour)>0: lines.append(statement_row(L.t("Labour put into work in progress to date"),balance.wip_labour))
		if int(balance.opening_stock)>0 or int(balance.wip_labour)>0: lines.append(L.t("Opening stock is raw material at its declared cost, funded by the owner. Labour on orders and routed work is held in work in progress and moves on with the work."))
		var flow: Dictionary=report.cash_flow
		lines.append(L.t("CASH FLOW"))
		lines.append(statement_row(L.t("Opening cash"),flow.opening))
		lines.append(statement_row(L.t("Operating"),flow.operating))
		lines.append(statement_row(L.t("Investing"),flow.investing))
		lines.append(statement_row(L.t("Financing"),flow.financing))
		lines.append(statement_row(L.t("Net change"),flow.net))
		lines.append(statement_row(L.t("Closing cash"),flow.closing))
		lines.append(L.t("The three statements agree: assets equal liabilities plus equity, and cash flow ends at the cash balance.") if report.agrees else L.t("The statements do not agree. Check the journal."))
		lines.append(L.t("Spending is counted in the week that earned it."))
		lines.append(L.f("Straight-line depreciation: each machine loses 1/%d of its cost per full week after it is bought, with no salvage value.",[Statements.LIFE_WEEKS]))
	if report.available:
		lines.append(L.t("The export holds each week's statement lines and operating measures, dated on the simulation calendar (day 1 is Monday 2001-01-01)."))
		link(L.t("Trace a figure to its entries"),func(): show_figures(index))
	link(L.t("Export period observations (CSV)"),func(): export_observations(index))
	if index>0: link(L.t("Previous week"),func():
		statement_week=index-1
		show_statements())
	if index<current: link(L.t("Next week"),func():
		statement_week=index+1
		show_statements())
	back_links()
	finish(lines)

# ---------------------------------------------------------------- loans, credit line and equity (#139)

## LOANS AND COVENANTS: the debt, the covenant now and at each period end, the consequence and the actions.
func show_financing() -> void:
	begin("LOANS AND COVENANTS","financing")
	var b: Dictionary=Financing.book(model())
	var now: Dictionary=Financing.position(model())
	var lines: Array=[L.f("A fictional lender. Loan %s at %d%% a period; credit line up to %s at %d%% a period; one period is one shift.",[L.money(Financing.LOAN),Financing.LOAN_PERCENT,L.money(Financing.LINE_LIMIT),Financing.LINE_PERCENT]),
		L.t("Covenant: current assets at least 1.5 times current liabilities (all debt counts as current), tested at the end of each period."),
		L.t("If broken: no new borrowing and double interest for the next period, or pay for a waiver."),
		L.f("Loan owed %s · line drawn %s · equity added %s",[L.money(int(b.loan)),L.money(int(b.line)),L.money(int(b.equity))]),
		L.f("Now: current assets %s, current liabilities %s",[L.money_cents(now.assets/100.0),L.money_cents(now.liabilities/100.0)])]
	if b.breach: lines.append(L.t("IN BREACH: borrowing is stopped and interest is doubled this period."))
	for c in b.checks:
		lines.append(L.f("  minute %d · assets %s · liabilities %s · %s",[int(c.minute),L.money_cents(c.assets/100.0),L.money_cents(c.liabilities/100.0),
			L.t("breach, waived") if c.waived else (L.t("breach") if c.breach else L.t("passed"))]))
	if Financing.available(model()):
		for action in [["Borrow $10,000",Financing.take_loan],["Repay $1,000 of the loan",Financing.repay_loan],["Draw $1,000 on the credit line",Financing.draw_line],
				["Repay $1,000 of the credit line",Financing.repay_line],["Add $5,000 of owner equity",Financing.invest]]:
			var run: Callable=action[1]
			link(L.t(action[0]),func(): act(run.call(model()),show_financing))
		if b.breach: link(L.t("Pay $100 for a one-period waiver"),func(): act(Financing.waive(model()),show_financing))
	else: lines.append(L.t("The lender serves sandbox businesses."))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- drill-down from a statement figure (#136)

const INCOME_ACCOUNTS=["revenue","cost_of_sales","materials","wages","upkeep","carrying","site_items","interest"]
## Statement path, label, the sign the statements page shows it with, accounts, scope ("week" movement, balance "upto"
## the week's end, cash "before" it), depreciation included ("week" or "upto") and cash-flow class.
const FIGURES=[
	["income.revenue","Revenue",1,["revenue"],"week","",""],["income.cost_of_sales","Cost of sales",-1,["cost_of_sales"],"week","",""],
	["income.gross_profit","Gross profit",1,["revenue","cost_of_sales"],"week","",""],
	["income.expenses.wages","Wages",-1,["wages"],"week","",""],["income.expenses.materials","Materials",-1,["materials"],"week","",""],
	["income.expenses.upkeep","Upkeep",-1,["upkeep"],"week","",""],["income.expenses.carrying","Carrying cost",-1,["carrying"],"week","",""],
	["income.expenses.site_items","Site items",-1,["site_items"],"week","",""],["income.expenses.interest","Interest",-1,["interest"],"week","",""],
	["income.depreciation","Depreciation",-1,[],"week","week",""],["income.profit","Profit",1,INCOME_ACCOUNTS,"week","week",""],
	["balance.assets.cash","Cash",1,["cash"],"upto","",""],["balance.assets.receivables","Receivables",1,["receivables"],"upto","",""],
	["balance.assets.raw_inventory","Raw materials",1,["raw_inventory"],"upto","",""],["balance.assets.wip","Work in progress",1,["wip"],"upto","",""],
	["balance.assets.finished_goods","Finished goods",1,["finished_goods"],"upto","",""],["balance.assets.equipment","Equipment, net",1,["equipment"],"upto","upto",""],
	["balance.total_assets","Total assets",1,["cash","receivables","raw_inventory","wip","finished_goods","equipment"],"upto","upto",""],
	["balance.liabilities.payables","Payables",1,["payables"],"upto","",""],["balance.liabilities.loans","Loans",1,["loans"],"upto","",""],
	["balance.equity.contributed","Owner contributions",1,["equity"],"upto","",""],["balance.equity.retained","Retained profit",1,INCOME_ACCOUNTS,"upto","upto",""],
	["balance.total_claims","Total liabilities and equity",1,["payables","loans","equity","revenue","cost_of_sales","materials","wages","upkeep","carrying","site_items","interest"],"upto","upto",""],
	["cash_flow.opening","Opening cash",1,["cash"],"before","",""],["cash_flow.operating","Operating",1,["cash"],"week","","operating"],
	["cash_flow.investing","Investing",1,["cash"],"week","","investing"],["cash_flow.financing","Financing",1,["cash"],"week","","financing"],
	["cash_flow.net","Net change",1,["cash"],"week","",""],["cash_flow.closing","Closing cash",1,["cash"],"upto","",""]]

static func figure(path: String) -> Array:
	for row in FIGURES:
		if row[0]==path: return row
	return []

## The journal entries (and unposted accruals, and depreciation of purchases) behind one figure of week `index`, as
## {minute,kind,ref,cents}; the cents add up to the figure as the statements page shows it. Same week assignment and
## cash-flow classes as statements.gd; statement_drilldown_tests.gd holds every figure to that sum.
static func trace(state: Dictionary, index: int, path: String) -> Array:
	var spec: Array=figure(path)
	var out: Array=[]
	if spec.is_empty() or not state.has(Ledger.KEY): return out
	var entries: Array=state[Ledger.KEY].entries.duplicate()
	if index==Statements.week_of(maxi(int(state.get("minute",0))-1,0)):
		entries.append({"kind":"pending","minute":int(state.get("minute",0)),"ref":"","lines":Statements.pending_lines(state)})
	# Assets and cash are shown as debit balances; income, liabilities and equity as credit balances.
	var debit: bool=path.begins_with("balance.assets") or path=="balance.total_assets" or path.begins_with("cash_flow")
	for entry in entries:
		var carried: bool=entry.kind=="opening" or entry.kind=="migration"
		var at: int=-1 if carried else Statements.week_of(Statements.earned_minute(entry))
		var cents: int=0
		var kind: String="operating"
		var bought: int=0
		for line in entry.lines:
			var delta: int=int(line.debit_cents)-int(line.credit_cents)
			if line.account in spec[3]: cents+=delta if debit else -delta
			if line.account in ["equity","loans"]: kind="financing"
			elif line.account=="equipment":
				if kind!="financing": kind="investing"
				if delta>0 and not carried: bought+=delta
		var inside: bool=at==index if spec[4]=="week" else (at<index if spec[4]=="before" else at<=index)
		if inside and cents!=0 and (spec[6]=="" or spec[6]==kind): out.append({"minute":int(entry.minute),"kind":entry.kind,"ref":entry.ref,"cents":cents})
		if spec[5]!="" and bought>0 and at<=index:
			var share: int=Statements.accumulated([[at,bought]],index)
			if spec[5]=="week": share-=Statements.accumulated([[at,bought]],index-1)
			if share!=0: out.append({"minute":int(entry.minute),"kind":"depreciation","ref":"%s %s" % [entry.kind,entry.ref],"cents":-share})
	return out

## The game record an entry came from, read from its stable kind and ref (never from the rotating event log).
func source(row: Dictionary) -> String:
	var parts: PackedStringArray=str(row.ref).split(":")
	if row.kind=="pending": return L.t("spending accrued, not yet posted")
	if row.kind=="depreciation": return L.t("straight-line share of this equipment purchase")
	if row.kind=="opening" or row.kind=="migration": return L.t("balances when the journal opened")
	if parts.size()>1 and parts[0]=="order" and parts[1].is_valid_int() and int(parts[1])>=0 and int(parts[1])<model().s.jobs.size():
		var job: Dictionary=model().s.jobs[int(parts[1])]
		return L.f("Order %02d %s",[int(job.id)+1,L.job(job.name)])
	if parts.size()>2 and parts[0]=="lot" and parts[1].is_valid_int(): return L.f("Material lot %d",int(parts[1])+1)
	if parts.size()>2 and parts[0]=="po" and parts[1].is_valid_int(): return L.f("Purchase order %d",int(parts[1])+1)
	if parts.size()>2 and parts[0]=="item": return L.f("Parts store item %s",parts[1])
	if parts.size()>2 and parts[0]=="transfer" and parts[1].is_valid_int(): return L.f("Regional transfer %d",int(parts[1])+1)
	if parts.size()>1 and parts[0]=="funding": return L.t("lender or owner funding")
	if parts.size()==3 and parts[0] in ["period","week"] and parts[1].is_valid_int():
		return L.f("routine spending up to minute %d",[Statements.earned_minute(row)])
	if parts.size()>1 and parts[0]=="shift" and parts[1].is_valid_int(): return L.f("close of shift %d",[int(parts[1])])
	if str(row.ref).is_valid_int(): return L.t("no source record named on this entry")
	return L.dynamic(str(row.ref))

## TRACE A FIGURE: every statement figure of the week as a button.
func show_figures(index: int) -> void:
	begin("TRACE A FIGURE","figures")
	var report: Dictionary=Statements.week(model().s,index)
	var lines: Array=[L.f("Week %d. Choose a figure to see the journal entries and game records behind it.",[index+1])]
	if report.available:
		for row in FIGURES:
			var path: String=row[0]
			link("%s · %s" % [L.t(row[1]),L.money_cents(int(row[2])*Observations.pick(report,path)/100.0)],func(): show_figure(index,path))
	link(L.t("Statements"),show_statements)
	back_links()
	finish(lines)

func show_current_figure(path: String) -> void:
	show_figure(Statements.week_of(maxi(int(model().s.minute)-1,0)),path)

## One figure's entries, the newest 20 on the page; the CSV holds them all.
func show_figure(index: int, path: String) -> void:
	begin("TRACE A FIGURE","figure")
	var rows: Array=trace(model().s,index,path)
	var sum: int=0
	for row in rows: sum+=int(row.cents)
	var lines: Array=[L.f("%s, week %d: %s from %d entries",[L.t(figure(path)[1]),index+1,L.money_cents(sum/100.0),rows.size()])]
	if rows.size()>20:
		var earlier: int=0
		for row in rows.slice(0,rows.size()-20): earlier+=int(row.cents)
		lines.append(L.f("  %d earlier entries, %s in all (export to list them)",[rows.size()-20,L.money_cents(earlier/100.0)]))
	for row in rows.slice(-20):
		lines.append(L.f("  minute %d · %s %s · %s · %s",[int(row.minute),L.dynamic(str(row.kind)),str(row.ref),L.money_cents(int(row.cents)/100.0),source(row)]))
	# An entry of an order the outbound desk ships leads back to its loads, lots and trucks (#21).
	var desk_orders: Array=[]
	for row in rows.slice(-20):
		var parts: PackedStringArray=str(row.ref).split(":")
		var job: Dictionary=model().s.jobs[int(parts[1])] if parts.size()==3 and parts[0]=="order" and parts[1].is_valid_int() and int(parts[1])<model().s.jobs.size() else {}
		if job.get("shipments",[]).any(func(bill): return bill.id==parts[2]) and job.has("outbound_order") and job.outbound_order not in desk_orders: desk_orders.append(job.outbound_order)
	for order_id in desk_orders: link(L.f("Timeline for %s",order_id),func(): main.freight_surface.show_order(order_id))
	link(L.t("Export these entries (CSV)"),func(): export_trace(index,path))
	link(L.t("Choose another figure"),func(): show_figures(index))
	back_links()
	finish(lines)

func trace_csv(index: int, path: String) -> String:
	var out: Array=trace(model().s,index,path).map(func(row): return ["week-%d" % (index+1),path,int(row.minute),Observations.safe(str(row.kind)),
		Observations.safe(str(row.ref)),Observations.money(int(row.cents)),Observations.safe(source(row))])
	return Observations.csv_text(out,["period","figure","minute","kind","ref","amount_usd","source"])

func export_trace(index: int, path: String) -> void:
	DocumentExchange.save_text(main,"%s_week_%d.csv" % [path.replace(".","_"),index+1],trace_csv(index,path),func(outcome: Dictionary):
		main.set_status(L.dynamic(outcome.get("error","Entries exported."))),true)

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

## G-136: the answers to the constraint side by side, one row each. The full terms stand below the page's own text.
func options_table(rows: Array, budget: int) -> void:
	var panels=main.session_panels
	var table=GridContainer.new()
	table.name="CapitalOptions"
	table.columns=6
	panels.briefing.add_child(table)
	for title in ["Option","Cost now","Cost each shift","Minutes added each shift","Machines after","Failure risk"]: panels.cell(table,L.t(title),"245540","ffffff")
	for row in rows:
		var over: bool=int(row.cash_now)>budget
		var fill: String="ffe0a6" if over else "f3f7ee"
		panels.cell(table,L.dynamic(row.label),fill,"253c45")
		panels.cell(table,L.money(int(row.cash_now))+(" · "+L.t("over budget") if over else ""),fill,"253c45",true)
		panels.cell(table,L.money(int(row.per_shift)),fill,"253c45",true)
		panels.cell(table,"+%d" % int(row.capacity_minutes),fill,"253c45",true)
		panels.cell(table,str(int(row.machines_after)),fill,"253c45",true)
		panels.cell(table,L.t(row.failure_risk),fill,"253c45")
	panels.briefing.show()

## CAPITAL PLAN. finance_surface.gd:show_capital
func show_capital() -> void:
	begin("CAPITAL PLAN","capital")
	var budget: int=maxi(0,int(model().s.cash))
	var limit: Dictionary=main.inventory_surface.limit()
	var lines: Array=[L.f("Budget: %s cash · constraint %s",[L.money(budget),L.t(limit.get("stage",""))])]
	var plan: Dictionary=Capital.schedule(model())
	var rows: Array=Capital.options(model(),int(limit.get("kind",-1)))
	options_table(rows,budget)
	lines.append(L.t("Planning a project buys nothing. Get the machine in Build, book an installer here, then launch the project."))
	lines.append_array(schedule_lines(plan))
	var chosen: Array=PAIRS[pair%PAIRS.size()]
	var compared: Dictionary=Capital.compare(model(),chosen[0],chosen[1],budget,int(limit.get("kind",-1)))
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
			var project: Dictionary=Capital.plan_project(model(),id,owner,-1,int(limit.get("kind",-1)))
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
		if project.has("approved"): project_figures(project,lines)
		if project.has("review"): lines.append(L.f("  Review: %.2f worked minutes per minute before launch, %.2f after",[float(project.review.before),float(project.review.after)]))
		if project.get("review",{}).has("proven"): lines.append(L.f("  Benefit %s: %s",[L.t("proven") if project.review.proven else L.t("not proven"),L.dynamic(str(project.review.reason))]))
		var id: String=project.id
		if project.has("install"):
			var job: Dictionary=project.install
			var waiting: String=Capital.wait_reason(model(),project)
			lines.append(L.f("  Installer %s from minute %d · %s",[recorded_name(int(job.worker)),int(job.start),
				L.dynamic(waiting) if not waiting.is_empty() else L.t("installed") if not Capital.install_open(project) else L.t("installing")]))
		elif project.state=="planned":
			for index in model().s.workers.size():
				var worker: Dictionary=model().s.workers[index]
				if worker.has("departed") or int(project.kind) not in worker.skills: continue
				var person: int=index
				for delay in [0,30]:
					var start: int=int(model().s.minute)+delay
					link(L.f("%s: %s installs from minute %d",[id,str(worker.name),start]),func(): act(Capital.book_installer(model(),id,person,start),show_capital))
		if project.state=="planned" and not model().shift_ended() and Capital.readiness(model(),project).any(func(check): return check.check=="equipment" and not check.ready):
			link(L.f("Get the machine for %s in Build first",id),func():
				main.report_panel.hide()
				main.open_build_catalogue())
		if project.state=="planned": link(L.f("Launch %s",id),func(): act(Capital.launch(model(),id),show_capital))
		elif project.state=="proving" and project.has("approved"):
			for row in [["continue","Continue %s"],["reapprove","Re-approve %s"],["stop","Stop %s"]]:
				var choice: String=row[0]
				link(L.f(row[1],id),func(): act(Capital.decide(model(),id,choice),show_capital))
			if project.get("variation",{}).get("state","")=="open":
				var why: LineEdit=ProjectPanel.add_input(main.report_links,"variation_"+id,L.f("%s: reason for your answer to the variation",id))
				why.max_length=120
				for row in Capital.variation_options(model(),project):
					var choice: String=row.choice
					link(L.f("%s %s: cost %s · finish minute %d",[L.t(choice.capitalize()),id,L.money(int(row.cost)),int(row.finish)]),func(): act(Capital.answer_variation(model(),id,choice,owner,why.text),show_capital))
		elif project.state=="proven": link(L.f("Review %s",id),func():
			var review: Dictionary=Capital.review(model(),id)
			act(review.error if review.has("error") else review.text,show_capital))
	lines.append("")
	lines.append(L.t("EACH OPTION IN FULL"))
	for row in rows: lines.append(option_line(row,budget))
	back_links()
	finish(lines)
	main.session_panels.add_chart(schedule_chart(plan),L.t("No project is open, so there is no plan to draw. Plan a commissioning project below: its steps then stand here on a clock, with the ones that have no spare time marked."),schedule_next(plan))

const STEPS={"wait":"%s · wait","install":"%s · installation","trial":"%s · trial"}
func step_name(plan: Dictionary, id: String) -> String:
	return L.f(STEPS[plan.tasks[id].step],plan.tasks[id].project)

## The lesson's own network chart (PJ1): filled bars have no spare time.
func schedule_chart(plan: Dictionary):
	if plan.is_empty(): return null
	var rows: Array=plan.tasks.keys().map(func(id): return {"id":id,"label":step_name(plan,id)})
	var chart=PageChart.network(L.t("Your open projects on the clock"),Module.network_bars(plan.net,rows,{},"en"),true)
	chart.data.across="Minutes from now"
	return chart

func schedule_lines(plan: Dictionary) -> Array:
	if plan.is_empty(): return []
	var net: Dictionary=plan.net
	var lines: Array=[L.t("WHAT THE CHART SAYS"),"  "+L.f("Everything is proven in %d minutes at the earliest. Steps without spare time: %s. A minute lost on one of them moves the finish.",[int(net.finish),", ".join(net.critical.map(func(id): return step_name(plan,id)))])]
	var spare: Array=plan.tasks.keys().filter(func(id): return id not in net.critical).map(func(id): return L.f("%s, %d min",[step_name(plan,id),int(net.tasks[id].float)]))
	if not spare.is_empty(): lines.append("  "+L.f("Steps that can wait without moving the finish: %s. Steps of one project share that time.","; ".join(spare)))
	lines.append("")
	return lines

## What to do next, for each step that holds up the finish and can start now.
func schedule_next(plan: Dictionary) -> String:
	if plan.is_empty(): return ""
	var now: Array=plan.net.critical.filter(func(id): return plan.net.tasks[id].early<=0.0)
	return "\n".join(now.map(func(id): return L.f("Do next for %s",step_name(plan,id))+": "+next_step(plan.tasks[id])))

func next_step(task: Dictionary) -> String:
	var project: Dictionary=Capital.find(model(),task.project)
	match task.step:
		"wait": return L.f("the installer starts at minute %d. Have the machine on the floor by then.",int(project.install.start))
		"install":
			if project.has("install"):
				var waiting: String=Capital.wait_reason(model(),project)
				return L.t("the installation is running. Let the installer finish it.") if waiting.is_empty() else L.dynamic(waiting)
			if Quote.crew(model()).any(func(worker): return int(project.kind) in worker.skills): return L.t("book an installer below. Every minute without one moves the finish.")
			return L.t("nobody on the crew can install it. Train or hire somebody for this stage first.")
	if project.state=="planned":
		var open: Array=Capital.readiness(model(),project).filter(func(check): return not check.ready)
		return L.t("everything is ready. Launch it below.") if open.is_empty() else L.f("it cannot be launched yet. %s.",L.dynamic(open[0].evidence))
	if project.get("variation",{}).get("state","")=="open": return L.t("answer the variation below. The trial stands still until you do.")
	return L.f("keep work at %s. Only minutes the machines work count for the trial.",L.t(model().TYPES[int(project.kind)]))

# ---------------------------------------------------------------- investment portfolio (#1293)

func show_portfolio() -> void:
	begin("INVESTMENT PORTFOLIO","portfolio")
	var rows: Array=Capital.proposals(model())
	portfolio=portfolio.filter(func(key): return rows.any(func(row): return row.key==key))
	var set_now: Dictionary=Capital.portfolio(model(),portfolio)
	var lines: Array=[L.f("Cash available after this shift's commitments: %s. One budget, one installer.",[L.money(set_now.available)])]
	lines.append(L.f("Selected: %s now, %s a shift, +%dm that open orders can use · %s",[L.money(set_now.cost),L.money(set_now.per_shift),set_now.useful,L.t("within budget") if set_now.affordable else L.t("over budget")]))
	for i in set_now.rows.size():
		var row: Dictionary=set_now.rows[i]
		lines.append(L.f("%d. %s · %s now · installer minutes %d-%d",[i+1,L.dynamic(row.label),L.money(int(row.cash_now)),row.start,row.finish]))
	for conflict in set_now.conflicts: lines.append("! "+L.f(conflict[0],conflict[1].map(func(v): return L.dynamic(v) if v is String else v)))
	for row in rows:
		var key: String=row.key
		var chosen: bool=key in portfolio
		link(L.f("Remove: %s" if chosen else "Add: %s",[L.dynamic(row.label)]),func():
			if chosen: portfolio.erase(key)
			else: portfolio.append(key)
			show_portfolio())
	if not portfolio.is_empty():
		var owner: String=owner_name()
		link(L.t("Approve the selected set"),func():
			var said: String=Capital.approve_portfolio(model(),portfolio,owner)
			if said.begins_with("Portfolio approved"): portfolio.clear()
			act(said,show_portfolio))
	back_links()
	finish(lines)

# ---------------------------------------------------------------- small bets (#1588)

func show_bets() -> void:
	begin("SMALL BETS","bets")
	var now: Dictionary=SmallBets.verdict(model())
	var lines: Array=[L.t("Most of these ideas will bring nothing and one may bring very much, and nobody can tell which. Pay a little to learn, and judge the whole set.")]
	lines.append(L.f("One whole idea brings nothing (%d%%), %s to %s (%d%%) or %s to %s (%d%%). All figures are invented.",[SmallBets.CHANCE[0],
		L.money(SmallBets.RETURNS[1][0]),L.money(SmallBets.RETURNS[1][1]),SmallBets.CHANCE[1],L.money(SmallBets.RETURNS[2][0]),L.money(SmallBets.RETURNS[2][1]),SmallBets.CHANCE[2]]))
	if now.date==0: lines.append(L.f("There are %d dates, one with each shift. The first is the shift in which you fund the first idea. An idea needs three paid dates; what is not finished by the last one closes.",[SmallBets.DATES]))
	elif SmallBets.over(model()): lines.append(L.t("The last date has passed."))
	else: lines.append(L.f("Date %d of %d. The next one comes with the next shift.",[now.date,SmallBets.DATES]))
	for row in SmallBets.IDEAS:
		var id: String=row.id
		var bet: Dictionary=SmallBets.view(model(),id)
		lines.append("")
		lines.append("%s · %s" % [L.t(row.name),L.t(bet.state)])
		if bet.has("returned"): lines.append("  "+L.f("Spent %s, brought in %s.",[L.money(bet.spent),L.money(bet.returned)]))
		elif bet.state=="closed": lines.append("  "+L.f("Spent %s. It brings nothing.",[L.money(bet.spent)]) if bet.paid>0 else "  "+L.t("Never funded."))
		else:
			lines.append("  "+L.f("Spent so far %s · still needed %s, in stages of %s",[L.money(bet.spent),L.money(bet.needed),", ".join(row.costs.map(func(c): return L.money(int(c))))]))
			for i in bet.signs.size(): lines.append("  "+L.f("Stage %d taught: %s",[i+1,L.t("it looks good") if bet.signs[i] else L.t("it looks weak")]))
			lines.append("  "+L.f("Chances now: nothing %d%%, some %d%%, very much %d%%",bet.chances.map(func(c): return roundi(c))))
			if bet.asked: lines.append("  "+L.t("Decided at this date."))
			elif bet.next==0: lines.append("  "+L.t("All of it is paid. The result comes in with the next shift."))
			else:
				link(L.f("Fund stage %d of “%s”: %s",[bet.paid+1,L.t(row.name),L.money(bet.next)]),func(): act(SmallBets.fund(model(),id),show_bets))
				if bet.paid>0: link(L.f("Close “%s”",[L.t(row.name)]),func(): act(SmallBets.close(model(),id),show_bets))
	if now.funded>0:
		lines.append("")
		lines.append(L.t("THE WHOLE SET"))
		lines.append("  "+L.f("Ideas funded: %d, still open: %d. Spent %s, still needed %s, brought in %s: %s.",[now.funded,now.open,L.money(now.spent),L.money(now.needed),L.money(now.returned),L.signed_money(now.net)]))
		if now.saved>0: lines.append("  "+L.f("Closing in time kept %s free.",[L.money(now.saved)]))
		if now.final: lines.append("  "+bets_verdict(now))
	if now.date>0 and not SmallBets.over(model()): lines.append(L.t("An idea without a decision waits. Waiting costs nothing but a date."))
	back_links()
	finish(lines)

func bets_verdict(now: Dictionary) -> String:
	if now.returned==0: return L.f("Every idea failed. With these chances that happens, so ask what the lessons cost: %s.",[L.money(now.spent)])
	if now.net>0: return L.f("%d of %d ideas paid for all the others. Without the losers nobody would have found them.",[now.paid_off,now.funded])
	return L.f("The set did not pay for itself, although %d of %d ideas earned more than they cost. Look at how much went into the losers after the first weak sign.",[now.paid_off,now.funded])

## Actual against the baseline frozen at launch. Installation is reported apart from the benefit.
func project_figures(project: Dictionary, lines: Array) -> void:
	var done: bool=project.has("proven_at")
	lines.append(L.f("  Approved at launch: cost %s · finish minute %d · +%dm a shift",[L.money(int(project.approved.cost)),int(project.approved.finish),int(project.approved.gain)]))
	if project.forecast!=project.approved: lines.append(L.f("  Authorised now: cost %s · finish minute %d",[L.money(int(project.forecast.cost)),int(project.forecast.finish)]))
	var finish: String=L.f("finished minute %d",int(project.proven_at)) if done else L.f("not finished at minute %d",int(model().s.minute))
	lines.append(L.f("  Actual: spent %s · %s · %+dm a shift on the stage",[L.money(int(project.spent)),finish,Capital.actual_gain(model(),project)]))
	lines.append(L.f("  Installation: %s · benefit: %s",[L.t("complete") if done else L.t("not complete"),L.t("not reviewed") if project.state!="reviewed" else L.t("proven") if project.get("review",{}).get("proven",false) else L.t("not proven")]))
	if project.has("variation"):
		var variation: Dictionary=project.variation
		lines.append(L.f("  Variation at minute %d: %s",[int(variation.minute),L.t(Capital.VARIATION_CAUSE)]))
		if variation.state=="open": lines.append(L.t("  The trial waits for your answer."))
		else: lines.append(L.f("  %s approved by %s: %s · cost %s · finish minute %d",[L.t(variation.state.capitalize()),variation.approver,variation.reason,L.money(int(variation.cost)),int(variation.finish)]))
	for row in project.get("decisions",[]): lines.append(L.f("  Decision at minute %d: %s",[int(row.minute),L.t(row.choice)]))

# ---------------------------------------------------------------- two strategies, one shift ledger (AUD-09)

## TWO STRATEGIES. finance_surface.gd:show_strategies
func show_strategies() -> void:
	begin("TWO STRATEGIES","strategies")
	var chosen: Array=Strategies.PAIRS[strategy_pair%Strategies.PAIRS.size()]
	var result: Dictionary=Strategies.run(model(),chosen[0],chosen[1])
	var lines: Array=[L.t("Both start from this minute with the same orders, people, stock and random draws, and run to the end of this shift. The live floor does not change.")]
	if result.has("error"): lines.append(L.dynamic(result.error))
	else:
		for row in result.rows:
			lines.append("")
			lines.append(L.t(Strategies.NAMES[row.id]))
			lines.append(L.f("  Delivered %d · promises missed %d of %d due",[row.delivered,row.missed,row.due]))
			for account in row.moved:
				if account!="cash": lines.append(statement_row(L.t(ACCOUNT_LABELS.get(account,account)),absi(int(row.moved[account]))))
			lines.append(statement_row(L.t("Cash change"),row.cash_cents))
			lines.append("  "+(L.t("The ledger and the floor cash agree.") if row.agrees else L.t("The ledger and the floor cash disagree. Check the journal.")))
		var gap: int=int(result.rows[1].cash_cents)-int(result.rows[0].cash_cents)
		lines.append("")
		lines.append(L.f("Second against first: cash %s · %+d delivered · %+d missed promises",[L.signed_money(roundi(gap/100.0)),
			int(result.rows[1].delivered)-int(result.rows[0].delivered),int(result.rows[1].missed)-int(result.rows[0].missed)]))
	var next: Array=Strategies.PAIRS[(strategy_pair+1)%Strategies.PAIRS.size()]
	link(L.f("Compare %s and %s",[L.t(Strategies.NAMES[next[0]]),L.t(Strategies.NAMES[next[1]])]),func():
		strategy_pair+=1
		show_strategies())
	back_links()
	finish(lines)

## DEPARTMENT MEASURE (#1292): the paired preview comes first; adoption is offered only beside it.
func show_measures() -> void:
	begin("DEPARTMENT MEASURE","measures")
	var current: String=str(model().s.get(Strategies.MEASURE_KEY,""))
	var lines: Array=[L.f("Production planning is measured on: %s · release limit %d",[L.t(Strategies.MEASURES[current].label) if current!="" else L.t("nothing chosen"),int(model().s.cap)])]
	var result: Dictionary=Strategies.preview(model())
	if result.has("error"): lines.append(L.dynamic(result.error))
	else:
		lines.append(L.f("Preview of the next %d minute(s) with the same orders, people and machines. The live floor does not change.",[int(result.minutes)]))
		for row in result.rows:
			lines.append(L.f("%s (release limit %d): %d released · average work in progress %.1f · %d of %d due orders on time",[L.t(Strategies.MEASURES[row.id].label),Strategies.MEASURES[row.id].cap,row.released,row.wip,row.on_time,row.due]))
		for claim in Strategies.claims(result.rows): lines.append(L.f(claim[0],claim[1]))
		for id in Strategies.MEASURES:
			var chosen: String=id
			link(L.f("Adopt: %s",[L.t(Strategies.MEASURES[id].label)]),func(): act(Strategies.adopt(model(),chosen),show_measures))
	back_links()
	finish(lines)

const ACCOUNT_LABELS={"revenue":"Revenue","receivables":"Receivables","raw_inventory":"Raw materials","wip":"Work in progress","finished_goods":"Finished goods",
	"equipment":"Equipment bought","payables":"Payables","loans":"Loans","equity":"Owner contributions","cost_of_sales":"Cost of sales","materials":"Materials",
	"wages":"Wages","upkeep":"Upkeep","carrying":"Carrying cost","site_items":"Site items","interest":"Interest"}

# ---------------------------------------------------------------- daily management (MF-030, MF-031)

## DAILY MANAGEMENT. finance_surface.gd:show_daily
func show_daily() -> void:
	begin("DAILY MANAGEMENT","daily")
	var schedule: Dictionary=Daily.plan(model())
	var lines: Array=meeting_lines()
	lines.append("")
	lines.append(L.f("INTEGRATED PLAN · minute %d",int(schedule.minute)))
	for row in schedule.demand:
		lines.append(L.f("  Order %02d %s · due minute %d · projected minute %d%s",[int(row.id)+1,L.job(row.name),int(row.due),int(row.finish)," · "+L.t("LATE") if row.late else ""]))
	for row in schedule.capacity:
		lines.append(L.f("  %s: %d machine(s), %dm left · present %s%s",[L.t(row.stage),int(row.machines),int(row.minutes),", ".join(row.qualified) if not row.qualified.is_empty() else L.t("nobody"),
			(" · "+L.f("absent %s",", ".join(row.absent))) if not row.absent.is_empty() else ""]))
	if schedule.at_risk.is_empty(): lines.append(L.t("Every open order is projected on time."))
	else:
		var target: Dictionary=schedule.at_risk
		lines.append(L.f("AT RISK: Order %02d %s projected at minute %d, due minute %d",[int(target.id)+1,L.job(target.name),int(target.finish),int(target.due)]))
		for option in schedule.options:
			lines.append(L.f("  %s · cost %s · coverage %s · %s · makes late %s · helps %s · %s",[L.t(option.kind),L.money(int(option.cost)),", ".join(option.coverage.map(func(name): return L.t(name))) if not option.coverage.is_empty() else L.t("nobody"),
				L.t("order on time") if option.target_on_time else L.t("order still late"),orders(option.made_late),orders(option.helped),L.dynamic(option.note)]))
	# G-103: every order that will be late can be asked about here, before its date.
	for row in schedule.demand:
		var id: int=int(row.id)
		var later: Dictionary=model().later_date(id)
		if not later.has("error"): link(L.f("Order %02d: ask %s for %s instead · %s less",[id+1,later.customer,model().clock_at(int(later.due)),L.money(int(later.discount))]),func(): act(model().ask_later_date(id),show_daily))
		date_talks().offer_link(id,later,show_daily)
	var actions: Array=model().s.business.get("daily_actions",[])
	if model().shift_ended(): lines.insert(0,L.t("Hold the daily meeting while a shift runs, so that the work can be done."))
	else: link(L.t("Hold the daily meeting"),func():
		var meeting: Dictionary=Daily.hold_meeting(model())
		act(L.f("Daily meeting held: %d GM decision(s), %d delegated.",[meeting.gm_decisions.size(),meeting.delegated.size()]),show_daily))
	# G-084: every limit has its own button, so none changes its meaning under the pointer.
	for amount in LIMITS:
		var cap: int=amount
		if cap!=Daily.limit(model()): link(L.f("Set delegation limit to %s",L.money(cap)),func(): act(Daily.set_limit(model(),cap),show_daily))
	if not actions.is_empty(): link(L.t("Review owned actions"),show_actions)
	link(L.t("Shift huddle"),func(): main.shift_rituals.show_huddle())
	link(L.t("Shift handover"),func(): main.shift_rituals.show_handover())
	back_links()
	finish(lines)

## G-084: what needs the player first, then what the owners do on their own, each with the time on the clock.
func meeting_lines() -> Array:
	var held: Dictionary=Daily.meeting(model())
	var lines: Array=[L.f("DAILY MEETING · delegation limit %s",L.money(int(held.limit)))]
	for item in held.gm_decisions+held.delegated:
		lines.append(L.f("  %s · %s · owner %s · by %s · %s · %s",[L.t("GM DECISION") if item.requires_gm else L.t("delegated"),L.dynamic(item.condition),item.owner,model().clock_at(int(item.due)),L.dynamic(item.action),L.money(int(item.cost))]))
	if held.items.is_empty(): lines.append(L.t("  Nothing on the floor needs intervention."))
	else: lines.append(L.t("After the meeting the owners order parts and material, repair and service on their own, up to the limit. The rest stays with you."))
	var actions: Array=model().s.business.get("daily_actions",[])
	if not actions.is_empty():
		lines.append("")
		lines.append(L.t("OWNED ACTIONS"))
		for action in actions.slice(-12): # the latest dozen; the review page has every open one
			lines.append(L.f("  Shift %d · %s · %s · %s",[int(action.shift),action.owner,L.dynamic(action.action),L.f("done at %s",model().clock_at(int(action.done_at))) if action.has("done_at") else L.t(action.state)]))
	return lines

func orders(ids: Array) -> String:
	return ", ".join(ids.map(func(id): return "%02d" % (int(id)+1))) if not ids.is_empty() else L.t("none")

## OWNED ACTIONS review: each action traced to its job or floor condition. finance_surface.gd:show_actions
func show_actions() -> void:
	begin("ACTION REVIEW","actions")
	var lines: Array=[L.f("ACTION REVIEW · shift %d · minute %d",[int(model().s.business.shift),int(model().s.minute)])]
	for row in Daily.review_actions(model()):
		lines.append(L.f("%s · owner %s (%s) · traced to %s · by %s · %s",[L.dynamic(row.action),row.owner,row.assignee,L.dynamic(row.trace),model().clock_at(int(row.due)),L.t(row.state)]))
		if row.can_carry:
			var id: String=row.id
			link(L.f("%s does it now: %s",[row.owner,L.dynamic(row.action)]),func(): act(Daily.carry_out(model(),id),show_actions))
	link(L.t("Daily management"),show_daily)
	back_links()
	finish(lines)

# ---------------------------------------------------------------- balanced review (MF-033)

func card_line(card: Dictionary) -> String:
	return L.f("safety %d open · first pass %d%% · attainment %d%% (%d missed) · throughput %d · cost per delivery %s · utilisation %d%% · WIP %d · queue %dm · losses: %d broken, %d servicing, %d idle",[
		int(card.safety.open_incidents),roundi(100*float(card.quality.first_pass_yield)),roundi(100*float(card.delivery.schedule_attainment)),int(card.delivery.missed),
		int(card.delivery.throughput),L.money(roundi(float(card.cost.per_delivery))),roundi(100*float(card.utilisation)),int(card.wip),int(card.queue_minutes),
		int(card.losses.breakdown),int(card.losses.service),int(card.losses.idle)])

## Strategy deployment record (hoshin.gd), shown under the balanced review only when s.hoshin exists.
func hoshin_block(lines: Array) -> void:
	if not model().s.has(Hoshin.KEY): return
	var book: Dictionary=model().s[Hoshin.KEY]
	lines.append("")
	for line in Hoshin.page_lines(model().s): lines.append(L.dynamic(line))
	var minute: int=int(model().s.minute)
	for measure in Hoshin.MEASURES:
		var name: String=measure
		var now: Dictionary=Hoshin.read_now(model(),name)
		var target: int=int(now.value)+(1 if Hoshin.MEASURES[name]=="higher" else -1)
		if not now.data: target=90
		if Hoshin.MEASURES[name]=="lower" and int(now.value)<=0: continue
		link(L.f("New objective: improve %s to %d by the next shift (draft, no owner yet)",[L.dynamic(name.replace("_"," ")),target]),func(): act(Hoshin.add(model(),"Improve "+name.replace("_"," "),"",name,target,minute+model().SHIFT_LENGTH),show_review))
	for objective in book.objectives:
		if objective.status!="active": continue
		var id: String=objective.id
		for worker in Quote.crew(model()):
			var owner: String=str(worker.name)
			if owner!=objective.owner: link(L.f("%s: owner %s",[id,owner]),func(): act(Hoshin.assign(model(),id,owner,objective.measure if not objective.measure.is_empty() else "throughput"),show_review))
		for level in Hoshin.LEVELS:
			var with: String=level
			link(L.f("%s: catch-ball with %s (agree the target)",[id,L.dynamic(with)]),func(): act(Hoshin.catchball(model(),id,with,int(objective.target),"Target discussed and agreed with "+with),show_review))
		var action: LineEdit=ProjectPanel.add_input(main.report_links,"action_"+id,L.f("%s: action the owner will take",id))
		action.max_length=120
		link(L.f("%s: record the action",id),func(): act(Hoshin.set_action(model(),id,action.text),show_review))
		link(L.f("%s: review against the scorecard",id),func(): act(Hoshin.review(model(),id),show_review))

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
	turnaround_review_lines(lines)
	hoshin_block(lines)
	back_links()
	finish(lines)

# ---------------------------------------------------------------- executive pages (#122, #126, #128; post-v1)

## INVESTMENT APPRAISAL: NPV, IRR and payback for each capital option from a stated receipt forecast and discount rate.
func show_appraisal() -> void:
	begin("INVESTMENT APPRAISAL","appraisal")
	var lines: Array=[L.t("Fixed assumptions: 10% yearly discount rate, three equal year-end receipts of 40% of the outlay. No tax or salvage.")]
	for row in Capital.options(model(),int(main.inventory_surface.limit().get("kind",-1))):
		var id: String=row.id
		var outlay: int=int(row.cash_now)
		if outlay<=0: continue
		var receipts: Array=[outlay*4/10,outlay*4/10,outlay*4/10]
		var r: Dictionary=Appraisal.appraise(Appraisal.flows_for(model(),id,receipts),1000)
		var irr_text: String=L.f("%.1f%%",float(r.irr.rate)*100.0) if r.irr.status=="ok" else L.t("no IRR")
		lines.append(L.f("%s · outlay %s · NPV %s (at 8%% %s, at 12%% %s) · IRR %s · payback %s",[L.dynamic(row.label),L.money(outlay),L.money(roundi(r.npv)),
			L.money(roundi(r.sensitivity.npv_low)),L.money(roundi(r.sensitivity.npv_high)),irr_text,L.f("year %d",int(r.payback.year)) if int(r.payback.year)>0 else L.t("not within the forecast")]))
		link(L.f("Approve %s on these assumptions",L.t(id)),func(): act(Appraisal.decide(model(),id,receipts,1000,true),show_appraisal))
	var decisions: Array=model().s.get(Appraisal.KEY,{}).get("decisions",[])
	for i in decisions.size():
		var d: Dictionary=decisions[i]
		lines.append(L.f("Recorded: %s %s at minute %d, discount %.1f%%, NPV %s",[L.t(d.option),L.t("approved") if d.approved else L.t("declined"),int(d.minute),int(d.rate_bp)/100.0,L.money(int(d.npv_cents)/100)]))
		var real: Dictionary=Appraisal.realised(model(),i)
		if real.status=="absent": lines.append(L.t("  Realised return: none yet, no time has passed since approval."))
		elif real.status=="ok":
			lines.append(L.f("  Realised from the ledger, minutes %d-%d (this project's own epoch): cash %s · forecast receipts %s (yearly teaching periods, not simulation minutes)",[int(real.from),int(real.to),L.signed_money(int(real.cash_cents)/100),L.money(int(real.forecast_receipts))]))
			if real.baseline=="ok": lines.append(L.f("  Against the equal-length window before approval (%s): incremental cash %s. A before/after pairing, not a controlled run.",[L.signed_money(int(real.baseline_cents)/100),L.signed_money(int(real.incremental_cents)/100)]))
			else: lines.append(L.t("  No baseline: too little history before approval."))
			if real.shared: lines.append(L.f("  Cash since a later approval (%s) holds several projects' effects and is not attributed to any one.",[L.signed_money(int(real.later_shared_cents)/100)]))
			link(L.f("Review realised return of %s",L.t(d.option)),func(): act(Appraisal.review(model(),i),show_appraisal))
		for r in d.get("reviews",[]): lines.append(L.f("  Review at minute %d: ledger cash %s%s",[int(r.minute),L.signed_money(int(r.cash_cents)/100),L.f(", incremental %s",[L.signed_money(int(r.incremental_cents)/100)]) if r.has("incremental_cents") else ""]))
	back_links()
	finish(lines)

## The three operating risks of #126, each [link text, register entry]; probabilities and dollars are fictional.
const RISK_PRESETS=[
	["Record supplier delay risk",{"title":"Supplier delay","cause":"Single supplier","event":"a delivery arrives late","consequence":"stages wait for material",
		"controls":["Second supplier"],"likelihood":4,"impact":4,"residual_likelihood":2,"residual_impact":4,"link":{"kind":"supplier","ref":"Standard"},
		"probability_pct":20,"impact_dollars":1500,"residual_probability_pct":10,"residual_impact_dollars":1500,"mitigation_cost":40}],
	["Record key-person risk",{"title":"Key person away","cause":"One person holds a skill","event":"that person is absent","consequence":"their station stops",
		"controls":["Cross-train a second person"],"likelihood":3,"impact":4,"residual_likelihood":3,"residual_impact":2,"link":{"kind":"none","ref":""},
		"probability_pct":15,"impact_dollars":2000,"residual_probability_pct":15,"residual_impact_dollars":500,"mitigation_cost":60}],
	["Record power outage risk",{"title":"Power outage","cause":"One grid feed","event":"the power fails","consequence":"powered stations stop",
		"controls":["Standby generator"],"likelihood":2,"impact":5,"residual_likelihood":2,"residual_impact":2,"link":{"kind":"none","ref":""},
		"probability_pct":10,"impact_dollars":3000,"residual_probability_pct":10,"residual_impact_dollars":400,"mitigation_cost":90}]]

## RISK REGISTER: ordinal ratings with the linked supplier, hazard or maintenance evidence read from the live state.
func show_risks() -> void:
	begin("RISK REGISTER","risks")
	var lines: Array=[L.t("Ratings are ordinal (low, medium, high). Quantified risks add a probability a period (one period is one shift) and a dollar impact; events come from keyed seeded draws and post to the ledger.")]
	var entries: Array=model().s.get(Risks.KEY,{}).get("entries",[])
	for e in entries:
		lines.append(L.f("R-%02d %s · owner %s · inherent %s, residual %s · %s",[int(e.id),L.dynamic(e.title),L.dynamic(e.owner),Risks.rating(int(e.likelihood),int(e.impact)),
			Risks.rating(int(e.residual_likelihood),int(e.residual_impact)),L.dynamic(Risks.evidence(model(),e))]))
		lines.append(L.f("  If %s then %s. Controls: %s",[L.dynamic(e.event),L.dynamic(e.consequence),L.dynamic(", ".join(e.controls))]))
		if not Risks.is_quantified(e): continue
		var el: Dictionary=Risks.expected_loss(int(e.probability_pct),int(e.impact_dollars),int(e.mitigation_cost),int(e.residual_impact_dollars))
		lines.append(L.f("  %d%% a period x %s = %s expected a period; with the control %d%% x %s + %s cost = %s. An average, not a promise.",[int(e.probability_pct),L.money(int(e.impact_dollars)),
			L.money(roundi(el.expected)),int(e.residual_probability_pct),L.money(int(e.residual_impact_dollars)),L.money(int(e.mitigation_cost)),
			L.money(roundi(float(e.residual_probability_pct)*float(e.residual_impact_dollars)/100.0+float(e.mitigation_cost)))]))
		var o: Dictionary=Risks.outcome(model(),e)
		if int(o.periods)>0: lines.append(L.f("  After %d period(s): %d event(s); forecast cost %s, realised from the ledger %s, same draws with no control %s.",[int(o.periods),int(o.events),L.money(int(o.forecast_cents)/100),L.money(int(o.realised_cents)/100),L.money(int(o.unmitigated_cents)/100)]))
		else: lines.append(L.t("  No period has closed yet: nothing realised."))
		if int(e.active_from)<0 and not e.controls.is_empty(): link(L.f("Put the control on R-%02d in force",[int(e.id)]),func(): act(Risks.activate_control(model(),int(e.id)),show_risks))
	var owner: String=owner_name()
	var trial: Dictionary=Risks.paired_trial(Risks.external_seed(model()),"desk",10,2000,60,500,40)
	lines.append(L.t("PAIRED TRIAL: a fictional risk, 10% a period, $2,000 impact; a $60 a period mitigation cuts it to $500. Same seeded draws both ways."))
	lines.append(L.f("40 periods: %d event(s) occurred; without mitigation %s lost, with it %s (mitigation cost included), difference %s. Expected %s vs %s per period: an average, not a promise.",[
		trial.events.size(),L.money(int(trial.unmitigated_loss)),L.money(int(trial.mitigated_loss)),L.signed_money(int(trial.saved)),L.money(roundi(trial.expected.expected)),L.money(roundi(trial.expected.combined))]))
	for preset in RISK_PRESETS:
		if entries.any(func(e): return e.title==preset[1].title): continue
		var entry: Dictionary=preset[1].duplicate(true)
		entry.owner=owner
		link(L.t(preset[0]),func(): act(Risks.add(model(),entry),show_risks))
	back_links()
	finish(lines)

## BOARD PACK: this quarter's ledger sums against the frozen targets, with any executive conflict the numbers show.
func show_board(drill: bool=false) -> void:
	begin("BOARD PACK","board")
	var quarter: int=int(model().s.minute)/BoardPack.QUARTER_MINUTES
	var p: Dictionary=BoardPack.pack(model(),quarter)
	var lines: Array=[L.f("Quarter %d (minutes %d-%d%s) from the ledger: revenue %s, expenses %s, result %s, cash change %s",[quarter+1,int(p.from),int(p.to),"" if p.complete else L.t(", in progress"),
		L.money(int(p.revenue_cents)/100),L.money(int(p.expense_cents)/100),L.money(int(p.result_cents)/100),L.money(int(p.cash_change_cents)/100)])]
	if p.has("company"): lines.push_front(str(p.company))
	lines.append(L.t("On-time share (orders delivered this quarter): ")+(L.f("%.0f%% of %d",[float(p.on_time_percent),int(p.delivered)]) if float(p.on_time_percent)>=0.0 else L.t("no completed orders")))
	if p.target.is_empty():
		link(L.t("Commit targets: revenue $2,000, 90% on time"),func(): act(BoardPack.commit(model(),quarter,2000,90),show_board))
	else:
		lines.append(L.f("Frozen targets: revenue %s, on time %d%% · revenue gap %s",[L.money(int(p.target.revenue)),int(p.target.on_time_percent),L.money(int(p.revenue_gap_cents)/100)]))
		if p.has("on_time_gap_points"): lines.append(L.f("On-time gap: %.1f points",float(p.on_time_gap_points)))
		board_questions(lines,quarter,p)
	for a in p.board_follow_up:
		lines.append(L.f("Last quarter you answered the %s question (%s). Then %s; by quarter end %s.",[L.t(TOPICS[a.question]),L.t(CHOICE_LABELS[a.choice]),
			pressure_text(a.question,int(a.figure)),pressure_text(a.question,int(a.outcome))]))
	lines.append(L.f("Environment (electricity of machines and working equipment only, assumed %d g CO2e per kWh): energy %.1f kWh, carbon %.1f kg, scrap written off %s",[int(p.carbon_factor_g_per_kwh),float(p.energy_kwh),float(p.carbon_kg),L.money(int(p.scrap_cents)/100)]))
	if p.has("carbon_kg_per_order"): lines.append(L.f("Trade-off per delivered order: %.2f kg CO2e, %s scrap. Expenses of %s per kg CO2e this quarter.",[float(p.carbon_kg_per_order),L.money(int(p.scrap_cents_per_order)/100),L.money(roundi(float(p.get("expense_cents_per_kg_carbon",0.0))/100.0))]))
	else: lines.append(L.t("Trade-off per delivered order: no completed orders, so no intensity is shown."))
	for c in p.conflicts: lines.append(L.dynamic(c))
	if drill:
		lines.append(L.t("EVIDENCE: ledger revenue entries and delivered orders in this quarter"))
		for e in BoardPack.entries_for(model(),quarter,"revenue").slice(-8): lines.append(L.f("  minute %d · %s %s · %s",[int(e.minute),L.dynamic(str(e.kind)),str(e.ref),L.signed_money(-int(e.cents)/100)]))
		for o in BoardPack.delivered(model(),int(p.from),int(p.to)).slice(-8): lines.append(L.f("  order %d delivered at minute %d, due minute %d: %s",[int(o.id)+1,int(o.finished),int(o.due),L.t("late") if o.late else L.t("on time")]))
	else: link(L.t("Show evidence behind these figures"),func(): show_board(true))
	link(L.t("Export board pack (JSON)"),func(): export_board(quarter))
	back_links()
	finish(lines)

const TOPICS={"cash":"cash","overdue":"late orders"}
const CHOICE_LABELS={"revise":"revised the target","control":"funded a control","stand":"stood by the plan"}

func pressure_text(question: String, figure: int) -> String:
	return L.f("cash low point %s",[L.money_cents(figure/100.0)]) if question=="cash" else L.f("%d overdue order(s)",[figure])

## The board's two challenges to the committed plan (#1291). It asks; it does not run the work (R-19).
func board_questions(lines: Array, quarter: int, p: Dictionary) -> void:
	lines.append(L.t("BOARD QUESTIONS"))
	lines.append(L.f("1. Cash fell to %s at its lowest this quarter. Is the plan still affordable?",[L.money_cents(int(p.low_cash_cents)/100.0)]))
	lines.append(L.f("2. %d order(s) are past due. Why should the board believe the on-time target?",[int(p.overdue)]))
	var given: Array=BoardPack.answers(model(),quarter)
	for a in given: lines.append(L.f("  Answered on %s: you %s.",[L.t(TOPICS[a.question]),L.t(CHOICE_LABELS[a.choice])]))
	var open: Array=BoardPack.QUESTIONS.filter(func(q): return not given.any(func(a): return a.question==q))
	if open.is_empty(): return
	var revenue: SpinBox=null
	var on_time: SpinBox=null
	if not p.target.has("first"):
		revenue=pool_field(L.t("Revised revenue $"),int(p.target.revenue))
		on_time=pool_field(L.t("Revised on-time %"),int(p.target.on_time_percent))
		on_time.max_value=100
	var controls: Array=model().s.get(Risks.KEY,{}).get("entries",[]).filter(func(e): return Risks.is_quantified(e) and not e.controls.is_empty() and int(e.active_from)<0)
	for question in open:
		var asked: String=question
		var topic: String=L.t(TOPICS[asked])
		link(L.f("Stand by the plan on %s",[topic]),func(): act(BoardPack.answer(model(),quarter,asked,"stand"),show_board))
		if revenue!=null: link(L.f("Revise the target over %s",[topic]),func(): act(BoardPack.answer(model(),quarter,asked,"revise",int(revenue.value),int(on_time.value)),show_board))
		if not controls.is_empty():
			var id: int=int(controls[0].id)
			link(L.f("Fund the control on R-%02d for %s",[id,topic]),func(): act(BoardPack.answer(model(),quarter,asked,"control",0,0,id),show_board))

## BUDGET AGAINST ACTUAL: this month's ledger spending against the budget frozen before it began, line by line.
func show_budget(drill: bool=false) -> void:
	begin("BUDGET AGAINST ACTUAL","budget")
	var month: int=int(model().s.minute)/Budget.MONTH_MINUTES
	var v: Dictionary=Budget.variance(model(),month)
	main.session_panels.budget_card(v)
	var lines: Array=[L.f("Month %d (minutes %d-%d%s). Spending is read from the ledger; a positive variance is adverse (overspent), a negative one favourable.",[month+1,int(v.from),int(v.to),"" if v.get("complete",false) else L.t(", in progress")])]
	if v.status=="no_budget": lines.append(L.t("No budget was frozen before this month, so there is nothing to compare against. Set next month's budget below."))
	else:
		lines.append(L.f("Budget version %d, frozen when the month began.",[int(v.version)]))
		for r in v.rows: lines.append(L.f("  %s: budget %s, actual %s, variance %s (%s)",[L.dynamic(str(r.account)),L.money_cents(float(r.budget_cents)/100.0),L.money_cents(float(r.actual_cents)/100.0),
			L.money_cents(float(r.variance_cents)/100.0),L.t(str(r.kind))]))
		lines.append(L.f("Total: budget %s, actual %s, variance %s (%s)",[L.money_cents(float(v.budget_cents)/100.0),L.money_cents(float(v.actual_cents)/100.0),L.money_cents(float(v.variance_cents)/100.0),L.t(str(v.kind))]))
		if v.has("projected_cents"): lines.append(L.f("At this pace the month would end at %s: a straight-line projection, not a forecast.",[L.money_cents(float(v.projected_cents)/100.0)]))
		if drill:
			lines.append(L.t("EVIDENCE: ledger entries behind each line this month"))
			for r in v.rows:
				for e in Budget.evidence(model(),month,str(r.account)).slice(-6): lines.append(L.f("  %s · minute %d · %s %s · %s",[L.dynamic(str(r.account)),int(e.minute),L.dynamic(str(e.kind)),str(e.ref),L.money_cents(float(e.cents)/100.0)]))
		else: link(L.t("Show evidence behind these figures"),func(): show_budget(true))
	var next: Dictionary=Budget.entry(model(),month+1)
	if next.is_empty(): lines.append(L.f("Month %d has no budget yet.",[month+2]))
	else: lines.append(L.f("Month %d budget version %d: materials $%d, wages $%d. Revisions are allowed until it begins.",[month+2,next.versions.size(),int(next.versions[-1].materials),int(next.versions[-1].wages)]))
	link(L.f("Set month %d budget: materials $2,000, wages $1,000",[month+2]),func(): act(Budget.set_budget(model(),month+1,2000,1000),show_budget))
	back_links()
	finish(lines)

## Same export path as the ghost plan results (a save dialog on desktop, a download on the web).
func export_board(quarter: int) -> void:
	DocumentExchange.save_json(main,"board_pack_quarter_%d.json" % (quarter+1),BoardPack.export_text(model(),quarter),func(outcome: Dictionary):
		main.set_status(L.dynamic(outcome.get("error","Board pack exported."))))

## STANDARD COST VARIANCES: a standard frozen before an order starts against what the finished order actually cost.
func show_standard() -> void:
	begin("STANDARD COST VARIANCES","standard")
	var lines: Array=[L.t("A standard is the bill of materials at the standard price plus the operation minutes at the crew's average wage, frozen before the order starts. Variances are actual less standard: positive is adverse, negative favourable. They explain the cost difference; they are not a second expense.")]
	var free: Array=[]
	for job in model().s.jobs:
		var id: int=int(job.id)
		var std: Dictionary=StandardCost.entry(model(),id)
		if std.is_empty():
			if int(job.get("started",-1))<0 and not OrderStatus.is_finished(job) and free.size()<3: free.append(id)
			continue
		var v: Dictionary=StandardCost.variances(model(),id)
		if v.status!="ok":
			lines.append(L.f("Order %02d %s: standard frozen at minute %d, not delivered yet.",[id+1,L.job(str(job.name)),int(std.frozen_at)]))
			continue
		lines.append(L.f("Order %02d %s: standard %s, actual %s, variance %s (%s)",[id+1,L.job(str(job.name)),L.money_cents(float(v.standard_cents)/100.0),L.money_cents(float(v.actual_cents)/100.0),
			L.money_cents(float(v.variance_cents)/100.0),L.t(StandardCost.kind(int(v.variance_cents)))]))
		for r in v.rows: lines.append(L.f("  %s: %s (%s)",[L.t(str(r.name)),L.money_cents(float(r.cents)/100.0),L.t(str(r.kind))]))
		if v.material_unpriced: lines.append(L.t("This order used opening stock with no recorded cost, so its material price variance is not meaningful."))
		lines.append(L.t("The four variances add up to the cost difference.") if v.reconciles else L.t("The variances do not reconcile. Check the order records."))
	if lines.size()==1: lines.append(L.t("No order has a frozen standard yet."))
	for id in free: link(L.f("Freeze the standard for order %d",[id+1]),func(): act(StandardCost.freeze(model(),id),show_standard))
	back_links()
	finish(lines)

## ACTIVITY COSTING: setup and inspection pools spread over the drivers counted, beside variable contribution,
## for each product and each customer.
func show_activity() -> void:
	begin("ACTIVITY COSTING","activity")
	var week: int=int(model().s.minute)/Ledger.WEEK_MINUTES
	var r: Dictionary=Activity.report(model(),week)
	var lines: Array=[L.f("Week %d. Contribution is revenue less the order's own materials and direct labour. Activity pools are spread over the setups and inspections counted this week, then shown as a separate step.",[week+1])]
	if r.status=="no_pools":
		lines.append(L.t("No activity pools were declared for this week. Declare them below."))
		var setups: SpinBox=pool_field("Setup pool, whole dollars",600)
		var inspections: SpinBox=pool_field("Inspection pool, whole dollars",400)
		link(L.t("Declare this week's pools"),func(): act(Activity.declare(model(),week,int(setups.value),int(inspections.value)),show_activity))
	else:
		lines.append(L.f("Pools: setups %s, inspections %s.",[L.money(int(r.pools.setups)),L.money(int(r.pools.inspections))]))
		if r.status=="no_orders": lines.append(L.t("No order was delivered this week, so nothing is allocated."))
		else:
			margin_lines(lines,"BY PRODUCT",r.rows)
			margin_lines(lines,"BY CUSTOMER",Activity.report(model(),week,"customer").rows)
		for driver in r.unallocated: lines.append(L.f("Unallocated %s pool: %s (no driver was counted, so no rate is invented).",[L.t(str(driver)),L.money_cents(float(r.unallocated[driver])/100.0)]))
		if not r.rows.is_empty(): lines.append(L.f("Allocated %s · profit after allocation %s, before other costs.",[L.money_cents(float(r.allocated_cents)/100.0),L.money_cents(float(r.profit_cents)/100.0)]))
	back_links()
	finish(lines)

## One margin view: each row's contribution, allocation and the share of each activity's drivers behind it.
func margin_lines(lines: Array, heading: String, rows: Array) -> void:
	lines.append(L.t(heading))
	var setups: int=0
	var inspections: int=0
	for row in rows:
		setups+=int(row.setups)
		inspections+=int(row.inspections)
	for row in rows:
		var name: String=L.t("No named customer") if row.name=="" else L.dynamic(str(row.name))
		lines.append(L.f("%s: contribution %s (revenue %s less variable %s) · allocated setups %s, inspections %s · profit after allocation %s",[name,L.money_cents(float(row.contribution_cents)/100.0),
			L.money_cents(float(row.revenue_cents)/100.0),L.money_cents(float(row.variable_cents)/100.0),L.money_cents(float(row.setup_cents)/100.0),L.money_cents(float(row.inspection_cents)/100.0),L.money_cents(float(row.profit_cents)/100.0)]))
		lines.append(L.f("  drivers: %d of %d setups, %d of %d inspections",[int(row.setups),setups,int(row.inspections),inspections]))

## A labelled whole-dollar field among the page's links.
func pool_field(label: String, value: int) -> SpinBox:
	var caption=Label.new()
	caption.text=L.t(label)
	var field=SpinBox.new()
	field.max_value=100000000
	field.value=value
	field.prefix=L.currency
	field.accessibility_name=L.t(label)
	main.report_links.add_child(caption)
	main.report_links.add_child(field)
	return field

## Period observations as CSV through the same save dialog as the other exports.
func export_observations(index: int) -> void:
	var rows: Array=Observations.rows(model(),"Business","origin-%d" % int(model().s.business.get("origin",0)),str(model().s.get("mode","campaign")),0,index)
	DocumentExchange.save_text(main,"period_observations_v%d.csv" % Observations.SCHEMA_VERSION,Observations.csv_text(rows),func(outcome: Dictionary):
		main.set_status(L.dynamic(outcome.get("error","Period observations exported."))),true)
