extends "res://tests/test_case.gd"
## Inventory, receiving, scheduling and flow surface proofs. The real game (main.tscn) loads
## a workplace scenario whose inventory_ledger and scheduling blocks author items, revisions, packs,
## suppliers, zones, purchase lines and opening stock; the INVENTORY LEDGER, DOCK APPOINTMENTS,
## SCHEDULING RULES and CONSTRAINT AND FLOW clipboards, their dialogs, the floor marks and the machine
## inspector then drive and show the models against the live floor.
##
## ACC-200 MF-001        a lookalike revision is refused until the player approves the substitution
##                       (one-way); cases and lengths reconcile to base units on receipt and display.
## ACC-201 MF-002        order 100, receive 70 (receive dialog), hold 10 (hold dialog): 60 usable, 10
##                       held, 30 outstanding, linked live jobs and committed/held/outstanding cash.
## ACC-202 MF-003        two trucks arrive together at a busy shared dock; sending a qualified receiver
##                       and moving a truck each change dock dwell and usable-stock arrival.
## ACC-203 MF-004        an inspection receipt lands in quarantine and cannot be picked or reserved;
##                       inspection splits accepted/rejected on one supplier lot; supplier credit.
## ACC-204 MF-005 MF-006 quarantine, buffers and finished goods in separate zones; a full zone queues the
##                       move and the floor highlights it; destinations list travel minutes; stock in
##                       the warehouse is not at the machine; a reserved kit is not offered twice.
## ACC-205 MF-007 HF-26  a late delivery and a count discrepancy name the affected order with expedite,
##                       substitute, adjust-plan and later-promise choices; every inventory state;
##                       reorder sized to holding space with cost and service risk.
## ACC-206 MF-008 HC-17 HC-22  trace forward to stock, WIP and shipments and backward from a customer
##                       return; a partial receipt with revisions, a substitution and a staffed shared
##                       dock saves, reloads and replays in the Ghost with custody and purchasing reconciled.
## ACC-207 PX-064        capacity, qualification shortage, starvation and blockage measured on the live
##                       floor; the constraint marked on the floor, in the inspector and the report.
## ACC-208 PX-065 MF-014 release, dispatch and assignment changed one at a time each change only their
##                       own decision; the capacity plan names shift, resource and material constraints.
## ACC-209 PX-067        timed flow at a chosen horizon reconciles processing, queue, handling and other
##                       time, counting and naming open batches; Spanish surface and model messages.

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const L=preload("res://game/ui/localization.gd")

var proved: Array[String]=[]
var messages: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var error: String=game.start_workplace_case(JSON.stringify(scenario()))
	check(error.is_empty(),"the inventory scenario loads: "+error)
	if not error.is_empty():
		finish()
		return
	if game.shell.is_open(): game.shell.enter_session()
	await settle()
	var surface=game.inventory_surface
	check(surface.has_ledger(),"the scenario's inventory_ledger reaches the game state")
	await revisions(game,surface)
	await purchase_lines(game,surface)
	await dock(game,surface)
	await inspection(game,surface)
	await zones(game,surface)
	await shortages(game,surface)
	await trace_and_save(game)
	await timed_flow(game)
	constraint(game)
	rules(game)
	await fulfilment(game,surface)
	await replenishment(game)
	spanish(game)
	game.queue_free()
	await settle()
	finish()

func finish() -> void:
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: inventory surface %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d inventory surface checks failed." % [failures.size(),checks])
		quit(1)

# ---------------------------------------------------------------- scenario

func ledger_block() -> Dictionary:
	return {"items":{
		"BRKT@1":{"unit":"ea","packs":{"case":12},"suppliers":[{"id":"Northside","lead_minutes":240,"unit_cost":4,"approved":true},{"id":"Rapid Parts","lead_minutes":20,"unit_cost":6,"approved":true}],"reorder":{"point":200,"quantity":100}},
		"BRKT@2":{"unit":"ea","packs":{"case":12}},
		"BAR@1":{"unit":"m","packs":{"length":6}},
		"VALVE@3":{"unit":"ea","inspect":true},
		"PANEL@1":{"unit":"ea"},
		"GLUE@1":{"unit":"l"},
		"TAPE@1":{"unit":"ea","reorder":{"point":50,"quantity":900},"suppliers":[{"id":"Tape Co","lead_minutes":60,"unit_cost":2,"approved":true}]}},
		"zones":[{"id":"Dock","kind":"receiving","capacity":200,"cell":[0,5]},{"id":"Rack A","kind":"raw","capacity":300,"cell":[3,5]},
			{"id":"Hold","kind":"quarantine","capacity":40,"cell":[0,7]},{"id":"Returns","kind":"returns","capacity":100,"cell":[0,9]},
			{"id":"Kit","kind":"kitting","capacity":20,"cell":[5,5]},{"id":"Line","kind":"lineside","capacity":50,"cell":[6,3]},
			{"id":"FG","kind":"finished","capacity":100,"cell":[10,5]}],
		"orders":[{"supplier":"Northside","item":"BRKT@1","ordered":100,"unit_cost":4,"window":[100,160],"jobs":["Job 1","Job 2"]},
			{"supplier":"Valve Co","item":"VALVE@3","ordered":20,"unit_cost":30,"window":[0,500],"jobs":["Job 3"]},
			{"supplier":"Steel Co","item":"BAR@1","ordered":30,"unit_cost":9,"window":[100,200],"jobs":["Job 4"]}],
		"opening":[{"item":"BRKT@2","quantity":100,"zone":"Rack A"},{"item":"GLUE@1","quantity":5,"zone":"Rack A","expires_at":30},{"item":"TAPE@1","quantity":10,"zone":"Rack A"}]}

func scenario() -> Dictionary:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Inventory ledger"
	data.stations=[{"kind":0,"x":2,"y":2},{"kind":1,"x":8,"y":2},{"kind":2,"x":8,"y":7},{"kind":3,"x":5,"y":7}]
	data.workers.append({"name":"Lee","skills":[7],"x":5,"y":8,"hourly_wage":30,"role":"logistics"})
	data.workers.append({"name":"Kai","skills":[7],"x":6,"y":8,"hourly_wage":30,"role":"logistics"})
	data.inventory_ledger=ledger_block()
	data.scheduling={"release":{"kind":"all","limit":0},"dispatch":"fifo","assignment":"first_qualified"}
	return data

# ---------------------------------------------------------------- helpers

func page(game) -> String:
	return game.report_text.text

func link_texts(game) -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button).map(func(node): return node.text)

