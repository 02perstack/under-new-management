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
	# The cleanroom has one scripted bad piece in its rev 2 batch whatever the controls (ACC-1401).
	var scripted: int=1 if name=="cleanroom" else 0
	# Skipped, the cleanroom's one failure is the same batch, now also made without its clearance.
	check(bad.failed>0,name+": skipping the controls fails batches")
	check(good.failed==scripted and good.passed>0,name+": with the controls only a scripted bad piece fails a batch")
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
		var missed: Dictionary={}
		for order in food[0].s.quality_gates.environment.missed: missed[food[0].s.jobs[int(order)].name]=food[0].s.quality_gates.environment.missed[order]
		check(missed.get("Plain pouches N1",[])==["clean","label"] and missed.get("Milk pouches A2",[])==["label"] and missed.size()==2,
			"ACC-1402: the plain batch after milk misses clean and label, the milk batch after plain only the label: "+str(missed))
	compare_controls("moulding")
	var clean: Array=compare_controls("cleanroom")
	if not clean.is_empty(): traced(clean[0],"cleanroom")
	excursion()
	sort_release()
	label_record()
	resin()
	lifts()
	pick_face()
	hazards()
	warehouse()
	for name in ["electronics","moulding","food","cleanroom"]: recovery(name)
	if failures.is_empty():
		print("PASS: sector floors %d checks: ACC-1360 electronics controls, ACC-1361 fabrication near misses, ACC-1362 allergen changeover traced, ACC-1363 moulding material controls, ACC-1364 cleanroom clearance and batch records, ACC-1365 warehouse pick rate under traffic, ACC-1400 excursion lot split, ACC-1401 sorted release, ACC-1402 label check and batch record, ACC-1403 resin balance, ACC-1404 crane queue, ACC-1405 pick face." % checks)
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
	for name in ["electronics","esd-excursion","fabrication","food","moulding","cleanroom","warehouse"]:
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
	press(game,"Replenish the pick face")
	press(game,"Pick order 01")
	check(game.report_text.text.contains("Pick face 6 of 12") or game.report_text.text.contains("Pick face 2 of 12"),"the desk picks and replenishes")
	game.model=floor_model("fabrication")
	game.refresh()
	game.operations_desk.show_quality()
	press(game,"Book the crane for Skid frame")
	check(game.report_text.text.contains("Lift booked from 08:00 to 08:12"),"the desk books the crane")
	game.model=floor_model("moulding")
	SectorFloor.put_in_place(game.model,"dry")
	SectorFloor.blend(game.model,game.model.s.jobs[0])
	game.refresh()
	game.operations_desk.show_quality()
	press(game,"Inspect and release")
	game.queue_free()
	await process_frame

func order_named(model, title: String) -> int:
	for job in model.s.jobs:
		if job.name==title: return int(job.id)
	return -1

func controlled_floor(name: String):
	var model=floor_model(name)
	if model!=null:
		for entry in SectorFloor.book(model).controls: SectorFloor.put_in_place(model,entry.id)
	return model

func quality_lead(model) -> int:
	for index in model.s.workers.size():
		if Gates.has_authority(model,index): return index
	return -1

## Contain, correct and sort the one open nonconformance; returns the order it was on.
func sort_open_ncr(model) -> int:
	var ncr: Dictionary=model.s.quality_gates.ncrs[0]
	var order: int=int(ncr.order)
	var lead: int=quality_lead(model)
	Gates.contain(model,int(ncr.id),"order",lead)
	check(Gates.dispose(model,int(ncr.id),order,"sort",lead,"Sorted.").begins_with("Record the correction"),"no sorted release before the correction")
	Gates.correct(model,int(ncr.id),"Station checked and the cause removed.")
	check(Gates.dispose(model,int(ncr.id),order,"sort",lead,"Sorted.").begins_with("NCR"),"the held batch is sorted")
	check(Gates.dispose(model,int(ncr.id),order,"sort",lead,"Sorted.").begins_with("This order already"),"a second release creates nothing")
	return order

