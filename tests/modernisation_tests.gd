extends "res://tests/test_case.gd"
## ACC-3580 (#1295) stock tracking by zone; ACC-3581 (#1296) conditional operating rule;
## ACC-3582 (#1297) automatic inspection at a gate; ACC-3583 (#1298) buying and reviewing a transfer link.

const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const Tracking=preload("res://game/sim/stock_tracking.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Rules=preload("res://game/sim/operating_rules.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Adoption=preload("res://game/sim/transfer_adoption.gd")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func run() -> void:
	stock_tracking()
	operating_rule()
	automatic_inspection()
	transfer_link()
	print("Modernisation: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: modernisation %d checks: ACC-3580 zone stock tracking; ACC-3581 operating rule; ACC-3582 automatic inspection; ACC-3583 transfer link review." % checks)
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

func gated() -> Variant:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	model.s.workers[3].skills.append(2)
	check(Gates.configure(model,{"gauges":[{"name":"Caliper","interval":100000}],"gates":[{"id":"G1","name":"Gate","stage":2,"every":1,"gauge":"Caliper"}]}).is_empty(),"gate fixture loads")
	model.s.workers[3].role="quality"
	return model

## One batch reaches the gate with material behind it.
func arrive(model) -> Dictionary:
	var job: Dictionary=model.s.jobs[0].duplicate(true)
	job.id=model.s.jobs.size()
	for field in ["gate_due","ncr","auto_checked"]: job.erase(field)
	model.s.jobs.append(job)
	job.stage=2
	job.status="Waiting"
	model.ensure_material_lots()
	job.material_lots=[{"id":0,"units":1}]
	Gates.on_arrival(model,job)
	return job

func automatic_inspection() -> void:
	var model=gated()
	var manual: Dictionary=arrive(model)
	model.s.minute+=8
	Gates.record_test(model,int(manual.id),3,true,"Measured by hand.")
	var cash: float=model.s.cash
	check(Gates.install_auto(model,"G1",3).contains("installed") and model.s.cash==cash-Gates.AUTO_COST,"the automatic check costs capital: %s" % Gates.install_auto(model,"G1",3))
	var jobs: Array=[]
	for index in 40:
		var job: Dictionary=arrive(model)
		model.s.minute+=Gates.AUTO_MINUTES
		Gates.advance(model)
		Gates.advance(model)
		jobs.append(job)
	var stats: Dictionary=Gates.gate(model,"G1").stats
	check(stats.auto.batches==40 and stats.auto.minutes<stats.manual.minutes*40 and stats.manual.minutes==8,"automatic batches wait less: %s" % stats)
	check(stats.auto.holds>0 and stats.auto.holds<20,"some good batches are held: %s" % stats)
	var held: Array=jobs.filter(func(job): return job.has("ncr"))
	check(held.size()==stats.auto.holds and held.all(func(job): return job.has("gate_due")),"each hold opens a nonconformance and keeps the batch at the gate")
	var id: int=int(held[0].ncr)
	check(Gates.contain(model,id,"order",3).contains("contained"),"containment is unchanged")
	check(Gates.dispose(model,id,int(held[0].id),"use_as_is",3,"Good part.").contains("general manager"),"the concession still needs its authority")
	Gates.gate(model,"G1").auto.calibrated_at=0
	model.s.minute=maxi(int(model.s.minute),Gates.AUTO_INTERVAL+1)
	var late: Dictionary=arrive(model)
	model.s.minute+=20
	Gates.advance(model)
	check(late.has("gate_due") and not late.has("ncr") and not late.has("auto_checked"),"an overdue check passes nothing")
	check(Gates.record_test(model,int(late.id),-1,true,"x",true).contains("out of calibration"),"it refuses with the calibration reason")
	check(Gates.calibrate_auto(model,"G1",3).contains("calibrated"),"a tester calibrates it")
	Gates.advance(model)
	check(late.has("auto_checked"),"the waiting batch is then checked")
	round_trip(model,"automatic inspection")

## Every order once, none lost, and none on a link that does not exist.
func sound(model, orders: int, label: String) -> void:
	var seen: Dictionary={}
	for job in model.s.jobs: seen[int(job.id)]=true
	check(seen.size()==orders and model.s.jobs.size()==orders,label+": no work lost or duplicated")
	check(model.s.jobs.all(func(job): return job.status!="Automated transfer" or int(job.transfer_link)<model.s.links.size()),label+": every batch in transit is on a link")

func transfer_link() -> void:
	var model=Model.new()
	model.start_business(1)
	set_cash(model,5000.0)
	var choices: Array=Adoption.options(model)
	check(not choices.is_empty(),"the floor offers a link to buy")
	if choices.is_empty(): return
	var pair: Array=choices[0]
	check(not Adoption.buy(model,pair[0],pair[1],"output",99).is_empty() and not model.s.has("links") or model.s.links.is_empty(),"a link needs a stated result")
	var cash: float=model.s.cash
	check(Adoption.buy(model,pair[0],pair[1],"output",1).is_empty() and model.s.cash==cash-Adoption.COST,"buying records the expectation and costs capital")
	var link: Dictionary=model.s.links[0]
	link.outages=[[0,5]]
	var orders: int=model.s.jobs.size()
	for minute in Adoption.REVIEW_MINUTES:
		model.tick()
		if model.s.jobs.size()>orders: orders=model.s.jobs.size()
	var record: Dictionary=link.adoption
	check(record.left==0 and record.minutes==Adoption.REVIEW_MINUTES and record.outage_minutes>0,"the window closes and counts the outage: %s" % record)
	check(record.throughput>0,"batches crossed the bought link: %s" % record)
	sound(model,orders,"after the window")
	round_trip(model,"transfer link")
	# Blocked destination: a batch already there keeps the next one waiting on the link.
	var first: Dictionary=model.s.jobs[0]
	var second: Dictionary=model.s.jobs[1]
	first.status="Waiting"
	first.cell=link.to.duplicate()
	second.status="Automated transfer"
	second.transfer_link=0
	second.transfer_remaining=0
	check(model.belt_buffer_full(link),"the destination is blocked")
	Adoption.restart(record)
	model.advance_automated_transfers()
	Adoption.advance(model)
	check(second.status=="Automated transfer" and record.blocked_minutes==1,"a blocked destination holds the batch: %s" % record)
	check(not Adoption.decide(model,0,"remove").is_empty(),"an occupied link cannot be removed")
	first.cell=[0,0]
	model.advance_automated_transfers()
	check(second.status=="Waiting" and second.cell==link.to,"it arrives once the destination clears")
	record.left=0
	var minutes: int=link.minutes
	check(Adoption.decide(model,0,"retrain").is_empty() and link.minutes==minutes-Adoption.LEARNING_MINUTES and record.left==Adoption.REVIEW_MINUTES,"retraining speeds it and measures again")
	record.left=0
	check(Adoption.decide(model,0,"keep").is_empty() and record.decision=="keep","the manager can keep it")
	check(Adoption.decide(model,0,"remove").is_empty() and model.s.links.is_empty(),"or remove it")
	sound(model,orders,"after removal")
