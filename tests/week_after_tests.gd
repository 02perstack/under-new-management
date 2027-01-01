extends "res://tests/safety_management_tests.gd"
## #1731 (ACC-6706, ACC-6707): the week after an accident, as an exercise: six people react in six ways, two hours for visits,
## an honest or a comfortable answer, and the plan of the first ordinary week. Also few people at work, leave, saving at every
## step, the next shift, a second site, a second press, Spanish and a phone.
const Minute=preload("res://game/sim/first_minute.gd")
const Week=preload("res://game/sim/week_after.gd")
const Sites=preload("res://game/sim/site_market.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	texts()
	a_week()
	what_was_left()
	who_plays()
	saves()
	await screen()
	if failures.is_empty(): print("PASS: the week after an accident (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func both(value, where: String) -> void:
	if value is Dictionary and value.has("en"):
		for language in ["en","es"]: check(value.get(language) is String and not value[language].strip_edges().is_empty(),"%s is written in %s" % [where,language])
		check(value.en.count("%s")==value.es.count("%s") and value.en.count("“")==value.en.count("”") and value.es.count("«")==value.es.count("»"),where+" has the same gaps and whole quotes: "+value.en)
	elif value is Dictionary: for key in value: both(value[key],where+"/"+str(key))
	elif value is Array: for one in value: both(one,where)

func business():
	var m=Model.new()
	m.start_business(1)
	return m

func begin_week(m) -> Dictionary:
	Week.start(m)
	return m.s[Minute.KEY].week

func texts() -> void:
	var t: Dictionary=Week.texts()
	both(t,"week")
	both(Minute.texts().sources.support,"source")
	check(t.people.keys()==Week.ROLES and t.say.keys().all(func(id): return id in Week.SAYS) and t.plan.keys()==Week.PLANS and t.days.size()==Week.DAYS.size(),"every part has its texts")
	for key in ["listen","again","work","promise","offer"]:
		var all: Array=Week.ROLES.map(func(role): return t.people[role].reply[key].en)
		check(all.all(func(one): return all.count(one)==1),"no two people answer alike: "+key)
	for day in ["1","4"]:
		var all: Array=Week.ROLES.map(func(role): return t.people[role].seen[day].en)
		check(all.all(func(one): return all.count(one)==1),"no two people look alike on day "+day)
	var text: String=JSON.stringify(t).to_lower()
	for banned in ["blood","dead","death","died","kill","trauma","disorder","symptom","patient","therapy","diagnos","muerto","sangre"]: check(RegEx.create_from_string("\\b"+banned).search(text)==null,"no fright and no diagnosis: "+banned)
	check(t.assumed.en.contains("not medical or psychological advice") and t.assumed.en.contains("your site's own plan") and t.assumed.es.contains("plan de tu centro"),"no advice, and a real site follows its own plan")

func a_week() -> void:
	var m=business()
	for turn in 30: m.tick()
	var untouched: String=JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers,m.s.stations])
	check(Week.start(m).contains("next morning"),"the week begins in the middle of a shift")
	var run: Dictionary=m.s[Minute.KEY].week
	check(run.people.size()==6 and Week.minutes_left(run)==60,"six people and one hour")
	check(Week.answer(m,"honest").contains("Nobody has asked") and Week.put_in_plan(m,"news").contains("no week") and run.promise=="" and run.plan.is_empty(),"nothing comes before its day")
	check(Week.visit(m,1,"listen").contains("20 minutes") and Week.visit(m,1,"offer").contains("been there") and Week.minutes_left(run)==40,"one visit to each on one day")
	check(Week.visit(m,9,"listen").contains("Choose") and Week.visit(m,2,"shout").contains("Choose"),"an unknown person or sentence changes nothing")
	Week.visit(m,0,"offer")
	Week.visit(m,3,"listen")
	check(run.step==1 and Week.visit(m,2,"listen").contains("no hour"),"after three visits the hour is over")
	check(Week.answer(m,"honest").contains("heard") and run.step==2,"the crew hears an answer")
	check(Week.visit(m,3,"listen").contains("20") and Week.reply(run,3)=="again" and Week.reply(run,2)=="listen","who was heard before says more the second time")
	Week.visit(m,2,"listen")
	check(Week.go_on(m).contains("over") and run.step==3 and Week.go_on(m).contains("no hour"),"an hour may end early")
	check(Week.put_in_plan(m,"news").contains("in the plan") and Week.put_in_plan(m,"news").contains("already") and run.step==3 and Week.put_in_plan(m,"pair").contains("in the plan") and run.step==4,"two things are the plan")
	check(Week.result(run).left==["angry","steady"] and Week.result(run).next=="others","who was not heard is named")
	check(Week.put_in_plan(m,"call").contains("no week"),"then the week is over")
	check(JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers,m.s.stations])==untouched and m.s[Minute.KEY].rows.is_empty() and Model.valid_systems(m.s),"it moves nothing and is no drill to be timed")
	var again=business()
	for turn in 30: again.tick()
	check(JSON.stringify(begin_week(again).people)==JSON.stringify(run.people) and JSON.stringify(begin_week(again).people)!=JSON.stringify(run.people),"the same shift gives the same parts, the next week other parts")

