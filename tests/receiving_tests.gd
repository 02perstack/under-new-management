extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const Receiving=preload("res://game/sim/receiving.gd")
const Main=preload("res://main.tscn")
const Simulation=preload("res://game/sim/simulation.gd")

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

## #2155: no suite noticed when a check-in left rejected goods in the books.
func rejected_goods_leave_the_books() -> void:
	var model=Scenario.parse(FileAccess.get_file_as_string("res://Training/short-delivery.json")).model
	var receiving: Dictionary=model.s.supply.receiving
	model.buy_material(1)
	var checked: bool=false
	for minute in range(600):
		if receiving.dock.has("cost") and model.check_in_delivery(0,1).begins_with("Checked in"):
			checked=true
			break
		if not receiving.dock.is_empty() and not receiving.dock.has("cost"): model.check_in_delivery(int(receiving.dock.units) if receiving.dock.get("requires_inspection",false) else 0,0)
		model.tick()
	var problem: String=Simulation.Ledger.custody_problem(model.s)
	assert(checked and problem=="","a rejected unit of a bought delivery is written off: "+problem)

func run() -> void:
	rejected_goods_leave_the_books()
	ledger_receiving_acceptance()
	replenishment_rule()
	zone_capacity_is_hard()
	var source=FileAccess.get_file_as_string("res://Training/short-delivery.json")
	var parsed=Scenario.parse(source)
	assert(parsed.has("model"),str(parsed.get("error","")))
	var model=parsed.model
	var baseline=model.copy_model()
	for minute in range(10):
		model.tick()
		baseline.tick()
	var receiving: Dictionary=model.s.supply.receiving
	assert(receiving.dock.units==7 and receiving.dock.unloaded_at==14)
	assert(model.s.supply.incoming[0].arrival==10 and model.s.supply.stock==[4,0,0])
	assert(model.check_in_delivery(7,0).begins_with("Wait"))
	var restored=Variants.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":baseline.s})))
	assert(restored.has("plan") and restored.plan.s.supply.receiving==receiving)
	var malformed=model.copy_model()
	malformed.s.supply.receiving.dock.unloaded_at="now"
	assert(not malformed.validate_state() and Variants.restore_models({"plan":malformed.s,"baseline":baseline.s}).has("error"))
	for minute in range(4):
		model.tick()
		baseline.tick()
	assert(model.check_in_delivery(0,0).begins_with("Hold or reject"))
	assert(model.check_in_delivery(7,1).begins_with("Held and rejected"))
	assert(model.check_in_delivery(6,1).begins_with("Checked in 7 of 10"))
	assert(receiving.receipts[0].rejected==1 and model.s.supply.stock==[4,6,0])
	# HF-09: a short receipt names the unreleased orders it moves, in due order, and traces each one.
	assert(receiving.receipts[0].schedule_impact==[0,1])
	var crafted=model.copy_model()
	crafted.s.supply.receiving.receipts[0].schedule_impact=[0,99]
	assert(not crafted.validate_state() and not Simulation.valid_systems(crafted.s))
	var kits: Dictionary=model.receipt_schedule_impact(1)
	assert(kits.affected.map(func(row): return row.job)==[0,1] and kits.affected.all(func(row): return row.at_risk and row.earliest_start==-1))
	assert(model.s.jobs[0].get("trace",[]).any(func(entry): return str(entry).contains("no Electrical kits")))
	# Sheet stock is short too, but the yard delivery covers it before the order is due.
	var sheet: Dictionary=model.receipt_schedule_impact(0)
	assert(sheet.affected.size()==1 and sheet.affected[0].job==2 and sheet.affected[0].earliest_start==10 and not sheet.affected[0].at_risk)
	var lot_id: int=receiving.receipts[0].held_lot
	assert(model.usable_stock(1)==0 and model.set_material_lot_hold(lot_id,false).begins_with("Record an incoming inspection"))
	assert(model.record_lot_sample(lot_id,2,1,"Found a damaged connector").contains("1 of 2 failed"))
	assert(model.set_material_lot_hold(lot_id,false).contains("sample failed"))
	assert(model.record_lot_sample(lot_id,2,0,"Follow-up after inspection").contains("0 of 2 failed"))
	assert(model.set_material_lot_hold(lot_id,false).contains("released") and model.usable_stock(1)==6)
	assert(model.receipt_schedule_impact(1).affected.map(func(row): return row.job)==[1])
	for minute in range(7):
		model.tick()
		baseline.tick()
	assert(receiving.dock.supplier=="West Yard Metals" and receiving.dock.unloaded_at==21)
	assert(model.check_in_delivery(2,1).begins_with("Checked in"))
	assert(receiving.receipts[1].unloaded_at-receiving.unload_minutes-receiving.receipts[1].arrival==5)
	assert(model.s.supply.stock[0]==11 and model.usable_stock(0)==9)
	assert(model.orders_for_material_lot(lot_id)==[0] and model.validate_state())
	assert(baseline.s.supply.receiving.dock.supplier=="Harbour Controls" and baseline.s.supply.stock==[4,0,0])
	malformed=model.copy_model()
	malformed.s.supply.receiving.receipts[1].available_lot=lot_id
	assert(not malformed.validate_state())
	var draft: Dictionary=JSON.parse_string(source)
	draft.receiving.shipments[0].units=13
	assert(Scenario.parse(JSON.stringify(draft)).has("error"))
	assert(await verify_controls(source))
	print("PASS: receiving queue, inspection gate, split receipts, save/restore, Ghost isolation and floor actions.")
	quit()