func press(game, text: String) -> bool:
	for node in game.report_links.get_children():
		if node is Button and node.text==text and not node.disabled:
			node.pressed.emit()
			return true
	return false

func dialog(game, title: String) -> ConfirmationDialog:
	var found: Array=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title==title and not node.is_queued_for_deletion())
	return found.back() if not found.is_empty() else null

func inputs(found: ConfirmationDialog) -> Array:
	return found.get_child(0).get_children().filter(func(node): return node is SpinBox or node is OptionButton)

func pick(option: OptionButton, text: String) -> bool:
	for index in option.item_count:
		if option.get_item_text(index)==text or option.get_item_text(index).begins_with(text):
			option.select(index)
			return true
	return false

func book(game) -> Dictionary:
	return game.model.s[Ledger.KEY]

func lot_of(game, item: String, state: String, zone: String="") -> int:
	for record in book(game).lots:
		if record.item==item and record.state==state and int(record.quantity)>0 and (zone.is_empty() or record.zone==zone): return int(record.id)
	return -1

func at(cell: Array, x: int, y: int) -> bool:
	return int(cell[0])==x and int(cell[1])==y

func status(game) -> String:
	return game.status.text

func note(text: String) -> String:
	messages.append(text)
	return text

# ---------------------------------------------------------------- ACC-200 revisions and packs (MF-001)

func revisions(game, surface) -> void:
	surface.open_ledger()
	await settle(1)
	check(page(game).contains("INVENTORY LEDGER") and page(game).contains("BRKT rev 1 · ea · case = 12 ea"),"the ledger clipboard lists revisions with packs:\n"+page(game))
	var refused: String=note(surface.reserve_kit("Job 1","BRKT@2",10,"BRKT@1"))
	check(refused=="BRKT rev 2 is a different revision of BRKT rev 1; it needs an approved substitution." and book(game).reservations.is_empty(),"a lookalike revision cannot fill the requirement: "+refused)
	check(press(game,"Approve BRKT rev 2 as a substitute for BRKT rev 1"),"the approve-substitution action is offered: "+str(link_texts(game)))
	await settle(1)
	check(page(game).contains("Approved substitute: BRKT rev 2 (by Planner)"),"the approval shows on the item")
	var filled: String=surface.reserve_kit("Job 1","BRKT@2",10,"BRKT@1")
	check(filled.begins_with("Reserved 10 ea") and book(game).reservations.size()==1 and book(game).reservations[0].requirement=="BRKT@1","the approved substitute fills the requirement: "+filled)
	check(not Ledger.fill_issue(book(game),"BRKT@2","BRKT@1").is_empty() and link_texts(game).has("Approve BRKT rev 1 as a substitute for BRKT rev 2"),"approval is one-way")
	# Packs: 3 lengths of bar received through the receive dialog are 18 m; 62 ea show as 5 cases + 2 ea.
	check(press(game,"Receive on PO 3…"),"receive action for PO 3")
	await settle(1)
	var form: ConfirmationDialog=dialog(game,"Receive on PO 3")
	check(form!=null,"the receive dialog opens")
	if form!=null:
		var fields: Array=inputs(form)
		fields[0].value=3
		check(pick(fields[1],"length"),"the dialog offers the length pack")
		form.confirmed.emit()
		await settle(1)
	var bar: int=lot_of(game,"BAR@1","available")
	check(bar>=0 and int(book(game).lots[bar].quantity)==18 and page(game).contains("18 m (3 length)"),"3 lengths reconcile to 18 m: "+status(game))
	check(surface.amount("BRKT@1",62)=="62 ea (5 case + 2 ea)","62 ea display as 5 cases + 2 ea")
	proved.append("ACC-200 lookalike refused until approved (one-way); packs reconcile")

# ---------------------------------------------------------------- ACC-201 purchase line 100/70/10 (MF-002)

func purchase_lines(game, surface) -> void:
	surface.open_ledger()
	check(press(game,"Receive on PO 1…"),"receive action for PO 1")
	await settle(1)
	var form: ConfirmationDialog=dialog(game,"Receive on PO 1")
	if form!=null:
		var fields: Array=inputs(form)
		fields[0].value=70
		pick(fields[1],"ea")
		form.confirmed.emit()
		await settle(1)
	check(status(game).begins_with("Received 70 ea (5 case + 10 ea) on PO 1 into Dock"),"70 received through the dialog: "+status(game))
	var received: int=lot_of(game,"BRKT@1","available","Dock")
	check(press(game,"Hold Lot %d…" % (received+1)),"hold action on the received lot")
	await settle(1)
	form=dialog(game,"Hold Lot %d" % (received+1))
	if form!=null:
		inputs(form)[0].value=10
		form.confirmed.emit()
		await settle(1)
	var text: String=page(game)
	check(text.contains("PO 1 BRKT rev 1: 60 usable, 10 held, 30 outstanding of 100 ordered."),"60 usable, 10 held, 30 outstanding:\n"+text)
	check(text.contains("Feeds Order 01 (Panel batch, due 09:25), Order 02 (Precision enclosure, due 10:05)"),"the supplier line links the live jobs it feeds")
	check(text.contains("cash committed $400, received $280, held $40, outstanding $120"),"and the cash committed, held and outstanding")
	check(text.contains("Flags: early, partial"),"the early, partial delivery is flagged")
	proved.append("ACC-201 100/70/10 → 60 usable, 10 held, 30 outstanding with jobs and cash")

# ---------------------------------------------------------------- ACC-202 dock appointments (MF-003)

func truck(plan: Dictionary, id: String) -> Dictionary:
	for row in plan.trucks:
		if row.id==id: return row
	return {}

