extends RefCounted

const Receipt=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")
const FORMATS=["Carton","Pallet","Crate"]
const EXTRA_PICKUP_LEAD=12
const EXTRA_PICKUP_SLOTS=2
const EXTRA_PICKUP_COST=350
const HANDLING_TYPES=["Hand cart","Pallet jack","Forklift"]

static func valid_config(config, shift_length: int) -> bool:
	if (not config is Dictionary or not Units.whole(config.get("staging_slots"),1,64)
		or not Units.whole(config.get("carrier_slots"),1,64) or not Units.whole(config.get("first_pickup"),1,shift_length)
		or not Units.whole(config.get("pickup_interval"),1,shift_length)):
		return false
	var stations=config.get("stations")
	if config.has("carrier") and not valid_carrier(config.carrier): return false
	if config.has("outbound_cart") and not valid_cart(config.outbound_cart): return false
	if config.has("outbound_fleet"):
		if config.has("outbound_cart") or not config.outbound_fleet is Array or config.outbound_fleet.is_empty() or config.outbound_fleet.size()>4: return false
		for unit in config.outbound_fleet:
			if not valid_cart(unit) or not unit.get("track_deadhead",false): return false
	if config.has("yard_gate"):
		var gate=config.yard_gate
		if not gate is Array or gate.size()!=2 or not Units.whole(gate[0],0,500) or not Units.whole(gate[1],0,500): return false
		if not config.get("yard_check_corners",false) is bool: return false
	var cancelled=config.get("cancelled_pickups",[])
	if not cancelled is Array or cancelled.size()>16: return false
	var cancel_times: Array=[]
	for pickup in cancelled:
		if not Units.whole(pickup,int(config.first_pickup),shift_length) or pickup in cancel_times:
			return false
		if (int(pickup)-int(config.first_pickup))%int(config.pickup_interval)!=0: return false
		cancel_times.append(pickup)
	if not stations is Array or stations.is_empty() or stations.size()>FORMATS.size(): return false
	var seen: Array=[]
	for station in stations:
		if not station is Dictionary or station.get("format") not in FORMATS or station.format in seen:
			return false
		if (not Units.whole(station.get("max_kg"),1,10000) or not Units.whole(station.get("max_cm"),1,2000)
			or not Units.whole(station.get("minutes"),1,shift_length)): return false
		seen.append(station.format)
	return true

static func valid_load(unit_load) -> bool:
	return (unit_load is Dictionary and unit_load.get("format") in FORMATS and Units.whole(unit_load.get("kg"),1,10000)
		and Units.whole(unit_load.get("cm"),1,2000) and Units.whole(unit_load.get("slots"),1,64)
		and (not unit_load.has("width_cm") or Units.whole(unit_load.width_cm,1,2000))
		and (not unit_load.has("height_cm") or Units.whole(unit_load.height_cm,1,2000))
		and Units.whole(unit_load.get("count",1),1,16))

static func packages_left(job: Dictionary) -> int:
	return int(job.package.get("count",1))-job.get("partial_departures",[]).size()

static func valid_cart(cart) -> bool:
	return (cart is Dictionary and Units.whole(cart.get("capacity_kg"),1,160000)
		and Units.whole(cart.get("width_cm"),1,500) and Units.whole(cart.get("minutes_per_tile"),1,10)
		and cart.get("track_deadhead",false) is bool and cart.get("kind","Hand cart") in HANDLING_TYPES
		and cart.get("check_corners",false) is bool
		and Units.whole(cart.get("operator_skill",-1),-1,2)
		and (cart.get("operator_skill",-1)<0 or cart.get("track_deadhead",false))
		and (not cart.get("check_corners",false) or cart.get("track_deadhead",false))
		and Units.whole(cart.get("turn_clearance_cm",0),0,500))

static func handling_name(config: Dictionary) -> String:
	return unit_name(config.get("outbound_cart",{}))

static func unit_name(equipment: Dictionary) -> String:
	var kind: String=equipment.get("kind","Hand cart")
	return "Outbound cart" if kind=="Hand cart" else kind

static func valid_carrier(carrier) -> bool:
	return (carrier is Dictionary and Units.whole(carrier.get("payload_kg"),1,640000)
		and Units.whole(carrier.get("deck_length_cm"),1,2000)
		and Units.whole(carrier.get("door_width_cm"),1,2000)
		and Units.whole(carrier.get("door_height_cm"),1,2000)
		and Units.whole(carrier.get("load_minutes_per_slot",0),0,30)
		and Units.whole(carrier.get("dock_window",0),0,220)
		and Units.whole(carrier.get("lift_capacity_kg",10000),1,10000)
		and Units.whole(carrier.get("heavy_load_kg",10000),1,10000)
		and Units.whole(carrier.get("heavy_setup_minutes",0),0,30)
		and Units.whole(carrier.get("dock_skill",-1),-1,2)
		and (carrier.get("dock_skill",-1)<0 or carrier.get("dock_window",0)>0)
		and ((carrier.get("dock_window",0)==0)==(carrier.get("load_minutes_per_slot",0)==0)))

static func loading_minutes(carrier: Dictionary, unit_load: Dictionary) -> int:
	var per_slot: int=carrier.get("load_minutes_per_slot",0)
	var set_up: int=carrier.get("heavy_setup_minutes",0) if unit_load.kg>=carrier.get("heavy_load_kg",10000) else 0
	return 0 if per_slot==0 else int(unit_load.slots)*per_slot+set_up

static func fits_carrier(config: Dictionary, unit_load: Dictionary) -> bool:
	if not config.has("carrier"): return true
	var carrier: Dictionary=config.carrier
	return (unit_load.has("width_cm") and unit_load.has("height_cm") and unit_load.kg<=carrier.payload_kg
		and unit_load.cm<=carrier.deck_length_cm and unit_load.width_cm<=carrier.door_width_cm
		and unit_load.height_cm<=carrier.door_height_cm and unit_load.kg<=carrier.get("lift_capacity_kg",10000)
		and loading_minutes(carrier,unit_load)<=int(carrier.get("dock_window",0)))

