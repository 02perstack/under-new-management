extends RefCounted
## Build 16A: equipment profiles with sourced capabilities (HF-15, ACC-257), journey time and
## clearance from speed, acceleration, braking, turns, grades and shared crossings with segment
## reservations (HF-16, ACC-257), and purchase/lease/commissioning/qualification/energy/charging/
## service/downtime costs with condition, hours and maintenance kept across shifts in the optional
## state.equipment section (HF-17, ACC-258). Model only; 17B surfaces it.
##
## Values are representative of published data sheets for each class, not one manufacturer's
## model. Lift-truck capacity is rated at a load centre (ISO 22915 / ISO 3691-1 practice) and is
## derated by moment for a longer load centre and above the full-capacity lift height. The stacking
## aisle uses the usual data-sheet sum: turning radius + axle-to-fork-face + load length + 200 mm.

const EnvironmentRollup=preload("res://game/sim/environment_rollup.gd")
const Receipt=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="equipment"
const CLEARANCE_MM=200
const SIDE_CLEARANCE_MM=150
const CROSSING_STOP_S=4.0
const HANDLING_S=60.0
const LOADED_SPEED_PERCENT=85
const MAX_UNITS=12
const FLEET_TYPES={"counterbalance_2t5":"h03","reach_1t6":"h04","pallet_truck_2t":"h02"}
const PROFILES={
	"counterbalance_2t5":{"kind":"lift_truck","label":"Counterbalance truck 2.5 t","rated_kg":2500,"load_centre_mm":500,
		"max_lift_m":4.5,"full_lift_m":3.3,"residual_percent":80,"fork_mm":1150,"width_mm":1150,"turn_radius_mm":2200,"axle_to_face_mm":450,
		"entry":["end","side"],"speed_mps":4.4,"accel_mps2":0.9,"brake_mps2":1.5,"turn_speed_mps":1.4,"max_grade_percent":15,
		"licence":"forklift","purchase":32000,"lease_per_shift":95,"commissioning":1200,"qualification":450,
		"energy_per_hour":3.2,"runtime_minutes":360,"charge_minutes":120,"service_hours":250,"service_minutes":90,"service_cost":380,
		"downtime_percent":3,"reserve_percent":20,
		"source":"Representative 2.5 t electric counterbalance data sheet; capacity at 500 mm load centre (ISO 22915)."},
	"reach_1t6":{"kind":"lift_truck","label":"Reach truck 1.6 t","rated_kg":1600,"load_centre_mm":600,
		"max_lift_m":9.0,"full_lift_m":6.0,"residual_percent":70,"fork_mm":1150,"width_mm":1270,"turn_radius_mm":1600,"axle_to_face_mm":0,
		"entry":["end"],"speed_mps":3.0,"accel_mps2":0.6,"brake_mps2":1.2,"turn_speed_mps":1.0,"max_grade_percent":5,
		"licence":"forklift","purchase":41000,"lease_per_shift":120,"commissioning":1500,"qualification":600,
		"energy_per_hour":2.8,"runtime_minutes":420,"charge_minutes":150,"service_hours":250,"service_minutes":120,"service_cost":450,
		"downtime_percent":4,"reserve_percent":20,
		"source":"Representative 1.6 t reach truck data sheet; capacity at 600 mm load centre; forks retract inside the wheelbase."},
	"pallet_truck_2t":{"kind":"lift_truck","label":"Powered pallet truck 2 t","rated_kg":2000,"load_centre_mm":600,
		"max_lift_m":0.2,"full_lift_m":0.2,"residual_percent":100,"fork_mm":1150,"width_mm":720,"turn_radius_mm":1500,"axle_to_face_mm":0,
		"entry":["end"],"speed_mps":1.6,"accel_mps2":0.5,"brake_mps2":1.0,"turn_speed_mps":0.8,"max_grade_percent":8,
		"licence":"","purchase":6500,"lease_per_shift":25,"commissioning":200,"qualification":120,
		"energy_per_hour":0.6,"runtime_minutes":480,"charge_minutes":240,"service_hours":500,"service_minutes":45,"service_cost":160,
		"downtime_percent":2,"reserve_percent":10,
		"source":"Representative 2 t pedestrian powered pallet truck data sheet; enters stringer pallets from the open ends only."},
	"overhead_crane_5t":{"kind":"crane","label":"Overhead crane 5 t","rated_kg":5000,"hook_cm":600,"configs":["single_hook","spreader_beam"],
		"speed_mps":0.5,"accel_mps2":0.2,"brake_mps2":0.3,"turn_speed_mps":0.5,"max_grade_percent":0,
		"licence":"crane","purchase":58000,"lease_per_shift":0,"commissioning":6000,"qualification":700,
		"energy_per_hour":1.5,"runtime_minutes":0,"charge_minutes":0,"service_hours":400,"service_minutes":180,"service_cost":900,
		"downtime_percent":1,"reserve_percent":25,
		"source":"Representative 5 t single-girder overhead crane; coverage is its runway, lifts follow an approved lift plan (configuration)."},
}

