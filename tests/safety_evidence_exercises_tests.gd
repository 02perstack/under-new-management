extends "res://tests/test_case.gd"
const Model=preload("res://game/sim/simulation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Exercise=preload("res://game/sim/safety_evidence_exercises.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(Safety.configure(m,[{"station":0,"minute":10,"hazard":"Spill","control_minutes":5}]).is_empty(),"incident configured")
	check(Exercise.evidence(m,0).is_empty(),"future event hidden")
	m.s.minute=5
	Safety.report(m,0,0,"Spill","Liquid near the machine","concern",false)
	m.s.minute=10
	Safety.report(m,1,0,"Guard fault","Guard rattled","concern",false)
	Safety.report(m,1,1,"Spill","Other machine","concern",false)
	Hazards.add_area(m,0,"spill",3)
	var before: String=JSON.stringify(m.s)
	var cards: Array=Exercise.evidence(m,0)
	var ids: Array=cards.map(func(row): return row.id)
	check("event" in ids and "report:1" in ids and "report:2" in ids and "report:3" not in ids,"only relevant observed records")
	check(Exercise.differing_accounts(cards)==[["report:1","report:2"]],"different worker observations surfaced without alleging dishonesty")
	var order: Dictionary=Exercise.reconstruct(cards,["report:1","event","report:2"])
	check(order.complete and order.chronology_consistent and order.same_minute.size()==1,"timestamp order and simultaneous events")
	check(not order.causation_established and not order.historical_conditions_established,"chronology is not proof of cause")
	var reversed: Dictionary=Exercise.reconstruct(cards,["event","report:2","report:1"])
	check(reversed.complete and not reversed.chronology_consistent and reversed.inversions.size()==2,"inverted pair identified")
	var invalid: Dictionary=Exercise.reconstruct(cards,["report:1","report:1","invented"])
	check(not invalid.complete and invalid.invalid.size()==2 and invalid.missing.size()==2,"duplicate, invented and missing cards")
	var packets: Dictionary=Exercise.role_packets(cards)
	check(packets.worker.size()==2 and packets.supervisor.size()==1 and not packets.investigator.is_empty(),"complementary role evidence")
	check(packets.investigator[0].minute==-1,"current condition cannot be dated to incident")
	var current_id: String=packets.investigator[0].id
	check(not Exercise.reconstruct(cards,["report:1","event","report:2",current_id]).complete,"present condition cannot be inserted into historical sequence")
	var choices: Array=Exercise.compare_choices(cards,[{"evidence":["event"],"protection":"","check":""},
		{"evidence":["report:1","event",current_id,current_id],"protection":"Keep the affected area stopped","check":"Inspect the source and verify the fix"},
		{"evidence":["unknown"],"protection":null}])
	check(choices[0].roles_missing.size()==2 and not choices[0].protection_planned,"incomplete response visible")
	check(choices[1].roles_missing.is_empty() and choices[1].cited.size()==3 and choices[1].protection_planned and choices[1].check_planned,"collaborative response covers all roles")
	check(choices[2].unknown==["unknown"] and not choices[2].check_planned,"invented evidence not credited")
	check(choices.all(func(row): return not row.authorises_restart),"exercise never releases a safety hold")
	var checklist: Array=Exercise.compare_choices(cards,[{"safeguards":["preserve_reports","invented"]},{"safeguards":Exercise.SAFEGUARDS}])
	check(checklist[0].missing_safeguards.size()==4 and checklist[0].unknown_safeguards==["invented"],"explicit safeguards surfaced, not presumed")
	check(checklist[1].missing_safeguards.is_empty() and not checklist[1].authorises_restart,"complete checklist is still not restart authority")
	var incident: Dictionary=m.s.safety_incidents[0]
	m.s.minute=15
	incident.controlled_at=15
	var later: Array=Exercise.evidence(m,0)
	check(later.any(func(row): return row.id=="control" and row.kind=="control" and row.minute==15),"recorded control action appears only when observed")
	incident.erase("controlled_at")
	m.s.minute=10
	for step in Exercise.facilitator_steps():
		check(Exercise.LABELS.has(step) and not Exercise.LABELS[step].es.is_empty(),"bilingual facilitator step")
	for row in cards:
		check(Exercise.LABELS.has(row.kind) and not Exercise.LABELS[row.kind].es.is_empty(),"bilingual evidence label")
	packets.worker[0].data.note="changed"
	check(JSON.stringify(m.s)==before and cards.filter(func(row): return row.id=="report:1")[0].data.note=="Liquid near the machine","no model mutation or shared packet data")
	if failures.is_empty(): print("PASS: safety evidence exercises, %d checks." % checks)
	quit(0 if failures.is_empty() else 1)
