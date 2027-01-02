extends "res://tests/safety_management_tests.gd"
## #1734 (ACC-6753 to ACC-6755): the paper way fades without use, is practised when the floor is quiet, and is needed when the
## system stops on a busy day. Also saves, older saves, people who are away or gone, a second site, a second press, Spanish, small windows.
const Manual=preload("res://game/sim/manual_work.gd")
const Crisis=preload("res://game/sim/public_crisis.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Sites=preload("res://game/sim/site_market.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")
const Save=preload("res://game/sim/save_validation.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	fades()
	practice()
	busy_day()
	no_stop_then()
	forecasts()
	after_a_stop()
	saves()
	await screen()
	if failures.is_empty(): print("PASS: work without the system (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func shop(minute: int=60):
	var m=Model.new()
	m.start_business(1)
	for kind in Model.MATERIALS.size(): m.buy_material(kind)
	to(m,minute)
	return m

func to(m, minute: int) -> void:
	while int(m.s.minute)<minute: m.tick()

## Everybody has nothing to do; `busy` of them hold a job number instead.
func occupy(m, busy: int) -> void:
	for at in m.s.workers.size():
		m.s.workers[at].job=0 if at<busy else -1
		m.s.workers[at].task="Available"

func reload(m):
	var other=Model.new()
	other.s=Save.normalize(JSON.parse_string(JSON.stringify(m.s)))
	check(other.validate_state() and Save.check_state(other.s),"the save loads: "+other.state_problem())
	return other

func fades() -> void:
	var m=shop()
	var worker: Dictionary=m.s.workers[0]
	check(Manual.level(m,worker)=="never" and Manual.slip_minutes(m,0)==Crisis.SLIP_MINUTES,"without practice paper is as slow as it always was")
	worker.manual_shift=1
	var seen: Array=[]
	for shift in range(1,13):
		m.s.business.shift=shift
		seen.append(Manual.level(m,worker))
	check(seen==["sure","sure","sure","sure","sure","slow","slow","slow","slow","slow","forgotten","forgotten"],"what nobody uses fades: "+str(seen))
	m.s.business.shift=5
	check(not Manual.fading(m),"no alert while somebody is sure")
	m.s.business.shift=6
	check(Manual.fading(m) and Crisis.alerts(m).any(func(row): return row.issue=="The paper way is being forgotten"),"then the inbox says so")
	worker.departed=0
	check(not Manual.fading(m),"but not about somebody who has left")
	# What it is worth: starts in odd minutes, and the time for the slips.
	var lame=shop()
	Maintenance.disrupt(lame,"systems",60,60,"manual_fallback")
	var able=lame.copy_model()
	able.s.workers[3].manual_shift=1
	for m2 in [lame,able]: to(m2,63)
	check(int(lame.s.minute)%2==1 and lame.release_paused() and not able.release_paused(),"with a sure person at work an order can start every minute")
	able.s.workers[3].personal_leave=[[0,600]]
	check(able.release_paused(),"not while that person is away")
	able.s.workers[3].personal_leave=[]
	for m2 in [lame,able]:
		to(m2,123)
		Crisis.enter_slips(m2,1,3)
	var slow: Dictionary=lame.s.continuity.events[0]
	var quick: Dictionary=able.s.continuity.events[0]
	check(int(slow.entry.until)-int(slow.entry.from)==4*slow.slips.size() and int(quick.entry.until)-int(quick.entry.from)==2*quick.slips.size(),"a sure person enters the slips in half the time")
	check(reload(able).s.continuity.events[0]==quick,"that survives a save")
	able.s.continuity.events[0].entry.each=1
	check(not able.validate_state(),"and an impossible pace is refused")

func practice() -> void:
	var m=shop()
	occupy(m,0)
	m.s.minute=int(m.shift_start())
	check(Manual.refusal(m).contains("just opened"),"an opening shift is not a quiet one")
	m.s.minute=60
	occupy(m,3)
	var before: int=m.s.hash()
	check(Manual.practise(m).contains("busy") and m.s.hash()==before,"no practice on a busy floor, and nothing changes")
	occupy(m,1)
	m.s.workers[1].personal_leave=[[0,600]]
	check(Manual.quiet(m) and Manual.learners(m)==[2,3],"two of the three at work are free; who is away or has a job does not count")
	m.s.workers[2].training=5
	check(Manual.learners(m)==[3] and not Manual.quiet(m),"nor does who is being trained")
	m.s.workers[2].training=0
	check(Manual.practise(m).begins_with("2 people practise"),"the offer on a quiet day")
	check(Manual.level(m,m.s.workers[2])=="sure" and Manual.level(m,m.s.workers[1])=="never" and Manual.level(m,m.s.workers[0])=="never","only who took part is sure")
	check(not Safety.present(m,2) and not Safety.present(m,3) and m.s.workers[2].incident_absences==[[60,70]],"it costs ten real minutes")
	before=m.s.hash()
	Manual.practise(m)
	check(m.s.hash()==before,"a second press costs nothing and counts nothing")
	m.s.workers[3].departed=61
	check(Manual.at_work(m)==[0],"somebody who leaves in the middle breaks nothing")
	m.s.minute=m.shift_limit()-5
	check(Manual.refusal(m).contains("too short"),"nor does it start with five minutes left")
	var down=shop()
	occupy(down,0)
	Maintenance.disrupt(down,"systems",60,60,"manual_fallback")
	check(Manual.refusal(down).contains("no practice"),"a real outage is no practice")

## The first minute at which the armed stop comes, or -1, with `busy` people at work on something.
func stop_at(m, busy: int) -> int:
	for minute in range(6,m.shift_limit()):
		m.s.minute=minute
		occupy(m,busy)
		Manual.advance(m)
		if m.s.has("continuity"): return minute
	return -1

## The same floor once more, with the stop that copy_model() leaves out.
func twin_of(m):
	var twin=m.copy_model()
	if m.s.has("manual_work"): twin.s.manual_work=m.s.manual_work.duplicate(true)
	return twin

## Two people practise and two work: that is no busy day, and neither is a night with the leads alone.
func no_stop_then() -> void:
	var m=shop()
	Manual.arm(m,true)
	for begin in range(60,210,5):
		var day=twin_of(m)
		day.s.minute=begin
		occupy(day,2)
		check(Manual.practise(day).begins_with("2 people practise"),"two practise from minute %d" % begin)
		for minute in range(begin,begin+Manual.PRACTICE_MINUTES):
			day.s.minute=minute
			check(Manual.quiet(day) and Manual.practising(day)==[2,3] and not Manual.refusal(day).contains("busy"),"who practises counts as free: minute %d" % minute)
			Manual.advance(day)
		check(not day.s.has("continuity") and Manual.armed(day),"no stop while they practise, from minute %d" % begin)
		day.s.minute=begin+Manual.PRACTICE_MINUTES
		check(Manual.practising(day).is_empty() and Manual.at_work(day).size()==4,"then they are back")
	var fresh=Model.new()
	fresh.start_business(1)
	fresh.s.minute=Model.ShiftPreparation.OPENING_MINUTES+1
	Manual.arm(fresh,true)
	check(Manual.practise(fresh).begins_with("4 people practise"),"four practise")
	check(Manual.practising(reload(fresh)).size()==4,"a save in the middle of it goes on")
	var late=twin_of(m)
	occupy(late,2)
	Manual.practise(late)
	check(stop_at(late,4)>=late.s.manual_work.get("until",0) and late.s.has("continuity"),"a practice does not call the stop off")
	for broken in [-1,"x",999]:
		var bad=twin_of(m)
		bad.s.manual_work.until=broken
		check(not bad.validate_state(),"refused: until %s" % str(broken))
	var night=twin_of(m)
	night.s.business.night={"from":60,"until":900,"crew":[0,1]}
	for index in [2,3]: night.s.workers[index].night_off=true
	check(stop_at(night,2)==-1,"no stop at night")

## What a player can look up must not give the hidden minute away, and a change tried on a copy must not lose it.
func forecasts() -> void:
	var m=shop(6)
	var plain=m.copy_model()
	Manual.arm(m,true)
	check(not Manual.armed(m.copy_model()) and Manual.armed(m),"a forecast runs without the stop that was asked for")
	var seen: Array=[m,plain].map(func(one):
		var ahead=one.copy_model()
		while not ahead.shift_ended(): ahead.tick()
		return [ahead.s.cash,ahead.s.jobs.map(func(job): return job.finished)])
	check(seen[0]==seen[1],"the likely result is the same with and without it: %s" % str(seen))
	var stock=Model.new()
	stock.start_business(1)
	var blueprint: Dictionary=LayoutTools.from_model(stock,"Whole floor")
	stock.s.stations.clear()
	stock.s.cash=500000
	stock.s.hand_send=0
	Manual.arm(stock,true)
	var said: String=LayoutTools.apply_to(stock,blueprint)
	check(not stock.s.stations.is_empty() and Manual.armed(stock) and stock.s.get("hand_send",-1)==0,"a blueprint does not call the stop off: "+said)

## The price on the page is what a stop costs, and after one the page names what has to be closed first.
func after_a_stop() -> void:
	var m=shop(6)
	Manual.arm(m,true)
	while not m.s.has("continuity"): m.tick()
	var event: Dictionary=m.s.continuity.events[0]
	while event.state in ["scheduled","active"]: m.tick()
	check(event.state=="ended" and int(event.cost)==Manual.price(m),"the price of the whole hour: %s %d" % [str(event.cost),Manual.price(m)])
	check(Manual.unclosed(m).id==event.id and Manual.arm(m,true).contains("after the open outage is closed"),"no promise that cannot be kept")
	event.state="recovered"
	check(Manual.unclosed(m).is_empty() and Manual.promise(m).contains("Nobody hears when"),"closed, it can come again")

func busy_day() -> void:
	var m=Model.new()
	m.start_business(1)
	check(stop_at(m.copy_model(),4)==-1,"nobody asked, so nothing stops")
	check(Manual.arm(m,true).contains("busy day") and Manual.arm(m,true).contains("already"),"asked for once")
	check(stop_at(twin_of(m),1)==-1,"on a quiet day the system goes on working")
	m.s.workers[2].manual_shift=1
	var twin=twin_of(m)
	var at: int=stop_at(m,4)
	check(at>=6 and at<m.shift_limit()-Manual.STOP_MINUTES and stop_at(twin,4)==at,"on a busy one it stops, with the whole hour left, and the same floor meets the same: minute %d" % at)
	var event: Dictionary=m.s.continuity.events[0]
	check(event.kind=="systems" and event.response=="manual_fallback" and int(event.end)-int(event.start)==60,"the crew goes on by hand")
	check(m.s.manual_work=={"armed":false,"last":{"id":int(event.id),"shift":1,"minute":at,"sure":1,"crew":4}},"the page knows who was sure: "+str(m.s.manual_work))
	check(str(m.s.event_history).contains("1 of 4"),"and the log says it")
	m.s.minute=at+1
	Manual.advance(m)
	check(m.s.continuity.events.size()==1,"once")
	Manual.arm(m,true)
	for minute in range(at+2,at+50):
		m.s.minute=minute
		occupy(m,4)
		Manual.advance(m)
	check(m.s.continuity.events.size()==1 and Manual.armed(m),"no second stop on top of an open one")
	check(Manual.arm(m,false).contains("not be stopped") and not Manual.armed(m),"it can be called off")
	# The same through the real minutes of a shift.
	var real=shop(6)
	Manual.arm(real,true)
	while int(real.s.minute)<real.shift_limit() and not real.s.has("continuity"): real.tick()
	check(real.s.has("continuity") and not Manual.armed(real),"a real shift gets busy enough")
	var last: int=int(real.s.minute)+55
	while int(real.s.minute)<last and not real.s.continuity.events[0].has("slips"): real.tick()
	check(real.s.continuity.events[0].state=="active" and real.s.continuity.events[0].has("slips"),"orders go on, on paper: "+str([real.s.minute,real.s.continuity.events[0].state,real.s.jobs.map(func(job): return job.status)]))
	var half=reload(real)
	for each in [half,real]: to(each,int(each.s.minute)+15)
	check(JSON.stringify(Save.normalize(JSON.parse_string(JSON.stringify(half.s))))==JSON.stringify(Save.normalize(JSON.parse_string(JSON.stringify(real.s)))),"a save in the middle goes on the same")

func saves() -> void:
	var m=shop()
	check(not m.s.has("manual_work") and m.validate_state(),"an older save has no such part and loads")
	reload(m).tick()
	m.s.workers[0].manual_shift=1
	Manual.arm(m,true)
	check(m.validate_state(),"sound before the damage")
	for damage in [func(s): s.manual_work.armed=1,func(s): s.manual_work.last={"id":1},func(s): s.manual_work.extra=1,func(s): s.workers[0].manual_shift=2,func(s): s.workers[0].manual_shift="1",
		func(s): s.manual_work.last={"id":1,"shift":1,"minute":1,"sure":5,"crew":4}]:
		var bad=twin_of(m)
		damage.call(bad.s)
		check(not bad.validate_state(),"a damaged record is refused")
	check("manual_work" in Sites.FLOOR_KEYS,"a second site has its own")
	# Another floor: the stop that was asked for stays with the first.
	m=Model.new()
	m.start_business(1)
	m.s.cash=200000
	Manual.arm(m,true)
	var said: String=Sites.open_site(m,"canal")
	Sites.switch(m,"canal")
	check(Sites.current(m.s)=="canal" and not m.s.has("manual_work"),"the second site starts without it: "+said)
	Sites.switch(m,Sites.HOME)
	check(Manual.armed(m),"and the first still has it")

func screen() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=shop()
	occupy(m,1)
	m.s.workers[1].manual_shift=1
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	game.operations_desk.show_continuity()
	check(press("Work without the system"),"the continuity page leads here")
	for frame in 3: await process_frame
	check(page().contains("sure, for 4 more shifts") and page().contains("never practised") and page().contains("nothing to do: 3 of 4. It is quiet."),"who can do it, and how busy it is: "+page())
	check(root.gui_get_focus_owner() is Button,"the keyboard starts on a button")
	check(press("Practise now with the 2 people who are free (10 minutes)"),"the offer")
	check(m.s.workers[2].manual_shift==1 and not m.s.workers[0].has("manual_shift") and page().contains("Everybody who is free has practised"),"they practise: "+page())
	check(not links().any(func(button): return button.text.begins_with("Practise now")),"and are not offered it twice")
	check(page().contains("Price of a stop: $354, and work afterwards") and page().contains("2 to 4 minutes") and links().any(func(button): return button.text.ends_with("without a warning ($354)")),"what it costs, before the press: "+page())
	check(press("Stop the system for 1h on a busy day") and Manual.armed(m) and page().contains("Nobody hears when"),"the stop is asked for")
	check(press("Do not stop the system") and not Manual.armed(m),"and called off")
	m.s.business.shift=5
	game.operations_desk.crisis.show_manual()
	check(page().contains("sure, last shift of it"),"the last shift has its own words: "+page())
	m.s.business.shift=6
	game.refresh()
	var row: Array=game.alert_inbox.inbox.filter(func(entry): return entry.issue=="The paper way is being forgotten")
	check(row.size()==1,"the inbox offers it again when it fades")
	if row.size()==1:
		game.alert_inbox.jump(row[0])
		check(page().contains("slow, practised 5 shifts ago"),"and leads to the page: "+page())
	m.s.business.shift=11
	m.s.manual_work.last={"id":1,"shift":2,"minute":40,"sure":1,"crew":4}
	Maintenance.disrupt(m,"systems",int(m.s.minute),60,"manual_fallback")
	game.operations_desk.crisis.show_manual()
	check(page().contains("forgotten, practised 10 shifts ago") and page().contains("LAST STOP · shift 2, 08:40 · at work and sure of the paper way: 1 of 4") and page().contains("Paper slips: 0 · cost $0"),"what the last stop showed: "+page())
	m.s.continuity.events.back().state="ended"
	Manual.arm(m,true)
	game.operations_desk.crisis.show_manual()
	check(page().contains("Outage 1 is still open") and page().contains("after the open outage is closed") and not page().contains("Nobody hears when"),"the page names what has to be closed first: "+page())
	check(press("Go to outage 1") and page().contains("RECORDS SYSTEM OUTAGE"),"and leads to it")
	L.select_locale("es")
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=size
		game.refresh()
		game.operations_desk.crisis.show_manual()
		for frame in 4: await process_frame
		for button in links():
			check(button.size.x<=game.report_scroll.size.x+1.0 and button.focus_mode==Control.FOCUS_ALL,"%s fits %s" % [button.text,size])
			check(L.raw(button.text) in ["",button.text],"in Spanish: "+button.text)
	for word in ["practised","shift ","At work","Nobody","sure","LAST","Price","Outage"]: check(not page().contains(word),"%s in Spanish: %s" % [word,page()])
	for text in ["2 people practise the paper way for 10 minutes.","Jules practises the paper way for 10 minutes.","The records system stopped without a warning. At work and sure of the paper way: 1 of 4.","The paper way is being forgotten",
		"Practice belongs to a running business.","This shift is too short for a practice now.","The shift has just opened. See first how much work there is.","The records system is down. This is no practice.",
		"It is busy now. Practise when at least half of the people have nothing to do.","Everybody who is free has practised in this shift.","That is already so.","The system will not be stopped.","The system will stop once, on a busy day. Nobody hears when.","The system will stop once, on a busy day after the open outage is closed with the recovery check."]:
		check(L.dynamic(text)!=text,"in Spanish: "+text)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game.queue_free()
	for frame in 3: await process_frame
