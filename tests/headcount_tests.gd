extends "res://tests/safety_management_tests.gd"
## #1724 (ACC-6702, ACC-6703): the count after an evacuation as a drill: people who are not on the roster, the count against who
## is really inside, and the line of the morning list that caused each gap. Also leave, people who left, a crew of one,
## saving halfway, taking a name back, a second press, Spanish and a phone.
const Minute=preload("res://game/sim/first_minute.gd")
const Count=preload("res://game/sim/headcount.gd")
const Series=preload("res://game/sim/drill_series.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	both(Count.texts(),"count")
	both(Minute.texts().sources,"sources")
	who_is_counted()
	the_gaps()
	at_once()
	never_alike()
	older_counts()
	own_words()
	left_out()
	mended_list()
	where_you_stand()
	saves()
	await screen()
	if failures.is_empty(): print("PASS: the count after an evacuation (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func both(value, where: String) -> void:
	if value is Dictionary and value.has("en"):
		for language in ["en","es"]: check(value.get(language) is String and not value[language].strip_edges().is_empty(),"%s is written in %s" % [where,language])
		check(value.en.count("%s")==value.es.count("%s"),where+" has the same gaps in both languages")
	elif value is Dictionary: for key in value: both(value[key],where+"/"+str(key))

func business():
	var m=Model.new()
	m.start_business(1)
	return m

## The first count of a game: a driver inside, a visitor outside and a name left from yesterday.
func drill(m, place: String="door") -> Dictionary:
	Minute.data(m).rows.clear()
	Count.start(m)
	Count.stand(m,place)
	return m.s[Minute.KEY].count

func at(m, role: String) -> int:
	return Count.role_at(m.s[Minute.KEY].count,role)

func whys(m) -> Array:
	return Count.result(m.s[Minute.KEY].count).lines.map(func(line): return line.why)

func who_is_counted() -> void:
	var m=business()
	for turn in 15: m.tick()
	var untouched: String=JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers])
	var crew: int=m.s.workers.size()
	var run: Dictionary=drill(m)
	check(run.people.size()==crew+4,"the crew, a contractor, a visitor, a driver and a visitor of yesterday")
	for role in ["contractor","visitor","driver","ghost"]: check(run.people.filter(func(one): return one.role==role).size()==1,"one "+role)
	check(run.people.filter(func(one): return one.role=="washroom").size()==1,"one of the crew is in the washroom")
	check(not Count.listed(run,at(m,"driver")) and Count.listed(run,at(m,"ghost")) and Count.listed(run,at(m,"visitor")),"the list misses the driver and still names yesterday's visitor")
	check(Count.result(run).inside==2 and Count.result(run).on_site==crew+3,"two people are really inside")
	Count.finish(m)
	check(JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers])==untouched,"the drill moves nothing")
	m.s.workers[0].personal_leave=[[0,600]]
	m.s.workers[1].departed=0
	run=drill(m)
	check(run.away==[m.s.workers[0].name] and run.people.size()==crew+2,"who is on leave is marked as away, who left the company is not on the list")
	for worker in m.s.workers.slice(1): worker.departed=0
	check(Count.start(m).contains("Nobody from the crew"),"no count of nobody")
	m.s.workers[0].erase("personal_leave")
	run=drill(m,"door")
	check(at(m,"washroom")==-1 and Count.result(run).inside==1 and Count.valid_state(m.s),"a crew of one: only the driver is missing")
	var guests=business()
	for name in ["Ola Berg","Ivo Lind"]:
		Authority.add_contractor(guests,name,"Ola Service",[0])
		Authority.sign(guests,guests.s[Authority.KEY].contractors.size()-1,true)
	check(drill(guests).people.filter(func(one): return one.role=="contractor").size()==2,"every contractor who is signed in is counted")

