extends "res://tests/test_case.gd"
## #1630 (ACC-6803): who got which chance in a year, recorded by the actions of the player and shown without a verdict.
const Model=preload("res://game/sim/simulation.gd")
const Chances=preload("res://game/sim/chances.gd")
const Ui=preload("res://game/ui/chances_ui.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const People=preload("res://game/sim/people.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const Sites=preload("res://game/sim/site_market.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	recorded()
	years()
	patterns()
	saved()
	two_sites()
	await pages()
	for failure in failures: printerr(failure)
	print(("PASS: chances %d checks: ACC-6803" % checks) if failures.is_empty() else ("FAIL: chances %d of %d checks" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)

func business():
	var model=Model.new()
	model.start_business(0,1,false)
	Wellbeing.ensure(model)
	return model

func count(model, who: int, kind: String, of_year: int=1) -> int:
	for row in Chances.rows(model,of_year): if row.name==str(model.s.workers[who].name): return row[kind]
	return -1

func recorded() -> void:
	var model=business()
	check(Chances.rows(model,1).size()==model.s.workers.size() and Chances.rows(model,1).all(func(row): return Chances.KINDS.all(func(kind): return row[kind]==0) and row.here==1),"ACC-6803: the first day begins with nothing, and everybody is here")
	People.approve_overtime(model,1,10)
	People.approve_overtime(model,1,10)
	check(count(model,1,"overtime")==1,"ACC-6803: twice in one shift counts once")
	var ahead=business()
	ahead.s.business.shift=3
	People.approve_overtime(ahead,1,30)
	People.approve_overtime(ahead,1,30,4)
	check(count(ahead,1,"overtime")==1,"ACC-6803: what is booked for tomorrow is no overtime today")
	ahead=reloaded(ahead)
	Wellbeing.close_shift(ahead)
	ahead.s.business.shift=4
	check(count(ahead,1,"overtime")==2,"ACC-6803: today and tomorrow are two shifts, also after a save in between")
	Wellbeing.close_shift(ahead)
	check(count(ahead,1,"overtime")==2,"ACC-6803: and closing counts neither twice")
	ahead.s.business.shift=16
	People.approve_overtime(ahead,2,30,17)
	check(count(ahead,2,"overtime")==0,"ACC-6803: overtime for shift 17 is not in the year that ends with shift 16")
	Wellbeing.close_shift(ahead)
	ahead.s.business.shift=17
	check(count(ahead,2,"overtime",1)==0 and count(ahead,2,"overtime",2)==1,"ACC-6803: it is in year 2")
	ahead.s.workers[2].wellbeing.request={"shift":17,"text":"ill","start":0,"end":40,"status":"sick"}
	check(count(ahead,2,"overtime",2)==0,"ACC-6803: who is ill that day did not work it")
	check(People.approve_overtime(model,2,100000).contains("limited") and count(model,2,"overtime")==0,"ACC-6803: what was refused is no chance")
	Talk.hold(model,2,"attendance","forceful")
	check(count(model,2,"hearing")==0,"ACC-6803: a talk that presses somebody is no hearing")
	Talk.hold(model,2,"attendance","listen_first")
	check(count(model,2,"hearing")==1,"ACC-6803: a talk that begins with their view is one")
	check(Huddle.hold(model,[0,1],[],10,false).ok and count(model,0,"hearing")==0,"ACC-6803: a huddle that only tells is none")
	model=business() # the people of the first huddle are still in it
	check(Huddle.hold(model,[0,1],[],9,true).ok and count(model,0,"hearing")==1 and count(model,1,"hearing")==1 and count(model,3,"hearing")==0,"ACC-6803: a huddle with time to listen is one for those who were there")
	var fresh=business()
	var learner: int=range(fresh.s.workers.size()).filter(func(who): return not fresh.training_gaps(fresh.s.workers[who]).is_empty())[0]
	check(fresh.train(learner).begins_with("Training started") and count(fresh,learner,"training")==1,"ACC-6803: a paid course counts")
	check(not fresh.train(learner).begins_with("Training started") and count(fresh,learner,"training")==1,"ACC-6803: a second press does not")
	var beside=business()
	check(Model.Practice.start(beside,learner).contains("practice") and count(beside,learner,"training")==1,"ACC-6803: practice beside a colleague counts for the learner")
	check(range(beside.s.workers.size()).all(func(who): return who==learner or count(beside,who,"training")==0),"ACC-6803: and for nobody else")
	# The button for the lead steps through everybody: only who holds the post at the end counts.
	var posts=business()
	for step in 3: posts.cycle_business_lead()
	var lead: int=int(posts.s.business.lead)
	check(lead>=0 and count(posts,lead,"post")==1 and Chances.rows(posts,1).reduce(func(sum,row): return sum+row.post,0)==1,"ACC-6803: one person has the post, whoever was passed on the way")
	Wellbeing.close_shift(posts)
	check(count(posts,lead,"post")==1 and count(posts,lead,"here")==1,"ACC-6803: closing the shift counts it once")
	posts.s.business.shift=2
	check(count(posts,lead,"post")==2,"ACC-6803: and the next shift once more")
	# Ill, gone and hired for a day.
	var away: Dictionary=posts.s.workers[3]
	away.wellbeing.request={"shift":2,"text":"ill","start":0,"end":40,"status":"sick"}
	check(count(posts,3,"here")==1 and count(posts,3,"away")==1,"ACC-6803: a shift off ill is no shift at work")
	Wellbeing.close_shift(posts)
	posts.s.business.shift=3
	Wellbeing.depart(posts,lead)
	check(Chances.rows(posts,1).any(func(row): return row.left and row.post==2 and row.here==2),"ACC-6803: who has left stays in the year, and no more shifts are added")
	posts.s.workers[1].temporary={"role":"operators"}
	check(count(posts,1,"here")==-1,"ACC-6803: hired help for a day is not on the page")

func years() -> void:
	var model=business()
	for now in range(1,34):
		model.s.business.shift=now
		if now%2==1: People.approve_overtime(model,0,10)
		if now==16:
			check(count(model,0,"overtime")==8 and count(model,0,"here")==16 and Chances.covered(model,1)==[16,16],"ACC-6803: a year has sixteen shifts: %s" % [Chances.rows(model,1)])
			check(Chances.pattern(Chances.rows(model,1)).has(["most","overtime",str(model.s.workers[0].name)]),"ACC-6803: and its pattern is there on the last evening")
		Wellbeing.close_shift(model)
		if now==16: check("\n".join(model.s.events).contains("A year has ended."),"ACC-6803: the log says that the year is over")
	model.s.business.shift=17
	check(count(model,0,"overtime",1)==-1 or not model.s.workers[0].chances.has("1"),"ACC-6803: only this year and the last one are kept")
	check(model.s.workers[0].chances.has("2") and model.s.workers[0].chances.has("3") and not model.s.workers[0].chances.has("1"),"ACC-6803: %s" % [model.s.workers[0].chances.keys()])

func table(numbers: Array) -> Array:
	return range(numbers.size()).map(func(at): return {"name":"P%d" % at,"left":false,"here":numbers[at][0],"away":0,"training":numbers[at][1],"post":numbers[at][2],"overtime":0,"hearing":0})

func patterns() -> void:
	check(Chances.pattern(table([[3,9,0],[3,0,0],[3,0,0]]))==[["early",0,""]],"ACC-6803: three shifts show nothing")
	check(Chances.pattern(table([[9,2,0],[9,2,0],[9,2,0]]))==[["even",0,""]],"ACC-6803: an even year says so")
	check(Chances.pattern(table([[9,2,0],[9,2,0],[9,0,1]]))==[["even",0,""]],"ACC-6803: exactly half is not more than half")
	check(Chances.pattern(table([[9,3,0],[9,1,0],[9,0,0]]))==[["most","training","P0"],["none",9,"P2"]],"ACC-6803: most of it with one person, and one with nothing")
	check(Chances.pattern(table([[9,3,0],[9,0,0],[9,0,1]])).has(["none",9,"P1"]) and not Chances.pattern(table([[9,3,0],[9,0,0],[9,0,1]])).any(func(row): return row[0]=="most"),"ACC-6803: three times is too few for a share")
	check(not Chances.pattern(table([[9,2,0],[9,2,0],[9,1,0],[2,0,0]])).any(func(row): return row[0]=="none"),"ACC-6803: somebody who has just come is not named")

func reloaded(model):
	var file: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(file)=="","ACC-6803: the save loads: "+SaveValidation.problem(file))
	var loaded=Model.new()
	loaded.s=file
	return loaded

func saved() -> void:
	var model=business()
	People.approve_overtime(model,1,10)
	var file: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(file)=="","ACC-6803: the save loads: "+SaveValidation.problem(file))
	var loaded=Model.new()
	loaded.s=file
	People.approve_overtime(loaded,1,10)
	check(count(loaded,1,"overtime")==1,"ACC-6803: and goes on without counting the same shift again")
	# An older save in the middle of a year has no record.
	for worker in loaded.s.workers: worker.erase("chances")
	loaded.s.business.shift=10
	check(Chances.valid_state(loaded.s) and Chances.covered(loaded,1)==[1,10],"ACC-6803: an older save loads, and the page can say how much it has seen")
	for bad in [{"1":{"training":[0,1]}},{"1":{"luck":[1,1]}},{"1":{"training":[1,99]}},{"9":{"training":[1,1]}},{"x":{}},[]]:
		loaded.s.workers[0].chances=bad
		check(not Chances.valid_state(loaded.s),"ACC-6803: refused: %s" % [bad])

