extends "res://tests/test_case.gd"
## Finance and campaign surface proofs in the real game (main.tscn), driven by pushed mouse clicks and
## pushed key events on the FINANCE DESK, the campaign progress board and the shift report.
##
## ACC-261 PX-057 AUD-09 HF-28 MF-032  QUOTES AND BIDS shows each bid's eligibility, labour, machine load,
##                     qualified people, materials, delivery and delayed orders, cash timing and margin, the
##                     two bids' economics and the rush / upgrade / extra-shift effects with their period; a bid
##                     booked with its estimate is followed to delivery and payment and QUOTE VS ACTUAL
##                     reconciles it row by row. Opened by keyboard, booked by mouse.
## ACC-262 PX-059     CASH FORECAST keeps earned, received and upcoming payments apart; a shortage names its
##                     minute, cause and actions, and the bridge is requested from the forecast by mouse.
## ACC-263 PX-056 MF-038 PX-060  CAPITAL PLAN compares the five responses under the cash budget with capacity,
##                     cash now and per shift, cost timing, resilience, commissioning and the promise protected;
##                     a project is planned with an owner, held by readiness, launched, proven in operation and
##                     reviewed after a later shift, all from desk links.
## ACC-264 MF-030 MF-031 MF-033  DAILY MANAGEMENT compares overtime, outsourcing, moving work and renegotiation
##                     for the order at risk; the meeting splits GM decisions from delegated actions under a limit
##                     set at the desk; next shift each owned action is reviewed against its job or machine; the
##                     balanced review warns when utilisation rises while work in progress grows.
## ACC-265 PX-052 PX-053 PX-054 PX-055  the campaign board shows the chapter responsibility and its evidence, the
##                     map's milestones after save and reload, replays a completed chapter by mouse keeping earned
##                     results, and lists the finale conditions and unlocks with their reasons.
## ACC-266 HC-06      a Standard player negative again after using the bridge agrees a recovery plan through a
##                     pushed click on the shift report and continues the campaign.
## ACC-267            the Game menu's Outbound desk, Ghost evidence and Finance desk entries carry tooltips in
##                     English and Spanish and open by keyboard (pushed keys through the popup menu).
## ACC-288 every FINANCE DESK page fits 640 × 360 and 800 × 600 in English and Spanish: the
##                     clipboard stays on screen, no text line or link is cut off or truncated, links stay
##                     inside the page area and the last action scrolls into view.

const Model=preload("res://game/sim/simulation.gd")
const Quote=preload("res://game/sim/quote_model.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const L=preload("res://game/ui/localization.gd")

var proved: Array[String]=[]
var dynamic: Array[String]=[]  ## English model text shown on the desk, checked for Spanish coverage
var quoted_order: int=-1
var fitted: int=0  ## ACC-288 page checks across windows and languages
const FIT_WINDOWS=[Vector2i(640,360),Vector2i(800,600)]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	preload("res://game/sim/simulation.gd").check_every_minute=true # HC-43: every simulated minute keeps every state rule
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.open_campaign()
	var menu: VBoxContainer=game.shell.menu_box
	menu.get_node("Sites").get_child(1).pressed.emit()
	var picker: OptionButton=menu.get_node("Difficulty")
	picker.select(1)
	picker.item_selected.emit(1)
	menu.get_node("Launch").pressed.emit()
	await settle()
	check(not game.shell.is_open() and game.model.s.business.origin==1 and game.model.s.business.difficulty==1,"a Standard functioning-shop campaign starts")
	await quotes(game)
	await fit_pages(game,["desk","quotes","actual"])
	await cash(game)
	await statements(game)
	await capital(game)
	await daily(game)
	await fit_pages(game,["cash","statements","capital","daily","actions","review"])
	proved.append("ACC-288 FINANCE DESK pages fit 640×360 and 800×600 in English and Spanish (%d page checks)" % fitted)
	await campaign_board(game)
	await recovery(game)
	await game_menu(game)
	spanish(game)
	game.queue_free()
	await settle()
	finish()

func finish() -> void:
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: finance surface %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d finance surface checks failed." % [failures.size(),checks])
		quit(1)

# ---------------------------------------------------------------- helpers

func page(game) -> String:
	return game.report_text.text

func header(game) -> String:
	return game.session_panels.report_header.text

func find_link(game, text: String) -> Button:
	for node in game.report_links.get_children():
		if node is Button and node.visible and node.text.begins_with(text): return node
	if game.session_panels.primary_action.visible and game.session_panels.primary_action.text.begins_with(text): return game.session_panels.primary_action
	return null

## A pushed left click at the centre of a control, scrolled into view first.
func click(_game, control: Control) -> bool:
	if control==null or not control.is_visible_in_tree(): return false
	var parent: Node=control.get_parent()
	while parent!=null and not parent is ScrollContainer: parent=parent.get_parent()
	if parent is ScrollContainer:
		parent.ensure_control_visible(control)
		await settle(2)
	var centre: Vector2=control.get_global_rect().get_center()
	var hit: Control=root.gui_find_control(centre) if root.has_method("gui_find_control") else null
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=centre
		event.global_position=centre
		root.push_input(event)
	await settle(2)
	return hit==null or hit==control or control.is_ancestor_of(hit)

func click_link(game, text: String) -> bool:
	var button: Button=find_link(game,text)
	check(button!=null,"the \"%s\" link is shown: %s" % [text,str(links(game))])
	if button==null: return false
	return await click(game,button)

func links(game) -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and node.visible).map(func(node): return node.text)

func key(code: Key, shift: bool=false) -> void:
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.shift_pressed=shift
		event.pressed=pressed
		root.push_input(event)

