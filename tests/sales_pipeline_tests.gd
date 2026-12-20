extends "res://tests/test_case.gd"
## #1272 (ACC-3502): limited sales time, keyed conversion, expiry, save and load, no revenue from a lost enquiry.
const Model=preload("res://game/sim/simulation.gd")
const Pipeline=preload("res://game/sim/sales_pipeline.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const L=preload("res://game/ui/localization.gd")

func business():
	var model=Model.new()
	model.start_business(1,1)
	return model

func run() -> void:
	L.select_locale("en")
	time_and_conversion()
	expiry()
	await page()
	L.select_locale("en")
	if failures.is_empty(): print("PASS: sales pipeline %d checks: ACC-3502" % checks)
	quit(0 if failures.is_empty() else 1)

func said(message: String) -> String:
	L.select_locale("es")
	check(L.untranslated_parts(message).is_empty(),"Spanish: %s" % str(L.untranslated_parts(message)))
	L.select_locale("en")
	return message

func time_and_conversion() -> void:
	var model=business()
	check(not model.s.business.has("pipeline"),"no pipeline before the page is used")
	var book: Dictionary=Pipeline.open(model)
	check(book.enquiries.size()==2 and Pipeline.minutes_left(book)==60,"two enquiries and a full hour")
	var twin=business()
	check(Pipeline.open(twin).enquiries==book.enquiries,"keyed draws repeat")
	for enquiry in book.enquiries: said(Pipeline.follow_up(model,enquiry.id))
	check(said(Pipeline.follow_up(model,0)).contains("already"),"one follow-up per enquiry per shift")
	said(Pipeline.search(model))
	check(Pipeline.minutes_left(book)==20 and said(Pipeline.search(model)).contains("Not enough"),"time is limited")
	said(Pipeline.time_line(book))
	said(Pipeline.load_line(model))
	var first: Dictionary=book.enquiries[0]
	said(Pipeline.enquiry_line(model,first))
	check(said(Pipeline.accept(model,first.id)).contains("Only an offer"),"not yet an offer")
	first.stage=Pipeline.OFFER
	var light: int=Pipeline.constraint(model,[]).percent
	check(said(Pipeline.accept(model,first.id)).contains("Accepted"),"an offer can be accepted")
	check(Pipeline.constraint(model,[first]).percent>light,"won work loads the constraint")
	check(model.validate_state(),"valid: %s" % model.state_problem())
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(preload("res://game/sim/save_validation.gd").check_state(saved) and saved.business.pipeline.enquiries.size()==book.enquiries.size(),"save and load keeps the pipeline")
	var loaded=Model.new()
	loaded.s=saved
	var jobs: int=loaded.s.jobs.size()
	Pipeline.next_shift(loaded)
	var job: Dictionary=loaded.s.jobs.back()
	check(loaded.s.jobs.size()==jobs+1 and job.customer==first.name and job.price==first.price,"a won offer becomes one order")
	check(Pipeline.minutes_left(loaded.s.business.pipeline)==60,"sales time returns")

func expiry() -> void:
	var model=business()
	var book: Dictionary=Pipeline.open(model)
	var revenue: int=Ledger.balance(model,"revenue")
	var jobs: int=model.s.jobs.size()
	Pipeline.next_shift(model)
	check(book.enquiries.size()==2,"one neglected shift is not yet lost")
	Pipeline.next_shift(model)
	check(book.enquiries.is_empty() and book.lost==2,"two neglected shifts lose the enquiry")
	check(model.s.jobs.size()==jobs and Ledger.balance(model,"revenue")==revenue,"a lost enquiry posts no revenue")
	said(model.s.events[0])

func page() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	await process_frame
	preload("res://game/ui/pipeline_page.gd").open(game)
	await process_frame
	var found: Array=game.find_children("*","Button",true,false).filter(func(b): return b.text=="Find new enquiries (30m)")
	check(found.size()==1,"the page opens")
	if found.is_empty(): return
	found[0].pressed.emit()
	check(game.model.s.business.pipeline.search==30,"the button spends sales time")
