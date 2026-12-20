extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")
const CASES=["cart-transfer","forklift-transfer","mixed-fleet","staffed-fleet","staffed-loading","staffed-receiving","yard-approach"]
## ACC-044: proof records go to the isolated user profile, never into the source tree.
const RESULTS_DIR="user://freight-acceptance"
var records: Array=[]

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	var legacy: String="res://harness/evidence/freight-acceptance/model-results.json"
	var legacy_stamp: int=FileAccess.get_modified_time(legacy) if FileAccess.file_exists(legacy) else -1
	for suffix in CASES:
		verify_case("two-loads-"+suffix)
	var target: String=ProjectSettings.globalize_path(RESULTS_DIR)
	var project: String=ProjectSettings.globalize_path("res://")
	# The harness may place the isolated profile under harness/runtime/ (ignored, outside the source
	# manifest); anywhere else inside the project would change the source tree.
	var runtime: String=ProjectSettings.globalize_path("res://harness/runtime/")
	assert(RESULTS_DIR.begins_with("user://") and (not target.begins_with(project) or target.begins_with(runtime)),"freight proofs must stay outside the source tree: "+target)
	DirAccess.make_dir_recursive_absolute(target)
	var output=FileAccess.open(RESULTS_DIR+"/model-results.json",FileAccess.WRITE)
	assert(output!=null)
	output.store_string(JSON.stringify(records,"\t"))
	output.close()
	assert(FileAccess.file_exists(RESULTS_DIR+"/model-results.json"),"proof records written to the user profile")
	var legacy_after: int=FileAccess.get_modified_time(legacy) if FileAccess.file_exists(legacy) else -1
	assert(legacy_after==legacy_stamp,"the source-tree evidence path is never created or rewritten")
	print("Freight proof records: ",target.path_join("model-results.json"))
	print("PASS: seven freight variants preserve custody and deterministic save/restore, deliver all orders and reject invalid package mass.")
	quit()

func restore(model):
	var pair=Variants.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(pair.has("plan"),str(pair.get("error","")))
	assert(pair.plan.s==pair.baseline.s)
	return pair.plan

func verify_case(slug: String) -> void:
	var source=FileAccess.get_file_as_string("res://Training/%s.json" % slug)
	var parsed=Scenario.parse(source)
	assert(parsed.has("model"),str(parsed.get("error","")))
	var model=parsed.model
	var untouched=model.copy_model()
	var negative: Dictionary=JSON.parse_string(source)
	negative.orders[2].package.kg=999999
	assert(Scenario.parse(JSON.stringify(negative)).has("error"),"Over-capacity package must be rejected")
	while model.s.minute<14: model.tick()
	var staffed: bool=model.s.supply.receiving.has("dock_skill")
	if staffed:
		assert(model.check_in_delivery(5,0).contains("finish unloading"))
		assert(model.s.supply.stock[1]==0,"Unloading cannot create usable inventory early")
		while not model.Receiving.ready(model.s.supply.receiving.dock,model.s.minute):
			assert(model.s.minute<30 and model.validate_state())
			model.tick()
	assert(model.check_in_delivery(5,0).begins_with("Checked in"))
	var held: int=model.s.supply.receiving.receipts[0].held_lot
	assert(model.move_stock_lot(held,1).begins_with("Moving"))
	var mid_putaway=restore(model)
	while not model.s.supply.warehouse.move.is_empty():
		model.tick()
		mid_putaway.tick()
	assert(JSON.parse_string(JSON.stringify(mid_putaway.s))==JSON.parse_string(JSON.stringify(model.s)),"Putaway restore must preserve the entire serialized state")
	assert(model.record_lot_sample(held,1,0,"Connector checked").contains("0 of 1 failed"))
	assert(model.set_material_lot_hold(held,false).contains("released"))
	if staffed:
		while not model.Receiving.ready(model.s.supply.receiving.dock,model.s.minute):
			assert(model.s.minute<42 and model.validate_state())
			model.tick()
	assert(model.check_in_delivery(0,0).contains("awaiting putaway"))
	var sheet: int=model.s.supply.receiving.receipts[1].available_lot
	assert(model.move_stock_lot(sheet,0).begins_with("Moving"))
	while model.s.minute<46: model.tick()
	assert(model.close_safety_incident(0,"Access route checked.").contains("verified controls"))
	var replay=null
	var movement_minute=-1
	while not model.shift_ended():
		model.tick()
		assert(model.validate_state())
		if replay==null and model.s.jobs.any(func(job): return job.has("carrier_loading") or job.has("outbound_cart_progress")):
			replay=restore(model)
			movement_minute=model.s.minute
	assert(replay!=null,"Each freight fixture must exercise a mid-movement save")
	while not replay.shift_ended():
		replay.tick()
		assert(replay.validate_state())
	assert(JSON.parse_string(JSON.stringify(replay.s))==JSON.parse_string(JSON.stringify(model.s)),"Freight save/reload must preserve complete serialized final state")
	var gross=0
	var jobs: Array=[]
	for job in model.s.jobs:
		assert(job.status=="Delivered",str(job.trace))
		assert(job.finished>=job.dispatched_at and job.dispatched_at>=job.packed_at)
		gross+=int(job.price)
		jobs.append({"id":job.id,"price":job.price,"status":job.status,"packed_at":job.packed_at,"dispatched_at":job.dispatched_at,"finished":job.finished,"payment_due":job.payment_due,"paid_at":job.get("paid_at",-1),"trace":job.trace})
	assert(model.s.finance.collected+model.s.finance.receivables==gross)
	assert(model.s.finance.collected==gross and model.s.finance.receivables==0,"Authored horizon must include final invoice collection")
	assert(is_equal_approx(model.s.cash,model.s.finance.opening_cash+model.s.finance.collected-model.s.finance.expenses))
	var corrupted=model.copy_model()
	corrupted.s.supply.stock[0]=-1
	assert(not corrupted.validate_state(),"Negative stock must fail state validation")
	while not untouched.shift_ended():
		untouched.tick()
		assert(untouched.validate_state())
	assert(untouched.s.completed<model.s.completed,"Leaving inbound tasks undone must have a consequential outcome")
	records.append({"fixture":slug,"minute":model.s.minute,"completed":model.s.completed,"untouched_completed":untouched.s.completed,"cash":model.s.cash,"collected":model.s.finance.collected,"receivables":model.s.finance.receivables,"gross":gross,"stock":model.s.supply.stock,"putaway_restore_equal":true,"movement_restore_equal":true,"movement_save_minute":movement_minute,"invalid_package_rejected":true,"negative_stock_rejected":true,"jobs":jobs})
	print("PASS: ",slug," delivered=",model.s.completed," collected=",model.s.finance.collected," receivables=",model.s.finance.receivables," movement_save=",movement_minute," untouched_delivered=",untouched.s.completed)
