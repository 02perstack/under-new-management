extends RefCounted
## #1727: one machine on a floor may carry a temperature sensor, and the sensor can drift. Two values, never mixed:
## real() follows the wear of the machine; shown() is what the sensor says. Pages and the automatic stop use shown(), breakdowns and
## what a person finds use real(). Whoever reads the page, and the line logged with every stop, also hears the machine (sound()), which is never wrong.
## Kept on the machine itself, so it goes where the machine goes: station.sensor, and station.holds.sensor = the minute a stop ends.
## Temperatures are whole tenths of a degree. Fictional balance numbers.

const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const KEY="sensor"
const COST=90
const METER_COST=20
const ADJUST_COST=30
const PERSON_MINUTES=5
const STOP_MINUTES=15
## Minutes of work after a stop before the sensor can stop the machine again.
const QUIET_MINUTES=30
const ROOM=200
const FRESH=400
const PER_MINUTE=3
const ALARM=700
## A difference that no check counts as wrong.
const CLOSE=30
const MAX_DRIFT=250
const COUNTS=["false","right","missed","open_false","open_right","spent","person","tested"]
const WAYS=["listen","measure","test"]
const SOUNDS=["an even, quiet running","a louder running than after a service","a loud and rough running"]

static func holder(state: Dictionary) -> int:
	return state.stations.find_custom(func(station): return station.has(KEY))

static func worked(station: Dictionary) -> int:
	return int(station.get("worked",0))

static func real(station: Dictionary) -> int:
	return FRESH+PER_MINUTE*int(station.get("wear",0))

## How far the sensor is off; it begins some time after it was fitted or adjusted and grows with the work of the machine.
static func drift(station: Dictionary) -> int:
	var sensor: Dictionary=station[KEY]
	return int(sensor.way)*mini(MAX_DRIFT,maxi(0,worked(station)-int(sensor.at)-int(sensor.from))*int(sensor.rate))

static func shown(station: Dictionary) -> int:
	return real(station)+drift(station)

static func degrees(tenths: int) -> int:
	return floori(tenths/10.0)

## 0 quiet, 1 louder, 2 rough: from the real state only.
static func loudness(station: Dictionary) -> int:
	return 2 if real(station)>=ALARM else (1 if real(station)>=ALARM-90 else 0)

static func sound(station: Dictionary) -> String:
	return SOUNDS[loudness(station)]

static func fresh(model, station: Dictionary, n: int) -> Dictionary:
	var draw: Callable=func(what: String) -> float: return Draws.unit(model.LatePayers.run_seed(model),"sensor_drift",what,n)
	return {"n":n,"at":worked(station),"from":30+int(draw.call("from")*61),"way":1 if draw.call("way")<0.5 else -1,"rate":2+int(draw.call("rate")*3),"checks":{}}

static func fit(model, index: int) -> String:
	if not model.s.has("business") or not model.s.has("supply"): return "A sensor belongs to a running business."
	if index<0 or index>=model.s.stations.size(): return "Select a station first."
	if holder(model.s)>=0: return "One machine on this floor already has a sensor."
	if model.s.cash<COST: return "Not enough cash for the sensor."
	var station: Dictionary=model.s.stations[index]
	model.spend(COST,"upkeep")
	station[KEY]=fresh(model,station,0).merged({"quiet":0,"testing":false})
	for key in COUNTS: station[KEY][key]=0
	return say(model,"%s has a temperature sensor now." % model.station_name(station))

static func say(model, text: String) -> String:
	model.log_event(text)
	return text

static func listeners(model, index: int) -> Array:
	return idle(model).filter(func(at): return model.Maintenance.qualified(model,at,index))

static func idle(model) -> Array:
	return range(model.s.workers.size()).filter(func(at): return Safety.present(model,at) and int(model.s.workers[at].job)<0 and model.delegation_available(model.s.workers[at]))