func verify_controls(source: String) -> bool:
	var game=Main.instantiate()
	root.add_child(game)
	await process_frame
	assert(game.start_workplace_case(source).is_empty())
	for minute in range(14):
		game.model.tick()
		game.ghost.tick()
	game.refresh()
	assert(game.receiving_button.visible and game.receiving_button.text.ends_with("!"))
	game.receiving_button.pressed.emit()
	assert(game.report_text.text.contains("7 of 10 expected"))
	var check: Button=game.report_links.get_child(0)
	assert(check.text.begins_with("Check in"))
	check.pressed.emit()
	var dialog: ConfirmationDialog=game.get_children().filter(func(child): return child is ConfirmationDialog)[0]
	dialog.confirmed.emit()
	assert(game.model.s.supply.receiving.receipts.size()==1 and game.report_text.text.contains("received 7 of 10"))
	var moved: Array=game.report_links.get_children().filter(func(link): return link.text.begins_with("Shortfall moves"))
	assert(moved.size()==2 and moved[0].text.contains("#01") and moved[1].text.contains("#02"))
	game.report_links.get_child(0).pressed.emit()
	assert(game.report_text.text.contains("Incoming inspection required"))
	assert(game.report_links.get_child(0).text.begins_with("Record sample"))
	game.save_game(0,"Dock checkpoint")
	assert(game.read_slot(0).get("name")=="Dock checkpoint")
	game.load_game(0)
	assert(game.model.s.supply.receiving.receipts.size()==1 and game.ghost.s.supply.receiving.dock.units==7)
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json")).is_empty())
	game.rush_promise_button.pressed.emit()
	assert(game.report_links.get_child(0).text=="Open materials and purchasing")
	game.report_links.get_child(0).pressed.emit()
	assert(game.inventory_panel.visible and not game.report_panel.visible)
	for minute in range(game.Model.SHIFT_LENGTH):
		game.model.tick()
		game.ghost.tick()
	game.show_report()
	assert(game.report_replay.visible and game.report_text.text.split("\n\n")[0].contains("Ghost: rush"))
	assert(not game.report_text.text.contains("Open Business to advance"))
	game.report_replay.pressed.emit()
	assert(game.model.s.minute==0 and game.ghost.s.minute==0 and not game.report_panel.visible)
	root.remove_child(game)
	game.queue_free()
	await process_frame
	return true


# ---------------------------------------------------------------- Inventory ledger (model only)
## ACC-160 MF-001, ACC-161 MF-002, ACC-162 MF-003, ACC-163 MF-004, ACC-165 MF-007.

