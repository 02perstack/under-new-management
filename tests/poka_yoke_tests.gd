extends "res://tests/test_case.gd"
## ACC-350 mistake-proofing (poka-yoke, #241). Reference counts were computed OUTSIDE Godot by a Python port of
## draws.gd (FNV-1a + two 32-bit mix rounds) over seed 7 and 200 jobs, then pinned here. Per step (errors / device outcome):
##   bracket 6%: 11 errors; interlock 10 prevented, 1 escaped, 12 false rejects; sensor 8 detected, 3 escaped, 5 false rejects
##   gasket  4%:  9 errors; interlock 9 prevented, 12 false rejects; sensor 8 detected, 1 escaped
##   fastener 3%: 5 errors; interlock 5 prevented; sensor 5 detected
## Bypass (bracket interlock, bypass_after 3): false rejects at jobs 33, 35, 45 -> bypassed after job 45; the bracket step then
## prevents 1 and lets 10 escape, all while bypassed. Full-ledger totals (bypass included) come from the same Python port:
## bare 25 errors/25 escaped; bracket interlock 1 prevented, 24 escaped (10 bypassed), 3 false rejects; three sensors 15 detected,
## 10 escaped (8 bypassed), 13 false rejects, 52 min lost, 150 rework min, 2 bypasses. Challenge (gasket interlock, 12 good + 8 wrong): 2 false rejects, 0 false accepts.
const Model=preload("res://game/sim/simulation.gd")
const P=preload("res://game/sim/poka_yoke.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")
const N=200

func fresh(cash: int=2000):
	var model=Model.new()
	model.start_business(1)
	check(P.configure(model,{"seed":7}).is_empty(),"poka-yoke configures with a seed")
	set_cash(model,cash)
	return model

func step(id: String) -> Dictionary:
	for row in P.default_steps():
		if row.id==id: return row
	return {}

func pair(id: String, type: String) -> Dictionary:
	return P.compare(7,step(id),P.DEVICES[type],N)

func run_jobs(model, count: int) -> void:
	for j in count: P.on_complete(model,{"id":j})

