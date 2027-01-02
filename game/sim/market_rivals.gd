extends RefCounted

## Computer-run firms (#165). A policy reads only its own firm and the last public step result, and
## sends its decision through Market.submit like a student.

const POLICIES={
	"price cutter":{"opening_price":850,"against_others":"lowest","margin":-40,"floor":700,"ceiling":1000,"fixtures":false},
	"quality leader":{"opening_price":1100,"against_others":"","margin":0,"floor":1100,"ceiling":1100,"fixtures":true},
	"steady follower":{"opening_price":900,"against_others":"average","margin":0,"floor":800,"ceiling":1100,"fixtures":false},
}
const MAX_LOTS=4

## #1673: a small workshop that is no full firm: it sells worse parts, cheaply, to buyers whom the four firms leave alone.
## All it has is a list with one word a quarter for what the player's firm did, kept by market_season.gd: it made a simple
## line for these buyers ("served"), left them alone ("left"), or went for the best customers only ("best").
## Each quarter closes this part of the gap to 100 good parts, so the workshop improves in every year.
const CHEAP_PRICE=500
const CHEAP_START=35.0
const CHEAP_LEARNS={"served":0.01,"left":0.1,"best":0.16}
## From this many good parts of 100 on, trade accounts buy there too.
const CHEAP_ENOUGH=65.0
## What a simple line costs the player's firm in a quarter beyond what these buyers pay. Twice as much once trade accounts buy there.
const CHEAP_LINE=6000

## Good parts of 100 in the year after the whole years in `past`.
static func cheap_quality(past: Array) -> float:
	var quality: float=CHEAP_START
	for quarter in past.slice(0,past.size()-past.size()%4): quality+=(100.0-quality)*CHEAP_LEARNS[quarter]
	return quality

## How many of 100 trade orders it takes in that year.
static func cheap_share(past: Array) -> int: return ceili(2.0*maxf(0.0,cheap_quality(past)-CHEAP_ENOUGH))

static func cheap_line(past: Array) -> int: return CHEAP_LINE*(2 if cheap_share(past)>0 else 1)

## The last year in which a simple line, kept up from then on, would have kept the workshop out of trade accounts until
## now, and what it would be today. When no year would have, the first one.
static func cheap_chance(past: Array) -> Dictionary:
	for year in range(past.size()/4-1,-1,-1):
		var other: Array=past.slice(0,year*4)
		while other.size()<past.size(): other.append("served")
		if year==0 or cheap_share(other)==0: return {"year":year+1,"good":cheap_quality(other),"share":cheap_share(other)}
	return {}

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
