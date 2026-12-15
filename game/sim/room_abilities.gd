extends RefCounted
## Rooms do real work. Each placed planner room (site.rooms) maps to a workplace catalogue room type
## and applies that type's ability with a traceable effect in the event log or order trace:
##   fatigue_recovery  Break room       breaks taken in the room recover fatigue x multiplier
##   training_speed    Training room    cross-training and supervised practice count down faster
##   repair_speed      Maintenance bay  breakdown repairs finish sooner
##   setup_time        Tool crib        product changeover setups are shorter
##   incident_recovery First-aid room   safety-incident control sign-off comes sooner
##   shift_change      Locker room      the shift-change (work clothes and PPE) time is shorter
## Mapping: explicit `kind` (catalogue room id such as "r10"), else a room name equal to a catalogue
## room name (case-insensitive), else purpose "break" -> Break room. With no matching room every
## function returns the unchanged base value and logs nothing, so old layouts behave as before.
## All arithmetic is integer and minute-based so saves, Ghost copies and replays stay deterministic.

const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Cranes=preload("res://game/sim/crane_zones.gd")
const Units=preload("res://game/sim/units.gd")
const SHIFT_CHANGE_MAX=60
const ABILITIES=["fatigue_recovery","training_speed","repair_speed","setup_time","incident_recovery","shift_change"]


static func catalogue_rooms() -> Array:
	return Catalogue.data().get("rooms",[])


static func room_type(room: Dictionary) -> Dictionary:
	var kind=room.get("kind","")
	for row in catalogue_rooms():
		if kind is String and not kind.is_empty():
			if row.id==kind: return row
			continue
		if str(row.name).to_lower()==str(room.get("name","")).strip_edges().to_lower(): return row
	if (not kind is String or kind.is_empty()) and room.get("purpose","work")=="break":
		for row in catalogue_rooms():
			if row.ability=="fatigue_recovery": return row
	return {}


## Validation hook for planner_rooms.parse: an explicit kind must name a catalogue room.
static func kind_error(room: Dictionary) -> String:
	if not room.has("kind"): return ""
	var kind=room.kind
	if kind is String and catalogue_rooms().any(func(row): return row.id==kind): return ""
	return "Choose a workplace catalogue room type for %s." % str(room.get("name","the room"))


## ability -> {"room": placed room name, "type": catalogue name, "multiplier": float}. First room wins.
static func active(state: Dictionary) -> Dictionary:
	var result: Dictionary={}
	var rooms=state.get("site",{}).get("rooms",[])
	if not rooms is Array: return result
	for room in rooms:
		if not room is Dictionary or room.get("closed",false): continue
		var row: Dictionary=room_type(room)
		if row.is_empty() or result.has(row.ability): continue
		result[row.ability]={"room":str(room.get("name",row.name)),"type":row.name,"multiplier":float(row.multiplier)}
	return result


static func ability(state: Dictionary, name: String) -> Dictionary:
	return active(state).get(name,{})


static func room_at(state: Dictionary, cell) -> Dictionary:
	var rooms=state.get("site",{}).get("rooms",[])
	if not rooms is Array or not cell is Array or cell.size()!=2: return {}
	for room in rooms:
		var bounds=room.get("bounds",[])
		if bounds is Array and bounds.size()==4 and cell[0]>=bounds[0] and cell[0]<bounds[0]+bounds[2] and cell[1]>=bounds[1] and cell[1]<bounds[1]+bounds[3] \
			and (not room.has("tiles") or room.tiles.any(func(t): return int(t[0])==int(cell[0]) and int(t[1])==int(cell[1]))):
			return room
	return {}


# --- Break room: fatigue recovery -------------------------------------------------------------

## crew_wellbeing.advance hook: recovery per minute for a worker on a break.
static func break_recovery(model, worker: Dictionary, base: int) -> int:
	if worker.get("task","")!="Break room": return base
	var row: Dictionary=room_type(room_at(model.s,worker.get("cell",[])))
	if row.get("ability","")!="fatigue_recovery": return base
	return roundi(base*float(row.multiplier))


## planner_rooms.advance_break hook: logs the boost when a worker settles in a break room.
static func break_arrival(model, worker: Dictionary) -> void:
	var wellbeing=load("res://game/sim/crew_wellbeing.gd")
	if not wellbeing.enabled(model): return
	var base: int=wellbeing.FATIGUE_BREAK_RECOVERY
	var boosted: int=break_recovery(model,worker,base)
	if boosted==base: return
	var room: Dictionary=room_at(model.s,worker.cell)
	model.log_event("%s: %s recovers fatigue %sx faster here (%d.%d%% a minute instead of %d.%d%%)." % [
		room.get("name","Break room"),worker.name,multiplier_text(float(boosted)/base),boosted/10,boosted%10,base/10,base%10])


# --- Training room: course and practice speed -------------------------------------------------

## Minutes of training progress this minute (1 without a training room). Deterministic by minute.
static func training_step(model, remaining: int) -> int:
	var room: Dictionary=ability(model.s,"training_speed")
	if room.is_empty() or remaining<=1: return mini(1,maxi(remaining,0))
	var factor: float=float(room.multiplier)
	var minute: int=int(model.s.minute)
	var step: int=int(floor(factor*(minute+1)))-int(floor(factor*minute))
	return clampi(step,1,remaining)


