extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
var failures: int=0

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures+=1
		printerr(message)

func _initialize() -> void:
	var evidence=Model.new()
	evidence.start_business(1)
	var sample={"id":0,"spec":2,"setup_checked":false}
	expect(evidence.fit_failure_cause(sample)=="Unverified complex setup","Setup cause should be distinct.")
	sample.setup_checked=true
	expect(not evidence.fit_failure(sample),"Verified setup should pass on healthy tooling.")
	sample.worn_tooling=true
	expect(evidence.fit_failure_cause(sample)=="Worn Assembly tooling","Setup verification should not conceal worn tooling.")
	var reference=Model.new()
	reference.start_business(1)
	reference.s.business.contract="Custom"
	reference.configure_contract(0)
	var held=reference.copy_model()
	held.toggle_release_pause()
	held.tick()
	expect(held.s.released==0,"Manual release pause did not prevent new orders from starting.")
	held.toggle_quality_hold()
	held.toggle_release_pause()
	held.review_quality_hold()
	held.toggle_quality_hold()
	expect(held.s.quality_hold,"An active review allowed the hold to be lifted.")
	for step in range(Model.QUALITY_REVIEW_TIME):
		held.tick()
	expect(held.s.quality_standard and held.s.released==0,"Review failed to complete with release blocked.")
	held.toggle_quality_hold()
	held.tick()
	expect(held.s.released>0,"Release did not resume after containment.")
	while not held.shift_ended(): held.tick()
	while not reference.shift_ended(): reference.tick()
	expect(held.s.business.defects==0,"A setup verified by review produced a fit defect.")
	expect(reference.s.business.defects>0,"The reference timeline did not produce fit defects.")
	expect(held.validate_state() and reference.validate_state(),"Quality actions broke simulation invariants.")
	var delegated=Model.new()
	delegated.start_business(1)
	delegated.s.business.lead=2
	delegated.toggle_lead_authority()
	delegated.s.business.defects=1
	delegated.escalate_fit_failures()
	expect(not delegated.s.get("quality_hold",false),"The lead acted before the threshold.")
	delegated.s.business.defects=2
	delegated.escalate_fit_failures()
	expect(delegated.release_paused() and delegated.s.business.lead_decision.contains("Ren"),"Lead failed to contain and explain repeated failures.")
	delegated.toggle_quality_hold()
	expect(not delegated.release_paused(),"Owner could not override the delegated hold.")
	var friday=Model.new()
	friday.start_friday()
	friday.toggle_quality_hold()
	var initial_released: int=friday.s.released
	for step in range(60):
		friday.tick()
		expect(friday.s.released==initial_released,"Friday Rush release bypassed the hold.")
	expect(friday.s.stations[1].busy<0,"An assigned batch did not clear Assembly under containment.")
	for job in friday.s.jobs:
		if job.stage==1 and job.status=="Waiting":
			expect(friday.reason(job).contains("held"),"A held batch has no containment explanation.")
	var authority=Model.new()
	authority.start_business(1)
	assert(authority.set_station_stop_work(1,true).contains("Appoint"))
	authority.s.business.lead=2
	authority.s.business.lead_authority=true
	assert(authority.set_station_stop_work(1,true).contains("stopped work"))
	assert(not authority.station_available(authority.s.stations[1]))
	assert(authority.copy_model().validate_state())
	assert(authority.set_station_stop_work(1,false).contains("cleared"))
	assert(authority.station_available(authority.s.stations[1]))
	print("Quality containment: %d failures." % failures)
	if failures==0: print("PASS: quality containment — setup and worn-tooling causes stay distinct, a manual release pause and active review hold new work, release resumes after containment with no further fit defects, a lead contains repeated failures and the owner can override, and Friday Rush cannot bypass the hold.")
	quit(1 if failures else 0)

