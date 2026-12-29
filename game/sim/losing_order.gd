extends RefCounted
## #1735: the true cost of an order beside its price, and now and then a large order that looks like a lot of money and
## is priced below that cost. The owner takes it or leaves it to a rival, and can follow whoever took it. A true cost is
## the material plus the order's share of a shift: its minutes at the busiest step out of the minutes that step has.
## Limit: the rival is a story told with the owner's own costs, not a second firm that is simulated.
const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const QuoteModel=preload("res://game/sim/quote_model.gd")
const CUSTOMER="Grand Union Stores"
const RIVAL="Dorn Works"
const FIRST_SHIFT=4
const EVERY=5
const BATCHES=6
const BATCH_UNITS=4
## The customer offers this share of the true cost, plus up to SPREAD more.
const PERCENT=86
const SPREAD=8
const STORY=3  ## shifts the rival is followed

static func book(model) -> Dictionary:
	return model.s.get("business",{}).get("large_order",{})

## The wages of a whole shift with everybody at work, whatever the minute.
static func wages(model) -> float:
	return model.SHIFT_LENGTH*model.s.workers.reduce(func(sum,worker): return sum+(0.0 if worker.has("departed") or worker.has("temporary") else model.worker_wage(worker)),0.0)

## {"material","share","total"} in dollars for one order. A shift costs its wages and its machines and rooms.
static func true_cost(model, job: Dictionary) -> Dictionary:
	var busiest: float=0.0
	for row in QuoteModel.operation_minutes(model,job): busiest=maxf(busiest,float(int(row.minutes)+model.CHANGEOVER_TIME)/maxi(1,int(row.machines)))
	var share: int=roundi((wages(model)+model.carrying_cost())*busiest/model.SHIFT_LENGTH)
	var material: int=QuoteModel.bill_cost(model,job)
	return {"material":material,"share":share,"total":material+share}

static func batches(model, price: int) -> Array:
	return range(BATCHES).map(func(index):
		var job: Dictionary=model.new_order(model.s.jobs.size()+index,0)
		job.merge({"name":CUSTOMER+" batch","customer":CUSTOMER,"sector":int(model.s.business.sector),"units":BATCH_UNITS,"due":model.shift_start()+model.SHIFT_LENGTH,"price":price/BATCHES},true)
		return job)

## The whole large order: {"material","share","total"}.
static func large_cost(model) -> Dictionary:
	var sum: Dictionary={"material":0,"share":0,"total":0}
	for job in batches(model,0):
		var cost: Dictionary=true_cost(model,job)
		for part in sum: sum[part]+=cost[part]
	return sum

## Everything the owner could sell now, one row each: {"name","price","material","share","total"}; the large order first.
static func offers(model) -> Array:
	var rows: Array=[]
	if not model.campaign_bids_available(): return rows
	if book(model).get("status","")=="open": rows.append(large_cost(model).merged({"name":CUSTOMER,"price":int(book(model).price)}))
	for index in model.BID_CUSTOMERS.size():
		var offer: Dictionary=model.quoted_bid(index,false)
		rows.append(true_cost(model,QuoteModel.offer_job(model,offer)).merged({"name":offer.name,"price":int(offer.price)}))
	for enquiry in model.s.business.get("pipeline",{}).get("enquiries",[]):
		var job: Dictionary=model.SalesPipeline.job_for(model,enquiry)
		rows.append(true_cost(model,job).merged({"name":enquiry.name,"price":int(job.price)}))
	return rows

static func answer(model, takes: bool) -> String:
	var order: Dictionary=book(model)
	if order.get("status","")!="open": return "There is no large order to answer."
	order.status="taken" if takes else "refused"
	var history: Array=model.s.business.get("history",[])
	order.before=int(history[0].on_time) if not history.is_empty() else 0
	return "Taken: %s starts next shift." % CUSTOMER if takes else "Refused. %s takes the order of %s." % [RIVAL,CUSTOMER]

## What becomes of the rival, one line a shift. It works at the owner's own costs.
static func story(model, order: Dictionary) -> Array:
	return ["%s works for %s now. It looks busy, and pays %s for material before any money comes." % [RIVAL,CUSTOMER,model.dollars(int(order.material))],
		"%s has no room for its regular customers this shift: the large order fills its machines." % RIVAL,
		"%s was paid %s. The work cost it %s: it lost %s." % [RIVAL,model.dollars(int(order.price)),model.dollars(int(order.cost)),model.dollars(int(order.cost)-int(order.price))]]

## Called once a shift: an order that was taken joins the book, the story goes on, and every fifth shift there is an offer.
static func next_shift(model) -> void:
	var business: Dictionary=model.s.business
	if not model.is_campaign() or business.has("authored_day"): return
	var order: Dictionary=book(model)
	if order.get("status","")=="taken":
		if not order.has("jobs"):
			var made: Array=batches(model,int(order.price))
			order.jobs=made.map(func(job): return job.id)
			model.s.jobs.append_array(made)
			model.log_event("The large order of %s is on the book: %d batches, due at the end of this shift." % [CUSTOMER,BATCHES])
		elif not order.has("after"): order.after=int(business.history[0].on_time)
	elif order.get("status","")=="refused" and int(order.told)<STORY:
		order.told=int(order.told)+1
		model.log_event(story(model,order)[int(order.told)-1])
	var busy: bool=order.get("status","")=="open" or (order.get("status","")=="taken" and not order.has("after")) or (order.get("status","")=="refused" and int(order.told)<STORY)
	if busy or int(business.shift)<FIRST_SHIFT or (int(business.shift)-FIRST_SHIFT)%EVERY!=0: return
	var cost: Dictionary=large_cost(model)
	var percent: float=PERCENT+SPREAD*Draws.unit(model.LatePayers.run_seed(model),"large_order","price",int(business.shift))
	business.large_order={"price":int(cost.total*percent/100.0)/BATCHES*BATCHES,"cost":int(cost.total),"material":int(cost.material),"status":"open","told":0}
	model.log_event("%s wants %d large batches at once and offers %s." % [CUSTOMER,BATCHES,model.dollars(int(business.large_order.price))])

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary or not business.has("large_order"): return true
	var order=business.large_order
	if not order is Dictionary or order.get("status") not in ["open","taken","refused"] or not Units.whole(order.get("told"),0,STORY): return false
	for field in ["price","cost","material"]: if not Units.whole(order.get(field),0,100000000): return false
	for field in ["before","after"]: if order.has(field) and not Units.whole(order[field],0,100000): return false
	if order.status!="open" and not order.has("before"): return false
	return not order.has("jobs") or (order.jobs is Array and order.jobs.size()==BATCHES and order.jobs.all(func(id): return Units.whole(id,0,state.jobs.size()-1)))