func dock(game, surface) -> void:
	surface.open_dock()
	await settle(1)
	var before: Dictionary=surface.dock_plan()
	var po1: Dictionary=truck(before,"PO 1")
	var po3: Dictionary=truck(before,"PO 3")
	check(int(po1.arrival)==100 and int(po3.arrival)==100 and po3.waited_for=="receiver","two trucks arrive together and the second waits at the busy dock: "+str(before))
	check(page(game).contains("DOCK APPOINTMENTS") and page(game).contains(L.dynamic(po3.text)) and page(game).contains("Kai · qualified to receive · on the floor") and page(game).contains("Mara · not qualified to receive"),"the dock page shows trucks, dwell and the crew:\n"+page(game))
	check(note(surface.send_receiver("Mara"))=="Mara is not qualified to receive.","an unqualified worker cannot receive")
	check(press(game,"Send Kai to the dock"),"send-receiver action")
	await settle(1)
	var staffed: Dictionary=surface.dock_plan()
	check(int(staffed.total_dwell)<int(before.total_dwell) and int(staffed.last_usable)<int(before.last_usable) and truck(staffed,"PO 3").waited_for=="door","a second qualified receiver cuts dwell and brings usable stock forward: %s → %s" % [before,staffed])
	check(status(game).contains("Total dock dwell %d min" % int(before.total_dwell)) and status(game).contains("→ Total dock dwell %d min" % int(staffed.total_dwell)),"the change is reported: "+status(game))
	check(press(game,"Move PO 3 truck 30 min later"),"reschedule action")
	await settle(1)
	var moved: Dictionary=surface.dock_plan()
	check(int(truck(moved,"PO 3").dwell)<int(truck(staffed,"PO 3").dwell) and int(truck(moved,"PO 3").usable_at)!=int(truck(staffed,"PO 3").usable_at) and int(book(game).orders[2].window[0])==130,
		"moving the truck changes its dwell and usable-stock arrival: %s → %s" % [truck(staffed,"PO 3"),truck(moved,"PO 3")])
	proved.append("ACC-202 busy shared dock; receiver and reschedule change dwell and usable time")

# ---------------------------------------------------------------- ACC-203 inspection and quarantine (MF-004)

func inspection(game, surface) -> void:
	surface.receive(1,20)
	var held: int=lot_of(game,"VALVE@3","quarantined","Hold")
	check(held>=0 and int(book(game).lots[held].quantity)==20,"an inspection receipt lands in quarantine")
	var refused: String=note(surface.move_lot(held,5,"Line","pick"))
	check(refused=="Lot %d is quarantined: release it by inspection before picking." % (held+1),"quarantined stock cannot be picked: "+refused)
	var short: String=note(surface.reserve_kit("Job 3","VALVE@3",5))
	check(short=="Only 0 of 5 VALVE rev 3 are free to reserve for Order 03.","nor reserved: "+short)
	surface.open_ledger()
	check(press(game,"Inspect Lot %d…" % (held+1)),"inspect action")
	await settle(1)
	var form: ConfirmationDialog=dialog(game,"Inspect Lot %d" % (held+1))
	if form!=null:
		inputs(form)[0].value=15
		inputs(form)[1].value=5
		form.confirmed.emit()
		await settle(1)
	var accepted: int=lot_of(game,"VALVE@3","available")
	var rejected: int=lot_of(game,"VALVE@3","blocked")
	check(accepted>=0 and rejected>=0 and int(book(game).lots[accepted].quantity)==15 and int(book(game).lots[rejected].quantity)==5,"15 accepted, 5 rejected")
	check(book(game).lots[accepted].supplier_lot==book(game).lots[rejected].supplier_lot and book(game).lots[accepted].supplier_lot=="SL-2-1","both stay attached to supplier lot SL-2-1")
	check(page(game).contains("PO 2 VALVE rev 3: 15 usable, 0 held, 0 outstanding of 20 ordered.") and page(game).contains("5 rejected, 0 returned"),"the line shows usable and rejected:\n"+page(game))
	check(press(game,"Return Lot %d to the supplier" % (rejected+1)),"return-to-supplier action")
	await settle(1)
	check(status(game)=="Returned Lot %d to the supplier: credit $150." % (rejected+1) and page(game).contains("credit $150"),"the supplier credits the rejected units: "+status(game))
	proved.append("ACC-203 quarantine blocks picking; accept/reject split on one supplier lot; credit")

# ---------------------------------------------------------------- ACC-204 zones, travel, transit and kits (MF-005, MF-006)

func zones(game, surface) -> void:
	var free: int=lot_of(game,"BRKT@1","available","Dock")
	var places: Array=surface.destinations(free)
	var minutes: Dictionary={}
	for row in places: minutes[row.zone]=int(row.minutes)
	check(minutes.has("Rack A") and minutes.has("Kit") and minutes.has("Line") and minutes.Kit!=minutes.Line and not minutes.has("Hold") and not minutes.has("FG"),"stock positions list their travel minutes; quarantine and finished goods are other locations: "+str(minutes))
	# Kit holds 20: a 30-unit move queues and the floor highlights that zone.
	var queued: String=note(surface.move_lot(free,30,"Kit","kit"))
	check(queued=="Kit is full (0/20): 30 units wait for space.","a move into a full zone queues: "+queued)
	var marks: Array=surface.floor_marks().filter(func(mark): return mark.kind=="zone" and mark.id=="Kit")
	check(marks.size()==1 and marks[0].highlight and marks[0].text.contains("FULL · 1 waiting for space") and at(marks[0].cell,5,5),"the floor highlights the specific full zone: "+str(marks))
	check(not surface.floor_marks().filter(func(mark): return mark.kind=="zone" and mark.id=="Hold").is_empty(),"quarantine has its own floor zone")
	game.queue_redraw()
	await settle(2)
	game.floor_camera.activate_floor_tile(Vector2i(5,5))
	await settle(1)
	check(game.report_panel.visible and page(game).contains("ZONE · Kit (kitting) · 0/20") and page(game).contains("FULL · 1 waiting for space"),"the zone inspector names the queued work:\n"+page(game))
	book(game).queue.clear()
	# A reserved kit sits in the dock: it still has to travel to the machine.
	var kit: String=surface.reserve_kit("Job 2","BRKT@1",20)
	check(kit.begins_with("Reserved 20 ea"),"kit reserved: "+kit)
	var double: String=note(surface.reserve_kit("Job 1","BRKT@1",50))
	check(double=="Only 40 of 50 BRKT rev 1 are free to reserve for Order 01.","reserved stock is not offered again: "+double)
	var reservation: int=book(game).reservations.size()-1
	var at_dock: String=note(surface.issue_kit(reservation,1))
	check(at_dock.contains("is still in Dock; move it line-side first ("),"stock in the warehouse is not at the machine: "+at_dock)
	var reserved_lot: int=lot_of(game,"BRKT@1","reserved","Dock")
	surface.open_ledger()
	check(press(game,"Move Lot %d…" % (reserved_lot+1)),"move action on the kit")
	await settle(1)
	var form: ConfirmationDialog=dialog(game,"Move Lot %d" % (reserved_lot+1))
	var travel: int=0
	if form!=null:
		var fields: Array=inputs(form)
		check(pick(fields[0],"Line ·"),"the move dialog lists Line with its travel time")
		travel=int(fields[0].get_item_text(fields[0].selected).get_slice(" · ",1).to_int())
		pick(fields[2],"lineside")
		form.confirmed.emit()
		await settle(1)
	check(travel>1 and lot_of(game,"BRKT@1","in_transit")>=0,"the kit is in transit for %d min" % travel)
	check(not surface.floor_marks().filter(func(mark): return mark.kind=="transit").is_empty(),"stock in transit shows on the floor")
	var travelling: String=note(surface.issue_kit(reservation,1))
	check(travelling.contains("is still travelling to Line"),"it cannot be issued while travelling: "+travelling)
	game.model.s.minute+=travel
	game.model.advance_inventory_ledger()
	surface.after_tick()
	check(surface.issue_kit(reservation,1)=="Reservation %d issued to WO 2." % (reservation+1) and lot_of(game,"BRKT@1","wip")>=0,"once line-side the kit issues to the work order")
	proved.append("ACC-204 separate zones; full zone queues and highlights; travel choice; transit; kit not double-allocated")