func two_sites() -> void:
	var model=business()
	set_cash(model,90000)
	var sent: String=str(model.s.workers[-1].name)
	People.approve_overtime(model,model.s.workers.size()-1,10)
	check(Sites.open_site(model,"canal").contains("Opened"),"ACC-6803: a second site opens")
	var crew: int=model.s.workers.size()+1
	var home: Array=Chances.rows(model,1)
	check(home.size()==crew and home.back().name==sent and home.back().site=="Unit 4, Canal Road" and home[0].site=="Main site","ACC-6803: both sites are on the page, each person with the site: %s" % [home])
	Chances.close_shift(model)
	model.s.business.shift=2
	check(Sites.switch(model,"canal")=="" or Sites.current(model.s)=="canal","ACC-6803: the other site is in view")
	var there: Array=Chances.rows(model,1)
	check(there.size()==crew and there.back().name==sent and there.back().overtime==1 and there.back().here==2,"ACC-6803: what somebody got goes with them, and the shifts out of view count: %s" % [there])
	# The year ends while the small site is in view: the overtime at home still stands out.
	for now in range(2,16):
		model.s.business.shift=now
		if now<12: for one in model.s.sites.parked.values(): one.floor.workers[0].overtime_log=[{"shift":now,"minutes":30}]
		Chances.close_shift(model)
	model.s.business.shift=16
	var who: String=str(model.s.sites.parked.values()[0].floor.workers[0].name)
	check("More than half of the overtime went to %s (Main site)." % who in Ui.found(Ui.table_of(model,1)),"ACC-6803: the year of both sites, from the small one: %s" % [Ui.found(Ui.table_of(model,1))])
	L.select_locale("es")
	check(str(Ui.found(Ui.table_of(model,1))).contains(who+" (Centro principal)"),"ACC-6803: the site in Spanish")
	L.select_locale("en")

