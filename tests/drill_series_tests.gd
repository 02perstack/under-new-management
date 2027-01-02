extends "res://tests/safety_management_tests.gd"
## #1733 (ACC-6709 to ACC-6711): the same drill again until it holds: another hour, other people and one changed detail, every
## drill beside the one before, and the weak point to practise next. Also few people at work, people who leave, saving halfway,
## the next shift, older rows, many drills, a second press, Spanish and a phone.
const Minute=preload("res://game/sim/first_minute.gd")
const Count=preload("res://game/sim/headcount.gd")
const Back=preload("res://game/sim/safe_return.gd")
const Series=preload("res://game/sim/drill_series.gd")
const Replay=preload("res://game/ui/emergency_replay.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	both(Series.texts(),"repeat")
	what_changes()
	what_it_does()
	can_hold()
	comparing()
	weak_points()
	saves()
	await screen()
	if failures.is_empty(): print("PASS: the same drill until it holds (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func both(value, where: String) -> void:
	if value is Dictionary and value.has("en"):
		for language in ["en","es"]: check(value.get(language) is String and not value[language].strip_edges().is_empty(),"%s is written in %s" % [where,language])
		check(value.en.count("%d")==value.es.count("%d"),where+" has the same gaps in both languages")
	elif value is Dictionary: for key in value: both(value[key],where+"/"+str(key))

func business():
	var m=Model.new()
	m.start_business(1)
	while m.s.workers.size()<4:
		m.s.workers.append(m.s.workers[0].duplicate(true))
		m.s.workers.back().name="Worker %d" % m.s.workers.size()
	return m

## A floor with a second door at the other end of the row; the starting floor has one door for everything.
func two_doors(m):
	var first: Vector2i=m.receiving_cell()
	if not m.s.has("site"): m.s.site={"width":m.site_width(),"height":m.site_height(),"receiving":[first.x,first.y]}
	var at:=Vector2i(m.site_width()-1,first.y)
	while m.blocked(at) or not m.floor_has(at): at.y=(at.y+1)%m.site_height()
	m.s.site.dispatch=[at.x,at.y]
	return m

func repeat(m, said: Array=[]) -> Dictionary:
	Minute.start(m,Series.next_turn(m))
	for id in said: Minute.say(m,id)
	Minute.finish(m)
	return m.s[Minute.KEY].minute

func what_changes() -> void:
	var one_door=business()
	for round in 8: check(one_door.receiving_cell()==one_door.dispatch_cell() and repeat(one_door).turn.detail!="door","where there is one door, no second one is locked")
	check(not Series.untried(one_door),"and nothing is left untried there")
	var m=two_doors(business())
	for turn in 30: m.tick()
	var untouched: String=JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers,m.s.stations])
	Minute.start(m)
	Minute.finish(m)
	var plain: Dictionary=m.s[Minute.KEY].minute
	check(not plain.has("turn") and m.s[Minute.KEY].rows[0].hour=="now","the first drill is the plain one")
	var hours: Array=["now"]
	var details: Array=["none"]
	var away: Array=[]
	for round in 6:
		var run: Dictionary=repeat(m)
		check(run.turn.hour!=hours.back() and run.turn.detail!=details.back(),"another hour and another detail than the last time")
		check(run.people.size()==m.s.workers.size() and run.turn.away!="" and run.people.all(func(one): return one.name!=run.turn.away),"one person is away: %s" % str(run.turn))
		hours.append(run.turn.hour)
		details.append(run.turn.detail)
		away.append(run.turn.away)
	check(Minute.HOURS.all(func(id): return id in hours) and Minute.DETAILS.all(func(id): return id in details) and not Series.untried(m),"after seven drills every hour and every detail had its turn")
	check(away.any(func(name): return name!=away[0]),"and not always the same person is away")
	check(JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers,m.s.stations])==untouched,"the crew and the floor stay as they are")
	var moved=business()
	moved.s.workers[0].cell=[1,1]
	Minute.start(moved,{"hour":"now","detail":"none"})
	check(moved.s[Minute.KEY].minute.people.filter(func(one): return one.name==moved.s.workers[0].name).all(func(one): return one.cell!=[1,1]),"people stand in other places")
	Minute.start(moved,{"hour":"break","detail":"none"})
	var crew: Array=moved.s[Minute.KEY].minute.people.filter(func(one): return one.kind!="contractor")
	check(crew.all(func(one): return one.kind=="crew_break") and crew.all(func(one): return crew.filter(func(other): return other.cell==one.cell).size()==1) and crew.all(func(one): return Minute.reach(Minute.at_cell(one),Minute.at_cell(crew[0]))<=4),"in the break everybody sits together, each on a place of their own")
	var small=business()
	for index in small.s.workers.size(): if index>1: small.s.workers[index].personal_leave=[[0,600]]
	check(repeat(small).turn.away=="" and small.s[Minute.KEY].minute.people.size()==3,"with two at work nobody else is sent away")
	small.s.workers[1].departed=0
	check(repeat(small).people.size()==2 and Model.valid_systems(small.s),"one person and the contractor still make a drill")
	small.s.workers[0].departed=0
	check(Minute.start(small,{"hour":"now","detail":"none"}).contains("Nobody from the crew"),"nobody makes none")