static func profile(id: String) -> Dictionary:
	return PROFILES.get(id,{})

# ---------------------------------------------------------------- capability checks (HF-15)

## Capacity at a load centre and lift height: moment derating beyond the rated load centre and a
## linear fall to the residual percentage between the full-capacity height and the maximum lift.
static func capacity_at(id: String, load_centre_mm: float, lift_m: float) -> float:
	var row: Dictionary=profile(id)
	if row.get("kind")!="lift_truck" or lift_m>float(row.max_lift_m): return 0.0
	var capacity: float=float(row.rated_kg)*float(row.load_centre_mm)/maxf(float(row.load_centre_mm),load_centre_mm)
	if lift_m>float(row.full_lift_m):
		var span: float=maxf(0.01,float(row.max_lift_m)-float(row.full_lift_m))
		var share: float=(lift_m-float(row.full_lift_m))/span
		capacity*=1.0-share*(100.0-float(row.residual_percent))/100.0
	return capacity

static func required_aisle_mm(id: String, unit_load: Dictionary) -> int:
	var row: Dictionary=profile(id)
	return int(row.turn_radius_mm)+int(row.axle_to_face_mm)+int(unit_load.get("length_mm",1200))+CLEARANCE_MM

## unit_load: {kg, length_mm, width_mm, load_centre_mm?, entry: "ends"|"all"}; bay: {lift_m, aisle_mm, approach: "end"|"side"}.
static func check_lift_truck(id: String, unit_load: Dictionary, bay: Dictionary) -> Dictionary:
	var row: Dictionary=profile(id)
	if row.get("kind")!="lift_truck": return {"ok":false,"checks":[{"check":"profile","ok":false,"evidence":"Not a lift truck profile."}]}
	var centre: float=float(unit_load.get("load_centre_mm",float(unit_load.get("length_mm",1200))/2.0))
	var lift: float=float(bay.get("lift_m",0.0))
	var capacity: float=capacity_at(id,centre,lift)
	var approach: String=bay.get("approach","end")
	var entry_ok: bool=approach in row.entry and (unit_load.get("entry","all")=="all" or approach=="end")
	var aisle: int=required_aisle_mm(id,unit_load)
	var checks: Array=[
		{"check":"capacity","ok":float(unit_load.kg)<=float(row.rated_kg),"evidence":"%d kg against %d kg rated at %d mm" % [int(unit_load.kg),int(row.rated_kg),int(row.load_centre_mm)]},
		{"check":"load_centre","ok":float(unit_load.kg)<=capacity,"evidence":"%d kg against %d kg at a %d mm load centre and %.1f m" % [int(unit_load.kg),int(capacity),int(centre),lift]},
		{"check":"lift_height","ok":lift<=float(row.max_lift_m),"evidence":"%.1f m bay, %.1f m maximum lift" % [lift,float(row.max_lift_m)]},
		{"check":"fork_entry","ok":entry_ok and int(row.fork_mm)>=int(float(unit_load.get("length_mm",1200))*0.6),"evidence":"%s approach to a load entered from %s" % [approach,unit_load.get("entry","all")]},
		{"check":"turn","ok":int(bay.get("aisle_mm",0))>=aisle,"evidence":"loaded turn needs a %d mm aisle; the bay has %d mm" % [aisle,int(bay.get("aisle_mm",0))]},
	]
	return {"ok":checks.all(func(entry): return entry.ok),"checks":checks,"profile":row.label,"source":row.source,
		"failed":checks.filter(func(entry): return not entry.ok).map(func(entry): return entry.check)}

