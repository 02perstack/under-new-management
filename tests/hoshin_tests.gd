extends "res://tests/test_case.gd"
## ACC-351 strategy deployment (Hoshin Kanri, #245). Fixtures are hand computed, not Godot outputs.
## judge(): objective target 90 (higher is better), review minute 100, guardrail baseline FPY 95.
##   minute 50: reading 72 -> behind; reading 91 with FPY 95 -> on_track.   minute 100: 90 with FPY 96 -> met;
##   90 with FPY 90 -> unbalanced (the issue's 95 -> 90 trap: target reached, five points of quality lost);
##   72 -> missed; no data -> no_data. A lower-is-better objective (open incidents, target 0): 0 -> met, 1 -> missed.
## Model walk (throughput measure, baseline 0 on a fresh business): target 5, owner missing until assigned;
## catch-ball with Operations agrees 4 (lowered from 5, flagged); completed=4 at the review date -> met.
## Focus cap: default 3 open objectives, the fourth is refused until one closes.
const Model=preload("res://game/sim/simulation.gd")
const H=preload("res://game/sim/hoshin.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")

func fresh():
	var model=Model.new()
	model.start_business(1)
	check(H.configure(model,{}).is_empty(),"Hoshin configures with defaults")
	return model

func run() -> void:
	var plain=Model.new()
	plain.start_business(1)
	check(not plain.s.has(H.KEY) and H.valid_state(plain.s) and H.audit(plain.s).is_empty() and H.add(plain,"x","a","throughput",1,10)!="","absent section: nothing happens and old saves are valid")
	ambitions()
	var higher: Dictionary={"target":90,"review_at":100,"guard_baseline":95,"measure":"first_pass_yield"}
	check(H.judge(higher,72,true,95,true,50)=="behind" and H.judge(higher,91,true,95,true,50)=="on_track","before the date: behind or on track")
	check(H.judge(higher,90,true,96,true,100)=="met" and H.judge(higher,90,true,90,true,100)=="unbalanced" and H.judge(higher,72,true,95,true,100)=="missed" and H.judge(higher,100,false,95,true,100)=="no_data","at the date: met, unbalanced (guardrail 95 to 90), missed, no data")
	check(H.judge({"target":0,"review_at":10,"guard_baseline":-1,"measure":"open_incidents"},0,true,0,false,10)=="met" and H.judge({"target":0,"review_at":10,"guard_baseline":-1,"measure":"open_incidents"},1,true,0,false,10)=="missed","lower is better for open incidents")
	# Model walk.
	var model=fresh()
	check(H.add(model,"Ship more orders","","throughput",5,1000).is_empty(),"a draft without owner is accepted")
	check(H.review(model,"HK-001").contains("no owner") and model.s.hoshin.objectives[0].status=="active","review refuses an objective with no owner")
	check(H.audit(model.s)==["HK-001 has no owner","HK-001 has had no catch-ball"] and not H.assessment(model.s).passed and H.assessment(model.s).process==2,"audit flags no owner and no catch-ball; process 2 of 4 (measured, reviewed-nothing-overdue)")
	check(H.add(model,"Zero measure","Dana","",3,900).is_empty() and H.review(model,"HK-002").contains("no measure"),"a draft with no measure is flagged and refused review")
	check(H.add(model,"Third","Sam","throughput",2,900).is_empty() and H.add(model,"Fourth","Sam","throughput",2,900).contains("Focus"),"the fourth open objective is refused: focus cap 3")
	check(H.add(fresh(),"Too easy","Sam","throughput",0,900).contains("improve"),"a target already met earns nothing")
	check(H.assign(model,"HK-001","Dana","throughput").is_empty() and H.catchball(model,"HK-001","Operations",4,"Ops can commit to 4").is_empty() and model.s.hoshin.objectives[0].target==4,"owner assigned, catch-ball agrees 4")
	check(H.audit(model.s).has("HK-001 target was lowered from 5 to 4") and model.s.hoshin.objectives[0].history==[{"minute":0,"from":5,"to":4,"level":"Operations"}],"the lowered target is flagged and kept in history")
	check(H.catchball(model,"HK-001","Marketing",4,"x")!="" and H.catchball(model,"HK-001","Quality",0,"below baseline")!="","unknown level and a target not above the baseline 0 are refused")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(saved) and H.valid_state(saved) and model.validate_state() and H.audit(saved)==H.audit(model.s),"Hoshin survives a save round trip with the same audit")
	var broken: Dictionary=saved.duplicate(true)
	broken.hoshin.objectives[0].measure="vibes"
	check(not H.valid_state(broken) and Model.broken_system(broken)=="strategy deployment","an unknown measure is reported by name")
	broken=saved.duplicate(true)
	for i in 3: broken.hoshin.objectives[i%2].status="active"
	broken.hoshin.max_active=1
	check(not H.valid_state(broken),"more open objectives than the cap is rejected")
	check(H.review(model,"HK-001").contains("no action") and H.set_action(model,"HK-001"," ")!="" and H.set_action(model,"HK-001","x".repeat(121))!="","ACC-1100: no review without an action; blank and long actions are refused")
	check(H.set_action(model,"HK-001","Move the test bench beside Assembly").is_empty() and H.page_lines(model.s).has("    action: Move the test bench beside Assembly"),"ACC-1100: the action is recorded and shown")
	var acted: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(acted) and H.valid_state(acted),"ACC-1100: the action survives a save round trip")
	acted.hoshin.objectives[0].action=5
	check(not H.valid_state(acted),"ACC-1100: a crafted action is rejected")
	# Review: at the date with the target reached -> met; no data stays open; quality loss -> unbalanced.
	model.s.quality={"first_checks":10,"first_passes":9,"rework_minutes":0}
	model.s.hoshin.objectives[0].guard_baseline=90
	model.s.completed=4
	model.s.minute=500
	check(H.review(model,"HK-001").is_empty() and model.s.hoshin.objectives[0].status=="active" and model.s.hoshin.reviews[0].state=="on_track","before the date a reached target is on track, still open")
	model.s.minute=1000
	model.s.quality.first_passes=8
	check(H.review(model,"HK-001").is_empty() and model.s.hoshin.objectives[0].status=="unbalanced","delivery target reached but FPY 90 to 80: unbalanced, not met")
	var again=fresh()
	H.add(again,"Ship","Dana","throughput",5,1000)
	H.catchball(again,"HK-001","Operations",5,"Agreed")
	H.set_action(again,"HK-001","Release one order at a time")
	again.s.completed=5
	again.s.minute=1000
	check(H.review(again,"HK-001").is_empty() and again.s.hoshin.objectives[0].status=="met" and H.assessment(again.s).passed and H.assessment(again.s).counts.met==1,"completed 5 at the date with no quality loss: met, process 4 of 4")
	check(H.add(again,"Next","Dana","throughput",9,2000).is_empty() and H.add(again,"Next2","Dana","throughput",9,2000).is_empty(),"a closed objective frees its focus slot")
	var empty=fresh()
	H.add(empty,"Right first time","Dana","first_pass_yield",90,300)
	H.set_action(empty,"HK-001","Check the first part")
	empty.s.minute=300
	check(H.review(empty,"HK-001").is_empty() and empty.s.hoshin.reviews[0].state=="no_data" and empty.s.hoshin.objectives[0].status=="active","an empty denominator reads no_data and is never a success")
	await integration()
	if failures.is_empty():
		print("PASS: hoshin %d checks: ACC-351 hand-computed judgement, focus cap, owner and measure flags, lowered-target history, guardrail, save round trip and screen." % checks)
		quit(0)
	else:
		for message in failures: printerr(message)
		print("FAIL: %d of %d hoshin checks failed." % [failures.size(),checks])
		quit(1)