static func profile(config: Dictionary, unit_load: Dictionary) -> Dictionary:
	var largest: int=maxi(int(unit_load.cm),maxi(int(unit_load.get("width_cm",0)),int(unit_load.get("height_cm",0))))
	for station in config.stations:
		if station.format==unit_load.format and station.max_kg>=unit_load.kg and station.max_cm>=largest: return station
	return {}

static func fits(config: Dictionary, unit_load: Dictionary) -> bool:
	return (not profile(config,unit_load).is_empty() and unit_load.slots<=config.carrier_slots
		and int(unit_load.slots)*int(unit_load.get("count",1))<=config.staging_slots
		and fits_carrier(config,unit_load) and fits_cart(config,unit_load))

static func fits_cart(config: Dictionary, unit_load: Dictionary) -> bool:
	if config.has("outbound_fleet"):
		return config.outbound_fleet.any(func(unit): return equipment_fits(unit,unit_load))
	if not config.has("outbound_cart"): return true
	return equipment_fits(config.outbound_cart,unit_load)

static func equipment_fits(equipment: Dictionary, unit_load: Dictionary) -> bool:
	if equipment.get("kind","Hand cart")=="Pallet jack" and unit_load.format=="Carton": return false
	return int(unit_load.kg)*int(unit_load.get("count",1))<=equipment.capacity_kg

static func fit_issue(config: Dictionary, unit_load: Dictionary) -> String:
	if config.get("outbound_cart",{}).get("kind","Hand cart")=="Pallet jack" and unit_load.format=="Carton":
		return "Pallet jack requires a pallet or crate instead of a loose carton."
	if not fits_cart(config,unit_load): return "Combined package weight exceeds outbound cart capacity."
	if not fits_carrier(config,unit_load):
		if not unit_load.has("width_cm") or not unit_load.has("height_cm"): return "Enter the packed width and height for this carrier."
		if unit_load.kg>config.carrier.payload_kg: return "Packed weight exceeds the carrier payload."
		if unit_load.cm>config.carrier.deck_length_cm: return "Packed length exceeds the vehicle deck."
		if unit_load.kg>config.carrier.get("lift_capacity_kg",10000): return "Packed weight exceeds the dock lift's rated capacity."
		if loading_minutes(config.carrier,unit_load)>int(config.carrier.get("dock_window",0)):
			return "This load takes longer to load than the carrier's dock window."
		return "Packed width or height exceeds the carrier door opening."
	return "Package exceeds a packing or staging capacity."

static func configure(model, config) -> String:
	if not valid_config(config,model.SHIFT_LENGTH):
		return "Shipping needs staging and carrier capacity, a pickup schedule, and distinct Carton, Pallet or Crate packing profiles."
	model.s.shipping={"staging_slots":int(config.staging_slots),"carrier_slots":int(config.carrier_slots),
		"first_pickup":int(config.first_pickup),"pickup_interval":int(config.pickup_interval),"stations":[],
		"cancelled_pickups":config.get("cancelled_pickups",[]).map(func(minute): return int(minute))}
	for station in config.stations:
		model.s.shipping.stations.append({"format":station.format,"max_kg":int(station.max_kg),"max_cm":int(station.max_cm),"minutes":int(station.minutes)})
	if config.has("carrier"):
		var carrier: Dictionary={}
		for key in ["payload_kg","deck_length_cm","door_width_cm","door_height_cm","load_minutes_per_slot","dock_window",
			"lift_capacity_kg","heavy_load_kg","heavy_setup_minutes","dock_skill"]:
			if config.carrier.has(key): carrier[key]=int(config.carrier[key])
		model.s.shipping.carrier=carrier
	if config.has("outbound_cart"):
		model.s.shipping.outbound_cart=config.outbound_cart.duplicate()
		if config.outbound_cart.get("track_deadhead",false):
			var dock: Vector2i=model.dispatch_cell()
			model.s.shipping.cart_cell=[dock.x,dock.y]
	if config.has("outbound_fleet"):
		model.s.shipping.outbound_fleet=config.outbound_fleet.duplicate(true)
		var dock: Vector2i=model.dispatch_cell()
		model.s.shipping.fleet_positions=[]
		for unit in config.outbound_fleet: model.s.shipping.fleet_positions.append({"cart_cell":[dock.x,dock.y]})
	if config.has("yard_gate"):
		var gate: Vector2i=model.cell_vec(config.yard_gate)
		if gate==model.dispatch_cell() or not model.floor_has(gate) or model.blocked(gate):
			return "Yard gate must be an accessible tile away from dispatch."
		model.s.shipping.yard_gate=[gate.x,gate.y]
		if config.get("yard_check_corners",false): model.s.shipping.yard_check_corners=true
	return ""

