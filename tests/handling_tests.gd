extends SceneTree
## Build 16A: ACC-256 (HF-13) manual handling against a site profile; ACC-257 (HF-15, HF-16)
## equipment capability checks and journeys; ACC-258 (HF-17) equipment costs, options and retained
## condition across shifts.

const Model=preload("res://game/sim/simulation.gd")
const Handling=preload("res://game/sim/handling.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Save=preload("res://game/sim/save_validation.gd")
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func near(a: float, b: float, tolerance: float=0.05) -> bool:
	return absf(a-b)<=tolerance

func _initialize() -> void:
	manual_handling()
	equipment_capability()
	journeys()
	costs_and_condition()
	print("Handling build 16A: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty():
		print("PASS: handling %d checks: ACC-256 manual handling by site profile; ACC-257 equipment profiles and journeys; ACC-258 equipment costs and retained condition." % checks)
	quit(0 if failures.is_empty() else 1)

## HF-13: load, height, reach, grip, asymmetry, frequency, distance and conditions against a site
## profile; unsupported tasks need a reviewed method; pushing is assessed separately.
func manual_handling() -> void:
	var awkward: Dictionary={"mass_kg":5,"size_cm":[120,40,10],"reach_cm":30,"height_cm":75,"per_minute":0.2,"grip":"fair"}
	var light: Dictionary=Handling.assess_lift(awkward)
	check(light.method=="cart" and light.dominant=="horizontal","a light awkward 5 kg load needs a cart: "+str(light))
	var carted: Dictionary=Handling.plan(awkward,"standard","cart")
	check(carted.ok and carted.lift.method=="manual" and carted.push.ok,"with a cart the plan works: "+str(carted))
	var compact: Dictionary={"mass_kg":8,"size_cm":[30,30,20],"reach_cm":25,"height_cm":75,"per_minute":0.2,"grip":"fair"}
	var easy: Dictionary=Handling.assess_lift(compact)
	check(easy.method=="manual" and near(easy.limit_kg,13.7,0.1),"an 8 kg compact box is a hand lift at this site: "+str(easy))
	var repeated: Dictionary=compact.duplicate()
	repeated.per_minute=10
	repeated.long_duration=true
	var fast: Dictionary=Handling.assess_lift(repeated)
	check(fast.method=="rotate" and fast.dominant=="frequency" and fast.index>1.0,"the same box at 10 lifts a minute all shift changes the plan: "+str(fast))
	var poor: Dictionary=compact.duplicate()
	poor.reach_cm=45
	poor.asymmetry_deg=60
	var approach: Dictionary=Handling.assess_lift(poor)
	check(approach.method!="manual" and approach.index>1.0,"a poor approach changes the plan for the same mass: "+str(approach))
	check(not near(easy.limit_kg,fast.limit_kg,1.0) and not near(easy.limit_kg,approach.limit_kg,1.0),"the limit depends on the task, not a universal kilogram figure")
	var heavier: Dictionary=compact.duplicate()
	heavier.mass_kg=12
	check(Handling.assess_lift(heavier,"standard").method=="manual" and Handling.assess_lift(heavier,"cautious").method!="manual","the selected site profile changes the outcome")
	var carry: Dictionary=compact.duplicate()
	carry.carry_m=25
	var long_carry: Dictionary=Handling.assess_lift(carry)
	check(long_carry.method=="cart" and str(long_carry.reasons).contains("carry"),"a long carry needs a cart: "+str(long_carry.reasons))
	for flag in ["team","one_handed","unstable"]:
		var task: Dictionary=compact.duplicate()
		task[flag]=true
		check(Handling.assess_lift(task).method=="reviewed_method","a %s lift needs a reviewed method" % flag)
	check(Handling.assess_lift({"size_cm":[30,30,30]}).method=="reviewed_method","an unknown mass needs a reviewed method")
	var slope: Dictionary=compact.duplicate()
	slope.conditions="slope"
	check(Handling.assess_lift(slope).method=="reviewed_method","a sloping workplace needs a reviewed method")
	# Pushing and pulling are assessed separately from lifting.
	var rough: Dictionary=Handling.assess_push({"mass_kg":300,"aid":"cart","floor":"rough"})
	var smooth: Dictionary=Handling.assess_push({"mass_kg":300,"aid":"cart","floor":"smooth"})
	check(not rough.ok and rough.reasons.size()==2 and smooth.ok,"the same cart load fails on a rough floor and passes on a smooth one: %s / %s" % [rough,smooth])
	var uphill: Dictionary=Handling.assess_push({"mass_kg":300,"aid":"cart","floor":"smooth","slope_percent":4})
	check(not uphill.ok and uphill.sustained_n>smooth.sustained_n,"a slope raises the push force")

## HF-15: same mass, different handling options; within rated capacity but unable to turn; a
## crane cannot reach a bay outside its runway.
func equipment_capability() -> void:
	for id in Equipment.PROFILES:
		check(str(Equipment.PROFILES[id].get("source","")).length()>20,"%s names its source" % id)
	var pallet: Dictionary={"kg":1000,"length_mm":1200,"width_mm":1000,"entry":"ends"}
	var bundle: Dictionary={"kg":1000,"length_mm":2800,"width_mm":600,"entry":"all"}
	var bay: Dictionary={"lift_m":3.0,"aisle_mm":4200,"approach":"end"}
	var for_pallet: Array=Equipment.handling_options(pallet,bay)
	var for_bundle: Array=Equipment.handling_options(bundle,bay)
	check(for_pallet==["counterbalance_2t5","reach_1t6"] and for_bundle.is_empty(),"two 1,000 kg loads have different options: %s / %s" % [for_pallet,for_bundle])
	var bundle_check: Dictionary=Equipment.check_lift_truck("counterbalance_2t5",bundle,bay)
	check("load_centre" in bundle_check.failed and "capacity" not in bundle_check.failed,"the long load is within rated capacity but not at its load centre: "+str(bundle_check.failed))
	check(near(Equipment.capacity_at("counterbalance_2t5",600,3.0),2083.3,0.5) and near(Equipment.capacity_at("counterbalance_2t5",500,4.5),2000.0,0.5),"capacity derates by load centre and above the full-capacity height")
	var narrow: Dictionary=Equipment.check_lift_truck("counterbalance_2t5",pallet,{"lift_m":3.0,"aisle_mm":3500,"approach":"end"})
	check(narrow.failed==["turn"],"within rated capacity, the truck cannot turn into a 3,500 mm aisle: "+str(narrow.checks))
	check(Equipment.check_lift_truck("reach_1t6",pallet,{"lift_m":3.0,"aisle_mm":3500,"approach":"end"}).ok,"a reach truck turns in the same aisle")
	check("fork_entry" in Equipment.check_lift_truck("counterbalance_2t5",pallet,{"lift_m":3.0,"aisle_mm":4200,"approach":"side"}).failed,"a two-way pallet cannot be entered from the side")
	check("lift_height" in Equipment.check_lift_truck("pallet_truck_2t",pallet,bay).failed,"a pallet truck cannot reach a 3 m bay")
	var model=Model.new()
	var zone: Dictionary={"name":"Bay crane","bounds":[0,0,6,10],"capacity_kg":5000,"hook_cm":600}
	var lift: Dictionary={"kg":2000,"lift_cm":300}
	var outside: Dictionary=Equipment.check_crane(model,zone,Vector2i(8,2),lift,"single_hook",0)
	check("runway" in outside.failed,"the crane cannot reach a bay outside its runway: "+str(outside.failed))
	check(Equipment.check_crane(model,zone,Vector2i(2,2),lift,"single_hook",0).failed==["operator"],"inside the runway the lift still needs an authorised operator")
	Vehicles.grant_licence(model,0,"crane")
	check(Equipment.check_crane(model,zone,Vector2i(2,2),lift,"single_hook",0).ok,"a licensed operator with an approved configuration may lift")
	check("configuration" in Equipment.check_crane(model,zone,Vector2i(2,2),lift,"tandem",0).failed,"an unapproved lift configuration is refused")
	check("hook_reach" in Equipment.check_crane(model,zone,Vector2i(2,2),{"kg":2000,"lift_cm":700},"single_hook",0).failed,"hook reach is checked")

## HF-16: speed, acceleration, braking, turns, grades and crossings set journey time; moving a rack
## changes travel; occupied segments mean waiting, never driving through.
func journeys() -> void:
	var row: Dictionary=Equipment.profile("counterbalance_2t5")
	check(near(Equipment.segment_seconds(row,{"length_m":20},true),8.67),"a 20 m loaded run: accelerate, cruise, brake")
	check(near(Equipment.segment_seconds(row,{"length_m":5},true),4.22),"a 5 m run never reaches speed")
	check(Equipment.segment_seconds(row,{"length_m":20},false)<Equipment.segment_seconds(row,{"length_m":20},true),"unloaded travel is faster")
	check(near(Equipment.segment_seconds(row,{"length_m":20,"turns":1,"crossing":true},true)-Equipment.segment_seconds(row,{"length_m":20},true),2.47+4.0),"a turn and a crossing stop add time")
	check(Equipment.segment_seconds(row,{"length_m":20,"grade_percent":10},true)>Equipment.segment_seconds(row,{"length_m":20},true),"a grade slows the truck")
	var unit_load: Dictionary={"name":"Pallet 7","kg":800,"width_mm":1000}
	var direct: Array=[{"id":"A1","length_m":20,"clear_mm":2500},{"id":"A2","length_m":12,"clear_mm":2500,"turns":1,"crossing":true,"object":"Rack R2"}]
	var moved: Array=direct.duplicate(true)
	moved[1].clear_mm=1300
	var around: Array=[{"id":"B1","length_m":30,"clear_mm":3000,"turns":1},{"id":"B2","length_m":15,"clear_mm":3000,"turns":1}]
	var before: Dictionary=Equipment.journey("counterbalance_2t5",unit_load,direct)
	check(before.feasible and before.action=="proceed" and before.minutes==1,"the direct route is clear: "+str(before))
	var blocked: Dictionary=Equipment.journey("counterbalance_2t5",unit_load,moved)
	check(not blocked.feasible and blocked.action=="pause" and blocked.conflicts[0].object=="Rack R2" and blocked.conflicts[0].segment=="A2" and blocked.conflicts[0].load=="Pallet 7","the moved rack is a clearance conflict naming the object, segment and load: "+str(blocked.conflicts))
	var replanned: Dictionary=Equipment.plan_route("counterbalance_2t5",unit_load,[moved,around])
	check(replanned.feasible and replanned.route==1 and replanned.action=="reroute" and replanned.seconds>before.seconds,"the plan re-routes and travel lengthens: %.1f s against %.1f s" % [replanned.get("seconds",0.0),before.seconds])
	check(not Equipment.plan_route("counterbalance_2t5",unit_load,[moved]).feasible,"with no clear route the move pauses")
	var entry: float=float(before.claims[1].from)
	var holds: Array=[{"segment":"A2","from":entry-1.0,"to":entry+30.0,"by":"Reach truck"}]
	var waiting: Dictionary=Equipment.journey("counterbalance_2t5",unit_load,direct,holds,0.0,"Truck 1")
	check(waiting.action=="wait" and near(waiting.wait_seconds,30.0,0.01) and float(waiting.claims[1].from)>=entry+30.0,"an occupied crossing means waiting at its entry: "+str(waiting.claims))
	check(near(waiting.seconds-before.seconds,30.0,0.01),"waiting adds to the journey")
	check(Equipment.journey("counterbalance_2t5",unit_load,direct,[{"segment":"A2","from":0.0,"to":999.0,"by":"Truck 1"}],0.0,"Truck 1").action=="proceed","a vehicle's own claim does not block it")
	var steep: Dictionary=Equipment.journey("reach_1t6",unit_load,[{"id":"R1","length_m":10,"clear_mm":3000,"grade_percent":8}])
	check(not steep.feasible and steep.conflicts[0].object=="grade","a grade beyond the truck's limit is refused")

## HF-17: another truck, a dock slot change, a route improvement or a seasonal lease, each showing
## capacity, labour and cash; condition, hours and maintenance retained across shifts.
func costs_and_condition() -> void:
	var base: Dictionary={"profile":"counterbalance_2t5","units":1,"licensed_drivers":1,"cycle_seconds":240,"waiting_minutes":30,"demand_moves":70,"shift_minutes":220,"horizon":4}
	var rows: Array=Equipment.compare_options(base,[{"kind":"buy"},{"kind":"lease","shifts":4},{"kind":"dock_slot","saves_minutes":30},{"kind":"route","cycle_seconds":180,"cost":2500}])
	var by: Dictionary={}
	for row in rows: by[row.option]=row
	check(by.current.capacity==36 and by.buy.capacity==72 and by.lease.capacity==72,"another truck doubles capacity: "+str(by.buy))
	check(by.buy.drivers_needed==2 and by.buy.operator_minutes==440 and by.dock_slot.drivers_needed==1 and by.route.operator_minutes==220,"a second truck adds a driver; a dock slot or route change does not")
	check(by.buy.cash_now==32000+1200+450 and by.lease.cash_now==1200+450,"buying needs the price, commissioning and a qualification; leasing does not need the price")
	check(by.lease.per_shift>by.buy.per_shift and by.lease.horizon_cash<by.buy.horizon_cash,"for a four-shift peak the lease is cheaper over the horizon")
	var long_rows: Array=Equipment.compare_options(base,[{"kind":"buy","shifts":400},{"kind":"lease","shifts":400}])
	check(long_rows[2].horizon_cash>long_rows[1].horizon_cash,"over 400 shifts buying is cheaper")
	check(by.dock_slot.capacity_change==6 and by.dock_slot.cash_now==0 and by.route.capacity_change==12 and by.route.cash_now==2500,"a dock slot and a route improvement add capacity for less cash: %s / %s" % [by.dock_slot,by.route])
	check(by.buy.meets_demand and not by.dock_slot.meets_demand and not by.current.meets_demand,"only the extra truck meets a 70-move peak")
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	var cash: float=float(model.s.cash)
	check(Equipment.add_unit(model,"pallet_truck_2t",true).contains("leased"),"a leased pallet truck is added")
	check(near(float(model.s.cash),cash-200.0,0.01),"leasing pays the commissioning cost only")
	var unit: Dictionary=model.s.equipment.units[0]
	unit.assigned=true
	for minute in range(60): model.tick()
	check(unit.minutes==60 and unit.condition==99 and unit.charge==420,"an hour of work adds hours, wear and drains charge: "+str(unit))
	model.s.minute=model.shift_limit()
	check(model.next_business_shift().begins_with("New shift"),"the shift advances")
	var kept: Dictionary=model.s.equipment.units[0]
	check(kept.minutes==60 and kept.condition==99 and kept.charge==420,"hours, condition and charge carry into the next shift")
	kept.charge=49
	model.tick()
	check(int(kept.charging_until)==int(model.s.minute)+240 and kept.charges==1 and kept.charge==480,"at the reserve the unit goes on charge: "+str(kept))
	var hours: int=int(kept.minutes)
	for minute in range(10): model.tick()
	check(int(kept.minutes)==hours,"a charging unit does no work")
	kept.charging_until=0
	kept.since_service=500*60-1
	var unserviced=model.copy_model()
	unserviced.s.equipment.units[0].since_service=0
	model.tick()
	unserviced.tick()
	check(kept.services==1 and int(kept.service_until)>int(model.s.minute) and kept.condition==100 and near(float(unserviced.s.cash)-float(model.s.cash),160.0,0.01),"planned service takes the unit out, restores condition and costs $160")
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and model.validate_state(),"equipment state survives save and reload")
	for crafted in [["condition",101],["profile","hovercraft"],["charge",9999],["leased","yes"]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		bad.equipment.units[0][crafted[0]]=crafted[1]
		check(not Save.check_state(Save.normalize(bad)),"a crafted equipment %s is rejected" % crafted[0])
