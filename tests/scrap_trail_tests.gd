extends "res://tests/test_case.gd"
## #1758 (ACC-6171): scrap is followed back to its cause, and every idea for offcuts, packaging and returned products shows
## what it brings and costs on what is really there, also when it does not pay.
const Model=preload("res://game/sim/simulation.gd")
const Scrap=preload("res://game/sim/scrap_trail.gd")
const Recovery=preload("res://game/sim/safety_recovery.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

var game

func run() -> void:
	L.install()
	L.select_locale("en")
	causes()
	figures()
	one_round()
	returned()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await page_works()
	texts()
	if failures.is_empty(): print("PASS: scrap trail %d checks: ACC-6171" % checks)
	quit(0 if failures.is_empty() else 1)

func business():
	var m=Model.new()
	m.start_business(1)
	return m

func said(m) -> Array: return Scrap.causes(m).map(func(row): return row.text % row.values)

func causes() -> void:
	var m=business()
	check(Scrap.causes(m).is_empty(),"nothing written off, no cause")
	m.ensure_material_lots()
	var lot: Dictionary=m.s.supply.lots[0]
	m.set_material_lot_hold(0,true)
	var value: int=int(lot.value_cents)
	check(m.scrap_held_stock(0).begins_with("Scrapped") and value>0,"setup: metal is thrown out unchecked")
	var rows: Array=Scrap.causes(m)
	check(rows.size()==1 and rows[0].cents==value and said(m)[0]=="%s from %s was thrown out on a doubt that nobody checked" % [m.MATERIALS[lot.kind],lot.supplier],"the cause is the missing check: %s" % [rows])
	lot.sample_review={"checked":2,"failures":1,"evidence":"Too thin","minute":0}
	check(said(m)[0].ends_with(" failed its check"),"measured metal names the supplier instead")
	# A batch made again leads back to the metal in it.
	var n=business()
	var batch: Dictionary=n.s.jobs[0]
	n.issue_material(batch)
	batch.status="Waiting"
	n.set_material_lot_hold(int(batch.material_lots[0].id),true)
	batch.cost_cents=maxi(int(batch.get("cost_cents",0)),12000)
	check(n.remake_held_batch(0).begins_with("Held batch scrapped"),"setup: a batch is made again")
	check(said(n).size()==1 and said(n)[0].begins_with("A batch was made again, because "),"a batch goes back to the held material: %s" % [said(n)])
	for ref in ["po:3:","item:bolt:","order:999:"]: Ledger.move(n,5.0,"materials","raw_inventory","scrap",ref)
	Ledger.move(n,5.0,"materials","raw_inventory","scrap","po:4:")
	check(Scrap.causes(n).any(func(row): return row.text.begins_with("A delivery came short") and row.times==2 and row.cents==1000) and Scrap.causes(n).any(func(row): return row.text=="Stock was written down"),"two short deliveries are one cause, and what names nothing is said so")
	var sum: int=Scrap.causes(n).reduce(func(total,row): return total+int(row.cents),0)
	check(sum==int(preload("res://game/sim/environment_rollup.gd").totals(n).scrap_cents),"the causes add up to the scrap on record")
	check(Scrap.causes(n)[0].cents==Scrap.causes(n).map(func(row): return row.cents).max(),"dearest first")

func idea(m, id: String) -> Dictionary: return Scrap.ideas(m,Scrap.IDEAS[id].stream).filter(func(row): return row.id==id)[0]

func figures() -> void:
	var m=business()
	for stream in Scrap.STREAMS:
		check(Scrap.ideas(m,stream).size()==3 and Scrap.ideas(m,stream).all(func(row): return row.example),"with nothing there, %s shows examples" % stream)
	for way in ["reuse","sale","repair"]: check(Scrap.IDEAS.values().any(func(row): return row.way==way),"there is an idea for "+way)
	Ledger.move(m,300.0,"materials","equity","scrap","po:1:") # 100 kg
	check(Scrap.pile(m,"offcuts")=={"amount":100,"cents":30000},"the pile is what was written off")
	var wage: float=m.worker_wage(m.s.workers[0])*100.0
	var cut: Dictionary=idea(m,"recut")
	check(not cut.example and cut.amount==100 and cut.value_cents==7500 and cut.minutes==50 and cut.net_cents==7500-roundi(50*wage),"what it brings, less the time it takes: %s" % cut)
	for id in Scrap.IDEAS:
		var row: Dictionary=idea(m,id)
		check(row.net_cents==row.value_cents-row.trip_cents-row.labour_cents and row.minutes<=Scrap.ROUND_MINUTES,id+": the sum is right and fits a round")
	var worse: Dictionary=idea(m,"straighten")
	check(worse.net_cents<0 and worse.from==-1,"an idea can cost more than it saves, however much there is: %s" % worse)
	# The turning point is a real one: a kilogram less and it does not pay.
	var from: int=int(idea(m,"neighbour").from)
	check(from>1,"a trip needs enough to carry: %d" % from)
	var small: Callable=func(kg: int) -> int:
		var n=business()
		Ledger.move(n,kg*3.0,"materials","equity","scrap","po:1:")
		return int(idea(n,"neighbour").net_cents)
	check(small.call(from-2)<=0 and small.call(from+2)>0,"below %d kg it loses, above it gains: %d and %d" % [from,small.call(from-2),small.call(from+2)])
	for job in m.s.jobs.slice(0,3): job.status="Delivered"
	check(Scrap.pile(m,"packaging").amount==3*Scrap.BOX_KG and idea(m,"cartons").net_cents<0 and idea(m,"cartons").from>12,"fetching three boxes does not pay yet")

func one_round() -> void:
	var m=business()
	Ledger.move(m,60.0,"materials","equity","scrap","po:1:") # 20 kg
	var cash: float=m.s.cash
	check(Scrap.carry_out(m,"neighbour",0).is_empty(),"a bad idea can be tried")
	check(is_equal_approx(m.s.cash,cash-21.0),"the trip costs more than the metal brings: %.2f" % (m.s.cash-cash))
	check(m.s.workers[0].incident_absences.back()==[int(m.s.minute),int(m.s.minute)+2],"and somebody is away from the work")
	check(Scrap.pile(m,"offcuts").amount==0 and not Scrap.carry_out(m,"recut",0).is_empty(),"the same metal is not sold twice")
	check(m.s[Scrap.KEY].done.size()==1 and m.s[Scrap.KEY].done[0].net_cents<0,"what was tried is kept with its result")
	for minute in 5: m.tick()
	var kept: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(m.s)))
	check(SaveValidation.problem(kept).is_empty() and Model.valid_systems(kept) and m.validate_state(),"it saves and loads: "+SaveValidation.problem(kept))
	for broken in [{"used":{"gold":1}},{"used":{"offcuts":-1}},{"done":[{"idea":"recut"}]},{"done":3}]:
		var bad: Dictionary=kept.duplicate(true)
		bad[Scrap.KEY].merge(broken,true)
		check(not Scrap.valid_state(bad),"refused: %s" % broken)
	Ledger.move(m,3000.0,"materials","equity","scrap","po:1:")
	check(idea(m,"recut").amount==120 and idea(m,"recut").minutes==60,"one round is an hour of one person at most")
	check(not Scrap.issue(m,"recut",-1).is_empty() and not Scrap.issue(m,"nothing",0).is_empty(),"nobody there, no idea: refused")
	m.s.minute=m.shift_limit()
	check(Scrap.issue(m,"recut",0).begins_with("Do this during a shift"),"not after the shift")