## Keyboard only: Tab until the link has focus, then Enter. Returns whether it got focus.
func keyboard_link(game, text: String) -> bool:
	var target: Button=find_link(game,text)
	check(target!=null,"the \"%s\" link is shown for the keyboard: %s" % [text,str(links(game))])
	if target==null: return false
	await settle(1)
	var steps: int=0
	while root.gui_get_focus_owner()!=target and steps<240:
		key(KEY_TAB)
		steps+=1
		await process_frame
	var focused: bool=root.gui_get_focus_owner()==target
	check(focused,"Tab reaches \"%s\" (%d presses)" % [text,steps])
	if focused:
		key(KEY_ENTER)
		await settle(2)
	return focused

## Plays the shift on the live clock at the fastest speed, with the Ghost alongside.
func run_shift(game) -> void:
	game.speed_picker.select(3)
	game.speed_picker.item_selected.emit(3)
	game.decision_seen=true # #429 first-moment pause is covered by time_control_tests
	if not game.running: game.play_button.pressed.emit()
	for frame in 600:
		# G-102: an empty shelf stops the clock once a shift; this player carries on without the material.
		if not game.running and not game.session_ended() and game.status.text.begins_with("Paused: no order can start without"): game.toggle_run()
		if not game.running: break
		game._process(game.SECONDS_PER_TICK)
	await settle()
	check(game.session_ended(),"the shift is played to its end: "+game.status.text)

func open_business_desk(game) -> void:
	game.report_panel.hide()
	game.hud_panels.open_business()
	await settle()
	check(game.finance_desk_button.is_visible_in_tree(),"the Business panel shows the Finance desk")
	check(await click(game,game.finance_desk_button),"the Finance desk button receives the click")
	check(header(game)=="FINANCE DESK" and page(game).begins_with("FINANCE DESK · shift"),"the click opens the FINANCE DESK: "+page(game).left(60))

func end_shift(game) -> void:
	while not game.model.shift_ended(): game.model.tick()
	if game.model.campaign_cash_blocker()=="bridge": game.model.request_bridge_funding()
	if game.model.s.cash<0 and game.model.campaign_cash_blocker()=="recovery": game.model.agree_recovery_plan()
	game.business_action("next_business_shift")
	await settle()

## The quote_actual_tests.gd fixture: enough material, a high WIP cap and one-minute machines.
func fast(game) -> void:
	game.model.s.cap=24
	set_stock(game.model,0,80)
	for station in game.model.s.stations: station.process_minutes=1

## #172 (ACC-460): STATEMENTS opens from the desk by mouse and shows the three statements, which agree.
func statements(game) -> void:
	game.finance_surface.open_desk()
	await settle()
	check(await click_link(game,"Statements") and header(game)=="STATEMENTS","the desk link opens STATEMENTS")
	check(page(game).contains("INCOME STATEMENT") and page(game).contains("BALANCE SHEET") and page(game).contains("CASH FLOW") and page(game).contains("The three statements agree"),"all three statements are shown and agree: "+page(game).left(80))
	proved.append("ACC-460 STATEMENTS shows the weekly income statement, balance sheet and cash flow")

# ---------------------------------------------------------------- ACC-261 quotes and bids

