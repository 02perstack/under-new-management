extends RefCounted

const Model=preload("res://game/sim/simulation.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const PlannerTerrain=preload("res://game/sim/planner_terrain.gd")
const PlannerZones=preload("res://game/sim/planner_zones.gd")
const PlannerStructure=preload("res://game/sim/planner_structure.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const PlanAdoption=preload("res://game/sim/plan_adoption.gd")
const ItemInventory=preload("res://game/sim/item_inventory.gd")
const SupplierPerformance=preload("res://game/sim/supplier_performance.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const ReplayObjectives=preload("res://game/sim/replay_objectives.gd")
const Reflection=preload("res://game/sim/reflection.gd")

## JSON numbers load as floats; whole floats become ints. Every save, comparison and scenario reader uses this.
static func normalize(value):
	if value is Dictionary:
		for key in value: value[key]=normalize(value[key])
	elif value is Array:
		for i in value.size(): value[i]=normalize(value[i])
	elif value is float and value==floor(value): return int(value)
	return value

static func numbers(record: Dictionary, fields: Array) -> bool:
	for field in fields:
		var value=record.get(field)
		if not (value is int or value is float) or not is_finite(float(value)): return false
	return true

static func coordinate(value) -> bool:
	return value is Array and value.size()==2 and Units.whole(value[0],0,Model.MAX_SITE_SIZE-1) and Units.whole(value[1],0,Model.MAX_SITE_SIZE-1)

static func valid_counter_record(record, fields: Array) -> bool:
	if not record is Dictionary: return false
	for field in fields:
		if not Units.whole(record.get(field),0,2147483647): return false
	return true

static func windows(value) -> bool:
	if not value is Array: return false
	for interval in value:
		if not interval is Array or interval.size()!=2 or not Units.whole(interval[0],0,2147483647) or not Units.whole(interval[1],int(interval[0])+1,2147483647): return false
	return true

static func check_site(site) -> bool:
	if not site is Dictionary: return false
	if site.is_empty(): return true
	if not Units.whole(site.get("width"),Model.MIN_SITE_SIZE,Model.MAX_SITE_SIZE) or not Units.whole(site.get("height"),Model.MIN_SITE_SIZE,Model.MAX_SITE_SIZE): return false
	if not coordinate(site.get("receiving")) or (site.has("dispatch") and not coordinate(site.dispatch)): return false
	if not Units.whole(site.get("aisle_capacity",0),0,8): return false
	if site.has("tile_cm") and not Units.whole(site.tile_cm,25,500): return false
	if not Units.valid_tile_tenths(site) or not Units.valid_underlay(site): return false
	if not Model.CraneBay.valid_bay(site): return false
	var mask=site.get("mask",[])
	if not mask is Array or (not mask.is_empty() and mask.size()!=site.height): return false
	for row in mask:
		if not row is String or row.length()!=site.width or not row.replace(".","").replace("#","").is_empty(): return false
	if PlannerTerrain.parse(site).has("error"): return false
	if PlannerZones.parse(site).has("error"): return false
	if PlannerStructure.parse(site).has("error"): return false
	if PlannerRooms.parse(site).has("error"): return false
	if not Model.MachineServices.valid_supplies(site) or not Model.SiteAreas.valid(site): return false
	return true

const ADOPTION := "The adopted plan record is invalid."

static func check_state(state) -> bool:
	return problem(state).is_empty()

## The first broken save rule, in plain words, or "" when the save is valid.
static func problem(state) -> String:
	# First: a newer game may have records and modes that the rules below call broken.
	var wrong_version: String=FileVersion.refusal(state.get("save_format"),Model.SAVE_FORMAT,Model.SAVE_FORMAT) if state is Dictionary else ""
	if not wrong_version.is_empty(): return wrong_version
	if state is Dictionary and not (Model.Ledger.valid_snapshot(state) and valid_entries(state)): return "The ledger record is invalid."
	if state is Dictionary and state.has("plan_adoption"):
		var record=state.plan_adoption
		if not record is Dictionary or not record.get("name") is String or not numbers(record,["minute","review_at","expected_on_time","expected_cash"]): return ADOPTION
		if record.name.is_empty() or not Units.whole(record.minute,0,2147483647) or not Units.whole(record.review_at,int(record.minute)+1,2147483647): return ADOPTION
		if not PlanAdoption.valid_extension(record): return ADOPTION
		if record.has("observed_on_time")!=record.has("observed_cash"): return ADOPTION
		if record.has("observed_on_time") and not numbers(record,["observed_on_time","observed_cash"]): return ADOPTION
	if state is Dictionary and not Reflection.valid(state): return "The reflection record is invalid."
	if not state is Dictionary or not numbers(state,["minute","cash","earned","travel","completed","late","released","cap","training"]): return "The save is missing its core numbers."
	if state.has("factory_finish") and not Units.whole(state.factory_finish,0,2): return "The factory finish value is invalid."
	# E6: the mode is stored, and must agree with the records that mode needs.
	if not state.get("mode") is String or state.mode not in Model.MODES or state.mode!=Model.derive_mode(state): return "The saved mode does not match its records."
	# Compared only after a type check: a crafted text value must be rejected, not raise a script error.
	if not Units.whole(state.get("stage_count"),Model.TYPES.size(),Model.TYPES.size()) or not Units.whole(state.get("save_format"),Model.SAVE_FORMAT,Model.SAVE_FORMAT): return "The save format or stage count is not supported."
	if not Model.valid_workshop_layout(state): return "The workshop layout is invalid."
	if not valid_core(state): return "Core save sections are invalid."
	if not valid_links_and_stations(state): return "Links or stations are invalid."
	if not valid_workers(state): return "Worker records are invalid."
	if not valid_crew_and_tools(state): return "Crew or tool records are invalid."
	if not valid_jobs(state): return "Job records are invalid."
	var broken: String=Model.broken_system(state)
	return "" if broken.is_empty() else "The %s record is invalid." % broken

## Load only (valid_snapshot also runs in play): screens read every journal entry, and a repeated event looks one up by ref.
static func valid_entries(state: Dictionary) -> bool:
	if not state.has(Model.Ledger.KEY): return true
	var ledger: Dictionary=state[Model.Ledger.KEY]
	for entry in ledger.entries:
		if not entry is Dictionary or not Units.whole(entry.get("minute"),0,2147483647) or not entry.get("kind") is String or not entry.get("ref") is String or not entry.get("lines") is Array: return false
	return ledger.refs.values().all(func(index): return Units.whole(index,0,ledger.entries.size()-1))

## Required lists, release rule, section shapes, business, finance, quality, crew plan and supply.
static func valid_core(state) -> bool:
	for key in ["stations","workers","jobs","events"]:
		if not state.get(key) is Array: return false
	if state.get("release_rule","Standard") not in ["Standard","Constraint"]: return false
	if state.has("casual_factory") and not state.casual_factory is bool: return false
	if state.workers.is_empty() or (state.jobs.is_empty() and not state.get("casual_factory",false)) or not state.get("policy") is String or not check_site(state.get("site",{})): return false
	for section in ["business","workplace","quality","finance","supply"]:
		if state.has(section) and not state[section] is Dictionary: return false
	if not Units.whole(state.get("completed_before_shift",0),0,2147483647): return false
	if state.has("business"):
		var business: Dictionary=state.business
		if not state.has("supply") or not Units.whole(business.get("sector"),0,Model.SECTORS.size()-1) or not Units.whole(business.get("lead"),-1,state.workers.size()-1): return false
		if not valid_history_and_product(business): return false
		if not Units.whole(business.get("purchasing_backup",-1),-1,state.workers.size()-1): return false
		if business.get("purchasing_backup",-1)>=0 and business.purchasing_backup==business.get("lead",-1): return false
		if not numbers(business,["origin","shift","trust","project","defects"]) or not business.get("contract") is String: return false
		if not Units.whole(business.get("customer_terms",0),0,Model.CUSTOMER_TERMS.size()-1) or not Units.whole(business.get("shift_start",0),0,int(state.minute)) or not Units.whole(business.get("last_start",0),0,int(business.get("shift_start",0))): return false
		if business.has("night"):
			var night=business.night
			if not night is Dictionary or not Units.whole(night.get("from"),0,int(state.minute)) or not Units.whole(night.get("until"),int(night.from)+1,int(night.from)+Model.MINUTES_PER_DAY): return false
			if not night.get("crew") is Array or night.crew.any(func(i): return not Units.whole(i,0,state.workers.size()-1)): return false
		if business.has("difficulty") and not Units.whole(business.difficulty,0,Model.DIFFICULTIES.size()-1): return false
		if business.has("demand_level") and str(business.demand_level) not in Model.DEMAND_LEVELS: return false
		if business.has("expansion_record"):
			var record=business.expansion_record
			if not valid_counter_record(record,["cost","funded_shift","target_sector","baseline_on_time","accepted_shift"]): return false
			if not Units.whole(record.target_sector,1,Model.SECTORS.size()-1) or not numbers(record,["baseline_cash"]): return false
			if record.has("read") and not record.read is bool: return false
			if record.has("accepted_checks"):
				if record.accepted_shift<=0 or not record.accepted_checks is Array or record.accepted_checks.size()>1+2*Model.TYPES.size(): return false
				for evidence in record.accepted_checks:
					if not evidence is String or evidence.length()>120: return false
			if record.has("review_shift") and (not valid_counter_record(record,["review_shift","review_on_time"]) or not numbers(record,["review_cash"])): return false
	if state.get("workplace",{}).has("commitment") and not valid_commitment(state.workplace.commitment,state.jobs): return false
	if state.get("workplace",{}).has("objective_variants") and not ReplayObjectives.problem(state.workplace.objective_variants).is_empty(): return false
	if state.has("replay_objective"):
		var question=state.replay_objective
		if not question is Dictionary or not question.get("first") is Dictionary or not numbers(question.first,question.first.keys()) or not ReplayObjectives.problem([question.get("variant")]).is_empty() or not ReplayObjectives.delay_present(state,question.variant): return false
	if state.has("finance") and not numbers(state.finance,["opening_cash","receivables","collected","expenses","next_dispatch"]): return false
	if state.get("finance",{}).has("recovery_funding") and not numbers(state.finance,["recovery_funding"]): return false
	if state.has("finance") and state.finance.has("shift"):
		var ledger=state.finance.shift
		if not ledger is Dictionary or not numbers(ledger,["cash_open","collected_open","spent_open","labor","upkeep","materials_delivered"]): return false
		for category in ["carrying","site_items"]:
			if ledger.has(category) and not numbers(ledger,[category]): return false
	if state.has("quality") and not numbers(state.quality,["first_checks","first_passes","rework_minutes"]): return false
	if state.has("crew_plan"):
		if not state.crew_plan is Array or state.crew_plan.size()!=Model.TYPES.size(): return false
		for worker in state.crew_plan:
			if not Units.whole(worker,-1,state.workers.size()-1): return false
	if state.has("supply"):
		for key in ["stock","used","received"]:
			var totals=state.supply.get(key)
			if not totals is Array or totals.size()!=Model.MATERIALS.size(): return false
			for value in totals:
				if not Units.whole(value,0,2147483647): return false
		if not state.supply.get("spare_later",[]) is Array or not state.supply.get("spare_later",[]).all(func(due): return Units.whole(due,1,2147483647)): return false
		if not state.supply.get("incoming") is Array or not numbers(state.supply,["spend"]): return false
		if not SupplierPerformance.valid_supply(state.supply,int(state.minute)): return false
		for delivery in state.supply.incoming:
			if not Model.Receiving.valid_delivery(delivery,Model.MATERIALS.size()): return false
		if not Model.Receiving.valid_state(state.supply,Model.MATERIALS.size(),int(state.minute),Model.SUPPLY_LOT,Model.SHIFT_LENGTH,state.get("workers",[])): return false
	return true

## The closed shifts and the product plan are read when the next shift opens.
static func valid_history_and_product(business: Dictionary) -> bool:
	var history=business.get("history",[])
	if not history is Array: return false
	for shift in history:
		if not valid_counter_record(shift,["shift","sector","on_time","shipped"]) or shift.sector>=Model.SECTORS.size() or not numbers(shift,["cash"]): return false
	if not business.get("engineered",{}) is Dictionary: return false
	if not business.has("product_plan"): return true
	var plan=business.product_plan
	if plan is Dictionary and not plan.get("simplified",false) is bool: return false
	return valid_counter_record(plan,["sector","module","quantity","revision"]) and plan.sector<Model.SECTORS.size() \
		and plan.module<Model.Catalog.MODULES.size() and plan.quantity>=1 and plan.quantity<=3

## Transfer links and every station.
static func valid_links_and_stations(state) -> bool:
	var links=state.get("links",[])
	if not links is Array: return false
	for link in links:
		if not link is Dictionary or not coordinate(link.get("from")) or not coordinate(link.get("to")) or not numbers(link,["minutes","capacity"]): return false
		if not windows(link.get("outages",[])): return false
		if link.has("route"):
			if not Units.whole(link.get("buffer",1),1,8): return false
			if not link.route is Array or link.route.size()<3 or link.route.size()>576: return false
			for tile in link.route:
				if not coordinate(tile): return false
	for station in state.stations:
		if not station is Dictionary or not coordinate(station.get("cell")): return false
		if station.has("cost") and not Units.whole(station.cost,1,1000000): return false
		if station.has("upgrade_spend") and not Units.whole(station.upgrade_spend,0,1000000): return false
		# kind is type-checked before valid_station_record compares it with a catalogue name's stage.
		if not Units.whole(station.get("kind"),0,Model.TYPES.size()-1) or not Units.whole(station.get("busy"),-1,state.workers.size()-1) or not Units.whole(station.get("rotation",0),0,3) or not numbers(station,["worked"]): return false
		if not Model.valid_station_record(station): return false
		if not Units.whole(station.get("equipment_level",1),1,3): return false
		if not station.get("quick_setup",false) is bool: return false
		if not station.get("stop_work",false) is bool: return false
		if station.has("planned_service"):
			var opening: int=state.get("business",{}).get("shift_start",0)
			var horizon=state.get("workplace",{}).get("run_minutes",Model.SHIFT_LENGTH)
			if not Units.whole(horizon,Model.SHIFT_LENGTH,Model.MINUTES_PER_WEEK): return false
			var deadline: int=int(state.minute)+Model.SHIFT_LENGTH if state.get("mode")=="sandbox" else maxi(opening+int(horizon),int(state.get("business",{}).get("night",{}).get("until",0)))
			if not state.has("supply") or not Units.whole(station.planned_service,opening+1,deadline-Model.SERVICE_TIME): return false
		if station.has("changeover_observation") and not valid_counter_record(station.changeover_observation,["count","minutes"]): return false
		if station.has("quick_setup_review") and (not station.get("quick_setup",false) or not valid_counter_record(station.quick_setup_review,["adopted","baseline_count","baseline_minutes","review_from","follow_count","follow_minutes"])): return false
		if station.has("tooling_trial"):
			var trial=station.tooling_trial
			if not trial is Dictionary or not numbers(trial,["start","minutes","on_time_delta","cash_delta"]): return false
			if not Units.whole(trial.start,0,int(state.minute)) or not Units.whole(trial.minutes,13,90): return false
		if not Units.whole(station.get("output_buffer",0),0,8): return false
		if not Units.whole(station.get("tool_pool",0),0,8): return false
		if station.has("blocked_job") and not Units.whole(station.blocked_job,0,state.jobs.size()-1): return false
		var size=station.get("footprint",[1,1])
		if not coordinate(size) or not Units.whole(size[0],1,6) or not Units.whole(size[1],1,6): return false
		if not Model.MachineServices.valid_station(station) or (station.has("shape") and not Model.valid_shape(station.shape,size)): return false
		if not windows(station.get("outages",[])): return false
		if not station.get("outage_cause","") is String or station.get("outage_cause","").length()>60: return false
	return true

## Every worker.
static func valid_workers(state) -> bool:
	for index in state.workers.size():
		var worker=state.workers[index]
		if not worker is Dictionary or not coordinate(worker.get("cell")) or not worker.get("skills") is Array or not worker.get("path") is Array: return false
		if not worker.get("name") is String or not worker.get("task") is String or not worker.get("note") is String or not numbers(worker,["remaining","training","train_kind","worked"]): return false
		if not Units.whole(worker.get("job"),-1,state.jobs.size()-1) or not Units.whole(worker.get("station"),-1,state.stations.size()-1): return false
		if worker.has("mentoring_partner") and (not Units.whole(worker.mentoring_partner,0,state.workers.size()-1) or worker.mentoring_partner==index): return false
		if not coordinate(worker.get("previous",worker.cell)) or not windows(worker.get("incident_absences",[])): return false
		if worker.has("availability") and not windows(worker.availability): return false
		if worker.has("weekly_availability") and not Model.valid_weekly_availability(worker.weekly_availability): return false
		if not Model.valid_roster_breaks(worker): return false
		if not Model.Crew.valid_development(worker,state): return false
		if not Model.Crew.valid_labour(worker,state): return false
		if not Units.whole(worker.get("aisle_wait",0),0,2147483647): return false
		if worker.has("aisle_wait_tile") and not coordinate(worker.aisle_wait_tile): return false
		if not Model.IdleDuties.valid(worker,state,coordinate): return false
		if worker.has("aisle_queue_since") and (not worker.has("aisle_wait_tile") or not Units.whole(worker.aisle_queue_since,0,int(state.minute))): return false
		if worker.job>=0 and (worker.station<0 or state.stations[int(worker.station)].busy!=index): return false
		# #341: a saved worker never holds work at a process they are not qualified for.
		if worker.job>=0 and not Model.qualified_for(worker,int(state.stations[int(worker.station)].kind)): return false
		if worker.job<0 and worker.station>=0: return false
		for skill in worker.skills:
			if not Units.whole(skill,0,Model.TYPES.size()-1): return false
		for point in worker.path:
			if not coordinate(point): return false
	return true

## Practice, wellbeing, rooms, crew looks and shared tool pools.
static func valid_crew_and_tools(state) -> bool:
	if not Model.Practice.valid(state,Model.TYPES.size()): return false
	if not Model.Wellbeing.valid(state): return false
	if not Model.Rooms.valid(state) or not Model.CrewLook.valid(state): return false
	var occupied_tools: Dictionary={}
	for station_index in state.stations.size():
		var worker_index: int=state.stations[station_index].busy
		var tool: int=state.stations[station_index].get("tool_pool",0)
		if worker_index>=0 and tool>0:
			if occupied_tools.has(tool): return false
			occupied_tools[tool]=true
		if worker_index>=0 and state.workers[worker_index].station!=station_index: return false
	return true

## Every job.
static func valid_jobs(state) -> bool:
	for index in state.jobs.size():
		var job=state.jobs[index]
		if not job is Dictionary or job.get("id")!=index or not coordinate(job.get("cell")) or not job.get("name") is String: return false
		if not job.get("status") in OrderStatus.ALL: return false
		if not numbers(job,["price","due","material","started","finished","wait"]) or not Units.whole(job.get("stage"),0,Model.DONE_STAGE): return false
		if job.status in OrderStatus.OPEN and job.stage>=Model.TYPES.size(): return false
		for cents in ["cost_cents","fg_cents","cogs_cents"]:
			if job.has(cents) and not numbers(job,[cents]): return false
		var links: Array=Model.SiteMarket.floor_of(state,job).get("links",[])
		if job.status=="Automated transfer" and (not Units.whole(job.get("transfer_link"),0,links.size()-1) or not numbers(job,["transfer_remaining"])): return false
		if job.status=="In transit" and not numbers(job,["delivery_due"]): return false
		if job.has("dispatch_route"):
			var route=job.dispatch_route
			if not route is Array or route.size()<2 or route.size()>Model.MAX_SITE_SIZE*Model.MAX_SITE_SIZE: return false
			if not numbers(job,["dispatched_at","delivery_due"]) or not Units.whole(job.get("lift",0),0,1000) or job.delivery_due-job.dispatched_at!=Model.TRANSIT_TIME+int(job.get("lift",0))+route.size()-1: return false
			for point in route:
				if not coordinate(point): return false
		if job.has("returned_at") and (not state.has("finance") or job.status!="Delivered" or not job.has("payment_due") or not Units.whole(job.returned_at,int(job.finished),int(state.minute))): return false
		# #544: a recalled order and its no-charge replacement name each other.
		if job.has("replaced_by"):
			if job.status!="Delivered" or job.has("returned_at") or not Units.whole(job.replaced_by,index+1,state.jobs.size()-1): return false
			var swap=state.jobs[int(job.replaced_by)]
			if not swap is Dictionary or swap.get("replaces")!=index: return false
		if job.has("replaces") and (not Units.whole(job.replaces,0,index-1) or state.jobs[int(job.replaces)].get("replaced_by")!=index): return false
		if job.has("shipments"):
			if not state.has("finance") or job.has("payment_due") or not job.shipments is Array or not job.get("ledger_item") is String or not Units.whole(job.get("ordered_units"),1,2147483647): return false
			var shipped: int=0
			for shipment in job.shipments:
				if not shipment is Dictionary or not shipment.get("id") is String or not Units.whole(shipment.get("units"),1,int(job.ordered_units)) or not numbers(shipment,["amount","invoiced_at","payment_due"]): return false
				if shipment.has("paid_at") and not Units.whole(shipment.paid_at,int(shipment.payment_due),int(state.minute)): return false
				shipped+=int(shipment.units)
			if shipped>int(job.ordered_units): return false
		if job.has("output_slot") and not coordinate(job.output_slot): return false
		if job.has("bom"):
			if not job.bom is Array or job.bom.size()!=Model.MATERIALS.size(): return false
			for units in job.bom:
				if not Units.whole(units,0,2147483647): return false
		if job.has("trace") and not job.trace is Array: return false
		if job.has("route"):
			if not job.route is Array or not Units.whole(job.get("route_index"),0,job.route.size()): return false
			for step in job.route:
				if not Units.whole(step,0,Model.TYPES.size()-1): return false
		if job.has("operation_minutes"):
			var times=job.operation_minutes
			if not job.has("route") or not times is Array or times.size()!=job.route.size(): return false
			for minutes in times:
				if not Units.whole(minutes,1,220): return false
		if job.has("recipe_snapshot"):
			var recipe=job.recipe_snapshot
			if recipe is Dictionary and recipe.has("bom") and not ItemInventory.valid_bom(recipe.bom): return false
			if not recipe is Dictionary or not recipe.get("id") is String or recipe.id.is_empty() or recipe.id.length()>60: return false
			if not Units.whole(recipe.get("revision"),1,100000) or not recipe.get("items") is Array or recipe.items.is_empty() or recipe.items.size()>64: return false
			for item in recipe.items:
				if not item is String or item.is_empty() or item.length()>60: return false
	return true

## Every system's state check: the same list validate_state() runs on each tick (simulation.gd valid_systems).
static func valid_systems(state) -> bool:
	return Model.valid_systems(state)


















## PX-011 (sweep): an authored commitment names one top-level job and an optional short reason.
static func valid_commitment(value, jobs: Array) -> bool:
	if not value is Dictionary or not Units.whole(value.get("job"),0,jobs.size()-1): return false
	if not jobs[int(value.job)] is Dictionary or jobs[int(value.job)].has("component_for"): return false
	for key in value:
		if key not in ["job","reason"]: return false
	return not value.has("reason") or (value.reason is String and value.reason.length()<=120)
