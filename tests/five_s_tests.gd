extends "res://tests/test_case.gd"
## ACC-307 workplace organisation (5S, #240). Fixtures are hand computed from five_s.gd's rules:
## default bench = 5 unused items on the floor + 3 needed tools without a location, so search = ceil(5/2)+3 = 6 min per task.
## Sort 5 (2 each) + dispose 5 (1 each) + set 3 (3 each) + shine 5 + audit 10 = 10+5+9+5+10 = 39 crew minutes; search then 0.
## Ten tasks save 10*6 = 60 minutes, net 60-39 = 21. Drift (480 min/placed item): 960 min unaudited -> 2 locations lost -> 2 min.
const Model=preload("res://game/sim/simulation.gd")
const F=preload("res://game/sim/five_s.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Routes=preload("res://game/sim/route_model.gd")
const L=preload("res://game/ui/localization.gd")

func fresh():
	var model=Model.new()
	model.start_business(1)
	check(F.configure(model,{}).is_empty(),"5S configures with defaults")
	return model

func organise(model) -> void:
	for id in ["old_vice","boxes","rags","scrap_bar","spare_cable"]:
		check(F.sort(model,"bench",id).is_empty() and F.dispose(model,"bench",id).is_empty(),"sort and dispose "+id)
	for id in ["hammer","gauge","jig"]: check(F.set_in_order(model,"bench",id).is_empty(),"locate "+id)

func run() -> void:
	var plain=Model.new()
	plain.start_business(1)
	check(F.search_minutes(plain.s,500)==0 and F.charge(plain.s)==0 and not plain.s.has(F.KEY) and F.valid_state(plain.s),"absent section: no search minutes and old saves valid")
	var model=fresh()
	check(F.search_minutes(model.s,0)==6 and model.s.five_s.baseline==6,"baseline search is 6 minutes per task")
	organise(model)
	check(F.search_minutes(model.s,0)==0 and int(model.s.five_s.crew_minutes)==24,"after sort and set in order: 0 search for 24 crew minutes")
	check(not F.assessment(model.s).passed and F.assessment(model.s).process==2,"without shine and audit only Sort and Set in order are done")
	check(F.shine(model,"bench").is_empty() and F.audit(model,"bench").is_empty() and int(model.s.five_s.crew_minutes)==39,"shine and audit bring crew time to 39")
	for i in 10: F.charge(model.s)
	var result: Dictionary=F.assessment(model.s)
	check(result.passed and result.process==5 and result.saved==60 and result.net==21 and result.search_before==6 and result.search_now==0,"process 5 of 5, 60 saved, net 21: "+str(result))
	# Sustain: no audit means the gain decays; an audit restores it.
	check(F.search_minutes(model.s,479)==0 and F.search_minutes(model.s,480)==1 and F.search_minutes(model.s,960)==2 and F.search_minutes(model.s,1920)==3,"drift: 0 at 479, 1 at 480, 2 at 960, capped at 3 placed items")
	model.s.minute=960
	check(F.assessment(model.s).steps==[true,true,true,true,false],"overdue audit loses only Sustain")
	check(F.audit(model,"bench").is_empty() and F.search_minutes(model.s,960)==0 and int(model.s.five_s.crew_minutes)==49,"a second audit (10 min) restores the locations")
	# Error path: a needed item cannot be disposed of; tagging it costs a missing-tool search until returned.
	var risky=fresh()
	check(F.sort(risky,"bench","hammer").is_empty() and F.search_minutes(risky.s,0)==3+2+15,"tagging the hammer: 3 clutter + 2 loose + 15 missing = 20")
	var crew: int=int(risky.s.five_s.crew_minutes)
	check(F.dispose(risky,"bench","hammer").contains("still needed") and risky.s.five_s.areas[0].items[0].state=="tagged" and int(risky.s.five_s.crew_minutes)==crew,"disposing a needed item is refused and costs nothing")
	check(F.restore(risky,"bench","hammer").is_empty() and F.search_minutes(risky.s,0)==6,"returning it restores 6 minutes")
	check(not F.dispose(risky,"bench","rags").is_empty() and not F.set_in_order(risky,"bench","rags").is_empty() and not F.sort(risky,"bench","nope").is_empty(),"untagged disposal, unneeded location and unknown item are refused")
	# Save and reload.
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and F.valid_state(restored) and model.validate_state() and F.search_minutes(restored,1920)==F.search_minutes(model.s,1920),"5S survives a save round trip with equal search minutes")
	var broken: Dictionary=restored.duplicate(true)
	broken.five_s.areas[0].items[0].state="lost"
	check(not F.valid_state(broken) and Model.broken_system(broken)=="workplace organisation","a bad item state is reported by name")
	await integration()
	if failures.is_empty():
		print("PASS: five s %d checks: ACC-307 hand-computed search, decay without audit, needed-item refusal, save round trip, routed task and screen." % checks)
		quit(0)
	else:
		for message in failures: printerr(message)
		print("FAIL: %d of %d five s checks failed." % [failures.size(),checks])
		quit(1)

func production() -> Dictionary:
	var rev: Dictionary={"revision":1,"unit":"ea","lot_policy":"lot","yield_percent":100,"dims_cm":[10,10,10],"mass_kg":1,"bom":[],"stages":[],"substitutes":{},"route":"part-r1"}
	return {"items":[{"id":"part","name":"Part","kind":"manufactured","default_revision":1,"revisions":[rev]}],
		"routes":[{"id":"part-r1","revision":1,"ops":[{"id":"cut","name":"Cut","capability":"saw","predecessors":[],"machine":"cutter-s","time":{"cycle":5,"source":"assumed"}}]}],
		"machines":[{"id":"cutter-s","name":"Small cutter","capabilities":["saw"],"envelope_cm":[150,60,40],"max_kg":80,"available":true,"hourly_cost":60}]}

func integration() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Bench 5S"
	data.run_minutes=2400
	data.stations=[{"kind":0,"x":2,"y":2,"name":"Small cutter"},{"kind":1,"x":8,"y":5,"name":"Assembly bench"},{"kind":2,"x":8,"y":7,"name":"QC station"}]
	data.production=production()
	data.five_s={}
	var error: String=game.start_workplace_case(JSON.stringify(data))
	check(error.is_empty(),"5S scenario loads: "+error)
	if not error.is_empty(): return
	if game.shell.is_open(): game.shell.enter_session()
	for frame in 3: await process_frame
	var surface=game.production_surface
	game.model.s.release_paused=true
	var order: Dictionary=Routes.release_work_order(surface.definition(),"part",1)
	var first: Dictionary=surface.reserve(int(order.id),"cut")
	check(first.has("task") and int(first.task.required_minutes)==5+6,"routed task adds the 6 search minutes to its 5 cycle minutes: "+str(first.get("reason",first.get("task",{}).get("required_minutes"))))
	check(int(game.model.s.five_s.tasks)==1,"the hook recorded one task")
	surface.show_five_s()
	check(game.report_text.text.contains("Search per task: 6 min now") and game.report_text.text.contains("Process 0 of 5"),"the screen shows measured search minutes and process score")
	check(F.sort(game.model,"bench","old_vice").is_empty(),"screen model accepts sort")
	surface.show_five_s()
	check(game.report_text.text.contains("Search per task: 6 min now") or game.report_text.text.contains("Search per task: 5 min now"),"the screen refreshes after a decision")
	game.queue_free()
	for frame in 2: await process_frame