static func handling_options(unit_load: Dictionary, bay: Dictionary) -> Array:
	var options: Array=[]
	for id in PROFILES:
		if PROFILES[id].kind=="lift_truck" and check_lift_truck(id,unit_load,bay).ok: options.append(id)
	return options

## Overhead crane: runway coverage, hook reach, capacity, an approved lift configuration and an
## authorised operator (crane licence). zone: workplace.overhead_cranes entry or {bounds, capacity_kg, hook_cm}.
static func check_crane(model, zone: Dictionary, cell: Vector2i, unit_load: Dictionary, config: String, worker_index: int) -> Dictionary:
	var row: Dictionary=profile("overhead_crane_5t")
	var bounds: Array=zone.get("bounds",[0,0,0,0])
	var inside: bool=cell.x>=int(bounds[0]) and cell.y>=int(bounds[1]) and cell.x<int(bounds[0])+int(bounds[2]) and cell.y<int(bounds[1])+int(bounds[3])
	var capacity: int=int(zone.get("capacity_kg",row.rated_kg))
	var hook: int=int(zone.get("hook_cm",row.hook_cm))
	var worker: Dictionary=model.s.workers[worker_index] if worker_index>=0 and worker_index<model.s.workers.size() else {}
	var checks: Array=[
		{"check":"runway","ok":inside,"evidence":"bay (%d, %d) %s the runway %s" % [cell.x,cell.y,"inside" if inside else "outside",str(bounds)]},
		{"check":"capacity","ok":int(unit_load.kg)<=capacity,"evidence":"%d kg against %d kg" % [int(unit_load.kg),capacity]},
		{"check":"hook_reach","ok":int(unit_load.get("lift_cm",0))<=hook,"evidence":"%d cm lift, %d cm hook height" % [int(unit_load.get("lift_cm",0)),hook]},
		{"check":"configuration","ok":config in row.configs,"evidence":"%s %s an approved lift configuration" % [config,"is" if config in row.configs else "is not"]},
		{"check":"operator","ok":not worker.is_empty() and "crane" in worker.get("licences",[]),"evidence":"%s %s a crane licence" % [worker.get("name","nobody"),"holds" if "crane" in worker.get("licences",[]) else "lacks"]},
	]
	return {"ok":checks.all(func(entry): return entry.ok),"checks":checks,"failed":checks.filter(func(entry): return not entry.ok).map(func(entry): return entry.check)}

# ---------------------------------------------------------------- journeys (HF-16)

## Time to run one segment from rest to rest: accelerate, cruise and brake (a triangle when short),
## at a loaded speed reduced on a grade, plus each quarter turn at turn speed and a stop at a crossing.
static func segment_seconds(row: Dictionary, segment: Dictionary, loaded: bool) -> float:
	var length: float=float(segment.get("length_m",0.0))
	var speed: float=float(row.speed_mps)*(LOADED_SPEED_PERCENT/100.0 if loaded else 1.0)
	speed*=maxf(0.4,1.0-float(segment.get("grade_percent",0.0))/30.0)
	var a: float=float(row.accel_mps2)
	var b: float=float(row.brake_mps2)
	var ramp: float=speed*speed/(2.0*a)+speed*speed/(2.0*b)
	var seconds: float
	if length>=ramp: seconds=length/speed+speed/(2.0*a)+speed/(2.0*b)
	else:
		var peak: float=sqrt(2.0*length*a*b/(a+b))
		seconds=peak/a+peak/b
	seconds+=int(segment.get("turns",0))*(PI/2.0*float(row.get("turn_radius_mm",1500))/1000.0)/float(row.turn_speed_mps)
	if segment.get("crossing",false): seconds+=CROSSING_STOP_S
	return seconds

