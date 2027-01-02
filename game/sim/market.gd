extends RefCounted

## Several firms, one factory model each, advanced together without the game window (#161), with one
## validated decision per firm per step (#163). A step is one call to advance(). The market changes a
## firm only through the model's own functions. The one exception is its order book: demand is shared
## between firms by price, first-pass yield and on-time rate (#164), and the market appends the orders.

const Model=preload("res://game/sim/simulation.gd")
const Units=preload("res://game/sim/units.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Routine=preload("res://game/sim/economy_balance.gd")
const Deals=preload("res://game/sim/market_deals.gd")
const Rule=preload("res://game/sim/market_rule.gd")
const LIST_PRICE=900
const ORDERS_PER_FIRM=6
## Share rule: a firm with no inspections or no eligible orders yet counts as this rate.
const UNKNOWN_RATE=0.8
const MAX_PRICE=100000
const MAX_ENTRIES=32
const FIELDS=["price","quality_spend","capacity_change","material_orders"]
const Draws=preload("res://game/sim/draws.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
## The customer markets (#123). Allocation rule: the step's demand splits between markets by weight, then each
## market's orders are shared only among the firms that pursue it. A customer pays the firm's price times
## `percent` and wants delivery `sooner` minutes before a normal due time.
const MARKETS=[{"name":"Trade accounts","weight":3,"percent":100,"sooner":0},{"name":"Urgent buyers","weight":2,"percent":120,"sooner":20}]
## Shared outside events (#131). A new RULES number means two results are not comparable.
const RULES=5 # 2: a late order pays Model.MARKET_LATE_PERCENT of its price. 3: due times a shop can meet unaided. 4: late firms lose customers. 5: a market year brings a new rule
## A shift's orders fall due one at a time from FIRST_DUE. Campaign orders come 20 minutes apart, which a player meets
## by stepping in; nobody can in a market, where the starting shop finishes one about every 30 minutes.
const FIRST_DUE=86
const DUE_EVERY=45
## Customers judge a firm on what it delivered in the last three weeks of five shifts, and on what they still wait for.
const MEMORY=15*Model.SHIFT_LENGTH
## A firm on time less often than this loses part of its new orders: those customers give up and go to no firm (T-010).
const EXPECTED_RATE=0.75
const SWING_PERCENT=25
const LATE_CHANCE=0.1
const LATE_MINUTES=110

## Fixed firm order. Each: model, opening (the minute setup left it at), price, decisions by step,
## policy ("" for a student), checks and passes (inspections of closed shifts).
var firms: Array[Dictionary]=[]
var step: int=0
## The RULES number its first shift was played under; `report.rules` has the last one.
var first_rules: int=RULES
## Orders the whole market asks for in one step.
var demand: int=0
## Public result of the last step: demand, unmet (orders no firm could take) and one row per firm.
var report: Dictionary={}
## One seed for the class sets demand swings and late suppliers. 0: none.
var class_seed: int=0
## G-175: the year played in quarters, kept by market_season.gd, and what its event does to every firm this quarter:
## {demand_percent, weights, late, late_minutes, cut {policy: money}, cheap (of 100 trade orders, those the small workshop takes)}. A class market has no season; agreements between its
## firms put {partners, sent, fees} in `outside` for a round
## (market_deals.gd). A new rule in force puts its number in `outside.rule` (market_rule.gd).
var season: Dictionary={}
var outside: Dictionary={}

func add_firm(origin: int, difficulty: int=1, policy: String="") -> int:
	var model=Model.new()
	model.start_business(origin,difficulty)
	model.s.business.market_firm=true
	# Demand comes from the market only. A turnaround has already released its opening orders, so it
	# keeps them as existing commitments.
	if model.s.minute==0: model.s.jobs.clear()
	firms.append({"model":model,"opening":model.s.minute,"price":LIST_PRICE,"markets":range(MARKETS.size()),"decisions":{},"policy":policy,"checks":0,"passes":0})
	demand+=ORDERS_PER_FIRM
	return firms.size()-1

## What the world does to every firm at one step. It reads only the seed and the step, so no firm's decision
## can change it, and the same seed gives the same schedule again.
static func events(seed_value: int, at_step: int) -> Dictionary:
	var result: Dictionary={"demand_percent":100,"late":[]}
	if seed_value==0: return result
	result.demand_percent=100-SWING_PERCENT+int(Draws.unit(seed_value,"market demand","market",at_step)*(2*SWING_PERCENT+1))
	for supplier in Model.SUPPLIERS:
		if Draws.chance(LATE_CHANCE,seed_value,"market supplier",supplier.name,at_step): result.late.append(supplier.name)
	return result

static func delay(model, late: Array, minutes: int=LATE_MINUTES) -> void:
	var incoming: Array=model.s.supply.incoming
	for delivery in incoming:
		if delivery.get("supplier","") in late: delivery.arrival+=minutes
	incoming.sort_custom(func(a,b): return a.arrival<b.arrival)

## One step: rivals decide, outside events land, demand is shared once, then every firm advances by `minutes`
## across shift boundaries. Returns one entry per firm: "" when it ran the whole span, or why it could not continue.
func advance(minutes: int) -> Array[String]:
	for index in range(firms.size()):
		if not firms[index].policy.is_empty(): Rivals.play(self,index)
	var world: Dictionary=events(class_seed,step)
	if not outside.is_empty():
		world.demand_percent=roundi(world.demand_percent*int(outside.get("demand_percent",100))/100.0)
		for supplier in outside.get("late",[]):
			if not supplier in world.late: world.late.append(supplier)
	if not world.late.is_empty():
		for firm in firms: delay(firm.model,world.late,int(outside.get("late_minutes",LATE_MINUTES)))
	var asked: int=roundi(demand*world.demand_percent/100.0)
	var pull: Array=firms.map(func(firm): return 0.0 if firm.model.shift_ended() else attraction(firm.price,first_pass_yield(firm),recent_rate(firm.model)))
	var by_market: Array[int]=share(asked,outside.get("weights",MARKETS.map(func(m): return float(m.weight))))
	var cheap: int=roundi(by_market[0]*int(outside.get("cheap",0))/100.0)
	by_market[0]-=cheap
	var won: Array=firms.map(func(_firm): return [])
	var markets: Array=[]
	for m in range(MARKETS.size()):
		var shares: Array[int]=share(by_market[m],range(firms.size()).map(func(i): return pull[i]*Rule.pull(self,i,m) if m in firms[i].markets else 0.0))
		var taken: int=0
		var lost: Array[int]=[]
		for i in range(firms.size()):
			lost.append(shares[i]-roundi(shares[i]*stays(firms[i].model)))
			shares[i]-=lost[i]
		Deals.pass_on(self,m,shares,lost)
		for i in range(firms.size()):
			won[i].append(shares[i])
			taken+=shares[i]
		markets.append({"demand":by_market[m],"unmet":by_market[m]-taken})
	var delivered: Array[int]=[]
	for index in range(firms.size()):
		delivered.append(delivered_orders(firms[index].model))
		book(firms[index],won[index])
	var stopped: Array[String]=[]
	for firm in firms:
		var since: int=firm.model.s.minute
		stopped.append(run(firm,minutes))
		Rule.charge(self,firm,since)
	var rows: Array=[]
	var allocated: int=0
	for index in range(firms.size()):
		var firm: Dictionary=firms[index]
		var orders: int=won[index].reduce(func(a,b): return a+b,0)
		allocated+=orders
		rows.append({"price":firm.price,"orders":orders,"market_orders":won[index],"share":0.0 if asked==0 else float(orders)/asked,
			"sales":delivered_orders(firm.model)-delivered[index],"open":firm.model.open_orders(),"cash":firm.model.s.cash,"stopped":stopped[index]})
	report={"step":step,"seed":class_seed,"rules":RULES,"events":world,"demand":asked,"unmet":asked-cheap-allocated,"markets":markets,"firms":rows}
	if cheap>0: report.cheap=cheap
	step+=1
	return stopped

## Cheaper, fewer inspection failures and more orders on time each raise a firm's pull.
static func attraction(price: float, yield_rate: float, on_time: float) -> float:
	if price<=0: return 0.0
	return pow(LIST_PRICE/price,2)*(0.5+yield_rate)*(0.5+on_time)

## Whole orders in proportion to the weights; leftovers go to the largest remainders, earlier firm first.
## A weight that is not a positive finite number gets nothing, and so does everyone when none is.
static func share(total: int, weights: Array) -> Array[int]:
	var shares: Array[int]=[]
	shares.resize(weights.size())
	var sum: float=0.0
	for weight in weights:
		if is_finite(weight) and weight>0: sum+=weight
	if total<=0 or sum<=0: return shares
	var rest: Array=[]
	var left: int=total
	for i in range(weights.size()):
		var quota: float=total*weights[i]/sum if is_finite(weights[i]) and weights[i]>0 else 0.0
		shares[i]=int(quota+1e-9)
		left-=shares[i]
		if quota>0: rest.append([snappedf(quota-shares[i],1e-6),i])
	rest.sort_custom(func(a,b): return a[0]>b[0] if a[0]!=b[0] else a[1]<b[1])
	for k in range(left): shares[rest[k][1]]+=1
	return shares

static func first_pass_yield(firm: Dictionary) -> float:
	var open: Dictionary=firm.model.quality_metrics()
	var checks: int=firm.checks+int(open.first_checks)
	return UNKNOWN_RATE if checks==0 else float(firm.passes+int(open.first_passes))/checks

## [orders delivered by their due minute, orders delivered or past due], leaving out what was delivered before `since`.
static func on_time_counts(model, since: int=0) -> Array[int]:
	var eligible: int=0
	var met: int=0
	for job in model.s.jobs:
		var delivered: bool=job.status=="Delivered"
		if job.has("component_for") or (not delivered and job.due>=model.s.minute) or (delivered and job.finished<since): continue
		eligible+=1
		if delivered and job.finished<=job.due: met+=1
	return [met,eligible]

static func recent_rate(model) -> float: return on_time_rate(model,int(model.s.minute)-MEMORY)

## The part of its new orders that a firm keeps: below EXPECTED_RATE some customers give up on it.
static func stays(model) -> float: return minf(1.0,1.0-EXPECTED_RATE+recent_rate(model))

static func on_time_rate(model, since: int=0) -> float:
	var counts: Array[int]=on_time_counts(model,since)
	return UNKNOWN_RATE if counts[1]==0 else float(counts[0])/counts[1]

static func delivered_orders(model) -> int:
	return int(model.s.completed)+int(model.s.get("completed_before_shift",0))

## Per customer market, from what was actually delivered: revenue less the material and direct labour the
## order carried into cost of sales. Orders from before the market (a turnaround's) belong to none.
static func market_results(model) -> Array:
	var rows: Array=MARKETS.map(func(_m): return {"orders":0,"sold":0,"revenue":0.0,"cost":0.0,"contribution":0.0})
	for job in model.s.jobs:
		if not job.has("market"): continue
		var row: Dictionary=rows[job.market]
		row.orders+=1
		if job.status!="Delivered": continue
		row.sold+=1
		row.revenue+=job.price
		row.cost+=int(job.get("cogs_cents",0))/100.0
		row.contribution=row.revenue-row.cost
	return rows

## new_order only builds a record, so append it and then price it the way configure_contract does.
static func book(firm: Dictionary, counts: Array) -> void:
	var count: int=counts.reduce(func(a,b): return a+b,0)
	if count<=0: return
	var model=firm.model
	var first: int=model.s.jobs.size()
	for slot in range(count): model.s.jobs.append(model.new_order(first+slot,slot))
	model.configure_contract(first,count)
	var slot: int=first
	for m in range(counts.size()):
		for n in range(counts[m]):
			var job: Dictionary=model.s.jobs[slot]
			job.market=m
			job.price=roundi(firm.price*MARKETS[m].percent/100.0)
			job.due=model.shift_start()+FIRST_DUE+(slot-first)*DUE_EVERY-MARKETS[m].sooner
			slot+=1

static func run(firm: Dictionary, minutes: int) -> String:
	var model=firm.model
	for minute in range(minutes):
		# tick() does nothing once a shift has ended, so continue the way the campaign does.
		if model.shift_ended():
			var message: String=next_shift(firm)
			if model.shift_ended(): return message
		# Repairs and worn-machine service are routine in a market, paid by the firm: a decision has no
		# way to ask for one, so a breakdown would otherwise stop the firm for good.
		Routine.maintain(model)
		model.tick()
	# Leave the next shift open, so the next step's decision can change the floor.
	if model.shift_ended(): next_shift(firm)
	return ""

## Opens the next shift without its campaign orders: this market's demand is the only source of work.
static func next_shift(firm: Dictionary) -> String:
	var model=firm.model
	var quality: Dictionary=model.quality_metrics().duplicate()
	var booked: int=model.s.jobs.size()
	var message: String=model.next_business_shift()
	if model.shift_ended(): return message
	model.s.jobs.resize(booked)
	# Crews do not resign in a market. It has no crew decisions, so nobody could answer a notice, and
	# every firm lost its people and then went broke. Tiredness still slows their work.
	for worker in model.s.workers:
		if worker.has("wellbeing"): worker.wellbeing.erase("notice")
	firm.checks+=int(quality.first_checks)
	firm.passes+=int(quality.first_passes)
	# A year is 260 shifts and the market shows only totals: without this the save grew to 32 MB (G-174).
	Ledger.close(model.s)
	for job in model.s.jobs:
		if OrderStatus.is_settled(job): job.erase("trace")
	return message

## Accepts a firm's decision for the current step and applies it, or returns why not. A refusal changes
## nothing. Sending an accepted decision again returns "" without applying it again.
##   price: whole money units (market state; demand allocation reads it)
##   quality_spend: money for fit fixtures, in multiples of the fixture cost
##   capacity_change: [{"action":"buy","kind":stage,"cell":[x,y]} | {"action":"upgrade"|"sell","station":index}]
##   material_orders: [{"material":index,"supplier":index}], one supplier lot each
##   markets (optional): the customer markets to pursue from this step on; left out, the choice stands.
##     Dropping one stops new orders only: orders already taken stay, with their costs.
func submit(index: int, at_step: int, decision) -> String:
	if index<0 or index>=firms.size(): return "Choose a firm in this market."
	var firm: Dictionary=firms[index]
	if firm.decisions.has(at_step):
		var same: bool=decision is Dictionary and firm.decisions[at_step]==decision
		return "" if same else "This firm already decided step %d." % at_step
	if at_step!=step: return "Step %d is not open. The market is at step %d." % [at_step,step]
	var problem: String=shape_problem(decision)
	if not problem.is_empty(): return problem
	# Try every command on a copy first, so a late refusal cannot leave an earlier command applied.
	# A price or market change runs no command, so it needs no copy of the factory.
	problem=preview(firm.model,decision)
	if has_commands(decision):
		if not problem.is_empty(): return problem
		apply(firm.model,decision)
	firm.price=int(decision.price)
	if decision.has("markets"): firm.markets=decision.markets.map(func(m): return int(m))
	firm.decisions[at_step]=decision.duplicate(true)
	return ""

static func shape_problem(decision) -> String:
	if not decision is Dictionary or decision.size()!=FIELDS.size()+int(decision.has("markets")) or not decision.has_all(FIELDS):
		return "A decision needs exactly: %s." % ", ".join(FIELDS)
	var chosen=decision.get("markets",[])
	if not chosen is Array or chosen.size()>MARKETS.size() or chosen.any(func(m): return not Units.whole(m,0,MARKETS.size()-1) or chosen.count(m)>1):
		return "Choose each market once, from the list."
	if not Units.whole(decision.price,1,MAX_PRICE): return "Price must be a whole amount from 1 to %d." % MAX_PRICE
	if not Units.whole(decision.quality_spend,0,Model.FIXTURE_COST*MAX_ENTRIES) or int(decision.quality_spend)%Model.FIXTURE_COST!=0:
		return "Quality spend must be a multiple of the %s fit fixture." % Model.dollars(Model.FIXTURE_COST)
	var changes=decision.capacity_change
	if not changes is Array or changes.size()>MAX_ENTRIES: return "Capacity changes must be a list of up to %d." % MAX_ENTRIES
	for change in changes:
		if not valid_change(change): return "Each capacity change buys a machine on a tile, or upgrades or sells a station."
	var orders=decision.material_orders
	if not orders is Array or orders.size()>MAX_ENTRIES: return "Material orders must be a list of up to %d." % MAX_ENTRIES
	for order in orders:
		if not order is Dictionary or not Units.whole(order.get("material"),0,Model.MATERIALS.size()-1) or not Units.whole(order.get("supplier"),0,Model.SUPPLIERS.size()-1):
			return "Each material order needs a valid material and supplier."
	return ""

static func valid_change(change) -> bool:
	if not change is Dictionary: return false
	var action=change.get("action")
	if not action is String: return false
	if action in ["upgrade","sell"]: return Units.whole(change.get("station"),0,1000)
	var cell=change.get("cell")
	return action=="buy" and Units.whole(change.get("kind"),0,Model.TYPES.size()-1) and cell is Array and cell.size()==2 \
		and Units.whole(cell[0],0,Model.MAX_SITE_SIZE-1) and Units.whole(cell[1],0,Model.MAX_SITE_SIZE-1)

## Runs a well-formed decision's commands in order. Returns the first refusal, in the model's own words.
## A model command that refuses leaves its state as it was, which is how a refusal is told from a success.
static func has_commands(decision: Dictionary) -> bool:
	return not decision.capacity_change.is_empty() or not decision.material_orders.is_empty() or int(decision.quality_spend)>0

static func preview(model, decision: Dictionary) -> String:
	return apply(model.copy_model(),decision) if has_commands(decision) else ""

static func apply(model, decision: Dictionary) -> String:
	var commands: Array[Callable]=[]
	for change in decision.capacity_change:
		match change.action:
			"buy": commands.append(model.place.bind(int(change.kind),Vector2i(int(change.cell[0]),int(change.cell[1]))))
			"upgrade": commands.append(model.upgrade_equipment.bind(int(change.station)))
			"sell": commands.append(model.dismantle_station.bind(int(change.station)))
	for fixture in range(int(decision.quality_spend)/Model.FIXTURE_COST):
		commands.append(fit_next.bind(model))
	for order in decision.material_orders:
		commands.append(model.buy_material.bind(int(order.material),int(order.supplier)))
	var before: int=model.s.hash()
	for command in commands:
		var message: String=command.call()
		var after: int=model.s.hash()
		if after==before: return message
		before=after
	return ""

static func fit_next(model) -> String:
	for index in range(model.s.stations.size()):
		var station: Dictionary=model.s.stations[index]
		if station.kind==Model.ASSEMBLY and not station.get("fixture",false): return model.install_fixture(index)
	return "Every Assembly station already has a fit fixture, or there is none."