func the_gaps() -> void:
	var m=business()
	var run: Dictionary=drill(m)
	Count.finish(m)
	var found: Dictionary=Count.result(run)
	check(found.missed==2 and found.wrong==0 and whys(m).has("washroom_missed") and whys(m).has("driver_missed"),"a count without questions forgets the washroom and the driver")
	check(found.gaps.size()==3 and found.next=="washroom","and the page shows what the list did")
	check(m.s[Minute.KEY].rows.back().part=="count" and m.s[Minute.KEY].rows.back().missed==2,"the row is kept for comparing drills")
	check(Count.ask(m,Count.OTHERS)=="No drill is running.","a count is handed over once")
	run=drill(m)
	check(Count.name_inside(m,at(m,"driver")).contains("did not answer"),"nobody can name a person they have not heard of")
	check(Count.ask(m,0 if run.people[0].role=="crew" else 1).contains("did not answer"),"who answers needs no question")
	check(Count.ask(m,Count.OTHERS).contains("10 seconds") and Count.ask(m,Count.OTHERS).contains("already"),"a question costs time once")
	check(Count.known(run,at(m,"driver")) and Count.knowledge(run,at(m,"driver"))[0]=="others","the right question finds the driver")
	check(Count.name_inside(m,at(m,"driver")).contains("Named") and Count.name_inside(m,at(m,"ghost")).contains("Named"),"two names on the message")
	Count.finish(m)
	check(whys(m).has("right") and whys(m).has("ghost_named") and whys(m).has("washroom_missed"),"a name from yesterday sends people in for nobody: %s" % str(whys(m)))
	check(Count.result(run).seconds==Count.CALL_SECONDS*Count.result(run).on_list+Count.ASK_SECONDS,"the count says how long it took")
	run=drill(m)
	Count.name_inside(m,at(m,"visitor"))
	check(Count.name_inside(m,at(m,"visitor")).contains("Taken off") and run.named.is_empty(),"a name can be taken back")
	Count.name_inside(m,at(m,"visitor"))
	Count.finish(m)
	check(whys(m).has("here_named") and Count.result(run).next=="washroom","and who stood outside is no longer looked for")
	run=drill(m)
	for role in ["washroom","ghost","visitor"]: Count.ask(m,at(m,role))
	Count.ask(m,Count.OTHERS)
	for role in ["washroom","driver"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	check(Count.result(run).missed+Count.result(run).wrong==0 and Count.result(run).next=="list","with questions the count is right, and the list is what to mend")

## Every silent name is reported at once, before any question: that is never as bad as leaving one out.
func at_once() -> void:
	var m=business()
	var run: Dictionary=drill(m,"gate")
	for role in ["washroom","visitor","driver","ghost"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	var all: Dictionary=m.s[Minute.KEY].rows.back()
	check(all.missed==0 and all.extra==2 and Series.good(all) and all.next=="named","names too many stand beside the count and do not spoil it: %s" % str(all))
	check(Model.valid_systems(m.s),"the row is valid")
	run=drill(m,"gate")
	for role in ["washroom","ghost"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	var short: Dictionary=m.s[Minute.KEY].rows.back()
	check(short.missed==1 and short.extra==1 and not Series.good(short),"somebody inside who is left out does")
	for broken in [-1,"x"]:
		short.extra=broken
		check(not Model.valid_systems(m.s),"refused: %s" % str(broken))
	short.erase("extra")
	check(Model.valid_systems(m.s),"a row from before has no second figure")
	var next: Dictionary=Count.texts().next
	check(next.washroom.en.contains("at once") and next.named.en.contains("right to report") and not next.named.en.contains("before you name"),"both texts teach the same rule")

## Two counts in a row differ in who is inside and in the names, so nobody passes from memory, and each can be got right.
func never_alike() -> void:
	var m=business()
	var before: Dictionary={}
	var truths: Array=[]
	for round in 5:
		Count.start(m)
		var run: Dictionary=m.s[Minute.KEY].count
		var really: Array=range(run.people.size()).filter(func(index): return Count.inside(run,index)).map(func(index): return run.people[index].name)
		if not before.is_empty():
			var known_by_heart: Array=range(before.people.size()).filter(func(index): return Count.inside(before,index)).map(func(index): return before.people[index].name)
			check(known_by_heart!=really and run.case!=before.case and Count.role_at(run,"visitor")>=0 and run.people[Count.role_at(run,"visitor")].name!=before.people[Count.role_at(before,"visitor")].name,"the count of yesterday does not fit today: %s %s" % [known_by_heart,really])
		truths.append([Count.inside(run,Count.role_at(run,"driver")),Count.inside(run,Count.role_at(run,"visitor")),Count.role_at(run,"ghost")>=0])
		Count.stand(m,Count.STANDS[round%3])
		for index in run.people.size(): Count.ask(m,index)
		Count.ask(m,Count.OTHERS)
		for index in run.people.size():
			if Count.knowledge(run,index).is_empty() or Count.knowledge(run,index)[0] not in ["ghost","visitor"]: Count.name_inside(m,index)
		var copy=Model.new()
		copy.s=JSON.parse_string(JSON.stringify(m.s))
		check(Model.valid_systems(copy.s),"each of them is saved in the middle")
		for index in run.people.size():
			var what: Array=Count.knowledge(run,index)
			check(what.is_empty() or Count.texts().asked.has(what[0]),"and every answer has its words")
		Count.finish(copy)
		check(copy.s[Minute.KEY].rows.back().missed==0 and copy.s[Minute.KEY].rows.back().extra==0,"who asks gets it right: %s" % str(Count.result(copy.s[Minute.KEY].count).lines))
		Count.finish(m)
		before=run
	# The same when other drills are held in between: each of them counts in "made".
	var mixed=business()
	var seen: Array=[]
	for round in 8:
		for other in 2: Minute.data(mixed).made+=1
		Count.start(mixed)
		Count.stand(mixed,"door")
		Count.finish(mixed)
		var now: Dictionary={}
		for one in mixed.s[Minute.KEY].count.people: if one.role not in ["crew","contractor"]: now[one.role]=one.name
		if not seen.is_empty(): for role in now: check(now[role]!=seen.back().get(role),"another name after other drills: %s %s" % [now,seen.back()])
		seen.append(now)
	check([true,false,true] in truths and [false,true,true] in truths and [true,true,false] in truths and [false,false,true] in truths,"driver, visitor and yesterday change: %s" % str(truths))
	var rows: Array=Series.rows(m,"count")
	check(Series.holds(rows),"two good counts that differ hold")
	check(not Series.holds([rows[0],rows[0].duplicate()]),"two that are alike do not")
	var old: Dictionary=rows[0].duplicate()
	old.erase("case")
	old.erase("extra")
	check(not Series.holds([old,old.duplicate()]) and Series.holds([old,rows[1]]),"rows from before count as the first case")
	# From the door, the visitor who is still inside did not come out either.
	var one=business()
	drill(one)
	Count.finish(one)
	check(not Series.alike(one.s[Minute.KEY].rows[0],rows[1]) and Count.start(one)!="" and one.s[Minute.KEY].count.case==1,"the next one is the visitor's")

## What an older save holds, and what a damaged one may not.
func older_counts() -> void:
	var m=business()
	var run: Dictionary=drill(m,"gate")
	run.erase("case")
	run.people[at(m,"visitor")].name="Tom Reyes"
	check(Model.valid_systems(m.s) and Count.inside(run,at(m,"driver")) and not Count.inside(run,at(m,"visitor")),"a count from before the cases loads and goes on")
	Count.finish(m)
	check(m.s[Minute.KEY].rows.back().case==0 and Model.valid_systems(m.s),"to its end")
	for broken in [2,9,-1,"x"]:
		run.case=broken
		check(not Model.valid_systems(m.s),"refused case with a name from yesterday: %s" % str(broken))
	run.case=2
	run.people=run.people.filter(func(one): return one.role!="ghost")
	check(Model.valid_systems(m.s),"a count without a name from yesterday is valid")
	run.case=0
	check(not Model.valid_systems(m.s),"but not where there has to be one")
	run.case=2
	run.people=run.people.filter(func(one): return one.role!="driver")
	check(not Model.valid_systems(m.s),"and never without a driver")
	m.s[Minute.KEY].erase("count")
	m.s[Minute.KEY].rows.back().case=7
	check(not Model.valid_systems(m.s),"nor with a row that no drill writes")

## What you knew and did not say has its own sentence, and nobody is praised for a question that was never asked.
func own_words() -> void:
	var m=business()
	var run: Dictionary=drill(m,"gate")
	for role in ["washroom","visitor","ghost"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	check(whys(m).has("driver_known") and Count.result(run).next=="known","seen and left out: %s" % str(whys(m)))
	run=drill(m,"door")
	for role in ["washroom","visitor","ghost"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	check(whys(m).has("driver_missed") and Count.result(run).next=="driver","not seen and not asked")
	run=drill(m,"gate")
	for role in ["washroom","driver"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	check(run.asked.is_empty() and Count.result(run).next=="silent","everybody inside was named, and two silent names were left out without a question")
	check(not Count.texts().next.list.en.contains("because you asked"),"nobody is praised for a question")

## Point 1 and 4 of the second reader (ACC-6768): luck is no good count.
func left_out() -> void:
	var m=business()
	var run: Dictionary=drill(m,"gate")
	for role in ["washroom","driver"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	var row: Dictionary=m.s[Minute.KEY].rows.back()
	check(row.missed==0 and row.next=="silent" and not Series.good(row) and whys(m).count("silent")==2,"two silent names left out is not a good count, also when both are safe: %s" % str(row))
	check(Model.valid_systems(m.s),"the row is valid")
	run=drill(m,"gate")
	for role in ["washroom","driver"]: Count.name_inside(m,at(m,role))
	for role in ["visitor","ghost"]: Count.ask(m,at(m,role))
	Count.finish(m)
	check(Count.result(run).next=="list" and Series.good(m.s[Minute.KEY].rows.back()),"who asked and knows may leave them out")
	run=drill(m,"gate")
	for role in ["washroom","driver","visitor"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	check(Count.result(run).next=="silent" and not Series.good(m.s[Minute.KEY].rows.back()),"one name too many does not hide one that was left out")
	# The second count of a game: the driver is outside and the cab is empty.
	for place in ["gate","door"]:
		for asks in [false,true]:
			drill(m,"door")
			Count.finish(m)
			Count.start(m)
			Count.stand(m,place)
			run=m.s[Minute.KEY].count
			for role in ["washroom","visitor","ghost"]: Count.name_inside(m,at(m,role))
			if asks: Count.ask(m,Count.OTHERS)
			Count.finish(m)
			row=m.s[Minute.KEY].rows.back()
			var unseen: bool=place=="gate" and not asks
			check(run.case==1 and row.missed==0 and (row.next=="cab")==unseen and Series.good(row)!=unseen,"an empty cab is a reason to ask: %s %s %s" % [place,asks,str(row)])
			check(whys(m).has("cab")==unseen,"with a line of its own")

func mended_list() -> void:
	var m=business()
	for habit in Count.HABITS: Count.set_habit(m,habit,true)
	check(Count.set_habit(m,"nothing",true).contains("Choose") and Count.habits(m).size()==3,"three habits of the morning")
	var run: Dictionary=drill(m,"point")
	check(Count.listed(run,at(m,"driver")) and not Count.listed(run,at(m,"ghost")) and Count.knowledge(run,at(m,"washroom"))[0]=="told","the next list knows the driver, drops yesterday and says who went to the washroom")
	Count.set_habit(m,"drivers",false)
	check(Count.listed(run,at(m,"driver")) and Count.valid_state(m.s),"a change counts from the next list on, not in the middle of a count")
	for role in ["washroom","driver"]: Count.name_inside(m,at(m,role))
	Count.finish(m)
	check(Count.result(run).gaps.is_empty() and Count.result(run).next=="good" and Count.result(run).seconds==Count.CALL_SECONDS*Count.result(run).on_list,"right without one question")
	run=drill(m)
	check(not Count.listed(run,at(m,"driver")),"and the habit that was dropped is missing again")

func where_you_stand() -> void:
	var m=business()
	check(Count.known(drill(m,"gate"),at(m,"driver")),"from the gate you see the lorry")
	check(not Count.known(drill(m,"door"),at(m,"driver")),"from the door you do not")
	check(Count.knowledge(drill(m,"point"),at(m,"visitor"))[0]=="visitor" and Count.knowledge(drill(m,"door"),at(m,"visitor")).is_empty(),"faces are seen at the assembly point only")
	check(Count.stand(m,"gate")=="No drill is running." and Count.start(m).contains("Where do you stand") and Count.stand(m,"roof")=="No drill is running.","one place for one count")
	check(Count.ask(m,Count.OTHERS)=="No drill is running." and Count.finish(m)=="No drill is running.","and no count before it")

func saves() -> void:
	var m=business()
	check(Count.valid_state(m.s),"an older save has no count")
	drill(m,"gate")
	Count.ask(m,at(m,"washroom"))
	Count.name_inside(m,at(m,"driver"))
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Model.valid_systems(copy.s),"a save in the middle of a count is valid")
	check(Count.ask(copy,at(copy,"washroom")).contains("already") and Count.name_inside(copy,at(copy,"driver")).contains("Taken off") and Count.name_inside(copy,at(copy,"driver")).contains("Named"),"and goes on where it stood")
	Count.finish(copy)
	check(Count.result(copy.s[Minute.KEY].count).missed==1 and Model.valid_systems(copy.s),"to the same end")
	for broken in [["stand","roof"],["asked",[999]],["asked",[0,0]],["named",[0]],["habits",["drivers","drivers"]],["people",[]],["at",99999],["closed",0],["away",[""]]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(m.s))
		bad[Minute.KEY].count[broken[0]]=broken[1]
		if broken[0]=="named" and not Count.answers(bad[Minute.KEY].count,0): continue
		check(not Model.valid_systems(bad),"refused: %s %s" % broken)

func named(what: String) -> Button:
	return game.report_links.get_node_or_null(what)

func screen() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=business()
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	open_tab("Emergency drills")
	press("Count everybody outside")
	check(page().contains("This is a drill") and page().contains("Draft, not reviewed") and page().contains("1910.38"),"the page says that it is a drill, a draft, and where its facts are from: "+page())
	named("StartCount").pressed.emit()
	await process_frame
	check(page().contains("one place only") and links().size()==4,"first the place: "+str(links().map(func(button): return button.text)))
	named("Stand_door").pressed.emit()
	var lost: String=str(m.s[Minute.KEY].count.people[at(m,"washroom")].name)
	check(page().contains(lost+" did not") and page().contains("no answer") and not page().contains("Lena Voss"),"the page shows the names and nothing that you cannot know: "+page())
	named("Ask_others").pressed.emit()
	await process_frame
	await process_frame
	check(page().contains("Lena Voss") and named("Ask_others").disabled and root.gui_get_focus_owner()==named("Ask_others"),"a question finds the driver, and the focus stays where it was")
	named("Name_%d" % at(m,"driver")).pressed.emit()
	press("Emergency drills")
	m.tick()
	press("Count everybody outside")
	check(page().contains("STILL INSIDE? Lena Voss"),"the count waits for the player")
	named("HandOver").pressed.emit()
	check(page().contains("Right · Lena Voss") and page().contains("Wrong · "+lost) and page().contains("Karl Brandt was on the list and not on the site"),"the count beside who was inside, and the list: "+page())
	named("StartCount").pressed.emit()
	named("Stand_door").pressed.emit()
	lost=str(m.s[Minute.KEY].count.people[at(m,"washroom")].name)
	check(page().contains(lost+", Aisha Khan did not") and not page().contains("Lena Voss"),"the next count has other people, and the door shows both who did not come out: "+page())
	named("Ask_others").pressed.emit()
	check(page().contains("stands here beside you") and named("Name_%d" % at(m,"driver"))==null,"a driver who is here is not reported")
	named("Ask_%d" % at(m,"visitor")).pressed.emit()
	check(page().contains("Aisha Khan go to the meeting room"),"the visitor of today is the one to report")
	named("HandOver").pressed.emit()
	named("Habit_drivers").pressed.emit()
	check(named("Habit_drivers").text.begins_with("Undo from tomorrow"),"a habit can be changed and taken back")
	root.size=Vector2i(844,390)
	named("StartCount").pressed.emit()
	for frame in 4: await process_frame
	named("Stand_gate").pressed.emit()
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0),"on a phone every button fits")
	L.select_locale("es")
	game.operations_desk.safety_management.open_drills()
	press("Contar a todos fuera")
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0),"on a phone every button fits in Spanish too")
	check(page().contains("RECUENTO ·") and page().contains("los conductores firman"),"in Spanish: "+page())
	named("HandOver").pressed.emit()
	for leftover in ["The list","Wrong","driver","inside"]: check(not page().contains(leftover),"no English left: "+leftover)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