## One route: segments [{id, length_m, clear_mm, turns, grade_percent, crossing, object}],
## reservations [{segment, from, to, by}] in seconds. A segment too narrow for the vehicle and load is
## a clearance conflict naming the object, segment and load, found before the work is assigned; an
## occupied segment means waiting at its entry, never driving through.
static func journey(id: String, unit_load: Dictionary, segments: Array, reservations: Array=[], start_s: float=0.0, by: String="") -> Dictionary:
	var row: Dictionary=profile(id)
	var width: int=maxi(int(row.get("width_mm",0)),int(unit_load.get("width_mm",0)))+2*SIDE_CLEARANCE_MM
	var conflicts: Array=[]
	for segment in segments:
		if float(segment.get("grade_percent",0.0))>float(row.max_grade_percent):
			conflicts.append({"object":"grade","segment":segment.id,"load":unit_load.get("name","load"),"need_mm":0,"clear_mm":0,
				"text":"%s: %.0f%% grade exceeds the %d%% limit" % [segment.id,float(segment.grade_percent),int(row.max_grade_percent)]})
		elif int(segment.get("clear_mm",100000))<width:
			conflicts.append({"object":segment.get("object","obstruction"),"segment":segment.id,"load":unit_load.get("name","load"),"need_mm":width,"clear_mm":int(segment.clear_mm),
				"text":"%s at %s: %s needs %d mm, %d mm clear" % [segment.get("object","obstruction"),segment.id,unit_load.get("name","load"),width,int(segment.clear_mm)]})
	if not conflicts.is_empty():
		return {"feasible":false,"seconds":0.0,"wait_seconds":0.0,"conflicts":conflicts,"claims":[],"action":"pause"}
	var clock: float=start_s
	var waited: float=0.0
	var claims: Array=[]
	for segment in segments:
		var duration: float=segment_seconds(row,segment,unit_load.get("kg",0)>0)
		var moved: bool=true
		while moved:
			moved=false
			for hold in reservations:
				if hold.segment==segment.id and hold.get("by","")!=by and float(hold.from)<clock+duration and clock<float(hold.to):
					waited+=float(hold.to)-clock
					clock=float(hold.to)
					moved=true
		claims.append({"segment":segment.id,"from":clock,"to":clock+duration,"by":by})
		clock+=duration
	return {"feasible":true,"seconds":clock-start_s,"wait_seconds":waited,"conflicts":[],"claims":claims,"action":"wait" if waited>0.0 else "proceed",
		"minutes":ceili((clock-start_s)/60.0)}

## Choose among routes: the fastest feasible one (including its waits); none feasible means pause.
static func plan_route(id: String, unit_load: Dictionary, routes: Array, reservations: Array=[], start_s: float=0.0, by: String="") -> Dictionary:
	var best: Dictionary={}
	var conflicts: Array=[]
	for index in routes.size():
		var result: Dictionary=journey(id,unit_load,routes[index],reservations,start_s,by)
		result.route=index
		if not result.feasible:
			conflicts.append_array(result.conflicts)
			continue
		if best.is_empty() or float(result.seconds)<float(best.seconds): best=result
	if best.is_empty(): return {"feasible":false,"action":"pause","conflicts":conflicts,"route":-1,"seconds":0.0,"wait_seconds":0.0,"claims":[]}
	best.conflicts=conflicts
	if int(best.route)>0 and not conflicts.is_empty(): best.action="reroute"
	return best

# ---------------------------------------------------------------- costs and options (HF-17)

