extends RefCounted
## #1747: one order from another country, priced in its currency. The rate moves every shift until the customer pays, two
## shifts after delivery, and the owner chooses beforehand who carries that risk: the firm, both sides by half, or the
## customer. Who carries less gets a lower price. Countries, firms, currency and rates are invented.
## Limit: one such order in a business, and one that is sent in several shipments is paid at the rate of the signature.
const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const CUSTOMER="Lindqvist Marin"
const RIVAL="Halvorsen Verk"
const FIRST_SHIFT=2
const LAST_SHIFT=8  ## after this the rival has the customer
const CROWNS=3400
const RATE=0.5  ## dollars for a crown in the first shift
const MOVE=0.07  ## the largest change in one shift
const TERM=440
## way -> [percent of the price, the part of it that follows the rate]
const WAYS={"firm":[100,1.0],"half":[98,0.5],"customer":[96,0.0]}
const TRIES=[-15,0,15]

static func book(model) -> Dictionary:
	return model.s.get("business",{}).get("abroad",{})

## The rate of a shift follows from the run alone, so a reload meets the same one.
static func rate_at(model, shift: int) -> float:
	var rate: float=RATE
	for step in range(FIRST_SHIFT,shift+1): rate*=1.0+MOVE*(2.0*Draws.unit(model.LatePayers.run_seed(model),"exchange_rate","crown",step)-1.0)
	return snappedf(rate,0.001)

static func rate_now(model) -> float:
	return rate_at(model,int(model.s.business.shift))

static func offered(model) -> bool:
	return model.is_campaign() and not model.s.business.has("authored_day") and book(model).is_empty() and int(model.s.business.shift)>=FIRST_SHIFT and int(model.s.business.shift)<=LAST_SHIFT

## What `dollars` agreed at the rate `then` are worth when the customer pays at the rate `now`.
static func worth(dollars: int, way: String, then: float, now: float) -> int:
	return roundi(dollars*(1.0+WAYS[way][1]*(now/then-1.0)))

static func price(way: String, rate: float) -> int:
	return roundi(CROWNS*rate*WAYS[way][0]/100.0)

## What a way would have billed when the chosen one billed `amount`: a late order or a moved date cuts all three alike.
static func billed(order: Dictionary, way: String, amount: int) -> int:
	return roundi(price(way,order.rate)*amount/float(price(order.way,order.rate)))

static func sign_order(model, way: String) -> String:
	if not offered(model) or way not in WAYS: return "There is no order from abroad to sign."
	model.s.business.abroad={"way":way,"rate":rate_now(model),"shift":int(model.s.business.shift),"job":-1,"paid_rate":0.0}
	return "Signed. The order of %s starts next shift." % CUSTOMER

static func next_shift(model) -> void:
	var business: Dictionary=model.s.business
	if not model.is_campaign() or business.has("authored_day"): return
	var order: Dictionary=book(model)
	if not order.is_empty() and int(order.job)<0:
		var job: Dictionary=model.new_order(model.s.jobs.size(),0)
		job.merge({"name":CUSTOMER+" batch","customer":CUSTOMER,"foreign":true,"sector":int(business.sector),"units":2,"due":model.shift_start()+model.SHIFT_LENGTH,
			"price":price(order.way,order.rate),"payment_term":TERM},true)
		order.job=int(job.id)
		model.s.jobs.append(job)
	if order.is_empty() and int(business.shift)==FIRST_SHIFT: model.log_event("%s, a customer abroad, wants to pay in crowns. The finance desk shows three ways to share the risk." % CUSTOMER)
	if order.is_empty() and int(business.shift)==LAST_SHIFT+1: model.log_event("%s has signed the customer abroad. It is paid in its own currency." % RIVAL)

## The minute the customer pays: the invoice takes today's value before it is collected, and the difference is revenue,
## in the books and in the result of the running shift.
static func settle(model, job: Dictionary) -> void:
	if not job.has("foreign"): return
	var order: Dictionary=book(model)
	order.paid_rate=rate_now(model)
	order.agreed=int(job.price)
	var change: int=worth(int(job.price),order.way,order.rate,order.paid_rate)-int(job.price)
	if change==0: return
	Ledger.move(model,change,"receivables","revenue","exchange","order:%d" % int(job.id))
	model.s.finance.receivables+=change
	model.s.earned+=change
	job.price=int(job.price)+change
	model.trace_order(job,"The rate moved from %s to %s: the invoice is worth %s." % ["%.3f" % order.rate,"%.3f" % order.paid_rate,model.dollars(int(job.price))])

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary: return false
	var order=business.get("abroad",{})
	if not order is Dictionary: return false
	var id=order.get("job",-1)
	if Units.whole(id,0,state.jobs.size()-1) and not state.jobs[id].has("foreign"): return false
	for job in state.get("jobs",[]):
		if job.has("foreign") and (not state.has("finance") or order.is_empty() or int(job.id)!=int(id)): return false
	if order.is_empty(): return true
	if order.get("way") not in WAYS or not Units.whole(order.get("shift"),1,2147483647) or not Units.whole(id,-1,state.jobs.size()-1): return false
	if not (order.get("rate") is float or order.get("rate") is int) or float(order.rate)<=0.0 or not (order.get("paid_rate") is float or order.get("paid_rate") is int) or float(order.paid_rate)<0.0: return false
	return not order.has("agreed") or Units.whole(order.agreed,0,100000000)
