extends "res://game/ui/desk_page.gd"
## Epic #1519: the finance desk pages on what can cost the firm its cash. Opened from finance_surface.gd:open_desk.

const Late=preload("res://game/sim/late_payers.gd")
const Calendar=preload("res://game/sim/cash_calendar.gd")
const WageTax=preload("res://game/sim/wage_tax.gd")
const Losing=preload("res://game/sim/losing_order.gd")
const Insurance=preload("res://game/sim/insurance.gd")
const Foreign=preload("res://game/sim/foreign_order.gd")
const Purchases=preload("res://game/sim/small_purchases.gd")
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

# ---------------------------------------------------------------- the next six weeks (#1738)

const PAYMENT_NAMES={"wages":"wages","carrying":"machine and room costs","material":"material","new_material":"material for new orders","tax":"wage tax","team":"bonus and share","insurance":"insurance","purchases":"small purchases","purchases_back":"money back for small purchases","interest":"interest","bridge":"repaying the emergency funding","invoice":"invoices","order":"orders on the book","new":"new orders"}
var agreed_only: bool=false
var moved: String=""  ## the payment the owner looks at arriving later
var moved_weeks: int=0

func day_name(day: int) -> String:
	return L.f("week %d, day %d (shift %d)",[day/Calendar.WEEK+1,day%Calendar.WEEK+1,int(model().s.business.shift)+day])

func payment_name(row: Dictionary) -> String:
	if not row.has("order"): return L.t(PAYMENT_NAMES[row.kind])
	var job: Dictionary=model().s.jobs[row.order]
	return order_name(job) if job.has("customer") else L.f("Order %02d",[int(job.id)+1])

func bad_day_line(calendar: Dictionary) -> String:
	if calendar.bad<0: return L.f("No day ends below zero. The lowest is %s in %s.",[L.money(roundi(calendar.days[calendar.low].close)),day_name(calendar.low)])
	var missing: int=-roundi(calendar.days[calendar.low].close)
	return L.f("FIRST BAD DAY: %s ends at %s. At the worst, %s is missing: the wages of %d day(s).",[day_name(calendar.bad),L.money(roundi(calendar.days[calendar.bad].close)),L.money(missing),ceili(missing/maxf(1.0,calendar.wages))])

func show_calendar() -> void:
	begin("THE NEXT SIX WEEKS","calendar")
	var plain: Dictionary=Calendar.plan(model(),agreed_only)
	if plain.is_empty():
		back_links()
		finish([L.t("The calendar opens in a campaign or sandbox business.")])
		return
	var choices: Array=Calendar.movable(plain.rows)
	if not choices.any(func(row): return row.id==moved): moved=""
	var later: Dictionary=Calendar.plan(model(),agreed_only,moved,moved_weeks)
	var lines: Array=[L.t("A week has five working days and a day is one shift. The first day is the rest of today."),bad_day_line(plain)]
	var picked: Dictionary={}
	if not moved.is_empty():
		picked=choices.filter(func(row): return row.id==moved)[0]
		lines.append(L.f("If %s (%s) comes %d week(s) later: %s",[payment_name(picked),L.money(absi(int(picked.amount))),moved_weeks,bad_day_line(later)]))
	var names: Array=[L.t("Money in"),L.t("Money out"),L.t("Cash at the end")]
	if not picked.is_empty(): names.append(L.t("Cash with the delay"))
	var points: Array=[]
	for index in Calendar.WEEKS:
		var week: Dictionary=Calendar.week(plain,index)
		var values: Array=[week["in"],week.out,week.close]
		if not picked.is_empty(): values.append(Calendar.week(later,index).close)
		points.append({"label":L.f("Week %d",[index+1]),"values":values})
		lines.append(L.f("WEEK %d · in %s · out %s · cash at the end %s",[index+1,L.money(week["in"]),L.money(week.out),L.money(roundi(week.close))]))
		lines.append("  "+", ".join(week.kinds.keys().map(func(kind): return "%s %s" % [L.t(PAYMENT_NAMES[kind]),L.money(int(week.kinds[kind]))])))
	main.session_panels.add_chart(PageChart.cash(L.t("Money in and out for six weeks"),names,points))
	lines.append(L.t("New orders are a guess: the pace of your last shifts at today's prices.") if not agreed_only else L.t("Only money that is agreed is counted: no new orders."))
	link(L.t("Count new orders too") if agreed_only else L.t("Count only agreed money"),func():
		agreed_only=not agreed_only
		show_calendar())
	tax_lines(lines)
	lines.append(L.t("WHAT IF ONE PAYMENT COMES LATER? Pick it below; press again for one more week. Wages are not on the list: people are paid on the day."))
	for row in choices.slice(0,6):
		var id: String=row.id
		var weeks: int=moved_weeks%3+1 if id==moved else 1
		link(L.f("%s %s on %s: %d week(s) later",[payment_name(row),L.money(int(row.amount)),day_name(row.day),weeks]),func():
			moved=id
			moved_weeks=weeks
			show_calendar())
	if not moved.is_empty(): link(L.t("Nothing comes later"),func():
		moved=""
		show_calendar())
	back_links()
	finish(lines)