## Moves a unit makes per shift on a cycle (out and back plus pick and drop), after its downtime,
## charging and reserve allowances.
static func moves_per_shift(id: String, cycle_seconds: float, shift_minutes: int) -> int:
	var row: Dictionary=profile(id)
	var minutes: float=float(shift_minutes)*(100.0-float(row.downtime_percent)-float(row.reserve_percent))/100.0
	if int(row.runtime_minutes)>0 and shift_minutes>int(row.runtime_minutes): minutes-=float(row.charge_minutes)
	return int(floor(maxf(0.0,minutes)*60.0/maxf(1.0,cycle_seconds)))

static func per_shift_cost(id: String, shift_minutes: int, leased: bool) -> int:
	var row: Dictionary=profile(id)
	var hours: float=float(shift_minutes)/60.0
	var service: float=float(row.service_cost)*hours/float(row.service_hours)
	return roundi(float(row.energy_per_hour)*hours+service+(float(row.lease_per_shift) if leased else 0.0))

## Compare responses to a handling constraint over a horizon of shifts. base: {profile, units,
## licensed_drivers, cycle_seconds, waiting_minutes, demand_moves, shift_minutes}. options:
## {kind: buy|lease|dock_slot|route, profile?, shifts?, saves_minutes?, cycle_seconds?, cost?}.
static func compare_options(base: Dictionary, options: Array) -> Array:
	var shift_minutes: int=int(base.get("shift_minutes",220))
	var cycle: float=float(base.cycle_seconds)
	var units: int=int(base.units)
	var waiting: float=float(base.get("waiting_minutes",0))
	var base_moves: int=units*moves_per_shift(base.profile,cycle,shift_minutes-int(waiting))
	var rows: Array=[{"option":"current","capacity":base_moves,"capacity_change":0,"operator_minutes":units*shift_minutes,"drivers_needed":units,
		"cash_now":0,"per_shift":units*per_shift_cost(base.profile,shift_minutes,false),"horizon_cash":0,"meets_demand":base_moves>=int(base.get("demand_moves",0))}]
	for option in options:
		var kind: String=option.kind
		var horizon: int=int(option.get("shifts",base.get("horizon",4)))
		var id: String=option.get("profile",base.profile)
		var row: Dictionary={"option":kind,"capacity":base_moves,"operator_minutes":units*shift_minutes,"drivers_needed":units,"cash_now":0,
			"per_shift":units*per_shift_cost(base.profile,shift_minutes,false)}
		match kind:
			"buy","lease":
				var leased: bool=kind=="lease"
				row.capacity=base_moves+moves_per_shift(id,cycle,shift_minutes-int(waiting))
				row.operator_minutes+=shift_minutes
				row.drivers_needed=units+1
				var extra_licence: int=maxi(0,row.drivers_needed-int(base.get("licensed_drivers",units)))
				row.cash_now=(0 if leased else int(profile(id).purchase))+int(profile(id).commissioning)+extra_licence*int(profile(id).qualification)
				row.per_shift+=per_shift_cost(id,shift_minutes,leased)
			"dock_slot":
				var saved: float=minf(waiting,float(option.get("saves_minutes",waiting)))
				row.capacity=units*moves_per_shift(base.profile,cycle,shift_minutes-int(waiting-saved))
				row.cash_now=int(option.get("cost",0))
			"route":
				var faster: float=float(option.get("cycle_seconds",cycle))
				row.capacity=units*moves_per_shift(base.profile,faster,shift_minutes-int(waiting))
				row.cash_now=int(option.get("cost",0))
				row.operator_minutes_per_move=snappedf(float(row.operator_minutes)/maxf(1.0,float(row.capacity)),0.1)
		row.capacity_change=int(row.capacity)-base_moves
		row.horizon_cash=int(row.cash_now)+(int(row.per_shift)-int(rows[0].per_shift))*horizon
		row.meets_demand=int(row.capacity)>=int(base.get("demand_moves",0))
		row.shifts=horizon
		rows.append(row)
	return rows

