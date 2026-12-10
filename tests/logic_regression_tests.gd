extends "res://tests/test_case.gd"
## ACC-041: logic assertions the build 8 re-review found missing. Exact scenario error text, Mk 2/Mk 3
## charge and commissioning (scaled to catalogue prices), departed workers and development goals,
## notice thresholds on both sides for every difficulty, customer renegotiation and the -15% floor.

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Crew=preload("res://game/sim/people.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Save=preload("res://game/sim/save_validation.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")

func run() -> void:
	scenario_station_error_names_the_station_and_kind_range()
	equipment_upgrade_charges_and_commissions()
	equipment_upgrade_scales_with_catalogue_price()
	departed_worker_cannot_start_a_development_goal()
	notice_threshold_is_exact_for_every_difficulty()
	renegotiation_cut_and_price_floor()
	work_status_lists_agree()
	saved_status_list_is_shared()
	if failures.is_empty():
		print("PASS: scenario station errors, Mk upgrade charge and commissioning, catalogue-scaled upgrade price, departed development goals, notice thresholds both sides, renegotiation cut and the -15% price floor; WIP and floor-tile status lists agree.")
	quit(1 if not failures.is_empty() else 0)

func scenario_station_error_names_the_station_and_kind_range() -> void:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/fit-check.json"))
	check(not Scenario.parse(JSON.stringify(data)).has("error"),"fit-check parses unchanged")
	data.stations[1].kind=Model.TYPES.size()
	var parsed: Dictionary=Scenario.parse(JSON.stringify(data))
	var expected: String="Check station 2. Use valid kind (0–%d), grid coordinates and rotation (0–3)." % (Model.TYPES.size()-1)
	check(parsed.get("error","")==expected,"invalid second station names station 2 and kinds 0–7: got '%s'" % parsed.get("error",""))
	check(expected.contains("(0–7)"),"kind range is 0–7 for eight stages")
	data.stations[1].kind=1
	data.stations[0].rotation=4
	check(Scenario.parse(JSON.stringify(data)).get("error","").begins_with("Check station 1. Use valid kind (0–7)"),"invalid first station names station 1")

func equipment_upgrade_charges_and_commissions() -> void:
	var model=Model.new()
	model.start_business(1)
	model.tick()
	var index: int=-1
	for i in model.s.stations.size():
		var candidate: Dictionary=model.s.stations[i]
		if model.station_available(candidate) and int(candidate.get("cost",Model.PRICES[int(candidate.kind)]))==Model.PRICES[int(candidate.kind)]:
			index=i
			break
	check(index>=0,"an idle stage-priced machine exists")
	if index<0: return
	var station: Dictionary=model.s.stations[index]
	var job={"id":0,"stage":station.kind,"spec":0}
	var mk1_time: int=model.station_processing_time(station,job)
	check(model.equipment_upgrade_quote(index)=="Upgrade to Mk 2 · $500 · 15m","Mk 2 quote: $500 and 15 minutes")
	var cash: float=model.s.cash
	var start: int=model.s.minute
	check(model.upgrade_equipment(index).contains("Mk 2 commissioning until minute %d" % (start+15)),"Mk 2 commissioning message")
	check(model.s.cash==cash-500,"Mk 2 charges exactly $500 (500 x level 1)")
	check(model.station_level(station)==2 and int(station.fixture_ready)==start+15,"Mk 2 commissions for 10+5 x level = 15 minutes")
	check(model.station_processing_time(station,job)==maxi(1,ceili(mk1_time*0.85)),"Mk 2 is 15% faster")
	check(model.upgrade_equipment(index).begins_with("Wait until the machine is idle"),"no second upgrade while commissioning")
	for step in 15:
		check(not model.station_available(station),"machine offline during commissioning at minute %d" % model.s.minute)
		model.tick()
	check(model.s.minute==start+15,"commissioning window elapsed")
	check(model.station_available(station) or station.busy>=0,"machine returns to service when commissioning ends")
	check(model.validate_state() and Save.check_state(model.s),"upgrade state validates")
	for step in 120:
		if model.station_available(station) or model.shift_ended(): break
		model.tick()
	check(model.equipment_upgrade_quote(index)=="Upgrade to Mk 3 · $1000 · 20m","Mk 3 quote: $1000 and 20 minutes")
	cash=model.s.cash
	var at: int=model.s.minute
	model.upgrade_equipment(index)
	check(model.s.cash==cash-1000 and int(station.fixture_ready)==at+20 and model.station_level(station)==3,"Mk 3 charges 500 x level 2 and commissions for 20 minutes")
	check(model.equipment_upgrade_quote(index)=="Equipment fully upgraded","Mk 3 is the last level")
	var poor=Model.new()
	poor.start_business(1)
	poor.tick()
	poor.s.cash=499.0
	var idle: int=-1
	for i in poor.s.stations.size():
		if poor.station_available(poor.s.stations[i]): idle=i; break
	check(idle>=0 and poor.upgrade_equipment(idle)=="Insufficient cash for this upgrade. Wait for customer payments or choose a cheaper option." and poor.station_level(poor.s.stations[idle])==1 and poor.s.cash==499.0,"an upgrade the business cannot afford changes nothing")

## Decision (build 9): the Mk upgrade price scales with the machine's purchase price. Stage-priced
## machines keep $500/$1,000; a catalogue machine pays the same share of its own price.
func equipment_upgrade_scales_with_catalogue_price() -> void:
	var expected: Dictionary={"Boring mill":[23750,3700,7400],"Bench shear":[250,50,150],"Final audit table":[300,150,250]}
	for name in expected:
		var machine: Dictionary={}
		for row in Catalogue.machines():
			if row.name==name: machine=row
		check(not machine.is_empty() and Catalogue.game_price(machine)==expected[name][0],name+" catalogue price $%d" % expected[name][0])
		if machine.is_empty(): continue
		var model=Model.new()
		model.start_sandbox(0)
		var placed: bool=false
		for y in range(1,model.site_height()-1):
			for x in range(1,model.site_width()-1):
				if not placed and model.place_catalogue_machine(machine,Vector2i(x,y)).begins_with("Layout updated"): placed=true
		check(placed,name+" placed")
		if not placed: continue
		var index: int=model.s.stations.size()-1
		var station: Dictionary=model.s.stations[index]
		check(int(station.cost)==expected[name][0],name+" records its own cost")
		var cash: float=model.s.cash
		check(model.equipment_upgrade_quote(index)=="Upgrade to Mk 2 · $%d · 15m" % expected[name][1],name+" Mk 2 quote $%d: %s" % [expected[name][1],model.equipment_upgrade_quote(index)])
		model.upgrade_equipment(index)
		check(model.s.cash==cash-expected[name][1] and int(station.fixture_ready)==model.s.minute+15,name+" Mk 2 charges $%d and commissions for 15 minutes" % expected[name][1])
		for step in 15:
			check(not model.station_available(station),name+" offline while commissioning")
			model.tick()
		check(int(station.fixture_ready)<=model.s.minute,name+" commissioning ends after 15 minutes")
		check(model.station_available(station) or station.busy>=0,name+" returns to service (idle or working)")
		check(model.equipment_upgrade_quote(index)=="Upgrade to Mk 3 · $%d · 20m" % expected[name][2],name+" Mk 3 quote $%d: %s" % [expected[name][2],model.equipment_upgrade_quote(index)])
		check(model.validate_state(),name+" upgrade state validates")
		# Charge Mk 3 on an idle copy taken at the same moment, before any worker reserves the machine.
		var idle=Model.new()
		idle.start_sandbox(0)
		for y in range(1,idle.site_height()-1):
			for x in range(1,idle.site_width()-1):
				if idle.s.stations.is_empty(): idle.place_catalogue_machine(machine,Vector2i(x,y))
		idle.s.stations[0].equipment_level=2
		cash=idle.s.cash
		idle.upgrade_equipment(0)
		check(idle.s.cash==cash-expected[name][2] and idle.station_level(idle.s.stations[0])==3 and int(idle.s.stations[0].fixture_ready)==idle.s.minute+20,name+" Mk 3 charges $%d and commissions for 20 minutes" % expected[name][2])
	# Share of purchase price is the same as a stage-priced machine of that stage (within $50 rounding).
	var mill: float=3700.0/23750.0
	var stage: float=500.0/Model.PRICES[4]
	check(absf(mill-stage)<50.0/23750.0,"boring mill pays the machining stage's upgrade share")

func departed_worker_cannot_start_a_development_goal() -> void:
	var model=Model.new()
	model.start_business(1)
	model.tick()
	var index: int=-1
	for i in model.s.workers.size():
		if model.s.workers[i].job<0 and model.s.workers[i].training==0 and not model.s.workers[i].skills.is_empty(): index=i; break
	check(index>=0,"an idle qualified worker exists")
	if index<0: return
	var worker: Dictionary=model.s.workers[index]
	var kind: int=int(worker.skills[0])
	var control=model.copy_model()
	check(Crew.start_development_goal(control,index,kind).contains("set a goal"),"a present worker can start a goal")
	Wellbeing.depart(model,index)
	check(worker.has("departed"),"worker departed")
	var events: int=model.s.events.size()
	check(Crew.start_development_goal(model,index,kind)=="%s has left the company." % worker.name,"departed worker is refused with the exact message")
	check(not worker.has("development_goals") or worker.development_goals.is_empty(),"no goal recorded for a departed worker")
	check(model.s.events.size()==events,"no goal event logged")

func notice_threshold_is_exact_for_every_difficulty() -> void:
	for difficulty in Model.DIFFICULTIES.size():
		for offset in [0,1]:
			var model=Model.new()
			model.start_business(1,difficulty)
			model.tick()
			var mara: int=-1
			for i in model.s.workers.size():
				if model.s.workers[i].name=="Mara": mara=i
			# Close review for an idle, rested mentor whose ambition went unsupported on shift 1:
			# -penalty, +1 for finishing rested. offset 0 lands exactly on the threshold, 1 just above.
			var start: int=Wellbeing.NOTICE_MORALE[difficulty]+Wellbeing.UNSUPPORTED_PENALTY[difficulty]-1+offset
			model.s.workers[mara].wellbeing.morale=start
			for step in Model.SHIFT_LENGTH+5:
				if model.shift_ended(): break
				model.tick()
			model.s.workers[mara].wellbeing.fatigue=0
			model.s.crew_rapport={}
			model.s.workers[mara].wellbeing.served=false
			model.next_business_shift()
			var record: Dictionary=model.s.workers[mara].wellbeing
			var label: String="%s morale %d after review" % [Model.DIFFICULTIES[difficulty],int(record.morale)]
			check(int(record.morale)==Wellbeing.NOTICE_MORALE[difficulty]+offset,label+": review applied -penalty +1 (%s)" % str(record.get("last_review",{})))
			if offset==0: check(record.has("notice"),label+": notice at the threshold")
			else: check(not record.has("notice"),label+": notice withheld one point above the threshold")

func renegotiation_cut_and_price_floor() -> void:
	var model=Model.new()
	model.start_business(1)
	var base: Dictionary=model.quoted_bid(0,false)
	var customer: String=base.name
	var cases: Array=[
		[{"revised":1},-2,"one renegotiation cuts 2%"],
		[{"revised":2},-4,"two renegotiations cut 4%"],
		[{"revised":5},-4,"renegotiation cut stops at two"],
		[{"delivered":3,"on_time":0},-15,"three late deliveries cut 15%"],
		[{"delivered":6,"on_time":0},-15,"late cut stops at 15%"],
		[{"delivered":6,"on_time":0,"revised":2},-15,"late and renegotiated together never cut below 15%"],
		[{"delivered":4,"on_time":1,"revised":2},-15,"mixed history floors at -15%"],
		[{"delivered":3,"on_time":2,"revised":1},-3,"two on time, one late, one renegotiation: +4 -5 -2"],
		[{"delivered":2,"on_time":2},4,"kept promises earn +4%"],
	]
	for case in cases:
		var record: Dictionary=case[0].duplicate()
		if not record.has("delivered"): record.delivered=0
		if not record.has("on_time"): record.on_time=0
		model.s.business.customer_delivery={customer:record}
		var standing: Dictionary=Wellbeing.customer_standing(model,customer)
		var quote: Dictionary=model.quoted_bid(0,false)
		check(int(standing.price_percent)==int(case[1]),"%s: %d%% (got %d%%)" % [case[2],case[1],standing.price_percent])
		check(quote.price==roundi(base.price*(100+int(case[1]))/100.0),"%s: quote $%d" % [case[2],quote.price])
		check(Save.check_state(model.s),"%s: history validates" % case[2])
	check(Wellbeing.PRICE_FLOOR_PERCENT==-15,"the documented floor is -15%")

## #82: the save check reads the shared status list. Saved strings stay unchanged, open work cannot sit past its
## last stage, unknown strings are refused, and every status survives a save/reload through the migrate path.
func saved_status_list_is_shared() -> void:
	var saved:=["Backlog","Scheduled","Waiting","Assigned","Automated transfer","Blocked output","Ready to dispatch","Component ready","Delivered","Consumed","In transit"]
	check(OrderStatus.ALL.size()==saved.size() and saved.all(func(status): return status in OrderStatus.ALL),"the shared list holds exactly the saved strings")
	check(OrderStatus.OPEN==OrderStatus.UNRELEASED+OrderStatus.WIP,"open work is unreleased plus WIP")
	for status in saved:
		var model=Model.new()
		model.s.jobs[0].status=status
		var state: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
		check(state.jobs[0].status==status,"%s: save/reload keeps the string" % status)
		var rule_only: Dictionary={"jobs":[{"status":status,"stage":Model.TYPES.size(),"transfer_link":0,"transfer_remaining":1,"delivery_due":1}],"links":[{}]}
		if status in OrderStatus.OPEN: check(not Save.valid_jobs(rule_only),"%s: open work cannot sit past its last stage" % status)
	var model=Model.new()
	model.s.jobs[0].status="Shipped"
	check(not Save.check_state(model.s),"an unknown status is refused")
	model.s.jobs[0].status="Backlog"
	check(Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))),"a backlog order validates after save/reload")

## E2: one WIP list and one floor-tile list. Placement on any order sitting on the floor gives the work-in-progress
## reason (before, "Automated transfer" and "Blocked output" fell through to an access message).
func work_status_lists_agree() -> void:
	check(OrderStatus.WIP.all(func(status): return status in OrderStatus.ON_FLOOR),"every WIP status is on the floor")
	for status in OrderStatus.ON_FLOOR:
		var model=Model.new()
		var tile:=Vector2i(4,3)
		check(model.place(1,tile,-1,0,true).is_empty(),"%s: free tile accepts a preview" % status)
		model.s.jobs[0].status=status
		model.s.jobs[0].cell=[tile.x,tile.y]
		check(model.place(1,tile,-1,0,true)=="Work in progress occupies that tile. Run the shift until it moves on, or choose another tile.","%s: placement names the work in progress" % status)
	var counted=Model.new()
	var before: int=counted.active_count()
	counted.s.jobs[0].status="Automated transfer"
	check(counted.active_count()==before+1,"automated transfer counts as WIP")
