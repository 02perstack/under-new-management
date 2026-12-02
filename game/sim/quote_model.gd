extends RefCounted
## Bid preview and quote versus actual (build 15A, ACC-220: PX-057, AUD-09; ACC-226: MF-032, HF-28).
## Model only; 16B surfaces it.
##
## preview() is side-effect free. For one campaign bid it shows the labour (operation and setup
## minutes, cost at the crew's wage), the machine load per stage (work already committed by open
## orders, the bid's own work and next shift's capacity), the people qualified at each stage, the
## materials (bill, stock not already reserved by unreleased orders, lots to buy and their cost),
## the projected delivery against the due date with the regular orders it delays (the existing
## copy-model projection), the uncertainty (thin skills, overload, machines due service) as a
## delivery range, and the cash: spend before the receipt, invoice and receipt minutes, margin.
##
## book() books the bid and stores a compact estimate on it; release_booked_bid copies it to the
## order and the live tick counts the labour minutes actually spent on that order (simulation.gd
## tick, Processing branch). reconcile() compares the estimate with the actual cost, time, price and
## margin row by row; every non-zero variance carries its explanation.

const DONE=["Delivered","Consumed","Component ready","Ready to dispatch","In transit"]
const UNRELEASED=["Backlog","Scheduled"]
const QUOTE_FIELDS=["price","labour_minutes","labour_cost","material_cost","margin","delivery","due","term"]

static func whole(value, low: int, high: int) -> bool:
	return (value is int or (value is float and is_finite(value) and value==floorf(value))) and value>=low and value<=high

static func crew(model) -> Array:
	return model.s.workers.filter(func(worker): return not worker.has("departed"))

## Cost of one person-minute: the paid crew rate per minute shared across the crew.
static func average_wage(model) -> float:
	return model.wage_per_minute()/maxf(1.0,float(crew(model).size()))

## The order release_booked_bid would create for this offer (not appended).
static func offer_job(model, offer: Dictionary) -> Dictionary:
	var job: Dictionary=model.new_order(model.s.jobs.size(),0)
	job.merge({"name":str(offer.name)+" service batch","customer":offer.name,"sector":int(model.s.business.sector),"units":2,
		"due":int(offer.due),"price":int(offer.price),"payment_term":int(offer.term)},true)
	return job

## Standard minutes for each remaining operation, on the first machine of that stage.
static func operation_minutes(model, job: Dictionary) -> Array:
	var rows: Array=[]
	for kind in model.remaining_operations(job):
		var probe: Dictionary=job.duplicate(true)
		probe.stage=int(kind)
		var machines: Array=model.s.stations.filter(func(station): return int(station.kind)==int(kind) and not station.get("broken",false))
		var minutes: int=model.station_processing_time(machines[0],probe) if not machines.is_empty() else model.processing_time(probe)
		rows.append({"kind":int(kind),"minutes":minutes,"machines":machines.size()})
	return rows

## Work already committed to each stage by open orders (minutes).
static func committed_load(model) -> Dictionary:
	var workload: Dictionary={}
	for job in model.s.jobs:
		if job.status in DONE: continue
		for row in operation_minutes(model,job): workload[row.kind]=int(workload.get(row.kind,0))+int(row.minutes)
	return workload

## Material units unreleased orders will draw from stock.
static func committed_material(model) -> Array:
	var units: Array=[]
	for kind in model.MATERIALS.size(): units.append(0)
	for job in model.s.jobs:
		if job.status not in UNRELEASED: continue
		var bill: Array=model.order_bill(job)
		for kind in mini(bill.size(),units.size()): units[kind]+=int(bill[kind])
	return units

