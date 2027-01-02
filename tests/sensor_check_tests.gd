extends "res://tests/safety_management_tests.gd"
## #1727 (ACC-6840 to ACC-6842): a sensor that drifts, three ways to check it, and the price of a false alarm beside that of a
## breakdown. Also saves, older saves, people who are away or gone, a second site, a second press, forecasts, Spanish, small windows.
const Sensor=preload("res://game/sim/sensor_check.gd")
const Sites=preload("res://game/sim/site_market.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	drifts()
	stops()
	ways()
	mistakes()
	forecasts()
	saves()
	await screen()
	if failures.is_empty(): print("PASS: a sensor that can be wrong (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func shop(fitted: bool=true):
	var m=Model.new()
	m.start_business(1)
	for kind in Model.MATERIALS.size(): m.buy_material(kind)
	while int(m.s.minute)<10: m.tick()
	if fitted: Sensor.fit(m,0)
	return m

## The sensor of the first machine, with the drift the test wants.
func set_drift(m, way: int, rate: int=2) -> Dictionary:
	m.s.stations[0].sensor.merge({"way":way,"rate":rate,"from":30},true)
	return m.s.stations[0]

## `minutes` more minutes of work, without the rest of the floor.
func work(station: Dictionary, minutes: int) -> void:
	station.worked=int(station.worked)+minutes
	station.wear=int(station.get("wear",0))+minutes

func everybody_free(m) -> void:
	for worker in m.s.workers: worker.merge({"job":-1,"station":-1,"task":"Available","remaining":0},true)
	for station in m.s.stations: station.busy=-1

func reload(m):
	var other=Model.new()
	other.s=Save.normalize(JSON.parse_string(JSON.stringify(m.s)))
	check(other.validate_state() and Save.check_state(other.s),"the save loads: "+other.state_problem())
	return other

func said(m, text: String) -> bool:
	return m.s.events.any(func(line): return str(line).contains(text))

func drifts() -> void:
	var m=shop()
	var station: Dictionary=set_drift(m,-1)
	var wear: int=int(station.get("wear",0))
	check(Sensor.shown(station)==Sensor.real(station) and Sensor.real(station)==400+3*wear,"a new sensor is right")
	work(station,30)
	check(Sensor.shown(station)==Sensor.real(station),"and stays right for a while")
	work(station,10)
	var early: int=Sensor.drift(station)
	work(station,10)
	check(early==-20 and Sensor.drift(station)==-40,"then it drifts a little with every minute of work: %d %d" % [early,Sensor.drift(station)])
	work(station,500)
	check(Sensor.drift(station)==-Sensor.MAX_DRIFT,"up to a limit")
	var draws: Array=range(40).map(func(n): return Sensor.fresh(m,station,n))
	check(draws==range(40).map(func(n): return Sensor.fresh(m,station,n)),"the same run has the same drift")
	for way in [-1,1]: check(draws.any(func(row): return row.way==way),"it can go both ways")
	check(draws.all(func(row): return row.from>=30 and row.from<=90 and row.rate>=2 and row.rate<=4),"within the bounds")
	# A run without a sensor is what it was.
	var plain=shop(false)
	var before: String=JSON.stringify(plain.s.stations)
	Sensor.advance(plain)
	check(JSON.stringify(plain.s.stations)==before and Sensor.refusal(plain,"listen").contains("No machine"),"nothing happens on a floor without a sensor")
	var cash: float=m.s.cash
	check(Sensor.fit(m,1).contains("already has") and m.s.cash==cash,"one sensor on a floor, paid once")

func stops() -> void:
	# Too much: a healthy machine is stopped. The line says what the sensor shows and what can be heard.
	var m=shop()
	var station: Dictionary=set_drift(m,1,4)
	station.wear=0
	work(station,80)
	station.busy=0
	check(Sensor.real(station)==640 and Sensor.shown(station)==840,"the two values")
	Sensor.advance(m)
	check(station.holds.sensor==int(m.s.minute)+15 and m.station_outage_active(station),"the sensor stops the machine")
	check(said(m,"it shows 84 degrees. What you hear there is a louder running than after a service."),"with a hint for whoever reads it: "+str(m.s.events[0]))
	check(station.sensor.open_false==1 and station.sensor["false"]==0,"and nobody knows yet that it was wrong")
	check(m.outage_text(station).contains("starts again by itself"),"the floor says why: "+m.outage_text(station))
	var until: int=int(station.holds.sensor)
	m.s.minute=until-1
	Sensor.advance(m)
	check(station.has("holds"),"it stands the whole time")
	m.s.minute=until
	Sensor.advance(m)
	check(not station.has("holds"),"and starts again")
	Sensor.advance(m)
	check(not station.has("holds") and station.sensor.open_false==1,"not stopped again at once")
	work(station,30)
	station.wear=50
	Sensor.advance(m)
	check(station.sensor.open_false==2,"but after %d more minutes of work" % Sensor.QUIET_MINUTES)
	# Too little: a worn machine is not stopped, and the floor hears it once.
	m=shop()
	station=set_drift(m,-1,2)
	station.wear=0
	work(station,100)
	station.busy=0
	Sensor.advance(m)
	check(not station.has("holds") and said(m,"runs loud and rough, but its sensor shows only 56 degrees"),"a normal reading and a wrong sound: "+str(m.s.events[0]))
	var lines: int=m.s.events.size()
	Sensor.advance(m)
	check(m.s.events.size()==lines,"said once")
	# Right: a good sensor stops at the real limit.
	m=shop()
	station=set_drift(m,1,0)
	station.wear=100
	station.busy=0
	Sensor.advance(m)
	check(station.sensor.open_right==1 and station.sensor.open_false==0,"a right alarm")
	# In a running shop the work really stands still.
	m=shop()
	station=m.s.stations[0]
	while int(station.busy)<0 and int(m.s.minute)<300: m.tick()
	station.wear=100
	m.tick()
	check(station.get("holds",{}).has("sensor"),"stopped in the middle of a batch")
	var done: int=int(station.worked)
	for minute in 14: m.tick()
	check(int(station.worked)==done and station.has("holds"),"no work while it stands")
	for minute in 3: m.tick()
	check(int(station.worked)>done and not station.has("holds"),"then the batch goes on")

func ways() -> void:
	check(Sensor.WAYS.size()==3,"three ways")
	var m=shop()
	everybody_free(m)
	var station: Dictionary=set_drift(m,-1,2)
	station.wear=0
	work(station,110)
	var knows: Array=Sensor.listeners(m,0)
	check(not knows.is_empty() and knows.all(func(at): return 0 in m.s.workers[at].skills or m.s.workers[at].get("role","")=="maintenance"),"only who knows the machine can listen")
	# Ill, gone, busy or in training: not asked.
	var away=m.copy_model()
	for at in knows: away.s.workers[at].personal_leave=[[0,600]]
	check(Sensor.check(away,"listen").contains("Nobody who knows"),"nobody who is away")
	away=m.copy_model()
	for at in knows: away.s.workers[at].departed=5
	check(Sensor.check(away,"listen").contains("Nobody who knows"),"nobody who has left")
	away=m.copy_model()
	for worker in away.s.workers: worker.job=0
	check(Sensor.check(away,"listen").contains("Nobody who knows") and Sensor.check(away,"measure").contains("Nobody is free"),"nobody who is busy")
	var cash: float=m.s.cash
	check(Sensor.check(m,"listen").contains("listened at"),"a person listens")
	var row: Dictionary=station.sensor.checks.listen
	check(row.shown==570 and row.low==700 and not Sensor.fits(row) and m.s.cash==cash,"and hears that the reading cannot be right: "+str(row))
	check(not Safety.present(m,knows[0]) and station.sensor.person==5,"five minutes of that person")
	var before: int=m.s.hash()
	check(Sensor.check(m,"listen").contains("just done") and m.s.hash()==before,"a second press costs nothing")
	m.s.workers[knows[0]].departed={"minute":int(m.s.minute),"shift":1,"cause":"resigned"}
	check(Sensor.check(m,"measure").contains("hand thermometer"),"a second reading")
	row=station.sensor.checks.measure
	check(row.low==Sensor.real(station) and row.high==row.low and not Sensor.fits(row) and m.s.cash==cash-Sensor.METER_COST,"which shows the real state: "+str(row))
	before=m.s.hash()
	Sensor.check(m,"measure")
	check(m.s.hash()==before,"paid once")
	check(Sensor.check(m,"test").contains("cools down"),"the simple test")
	before=m.s.hash()
	check(Sensor.check(m,"test").contains("still running") and m.s.hash()==before and Sensor.adjust(m).contains("still running"),"not twice")
	check(not station.sensor.checks.has("test"),"no answer before the time")
	var later=reload(m)
	for one in [m,later]:
		one.s.minute=int(one.s.minute)+15
		Sensor.advance(one)
		row=one.s.stations[0].sensor.checks.test
		check(row.low==200 and row.shown==40 and not Sensor.fits(row) and not one.s.stations[0].has("holds"),"what it shows at 20 degrees, also after a save in the middle: "+str(row))
	# A right sensor passes all three.
	m=shop()
	everybody_free(m)
	station=set_drift(m,1,0)
	for wear in [0,69,70,99,100,164,190]:
		station.wear=wear
		station.sensor.checks={}
		for worker in m.s.workers: worker.erase("incident_absences")
		for way in ["listen","measure"]: Sensor.check(m,way)
		check(["listen","measure"].all(func(way): return Sensor.fits(station.sensor.checks[way])),"a right sensor is not accused at wear %d: %s" % [wear,str(station.sensor.checks)])
	station.broken=true
	check(Sensor.WAYS.all(func(way): return Sensor.refusal(m,way)!=""),"no check of a broken machine")

func mistakes() -> void:
	# False alarm: counted once somebody finds out.
	var m=shop()
	everybody_free(m)
	var station: Dictionary=set_drift(m,1,4)
	station.wear=0
	work(station,80)
	station.busy=0
	Sensor.advance(m)
	station.busy=-1
	Sensor.check(m,"listen")
	check(station.sensor["false"]==0,"an ear alone does not settle it")
	Sensor.check(m,"measure")
	check(station.sensor["false"]==1 and station.sensor.open_false==0 and station.sensor.right==0,"the thermometer does")
	var cash: float=m.s.cash
	check(Sensor.adjust(m).contains("20 degrees too much") and m.s.cash==cash-Sensor.ADJUST_COST,"adjusted")
	check(Sensor.drift(station)==0 and station.sensor.n==1 and station.sensor.checks.is_empty() and station.sensor["false"]==1,"right again, and what it cost is kept")
	check(Sensor.adjust(m).contains("has not worked") and m.s.cash==cash-Sensor.ADJUST_COST,"not paid twice")
	work(station,10)
	check(Sensor.adjust(m).contains("Nobody needed"),"an adjustment for nothing says so")
	# Missed: the machine breaks down and the sensor said nothing.
	m=shop()
	station=set_drift(m,-1,4)
	station.wear=0
	work(station,165)
	m.fail_station(0)
	check(station.sensor.missed==1 and said(m,"broke down, and its sensor showed only 64 degrees"),"a breakdown without an alarm: "+str(m.s.events[0]))
	m=shop()
	station=set_drift(m,1,0)
	station.wear=20
	m.fail_station(0)
	check(station.sensor.missed==0,"no blame for a breakdown of a cool machine")
	check(Sensor.take_off(m).contains("no sensor any more") and not station.has("sensor"),"it can be taken off")

## A forecast must not know the drift, and a change tried on a copy must not lose it.
func forecasts() -> void:
	var results: Array=[]
	for way in [-1,1]:
		var m=shop()
		set_drift(m,way,4)
		work(m.s.stations[0],90)
		var ahead=m.copy_model()
		check(Sensor.drift(ahead.s.stations[0])==0 and Sensor.drift(m.s.stations[0])!=0,"a copy takes the sensor at its word")
		while not ahead.shift_ended(): ahead.tick()
		results.append([ahead.s.cash,ahead.s.jobs.map(func(job): return job.finished)])
		var tried=m.copy_model()
		tried.s.cash-=1
		m.adopt(tried)
		check(Sensor.drift(m.s.stations[0])!=0,"and the real floor keeps its drift")
	check(results[0]==results[1],"so the likely result does not give it away: "+str(results))

func saves() -> void:
	var m=shop(false)
	check(Sensor.holder(reload(m).s)<0,"an older save has no sensor and loads")
	check(Sensor.fit(m,0).contains("has a temperature sensor"),"fitted")
	everybody_free(m)
	Sensor.check(m,"listen")
	Sensor.check(m,"test")
	var other=reload(m)
	check(other.s.stations[0].sensor==m.s.stations[0].sensor,"a save in the middle keeps everything")
	for minute in 20: other.tick()
	check(not other.s.stations[0].get("holds",{}).has("sensor") and other.s.stations[0].sensor.checks.has("test") and other.validate_state(),"and goes on: "+other.state_problem())
	for damage in [func(st): st.sensor.way=0,func(st): st.sensor.rate=9,func(st): st.sensor.extra=1,func(st): st.sensor.erase("missed"),func(st): st.sensor.at=99999,func(st): st.erase("sensor"),
		func(st): st.erase("holds"),func(st): st.holds.sensor=99999,func(st): st.sensor.checks.guess={},func(st): st.sensor.checks.listen.low="x"]:
		var bad=m.copy_model()
		damage.call(bad.s.stations[0])
		check(not bad.validate_state(),"a damaged record is refused")
	var two=m.copy_model()
	two.s.stations[1].sensor=two.s.stations[0].sensor.duplicate(true)
	two.s.stations[1].holds={"sensor":20}
	check(not two.validate_state(),"two sensors are refused")
	m=shop()
	set_cash(m,200000)
	var opened: String=Sites.open_site(m,"canal")
	Sites.switch(m,"canal")
	check(Sites.current(m.s)=="canal" and Sensor.holder(m.s)<0,"the second site starts without it: "+opened)
	check(m.validate_state(),"and can be saved: "+m.state_problem())
	Sites.switch(m,Sites.HOME)
	check(Sensor.holder(m.s)==0,"and the first still has it")

func screen() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(1440,900)
	await process_frame
	var m=shop(false)
	everybody_free(m)
	game.model=m
	game.ghost=m.copy_model()
	game.selected_station=0
	game.refresh()
	game.operations_desk.open_desk()
	check(press("Temperature sensor"),"the desk leads here")
	for frame in 3: await process_frame
	check(root.gui_get_focus_owner() is Button,"the keyboard starts on a button")
	check(press("Put a sensor on") and Sensor.holder(m.s)==0,"fitted from the page")
	var station: Dictionary=set_drift(m,-1,2)
	station.wear=0
	work(station,110)
	game.operations_desk.sensor.open()
	check(page().contains("its sensor shows 57 degrees while it works") and page().contains("What you hear there: a loud and rough running."),"reading and sound side by side: "+page())
	check(not page().contains("73"),"the real number is not given away")
	check(press("Let somebody who knows it listen") and page().contains("has 70 to 89 degrees, and the sensor showed 57. That does not fit."),"what a person hears: "+page())
	check(press("Measure with a hand thermometer ($20") and page().contains("it has 73 degrees, and the sensor showed 57. That does not fit."),"a second reading: "+page())
	check(press("Stop it and let it cool down") and page().contains("starts again by itself") and page().contains("The simple test is still running."),"the test: "+page())
	check(page().contains("A false alarm:") and page().contains("A breakdown that nobody saw coming: 26 minutes of repair and a spare part ($150)."),"the two mistakes: "+page())
	check(page().contains("False alarms: 0") and page().contains("$20 · 10 minutes of people · 15 minutes of the machine"),"the sums are those of the floor: "+page())
	game.operations_desk.open_desk()
	check(page().contains("stopped by its temperature sensor"),"the desk names the cause: "+page())
	m.s.minute=int(m.s.minute)+15
	Sensor.advance(m)
	station.sensor["false"]=1
	station.sensor.open_false=1
	game.operations_desk.sensor.open()
	check(page().contains("False alarms: 1 · minutes stood still for nothing: 15") and page().contains("Alarms nobody has checked yet: 1."),"counted: "+page())
	L.select_locale("es")
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=size
		game.refresh()
		game.operations_desk.sensor.open()
		for frame in 4: await process_frame
		for button in links():
			check(button.size.x<=game.report_scroll.size.x+1.0 and button.focus_mode==Control.FOCUS_ALL,"%s fits %s" % [button.text,size])
	for word in ["sensor shows","degrees","Stopped","WAYS","minute ","fit.","False ","Somebody","hear","COSTS"]: check(not page().contains(word),"%s in Spanish: %s" % [word,page()])
	for button in links(): check(not ["Let ","Measure","Stop ","Adjust","Service","Take "].any(func(word): return button.text.begins_with(word)),"in Spanish: "+button.text)
	for text in ["Cutting has a temperature sensor now.","Cutting stands for 15 minutes and cools down to test its sensor.","Jules listened at Cutting for 5 minutes.","Jules measured at Cutting with a hand thermometer for 5 minutes.",
		"The sensor of Cutting was right. Nobody needed to adjust it.","The sensor of Cutting is adjusted. It showed 20 degrees too much.","The sensor of Cutting is adjusted. It showed 20 degrees too little.","Cutting has no sensor any more.",
		"Cutting has cooled down to 20 degrees. Its sensor shows -5.","The sensor stopped Cutting for 15 minutes: it shows 84 degrees. What you hear there is an even, quiet running.","Cutting runs loud and rough, but its sensor shows only 56 degrees.",
		"Cutting broke down, and its sensor showed only 64 degrees.","A sensor belongs to a running business.","One machine on this floor already has a sensor.","Not enough cash for the sensor.","No machine on this floor has a sensor.","Check the sensor during an open shift.",
		"The machine is broken or being serviced. Check the sensor when it can run again.","The simple test is still running.","You have just done that.","Nobody who knows this machine is free now.","Nobody is free now.","Not enough cash for the hand thermometer.",
		"The machine is stopped already. Test the sensor when it runs again.","The machine has not worked since the sensor was fitted or adjusted.","Not enough cash to adjust the sensor."]:
		var spanish: String=L.dynamic(text)
		check(spanish!=text and not ["running","degrees","sensor shows"].any(func(word): return spanish.contains(word)),"in Spanish: "+spanish)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game.queue_free()
	for frame in 3: await process_frame