## People at 3, 8 and 13 tiles and the contractor beside the door, for one turn.
func drill(said: Array, turn: Dictionary={}) -> Dictionary:
	var people: Array=[3,8,13,3].map(func(x): return {"name":"P%d" % x,"kind":"crew_free","cell":[x,0],"far":x,"path":range(x-1,-1,-1).map(func(at): return [at,0])})
	people[3].kind="contractor"
	var run: Dictionary={"at":7,"you":[0,0],"smoke":[30,30],"machine":"Cutting","people":people,"said":said,"closed":false}
	if not turn.is_empty(): run.turn={"hour":turn.get("hour","now"),"detail":turn.get("detail","none"),"away":""}
	return run

func what_it_does() -> void:
	check(Minute.play(drill(["leave"],{"hour":"night"}))[0].start==Minute.play(drill(["leave"]))[0].start+Minute.TIRED,"tired people set off later after a word")
	check(Minute.play(drill([],{"hour":"night"}))[2].start==Minute.play(drill([]))[2].start+Minute.TIRED_OWN,"and later still without one")
	var loud: Array=Minute.play(drill(["leave"],{"detail":"loud"}))
	check(Minute.play(drill(["leave"]))[1].events.any(func(event): return event[1]=="told") or Minute.play(drill(["leave"]))[1].events.any(func(event): return event[1]=="frozen"),"in a quiet hall the word reaches the second person")
	check(not loud[1].events.any(func(event): return event[1] in ["told","garbled","frozen"]),"beside a loud machine it does not")
	check(Minute.used(drill(["what"],{"detail":"phone"})).seconds==Minute.used(drill(["what"])).seconds+Minute.LOOK_FOR_PHONE and Minute.used(drill(["what","where"],{"detail":"phone"})).seconds==Minute.used(drill(["what","where"])).seconds+Minute.LOOK_FOR_PHONE,"the telephone is looked for once")
	var m=two_doors(business())
	var door: Vector2i=m.dispatch_cell()
	for worker in m.s.workers: worker.cell=[door.x,door.y]
	Minute.start(m,{"hour":"now","detail":"none"})
	var open: Array=m.s[Minute.KEY].minute.people.map(func(one): return int(one.far))
	Minute.start(m,{"hour":"now","detail":"door"})
	var locked: Array=m.s[Minute.KEY].minute.people.map(func(one): return int(one.far))
	check(open[0]==0 and locked[0]>0,"with the second door locked everybody walks to the first: %s %s" % [open,locked])

## On an ordinary floor the standard can be met at every hour and with every detail, so nobody is asked for the impossible.
func can_hold() -> void:
	for hour in Minute.HOURS:
		for detail in Minute.DETAILS:
			var m=two_doors(business()) if detail=="door" else business()
			for turn in 30: m.tick()
			var best: int=99
			for said in [["leave","contractor","still"],["leave","still","contractor","back"],["leave","back","contractor","fear"],["leave","back","still","contractor"],["still","leave","contractor","back"]]:
				Minute.start(m,{"hour":hour,"detail":detail})
				for id in said: Minute.say(m,id)
				Minute.finish(m)
				best=mini(best,int(m.s[Minute.KEY].rows.back().missed))
			check(best==0,"everybody can be out: %s, %s (%d still inside)" % [hour,detail,best])

func row(part: String, missed: int, next: String="good", hour: String="now", detail: String="none") -> Dictionary:
	return {"part":part,"at":0,"people":4,"missed":missed,"words":10,"seconds":30,"next":next,"hour":hour,"detail":detail}

func with_rows(list: Array):
	var m=business()
	Minute.data(m).rows=list
	return m