func run() -> void:
	var plain=Model.new()
	plain.start_business(1)
	check(P.on_complete(plain,{"id":0})=="" and not plain.s.has(P.KEY) and P.valid_state(plain.s),"absent section: no draws and old saves valid")
	# Paired fair test on the same luck: errors are identical with and without a device.
	var expected={"bracket":{"interlock":[11,10,0,1,12],"sensor":[11,0,8,3,5]},"gasket":{"interlock":[9,9,0,0,12],"sensor":[9,0,8,1,7]},"fastener":{"interlock":[5,5,0,0,12],"sensor":[5,0,5,0,3]}}
	for id in expected:
		for type in expected[id]:
			var r: Dictionary=pair(id,type)
			var e: Array=expected[id][type]
			check(r.without.errors==e[0] and r.with.errors==e[0] and r.without.escaped==e[0],"%s/%s: same %d errors with and without, all escape unprotected" % [id,type,e[0]])
			check(r.with.prevented==e[1] and r.with.detected==e[2] and r.with.escaped==e[3] and r.with.false_rejects==e[4],"%s/%s: %s" % [id,type,str(r.with)])
	# Prevention vs detection: the interlock beats the sensor on escapes but its nuisance rate is higher.
	check(pair("bracket","interlock").with.escaped<pair("bracket","sensor").with.escaped and pair("bracket","interlock").with.false_rejects>pair("bracket","sensor").with.false_rejects,"prevention escapes fewer errors and false-rejects more than detection")
	# Ledger through the hook: unprotected run, then with a device on identical luck.
	var bare=fresh()
	run_jobs(bare,N)
	var l: Dictionary=bare.s.poka_yoke.ledger
	check(int(l.opportunities)==600 and int(l.errors)==25 and int(l.escaped)==25 and int(l.prevented)==0 and int(l.device_cost)==0,"no device: 25 errors all escape: "+str(l))
	var guarded=fresh()
	for id in ["bracket","gasket","fastener"]: check(P.install(guarded,id,"sensor").is_empty(),"fit sensor at "+id)
	run_jobs(guarded,N)
	l=guarded.s.poka_yoke.ledger
	check(int(l.errors)==25 and int(l.detected)==15 and int(l.escaped)==10 and int(l.escaped_bypassed)==8 and int(l.rework_minutes)==150 and int(l.false_rejects)==13 and int(l.lost_minutes)==52 and int(l.bypasses)==2 and int(l.device_cost)==450 and int(guarded.s.cash)==1550,"three sensors, same 25 errors: 15 detected, 10 escaped (8 after two bypasses, the per-step pure counts above ignore bypass), cost 450: "+str(l))
	# A correct part earns no bonus: with every error rate at zero a device only costs money.
	var calm=fresh()
	for row in calm.s.poka_yoke.steps: row.rate_pct=0
	P.install(calm,"bracket","interlock")
	run_jobs(calm,N)
	check(int(calm.s.poka_yoke.ledger.errors)==0 and int(calm.s.poka_yoke.ledger.escaped)==0 and int(calm.s.poka_yoke.ledger.prevented)==0 and int(calm.s.poka_yoke.ledger.false_rejects)>0 and int(calm.s.cash)==1600,"no errors: no benefit, only cost and false-reject minutes")
	# Bypass / exploit: nuisance stops lead to a recorded bypass; a bypassed device protects nothing; reinstating costs crew time.
	var nuisance=fresh()
	P.install(nuisance,"bracket","interlock")
	run_jobs(nuisance,N)
	var device: Dictionary=nuisance.s.poka_yoke.devices[0]
	l=nuisance.s.poka_yoke.ledger
	check(int(device.bypassed_at)==0 and int(l.bypasses)==1 and int(l.prevented)==1 and int(l.escaped)==24 and int(l.escaped_bypassed)==10 and int(l.false_rejects)==3,"workers bypass after 3 false rejects; 10 of 24 escapes happen while bypassed (14 are the unprotected steps), recorded: "+str(l))
	check(P.assessment(nuisance.s).steps==[true,false,false] and not P.assessment(nuisance.s).passed and P.page_lines(nuisance.s).any(func(t): return t.contains("BYPASSED")),"the bypass shows in the assessment and screen, not hidden")
	check(P.reinstate(nuisance,"gasket")!="" and P.reinstate(nuisance,"bracket")=="" and int(device.bypassed_at)==-1 and int(l.crew_minutes)==15 and int(device.strikes)==0,"reinstating clears the bypass for 15 crew minutes")
	# Exploit and refusal cases.
	var poor=fresh(100)
	check(P.install(poor,"bracket","interlock").contains("Insufficient") and P.device_of(poor.s.poka_yoke,"bracket").is_empty() and int(poor.s.cash)==100,"an unaffordable device is refused and costs nothing")
	check(P.install(poor,"bracket","sensor")!="" and P.install(poor,"nope","sensor")!="" and P.install(poor,"gasket","magic")!="","second device, unknown step and unknown device are refused")
	check(P.challenge(poor,"gasket")!="" and P.reinstate(poor,"bracket")!="","challenge needs a device; an unbypassed device cannot be reinstated")
	# Challenge evidence (12 good, 8 wrong).
	var tested=fresh()
	P.install(tested,"gasket","interlock")
	check(P.challenge(tested,"gasket").is_empty(),"challenge runs")
	check(tested.s.poka_yoke.devices[0].challenge=={"valid":12,"false_reject":2,"wrong":8,"false_accept":0},"challenge: 2 of 12 good rejected, 0 of 8 wrong accepted: "+str(tested.s.poka_yoke.devices[0].challenge))
	# Hook through the real completion path: bracket always errs, sensor detects jobs 0 and 1 and misses 2 (Python reference).
	var real=fresh()
	for row in real.s.poka_yoke.steps: row.rate_pct=100 if row.id=="bracket" else 0
	P.install(real,"bracket","sensor")
	var jobs: Array=real.s.jobs
	check(jobs.size()>=3,"fixture has three orders")
	for j in 3:
		jobs[j].route_index=jobs[j].route.size()-1 # last operation of its route
		real.finish_station_batch(0,jobs[j])
	check(jobs[0].get("reworked",false) and jobs[1].get("reworked",false) and not jobs[2].get("reworked",false) and int(real.s.poka_yoke.ledger.detected)==2 and int(real.s.poka_yoke.ledger.escaped)==1,"finish_station_batch sends detected errors to rework and lets the missed one escape")
	# Save and reload.
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(nuisance.s)))
	check(Save.check_state(restored),"save check")
	check(P.valid_state(restored),"restored valid")
	check(nuisance.validate_state(),"live valid: "+Model.broken_system(nuisance.s))
	check( str(P.assessment(restored).steps)==str(P.assessment(nuisance.s).steps) and int(P.assessment(restored).escaped)==24,"mistake-proofing survives a save round trip")
	var broken: Dictionary=restored.duplicate(true)
	broken.poka_yoke.devices[0].type="magic"
	check(not P.valid_state(broken) and Model.broken_system(broken)=="mistake-proofing","a bad device is reported by name")
	await integration()
	if failures.is_empty():
		print("PASS: poka yoke %d checks: ACC-350 externally computed keyed draws, paired luck, bypass record, challenge, save round trip and screen." % checks)
		quit(0)
	else:
		for message in failures: printerr(message)
		print("FAIL: %d of %d poka yoke checks failed." % [failures.size(),checks])
		quit(1)

func integration() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Poka-yoke bench"
	data.run_minutes=2400
	data.poka_yoke={"seed":7}
	var error: String=game.start_workplace_case(JSON.stringify(data))
	check(error.is_empty(),"scenario loads: "+error)
	if not error.is_empty(): return
	if game.shell.is_open(): game.shell.enter_session()
	for frame in 3: await process_frame
	check(P.install(game.model,"bracket","interlock").is_empty(),"screen model accepts a device")
	game.operations_desk.show_quality()
	check(game.report_text.text.contains("MISTAKE-PROOFING") and game.report_text.text.contains("Keyed interlock") and game.report_text.text.contains("Process 2 of 3"),"the screen shows the measured evidence and process score")
	game.queue_free()
	for frame in 2: await process_frame
