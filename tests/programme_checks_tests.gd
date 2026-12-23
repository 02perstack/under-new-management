extends "res://tests/test_case.gd"
## #441 criteria 3-6 (ACC-3673): stage checks, practice, the closing challenge, the closing account and playing on.
const Model=preload("res://game/sim/simulation.gd")
const L=preload("res://game/ui/localization.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const Checks=preload("res://game/sim/programme_checks.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const Save=preload("res://game/sim/save_validation.gd")
const ProgrammeUi=preload("res://game/ui/programme_ui.gd")

func campaign():
	var model=Model.new()
	model.start_business(0,1,true)
	return model

## The option with this score for question `index`.
func option(id: String, index: int, score: int) -> int:
	return Checks.sheet(id).questions[index].options.find_custom(func(o): return int(o.score)==score)

func take(model, id: String, wanted: Array) -> void:
	for index in wanted.size(): check(Chapters.answer_check(model,id,option(id,index,wanted[index]))=="","%s answer %d is recorded" % [id,index])

func content() -> void:
	for lang in ["en","es"]:
		var rows: Array=[]
		for id in Checks.STAGES+[Checks.FINAL]:
			var sheet: Dictionary=Checks.sheet(id)
			check(not str(sheet.situation[lang]).is_empty(),"%s has a %s situation" % [id,lang])
			if id==Checks.FINAL: check(sheet.questions.map(func(q): return q.stage)==Checks.STAGES,"the final asks one decision for each stage")
			else: check(sheet.questions.size()==2 and Cases.cases().has(sheet.practice),"%s has two questions and a real practice case" % id)
			for question in sheet.questions:
				check(question.options.map(func(o): return int(o.score)).reduce(func(a,b): return a+b,0)==3 and question.options.size()==3,"one right, one partly right and one wrong option")
				check(question.options.all(func(o): return not str(o.why[lang]).is_empty()),"each option says why")
				rows.append(question.options)
		var longest: int=0
		var shortest: int=0
		var first: int=0
		for options in rows:
			var right: int=0
			var wrong: Array=[]
			for o in options:
				if int(o.score)==2: right=str(o.text[lang]).length()
				else: wrong.append(str(o.text[lang]).length())
			check(right<=wrong.max()*1.25,"%s: the right option does not stand out: %s" % [lang,options[0].text[lang]])
			longest+=int(right>wrong.max())
			shortest+=int(right<wrong.min())
			first+=int(int(options[0].score)==2)
		for count in [longest,shortest,first]: check(count<=ceili(rows.size()/3.0)+1,"%s: neither length nor place gives the answer away (%d of %d)" % [lang,count,rows.size()])

func rules() -> void:
	var model=campaign()
	var book: Dictionary=model.s.business.chapters
	check(not Chapters.answer_check(model,Checks.FINAL,0).is_empty() and not book.has("checks"),"the final is refused until every stage is covered")
	check(not Chapters.answer_check(model,"order",9).is_empty() and not Chapters.answer_check(model,"wizard",0).is_empty(),"an unknown option or stage is refused")
	take(model,"order",[2,0])
	check(Checks.finished(book,"order") and not Checks.passed(book,"order"),"a wrong answer is not a pass")
	check(Chapters.programme(model)[0].current,"a check that was not passed covers nothing")
	check(Chapters.retry_check(model,"order")=="","it can be tried again")
	take(model,"order",[2,1])
	var row: Dictionary=Chapters.programme(model)[0]
	check(row.skipped==1 and row.shown==0 and not row.current and Chapters.programme(model)[1].current,"a pass moves to the next stage and is not recorded as shown")
	check(not Chapters.retry_check(model,"order").is_empty(),"a passed check is kept")
	check(not book.get("readiness",{}).has("order"),"the business evidence stays empty")

	for id in ["plan","delegate","monitor","approve"]: take(model,id,[2,2])
	check(Chapters.final_open(model),"covering every stage opens the final")
	take(model,Checks.FINAL,[2,1,2,2,0])
	check(Checks.finished(book,Checks.FINAL) and not Checks.passed(book,Checks.FINAL),"a zero in the final is not a pass")
	book.readiness={"plan":1}
	var account: Dictionary=Checks.account(book,Chapters.programme(model))
	check(account.hard.map(func(h): return h.stage)==["order","plan","approve"],"what was hard comes from the first answers, retried or not: %s" % str(account.hard.map(func(h): return h.stage)))
	check(account.handled.map(func(h): return h.kind)==["check","business","check","check","check"],"business evidence and paper answers stay apart")
	check(account.handled.map(func(h): return h.final)==[true,false,true,true,false],"the final's right answers are named")
	check(account.next.map(func(n): return n.why)==["business","final","business","business","final"],"what to practise next follows from the gaps")
	check(Chapters.retry_check(model,Checks.FINAL)=="","the final can be tried again")
	take(model,Checks.FINAL,[2,2,2,2,1])
	check(Checks.passed(book,Checks.FINAL) and Checks.account(book,Chapters.programme(model)).hard.size()==3,"a better final keeps the first difficulties on record")

	var copy: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	check(Chapters.valid_state(copy) and Save.check_state(model.s),"a save keeps the checks")
	for bad in [[],{"wizard":{}},{"plan":{"answers":[0]}},{"plan":{"answers":[9],"first":[],"tries":0,"shift":0}},{"plan":{"answers":[0,0],"first":[],"tries":0,"shift":0}},
			{"plan":{"answers":[],"first":[0,0],"tries":0,"shift":99}},{"plan":{"answers":[],"first":[0,0],"tries":0,"shift":0}},{"plan":{"answers":[],"first":[0],"tries":1,"shift":1}}]:
		var damaged: Dictionary=model.s.duplicate(true)
		damaged.business.chapters.checks=bad
		check(not Chapters.valid_state(damaged),"refuses damaged checks %s" % str(bad))
	var old: Dictionary=campaign().s
	check(Chapters.valid_state(old) and not old.business.chapters.has("checks"),"an older save without checks still loads")
	var free=Model.new()
	free.start_sandbox(0)
	check(not Chapters.answer_check(free,"order",0).is_empty() and not Chapters.final_open(free),"free play has no checks")

## The visible link holding this text.
func link(game, text: String) -> Button:
	for button in game.report_links.get_children():
		if button is Button and not button.is_queued_for_deletion() and text in button.text: return button
	check(false,"no link: "+text)
	return null

func press(game, text: String) -> void:
	var button: Button=link(game,text)
	if button!=null: button.pressed.emit()
	await process_frame

## The shift that ends the campaign: the recovery order on time, the target met and the bills covered.
func finish_recovery(model) -> void:
	model.s.business.sector=2
	model.s.business.chapters.current.kind=Chapters.FINALE
	var order: Dictionary=model.s.jobs[Chapters.brief(model).primary_id]
	order.status="Delivered"
	order.finished=order.due
	model.s.completed=model.delivery_target()
	model.s.minute=Model.SHIFT_LENGTH

func screens() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	game.shell.launch(0,false)
	for frame in 3: await process_frame
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.model.s.business.chapters.erase("checks")
		ProgrammeUi.board(game)
		await press(game,L.t("I already know this: two questions"))
		for id in Checks.STAGES:
			ProgrammeUi.show_check(game,id)
			for index in 2: await press(game,Checks.sheet(id).questions[index].options[option(id,index,2)].text[locale])
			check(L.f("Score %d of %d · %s",[4,4,L.t("passed")]) in game.report_text.text,"%s: the %s result is on screen" % [locale,id])
		ProgrammeUi.board(game)
		check(L.t("The final challenge is open: five decisions in a business you have not run.") in game.report_text.text,locale+": the board says the final is open")
		await press(game,L.t("Take the final challenge"))
		for index in 5: await press(game,Checks.sheet(Checks.FINAL).questions[index].options[option(Checks.FINAL,index,2 if index>0 else 0)].text[locale])
		await press(game,L.t("See your account"))
		for text in ["From your recorded shifts and answers. It is not a qualification.","WHAT WAS HARD AT FIRST","WHAT YOU NOW HANDLE, AND THE EVIDENCE","WHAT TO PRACTISE NEXT"]:
			check(L.t(text) in game.report_text.text,"%s: the account shows %s" % [locale,text])
			if locale=="es": check(L.t(text)!=text,"Spanish for "+text)
		for text in ["Start another business","Experiment in free play","Keep running this business","Try the final challenge again"]: link(game,L.t(text))
		await press(game,L.f("Practise this stage: %s",[L.t("One order to its customer")]))
		check(L.dynamic(str(Cases.cases()[Checks.sheet("order").practice].title)) in game.report_text.text,locale+": practice opens the case file")
	L.select_locale("en")
	game.model.s.business.chapters.checks.erase(Checks.FINAL)
	finish_recovery(game.model)
	check(game.model.business_goal_met(),"fixture: the district recovery is delivered")
	game.report_dialogs.append_campaign_results([] as Array[String])
	link(game,"Take the final challenge")
	ProgrammeUi.show_account(game)
	await press(game,"Experiment in free play")
	check(game.model.is_campaign(),"free play asks before it replaces the business")
	game.queue_free()
	await process_frame

func run() -> void:
	content()
	rules()
	await screens()
	if failures.is_empty(): print("PASS: programme checks %d checks." % checks)
	quit(1 if not failures.is_empty() else 0)
