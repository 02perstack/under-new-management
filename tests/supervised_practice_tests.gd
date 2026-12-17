extends SceneTree

const Painter=preload("res://game/render/floor_painter.gd")
const Model=preload("res://game/sim/simulation.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const People=preload("res://game/sim/people.gd")

func _initialize() -> void:
	verify_pair()
	verify_shift_change()
	verify_paid_and_legacy_courses()
	verify_sign_off_windows()
	print("Practice build 16A: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty():
		print("PASS: supervised practice calendars, qualification sign-off, shift carryover, and legacy saves; ACC-255 sign-off windows (%d checks)." % checks)
	quit(0 if failures.is_empty() else 1)

func verify_pair() -> void:
	var model=Model.new()
	model.s.release_paused=true
	var learner: Dictionary=model.s.workers[0]
	var original: Dictionary=model.s.workers[1]
	var alternate: Dictionary=model.s.workers[2]
	original.incident_absences=[[4,9]]
	learner.availability=[[0,13],[16,220]]
	var baseline=model.copy_model()
	assert(model.mentor_worker(0).contains("20m of Assembly practice"))
	assert(model.sign_off_worker(0,1).begins_with("Complete supervised practice"))
	check(Painter.practice_partner(model,0)==1 and Painter.practice_partner(model,1)==0,"selection works from either end")
	check(Painter.practice_partner(model,2)==-1,"unrelated worker has no partner")
	original.erase("practice_learner")
	check(Painter.practice_partner(model,0)==-1,"ignore a stale one-sided assignment")
	original.practice_learner=0
	original.trial_absence_until=1
	check(Painter.practice_partner(model,1)==-1,"hide an absent pair")
	original.erase("trial_absence_until")
	assert(Practice.is_active(learner) and Practice.is_active(original))
	assert(not model.available_for_assignment(learner,0) and not model.available_for_assignment(original,1))
	for minute in range(10): model.tick()
	assert(learner.training==15 and original.training==15)
	var restored_state=JSON.parse_string(JSON.stringify(model.s))
	assert(SaveValidation.check_state(restored_state))
	var invalid=model.s.duplicate(true)
	invalid.workers[1].training=1
	assert(not SaveValidation.check_state(invalid))
	invalid=model.s.duplicate(true)
	invalid.workers[0].practice.mentor="bad reference"
	assert(not SaveValidation.check_state(invalid))
	var replay=Model.new()
	replay.s=SaveValidation.normalize(restored_state)
	check(Painter.practice_partner(replay,0)==1 and Painter.practice_partner(replay,1)==0,"restored active pair is visible from either end")
	while model.s.minute<28:
		model.tick()
		replay.tick()
	check(Painter.practice_partner(model,0)==-1,"sign-off pending has no active partner")
	assert(Practice.ready(learner) and learner.skills==[0])
	assert(not Practice.is_active(original) and not original.has("practice_learner"))
	assert(model.s.workers==replay.s.workers)
	assert(model.s.training==0 and model.s.workers[0].practice.remaining==0)
	assert(model.train(0).begins_with("Sign off supervised practice"))
	assert(not baseline.s.workers[0].has("practice"))
	original.trial_absence_until=model.s.minute+5
	assert(Practice.eligible_signers(model,0)==[2])
	assert(model.sign_off_worker(0,3).contains("qualified"))
	assert(model.sign_off_worker(0,2).begins_with(alternate.name+" signed off"))
	assert(learner.skills==[0,1] and model.s.training==1 and not learner.has("practice"))
	assert(model.available_for_assignment(learner,1))
	assert(SaveValidation.check_state(model.s) and model.validate_state())

func verify_shift_change() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	model.s.minute=Model.SHIFT_LENGTH-5
	assert(model.mentor_worker(0).contains("practice"))
	for minute in range(5): model.tick()
	assert(model.s.workers[0].training==15 and model.shift_ended())
	assert(model.next_business_shift().begins_with("New shift started"))
	assert(model.s.workers[0].training==15 and model.s.workers[1].training==15)
	for minute in range(15): model.tick()
	assert(Practice.ready(model.s.workers[0]))
	assert(not 1 in model.s.workers[0].skills)
	assert(model.sign_off_worker(0,1).contains("signed off"))

func verify_paid_and_legacy_courses() -> void:
	var model=Model.new()
	model.s.release_paused=true
	assert(SaveValidation.check_state(model.s))
	assert(model.train(0).begins_with("Training started"))
	for minute in range(30): model.tick()
	assert(1 in model.s.workers[0].skills and not model.s.workers[0].has("practice"))
	var legacy=Model.new()
	legacy.s.release_paused=true
	var learner: Dictionary=legacy.s.workers[0]
	var mentor: Dictionary=legacy.s.workers[1]
	learner.merge({"task":"Training","train_kind":1,"training":1,"mentoring_partner":1},true)
	mentor.merge({"task":"Mentoring","train_kind":-2,"training":1,"mentoring_partner":0},true)
	assert(SaveValidation.check_state(legacy.s))
	legacy.tick()
	assert(1 in learner.skills and not learner.has("mentoring_partner") and not mentor.has("mentoring_partner"))

var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func history_texts(model) -> Array:
	return model.s.get("event_history",[]).map(func(event): return str(event.text))

## ACC-255, PX-046: allocate learner and assessor time, warn about conflicts and record
## completion or a missed window in the roster record and the shift history.
func verify_sign_off_windows() -> void:
	const Hud=preload("res://game/ui/hud_panels.gd")
	var model=Model.new()
	model.s.release_paused=true
	check(model.mentor_worker(0).contains("Assembly practice"),"Mara practises Assembly with Jules")
	var familiar=model.copy_model()
	familiar.s.crew_rapport={"0:1":4}
	check(Hud.practice_voice(familiar,0).contains("routine") and not Hud.practice_voice(model,0).contains("routine"),"familiarity requires recorded handovers")
	check(not Practice.schedule_sign_off(model,1,2,25).ok,"a worker without practice cannot be booked")
	check(not Practice.schedule_sign_off(model,0,3,25).ok,"Sam is not qualified to assess Assembly")
	check(not Practice.schedule_sign_off(model,0,2,-1).ok,"windows cannot start in the past")
	var early: Dictionary=Practice.schedule_sign_off(model,0,2,10)
	check(early.ok and early.warnings.size()==1 and early.warnings[0].contains("practice ends at minute 20"),"a window before practice ends warns: "+str(early.warnings))
	model.s.workers[2].incident_absences=[[30,40]]
	var clash: Dictionary=Practice.schedule_sign_off(model,0,2,25)
	check(clash.ok and clash.warnings.any(func(text): return text.contains("Ren (assessor) planned absence at minute 30")),"an assessor absence inside the window warns: "+str(clash.warnings))
	var booked: Dictionary=Practice.schedule_sign_off(model,0,2,22,6)
	check(booked.ok and booked.warnings.is_empty() and model.s.workers[0].sign_off_window.end==28,"a clear window is booked without warnings")
	check(People.absence_reason(model,model.s.workers[2],24)=="reserved: sign-off window","the window reserves the assessor's time for coverage planning")
	var missed=model.copy_model()
	while model.s.minute<23: model.tick()
	check(Practice.ready(model.s.workers[0]),"practice is complete")
	check(model.sign_off_worker(0,2).contains("signed off"),"Ren signs off inside the window")
	check(Hud.practice_voice(model,0).contains("when we agreed"),"recognise an honoured booking")
	var record: Dictionary=model.s.workers[0].sign_off_history.back()
	check(record.result=="completed" and record.in_window and record.assessor=="Ren" and not model.s.workers[0].has("sign_off_window"),"completion is recorded on the roster: "+str(record))
	check(history_texts(model).any(func(text): return text.contains("completed Assembly sign-off with Ren in the booked window")),"completion enters the shift history")
	while missed.s.minute<28: missed.tick()
	var lost: Dictionary=missed.s.workers[0].sign_off_history.back() if missed.s.workers[0].has("sign_off_history") else {}
	check(lost.get("result","")=="missed" and not missed.s.workers[0].has("sign_off_window") and Practice.ready(missed.s.workers[0]),"a window that passes is recorded as missed: "+str(lost))
	check(history_texts(missed).any(func(text): return text.contains("missed the Assembly sign-off window 22m–28m with Ren")),"the missed window enters the shift history")
	var before:=hash(missed.s)
	var voice:=Hud.practice_voice(missed,0)
	check(voice.contains("missed") and voice.contains("Ren") and voice.contains("Who can check"),"recall a miss and request review")
	check(before==hash(missed.s),"conversation leaves the booking untouched")
	check(Practice.schedule_sign_off(missed,0,1,40).ok,"another window can be booked after a miss")
	var restored:=Model.new()
	restored.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(missed.s)))
	var next:=Hud.practice_voice(restored,0)
	while restored.s.minute<50: restored.tick()
	check(Hud.practice_voice(restored,0).contains("twice"),"a second missed commitment changes the conversation")
	check(next.contains("Ren") and next.contains("40") and not next.contains("Who can check"),"remember both the miss and replacement after loading")
	check(SaveValidation.check_state(missed.s) and SaveValidation.check_state(model.s),"windows and history are valid in saves")
	for crafted in [["assessor",0],["kind",2],["end",200]]:
		var bad: Dictionary=missed.s.duplicate(true)
		bad.workers[0].sign_off_window[crafted[0]]=crafted[1]
		check(not SaveValidation.check_state(bad),"a crafted window %s is rejected" % crafted[0])
	var forged: Dictionary=model.s.duplicate(true)
	forged.workers[0].sign_off_history[0].result="skipped"
	check(not SaveValidation.check_state(forged),"a crafted history result is rejected")