static func preview(model, index: int, relaxed: bool=false) -> Dictionary:
	if not model.campaign_bids_available() or index<0 or index>=model.BID_CUSTOMERS.size():
		return {"error":"Bid previews are available for campaign bids."}
	var projection: Dictionary=model.bid_projection(index,relaxed)
	if projection.has("error"): return projection
	var offer: Dictionary=model.quoted_bid(index,relaxed)
	var job: Dictionary=offer_job(model,offer)
	var wage: float=average_wage(model)
	var committed: Dictionary=committed_load(model)
	var stages: Array=[]
	var labour: int=0
	var setup: int=0
	var risks: Array=[]
	var spread: int=0
	var bottleneck: Dictionary={}
	for row in operation_minutes(model,job):
		labour+=int(row.minutes)
		setup+=model.CHANGEOVER_TIME
		var capacity: int=int(row.machines)*model.SHIFT_LENGTH
		var before: int=int(committed.get(row.kind,0))
		var after: int=before+int(row.minutes)+model.CHANGEOVER_TIME
		var qualified: Array=crew(model).filter(func(worker): return row.kind in worker.skills).map(func(worker): return str(worker.name))
		var line: Dictionary={"kind":row.kind,"stage":model.TYPES[row.kind],"minutes":row.minutes,"committed":before,"with_bid":after,
			"capacity":capacity,"percent":(100*after/capacity) if capacity>0 else 999,"qualified":qualified}
		stages.append(line)
		if bottleneck.is_empty() or int(line.percent)>int(bottleneck.percent): bottleneck=line
		if qualified.size()<=1: risks.append("%s has %d qualified %s." % [line.stage,qualified.size(),"person" if qualified.size()==1 else "people"])
		if int(line.percent)>100: risks.append("%s is loaded to %d%% of next shift." % [line.stage,line.percent])
		for station in model.s.stations:
			if int(station.kind)==int(row.kind) and int(station.get("wear",0))>=model.SERVICE_INTERVAL:
				risks.append("%s is due service (wear %d)." % [model.station_name(station),int(station.wear)])
				spread+=model.REPAIR_TIME
	var bill: Array=model.order_bill(job)
	var reserved: Array=committed_material(model)
	var materials: Array=[]
	var material_cost: int=0
	var purchase: int=0
	for kind in bill.size():
		var units: int=int(bill[kind])
		if units==0: continue
		var on_hand: int=model.usable_stock(kind) if model.s.has("supply") else 0
		var free: int=maxi(0,on_hand-int(reserved[kind]))
		var short: int=maxi(0,units-free)
		var lots: int=ceili(short/float(model.SUPPLY_LOT))
		var buy: int=lots*model.material_quote(kind,0)
		material_cost+=units*int(model.MATERIAL_PRICES[kind])
		purchase+=buy
		materials.append({"kind":kind,"material":model.MATERIALS[kind],"units":units,"free":free,"short":short,"lots":lots,"purchase":buy})
		if short>0: risks.append("%s: %d of %d units must be bought (%d lot%s)." % [model.MATERIALS[kind],short,units,lots,"" if lots==1 else "s"])
	var labour_cost: int=roundi((labour+setup)*wage)
	var delivery: int=int(projection.delivery)
	var receipt: int=delivery+int(offer.term) if delivery>=0 else -1
	return {"customer":offer.name,"price":int(offer.price),"due":int(offer.due),"term":int(offer.term),"relaxed":relaxed,
		"labour":{"minutes":labour,"setup_minutes":setup,"wage_per_minute":wage,"cost":labour_cost},
		"stages":stages,"bottleneck":str(bottleneck.get("stage","")),
		"materials":materials,"material_cost":material_cost,"purchase":purchase,
		"delivery":delivery,"on_time":projection.on_time,"delayed":projection.delayed.duplicate(),"newly_late":int(projection.newly_late),
		"delivery_range":[delivery,delivery+spread] if delivery>=0 else [-1,-1],"risks":risks,
		"cash":{"spend_before_receipt":purchase+labour_cost,"invoice_at":delivery,"receipt_at":receipt,"receipt":int(offer.price)},
		"margin":int(offer.price)-material_cost-labour_cost}

static func compact(estimate: Dictionary) -> Dictionary:
	return {"price":estimate.price,"labour_minutes":int(estimate.labour.minutes)+int(estimate.labour.setup_minutes),"labour_cost":int(estimate.labour.cost),
		"wage":float(estimate.labour.wage_per_minute),"material_cost":estimate.material_cost,"margin":estimate.margin,
		"delivery":estimate.delivery,"due":estimate.due,"term":estimate.term}

## Book a bid with its estimate attached (release_booked_bid carries it onto the order).
static func book(model, index: int, relaxed: bool=false) -> String:
	var estimate: Dictionary=preview(model,index,relaxed)
	if estimate.has("error"): return str(estimate.error)
	var message: String=model.book_bid(index,relaxed)
	if model.s.business.has("booked_bid"): model.s.business.booked_bid.quote=compact(estimate)
	return message

## Called by release_booked_bid for the order it creates.
static func on_release(model, offer: Dictionary, job: Dictionary) -> void:
	if not offer.get("quote") is Dictionary: return
	job.quote=offer.quote.duplicate(true)
	job.quote.released_at=model.shift_start()
	job.labour_minutes=0

static func bill_cost(model, job: Dictionary) -> int:
	var bill: Array=model.order_bill(job)
	var total: int=0
	for kind in mini(bill.size(),model.MATERIAL_PRICES.size()): total+=int(bill[kind])*int(model.MATERIAL_PRICES[kind])
	return total

