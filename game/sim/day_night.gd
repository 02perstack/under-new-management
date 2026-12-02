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

static func valid_minute(value) -> bool:
	return (value is int or value is float) and value>=0 and value<1440 and floor(value)==value

static func valid_daylight(value) -> bool:
	if not value is Dictionary: return false
	for key in value:
		if key not in ["sunrise","sunset"] or not valid_minute(value[key]): return false
	return int(value.get("sunset",SUNSET))>int(value.get("sunrise",SUNRISE))+2*TWILIGHT