## Why this way cannot be used now, "" when it can.
static func refusal(model, way: String) -> String:
	var at: int=holder(model.s)
	if at<0: return "No machine on this floor has a sensor."
	var station: Dictionary=model.s.stations[at]
	if model.shift_ended(): return "Check the sensor during an open shift."
	if station.get("broken",false) or int(station.get("service_left",0))>0: return "The machine is broken or being serviced. Check the sensor when it can run again."
	if station[KEY].testing: return "The simple test is still running."
	if int(station[KEY].checks.get(way,{}).get("minute",-1))==int(model.s.minute): return "You have just done that."
	match way:
		"listen": return "" if not listeners(model,at).is_empty() else "Nobody who knows this machine is free now."
		"measure":
			if idle(model).is_empty(): return "Nobody is free now."
			return "" if model.s.cash>=METER_COST else "Not enough cash for the hand thermometer."
		"test": return "" if not model.station_outage_active(station) else "The machine is stopped already. Test the sensor when it runs again."
	return "Choose one of the three ways."

static func check(model, way: String) -> String:
	var no: String=refusal(model,way)
	if not no.is_empty(): return no
	var at: int=holder(model.s)
	var station: Dictionary=model.s.stations[at]
	var sensor: Dictionary=station[KEY]
	var name: String=model.station_name(station)
	if way=="test":
		sensor.testing=true
		sensor.tested=int(sensor.tested)+STOP_MINUTES
		stop(model,station)
		return say(model,"%s stands for %d minutes and cools down to test its sensor." % [name,STOP_MINUTES])
	var by: int=(listeners(model,at) if way=="listen" else idle(model))[0]
	model.ShiftPreparation.leave_floor(model,[by],PERSON_MINUTES)
	sensor.person=int(sensor.person)+PERSON_MINUTES
	if way=="listen":
		var band: Array=[[FRESH,ALARM-91],[ALARM-90,ALARM-1],[ALARM,FRESH+PER_MINUTE*model.FAILURE_WEAR]][loudness(station)]
		note(model,sensor,way,shown(station),band[0],maxi(band[1],real(station)))
		return say(model,"%s listened at %s for %d minutes." % [model.s.workers[by].name,name,PERSON_MINUTES])
	model.spend(METER_COST,"upkeep")
	sensor.spent=int(sensor.spent)+METER_COST
	note(model,sensor,way,shown(station),real(station),real(station))
	settle(sensor)
	return say(model,"%s measured at %s with a hand thermometer for %d minutes." % [model.s.workers[by].name,name,PERSON_MINUTES])

static func note(model, sensor: Dictionary, way: String, reading: int, low: int, high: int) -> void:
	sensor.checks[way]={"shift":model.ShiftPreparation.shift(model),"minute":int(model.s.minute),"shown":reading,"low":low,"high":high}

static func fits(row: Dictionary) -> bool:
	return int(row.shown)>=int(row.low)-CLOSE and int(row.shown)<=int(row.high)+CLOSE

static func stop(model, station: Dictionary) -> void:
	Safety.hold(station,KEY,int(model.s.minute)+STOP_MINUTES)
	station[KEY].quiet=worked(station)+QUIET_MINUTES

## Now it is known which alarms were right.
static func settle(sensor: Dictionary) -> void:
	for kind in ["false","right"]:
		sensor[kind]=int(sensor[kind])+int(sensor["open_"+kind])
		sensor["open_"+kind]=0

static func adjust(model) -> String:
	var at: int=holder(model.s)
	if at<0: return "No machine on this floor has a sensor."
	var station: Dictionary=model.s.stations[at]
	var sensor: Dictionary=station[KEY]
	if sensor.testing: return "The simple test is still running."
	if int(sensor.at)==worked(station): return "The machine has not worked since the sensor was fitted or adjusted."
	if model.s.cash<ADJUST_COST: return "Not enough cash to adjust the sensor."
	var off: int=drift(station)
	settle(sensor)
	model.spend(ADJUST_COST,"upkeep")
	sensor.spent=int(sensor.spent)+ADJUST_COST
	sensor.merge(fresh(model,station,int(sensor.n)+1),true)
	if absi(off)<=CLOSE: return say(model,"The sensor of %s was right. Nobody needed to adjust it." % model.station_name(station))
	return say(model,("The sensor of %s is adjusted. It showed %d degrees too much." if off>0 else "The sensor of %s is adjusted. It showed %d degrees too little.") % [model.station_name(station),roundi(absi(off)/10.0)])