static func reconcile(model, job: Dictionary) -> Dictionary:
	if not job.get("quote") is Dictionary or job.status!="Delivered":
		return {"error":"Quote versus actual is available after a quoted order is delivered."}
	var quote: Dictionary=job.quote
	var minutes: int=int(job.get("labour_minutes",0))
	var labour_cost: int=roundi(minutes*float(quote.wage))
	var material_cost: int=bill_cost(model,job)
	var delivered: int=int(job.finished)-int(quote.released_at)
	var price: int=int(job.price)
	var margin: int=price-material_cost-labour_cost
	var rows: Array=[]
	var add=func(name: String, estimate: int, actual: int, why: String):
		rows.append({"name":name,"estimate":estimate,"actual":actual,"variance":actual-estimate,"explanation":why if actual!=estimate else "As quoted."})
	var labour_why: String="Operations ran faster than the standard minutes."
	if minutes>int(quote.labour_minutes):
		labour_why="Fit rework added labour." if job.get("reworked",false) else "Operations took longer than the standard minutes."
	add.call("labour minutes",int(quote.labour_minutes),minutes,labour_why)
	add.call("labour cost",int(quote.labour_cost),labour_cost,labour_why)
	add.call("material cost",int(quote.material_cost),material_cost,"The bill of materials changed after quoting.")
	var time_why: String="Delivered earlier than projected."
	if int(quote.delivery)<0: time_why="No delivery was projected when quoted."
	elif delivered>int(quote.delivery): time_why="Delivered %dm after the projection; the order waited %dm in queues." % [delivered-int(quote.delivery),int(job.get("wait",0))]
	add.call("delivery minute",int(quote.delivery),delivered,time_why)
	add.call("price",int(quote.price),price,"Renegotiated after booking." if job.get("renegotiated",false) else "Price changed after quoting.")
	var parts: Array=[]
	for row in rows.slice(1,3)+rows.slice(4,5):
		if int(row.variance)!=0: parts.append("%s %+d" % [row.name,int(row.variance)])
	add.call("margin",int(quote.margin),margin,"Margin moved with " + ", ".join(parts) + ".")
	var receipt: int=int(job.paid_at)-int(quote.released_at) if job.has("paid_at") else -1
	return {"order":int(job.id),"rows":rows,"on_time":int(job.finished)<=int(job.due),"receipt_at":receipt,
		"quoted_receipt_at":int(quote.delivery)+int(quote.term) if int(quote.delivery)>=0 else -1,
		# The margin variance is exactly price change minus labour and material cost changes.
		"reconciles":int(rows[5].variance)==int(rows[4].variance)-int(rows[1].variance)-int(rows[2].variance)}

## MF-032 / HF-28: one order's margin, cash timing and use of the scarce stage, from a preview.
## A profitable-looking order can tie cash up longer or consume more of the constraint.
static func economics(estimate: Dictionary) -> Dictionary:
	if estimate.has("error"): return estimate
	var scarce: Dictionary={}
	for line in estimate.stages:
		if str(line.stage)==str(estimate.bottleneck): scarce=line
	var minutes: int=maxi(1,int(scarce.get("minutes",1)))
	var cash: Dictionary=estimate.cash
	var exposure: int=int(cash.spend_before_receipt)
	var tied: int=int(cash.receipt_at) if int(cash.receipt_at)>=0 else -1
	return {"customer":estimate.customer,"margin":int(estimate.margin),"margin_percent":100*int(estimate.margin)/maxi(1,int(estimate.price)),
		"cash_out":exposure,"cash_back_at":tied,"cash_days":"%s paid at %s" % [estimate.customer,"no projected receipt" if tied<0 else "minute %d of next shift" % tied],
		"scarce_stage":str(estimate.bottleneck),"scarce_minutes":minutes,"contribution_per_scarce_minute":float(estimate.margin)/minutes,
		"orders_delayed":estimate.delayed.size(),"newly_late":int(estimate.newly_late)}

## Compare two order economics: which has the better margin, which returns cash sooner, which
## protects the constraint. Each line names the order and the evidence.
static func compare_orders(a: Dictionary, b: Dictionary) -> Array:
	var lines: Array=[]
	var richer: Dictionary=a if int(a.margin)>=int(b.margin) else b
	var other: Dictionary=b if richer==a else a
	lines.append("%s earns the larger margin ($%d against $%d)." % [richer.customer,richer.margin,other.margin])
	var sooner: Dictionary=a if (int(a.cash_back_at)>=0 and (int(b.cash_back_at)<0 or int(a.cash_back_at)<=int(b.cash_back_at))) else b
	var later: Dictionary=b if sooner==a else a
	if sooner!=richer: lines.append("%s returns cash sooner (minute %d against %d): the larger margin ties $%d up for longer." % [sooner.customer,sooner.cash_back_at,later.cash_back_at,later.cash_out])
	var lean: Dictionary=a if float(a.contribution_per_scarce_minute)>=float(b.contribution_per_scarce_minute) else b
	lines.append("%s earns more per %s minute ($%.1f)." % [lean.customer,lean.scarce_stage,float(lean.contribution_per_scarce_minute)])
	return lines

static func valid_job(job: Dictionary) -> bool:
	if not job.has("quote"): return not job.has("labour_minutes")
	var quote=job.quote
	if not quote is Dictionary or not whole(job.get("labour_minutes"),0,10000000): return false
	for field in QUOTE_FIELDS:
		if not whole(quote.get(field),-10000000,10000000): return false
	if not (quote.get("wage") is float or quote.get("wage") is int) or float(quote.wage)<0.0: return false
	return whole(quote.get("released_at"),0,2147483647)
