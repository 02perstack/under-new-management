extends "res://tests/test_case.gd"
## Risk register: bounded, ordinal, read-only evidence, optional save section.
const Model=preload("res://game/sim/simulation.gd")
const Risks=preload("res://game/sim/risk_register.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Draws=preload("res://game/sim/draws.gd")

func entry(link: Dictionary) -> Dictionary:
	return {"title":"Supplier slips","cause":"Single source","event":"Delivery 2 days late","consequence":"Line starved","owner":"GM","controls":["Second supplier"],
		"likelihood":4,"impact":4,"residual_likelihood":2,"residual_impact":4,"link":link}

## Jumps the clock to the end of `periods` periods and lets the register settle them (campaign ticks stop at shift end).
func go(model, periods: int) -> void:
	model.s.minute=periods*Risks.PERIOD_MINUTES
	Risks.advance(model)

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(Risks.valid_state(m.s) and not m.s.has("risk_register"),"old save: no section, valid")
	var el: Dictionary=Risks.expected_loss(10,2000,60,500)
	check(el.expected==200.0 and el.mitigated==50.0 and el.combined==110.0,"#126 arithmetic: $200 expected, $110 combined")
	# Seeded events and the paired mitigation proof (#126 criteria 2-3).
	var t: Dictionary=Risks.paired_trial(7,"x",10,2000,60,500,200)
	var expect: Array=[]
	for p in 200: if Draws.unit(7,"risk_event","x",p)<0.1: expect.append(p)
	check(t.events==expect and not expect.is_empty() and expect.size()<200,"events are the keyed draws, not a counter: %d of 200" % expect.size())
	check(Risks.paired_trial(7,"x",10,2000,60,500,200).events==t.events and Risks.paired_trial(8,"x",10,2000,60,500,200).events!=t.events,"same seed same luck; another seed differs")
	check(t.unmitigated_loss==expect.size()*2000 and t.mitigated_loss==expect.size()*500+60*200 and t.saved==t.unmitigated_loss-t.mitigated_loss,"traced losses with the mitigation cost every period")
	check(t.saved>0 and Risks.paired_trial(7,"x",10,2000,60,500,200).expected.combined==110.0,"mitigation reduces the realised loss over many periods; expected combined stays $110")
	var calm: Dictionary=Risks.paired_trial(7,"x",0,2000,60,500,10)
	check(calm.events.is_empty() and calm.saved==-600,"no event: the mitigation only cost money, no guaranteed protection")
	check(Risks.paired_trial(7,"x",100,2000,60,500,5).events.size()==5,"certain risk hits every period")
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
	# Quantified entries: own probability and dollar impact, realised events posted to the ledger, shared class seed.
	var q=Model.new()
	q.start_business(1)
	var spec: Dictionary=entry({"kind":"none","ref":""})
	spec.merge({"probability_pct":50,"impact_dollars":1000,"residual_probability_pct":20,"residual_impact_dollars":600,"mitigation_cost":30})
	var bad_q: Dictionary=spec.duplicate()
	bad_q.residual_impact_dollars=2000
	check(Risks.add(q,bad_q).contains("raise"),"a control cannot raise the dollar impact")
	bad_q=spec.duplicate()
	bad_q.erase("mitigation_cost")
	check(Risks.add(q,bad_q).contains("every"),"quantified fields are all or none")
	bad_q=spec.duplicate()
	bad_q.probability_pct=101
	check(Risks.add(q,bad_q).contains("percent"),"probability is 0-100")
	bad_q=spec.duplicate()
	bad_q.controls=[]
	check(Risks.add(q,bad_q).contains("control"),"a lower residual needs a control, quantified too")
	check(Risks.add(q,spec).begins_with("R-01") and Risks.is_quantified(q.s.risk_register.entries[0]),"quantified risk recorded")
	var other: Dictionary=spec.duplicate()
	other.title="Second risk"
	other.probability_pct=10
	Risks.add(q,other)
	for i in Risks.PERIOD_MINUTES: q.tick()
	check(q.s.risk_register.entries[0].settled==1,"the sim tick settles a closed period (caller)")
	go(q,5)
	var cash_before: float=q.s.cash
	check(q.s.risk_register.entries[0].settled==5 and Risks.settle(q)==0,"five periods settled once; settling again posts nothing")
	check(Ledger.reconciles(q.s) and Ledger.valid_state(q.s),"ledger still balances and reconciles")
	var e0: Dictionary=q.s.risk_register.entries[0]
	var o: Dictionary=Risks.outcome(q,e0)
	var hits: int=0
	for p in range(e0.start_period,e0.start_period+5): if Draws.chance(0.5,1,"risk_event","R-01",p): hits+=1
	check(o.periods==5 and o.events==hits and o.realised_cents==hits*100000 and o.unmitigated_cents==hits*100000 and o.forecast_cents==5*50000,"realised is the ledger sum of the keyed hits; forecast is the expected value")
	var refs: Array=q.s.ledger.entries.filter(func(en): return en.kind=="risk_event").map(func(en): return en.ref)
	check(refs.size()>=hits and refs.size()==refs.filter(func(r): return refs.count(r)==1).size(),"each realised event is its own entry with a unique ref")
	# Control in force: cost every period, residual figures, same draws.
	check(Risks.activate_control(q,1).contains("starts in period") and Risks.activate_control(q,1).contains("already"),"control activated once")
	var from: int=q.s.risk_register.entries[0].active_from
	go(q,9)
	e0=q.s.risk_register.entries[0]
	var o2: Dictionary=Risks.outcome(q,e0)
	var controlled_cost: int=0
	var expect_cents: int=0
	for p in range(e0.start_period,e0.settled):
		var on: bool=p>=from
		if on: controlled_cost+=3000
		expect_cents+=(3000 if on else 0)+(60000 if Draws.chance(0.2,1,"risk_event","R-01",p) else 0) if on else (100000 if Draws.chance(0.5,1,"risk_event","R-01",p) else 0)
	check(o2.realised_cents==expect_cents and o2.periods==9,"realised cost is control cost plus residual-impact events, from the ledger")
	var ctl: int=0
	for en in q.s.ledger.entries: if en.kind=="risk_control": ctl+=int(en.lines[0].debit_cents)
	check(ctl==controlled_cost and ctl>0,"control cost posts every controlled period")
	# Shared events: two firms with the same class seed and different decisions see identical events.
	var firm_a=Model.new()
	var firm_b=Model.new()
	for firm in [firm_a,firm_b]:
		firm.start_business(1)
		firm.s.class_seed=77
		Risks.add(firm,spec)
	go(firm_a,3)
	firm_b.s.cash-=500.0
	go(firm_b,3)
	var seen=func(f): return f.s.ledger.entries.filter(func(en): return en.kind=="risk_event").map(func(en): return en.ref)
	check(seen.call(firm_a)==seen.call(firm_b),"two firms with one class seed face identical events")
	firm_a.s.class_seed=78
	check(Risks.external_seed(firm_a)==78 and Risks.external_seed(q)==1,"class seed overrides; otherwise the register's own seed")
	check(Model.valid_systems(q.s),"register valid as a registered system")
	var again=Model.new()
	again.s=JSON.parse_string(JSON.stringify(q.s))
	check(Risks.valid_state(again.s) and Risks.outcome(again,again.s.risk_register.entries[0])==Risks.outcome(q,q.s.risk_register.entries[0]),"quantified entries and outcomes survive save and reload")
	again.s.risk_register.entries[0].probability_pct=500
	check(not Risks.valid_state(again.s),"corrupt probability rejected")
	check(before!=JSON.stringify(m.s),"sanity")
	if failures.is_empty(): print("Risk register: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)
