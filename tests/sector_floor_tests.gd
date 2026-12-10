extends "res://tests/test_case.gd"
## ACC-1360..1365 (#155-#160): six sector floors. Each loads from its shipped scenario, and the same
## floor run with and without its controls shows a different quality, safety or pick-rate outcome.

const Scenario=preload("res://game/sim/scenario_io.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const SectorFloor=preload("res://game/sim/environment_pack.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Save=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func floor_model(name: String):
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/sector-%s.json" % name))
	check(not parsed.has("error"),name+" loads: "+str(parsed.get("error","")))
	return parsed.get("model")

func tester(model) -> int:
	for index in model.s.workers.size():
		if Gates.can_test(model,index): return index
	return -1

## Run the shift, completing records and checks as orders arrive and reworking failures.
func play(model, minutes: int=300) -> Dictionary:
	var result: Dictionary={"passed":0,"failed":0}
	for minute in minutes:
		if model.shift_ended(): break
		model.tick()
		for job in model.s.jobs:
			if not job.has("gate_due") or job.has("ncr"): continue
			var by: int=tester(model)
			if by<0: continue
			if SectorFloor.book(model).batch_record and not SectorFloor.signed(model,int(job.id)):
				check(Gates.record_test(model,int(job.id),by,true,"Measured.").begins_with("Complete the batch record"),"no check without its batch record")
				SectorFloor.sign_record(model,int(job.id),by)
			Gates.record_test(model,int(job.id),by,true,"Measured at the gate.")
			if model.s.quality_gates.tests.is_empty(): continue
			var last: Dictionary=model.s.quality_gates.tests.back()
			if int(last.order)!=int(job.id): continue
			result["passed" if last.passed else "failed"]+=1
	return result

func round_trip(model, name: String) -> void:
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and Gates.valid_state(restored) and model.validate_state(),name+" saves and loads")

func compare_controls(name: String) -> Array:
	var skipped=floor_model(name)
	var controlled=floor_model(name)
	if skipped==null or controlled==null: return []
	for entry in SectorFloor.book(controlled).controls: SectorFloor.put_in_place(controlled,entry.id)
	var bad: Dictionary=play(skipped)
	var good: Dictionary=play(controlled)
	print(name,": skipped ",bad," controlled ",good)
	check(bad.failed>0,name+": skipping the controls fails batches")
	check(good.failed==0 and good.passed>0,name+": with the controls every checked batch passes")
	round_trip(skipped,name+" skipped")
	round_trip(controlled,name+" controlled")
	return [skipped,controlled]

func traced(model, name: String) -> void:
	var ncrs: Array=model.s.quality_gates.ncrs
	check(not ncrs.is_empty() and not ncrs[0].lots.is_empty() and ncrs[0].orders.has(ncrs[0].order),name+": the failure traces to its material lots and orders")
	check(model.s.quality_gates.tests.any(func(test): return not test.passed and test.evidence.contains("Made without")),name+": the failed test names the missed control")

func run() -> void:
	await desk()
	compare_controls("electronics")
	var food: Array=compare_controls("food")
	if not food.is_empty():
		traced(food[0],"food")
		var missed: Dictionary=food[0].s.quality_gates.environment.missed
		check(missed.keys().size()==1 and food[0].s.jobs[int(missed.keys()[0])].name.begins_with("Plain"),"food: only the plain batch after milk is affected")
	compare_controls("moulding")
	var clean: Array=compare_controls("cleanroom")
	if not clean.is_empty(): traced(clean[0],"cleanroom")
	hazards()
	warehouse()
	for name in ["electronics","moulding","food","cleanroom"]: recovery(name)
	if failures.is_empty():
		print("PASS: sector floors %d checks: ACC-1360 electronics controls, ACC-1361 fabrication near misses, ACC-1362 allergen changeover traced, ACC-1363 moulding material controls, ACC-1364 cleanroom clearance and batch records, ACC-1365 warehouse pick rate under traffic." % checks)
	quit(1 if not failures.is_empty() else 0)

