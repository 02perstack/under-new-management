extends "res://tests/test_case.gd"
## Safety work: hazard evidence (#443), control ranking (#444), incident investigation (#446),
## worker concerns to a checked fix (#438) and the jurisdiction basis (#439).
const Model=preload("res://game/sim/simulation.gd")
const Work=preload("res://game/sim/safety_work.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const L=preload("res://game/ui/localization.gd")
const Es=preload("res://game/ui/localization_es.gd")

func fresh():
	var m=Model.new()
	m.start_business(1)
	return m

func run() -> void:
	var m=fresh()
	check(m.s.stations.size()>1 and m.s.workers.size()>1,"model has machines and people")
	# #443: no evidence, no hazard; the source holds no random meter.
	check(Work.assess_station(m,0).band=="unknown" and not Work.assess_station(m,0).uncertainty.is_empty(),"no evidence is 'not enough evidence', never safe")
	check(Work.floor_marks(m).is_empty(),"nothing marked on the floor without evidence")
	var source: String=FileAccess.get_file_as_string("res://game/sim/safety_work.gd")
	for banned in ["randf","randi","RandomNumberGenerator","Draws.","shuffle"]: check(not source.contains(banned),"no random source: "+banned)
	check(Hazards.add_area(m,0,"guarding",4).contains("recorded") and Hazards.add_area(m,0,"dust",3).contains("recorded"),"two hazard areas recorded")
	var before: Dictionary=Work.assess_station(m,0)
	check(before.categories.has("equipment") and before.categories.has("materials"),"equipment and materials evidence appears")
	check(JSON.stringify(Work.assess_station(m,0))==JSON.stringify(Work.assess_station(fresh_with_same(m),0)),"same state, same assessment")
	var cell: Vector2i=m.service_cell(0)
	check(Hazards.place(m,"Pallet","pallet",[cell.x,cell.y],100).contains("placed"),"pallet left at the service side")
	var after: Dictionary=Work.assess_station(m,0)
	check(after.categories.has("layout") and after.evidence.size()>before.evidence.size(),"layout evidence follows the floor")
	check(Work.floor_marks(m).has(cell) or after.band=="low","an assessed machine is marked on the floor when medium or high")
	var ordered: Dictionary={"unknown":0,"low":1,"medium":2,"high":3}
	check(ordered[after.band]>=ordered[before.band],"more evidence never lowers the band")
	# #444: stronger controls first; bypass gains nothing.
	var area: Dictionary=m.s.hazards.areas[0]
	var ranked: Array=Work.rank_controls(m,int(area.id))
	check(ranked.size()==2 and ranked[0].reduction>=ranked[1].reduction,"stronger control listed first")
	check(ranked[0].required and ranked[0].remaining<ranked[1].remaining,"unguarded machine: required control, lowest remaining risk")
	var snapshot: String=JSON.stringify(m.s)
	check(Work.bypass(m,int(area.id)).contains("not traded away") and JSON.stringify(m.s)==snapshot,"bypassing protection changes nothing: no cost, time or output gained")
	check(Hazards.apply_control(m,int(area.id),ranked[0].control).contains("applied") and not Work.rank_controls(m,int(area.id))[0].required,"fitting it clears the requirement")
	# #535 #536 #538: the choice, optional prediction and comparison are read-only.
	var challenge=fresh()
	Hazards.add_area(challenge,0,"guarding",4)
	Hazards.add_area(challenge,0,"spill",3)
	var guard_id: int=int(challenge.s.hazards.areas[0].id)
	var spill_id: int=int(challenge.s.hazards.areas[1].id)
	var challenge_before: String=JSON.stringify(challenge.s)
	var guard_options: Array=Work.control_challenge_options(challenge,guard_id,0)
	check(guard_options.size()==2 and guard_options.all(func(row): return not row.selectable),"a budget cannot make missing required guarding optional")
	check(Work.run_control_challenge(challenge,guard_id,"guard_check",0,20).reason=="required_protection","workflow cannot substitute for missing design protection")
	check(Work.run_control_challenge(challenge,guard_id,"interlock",0,20).reason=="budget","unaffordable control refused without changing the model")
	var spill_options: Array=Work.control_challenge_options(challenge,spill_id,600)
	check(spill_options.size()==2 and spill_options.all(func(row): return row.selectable),"two affordable simulated spill options remain")
	check(Work.run_control_challenge(challenge,spill_id,"missing",600,20).reason=="unknown_control","unknown control refused")
	check(Work.run_control_challenge(challenge,spill_id,"spill_round",600,0).reason=="invalid_input","zero horizon refused")
	check(Work.run_control_challenge(challenge,spill_id,"spill_round",600,121).reason=="invalid_input","bounded horizon")
	check(Work.run_control_challenge(challenge,spill_id,"spill_round",600,20,"safe").reason=="invalid_input","prediction limited to exposure direction")
	var optional: Dictionary=Work.run_control_challenge(challenge,spill_id,"spill_round",600,20)
	var predicted: Dictionary=Work.run_control_challenge(challenge,spill_id,"spill_round",600,20,"lower")
	check(optional.ok and predicted.ok,"both optional and stated prediction can run")
	if optional.ok and predicted.ok:
		check(optional.comparison==predicted.comparison and optional.prediction_matches==null,"prediction never changes simulated results")
		check(optional.budget_remaining==600 and optional.control_cost==0,"budget reports the actual selected control cost")
		check("no_injury_prediction" in optional.limits and "no_automatic_reward" in optional.limits,"counterfactual has explicit limits")
		check(optional.avoided_exposure_index>=0.0 and (not optional.recognition_evidence or optional.comparable_work_observed),"no recognition without comparable observed work")
		if not optional.comparable_work_observed:
			check(optional.observed=="unknown" and predicted.prediction_matches==null,"no inference when either run did not work")
	check(JSON.stringify(challenge.s)==challenge_before,"all challenge operations preserve the live state")
	# #446: incident investigation needs evidence and a follow-up check.
	var q=fresh()
	check(Safety.configure(q,[{"station":0,"minute":5,"hazard":"Spill","control_minutes":10}]).is_empty(),"incident configured")
	Hazards.add_area(q,0,"spill",3)
	q.s.minute=20
	check(Work.investigate_incident(q,0,["exposure"],"Fit drip trays",30).contains("shows nothing"),"a factor with no evidence is refused")
	check(Work.investigate_incident(q,0,["materials"],"Fit drip trays",30).contains("stays open"),"supported factor and action recorded")
	check(Work.check_incident(q,0,0,true,"Dry floor").contains("from minute"),"no early check")
	check(Work.open_investigations(q)==[0] and Work.valid_state(q.s),"still open; state valid")
	q.s.minute=50
	check(Work.check_incident(q,0,0,false,"Still wet").contains("did not hold") and Work.open_investigations(q)==[0],"failed check leaves it open")
	check(Work.investigate_incident(q,0,["materials"],"Add a spill round",20).contains("stays open"),"a new action after the failure")
	q.s.minute=80
	check(Work.check_incident(q,0,0,true,"Dry, trays in use").contains("closed") and Work.open_investigations(q).is_empty(),"closed only after a held check")
	var again=Model.new()
	again.s=JSON.parse_string(JSON.stringify(q.s))
	check(Work.valid_state(again.s) and int(again.s.safety_incidents[0].investigation.attempts)==1,"investigation survives save and reload")
	again.s.safety_incidents[0].investigation.factors=["luck"]
	check(not Work.valid_state(again.s),"corrupt factor rejected")
	# #438: a concern from existing conditions, owner, date, consultation, recurrence; reporting never costs.
	var c=fresh()
	Hazards.add_area(c,0,"guarding",4)
	var cell_c: Vector2i=c.service_cell(0)
	Hazards.place(c,"Pallet","pallet",[cell_c.x,cell_c.y],100)
	var rows: Array=Work.candidate_concerns(c)
	check(rows.size()>=1 and rows[0].words is String,"a recognisable worker has a concern in plain words")
	var control: String=JSON.stringify([c.s.cash,c.s.workers.map(func(w): return w.get("wellbeing",{}).get("morale",0))])
	var control_run=fresh_with_same(c)
	check(Work.raise_candidate(c,0).contains("reported"),"concern raised from conditions that exist")
	var id: int=int(Safety.reports(c.s)[0].id)
	check(Work.set_due(c,id,int(c.s.minute)+60).contains("Assign"),"due date needs an owner")
	check(Safety.investigate(c,id,1,"Guard fits and the pallet is clear").contains("owned"),"owner assigned")
	check(Work.consult(c,id,0,"The guard rattles").contains("asked") and Work.consult(c,id,0,"again").contains("already"),"the people who do the work are asked once each")
	check(Work.set_due(c,id,int(c.s.minute)+60).contains("due by"),"date set")
	check(Safety.authorise_restart(c,id,0).contains("stays in place"),"no restart without evidence")
	check(Safety.correct(c,id,"Replace guard").contains("recorded") and Safety.record_evidence(c,id,1,"Guard tested").contains("recorded"),"action and evidence recorded")
	check(Safety.authorise_restart(c,id,0).contains("authorised"),"restart authorised")
	c.s.minute=int(Safety.find_report(c,id).restart.verify_from)
	check(Safety.verify_report(c,id,0,false,"Guard loose again").contains("did not hold") and Safety.find_report(c,id).history.size()==1,"a weak fix recurs and the earlier attempt stays on record")
	check(Work.valid_state(c.s) and Model.valid_systems(c.s),"concern fields validate")
	check(Work.overdue(c,{"due":1}) and not Work.overdue(c,{}),"overdue is shown against the date")
	# Reporting is never punished: reports that keep work running leave money and morale untouched.
	var quiet=fresh_with_same(control_run)
	for station in quiet.s.stations.size(): Safety.report(quiet,0,station,"Noise","Loud near the bench","concern",false)
	check(JSON.stringify([quiet.s.cash,quiet.s.workers.map(func(w): return w.get("wellbeing",{}).get("morale",0))])==JSON.stringify([control_run.s.cash,control_run.s.workers.map(func(w): return w.get("wellbeing",{}).get("morale",0))]),"more reports leave cash and morale unchanged")
	check(control!="","control captured")
	# #439: every source is typed, unreviewed and linked to a profile; others are unsupported.
	check(LegalBasis.valid() and LegalBasis.supported("nsw") and LegalBasis.supported("osha_federal") and not LegalBasis.supported("victoria"),"first profiles are NSW and federal OSHA only")
	check(LegalBasis.header("victoria").begins_with("Unsupported") and LegalBasis.header("nsw").contains("Not reviewed"),"unsupported says so; supported says unreviewed")
	check(LegalBasis.source_lines("osha_federal").size()==3 and LegalBasis.source_lines("nsw")[0].contains("regulator guidance"),"source type, version and review shown")
	check(LegalBasis.needs_review("nsw",0) and not LegalBasis.needs_review("nsw",1),"a changed source prompts review")
	# Spanish for every new template and string.
	var all: Array=Work.T.values()+Work.WORDS.values()+Work.BAND_TITLES.values()+[LegalBasis.STOP_WORK_NOTE,LegalBasis.header("victoria"),"Generic exercise · Not reviewed by a qualified person"]
	for text in all: check(Es.UI.has(text),"Spanish: "+text)
	if failures.is_empty(): print("Safety work: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)

func fresh_with_same(model):
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(model.s))
	return copy
