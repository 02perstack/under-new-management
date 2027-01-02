extends RefCounted
## G-175: a market year in four quarters. Each quarter opens with one event that hits every firm and three answers for
## the player; the quarter then runs shift by shift like any round. An answer only uses decisions a round already has:
## price, supplier, fixture, upgrade, reserve stock and customer markets, plus the supplier's agreed price.
##
## market.season = {done, year_cash, history, steel_until, contract_until} and, while a quarter runs,
## {event, answer, choices, left, before, profit, orders, asked, markets}. A quarter number counts from 0.
## {rule, rule_from}: the year's new rule (market_rule.gd) and each firm's profit before the first signs of it.
## {cheap}: the small workshop (#1673), {log: one word a quarter, serving: whether the player makes a simple line now}.
## market.outside holds what the event does to every firm; Market.advance reads it.

const Market=preload("res://game/sim/market.gd")
const Round=preload("res://game/sim/market_round.gd")
const Standings=preload("res://game/sim/market_standings.gd")
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Draws=preload("res://game/sim/draws.gd")
const Rule=preload("res://game/sim/market_rule.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")

const QUARTERS=4
## More events than quarters, taken in turn: no event comes twice within a year.
const EVENTS=["cutter","steel","strike","rush","slack"]
const OUTSIDE={"cutter":{"cut":{"price cutter":100}},"steel":{},"strike":{"late":["Standard"],"late_minutes":Model.SHIFT_LENGTH},"rush":{"demand_percent":120,"weights":[2,3]},"slack":{"demand_percent":75}}
## Large enough to move whole orders: a shift has only some twenty to share.
const PRICE_STEP=100
## Half as much again costs a firm about as much in a quarter as PRICE_STEP on a third of its orders brings in.
const STEEL_PERCENT=150
const CONTRACT_FEE=40000
const RESERVE_LOTS=6

## The firm the player runs: the first, or in a replay (#1748) the one that is taken over.
static func seat(market) -> int: return int(market.season.get("seat",0))

static func quarter(market) -> int: return int(market.season.get("done",0))

static func running(market) -> bool: return int(market.season.get("left",0))>0

## The event of the quarter that runs or comes next. Class number 0 keeps the written order.
static func event(market) -> String:
	var order: Array=EVENTS.duplicate()
	if market.class_seed!=0: order.sort_custom(func(a,b): return Draws.unit(market.class_seed,"market quarter",a,0)<Draws.unit(market.class_seed,"market quarter",b,0))
	return order[quarter(market)%order.size()]

## The new rule of this year: a calm first quarter, signs in the second, the notice in the third, in force in the
## fourth. A year that began before the game had rules has none.
static func rule(market) -> Dictionary:
	var now: int=quarter(market)
	if now%QUARTERS==0 and not running(market) and int(market.season.get("rule",{}).get("starts",0))!=now+4:
		market.season.rule=Rule.yearly(market.class_seed,now/QUARTERS,now+4)
		market.season.rule_from=market.firms.map(func(firm): return Standings.profit(firm.model))
		for firm in market.firms: firm.erase("rule")
	return market.season.get("rule",{})

## The small workshop (#1673) is there from the first quarter of a market. One that was played before the game had it, and
## a class market, have none: {}.
static func cheap(market) -> Dictionary:
	if quarter(market)==0 and not running(market) and not market.season.has("cheap"): market.season.cheap={"log":[],"serving":false}
	return market.season.get("cheap",{})

## The player's own firm makes a simple line for the workshop's buyers in this quarter.
static func serve(market) -> void:
	market.firms[0].model.spend(Rivals.cheap_line(market.season.cheap.log),"upkeep")
	market.season.cheap.serving=true

## What the firm at `index` sees of it, and at the end of a quarter in which it held how every firm fared this year.
static func rule_view(market, index: int=seat(market)) -> Dictionary:
	return Rule.view(rule(market),market.firms[index],quarter(market)+1)

static func rule_table(market) -> Array:
	if not market.outside.has("rule"): return []
	return Rule.compare(market,market.season.rule,range(market.firms.size()).map(func(i): return Standings.profit(market.firms[i].model)-market.season.rule_from[i]))

## The machine an upgrade answer would improve: the least improved one, Assembly first. -1: all at their best.
static func weakest(model) -> int:
	var best: int=-1
	for index in range(model.s.stations.size()):
		var station: Dictionary=model.s.stations[index]
		if model.station_level(station)>=3: continue
		if best<0 or rank(model,station)<rank(model,model.s.stations[best]): best=index
	return best

static func rank(model, station: Dictionary) -> int: return model.station_level(station)*2+int(station.kind!=Model.ASSEMBLY)