## finance_surface_tests.gd:quotes
func quotes(game) -> void:
	fast(game)
	await open_business_desk(game)
	for text in ["Quotes and bids","Cash forecast","Capital plan","Daily management","Balanced review"]: check(find_link(game,text)!=null,"the desk links "+text)
	check(await keyboard_link(game,"Quotes and bids"),"Quotes and bids opens by keyboard")
	check(header(game)=="QUOTES AND BIDS","the quotes page is open: "+header(game))
	var estimate: Dictionary=Quote.preview(game.model,0)
	var text: String=page(game)
	check(text.begins_with(estimate.customer) and text.contains(L.money(int(estimate.price))),"the first bid's customer and price")
	check(text.contains("Labour: %dm of operations + %dm of setups = %s" % [estimate.labour.minutes,estimate.labour.setup_minutes,L.money(int(estimate.labour.cost))]),"labour minutes, setups and cost")
	for line in estimate.stages:
		check(text.contains("%s load: %dm committed + this bid = %dm of %dm (%d%%) · qualified %s" % [line.stage,line.committed,line.with_bid,line.capacity,line.percent,", ".join(line.qualified)]),"%s machine load and qualified people" % line.stage)
	check(text.contains("Sheet stock: %d needed" % estimate.materials[0].units),"materials needed, free and short")
	check(text.contains("against due "+L.clock(int(estimate.due))) and text.contains("%d other order(s) delayed, %d newly late" % [estimate.delayed.size(),estimate.newly_late]),"delivery against the due date and the orders it delays")
	check(text.contains("Cash: %s spent before the receipt · invoice at %s" % [L.money(int(estimate.cash.spend_before_receipt)),L.clock(int(estimate.cash.invoice_at))]) and text.contains("at "+L.clock(int(estimate.cash.receipt_at))),"cash timing before the receipt")
	check(text.contains("Margin %s" % L.signed_money(int(estimate.margin))),"the margin")
	check(text.contains("Eligible: you can book this bid for next shift."),"eligibility")
	check(text.contains("ORDER ECONOMICS") and text.contains("earns the larger margin") and text.contains("earns more per"),"MF-032 the two bids' margin, cash and constraint use")
	var economics: Array=[Quote.economics(estimate),Quote.economics(Quote.preview(game.model,1))]
	var richer: Dictionary=economics[0] if int(economics[0].margin)>=int(economics[1].margin) else economics[1]
	var sooner: Dictionary=economics[0] if int(economics[0].cash_back_at)<=int(economics[1].cash_back_at) else economics[1]
	check(richer.customer==sooner.customer or text.contains("%s returns cash sooner" % sooner.customer),"MF-032 the larger-margin order that ties cash up longer is named: "+str(economics))
	var effects: Array=Capital.decision_effects(game.model,0)
	check(effects.size()==3,"three decision effects")
	for effect in effects:
		check(text.contains("%s · service: " % effect.decision) and text.contains(L.signed_money(int(effect.contribution))) and text.contains(L.dynamic(effect.period)),"HF-28 %s: service, contribution, cash and period" % effect.decision)
		dynamic.append_array([effect.service,effect.period])
	for line in Quote.compare_orders(Quote.economics(estimate),Quote.economics(Quote.preview(game.model,1))): dynamic.append(line)
	dynamic.append_array(estimate.risks)
	check(await click_link(game,"Next bid: "),"the next bid opens by mouse")
	check(page(game).begins_with(Model.BID_CUSTOMERS[1].name),"the second bid is shown")
	check(await click_link(game,"Next bid: "),"back to the first bid")
	check(await click_link(game,"Book "+estimate.customer),"the bid is booked by mouse")
	check(game.model.s.business.has("booked_bid") and game.model.s.business.booked_bid.quote.price==estimate.price,"the booked bid keeps its estimate")
	check(page(game).contains("Not eligible: ") and find_link(game,"Book ")==null,"a second booking is no longer eligible")
	await end_shift(game)
	fast(game)
	var job: Dictionary=game.model.s.jobs.back()
	check(job.has("quote"),"the released order carries the quote")
	while not game.model.shift_ended() and not job.has("paid_at"): game.model.tick()
	check(job.status=="Delivered" and job.has("paid_at"),"the quoted order is delivered and paid")
	game.finance_surface.open_desk()
	await settle()
	check(await click_link(game,"Quotes and bids"),"quotes reopen by mouse")
	check(page(game).contains("QUOTED ORDERS") and page(game).contains("Order %02d" % (int(job.id)+1)),"the quoted order is listed")
	check(await keyboard_link(game,"Quote vs actual · Order %02d" % (int(job.id)+1)),"quote vs actual opens by keyboard")
	var actual: Dictionary=Quote.reconcile(game.model,job)
	text=page(game)
	check(header(game)=="QUOTE VS ACTUAL" and actual.rows.size()==6,"QUOTE VS ACTUAL is open")
	for row in actual.rows:
		check(text.contains("%s: quoted %d · actual %d · variance %+d · %s" % [row.name,row.estimate,row.actual,row.variance,L.dynamic(row.explanation)]),"%s estimate, actual, variance and explanation" % row.name)
		dynamic.append(row.explanation)
	quoted_order=int(job.id)
	check(text.contains("paid at "+L.clock(int(actual.receipt_at))) and text.contains("The margin variance equals the price change less the labour and material changes."),"AUD-09 the receipt timing and the margin reconcile")
	proved.append("ACC-261 bid preview with eligibility, cost and consequence; economics; decision effects; booked by mouse; quote vs actual by keyboard")

# ---------------------------------------------------------------- ACC-262 cash forecast

## finance_surface_tests.gd:cash
func cash(game) -> void:
	game.launch_business(1)
	await settle()
	var model=game.model
	model.toggle_release_pause()
	model.tick()
	var first: Dictionary=model.s.jobs[0]
	first.payment_term=150
	model.deliver_order(first)
	check(model.schedule_station_service(0,model.s.minute+5).contains("planned"),"a planned service")
	set_cash(model,260.0)
	await open_business_desk(game)
	check(await click_link(game,"Cash forecast"),"the cash forecast opens by mouse")
	var forecast: Dictionary=CashOutlook.forecast(model)
	var text: String=page(game)
	check(header(game)=="CASH FORECAST","the forecast page is open")
	check(text.contains("Forecast close %s " % L.money(roundi(forecast.close))),"the forecast close is rounded the way the card above it is")
	check(text.contains("EARNED (invoiced on delivery): %s on 1 invoice(s)" % L.money(int(forecast.earned))) and text.contains("awaiting payment"),"earned revenue is the invoice raised on delivery")
	check(text.contains("RECEIVED this shift: %s" % L.money(0)) and text.contains("Receipt %s due at %s" % [L.money(int(first.price)),L.clock(int(first.payment_due))]),"receipts are kept apart, one scheduled")
	check(text.contains("UPCOMING PAYMENTS") and text.contains("payroll ") and text.contains("carrying ") and text.contains("service "),"upcoming payments: payroll, carrying and the planned service")
	check(not forecast.shortage.is_empty() and text.contains("Cash shortage at "+L.clock(int(forecast.shortage.minute))),"the shortage names its minute")
	check(text.contains(L.dynamic(forecast.shortage.cause)),"the shortage names its cause: "+forecast.shortage.cause)
	check(text.contains("AVAILABLE ACTIONS") and text.contains("Request the one-time"),"the available actions are listed")
	dynamic.append(forecast.shortage.text)
	for action in forecast.shortage.actions: dynamic.append(action.text)
	check(await click_link(game,"Request emergency bridge"),"the bridge is requested from the forecast by mouse")
	check(model.s.business.bridge_used and header(game)=="CASH FORECAST","the bridge is drawn and the forecast reopens")
	proved.append("ACC-262 earned, received and payments apart; shortage minute, cause and actions; bridge from the forecast")