func returned() -> void:
	var m=business()
	m.s.jobs[0].merge({"returned_at":0,"price":200},true)
	check(Scrap.pile(m,"returns")=={"amount":1,"cents":20000},"a returned order can be used again")
	check(idea(m,"mend").net_cents>0 and idea(m,"seconds").net_cents>0 and idea(m,"parts").net_cents<0,"repair and sale pay, taking it apart does not")
	m.s.outbound={"orders":[{"id":"A","price":50}],"returns":[{"order":"A","qty":4,"disposition":{"action":"scrap"}},{"order":"A","qty":9,"disposition":{"action":"restock"}}]}
	check(Scrap.pile(m,"returns")=={"amount":5,"cents":40000},"scrapped returns of the outbound desk count, restocked ones do not")
	m.s.packaging={"profiles":[{"id":"box"},{"id":"rack","returnable":true}],"loads":[{"profile":"box","tare_kg":3,"dunnage_kg":2},{"profile":"rack","tare_kg":90,"dunnage_kg":0}]}
	check(Scrap.pile(m,"packaging").amount==5,"where loads are weighed their real packaging counts, a returnable rack does not")

func page() -> String: return game.report_text.text

func links() -> Array: return game.report_links.get_children().filter(func(node): return node is Button)

func press(text: String) -> void:
	for button in links():
		if button.text.begins_with(text):
			button.pressed.emit()
			return
	check(false,"no link "+text)