func tax_lines(lines: Array) -> void:
	var tax: Dictionary=WageTax.book(model())
	if tax.is_empty():
		if WageTax.available(model()): link(L.f("Pay a wage tax in this business: %d%% of the wages, every %d shifts",[WageTax.PERCENT,WageTax.PERIOD]),func(): act(WageTax.start(model()),show_calendar))
		return
	lines.append(L.f("WAGE TAX · %s so far · due in shift %d. The rate is invented for the game.",[L.money(WageTax.amount(model(),float(model().shift_finances().get("labor",0.0)))),int(tax.next)]))
	if not tax.delayed: link(L.f("Ask the tax office for one more week: costs %d%% more",[WageTax.DELAY_PERCENT]),func(): act(WageTax.delay(model()),show_calendar))

# ---------------------------------------------------------------- price and true cost (#1735)

func show_prices() -> void:
	begin("PRICE AND TRUE COST","prices")
	var rows: Array=Losing.offers(model())
	if rows.is_empty():
		back_links()
		finish([L.t("Offers from customers come in a campaign.")])
		return
	var lines: Array=[L.t("The true cost is the material and the order's share of a shift: its minutes at the busiest step, with the wages, machines and rooms of that time.")]
	main.session_panels.add_chart(PageChart.compare(L.t("Price and true cost"),[L.t("Price"),L.t("True cost")],rows.map(func(row): return {"name":row.name,"values":[row.price,row.total],"shown":[L.money(row.price),L.money(row.total)]}),-1))
	for row in rows:
		lines.append(L.f("%s · price %s · true cost %s (material %s, share of the shift %s) · left over %s",[row.name,L.money(row.price),L.money(row.total),L.money(row.material),L.money(row.share),L.money(row.price-row.total)]))
	var order: Dictionary=Losing.book(model())
	if order.get("status","")=="open":
		lines.append(L.f("A LARGE ORDER: %s offers %s for %d batches, all due in one shift. It is the largest sum on this page.",[Losing.CUSTOMER,L.money(int(order.price)),Losing.BATCHES]))
		lines.append(L.t("If machines would stand idle, only the material counts. If they are full, this order pushes better ones out."))
		link(L.f("Take the order of %s",[Losing.CUSTOMER]),func(): act(Losing.answer(model(),true),show_prices))
		link(L.f("Refuse the order of %s",[Losing.CUSTOMER]),func(): act(Losing.answer(model(),false),show_prices))
	elif not order.is_empty(): followed(order,lines)
	back_links()
	finish(lines)

func followed(order: Dictionary, lines: Array) -> void:
	if order.status=="refused":
		lines.append(L.f("WHO TOOK IT: %s, for %s. You refused.",[Losing.RIVAL,L.money(int(order.price))]))
		if int(order.told)==0: lines.append("  "+L.t("You will hear more next shift."))
		for text in Losing.story(model(),order).slice(0,int(order.told)): lines.append("  "+L.dynamic(text))
		return
	lines.append(L.f("WHO TOOK IT: you, for %s.",[L.money(int(order.price))]))
	if not order.has("jobs"):
		lines.append("  "+L.t("The work starts next shift."))
		return
	var jobs: Array=order.jobs.map(func(id): return model().s.jobs[id])
	var paid: int=jobs.reduce(func(sum,job): return sum+(int(job.price) if job.has("paid_at") else 0),0)
	lines.append("  "+L.f("%d of %d batches delivered · %s received · the work costs %s",[jobs.filter(func(job): return job.status=="Delivered").size(),jobs.size(),L.money(paid),L.money(int(order.cost))]))
	if order.has("after"): lines.append("  "+L.f("Orders on time: %d the shift before, %d in the shift with the large order.",[int(order.before),int(order.after)]))

