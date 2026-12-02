extends RefCounted

## HF-18, HC-19 (sweep): day and night follow the one simulation clock.
## phase() maps the factory clock (calendar_snapshot: s.minute plus the opening clock minute) to a
## phase (night, dawn, day, dusk) and a light level from 0 (night) to 1 (full day), using sunrise and
## sunset from s.workplace.daylight {"sunrise": minute of day, "sunset": minute of day} or the
## defaults below. attendance() says who is rostered, on a break or off the clock at that moment,
## and which stations may run unattended overnight (station "unattended": true). A view can read
## both every frame; neither changes state.

const SUNRISE := 390   # 06:30
const SUNSET := 1170   # 19:30
const TWILIGHT := 45   # minutes of dawn and dusk either side

static func daylight(model) -> Dictionary:
	var spec=model.s.get("workplace",{}).get("daylight",{})
	var rise: int=SUNRISE
	var set_at: int=SUNSET
	if spec is Dictionary:
		if valid_minute(spec.get("sunrise")): rise=int(spec.sunrise)
		if valid_minute(spec.get("sunset")): set_at=int(spec.sunset)
	if set_at<=rise+2*TWILIGHT:
		rise=SUNRISE
		set_at=SUNSET
	return {"sunrise":rise,"sunset":set_at}

static func valid_minute(value) -> bool:
	return (value is int or value is float) and value>=0 and value<1440 and floor(value)==value

static func valid_daylight(value) -> bool:
	if not value is Dictionary: return false
	for key in value:
		if key not in ["sunrise","sunset"] or not valid_minute(value[key]): return false
	return int(value.get("sunset",SUNSET))>int(value.get("sunrise",SUNRISE))+2*TWILIGHT

static func phase(model, at_minute: int=-1) -> Dictionary:
	var minute: int=int(model.s.minute) if at_minute<0 else at_minute
	var clock: int=minute+int(model.OPENING_CLOCK_MINUTE)
	var time: int=clock%1440
	var day: int=floori(float(clock)/1440.0)
	var sun: Dictionary=daylight(model)
	var rise: int=sun.sunrise
	var set_at: int=sun.sunset
	var name: String="night"
	var light: float=0.0
	if time>=rise-TWILIGHT and time<rise+TWILIGHT:
		name="dawn"
		light=float(time-(rise-TWILIGHT))/float(2*TWILIGHT)
	elif time>=rise+TWILIGHT and time<set_at-TWILIGHT:
		name="day"
		light=1.0
	elif time>=set_at-TWILIGHT and time<set_at+TWILIGHT:
		name="dusk"
		light=1.0-float(time-(set_at-TWILIGHT))/float(2*TWILIGHT)
	var next_change: int
	match name:
		"night": next_change=(rise-TWILIGHT-time+1440)%1440
		"dawn": next_change=rise+TWILIGHT-time
		"day": next_change=set_at-TWILIGHT-time
		_: next_change=set_at+TWILIGHT-time
	return {"phase":name,"light":snappedf(clampf(light,0.0,1.0),0.01),"is_night":name=="night","day":day+1,
		"weekday":model.WEEKDAYS[day%7],"clock":"%02d:%02d" % [floori(time/60.0),time%60],
		"minutes_to_change":next_change,"sunrise":rise,"sunset":set_at}

## Who is on the clock at a minute: rostered and present, on a break, off roster; plus the stations
## allowed to run unattended.
static func attendance(model, at_minute: int=-1) -> Dictionary:
	var minute: int=int(model.s.minute) if at_minute<0 else at_minute
	var present: Array=[]
	var on_break: Array=[]
	var off: Array=[]
	for worker in model.s.workers:
		if worker.has("departed"): continue
		var rostered: bool=not worker.has("weekly_availability") or model.roster_window_active(worker,minute)
		if not rostered or model.window_active(worker.get("personal_leave",[]),minute): off.append(worker.name)
		elif model.unpaid_calendar_break_active(worker,minute) or int(worker.get("break_until",0))>minute: on_break.append(worker.name)
		else: present.append(worker.name)
	var unattended: Array=[]
	for index in model.s.stations.size():
		if model.s.stations[index].get("unattended",false) is bool and model.s.stations[index].get("unattended",false): unattended.append(index)
	var light: Dictionary=phase(model,minute)
	var text="%s %s · %s · %d on the clock, %d on break, %d off" % [light.weekday,light.clock,light.phase,present.size(),on_break.size(),off.size()]
	if light.is_night and present.is_empty():
		text+=" · factory unattended" + (" (%d station(s) may run)" % unattended.size() if not unattended.is_empty() else "")
	return {"present":present,"on_break":on_break,"off":off,"unattended_stations":unattended,"phase":light,"text":text}