var game
func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func button(text: String) -> Button:
	for node in game.report_links.get_children(): if node is Button and not node.is_queued_for_deletion() and node.text.begins_with(text): return node
	return null

func press(text: String) -> void:
	var found: Button=button(text)
	check(found!=null,"no button: "+text)
	if found!=null: found.pressed.emit()
	await settle()

func pages() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.model.start_business(0,1,false)
	var model=game.model
	Wellbeing.ensure(model)
	var names: Array=model.s.workers.map(func(worker): return str(worker.name))
	for now in range(1,16):
		model.s.business.shift=now
		if now<=5: People.approve_overtime(model,0,10)
		if now==1: Talk.hold(model,1,"attendance","listen_first")
		Chances.close_shift(model)
	model.s.business.shift=16
	game.people_surface.open_desk()
	await settle()
	await press("Culture")
	var culture: String=game.report_text.text
	await press(Ui.LINK)
	var text: String=game.report_text.text
	check(text.contains("Year 1 so far: shift 16 of 16.") and text.contains("OVERTIME\n%s 5\n" % names[0]) and text.contains("A HEARING\n%s 1\n" % names[1]) and text.contains("TRAINING\nNobody this year."),"ACC-6803: the page has the numbers of the record: "+text)
	check(text.contains("More than half of the overtime went to %s." % names[0]) and text.contains("%s was here for 16 shifts and had none of the four." % names[2]) and text.contains("Draft, not reviewed"),"ACC-6803: and what stands out")
	for word in ["unfair","bias","discriminat","guilty","should have","favour"]: check(not text.to_lower().contains(word),"ACC-6803: it does not accuse: "+word)
	await press("Back")
	check(game.report_text.text==culture,"ACC-6803: Back leads to the page before: "+game.report_text.text.left(200)+" / "+culture.left(200))
	# The last evening of the year says it under the report; an ordinary evening does not.
	for last in [15,16]:
		model.s.business.shift=last
		model.s.minute=model.shift_start()+model.shift_limit()
		game.show_report()
		await settle()
		var told: Node=game.session_panels.comparison.get_node_or_null("Chances")
		check((told!=null and not told.is_queued_for_deletion())==(last==16),"ACC-6803: the evening of shift %d" % last)
		if last==16: check(told.text.contains("went to %s" % names[0]) and told.text.contains("not reviewed"),"ACC-6803: with the pattern: "+told.text)
	await press(Ui.LINK)
	check(game.report_text.text.begins_with("Year 1 is over."),"ACC-6803: the year is over: "+game.report_text.text.left(60))
	await press("Back")
	check(game.session_panels.comparison.get_node_or_null("Chances")!=null,"ACC-6803: and Back leads to the report")
	model.s.business.shift=17
	Ui.show(game,game.show_report)
	await settle()
	check(game.report_text.text.contains("Year 2 so far: shift 1 of 16.") and game.report_text.text.contains("1 shift ·") and not game.report_text.text.contains("1 shifts"),"ACC-6803: one shift has its own word: "+game.report_text.text)
	await press("The year before")
	check(game.report_text.text.begins_with("Year 1 is over.") and game.report_text.text.contains("%s 5" % names[0]),"ACC-6803: last year can be read again")
	# In Spanish with the largest text, in small windows, with the keys alone.
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	L.select_locale("es")
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		Ui.show(game,game.show_report)
		await settle()
		for english in ["This year so far","WHAT STANDS OUT","Nobody this","went to","Draft","hearing"]: check(not game.report_text.text.contains(english),"ACC-6803: no English left: "+english)
		for name in ["Back","The year before"]: # the page opens at its top, so the keys go to the other link first
			var link: Button=button(L.t(name))
			if link==null:
				check(false,"ACC-6803: no button: "+name)
				continue
			link.grab_focus()
			await settle()
			check(link.has_focus() and game.report_panel.get_global_rect().grow(1).encloses(link.get_global_rect()),"ACC-6803: the keys reach %s in %s: %s %s in %s" % [name,window,link.has_focus(),link.get_global_rect(),game.report_panel.get_global_rect()])
	game.queue_free()
	await settle()
