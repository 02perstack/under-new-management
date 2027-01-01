extends "res://tests/test_case.gd"
## ACC-6254 (#1636): the crew proposes and agrees three standards, colleagues remind each other, and a supervisor who is too quick ends that.
const Model=preload("res://game/sim/simulation.gd")
const Standards=preload("res://game/sim/crew_standards.gd")
const Drift=preload("res://game/sim/standards_drift.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Ui=preload("res://game/ui/standards_ui.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 4: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	texts()
	agreeing()
	reminding()
	late()
	absent()
	too_soon()
	a_week_away()
	saves()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	await small()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d crew standards checks: the crew agrees three, colleagues remind each other, and stepping in too soon ends it." % checks)
	quit(0 if failures.is_empty() else 1)

func shop(campaign: bool=true) -> Model:
	var model=Model.new()
	model.start_business(1,1,campaign)
	for minute in 5: model.tick()
	return model

func crew(agreed: bool=true) -> Model:
	var model=shop()
	if agreed: check(Standards.agree(model)=="","the crew agrees")
	return model

func book(model) -> Dictionary: return Standards.book(model)

func step(model) -> void:
	if model.shift_ended(): model.next_business_shift()
	else: model.tick()

## Runs until the next standard slips.
func until_slip(model) -> void:
	for minute in 1500:
		if not book(model).slip.is_empty(): return
		step(model)
	check(false,"a standard slips now and then")

func until_closed(model) -> Dictionary:
	for minute in 90:
		if book(model).slip.is_empty(): break
		step(model)
	return book(model).past.back()

func texts() -> void:
	check(Ui.texts().size()==Standards.COUNT,"as many standards as the rules know")
	for entry in Ui.texts():
		for lang in ["en","es"]:
			check(entry.slip[lang].contains("{name}") and entry.said[lang].contains("{by}") and not entry.rule[lang].contains("{"),"every part is there: "+str(entry.rule))
			check(RegEx.create_from_string("(?i)guard|danger|hurt|injur|peligro|resguardo|safety|seguridad").search(entry.rule[lang]+entry.slip[lang]+entry.said[lang])==null,"no standard leaves a danger to a colleague: "+entry.rule[lang])
		check(entry.rule.en!=entry.rule.es,"Spanish")
	for text in [Ui.DANGER,Ui.DRAFT,Ui.FREE,Ui.WAITING]+Ui.CAME.values(): check(not L.spanish_entry(text).is_empty(),"Spanish: "+text)

func agreeing() -> void:
	var model=crew(false)
	var rows: Array=Standards.proposals(model)
	var here: Array=Prep.crew(model).map(func(who): return Standards.name_of(model,who))
	check(here.all(func(name): return rows.any(func(row): return row.by==name)),"everybody here proposes one: "+str(rows))
	var ids: Dictionary={}
	for row in rows: ids[row.id]=true
	check(ids.size()==rows.size() and rows.size()>=3,"no two are the same")
	check(rows.all(func(row): return row.by in row.wanted),"each wants their own")
	var before: Dictionary=model.s.duplicate(true)
	check(Standards.proposals(model)==rows and model.s==before,"asking changes nothing")
	check(Standards.agree(model)=="" and book(model).rules.size()==3,"they agree three")
	var least: int=book(model).rules.map(func(rule): return rows.filter(func(row): return row.id==rule.id)[0].wanted.size()).min()
	check(rows.all(func(row): return book(model).rules.any(func(rule): return rule.id==row.id) or row.wanted.size()<=least),"those that most of them want")
	check(Prep.crew(model).all(func(who): return not model.within_worker_calendar(model.s.workers[who])),"the talk takes them off the floor")
	check(Standards.agree(model)!="","once is enough")
	var alone=crew(false)
	for who in range(1,alone.s.workers.size()): alone.s.workers[who].departed={"minute":0,"shift":1,"cause":"test"}
	check(Standards.agree(alone)!="" and not alone.s.has(Standards.KEY),"one person has nobody to remind")
	var two=crew(false)
	for who in range(2,two.s.workers.size()): two.s.workers[who].departed={"minute":0,"shift":1,"cause":"test"}
	check(Standards.proposals(two).size()==3 and Standards.agree(two)=="","two people can agree three as well")
	check(Standards.agree(Model.new())!="","a teaching shift has none")
	var quiet=shop()
	for minute in 400: quiet.tick()
	check(not quiet.s.has(Standards.KEY),"a shop that never asked has nothing in its save")

func reminding() -> void:
	var model=crew()
	until_slip(model)
	var slip: Dictionary=book(model).slip.duplicate()
	check(slip.who!=slip.by and int(model.s.business.shift)==1,"in the first shift one slips, and somebody else sees it: "+str(slip))
	var row: Dictionary=until_closed(model)
	check(row.how=="colleague" and row.after==20 and row.by==slip.by,"left alone, that colleague says it: "+str(row))
	check(book(model).habit==3,"and it becomes easier")
	for round in 4:
		until_slip(model)
		check(until_closed(model).how=="colleague","again")
	check(book(model).habit==5 and book(model).past.back().after==5,"in the end it takes five minutes: "+str(book(model).past.map(func(entry): return entry.after)))
	var twin=crew()
	until_slip(twin)
	until_closed(twin)
	check(twin.s.crew_standards.past[0]==model.s.crew_standards.past[0],"a replay tells the same")
	# A crew that looks sees more than its own three.
	var worn=crew()
	worn.s.standards={"lapses":[{"kind":0,"shift":1},{"kind":1,"shift":1}],"checks":[],"failures":[]}
	until_slip(worn)
	check(until_closed(worn).more and Drift.open_lapses(worn).size()==1,"one hidden lapse is put right as well")
	# The colleague who saw it goes home: somebody else says it.
	var gone=crew()
	until_slip(gone)
	gone.s.workers[gone.s.workers.find_custom(func(worker): return worker.name==book(gone).slip.by)].departed={"minute":int(gone.s.minute),"shift":1,"cause":"test"}
	var who: String=book(gone).slip.who
	var left: String=book(gone).slip.by
	row=until_closed(gone)
	check(row.how=="colleague" and row.by!=left and row.by!=who,"somebody who is here says it: "+str(row))

## Nobody slips so late that the end of the shift answers for the crew, and a slip belongs to the shift in which it was seen.
func late() -> void:
	var model=crew()
	book(model).next=model.shift_limit()-20
	while not model.shift_ended():
		model.tick()
		check(book(model).slip.is_empty() or model.shift_limit()-int(book(model).slip.minute)>=25,"no slip just before the end")
	until_slip(model)
	check(int(model.s.business.shift)==2 and until_closed(model).how=="colleague" and book(model).past.back().shift==2,"it comes on the next day, and a colleague says it: "+str(book(model).past))
	var over=crew()
	book(over).habit=0
	book(over).next=over.shift_limit()-40
	until_slip(over)
	check(until_closed(over).how=="nobody" and int(over.s.business.shift)==2 and book(over).past.back().shift==1,"yesterday's slip stays yesterday's: "+str(book(over).past))

## Somebody who is not on the roster now has no part in it, and nobody is told "too soon" when nobody else could have spoken.
func absent() -> void:
	var model=crew(false)
	var off: String=Standards.name_of(model,0)
	model.s.workers[0].availability=[[5000,6000]]
	check(Standards.proposals(model).all(func(row): return row.by!=off and off not in row.wanted),"a day off: no proposal and no vote")
	check(Standards.agree(model)=="" and not model.s.workers[0].has("incident_absences"),"and not called to the talk")
	for round in 6:
		until_slip(model)
		check(book(model).slip.who!=off and book(model).slip.by!=off,"and nothing to remind or be reminded of")
		until_closed(model)
		if int(model.s.minute)>4500: break
	var lone=crew()
	until_slip(lone)
	for worker in lone.s.workers: if worker.name!=book(lone).slip.who: worker.incident_absences=[[int(lone.s.minute)+1,int(lone.s.minute)+300]]
	for minute in 30: lone.tick()
	check(not book(lone).slip.is_empty() and Standards.step_in(lone)=="","everybody else is off ill; you say it")
	check(book(lone).past.back().how=="needed" and book(lone).habit==2 and not Ui.came(book(lone),book(lone).past.back()).contains("-"),"which was not too soon: "+Ui.came(book(lone),book(lone).past.back()))

func too_soon() -> void:
	var model=crew()
	check(Standards.step_in(model)!="","nothing to say while nothing has slipped")
	until_slip(model)
	for minute in 4: model.tick()
	check(Standards.step_in(model)=="","you say it")
	var row: Dictionary=book(model).past.back()
	check(row.how=="soon" and row.after==4 and book(model).habit==1,"before the colleague could: "+str(row))
	until_slip(model)
	check(Standards.step_in(model)=="" and book(model).habit==0,"twice, and nobody speaks up any more")
	until_slip(model)
	check(until_closed(model).how=="nobody" and book(model).habit==0,"without you the standard is left out now")
	until_slip(model)
	for minute in 10: step(model)
	check(Standards.step_in(model)=="" and book(model).past.back().how=="needed","now it does need you, and that is not too soon")
	check(Standards.ask_who(model)=="" and book(model).habit==1 and Standards.ask_who(model)!="","a question brings it back, once")
	until_slip(model)
	check(until_closed(model).how=="colleague" and book(model).habit==2,"and they remind each other again")

## The same crew for six shifts after the first week, with a supervisor who waited and with one who was always quicker. Both are away now.
func a_week_away() -> void:
	var kept: Array=[]
	for quick in [false,true]:
		var model=crew()
		for slip in 3:
			until_slip(model)
			if quick: Standards.step_in(model)
			else: until_closed(model)
		var from: int=book(model).past.size()
		for slip in 6:
			until_slip(model)
			until_closed(model)
		kept.append(book(model).past.slice(from).filter(func(row): return row.how=="colleague").size())
		check(model.validate_state(),"the shop is sound")
	check(kept==[6,0],"away for a week: kept every time by the crew that was left to it, never by the other: "+str(kept))

func saves() -> void:
	var model=crew()
	until_slip(model)
	for open in [true,false]:
		if not open: until_closed(model)
		var back=Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))
		check(Model.broken_system(back).is_empty() and Standards.valid_state(back),"the shop can be saved: "+Model.broken_system(back))
		for wrong in [{"habit":6},{"rules":[]},{"slip":{"minute":1}},{"past":[{}]},{"next":-1},{"shift":9},{"extra":1}]:
			var bad: Dictionary=back.duplicate(true)
			bad.crew_standards.merge(wrong,true)
			check(not Standards.valid_state(bad),"a damaged entry is refused: "+str(wrong))
		back.erase("crew_standards")
		check(Standards.valid_state(back),"a save from before it loads")