## Logged when a course or supervised practice starts (simulation.train / supervised_practice.start).
static func note_training(model, worker: Dictionary, minutes: int) -> void:
	var room: Dictionary=ability(model.s,"training_speed")
	if room.is_empty(): return
	model.log_event("%s: %s's %dm session runs %sx faster (about %dm)." % [room.room,worker.name,minutes,
		multiplier_text(room.multiplier),ceili(minutes/float(room.multiplier))])


# --- Maintenance bay: repair speed ------------------------------------------------------------

static func repair_minutes(model, base: int, station_label: String="") -> int:
	var room: Dictionary=ability(model.s,"repair_speed")
	if room.is_empty(): return base
	var minutes: int=maxi(1,ceili(base/float(room.multiplier)))
	if minutes<base:
		model.log_event("%s: %srepair takes %dm instead of %dm." % [room.room,station_label+" " if not station_label.is_empty() else "",minutes,base])
	return minutes


# --- Tool crib: setup / changeover time -------------------------------------------------------

## simulation.apply_changeover hook: shortens a product changeover and traces it on the order.
## A crane-served heavy machine then halves the remaining setup (crane_zones.gd).
static func setup_minutes(model, job: Dictionary, base: int) -> int:
	var room: Dictionary=ability(model.s,"setup_time")
	var minutes: int=base
	if not room.is_empty() and base>1:
		minutes=maxi(1,floori(base*float(room.multiplier)))
		if minutes<base:
			model.trace_order(job,"%s: tools staged, setup cut from %dm to %dm." % [room.room,base,minutes])
	return Cranes.setup_minutes(model,job,minutes)


# --- First-aid room: incident recovery --------------------------------------------------------

## Called once when a safety incident is reported. Shortens its control time and returns text that the
## caller appends to the incident event (so it reaches the event log and the order trace).
static func incident_recovery(model, incident: Dictionary) -> String:
	var room: Dictionary=ability(model.s,"incident_recovery")
	if room.is_empty() or incident.has("first_aid_from"): return ""
	var original: int=int(incident.control_minutes)
	var minutes: int=maxi(1,ceili(original*float(room.multiplier)))
	if minutes>=original: return ""
	incident.first_aid_from=original
	incident.control_minutes=minutes
	return " %s: controls can be signed off after %dm instead of %dm." % [room.room,minutes,original]


# --- Locker room: shift change ----------------------------------------------------------------

## Opt-in shift-change (work clothes and PPE) time applied when a business shift opens. 0 = none.
static func set_shift_change(model, minutes: int) -> String:
	if minutes<0 or minutes>SHIFT_CHANGE_MAX: return "Shift change must be 0 to %d minutes." % SHIFT_CHANGE_MAX
	if minutes==0: model.s.erase("shift_change_minutes")
	else: model.s.shift_change_minutes=minutes
	return "Shift change set to %dm." % minutes


static func shift_change_minutes(state: Dictionary) -> int:
	var base: int=int(state.get("shift_change_minutes",0))
	if base<=0: return 0
	var room: Dictionary=ability(state,"shift_change")
	return base if room.is_empty() else maxi(1,ceili(base*float(room.multiplier)))


## crew_wellbeing.open_shift hook (runs for both new-shift paths).
static func open_shift(model) -> void:
	var minutes: int=shift_change_minutes(model.s)
	if minutes<=0: return
	var base: int=int(model.s.shift_change_minutes)
	for worker in model.s.workers:
		if worker.has("departed"): continue
		worker.shift_change_until=int(model.s.minute)+minutes
	var room: Dictionary=ability(model.s,"shift_change")
	model.log_event("Shift change: the crew is changing into work clothes and PPE for %dm%s." % [minutes,
		" (%s cuts it from %dm)" % [room.room,base] if minutes<base else ""])


## simulation.within_worker_calendar hook.
static func changing(worker: Dictionary, minute: int) -> bool:
	return int(worker.get("shift_change_until",0))>minute


# --- Save validation --------------------------------------------------------------------------

static func valid(state: Dictionary) -> bool:
	if state.has("shift_change_minutes") and not Units.whole(state.shift_change_minutes,1,SHIFT_CHANGE_MAX): return false
	var minute: int=int(state.get("minute",0))
	for worker in state.get("workers",[]):
		if worker.has("shift_change_until") and not Units.whole(worker.shift_change_until,0,minute+SHIFT_CHANGE_MAX): return false
	for incident in state.get("safety_incidents",[]):
		if incident is Dictionary and incident.has("first_aid_from"):
			if not Units.whole(incident.first_aid_from,1,1000000) or int(incident.first_aid_from)<=int(incident.get("control_minutes",0)): return false
	return true



static func multiplier_text(value: float) -> String:
	return str(int(value)) if is_equal_approx(value,round(value)) else "%.1f" % value


## Human summary for room panels and reports.
static func summary(state: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	var rooms: Dictionary=active(state)
	for name in ABILITIES:
		if rooms.has(name):
			var row: Dictionary=Catalogue.room(name)
			lines.append("%s (%s): %s" % [rooms[name].room,rooms[name].type,row.get("note","")])
	return lines
