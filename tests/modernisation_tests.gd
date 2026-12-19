extends "res://tests/test_case.gd"
## ACC-3580 (#1295) stock tracking by zone; ACC-3581 (#1296) conditional operating rule.

const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const Tracking=preload("res://game/sim/stock_tracking.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Rules=preload("res://game/sim/operating_rules.gd")
const Delegation=preload("res://game/sim/delegation.gd")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func run() -> void:
	stock_tracking()
	operating_rule()
	print("Modernisation: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: modernisation %d checks: ACC-3580 zone stock tracking; ACC-3581 operating rule." % checks)
	quit(0 if failures.is_empty() else 1)

func round_trip(model, label: String) -> void:
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored),label+": state survives a save and reload %s" % Save.problem(restored))

func stocked() -> Variant:
	var model=Model.new()
	var error: String=Ledger.configure(model,{"items":{"BOLT@1":{"unit":"ea"}},"zones":[{"id":"A","kind":"raw","capacity":1000,"cell":[1,1]},{"id":"B","kind":"raw","capacity":1000,"cell":[2,1]}],
		"opening":[{"item":"BOLT@1","quantity":200,"zone":"A"},{"item":"BOLT@1","quantity":200,"zone":"B"}]})
	check(error.is_empty(),"fixture ledger loads: "+error)
	return model

func counts(model, zone_id: String, times: int) -> void:
	for attempt in times: Tracking.count(model,zone_id,"BOLT@1",200)

func stock_tracking() -> void:
	var model=stocked()
	var ledger: Dictionary=model.s[Ledger.KEY]
	check(not Tracking.adopt(model,"A").is_empty(),"a scanner needs a paper baseline first")
	check(Tracking.compare(model,"A").is_empty(),"paper counts can be timed")
	counts(model,"A",20)
	var before: Dictionary=Tracking.summary(model,"A").paper
	check(before.counts==20 and before.minutes==44.0 and before.difference>0,"paper counts take time and leave differences: %s" % before)
	var cash: float=model.s.cash
	check(Tracking.adopt(model,"A").is_empty() and model.s.cash==cash-Tracking.COST,"a scanner costs cash once")
	check(Tracking.count(model,"A","BOLT@1",200).method=="paper","an untrained shift sees no benefit")
	check(Tracking.train(model,0).is_empty(),"training starts")
	check(Tracking.scanner(model)==-1,"training takes its minutes")
	model.s.running=true
	for minute in Tracking.TRAIN_MINUTES+1: model.tick()
	check(Tracking.scanner(model)==0,"the trained person can scan: %s" % model.s.workers[0])
	counts(model,"A",20)
	var after: Dictionary=Tracking.summary(model,"A").scan
	check(after.counts==20 and after.minutes<before.minutes and after.difference<before.difference,"scanning is faster and cleaner: %s" % after)
	check(Tracking.record(model,"B").is_empty() and not Tracking.count(model,"B","BOLT@1",200).has("minutes"),"the other zone is unchanged")
	check(Ledger.reconcile(ledger).is_empty(),"counts stay in the one stock record")
	var held: int=0
	for lot in ledger.lots: held+=int(lot.quantity)
	check(held==Ledger.on_hand(ledger,"BOLT@1",int(model.s.minute)) and not model.s.has("tracking") and ledger.tracking.A.keys()==["scanning","total","counts"],"tracking holds no quantity of its own")
	round_trip(model,"stock tracking")

func operating_rule() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	check(Rules.set_rule(model,0,4,1500).is_empty(),"a rule is written from fixed choices")
	set_stock(model,0,10)
	Rules.advance(model)
	check(Rules.rule(model,0).firings.is_empty(),"it stays quiet while stock is above the level")
	set_stock(model,0,1)
	Rules.advance(model)
	check(Rules.rule(model,0).firings[0].result=="escalated" and model.s.supply.incoming.is_empty(),"with nobody holding the role it escalates and buys nothing")
	Rules.advance(model)
	check(Rules.rule(model,0).firings.size()==1,"one refusal is logged once")
	Delegation.appoint(model,"dock",0,1,1500)
	check(Rules.set_rule(model,0,4,0).is_empty(),"the limit can be rewritten")
	Rules.advance(model)
	check(Rules.rule(model,0).firings.back().result=="escalated" and Rules.rule(model,0).firings.back().note.contains("limit") and model.s.supply.incoming.is_empty(),"over its own limit it escalates")
	Delegation.appoint(model,"dock",0,1,0)
	Rules.set_rule(model,0,4,1500)
	Rules.advance(model)
	check(Rules.rule(model,0).firings.back().result=="escalated" and Delegation.audit_lines(model).any(func(line): return line.contains("refused")),"the role limit refuses it and the refusal is audited")
	Delegation.appoint(model,"dock",0,1,1500)
	Rules.set_rule(model,0,4,1500)
	var cash: float=model.s.cash
	Rules.advance(model)
	Rules.advance(model)
	check(model.s.supply.incoming.size()==1 and model.s.cash==cash-model.material_quote(0,0) and Delegation.remaining(model,"dock")==1500-model.material_quote(0,0),"within both limits it orders once, through the role's budget")
	check(Rules.switch_off(model,0).is_empty(),"it can be switched off")
	model.s.supply.incoming.clear()
	var fired: int=Rules.rule(model,0).firings.size()
	Rules.advance(model)
	check(Rules.rule(model,0).firings.size()==fired and model.s.supply.incoming.is_empty(),"a switched off rule does nothing")
	round_trip(model,"operating rule")