## Three answers, each {id, price, quality_spend, capacity_change, markets, supplier, reserve, fee} or with `off`: why not now.
static func answers(market, index: int=seat(market)) -> Array:
	var firm: Dictionary=market.firms[index]
	var model=firm.model
	var make=func(id: String, change: Dictionary={}) -> Dictionary:
		return {"id":id,"price":int(firm.price),"quality_spend":0,"capacity_change":[],"markets":firm.markets.duplicate(),"supplier":0,"reserve":0,"fee":0}.merged(change,true)
	var dearer: Dictionary=make.call("raise",{"price":mini(Market.MAX_PRICE,int(firm.price)+PRICE_STEP)})
	var cheaper: Dictionary=make.call("lower",{"price":maxi(100,int(firm.price)-PRICE_STEP)})
	var machine: int=weakest(model)
	var upgrade: Dictionary=make.call("upgrade",{"capacity_change":[{"action":"upgrade","station":machine}]})
	if machine<0: upgrade.off="Every machine is at its best already."
	match event(market):
		"steel": return [dearer,make.call("keep"),make.call("sign",{"fee":CONTRACT_FEE})]
		"cutter":
			var fixture: Dictionary=make.call("fixture",{"quality_spend":Model.FIXTURE_COST})
			if not model.s.stations.any(func(station): return station.kind==Model.ASSEMBLY and not station.get("fixture",false)): fixture.off="Every Assembly station already has a fit fixture, or there is none."
			return [cheaper,fixture,dearer] # only urgent buyers would ruin a firm here: two rushed orders a shift are nearly always late
		"strike": return [make.call("express",{"supplier":1}),make.call("stock",{"reserve":RESERVE_LOTS}),make.call("wait")]
		"rush": return [make.call("urgent",{"markets":[1]}),upgrade,dearer]
	return [cheaper,make.call("keep"),upgrade]

static func buys(choices: Dictionary) -> bool:
	return int(choices.quality_spend)>0 or not choices.capacity_change.is_empty()

## Why this answer cannot be taken now, or "". A firm without cash can still take every answer that buys nothing.
static func problem(market, choices: Dictionary, index: int=seat(market)) -> String:
	if choices.has("off"): return choices.off
	if int(choices.fee)>float(market.firms[index].model.s.cash): return "Insufficient cash for this contract. Choose another answer."
	return Round.problem(market,index,choices) if buys(choices) else ""

## Opens the next quarter with one of its answers and, if the firm wants, one way to get ready for the new rule and a
## simple line for the small workshop's buyers (the player's own firm only).
## Returns why it could not, with nothing changed.
static func begin(market, pick: int, index: int=seat(market), ready: String="", simple: bool=false) -> String:
	if running(market): return "This quarter is still running."
	var choices: Dictionary=answers(market,index)[pick]
	var refusal: String=problem(market,choices,index)
	if not refusal.is_empty(): return refusal
	var now: int=quarter(market)
	var firm: Dictionary=market.firms[index]
	var was: Dictionary=Rule.done(firm)
	var profits: Array=market.firms.map(func(one): return Standings.profit(one.model))
	var cash: Array=market.firms.map(func(one): return float(one.model.s.cash))
	if not ready.is_empty():
		refusal=Rule.choose(firm,rule(market),ready,now+1)
		if not refusal.is_empty(): return refusal
		if not problem(market,choices,index).is_empty():
			Rule.undo(firm,was)
			return "There is not enough cash for this answer and for getting ready."
	if simple and not cheap(market).is_empty():
		var line: int=Rivals.cheap_line(market.season.cheap.log)
		firm.model.spend(line,"upkeep")
		if firm.model.s.cash<0 or not problem(market,choices,index).is_empty():
			firm.model.spend(-line,"upkeep")
			if not ready.is_empty(): Rule.undo(firm,was)
			return "There is not enough cash for all that you chose for this quarter."
	var season: Dictionary=market.season
	if not cheap(market).is_empty(): season.cheap.serving=simple
	Rule.rivals(market,rule(market),now+1)
	if now%QUARTERS==0 or not season.has("history"):
		season.history=[]
		season.year_cash=cash
	season.event=event(market)
	if season.event=="steel": season.steel_until=now-now%QUARTERS+QUARTERS
	market.outside=OUTSIDE[season.event].duplicate(true)
	if Rule.phase(rule(market),now+1)=="force": market.outside.rule=season.rule.id
	if season.has("cheap") and Rivals.cheap_share(season.cheap.log)>0: market.outside.cheap=Rivals.cheap_share(season.cheap.log)
	season.merge({"answer":pick,"choices":choices,"left":Round.QUARTER_SHIFTS,"before":Round.totals(market),"asked":0,"markets":market.firms[index].markets.duplicate(),
		"profit":profits,"orders":market.firms.map(func(_firm): return 0)},true)
	if choices.id=="sign": sign_contract(market,index)
	terms(market)
	return ""

