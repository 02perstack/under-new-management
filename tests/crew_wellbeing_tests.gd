extends "res://tests/test_case.gd"
## HC-04, PX-048, PX-049, PX-058, MF-037: living crew and customer memory regression.

const Model=preload("res://game/sim/simulation.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Crew=preload("res://game/sim/people.gd")
const Culture=preload("res://game/sim/culture.gd")
const Save=preload("res://game/sim/save_validation.gd")

func run() -> void:
	career_and_trust()
	fatigue_accumulates_and_slows_work()
	breaks_and_overnight_recover()
	rapport_builds_and_speeds_handover()
	notice_retention_and_departure()
	kept_commitment_withdraws_notice()
	customer_memory_changes_quotes()
	friday_and_workplace_unchanged()
	self_breaks_and_difficulty_scaling()
	time_off_request_journey()
	improvement_idea_journey()
	neglect_is_recoverable_over_a_long_campaign()
	crafted_saves_are_rejected()
	needs_follow_the_roster_not_names()
	floor_walks_tie_to_operations()
	handling_duty_is_work()
	only_matching_action_serves_a_wish()
	await ui_surfaces_and_save_round_trip()
	if failures.is_empty():
		print("PASS: crew fatigue/speed, recovery, rapport handovers, morale reviews, notice, retention commitments, departure custody, replacement hiring, self-directed breaks, difficulty scaling, time-off requests, long-campaign recovery, crafted-save rejection, customer memory, save validation and Crew Clipboard UI; ACC-254 floor walks tied to the current operation; ACC-1383 handling duty tires and holds departure; ACC-1386 a wish is served only by the matching action.")
	quit(1 if not failures.is_empty() else 0)

func business() -> Model:
	var model=Model.new()
	model.start_business(1)
	return model

func career_and_trust() -> void:
	const Panels=preload("res://game/ui/session_panels.gd")
	const Portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait
	var model=business()
	model.s.release_paused=true
	var worker: Dictionary=model.s.workers[0]
	var mentor: Dictionary=model.s.workers[1]
	var original:=hash(model.s)
	var voices: Dictionary={}
	for person in model.s.workers: voices[Panels.employee_voice(model,person)]=true
	check(voices.size()==4 and hash(model.s)==original,"four priorities are readable before the first tick without changing state")
	Wellbeing.ensure(model)
	check(not worker.wellbeing.has("career") and Save.check_state(model.s),"legacy employees need no history")
	model.mentor_worker(0)
	for i in 20: model.tick()
	check(mentor.wellbeing.get("career",[]).any(func(e): return e.event=="coached" and e.peer==0),"mentor remembers completed practice")
	check(not worker.wellbeing.has("career"),"practice alone never awards a skill")
	check(model.sign_off_worker(0,1).contains("signed off"),"qualified assessor signs off")
	var state: Dictionary=worker.wellbeing
	check(state.get("career",[]).any(func(e): return e.event=="qualified" and e.kind==1),"sign-off records the qualification")
	for i in 20: Wellbeing.remember(model,worker,"partner",-1,1)
	check(state.career.size()==1+Wellbeing.RECENT_LIMIT and state.career[0].event=="qualified","milestones survive turnover")
	var saved=JSON.parse_string(JSON.stringify(model.s))
	check(Save.check_state(saved),"career records survive JSON")
	var replay=business()
	replay.s=Save.normalize(saved)
	check(replay.s.workers[0].wellbeing.career==state.career,"career survives reload")
	for bad in [{"event":"forged"},{"peer":0},{"peer":999},{"shift":99},{"kind":0},{"extra":1}]:
		var invalid=model.s.duplicate(true)
		invalid.workers[0].wellbeing.career.back().merge(bad,true)
		check(not Save.check_state(invalid),"reject corrupted history "+str(bad))
	state.request={"status":"pending","shift":1,"text":"appointment","start":2,"end":12}
	state.morale=15
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	check(Wellbeing.last_decision(state)=="ignored" and state.has("notice"),"missed request is remembered")
	check(Portrait.mood_for(worker)==-2,"notice takes precedence over a smile")
	var before: int=state.morale
	Wellbeing.retention_talk(model,0,"rest")
	check(state.morale==before and state.notice.get("deferred",false),"an unanswered request requires action before reassurance")
	check(Save.check_state(model.s),"pending agreement survives validation")
	var broken=model.copy_model()
	var other: Dictionary=broken.s.workers[0].wellbeing
	other.fatigue=700
	Wellbeing.close_shift(broken)
	check(Wellbeing.last_decision(other)=="broken" and other.has("notice"),"broken promise is not rewarded")
	model.s.release_paused=true
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	check(Wellbeing.last_decision(state)=="kept" and not state.has("notice") and state.morale>before,"delivered relief repairs trust")
	check(Panels.employee_voice(model,worker).contains("stayed"),"employee acknowledges the decision")
	check(Save.check_state(model.s),"multi-shift record remains loadable")


func fatigue_accumulates_and_slows_work() -> void:
	var model=business()
	for minute in 120: model.tick()
	var busiest: int=0
	for worker in model.s.workers:
		check(worker.has("wellbeing"),"wellbeing initialised for "+worker.name)
		busiest=maxi(busiest,int(worker.wellbeing.fatigue))
	check(busiest>0,"working crew accumulates fatigue in two hours (max %d)" % busiest)
	check(Save.check_state(model.s),"state with wellbeing validates")
	# Controlled fixture: an operator who is already tired takes measurably longer.
	var fresh=business()
	var tired=fresh.copy_model()
	for worker in tired.s.workers: worker.wellbeing={"fatigue":650,"morale":65,"ambition":"steady","served":false,"unserved_shifts":0}
	for worker in fresh.s.workers: worker.wellbeing={"fatigue":0,"morale":65,"ambition":"steady","served":false,"unserved_shifts":0}
	for minute in 60:
		fresh.tick()
		tired.tick()
	var traced: bool=false
	for job in tired.s.jobs:
		for line in job.get("trace",[]):
			if str(line).contains("fatigue 6") and str(line).contains("+"): traced=true
	check(traced,"fatigue penalty is traced on the order")
	check(tired.on_time()<=fresh.on_time() and tired.s.completed<=fresh.s.completed,"tired crew never outperforms fresh crew in the same opening")
	check(Wellbeing.fatigue_penalty_percent(650)==15 and Wellbeing.fatigue_penalty_percent(850)==30 and Wellbeing.fatigue_penalty_percent(100)==0,"penalty thresholds")

func breaks_and_overnight_recover() -> void:
	var model=business()
	model.tick()
	var index: int=-1
	for i in model.s.workers.size():
		if model.s.workers[i].job<0 and model.s.workers[i].training==0:
			index=i
			break
	check(index>=0,"an available worker for a break")
	if index<0: return
	model.s.workers[index].wellbeing.fatigue=500
	check(Crew.start_break(model,index).contains("break"),"break starts")
	for minute in 5: model.tick()
	check(int(model.s.workers[index].wellbeing.fatigue)<=500-5*Wellbeing.FATIGUE_BREAK_RECOVERY+Wellbeing.FATIGUE_WORK,"break recovers fatigue")
	while not model.shift_ended(): model.tick()
	for worker in model.s.workers: worker.wellbeing.fatigue=900
	model.next_business_shift()
	for worker in model.s.workers:
		check(int(worker.wellbeing.fatigue)==900-Wellbeing.OVERNIGHT_RECOVERY,"overnight recovery for "+worker.name)

func rapport_builds_and_speeds_handover() -> void:
	var model=business()
	while not model.shift_ended(): model.tick()
	var records: Dictionary=model.s.get("crew_rapport",{})
	check(not records.is_empty(),"handovers between operators build rapport over a shift")
	check(Save.check_state(model.s),"rapport validates")
	var fixture=business()
	Wellbeing.ensure(fixture)
	for a in fixture.s.workers.size():
		for b in range(a+1,fixture.s.workers.size()): fixture.s.crew_rapport[Wellbeing.pair_key(a,b)]=Wellbeing.RAPPORT_FAMILIAR
	var familiar: bool=false
	for minute in 160:
		fixture.tick()
	for job in fixture.s.jobs:
		for line in job.get("trace",[]):
			if str(line).begins_with("Familiar handover") or str(line).contains("Familiar handover"): familiar=true
	check(familiar,"familiar handover saving is applied and traced")
	var invalid: Dictionary=fixture.s.duplicate(true)
	invalid.crew_rapport["0:0"]=3
	check(not Save.check_state(invalid),"self-rapport rejected")
	invalid=fixture.s.duplicate(true)
	invalid.crew_rapport["0:1"]=99
	check(not Save.check_state(invalid),"out-of-range rapport rejected")

func worker_index(model, name: String) -> int:
	for i in model.s.workers.size():
		if model.s.workers[i].name==name: return i
	return -1

func notice_retention_and_departure() -> void:
	var model=business()
	var sam: int=worker_index(model,"Sam")
	model.tick()
	var record: Dictionary=model.s.workers[sam].wellbeing
	check(record.ambition=="broaden","Sam wants broader skills")
	record.morale=32
	model.s.business.lead=sam
	while not model.shift_ended(): model.tick()
	check(model.next_business_shift().begins_with("New shift"),"advance to shift 2")
	check(record.has("notice"),"unsupported ambition and low morale lead to notice: "+str(record))
	if not record.has("notice"): return
	check(int(record.notice.leave_shift)==3,"notice runs two shifts")
	check(Crew.observations(model).any(func(note): return note.begins_with("Sam: I've handed in my notice")),"floor walk surfaces the notice")
	check(Wellbeing.retention_talk(model,sam,"ambition").contains("Committed"),"retention commitment recorded")
	check(Wellbeing.retention_talk(model,sam,"rest").contains("already"),"only one commitment per notice")
	check(Save.check_state(model.s),"notice validates")
	# Commitment ignored: no training this shift.
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	var sam_worker: Dictionary=model.s.workers[sam]
	for minute in 40:
		if sam_worker.has("departed"): break
		model.tick()
	check(sam_worker.has("departed"),"broken commitment ends in departure at the notice shift")
	check(sam_worker.job<0,"departing worker keeps no batch custody")
	check(int(model.s.business.lead)!=sam,"lead role released on departure")
	check(not model.available_for_assignment(sam_worker,2),"departed worker cannot be assigned")
	var wages_before: float=model.wage_per_minute()
	sam_worker.erase("departed")
	check(model.wage_per_minute()>wages_before,"departed worker no longer paid")
	sam_worker.departed={"minute":model.s.minute,"shift":3,"cause":"test"}
	check(Crew.status(model,sam_worker)=="Left the company","roster shows departure")
	model.s.cash=maxf(model.s.cash,2000.0)
	check(Crew.hire(model).contains("Avery"),"a departure frees a place: first candidate hired")
	check(Crew.hire(model).contains("Dani"),"second candidate hired")
	check(Crew.hire(model).contains("Kit"),"replacement pool covers the departed worker")
	check(Crew.hire(model).contains("already joined"),"six active workers remains the cap")
	check(model.train(sam).contains("left"),"cannot train a departed worker")
	check(Save.check_state(model.s),"departed state validates")
	var invalid: Dictionary=model.s.duplicate(true)
	invalid.workers[sam].wellbeing.fatigue=1200
	check(not Save.check_state(invalid),"fatigue above range rejected")
	invalid=model.s.duplicate(true)
	invalid.workers[sam].wellbeing.notice={"given_shift":1,"leave_shift":3,"cause":"x","commitment":"bribe","committed_shift":2}
	check(not Save.check_state(invalid),"unknown commitment rejected")

func kept_commitment_withdraws_notice() -> void:
	var model=business()
	var ren: int=worker_index(model,"Ren")
	model.tick()
	var record: Dictionary=model.s.workers[ren].wellbeing
	record.morale=20
	record.fatigue=0
	while not model.shift_ended(): model.tick()
	# Ren wants clear priorities: no crew plan and not lead -> unsupported.
	model.next_business_shift()
	check(record.has("notice"),"Ren hands in notice")
	if not record.has("notice"): return
	check(Wellbeing.retention_talk(model,ren,"ambition").contains("Committed"),"commit to Ren's ambition")
	var plan: Array=[-1,ren,-1]
	check(model.set_crew_plan(plan).contains("saved"),"crew plan names Ren for Assembly")
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	check(not record.has("notice"),"kept commitment withdraws the notice")
	check(not model.s.workers[ren].has("departed"),"Ren stays")

func only_matching_action_serves_a_wish() -> void:
	var model=business()
	model.tick()
	var sam: int=worker_index(model,"Sam")
	var ren: int=worker_index(model,"Ren")
	model.s.workers[sam].development_goals=[{"reviewed_at":model.s.minute}]
	for wish in ["mentor","broaden"]:
		model.s.workers[sam].wellbeing.ambition=wish
		check(not Wellbeing.ambition_served_at_close(model,sam),"a reviewed goal alone does not serve "+wish)
	model.s.workers[ren].wellbeing.ambition="priorities"
	model.s.crew_plan=[-1,sam,-1]
	check(not Wellbeing.ambition_served_at_close(model,ren),"a plan naming someone else does not serve Ren")
	model.s.crew_plan=[-1,ren,-1]
	check(Wellbeing.ambition_served_at_close(model,ren),"a plan naming Ren serves Ren")
	model.s.crew_plan=model.empty_crew_plan()
	model.s.business.lead=ren
	check(Wellbeing.ambition_served_at_close(model,ren),"the lead role serves Ren")

func customer_memory_changes_quotes() -> void:
	var model=business()
	var base: Dictionary=model.quoted_bid(0,false)
	check(model.bid_summary(0).contains("Relationship: new customer"),"new customer relationship visible")
	model.s.business.customer_delivery={"Northline Service":{"on_time":0,"delivered":1}}
	var wary: Dictionary=model.quoted_bid(0,false)
	check(wary.price==roundi(base.price*0.95) and wary.due==base.due-10,"one late delivery lowers price and tightens due: "+str(wary))
	check(model.bid_summary(0).contains("Wary after 1 late delivery"),"wary relationship explained")
	model.s.business.customer_delivery={"Northline Service":{"on_time":2,"delivered":2}}
	check(model.quoted_bid(0,false).price==roundi(base.price*1.04),"kept promises earn a premium")
	check(model.bid_summary(0).contains("Preferred supplier"),"preferred status visible")
	model.s.business.customer_delivery={"Northline Service":{"on_time":0,"delivered":2}}
	check(model.book_bid(0,false).contains("relaxed"),"at-risk customer refuses standard terms")
	check(model.book_bid(0,true).contains("booked"),"relaxed terms can still be booked")
	# Renegotiation is remembered through the real booking/release/delivery path.
	var other=business()
	check(other.book_bid(1,false).contains("booked"),"book Cedar Works")
	check(other.revise_booked_bid().contains("revised"),"renegotiate")
	while not other.shift_ended(): other.tick()
	other.next_business_shift()
	var job: Dictionary=other.s.jobs.back()
	check(job.get("customer","")=="Cedar Works" and job.get("renegotiated",false),"renegotiated flag carried to the order")
	other.deliver_order(job)
	check(int(other.s.business.customer_delivery["Cedar Works"].get("revised",0))==1,"renegotiation recorded with the customer")
	check(other.bid_summary(1).contains("1 renegotiated"),"renegotiation visible on the next quote")
	check(Save.check_state(other.s),"customer memory validates")

func friday_and_workplace_unchanged() -> void:
	var friday=Model.new()
	friday.start_friday()
	for minute in 60: friday.tick()
	check(not friday.s.workers.any(func(worker): return worker.has("wellbeing")),"Friday tutorial does not use crew wellbeing")

func ui_surfaces_and_save_round_trip() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.model=Model.new()
	game.model.start_business(1)
	game.model.tick()
	var sam: int=worker_index(game.model,"Sam")
	var record: Dictionary=game.model.s.workers[sam].wellbeing
	record.fatigue=700
	record.notice={"given_shift":1,"leave_shift":3,"cause":"wants to learn another process, not supported"}
	game.talk_to_worker(sam)
	await process_frame
	check(game.report_text.text.contains("Fatigue 70% · Tired · batches +15%"),"Crew Clipboard shows fatigue effect: "+game.report_text.text)
	check(game.report_text.text.contains("NOTICE · leaves at shift 3"),"Crew Clipboard shows notice")
	var link: Button=report_button(game,"Agree a lighter load")
	check(link!=null,"retention action offered")
	if link!=null:
		link.pressed.emit()
		await process_frame
		check(record.notice.get("commitment","")=="rest","retention action applied through the dialog")
		check(report_button(game,"Agree a lighter load")==null,"retention action not offered twice")
	var jules: int=worker_index(game.model,"Jules")
	game.model.s.workers[jules].wellbeing.request={"shift":1,"text":"a school play","start":150,"end":190,"status":"pending"}
	game.talk_to_worker(jules)
	await process_frame
	check(game.report_text.text.contains("Request: 10:30–11:10 away for a school play · pending"),"Crew Clipboard shows the open request")
	var approve: Button=report_button(game,"Approve time away")
	check(approve!=null and report_button(game,"Decline the request")!=null,"approve and decline actions offered")
	if approve!=null:
		approve.pressed.emit()
		await process_frame
		check(game.model.s.workers[jules].wellbeing.request.status=="approved" and game.model.s.workers[jules].get("personal_leave",[])==[[150,190]],"approval through the Clipboard schedules unpaid leave")
		check(game.report_text.text.begins_with("Approved Jules"),"approval feedback shown")
	game.open_people(sam)
	await process_frame
	check(game.people_roster.get_item_text(sam).contains("Notice"),"roster badge shows notice")
	check(game.people_text.text.contains("Sam: I've handed in my notice"),"crew observations show the concern")
	game.save_game(0,"Wellbeing")
	var saved: Dictionary=game.read_slot(0)
	check(saved.get("name")=="Wellbeing" and not saved.get("recovered",false),"save written")
	game.load_game(0)
	var loaded: Dictionary=game.model.s.workers[sam].wellbeing
	check(int(loaded.fatigue)==int(record.fatigue) and loaded.notice.commitment=="rest","wellbeing survives save/load")
	for minute in 5: game.model.tick()
	check(Save.check_state(game.model.s),"loaded state keeps simulating validly")
	game.queue_free()
	await process_frame

func report_button(game,prefix: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with(prefix) and not child.is_queued_for_deletion(): return child
	return null

func self_breaks_and_difficulty_scaling() -> void:
	var model=business()
	model.tick()
	var idle: int=-1
	for i in model.s.workers.size():
		var worker: Dictionary=model.s.workers[i]
		if worker.job<0 and worker.training==0 and worker.task=="Available":
			idle=i
			break
	check(idle>=0,"an idle worker exists for the self-break check")
	if idle>=0:
		model.s.workers[idle].wellbeing.fatigue=Wellbeing.EXHAUSTED+5
		model.tick()
		check(int(model.s.workers[idle].get("break_until",0))>model.s.minute,"exhausted idle worker takes a routine recovery break")
	for difficulty in 3:
		var scaled=Model.new()
		scaled.start_business(1,difficulty)
		scaled.tick()
		var mara: int=worker_index(scaled,"Mara")
		scaled.s.workers[mara].wellbeing.morale=Wellbeing.NOTICE_MORALE[difficulty]+Wellbeing.UNSUPPORTED_PENALTY[difficulty]-1
		while not scaled.shift_ended(): scaled.tick()
		scaled.s.workers[mara].wellbeing.fatigue=0
		scaled.s.crew_rapport={}
		scaled.s.workers[mara].wellbeing.served=false
		scaled.next_business_shift()
		var record: Dictionary=scaled.s.workers[mara].wellbeing
		check(record.has("notice"),"difficulty %d notice threshold reached: %s" % [difficulty,str(record)])
	check(Wellbeing.NOTICE_MORALE[0]<Wellbeing.NOTICE_MORALE[1] and Wellbeing.NOTICE_MORALE[1]<Wellbeing.NOTICE_MORALE[2],"Supported is most forgiving")

func time_off_request_journey() -> void:
	var model=business()
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	var jules: int=worker_index(model,"Jules")
	var request: Dictionary=model.s.workers[jules].wellbeing.get("request",{})
	check(not request.is_empty() and request.get("status","")=="pending" and int(request.get("shift",0))==2,"Jules raises a shift-2 request: "+str(request))
	if request.is_empty(): return
	check(Crew.observations(model).any(func(note): return note.begins_with("Jules: could I have")),"request appears on the floor walk")
	var declined=model.copy_model()
	check(Wellbeing.respond_request(model,jules,true).begins_with("Approved"),"owner approves")
	check(Wellbeing.respond_request(model,jules,true).contains("no open request"),"request answered once")
	check(Wellbeing.respond_request(declined,jules,false).begins_with("Declined"),"Ghost copy declines independently")
	check(int(model.s.workers[jules].wellbeing.morale)-int(declined.s.workers[jules].wellbeing.morale)==Wellbeing.REQUEST_APPROVED_MORALE-Wellbeing.REQUEST_DECLINED_MORALE,"approval and refusal move morale in opposite directions")
	var away_seen: bool=false
	var unpaid: bool=false
	var assigned_while_away: bool=false
	while not model.shift_ended():
		model.tick()
		declined.tick()
		if model.s.minute>=int(request.start) and model.s.minute<int(request.end):
			if Crew.status(model,model.s.workers[jules])=="Away · approved time off": away_seen=true
			if model.wage_per_minute()<declined.wage_per_minute(): unpaid=true
			if model.available_for_assignment(model.s.workers[jules],1): assigned_while_away=true
	check(away_seen and unpaid,"approved time away shows on the roster and is unpaid")
	check(not assigned_while_away,"Jules is never assignable while away")
	check(Save.check_state(model.s) and Save.check_state(declined.s),"requests and leave validate")
	model.next_business_shift()
	declined.next_business_shift()
	var approved_review: Array=model.s.workers[jules].wellbeing.last_review.reasons
	var declined_review: Array=declined.s.workers[jules].wellbeing.last_review.reasons
	check(approved_review.any(func(r): return str(r).contains("was approved")),"shift review remembers the approval")
	check(declined_review.any(func(r): return str(r).contains("was declined")),"shift review remembers the refusal")
	var invalid: Dictionary=model.s.duplicate(true)
	invalid.workers[jules].personal_leave=[[50,40]]
	check(not Save.check_state(invalid),"reversed leave window rejected")

## #1290: a worker's idea from a recorded delay is funded, scheduled or declined, trialled with StandardChange and credited.
func improvement_idea_journey() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	Wellbeing.ensure(model)
	model.log_event("The press is idle: nobody is blocked here.")
	check(Wellbeing.idea_sources(model).is_empty(),"Ideas: an event that names nobody is not a source")
	for text in ["Jules waited 12m at the press for a pallet","Mara was blocked at the brake by a full buffer","Ren waited for a fixture","Sam waited for the gauge"]: model.log_event(text)
	var sources: Array=Wellbeing.idea_sources(model)
	check(sources.size()==3 and sources[0].worker=="Mara","Ideas: the recorded delays that name a worker are offered: "+str(sources))
	check(Wellbeing.raise_idea(model,9999,"Stage pallets").begins_with("Choose a recorded delay") and Wellbeing.raise_idea(model,sources[0].event,"").begins_with("Describe"),"Ideas: an unknown event or an empty idea is refused")
	check(Wellbeing.raise_idea(model,sources[0].event,"Stage pallets at the brake").contains("Mara proposes") and Wellbeing.idea_sources(model).size()==3 and Wellbeing.idea_sources(model).all(func(entry): return entry.event!=sources[0].event),"Ideas: the proposal names the worker and uses its delay once")
	var mara: Dictionary=model.s.workers[0]
	var morale: int=int(mara.wellbeing.morale)
	check(Wellbeing.respond_idea(model,0,"fund").begins_with("Run the floor") and model.s.improvements[0].status=="proposed" and mara.get("reserved_work",[]).is_empty() and model.s.get("projects",[]).is_empty(),"Ideas: with nothing measured yet the trial cannot start, and no time is held")
	model.s.completed=2
	check(Wellbeing.respond_idea(model,0,"fund").contains("Funded Mara's idea now") and model.s.improvements[0].status=="trial","Ideas: funding starts the trial")
	check(mara.reserved_work.size()==1 and int(mara.reserved_work[0].end)-int(mara.reserved_work[0].start)==Wellbeing.IDEA_MINUTES and model.s.projects[0].owner=="Mara" and int(mara.wellbeing.morale)==morale+Wellbeing.REQUEST_APPROVED_MORALE,"Ideas: the worker's time is protected, the trial is in their name and morale rises")
	check(Wellbeing.respond_idea(model,0,"fund").begins_with("That idea is not waiting"),"Ideas: an answered idea is not answered twice")
	model.s.minute+=1
	check(Wellbeing.measure_idea(model,0).begins_with("Trial adopted") and Wellbeing.measure_idea(model,0).begins_with("Review in a later shift"),"Ideas: the review waits for a later shift")
	model.s.business.shift+=1
	check(Wellbeing.measure_idea(model,0).begins_with("Measured: no local gain. Credit to Mara."),"Ideas: no improvement is a measured result too")
	var result: Dictionary=Wellbeing.idea_result(model,0)
	check(result.worker=="Mara" and result.verdict=="no local gain" and not result.improved,"Ideas: the result is credited to the worker: "+str(result))
	# A trial that cuts work in progress is credited as a gain.
	var second: Array=Wellbeing.idea_sources(model)
	check(Wellbeing.raise_idea(model,second[0].event,"Stage pallets").contains(" proposes: Stage pallets"),"Ideas: a second worker proposes")
	var open_jobs: Array=model.s.jobs.filter(func(job): return job.status=="Waiting")
	var worked: Dictionary=open_jobs[0] if not open_jobs.is_empty() else model.s.jobs[0]
	worked.status="Waiting"
	check(Wellbeing.respond_idea(model,1,"fund").contains("Funded") and model.s.improvements[1].status=="trial","Ideas: the second idea is funded")
	model.s.minute+=1
	Wellbeing.measure_idea(model,1)
	worked.status="Delivered"
	model.s.business.shift+=1
	check(Wellbeing.measure_idea(model,1).begins_with("Measured: gain held") and Wellbeing.idea_result(model,1).improved,"Ideas: less work in progress is credited as a gain")
	# Decline needs a reason and is a declined request in the culture record.
	var third: Array=Wellbeing.idea_sources(model)
	Wellbeing.raise_idea(model,third[0].event,"Buy a second gauge")
	var ren: Dictionary=model.s.workers[model.s.workers.map(func(worker): return worker.name).find(model.s.improvements[2].worker)]
	var before: int=int(ren.wellbeing.morale)
	check(Wellbeing.respond_idea(model,2,"decline").begins_with("Give a reason"),"Ideas: declining needs a reason")
	check(Wellbeing.respond_idea(model,2,"decline","Not a priority this shift").contains("Declined") and model.s.improvements[2].status=="declined" and int(ren.wellbeing.morale)==before+Wellbeing.REQUEST_DECLINED_MORALE,"Ideas: a declined idea keeps its reason and lowers morale as a declined request")
	check(Culture.events(model,"requests").any(func(event): return event.kind=="declined" and event.who==model.s.improvements[2].worker),"Ideas: it appears in the culture request record")
	# Schedule for the next shift.
	var fourth: Array=Wellbeing.idea_sources(model)
	Wellbeing.raise_idea(model,fourth[0].event,"Hang the gauge at the bench")
	var shift: int=int(model.s.business.shift)
	check(Wellbeing.respond_idea(model,3,"schedule").contains("Scheduled") and model.s.improvements[3].status=="scheduled" and int(model.s.improvements[3].start_shift)==shift+1,"Ideas: scheduling holds the time for the next shift")
	model.s.business.shift=shift+1
	Wellbeing.start_scheduled_ideas(model)
	check(model.s.improvements[3].status=="trial","Ideas: the scheduled trial begins as its shift opens")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(saved) and saved.improvements.size()==4 and saved.improvements[1].status=="measured","Ideas: the ideas and their trials survive a save")

func neglect_is_recoverable_over_a_long_campaign() -> void:
	# A hands-off owner over twelve shifts: crew may wear down, but every departure is preceded by a
	# visible notice and hiring remains possible while a process is uncovered.
	var model=business()
	var notices: int=0
	for shift in 12:
		while not model.shift_ended(): model.tick()
		if not model.next_business_shift().begins_with("New shift"): break
		for worker in model.s.workers:
			if worker.has("wellbeing") and worker.wellbeing.has("notice") and int(worker.wellbeing.notice.given_shift)==int(model.s.business.shift)-1: notices+=1
	var active: Array=model.s.workers.filter(func(worker): return not worker.has("departed"))
	var departures: int=model.s.workers.size()-active.size()
	check(departures<=notices,"no departure without a prior notice")
	for kind in Model.TYPES.size():
		if not active.any(func(worker): return kind in worker.skills):
			check(model.s.cash>=Crew.HIRE_COST,"uncovered process still leaves room to hire")
	check(Save.check_state(model.s),"twelve-shift crew state validates")
	print("INFO: hands-off twelve-shift run: notices=%d departures=%d on-time last shift=%d stock=%s open=%d fatigue=%s morale=%s" % [notices,departures,model.on_time(),str(model.s.supply.stock),model.open_orders(),str(model.s.workers.map(func(w): return w.wellbeing.fatigue)),str(model.s.workers.map(func(w): return w.wellbeing.morale))])

func crafted_saves_are_rejected() -> void:
	check(Wellbeing.PROCESS_COUNT==Model.TYPES.size(),"validator process count matches the simulation")
	var model=business()
	for minute in 30: model.tick()
	model.s.business.customer_delivery={"Northline Service":{"on_time":1,"delivered":2,"revised":1}}
	check(Save.check_state(model.s),"well-formed crew and customer state validates")
	var cases: Dictionary={
		"ambition outside process range":func(s): s.workers[0].wellbeing.ambition="process:9",
		"unknown ambition":func(s): s.workers[0].wellbeing.ambition="world domination",
		"non-numeric process ambition":func(s): s.workers[0].wellbeing.ambition="process:x",
		"on-time above delivered":func(s): s.business.customer_delivery["Northline Service"].on_time=9,
		"negative deliveries":func(s): s.business.customer_delivery["Northline Service"].delivered=-1,
		"customer record not a dictionary":func(s): s.business.customer_delivery["Cedar Works"]=5,
		"unknown customer field":func(s): s.business.customer_delivery["Northline Service"].bonus=4,
		"customer table not a dictionary":func(s): s.business.customer_delivery=[],
		"departed without shift":func(s): s.workers[1].departed={"minute":1,"cause":"x"},
		"leaving not bool":func(s): s.workers[0].wellbeing.leaving="yes",
		"review reasons not strings":func(s): s.workers[0].wellbeing.last_review={"shift":1,"change":2,"reasons":[3]},
		"review change out of range":func(s): s.workers[0].wellbeing.last_review={"shift":1,"change":500,"reasons":[]},
		"request answered in the future":func(s): s.workers[0].wellbeing.request={"shift":1,"text":"x","start":10,"end":20,"status":"approved","answered_at":99999},
	}
	for label in cases:
		var crafted: Dictionary=model.s.duplicate(true)
		cases[label].call(crafted)
		check(not Save.check_state(crafted),"crafted save rejected: "+label)
	# Defensive text never indexes out of range even if a bad ambition reached the model.
	check(Wellbeing.ambition_text(model,"process:9")=="is content with steady work","out-of-range ambition text is safe")
	# Valid customer history keeps quotes bounded: price change between -15% and +4%.
	model.s.business.customer_delivery={"Northline Service":{"on_time":1000000,"delivered":1000000}}
	var base: int=Model.BID_CUSTOMERS[0].price
	check(model.quoted_bid(0,false).price<=roundi(base*1.04),"long good history caps the premium at 4%")

## ACC-1010 (#27): several rosters. Names change nothing, every roster gets the life events, illness costs
## nothing, and a departed colleague no longer counts as teamwork.
func needs_follow_the_roster_not_names() -> void:
	var rosters: Dictionary={"default":[],"renamed":["Ana","Bo","Cy","Dee"],"swapped":["Sam","Ren","Jules","Mara"]}
	var histories: Dictionary={}
	for label in rosters:
		var model=business()
		for index in rosters[label].size(): model.s.workers[index].name=rosters[label][index]
		var history: Array=[]
		for shift in 5:
			while not model.shift_ended(): model.tick()
			model.next_business_shift()
			history.append(model.s.workers.map(func(w): return [w.wellbeing.ambition,w.wellbeing.fatigue,w.wellbeing.morale,
				w.wellbeing.get("request",{}).duplicate(),w.wellbeing.get("last_review",{}).get("change",0)]))
		histories[label]=history
		check(Save.check_state(model.s),label+" roster with an illness validates")
		var sick: Array=model.s.workers.filter(func(w): return w.wellbeing.get("request",{}).get("status","")=="sick")
		check(sick.size()==1,label+" roster gets the illness event at shift 6")
		if sick.is_empty(): continue
		var worker: Dictionary=sick[0]
		check(not model.within_worker_calendar(worker) and Wellbeing.summary(model,worker).contains("Off ill"),label+": the effect and reason are visible")
		check(worker.get("personal_leave",[]).all(func(leave): return int(leave[1])<=model.shift_start()),label+": illness is not unpaid leave")
		worker.wellbeing.served=false
		var unserved: int=int(worker.wellbeing.unserved_shifts)
		Wellbeing.close_shift(model)
		check(int(worker.wellbeing.unserved_shifts)<=unserved and "was off ill" in worker.wellbeing.last_review.reasons,label+": nothing is held against an ill worker")
	check(histories.renamed==histories.default and histories.swapped==histories.default,"identical rosters under other names have identical fatigue, morale, requests and reviews")
	# A smaller roster after a departure still receives events, and the departed no longer count as team.
	var small=business()
	small.tick()
	Wellbeing.depart(small,1)
	small.s.business.shift=2
	Wellbeing.raise_requests(small)
	check(small.s.workers.filter(func(w): return not w.has("departed") and not w.wellbeing.get("request",{}).is_empty()).size()==1,"a three-person roster still gets the shift-2 request")
	small.s.crew_rapport={Wellbeing.pair_key(0,1):Wellbeing.RAPPORT_MAX}
	check(Wellbeing.strongest_rapport(small,0)==0 and Wellbeing.rapport(small,0,1)==Wellbeing.RAPPORT_MAX,"rapport with a departed colleague is kept but is not current teamwork")

## ACC-254, PX-049: a floor walk uncovers a timely observation, explanation or crew
## concern tied to the current operation and the choice it informs; talking lifts morale once a shift.
## ACC-1383 (#27): handling duty tires like other work, and nobody leaves while still holding a load.
func handling_duty_is_work() -> void:
	var model=business()
	var worker: Dictionary=model.s.workers[0]
	Wellbeing.ensure(model)
	worker.task="Equipment duty"
	worker.wellbeing.fatigue=500
	worker.wellbeing.leaving=true
	for minute in 10: Wellbeing.advance(model)
	check(int(worker.wellbeing.fatigue)==500+10*Wellbeing.FATIGUE_WORK and not Wellbeing.departed(worker),"ten minutes on equipment tire them and they stay to hand over")
	worker.task="Available"
	Wellbeing.advance(model)
	check(Wellbeing.departed(worker),"free of the load, they leave")

func floor_walks_tie_to_operations() -> void:
	var model=business()
	Wellbeing.ensure(model)
	var station: int=-1
	for minute in range(60):
		model.tick()
		for index in model.s.stations.size():
			var busy: int=int(model.s.stations[index].busy)
			if busy>=0 and int(model.s.workers[busy].job)>=0 and int(model.s.workers[busy].remaining)>0: station=index
		if station>=0: break
	check(station>=0,"floor walk: a machine is running a batch")
	if station<0: return
	var operator: int=int(model.s.stations[station].busy)
	var job: int=int(model.s.workers[operator].job)
	var morale: int=int(model.s.workers[operator].wellbeing.morale)
	var walk: Dictionary=Crew.floor_walk(model,station)
	check(walk.findings[0].kind=="explanation" and int(walk.findings[0].order)==job and walk.findings[0].text.contains("order %02d" % (job+1)),"floor walk: the operator explains the current batch: "+str(walk.findings))
	check(walk.findings.all(func(entry): return not str(entry.choice).is_empty()),"floor walk: each finding names the choice it informs")
	check(walk.spoke_with and int(model.s.workers[operator].wellbeing.morale)==morale+1,"floor walk: talking to the operator lifts morale")
	check(not Crew.floor_walk(model,station).spoke_with and int(model.s.workers[operator].wellbeing.morale)==morale+1,"floor walk: once a shift")
	model.s.workers[operator].wellbeing.fatigue=820
	var tired: Dictionary=Crew.floor_walk(model,station)
	check(tired.findings.any(func(entry): return entry.kind=="concern" and int(entry.order)==job and entry.choice.contains("break")),"floor walk: a tired operator raises a concern about this batch: "+str(tired.findings))
	var idle: int=-1
	for index in model.s.stations.size():
		if int(model.s.stations[index].busy)<0: idle=index
	if idle>=0:
		model.s.stations[idle].broken=true
		check(Crew.floor_walk(model,idle).findings.any(func(entry): return entry.kind=="observation" and entry.text.contains("down")),"floor walk: a broken machine is an observation")
	check(model.s.floor_walks.size()>=3 and model.validate_state() and Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))),"floor walk: walks are kept in a valid save")
	var bad: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	bad.floor_walks[0].kind="gossip"
	check(not Save.check_state(Save.normalize(bad)),"floor walk: a crafted walk kind is rejected")
	check(Crew.floor_walk(model,99).findings.is_empty(),"floor walk: an unknown machine finds nothing")