static func valid_state(state: Dictionary, shift_length: int) -> bool:
	var enabled: bool=state.has("shipping")
	if enabled and (not state.has("finance") or not valid_config(state.shipping,shift_length)): return false
	var duty: int=-1
	if enabled and state.shipping.has("dock_handler"):
		if not Units.whole(state.shipping.dock_handler,0,state.workers.size()-1): return false
		duty=int(state.shipping.dock_handler)
		if state.shipping.get("carrier",{}).get("dock_skill",-1) not in state.workers[duty].skills: return false
		if state.workers[duty].job!=-1 or state.workers[duty].task!="Dock duty": return false
	for index in state.workers.size():
		if state.workers[index].task=="Dock duty" and index!=duty: return false
	if enabled and state.shipping.has("extra_pickup"):
		var booking=state.shipping.extra_pickup
		if not booking is Dictionary or not Units.whole(booking.get("booked_at"),0,int(state.minute)): return false
		if not Units.whole(booking.get("minute"),int(booking.booked_at)+EXTRA_PICKUP_LEAD,shift_length): return false
		if booking.minute!=int(booking.booked_at)+EXTRA_PICKUP_LEAD: return false
		if booking.get("slots")!=EXTRA_PICKUP_SLOTS or booking.get("cost")!=EXTRA_PICKUP_COST: return false
		if scheduled_pickup(state.shipping,int(booking.minute))==booking.minute: return false
	var active: Array=[]
	var slots: int=0
	var departure_totals: Dictionary={}
	var loading_bays: Dictionary={}
	var planned_totals: Dictionary={}
	var cart_reserved: bool=false
	var fleet_owners: Dictionary={}
	if enabled and state.shipping.has("outbound_fleet") and not valid_fleet_positions(state): return false
	if not valid_operators(state): return false
	var tracking: bool=enabled and state.shipping.get("outbound_cart",{}).get("track_deadhead",false)
	if tracking and not valid_cart_cell(state,state.shipping.get("cart_cell")): return false
	if enabled and state.shipping.has("cart_heading"):
		if not tracking or not valid_heading(state.shipping.cart_heading): return false
	if enabled and state.shipping.has("yard_gate"):
		if not valid_cart_cell(state,state.shipping.yard_gate): return false
		if state.shipping.has("yard_truck") and not valid_yard_truck(state): return false
	for job in state.jobs:
		if not job.has("package"):
			if (enabled and not job.has("component_for")) or job.has("packing_ready_at") or job.has("packed_at") or job.has("carrier_loading"): return false
			continue
		if not enabled or not valid_load(job.package) or not fits(state.shipping,job.package): return false
		if job.has("outbound_cart_progress"):
			if not job.has("packing_ready_at"): return false
			if not Units.whole(job.outbound_cart_progress,0,int(state.minute)+10): return false
			if state.shipping.has("outbound_fleet"):
				var unit=job.get("outbound_unit")
				if not Units.whole(unit,0,state.shipping.outbound_fleet.size()-1) or fleet_owners.has(int(unit)): return false
				if not equipment_fits(state.shipping.outbound_fleet[int(unit)],job.package): return false
				if not valid_tracked_custody(state.shipping.fleet_positions[int(unit)],job): return false
				fleet_owners[int(unit)]=true
			else:
				if cart_reserved or not state.shipping.has("outbound_cart") or job.has("outbound_unit"): return false
				cart_reserved=true
				if tracking and not valid_tracked_custody(state.shipping,job): return false
		elif job.has("outbound_cart_empty") or job.has("outbound_unit"): return false
		if job.has("partial_departures") and not job.partial_departures is Array: return false
		if job.has("packing_ready_at"):
			if job.status!="Ready to dispatch" or job.has("packed_at") or job.package.format in active: return false
			if not Units.whole(job.packing_ready_at,1,int(state.minute)+shift_length+576): return false
			active.append(job.package.format)
		if job.has("packed_at"):
			if job.status not in ["Ready to dispatch","In transit","Delivered"] or not Units.whole(job.packed_at,1,int(state.minute)):
				return false
			if job.status=="Ready to dispatch": slots+=int(job.package.slots)*packages_left(job)
		if job.has("partial_departures"):
			var history=job.partial_departures
			if not job.has("packed_at") or not history is Array or history.size()>=int(job.package.get("count",1)): return false
			var last: int=int(job.packed_at)-1
			for departure in history:
				if not Units.whole(departure,last+1,int(state.minute)) or next_pickup(state.shipping,int(departure))!=departure: return false
				if not reserve_manifest_capacity(state.shipping,departure_totals,int(departure),job.package): return false
				last=int(departure)
		if job.has("carrier_loading"):
			if not valid_loading(state,job): return false
			var loading: Dictionary=job.carrier_loading
			var bay: Array=loading_bays.get(loading.departure,[])
			for other in bay:
				if loading.start<other.finish and other.start<loading.finish: return false
			bay.append(loading)
			loading_bays[loading.departure]=bay
			if not reserve_manifest_capacity(state.shipping,planned_totals,int(loading.departure),job.package): return false
		# #21: an order billed from stocked units (shipment invoices, never packed here) has no floor dispatch.
		if job.status=="Delivered" and job.has("shipments") and not job.has("packed_at"): continue
		if job.status in ["In transit","Delivered"]:
			if not job.has("packed_at") or not Units.whole(job.get("dispatched_at"),int(job.packed_at),int(state.minute)): return false
			if next_pickup(state.shipping,int(job.dispatched_at))!=job.dispatched_at: return false
			if packages_left(job)!=1 or (job.has("partial_departures") and not job.partial_departures.is_empty() and job.dispatched_at<=job.partial_departures.back()): return false
			if not reserve_manifest_capacity(state.shipping,departure_totals,int(job.dispatched_at),job.package): return false
	return not enabled or slots<=state.shipping.staging_slots

static func valid_tracked_custody(position: Dictionary, job: Dictionary) -> bool:
	return job.get("outbound_cart_empty",false) is bool and (job.get("outbound_cart_empty",false) or position.cart_cell==job.cell)

static func valid_fleet_positions(state: Dictionary) -> bool:
	var positions=state.shipping.get("fleet_positions")
	if not positions is Array or positions.size()!=state.shipping.outbound_fleet.size(): return false
	for unit in positions:
		if not unit is Dictionary or not valid_cart_cell(state,unit.get("cart_cell")): return false
		if unit.has("cart_heading") and not valid_heading(unit.cart_heading): return false
	return true

static func valid_operators(state: Dictionary) -> bool:
	var config: Dictionary=state.get("shipping",{})
	var positions: Array=config.get("fleet_positions",[config])
	var units: Array=config.get("outbound_fleet",[config.get("outbound_cart",{})])
	var assigned: Dictionary={}
	for index in positions.size():
		var position: Dictionary=positions[index]
		if not position.has("operator"): continue
		var handler=position.operator
		if not Units.whole(handler,0,state.workers.size()-1) or assigned.has(int(handler)): return false
		var worker: Dictionary=state.workers[int(handler)]
		var required: int=int(units[index].get("operator_skill",-1))
		if worker.job!=-1 or worker.task!="Equipment duty" or not worker.skills.any(func(skill): return int(skill)==required):
			return false
		var fleet: bool=config.has("outbound_fleet")
		if not state.jobs.any(func(job):
			return job.has("outbound_cart_progress") and (not fleet or job.get("outbound_unit",-1)==index)):
			return false
		assigned[int(handler)]=true
	for index in state.workers.size():
		if state.workers[index].task=="Equipment duty" and not assigned.has(index): return false
	return true

