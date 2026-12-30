extends RefCounted
## #1738: a wage tax the owner can switch on for a campaign or sandbox business. A share of the wages is set aside each
## shift and paid every ten shifts, so the bill is known long before it comes. An invented rate: no real tax law.
const Units=preload("res://game/sim/units.gd")
const PERCENT=20
const PERIOD=10  ## shifts between two payments
const DELAY=5    ## shifts one delay gives
const DELAY_PERCENT=5

static func book(model) -> Dictionary:
	return model.s.get("business",{}).get("wage_tax",{})

static func available(model) -> bool:
	return model.is_business() and model.s.has("finance") and not model.s.business.has("authored_day")

static func start(model) -> String:
	if not available(model) or not book(model).is_empty(): return "This business has a wage tax already, or cannot have one."
	model.s.business.wage_tax={"next":int(model.s.business.shift)+PERIOD,"wages":0.0,"delayed":false,"extra":0}
	return "Wage tax is on. The first payment is due in shift %d." % int(model.s.business.wage_tax.next)

## What is due when `more` further wages are paid before the date.
static func amount(model, more: float=0.0) -> int:
	var tax: Dictionary=book(model)
	return roundi((float(tax.wages)+more)*PERCENT/100.0)+int(tax.extra)

## Once for each payment: one week later, and a little dearer. The charge is fixed on the tax known now.
static func delay(model) -> String:
	var tax: Dictionary=book(model)
	if tax.is_empty() or tax.delayed: return "This payment cannot be moved."
	tax.extra=ceili(amount(model,float(model.shift_finances().get("labor",0.0)))*DELAY_PERCENT/100.0)
	tax.next=int(tax.next)+DELAY
	tax.delayed=true
	return "The wage tax is now due in shift %d and costs %s more." % [int(tax.next),model.dollars(int(tax.extra))]

## Called once a shift: `wages` are those of the shift that has just closed.
static func next_shift(model, wages: float) -> void:
	var tax: Dictionary=book(model)
	if tax.is_empty(): return
	tax.wages=float(tax.wages)+wages
	if int(model.s.business.shift)<int(tax.next): return
	var due: int=amount(model)
	model.spend_to(due,"wages","tax:%d" % int(tax.next))
	tax.merge({"next":int(tax.next)+PERIOD-(DELAY if tax.delayed else 0),"wages":0.0,"delayed":false,"extra":0},true)
	model.log_event("Paid %s of wage tax. The next payment is due in shift %d." % [model.dollars(due),int(tax.next)])

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary or not business.has("wage_tax"): return true
	var tax=business.wage_tax
	return tax is Dictionary and state.has("finance") and Units.whole(tax.get("next"),1,2147483647) and (tax.get("wages") is float or tax.get("wages") is int) and float(tax.wages)>=0.0 \
		and tax.get("delayed") is bool and Units.whole(tax.get("extra"),0,2147483647)