func text() -> String: return game.report_text.text
func control(key: String): return game.report_links.get_children().filter(func(node): return str(node.name)==key and not node.is_queued_for_deletion()).front() if game.report_links.get_children().any(func(node): return str(node.name)==key and not node.is_queued_for_deletion()) else null
func links() -> Array: return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion()).map(func(node): return node.text)

func play(model) -> void:
	game.model=model
	game.ghost=model.copy_model()
	game.refresh()

func screen() -> void:
	for lang in ["en","es"]:
		L.select_locale(lang)
		var model=crew(false)
		play(model)
		for open in [game.people_surface.open_desk,game.shift_rituals.show_huddle]:
			open.call()
			check("The crew's own standards" in links(),"the People desk and the huddle lead to it")
		game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and node.text=="The crew's own standards")[0].pressed.emit()
		await settle()
		check(text().contains(L.t("WHAT THEY PROPOSE")) and Standards.proposals(model).all(func(row): return text().contains(Ui.say(row.id,"rule"))) and text().contains(L.t(Ui.DRAFT)) and text().contains(L.t(Ui.DANGER)),"what each proposes: "+text())
		game.report_back.pressed.emit()
		await settle()
		check(L.t("Hold the huddle") in links(),"Back returns to the huddle")
		Ui.open(game)
		control("LetThemAgree").pressed.emit()
		await settle()
		check(book(model).rules.size()==3 and book(model).rules.all(func(rule): return text().contains(Ui.say(int(rule.id),"rule"))) and control("LetThemAgree")==null and text().contains("20"),"what they agreed: "+text())
		until_slip(model)
		var found: Array=game.report_dialogs.Investigation.alerts(game).filter(func(alert): return alert.entity=="standard")
		check(found.size()==1 and (lang=="en" or not L.spanish_entry(found[0].issue).is_empty()),"a slip stands under Alerts")
		game.report_dialogs.investigate("standard",0)
		await settle()
		var slip: Dictionary=book(model).slip.duplicate()
		check(text().contains(slip.who) and text().contains(slip.by) and control("StepIn")!=null and control("LeaveIt")!=null,"and leads to what can be seen: "+text())
		control("LeaveIt").pressed.emit()
		check(not game.report_panel.visible and book(model).slip==slip,"leaving it changes nothing")
		until_closed(model)
		Ui.open(game)
		var names: Dictionary={"name":slip.who,"by":slip.by}
		check(text().contains(Ui.say(int(book(model).rules[int(slip.rule)].id),"slip",names)+" "+Ui.say(int(book(model).rules[int(slip.rule)].id),"said",names)),"how the colleague said it, and to whom: "+text())
		check(text().contains(L.f(Ui.CAME.colleague,[slip.by,20])) and text().contains("15"),"afterwards it says who spoke and that it gets quicker: "+text())
		for round in 3:
			until_slip(model)
			Ui.open(game)
			control("StepIn").pressed.emit()
			await settle()
			check(text().contains(L.t("Too soon: in %d min the crew would have done it alone. Now nobody speaks up any more. They wait for you.").get_slice("%d",0)),"too soon is said at once: "+text())
			if round==0: check(text().contains(L.f("Too soon: in %d min the crew would have done it alone. Next time a colleague waits %d min, not %d, because you may be quicker.",[15,20,15])),"with what it changes: "+text())
		check(book(model).habit==0 and control("AskWho")!=null and text().contains(L.t("When something slips now, nobody says anything. Everybody waits for you, and it stays as it is when you are away.")),"and what it came to: "+text())
		check(not RegEx.create_from_string("[+-]\\d|/100|%|score|points(?! at)|\\{").search(text()),"no score and no gap: "+text())
		control("AskWho").pressed.emit()
		await settle()
		check(book(model).habit==1 and control("AskWho")==null,"the way back")
		for event in model.s.event_history.filter(func(row): return str(row.text).contains("standard")): if lang=="es": check(not L.dynamic(str(event.text)).contains("standard"),"the log in Spanish: "+L.dynamic(str(event.text)))
		if lang=="es": for english in ["Shift","crew","Proposed","colleague"]: check(not text().contains(english),"no English left (%s): %s" % [english,text()])
	L.select_locale("en")
	play(Model.new())
	Ui.open(game)
	check(text().contains("Standards belong to a running business.") and control("LetThemAgree")==null,"a teaching shift says why not")

## The smallest window, the largest text, Spanish: every control is whole once it is scrolled to, and works without a mouse.
func small() -> void:
	var model=crew()
	book(model).habit=0
	until_slip(model)
	play(model)
	L.select_locale("es")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	game.layout_floor_toolbar()
	Ui.open(game)
	await settle()
	check(control("StepIn")!=null and control("AskWho")!=null,"all three buttons")
	for part in game.report_links.get_children():
		if not part.visible or part.is_queued_for_deletion(): continue
		game.report_scroll.ensure_control_visible(part)
		await process_frame
		var room: Rect2=game.report_scroll.get_global_rect()
		check(room.grow(1).encloses(part.get_global_rect()),"%s is reached and whole at 800x600: %s in %s" % [part.name,part.get_global_rect(),room])
		if part is BaseButton: check(part.focus_mode==Control.FOCUS_ALL,"%s takes the keyboard" % part.name)
	L.select_locale("en")