static func valid_yard_truck(state: Dictionary) -> bool:
	var truck=state.shipping.yard_truck
	return (truck is Dictionary and valid_cart_cell(state,truck.get("cell"))
		and whole_truck_minute(state,truck) and truck.get("phase") in ["Approaching","Departing"]
		and (not truck.has("heading") or (state.shipping.get("yard_check_corners",false) and valid_heading(truck.heading))))

static func valid_heading(heading) -> bool:
	return (heading is Array and heading.size()==2 and Units.whole(heading[0],-1,1) and Units.whole(heading[1],-1,1)
		and absi(int(heading[0]))+absi(int(heading[1]))==1)

static func whole_truck_minute(state: Dictionary, truck: Dictionary) -> bool:
	if not Units.whole(truck.get("departure"),0,int(state.minute)+220): return false
	return truck.departure>state.minute if truck.get("phase")=="Approaching" else truck.departure<=state.minute

static func valid_cart_cell(state: Dictionary, cell) -> bool:
	var site: Dictionary=state.get("site",{})
	var model=load("res://game/sim/simulation.gd")
	if not cell is Array or cell.size()!=2: return false
	if not Units.whole(cell[0],0,int(site.get("width",model.W))-1) or not Units.whole(cell[1],0,int(site.get("height",model.H))-1): return false
	var mask: Array=site.get("mask",[])
	return mask.is_empty() or mask[int(cell[1])][int(cell[0])]=="."

static func reserve_manifest_capacity(config: Dictionary, manifest: Dictionary, departure: int, unit_load: Dictionary) -> bool:
	var totals: Dictionary=manifest.get(departure,{"kg":0,"slots":0,"length":0})
	totals.kg+=int(unit_load.kg)
	totals.slots+=int(unit_load.slots)
	totals.length+=int(unit_load.cm)
	if totals.slots>pickup_slots(config,departure): return false
	if config.has("carrier") and (totals.kg>config.carrier.payload_kg or totals.length>config.carrier.deck_length_cm): return false
	manifest[departure]=totals
	return true

static func valid_loading(state: Dictionary, job: Dictionary) -> bool:
	var loading=job.carrier_loading
	if (not job.has("packed_at") or job.status!="Ready to dispatch" or not loading is Dictionary
		or not Units.whole(loading.get("departure"),int(state.minute)+1,int(state.minute)+220)
		or not Units.whole(loading.get("start"),int(job.packed_at),int(state.minute))
		or not Units.whole(loading.get("finish"),int(loading.start)+1,int(loading.departure))): return false
	var config: Dictionary=state.shipping
	var per_slot: int=config.get("carrier",{}).get("load_minutes_per_slot",0)
	var scheduled: bool=scheduled_pickup(config,int(loading.departure))==loading.departure
	var extra: bool=config.get("extra_pickup",{}).get("minute",0)==loading.departure
	return (per_slot>0 and (scheduled or extra)
		and loading.start>=loading.departure-int(config.carrier.dock_window)
		and loading.finish==loading.start+loading_minutes(config.carrier,job.package))

static func staging_used(model) -> int:
	var slots: int=0
	for job in model.s.jobs:
		if job.status=="Ready to dispatch" and job.has("packed_at"): slots+=int(job.package.slots)*packages_left(job)
	return slots

static func scheduled_pickup(config: Dictionary, minute: int) -> int:
	var first: int=config.first_pickup
	var interval: int=config.pickup_interval
	var pickup: int=first+ceili(float(maxi(0,minute-first))/interval)*interval
	while pickup in config.get("cancelled_pickups",[]): pickup+=interval
	return pickup

static func next_pickup(config: Dictionary, minute: int) -> int:
	var scheduled: int=scheduled_pickup(config,minute)
	var extra: int=config.get("extra_pickup",{}).get("minute",-1)
	return mini(scheduled,extra) if extra>=minute else scheduled

static func pickup_slots(config: Dictionary, minute: int) -> int:
	return EXTRA_PICKUP_SLOTS if config.get("extra_pickup",{}).get("minute",-1)==minute else config.carrier_slots

static func extra_pickup_quote(model) -> Dictionary:
	var config: Dictionary=model.s.get("shipping",{})
	if config.is_empty() or config.has("extra_pickup") or model.shift_ended(): return {}
	if model.s.jobs.any(func(job): return job.has("carrier_loading")): return {}
	var earliest: int=model.s.minute+EXTRA_PICKUP_LEAD
	if config.get("yard_truck",{}).get("phase")=="Approaching": return {}
	var scheduled: int=scheduled_pickup(config,model.s.minute+1)
	if earliest>=scheduled or earliest+model.TRANSIT_TIME>model.shift_start()+model.SHIFT_LENGTH: return {}
	return {"minute":earliest,"slots":EXTRA_PICKUP_SLOTS,"cost":EXTRA_PICKUP_COST}

static func book_extra_pickup(model) -> String:
	var quote: Dictionary=extra_pickup_quote(model)
	if quote.is_empty(): return "No earlier collection can be booked for this shift."
	if model.s.cash<quote.cost: return "Insufficient cash for an extra collection. Wait for customer payments or choose a cheaper option."
	quote.booked_at=model.s.minute
	model.s.shipping.extra_pickup=quote
	model.spend(quote.cost)
	var message="Extra collection booked for minute %d · %d slots · $%d." % [quote.minute,quote.slots,quote.cost]
	model.log_event(message)
	return message

