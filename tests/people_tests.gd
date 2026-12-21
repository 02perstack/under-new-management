extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const People=preload("res://game/sim/people.gd")
const Save=preload("res://game/sim/save_validation.gd")
const CrewWellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")

func _initialize() -> void:
	var model=Model.new()
	model.start_business(1)
	var ghost=model.copy_model()
	var cash: float=model.s.cash
	assert(People.hire(model).contains("Avery"))
	assert(model.s.workers.size()==5 and ghost.s.workers.size()==4)
	assert(model.s.cash==cash-People.HIRE_COST and People.hourly_wages(model)==156.0)
	assert(People.start_break(model,0).contains("paid break"))
	# ACC-016: owned machines also accrue a whole-dollar carrying cost each minute.
	var carried: int=0
	for minute in range(People.BREAK_TIME-1):
		carried+=model.carrying_charge(model.s.minute)
		model.tick()
		assert(model.s.workers[0].job<0)
	assert(People.status(model,model.s.workers[0]).contains("Break"))
	carried+=model.carrying_charge(model.s.minute)
	model.tick()
	assert(not People.status(model,model.s.workers[0]).contains("Break"))
	assert(carried>0)
	assert(is_equal_approx(model.s.cash,cash-People.HIRE_COST-People.BREAK_TIME*2.6-carried))
	assert(model.validate_state())
	assert(People.hire(model).contains("Dani"))
	assert(People.hire(model).contains("already joined"))
	assert(not People.observations(model).is_empty())
	var delegation=Model.new()
	delegation.start_business(1)
	delegation.s.business.lead=0
	delegation.s.workers[0].incident_absences=[[0,10]]
	delegation.s.business.purchase_limit=800
	delegation.s.supply.stock=[0,0,0]
	delegation.s.supply.received=[0,0,0]
	assert(delegation.set_purchasing_backup(1).contains("Jules"))
	delegation.tick()
	assert(delegation.s.business.lead_spend==640)
	assert(delegation.s.business.lead_decision.contains("Jules") and delegation.s.business.lead_decision.contains("backup for Mara"))
	assert(delegation.validate_state())
	delegation.s.workers[0].incident_absences=[[8,12]]
	delegation.s.workers[1].incident_absences=[[9,13]]
	assert(People.qualified_coverage(delegation,0).gap==9)
	assert(People.qualified_coverage(delegation,2).gap==-1)
	next_shift_coverage_gaps()
	labour_plan_across_roles()
	stale_labour_plan()
	peak_labour_options()
	optimal_labour_allocation()
	inclusive_recruitment()
	consulted_adjustment()
	print("People build 16A: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty():
		print("PASS: staffing costs, paid breaks, dispatch exclusion, Ghost isolation, recruitment cap and worker observations; ACC-252 next-shift coverage gaps and ACC-253 labour plans (%d checks)." % checks)
	quit(0 if failures.is_empty() else 1)

var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func valid(model) -> bool:
	return model.validate_state() and Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s))))

## PX-042: planned absences, training and reserved work show the time of each next-shift coverage
## gap and the eligible replacements.
func next_shift_coverage_gaps() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	check(People.next_shift_window(model)==[220,440],"the next shift runs 220m-440m")
	check(People.next_shift_coverage(model).is_empty(),"a full crew has no gaps")
	model.s.workers[1].incident_absences=[[250,270]]
	model.s.workers[0].personal_leave=[[255,265]]
	check(People.reserve_work(model,2,240,280,"dock cover").contains("reserved"),"Ren is reserved for dock cover")
	check(People.reserve_work(model,2,10,5,"x").begins_with("Reserve"),"a reservation needs a window")
	check(model.mentor_worker(0).contains("Assembly practice"),"Mara starts Assembly practice")
	check(People.absence_reason(model,model.s.workers[0],model.s.minute+5)=="training","training is a cause now")
	var gaps: Array=People.next_shift_coverage(model)
	var cutting: Array=gaps.filter(func(gap): return gap.kind==0)
	var assembly: Array=gaps.filter(func(gap): return gap.kind==1)
	check(cutting.size()==1 and cutting[0].start==255 and cutting[0].end==265,"Cutting is uncovered 255m-265m: "+str(cutting))
	check(cutting.size()==1 and cutting[0].eligible.is_empty() and "Mara: approved time off" in cutting[0].causes and "Jules: planned absence" in cutting[0].causes,"both Cutting people are away: no eligible replacement")
	check(assembly.size()==1 and assembly[0].start==250 and assembly[0].end==270,"Assembly is uncovered 250m-270m: "+str(assembly))
	var names: Array=assembly[0].eligible.map(func(entry): return "%s:%s" % [entry.name,entry.action]) if assembly.size()==1 else []
	check("Ren:release dock cover" in names and "Mara:sign off Assembly first" in names,"Ren's reserved work and Mara's practice are eligible replacements: "+str(names))
	check(gaps.filter(func(gap): return gap.kind==2).is_empty(),"Inspection stays covered")
	var lines: Array=People.coverage_lines(model)
	check(lines.any(func(line): return line.begins_with("Assembly uncovered 250m") and line.contains("Ren (release dock cover)")),"coverage lines name the time and replacement: "+str(lines))
	check(valid(model),"reserved work is valid in a save")
	var bad: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	bad.workers[2].reserved_work[0].end=100
	check(not Save.check_state(Save.normalize(bad)),"a reservation ending before it starts is rejected")