func told(visits: Array, promise: String="honest", plan: Array=["news","pair"]) -> String:
	return Week.result({"visits":visits.map(func(one): return {"step":one[0],"person":one[1],"say":one[2]}),"promise":promise,"plan":plan}).next

func what_was_left() -> void:
	var all: Array=[[0,0,"listen"],[0,1,"offer"],[0,2,"listen"],[2,3,"listen"],[2,4,"listen"],[2,5,"listen"]]
	check(told(all)=="good","everybody heard")
	check(told([])=="cause" and told(all.slice(1))=="hurt" and told(all.slice(0,3))=="quiet" and told(all.slice(0,5))=="others","nobody is forgotten silently")
	check(told([[0,0,"work"]]+all.slice(1)+[[2,0,"listen"]])=="work" and told(all+[[2,0,"work"]])=="good","a question about work is too early only in a first visit")
	check(told([[0,1,"promise"]]+all.slice(0,1))=="cause","a comfortable word is not a visit about the person")
	check(told(all,"comfort")=="promise" and told(all,"honest",["silence","news"])=="silence","the answer and the plan count too")
	check(told(all,"honest",["call","meal"])=="day5" and told(all,"honest",["silence","meal"])=="day5" and told(all,"comfort",["call","meal"])=="promise","who promised day 5 and plans no word about it broke a promise")
	check(told(all.slice(1),"honest",["news","call"])=="good" and told([[0,0,"work"]]+all.slice(1),"honest",["news","call"])=="work","the call to the one at home is contact too")
	check(told(all.map(func(one): return [one[0],one[1],"listen"]))=="offer","and so does help from outside")

func who_plays() -> void:
	var m=business()
	for index in m.s.workers.size(): if index>1: m.s.workers[index].personal_leave=[[0,600]]
	m.s.workers[0].break_until=20
	var run: Dictionary=begin_week(m)
	check(run.people.size()==6 and run.people.filter(func(name): return m.s.workers.any(func(worker): return worker.name==name)).size()==2,"who is on leave has no part; invented people fill up: %s" % str(run.people))
	m.s.workers[1].departed=0
	check(begin_week(m).people.filter(func(name): return name==m.s.workers[1].name).is_empty(),"nor who has left")
	m.s.workers[0].departed=0
	check(Week.visit(m,0,"listen").contains("20"),"a week that has begun goes on when people leave")
	Week.go_on(m)
	check(Week.start(m).contains("Nobody from the crew"),"but none begins with nobody")
	var full=business()
	while full.s.workers.size()<9:
		full.s.workers.append(full.s.workers[0].duplicate(true))
		full.s.workers.back().name="Worker %d" % full.s.workers.size()
	check(begin_week(full).people.all(func(name): return full.s.workers.any(func(worker): return worker.name==name)),"a big crew needs nobody from outside")
	full.s.stations.clear()
	check(Week.valid_state(full.s) and Week.visit(full,0,"listen").contains("20"),"a machine that is sold meanwhile does not matter")

func saves() -> void:
	var m=business()
	check(Week.valid_state(m.s),"an older save has no such week")
	Week.start(m)
	var acts: Array=[func(): Week.visit(m,0,"listen"),func(): Week.visit(m,1,"work"),func(): Week.go_on(m),func(): Week.answer(m,"comfort"),func(): Week.visit(m,1,"listen"),func(): Week.visit(m,2,"offer"),func(): Week.visit(m,3,"promise"),func(): Week.put_in_plan(m,"meal"),func(): Week.put_in_plan(m,"silence")]
	for act in acts:
		act.call()
		var copy=Model.new()
		copy.s=JSON.parse_string(JSON.stringify(m.s))
		check(Model.valid_systems(copy.s),"a save at step %d is valid" % int(m.s[Minute.KEY].week.step))
		check(JSON.stringify(Week.result(copy.s[Minute.KEY].week))==JSON.stringify(Week.result(m.s[Minute.KEY].week)),"and says the same")
		m.s=copy.s
	check(m.s[Minute.KEY].week.step==4 and m.s[Minute.KEY].week.visits.size()==5,"a week played from save to save comes to its end")
	for turn in 250: m.tick()
	check(Week.valid_state(m.s) and Week.start(m)!="","and stays valid in the next shift")
	check(Sites.FLOOR_KEYS.has(Minute.KEY),"a second site has its own week")
	Week.start(business())
	var one=business()
	Week.start(one)
	Week.visit(one,0,"listen")
	for broken in [["step",1.5],["step",5],["step",1.0,"promise","honest"],["promise","x"],["plan",["news"]],["people",["A"]],["people",[1,2,3,4,5,6]],["machine",""],["at",999999],
		["visits",[{"step":1,"person":0,"say":"listen"}]],["visits",[{"step":0,"person":6,"say":"listen"}]],["visits",[{"step":0,"person":0,"say":"x"}]],["visits",[{"step":0,"person":0,"say":"work"},{"step":0,"person":0,"say":"work"}]],
		["visits",[0,1,2].map(func(person): return {"step":0,"person":person,"say":"work"})],["visits",[{"step":2,"person":0,"say":"listen"}]],["visits",{}]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(one.s))
		bad[Minute.KEY].week[broken[0]]=broken[1]
		if broken.size()>2: bad[Minute.KEY].week[broken[2]]=broken[3]
		check(not Model.valid_systems(bad),"refused: %s" % str(broken))
	var source: String=FileAccess.get_file_as_string("res://game/sim/week_after.gd")
	check(not source.contains("rand") and not source.contains("res://game/ui"),"no chance and no interface in the model")