static func advance(model) -> void:
	var config: Dictionary=model.s.shipping
	if config.has("yard_gate"): advance_yard_truck(model)
	var queue: Array=model.s.jobs.filter(func(job): return job.status=="Ready to dispatch" and not job.has("outbound_handed") and not model.PublicCrisis.on_slip(model.s,job))
	queue.sort_custom(func(a,b): return a.id<b.id if a.due==b.due else a.due<b.due)
	if model.s.minute in config.get("cancelled_pickups",[]):
		model.log_f("Carrier pickup cancelled. Next planned departure at minute %d.",[next_pickup(config,model.s.minute+1)])
	if queue.is_empty():
		release_dock_handler(model)
		mark_yard_departure(model)
		return
	var staged: int=staging_used(model)
	var busy: Array=[]
	for job in queue:
		if not job.has("packing_ready_at"): continue
		var package_slots: int=int(job.package.slots)*packages_left(job)
		if job.has("outbound_cart_progress") and (staged+package_slots>config.staging_slots or not model.held_material_lots(job).is_empty()):
			release_load_operator(model,job)
		if (job.packing_ready_at<=model.s.minute and staged+package_slots<=config.staging_slots
			and model.held_material_lots(job).is_empty() and move_outbound(model,job,queue)):
			release_load_operator(model,job)
			job.erase("packing_ready_at")
			job.erase("outbound_cart_progress")
			job.erase("outbound_cart_empty")
			job.erase("outbound_unit")
			job.packed_at=model.s.minute
			job.erase("output_slot")
			var dock: Vector2i=model.dispatch_cell()
			job.cell=[dock.x,dock.y]
			staged+=package_slots
			model.trace_order(job,"%s packed and moved to outbound staging." % job.package.format)
		else:
			busy.append(job.package.format)
	if next_pickup(config,model.s.minute)==model.s.minute:
		release_interrupted_loading(model,queue)
		var extra: bool=config.get("extra_pickup",{}).get("minute",-1)==model.s.minute
		var capacity: int=pickup_slots(config,model.s.minute)
		var free: int=capacity
		var payload: int=config.get("carrier",{}).get("payload_kg",640000)
		var deck_length: int=config.get("carrier",{}).get("deck_length_cm",128000)
		var loaded_kg: int=0
		var loaded_cm: int=0
		var count: int=0
		var dwell: int=config.get("carrier",{}).get("load_minutes_per_slot",0)
		for job in queue:
			if not job.has("packed_at") or job.package.slots>free or not model.held_material_lots(job).is_empty(): continue
			if not yard_truck_at_dock(model,model.s.minute):
				model.trace_order(job,"Truck missed the dock cutoff. Load remains staged.")
				continue
			if dwell>0 and (job.get("carrier_loading",{}).get("departure",0)!=model.s.minute or job.carrier_loading.finish>model.s.minute):
				model.trace_order(job,"Load missed the carrier loading cutoff and remains staged.")
				continue
			if not model.Vehicles.load_ready(model,job):
				model.trace_order(job,"No free dock door or suitable vehicle at the door. Load remains staged.")
				continue
			if loaded_kg+int(job.package.kg)>payload:
				model.trace_order(job,"Carrier payload full. Load remains staged for the next collection.")
				continue
			if loaded_cm+int(job.package.cm)>deck_length:
				model.trace_order(job,"Carrier deck length used. Load remains staged for the next collection.")
				continue
			if packages_left(job)>1:
				if not job.has("partial_departures"): job.partial_departures=[]
				job.partial_departures.append(model.s.minute)
				model.trace_order(job,"Package %d of %d departed. Remaining packages stay in staging." % [job.partial_departures.size(),job.package.count])
			else:
				model.dispatch_order(job)
			loaded_kg+=int(job.package.kg)
			loaded_cm+=int(job.package.cm)
			free-=job.package.slots
			count+=1
		for job in queue: job.erase("carrier_loading")
		release_dock_handler(model)
		var carrier: String="Extra collection" if extra else "Scheduled carrier"
		var message="%s departed with %d load(s), %d of %d slots used." % [carrier,count,capacity-free,capacity]
		if config.has("carrier"): message+=" Payload %d/%d kg. Deck %d/%d cm." % [loaded_kg,payload,loaded_cm,deck_length]
		model.log_event(message)
		mark_yard_departure(model)
	prepare_departure(model,queue)
	for job in queue:
		if (job.status!="Ready to dispatch" or job.has("packed_at") or job.has("packing_ready_at")
			or job.package.format in busy or not model.held_material_lots(job).is_empty()): continue
		var station=profile(config,job.package)
		if station.is_empty(): continue
		var origin: Vector2i=model.cell_vec(job.cell)
		var destination: Vector2i=model.dispatch_cell()
		var path: Array=model.operational_path(origin,destination)
		if origin!=destination and path.is_empty(): continue
		busy.append(job.package.format)
		var travel: int=path.size()
		if config.has("outbound_cart") or config.has("outbound_fleet"): travel=0
		job.packing_ready_at=model.s.minute+station.minutes*packages_left(job)+travel
		job.erase("output_slot")
		model.trace_order(job,"%s packing started for %d kg and %d cm · %dm internal transfer." % [
			job.package.format,job.package.kg,job.package.cm,travel])

static func move_outbound(model, job: Dictionary, queue: Array) -> bool:
	var config: Dictionary=model.s.shipping
	if config.has("outbound_fleet"):
		if model.cell_vec(job.cell)==model.dispatch_cell(): return true
		var unit: int=job.get("outbound_unit",-1)
		if unit<0:
			var available: Array=[]
			for index in config.outbound_fleet.size():
				if not equipment_fits(config.outbound_fleet[index],job.package): continue
				if queue.any(func(other): return other.get("outbound_unit",-1)==index): continue
				available.append(index)
			available.sort_custom(func(a,b): return int(config.outbound_fleet[a].capacity_kg)<int(config.outbound_fleet[b].capacity_kg))
			for candidate in available:
				var complete: bool=move_equipment(model,job,config.outbound_fleet[candidate],config.fleet_positions[candidate],fleet_traffic(model,candidate))
				if job.has("outbound_cart_progress"): job.outbound_unit=candidate
				if complete or job.has("outbound_unit"): return complete
			return false
		return move_equipment(model,job,config.outbound_fleet[unit],config.fleet_positions[unit],fleet_traffic(model,unit))
	var cart: Dictionary=model.s.shipping.get("outbound_cart",{})
	if cart.is_empty(): return true
	if queue.any(func(other): return other.id!=job.id and other.has("outbound_cart_progress")): return false
	return move_equipment(model,job,cart,config)