# ---------------------------------------------------------------- retained condition (HF-17)

static func add_unit(model, id: String, leased: bool, fleet_index: int=-1) -> String:
	if profile(id).is_empty(): return "Choose a known equipment profile."
	if fleet_index>=0:
		var fleet_units: Array=model.s.get("fleet",{}).get("units",[])
		if fleet_index>=fleet_units.size() or fleet_units[fleet_index].type!=FLEET_TYPES.get(id,""): return "Choose a matching floor vehicle."
		if not record_for(model,fleet_index).is_empty(): return "This floor vehicle already has an operating record."
	if not model.s.has(KEY): model.s[KEY]={"units":[],"next":1}
	var state: Dictionary=model.s[KEY]
	if state.units.size()>=MAX_UNITS: return "Track at most %d equipment units." % MAX_UNITS
	var fleet: int=fleet_index if fleet_index>=0 and fleet_index<model.s.get("fleet",{}).get("units",[]).size() else -1
	var row: Dictionary=profile(id)
	state.units.append({"id":"EQ-%02d" % int(state.next),"profile":id,"fleet":fleet,"leased":leased,"minutes":0,"since_service":0,
		"condition":100,"charge":int(row.runtime_minutes),"charging_until":0,"service_until":0,"services":0,"charges":0,
		"acquired_shift":int(model.s.get("business",{}).get("shift",1)),"billed_shift":int(model.s.get("business",{}).get("shift",1))-1})
	state.next=int(state.next)+1
	model.spend(float(row.commissioning)+(0.0 if leased else float(row.purchase)),"equipment")
	return "%s %s added (%s)." % [state.units.back().id,row.label,"leased" if leased else "bought"]

## A profile record is linked explicitly to one compatible physical floor vehicle.
## Unlinked historical records remain valid; they do not create or power a vehicle.
static func record_for(model, fleet_index: int) -> Dictionary:
	for unit in model.s.get(KEY,{}).get("units",[]):
		if fleet_index>=0 and int(unit.fleet)==fleet_index: return unit
	return {}

static func fleet_available(model, fleet_index: int) -> bool:
	var record: Dictionary=record_for(model,fleet_index)
	return record.is_empty() or available(model,record)

static func bind_unit(model, equipment_id: String, fleet_index: int) -> String:
	var record: Dictionary={}
	for unit in model.s.get(KEY,{}).get("units",[]):
		if unit.id==equipment_id: record=unit
	if record.is_empty(): return "Choose an equipment operating record."
	if not available(model,record): return "Wait until the equipment is idle and available."
	var previous: int=int(record.fleet)
	if previous>=0:
		var physical: Dictionary=model.s.fleet.units[previous]
		if int(physical.move)>=0 or physical.has("duty") or int(physical.operator)>=0: return "Wait until the equipment is idle and available."
	elif in_use(model,record): return "Wait until the equipment is idle and available."
	var fleet: Array=model.s.get("fleet",{}).get("units",[])
	if fleet_index < -1 or fleet_index>=fleet.size(): return "Choose a matching floor vehicle."
	if fleet_index>=0:
		if fleet[fleet_index].type!=FLEET_TYPES.get(record.profile,""): return "Choose a matching floor vehicle."
		var existing: Dictionary=record_for(model,fleet_index)
		if not existing.is_empty() and existing.id!=equipment_id: return "This floor vehicle already has an operating record."
		if int(fleet[fleet_index].move)>=0 or fleet[fleet_index].has("duty") or int(fleet[fleet_index].operator)>=0: return "Wait until the equipment is idle and available."
	record.fleet=fleet_index
	record.erase("assigned")
	model.log_event("Equipment operating record updated: "+equipment_id)
	return ""