func named(what: String) -> Button:
	return game.report_links.get_node_or_null(what)

func push(what: String) -> void:
	check(named(what)!=null and not named(what).disabled,"offered: "+what)
	named(what).pressed.emit()
	await process_frame
	await process_frame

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
	press("Care for people in the week after")
	await process_frame
	await process_frame
	check(page().contains("This is an exercise") and page().contains("Draft, not reviewed") and page().contains("not medical or psychological advice") and page().contains("9789241548205") and page().contains("The accident never happened"),"the page says what it is and is not: "+page())
	named("StartWeek").grab_focus()
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	var run: Dictionary=m.s[Minute.KEY].week
	check(run.visits.is_empty() and page().contains("day 1") and page().contains("no question about work") and named("Visit_5")!=null,"a second Enter visits nobody: "+page())
	check(run.people.all(func(name): return page().contains(name)) and page().contains(run.machine),"everybody is seen first")
	named("Visit_1").grab_focus()
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(run.visits.is_empty() and named("Say_listen")!=null and named("Visit_2")==null,"then a sentence to one person")
	await push("Nobody")
	check(named("Visit_1")!=null and run.visits.is_empty(),"or somebody else")
	await push("Visit_1")
	await push("Say_listen")
	check(page().contains("I tied that load") and named("Visit_1").disabled and links().any(func(button): return button.text.contains("Start %s" % "x"))==false,"the answer stands on the page: "+page())
	press("Emergency drills")
	m.tick()
	press("Care for people in the week after")
	check(page().contains("I tied that load") and run.visits.size()==1,"the week waits for the player")
	await push("Visit_0")
	await push("Say_work")
	await push("GoOn")
	check(page().contains("Can this happen again") and page().contains("Is that why you are here"),"the crew asks: "+page())
	await push("Answer_comfort")
	check(page().contains("breathes out") and page().contains("day 4"),"and hears an answer")
	for person in [3,4,5]:
		await push("Visit_%d" % person)
		await push("Say_offer" if person==3 else "Say_listen")
	check(page().contains("first ordinary week"),"the plan")
	await push("Plan_call")
	check(page().contains("In the plan:") and named("Plan_call").disabled,"one thing")
	await push("Plan_silence")
	check(page().contains("A MONTH LATER · 5 of 6") and page().contains("never happen again") and page().contains("I do not know yet") and page().contains("TRY NEXT") and page().contains("YOUR VISITS"),"a month later both sentences are heard again: "+page())
	check(run.people.all(func(name): return page().contains(name+" (")),"every person has an end")
	check(not page().contains("Did anybody notice that I was away"),"the call and the month do not contradict each other: "+page())
	await push("StartWeek")
	await push("GoOn")
	await push("Answer_honest")
	await push("GoOn")
	await push("Plan_meal")
	await push("Plan_silence")
	check(page().contains("nothing came") and not page().contains("came to you first"),"a promise that was not kept is not praised: "+page())
	root.size=Vector2i(844,390)
	for frame in 4: await process_frame
	await push("StartWeek")
	await push("Visit_0")
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0) and named("Say_offer").size.y*root.get_final_transform().get_scale().y>=24.0,"on a phone every sentence fits and can be pressed: %s" % named("Say_offer").size)
	L.select_locale("es")
	game.operations_desk.safety_management.open_drills()
	press("Cuidar a la gente la semana siguiente")
	check(page().contains("EJERCICIO") and named("Visit_0")!=null,"a page opened again offers the people first: "+page())
	await push("Visit_2")
	await push("Say_offer")
	check(page().contains("Deja la tarjeta".to_lower()) or page().contains("deja la tarjeta"),"the answer in Spanish: "+page())
	await push("GoOn")
	await push("Answer_honest")
	await push("GoOn")
	await push("Plan_news")
	await push("Plan_meal")
	check(page().contains("UN MES DESPUÉS") and game.status.text.contains("Está en el plan"),"in Spanish to the end: "+page())
	for leftover in ["MONTH","You to","had a visit","The ","“"]: check(not page().contains(leftover),"no English left: %s in %s" % [leftover,page()])
	L.select_locale("en")
	root.size=Vector2i(1440,900)
