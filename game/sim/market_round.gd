extends RefCounted

## A round is one decision held for a quarter or a year (#130). Every shift of it runs the full factory
## simulation of every firm; there is no second, aggregated model. A quarter is 13 weeks of 5 working days,
## one shift a day. Demand is still shared shift by shift, inside the round.

const Market=preload("res://game/sim/market.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Model=preload("res://game/sim/simulation.gd")
const QUARTER_SHIFTS=13*5
const YEAR_SHIFTS=4*QUARTER_SHIFTS

## What a firm had done before the round, so the result can report the round alone.
static func totals(market) -> Array:
	return market.firms.map(func(firm): return {"sales":Market.delivered_orders(firm.model),"results":Market.market_results(firm.model),"on_time":Market.on_time_counts(firm.model)})

static func for_shift(market, index: int, choices: Dictionary, first: bool) -> Dictionary:
	var decision: Dictionary={"price":choices.price,"quality_spend":choices.quality_spend if first else 0,
		"capacity_change":choices.capacity_change if first else [],"markets":choices.markets,"material_orders":[]}
	for lot in range(Rivals.lots_needed(market.firms[index].model)+(int(choices.get("extra_lots",0)) if first else 0)): decision.material_orders.append({"material":0,"supplier":choices.supplier})
	return decision

## Why a round with these choices cannot start, without changing anything.
static func problem(market, index: int, choices: Dictionary) -> String:
	var decision: Dictionary=for_shift(market,index,choices,true)
	var shape: String=Market.shape_problem(decision)
	return shape if not shape.is_empty() else Market.preview(market.firms[index].model,decision)

## One shift of a round. choices: price, quality_spend, capacity_change, markets and supplier. Machines and
## fixtures are bought in the first shift; every shift orders the sheet stock the open orders need from the
## chosen supplier, and goes without when the firm cannot pay. Returns why the first shift was refused.
static func shift(market, index: int, choices: Dictionary, first: bool) -> String:
	var decision: Dictionary=for_shift(market,index,choices,first)
	var refusal: String=market.submit(index,market.step,decision)
	if not refusal.is_empty() and not first:
		decision.material_orders=[]
		refusal=market.submit(index,market.step,decision)
	if refusal.is_empty(): market.advance(Model.SHIFT_LENGTH)
	return refusal

## The round's result per firm: demand won, sales, share, revenue, cost of the sales, cash and delivery.
static func result(market, before: Array, orders: Array, asked: int, shifts: int) -> Dictionary:
	var rows: Array=[]
	var after: Array=totals(market)
	for i in range(market.firms.size()):
		var revenue: float=0.0
		var cost: float=0.0
		for m in range(Market.MARKETS.size()):
			revenue+=after[i].results[m].revenue-before[i].results[m].revenue
			cost+=after[i].results[m].cost-before[i].results[m].cost
		var due: int=after[i].on_time[1]-before[i].on_time[1]
		rows.append({"orders":orders[i],"share":0.0 if asked==0 else float(orders[i])/asked,"sales":after[i].sales-before[i].sales,
			"revenue":revenue,"cost":cost,"cash":market.firms[i].model.s.cash,"on_time":null if due<=0 else float(after[i].on_time[0]-before[i].on_time[0])/due})
	return {"seed":market.class_seed,"rules":Market.RULES,"shifts":shifts,"last_step":market.step,"demand":asked,"firms":rows}

## Adds the shift just run to a round's running count of orders.
static func count(market, orders: Array) -> int:
	for i in range(orders.size()): orders[i]+=market.report.firms[i].orders
	return market.report.demand

## A whole round at once: {"refusal":why} and nothing run, or the result. The screen runs the same shifts
## one frame apart.
static func play(market, index: int, choices: Dictionary, shifts: int) -> Dictionary:
	var before: Array=totals(market)
	var orders: Array=market.firms.map(func(_firm): return 0)
	var asked: int=0
	for n in range(shifts):
		var refusal: String=shift(market,index,choices,n==0)
		if not refusal.is_empty(): return {"refusal":refusal}
		asked+=count(market,orders)
	return result(market,before,orders,asked,shifts)
