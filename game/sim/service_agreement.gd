extends RefCounted
## #1271: standing terms per bid customer. An agreement fixes the price, due time and payment term of new offers
## (replacing demand and standing adjustments) and states one credit paid if an order misses its due time.
## Booked and released orders keep the terms they were booked with.
const Units=preload("res://game/sim/units.gd")
const LEAD=[30,400]
const TERM=[0,90]
const PRICE=[-15,15]
## A counter is offered when the ask is at most this far above what the terms are worth to the customer.
const COUNTER_BAND=5
const CREDIT_PERCENT=10

static func terms(model, customer: String) -> Dictionary:
	return model.s.get("business",{}).get("agreements",{}).get(customer,{})

## The largest price change the customer accepts: 1% for every 5 minutes of lead shorter than its usual due
## time, and 1% for every 5 minutes of payment term longer than its usual one (and the reverse).
static func worth(offer: Dictionary, lead: int, term: int) -> int:
	return clampi(floori((int(offer.due)-lead)/5.0)+floori((term-int(offer.term))/5.0),-100,PRICE[1])

static func propose(model, index: int, lead: int, term: int, percent: int) -> String:
	if not model.campaign_bids_available() or index<0 or index>=model.BID_CUSTOMERS.size(): return "Choose a valid campaign bid."
	if lead<LEAD[0] or lead>LEAD[1] or term<TERM[0] or term>TERM[1] or percent<PRICE[0] or percent>PRICE[1]: return "Those terms are outside what can be offered."
	var offer: Dictionary=model.BID_CUSTOMERS[index]
	if model.Wellbeing.customer_standing(model,offer.name).relaxed_only:
		return "%s declines: it will not agree terms after repeated late deliveries." % offer.name
	var limit: int=worth(offer,lead,term)
	if percent>limit:
		if percent<=limit+COUNTER_BAND and limit>=PRICE[0]:
			return "%s counters: for that lead time and payment term it accepts a price change of at most %s." % [offer.name,"%+d%%" % limit]
		return "%s declines: the price asked is too high for that lead time and payment term." % offer.name
	var price: int=roundi(int(offer.price)*(100+percent)/100.0)
	var credit: int=roundi(price*CREDIT_PERCENT/100.0)
	if not model.s.business.has("agreements"): model.s.business.agreements={}
	model.s.business.agreements[offer.name]={"lead":lead,"term":term,"price":price,"credit":credit}
	var message: String="%s accepts: due %dm into the shift, paid %dm after delivery, price %s, %s credit if late." % [
		offer.name,lead,term,model.dollars(price),model.dollars(credit)]
	model.log_event(message)
	return message

## One credit per order, the first minute it is past due and not delivered on time.
static func pay_breaches(model) -> void:
	for job in model.live_jobs():
		if not job.has("breach_credit") or job.has("breach_paid") or model.s.minute<=int(job.due): continue
		if job.status=="Delivered" and int(job.finished)<=int(job.due): continue
		job.breach_paid=model.s.minute
		model.spend(int(job.breach_credit),"refund")
		model.trace_order(job,"Service agreement missed. Credited %s to the customer." % model.dollars(int(job.breach_credit)))

static func valid(state: Dictionary) -> bool:
	var agreements=state.get("business",{}).get("agreements",{})
	if not agreements is Dictionary: return false
	for customer in agreements:
		var record=agreements[customer]
		if not customer is String or not record is Dictionary or record.size()!=4: return false
		if not Units.whole(record.get("lead"),LEAD[0],LEAD[1]) or not Units.whole(record.get("term"),TERM[0],TERM[1]): return false
		if not Units.whole(record.get("price"),0,10000000) or not Units.whole(record.get("credit"),0,10000000): return false
	for job in state.get("jobs",[]):
		if job.has("breach_credit") and not Units.whole(job.breach_credit,0,10000000): return false
		if job.has("breach_paid") and not (job.has("breach_credit") and Units.whole(job.breach_paid,0,2147483647)): return false
	return true
