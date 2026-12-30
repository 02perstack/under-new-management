extends RefCounted
const PlannerZones=preload("res://game/sim/planner_zones.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const L=preload("res://game/ui/localization.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")

## Traffic is observed on a clone using the site's configured aisle entry limit.
## With a `film`, every minute is kept too: where each person stood, what they did and whether they were away, the machines at work, the orders out.
static func analyze(model, minutes: int, film=null) -> Dictionary:
	var sample=model.copy_model()
	var result={
		"minutes":0,"unladen_steps":0,"material_steps":0,"tiles":{},
		"shared_tiles":0,"overlap_tiles":0,"crossings":0,"mixed_crossings":0,"peak":0,
		"belt_batch_minutes":0,"terminal_worker_minutes":0,"terminal_overlap_tiles":0,"blocked_aisle_tiles":0,
		"station_block_minutes":0,"belt_buffer_minutes":0,"dispatch_minutes":0,"delivered":0,"on_time":0,
		"aisle_capacity":sample.s.get("site",{}).get("aisle_capacity",0),"aisle_wait_minutes":0,
		"service_wait_minutes":0,"waits":[],
	}
	var open_waits: Dictionary={}
	var initial_completed: int=sample.s.completed
	var initial_on_time: int=sample.on_time()
	var layout=belt_tiles(sample)
	var zones=PlannerZones.tiles(sample.s.get("site",{}))
	for cell in layout:
		if layout[cell]=="interior" and zones.get(cell)=="aisle":
			result.blocked_aisle_tiles+=1
			tile_counts(result.tiles,cell).aisle_blocked=true
	var transfers=physical_transfers(sample)
	if film!=null: film.merge({"frames":[frame(sample)],"end":sample})
	while result.minutes<minutes and not sample.shift_ended():
		var previous: Array[Vector2i]=[]
		var carrying: Array[bool]=[]
		for worker in sample.s.workers:
			previous.append(sample.cell_vec(worker.cell))
			carrying.append(worker.task=="Carrying")
		sample.tick()
		result.minutes+=1
		if film!=null: film.frames.append(frame(sample))
		# AUD-06: batch-minutes a finished batch spends getting off the site.
		for job in sample.s.jobs:
			if job.status=="Ready to dispatch" or (job.status=="In transit" and job.has("dispatch_route") and sample.s.minute<job.delivery_due-sample.TRANSIT_TIME):
				result.dispatch_minutes+=1
		var occupants: Dictionary={}
		var walked: Dictionary={}
		for index in previous.size():
			var worker: Dictionary=sample.s.workers[index]
			if sample.worker_incident_active(worker): continue
			var cell: Vector2i=sample.cell_vec(worker.cell)
			occupants[cell]=int(occupants.get(cell,0))+1
			var counts=tile_counts(result.tiles,cell)
			if worker.has("aisle_wait_tile"):
				var target: Vector2i=sample.cell_vec(worker.aisle_wait_tile)
				tile_counts(result.tiles,target).aisle_wait_minutes+=1
				if int(worker.get("job",-1))>=0: tile_counts(result.tiles,target).orders[int(worker.job)]=true
				result.aisle_wait_minutes+=1
				record_wait(result,open_waits,sample,"aisle",target,int(worker.get("job",-1)),str(worker.name),"")
			if int(worker.get("job",-1))>=0 and int(worker.get("station",-1))>=0:
				var failure: String=service_failure(sample,sample.s.stations[worker.station])
				if not failure.is_empty():
					result.service_wait_minutes+=1
					record_wait(result,open_waits,sample,"service",sample.service_cell(worker.station),int(worker.job),str(worker.name),failure)
			counts.peak=maxi(counts.peak,occupants[cell])
			result.peak=maxi(result.peak,counts.peak)
			if cell==previous[index]: continue
			measure_crossing(walked,previous[index],cell,carrying[index],result)
			if carrying[index]:
				counts.material+=1
				result.material_steps+=1
				if int(worker.get("job",-1))>=0: counts.orders[int(worker.job)]=true
			else:
				counts.unladen+=1
				result.unladen_steps+=1
		for cell in occupants:
			if occupants[cell]>1: result.tiles[cell].overlap+=1
		for index in sample.s.stations.size():
			if sample.s.stations[index].has("blocked_job"):
				var point: Vector2i=sample.service_cell(index)
				tile_counts(result.tiles,point).station_block_minutes+=1
				result.station_block_minutes+=1
				record_wait(result,open_waits,sample,"output",point,int(sample.s.stations[index].blocked_job),sample.station_name(sample.s.stations[index]),
					service_failure(sample,sample.s.stations[index]))
		var active=physical_transfers(sample)
		measure_belts(sample,transfers,active,occupants,result)
		for id in active:
			var transfer: Dictionary=active[id]
			if transfer.link.get("route",[]).is_empty(): continue
			var down: bool=sample.link_outage_active(transfer.link)
			if not down and (int(transfer.remaining)>0 or not sample.belt_buffer_full(transfer.link)): continue
			if down: result.service_wait_minutes+=1
			record_wait(result,open_waits,sample,"service" if down else "belt",sample.cell_vec(transfer.link.route.back()),int(id),"belt","belt outage" if down else "")
		transfers=active
	for counts in result.tiles.values():
		if counts.unladen>0 and counts.material>0: result.shared_tiles+=1
		if counts.overlap>0: result.overlap_tiles+=1
		if counts.terminal_worker_minutes>0: result.terminal_overlap_tiles+=1
	result.delivered=sample.s.completed-initial_completed
	result.on_time=sample.on_time()-initial_on_time
	for wait in result.waits: wait.event=event_before(sample,int(wait.order),int(wait.from))
	return result

static func frame(model) -> Dictionary:
	var busy: Array=[]
	for worker in model.s.workers:
		if worker.task=="Processing" and int(worker.get("station",-1))>=0 and int(worker.station) not in busy: busy.append(int(worker.station))
	return {"crew":model.s.workers.map(func(worker): return [Vector2(model.cell_vec(worker.cell)),worker.task,model.worker_incident_active(worker)]),"busy":busy,"out":int(model.s.completed)}

## #19: one wait on one order at one place; consecutive minutes extend it, so every reported minute is in a record.
static func record_wait(result: Dictionary, open_waits: Dictionary, model, kind: String, cell: Vector2i, order: int, who: String, failure: String) -> void:
	var minute: int=int(model.s.minute)
	var key: String="%s|%d|%s|%s|%s" % [kind,order,who,cell,failure]
	var wait: Dictionary=open_waits.get(key,{})
	if wait.is_empty() or int(wait.to)<minute-1:
		wait={"kind":kind,"cell":cell,"order":order,"who":who,"failure":failure,"from":minute,"to":minute,"minutes":0,
			"reason":str(model.reason(model.s.jobs[order])) if order>=0 and order<model.s.jobs.size() else "","event":""}
		result.waits.append(wait)
		open_waits[key]=wait
	wait.to=minute
	wait.minutes+=1

static func service_failure(model, station: Dictionary) -> String:
	if station.get("broken",false): return "machine breakdown"
	if station.get("stop_work",false): return "stop-work"
	if station.has("holds"): return "quality hold"
	if model.link_outage_active(station): return "machine outage"
	if not model.active_safety_hold(station).is_empty(): return "safety hold"
	return ""

## The order's last recorded event at or before the wait began.
static func event_before(model, order: int, minute: int) -> String:
	if order<0 or order>=model.s.jobs.size(): return ""
	var found: String=""
	for line in model.s.jobs[order].get("trace",[]):
		if trace_minute(str(line))<=minute: found=str(line)
	return found

static func wait_text(wait: Dictionary) -> String:
	var kinds: Dictionary={"aisle":"aisle entry","output":"full station output","belt":"full belt destination","service":"service failure"}
	var text: String=L.f("Minutes %d–%d · %s · order %d · %s · %d minute(s) · at (%d, %d)",[int(wait.from),int(wait.to),L.t(kinds[wait.kind]),int(wait.order)+1,str(wait.who),int(wait.minutes),wait.cell.x,wait.cell.y])
	if not str(wait.failure).is_empty(): text+="\n"+L.f("Cause: %s",L.t(str(wait.failure)))
	if not str(wait.reason).is_empty(): text+="\n"+L.dynamic(str(wait.reason))
	text+="\n"+(L.f("Recorded event: %s",L.dynamic(str(wait.event))) if not str(wait.event).is_empty() else L.t("No earlier order event; this study minute is the record."))
	return text

static func measure_crossing(walked: Dictionary, from: Vector2i, to: Vector2i, carrying: bool, result: Dictionary) -> void:
	var lane=1 if carrying else 0
	var opposite=Vector4i(to.x,to.y,from.x,from.y)
	var reverse: Array=walked.get(opposite,[0,0])
	var crossings: int=reverse[0]+reverse[1]
	if crossings>0:
		var mixed: int=reverse[1-lane]
		for point in [from,to]:
			var counts=tile_counts(result.tiles,point)
			counts.crossings+=crossings
			counts.mixed_crossings+=mixed
		result.crossings+=crossings
		result.mixed_crossings+=mixed
	var edge=Vector4i(from.x,from.y,to.x,to.y)
	if not walked.has(edge): walked[edge]=[0,0]
	walked[edge][lane]+=1

static func belt_tiles(model) -> Dictionary:
	var tiles: Dictionary={}
	for link in model.s.get("links",[]):
		var route: Array=link.get("route",[])
		for index in route.size():
			var cell: Vector2i=model.cell_vec(route[index])
			tiles[cell]="terminal" if index==0 or index==route.size()-1 else "interior"
	return tiles

static func physical_transfers(model) -> Dictionary:
	var transfers: Dictionary={}
	var links: Array=model.s.get("links",[])
	if links.is_empty(): return transfers
	for job in model.s.jobs:
		if job.status!="Automated transfer": continue
		var link: Dictionary=links[job.transfer_link]
		if link.get("route",[]).is_empty(): continue
		transfers[job.id]={"link":link,"remaining":job.transfer_remaining}
	return transfers

static func measure_belts(model, previous: Dictionary, active: Dictionary, occupants: Dictionary, result: Dictionary) -> void:
	var terminals: Dictionary={}
	for id in active:
		var transfer: Dictionary=active[id]
		var route: Array=transfer.link.route
		var progress=clampf(1.0-float(transfer.remaining)/float(transfer.link.minutes),0,1)
		var index=roundi(progress*(route.size()-1))
		var cell: Vector2i=model.cell_vec(route[index])
		tile_counts(result.tiles,cell).belt_batch_minutes+=1
		result.belt_batch_minutes+=1
		if transfer.remaining<=0 and not model.link_outage_active(transfer.link) and model.belt_buffer_full(transfer.link):
			tile_counts(result.tiles,cell).belt_buffer_minutes+=1
			result.belt_buffer_minutes+=1
		if index==0 or index==route.size()-1: terminals[cell]=true
	for id in previous:
		if id not in active:
			var destination: Vector2i=model.cell_vec(previous[id].link.to)
			terminals[destination]=true
	for cell in terminals:
		var people: int=occupants.get(cell,0)
		if people==0: continue
		tile_counts(result.tiles,cell).terminal_worker_minutes+=people
		result.terminal_worker_minutes+=people

static func tile_counts(tiles: Dictionary, cell: Vector2i) -> Dictionary:
	if not tiles.has(cell):
		tiles[cell]={
			"unladen":0,"material":0,"peak":0,"overlap":0,"crossings":0,"mixed_crossings":0,
			"belt_batch_minutes":0,"terminal_worker_minutes":0,"aisle_blocked":false,
			"station_block_minutes":0,"belt_buffer_minutes":0,"aisle_wait_minutes":0,"orders":{},
		}
	return tiles[cell]

static func hotspots(study: Dictionary) -> Array[Vector2i]:
	var points: Array[Vector2i]=[]
	for cell in study.tiles:
		var counts: Dictionary=study.tiles[cell]
		if counts.aisle_blocked or counts.overlap>0 or counts.crossings>0 or counts.terminal_worker_minutes>0 \
			or counts.station_block_minutes>0 or counts.belt_buffer_minutes>0 or counts.aisle_wait_minutes>0:
			points.append(cell)
	points.sort_custom(func(a,b):
		var ac: Dictionary=study.tiles[a]
		var bc: Dictionary=study.tiles[b]
		var a_delay: int=ac.station_block_minutes+ac.belt_buffer_minutes+ac.aisle_wait_minutes
		var b_delay: int=bc.station_block_minutes+bc.belt_buffer_minutes+bc.aisle_wait_minutes
		if a_delay!=b_delay: return a_delay>b_delay
		if ac.aisle_blocked!=bc.aisle_blocked: return ac.aisle_blocked
		if ac.terminal_worker_minutes!=bc.terminal_worker_minutes: return ac.terminal_worker_minutes>bc.terminal_worker_minutes
		if ac.crossings!=bc.crossings: return ac.crossings>bc.crossings
		if ac.overlap!=bc.overlap: return ac.overlap>bc.overlap
		return a.y<b.y if a.y!=b.y else a.x<b.x
	)
	return points


# ---------------------------------------------------------------- Logistics diagnosis

const HANDOFF_DONE="Automated handoff completed"

static func trace_minute(line: String) -> int:
	return int(line.get_slice("m",0))

## One minute of one link's counters, added to `result`; returns the orders on it now. `on_link` held them a minute ago.
static func count_minute(sample, link_index: int, link: Dictionary, on_link: Dictionary, result: Dictionary, moved: Dictionary) -> Dictionary:
	var ends: Array=[sample.cell_vec(link.route.front()),sample.cell_vec(link.route.back())] if not link.get("route",[]).is_empty() else [sample.cell_vec(link.from),sample.cell_vec(link.to)]
	var now: Dictionary={}
	var queue: int=0
	for job in sample.s.jobs:
		if job.status=="Automated transfer" and int(job.transfer_link)==link_index:
			now[int(job.id)]=true
			moved[int(job.id)]=true
			if int(job.transfer_remaining)<=0 and sample.belt_buffer_full(link): result.blocked_minutes=int(result.blocked_minutes)+1
		elif job.status=="Waiting" and job.cell==link.from: queue+=1
		if on_link.has(int(job.id)) and not (job.status=="Automated transfer" and int(job.get("transfer_link",-1))==link_index):
			result.throughput=int(result.throughput)+1
	result.peak_in_transit=maxi(int(result.peak_in_transit),now.size())
	result.queue_minutes=int(result.queue_minutes)+queue
	result.peak_queue=maxi(int(result.peak_queue),queue)
	for worker in sample.s.workers:
		if sample.cell_vec(worker.cell) in ends: result.terminal_people_minutes=int(result.terminal_people_minutes)+1
	return now

## PX-037: one belt or automated link watched for `minutes` on a clone: queue (batches waiting at its
## start while it is full), throughput (handoffs completed), peak in transit, contention (minutes a
## finished batch could not leave because the destination buffer was full, and people standing on its
## end tiles) and the orders it moved. `recorded_handoffs` recounts completions from the orders' own
## trace events so the diagnosis can be checked against what the simulation recorded.
static func link_diagnosis(model, link_index: int, minutes: int) -> Dictionary:
	var sample=model.copy_model()
	var links: Array=sample.s.get("links",[])
	var result: Dictionary={"link":link_index,"minutes":0,"queue_minutes":0,"peak_queue":0,"throughput":0,"peak_in_transit":0,
		"blocked_minutes":0,"terminal_people_minutes":0,"orders":[],"recorded_handoffs":0,"from":[],"to":[]}
	if link_index<0 or link_index>=links.size(): return result
	var link: Dictionary=links[link_index]
	result.from=link.from.duplicate()
	result.to=link.to.duplicate()
	var start_minute: int=int(sample.s.minute)
	var moved: Dictionary={}
	while result.minutes<minutes and not sample.shift_ended():
		var on_link: Dictionary={}
		for job in sample.s.jobs:
			if job.status=="Automated transfer" and int(job.transfer_link)==link_index: on_link[int(job.id)]=true
		sample.tick()
		result.minutes+=1
		count_minute(sample,link_index,link,on_link,result,moved)
	for job in sample.s.jobs:
		if not moved.has(int(job.id)): continue
		result.orders.append(int(job.id))
		for line in job.get("trace",[]):
			if str(line).contains(HANDOFF_DONE) and trace_minute(str(line))>start_minute: result.recorded_handoffs+=1
	return result


## PX-037: an aisle or crossing tile group from analyze(): people steps through it (throughput),
## minutes people waited to enter (queue), crossings and mixed crossings (contention) and the peak.
static func aisle_diagnosis(study: Dictionary, cells: Array) -> Dictionary:
	var result: Dictionary={"cells":cells,"throughput":0,"queue_minutes":0,"crossings":0,"mixed_crossings":0,"peak":0,"material_steps":0,"orders":[]}
	for cell in cells:
		if not study.tiles.has(cell): continue
		var counts: Dictionary=study.tiles[cell]
		result.throughput+=int(counts.unladen)+int(counts.material)
		result.material_steps+=int(counts.material)
		result.queue_minutes+=int(counts.aisle_wait_minutes)
		result.crossings+=int(counts.crossings)
		result.mixed_crossings+=int(counts.mixed_crossings)
		result.peak=maxi(result.peak,int(counts.peak))
		for order in counts.orders:
			if order not in result.orders: result.orders.append(order)
	result.orders.sort()
	return result


## PX-038 / AUD-06: two layouts run against the same orders for `minutes`. Waiting splits into aisle
## entry, station output and belt buffer minutes; `crossings` lists the tiles whose waiting or crossing
## counts differ between the layouts, worst first, so the result names the crossings that matter.
static func compare_layouts(first, second, minutes: int) -> Dictionary:
	var orders=func(model): return model.s.jobs.map(func(job): return [int(job.id),int(job.get("due",0)),int(job.get("units",1))])
	var a: Dictionary=analyze(first,minutes)
	var b: Dictionary=analyze(second,minutes)
	var summary=func(study: Dictionary) -> Dictionary:
		return {"aisle_wait_minutes":study.aisle_wait_minutes,"station_block_minutes":study.station_block_minutes,
			"belt_buffer_minutes":study.belt_buffer_minutes,"waiting":study.aisle_wait_minutes+study.station_block_minutes+study.belt_buffer_minutes,
			"crossings":study.crossings,"mixed_crossings":study.mixed_crossings,"delivered":study.delivered,"on_time":study.on_time,
			"labour_steps":study.unladen_steps+study.material_steps,"transfer_minutes":study.belt_batch_minutes,"dispatch_minutes":study.dispatch_minutes,
			"blocked_aisle_tiles":study.blocked_aisle_tiles,"terminal_worker_minutes":study.terminal_worker_minutes}
	var changed: Array=[]
	var cells: Dictionary={}
	for cell in a.tiles: cells[cell]=true
	for cell in b.tiles: cells[cell]=true
	for cell in cells:
		var ac: Dictionary=a.tiles.get(cell,tile_counts({},cell))
		var bc: Dictionary=b.tiles.get(cell,tile_counts({},cell))
		var delta: int=absi(int(ac.aisle_wait_minutes)-int(bc.aisle_wait_minutes))+absi(int(ac.crossings)-int(bc.crossings))
		if delta>0: changed.append({"cell":cell,"delta":delta,"first":{"aisle_wait_minutes":ac.aisle_wait_minutes,"crossings":ac.crossings},"second":{"aisle_wait_minutes":bc.aisle_wait_minutes,"crossings":bc.crossings}})
	changed.sort_custom(func(x,y): return x.delta>y.delta if x.delta!=y.delta else (x.cell.y<y.cell.y if x.cell.y!=y.cell.y else x.cell.x<y.cell.x))
	return {"same_orders":orders.call(first)==orders.call(second),"minutes":mini(a.minutes,b.minutes),
		"first":summary.call(a),"second":summary.call(b),"crossings":changed}


## #229: two layouts, link by link. Each automated link (matched by position, with its ends named) is watched for
## `minutes` on a clone of each layout; material waits where batches queue at its start or sit finished at its end
## (`wait_minutes`). `change` is second minus first, so a negative change means material waits less in the second layout.
## Rows come worst difference first; a link present in only one layout has the other side empty.
static func compare_links(first, second, minutes: int) -> Dictionary:
	var count: int=maxi(first.s.get("links",[]).size(),second.s.get("links",[]).size())
	var rows: Array=[]
	for index in count:
		var sides: Array=[]
		for model in [first,second]:
			if index>=model.s.get("links",[]).size():
				sides.append({})
				continue
			var d: Dictionary=link_diagnosis(model,index,minutes)
			sides.append({"wait_minutes":int(d.queue_minutes)+int(d.blocked_minutes),"queue_minutes":int(d.queue_minutes),"blocked_minutes":int(d.blocked_minutes),
				"throughput":int(d.throughput),"from":d.from,"to":d.to})
		var ends: Dictionary=sides[0] if not sides[0].is_empty() else sides[1]
		rows.append({"link":index,"from":ends.from,"to":ends.to,"first":sides[0],"second":sides[1],
			"change":int(sides[1].get("wait_minutes",0))-int(sides[0].get("wait_minutes",0))})
	rows.sort_custom(func(x,y): return absi(x.change)>absi(y.change) if absi(x.change)!=absi(y.change) else x.link<y.link)
	return {"minutes":minutes,"links":rows}


## HF-24: what a door, crossing or aisle tile carries: people walking through it now, batches whose way
## to their next machine crosses it, and machines whose supply walk from receiving crosses it.
static func affected_at(model, cells: Array) -> Dictionary:
	var out: Dictionary={"people":[],"loads":[],"operations":[]}
	var entry: Vector2i=model.receiving_cell()
	var crosses=func(path: Array) -> bool: return path.any(func(step): return model.cell_vec(step) in cells)
	for worker in model.s.workers:
		if not worker.has("departed") and (model.cell_vec(worker.cell) in cells or crosses.call(worker.get("path",[]))): out.people.append(str(worker.name))
	for index in model.s.stations.size():
		var target: Vector2i=model.service_cell(index)
		if target in cells or crosses.call(model.path_between(entry,target)): out.operations.append(index)
	for job in model.s.jobs:
		if not OrderStatus.is_on_floor(job): continue
		var from: Vector2i=model.cell_vec(job.cell)
		var kind_stations: Array=range(model.s.stations.size()).filter(func(index): return int(model.s.stations[index].kind)==int(job.stage))
		var targets: Array=[model.dispatch_cell()] if job.status=="Ready to dispatch" else kind_stations.map(func(index): return model.service_cell(index))
		if from in cells or targets.any(func(target): return crosses.call(model.path_between(from,target))): out.loads.append(int(job.id))
	return out


# ---------------------------------------------------------------- Traffic exposure (MF-023)

## ACC-270 (MF-023): people and powered vehicles watched together on a clone, before anything has
## happened on the real floor. A pedestrian within one tile of a powered unit (other than its own
## driver) is one exposure minute; a parked unit with nobody on it is not counted. A tile both crossed
## is a crossing. Warnings name the congested
## crossings, worst first, and say when a machine blocks the sight line (a blind crossing).
static func vehicle_exposure(model, minutes: int) -> Dictionary:
	var sample=model.copy_model()
	var result: Dictionary={"minutes":0,"pedestrian_steps":0,"vehicle_steps":0,"exposure_minutes":0,"tiles":{},
		"delivered":0,"on_time":0,"pallets_handled":0,"completed":0}
	var initial_completed: int=int(sample.s.completed)
	var initial_on_time: int=sample.on_time()
	var handled=func(state) -> int:
		var total: int=0
		for truck in state.get("fleet",{}).get("trucks",[]): total+=int(truck.handled)
		return total
	var initial_handled: int=handled.call(sample.s)
	var units: Array=sample.s.get("fleet",{}).get("units",[])
	var powered: Array=units.map(func(unit): return Vehicles.powered(Vehicles.row(unit.type)))
	while result.minutes<minutes and not sample.shift_ended():
		var people: Array=sample.s.workers.map(func(worker): return sample.cell_vec(worker.cell))
		var fleet_cells: Array=units.map(func(unit): return sample.cell_vec(unit.cell))
		sample.tick()
		result.minutes+=1
		var vehicles: Array[Vector2i]=[]
		for index in units.size():
			if not powered[index]: continue
			var cell: Vector2i=sample.cell_vec(units[index].cell)
			if cell==fleet_cells[index] and int(units[index].get("operator",-1))<0: continue   # parked and unattended
			vehicles.append(cell)
			if cell!=fleet_cells[index]:
				result.vehicle_steps+=1
				exposure_counts(result.tiles,cell).vehicle+=1
		var drivers: Dictionary={}
		for unit in units: drivers[int(unit.get("operator",-1))]=true
		for index in sample.s.workers.size():
			var worker: Dictionary=sample.s.workers[index]
			if drivers.has(index) or worker.task==Vehicles.DUTY or sample.worker_incident_active(worker): continue
			var cell: Vector2i=sample.cell_vec(worker.cell)
			if cell!=people[index]:
				result.pedestrian_steps+=1
				exposure_counts(result.tiles,cell).pedestrian+=1
			for vehicle in vehicles:
				if absi(vehicle.x-cell.x)<=1 and absi(vehicle.y-cell.y)<=1:
					result.exposure_minutes+=1
					exposure_counts(result.tiles,cell).near+=1
					break
	result.completed=int(sample.s.completed)-initial_completed
	result.delivered=result.completed
	result.on_time=sample.on_time()-initial_on_time
	result.pallets_handled=handled.call(sample.s)-initial_handled
	result.crossing_tiles=result.tiles.keys().filter(func(cell): return result.tiles[cell].pedestrian>0 and result.tiles[cell].vehicle>0).size()
	return result

static func exposure_counts(tiles: Dictionary, cell: Vector2i) -> Dictionary:
	if not tiles.has(cell): tiles[cell]={"pedestrian":0,"vehicle":0,"near":0}
	return tiles[cell]

## Named warnings for tiles both people and powered vehicles cross, worst first.
static func crossing_warnings(model, study: Dictionary) -> Array:
	var marked: Array=model.s.get("fleet",{}).get("crossings",[])
	var rows: Array=[]
	for cell in study.tiles:
		var counts: Dictionary=study.tiles[cell]
		if counts.pedestrian<=0 or counts.vehicle<=0: continue
		var blind: bool=false
		for step in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			if model.floor_has(cell+step) and model.blocked(cell+step): blind=true
		var text: String="Congested crossing at column %d, row %d: %d pedestrian and %d vehicle passes, %d close approaches." % [cell.x+1,cell.y+1,counts.pedestrian,counts.vehicle,counts.near]
		if blind: text+=" Blind crossing: a machine blocks the sight line."
		if [cell.x,cell.y] in marked: text+=" Marked crossing."
		rows.append({"cell":cell,"score":mini(counts.pedestrian,counts.vehicle)+counts.near,"blind":blind,"text":text})
	rows.sort_custom(func(a,b): return a.score>b.score if a.score!=b.score else (a.cell.y<b.cell.y if a.cell.y!=b.cell.y else a.cell.x<b.cell.x))
	return rows

## Two layouts or traffic plans against the same orders: exposure, travel and service side by side.
static func compare_vehicle_exposure(first, second, minutes: int) -> Dictionary:
	var orders=func(model): return model.s.jobs.map(func(job): return [int(job.id),int(job.get("due",0)),int(job.get("units",1))])
	var summary=func(study: Dictionary) -> Dictionary:
		return {"exposure_minutes":study.exposure_minutes,"crossing_tiles":study.crossing_tiles,"pedestrian_steps":study.pedestrian_steps,
			"vehicle_steps":study.vehicle_steps,"travel":study.pedestrian_steps+study.vehicle_steps,"completed":study.completed,
			"on_time":study.on_time,"pallets_handled":study.pallets_handled}
	var a: Dictionary=vehicle_exposure(first,minutes)
	var b: Dictionary=vehicle_exposure(second,minutes)
	return {"same_orders":orders.call(first)==orders.call(second),"minutes":mini(a.minutes,b.minutes),"first":summary.call(a),"second":summary.call(b)}
