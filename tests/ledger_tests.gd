extends SceneTree

## #167: the double-entry ledger. WIM-FIN-REF-001 replays through post(); refusals change nothing; the live
## finance path posts every cash and receivable movement; saves, old saves and Ghost copies keep one journal.
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
var failures=0

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures+=1
		printerr(message)

func lines(pairs: Array) -> Array:
	return pairs.map(func(p): return {"account":p[0],"debit_cents":maxi(p[1],0),"credit_cents":maxi(-p[1],0)})

func _initialize():
	# WIM-FIN-REF-001, positive debit; names map raw_inventory/wip/finished_goods/cost_of_sales/equity directly.
	var ref: Array=[["capital",[["cash",1000000],["equity",-1000000]]],["purchase_on_credit",[["raw_inventory",200000],["payables",-200000]]],
		["issue_material",[["wip",120000],["raw_inventory",-120000]]],["pay_direct_labour",[["wip",80000],["cash",-80000]]],
		["complete_production",[["finished_goods",200000],["wip",-200000]]],
		["deliver_on_credit",[["receivables",350000],["revenue",-350000],["cost_of_sales",200000],["finished_goods",-200000]]],
		["collect_invoice",[["cash",350000],["receivables",-350000]]],["pay_supplier",[["payables",200000],["cash",-200000]]]]
	var model=Model.new()
	model.s.erase("cash")
	model.s[Ledger.KEY]=Ledger.empty()
	for event in ref: expect(Ledger.post(model,lines(event[1]),{"minute":0,"kind":"ref","ref":event[0]}).is_empty(),"Balanced post %s succeeds." % event[0])
	var final: Array=[1070000,0,80000,0,0,0,-1000000,-350000,200000]
	var names: Array=["cash","receivables","raw_inventory","wip","finished_goods","payables","equity","revenue","cost_of_sales"]
	for i in names.size(): expect(Ledger.balance(model,names[i])==final[i],"%s balance is %d, got %d." % [names[i],final[i],Ledger.balance(model,names[i])])
	var before: String=JSON.stringify(model.s)
	var refusals: Array=[
		[lines(ref[6][1]),"collect_invoice","already posted"],
		[lines([["cash",350001],["receivables",-350001]]),"collect_invoice","different amounts"],
		[lines([["cash",100],["revenue",-99]]),"x1","differ"],
		[lines([["petty",100],["cash",-100]]),"x2","Unknown account"],
		[[{"account":"cash","debit_cents":1.5,"credit_cents":0},{"account":"equity","debit_cents":0,"credit_cents":1.5}],"x3","whole"],
		[[{"account":"cash","debit_cents":-100,"credit_cents":0},{"account":"equity","debit_cents":-100,"credit_cents":0}],"x4","whole"],
		[[{"account":"cash","debit_cents":Ledger.MAX_CENTS,"credit_cents":0},{"account":"cash","debit_cents":Ledger.MAX_CENTS,"credit_cents":0},{"account":"equity","debit_cents":0,"credit_cents":1}],"x5","whole"],
		[[{"account":"cash","debit_cents":0,"credit_cents":0},{"account":"equity","debit_cents":0,"credit_cents":0}],"x6","either"],
		[lines([["cash",100]]),"x7","two lines"],
	]
	for refusal in refusals:
		var reason: String=Ledger.post(model,refusal[0],{"minute":0,"kind":"ref","ref":refusal[1]})
		expect(reason.contains(refusal[2]) and JSON.stringify(model.s)==before,"Refusal '%s' is returned and changes nothing: %s" % [refusal[2],reason])
	expect(not Ledger.post(model,lines([["cash",1],["equity",-1]]),{"minute":0,"kind":"","ref":"y"}).is_empty() and JSON.stringify(model.s)==before,"An entry without an event is refused.")

	# Live finance path: every movement reconciles; the state check catches a direct cash edit.
	var game=Model.new()
	game.start_business(1)
	game.s.cap=1
	var order: Dictionary=game.s.jobs[0]
	while (not order.has("paid_at") or game.s.minute<=Ledger.ACCRUAL_MINUTES) and not game.shift_ended():
		game.tick()
		if not game.validate_state():
			expect(false,"Minute %d: %s" % [game.s.minute,game.state_problem()])
			break
	var kinds: Dictionary={}
	for entry in game.s.ledger.entries: kinds[entry.kind]=true
	expect(order.has("paid_at") and kinds.has("invoice") and kinds.has("collect") and kinds.has("spend"),"A shift posts invoices, collections and spending: %s" % str(kinds.keys()))
	expect(Ledger.balance(game,"revenue")==-int(game.s.earned)*100,"Revenue matches the invoiced total.")
	var accrued: float=0.0
	for account in game.s.ledger.pending: accrued+=float(game.s.ledger.pending[account])/Ledger.MICRO
	expect(game.s.ledger.entries.filter(func(e): return e.kind=="spend").size()<=game.s.minute/Ledger.ACCRUAL_MINUTES*Ledger.ACCOUNTS.size(),"Routine spending posts at most once per account per hour.")
	expect(absf(game.s.cash*100.0-Ledger.balance(game,"cash")-float(game.s.ledger.residual)/Ledger.MICRO+accrued)<0.01 and Ledger.balance(game,"receivables")==int(game.s.finance.receivables)*100,"Cash and receivables reconcile.")
	# #168: wages of workers who processed an order go to wip, the rest stay in wages; no wage is lost or counted twice.
	# Direct labour posts to wip per order (entries of kind "labor", which then move on with the order); the rest is unposted accrual.
	var posted_labour: int=0
	for entry in game.s.ledger.entries:
		if entry.kind=="labor": posted_labour+=int(entry.lines[0].debit_cents)
	var wage_cents: float=float(posted_labour+Ledger.balance(game,"wages"))+float(int(game.s.ledger.pending.wip)+int(game.s.ledger.pending.wages))/Ledger.MICRO
	expect(game.s.minute<=Model.SHIFT_LENGTH and absf(wage_cents-float(game.s.finance.shift.labor)*100.0)<1.0,"Direct plus indirect wages equal the shift's labour spend: %f vs %f." % [wage_cents,float(game.s.finance.shift.labor)*100.0])
	expect(posted_labour+int(game.s.ledger.pending.wip)/Ledger.MICRO>0 and Ledger.balance(game,"wages")+int(game.s.ledger.pending.wages)/Ledger.MICRO>0,"Processing wages reach wip while idle wages stay in wages.")
	var probe=Model.new()
	probe.start_business(1)
	probe.s.minute=10
	probe.s.workers[0].direct_paid=9
	expect(probe.direct_wage_at(9)==probe.worker_wage(probe.s.workers[0]) and probe.direct_wage_at(10)==0.0,"Only the minute a worker processed is capitalised.")
	var copy=game.copy_model()
	copy.spend(10,"upkeep")
	expect(int(copy.s.ledger.pending.get("upkeep",0))==int(game.s.ledger.pending.get("upkeep",0))+1000*Ledger.MICRO,"A Ghost copy accrues to its own journal.")
	copy.s.minute+=Ledger.ACCRUAL_MINUTES
	copy.spend(0,"upkeep")
	expect(copy.s.ledger.entries.size()>game.s.ledger.entries.size() and Ledger.balance(copy,"upkeep")>=Ledger.balance(game,"upkeep")+1000 and copy.validate_state() and game.validate_state(),"The next hour posts the copy's accrual; the original is untouched.")
	game.s.cash+=1
	expect(not game.validate_state(),"A cash edit that bypasses the ledger fails the state check.")
	game.s.cash-=1

	# Save, reload and an old save without a ledger.
	var loaded=Model.migrate_state(JSON.parse_string(JSON.stringify(game.s)))
	expect(SaveValidation.check_state(loaded) and JSON.stringify(loaded.ledger.accounts)==JSON.stringify(JSON.parse_string(JSON.stringify(game.s.ledger.accounts))),"A saved journal reloads and replays.")
	expect(Ledger.valid_journal(loaded),"The saved journal replays to its snapshot.")
	loaded.ledger.entries[1].lines[0].debit_cents+=1
	expect(not Ledger.valid_journal(loaded),"A tampered journal does not replay.")
	loaded.ledger.accounts.cash+=1
	expect(not SaveValidation.check_state(loaded),"An unbalanced snapshot is refused on load.")
	var old: Dictionary=JSON.parse_string(JSON.stringify(game.s))
	old.erase("ledger")
	old.save_format=3
	old=Model.migrate_state(old)
	var reopened=Model.new()
	reopened.s=old
	expect(old.ledger.entries.size()==1 and Ledger.balance(reopened,"receivables")==int(old.finance.receivables)*100 and Ledger.valid_journal(old),"An old save opens its journal from cash and receivables.")
	print("Ledger: %d failures." % failures)
	quit(1 if failures>0 else 0)