## MF-037: a surge plan across roles within qualified coverage and hours, with onboarding,
## restricted duties and the next-shift consequences of repeated overtime and a training gap.
# #119 WIM-LABOUR-REF-002: Mara covers operators, handlers and quality; Jules only operators; Ren
# only handlers and quality. First-fit gave Mara to operators and left quality on overtime.
func optimal_labour_allocation() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	model.s.workers[0].skills=[0,2]
	model.s.workers[1].skills=[0]
	model.s.workers[2].skills=[2]
	Vehicles.grant_licence(model,0,"forklift")
	Vehicles.grant_licence(model,2,"forklift")
	model.s.workers[3].departed=true
	var shift: int=People.available_minutes(model,model.s.workers[1],People.next_shift_window(model))
	var plan: Dictionary=People.labour_plan(model,{"operators":shift,"handlers":shift,"quality":shift})
	var regular: int=0
	for row in plan.rows: regular+=int(row.regular)
	check(shift>0 and regular==3*shift and plan.overtime.is_empty() and plan.within_coverage,"Labour: max allocation covers all three roles from regular hours: %d of %d, overtime %s" % [regular,3*shift,str(plan.overtime)])
	var again: Dictionary=People.labour_plan(model,{"operators":shift,"handlers":shift,"quality":shift})
	check(str(again.assignments)==str(plan.assignments),"Labour: allocation is deterministic")

# #119 WIM-LABOUR-REF-002: a plan made stale by another commitment is refused whole.
func stale_labour_plan() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	Vehicles.grant_licence(model,1,"forklift")
	model.s.workers[3].role="maintenance"
	model.s.business.lead=2
	var demand: Dictionary={"operators":500,"handlers":150,"quality":200,"maintenance":60,"supervisors":100}
	var plan: Dictionary=People.labour_plan(model,demand)
	check(plan.within_coverage and plan.overtime.has(0) and plan.overtime.has(1),"Labour: baseline plan uses two overtime workers")
	if not plan.within_coverage or not plan.overtime.has(0) or not plan.overtime.has(1): return
	var booked: String=People.approve_overtime(model,1,People.OVERTIME_LIMIT,int(plan.shift))
	check(booked.contains("approved"),"Labour: independent commitment exhausts second worker's overtime")
	if not booked.contains("approved"): return
	var first_before: int=People.overtime_minutes(model.s.workers[0],int(plan.shift))
	var second_before: int=People.overtime_minutes(model.s.workers[1],int(plan.shift))
	var message: String=People.apply_labour_plan(model,plan)
	check(People.overtime_minutes(model.s.workers[0],int(plan.shift))==first_before and People.overtime_minutes(model.s.workers[1],int(plan.shift))==second_before,"Labour: stale plan refuses without partial booking")
	check(not message.contains(" applied:"),"Labour: refusal is not reported as an applied plan")