# ---------------------------------------------------------------- insurance (#1741)

const KIND_NAMES={"fire":"Fire","claim":"A claim after an accident","machine":"A wrecked machine","theft":"Theft"}
var decade: int=0  ## which ten years the comparison shows

func show_cover() -> void:
	begin("INSURANCE","cover")
	if not Insurance.available(model()):
		back_links()
		finish([L.t("Insurance is for a campaign or sandbox business.")])
		return
	var book: Dictionary=Insurance.book(model())
	var covers: Array=book.get("covers",[])
	var lines: Array=[L.t("The insurer pays what is above your own share, up to a limit. Your share always stays with you. All figures are invented.")]
	if book.is_empty(): lines.append(L.t("No rare loss happens until you decide. After your first choice they can come in any shift."))
	for kind in Insurance.KINDS:
		var terms: Dictionary=Insurance.KINDS[kind]
		var covered: bool=kind in covers
		lines.append(L.f("%s · one loss costs %s · %d%% likely in a year · %s",[L.t(KIND_NAMES[kind]),L.money(terms.loss),terms.percent,L.t("covered") if covered else L.t("not covered")]))
		lines.append("  "+L.f("Cover: %s a shift · you keep %s · the insurer pays at most %s",[L.money(terms.premium),L.money(terms.loss-Insurance.pays(kind)),L.money(terms.limit)]))
		lines.append("  "+(L.t("One such loss would END THE FIRM: it is more than your cash and open invoices.") if Insurance.ends_firm(model(),kind,covered) else L.t("The firm would survive one such loss.")))
		var chosen: String=kind
		link(L.f("End the cover: %s" if covered else "Insure: %s",[L.t(KIND_NAMES[kind])]),func(): act(Insurance.toggle(model(),chosen),show_cover))
	if book.is_empty(): link(L.t("Carry every risk alone"),func(): act(Insurance.open(model()),show_cover))
	if not book.get("log",[]).is_empty(): lines.append(L.t("WHAT HAPPENED"))
	for row in book.get("log",[]).slice(-6): lines.append("  "+L.f("Shift %d · %s · cost %s · the insurer paid %s",[int(row[0]),L.t(KIND_NAMES[row[1]]),L.money(int(row[2])),L.money(int(row[3]))]))
	compare_years(covers,lines)
	back_links()
	finish(lines)

func compare_years(covers: Array, lines: Array) -> void:
	var tried: Array=covers if not covers.is_empty() else Insurance.KINDS.keys()
	var years: Dictionary=Insurance.ten_years(1000+decade,tried)
	var points: Array=[]
	var sums: Array=[0,0]
	for year in Insurance.YEARS:
		sums[0]+=years.without[year]
		sums[1]+=years.with[year]
		points.append({"label":str(year+1),"values":sums.duplicate()})
	main.session_panels.add_chart(PageChart.cash(L.t("What ten years cost, added up"),[L.t("Without cover"),L.t("With cover")],points))
	lines.append(L.f("TEN EXAMPLE YEARS with %s: the same losses, with and without cover.",[L.t("your covers") if not covers.is_empty() else L.t("every cover")]))
	lines.append("  "+L.f("Without cover: %s in all, %s in the worst year. With cover: %s in all, %s in the worst year.",[L.money(sums[0]),L.money(years.without.max()),L.money(sums[1]),L.money(years.with.max())]))
	lines.append("  "+L.f("%d quiet year(s). %s",[years.quiet,", ".join(years.events.map(func(event): return L.f("year %d: %s",[event[0]+1,L.t(KIND_NAMES[event[1]])]))) if not years.events.is_empty() else L.t("Nothing happened.")]))
	link(L.t("Show ten other years"),func():
		decade+=1
		show_cover())

