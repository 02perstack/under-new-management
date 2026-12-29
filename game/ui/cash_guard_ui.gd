extends "res://game/ui/desk_page.gd"
## Epic #1519: the finance desk pages on what can cost the firm its cash. Opened from finance_surface.gd:open_desk.

const Late=preload("res://game/sim/late_payers.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")

var back: Callable
var late_order: int=-1  ## the late order the page is about

func desk_title() -> String:
	return "FINANCE DESK"

func back_links() -> void:
	link(L.t("Finance desk"),back).set_meta("way_back",true)

func order_name(job: Dictionary) -> String:
	return L.f("Order %02d · %s",[int(job.id)+1,job.customer])

# ---------------------------------------------------------------- late customers (#1732)

const STEP_LABELS={"friendly":"Send a friendly reminder","firm":"Send a firm letter","ask":"Visit and ask what would help","plan":"Offer three instalments","stop":"Stop new work until it pays","resume":"Start new work again"}
const REASON_TEXT={"careless":"It forgot the invoice.","trouble":"It has no money now.","testing":"It could pay, and waits to see what you do."}

func late_line() -> String:
	var orders: Array=Late.late_orders(model())
	return L.f("Late payments: %d · %s missing",[orders.size(),L.money(orders.reduce(func(sum,job): return sum+Late.owed(job),0))])

func show_late() -> void:
	begin("LATE CUSTOMERS","late")
	var orders: Array=Late.late_orders(model())
	var lines: Array=[L.t("Some customers do not pay on the day. You hear what they say, not why. Choose the tone, the moment and the terms.")]
	if orders.is_empty(): lines.append(L.t("No customer is late now."))
	else:
		lines.append(late_line())
		var at: int=maxi(orders.find_custom(func(job): return int(job.id)==late_order),0)
		var job: Dictionary=orders[at]
		late_order=int(job.id)
		late_detail(job,lines)
		for step in Late.STEPS:
			var chosen: String=step
			if Late.can(model(),job,step): link(L.t(STEP_LABELS[step]),func(): act(Late.take(model(),late_order,chosen),show_late))
		if orders.size()>1: link(L.f("Next late customer: %s",order_name(orders[(at+1)%orders.size()])),func():
			late_order=int(orders[(at+1)%orders.size()].id)
			show_late())
	var early: Array=model().live_jobs().filter(func(job): return Late.can_note(model(),job))
	if not early.is_empty(): lines.append(L.t("NOT DUE YET: a short note before the date helps whoever would forget."))
	for job in early.slice(0,4):
		var id: int=int(job.id)
		lines.append(L.f("  %s · %s due at minute %d",[order_name(job),L.money(int(job.price)),int(job.payment_due)]))
		link(L.f("Send a note before the date: %s",order_name(job)),func(): act(Late.note(model(),id),show_late))
	var past: Array=model().s.jobs.filter(func(job): return job.has("overdue") and job.has("paid_at"))
	if not past.is_empty(): lines.append(L.t("PAID LATE"))
	for job in past.slice(-6):
		lines.append(L.f("  %s · %s came %d minutes late · goodwill %+d",[order_name(job),L.money(int(job.price)),int(job.paid_at)-int(job.payment_due),int(job.overdue.goodwill)]))
	back_links()
	finish(lines)

func late_detail(job: Dictionary, lines: Array) -> void:
	var late: Dictionary=job.overdue
	var now: int=int(model().s.minute)
	var missing: int=Late.owed(job)
	lines.append(L.f("%s · %s missing · due at minute %d, now minute %d",[order_name(job),L.money(missing),int(job.payment_due),now]))
	if not late.steps.is_empty() and late.steps.back()[1]!="resume": lines.append("  "+L.t(Late.REPLIES[late.steps.back()[1]][late.reason]))
	if late.known: lines.append("  "+L.f("What you found out: %s",L.t(REASON_TEXT[late.reason])))
	if not late.parts.is_empty(): lines.append("  "+L.f("Instalments: %s of %s is in.",[L.money(Late.part_paid(job)),L.money(int(job.price))]))
	if int(late.promised)>now: lines.append("  "+L.f("It promised the money for minute %d.",int(late.promised)))
	elif int(late.promised)>=0: lines.append("  "+L.t("It did not keep the date it promised."))
	if now<int(late.next_at): lines.append("  "+L.f("Give it until minute %d to answer.",int(late.next_at)))
	if late.stopped: lines.append("  "+L.t("New work for this customer waits."))
	# The cash forecast holds only money with a date, so what has none is shown as the gap it leaves.
	var close: int=roundi(float(CashOutlook.forecast(model()).close))
	var dated: int=Late.receipts(job,now).reduce(func(sum,row): return sum+row[1],0)
	lines.append(L.f("CASH · in the till %s · forecast at the end of the shift %s · without a date %s",[L.money(int(model().s.cash)),L.money(close),L.money(missing-dated)]))
	lines.append(L.f("RELATIONSHIP · goodwill %+d of %d · it changes the price of the next offer by %+d%%",[Late.goodwill(model(),job.customer),Late.GOODWILL,Late.goodwill(model(),job.customer)*model().Wellbeing.GOODWILL_PERCENT]))
	lines.append("  "+L.dynamic(model().customer_relationship_line(job.customer)))