## #1289: a peak compared as overtime, a temporary worker for the shift and declined work.
func peak_labour_options() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	var demand: Dictionary={"operators":700,"handlers":150,"quality":200}
	Vehicles.grant_licence(model,1,"forklift")
	var peak: Dictionary=People.peak_options(model,demand)
	check(not peak.has("error") and peak.options.map(func(option): return option.kind)==["overtime","temporary","decline"],"Peak: three options are compared: "+str(peak.keys()))
	if peak.has("error"): return
	var overtime: Dictionary=peak.options[0]
	var temporary: Dictionary=peak.options[1]
	var decline: Dictionary=peak.options[2]
	check(overtime.overtime_minutes>0 and overtime.cost_cents>0,"Peak: overtime has minutes and a wage cost")
	check(temporary.cost_cents>=roundi(People.TEMP_WAGE*100.0*model.SHIFT_LENGTH) and temporary.overtime_minutes<overtime.overtime_minutes and temporary.short_minutes<=overtime.short_minutes,"Peak: a temporary worker costs a premium wage and takes overtime and shortfall away: "+str(temporary.cost_cents))
	check(decline.overtime_minutes==0 and decline.short_minutes==0 and decline.declined_minutes>0 and decline.cost_cents==0 and model.s.workers.size()==4,"Peak: declining costs no wages, leaves nothing short and the comparison changes nothing")
	var window: Array=People.next_shift_window(model)
	var wages_now: float=model.wage_per_minute()
	var wages_next: float=model.wage_per_minute(int(window[0]))
	var cash: float=model.s.cash
	var message: String=People.choose_peak(model,demand,"temporary")
	var temp: Dictionary=model.s.workers.back()
	check(message.begins_with("Labour plan") and model.s.workers.size()==5 and temp.has("temporary") and People.covers(model,4,peak.role),"Peak: the temporary worker joins the roster and the plan is applied: "+message)
	check(is_equal_approx(model.wage_per_minute(),wages_now) and is_equal_approx(model.wage_per_minute(int(window[0]))-wages_next,People.TEMP_WAGE),"Peak: the premium wage is paid for the shift it covers, not before")
	check(model.s.cash<=cash,"Peak: any overtime left after the temporary worker is charged")
	model.s.business.shift=int(temp.temporary.until_shift)
	People.end_temporary(model)
	check(not temp.has("departed"),"Peak: the temporary worker stays through the shift it covers")
	model.s.business.shift=int(temp.temporary.until_shift)+1
	People.end_temporary(model)
	check(temp.has("departed") and not People.covers(model,4,peak.role) and CrewWellbeing.active_count(model.s.workers)==4,"Peak: the temporary worker leaves when the shift closes")
	var other=Model.new()
	other.start_business(1)
	other.s.release_paused=true
	Vehicles.grant_licence(other,1,"forklift")
	var before: float=other.s.cash
	var chosen: String=People.choose_peak(other,demand,"overtime")
	check(chosen.begins_with("Labour plan") and other.s.cash<before,"Peak: choosing overtime books it and charges its cost")
	check(Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))),"Peak: a save with a departed temporary worker is valid")