static func fleet_traffic(model, unit: int) -> Dictionary:
	var restrictions: Dictionary={}
	var dock: Vector2i=model.dispatch_cell()
	var positions: Array=model.s.shipping.fleet_positions
	for index in positions.size():
		if index==unit: continue
		var occupied: Vector2i=model.cell_vec(positions[index].cart_cell)
		if occupied!=dock: restrictions[occupied]=true
	return restrictions

static func move_equipment(model, job: Dictionary, cart: Dictionary, position: Dictionary, traffic: Dictionary={}) -> bool:
	var tracking: bool=cart.get("track_deadhead",false)
	var load_cell: Vector2i=model.cell_vec(job.cell)
	var from: Vector2i=model.cell_vec(position.cart_cell) if tracking else load_cell
	var dock: Vector2i=model.dispatch_cell()
	if load_cell==dock: return true
	var empty: bool=tracking and (not job.has("outbound_cart_progress") or job.get("outbound_cart_empty",false)) and from!=load_cell
	var destination: Vector2i=load_cell if empty else dock
	if not empty and job.get("outbound_cart_empty",false):
		job.erase("outbound_cart_empty")
		job.outbound_cart_progress=model.s.minute+int(cart.minutes_per_tile)
		model.trace_order(job,"%s took custody of the packed load." % unit_name(cart))
		return false
	var restrictions: Dictionary=model.SafetyIncidents.restricted_tiles(model.s)
	restrictions.merge(traffic)
	var site: Dictionary=model.s.get("site",{})
	var cell_width: int=site.get("tile_cm",100)
	var overall_width: int=int(cart.width_cm) if empty else maxi(int(cart.width_cm),int(job.package.get("width_cm",0)))
	# Reserve a clearance envelope for the whole route when the authored equipment requires it.
	overall_width=maxi(overall_width,int(cart.get("turn_clearance_cm",0)))
	if cell_width<overall_width:
		var wide_tiles: Dictionary={}
		for rule in site.get("aisle_rules",[]):
			if int(rule.width)*cell_width>=overall_width: wide_tiles[model.cell_vec(rule.tile)]=true
		for y in model.site_height():
			for x in model.site_width():
				var tile:=Vector2i(x,y)
				if not wide_tiles.has(tile): restrictions[tile]=true
	var heading: Vector2i=model.cell_vec(position.get("cart_heading",[0,0]))
	var route: Array
	if cart.get("check_corners",false):
		route=corner_route(model,from,destination,heading,restrictions)
	else: route=model.path_between(from,destination,Vector2i(-1,-1),restrictions)
	if route.is_empty():
		release_operator(model,position)
		return false
	if not job.has("outbound_cart_progress"):
		job.outbound_cart_progress=model.s.minute+int(cart.minutes_per_tile)
		if empty:
			job.outbound_cart_empty=true
			model.trace_order(job,"Empty %s dispatched to the packed load." % unit_name(cart).to_lower())
		else: model.trace_order(job,"%s took custody of the packed load." % unit_name(cart))
		return false
	if cart.get("operator_skill",-1)>=0 and not prepare_operator(model,cart,position,from): return false
	if model.s.minute<job.outbound_cart_progress: return false
	var next: Array=route.front().duplicate()
	if tracking: position.cart_cell=next
	if position.has("operator"): model.s.workers[position.operator].cell=next.duplicate()
	if cart.get("check_corners",false):
		var direction: Vector2i=model.cell_vec(next)-from
		position.cart_heading=[direction.x,direction.y]
	if not empty: job.cell=next
	job.outbound_cart_progress=model.s.minute+int(cart.minutes_per_tile)
	return model.cell_vec(job.cell)==dock

static func prepare_operator(model, unit: Dictionary, position: Dictionary, equipment_tile: Vector2i) -> bool:
	if position.has("operator") and not dock_handler_available(model,model.s.workers[position.operator]):
		release_operator(model,position)
	if not position.has("operator"):
		for index in model.s.workers.size():
			var worker: Dictionary=model.s.workers[index]
			if not model.available_for_assignment(worker,int(unit.operator_skill)): continue
			if worker.get("practice_learner",-1)>=0 or model.Practice.is_active(worker): continue
			var origin: Vector2i=model.cell_vec(worker.cell)
			if origin!=equipment_tile and model.operational_path(origin,equipment_tile).is_empty(): continue
			position.operator=index
			worker.task="Equipment duty"
			model.log_event("%s assigned to %s." % [worker.name,unit_name(unit)])
			break
	if not position.has("operator"): return false
	var handler: Dictionary=model.s.workers[position.operator]
	var origin_cell: Vector2i=model.cell_vec(handler.cell)
	if origin_cell==equipment_tile: return true
	var path: Array=model.operational_path(origin_cell,equipment_tile)
	if path.is_empty(): release_operator(model,position)
	else: handler.cell=path.front().duplicate()
	return false

static func release_load_operator(model, job: Dictionary) -> void:
	var config: Dictionary=model.s.shipping
	var unit: int=job.get("outbound_unit",-1)
	if unit>=0: release_operator(model,config.fleet_positions[unit])
	elif not config.has("outbound_fleet"): release_operator(model,config)

static func release_operator(model, position: Dictionary) -> void:
	if not position.has("operator"): return
	model.s.workers[position.operator].task="Available"
	position.erase("operator")