# ---------------------------------------------------------------- ACC-263 capital plan and commissioning

## finance_surface_tests.gd:capital
func capital(game) -> void:
	game.launch_business(1)
	await settle()
	var model=game.model
	set_cash(model,4000.0)
	await open_business_desk(game)
	check(await keyboard_link(game,"Capital plan"),"the capital plan opens by keyboard")
	var text: String=page(game)
	var rows: Array=Capital.options(model)
	var charts: Callable=func(): return game.session_panels.briefing.get_children().filter(func(part): return part.get_script()==load("res://game/ui/page_chart.gd") and not part.is_queued_for_deletion())
	var advice: Callable=func() -> String: return "\n".join(game.session_panels.briefing.get_children().filter(func(part): return part is Label and not part.is_queued_for_deletion()).map(func(part): return part.text))
	check(charts.call().is_empty() and game.session_panels.briefing.get_children().any(func(part): return part.has_meta("no_chart")),"without a project the page says why no plan is drawn")
	check(header(game)=="CAPITAL PLAN" and text.contains("Budget: %s cash" % L.money(4000)),"the plan is under the cash budget")
	for row in rows:
		check(text.contains(row.label+" · "+row.spend+" · "+L.money(int(row.cash_now))+" now, "+L.money(int(row.per_shift))+" a shift · +%dm capacity" % row.capacity_minutes),"%s: spend, cash now and per shift, capacity" % row.id)
		check(text.contains(row.resilience) and text.contains("protects "+L.dynamic(row.protects)) and text.contains("commissioning %dm" % row.commissioning.downtime),"%s: resilience, commissioning and promise" % row.id)
		check(text.contains(L.money(int(row.hits[0].amount))+" "+row.hits[0].type+" "+row.hits[0].when),"%s: when its cost hits" % row.id)
		dynamic.append_array([row.label,row.resilience,row.protects]+row.commissioning.steps)
	var table: GridContainer=game.session_panels.briefing.get_node("CapitalOptions")
	check(table.get_child_count()==(rows.size()+1)*table.columns,"G-136 every option has its row in one table")
	for row in rows: check(table.get_children().any(func(cell): return cell.text==L.dynamic(row.label)),"G-136 the table lists "+row.id)
	var compared: Dictionary=Capital.compare(model,"buy","lease",4000)
	for line in compared.lines:
		check(text.contains(L.dynamic(line)),"the comparison line: "+line)
		dynamic.append(line)
	check(compared.crossover_shift>1 and text.contains("viable within the budget"),"two viable options with the crossover shift")
	check(await click_link(game,"Compare repair and replace"),"another pair is compared by mouse")
	check(page(game).contains(L.dynamic(Capital.compare(model,"repair","replace",4000).lines[0])),"repair and replace side by side")
	check(await click_link(game,"Plan a commissioning project: buy"),"a buy project is planned by mouse")
	var project: Dictionary=Capital.find(model,"CP-001")
	check(not project.is_empty() and project.state=="planned" and not project.owner.is_empty(),"CP-001 is planned with an owner")
	text=page(game)
	check(charts.call().size()==1 and charts.call()[0].kind=="spans" and charts.call()[0].data.rows.map(func(row): return [row.name,row.from,row.to,row.open])==[["CP-001 · installation",0.0,20.0,false],["CP-001 · trial",20.0,50.0,false]],"the project's own steps stand in the lesson's network chart")
	check(text.contains("Everything is proven in 50 minutes at the earliest") and advice.call().contains("Do next for CP-001 · installation: book an installer below"),"the page says what holds up the finish and what to do next")
	check(text.contains("CP-001 · ") and text.contains("owner "+project.owner) and text.contains("accept: %dm trial" % Capital.TRIAL_MINUTES),"the project shows owner, downtime and acceptance")
	for check_row in Capital.readiness(model,project):
		check(text.contains(("Ready " if check_row.ready else "Open ")+check_row.check+": "+L.dynamic(check_row.evidence)),"readiness: "+check_row.check)
		dynamic.append(check_row.evidence)
	check(find_link(game,"Get the machine for CP-001 in Build first")!=null,"G-136 the page leads to Build for the missing machine")
	check(await click_link(game,"Launch CP-001"),"launch is tried by mouse")
	check(project.state=="planned" and game.status.text.contains("not ready"),"launch waits for the new machine: "+game.status.text)
	var kind: int=int(project.kind)
	var placed: bool=false
	for y in range(model.site_height()):
		for x in range(model.site_width()):
			if placed: break
			var count: int=model.s.stations.size()
			model.place(kind,Vector2i(x,y))
			placed=model.s.stations.size()>count
	check(placed,"the new machine is placed")
	set_cash(model,4000.0)
	game.finance_surface.show_capital()
	await settle()
	check(await click_link(game,"CP-001: "),"an installer is booked by mouse")
	check(project.has("install") and page(game).contains("Installer "),"the page shows the installer: "+game.status.text)
	var told: Callable=func() -> Array: return Investigation.alerts(game).filter(func(alert): return alert.entity=="project").map(func(alert): return alert.issue)
	check(told.call().is_empty(),"G-068 nothing waits for the player while the installer works")
	while Capital.install_open(project) and not model.shift_ended(): model.tick()
	check(told.call()==["Ready to launch"],"G-068 an alert says the project can be launched: %s" % [told.call()])
	game.report_dialogs.investigate("project",0)
	check(header(game)=="CAPITAL PLAN","the alert leads to the Capital plan")
	check(find_link(game,"Get the machine for CP-001")==null,"the way to Build goes once the machine stands")
	game.finance_surface.show_capital()
	await settle()
	check(await click_link(game,"Launch CP-001"),"launch by mouse once ready")
	check(project.state=="proving","the project is proving: "+game.status.text)
	check(charts.call()[0].data.rows.size()==1 and advice.call().contains("Do next for CP-001 · trial: keep work at "),"one step left is one bar")
	check(page(game).contains("Approved at launch: ") and page(game).contains("Installation: not complete") and find_link(game,"Stop CP-001")!=null and find_link(game,"Re-approve CP-001")!=null,"actual against baseline, with continue, re-approve and stop")
	check(Chapters.finale_conditions(model).any(func(row): return row.effect.contains("CP-001 is still in its trial")),"G-068 a launched project is not called missing")
	while not project.has("variation") and not model.shift_ended(): model.tick()
	check(told.call()==["The trial waits for your answer"],"G-068 an alert says the trial has stopped: %s" % [told.call()])
	game.finance_surface.show_capital()
	await settle()
	check(page(game).contains("The trial waits for your answer.") and find_link(game,"Descope CP-001")!=null and find_link(game,"Stop CP-001: cost")!=null,"the variation offers accept, descope and stop")
	check(advice.call().contains("answer the variation below"),"the chart's next step is the answer the trial waits for")
	check(await click_link(game,"Accept CP-001"),"the variation is accepted by mouse")
	check(game.status.text.contains("Give a reason"),"a reason is asked for: "+game.status.text)
	var variation_text: String=Capital.answer_variation(model,project.id,"accept",project.owner,"Guard is required")
	dynamic.append(variation_text)
	while project.state=="proving" and not model.shift_ended(): model.tick()
	check(project.state=="proven","the capability is proven in operation")
	check(told.call().is_empty(),"G-068 the alert clears once it is answered")
	while not model.shift_ended(): model.tick()
	while game.ghost!=null and not game.ghost.shift_ended(): game.ghost.tick() # the evening starts when both have ended
	game.show_report()
	check(page(game).contains("CP-001 finished its trial: "),"G-068 the evening report says the trial ended")
	await end_shift(game)
	for minute in 60: model.tick()
	game.finance_surface.show_capital()
	await settle()
	check(await click_link(game,"Review CP-001"),"the benefit is reviewed by mouse after a later shift")
	check(project.state=="reviewed" and page(game).contains("Review: ") and page(game).contains("after"),"the review compares before and after launch")
	check(page(game).contains("Benefit proven: ") or page(game).contains("Benefit not proven: "),"the review says whether the benefit is proven and why")
	for row in model.s.capital.projects:
		if row.has("review"): dynamic.append(row.review.reason)
	proved.append("ACC-263 five responses under a budget compared; project planned, held, launched, proven and reviewed from the desk")