static func ledger_fixture() -> Dictionary:
	return {"items":{
		"BRKT@1":{"unit":"ea","packs":{"case":12},"suppliers":[{"id":"Northside","lead_minutes":240,"unit_cost":4,"approved":true},{"id":"Rapid Parts","lead_minutes":20,"unit_cost":6,"approved":true}],"reorder":{"point":40,"quantity":100}},
		"BRKT@2":{"unit":"ea","packs":{"case":12}},
		"BAR@1":{"unit":"m","packs":{"length":6}},
		"VALVE@3":{"unit":"ea","inspect":true}},
		"zones":[{"id":"Dock","kind":"receiving","capacity":400,"cell":[0,0]},{"id":"Rack A","kind":"raw","capacity":300,"cell":[2,0]},
			{"id":"Hold","kind":"quarantine","capacity":100,"cell":[0,3]},{"id":"Returns","kind":"returns","capacity":100,"cell":[1,4]},{"id":"Line","kind":"lineside","capacity":50,"cell":[6,2]}],
		"orders":[{"supplier":"Northside","item":"BRKT@1","ordered":100,"unit_cost":4,"window":[100,160],"jobs":["Job 7","Job 9"]},
			{"supplier":"Valve Co","item":"VALVE@3","ordered":20,"unit_cost":30,"window":[0,500],"jobs":["Job 4"]}],
		"opening":[{"item":"BRKT@2","quantity":30,"zone":"Rack A"}]}

static func new_ledger() -> Dictionary:
	var model=Simulation.new()
	model.start_business(1)
	assert(Ledger.configure(model,ledger_fixture()).is_empty(),"the ledger fixture configures")
	return model.s[Ledger.KEY]

# ACC-3460 to ACC-3462: a saved rule, its net position, one proposal per breach and the shift totals.
func replenishment_rule() -> void:
	var ledger: Dictionary=new_ledger()
	for bad in [[-1,10],[10,0],[1.5,10],["10",10]]:
		assert(not Ledger.set_reorder_rule(ledger,"BRKT@1",bad[0],bad[1]).is_empty(),str(bad))
	assert(not Ledger.set_reorder_rule(ledger,"NOPE@1",1,1).is_empty())
	assert(ledger.items["BRKT@1"].reorder=={"point":40,"quantity":100},"a refused rule changes nothing")
	assert(Ledger.set_reorder_rule(ledger,"BRKT@1",80,50).is_empty())
	# Stock-out: nothing is free for ten minutes while the order is still on the way.
	assert(Ledger.watch(ledger,100,1).is_empty() and Ledger.watch(ledger,110,1).is_empty())
	assert(ledger.items["BRKT@1"].reorder.stats.stockout==10)
	Ledger.receive(ledger,0,30,120)
	Ledger.reserve(ledger,"Job 7","BRKT@1",25,120)
	assert(Ledger.net_position(ledger,"BRKT@1",160)==75,"5 free and 70 on order; the 25 reserved are not counted")
	assert(Ledger.net_position(ledger,"BRKT@1",161)==5,"an overdue order is not confirmed supply")
	assert(Ledger.watch(ledger,160,1).size()==1,"the breach raises a proposal")
	assert(Ledger.watch(ledger,170,1).is_empty(),"and only one while it lasts")
	Ledger.set_reorder_rule(ledger,"BRKT@1",5,50)
	assert(Ledger.watch(ledger,171,1).is_empty() and Ledger.reorder_due(ledger,"BRKT@1",171).is_empty(),"at the point is not below it")
	Ledger.set_reorder_rule(ledger,"BRKT@1",6,50)
	assert(Ledger.watch(ledger,172,1).size()==1,"a new breach raises again")
	var stats: Dictionary=ledger.items["BRKT@1"].reorder.stats
	assert(stats.minutes==72 and stats.value_minutes==120*(160-110+12),str(stats))
	assert(Ledger.ledger_issue(JSON.parse_string(JSON.stringify(ledger))).is_empty(),"the rule and its totals survive a save")
	Ledger.watch(ledger,200,2)
	assert(ledger.items["BRKT@1"].reorder.stats.minutes==0,"a new shift starts new totals")
	ledger.items["BRKT@1"].reorder.stats.minutes=-1
	assert(not Ledger.ledger_issue(ledger).is_empty())