## WIM-ESD-REF-001: 58 of 60 pass first time, 40 release at once, B2's 20 are held.
func excursion() -> void:
	var model=controlled_floor("esd-excursion")
	if model==null: return
	var b2: int=order_named(model,"Control boards B2")
	var price: int=int(model.s.jobs[b2].price)
	var first: Dictionary=play(model,130)
	check(first.passed==1 and first.failed==1 and model.s.jobs[b2].has("gate_due"),"ACC-1400: B1 releases and the alarmed batch is held: "+str(first))
	if first.failed!=1: return
	round_trip(model,"excursion held")
	check(sort_open_ncr(model)==b2 and int(model.s.jobs[b2].price)==price*18/20 and SectorFloor.book(model).sorted[str(b2)]==[18,2],"ACC-1400: 18 are released and paid for, 2 scrapped")
	var rest: Dictionary=play(model,90)
	var evidence: String=" | ".join(model.s.quality_gates.tests.map(func(test): return "%d %s" % [int(test.order),test.evidence]))
	check(rest.failed==0 and evidence.contains("18 of 20") and evidence.contains("Monitor alarm") and evidence.count("20 of 20 pieces passed.")>=2,"ACC-1400: unit counts are recorded and B3 releases: "+evidence)
	check(model.s.jobs[b2].status in ["Delivered","Ready to dispatch","In transit"],"ACC-1400: the sorted batch moves on: "+model.s.jobs[b2].status)
	round_trip(model,"excursion sorted")

## WIM-MED-REF-001: 29 of 30 release after correction and record review.
func sort_release() -> void:
	var model=controlled_floor("cleanroom")
	if model==null: return
	var m2: int=order_named(model,"Trainer rev 2 batch")
	play(model)
	check(model.s.jobs[m2].has("gate_due") and model.s.quality_gates.tests.any(func(test): return int(test.order)==m2 and test.evidence.contains("29 of 30")),"ACC-1401: the whole batch waits on its one failed piece")
	if model.s.quality_gates.ncrs.is_empty(): return
	check(sort_open_ncr(model)==m2 and SectorFloor.book(model).sorted[str(m2)]==[29,1],"ACC-1401: 29 released, 1 scrapped")
	round_trip(model,"cleanroom sorted")

func label_record() -> void:
	var model=controlled_floor("food")
	if model==null: return
	play(model)
	var events: String=str(model.s.quality_gates.environment.get("done",{}))
	var plain: int=order_named(model,"Plain pouches N1")
	check(model.s.quality_gates.environment.done.get(str(plain),[])==["clean","label"],"ACC-1402: the record holds this batch's clearance: "+events)
	check(model.s.quality_gates.environment.done.get(str(order_named(model,"Plain pouches N2")),[]).is_empty(),"ACC-1402: an earlier clearance is not carried to a later batch")

## WIM-PLASTICS-REF-001: 180 kg virgin and 10 kg regrind through two batches.
func resin() -> void:
	var model=controlled_floor("moulding")
	if model==null: return
	SectorFloor.book(model).resin.virgin=180
	var by: int=tester(model)
	SectorFloor.blend(model,model.s.jobs[0])
	var kg=func(): return [int(SectorFloor.silo(model).virgin),SectorFloor.regrind_kg(model,true),SectorFloor.regrind_kg(model,false),int(SectorFloor.silo(model).accepted),int(SectorFloor.silo(model).waste)]
	check(kg.call()==[90,0,12,80,8],"ACC-1403: after batch 1 "+str(kg.call()))
	SectorFloor.release_regrind(model,by)
	check(SectorFloor.release_regrind(model,by).begins_with("No recovered"),"ACC-1403: a repeated release changes nothing")
	check(kg.call()==[90,12,0,80,8],"ACC-1403: inspected sprue is released "+str(kg.call()))
	SectorFloor.blend(model,model.s.jobs[1])
	check(kg.call()==[0,2,12,160,16],"ACC-1403: batch 2 takes 10 of the 12 kg "+str(kg.call()))
	round_trip(model,"resin")
	var uncapped=floor_model("moulding")
	SectorFloor.book(uncapped).on.append("dry")
	check(not SectorFloor.blend(uncapped,uncapped.s.jobs[0]),"ACC-1403: 10 kg of opening regrind is within the cap")
	SectorFloor.release_regrind(uncapped,by)
	check(SectorFloor.blend(uncapped,uncapped.s.jobs[1]),"ACC-1403: blending all 12 kg recovered goes over the cap")

