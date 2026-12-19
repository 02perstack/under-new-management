extends "res://tests/test_case.gd"
## #1281 (ACC-3542): an audit compares the work with the approved instruction; drift makes defects until a
## finding is closed through the corrective-action steps.

const Model=preload("res://game/sim/simulation.gd")
const Audit=preload("res://game/sim/process_audit.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Costs=preload("res://game/sim/quality_costs.gd")
const Save=preload("res://game/sim/save_validation.gd")

func floor_with_instruction():
	var model=Model.new()
	model.start_business(1)
	model.s.workers[3].role="quality"
	var at: int=-1
	for index in model.s.stations.size():
		if int(model.s.stations[index].kind)==0: at=index; break
	check(Audit.approve(model,at,3).contains("revision 1"),"an instruction revision is attached to the station")
	return [model,at]

func run() -> void:
	var made: Array=floor_with_instruction()
	var model=made[0]
	var at: int=made[1]
	var machine: Dictionary=model.s.stations[at]
	check(Audit.audit(model,at,0).contains("quality or inspection"),"an unqualified worker cannot audit")
	var said: String=Audit.audit(model,at,3)
	check(said.contains("follows the instruction"),"an audit with no drift reports the standard is followed: "+said)
	check(Audit.audit(model,at,3).contains("still on the last audit"),"the audit takes the auditor's minutes")
	check(Costs.totals(model).appraisal==int(Audit.find(model,int(model.s.process_audit.audits[0].id)).cents) and Costs.totals(model).appraisal>0,"audit minutes are appraisal cost")

	for index in model.s.stations.size():
		if index!=at: Audit.approve(model,index,3)
	var drifted_rework: bool=false
	for minute in 600:
		model.tick()
		drifted_rework=drifted_rework or model.s.jobs.any(func(job): return str(job.get("fit_failure_cause","")).contains("drifted"))
	check(machine.instruction.drift,"unaddressed, the work drifts")
	check(drifted_rework,"and the drift shows up later as defects")
	Audit.approve(model,at,3)
	check(machine.instruction.drift,"a new revision on paper does not fix the floor")
	said=Audit.audit(model,at,3)
	check(said.contains("a step is being skipped") and said.contains("revision 2"),"the audit reports observed against approved: "+said)
	var id: int=int(model.s.process_audit.audits[-1].id)
	check(Audit.correct(model,id,"Step restored") .contains("Raise a finding"),"no correction without a finding")
	check(Audit.raise_finding(model,id,3).contains("Finding raised"),"a finding is raised")
	check(Audit.prevent(model,id,"Added to start check").contains("correction before"),"correction comes first, as for a nonconformance")
	Audit.correct(model,id,"Step restored")
	check(machine.instruction.drift,"correction alone leaves the finding open")
	Audit.prevent(model,id,"Added to start check")
	check(not machine.instruction.drift,"closing the finding restores the standard")
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and Audit.valid_state(restored) and model.validate_state(),"instructions and audits save and validate")
	machine.instruction.rev=0
	check(not Audit.valid_state(model.s),"a crafted revision is refused")
	if failures.is_empty(): print("PASS: process audit %d checks: ACC-3542." % checks)
	quit(1 if not failures.is_empty() else 0)
