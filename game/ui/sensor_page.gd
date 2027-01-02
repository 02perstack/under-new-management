extends "res://game/ui/desk_page.gd"
## #1727: the temperature sensor of one machine, three ways to check it, and what a mistake costs in both directions.

const Sensor=preload("res://game/sim/sensor_check.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const NAMES={"listen":"Somebody who knows the machine listens","measure":"A second reading with a hand thermometer","test":"The simple test: let it cool down to 20 degrees"}

func desk_title() -> String:
	return "SAFETY AND QUALITY DESK"

func open() -> void:
	var desk=main.operations_desk
	begin("TEMPERATURE SENSOR","sensor")
	var lines: Array=[L.t("TEMPERATURE SENSOR · a reading can be wrong"),
		L.f("The sensor shows how warm a machine is while it works, and stops it for %d minutes at %d degrees. After a service a machine has %d degrees, and after %d minutes of work it has %d. It is then due for a service.",[Sensor.STOP_MINUTES,Sensor.degrees(Sensor.ALARM),Sensor.degrees(Sensor.FRESH),model().SERVICE_INTERVAL,Sensor.degrees(Sensor.FRESH+Sensor.PER_MINUTE*model().SERVICE_INTERVAL)]),
		L.t("A sensor does not stay right for ever. Some time after it is fitted or adjusted it begins to show a little more or a little less every minute the machine works. Nobody tells you."),""]
	var at: int=Sensor.holder(model().s)
	if at<0:
		var chosen: int=desk.machine()
		lines.append(L.t("No machine on this floor has a sensor."))
		desk.machine_link(chosen,open)
		if chosen>=0: link(L.f("Put a sensor on %s (%s)",[desk.station_name(chosen),L.money(Sensor.COST)]),func(): act(Sensor.fit(model(),chosen),open))
	else: fitted(lines,at,desk.station_name(at))
	link(L.t("Safety and quality desk"),desk.open_desk).set_meta("way_back",true)
	finish(lines)

func fitted(lines: Array, at: int, name: String) -> void:
	var station: Dictionary=model().s.stations[at]
	var sensor: Dictionary=station.sensor
	lines.append(L.f("%s · its sensor shows %d degrees while it works",[name,Sensor.degrees(Sensor.shown(station))]))
	lines.append(L.f("What you hear there: %s.",[L.t(Sensor.sound(station))]))
	if station.get("holds",{}).has(Sensor.KEY): lines.append(L.f("Stopped until minute %d. It starts again by itself.",[int(station.holds.sensor)]))
	lines.append("")
	lines.append(L.t("THREE WAYS TO CHECK"))
	for way in Sensor.WAYS:
		lines.append("  • "+L.t(NAMES[way])+": "+result(sensor.checks.get(way,{}),way))
		var no: String=Sensor.refusal(model(),way)
		if not no.is_empty(): lines.append("    "+L.t(no))
	lines.append("")
	lines.append(L.t("WHAT A MISTAKE COSTS"))
	lines.append("  "+L.f("A false alarm: the machine and whoever works at it stand still for %d minutes, and nothing was wrong.",[Sensor.STOP_MINUTES]))
	lines.append("  "+L.f("A breakdown that nobody saw coming: %d minutes of repair and a spare part (%s).",[Rooms.repair_minutes(model(),model().REPAIR_TIME,model().TYPES[int(station.kind)]),L.money(model().SPARE_COST)]))
	lines.append("")
	lines.append(L.t("SO FAR"))
	lines.append("  "+L.f("False alarms: %d · minutes stood still for nothing: %d",[int(sensor["false"]),int(sensor["false"])*Sensor.STOP_MINUTES]))
	lines.append("  "+L.f("Right alarms: %d · breakdowns without an alarm: %d",[int(sensor.right),int(sensor.missed)]))
	var open_alarms: int=int(sensor.open_false)+int(sensor.open_right)
	if open_alarms>0: lines.append("  "+L.f("Alarms nobody has checked yet: %d. A hand thermometer, the simple test or an adjustment shows whether they were right.",[open_alarms]))
	lines.append("  "+L.f("Checks and adjustments: %s · %d minutes of people · %d minutes of the machine",[L.money(int(sensor.spent)),int(sensor.person),int(sensor.tested)]))
	for way in Sensor.WAYS:
		if not Sensor.refusal(model(),way).is_empty(): continue
		var text: String={"listen":L.f("Let somebody who knows it listen (%d minutes of one person)",[Sensor.PERSON_MINUTES]),
			"measure":L.f("Measure with a hand thermometer (%s, %d minutes of one person)",[L.money(Sensor.METER_COST),Sensor.PERSON_MINUTES]),
			"test":L.f("Stop it and let it cool down (%d minutes of the machine)",[Sensor.STOP_MINUTES])}[way]
		link(text,func(): act(Sensor.check(model(),way),open))
	link(L.f("Adjust the sensor (%s)",[L.money(Sensor.ADJUST_COST)]),func(): act(Sensor.adjust(model()),open))
	link(L.f("Service %s now",[name]),func(): act(model().service_station(at),open))
	link(L.t("Take the sensor off"),func(): act(Sensor.take_off(model()),open))

func result(row: Dictionary, way: String) -> String:
	if row.is_empty(): return L.t("not done since the last adjustment")
	var found: String
	match way:
		"listen": found=L.f("a machine that sounds like this has %d to %d degrees, and the sensor showed %d",[Sensor.degrees(int(row.low)),Sensor.degrees(int(row.high)),Sensor.degrees(int(row.shown))])
		"measure": found=L.f("it has %d degrees, and the sensor showed %d",[Sensor.degrees(int(row.low)),Sensor.degrees(int(row.shown))])
		_: found=L.f("the cold machine has %d degrees, and the sensor showed %d",[Sensor.degrees(int(row.low)),Sensor.degrees(int(row.shown))])
	return L.f("shift %d, minute %d",[int(row.shift),int(row.minute)])+" · "+found+". "+L.t("That fits." if Sensor.fits(row) else "That does not fit.")