# ---------------------------------------------------------------- ACC-205 shortages, count and reorder (MF-007, HF-26)

func shortages(game, surface) -> void:
	# PO 1 is due by minute 160 but Job 1 needs its share by minute 85: a late supply.
	surface.open_ledger()
	var rows: Array=surface.shortages("BRKT@1")
	var job1: Array=rows.filter(func(row): return row.order=="Job 1")
	check(not job1.is_empty(),"the late purchase line makes Job 1 short: "+str(rows))
	if job1.is_empty(): return
	var kinds: Array=job1[0].options.map(func(option): return option.kind)
	check(kinds.has("expedite") and kinds.has("substitute") and kinds.has("adjust_plan") and kinds.has("later_promise"),"expedite, substitute, adjust plan and later promise are offered: "+str(kinds))
	check(page(game).contains(L.dynamic(job1[0].text)),"the affected order is visible on the ledger")
	for option in job1[0].options: check(link_texts(game).has(L.dynamic("Order 01: "+option.text)),"choice link: "+option.text)
	# Service risk: BRKT@1's reorder arrives after Northside's 240-minute lead, too late for both jobs.
	var risk: Dictionary=surface.reorder_advice("BRKT@1")
	check(not risk.is_empty() and risk.at_risk==["Job 1","Job 2"] and risk.text.contains("service risk: Order 01, Order 02 short before it arrives"),"the reorder names the orders at risk before it arrives: "+str(risk))
	# Adjust the plan (recorded for the planner) and accept a later promise (moves the live due minute).
	var cover: int=-1
	for option in job1[0].options:
		if option.kind=="adjust_plan": cover=int(option.start_after)
	check(press(game,"Order 01: Adjust the plan: start after %s when supply arrives." % L.clock(cover)) and status(game)=="Order 01: plan adjusted to start after %s." % L.clock(cover),"adjusting the plan is recorded: "+status(game))
	await settle(1)
	check(page(game).contains("SHORTAGE DECISIONS") and page(game).contains("Order 01: plan adjusted to start after %s." % L.clock(cover)),"the decision shows on the ledger")
	check(press(game,"Order 01: Accept a later promise: %s." % L.clock(cover)) and int(game.model.s.jobs[0].due)==cover,"a later promise moves Order 01's due minute to %d: %s" % [cover,status(game)])
	await settle(1)
	check(surface.shortages("BRKT@1").any(func(row): return row.order=="Job 1" and int(row.due)==cover),"Job 1 is now planned against its later promise: "+str(surface.shortages("BRKT@1")))
	# Substitute and expedite for Job 2.
	var job2: Array=surface.shortages("BRKT@1").filter(func(row): return row.order=="Job 2")
	check(not job2.is_empty(),"Job 2 is short: "+str(job2))
	if job2.is_empty(): return
	var missing: int=int(job2[0].short)
	var reservations_before: int=book(game).reservations.size()
	check(press(game,"Order 02: Substitute approved BRKT rev 2 (100 on hand).") and book(game).reservations.size()==reservations_before+1 and book(game).reservations.back().item=="BRKT@2" and book(game).reservations.back().requirement=="BRKT@1" and int(book(game).reservations.back().quantity)==missing,"substitution reserves the approved alternative for Order 02: "+status(game))
	await settle(1)
	var orders_before: int=book(game).orders.size()
	var expedite: Array=surface.shortages("BRKT@1").filter(func(row): return row.order=="Job 2")[0].options.filter(func(option): return option.kind=="expedite")
	check(not expedite.is_empty() and press(game,L.dynamic("Order 02: "+expedite[0].text)) and book(game).orders.size()==orders_before+1 and book(game).orders.back().supplier=="Rapid Parts" and book(game).orders.back().jobs==["Job 2"] and int(book(game).orders.back().ordered)==missing,"expediting raises a purchase line from the faster supplier: "+status(game))
	await settle(1)
	check(not surface.shortages("BRKT@1").any(func(row): return row.order=="Job 2"),"the expedited line covers Job 2")
	# An inaccurate count: Rack A holds fewer BRKT@2 than recorded, which shorts both substitute kits.
	surface.open_ledger()
	check(press(game,"Count stock in Rack A…"),"count action")
	await settle(1)
	var form: ConfirmationDialog=dialog(game,"Count stock in Rack A")
	if form!=null:
		var fields: Array=inputs(form)
		pick(fields[0],"BRKT rev 2")
		fields[1].value=5
		form.confirmed.emit()
		await settle(1)
	# #1263: the difference stays open until the manager has seen the movements and closed it.
	check(status(game).begins_with("Counted 5 of BRKT rev 2 in Rack A against 100 recorded (-95).") and status(game).contains("Nothing is adjusted"),"the count opens a discrepancy: "+status(game))
	check(int(Ledger.balances(book(game),"BRKT@2").reserved)>0 and Ledger.discrepancy(book(game),"Rack A","BRKT@2").counted==5,"no stock is adjusted by the count")
	check(page(game).contains("RECENT MOVEMENTS · BRKT rev 2 in Rack A") and ["Recount…","Look in another zone…","Write off the difference…"].all(func(text): return link_texts(game).has(text)),"the evidence and the three actions: "+page(game))
	check(press(game,"Look in another zone…"),"locate action")
	await settle(1)
	form=dialog(game,"Look for BRKT rev 2")
	check(form!=null,"the locate dialog opens")
	if form!=null:
		pick(inputs(form)[0],"Dock")
		form.confirmed.emit()
		await settle(1)
	check(status(game)=="Nothing found in Dock." and page(game).contains("searched · 0"),"an empty search is in the history: "+page(game))
	check(press(game,"Write off the difference…"),"write-off action")
	await settle(1)
	form=dialog(game,"Close BRKT rev 2 in Rack A")
	check(form!=null,"the write-off dialog opens")
	if form!=null:
		form.confirmed.emit()
		await settle(1)
	check(status(game)=="Posted -95 of BRKT rev 2 in Rack A. Reason: Damaged. Affected: Order 02, Order 01.","the write-off posts the loss with its reason and names the affected orders: "+status(game))
	check(book(game).discrepancies.is_empty() and book(game).moves.back().ref=="Damaged" and Ledger.reconcile(book(game)).is_empty(),"the write-off closes and reconciles")
	check(book(game).reservations[0].status=="short" and book(game).reservations.back().status=="short","both kits are marked short")
	var counted: Array=surface.shortages("BRKT@1").map(func(row): return row.order)
	check(counted.has("Job 1") and page(game).contains("Order 01 is short"),"the count discrepancy makes Job 1 visible as short again: "+str(counted))
	# HF-26: every state on the ledger, and a reorder sized to holding space with cost and service risk.
	game.model.s.minute=maxi(int(game.model.s.minute),31)
	Ledger.advance(book(game),int(game.model.s.minute))
	var dock_lot: int=lot_of(game,"BRKT@1","available","Dock")
	surface.move_lot(dock_lot,5,"Rack A","putaway")
	surface.receive(2,4,"",0,"BRKT@2")
	surface.open_ledger()
	var text: String=page(game)
	var shown: Dictionary={"available":"BRKT@1","reserved":"BRKT@2","in_transit":"BRKT@1","blocked":"BRKT@2","quarantined":"BRKT@1","expired":"GLUE@1","returned":"VALVE@3","wip":"BRKT@1"}
	for state in shown:
		var quantity: int=int(Ledger.balances(book(game),shown[state])[state])
		check(quantity>0 and text.contains("%s %d" % [surface.state_word(state),quantity]),"the ledger shows %s stock of %s (%d)" % [state,shown[state],quantity])
	var advice: Dictionary=surface.reorder_advice("TAPE@1")
	check(not advice.is_empty() and int(advice.quantity)<900 and int(advice.quantity)==int(advice.space) and advice.text.contains("capped from 900 so the floor is not flooded") and advice.text.contains("Holding space %d free" % int(advice.space)) and advice.text.contains("= $%d" % (int(advice.quantity)*2)),"the reorder is capped to holding space with its cost: "+str(advice))
	check(advice.text.contains("no order at risk before it arrives") and text.contains(advice.text),"an order with no demand states no service risk, on the ledger")
	check(press(game,"Reorder TAPE rev 1") and book(game).orders.back().item=="TAPE@1" and int(book(game).orders.back().ordered)==int(advice.quantity),"the reorder action raises the capped line: "+status(game))
	proved.append("ACC-205 late supply and count shortages with four choices; all states; reorder within holding space")