# ---------------------------------------------------------------- ACC-264 daily management and balanced review

## finance_surface_tests.gd:daily
func daily(game) -> void:
	game.launch_business(1)
	await settle()
	var model=game.model
	for job in model.s.jobs: job.due=model.s.minute+40+int(job.id)*12
	model.s.workers[3].personal_leave=[[0,Model.SHIFT_LENGTH]]
	model.s.stations[0].wear=Model.SERVICE_INTERVAL
	await open_business_desk(game)
	check(await click_link(game,"Daily management"),"daily management opens by mouse")
	var plan: Dictionary=Daily.plan(model)
	var text: String=page(game)
	check(header(game)=="DAILY MANAGEMENT" and text.contains("AT RISK: Order %02d" % (int(plan.at_risk.id)+1)),"the order at risk")
	check(text.contains("absent "+model.s.workers[3].name),"an absence shows in staffing")
	for option in plan.options:
		check(text.contains("  %s · cost %s · coverage " % [option.kind,L.money(int(option.cost))]) and text.contains(L.dynamic(option.note)),"MF-030 %s: cost, coverage and consequences" % option.kind)
		dynamic.append(option.note)
	check(await click_link(game,"Set delegation limit to "),"the delegation limit is set by mouse")
	check(Daily.limit(model)==1500,"the limit moves to $1,500")
	check(await keyboard_link(game,"Hold the daily meeting"),"the meeting is held by keyboard")
	var actions: Array=model.s.business.get("daily_actions",[])
	check(actions.size()>=2 and actions.any(func(action): return action.delegated) and actions.any(func(action): return action.requires_gm),"GM decisions and delegated actions are recorded: "+str(actions.map(func(action): return [action.kind,action.delegated])))
	check(game.report_links.get_children().filter(func(link): return link is Button and link.visible and link.text.begins_with("Set delegation limit to ")).size()==3,"G-084 each other limit has a button of its own")
	text=page(game)
	check(text.begins_with("DAILY MEETING") and not text.contains("DA-0"),"G-084 the meeting comes first and names no codes: "+text.left(120))
	check(text.contains("GM DECISION") and text.get_slice("OWNED ACTIONS",1).contains(" · GM · ") and text.get_slice("OWNED ACTIONS",1).contains(" · done at "),"the meeting splits the player's decisions from what an owner has already done: "+text.left(600))
	for item in Daily.meeting(model).items: dynamic.append_array([item.condition,item.action])
	var service: Dictionary=actions.filter(func(action): return action.kind=="service_due")[0] if actions.any(func(action): return action.kind=="service_due") else {}
	check(not service.is_empty() and service.delegated,"the routine service is delegated within the limit")
	await end_shift(game)
	model.s.stations[0].wear=0
	game.finance_surface.show_daily()
	await settle()
	check(await click_link(game,"Review owned actions"),"the owned actions are reviewed next shift by mouse")
	text=page(game)
	check(header(game)=="ACTION REVIEW" and service.state=="closed" and text.contains("traced to "+model.station_name(model.s.stations[0])),"the service action traces to its machine and closes")
	check(actions.all(func(action): return action.state in ["closed","carried"]) and text.contains("traced to Order"),"every action from the earlier shift is closed or carried, traced to its order or machine")
	# Balanced review: utilisation rises while work in progress grows.
	game.launch_business(1)
	await settle()
	model=game.model
	await open_business_desk(game)
	check(await click_link(game,"Balanced review"),"the balanced review opens by mouse")
	check(page(game).contains("Baseline (08:00)") and page(game).contains("No utilisation gain"),"the shift-opening baseline")
	model.s.cap=24
	for minute in 30: model.tick()
	game.finance_surface.show_review()
	await settle()
	var warnings: Array=Daily.compare(game.finance_surface.baseline.card,Daily.scorecard(model))
	check(not warnings.is_empty() and page(game).contains("! "+warnings[0]),"MF-033 the review warns: "+str(warnings))
	dynamic.append_array(warnings)
	proved.append("ACC-264 integrated plan options; meeting with a desk-set limit; next-shift review traced; balanced review warning")