static func corner_route(model, origin: Vector2i, destination: Vector2i, heading: Vector2i, restrictions: Dictionary) -> Array:
	if origin==destination or model.blocked(origin) or model.blocked(destination) or restrictions.has(destination): return []
	var directions: Dictionary=model.Zones.direction_map(model.s.get("site",{}))
	var occupied: Dictionary=model.belt_occupancy()
	for station in model.s.stations:
		for tile in model.station_cells(station): occupied[tile]=true
	var steps=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
	var first=Vector3i(origin.x,origin.y,steps.find(heading))
	var frontier: Array[Vector3i]=[first]
	var previous: Dictionary={first:first}
	var cursor: int=0
	while cursor<frontier.size():
		var state: Vector3i=frontier[cursor]
		cursor+=1
		var tile:=Vector2i(state.x,state.y)
		for i in steps.size():
			var delta: Vector2i=steps[i]
			var next: Vector2i=tile+delta
			var candidate=Vector3i(next.x,next.y,i)
			if previous.has(candidate) or restrictions.has(next) or occupied.has(next) or not model.floor_has(next): continue
			if not model.Zones.allows_step(directions,tile,next): continue
			if state.z>=0 and i!=state.z and delta!=-steps[state.z]:
				var inside: Vector2i=tile-steps[state.z]+delta
				if restrictions.has(inside) or occupied.has(inside) or not model.floor_has(inside): continue
			previous[candidate]=state
			if next==destination:
				var route: Array=[]
				while candidate!=first:
					route.push_front([candidate.x,candidate.y])
					candidate=previous[candidate]
				return route
			frontier.append(candidate)
	return []

static func prepare_departure(model, queue: Array) -> void:
	var config: Dictionary=model.s.shipping
	var carrier: Dictionary=config.get("carrier",{})
	var per_slot: int=carrier.get("load_minutes_per_slot",0)
	if per_slot==0: return
	var departure: int=next_pickup(config,model.s.minute+1)
	if not yard_truck_at_dock(model,departure): return
	if departure-model.s.minute>int(carrier.dock_window):
		release_dock_handler(model)
		return
	var staff_required: bool=carrier.get("dock_skill",-1)>=0
	if staff_required: release_interrupted_loading(model,queue)
	var free: int=pickup_slots(config,departure)
	var payload: int=carrier.payload_kg
	var deck: int=carrier.deck_length_cm
	for job in queue:
		if not job.has("carrier_loading"): continue
		if job.carrier_loading.finish>model.s.minute:
			if model.held_material_lots(job).is_empty(): return
			job.erase("carrier_loading")
			continue
		free-=int(job.package.slots)
		payload-=int(job.package.kg)
		deck-=int(job.package.cm)
	for job in queue:
		if job.status!="Ready to dispatch" or not job.has("packed_at") or job.has("carrier_loading"): continue
		if not model.held_material_lots(job).is_empty() or job.package.slots>free or job.package.kg>payload or job.package.cm>deck: continue
		var finish: int=model.s.minute+loading_minutes(carrier,job.package)
		if finish>departure: continue
		if staff_required and not position_dock_handler(model,int(carrier.dock_skill),finish,departure): return
		job.carrier_loading={"departure":departure,"start":model.s.minute,"finish":finish}
		var heavy: bool=job.package.kg>=carrier.get("heavy_load_kg",10000) and carrier.get("heavy_setup_minutes",0)>0
		var equipment: String=" with heavy-load setup" if heavy else ""
		var handler: String=model.s.workers[config.dock_handler].name if staff_required else "Contract carrier crew"
		model.trace_order(job,"%s began loading%s for the minute %d departure." % [handler,equipment,departure])
		return
	release_dock_handler(model)

static func dock_handler_available(model, worker: Dictionary) -> bool:
	return (not model.routed_worker_reserved(worker) and worker.job==-1 and worker.training==0 and model.within_worker_calendar(worker)
		and not model.calendar_break_active(worker) and worker.get("break_until",0)<=model.s.minute
		and worker.get("trial_absence_until",0)<=model.s.minute)

static func release_interrupted_loading(model, queue: Array) -> void:
	var config: Dictionary=model.s.shipping
	if not config.has("dock_handler"): return
	if (dock_handler_available(model,model.s.workers[config.dock_handler])
		and not model.SafetyIncidents.restricted_tiles(model.s).has(model.dispatch_cell())): return
	for job in queue:
		if job.has("carrier_loading") and int(job.carrier_loading.finish)>model.s.minute: job.erase("carrier_loading")
	release_dock_handler(model)

static func position_dock_handler(model, skill: int, finish: int, departure: int) -> bool:
	var config: Dictionary=model.s.shipping
	var dock: Vector2i=model.dispatch_cell()
	if model.SafetyIncidents.restricted_tiles(model.s).has(dock): return false
	if not config.has("dock_handler"):
		for index in model.s.workers.size():
			var candidate: Dictionary=model.s.workers[index]
			if not model.available_for_assignment(candidate,skill): continue
			if candidate.get("practice_learner",-1)>=0 or model.Practice.is_active(candidate): continue
			var origin: Vector2i=model.cell_vec(candidate.cell)
			var path: Array=model.operational_path(origin,dock)
			if (path.is_empty() and origin!=dock) or finish+path.size()>departure: continue
			config.dock_handler=index
			candidate.task="Dock duty"
			break
	if not config.has("dock_handler"): return false
	var handler: Dictionary=model.s.workers[config.dock_handler]
	var cell: Vector2i=model.cell_vec(handler.cell)
	if cell==dock: return true
	var route: Array=model.operational_path(cell,dock)
	if route.is_empty():
		release_dock_handler(model)
		return false
	handler.cell=route.front().duplicate()
	return false

static func release_dock_handler(model) -> void:
	var config: Dictionary=model.s.shipping
	if not config.has("dock_handler"): return
	model.s.workers[config.dock_handler].task="Available"
	config.erase("dock_handler")

static func order_status(model, job: Dictionary) -> String:
	var config: Dictionary=model.s.shipping
	var name: String=unit_name(config.outbound_fleet[job.outbound_unit]) if job.has("outbound_unit") else handling_name(config)
	if job.get("outbound_cart_empty",false): return "Packed load awaiting collection by the %s." % name.to_lower()
	if job.has("outbound_cart_progress"): return "On the %s. Moving to staging when the aisle is clear." % name.to_lower()
	if job.has("carrier_loading"):
		var loading: Dictionary=job.carrier_loading
		if model.s.minute<loading.finish: return "Carrier crew loading. %dm remaining." % (loading.finish-model.s.minute)
		return "Loaded. Carrier departs at minute %d." % loading.departure
	if job.has("packed_at"):
		if config.has("yard_gate") and config.get("yard_truck",{}).get("phase")=="Approaching":
			var docked: bool=model.cell_vec(config.yard_truck.cell)==model.dispatch_cell()
			if not docked: return "Packed load staged. Waiting for the carrier to reach dispatch."
		var next: int=next_pickup(config,model.s.minute+1)
		if job.package.slots>pickup_slots(config,next): next=scheduled_pickup(config,model.s.minute+1)
		if int(job.package.get("count",1))>1:
			return "%d of %d %s packages staged. Next pickup at minute %d." % [packages_left(job),job.package.count,job.package.format,next]
		return "%s staged. Next carrier pickup that fits at minute %d." % [job.package.format,next]
	if job.has("packing_ready_at"):
		if job.packing_ready_at<=model.s.minute: return "Packing complete. Waiting for outbound staging space."
		return "%s packing and staging · %dm remaining." % [job.package.format,job.packing_ready_at-model.s.minute]
	return "Waiting for the %s packing station." % job.package.format

