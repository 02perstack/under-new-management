extends RefCounted

## Several firms, one factory model each, advanced together without the game window (#161), with one
## validated decision per firm per step (#163). A step is one call to advance(). The market changes a
## firm only through the model's own functions; it never writes into a model's state.

const Model=preload("res://game/sim/simulation.gd")
const Units=preload("res://game/sim/units.gd")
const MAX_PRICE=100000
const MAX_ENTRIES=32
const FIELDS=["price","quality_spend","capacity_change","material_orders"]

## Fixed firm order. Each: model, opening (the minute setup left it at), price (0 until decided), decisions by step.
var firms: Array[Dictionary]=[]
var step: int=0

func add_firm(origin: int, difficulty: int=1) -> int:
	var model=Model.new()
	model.start_business(origin,difficulty)
	firms.append({"model":model,"opening":model.s.minute,"price":0,"decisions":{}})
	return firms.size()-1

## Advances every firm by `minutes`, across shift boundaries. Returns one entry per firm: "" when it ran
## the whole span, or why it could not continue (for example, negative cash).
func advance(minutes: int) -> Array[String]:
	var stopped: Array[String]=[]
	for firm in firms:
		stopped.append(run(firm.model,minutes))
	step+=1
	return stopped

func run(model, minutes: int) -> String:
	for minute in range(minutes):
		# tick() does nothing once a shift has ended, so continue the way the campaign does.
		if model.shift_ended():
			var message: String=model.next_business_shift()
			if model.shift_ended(): return message
		model.tick()
	# Leave the next shift open, so the next step's decision can change the floor.
	if model.shift_ended(): model.next_business_shift()
	return ""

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