# ---------------------------------------------------------------- an order in another currency (#1747)

const WAY_NAMES={"firm":"You carry the risk: the price is in crowns","half":"Half each: half in crowns, half in dollars","customer":"The customer carries the risk: the price is in dollars"}
const WAY_SHORT={"firm":"You","half":"Half each","customer":"Customer"}

func show_abroad() -> void:
	begin("AN ORDER FROM ABROAD","abroad")
	var order: Dictionary=Foreign.book(model())
	var lines: Array=[]
	if order.is_empty() and not Foreign.offered(model()):
		back_links()
		finish([L.f("An order from abroad can come in a campaign from shift %d to shift %d. After that %s has the customer.",[Foreign.FIRST_SHIFT,Foreign.LAST_SHIFT,Foreign.RIVAL])])
		return
	var now: float=Foreign.rate_now(model())
	var first: int=maxi(1,int(model().s.business.shift)-7)
	var rates: Array=range(first,int(model().s.business.shift)+1).map(func(shift): return Foreign.rate_at(model(),shift))
	if order.is_empty():
		lines.append(L.f("%s would buy two units for %s crowns and pays two shifts after delivery. A crown is worth %s dollars today; nobody knows what it is worth then.",[Foreign.CUSTOMER,L.number(Foreign.CROWNS),L.num(now)]))
		lines.append(L.f("%s, a rival in that country, is paid in crowns and has no such risk. Whoever carries less risk gets a lower price.",[Foreign.RIVAL]))
		ways(lines,L.t("What the order brings you if the crown moves"),now,Foreign.TRIES)
		for way in Foreign.WAYS:
			var chosen: String=way
			link(L.f("Sign: %s",[L.t(WAY_NAMES[way])]),func(): act(Foreign.sign_order(model(),chosen),show_abroad))
	else:
		lines.append(L.f("SIGNED in shift %d at %s: %s",[int(order.shift),L.num(order.rate),L.t(WAY_NAMES[order.way])]))
		if int(order.job)<0: lines.append(L.t("The work starts next shift."))
		elif model().s.jobs[order.job].has("returned_at"): lines.append(L.t("The goods came back, so the order brought in nothing."))
		elif model().s.jobs[order.job].has("shipments"): lines.append(L.t("It is sent in parts, and each part is paid at the rate of the signature."))
		elif float(order.paid_rate)>0.0: settled(order,lines)
		else:
			var job: Dictionary=model().s.jobs[order.job]
			deducted(order,int(job.price),lines)
			lines.append(L.f("%s · agreed %s · today it is worth %s, at %s for a crown",[order_name(job),L.money(int(job.price)),L.money(Foreign.worth(int(job.price),order.way,order.rate,now)),L.num(now)]))
			lines.append(L.f("  Paid at minute %d, now minute %d.",[int(job.payment_due),int(model().s.minute)]) if job.has("payment_due") else L.t("  It is not delivered yet."))
	main.session_panels.add_chart(PageChart.readings(L.t("Dollars for 100 crowns, shift by shift"),rates.map(func(rate): return rate*100.0)))
	lines.append(L.f("Rate, shift %d to %d: %s dollars for a crown. Country, firms and rates are invented.",[first,int(model().s.business.shift)," · ".join(rates.map(func(rate): return L.num(rate)))]))
	back_links()
	finish(lines)

## What each way brings at a few rates, as a chart and in words.
func ways(lines: Array, heading_text: String, signed_at: float, moves: Array) -> void:
	var names: Array=Foreign.WAYS.keys().map(func(way): return L.t(WAY_SHORT[way]))
	var rows: Array=[]
	lines.append(heading_text)
	for move in moves:
		var values: Array=Foreign.WAYS.keys().map(func(way): return Foreign.worth(Foreign.price(way,signed_at),way,signed_at,signed_at*(100+move)/100.0))
		var label: String=L.t("The crown stays the same") if move==0 else (L.f("The crown falls by %d%%",[-move]) if move<0 else L.f("The crown rises by %d%%",[move]))
		rows.append({"name":label,"values":values,"shown":values.map(func(value): return L.money(value))})
		lines.append("  %s · %s" % [label," · ".join(range(names.size()).map(func(index): return "%s %s" % [names[index],L.money(values[index])]))])
	main.session_panels.add_chart(PageChart.compare(heading_text,names,rows,-1))