# ACC-980: no path overfills a zone; held units that do not fit wait unusable.
func zone_capacity_is_hard() -> void:
	var ledger: Dictionary=Ledger.empty_ledger()
	ledger.items={"P@1":{"unit":"ea"}}
	for spec in [["Dock","receiving",30],["Hold","quarantine",10],["Rack","raw",10],["Back","returns",1]]:
		ledger.zones.append({"id":spec[0],"kind":spec[1],"capacity":spec[2],"cell":[0,0]})
	Ledger.add_order(ledger,{"supplier":"S","item":"P@1","ordered":27,"unit_cost":1,"window":[0,9]})
	assert(Ledger.receive(ledger,0,27,0,{"damaged":12}).has("lot"))
	assert(Ledger.zone_used(ledger,"Hold")==10 and Ledger.zone_used(ledger,"Dock")==17)
	assert(Ledger.balances(ledger,"P@1").blocked==2 and Ledger.balances(ledger,"P@1").available==15)
	assert(Ledger.order_status(ledger,0).held==12 and Ledger.order_status(ledger,0).rejected==0)
	assert(Ledger.reserve(ledger,"J","P@1",16,0).has("error"),"held units are never free")
	assert(Ledger.ledger_issue(JSON.parse_string(JSON.stringify(ledger))).is_empty(),"the waiting hold saves")
	var held: Dictionary=ledger.lots.filter(func(r): return r.state=="quarantined")[0]
	var before: String=JSON.stringify(ledger)
	Ledger.zone(ledger,"Dock").capacity=17
	assert(Ledger.disposition(ledger,int(held.id),10,0,1).error.contains("Dock is full"))
	Ledger.zone(ledger,"Rack").capacity=9
	assert(Ledger.disposition(ledger,int(held.id),10,0,1,"Rack").error.contains("Rack is full"))
	assert(Ledger.return_to_supplier(ledger,int(held.id),1).error.contains("Back is full"))
	assert(Ledger.customer_return(ledger,"X","P@1",2,1,"Back").error.contains("Back is full"))
	assert(Ledger.cycle_count(ledger,"Hold","P@1",11,1).error.contains("cannot hold 1 more"))
	Ledger.zone(ledger,"Dock").capacity=30
	Ledger.zone(ledger,"Rack").capacity=10
	assert(JSON.stringify(ledger)==before,"refusals change nothing")
	assert(Ledger.disposition(ledger,int(held.id),10,0,2,"Rack").has("accepted"),"a release that fits is allowed")
	Ledger.advance(ledger,3)
	assert(Ledger.zone_used(ledger,"Hold")==2 and Ledger.balances(ledger,"P@1").quarantined==2 and Ledger.balances(ledger,"P@1").blocked==0)
	assert(Ledger.reconcile(ledger).is_empty(),str(Ledger.reconcile(ledger)))
	print("zone capacity checked")