func hazards() -> void:
	var ignored=floor_model("fabrication")
	var controlled=floor_model("fabrication")
	if ignored==null or controlled==null: return
	for area in controlled.s.hazards.areas:
		Hazards.apply_control(controlled,int(area.id),Hazards.KINDS[area.kind].controls.keys()[1])
	play(ignored)
	play(controlled)
	var count=func(model): return Safety.reports(model.s).filter(func(record): return record.kind=="near_miss").size()
	print("fabrication near misses: ignored ",count.call(ignored)," controlled ",count.call(controlled))
	check(count.call(ignored)>0 and count.call(controlled)==0,"ignored hazards cause near misses; controlled ones do not")
	check(ignored.s.stations.any(func(station): return station.get("holds",{}).has("report")),"a near miss stops its machine until the report is closed")
	round_trip(ignored,"fabrication")

func warehouse() -> void:
	var shared=floor_model("warehouse")
	var separate=floor_model("warehouse")
	if shared==null or separate==null: return
	SectorFloor.put_in_place(separate,"segregate")
	for model in [shared,separate]:
		check(SectorFloor.release_picks(model).begins_with("Pick wave released"),"a pick wave queues")
		for minute in 60: model.tick()
	var slow: Dictionary=SectorFloor.pick_rate(shared)
	var fast: Dictionary=SectorFloor.pick_rate(separate)
	print("warehouse pick rate: shared crossing ",slow," separate route ",fast)
	check(slow.done<fast.done and slow.waits>fast.waits,"traffic at the shared crossing lowers the pick rate")
	round_trip(shared,"warehouse")

## A player who skipped the controls can still contain, rework and ship.
func recovery(name: String) -> void:
	var model=floor_model(name)
	if model==null: return
	for minute in 330:
		if model.shift_ended(): break
		model.tick()
		var by: int=tester(model)
		var lead: int=range(model.s.workers.size()).filter(func(w): return Gates.has_authority(model,w)).reduce(func(a,b): return b if a<0 else a,-1)
		if by<0: continue
		for job in model.s.jobs:
			if not job.has("gate_due") or job.has("ncr"): continue
			if SectorFloor.book(model).batch_record: SectorFloor.sign_record(model,int(job.id),by)
			Gates.record_test(model,int(job.id),by,true,"Measured at the gate.")
		for ncr in model.s.quality_gates.ncrs:
			var order: int=int(ncr.order)
			if ncr.dispositions.any(func(entry): return int(entry.order)==order): continue
			for entry in SectorFloor.book(model).controls: SectorFloor.put_in_place(model,entry.id)
			if not ncr.has("containment"): Gates.contain(model,int(ncr.id),"order",lead)
			Gates.dispose(model,int(ncr.id),order,"rework",lead,"Reworked after the failed test.")
		check(model.validate_state(),name+": state stays valid through rework")
		if not model.validate_state(): return
	var open: Array=model.s.jobs.filter(func(job): return job.status!="Delivered").map(func(job): return "%s (%s)" % [job.name,job.status])
	check(open.is_empty(),name+": reworked orders still ship, left "+str(open))

func press(game, prefix: String) -> void:
	for button in game.report_links.get_children():
		if button is Button and not button.is_queued_for_deletion() and button.text.begins_with(prefix):
			button.pressed.emit()
			return
	check(false,"the desk offers '%s'" % prefix)

## The way in: every floor is in the workshop library, and the desk shows and works its controls.
func desk() -> void:
	var library: String=FileAccess.get_file_as_string("res://game/ui/casual_mode.gd")
	for name in ["electronics","fabrication","food","moulding","cleanroom","warehouse"]:
		check(library.contains('"sector-%s"' % name),name+" is in the workshop library")
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=floor_model("warehouse")
	game.ghost=game.model.copy_model()
	game.refresh()
	game.operations_desk.show_quality()
	check(game.report_text.text.contains("NOT in place"),"the desk lists the missing control")
	press(game,"Release a pick wave")
	press(game,"Put in place")
	check(game.report_text.text.contains("In place:") and game.report_text.text.contains("Pick rate:"),"the desk shows the control in place and the pick rate")
	check(SectorFloor.crossing_wait(game.model)==0,"the desk link removes the crossing wait")
	game.queue_free()
	await process_frame