# ---------------------------------------------------------------- ACC-265 campaign board

func deliver_chapter(model) -> void:
	var brief: Dictionary=Chapters.brief(model)
	for order_id in [brief.primary_id,brief.mastery_id]:
		var order: Dictionary=model.s.jobs[order_id]
		order.status="Delivered"
		order.finished=order.due
	model.s.completed=model.delivery_target()
	model.s.minute=model.shift_limit()

func open_board(game) -> void:
	game.report_panel.hide()
	game.hud_panels.open_business()
	await settle()
	check(await click(game,game.campaign_progress_button),"the campaign progress button receives the click")
	check(header(game)=="CAMPAIGN PROGRESS","the campaign board is open")
	check(not page(game).contains("FINALE CONDITIONS"),"G-061 the first page leaves the rest folded")
	check(await click_link(game,"Everything about this campaign"),"the rest opens by mouse")

## finance_surface_tests.gd:campaign_board
func campaign_board(game) -> void:
	game.launch_business(1)
	await settle()
	var model=game.model
	check(Chapters.enabled(model),"the campaign has chapters")
	await open_board(game)
	check(page(game).contains("CHAPTER RESPONSIBILITY · Plan capacity") and page(game).contains("Not yet: No investment committed"),"PX-052 the responsibility before it is exercised")
	game.finance_surface.open_desk()
	await settle()
	check(await click_link(game,"Capital plan"),"capital plan")
	check(await click_link(game,"Plan a commissioning project: buy"),"an investment becomes a project")
	await open_board(game)
	var duty: Dictionary=Chapters.responsibility(model)
	check(duty.met and page(game).contains("Exercised: "+duty.evidence),"the result shows the responsibility in action: "+duty.evidence)
	for row in Chapters.finale_conditions(model):
		check(page(game).contains("· %s: %s" % [row.choice,row.effect]),"PX-054 finale condition "+row.choice)
		dynamic.append(row.effect)
	for row in Chapters.unlocks(model):
		check(page(game).contains("%s · %s · %s" % [row.label,"available" if row.available else "not yet needed",row.why]),"PX-055 unlock "+row.id)
		dynamic.append_array([row.label,row.why])
	fast(game)
	await run_shift(game)
	var outcome: Dictionary=Chapters.result(model)
	check(outcome.complete,"the first chapter is played to completion: "+str(outcome))
	if model.s.cash<0: model.request_bridge_funding()
	game.business_action("next_business_shift")
	await settle()
	check(model.s.business.shift==2 and model.s.business.chapters.get("milestones",[]).size()==1,"the first chapter closes with a milestone: %d %s" % [int(model.s.business.shift),game.status.text])
	game.save_game(1)
	check(not game.status.text.begins_with("Save failed"),"the campaign saves: "+game.status.text)
	game.launch_business(0)
	await settle()
	game.load_game(1)
	await settle()
	model=game.model
	check(model.s.business.shift==2,"the campaign reloads: %d %s" % [int(model.s.business.shift),game.status.text])
	await open_board(game)
	var lines: Array=Chapters.map_milestones(model)
	check(lines.size()==1 and page(game).contains("CAMPAIGN MAP") and page(game).contains("· "+lines[0]),"PX-053 the map recalls the milestone after save and reload: "+str(lines))
	dynamic.append_array(lines)
	var title: String=Chapters.chapter(model.s.business,"fabrication")[0]
	check(await click_link(game,"Replay %s next shift" % title),"the completed chapter is replayed by mouse")
	check(model.s.business.chapters.get("replay_next","")=="fabrication" and page(game).contains("%s opens for replay next shift. Earned results are kept." % title),"the replay is queued with results kept")
	var best: int=int(model.s.business.chapters.best.fabrication)
	model.s.minute=model.shift_limit()
	set_cash(model,maxf(model.s.cash,float(model.s.business.get("bridge_due",0))+100.0))
	game.business_action("next_business_shift")
	await settle()
	await open_board(game)
	check(model.s.business.chapters.current.kind=="fabrication" and model.s.business.chapters.current.get("replay",false) and page(game).contains(" · replay"),"the next shift replays the chapter")
	check(int(model.s.business.chapters.best.fabrication)==best and model.s.business.chapters.milestones[0].kind=="fabrication" and not model.s.business.chapters.milestones[0].replay,"earned results and milestones are kept during the replay")
	proved.append("ACC-265 responsibility and evidence, milestones after reload, replay by mouse keeping results, finale conditions, unlocks")