func deducted(order: Dictionary, billed: int, lines: Array) -> void:
	var signed: int=Foreign.price(order.way,order.rate)
	if billed<signed: lines.append(L.f("You signed for %s. The invoice is for %s, because the order came late or its date was moved.",[L.money(signed),L.money(billed)]))

func settled(order: Dictionary, lines: Array) -> void:
	deducted(order,int(order.agreed),lines)
	lines.append(L.f("PAID at %s for a crown: %s. At the rate of the signature it would have been %s.",[L.num(order.paid_rate),L.money(int(model().s.jobs[order.job].price)),L.money(int(order.agreed))]))
	lines.append(L.t("The three ways at the rate that came, for the same delivery:"))
	for way in Foreign.WAYS:
		lines.append("  "+L.f("%s: %s",[L.t(WAY_NAMES[way]),L.money(Foreign.worth(Foreign.billed(order,way,int(order.agreed)),way,order.rate,order.paid_rate))])+(" "+L.t("(your choice)") if way==order.way else ""))
	lines.append(L.t("A good result does not prove a good choice: the rate could have gone the other way."))

# ---------------------------------------------------------------- small purchases and three duties (#1744)

const PURCHASE_DRAFT="Draft: nobody who does this work has reviewed it. Fictional game rules, not legal or professional advice."
const ITEM_NAMES={"gloves":"Gloves","tape":"Tape","oil":"Cutting oil","fuel":"Fuel","cleaning":"Cleaning supplies","bits":"Drill bits"}
const DUTY_NAMES={"order":"Ordering","receive":"Receiving","pay":"Paying"}
## What one person can still do with the duties they hold.
const GAPS={"order,receive,pay":"can pay for something that never came, and no other person would see it.","order,pay":"can order at any price and pay it.",
	"receive,pay":"can sign for more than came and pay it.","order,receive":"can order something for themselves and sign that it came."}
var slips_back: int=0  ## how many shifts before the newest the slips on the page are

func duty_holder(who: String) -> String:
	return L.t("You") if who.is_empty() else who

func show_purchases() -> void:
	begin("SMALL PURCHASES","purchases")
	var book: Dictionary=Purchases.book(model())
	var lines: Array=[L.t(PURCHASE_DRAFT)]
	if book.is_empty():
		lines.append(L.t("Gloves, tape, oil: small sums that nobody looks at. In a small firm one person orders, receives and pays them."))
		if Purchases.available(model()):
			lines.append(L.t("Open the book, and about $230 a shift goes through it. You cannot close it again. Figures and people's reasons are invented."))
			link(L.t("Open a book of small purchases"),func(): act(Purchases.start(model()),show_purchases))
		else: lines.append(L.t("The book is for a campaign or sandbox business."))
		back_links()
		finish(lines)
		return
	if book.end!="": purchases_end(book,lines)
	slips(book,lines)
	if book.compared: compared(lines)
	elif not book.rows.is_empty(): link(L.t("Compare order, delivery note and payment"),func(): act(Purchases.compare(model()),show_purchases))
	questions(book,lines)
	duties(lines)
	back_links()
	finish(lines)

func slips(book: Dictionary, lines: Array) -> void:
	if book.rows.is_empty():
		lines.append(L.t("The first slips come next shift."))
		return
	var kinds: int=Purchases.ITEMS.size()
	var shifts: int=book.rows.size()/kinds
	slips_back=slips_back%shifts
	var from: int=(shifts-1-slips_back)*kinds
	lines.append(L.f("SLIPS OF SHIFT %d · order · delivery note · payment",[int(book.rows[from][0])]))
	for row in book.rows.slice(from,from+kinds):
		lines.append("  "+L.f("%s · %s · %s · %s · paid by %s",[L.t(ITEM_NAMES[row[1]]),L.money(int(row[2])),L.money(int(row[3])),L.money(int(row[4])),duty_holder(row[5])]))
	if shifts>1: link(L.t("Slips of another shift"),func():
		slips_back+=1
		show_purchases())