# ---------------------------------------------------------------- ACC-3462 the player's rule (#1267)

func replenishment(game) -> void:
	# Point 0 first, so an earlier breach is closed before the new rule.
	Ledger.set_reorder_rule(book(game),"TAPE@1",0,7)
	game.model.tick()
	game.inventory_surface.open_ledger()
	check(press(game,"Set reorder rule for TAPE rev 1"),"the ledger offers the rule")
	var dialog: ConfirmationDialog=game.find_children("*","ConfirmationDialog",true,false).back()
	var spins: Array=dialog.find_children("*","SpinBox",true,false)
	spins[0].value=100000
	spins[1].value=7
	dialog.confirmed.emit()
	await settle()
	var rule: Dictionary=book(game).items["TAPE@1"].reorder
	check(int(rule.point)==100000 and int(rule.quantity)==7,"the form saves the rule: "+str(rule))
	var line: String="Reorder 7 of TAPE@1"
	var before: int=str(game.model.s.events).count(line)
	for minute in 3: game.model.tick()
	check(str(game.model.s.events).count(line)==before+1,"the model tick raises the proposal once")
	game.show_report()
	check(page(game).contains("Replenishment TAPE rev 1: "),"the shift report shows the rule's totals:\n"+page(game))
	proved.append("ACC-3462 rule form, one proposal, shift report")

# ---------------------------------------------------------------- ACC-206 trace, save, reload and Ghost (MF-008, HC-17, HC-22)

func custody(ledger: Dictionary) -> Array:
	return ledger.lots.map(func(record): return "%d %s %s %s %d" % [int(record.id),record.item,record.state,record.zone,int(record.quantity)])

func purchasing(ledger: Dictionary) -> Array:
	var rows: Array=[]
	for index in ledger.orders.size(): rows.append(JSON.stringify(Ledger.order_status(ledger,index)))
	return rows

func zone_map(ledger: Dictionary) -> String:
	return str(ledger.zones.map(func(place): return "%s %s %d %d,%d" % [place.id,place.kind,int(place.capacity),int(place.cell[0]),int(place.cell[1])]))