func comparing() -> void:
	check(not Series.holds([]) and not Series.holds([row("minute",0)]),"once is not enough")
	check(Series.holds([row("minute",0),row("minute",0,"facts","night")]) and Series.in_a_row([row("minute",0),row("minute",1,"back"),row("minute",0)])==1,"two in a row")
	check(not Series.holds([row("minute",0),row("minute",0)]) and Series.holds([row("minute",0),row("minute",0,"good","now","door")]),"and not alike")
	check(Series.holds([row("count",0),row("count",0,"list").merged({"case":1})]) and not Series.holds([row("count",0),row("count",0)]) and not Series.holds([row("restart",0),row("restart",0,"off")]) and not Series.holds([row("restart",0),row("restart",0,"yes")]),"leaving everything off or starting without a yes is no success")
	var old: Dictionary={"part":"minute","at":0,"people":4,"missed":0,"words":10,"seconds":30}
	check(Series.good(old) and Minute.valid_state(with_rows([old]).s),"a row from before counts as the plain drill")
	var m=with_rows([old])
	check(Series.next_turn(m).hour!="now" and Series.next_turn(m).detail!="none","and the next one changes something")

func weak_of(list: Array) -> Array:
	var found: Dictionary=Series.weak(with_rows(list))
	return [found.part,found.key,found.times]

func weak_points() -> void:
	check(weak_of([])==["minute","never",0],"first the first minute")
	check(weak_of([row("minute",1,"back")])==["minute","back",1],"what went wrong comes before what is new")
	check(weak_of([row("minute",1,"back"),row("minute",2,"back"),row("minute",1,"sooner"),row("minute",2,"back")])==["minute","back",2],"the same weak point is counted in the last three")
	check(weak_of([row("minute",1,"back"),row("count",3,"driver")])==["count","driver",1] and weak_of([row("minute",3,"back"),row("count",1,"driver")])==["minute","back",1],"where most people were missed comes first")
	check(weak_of([row("minute",0)])==["count","never",0] and weak_of([row("minute",0),row("count",0)])==["restart","never",0],"then the parts nobody has practised")
	var once: Array=[row("minute",0),row("count",0),row("restart",0)]
	check(weak_of(once)==["minute","again",0],"then a second time")
	var held: Array=once+[row("minute",0,"facts","night","door"),row("count",0).merged({"case":1}),row("restart",0)]
	check(weak_of(held)==["minute","facts",1],"then what is left although it holds")
	held[3].next="good"
	check(weak_of(held)==["minute","untried",0],"then what was not tried")
	held=[row("minute",0,"good","break","loud"),row("minute",0,"good","now","phone")]+held
	check(weak_of(held)==["minute","holds",0],"and then the page says so")
	for part in Minute.PARTS: for key in Minute.texts()[Minute.PARTS[part]].next: check(Minute.valid_state(with_rows([row(part,1,key)]).s),"every weak point can be saved: "+key)

func saves() -> void:
	var m=business()
	check(Series.weak(m).key=="never" and Model.valid_systems(m.s),"a game without drills")
	Minute.start(m,{"hour":"night","detail":"phone"})
	Minute.say(m,"what")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Model.valid_systems(copy.s) and Minute.say(copy,"leave")=="Said." and Minute.say(m,"leave")=="Said." and JSON.stringify(Minute.play(copy.s[Minute.KEY].minute))==JSON.stringify(Minute.play(m.s[Minute.KEY].minute)),"a save in the middle keeps the hour and the detail")
	Minute.finish(copy)
	check(copy.s[Minute.KEY].rows.back().hour=="night" and JSON.stringify(Series.next_turn(copy))==JSON.stringify({"hour":"now","detail":"none"}),"and its row")
	var loaded=Model.new()
	loaded.s=JSON.parse_string(JSON.stringify(copy.s))
	check(JSON.stringify(Series.weak(loaded))==JSON.stringify(Series.weak(copy)) and JSON.stringify(Series.next_turn(loaded))==JSON.stringify(Series.next_turn(copy)),"the same rows give the same advice after loading")
	for broken in [["hour","noon"],["detail","x"],["away",1],["hour",null]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(m.s))
		bad[Minute.KEY].minute.turn[broken[0]]=broken[1]
		check(not Model.valid_systems(bad),"refused: %s" % str(broken))
	for broken in [["hour","noon"],["detail",3],["next","x"],["next",[]],["part","week"]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(copy.s))
		bad[Minute.KEY].rows[0][broken[0]]=broken[1]
		check(not Model.valid_systems(bad),"refused row: %s" % str(broken))
	Count.start(copy)
	Count.stand(copy,"gate")
	Count.finish(copy)
	Back.start(copy)
	Back.finish(copy)
	check(copy.s[Minute.KEY].rows[1].next=="washroom" and copy.s[Minute.KEY].rows[2].next=="off","the count and the return leave their weak point too: %s" % str(copy.s[Minute.KEY].rows))
	for turn in 40: repeat(copy)
	check(copy.s[Minute.KEY].rows.size()==Minute.MAX_ROWS and Series.rows(copy,"count").size()==1 and Series.rows(copy,"restart").size()==1 and Model.valid_systems(copy.s),"many first minutes do not push out the other parts")
	for turn in 250: copy.tick()
	check(Minute.valid_state(copy.s),"the rows stay valid in the next shift")
	var source: String=FileAccess.get_file_as_string("res://game/sim/drill_series.gd")
	check(not source.contains("rand") and not source.contains("res://game/ui"),"no chance and no interface in the model")

