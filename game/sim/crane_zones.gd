extends RefCounted
## Crane lift ability (ACC-052). A machine is crane-served when one of its footprint tiles lies
## under an overhead crane runway bay (scenario s.workplace.overhead_cranes or a placed catalogue h07
## runway) or within the 2-tile reach of a placed jib crane (h08), and the crane's safe working load
## covers the machine's workpiece rating.
##
## Rule (one small, documented effect): a product changeover at a crane-served machine rated for
## workpieces of HEAVY_KG or more takes half as long, rounded up (never below 1 minute), because dies,
## fixtures and heavy parts are lifted by the crane instead of by hand or forklift. Overhead cranes need a
## worker holding a crane licence on the roster; a jib crane needs no licence. The order trace records the
## cut. Without a crane, or for lighter machines, the setup time is unchanged.
##
## The assisted setup books the crane and one operator for its length: the person setting up when they
## may drive it, otherwise a free licensed worker (put on vehicle duty). One booking per crane and per
## operator; when neither is free the setup runs at full length. vehicles.gd releases the booking.
##
## All arithmetic is integer and minute-based (saves, Ghost copies and replays stay deterministic).

const HEAVY_KG=100
const JIB_REACH=2
const JIB_KG=500
const OVERHEAD_KG=5000


## Every crane zone on the site: {name, bounds [x,y,w,h], capacity_kg, licence, kind}.
static func zones(state: Dictionary) -> Array:
	var found: Array=[]
	var workplace=state.get("workplace",{})
	if workplace is Dictionary:
		for crane in workplace.get("overhead_cranes",[]):
			if crane is Dictionary and crane.get("bounds") is Array and crane.bounds.size()==4:
				found.append({"name":str(crane.get("name","Overhead crane")),"bounds":crane.bounds.map(func(v): return int(v)),
					"capacity_kg":int(crane.get("capacity_kg",OVERHEAD_KG)),"licence":true,"kind":"overhead"})
	var items=state.get("site_items",[])
	if not items is Array: return found
	for item in items:
		if not item is Dictionary: continue
		var cell=item.get("cell",[0,0]); var size=item.get("size",[1,1])
		if not cell is Array or not size is Array or cell.size()!=2 or size.size()!=2: continue
		match str(item.get("id","")):
			"h07":
				found.append({"name":str(item.get("link","Overhead crane")),"bounds":[int(cell[0]),int(cell[1]),int(size[0]),int(size[1])],
					"capacity_kg":OVERHEAD_KG,"licence":true,"kind":"overhead"})
			"h08":
				found.append({"name":str(item.get("link","Jib crane")),"bounds":[int(cell[0])-JIB_REACH,int(cell[1])-JIB_REACH,int(size[0])+2*JIB_REACH,int(size[1])+2*JIB_REACH],
					"capacity_kg":JIB_KG,"licence":false,"kind":"jib"})
	return found


static func covers(bounds: Array, cell: Vector2i) -> bool:
	return cell.x>=bounds[0] and cell.y>=bounds[1] and cell.x<bounds[0]+bounds[2] and cell.y<bounds[1]+bounds[3]


static func station_cells(station: Dictionary) -> Array:
	var anchor=Vector2i(int(station.cell[0]),int(station.cell[1]))
	var size=station.get("footprint",[1,1])
	var dims=Vector2i(int(size[0]),int(size[1]))
	if int(station.get("rotation",0))%2==1: dims=Vector2i(dims.y,dims.x)
	var cells: Array=[]
	for y in dims.y:
		for x in dims.x: cells.append(anchor+Vector2i(x,y))
	return cells


static func workpiece_kg(station: Dictionary) -> int:
	var limit=station.get("max_workpiece",{})
	return int(limit.get("kg",0)) if limit is Dictionary else 0


static func licensed_operator(state: Dictionary) -> bool:
	for worker in state.get("workers",[]):
		if worker is Dictionary and not worker.has("departed") and "crane" in worker.get("licences",[]): return true
	return false


## The crane zone serving a station ({} when none). Heavy-rated machines only; the crane must lift the
## machine's workpiece rating and, for an overhead crane, a licensed operator must be on the roster.
static func serving(state: Dictionary, station: Dictionary) -> Dictionary:
	var found: Array=serving_zones(state,station)
	return {} if found.is_empty() else found[0]


static func serving_zones(state: Dictionary, station: Dictionary) -> Array:
	var kg: int=workpiece_kg(station)
	if kg<HEAVY_KG: return []
	var cells: Array=station_cells(station)
	return zones(state).filter(func(zone): return int(zone.capacity_kg)>=kg and (not zone.licence or licensed_operator(state)) \
		and cells.any(func(cell): return covers(zone.bounds,cell)))


static func booked(model, zone: Dictionary) -> bool:
	return model.s.workers.any(func(worker): return worker.has("crane") and int(worker.crane.until)>int(model.s.minute) \
		and worker.crane.bounds.map(func(v): return int(v))==zone.bounds)


## Who can work this crane now, or {}. The person setting up comes first.
static func free_operator(model, setter: Dictionary, zone: Dictionary) -> Dictionary:
	if not setter.has("crane") and (not zone.licence or "crane" in setter.get("licences",[])): return setter
	if not zone.licence: return {}
	for worker in model.s.workers:
		if not worker.has("crane") and not worker.has("departed") and "crane" in worker.get("licences",[]) \
			and model.Vehicles.operator_free(model,worker): return worker
	return {}


## The worker holding the job; they stand at the station being set up.
static func job_worker(model, job: Dictionary) -> Dictionary:
	for worker in model.s.workers:
		if int(worker.get("job",-1))==int(job.get("id",-2)) and int(worker.get("station",-1))>=0 and int(worker.station)<model.s.stations.size():
			return worker
	return {}


## room_abilities.setup_minutes hook: halves a changeover at a crane-served heavy machine.
static func setup_minutes(model, job: Dictionary, base: int) -> int:
	if base<=1: return base
	var setter: Dictionary=job_worker(model,job)
	if setter.is_empty(): return base
	var found: Array=serving_zones(model.s,model.s.stations[int(setter.station)])
	if found.is_empty(): return base
	var minutes: int=ceili(base/2.0)
	for zone in found:
		if booked(model,zone): continue
		var operator: Dictionary=free_operator(model,setter,zone)
		if operator.is_empty(): continue
		# Limit: the booking lasts the planned setup minutes; a paused setup does not extend it.
		model.crane_lifts+=1
		operator.crane={"bounds":zone.bounds.duplicate(),"until":int(model.s.minute)+minutes}
		if int(operator.get("job",-1))<0: operator.task=model.Vehicles.DUTY
		model.trace_order(job,"%s: heavy tooling lifted by crane, setup cut from %dm to %dm." % [zone.name,base,minutes])
		return minutes
	model.trace_order(job,"%s: crane or licensed operator busy, setup takes %dm." % [found[0].name,base])
	return base