func compared(lines: Array) -> void:
	lines.append(L.f("SIDE BY SIDE, the last %d shifts: payment against order",[Purchases.book(model()).rows.size()/Purchases.ITEMS.size()]))
	for row in Purchases.sums(model()):
		lines.append("  "+L.f("%s · %d of %d too dear · %d too cheap · together %s",[L.t(ITEM_NAMES[row.item]),row.up,row.slips,row.down,L.signed_money(row.net)])+(" · "+L.t("ALWAYS ONE WAY") if Purchases.one_sided(row) else ""))
	lines.append(L.t("Honest mistakes go both ways. One that always goes the same way has a reason, and it need not be a person."))

func questions(book: Dictionary, lines: Array) -> void:
	if book.accused and book.end=="": lines.append(L.f("You accused %s in front of the crew. There is still no answer to where the money went.",[book.person]))
	if not Purchases.open_question(model()): return
	if not book.asked: link(L.t("Ask the supplier for its copy"),func(): act(Purchases.ask_supplier(model()),show_purchases))
	else: lines.append(L.t("The supplier's copy shows the price of the order. The difference arose in the firm."))
	if not Purchases.can_talk(model()): return
	lines.append(L.f("THE TALK: %s had these papers in hand. That is a reason to ask, not a proof.",[book.person]))
	link(L.f("Ask %s alone how the slips came about",[book.person]),func(): act(Purchases.talk(model(),"ask"),show_purchases))
	link(L.f("Accuse %s in front of the crew",[book.person]),func(): act(Purchases.talk(model(),"accuse"),show_purchases))

func purchases_end(book: Dictionary, lines: Array) -> void:
	var shifts: int=maxi(1,int(book.ended)-int(book.since))
	lines.append(L.f("WHAT IT WAS, after %d shifts: %s in all. In a game year of %d shifts it would have been about %s.",[shifts,L.money(int(book.extra)),Purchases.YEAR,L.money(roundi(int(book.extra)*Purchases.YEAR/float(shifts)))]))
	match book.end:
		"told":
			lines.append("  "+L.f("%s took it. A wage that came nine days late was there first.",[book.person]))
			lines.append("  "+L.t("Both are true: it was wrong, and the firm had a part in it. A wage on time and a word in private cost less than a theft."))
		"credited":
			lines.append("  "+L.f("A new price list of the supplier. %s did nothing wrong.",[book.person]) if int(book.held)>0 else L.t("A new price list of the supplier. Nobody in the firm did anything wrong."))
			if book.accused: lines.append("  "+L.t("The crew remembers the accusation longer than the sum."))
		"silent": lines.append("  "+L.f("It stopped after you accused %s. The money did not come back, and you do not know why it happened.",[book.person]))
	if book.end!="silent": lines.append("  "+L.f("Paid back: %s. Still open: %s.",[L.money(int(book.back)),L.money(int(book.owed))]))

func duties(lines: Array) -> void:
	lines.append(L.f("THREE DUTIES · each further person costs %s a shift",[L.money(Purchases.HANDOVER)]))
	var choices: Array=[""]+Purchases.people(model())
	for duty in Purchases.DUTIES:
		var chosen: String=duty
		var who: String=Purchases.holder(model(),duty)
		var next: String=choices[(choices.find(who)+1)%choices.size()]
		lines.append("  %s: %s" % [L.t(DUTY_NAMES[duty]),duty_holder(who)])
		link(L.f("%s: give it to %s",[L.t(DUTY_NAMES[duty]),duty_holder(next)]),func(): act(Purchases.give(model(),chosen,next),show_purchases))
	lines.append(L.t("WHAT CAN STILL GO WRONG"))
	for who in Purchases.holders(model()):
		var held: String=",".join(Purchases.duties_of(model(),who))
		if held not in GAPS: continue
		lines.append("  "+(L.t("You do more than one duty yourself: nobody sees your own mistakes.") if who.is_empty() else L.f("%s %s",[who,L.t(GAPS[held])])))
	if Purchases.holders(model()).size()==Purchases.DUTIES.size(): lines.append("  "+L.t("Nobody can do it alone. Two together still can, so compare the papers now and then."))