func labour_plan_across_roles() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	Vehicles.grant_licence(model,1,"forklift")
	model.s.workers[3].role="maintenance"
	model.s.business.lead=2
	check(People.approve_overtime(model,0,30).contains("30m overtime"),"Mara worked overtime this shift")
	check(People.approve_overtime(model,0,People.OVERTIME_LIMIT).begins_with("Overtime is limited"),"overtime is capped per shift")
	var demand: Dictionary={"operators":500,"handlers":150,"quality":200,"maintenance":60,"supervisors":100}
	var plan: Dictionary=People.labour_plan(model,demand)
	var rows: Dictionary={}
	for row in plan.rows: rows[row.role]=row
	check(plan.within_coverage and rows.size()==5,"the surge plan fits qualified coverage: "+str(plan.rows))
	check(rows.handlers.qualified==["Jules"] and rows.maintenance.qualified==["Sam"] and rows.supervisors.qualified==["Ren"],"each role draws only on qualified people")
	check(rows.operators.regular==370 and rows.operators.overtime==130 and plan.overtime=={0:120,1:10},"operators need 130m of overtime from Mara and Jules once Ren's spare hours count (#119): "+str(plan.overtime))
	var text: String=" ".join(plan.consequences)
	check(text.contains("Mara: overtime for 2 shifts running") and not text.contains("Jules: overtime"),"repeated overtime is flagged for Mara only: "+text)
	check(text.contains("Training gap: Jules covers handlers alone"),"the single-cover training gap is flagged")
	var surge: Dictionary=People.labour_plan(model,{"operators":1100})
	check(not surge.within_coverage and surge.rows[0].gap>0 and People.apply_labour_plan(model,surge).begins_with("The plan leaves"),"a plan beyond hours and overtime is refused")
	var restricted=model.copy_model()
	check(People.set_restricted(restricted,2,["supervisors"],1,"back strain").contains("restricted duties"),"Ren is on restricted duties")
	var limited: Dictionary=People.labour_plan(restricted,{"supervisors":100})
	check(not limited.within_coverage and limited.rows[0].qualified.is_empty(),"a restricted supervisor leaves supervision uncovered")
	check(People.apply_labour_plan(model,plan).contains("applied"),"the plan is applied")
	check(People.overtime_minutes(model.s.workers[0],2)==120 and People.overtime_minutes(model.s.workers[1],2)==10,"overtime is booked for the next shift")
	check(People.hire(model).contains("Avery"),"Avery joins")
	var onboarding: Dictionary=People.labour_plan(model,{"operators":100,"handlers":10})
	check(" ".join(onboarding.consequences).contains("Avery is onboarding") and not People.covers(model,4,"handlers"),"onboarding counts half and keeps Avery off handling")
	check(People.approve_overtime(model,4,30).contains("onboarding"),"new starters do not work overtime")
	check(valid(model),"labour records are valid in a save")
	for crafted in [["overtime_log",[{"shift":0,"minutes":30}]],["restricted_duties",{"roles":["pilots"],"until_shift":1,"reason":"x"}],["onboarding",{"until_shift":"soon"}]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		bad.workers[0][crafted[0]]=crafted[1]
		check(not Save.check_state(Save.normalize(bad)),"a crafted %s is rejected" % crafted[0])
	# The next shift sees the consequence: two shifts of overtime start shift 3 tired.
	var control=model.copy_model()
	control.s.workers[0].overtime_log=[]
	for copy in [model,control]:
		copy.s.minute=copy.shift_limit()
		copy.next_business_shift()
		copy.s.minute=copy.shift_limit()
		copy.next_business_shift()
	var tired: Dictionary=model.s.workers[0].wellbeing
	var rested: Dictionary=control.s.workers[0].wellbeing
	check(int(tired.fatigue)-int(rested.fatigue)==People.OVERTIME_FATIGUE and int(rested.morale)-int(tired.morale)==People.OVERTIME_MORALE,"shift 3 opens with Mara tired after two shifts of overtime: %s / %s" % [tired,rested])
	check(model.s.events.any(func(event): return str(event).contains("Mara starts shift 3 tired after 2 shifts of overtime")),"the consequence is in the shift log")


## #543: identical job-related rubric, real recruitment cost, no mutation on a refusal.
func inclusive_recruitment() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	var before: String=JSON.stringify(model.s)
	var review: Dictionary=People.recruitment_review(model,[2],[1])
	check(review.rows.size()>=3 and JSON.stringify(model.s)==before,"shortlist is a pure read of several candidates")
	check(review.rows.all(func(row): return not row.has("name") and not row.has("note")),"candidate evidence does not reveal name or personal notes")
	check(review.rows.filter(func(row): return row.required_met).all(func(row): return 2 in row.skills),"required criterion is identical across the pool")
	check(People.recruitment_review(model,[2],[2]).has("error"),"duplicate rubric criteria refused")
	check(People.hire_reviewed(model,[2],[1],0).contains("does not yet meet") and JSON.stringify(model.s)==before,"unqualified selection changes nothing")
	var cash: float=model.s.cash
	var chosen: String=People.hire_reviewed(model,[2],[1],1)
	check(chosen.contains("Dani") and model.s.workers.back().name=="Dani" and is_equal_approx(model.s.cash,cash-People.HIRE_COST),"reviewed selection hires the actual candidate at the normal cost")
	var hired: String=JSON.stringify(model.s)
	check(People.hire_reviewed(model,[2],[1],1).contains("available") and JSON.stringify(model.s)==hired,"stale shortlist cannot hire the same person twice")
	check(valid(model),"reviewed hire preserves model and save validity")

## #543: a worker and representative must both agree; the selected window affects the existing plan.
func consulted_adjustment() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	var before: String=JSON.stringify(model.s)
	var next: Array=People.next_shift_window(model)
	var first: Array=[int(next[0])+10,int(next[0])+20]
	var second: Array=[int(next[0])+30,int(next[0])+40]
	var demand: Dictionary={"operators":60,"quality":60}
	var review: Dictionary=People.adjustment_options(model,0,first,second,demand)
	check(not review.has("error") and JSON.stringify(model.s)==before,"alternative coverage previews leave the live roster unchanged")
	if review.has("error"): return
	check(review.options.size()==2 and review.options[0].window==first and review.options[1].window==second,"requested and counteroffer windows are separate")
	check(not People.accept_adjustment(model,0,1,first,second,demand,0,true,false).ok and JSON.stringify(model.s)==before,"representative refusal leaves the proposal open")
	check(not People.accept_adjustment(model,0,1,first,second,demand,1,false,true).ok and JSON.stringify(model.s)==before,"worker refusal leaves the proposal open")
	check(not People.accept_adjustment(model,0,0,first,second,demand,1,true,true).ok and JSON.stringify(model.s)==before,"worker is not their own representative in this exercise")
	var agreed: Dictionary=People.accept_adjustment(model,0,1,first,second,demand,1,true,true)
	check(agreed.ok,"both explicit responses permit the selected counteroffer")
	if not agreed.ok: return
	check(People.reserved_at(model.s.workers[0],int(second[0]))=="Consulted protected time" and People.reserved_at(model.s.workers[0],int(first[0])).is_empty(),"only the agreed window is reserved")
	check(People.available_minutes(model,model.s.workers[0],next)==int(review.options[1].available),"real availability matches the reviewed proposal")
	var committed: String=JSON.stringify(model.s)
	check(not People.accept_adjustment(model,0,1,first,second,demand,1,true,true).ok and JSON.stringify(model.s)==committed,"repeat cannot duplicate the reservation")
	check(valid(model),"negotiated reservation preserves save validity")
