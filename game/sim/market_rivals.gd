extends RefCounted

## Computer-run firms (#165). A policy reads only its own firm and the last public step result, and
## sends its decision through Market.submit like a student.

const POLICIES={
	"price cutter":{"opening_price":850,"against_others":"lowest","margin":-40,"floor":700,"ceiling":1000,"fixtures":false},
	"quality leader":{"opening_price":1100,"against_others":"","margin":0,"floor":1100,"ceiling":1100,"fixtures":true},
	"steady follower":{"opening_price":900,"against_others":"average","margin":0,"floor":800,"ceiling":1100,"fixtures":false},
}
const MAX_LOTS=4

static func play(market, index: int) -> void:
	var firm: Dictionary=market.firms[index]
	if firm.decisions.has(market.step): return
	var wanted: Dictionary=decide(firm.policy,firm.model,market.report,index)
	var cut: int=int(market.outside.get("cut",{}).get(firm.policy,0))
	wanted.price-=cut
	# Refused (for example no cash, or the machine is busy): ask again with the spending left out.
	var refusal: String=market.submit(index,market.step,wanted)
	if refusal.is_empty(): return
	wanted=decide(firm.policy,firm.model,market.report,index,refusal)
	wanted.price-=cut
	market.submit(index,market.step,wanted)

static func decide(policy: String, model, public: Dictionary, index: int, refusal: String="") -> Dictionary:
	var rule: Dictionary=POLICIES[policy]
	var price: int=rule.opening_price
	var others: Array=[]
	var rows: Array=public.get("firms",[])
	for i in range(rows.size()):
		if i!=index: others.append(int(rows[i].price))
	if not others.is_empty() and not rule.against_others.is_empty():
		var seen: int=others.min() if rule.against_others=="lowest" else roundi(float(others.reduce(func(a,b): return a+b))/others.size())
		price=clampi(seen+rule.margin,rule.floor,rule.ceiling)
	var decision: Dictionary={"price":price,"quality_spend":0,"capacity_change":[],"material_orders":[]}
	if not refusal.is_empty(): return decision
	if rule.fixtures and model.s.stations.any(func(station): return station.kind==model.ASSEMBLY and not station.get("fixture",false)):
		decision.quality_spend=model.FIXTURE_COST
	for lot in range(lots_needed(model)): decision.material_orders.append({"material":0,"supplier":0})
	return decision

## Lots that cover the open orders plus the next book of orders, less stock held and on the way, and a reserve in lots.
static func lots_needed(model, reserve: int=0) -> int:
	var units: int=16+reserve*model.SUPPLY_LOT
	for job in model.s.jobs:
		if job.status=="Backlog": units+=int(job.get("units",1))
	units-=int(model.s.supply.stock[0])
	for delivery in model.s.supply.incoming:
		if delivery.kind==0: units-=int(delivery.units)
	return clampi(ceili(float(units)/model.SUPPLY_LOT),0,MAX_LOTS+reserve)
