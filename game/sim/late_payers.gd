extends RefCounted
## #1732: some customers do not pay on the due minute, each for a reason of its own: careless (the invoice lies under a
## pile), in trouble (no money now) or testing (it could pay and waits to see what you do). The owner sees only what they
## say, and chooses the tone, the moment and the terms. Every step can cost goodwill, which moves the customer's next price
## (crew_wellbeing.gd:customer_standing). The state is on the order (`overdue`) and in business.goodwill. Authored numbers.
## Limit: an order billed by shipment always pays on time; widen when shipments carry terms of their own.
const Draws=preload("res://game/sim/draws.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Units=preload("res://game/sim/units.gd")
const FIRST_SHIFT=3
const LATE_CHANCE=0.4
const REASONS=["careless","trouble","testing"]
## Minutes after the due minute at which the money comes when nobody does anything.
const ALONE={"careless":220,"testing":440,"trouble":660}
const STEPS=["friendly","firm","ask","plan","stop","resume"]
## step -> reason -> [minutes until the money comes (-1: no change), goodwill]. "plan" has a schedule of its own.
const EFFECT={
	"friendly":{"careless":[20,0],"trouble":[-1,0],"testing":[-1,0]},
	"firm":{"careless":[20,-1],"trouble":[-1,-1],"testing":[40,0]},
	"ask":{"careless":[20,0],"trouble":[-1,0],"testing":[-1,0]},
	"plan":{"careless":[-1,0],"trouble":[-1,1],"testing":[-1,0]},
	"stop":{"careless":[20,-2],"trouble":[-1,-2],"testing":[20,-1]}}
const REPLIES={
	"friendly":{"careless":"\"Sorry, your invoice lay under a pile. The money is on its way.\"","trouble":"\"We know. We cannot pay all of it now.\"","testing":"\"Of course. You will have it within the hour.\""},
	"firm":{"careless":"\"We only forgot. You could have asked. The money is on its way.\"","trouble":"\"A hard letter does not fill our account.\"","testing":"\"All right. You will have it today.\""},
	"ask":{"careless":"\"What would help? Nothing, we forgot it. We are paying now.\"","trouble":"\"Our largest customer has not paid us. In parts we could manage it.\"","testing":"\"Nothing is wrong. You are the only one who asks.\""},
	"plan":{"careless":"\"Three parts? Very kind. We accept.\"","trouble":"\"Thank you. That we can keep.\"","testing":"\"Three parts, certainly.\""},
	"stop":{"careless":"\"You stop our work over a forgotten letter? The money is on its way.\"","trouble":"\"Then we cannot finish our own order, and cannot pay you either.\"","testing":"\"We need those parts. The money is on its way.\""}}
## After a step the customer gets this long to answer before the next one.
const ANSWER_MINUTES=30
## A firm letter sooner than this after the due minute costs goodwill of its own.
const SOON=60
const PROMISE_MINUTES=60
const PARTS=3
const FIRST_PART=20
const PART_MINUTES=110
const GOODWILL=3

static func applies(model, job: Dictionary) -> bool:
	return model.is_business() and not str(job.get("customer","")).is_empty() and not job.has("market") and not job.has("foreign") \
		and not model.s.business.has("authored_day") and not model.s.get("casual_factory",false) and int(model.s.business.get("shift",1))>=FIRST_SHIFT

## The run's own seed, so that a reload meets the same customers.
static func run_seed(model) -> int:
	return int(model.s.get("class_seed",model.s.get("business",{}).get("shift_problem",{}).get("seed",1)))

## Why this customer would pay this order late; "" when it pays on the due minute.
static func reason_for(model, job: Dictionary) -> String:
	if not applies(model,job): return ""
	var who: String="%s:%d" % [job.customer,int(job.id)]
	if not Draws.chance(LATE_CHANCE,run_seed(model),"late_payer",who,0): return ""
	var reason: String=REASONS[int(Draws.unit(run_seed(model),"late_reason",who,0)*REASONS.size())]
	return "" if reason=="careless" and job.has("courtesy_note") else reason

static func is_late(job: Dictionary) -> bool:
	return job.has("overdue") and not job.has("paid_at") and not job.has("returned_at")

static func late_orders(model) -> Array:
	return model.live_jobs().filter(is_late)

## What an instalment plan has brought in so far, in dollars.
static func part_paid(job: Dictionary) -> int:
	var total: int=0
	for part in job.get("overdue",{}).get("parts",[]): if part[2]: total+=int(part[1])
	return total

static func owed(job: Dictionary) -> int:
	return int(job.price)-part_paid(job)

## When this order's open invoice is expected: [[minute, dollars]]. Empty for a late customer that has named no date.
static func receipts(job: Dictionary, now: int) -> Array:
	if not is_late(job): return [[int(job.payment_due),int(job.price)]]
	var late: Dictionary=job.overdue
	var rows: Array=late.parts.filter(func(part): return not part[2]).map(func(part): return [int(part[0]),int(part[1])])
	var rest: int=owed(job)-rows.reduce(func(sum,row): return sum+row[1],0)
	if int(late.promised)>now and rest>0: rows.append([int(late.promised),rest])
	return rows

static func goodwill(model, customer: String) -> int:
	return int(model.s.get("business",{}).get("goodwill",{}).get(customer,0))

static func add_goodwill(model, job: Dictionary, change: int) -> void:
	job.overdue.goodwill=int(job.overdue.goodwill)+change_goodwill(model,job.customer,change)

## Returns the change that was still possible.
static func change_goodwill(model, customer: String, change: int) -> int:
	if change==0: return 0
	var book: Dictionary=model.s.business.get_or_add("goodwill",{})
	var before: int=int(book.get(customer,0))
	book[customer]=clampi(before+change,-GOODWILL,GOODWILL)
	return int(book[customer])-before

## Asked each minute from the due minute on: true while the money has not come. Collects the instalments that are due.
static func holds(model, job: Dictionary) -> bool:
	var now: int=int(model.s.minute)
	if not job.has("overdue"):
		var reason: String=reason_for(model,job)
		if reason.is_empty(): return false
		job.overdue={"reason":reason,"since":now,"pays_at":now+int(ALONE[reason]),"promised":-1,"next_at":now,"known":false,"stopped":false,"goodwill":0,"steps":[],"parts":[]}
		model.log_event("%s has not paid order %02d. %s was due now." % [job.customer,int(job.id)+1,model.dollars(int(job.price))],{"order":int(job.id)})
		return true
	var late: Dictionary=job.overdue
	for index in late.parts.size():
		var part: Array=late.parts[index]
		if part[2] or now<int(part[0]): continue
		part[2]=true
		model.s.finance.receivables-=int(part[1])
		model.s.finance.collected+=int(part[1])
		Ledger.move(model,int(part[1]),"cash","receivables","collect","order:%d:part%d" % [int(job.id),index+1])
		model.trace_order(job,"Customer paid %s, one part of the invoice." % model.dollars(int(part[1])))
	if now<int(late.pays_at):
		if now==int(late.promised): model.log_event("%s has not kept the date it promised for order %02d." % [job.customer,int(job.id)+1],{"order":int(job.id)})
		return true
	model.log_event("%s has paid order %02d, %d minutes late." % [job.customer,int(job.id)+1,now-int(job.payment_due)],{"order":int(job.id)})
	return false

## New work for a customer waits while a stop is on and its invoice is open.
static func stopped(model, job: Dictionary) -> bool:
	if not model.s.get("business",{}).has("credit_stop") or not job.has("customer"): return false
	return late_orders(model).any(func(other): return other.customer==job.customer and other.overdue.stopped)

static func can(model, job: Dictionary, step: String) -> bool:
	if not is_late(job) or step not in STEPS: return false
	if step=="resume": return job.overdue.stopped
	if int(model.s.minute)<int(job.overdue.next_at): return false
	if step=="stop": return not job.overdue.stopped
	# Once a schedule is agreed there is nothing to remind of until the date it names has passed.
	if int(job.overdue.promised)>int(model.s.minute): return false
	return step!="plan" or not job.overdue.steps.any(func(row): return row[1]=="plan")

static func take(model, id: int, step: String) -> String:
	if id<0 or id>=model.s.jobs.size() or not is_late(model.s.jobs[id]): return "This customer owes nothing that is late."
	var job: Dictionary=model.s.jobs[id]
	if not can(model,job,step): return "Give %s time to answer first." % job.customer
	var late: Dictionary=job.overdue
	var now: int=int(model.s.minute)
	if step=="resume":
		late.stopped=false
		late.steps.append([now,step])
		return "You work for %s again." % job.customer
	var effect: Array=EFFECT[step][late.reason]
	var change: int=int(effect[1])
	if step=="firm" and now<int(late.since)+SOON: change-=1
	add_goodwill(model,job,change)
	late.next_at=now+ANSWER_MINUTES
	late.steps.append([now,step])
	if int(effect[0])>=0:
		late.pays_at=mini(int(late.pays_at),now+int(effect[0]))
		late.promised=late.pays_at
	elif step=="friendly" and late.reason=="testing": late.promised=now+PROMISE_MINUTES
	match step:
		"ask": late.known=true
		"stop":
			late.stopped=true
			model.s.business.credit_stop=true
		"plan":
			var part: int=owed(job)/PARTS
			late.parts=[[now+FIRST_PART,part,false]]
			late.pays_at=now+FIRST_PART+(PARTS-1)*PART_MINUTES
			late.promised=late.pays_at
			# A customer that only tests you pays the first part and then waits again.
			if late.reason=="testing": late.pays_at=int(late.since)+maxi(int(ALONE.testing),now-int(late.since)+PARTS*PART_MINUTES)
			else: late.parts.append([now+FIRST_PART+PART_MINUTES,part,false])
	var said: String="%s answers: %s" % [job.customer,REPLIES[step][late.reason]]
	model.trace_order(job,said)
	return said

## A friendly note before the due minute: one for each invoice. It helps whoever would have forgotten.
static func can_note(model, job: Dictionary) -> bool:
	return applies(model,job) and job.has("payment_due") and not job.has("paid_at") and not job.has("returned_at") and not job.has("overdue") \
		and not job.has("courtesy_note") and int(model.s.minute)<int(job.payment_due)

static func note(model, id: int) -> String:
	if id<0 or id>=model.s.jobs.size() or not can_note(model,model.s.jobs[id]): return "A note helps only before the money is due, and once."
	model.s.jobs[id].courtesy_note=int(model.s.minute)
	return "%s knows the date and the amount." % model.s.jobs[id].customer

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary: return false
	var book=business.get("goodwill",{})
	if not book is Dictionary or not business.get("credit_stop",true) is bool: return false
	for customer in book: if not customer is String or not Units.whole(book[customer],-GOODWILL,GOODWILL): return false
	for job in state.get("jobs",[]):
		if job.has("courtesy_note") and not Units.whole(job.courtesy_note,0,int(state.minute)): return false
		if not job.has("overdue"): continue
		var late=job.overdue
		if not state.has("finance") or not job.has("payment_due") or not job.get("customer") is String or not late is Dictionary or late.get("reason") not in REASONS: return false
		for field in ["since","pays_at","next_at"]: if not Units.whole(late.get(field),0,2147483647): return false
		if not Units.whole(late.get("promised"),-1,2147483647) or not Units.whole(late.get("goodwill"),-2*GOODWILL,2*GOODWILL): return false
		if not late.get("known") is bool or not late.get("stopped") is bool or not late.get("steps") is Array or not late.get("parts") is Array or late.parts.size()>=PARTS: return false
		if not late.steps.all(func(row): return row is Array and row.size()==2 and Units.whole(row[0],0,int(state.minute)) and row[1] in STEPS): return false
		var parts: int=0
		for part in late.parts:
			if not part is Array or part.size()!=3 or not Units.whole(part[0],0,2147483647) or not Units.whole(part[1],0,int(job.price)) or not part[2] is bool: return false
			parts+=int(part[1])
		if parts>int(job.price): return false
	return true
