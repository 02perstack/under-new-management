extends "res://tests/test_case.gd"
## ACC-3580 (#1295) stock tracking by zone.

const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const Tracking=preload("res://game/sim/stock_tracking.gd")
const Save=preload("res://game/sim/save_validation.gd")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func run() -> void:
	stock_tracking()
	print("Modernisation: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: modernisation %d checks: ACC-3580 zone stock tracking." % checks)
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