static func yard_truck_at_dock(model, departure: int) -> bool:
	var config: Dictionary=model.s.shipping
	if not config.has("yard_gate"): return true
	var truck: Dictionary=config.get("yard_truck",{})
	return (truck.get("phase")=="Approaching" and truck.get("departure")==departure
		and model.cell_vec(truck.cell)==model.dispatch_cell()
		and not model.SafetyIncidents.restricted_tiles(model.s).has(model.dispatch_cell()))

static func mark_yard_departure(model) -> void:
	var config: Dictionary=model.s.shipping
	var truck: Dictionary=config.get("yard_truck",{})
	if truck.get("phase")=="Approaching" and truck.get("departure")==model.s.minute:
		truck.phase="Departing"

static func advance_yard_truck(model) -> void:
	var config: Dictionary=model.s.shipping
	var gate: Vector2i=model.cell_vec(config.yard_gate)
	var dock: Vector2i=model.dispatch_cell()
	if not config.has("yard_truck"):
		var inbound: Dictionary=model.s.get("supply",{}).get("receiving",{}).get("yard_truck",{})
		if inbound.get("cell",[])==config.yard_gate: return
		if not yard_entry_available(model,false): return
		var departure: int=next_pickup(config,model.s.minute)
		var dwell: int=config.get("carrier",{}).get("dock_window",0)
		var approach: Array=yard_route(model,gate,dock,Vector2i.ZERO,{})
		if approach.is_empty() or model.s.minute<departure-dwell-approach.size(): return
		config.yard_truck={"phase":"Approaching","departure":departure,"cell":[gate.x,gate.y]}
		model.log_f("Carrier reached the yard gate for the minute %d collection.",[departure])
	var truck: Dictionary=config.yard_truck
	var target: Vector2i=gate if truck.phase=="Departing" else dock
	var origin: Vector2i=model.cell_vec(truck.cell)
	if origin!=target:
		var heading: Vector2i=model.cell_vec(truck.get("heading",[0,0]))
		var restrictions: Dictionary=model.SafetyIncidents.restricted_tiles(model.s)
		var inbound: Dictionary=model.s.get("supply",{}).get("receiving",{}).get("yard_truck",{})
		if not inbound.is_empty(): restrictions[model.cell_vec(inbound.cell)]=true
		var path: Array=yard_route(model,origin,target,heading,restrictions)
		if not path.is_empty():
			truck.cell=path.front().duplicate()
			if config.get("yard_check_corners",false):
				var direction: Vector2i=model.cell_vec(truck.cell)-origin
				truck.heading=[direction.x,direction.y]
	if truck.phase=="Departing" and model.cell_vec(truck.cell)==gate:
		config.erase("yard_truck")

static func yard_route(model, origin: Vector2i, target: Vector2i, heading: Vector2i, restrictions: Dictionary) -> Array:
	if model.s.shipping.get("yard_check_corners",false):
		return corner_route(model,origin,target,heading,restrictions)
	return model.path_between(origin,target,Vector2i(-1,-1),restrictions)

# Reserve the existing truck's remaining traversal and its exit. Reservations are
# derived from saved truck position/phase and layout, so legacy saves need no field.
# A new arrival waits outside the yard whenever it cannot avoid that segment.
static func yard_reserved_tiles(model, inbound: bool) -> Dictionary:
	var config: Dictionary=model.s.get("shipping",{}) if inbound else model.s.get("supply",{}).get("receiving",{})
	var truck: Dictionary=config.get("yard_truck",{})
	var restrictions: Dictionary=model.SafetyIncidents.restricted_tiles(model.s)
	if truck.is_empty() or not config.has("yard_gate"): return restrictions
	var origin: Vector2i=model.cell_vec(truck.cell)
	var gate: Vector2i=model.cell_vec(config.yard_gate)
	var dock: Vector2i=model.dispatch_cell() if inbound else model.receiving_cell()
	var destination: Vector2i=gate if truck.phase=="Departing" else dock
	var path: Array=model.path_between(origin,destination)
	restrictions[origin]=true
	for point in path: restrictions[model.cell_vec(point)]=true
	if truck.phase!="Departing":
		for point in model.path_between(dock,gate): restrictions[model.cell_vec(point)]=true
	return restrictions

static func yard_entry_available(model, inbound: bool) -> bool:
	var config: Dictionary=model.s.get("supply",{}).get("receiving",{}) if inbound else model.s.get("shipping",{})
	if not config.has("yard_gate"): return true
	var gate: Vector2i=model.cell_vec(config.yard_gate)
	var dock: Vector2i=model.receiving_cell() if inbound else model.dispatch_cell()
	if model.SafetyIncidents.restricted_tiles(model.s).has(gate): return false
	var restrictions: Dictionary=yard_reserved_tiles(model,inbound)
	var other_config: Dictionary=model.s.get("shipping",{}) if inbound else model.s.get("supply",{}).get("receiving",{})
	if other_config.get("yard_truck",{}).get("cell",[])==config.yard_gate: return false
	# A shared entry is not itself the whole lane: allow a passing alternative
	# on open layouts, but keep the existing truck's full remaining segment.
	restrictions.erase(gate)
	return not model.path_between(gate,dock,Vector2i(-1,-1),restrictions).is_empty()