static func in_use(model, unit: Dictionary) -> bool:
	if int(unit.fleet)<0: return bool(unit.get("assigned",false))
	var fleet_units: Array=model.s.get("fleet",{}).get("units",[])
	if int(unit.fleet)>=fleet_units.size(): return false
	var linked: Dictionary=fleet_units[int(unit.fleet)]
	return int(linked.get("operator",-1))>=0 and (int(linked.get("move",-1))>=0 or linked.has("duty") or linked.get("parking",false))

static func available(model, unit: Dictionary) -> bool:
	return int(unit.charging_until)<=int(model.s.minute) and int(unit.service_until)<=int(model.s.minute)

## Live tick: hours, charge and condition while working; charging at the reserve; service at the
## interval. The record lives in state.equipment and so carries over to later shifts.
static func advance(model) -> void:
	if not model.s.has(KEY): return
	for unit in model.s[KEY].units:
		var row: Dictionary=profile(unit.profile)
		var shift: int=int(model.s.get("business",{}).get("shift",1))
		# Older saves start billing at the current shift, without retroactive charges.
		var billed: int=int(unit.get("billed_shift",shift-1))
		if shift>billed:
			if unit.leased: model.spend(float(row.lease_per_shift)*(shift-billed),"equipment")
			unit.billed_shift=shift
		if not available(model,unit) or not in_use(model,unit): continue
		model.spend(float(row.energy_per_hour)/60.0,"equipment")
		EnvironmentRollup.record(model,float(row.energy_per_hour))
		unit.minutes=int(unit.minutes)+1
		unit.since_service=int(unit.since_service)+1
		if int(unit.minutes)%60==0: unit.condition=maxi(0,int(unit.condition)-1)
		if int(row.runtime_minutes)>0:
			unit.charge=int(unit.charge)-1
			if int(unit.charge)<=int(row.runtime_minutes)*int(row.reserve_percent)/100:
				unit.charging_until=int(model.s.minute)+int(row.charge_minutes)
				unit.charge=int(row.runtime_minutes)
				unit.charges=int(unit.charges)+1
				model.log_event("%s %s is charging for %dm." % [unit.id,row.label,int(row.charge_minutes)])
		if int(unit.since_service)>=int(row.service_hours)*60:
			unit.service_until=int(model.s.minute)+int(row.service_minutes)
			unit.since_service=0
			unit.services=int(unit.services)+1
			unit.condition=mini(100,int(unit.condition)+10)
			model.spend(float(row.service_cost),"upkeep")
			model.log_event("%s %s is out for %dm of planned service." % [unit.id,row.label,int(row.service_minutes)])

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or not data.get("units") is Array or data.units.size()>MAX_UNITS or not Units.whole(data.get("next"),1,100000): return false
	var ids: Array=[]
	var linked: Array=[]
	for unit in data.units:
		if not unit is Dictionary or not unit.get("id") is String or unit.id in ids or not PROFILES.has(unit.get("profile")): return false
		ids.append(unit.id)
		if not Units.whole(unit.get("fleet"),-1,MAX_UNITS-1) or not unit.get("leased") is bool: return false
		for field in ["minutes","since_service","charging_until","service_until","services","charges"]:
			if not Units.whole(unit.get(field),0,2147483647): return false
		if not Units.whole(unit.get("condition"),0,100) or not Units.whole(unit.get("charge"),0,int(PROFILES[unit.profile].runtime_minutes)): return false
		if not Units.whole(unit.get("acquired_shift"),1,2147483647): return false
		if unit.has("assigned") and not unit.assigned is bool: return false
		if unit.has("billed_shift") and not Units.whole(unit.billed_shift,0,int(state.get("business",{}).get("shift",1))): return false
		if int(unit.fleet)>=0:
			var fleet: Array=state.get("fleet",{}).get("units",[])
			if int(unit.fleet)>=fleet.size() or int(unit.fleet) in linked: return false
			if not fleet[int(unit.fleet)] is Dictionary or fleet[int(unit.fleet)].get("type")!=FLEET_TYPES.get(unit.profile,""): return false
			linked.append(int(unit.fleet))
	return true
