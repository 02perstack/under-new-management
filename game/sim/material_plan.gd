extends RefCounted
## #195: the material plan. For every accepted order not yet started it answers: which material, how much, by when,
## what already covers it, what is short, and the latest minute to buy at a supplier's lead time.
## It reads the stock the floor really draws from (supply lots or revisioned parts) and hands it out the way
## simulation.gd:release_work does: order by order, all of an order's material or none. Read-only and keeps no state;
## screens build it when a page opens, never per frame.
## Limit: the WIP limit, paused release and free machines are not forecast, so an order may start later than its material allows.

const QuoteModel=preload("res://game/sim/quote_model.gd")
const ItemInventory=preload("res://game/sim/item_inventory.gd")
const SiteStock=preload("res://game/sim/site_stock.gd")
const SiteMarket=preload("res://game/sim/site_market.gd")
const SalesPipeline=preload("res://game/sim/sales_pipeline.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const MAX_LOTS=99

## Machine and setup minutes an order still needs.
static func work_minutes(model, job: Dictionary) -> int:
	var probe: Dictionary=job.duplicate()
	var total: int=0
	for kind in model.remaining_operations(job):
		probe.stage=int(kind)
		var machines: Array=model.s.stations.filter(func(station): return int(station.kind)==int(kind) and not station.get("broken",false))
		total+=model.CHANGEOVER_TIME+(model.station_processing_time(machines[0],probe) if not machines.is_empty() else model.processing_time(probe))
		if job.has("route"): probe.route_index=int(probe.route_index)+1
	return total

## What an order draws: [{units, keys}]. A key is a material number, or a part's "ITEM@revision" with its approved alternatives after it.
static func bill(model, job: Dictionary) -> Array:
	if ItemInventory.enabled(model.s,job): return job.recipe_snapshot.bom.map(func(line): return {"units":int(line.units),"keys":line.approved})
	var units: Array=model.order_bill(job)
	return range(units.size()).filter(func(kind): return int(units[kind])>0).map(func(kind): return {"units":int(units[kind]),"keys":[kind]})

## The accepted orders in the sequence the floor releases them, then work already agreed for next shift (order -1).
static func entries(model) -> Array:
	var rows: Array=[]
	var by_order: Dictionary={}
	for job in model.floor_jobs():
		if not OrderStatus.is_unreleased(job) or model.stock_promised(int(job.id)): continue
		var work: int=work_minutes(model,job)
		var parent: Dictionary=by_order.get(int(job.get("component_for",-1)),{})
		var from: int=int(job.get("scenario_arrival",42)) if job.status=="Scheduled" else 0
		var row: Dictionary=entry(model,job,int(job.id),(int(parent.need_by) if not parent.is_empty() else int(job.due))-work,from)
		row.work=work
		# Its own parts must be finished before an assembly draws its material.
		for id in job.get("components",[]):
			var part: Dictionary=model.s.jobs[int(id)]
			if OrderStatus.is_unreleased(part): row.parts.append(int(id))
			elif part.status!="Component ready": row.from=maxi(int(row.from),int(model.s.minute)+work_minutes(model,part))
		by_order[int(job.id)]=row
		rows.append(row)
	var business: Dictionary=model.s.get("business",{})
	var agreed: Array=[QuoteModel.offer_job(model,business.booked_bid)] if business.has("booked_bid") else []
	var start: int=model.next_shift_start()
	for job in agreed: job.due=int(job.due)+start
	for enquiry in business.get("pipeline",{}).get("enquiries",[]):
		if int(enquiry.stage)!=SalesPipeline.WON: continue
		var job: Dictionary=SalesPipeline.job_for(model,enquiry)
		job.due=int(job.due)-model.shift_start()+start
		agreed.append(job)
	for job in agreed: rows.append(entry(model,job,-1,int(job.due)-work_minutes(model,job),start))
	return rows

static func entry(model, job: Dictionary, order: int, need_by: int, from: int) -> Dictionary:
	return {"order":order,"name":str(job.name),"need_by":need_by,"from":maxi(from,int(model.s.minute)),"work":0,"parts":[],
		"lines":bill(model,job),"covered_at":-1,"late":false,"missing":[],"taken":{},"short":{}}

static func usable(model, key) -> int:
	return int(model.s.item_inventory.get(key,{}).get("stock",0)) if key is String else model.usable_stock(key)+SiteStock.own(model,key)

## Held or recalled stock no order may use. Stock only waiting for its incoming inspection is an arrival, or the plan would buy it twice.
static func held(model, key) -> int:
	if key is String: return 0
	var units: int=0
	for lot in model.s.supply.get("lots",[]):
		if lot.kind==key and model.held_lot_ancestor(lot)>=0 and not awaiting_inspection(model,lot): units+=int(lot.remaining)
	return units

static func awaiting_inspection(model, lot: Dictionary) -> bool:
	var id: int=model.held_lot_ancestor(lot)
	if id<0: return false
	var source: Dictionary=model.s.supply.lots[id]
	return source.get("inspection_required",false) and not source.has("sample_review") and not source.get("simulated_sample_failed",false)

## Everything on its way into usable stock, with the minute it can be there: [{key, units, at, on_site}]. A dock unloads one
## truck at a time. `extra` adds deliveries not yet bought; their rows say "trial".
static func arrivals(model, extra: Array=[]) -> Array:
	var now: int=model.s.minute
	var supply: Dictionary=model.s.supply
	var rows: Array=[]
	var land: Callable=func(key,units: int,at: int,on_site: bool,trial: bool=false): if units>0: rows.append({"key":key,"units":units,"at":maxi(now,at),"on_site":on_site,"trial":trial})
	for lot in supply.get("lots",[]):
		if awaiting_inspection(model,lot) or (model.held_lot_ancestor(lot)<0 and not model.lot_can_issue(lot)): land.call(int(lot.kind),int(lot.remaining),now,true)
	for key in model.s.get("item_inventory",{}):
		var record: Dictionary=model.s.item_inventory[key]
		for lot in record.get("lots",[]):
			if lot.stage!="store": land.call(key,int(lot.remaining),int(lot.get("ready",now)),true)
		if not record.has("lots"): land.call(key,int(record.get("held",0)),now,true)
	for transfer in SiteStock.book(model).transfers:
		if transfer.to in [SiteStock.CENTRAL,SiteMarket.current(model.s)] and transfer.status in ["transit","held"]:
			land.call(int(transfer.kind),int(transfer.units),int(transfer.arrival),transfer.status=="held")
	var receiving: Dictionary=supply.get("receiving",{})
	var dock: Dictionary=receiving.get("dock",{})
	var free_at: int=now
	if not dock.is_empty():
		free_at=now+int(dock.unload_left) if dock.has("unload_left") else int(dock.unloaded_at)
		land.call(dock.get("sku",int(dock.kind)),int(dock.units),free_at,true)
	var queue: Array=supply.incoming+extra
	queue.sort_custom(func(a,b): return a.arrival<b.arrival)
	for delivery in queue:
		var at: int=int(delivery.arrival)
		if not receiving.is_empty() and not delivery.get("direct",false):
			free_at=maxi(free_at,at)+int(receiving.unload_minutes)
			at=free_at
		land.call(delivery.get("sku",int(delivery.get("kind",0))),int(delivery.units),at,false,delivery.get("trial",false))
	return rows

## Takes an order's whole bill from `free`, or nothing. Returns the keys it was short of.
static func take(free: Dictionary, row: Dictionary) -> Array:
	var picked: Dictionary={}
	var missing: Array=[]
	for line in row.lines:
		var left: int=int(line.units)
		for key in line.keys:
			picked[key]=mini(left,int(free.get(key,0)))
			left-=int(picked[key])
		if left>0: missing.append(line.keys[0])
	if missing.is_empty():
		for key in picked: free[key]=int(free.get(key,0))-int(picked[key])
		row.taken=picked
	return missing

## Hands stock and arrivals to the orders over time. Fills each row's covered_at (-1: never), late, taken and short {key: units}.
## With `only`, other materials are taken as present, so one purchase is judged on its own arrival.
static func walk(model, extra: Array=[], only=null) -> Array:
	var rows: Array=entries(model)
	if only!=null:
		for row in rows: row.lines=row.lines.filter(func(line): return only in line.keys)
	var landing: Array=arrivals(model,extra)
	var by_order: Dictionary={}
	var free: Dictionary={}
	var times: Array=[]
	for row in rows:
		by_order[row.order]=row
		times.append(int(row.from))
		for line in row.lines:
			for key in line.keys: free[key]=usable(model,key)
	for drop in landing: times.append(int(drop.at))
	while not times.is_empty():
		var at: int=times.min()
		times=times.filter(func(time): return time>at)
		for drop in landing:
			if int(drop.at)==at: free[drop.key]=int(free.get(drop.key,0))+int(drop.units)
		for row in rows:
			if int(row.covered_at)>=0: continue
			var ready: int=int(row.from)
			for id in row.parts:
				var part: Dictionary=by_order.get(id,{})
				ready=maxi(ready,int(part.covered_at)+int(part.work)) if int(part.get("covered_at",-1))>=0 else 1<<40
			if ready>at: continue
			var missing: Array=take(free,row)
			if missing.is_empty():
				row.covered_at=at
				row.late=at>maxi(int(row.need_by),ready)
				if int(row.work)>0: times.append(at+int(row.work)) # a finished part may let its assembly draw
			else: row.missing=missing
	for row in rows:
		if int(row.covered_at)>=0: continue
		row.missing=[]
		row.taken={}
		for line in row.lines:
			var left: int=int(line.units)
			for key in line.keys:
				var units: int=mini(left,int(free.get(key,0)))
				free[key]=int(free.get(key,0))-units
				row.taken[key]=int(row.taken.get(key,0))+units
				left-=units
			if left>0:
				row.short[line.keys[0]]=left
				row.missing.append(line.keys[0])
	return rows

## The plan: one row per material the open orders need, each with its orders and, when something is missing, what to buy.
static func plan(model) -> Array:
	var rows: Dictionary={}
	var walked: Array=walk(model)
	for index in walked.size():
		var row: Dictionary=walked[index]
		var units: Dictionary=row.taken.duplicate()
		for key in row.short: units[key]=int(units.get(key,0))+int(row.short[key])
		for key in units:
			if int(units[key])==0: continue
			if not rows.has(key): rows[key]={"key":key,"needed":0,"first_need":int(row.need_by),"short":0,"late":0,"orders":[],"waiting":{}}
			var item: Dictionary=rows[key]
			var short: int=int(row.short.get(key,0))
			var blamed: bool=key in row.missing
			var status: String="stock"
			if short>0: status="short"
			elif int(row.covered_at)<0: status="parts" if not row.parts.is_empty() else "stock"
			elif blamed: status="late" if row.late else "order"
			item.needed+=int(units[key])
			item.first_need=mini(int(item.first_need),int(row.need_by))
			item.short+=short
			if int(row.covered_at)!=int(model.s.minute): item.waiting[index]=int(row.need_by)
			if status=="late": item.late+=int(units[key])
			item.orders.append({"row":index,"order":int(row.order),"name":row.name,"units":int(units[key]),"short":short,"need_by":int(row.need_by),"at":int(row.covered_at),"status":status})
	var landing: Array=arrivals(model)
	for item in rows.values():
		item.on_hand=usable(model,item.key)
		item.reserved=mini(int(item.on_hand),int(item.needed))
		item.held=held(model,item.key)
		item.on_site=0
		item.on_order=0
		item.next_at=-1
		for drop in landing:
			if not is_same(drop.key,item.key): continue
			if drop.on_site: item.on_site+=int(drop.units)
			else:
				item.on_order+=int(drop.units)
				item.next_at=int(drop.at) if int(item.next_at)<0 else mini(int(item.next_at),int(drop.at))
		item.buy=suggest(model,item.key,item.waiting)
		item.contested=false
	contest(model,rows)
	var sorted: Array=rows.values()
	sorted.sort_custom(func(a,b): return int(a.short+a.late>0)>int(b.short+b.late>0) if (a.short+a.late>0)!=(b.short+b.late>0) else a.first_need<b.first_need)
	return sorted

## Even with every suggested purchase, an order waiting for one material can lose another to a later order that is ready first.
## Such an order is shown as late, never as covered.
static func contest(model, rows: Dictionary) -> void:
	var extra: Array=[]
	for item in rows.values():
		if not item.buy.is_empty(): extra.append_array(deliveries(model,item.key,item.buy,int(item.buy.lots)))
	var together: Array=walk(model,extra)
	for index in together.size():
		var row: Dictionary=together[index]
		if not row.late: continue
		for key in row.missing:
			var item: Dictionary=rows[key]
			if not item.buy.is_empty():
				if not item.buy.late.any(func(entry): return entry.row==index): item.buy.late.append({"row":index,"order":int(row.order),"name":row.name,"minutes":int(row.covered_at)-int(row.need_by)})
				continue
			for order in item.orders:
				if order.row!=index or order.status=="late": continue
				order.status="late"
				order.at=int(row.covered_at)
				item.late+=int(order.units)
				item.contested=true

## The suppliers of a key with their real terms: {supplier, name, lead, lot, cost of one lot, most lots in one go}.
static func options(model, key) -> Array:
	if key is String:
		var record: Dictionary=model.s.get("item_inventory",{}).get(key,{})
		if record.is_empty(): return []
		var by_truck: bool=record.has("lots") and model.s.supply.has("receiving")
		return [{"supplier":0,"name":"Parts supplier","lead":ItemInventory.LEAD if by_truck else 0,"lot":1,"cost":int(record.price),
			"most":mini(1000,int(model.s.supply.receiving.capacity)) if by_truck else 1000,"direct":not by_truck}]
	return range(model.SUPPLIERS.size()).map(func(index): return {"supplier":index,"name":model.SUPPLIERS[index].name,"lead":model.supplier_lead(index),
		"lot":model.SUPPLY_LOT,"cost":model.material_quote(key,index),"most":MAX_LOTS,"direct":false})

## The deliveries a purchase placed now would bring.
static func deliveries(model, key, option: Dictionary, lots: int) -> Array:
	var arrival: int=int(model.s.minute)+int(option.lead)
	if key is String: return [{"sku":key,"units":lots,"arrival":arrival,"direct":option.direct,"trial":true}]
	return range(lots).map(func(_index): return {"kind":key,"units":option.lot,"arrival":arrival,"trial":true})

## What buying `lots` from one supplier now would do for the orders that need this material. `late` and `short` list the orders
## it leaves without the material in time or at all: {row, order, name, units, need_by, minutes late}.
static func preview(model, key, supplier: int, lots: int) -> Dictionary:
	var option: Dictionary=options(model,key)[supplier]
	var extra: Array=deliveries(model,key,option,lots)
	var landed: int=int(model.s.minute)+int(option.lead)
	for drop in arrivals(model,extra):
		if drop.trial: landed=maxi(landed,int(drop.at))
	var result: Dictionary=option.merged({"lots":lots,"units":lots*int(option.lot),"total":lots*int(option.cost),"arrives":landed,"late":[],"short":[]})
	var rows: Array=walk(model,extra,key)
	for index in rows.size():
		var row: Dictionary=rows[index]
		var short: int=0
		for units in row.short.values(): short+=int(units)
		if short==0 and not row.late: continue
		var units: int=short
		if short==0:
			for line in row.lines: units+=int(line.units)
		(result.short if short>0 else result.late).append({"row":index,"order":int(row.order),"name":row.name,"units":units,"need_by":int(row.need_by),
			"minutes":int(row.covered_at)-int(row.need_by)})
	return result

## The smallest purchase that leaves no order without the material and the fewest late, by the fewest minutes: from the player's own supplier when that
## is as good, else the cheapest. buy_by is the latest minute to place it so every order it can still help gets it in time;
## too_late says it can help none in time. {} when buying helps nobody. `waiting` {row: need_by} are the orders that cannot
## start now: until they do, a later order may take the stock they count on, so the earliest of them sets the date.
static func suggest(model, key, waiting: Dictionary) -> Dictionary:
	var choices: Array=options(model,key)
	if choices.is_empty(): return {}
	var base: Dictionary=preview(model,key,0,0)
	var troubled: Array=base.short+base.late
	if troubled.is_empty(): return {}
	var total: int=0
	for row in base.short: total+=int(row.units)
	var amounts: Array=[total] if total>0 else []
	for row in base.late:
		total+=int(row.units)
		amounts.append(total)
	var best: Dictionary={}
	for option in choices:
		for amount in amounts:
			var found: Dictionary=preview(model,key,int(option.supplier),mini(int(option.most),ceili(float(amount)/int(option.lot))))
			if best.is_empty() or better(model,key,found,best): best=found
	if base.short.is_empty() and best.late.size()>=base.late.size(): return {}
	var missed: Array=(best.late+best.short).map(func(row): return row.row)
	best.too_late=troubled.all(func(row): return row.row in missed)
	var needs: Array=waiting.keys().filter(func(row): return best.too_late or row not in missed).map(func(row): return int(waiting[row]))
	best.buy_by=maxi(int(model.s.minute),int(needs.min())-(int(best.arrives)-int(model.s.minute))) if not needs.is_empty() else int(model.s.minute)
	return best

static func better(model, key, found: Dictionary, best: Dictionary) -> bool:
	if found.short.size()!=best.short.size(): return found.short.size()<best.short.size()
	if found.late.size()!=best.late.size(): return found.late.size()<best.late.size()
	var overdue: Callable=func(rows: Array) -> int: return rows.reduce(func(total,row): return total+int(row.minutes),0)
	if overdue.call(found.late)!=overdue.call(best.late): return overdue.call(found.late)<overdue.call(best.late)
	if int(found.supplier)==int(best.supplier): return int(found.units)<int(best.units)
	var usual: int=0 if key is String else model.supplier_for(key)
	if usual in [int(found.supplier),int(best.supplier)]: return int(found.supplier)==usual
	return int(found.total)<int(best.total)

## Places the purchase the player confirmed, through the ordinary purchase actions. All of it or nothing.
static func buy(model, key, supplier: int, lots: int) -> String:
	if key is String: return ItemInventory.receive(model,key,lots)
	if lots<1 or lots>MAX_LOTS or supplier<0 or supplier>=model.SUPPLIERS.size(): return "Choose a valid material and supplier."
	var total: int=lots*model.material_quote(key,supplier)
	if model.s.cash<total: return "Insufficient cash for this delivery. Wait for customer payments or choose a cheaper option."
	for index in lots: model.buy_material(key,supplier)
	return "%s: %d %s for %s. Arrival in %dm." % [model.SUPPLIERS[supplier].name,lots*model.SUPPLY_LOT,model.MATERIALS[key],model.dollars(total),model.supplier_lead(supplier)]