func press_key(code: int) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=down
		root.push_input(event)
	for frame in 3: await process_frame

func page_works() -> void:
	game.launch_business(1)
	var m=game.model
	game.operations_desk.open_desk()
	press("Scrap and its second life")
	check(page().contains("Nothing has been written off yet.") and page().contains("none yet, so these are examples on 40 kg") and page().contains("Draft, not reviewed."),"an empty floor shows examples and says so: "+page())
	check(not links().any(func(button): return button.text.begins_with("Cut small parts")),"and nothing to carry out")
	Ledger.move(m,60.0,"materials","equity","scrap","po:1:")
	game.operations_desk.scrap.open()
	check(page().contains("A delivery came short") and page().contains("What would stop it: Agree with the supplier") and page().contains("20 kg here now"),"the cause and what would stop it")
	check(page().contains("Pays: gains $") and page().contains("Does not pay yet: loses $") and page().contains("and more of it does not help"),"ideas that pay, that do not pay yet and that never pay")
	var was: Vector2i=root.size
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		root.size=size
		for language in ["en","es"]:
			L.select_locale(language)
			game.operations_desk.scrap.open()
			for frame in 4: await process_frame
			check(root.gui_get_focus_owner() in links() and game.get_viewport().get_visible_rect().encloses(game.report_panel.get_global_rect()),"%s %s: the page fits and a link has the focus" % [size,language])
			if language=="es": check(page().contains("LA MERMA Y SU SEGUNDA VIDA") and page().contains("Compensa: gana ") and not page().contains("Pays"),"in Spanish: "+page())
	root.size=was
	L.select_locale("en")
	game.operations_desk.scrap.open()
	for frame in 3: await process_frame
	for step in 20:
		if root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text.begins_with("Sell the offcuts"): break
		await press_key(KEY_TAB)
	await press_key(KEY_ENTER)
	check(m.s.has(Scrap.KEY) and page().contains("WHAT YOU TRIED") and page().contains(": loses $22.00"),"Tab and Enter carry out an idea, and the page keeps its loss: "+page())
	check(links().filter(func(button): return button.has_meta("way_back")).size()==2,"with the ways back")

func texts() -> void:
	var found: Array=Scrap.STREAMS.values()+Scrap.IDEAS.values().map(func(row): return row.text)
	for path in ["res://game/ui/scrap_page.gd","res://game/sim/scrap_trail.gd"]:
		for hit in RegEx.create_from_string("\"([A-Z%(][^\"]* [^\"]*)\"").search_all(FileAccess.get_file_as_string(path)): found.append(hit.get_string(1))
	for text in found: check(L.TABLES.any(func(table): return table.has(text)),"Spanish: "+text)