## Today's steel price for four quarters. A save from before #1748 has only `contract_until`, for the first firm.
static func sign_contract(market, index: int) -> void:
	if not market.season.has("contracts"): market.season.contracts={}
	market.season.contracts[index]=quarter(market)+QUARTERS
	var model=market.firms[index].model
	Ledger.move(model,CONTRACT_FEE,"materials","cash","supply_contract","market:%d" % quarter(market))
	model.s.finance.expenses+=CONTRACT_FEE

## Purchases happen in the quarter's first shift only, also when the quarter was stopped and goes on later.
static func fresh(market) -> bool: return int(market.season.left)==Round.QUARTER_SHIFTS and buys(market.season.choices)

## What Standard asks each firm for steel this quarter.
static func terms(market) -> void:
	var now: int=quarter(market)
	for i in range(market.firms.size()):
		var model=market.firms[i].model
		var agreed: Dictionary=model.s.supply.get("agreements",{})
		var signed: bool=now<int(market.season.get("contracts",{}).get(i,market.season.get("contract_until",0) if i==0 else 0))
		if not signed and now<int(market.season.get("steel_until",0)):
			agreed[Model.SUPPLIERS[0].name]={"percent":STEEL_PERCENT,"lead":Model.SUPPLIERS[0].lead,"min_lots":0,"from":int(model.s.minute),"period":0,"lots":0}
		else: agreed.erase(Model.SUPPLIERS[0].name)
		if agreed.is_empty(): model.s.supply.erase("agreements")
		else: model.s.supply.agreements=agreed

## After every shift of the market, whoever ran it. The last shift of the quarter closes it.
static func count(market, index: int=seat(market)) -> void:
	if not running(market): return
	var season: Dictionary=market.season
	season.asked+=Round.count(market,season.orders)
	season.left-=1
	if season.left>0: return
	var result: Dictionary=Round.result(market,season.before,season.orders,season.asked,Round.QUARTER_SHIFTS)
	for i in range(result.firms.size()):
		result.firms[i].profit=Standings.profit(market.firms[i].model)-season.profit[i]
		result.firms[i].price=market.firms[i].price
	season.history.append({"quarter":quarter(market),"event":season.event,"answer":season.choices.id,"firms":result.firms,"rule":rule_table(market)})
	if season.has("cheap"):
		var own: Dictionary=market.firms[0]
		season.cheap.log.append("served" if season.cheap.serving else ("best" if not 0 in own.markets or own.price>Market.LIST_PRICE else "left"))
		season.cheap.serving=false
	market.firms[index].markets=season.markets # serving one market was this quarter's answer, not a habit
	season.done=quarter(market)+1
	for key in ["event","answer","choices","left","before","profit","orders","asked","markets"]: season.erase(key)
	market.outside={}
	terms(market)

## The one thing worth asking about the last quarter, from its own figures: {about, ...}. {} before the first quarter ends.
static func lesson(market, index: int=seat(market)) -> Dictionary:
	var history: Array=market.season.get("history",[])
	if history.is_empty(): return {}
	var firms: Array=history.back().firms
	var everyone: Array=range(firms.size())
	var top=func(field: String) -> int: return everyone.reduce(func(best,i): return i if float(firms[i][field] if firms[i][field]!=null else 0.0)>float(firms[best][field] if firms[best][field]!=null else 0.0) else best,0)
	var each=func(i: int) -> float: return (firms[i].revenue-firms[i].cost)/maxf(1.0,firms[i].sales)
	var richest: int=top.call("profit")
	var busiest: int=top.call("sales")
	if firms[richest].sales<firms[busiest].sales and each.call(richest)>each.call(busiest):
		return {"about":"margin","best":richest,"other":busiest,"best_each":each.call(richest),"other_each":each.call(busiest)}
	var punctual: int=top.call("on_time")
	if punctual!=index and firms[index].on_time!=null and firms[punctual].on_time-firms[index].on_time>=0.1 and firms[index].orders<firms[punctual].orders:
		return {"about":"late","best":punctual,"best_rate":firms[punctual].on_time,"rate":firms[index].on_time}
	var winner: int=top.call("orders")
	return {"about":"orders","best":winner,"orders":firms[winner].orders,"price":firms[winner].price,"on_time":firms[winner].on_time}

## The firms by the cash they added in the year so far, best first.
static func year_table(market) -> Array:
	var start: Array=market.season.get("year_cash",[])
	var rows: Array=range(start.size()).map(func(i): return {"firm":i,"gain":float(market.season.history.back().firms[i].cash)-start[i]})
	rows.sort_custom(func(a,b): return a.gain>b.gain if a.gain!=b.gain else a.firm<b.firm)
	return rows