# ---------------------------------------------------------------- ACC-266 recovery plan (HC-06)

## finance_surface_tests.gd:recovery
func recovery(game) -> void:
	game.next_difficulty=1
	game.launch_business(1)
	await settle()
	var model=game.model
	check(model.s.business.difficulty==1,"Standard play")
	model.spend(model.s.cash+6000)
	await run_shift(game)
	game.show_report()
	await settle()
	check(page(game).begins_with("CASH SHORTFALL") and game.session_panels.primary_action.text=="Request emergency bridge","the first shortfall offers the bridge: cash %d, blocker %s, ended %s, %s" % [int(model.s.cash),model.campaign_cash_blocker(),str(game.session_ended()),game.session_panels.primary_action.text])
	check(await click(game,game.session_panels.primary_action),"the bridge is requested by a pushed click")
	check(model.s.business.bridge_used,"the bridge is drawn")
	if model.s.cash>=0:
		game.business_action("next_business_shift")
		await settle()
		model.spend(model.s.cash+6000)
		await run_shift(game)
	check(model.s.cash<0 and model.campaign_cash_blocker()=="recovery","the player is negative again after using the bridge")
	game.show_report()
	await settle()
	var trust: int=int(model.s.business.trust)
	check(page(game).begins_with("CASH SHORTFALL") and page(game).contains("Agree a recovery plan: the lender covers the deficit"),"the shortfall report explains the recovery plan")
	check(game.session_panels.primary_action.visible and game.session_panels.primary_action.text=="Agree a recovery plan","the report offers the plan as its primary action")
	check(find_link(game,"Continue to next shift")==null,"the campaign cannot advance before the plan")
	check(await click(game,game.session_panels.primary_action),"the plan is agreed by a pushed click")
	check(model.s.cash>=0 and int(model.s.business.recovery_plans)==1 and int(model.s.business.trust)==maxi(0,trust-1),"the plan covers the deficit and costs one trust")
	check(not page(game).begins_with("CASH SHORTFALL") and find_link(game,"Continue to next shift")!=null,"the report now continues the campaign")
	var shift: int=int(model.s.business.shift)
	check(await click_link(game,"Continue to next shift"),"continue by mouse")
	var empty_shelf: Node=game.get_node_or_null("StartWithoutStock") # G-102: asked first when nothing can be made
	if empty_shelf!=null: empty_shelf.get_cancel_button().pressed.emit()
	await settle()
	check(int(model.s.business.shift)==shift+1,"the campaign continues to the next shift")
	proved.append("ACC-266 Standard player negative after the bridge agrees a recovery plan by pushed click and continues")

# ---------------------------------------------------------------- ACC-267 Game menu entries

## finance_surface_tests.gd:game_menu
func game_menu(game) -> void:
	game.report_panel.hide()
	game.business_panel.hide()
	await settle()
	var menu: PopupMenu=game.game_menu.get_popup()
	for id in [12,13,14]:
		var index: int=menu.get_item_index(id)
		check(index>=0 and not menu.get_item_tooltip(index).is_empty(),"menu entry %d has a tooltip: %s" % [id,menu.get_item_tooltip(index) if index>=0 else ""])
	for entry in [[12,"OUTBOUND DESK"],[13,"GHOST EVIDENCE"],[14,"FINANCE DESK"]]:
		game.report_panel.hide()
		await settle()
		game.game_menu.grab_focus()
		check(root.gui_get_focus_owner()==game.game_menu,"the Menu button has keyboard focus")
		key(KEY_ENTER)
		await settle(2)
		check(menu.visible,"Enter opens the Game menu")
		var target: int=menu.get_item_index(entry[0])
		var steps: int=0
		while menu.get_focused_item()!=target and steps<40:
			key(KEY_DOWN)
			steps+=1
			await process_frame
		check(menu.get_focused_item()==target,"the arrow keys reach %s" % menu.get_item_text(target))
		key(KEY_ENTER)
		await settle(2)
		check(header(game)==entry[1] and game.report_panel.visible,"Enter opens %s by keyboard: %s" % [entry[1],header(game)])
	game.report_panel.hide()
	proved.append("ACC-267 Outbound desk, Ghost evidence and Finance desk menu entries have tooltips and open by keyboard")

# ---------------------------------------------------------------- Spanish

