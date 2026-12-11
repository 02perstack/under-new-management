extends RefCounted
## HF-22: named areas on the site, each with the stock it may hold, its capacity and who may work in it.
## Lead-only access is enforced where work is assigned (planner_rooms.access_issue); stock, capacity and
## vehicle breaches are reported, because refusing them mid-shift would strand batches.

const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const STOCK=["any","raw","wip","finished","quarantine","none"]
const STOCK_NAMES={"any":"Any stock","raw":"Raw stock","wip":"Work in progress","finished":"Finished goods","quarantine":"Quarantine","none":"No stock"}
const ACCESS=["anyone","lead"]
const MAX_AREAS=32

static func valid(site: Dictionary) -> bool:
	var areas=site.get("areas",[])
	if not areas is Array or areas.size()>MAX_AREAS: return false
	for area in areas:
		if not area is Dictionary or not area.get("name") is String or area.name.is_empty() or area.name.length()>48: return false
		if area.get("stock") not in STOCK or area.get("access") not in ACCESS or not area.get("vehicles") is bool: return false
		if not Units.whole(area.get("capacity"),0,99) or not area.get("tiles") is Array or area.tiles.is_empty(): return false
		for point in area.tiles:
			if not point is Array or point.size()!=2 or not Units.whole(point[0],0,int(site.width)-1) or not Units.whole(point[1],0,int(site.height)-1): return false
	return true

## The record an area template starts with; the author edits it afterwards.
static func from_template(site: Dictionary, template: String, kind: String, tiles: Array) -> Dictionary:
	var stock: String="none" if kind=="aisle" else "any"
	if template=="Quarantine buffer": stock="quarantine"
	elif template in ["Finished goods","Dispatch staging","Carrier consolidation","Packing queue"]: stock="finished"
	elif template in ["Sheet stock","Bar stock","Component bins","Receiving staging","Putaway staging"]: stock="raw"
	var name: String=template
	var number: int=2
	while site.get("areas",[]).any(func(area): return area.name==name):
		name="%s %d" % [template,number]
		number+=1
	return {"name":name,"tiles":tiles,"stock":stock,"capacity":0 if stock=="none" else mini(99,tiles.size()),
		"access":"anyone","vehicles":template not in ["Pedestrian aisle","Main walkway"]}

static func has_cell(area: Dictionary, cell: Vector2i) -> bool:
	return area.tiles.any(func(point): return int(point[0])==cell.x and int(point[1])==cell.y)

static func at(site: Dictionary, cell: Vector2i) -> Dictionary:
	for area in site.get("areas",[]):
		if has_cell(area,cell): return area
	return {}

static func stock_of(model, job: Dictionary) -> String:
	if not model.held_material_lots(job).is_empty(): return "quarantine"
	if job.status in ["Ready to dispatch","Component ready"]: return "finished"
	return "raw" if int(job.stage)==0 and job.status in ["Waiting","Assigned"] else "wip"

## Who and what is in an area now, and which of its rules are broken.
static func occupancy(model, area: Dictionary) -> Dictionary:
	var people: Array=[]
	for worker in model.s.workers:
		if not worker.has("departed") and has_cell(area,model.cell_vec(worker.cell)): people.append("%s (%s)" % [worker.name,worker.task])
	var loads: Array=model.s.jobs.filter(func(job): return OrderStatus.is_on_floor(job) and has_cell(area,model.cell_vec(job.cell)))
	var breaches: Array=[]
	if area.stock!="any":
		var wrong: int=loads.filter(func(job): return stock_of(model,job)!=area.stock).size()
		if wrong>0: breaches.append("%d batch(es) of stock this area does not allow." % wrong)
	if int(area.capacity)>0 and loads.size()>int(area.capacity): breaches.append("Over capacity: %d of %d batches." % [loads.size(),int(area.capacity)])
	if not area.vehicles and model.s.get("fleet",{}).get("units",[]).any(func(unit): return has_cell(area,model.cell_vec(unit.cell))):
		breaches.append("A vehicle is in an area closed to vehicles.")
	return {"people":people,"loads":loads.map(func(job): return int(job.id)),"breaches":breaches}