func trace_and_save(game) -> void:
	var surface=game.inventory_surface
	var receipt_lot: int=int(book(game).orders[0].receipts[0])
	surface.show_trace(receipt_lot)
	check(page(game).contains("Work in process: Lot ") and page(game).contains("WIP 20"),"forward trace reaches the work in process:
"+page(game))
	var made: String=surface.complete_order(1,"PANEL@1",2,"panel-route")
	check(made.begins_with("WO 2 made 2 ea"),"the work order turns its issued kit into a finished lot: "+made)
	var finished: int=lot_of(game,"PANEL@1","finished","FG")
	surface.open_ledger()
	check(page(game).contains("PANEL rev 1 · ea · finished 2"),"finished stock shows on the ledger (HF-26)")
	check(surface.ship_lot(finished,2,"SHIP-1").begins_with("Shipped 2"),"shipped")
	check(surface.take_return("SHIP-1","PANEL@1",1).begins_with("Customer return from SHIP-1"),"customer return booked")
	# Route: a shipped lot's action list offers the return, and its dialog books it (default 1 unit).
	surface.open_ledger()
	check(link_texts(game).has("Book a customer return from SHIP-1…"),"a shipped lot offers a customer return link: "+str(link_texts(game)))
	check(press(game,"Book a customer return from SHIP-1…"),"the return link opens its dialog")
	var return_form: ConfirmationDialog=dialog(game,"Customer return from SHIP-1")
	check(return_form!=null,"the customer return dialog opens")
	if return_form!=null: return_form.confirmed.emit()
	await settle(1)
	check(status(game).begins_with("Customer return from SHIP-1 booked as"),"the dialog books the return: "+status(game))
	var returned: int=lot_of(game,"PANEL@1","returned","Returns")
	surface.open_ledger()
	check(press(game,"Send %s to inspection…" % surface.lot_name(returned)),"a returned lot offers inspection: "+str(link_texts(game)))
	var send_form: ConfirmationDialog=dialog(game,"Inspect %s" % surface.lot_name(returned))
	if send_form!=null: send_form.confirmed.emit()
	await settle(1)
	check(Ledger.lot(book(game),returned).state=="quarantined","the return is in inspection: "+status(game))
	surface.open_ledger()
	check(press(game,"Grade %s…" % surface.lot_name(returned)),"a lot in inspection offers the three-way split: "+str(link_texts(game)))
	var grade_form: ConfirmationDialog=dialog(game,"Grade %s" % surface.lot_name(returned))
	check(grade_form!=null and inputs(grade_form).size()==4,"the grade dialog has saleable, repairable, rejected and authoriser")
	if grade_form!=null:
		inputs(grade_form)[0].value=0
		inputs(grade_form)[1].value=1
		grade_form.confirmed.emit()
	check(status(game).begins_with("Graded: 0 saleable, 1 repairable, 0 rejected.") and Ledger.lot(book(game),returned).state=="blocked","the dialog grades the return: "+status(game))
	surface.show_trace(receipt_lot)
	var forward: String=page(game)
	check(forward.contains("Customer shipments: SHIP-1") and forward.contains("Work orders: WO 2") and forward.contains("quarantined 10") and forward.contains("Stock lots: "),"forward trace reaches stock, WIP/work orders and shipments:\n"+forward)
	surface.show_trace(returned)
	var backward: String=page(game)
	check(backward.contains("supplier Northside lot SL-1-1 · PO 1") and backward.contains("Routes: panel-route") and backward.contains("Shipments: SHIP-1"),"backward trace from the return reaches materials, route and shipment:\n"+backward)
	# HC-17 / HC-22: revisions, an approved substitution and a staffed shared dock with a partial receipt.
	check(book(game).substitutions.size()==1 and "partial" in book(game).orders[0].flags and surface.dock_crew.size()==2,"partial receipt with an approved substitution and a staffed dock")
	var before_custody: Array=custody(book(game))
	var before_orders: Array=purchasing(book(game))
	var before_trace: Dictionary=Ledger.trace_backward(book(game),returned)
	var before_zones: String=zone_map(book(game))
	check(Ledger.reconcile(book(game)).is_empty(),"custody reconciles before saving: "+str(Ledger.reconcile(book(game))))
	surface.count("Rack A","TAPE@1",0)
	var open_before: Array=book(game).discrepancies.duplicate(true)
	check(open_before.size()==1,"a discrepancy is open at save: "+str(open_before))
	game.fork_baseline()
	game.save_game(1)
	game.load_game(1)
	await settle(1)
	var loaded: Dictionary=book(game)
	check(JSON.stringify(loaded.discrepancies)==JSON.stringify(open_before) or loaded.discrepancies.size()==1 and int(loaded.discrepancies[0].counted)==0 and int(loaded.discrepancies[0].system)==int(open_before[0].system),"the open discrepancy survives save and reload: "+str(loaded.discrepancies))
	surface.count("Rack A","TAPE@1",int(open_before[0].system))
	check(loaded.discrepancies.is_empty() and custody(loaded)==before_custody,"a matching recount closes it with no adjustment")
	check(Ledger.reconcile(loaded).is_empty() and custody(loaded)==before_custody and purchasing(loaded)==before_orders,"custody and purchasing reconcile after save and reload")
	check(JSON.stringify(Ledger.trace_backward(loaded,returned))==JSON.stringify(before_trace),"the trace is unchanged after reload")
	check(zone_map(loaded)==before_zones and zone_map(game.ghost.s[Ledger.KEY])==before_zones,"zones are unchanged after reload and in the Ghost copy")
	game.inventory_surface.open_dock()
	check(page(game).contains("DOCK APPOINTMENTS") and game.inventory_surface.trucks().any(func(row): return row.id=="PO 1" and int(row.units)==30),"the partial receipt's outstanding truck is still on the dock plan")
	check(game.ghost!=null and game.ghost.s.has(Ledger.KEY),"the Ghost baseline keeps the ledger")
	for tick in 12:
		game.model.tick()
		game.ghost.tick()
		game.inventory_surface.after_tick()
	check(Ledger.reconcile(game.ghost.s[Ledger.KEY]).is_empty() and custody(game.ghost.s[Ledger.KEY])==custody(book(game)) and purchasing(game.ghost.s[Ledger.KEY])==purchasing(book(game)),"Ghost replay reconciles to the same quantities")
	proved.append("ACC-206 forward/backward trace; partial receipt saves, reloads and replays reconciled")

# ---------------------------------------------------------------- ACC-209 timed flow (PX-067)

func timed_flow(game) -> void:
	var surface=game.inventory_surface
	for tick in 50:
		game.model.tick()
		if game.ghost!=null: game.ghost.tick()
		surface.after_tick()
	var report: Dictionary=surface.flow_report()
	check(not report.has("error") and report.reconciled,"timed flow reconciles: "+str(report))
	if report.has("error"): return
	check(int(report.open_count)>0 and report.open_ids.size()==int(report.open_count) and str(report.open_ids[0]).begins_with("Job "),"open batches are counted and identified: "+str(report.open_ids))
	var totals: Dictionary=report.totals
	check(int(totals.processing)>0 and int(totals.queue)+int(totals.handling)>0 and int(totals.processing)+int(totals.queue)+int(totals.handling)+int(totals.other)==int(totals.elapsed),"processing, queue, handling and other add up to the elapsed time: "+str(totals))
	surface.open_flow()
	await settle(1)
	check(page(game).contains("Open batches (%d): %s" % [int(report.open_count),L.show(", ".join(report.open_ids))]) and page(game).contains("Every batch reconciles"),"the flow report names the open batches:\n"+page(game))
	check(press(game,"Horizon: 30 min ago"),"horizon choice")
	var earlier: Dictionary=surface.flow_report()
	check(int(earlier.horizon)==int(game.model.s.minute)-30 and earlier.reconciled and page(game).contains("TIMED FLOW · horizon "+L.clock(int(earlier.horizon))),"the chosen horizon reconciles too: "+str(earlier.get("text","")))
	surface.set_horizon(0)
	proved.append("ACC-209 timed flow with open batches reconciles at a chosen horizon")

# ---------------------------------------------------------------- ACC-207 constraint (PX-064)

func reset_samples(surface) -> void:
	surface.samples.clear()
	surface.sampled=0

func constraint(game) -> void:
	var surface=game.inventory_surface
	var s: Dictionary=game.model.s
	game.running=false
	for job in s.jobs:
		if job.status in ["Waiting","Assigned","Blocked output","Automated transfer"]: job.status="Backlog"
	for worker in s.workers:
		worker.job=-1
		worker.task="Available"
	for station in s.stations:
		station.busy=-1
		station.erase("blocked_job")
	# Cutting runs flat out, Assembly's output is full, Inspection has work and no qualified person,
	# Forming has nothing to do.
	s.stations[0].busy=0
	s.workers[0].task="Processing"
	s.workers[0].job=0
	s.jobs[0].status="Assigned"
	s.jobs[3].status="Waiting" # T-009: a constraint has work waiting for it
	s.jobs[3].stage=0
	s.stations[1].blocked_job=1
	s.jobs[2].status="Waiting"
	s.jobs[2].stage=2
	s.workers[2].training=30
	s.workers[3].training=30
	reset_samples(surface)
	for minute in 40: surface.sample_stations()
	var result: Dictionary=surface.diagnosis()
	var causes: Array=result.stations.map(func(row): return row.cause)
	check(causes==["capacity","blocked","qualification","starved"],"the floor tells capacity, blockage, qualification shortage and starvation apart: "+str(causes))
	check(result.constraint.id=="Cutting" and result.constraint.cause=="capacity","Cutting is the constraint: "+str(result.constraint))
	var marks: Array=surface.floor_marks().filter(func(mark): return mark.kind in ["constraint","symptom"])
	var texts: Array=marks.map(func(mark): return mark.text)
	check(marks.size()==4 and marks[0].kind=="constraint" and at(marks[0].cell,2,2) and texts.has("CONSTRAINT · limited processing capacity") and texts.has("blocked") and texts.has("waiting for work") and texts.has("qualification shortage"),"the floor marks the constraint and each cause: "+str(texts))
	game.selected_station=0
	game.refresh()
	check(game.inspector.text.contains("CONSTRAINT · limited processing capacity") and game.inspector.tooltip_text.contains("busy 40 of 40 min"),"the inspector shows the constraint with its evidence: "+game.inspector.text)
	game.selected_station=2
	game.refresh()
	check(game.inspector.text.contains("nobody free can run Inspection"),"and a symptom machine's own cause: "+game.inspector.text)
	surface.open_flow()
	check(page(game).contains("Cutting is the constraint: limited processing capacity, busy 40 of 40 min.") and page(game).contains("Inspection: qualification shortage, no qualified operator 40 of 40 min. [busy 0 · starved 0 · blocked 0 · no qualified operator 40 of 40 min]") \
		and page(game).contains("Assembly: blocked, output full 40 of 40 min.") and page(game).contains("Forming: starved, waiting for input 40 of 40 min."),"the report shows each machine's evidence:\n"+page(game))
	# Free Cutting: the qualification shortage at Inspection becomes the constraint.
	s.stations[0].busy=-1
	s.workers[0].task="Available"
	s.workers[0].job=-1
	s.jobs[0].status="Backlog"
	s.jobs[3].status="Backlog"
	reset_samples(surface)
	for minute in 40: surface.sample_stations()
	check(surface.diagnosis().constraint.id=="Inspection" and surface.diagnosis().constraint.cause=="qualification","a qualification shortage is named as the constraint when it limits the floor")
	game.selected_station=-1
	s.workers[2].training=0
	s.workers[3].training=0
	s.stations[1].erase("blocked_job")
	proved.append("ACC-207 capacity, qualification, starvation and blockage on floor, inspector and report")

# #1259: a fulfilment policy for a product family, with service, closing finished units and carrying cost per policy.
func fulfilment(game, surface) -> void:
	var book: Dictionary=surface.ledger()
	book.items["PANEL@1"].family="SHEETS"
	book.items["PANEL@1"].unit_value=100000
	book.items["TAPE@1"].family="SHEETS"
	book.items["TAPE@1"].unit_value=100000
	surface.Ledger.new_lot(book,{"item":"PANEL@1","quantity":2,"state":"finished","zone":"FG"})
	surface.Ledger.sources(book,"PANEL@1").opening+=2
	surface.open_ledger()
	await settle(1)
	check(page(game).contains("FULFILMENT BY PRODUCT FAMILY") and page(game).contains("SHEETS · Make to order · stock target 0 · finished and free 2"),"the ledger page lists the family under make to order:\n"+page(game))
	check(press(game,"Change fulfilment for SHEETS (now Make to order)") and book.fulfilment.SHEETS.policy=="make_to_stock","the player chooses make to stock for the family")
	check(press(game,"Change stock target for SHEETS (now 0 units)") and int(book.fulfilment.SHEETS.target)==6,"and sets a stock target")
	var text: String=page(game)
	check(text.contains("Make to order: service 0% (0 of 3 on time) · closing finished units 0") and text.contains("Make to stock: service 66% (2 of 3 on time) · closing finished units 2"),"each policy shows service and closing finished units on the same demand:\n"+text)
	check(text.contains("carrying cost $123") and text.contains("stock value $200,000"),"and the carrying cost and stock value: "+text)
	check(press(game,"Change fulfilment for SHEETS (now Make to stock)") and book.fulfilment.SHEETS.policy=="make_to_order" and Ledger.ledger_issue(book).is_empty(),"the policy goes back to make to order and the ledger still validates")
	book.fulfilment.erase("SHEETS")
	proved.append("#1259 fulfilment policy per family")

# ---------------------------------------------------------------- ACC-208 release, dispatch, assignment and capacity (PX-065, MF-014)

func rules(game) -> void:
	var surface=game.inventory_surface
	var s: Dictionary=game.model.s
	for job in s.jobs:
		job.status="Backlog"
		job.stage=0
	s.jobs[0].status="Waiting"
	s.jobs[1].status="Waiting"
	s.jobs[0].spec=2
	s.jobs[1].due=50
	s.workers[1].skills=[1,0]
	s.workers[0].worked=100
	s.workers[1].worked=0
	surface.open_rules()
	var start: Dictionary=surface.decisions_now()
	check(start.released==["Job 3","Job 4"] and start.next=="Job 1" and start.assignee=="Mara","release all, FIFO and first qualified: "+str(start))
	check(page(game).contains("Allowed onto the floor now: Order 03, Order 04") and page(game).contains("Next queued order to run: Order 01") and page(game).contains("Who takes it: Mara"),"the rules panel shows the three decisions:\n"+page(game))
	check(press(game,"Change release rule (now Release all backlog)"),"change release")
	var capped: Dictionary=surface.decisions_now()
	check(capped.released==[] and capped.next==start.next and capped.assignee==start.assignee,"a WIP cap changes only what is released: "+str(capped))
	check(press(game,"Change release rule (now WIP cap (2))"),"change release again")
	var ready: Dictionary=surface.decisions_now()
	check(ready.released==["Job 3"] and ready.next==start.next and ready.assignee==start.assignee,"material-ready release holds Job 4 for its bar: "+str(ready))
	check(press(game,"Change dispatch rule (now First in, first out)"),"change dispatch")
	var due: Dictionary=surface.decisions_now()
	check(due.next=="Job 2" and due.released==ready.released and due.assignee==ready.assignee,"earliest due date changes only which order goes next: "+str(due))
	check(press(game,"Change assignment rule (now First qualified)"),"change assignment")
	var loaded: Dictionary=surface.decisions_now()
	check(loaded.assignee=="Jules" and loaded.next==due.next and loaded.released==due.released,"least loaded changes only who takes it: "+str(loaded))
	check(press(game,"Change assignment rule (now Least loaded)"),"change assignment again")
	check(surface.decisions_now().assignee=="Mara" and surface.decisions_now().next==due.next,"most skilled picks the Cutting specialist")
	check(s.scheduling_rules.release.kind=="material_ready" and s.scheduling_rules.dispatch=="due" and s.scheduling_rules.assignment=="most_skilled","the rules are game state (saved with the game)")
	# #1260: a paced release on the rules page shows blocked and starved minutes, and a too-fast pitch is called a mistake.
	s.scheduling_rules.release={"kind":"all","limit":0}
	check(press(game,"Release policy: a worked example"),"the worked example opens")
	check(press(game,"Change release policy (now push)") and press(game,"Change release policy (now kanban 2 cards)") and press(game,"Change release policy (now heijunka pitch 4)"),"cycle the release policy to paced")
	check(s.scheduling_rules.policy.kind=="paced" and int(s.scheduling_rules.policy.pitch)==4,"the paced policy keeps its pitch in the saved rules: "+str(s.scheduling_rules.policy))
	check(page(game).contains("Cut: blocked") and page(game).contains("Bend: blocked") and page(game).contains("Pack: blocked") and page(game).contains("starved") and page(game).contains("Pitch 4 min against the slowest station 6 min") and page(game).contains("The pitch is faster than the slowest station"),"a pitch of 4 against a 6 minute station is shown as too fast with blocked and starved minutes:\n"+page(game))
	check(press(game,"Change pitch (now 4 min)") and int(s.scheduling_rules.policy.pitch)==6 and not page(game).contains("The pitch is faster than the slowest station"),"a pitch of 6 matches the slowest station and the warning goes")
	s.scheduling_rules.erase("policy")
	# MF-014: late in the shift, the plan names a shift, a resource and a material dependency.
	s.minute=210
	surface.reschedule(2,270)
	surface.open_rules()
	var plan: Dictionary=surface.capacity_plan()
	var kinds: Array=plan.jobs.map(func(row): return str(row.constraint.get("kind","")))
	check(kinds.has("shift") and kinds.has("resource") and kinds.has("material"),"the capacity plan tells shift, resource and material dependencies apart: "+str(plan.jobs.map(func(row): return row.text)))
	for row in plan.jobs: check(page(game).contains(L.dynamic(row.text)),"plan row shown: "+row.text)
	var job4: Array=plan.jobs.filter(func(row): return row.id=="Job 4")
	check(not job4.is_empty() and job4[0].constraint.kind=="material" and job4[0].constraint.name=="BAR@1","Job 4 waits for its bar delivery: "+str(job4))
	# #985: the plan reads each person's own availability. With everyone on leave for two shifts no operation is placed.
	for worker in s.workers: worker.personal_leave=[[0,100000]]
	var away: Dictionary=surface.capacity_plan()
	check(not away.has("error") and away.jobs.is_empty() and away.unplaced.has("Job 4"),"people on leave are not scheduled: "+str(away))
	for worker in s.workers: worker.erase("personal_leave")
	proved.append("ACC-208 each rule changes only its decision; capacity plan names shift, resource and material")

# ---------------------------------------------------------------- Spanish

func spanish(game) -> void:
	var literal=RegEx.create_from_string("L\\.(?:t|f)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	for path in ["game/ui/inventory_surface.gd"]:
		var source: String=FileAccess.get_file_as_string("res://"+path)
		for found in literal.search_all(source):
			var text: String=found.get_string(1).replace("\\n","\n").replace("\\\"","\"")
			check(L.has_spanish(text),"%s: no Spanish for \"%s\"" % [path,text])
	var surface=game.inventory_surface
	for table in [surface.STATE_NAMES,surface.CAUSE_NAMES,surface.RELEASE_NAMES,surface.DISPATCH_NAMES,surface.ASSIGNMENT_NAMES]:
		for word in table.values(): check(L.has_spanish(word),"no Spanish for "+word)
	for word in Ledger.ZONE_KINDS+["early","late","partial","over","wrong","damaged","short","open","issued","released","Release","Dispatch","Assignment",
		"Inventory ledger","Dock appointments","Scheduling rules","Constraint and flow"]:
		check(L.has_spanish(word),"no Spanish for "+word)
	var clock:=RegEx.create_from_string("\\b\\d\\d:\\d\\d\\b") # shown texts have clock times, the tables have minutes
	for shown in messages:
		var text: String=clock.sub(shown,"minute 1",true)
		check(L.untranslated_parts(text).is_empty(),"model message without Spanish: %s %s" % [text,str(L.untranslated_parts(text))])
	L.select_locale("es")
	surface.open_ledger()
	check(page(game).contains("LIBRO DE INVENTARIO"),"the ledger reads in Spanish")
	surface.open_dock()
	check(page(game).contains("CITAS DE MUELLE"),"the dock reads in Spanish")
	surface.open_rules()
	check(page(game).contains("REGLAS DE PROGRAMACIÓN"),"the rules read in Spanish")
	surface.open_flow()
	check(page(game).contains("RESTRICCIÓN") and page(game).contains("FLUJO CRONOMETRADO"),"constraint and flow read in Spanish")
	L.select_locale("en")
	proved.append("Spanish surface and model messages")