## WIM-FAB-REF-001: one crane, one licensed operator, F2 waits 12 minutes for F1.
func lifts() -> void:
	var model=floor_model("fabrication")
	if model==null: return
	var crane: Dictionary=model.s.workplace.overhead_cranes[0]
	crane.capacity_kg=1000
	SectorFloor.lift_job(model,"F1").kg=1001
	check(SectorFloor.book_lift(model,"F1").begins_with("Lift refused") and not SectorFloor.book(model).has("lifted"),"ACC-1404: 1001 kg is refused before pickup")
	SectorFloor.lift_job(model,"F1").kg=600
	SectorFloor.lift_job(model,"F2").cell=[0,0]
	check(SectorFloor.book_lift(model,"F2").begins_with("Lift refused"),"ACC-1404: a destination off the runway is refused")
	SectorFloor.lift_job(model,"F2").cell=[14,7]
	SectorFloor.book_lift(model,"F1")
	SectorFloor.book_lift(model,"F2")
	var lifted: Dictionary=SectorFloor.book(model).lifted
	check(lifted.F1.start==0 and lifted.F1.finish==12 and lifted.F2.start==12 and lifted.F2.finish==20,"ACC-1404: F2 queues behind F1: "+str(lifted))
	check(SectorFloor.book_lift(model,"F1").begins_with("This lift is already"),"ACC-1404: a lift books once")
	var by: int=int(lifted.F1.by)
	for minute in 6: model.tick()
	round_trip(model,"lift in flight")
	check(model.s.workers[by].has("crane") and not model.Vehicles.operator_free(model,model.s.workers[by]),"ACC-1404: the operator is still claimed at minute 6")
	for minute in 15: model.tick()
	check(not model.s.workers[by].has("crane"),"ACC-1404: the claim ends with the last lift")
	var absent=floor_model("fabrication")
	for worker in absent.s.workers: worker.erase("licences")
	check(SectorFloor.book_lift(absent,"F1").begins_with("No licensed"),"ACC-1404: no qualified operator, no booking")

## WIM-DIST-REF-001: two orders share one pick face; each takes its pallets for itself.
func pick_face() -> void:
	var model=controlled_floor("warehouse")
	if model==null: return
	var p1: int=order_named(model,"Store order P1")
	var p2: int=order_named(model,"Store order P2")
	var counts=func():
		var now: Dictionary=SectorFloor.pick_face(model)
		return [now.face,now.reserve,now.coming,now.staged]
	check(counts.call()==[8,8,0,0],"ACC-1405: opening "+str(counts.call()))
	SectorFloor.replenish(model)
	check(counts.call()==[8,4,4,0],"ACC-1405: replenishment on the way "+str(counts.call()))
	check(SectorFloor.replenish(model).begins_with("The pick face has no room"),"ACC-1405: incoming pallets hold their room")
	check(SectorFloor.pick(model,p1).begins_with("Order"),"ACC-1405: P1 takes six")
	check(SectorFloor.pick(model,p2).begins_with("Only 2") and counts.call()[0]==2,"ACC-1405: P2 cannot claim before the receipt; 2 stay")
	for minute in 120:
		model.tick()
		if counts.call()[2]==0: break
	check(counts.call()[0]==6 and counts.call()[2]==0,"ACC-1405: received once "+str(counts.call()))
	round_trip(model,"pick face")
	check(SectorFloor.pick(model,p2).begins_with("Order") and counts.call()[0]==0,"ACC-1405: P2 takes six")
	var delivered=func(): return model.s.jobs.filter(func(job): return job.status=="Delivered").size()
	var blocked=floor_model("warehouse")
	play(blocked,120)
	check(blocked.s.jobs.all(func(job): return job.status!="Delivered"),"ACC-1405: an unpicked order does not ship")
	play(model,200)
	check(delivered.call()==2 and counts.call()==[0,4,0,12],"ACC-1405: both picked orders ship: %d %s" % [delivered.call(),str(counts.call())])
	round_trip(model,"picked and shipped")