func integration() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Hoshin review"
	data.run_minutes=2400
	data.hoshin={}
	var error: String=game.start_workplace_case(JSON.stringify(data))
	check(error.is_empty(),"scenario loads: "+error)
	if not error.is_empty(): return
	if game.shell.is_open(): game.shell.enter_session()
	for frame in 3: await process_frame
	check(H.add(game.model,"Ship more orders","","throughput",5,500).is_empty(),"screen model accepts a draft")
	game.finance_surface.show_review()
	var text: String=game.report_text.text
	check(text.contains("STRATEGY DEPLOYMENT") and text.contains("HK-001") and text.contains("owner NONE") and text.contains("! HK-001 has no owner") and text.contains("Process 2 of 4"),"the review page shows the record, the owner flag and the process score")
	var typed: LineEdit=game.report_links.get_children().filter(func(n): return n is LineEdit and not n.is_queued_for_deletion())[0]
	typed.text="Move the test bench"
	for button in game.report_links.get_children():
		if button is Button and not button.is_queued_for_deletion() and button.text=="HK-001: record the action": button.pressed.emit()
	check(game.report_text.text.contains("action: Move the test bench"),"ACC-1100: the action is typed and recorded on the review page")
	game.queue_free()
	for frame in 2: await process_frame

## #1306: three ambitions reorder the bids and pick the review measures; two of them succeed on their own measures with the same accounting.
func ambitions() -> void:
	var volume=Model.new()
	volume.start_business(1,1,true)
	check(H.ambition(volume)=="" and H.ambition_review(volume).is_empty() and H.offer_order(volume)==[0,1],"no ambition: no review rows and the bids keep their order")
	check(H.choose_ambition(volume,"nope")!="Ambition set: x" and H.ambition(volume)=="" and H.choose_ambition(volume,"volume").begins_with("Ambition set"),"an unknown ambition is refused and a known one is set")
	var craft=Model.new()
	craft.start_business(1,1,true)
	H.choose_ambition(craft,"craft")
	check(H.offer_order(volume)==[0,1] and H.offer_order(craft)==[1,0],"the ambition decides which bid leads: "+str(H.offer_order(craft)))
	for model in [volume,craft]:
		for count in 90: model.tick()
	check(H.ambition_review(volume).map(func(row): return row.measure)==["throughput","schedule_attainment"] and H.ambition_review(craft).map(func(row): return row.measure)==["first_pass_yield","open_incidents"],"each ambition reads its own measures at review")
	var open_incidents: Dictionary=H.ambition_review(craft)[1]
	check(open_incidents.data and open_incidents.value==0 and H.ambition_review(volume)[0].data,"both succeed on their own measures")
	var first: Dictionary=volume.s.duplicate(true)
	var second: Dictionary=craft.s.duplicate(true)
	first.business.erase("ambition")
	second.business.erase("ambition")
	check(JSON.stringify(first)==JSON.stringify(second) and volume.s.cash==craft.s.cash,"the accounting is identical whichever ambition is held")
	var message: String=H.choose_ambition(craft,"people")
	check(message.contains("restarts") and H.shifts_held(craft)==0 and int(craft.s.business.ambition.changes)==1 and H.choose_ambition(craft,"people").begins_with("That is already"),"changing it says it restarts the count, once")
	check(Save.check_state(JSON.parse_string(JSON.stringify(craft.s))) and H.valid_state(JSON.parse_string(JSON.stringify(craft.s))),"the ambition survives a save round-trip")
	var bad: Dictionary=JSON.parse_string(JSON.stringify(craft.s))
	bad.business.ambition.id="glory"
	check(not H.valid_state(bad),"an unknown ambition in a save is rejected")
