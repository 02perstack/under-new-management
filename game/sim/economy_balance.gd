extends RefCounted
## Headless balance probe (ACC-016). Plays campaign chapters and Training scenarios with fixed,
## deterministic policies and reports the economy numbers used by economy_balance_tests.gd.
## Policies only use public simulation actions a player can take.

const SectorFloor=preload("res://game/sim/environment_pack.gd")
const Model=preload("res://game/sim/simulation.gd")
const People=preload("res://game/sim/people.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Inventory=preload("res://game/sim/item_inventory.gd")
const MAX_SHIFTS=16

## Cheapest, median and most expensive catalogue price for each stage.
static func price_band(kind: int) -> Dictionary:
	var prices: Array=Catalogue.machines(kind).map(func(m): return Catalogue.game_price(m))
	prices.sort()
	if prices.is_empty(): return {"low":Model.PRICES[kind],"mid":Model.PRICES[kind],"high":Model.PRICES[kind]}
	return {"low":prices[0],"mid":prices[prices.size()/2],"high":prices.back()}

static func line_cost(stages: Array, band: String) -> int:
	var total: int=0
	for kind in stages: total+=int(price_band(int(kind))[band])
	return total

static func maintain(model) -> void:
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if station.get("broken",false) and station.get("service_left",0)==0:
			if model.s.has("supply") and model.s.supply.get("spares",0)==0 and model.s.supply.get("spare_due",0)==0:
				model.buy_spare()
			model.service_station(index)
		elif model.station_available(station) and station.get("wear",0)>=85:
			model.service_station(index)

static func order_to_target(model, kind: int, target: int) -> void:
	var available: int=model.s.supply.stock[kind]
	for delivery in model.s.supply.incoming:
		if delivery.kind==kind: available+=delivery.units
	for lot in range(ceili(float(target-available)/Model.SUPPLY_LOT)):
		model.buy_material(kind)

## policy: "sensible" builds and expands like a careful player; "passive" keeps the opening line,
## never expands, hires or relocates. "median" and "lavish" follow the sensible plan but buy every new
## production machine from the workplace catalogue at its own price: "median" takes the stage's median
## catalogue machine, "lavish" the stage's dearest machine whenever cash allows (otherwise the median
## one, otherwise none). Opening machines a functioning shop or turnaround already owns are kept.
const CATALOGUE_POLICIES={"median":"mid","lavish":"high"}
## A distressed shop cannot spend its entire balance on equipment before collecting the next
## invoices. Preserve a working-cash allowance for roughly one shift's six-person payroll ($704),
## carrying charges (about $600 as the line grows), and several $120 maintenance services.
## Materials are ordered separately before deferred equipment is retried. This is an authored
## player policy, not a new purchase restriction or difficulty subsidy (#1355, ACC-042).
const TURNAROUND_CATALOGUE_RESERVE=1800

## The catalogue machine at a stage's price band ("low", "mid" or "high").
static func band_machine(kind: int, band: String) -> Dictionary:
	var target: int=int(price_band(kind)[band])
	for machine in Catalogue.machines(kind):
		if Catalogue.game_price(machine)==target: return machine
	return {}

## Builds a new production machine for the policy. Stage policies use plain placement at the stage
## price; catalogue policies buy a catalogue machine at the planned cell, or the first free one.
static func build(model, kind: int, cell: Vector2i, rotation: int, policy: String, result: Dictionary) -> bool:
	if not CATALOGUE_POLICIES.has(policy):
		return model.place(kind,cell,-1,rotation).begins_with("Layout updated")
	var bands: Array=["high","mid"] if policy=="lavish" else ["mid"]
	var reserve: int=TURNAROUND_CATALOGUE_RESERVE if int(model.s.business.get("origin",-1))==2 else 0
	for band in bands:
		var machine: Dictionary=band_machine(kind,band)
		if machine.is_empty() or model.s.cash<Catalogue.game_price(machine)+reserve: continue
		var placed: bool=model.place_catalogue_machine(machine,cell,rotation).begins_with("Layout updated")
		# A large premium machine that does not fit its planned cell goes wherever the floor has room
		# (the first free tile). A median line machine goes on the free tile nearest its planned cell:
		# an earlier version also took the first free tile, so a lavish 6-tile Tube laser covering the
		# planned Assembly cell sent the second Assembly station to the far corner (ACC-074).
		if not placed:
			placed=place_anywhere(model,machine) if band=="high" or result.get("corner_fallback",false) else place_near(model,machine,cell)
		if placed:
			result.catalogue_bought.append("%s $%d" % [machine.name,Catalogue.game_price(machine)])
			result.catalogue_spend+=Catalogue.game_price(machine)
			if band=="high": result.premium_bought+=1
			return true
	# A machine the business cannot afford yet is bought at a later shift opening, as a player would.
	result.catalogue_skipped+=1
	result.catalogue_deferred.append([kind,cell,rotation])
	return false

## Hires people; a hire the business cannot afford yet is retried at the next shift opening.
static func recruit(model, count: int, result: Dictionary) -> void:
	for i in count:
		var message: String=People.hire(model)
		if message.begins_with("Recruitment requires"): result.hires_deferred+=1

static func retry_deferred(model, policy: String, result: Dictionary) -> void:
	var waiting: Array=result.catalogue_deferred
	result.catalogue_deferred=[]
	for entry in waiting:
		if not build(model,int(entry[0]),entry[1],int(entry[2]),policy,result): result.catalogue_skipped-=1
	result.catalogue_skipped=maxi(0,result.catalogue_skipped)

const OPENING_SERVICE=60

## A careful player answers the problem announced for tomorrow, always the same cheap way and without trying it on a copy.
const CAREFUL_ANSWERS={"stop":"later","away":"early","late":"fetch","rush":"refuse"}

## `decide`, when given, takes one history's extra player actions at each shift opening, and `evening` those after its close,
## in place of the careful answers.
## `keep_going` plays that many shifts, also past the campaign goal.
## `stock` is how the player buys material (#1598): the units ordered up to at each opening, then the units ordered up to all through the shift.
static func run_campaign(origin: int, difficulty: int, policy: String, corner_fallback: bool=false, decide: Callable=Callable(), evening: Callable=Callable(), keep_going: int=0, run_seed: int=0, stock: Array=[16,0]) -> Dictionary:
	var model=Model.new()
	model.start_business(origin,difficulty,true)
	if run_seed>0: model.s.business[Model.ShiftProblems.KEY]={"seed":run_seed}
	var result: Dictionary={"origin":origin,"difficulty":difficulty,"policy":policy,"start_cash":int(model.s.cash),
		"goal":false,"shifts":0,"chapters":[],"min_cash":int(model.s.cash),"end_cash":0,"bridge":false,"premium_bought":0,"invalid":false,
		"catalogue_bought":[],"catalogue_spend":0,"catalogue_skipped":0,"catalogue_deferred":[],"hires_deferred":0,"corner_fallback":corner_fallback,"dry_minutes":0,"stock_units":0}
	if origin==0:
		build(model,0,Vector2i(1,4),0,policy,result); build(model,1,Vector2i(3,4),0,policy,result); build(model,2,Vector2i(5,4),0,policy,result)
	elif origin==1 and policy!="passive":
		for kind in 3:
			var target: Vector2i=[Vector2i(1,4),Vector2i(3,4),Vector2i(5,4)][kind]
			model.place(kind,target,kind)
	elif policy!="passive":
		build(model,1,Vector2i(4,4),0,policy,result)
	if policy!="passive":
		build(model,0,Vector2i(2,3),0,policy,result)
		if origin<2: build(model,1,Vector2i(4,3),0,policy,result)
	model.s.cap=4
	for step in keep_going if keep_going>0 else MAX_SHIFTS:
		var business: Dictionary=model.s.business
		var sector: int=business.sector
		order_to_target(model,sector,int(stock[0])) # today's orders before kits for the next sector: short of cash, the other way round stops the line
		if policy!="passive":
			if sector<2 and business.project==0 and business.trust>=2 and model.s.cash>=Model.EXPANSION_COST+2000:
				model.fund_expansion()
			if business.project>0 and model.s.supply.stock[sector+1]<16:
				order_to_target(model,sector+1,16)
			prepare_wiring(model)
		if step>0 and not result.catalogue_deferred.is_empty(): retry_deferred(model,policy,result)
		if step>0 and result.hires_deferred>0:
			var waiting: int=result.hires_deferred
			result.hires_deferred=0
			recruit(model,waiting,result)
		if policy!="passive" and difficulty==2 and origin<2 and sector==1 and model.s.workers.size()==4:
			recruit(model,2,result)
			build(model,2,Vector2i(6,4),0,policy,result)
			model.s.cap=6
		if policy!="passive" and origin==2 and step>=1:
			for index in range(3):
				var station: Dictionary=model.s.stations[index]
				var target: Vector2i=[Vector2i(1,4),Vector2i(3,4),Vector2i(5,4)][index]
				if model.cell_vec(station.cell)!=target and model.station_available(station):
					model.place(station.kind,target,index)
			if step==1:
				build(model,2,Vector2i(6,4),0,policy,result); build(model,1,Vector2i(4,3),0,policy,result)
				recruit(model,2,result)
			if step==5:
				build(model,0,Vector2i(2,5),0,policy,result); build(model,0,Vector2i(3,5),0,policy,result); build(model,0,Vector2i(4,5),0,policy,result)
				model.s.cap=6
		if policy!="passive":
			for index in model.s.stations.size(): # serviced before the work starts: a machine that is busy all shift would break down in it
				if model.s.stations[index].get("wear",0)>=OPENING_SERVICE: model.service_station(index)
		if decide.is_valid(): decide.call(model)
		result.min_cash=mini(result.min_cash,int(model.s.cash))
		while not model.shift_ended():
			maintain(model)
			if stock[1]>0: order_to_target(model,sector,int(stock[1]))
			model.tick()
			result.min_cash=mini(result.min_cash,int(model.s.cash))
			result.dry_minutes+=int(int(model.s.supply.stock[sector])==0 and material_shortfall(model)[sector]>0)
		result.stock_units+=int(model.s.supply.stock[sector]) # left on the shelf at the close
		if not model.validate_state(): result.invalid=true; break
		result.shifts=business.shift
		var chapter: Dictionary=Model.Chapters.result(model)
		var ledger: Dictionary=model.shift_finances()
		result.chapters.append({"id":chapter.get("id",""),"complete":chapter.get("complete",false),"on_time":model.on_time(),"cash":int(model.s.cash),
			"demand":str(business.get("demand_level","steady")),"open":model.open_orders(),
			"delivered":int(model.s.completed),"invoiced":int(ledger.get("invoiced",0)),"materials":int(ledger.get("materials",0)),"labor":int(ledger.get("labor",0)),"upkeep":int(ledger.get("upkeep",0)),"carrying":int(ledger.get("carrying",0)),
			"spending":int(ledger.get("spending",0)),"stations":model.s.stations.size(),"workers":model.s.workers.size()})
		if model.business_goal_met():
			result.goal=true
			if keep_going==0: break
		if model.s.cash<0 and model.campaign_cash_blocker()=="bridge":
			model.request_bridge_funding(); result.bridge=true
		if evening.is_valid(): evening.call(model)
		elif policy!="passive": Model.ShiftProblems.choose(model,CAREFUL_ANSWERS.get(Model.ShiftProblems.tomorrow(model).get("kind",""),""))
		if not model.next_business_shift().begins_with("New shift"): break
	result.end_cash=int(model.s.cash)
	result.layout=model.s.stations.map(func(st): return {"name":str(st.get("name",Model.TYPES[int(st.kind)])),"cell":Vector2i(int(st.cell[0]),int(st.cell[1]))})
	return result

## What the wiring chapter needs before it opens: a wiring bench and one person who may do the live test.
static func prepare_wiring(model) -> void:
	if model.ELECTRICAL not in model.workplace_stages(): return
	if not model.s.stations.any(func(station): return int(station.kind)==model.ELECTRICAL) and model.s.cash>=model.PRICES[model.ELECTRICAL]+1000:
		for cell in [Vector2i(4,6),Vector2i(3,6),Vector2i(5,6),Vector2i(2,6),Vector2i(6,6)]:
			if model.place(model.ELECTRICAL,cell).begins_with("Layout updated"): break
	if model.s.workers.any(func(worker): return int(worker.training)>0): return
	var wiring: int=model.s.workers.filter(func(worker): return model.ELECTRICAL in worker.skills).size()
	# An inspector for the live test, and the cutter, who has nothing to cut in this chapter.
	for skill in ([model.INSPECTION] if model.live_testers().is_empty() else [])+([Catalogue.CUTTING] if wiring<model.WIRING_CREW else []):
		for index in model.s.workers.size():
			var worker: Dictionary=model.s.workers[index]
			if skill in worker.skills and model.ELECTRICAL not in worker.skills and model.train(index).begins_with("Training started"): break

static func place_anywhere(model, machine: Dictionary) -> bool:
	if model.s.cash<Catalogue.game_price(machine): return false
	for y in range(1,model.site_height()-1):
		for x in range(1,model.site_width()-1):
			if model.place_catalogue_machine(machine,Vector2i(x,y)).begins_with("Layout updated"): return true
	return false

## Places a catalogue machine on the free tile nearest its planned cell (Manhattan distance, then
## row-major), as a player keeps a new machine beside the line. Earlier the policies fell back
## to the first free tile from the top-left corner: a lavish 6-tile Tube laser covering the planned
## Assembly cell sent the second Assembly station to the far corner (ACC-074).
static func place_near(model, machine: Dictionary, planned: Vector2i) -> bool:
	if model.s.cash<Catalogue.game_price(machine): return false
	var cells: Array=[]
	for y in range(1,model.site_height()-1):
		for x in range(1,model.site_width()-1): cells.append(Vector2i(x,y))
	cells.sort_custom(func(a,b):
		var da: int=absi(a.x-planned.x)+absi(a.y-planned.y); var db: int=absi(b.x-planned.x)+absi(b.y-planned.y)
		return da<db or (da==db and (a.y<b.y or (a.y==b.y and a.x<b.x))))
	for cell in cells:
		if model.place_catalogue_machine(machine,cell).begins_with("Layout updated"): return true
	return false

static func machine_named(name: String) -> Dictionary:
	for machine in Catalogue.machines():
		if machine.name==name: return machine
	return {}

## Trains one available person for every routed stage nobody is qualified for. A course always
## teaches the person's first missing workplace stage, so only matching candidates are sent.
static func staff_gaps(model) -> Array:
	var trained: Array=[]
	var needed: Dictionary={}
	for job in model.s.jobs:
		for step in job.get("route",[]): needed[int(step)]=true
	for kind in needed:
		if model.s.workers.any(func(w): return kind in w.skills or (w.training>0 and int(w.train_kind)==kind)): continue
		for index in model.s.workers.size():
			var worker: Dictionary=model.s.workers[index]
			var open: Array=model.training_gaps(worker)
			if not open.is_empty() and int(open[0])==kind and model.train(index).begins_with("Training started"):
				trained.append(kind)
				break
	return trained

## Generic scenario policy: keep machines serviced and buy spares. With upgrade_name, the
## "sensible build" first buys that catalogue machine and places it on the first free tile.
static func run_scenario(path: String, upgrade_name: String="", train_gaps: bool=false) -> Dictionary:
	var parsed=Scenario.parse(FileAccess.get_file_as_string(path))
	if parsed.has("error"): return {"path":path,"error":parsed.error}
	var model=parsed.model
	var upgraded: bool=false
	if not upgrade_name.is_empty():
		var machine: Dictionary=machine_named(upgrade_name)
		upgraded=not machine.is_empty() and place_anywhere(model,machine)
	var trained: Array=staff_gaps(model) if train_gaps else []
	var stages: Dictionary={}
	for job in model.s.jobs:
		for step in job.get("route",[0,1,2]): stages[int(step)]=true
	var used: Array=stages.keys(); used.sort()
	var result: Dictionary={"path":path.get_file(),"start_cash":int(model.s.cash),"orders":model.open_orders(),
		"stages":used,"mid_line":line_cost(used,"mid"),"premium_line":line_cost(used,"high"),"min_cash":int(model.s.cash)}
	var guard: int=0
	while not model.shift_ended() and guard<Model.MINUTES_PER_WEEK+60:
		maintain(model)
		model.tick(); guard+=1
		result.min_cash=mini(result.min_cash,int(model.s.cash))
	result.delivered=model.s.completed
	result.on_time=model.on_time()
	result.end_cash=int(model.s.cash)
	result.minutes=model.s.minute
	result.valid=model.validate_state()
	result.upgraded=upgraded
	result.trained=trained
	result.late=model.s.jobs.filter(func(j): return not j.has("component_for") and (j.status!="Delivered" or j.finished>j.due)).map(func(j): return j.name)
	result.route_stages={}
	for job in model.s.jobs:
		for step in job.get("route",[]): result.route_stages[int(step)]=true
	return result

## --- Authored Training policy (ACC-043) -------------------------------------------------------
## An attentive manager using only player actions: train every routed stage nobody holds at minute 0,
## buy material the open order book still lacks, check in each unloaded delivery (holding loads that
## require incoming inspection), record a passing incoming sample and release held lots, put staged
## stock away to the first rack with room, sign off safety holds once their controls are checked,
## and keep machines serviced. Scenario-specific steps live in AUTHORED_STEPS.

const SAMPLE_NOTE="Incoming check passed."
const SAFETY_NOTE="Access route and guarding checked."

## Material still needed by orders that have not drawn any.
static func material_shortfall(model) -> Array:
	var need: Array=[0,0,0]
	for job in model.s.jobs:
		if job.has("component_for") or job.status in ["Delivered","Consumed","In transit"] or not job.get("material_lots",[]).is_empty() or int(job.get("started",-1))>=0: continue
		var bill: Array=model.order_bill(job)
		for kind in bill.size(): need[kind]+=int(bill[kind])
	for kind in need.size():
		need[kind]-=int(model.s.supply.stock[kind])
		for delivery in model.s.supply.incoming:
			if int(delivery.kind)==kind: need[kind]-=int(delivery.units)
		var dock: Dictionary=model.s.supply.get("receiving",{}).get("dock",{})
		if not dock.is_empty() and int(dock.kind)==kind: need[kind]-=int(dock.units)
	return need

static func buy_shortfall(model, supplier: int, event_log: Array) -> void:
	if not model.s.has("supply"): return
	var need: Array=material_shortfall(model)
	for kind in need.size():
		for lot in range(ceili(float(need[kind])/Model.SUPPLY_LOT)):
			var message: String=model.buy_material(kind,supplier)
			event_log.append("m%d buy %s: %s" % [model.s.minute,Model.MATERIALS[kind],message])

static func attend(model, event_log: Array) -> void:
	if not model.s.has("supply"): return
	var supply: Dictionary=model.s.supply
	var receiving: Dictionary=supply.get("receiving",{})
	var dock: Dictionary=receiving.get("dock",{})
	if not dock.is_empty() and model.Receiving.ready(dock,model.s.minute):
		var held: int=int(dock.units) if dock.get("requires_inspection",false) else 0
		if dock.has("sku"): held=int(dock.units) if model.s.item_inventory.get(dock.sku,{}).has("held") else 0
		var message: String=model.check_in_delivery(held,0)
		if message.begins_with("Receiving staging is full"):
			put_away(model,event_log)
		elif message.begins_with("Checked in"): event_log.append("m%d %s" % [model.s.minute,message])
	for id in supply.get("lots",[]).size():
		var lot: Dictionary=supply.lots[id]
		if lot.get("held",false) and int(lot.get("remaining",0))>0 and model.held_lot_ancestor(lot)==id:
			if lot.get("sample_review",{}).is_empty():
				event_log.append("m%d %s" % [model.s.minute,model.record_lot_sample(id,1,0,SAMPLE_NOTE)])
			event_log.append("m%d %s" % [model.s.minute,model.set_material_lot_hold(id,false)])
	put_away(model,event_log)
	attend_parts(model,event_log)
	for index in model.s.stations.size():
		if model.station_activity(index)=="Interrupted":
			var handover: String=model.handover_incident(index)
			if handover.begins_with("Owner assigned"): event_log.append("m%d %s" % [model.s.minute,handover])
	for index in model.s.get("safety_incidents",[]).size():
		var incident: Dictionary=model.s.safety_incidents[index]
		if not incident.has("controlled_at") and int(incident.minute)<=model.s.minute and model.s.minute>=int(incident.minute)+int(incident.control_minutes):
			var result: String=model.close_safety_incident(index,SAFETY_NOTE)
			if not result.begins_with("Controls are being checked"): event_log.append("m%d %s" % [model.s.minute,result])
	attend_gates(model,event_log)
	maintain(model)

## Gate checks (sector floors): complete the batch record and record the test for each waiting order.
static func attend_gates(model, event_log: Array) -> void:
	if not model.s.has("quality_gates"): return
	sort_held_batches(model,event_log)
	for job in model.s.jobs:
		if not job.has("gate_due") or job.has("ncr"): continue
		if not SectorFloor.staged(model,int(job.id)):
			var picked: String=SectorFloor.pick(model,int(job.id))
			if picked.begins_with("Only "): picked=SectorFloor.replenish(model)
			if picked.begins_with("Order ") or picked.begins_with("Replenishment"): event_log.append(picked)
			continue
		for worker in model.s.workers.size():
			if not Model.QualityGates.can_test(model,worker): continue
			if SectorFloor.book(model).get("batch_record",false) and not SectorFloor.signed(model,int(job.id)): event_log.append(SectorFloor.sign_record(model,int(job.id),worker))
			event_log.append("m%d %s" % [model.s.minute,Model.QualityGates.record_test(model,int(job.id),worker,true,"Measured at the gate.")])
			break

## A held batch with a unit count is contained, corrected and sorted so its good units still ship.
static func sort_held_batches(model, event_log: Array) -> void:
	for ncr in model.s.quality_gates.ncrs:
		var order: int=int(ncr.order)
		if not model.s.jobs[order].has("ncr") or SectorFloor.piece_result(model,order).is_empty(): continue
		for worker in model.s.workers.size():
			if not Model.QualityGates.has_authority(model,worker): continue
			if not ncr.has("containment"): Model.QualityGates.contain(model,int(ncr.id),"order",worker)
			if not ncr.has("correction"): Model.QualityGates.correct(model,int(ncr.id),"Cause found at the station and removed.")
			if SectorFloor.book(model).batch_record: SectorFloor.sign_record(model,order,worker)
			event_log.append("m%d %s" % [model.s.minute,Model.QualityGates.dispose(model,int(ncr.id),order,"sort",worker,"Every piece inspected.")])
			break

## Revisioned parts: buy a short revision once, inspect and release held purchase lots, put intake away.
static func attend_parts(model, event_log: Array) -> void:
	var inventory: Dictionary=model.s.get("item_inventory",{})
	if inventory.is_empty(): return
	for job in model.s.jobs:
		if job.status not in ["Backlog","Waiting","Scheduled"] or not Inventory.enabled(model.s,job): continue
		var short: String=str(Inventory.quote(model.s,job).get("short",""))
		if short.is_empty(): continue
		var record: Dictionary=inventory.get(short,{})
		var pending: bool=record.get("lots",[]).any(func(lot): return lot.stage in ["held","intake","moving"]) 			or model.s.supply.incoming.any(func(delivery): return delivery.get("sku","")==short) or model.s.supply.get("receiving",{}).get("dock",{}).get("sku","")==short
		if pending: continue
		var units: int=0
		for line in job.recipe_snapshot.bom:
			if short in line.approved: units=int(line.units)
		units=maxi(1,units-int(record.get("stock",0)))
		event_log.append("m%d %s" % [model.s.minute,Inventory.receive(model,short,units)])
	for key in inventory:
		var lots: Array=inventory[key].get("lots",[])
		for index in lots.size():
			var lot: Dictionary=lots[index]
			if lot.stage=="held" and int(lot.remaining)>0 and lot.get("source")=="Purchased delivery":
				event_log.append("m%d %s" % [model.s.minute,Inventory.release_lot(model,key,index)])
			if lot.stage=="intake" and int(lot.remaining)>0:
				var moved: String=Inventory.move_lot(model,key,index)
				if moved.contains("moving to the parts store"): event_log.append("m%d %s" % [model.s.minute,moved])

static func put_away(model, event_log: Array) -> void:
	var warehouse: Dictionary=model.s.supply.get("warehouse",{})
	if warehouse.is_empty() or not warehouse.move.is_empty(): return
	for id in model.s.supply.get("lots",[]).size():
		var lot: Dictionary=model.s.supply.lots[id]
		if int(lot.get("location",0))!=-1 or int(lot.get("remaining",0))<=0: continue
		for destination in warehouse.locations.size():
			if model.warehouse_free_space(destination)>=int(lot.remaining):
				var message: String=model.move_stock_lot(id,destination)
				if message.begins_with("Moving"):
					event_log.append("m%d %s" % [model.s.minute,message])
					return

## Runs one Training scenario under the authored policy plus its scenario-specific steps and reports
## the customer orders delivered and on time against the scenario's completion target.
static func run_authored(path: String, steps: Dictionary={}) -> Dictionary:
	var parsed=Scenario.parse(FileAccess.get_file_as_string(path))
	if parsed.has("error"): return {"path":path.get_file(),"error":parsed.error}
	var model=parsed.model
	var event_log: Array=[]
	var supplier: int=int(steps.get("supplier",0))
	var start_cash: int=int(model.s.cash)
	var opening: Array=[]
	for action in steps.get("opening",[]):
		var message: String=str(action[1].call(model))
		opening.append({"step":action[0],"result":message,"ok":not str(action[2]).is_empty() and message.contains(action[2])})
		event_log.append("m0 %s: %s" % [action[0],message])
	if steps.get("train_gaps",true): event_log.append("m0 trained %s" % str(staff_gaps(model)))
	var guard: int=0
	var min_cash: int=int(model.s.cash)
	# Order-minutes spent waiting, by what the order waits for.
	var waits: Dictionary={"stage":[0,0,0],"material":0,"slot":0}
	while not model.shift_ended() and guard<Model.MINUTES_PER_WEEK+60:
		min_cash=mini(min_cash,int(model.s.cash))
		if steps.get("buy",true): buy_shortfall(model,supplier,event_log)
		attend(model,event_log)
		for timed in steps.get("timed",[]):
			if int(timed[0])==model.s.minute: event_log.append("m%d %s" % [model.s.minute,str(timed[1].call(model))])
		model.tick(); guard+=1
		for job in model.s.jobs:
			if job.status=="Waiting" and int(job.stage)<3: waits.stage[int(job.stage)]+=1
			elif job.status=="Backlog" and model.s.has("supply") and not model.material_shortage(job).is_empty(): waits.material+=1
			elif job.status=="Backlog" and model.active_count()>=model.s.cap: waits.slot+=1
	var customer: Array=model.s.jobs.filter(func(j): return not j.has("component_for"))
	var delivered: Array=customer.filter(func(j): return j.status=="Delivered")
	return {"path":path.get_file(),"orders":customer.size(),"delivered":delivered.size(),
		"on_time":delivered.filter(func(j): return int(j.finished)<=int(j.due)).size(),
		"undelivered":customer.filter(func(j): return j.status!="Delivered").map(func(j): return "%s (%s)" % [j.name,j.status]),
		"start_cash":start_cash,"end_cash":int(model.s.cash),"min_cash":min_cash,"valid":model.validate_state(),"minutes":model.s.minute,"opening":opening,"log":event_log,"waits":waits}

## Scenario-specific steps for lessons whose order book needs a decision, each the intervention the
## workshop notes name. opening: [step, action, text its result must contain]; supplier: purchasing terms.
static func authored_steps(file: String) -> Dictionary:
	if file.begins_with("sector-"):
		# Every sector control goes in before the clock starts; hazards get their workflow control.
		return {"opening":[["sector controls",func(m):
			for entry in SectorFloor.book(m).get("controls",[]): SectorFloor.put_in_place(m,entry.id)
			for area in m.s.get("hazards",{}).get("areas",[]): Model.Hazards.apply_control(m,int(area.id),Model.Hazards.KINDS[area.kind].controls.keys()[1])
			return "Sector controls set.","Sector controls set."]]}
	match file:
		"fit-check.json":
			# "Compare coaching or a fit fixture": the fixture stops complex-setup rework.
			return {"opening":[["fit fixture on Assembly",func(m): return m.install_fixture(1),"Assembly is offline"]]}
		"wrong-bottleneck.json":
			# The constraint is Assembly and Inspection capacity, not Cutting: add both near the cutters.
			return {"opening":[["second Assembly",func(m): return m.place(1,Vector2i(5,3)),"Layout updated"],
				["second Inspection",func(m): return m.place(2,Vector2i(6,4)),"Layout updated"]]}
		"belt-clearance.json":
			# Inspection sits far from the belt's end; moving it beside the belt clears the queue.
			return {"opening":[["move Inspection beside the belt",func(m): return m.place(2,Vector2i(8,4),2),"Layout updated"]]}
		"rush-order.json":
			# The workshop's reference plan: express kits and cross-train Jules at minute 0, plus a second
			# Assembly bench so the guard batch is not the price of the rush order.
			return {"supplier":1,"train_gaps":false,"opening":[["train Jules for Assembly",func(m): return m.train(1),"Training started"],
				["second Assembly",func(m): return m.place(1,Vector2i(5,4)),"Layout updated"]]}
		"first-shift-away.json","picking-shift.json":
			# Buy electrical kits express, add Assembly cover for the minute-72 outage and coach setups.
			return {"supplier":1,"opening":[["second Assembly",func(m): return m.place(1,Vector2i(5,5)),"Layout updated"],
				["coach the setup standard",func(m): return m.coach_setup(),"is coaching for 18m"]]}
	return {}