func ledger_receiving_acceptance():
	var ledger: Dictionary=new_ledger()
	# ACC-160 MF-001: lookalike revisions and units.
	assert(Ledger.fill_issue(ledger,"BRKT@1","BRKT@2")=="BRKT@2 is a different revision of BRKT@1; it needs an approved substitution.")
	assert(Ledger.reserve(ledger,"Job 7","BRKT@2",10,0,"fifo","BRKT@1").error.contains("approved substitution"),"a lookalike cannot fill the requirement")
	assert(Ledger.approve_substitution(ledger,"BRKT@1","BRKT@2","Quality lead").is_empty())
	var substituted: Dictionary=Ledger.reserve(ledger,"Job 7","BRKT@2",10,0,"fifo","BRKT@1")
	assert(substituted.has("reservation") and substituted.reservation.requirement=="BRKT@1","an approved substitution fills it")
	assert(Ledger.fill_issue(ledger,"BRKT@2","BRKT@1").contains("approved substitution"),"approval is one-way")
	assert(Ledger.to_base(ledger,"BRKT@1",5,"case")==60 and Ledger.to_base(ledger,"BAR@1",3,"length")==18 and Ledger.to_base(ledger,"BAR@1",7,"m")==7)
	assert(Ledger.to_base(ledger,"BAR@1",1,"case")==-1,"an undefined pack is refused")
	assert(Ledger.in_packs(ledger,"BRKT@1",62,"case")=={"case":5,"ea":2})

	# ACC-161 MF-002: order 100, receive 70, hold 10 -> 60 usable, 10 held, 30 outstanding.
	var received: Dictionary=Ledger.receive(ledger,0,70,90,{"supplier_lot":"NS-4471"})
	assert(received.has("lot") and "early" in received.flags and "partial" in received.flags,str(received))
	assert(Ledger.hold(ledger,int(received.lot.id),10,"Bent tabs on one layer.",95).has("lot"))
	var status: Dictionary=Ledger.order_status(ledger,0)
	assert(status.usable==60 and status.held==10 and status.outstanding==30,str(status))
	assert(status.text=="PO 1 BRKT@1: 60 usable, 10 held, 30 outstanding of 100 ordered.")
	assert(status.jobs==["Job 7","Job 9"] and status.cash.committed==400 and status.cash.held==40 and status.cash.outstanding==120,"the supplier decision links jobs and cash: "+str(status))
	var wrong: Dictionary=Ledger.receive(ledger,0,12,170,{"item":"BRKT@2","supplier_lot":"NS-4480"})
	assert(wrong.lot.state=="blocked" and "wrong" in wrong.flags and "late" not in wrong.flags and Ledger.order_status(ledger,0).outstanding==30,"a wrong item is blocked and does not count against the line")
	var damaged: Dictionary=Ledger.receive(ledger,0,2,170,{"pack":"case","damaged":4})
	assert("late" in damaged.flags and "damaged" in damaged.flags and Ledger.order_status(ledger,0).held==14 and Ledger.order_status(ledger,0).outstanding==6,"cases convert to pieces; late and damaged are flagged")
	assert(Ledger.close_short(ledger,0).is_empty() and "short" in ledger.orders[0].flags and Ledger.order_status(ledger,0).outstanding==0)
	assert(Ledger.receive(ledger,0,1,180).error.contains("closed"))

	# ACC-163 MF-004: inspection, split disposition, supplier return and credit.
	var valve: Dictionary=Ledger.receive(ledger,1,20,50,{"supplier_lot":"VC-88"}).lot
	assert(valve.state=="quarantined" and valve.zone=="Hold")
	assert(Ledger.reserve(ledger,"Job 4","VALVE@3",1,60).has("error"),"quarantined stock is not free to reserve")
	assert(Ledger.move(ledger,int(valve.id),5,"Line",60,"pick").error=="Lot %d is quarantined: release it by inspection before picking." % (int(valve.id)+1))
	var result: Dictionary=Ledger.disposition(ledger,int(valve.id),16,4,70,"Rack A")
	assert(result.accepted.state=="available" and result.accepted.supplier_lot=="VC-88" and result.rejected.state=="blocked" and result.rejected.supplier_lot=="VC-88","split accept/reject stay on the supplier lot")
	assert(Ledger.disposition(ledger,int(valve.id),1,0,70).has("error"),"a dispositioned lot cannot be dispositioned again")
	var back: Dictionary=Ledger.return_to_supplier(ledger,int(result.rejected.id),75)
	assert(back.credit==120 and back.lot.state=="returned" and back.lot.zone=="Returns" and ledger.orders[1].credit==120 and ledger.orders[1].returned==4)
	var valves: Dictionary=Ledger.order_status(ledger,1)
	assert(valves.usable==16 and valves.returned==4 and valves.held==0 and valves.cash.credit==120,str(valves))
	assert(Ledger.reserve(ledger,"Job 4","VALVE@3",16,80).has("reservation"),"released stock can be reserved")
	assert(Ledger.reconcile(ledger).is_empty(),str(Ledger.reconcile(ledger)))

	# ACC-165 MF-007: reorder, shortage forecast with choices, cycle count discrepancy.
	var fresh: Dictionary=new_ledger()
	Ledger.receive(fresh,0,30,120)
	assert(Ledger.reorder_due(fresh,"BRKT@1",120).is_empty(),"30 on hand plus 70 on order is above the reorder point")
	var demand: Array=[{"order":"Job 7","qty":40,"due":150},{"order":"Job 9","qty":40,"due":180},{"order":"Job 11","qty":50,"due":400}]
	var forecast: Dictionary=Ledger.forecast(fresh,"BRKT@1",demand,120)
	assert(forecast.on_hand==30 and forecast.shortages.size()==2,str(forecast))
	var short: Dictionary=forecast.shortages[0]
	assert(short.order=="Job 7" and short.short==10 and short.covered_at==160 and short.text=="Job 7 is short 10 of BRKT@1 for minute 150.",str(short))
	var kinds: Array=short.options.map(func(o): return o.kind)
	assert(kinds==["expedite","adjust_plan","later_promise"],"late supply offers expediting, adjusting the plan or a later promise: "+str(short.options))
	assert(short.options[0].supplier=="Rapid Parts" and short.options[0].arrival==140 and short.options[0].cost==60,str(short.options[0]))
	assert(forecast.shortages[1].order=="Job 11" and forecast.shortages[1].covered_at==-1,str(forecast.shortages[1]))
	Ledger.approve_substitution(fresh,"BRKT@1","BRKT@2","Quality lead")
	var with_sub: Array=Ledger.forecast(fresh,"BRKT@1",demand,120).shortages[0].options.map(func(o): return o.kind)
	assert("substitute" in with_sub,"an approved substitute with stock is offered: "+str(with_sub))
	var reserved: Dictionary=Ledger.reserve(fresh,"Job 7","BRKT@1",25,120)
	var counted: Dictionary=Ledger.cycle_count(fresh,"Dock","BRKT@1",20,125)
	assert(counted.discrepancy==-10 and fresh.reservations[0].status!="short","a count difference opens a discrepancy and adjusts nothing")
	var count: Dictionary=Ledger.write_off(fresh,"Dock","BRKT@1","Cause unknown",125)
	assert(counted.system==30 and count.discrepancy==-10 and count.affected==["Job 7"] and fresh.reservations[0].status=="short","an inaccurate count makes the affected order visible: "+str(count))
	assert(counted.text=="Counted 20 of BRKT@1 in Dock against 30 recorded (-10).",counted.text)
	assert(Ledger.issue(fresh,int(reserved.reservation.id),1,130).contains("short"),"a short reservation cannot be issued")
	assert(Ledger.reconcile(fresh).is_empty(),str(Ledger.reconcile(fresh)))
	# #1263: found stock closes with no loss; a matching recount closes with nothing posted.
	var before: int=int(Ledger.balances(fresh,"BRKT@2").available)
	var loss: int=int(fresh.sources["BRKT@2"].count_loss)
	Ledger.cycle_count(fresh,"Rack A","BRKT@2",before-10,126)
	assert(Ledger.locate(fresh,"Rack A","BRKT@2","Rack A",4,126).has("error") and Ledger.locate(fresh,"Rack A","BRKT@2","Dock",11,126).has("error"))
	assert(Ledger.locate(fresh,"Rack A","BRKT@2","Dock",4,126).missing==6 and int(Ledger.discrepancy(fresh,"Rack A","BRKT@2").counted)==before-6)
	assert(Ledger.locate(fresh,"Rack A","BRKT@2","Dock",6,127).missing==0 and fresh.discrepancies.is_empty())
	assert(int(Ledger.balances(fresh,"BRKT@2").available)==before and int(fresh.sources["BRKT@2"].count_loss)==loss and Ledger.reconcile(fresh).is_empty())
	assert(Ledger.zone_history(fresh,"Rack A","BRKT@2").back().kind=="found")
	Ledger.cycle_count(fresh,"Rack A","BRKT@2",before-1,128)
	assert(Ledger.write_off(fresh,"Rack A","BRKT@2","",128).has("error"),"a write-off needs a reason")
	assert(Ledger.cycle_count(fresh,"Rack A","BRKT@2",before,128).discrepancy==0 and fresh.discrepancies.is_empty())
	assert(int(Ledger.balances(fresh,"BRKT@2").available)==before and Ledger.ledger_issue(fresh).is_empty())
	Ledger.close_short(fresh,0)
	assert(Ledger.reorder_due(fresh,"BRKT@1",130).text=="Reorder 100 of BRKT@1: 0 free and on order against a reorder point of 40.")
	var gain: Dictionary=Ledger.cycle_count(fresh,"Rack A","BRKT@2",33,131)
	assert(gain.discrepancy==3 and not Ledger.write_off(fresh,"Rack A","BRKT@2","Cause unknown",131).has("error") and Ledger.reconcile(fresh).is_empty())

	# ACC-162 MF-003: two trucks arrive together while the dock is busy.
	var trucks: Array=[{"id":"Truck 1","arrival":100,"units":60,"unload_minutes":30,"check_minutes":15},{"id":"Truck 2","arrival":100,"units":40,"unload_minutes":20,"check_minutes":10}]
	var site: Dictionary={"doors":2,"staging_capacity":120,"fast":false,"workers":[{"id":"Ana","qualified":true,"at":"dock"},{"id":"Ben","qualified":true,"at":"line"},{"id":"Cy","qualified":false,"at":"line"}]}
	var busy: Dictionary=Receiving.dock_plan(trucks,site)
	assert(busy.trucks[1].start==145 and busy.trucks[1].dwell==65 and busy.trucks[1].usable_at==175 and busy.trucks[1].waited_for=="receiver",str(busy.trucks[1]))
	assert(busy.trucks[1].text=="Truck 2: arrives at minute 100, unloaded at minute 165 (dwell 65 min), usable at minute 175, waited for receiver.")
	var moved: Dictionary=Receiving.dock_plan(trucks,Receiving.move_receiver(site,"Ben").site)
	assert(moved.trucks[1].start==100 and moved.trucks[1].dwell==20 and moved.trucks[1].usable_at==130 and moved.total_dwell<busy.total_dwell,"moving a qualified worker cuts dwell and brings usable stock forward")
	assert(Receiving.move_receiver(site,"Cy").has("error"),"an unqualified worker cannot be moved in to receive")
	var later: Dictionary=Receiving.dock_plan(Receiving.reschedule_truck(trucks,"Truck 2",150),site)
	assert(later.trucks[1].dwell==20 and later.trucks[1].usable_at==180 and later.trucks[1].waited_for=="","rescheduling cuts dwell but usable stock arrives later")
	var fast_site: Dictionary=site.duplicate(true)
	fast_site.fast=true
	var fast: Dictionary=Receiving.dock_plan(trucks,fast_site)
	assert(fast.trucks[0].usable_at==130 and fast.trucks[1].usable_at==150,"fast receiving skips the separate check: "+str(fast.trucks))
	var inspected: Array=trucks.duplicate(true)
	inspected[0].inspect=true
	assert(Receiving.dock_plan(inspected,fast_site).trucks[0].usable_at==145,"fast receiving still checks an inspection load")
	var tight: Dictionary=Receiving.dock_plan(trucks,Receiving.move_receiver(site.merged({"staging_capacity":80},true),"Ben").site)
	assert(tight.trucks[1].waited_for=="staging" and tight.trucks[1].start==145,"bounded staging makes the second truck wait: "+str(tight.trucks[1]))
	assert(Receiving.dock_plan(trucks,{"doors":1,"staging_capacity":120,"workers":[{"id":"Cy","qualified":false,"at":"dock"}]}).error=="No qualified receiver is at the dock.")
	assert(Receiving.dock_plan([],site).has("error"))
	print("Ledger receiving model: revisions and units, purchase lines, inspection, forecast and counts, dock plan checked.")