func named(what: String) -> Button:
	return game.report_links.get_node_or_null(what)

func key(code: int) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event)
		await process_frame
		await process_frame

func screen() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=business()
	game.model=m
	game.ghost=m.copy_model()
	for turn in 25: m.tick()
	game.refresh()
	open_tab("Emergency drills")
	press("Repeat until it holds")
	await process_frame
	await process_frame
	check(page().contains("Draft, not reviewed") and page().contains("its own emergency plan") and page().contains("The standard of this exercise") and page().contains("not practised yet") and page().contains("are assumptions"),"the page says what it is: "+page())
	named("NextAlarm").grab_focus()
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(page().contains("THIS TIME · this hour of the shift · nothing else is different") and page().contains("is away in this drill") and m.s[Minute.KEY].minute.said.is_empty(),"one press sounds one alarm: "+page())
	press("Emergency drills")
	press("Repeat until it holds")
	check(named("NextAlarm")==null and named("OpenMinute")!=null,"an open minute is not thrown away")
	named("OpenMinute").pressed.emit()
	named("Say_leave").pressed.emit()
	named("RunOut").pressed.emit()
	check(page().contains("THIS TIME ·") and page().contains("WHAT EACH PERSON DID"),"the replay says what was different")
	press("Repeat until it holds")
	check(page().contains("PRACTISE NEXT") and page().contains("still inside:") and named("NextAlarm").text.contains("loud machine"),"the drill is on the list: "+page())
	named("NextAlarm").pressed.emit()
	check(page().contains("loud machine") and page().contains("the break, everybody"),"another hour and one detail")
	named("RunOut").pressed.emit()
	await process_frame
	var replay=game.session_panels.briefing.get_children().filter(func(part): return part is Replay)[0]
	replay.queue_redraw()
	await process_frame
	check(replay.lives.size()==4,"the replay draws it")
	press("Repeat until it holds")
	check(page().contains("words -7") and page().contains("(missed") and page().contains("From the first of these drills to the last") and page().contains("good drills in a row: 0"),"two drills are set beside each other: "+page())
	named("GoCount").pressed.emit()
	check(page().contains("IS EVERYBODY") or named("StartCount")!=null,"the other parts are one press away")
	Minute.start(m,{"hour":"now","detail":"door"})
	Minute.say(m,"leave")
	game.operations_desk.safety_management.open_drills()
	press("Practise the first minute")
	check(not page().contains("is itself a fault"),"during the drill the minute goes on")
	named("RunOut").pressed.emit()
	check(page().contains("A locked way out is itself a fault") and page().contains("the same day"),"after it a locked way out is named as a fault: "+page())
	press("Repeat until it holds")
	check(page().contains("A locked way out is itself a fault"),"also where the drills are compared")
	for worker in m.s.workers: worker.personal_leave=[[0,5000]]
	game.operations_desk.safety_management.open_drills()
	press("Repeat until it holds")
	check(named("NextAlarm")==null and page().contains("Nobody from the crew is at work now") and page().contains("still inside:"),"with nobody at work the comparison can still be read")
	for worker in m.s.workers: worker.erase("personal_leave")
	root.size=Vector2i(844,390)
	for frame in 4: await process_frame
	L.select_locale("es")
	game.operations_desk.safety_management.open_drills()
	press("Repetir hasta que salga bien")
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0) and named("NextAlarm").size.y*root.get_final_transform().get_scale().y>=24.0,"on a phone every button fits: %s" % named("NextAlarm").size)
	for leftover in ["missed","time ","words","drills","still","The ","Minute "]: check(not page().contains(leftover),"no English left: %s in %s" % [leftover,page()])
	named("NextAlarm").pressed.emit()
	check(page().contains("ESTA VEZ") and page().contains("falta en este simulacro"),"in Spanish: "+page())
	L.select_locale("en")
	root.size=Vector2i(1440,900)
