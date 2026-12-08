extends "res://tests/test_case.gd"
## Risk register: bounded, ordinal, read-only evidence, optional save section.
const Model=preload("res://game/sim/simulation.gd")
const Risks=preload("res://game/sim/risk_register.gd")
const Hazards=preload("res://game/sim/hazards.gd")

func entry(link: Dictionary) -> Dictionary:
	return {"title":"Supplier slips","cause":"Single source","event":"Delivery 2 days late","consequence":"Line starved","owner":"GM","controls":["Second supplier"],
		"likelihood":4,"impact":4,"residual_likelihood":2,"residual_impact":4,"link":link}

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(Risks.valid_state(m.s) and not m.s.has("risk_register"),"old save: no section, valid")
	var el: Dictionary=Risks.expected_loss(10,2000,60,500)
	check(el.expected==200.0 and el.mitigated==50.0 and el.combined==110.0,"#126 arithmetic: $200 expected, $110 combined")
	check(Risks.rating(4,4)=="high" and Risks.rating(2,4)=="medium" and Risks.rating(1,4)=="low" and Risks.rating(3,3)=="medium","ordinal bands")
	var before: String=JSON.stringify(m.s)
	check(Risks.add(m,entry({"kind":"supplier","ref":"Standard"})).begins_with("R-01 recorded") and Risks.add(m,entry({"kind":"none","ref":""})).begins_with("R-02"),"entries recorded")
	check(Risks.evidence(m,m.s.risk_register.entries[0]).begins_with("No deliveries"),"supplier evidence read")
	var bad: Dictionary=entry({"kind":"none","ref":""})
	bad.residual_impact=5
	check(Risks.add(m,bad).contains("raise"),"controls cannot raise a rating")
	bad=entry({"kind":"none","ref":""})
	bad.controls=[]
	check(Risks.add(m,bad).contains("control"),"lower residual needs a control")
	bad=entry({"kind":"bogus","ref":""})
	check(Risks.add(m,bad).contains("Link"),"unknown link refused")
	for i in 30: Risks.add(m,entry({"kind":"none","ref":""}))
	check(m.s.risk_register.entries.size()==Risks.MAX_ENTRIES,"register is bounded")
	check(Risks.valid_state(m.s),"valid with entries")
	Hazards.add_area(m,0,"noise",2)
	var snap: String=JSON.stringify([m.s.get("hazards"),m.s.get("supply"),m.s.get("maintenance")])
	var h: Dictionary=entry({"kind":"hazard","ref":"1"})
	Risks.evidence(m,h)
	h.link.kind="maintenance"
	h.link.ref="0"
	check(Risks.evidence(m,h).contains("open work order") and Risks.evidence(m,entry({"kind":"hazard","ref":"1"})).contains("100%"),"hazard and maintenance evidence")
	check(snap==JSON.stringify([m.s.get("hazards"),m.s.get("supply"),m.s.get("maintenance")]),"evidence reads only")
	var reload=Model.new()
	reload.s=JSON.parse_string(JSON.stringify(m.s))
	check(Risks.valid_state(reload.s),"section survives save and reload")
	reload.s.risk_register.entries[0].likelihood=9
	check(not Risks.valid_state(reload.s),"corrupt rating rejected")
	check(before!=JSON.stringify(m.s),"sanity")
	if failures.is_empty(): print("Risk register: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)
