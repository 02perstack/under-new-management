extends RefCounted

## Several firms, one factory model each, advanced together without the game window (#161), with one
## validated decision per firm per step (#163). A step is one call to advance(). The market changes a
## firm only through the model's own functions. The one exception is its order book: demand is shared
## between firms by price, first-pass yield and on-time rate (#164), and the market appends the orders.

const Model=preload("res://game/sim/simulation.gd")
const Units=preload("res://game/sim/units.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Routine=preload("res://game/sim/economy_balance.gd")
const LIST_PRICE=900
const ORDERS_PER_FIRM=6
## Share rule: a firm with no inspections or no eligible orders yet counts as this rate.
const UNKNOWN_RATE=0.8
const MAX_PRICE=100000
const MAX_ENTRIES=32
const FIELDS=["price","quality_spend","capacity_change","material_orders"]

## Fixed firm order. Each: model, opening (the minute setup left it at), price, decisions by step,
## policy ("" for a student), checks and passes (inspections of closed shifts).
var firms: Array[Dictionary]=[]
var step: int=0
## Orders the whole market asks for in one step.
var demand: int=0
## Public result of the last step: demand, unmet (orders no firm could take) and one row per firm.
var report: Dictionary={}

func add_firm(origin: int, difficulty: int=1, policy: String="") -> int:
	var model=Model.new()
	model.start_business(origin,difficulty)
	# Demand comes from the market only. A turnaround has already released its opening orders, so it
	# keeps them as existing commitments.
	if model.s.minute==0: model.s.jobs.clear()
	firms.append({"model":model,"opening":model.s.minute,"price":LIST_PRICE,"decisions":{},"policy":policy,"checks":0,"passes":0})
	demand+=ORDERS_PER_FIRM
	return firms.size()-1

## One step: rivals decide, demand is shared once, then every firm advances by `minutes` across shift
## boundaries. Returns one entry per firm: "" when it ran the whole span, or why it could not continue.
func advance(minutes: int) -> Array[String]:
	for index in range(firms.size()):
		if not firms[index].policy.is_empty(): Rivals.play(self,index)
	var weights: Array=firms.map(func(firm): return 0.0 if firm.model.shift_ended() else attraction(firm.price,first_pass_yield(firm),on_time_rate(firm.model)))
	var shares: Array[int]=share(demand,weights)
	var delivered: Array[int]=[]
	for index in range(firms.size()):
		delivered.append(delivered_orders(firms[index].model))
		book(firms[index],shares[index])
	var stopped: Array[String]=[]
	for firm in firms:
		stopped.append(run(firm,minutes))
	var rows: Array=[]
	var allocated: int=0
	for index in range(firms.size()):
		var firm: Dictionary=firms[index]
		allocated+=shares[index]
		rows.append({"price":firm.price,"orders":shares[index],"share":0.0 if demand==0 else float(shares[index])/demand,
			"sales":delivered_orders(firm.model)-delivered[index],"open":firm.model.open_orders(),"cash":firm.model.s.cash,"stopped":stopped[index]})
	report={"step":step,"demand":demand,"unmet":demand-allocated,"firms":rows}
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

## Eligible orders are those already delivered or past their due minute.
static func on_time_rate(model) -> float:
	var eligible: int=0
	var met: int=0
	for job in model.s.jobs:
		var delivered: bool=job.status=="Delivered"
		if job.has("component_for") or (not delivered and job.due>=model.s.minute): continue
		eligible+=1
		if delivered and job.finished<=job.due: met+=1
	return UNKNOWN_RATE if eligible==0 else float(met)/eligible

static func delivered_orders(model) -> int:
	return int(model.s.completed)+int(model.s.get("completed_before_shift",0))

## new_order only builds a record, so append it and then price it the way configure_contract does.
static func book(firm: Dictionary, count: int) -> void:
	if count<=0: return
	var model=firm.model
	var first: int=model.s.jobs.size()
	for slot in range(count): model.s.jobs.append(model.new_order(first+slot,slot))
	model.configure_contract(first,count)
	for slot in range(count): model.s.jobs[first+slot].price=firm.price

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
	return message

## Accepts a firm's decision for the current step and applies it, or returns why not. A refusal changes
## nothing. Sending an accepted decision again returns "" without applying it again.
##   price: whole money units (market state; demand allocation reads it)
##   quality_spend: money for fit fixtures, in multiples of the fixture cost
##   capacity_change: [{"action":"buy","kind":stage,"cell":[x,y]} | {"action":"upgrade"|"sell","station":index}]
##   material_orders: [{"material":index,"supplier":index}], one supplier lot each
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
	problem=apply(firm.model.copy_model(),decision)
	if not problem.is_empty(): return problem
	apply(firm.model,decision)
	firm.price=int(decision.price)
	firm.decisions[at_step]=decision.duplicate(true)
	return ""

static func shape_problem(decision) -> String:
	if not decision is Dictionary or decision.size()!=FIELDS.size() or not decision.has_all(FIELDS):
		return "A decision needs exactly: %s." % ", ".join(FIELDS)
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
	for command in commands:
		var before: int=model.s.hash()
		var message: String=command.call()
		if model.s.hash()==before: return message
	return ""

static func fit_next(model) -> String:
	for index in range(model.s.stations.size()):
		var station: Dictionary=model.s.stations[index]
		if station.kind==Model.ASSEMBLY and not station.get("fixture",false): return model.install_fixture(index)
	return "Every Assembly station already has a fit fixture, or there is none."