static func take_off(model) -> String:
	var at: int=holder(model.s)
	if at<0: return "No machine on this floor has a sensor."
	var station: Dictionary=model.s.stations[at]
	station.erase(KEY)
	Safety.release(station,KEY)
	return say(model,"%s has no sensor any more." % model.station_name(station))

## Once a minute: a stop ends, the simple test gives its answer, and a warm reading stops a working machine.
static func advance(model) -> void:
	var at: int=holder(model.s)
	if at<0: return
	var station: Dictionary=model.s.stations[at]
	var sensor: Dictionary=station[KEY]
	var name: String=model.station_name(station)
	if station.get("holds",{}).has(KEY):
		if int(model.s.minute)<int(station.holds[KEY]): return
		Safety.release(station,KEY)
		if sensor.testing:
			sensor.testing=false
			note(model,sensor,"test",ROOM+drift(station),ROOM,ROOM)
			settle(sensor)
			model.log_event("%s has cooled down to %d degrees. Its sensor shows %d." % [name,degrees(ROOM),degrees(ROOM+drift(station))])
		return
	if int(station.busy)<0 or station.get("broken",false) or model.station_outage_active(station): return
	if shown(station)>=ALARM:
		if worked(station)<int(sensor.quiet): return
		var kind: String="open_right" if real(station)>=ALARM-CLOSE else "open_false"
		sensor[kind]=int(sensor[kind])+1
		stop(model,station)
		model.log_event("The sensor stopped %s for %d minutes: it shows %d degrees. What you hear there is %s." % [name,STOP_MINUTES,degrees(shown(station)),sound(station)])
	elif real(station)>=ALARM and worked(station)>=int(sensor.quiet):
		sensor.quiet=worked(station)+QUIET_MINUTES
		model.log_event("%s runs loud and rough, but its sensor shows only %d degrees." % [name,degrees(shown(station))])

## Called when a machine breaks down: did the sensor say nothing about a machine that was really too warm?
static func broke(model, station: Dictionary) -> void:
	if not station.has(KEY) or real(station)<ALARM-CLOSE or shown(station)>=ALARM: return
	station[KEY].missed=int(station[KEY].missed)+1
	model.log_event("%s broke down, and its sensor showed only %d degrees." % [model.station_name(station),degrees(shown(station))])

## A forecast takes the sensor at its word: what comes out of it must not give a drift away.
static func trust(state: Dictionary) -> void:
	var at: int=holder(state)
	if at>=0: state.stations[at][KEY].rate=0

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.get("stations") is Array: return true
	var found: int=0
	for station in state.stations:
		var held: bool=station.get("holds",{}).has(KEY)
		if not station.has(KEY):
			if held: return false
			continue
		found+=1
		var sensor=station[KEY]
		if found>1 or not sensor is Dictionary or sensor.size()!=8+COUNTS.size() or not sensor.get("testing") is bool or not sensor.get("checks") is Dictionary: return false
		if not COUNTS.all(func(key): return Units.whole(sensor.get(key),0,1000000000)): return false
		if not Units.whole(sensor.get("n"),0,1000000) or not Units.whole(sensor.get("at"),0,worked(station)) or not Units.whole(sensor.get("quiet"),0,worked(station)+QUIET_MINUTES): return false
		if not Units.whole(sensor.get("from"),30,90) or not Units.whole(sensor.get("rate"),0,4) or not Units.whole(sensor.get("way"),-1,1) or int(sensor.way)==0: return false
		if sensor.testing and not held or held and not Units.whole(station.holds[KEY],1,int(state.minute)+STOP_MINUTES): return false
		for way in sensor.checks:
			var row=sensor.checks[way]
			if way not in WAYS or not row is Dictionary or row.size()!=5 or not Units.whole(row.get("shift"),1,1000000) or not Units.whole(row.get("minute"),0,int(state.minute)): return false
			if not ["shown","low","high"].all(func(key): return Units.whole(row.get(key),ROOM-MAX_DRIFT,1000000)): return false
	return true