func spanish(game) -> void:
	var literal=RegEx.create_from_string("L\\.(?:t|f)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	for path in ["game/ui/finance_surface.gd","game/ui/campaign_progress_ui.gd","game/ui/report_dialogs.gd"]:
		var source: String=FileAccess.get_file_as_string("res://"+path)
		if path!="game/ui/finance_surface.gd": source=source.substr(source.find("Build 16B"))
		for found in literal.search_all(source):
			var text: String=found.get_string(1).replace("\\n","\n").replace("\\\"","\"")
			check(L.has_spanish(text),"%s: no Spanish for \"%s\"" % [path,text])
	for word in ["rush order","upgrade equipment","add a shift","labour minutes","labour cost","material cost","delivery minute","price","margin","payroll","carrying","service","bridge",
		"capital","operating","operating expense","capital spending","resale credit","operating expense per shift","on purchase","on dismantling the old machine","every minute after, as carrying",
		"at the start of every shift","as wages through the extra shift","when the work starts","repair","replace","buy","lease","second_shift","planned","proving","proven","reviewed",
		"owner","funds","equipment","operator","downtime","overtime","outsource","move_shift","renegotiate","subcontractor","open","closed","carried","quality","staffing","project","customer",
		"Finance desk","Delivered"]:
		check(L.has_spanish(word),"no Spanish for "+word)
	for text in dynamic:
		check(L.untranslated_parts(text).is_empty(),"model text without Spanish: %s %s" % [text,str(L.untranslated_parts(text))])
	L.select_locale("es")
	game.localise_toolbar()
	var menu: PopupMenu=game.game_menu.get_popup()
	check(menu.get_item_text(menu.get_item_index(14))=="Mesa de finanzas" and not menu.get_item_tooltip(menu.get_item_index(12)).is_empty() and menu.get_item_tooltip(menu.get_item_index(12))!=game.GAME_MENU_TIPS[12],"the menu entries and tooltips read in Spanish")
	game.finance_surface.open_desk()
	check(page(game).begins_with("MESA DE FINANZAS"),"the desk reads in Spanish: "+page(game).left(40))
	for show in [game.finance_surface.show_quotes,game.finance_surface.show_cash,game.finance_surface.show_capital,game.finance_surface.show_daily,game.finance_surface.show_review]:
		show.call()
		check(not page(game).is_empty() and not page(game).contains("Budget:") and not page(game).contains("Labour:") and not page(game).contains("Baseline (") ,"a desk page reads in Spanish: "+page(game).left(60))
	L.select_locale("en")
	game.localise_toolbar()
	proved.append("Spanish desk, menu tooltips and model messages")

# ---------------------------------------------------------------- ACC-288 small-window fit

func show_page(game, name: String) -> void:
	var surface=game.finance_surface
	match name:
		"desk": surface.open_desk()
		"quotes": surface.show_quotes()
		"actual": surface.show_actual(quoted_order)
		"cash": surface.show_cash()
		"statements": surface.show_statements()
		"capital": surface.show_capital()
		"daily": surface.show_daily()
		"actions": surface.show_actions()
		"review": surface.show_review()
	await settle(4)

func cut(button: Button) -> String:
	if button.size.x<button.get_combined_minimum_size().x-0.5: return "%s is narrower than its text" % button.text
	if button.size.y<button.get_combined_minimum_size().y-0.5: return "%s is shorter than its text" % button.text
	if button.text_overrun_behavior!=TextServer.OVERRUN_NO_TRIMMING and button.autowrap_mode==TextServer.AUTOWRAP_OFF:
		var style=button.get_theme_stylebox("normal")
		var width: float=button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x+style.get_margin(SIDE_LEFT)+style.get_margin(SIDE_RIGHT)
		if width>button.size.x+1: return "%s is truncated" % button.text
	return ""

## finance_surface_tests.gd:fit — the inventory_screen_tests.gd measure, through the rendered rects.
func fit(game, label: String) -> void:
	var view: Rect2=game.get_viewport_rect().grow(0.5)
	var panel: Control=game.report_panel
	var scroll: ScrollContainer=game.report_scroll
	var text: Label=game.report_text
	fitted+=1
	check(panel.visible,"%s: the clipboard is open" % label)
	check(view.encloses(panel.get_global_rect()),"%s: the clipboard stays on screen %s in %s" % [label,str(panel.get_global_rect()),str(view)])
	check(panel.get_global_rect().encloses(scroll.get_global_rect().grow(-0.5)),"%s: the page area stays inside the clipboard" % label)
	check(text.get_global_rect().end.x<=scroll.get_global_rect().end.x+1,"%s: the page text is not wider than its area" % label)
	check(text.get_visible_line_count()+text.lines_skipped==text.get_line_count() and text.size.y>=text.get_combined_minimum_size().y-0.5,"%s: every line of the page is laid out (%d of %d)" % [label,text.get_visible_line_count(),text.get_line_count()])
	check(text.text.length()>20 and text.get_line_count()>=1,"%s: the page has content: %s" % [label,text.text.left(40)])
	var title: Label=game.session_panels.report_header
	check(not title.text.is_empty() and panel.get_global_rect().grow(0.5).encloses(title.get_global_rect()) and title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x<=title.size.x+1,"%s: the page title %s fits the clipboard untrimmed" % [label,title.text])
	var area: Rect2=scroll.get_global_rect()
	check(area.size.x>=200 and area.size.y>=60,"%s: the page area is usable (%s)" % [label,str(area.size)])
	var shown: Array=game.report_links.get_children().filter(func(node): return node is Button and node.is_visible_in_tree())
	for button in shown:
		var problem: String=cut(button)
		check(problem.is_empty(),"%s: %s" % [label,problem])
		var rect: Rect2=button.get_global_rect()
		check(rect.position.x>=area.position.x-1 and rect.end.x<=area.end.x+1,"%s: %s stays inside the page area sideways %s in %s" % [label,button.text,str(rect),str(area)])
	if shown.is_empty(): return
	shown.back().grab_focus()
	await settle(3)
	var last: Rect2=shown.back().get_global_rect()
	check(last.position.y>=area.position.y-1 and last.end.y<=area.end.y+1,"%s: the last action is scrolled into view %s in %s" % [label,str(last),str(area)])
	scroll.scroll_vertical=0

## finance_surface_tests.gd:fit_pages
func fit_pages(game, pages: Array) -> void:
	var before: Vector2i=root.size
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.localise_toolbar()
		for window in FIT_WINDOWS:
			root.size=window
			await settle(3)
			for name in pages:
				await show_page(game,name)
				await fit(game,"%s %d×%d %s" % [name,window.x,window.y,locale])
	L.select_locale("en")
	game.localise_toolbar()
	root.size=before
	await settle(3)
	game.report_panel.hide()
