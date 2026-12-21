extends SceneTree
## Production definition core.
## ACC-130 HF-01/HF-07: item revisions with unit, lot policy, yield, dimensions, mass, stage geometry,
##   bills and packaging validate; catalogue products map onto items and linear routes; fit checks.
## ACC-131 HF-02/MF-010: named operations with predecessors, parallel branches, bypass, repeat,
##   optional check and a rework route back to the right operation.
## ACC-132 HF-03/MF-012: capability vs named machine; envelope, mass, fixture, tool, tolerance, batch
##   and qualification reject with a reason; an approved alternate is offered with its time and cost.
## ACC-133 HF-04: one press brake, two products, different times; machine override beats group
##   override beats route default; the profile and source used are reported; a missing time is named.
## ACC-134 HF-05/MF-013: setup, cleanup, first piece, load/unload and cycle; machine, labour and
##   elapsed time apart; family changeovers; two small batches vs one long; outside work send/return.
## ACC-135 MF-011/PX-066: subassemblies run and stage independently; the merge consumes tracked
##   quantities; one missing component blocks and is named with its next operation.
## ACC-136 MF-009 + schema: a revision change affects future work orders only; the definition saves,
##   loads and validates; every new field rejects corruption; old saves migrate; scenarios author it.
## ACC-137 HF-06: a task reserves people, machine, material, fixture and destination together, names
##   the wait otherwise, and records actual start, finish, pauses, counts and material location.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Items=preload("res://game/sim/item_master.gd")
const Routes=preload("res://game/sim/route_model.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	item_revisions_and_geometry()
	routes_and_rework()
	capability_and_alternates()
	timing_resolution()
	batches_and_changeovers()
	lot_sizes()
	smed_external_preparation()
	subassembly_merge()
	revisions_saves_and_migration()
	task_reservation()
	timed_task_reservation()
	revisioned_order_to_split_shipment()
	print("Production definition: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty():
		print("PASS: item revisions, routes, capabilities, timing, batches, subassembly merges, work order revisions, saves, migration and task reservations.")
	quit(1 if not failures.is_empty() else 0)

func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func item(id: String, kind: String, route: String="", bom: Array=[], dims: Array=[60,40,20], kg: int=12) -> Dictionary:
	return {"id":id,"name":id.capitalize(),"kind":kind,"default_revision":1,"revisions":[{"revision":1,"unit":"ea","lot_policy":"lot",
		"yield_percent":100,"dims_cm":dims,"mass_kg":kg,"bom":bom,"stages":[],"substitutes":{},"route":route}]}

func op(id: String, capability: String, preds: Array=[], cycle: int=5, extra: Dictionary={}) -> Dictionary:
	var record: Dictionary={"id":id,"name":id.capitalize(),"capability":capability,"predecessors":preds,"time":{"cycle":cycle,"source":"measured"}}
	record.merge(extra,true)
	return record

## Frame (cut, weld, check welds with rework to weld, optional paint), bracket (cut, bend: bypasses
## welding), controls (wire), and the assembly that merges frame and controls.
func sample_definition() -> Dictionary:
	var routes: Array=[
		{"id":"frame-r1","revision":1,"ops":[op("cut","saw"),op("weld","weld",["cut"],12),
			op("check-welds","inspect",["weld"],4,{"check":true,"rework_to":"weld"}),op("paint","coat",["check-welds"],6,{"optional":true})]},
		{"id":"bracket-r1","revision":1,"ops":[op("cut","saw"),op("bend","bend",["cut"],3)]},
		{"id":"controls-r1","revision":1,"ops":[op("wire","wire",[],9,{"name":"Wire panel"})]},
		{"id":"unit-r1","revision":1,"ops":[op("join","assemble",[],10,{"consumes":[{"item":"frame","qty":1},{"item":"controls","qty":1}]}),
			op("final","inspect",["join"],5,{"check":true,"rework_to":"join"})]},
	]
	var items: Array=[item("tube","purchased"),item("frame","manufactured","frame-r1",[{"item":"tube","qty":4,"issue_op":"cut"}],[320,60,40],45),
		item("bracket","manufactured","bracket-r1",[{"item":"tube","qty":1,"issue_op":"cut"}],[40,20,5],2),
		item("controls","manufactured","controls-r1"),item("grease","consumable"),
		item("unit","manufactured","unit-r1",[{"item":"frame","qty":1,"issue_op":"join"},{"item":"controls","qty":1,"issue_op":"join"}],[330,80,120],70)]
	return {"items":items,"routes":routes,"machines":[],"work_orders":[],"staging":{},"tasks":[]}

func item_revisions_and_geometry() -> void:
	var frame: Dictionary=sample_definition().items[1]
	frame.revisions[0].stages=[{"after_op":"weld","dims_cm":[320,60,45],"mass_kg":48}]
	frame.revisions[0].yield_percent=95
	frame.revisions[0].lot_policy="serial"
	frame.revisions[0].substitutes={"tube":["tube"]}
	frame.revisions[0].packaging={"container":"Long skid","inner_cm":[330,70,50],"outer_cm":[340,80,62],"tare_kg":18,"gross_kg":66}
	check(Items.item_issue(frame).is_empty(),"ACC-130 a full item revision validates: "+Items.item_issue(frame))
	var round_trip=JSON.parse_string(JSON.stringify(frame))
	check(Items.item_issue(round_trip).is_empty(),"ACC-130 the item validates after a JSON round trip")
	check(Items.geometry_after(frame.revisions[0],["cut"]).mass_kg==45 and Items.geometry_after(frame.revisions[0],["cut","weld"]).mass_kg==48,"geometry changes after welding")
	check(Items.expected_good(frame.revisions[0],20)==19,"95% yield on 20 started is 19 good")
	var corrupt: Array=[["unit","box"],["lot_policy","batch"],["yield_percent",0],["yield_percent",101],["dims_cm",[10,10]],["dims_cm",[0,10,10]],
		["mass_kg",0],["revision",0],["route",7],["bom",[{"item":"frame","qty":1}]],["bom",[{"item":"tube","qty":0}]],["stages",[{"after_op":"weld"}]],
		["substitutes",{"bolt":["tube"]}],["packaging",{"container":"Box","inner_cm":[90,10,10],"outer_cm":[80,12,12],"tare_kg":1,"gross_kg":5}]]
	for case in corrupt:
		var bad: Dictionary=frame.duplicate(true)
		bad.revisions[0][case[0]]=case[1]
		check(not Items.item_issue(bad).is_empty(),"ACC-130 rejects %s = %s" % [case[0],str(case[1])])
	var kilos: Dictionary=frame.duplicate(true)
	kilos.revisions[0].unit="kg"
	check(Items.item_issue(kilos).contains("serial"),"serial tracking needs a unit of ea")
	var bought: Dictionary=item("tube","purchased","frame-r1")
	check(Items.item_issue(bought).contains("no bill of materials or route"),"a purchased item has no internal route")
	var defaulted: Dictionary=frame.duplicate(true)
	defaulted.default_revision=4
	check(not Items.item_issue(defaulted).is_empty(),"the default revision must exist")
	var definition: Dictionary=sample_definition()
	check(Routes.definition_issue(definition).is_empty(),"sample definition validates: "+Routes.definition_issue(definition))
	var unknown: Dictionary=sample_definition()
	unknown.items[1].revisions[0].bom[0].item="bolt"
	check(Routes.definition_issue(unknown).contains("unknown item bolt"),"a bill line must name a known item")
	# HF-07: one part fits a carton; a part of the same mass needs a long skid; a box fits a van's
	# interior but not its doorway.
	var short_part: Array=[40,30,20]
	var long_part: Array=[240,20,20]
	var carton: Array=[50,40,30]
	var skid: Array=[250,60,40]
	check(Items.fits(short_part,carton) and not Items.fits(long_part,carton) and Items.fits(long_part,skid),"same mass: the long part needs the skid")
	check(Items.fits([30,40,20],carton) and not Items.fits([30,40,20],[50,25,40],true),"orientation matters only for fixed parts")
	var crate: Array=[100,160,250]
	check(Items.fits(crate,[180,200,300]) and not Items.passes_opening(crate,[120,150]) and Items.passes_opening(crate,[120,170]),"the crate fits the interior but not the doorway")
	# The catalogue maps onto items and linear routes.
	for sector in 3:
		for module in Catalog.MODULES.size():
			if not Catalog.compatible(sector,module): continue
			var mapped: Dictionary=Catalog.item_definition(sector,module,2,Model.TYPES,Model.DURATIONS)
			var issue: String=Routes.definition_issue(mapped)
			check(issue.is_empty(),"catalogue sector %d module %d validates: %s" % [sector,module,issue])
			var steps: Array=Catalog.route_for(sector,module)
			check(mapped.routes[0].ops.size()==steps.size() and Routes.order(mapped.routes[0]).size()==steps.size(),"catalogue route keeps every operation in order")

func routes_and_rework() -> void:
	var definition: Dictionary=sample_definition()
	var frame: Dictionary=definition.routes[0]
	var bracket: Dictionary=definition.routes[1]
	check(Routes.order(frame)==["cut","weld","check-welds","paint"] and Routes.order(bracket)==["cut","bend"],"ACC-131 two products visit stations in different sequences")
	check(not Routes.op_index(bracket).has("weld"),"the bracket bypasses welding")
	var done: Dictionary={}
	check(Routes.ready_ops(frame,done)==["cut"],"cut is ready first")
	done.cut=1
	done.weld=1
	check(Routes.record_check(frame,done,"check-welds",false)==["weld","check-welds"],"a failed weld check reopens weld, not cut")
	check(done.has("cut") and not done.has("weld") and Routes.ready_ops(frame,done)==["weld"],"rework returns to welding")
	done.weld=1
	check(Routes.record_check(frame,done,"check-welds",true).is_empty() and Routes.ready_ops(frame,done)==["paint"],"a passed check releases the next operation")
	check(Routes.skip_optional(frame,done,"paint").is_empty() and Routes.route_complete(frame,done),"the optional coat can be skipped")
	check(Routes.skip_optional(frame,{},"weld").contains("required"),"a required operation cannot be skipped")
	var parallel: Dictionary={"id":"cell","revision":1,"ops":[op("frame-sub","weld"),op("controls-sub","wire"),op("deburr","finish",["frame-sub"],2,{"repeat":2}),
		op("merge","assemble",["deburr","controls-sub"],8)]}
	check(Routes.route_issue(parallel).is_empty(),"a parallel route validates")
	var progress: Dictionary={}
	check(Routes.ready_ops(parallel,progress)==["frame-sub","controls-sub"],"parallel branches start together")
	progress["frame-sub"]=1
	progress.deburr=1
	check("deburr" in Routes.ready_ops(parallel,progress) and "merge" not in Routes.ready_ops(parallel,progress),"a repeated operation needs every pass")
	progress.deburr=2
	progress["controls-sub"]=1
	check(Routes.ready_ops(parallel,progress)==["merge"],"the merge waits for both branches")
	check(Routes.route_issue({"id":"bought","revision":1,"ops":[]}).is_empty(),"a route may have no internal operations")
	var looped: Dictionary=parallel.duplicate(true)
	looped.ops[0].predecessors=["merge"]
	check(Routes.route_issue(looped).contains("loop"),"a predecessor loop is rejected")
	var duplicated: Dictionary=parallel.duplicate(true)
	duplicated.ops[1].id="frame-sub"
	check(Routes.route_issue(duplicated).contains("twice"),"duplicate operation ids are rejected")
	var forward: Dictionary=frame.duplicate(true)
	forward.ops[2].rework_to="paint"
	check(Routes.route_issue(forward).contains("rework"),"rework cannot jump forward")
	var stray: Dictionary=frame.duplicate(true)
	stray.ops[1].rework_to="cut"
	check(Routes.route_issue(stray).contains("only a check"),"only a check has a rework route")
	var unknown: Dictionary=frame.duplicate(true)
	unknown.ops[1].predecessors=["anneal"]
	check(not Routes.route_issue(unknown).is_empty(),"an unknown predecessor is rejected")
	var repeat: Dictionary=frame.duplicate(true)
	repeat.ops[0].repeat=9
	check(not Routes.route_issue(repeat).is_empty(),"repeats are bounded")

func machines() -> Array:
	return [
		{"id":"cutter-s","name":"Small cutter","group":"saws","capabilities":["saw"],"envelope_cm":[150,60,40],"max_kg":80,"tolerance_class":3,"available":true,"hourly_cost":60},
		{"id":"saw-l","name":"Long bar saw","group":"saws","capabilities":["saw"],"envelope_cm":[400,100,60],"max_kg":400,"tolerance_class":3,"available":true,"hourly_cost":90},
		{"id":"brake-1","name":"Press brake 1","group":"brakes","capabilities":["bend"],"envelope_cm":[300,120,80],"max_kg":500,"fixtures":["frame-jig"],"tools":["v-die-16"],"tolerance_class":2,"available":true,"hourly_cost":75},
		{"id":"brake-2","name":"Press brake 2","group":"brakes","capabilities":["bend"],"envelope_cm":[300,120,80],"max_kg":500,"fixtures":["frame-jig"],"tools":["v-die-16"],"tolerance_class":1,"available":true,"hourly_cost":95,"batch":[1,40]},
	]

func capability_and_alternates() -> void:
	var pool: Array=machines()
	for machine in pool: check(Routes.machine_issue(machine).is_empty(),"machine %s validates" % machine.id)
	var long_frame: Dictionary={"dims_cm":[320,40,40],"mass_kg":45}
	var cut: Dictionary=op("cut","saw",[],5,{"machine":"cutter-s","alternates":["saw-l"]})
	var choice: Dictionary=Routes.eligible(pool,cut,long_frame,2)
	check(choice.rejected.get("cutter-s","").contains("envelope"),"ACC-132 a long frame cannot enter the small cutter: "+str(choice.rejected))
	check(choice.machine=="saw-l" and choice.alternate and choice.options[0].minutes==10 and choice.options[0].cost==15,"the long saw is offered as the approved alternate with time and cost: "+str(choice))
	var bend: Dictionary=op("bend","bend",[],4,{"machine":"brake-1","alternates":["brake-2"],"fixture":"frame-jig","tool":"v-die-16"})
	var part: Dictionary={"dims_cm":[200,60,30],"mass_kg":30}
	check(Routes.eligible(pool,bend,part,10).machine=="brake-1","brake 1 is preferred for this variant")
	pool[2].available=false
	pool[2].unavailable_reason="maintenance"
	var during: Dictionary=Routes.eligible(pool,bend,part,10)
	check(during.machine=="brake-2" and during.alternate and during.rejected["brake-1"].contains("maintenance"),"the approved alternate keeps the line moving during maintenance")
	var brake: Dictionary=machines()[2]
	var reasons: Array=[
		[op("weld","weld"),part,1,null,"does not provide weld"],
		[bend,{"dims_cm":[200,60,30],"mass_kg":650},1,null,"650 kg"],
		[op("bend","bend",[],4,{"fixture":"cabinet-jig"}),part,1,null,"cabinet-jig fixture"],
		[op("bend","bend",[],4,{"tool":"v-die-40"}),part,1,null,"v-die-40 tool"],
		[op("bend","bend",[],4,{"tolerance_class":1}),part,1,null,"tolerance class 2"],
		[op("bend","bend",[],4,{"batch":[5,20]}),part,2,null,"batch of 2"],
		[op("bend","bend",[],4,{"qualification":"brake-setter"}),part,2,[["welder"]],"No operator qualified for brake-setter"],
		[op("bend","bend",[],4,{"orientation":"fixed"}),{"dims_cm":[60,200,30],"mass_kg":10},1,null,"envelope"],
	]
	for case in reasons:
		var issue: String=Routes.fit_issue(brake,case[0],case[1],case[2],case[3])
		check(issue.contains(case[4]),"capability reason \"%s\": %s" % [case[4],issue])
	check(Routes.fit_issue(brake,op("bend","bend",[],4,{"qualification":"brake-setter"}),part,2,[["brake-setter"]]).is_empty(),"a qualified operator clears the check")
	check(Routes.fit_issue(machines()[3],op("bend","bend"),part,50).contains("1–40"),"the machine's own batch range applies")
	var none: Dictionary=Routes.eligible(machines(),op("cut","saw",[],5,{"machine":"cutter-s"}),{"dims_cm":[500,40,40],"mass_kg":45},1)
	check(none.machine.is_empty() and none.reason.contains("Small cutter"),"no eligible machine explains why: "+str(none.get("reason","")))
	var grouped: Dictionary=Routes.eligible(machines(),op("cut","saw",[],5,{"group":"saws"}),long_frame,1)
	check(grouped.machine=="saw-l" and grouped.rejected.has("cutter-s"),"a resource group picks an eligible member")

func timing_resolution() -> void:
	var definition: Dictionary=sample_definition()
	var brake: Dictionary=machines()[2]
	var newer: Dictionary=machines()[3]
	var frame_bend: Dictionary=op("bend","bend",[],7,{"overrides":{"brake-2":{"cycle":4,"source":"measured"},"group:brakes":{"setup":12,"source":"estimated"}}})
	var bracket_bend: Dictionary=definition.routes[1].ops[1]
	var frame_time: Dictionary=Routes.resolve_time(frame_bend,brake)
	var bracket_time: Dictionary=Routes.resolve_time(bracket_bend,brake)
	check(int(frame_time.values.cycle)==7 and int(bracket_time.values.cycle)==3,"ACC-133 the same press brake runs two products at different times")
	check(frame_time.profile=="route default" and frame_time.origin.setup=="group brakes" and frame_time.source.setup=="estimated","the group override sets setup; the cycle stays the route default")
	var on_newer: Dictionary=Routes.resolve_time(frame_bend,newer)
	check(int(on_newer.values.cycle)==4 and on_newer.profile=="machine brake-2" and on_newer.source.cycle=="measured","the newer brake's machine override wins")
	frame_bend.overrides["group:brakes"].cycle=5
	check(int(Routes.resolve_time(frame_bend,newer).values.cycle)==4 and int(Routes.resolve_time(frame_bend,brake).values.cycle)==5,"machine beats group beats route default")
	var untimed: Dictionary=op("bend","bend")
	untimed.time={"setup":5,"source":"assumed"}
	check(Routes.resolve_time(untimed,brake).missing==["cycle"] and Routes.occupancy(untimed,brake,1).error.contains("no cycle time"),"a missing required time is surfaced")
	check(Routes.route_issue({"id":"r","revision":1,"ops":[untimed]}).contains("cycle"),"a route without a cycle time does not validate")
	var unsourced: Dictionary=op("bend","bend")
	unsourced.time={"cycle":5}
	check(Routes.route_issue({"id":"r","revision":1,"ops":[unsourced]}).contains("measured, estimated or assumed"),"a time must state its source")

func batches_and_changeovers() -> void:
	var brake: Dictionary=machines()[2]
	var bend: Dictionary=op("bend","bend",[],3,{"family":"thin","attended":false,"changeover":{"thick":20}})
	bend.time={"setup":10,"cleanup":3,"first_piece":4,"load":1,"unload":1,"cycle":3,"per":"piece","source":"measured"}
	var batch: Dictionary=Routes.occupancy(bend,brake,10,"",15)
	check(batch.machine_minutes==10+4+20+30+3 and batch.labour_minutes==10+4+20+3 and batch.elapsed_minutes==15+67,"ACC-134 machine, labour and elapsed time are separate: "+str(batch))
	check(Routes.occupancy(bend,brake,10,"thin").setup_minutes==0 and Routes.occupancy(bend,brake,10,"thick").setup_minutes==20,"same family skips setup; a thick-to-thin changeover has its own time")
	var batched: Dictionary=bend.duplicate(true)
	batched.time.per="batch"
	check(Routes.occupancy(batched,brake,10).machine_minutes==10+4+2+3+3,"a per-batch cycle does not scale with quantity")
	var long_job: Dictionary=op("long","bend",[],3,{"family":"thick"})
	long_job.time={"setup":15,"cycle":3,"per":"piece","source":"measured"}
	var urgent: Dictionary=op("urgent","bend",[],2,{"family":"thin"})
	urgent.time={"setup":15,"cycle":2,"per":"piece","source":"measured"}
	var one_long: Dictionary=Routes.sequence(brake,[{"name":"long","op":long_job,"quantity":20,"due":200},{"name":"urgent","op":urgent,"quantity":5,"due":75}])
	var split: Dictionary=Routes.sequence(brake,[{"name":"long-a","op":long_job,"quantity":10,"due":200},{"name":"urgent","op":urgent,"quantity":5,"due":75},{"name":"long-b","op":long_job,"quantity":10,"due":200}])
	check(one_long.finish.urgent==100 and one_long.rows[1].late and one_long.setup_minutes==30,"one long batch saves setup but makes the due order late: "+str(one_long))
	check(split.finish.urgent==70 and not split.rows[1].late and split.finish["long-b"]==115 and split.setup_minutes==45,"two small batches free the due order at the cost of one more setup: "+str(split))
	check(split.occupied_minutes>one_long.occupied_minutes,"the split occupies the machine longer")
	var definition: Dictionary=sample_definition()
	var plate: Dictionary=op("plate","plating",["cut"],0,{"outside":{"supplier":"Zinc Works","lead_minutes":480}})
	plate.erase("time")
	var route: Dictionary={"id":"plated","revision":1,"ops":[op("cut","saw"),plate]}
	check(Routes.route_issue(route).is_empty(),"outside work needs no cycle time: "+Routes.route_issue(route))
	check(Routes.occupancy(plate,brake,4).elapsed_minutes==480,"outside lead time counts in elapsed time")
	var pool: Dictionary=task_pool()
	var reserved: Dictionary=Routes.reserve_task(definition,pool,{"op":"plate","machine":"brake-2","destination":"dock","outside":{"lead_minutes":480}})
	var task: Dictionary=reserved.task
	check(task.outside.status=="not sent" and Routes.send_outside(task,100).is_empty() and task.outside.status=="sent" and task.location=="outside","outside work has a send status")
	check(Routes.receive_outside(task,300).contains("580") and Routes.receive_outside(task,580).is_empty() and task.outside.status=="returned","it returns only after its lead time")

## #1258: lot size at release. Each lot rounds its own good pieces down; small lots pay setup per lot and deliver sooner.
func lot_sizes() -> void:
	var definition: Dictionary=sample_definition()
	var bracket: Dictionary=definition.items[2]
	bracket.revisions[0].yield_percent=95
	definition.routes[1].ops[1].time={"setup":10,"cycle":3,"source":"measured"}
	var record: Dictionary=bracket.revisions[0]
	check(Items.lot_split(10,4)==[4,4,2] and Items.lot_split(10,0)==[10] and Items.lot_split(10,10)==[10] and Items.lot_split(10,25)==[10],"lots are whole lots then the remainder; no lot size means one lot")
	check(Items.expected_good(record,10)==9 and Items.expected_good_lots(record,[5,5])==8 and Items.expected_good_lots(record,[10])==9,"95% of 10 is 9 in one lot but 4+4 in two lots of 5: each lot rounds down on its own")
	var one: Dictionary=Routes.lot_run(definition,machines(),"bracket",10,10)
	var small: Dictionary=Routes.lot_run(definition,machines(),"bracket",10,5)
	check(one.setup_minutes==10 and small.setup_minutes==20 and small.first_delivery<one.first_delivery,"small lots pay setup per lot and deliver the first lot sooner: %s vs %s" % [str(one),str(small)])
	check(small.last_finish<one.last_finish and one.expected_scrap==1 and small.expected_scrap==2,"the split overlaps the two operations and finishes sooner, but loses one more piece to rounding")
	check(Routes.lot_run(definition,machines(),"bolt",10,5).has("error"),"an unknown item has no lot run")
	var released: Dictionary=Routes.release_lots(definition,"bracket",10,4)
	check(released.orders.size()==3 and released.orders.map(func(o): return int(o.quantity))==[4,4,2] and definition.work_orders.size()==3,"release in lots makes one work order per lot through release_work_order")
	check(Routes.release_lots(definition,"bracket",10,0).orders.size()==1 and Routes.release_lots(definition,"tube",10,5).has("error") and definition.work_orders.size()==4,"no lot size releases one order; a purchased item releases none")
	definition.work_orders.resize(Routes.MAX_WORK_ORDERS-1)
	check(Routes.release_lots(definition,"bracket",10,5).has("error") and definition.work_orders.size()==Routes.MAX_WORK_ORDERS-1,"a full order list releases no part of the lots")

## SMED (WIM-SMED-REF-001): a free, qualified second person prepares the next family's tools while the
## previous batch runs, so only the internal part of the changeover stops the machine.
func smed_external_preparation() -> void:
	var brake: Dictionary=machines()[2]
	var thick: Dictionary=op("long","bend",[],3,{"family":"thick"})
	thick.time={"setup":15,"external_setup":9,"cycle":3,"per":"piece","source":"measured"}
	var thin: Dictionary=op("urgent","bend",[],2,{"family":"thin"})
	thin.time={"setup":15,"external_setup":9,"cycle":2,"per":"piece","source":"measured"}
	check(Routes.route_issue({"id":"smed","revision":1,"ops":[thick]}).is_empty(),"external setup is a valid time field")
	var bad: Dictionary=thick.duplicate(true)
	bad.time.external_setup=2000
	check(not Routes.route_issue({"id":"smed","revision":1,"ops":[bad]}).is_empty(),"external setup over a day is refused")
	var large: Array=[{"name":"long","op":thick,"quantity":20,"due":200},{"name":"urgent","op":thin,"quantity":5,"due":75}]
	var split: Array=[{"name":"long-a","op":thick,"quantity":10,"due":200},{"name":"urgent","op":thin,"quantity":5,"due":75},{"name":"long-b","op":thick,"quantity":10,"due":200}]
	var before: String=str(split)
	var lp: Dictionary=Routes.sequence(brake,large,0,"",true)
	check(lp.rows[1].start==75 and lp.rows[1].run_start==81 and lp.finish.urgent==91 and lp.rows[1].late and lp.rows[1].external_preparation=={"start":66,"finish":75},"large_prepared: preparation alone does not rescue the urgent order: "+str(lp))
	check(lp.occupied_minutes==91 and lp.setup_minutes==21 and lp.external_person_minutes==9 and lp.person_minutes==100,"large_prepared totals")
	var sp: Dictionary=Routes.sequence(brake,split,0,"",true)
	check(sp.finish.urgent==61 and not sp.rows[1].late and sp.finish["long-b"]==97 and sp.rows[2].external_preparation=={"start":52,"finish":61},"split_prepared: urgent on time, long-b done at 97: "+str(sp))
	check(sp.occupied_minutes==97 and sp.setup_minutes==27 and sp.external_person_minutes==18 and sp.person_minutes==115,"split_prepared totals: machine time saved, person time unchanged")
	check(sp.rows[0].internal_setup==15 and sp.rows[0].external_preparation==null,"the first setup has no preparation")
	var none: Dictionary=Routes.sequence(brake,split)
	check(none.finish.urgent==70 and none.occupied_minutes==115 and none.setup_minutes==45 and none.external_person_minutes==0 and none.person_minutes==115,"preparer_unavailable: the full stopped setup stays; no automatic saving")
	var short: Array=[{"name":"tiny","op":thick,"quantity":2},{"name":"urgent","op":thin,"quantity":5}]
	var sh: Dictionary=Routes.sequence(brake,short,0,"",true)
	check(sh.rows[1].internal_setup==15 and sh.rows[1].external_preparation==null,"resource_conflict: preparation that cannot fit inside the previous run is not credited: "+str(sh))
	check(str(split)==before,"sequencing does not change the batches")
	var definition: Dictionary=sample_definition()
	definition.routes[0].ops[0].time.external_setup=4
	definition.routes[0].ops[0].time.setup=6
	var model=Model.new()
	model.start_business(1)
	model.s[Routes.KEY]=definition
	var restored: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	check(Save.check_state(restored) and int(restored[Routes.KEY].routes[0].ops[0].time.external_setup)==4,"external setup survives a save round trip")

func subassembly_merge() -> void:
	var definition: Dictionary=sample_definition()
	var frame: Dictionary=Routes.release_work_order(definition,"frame",2)
	var controls: Dictionary=Routes.release_work_order(definition,"controls",2)
	var unit: Dictionary=Routes.release_work_order(definition,"unit",2)
	check(not frame.has("error") and not controls.has("error") and not unit.has("error"),"ACC-135 work orders release")
	check(Routes.release_work_order(definition,"tube",1).has("error"),"a purchased item is not made")
	check(Routes.ready_ops(frame.definition.route,frame.done)==["cut"] and Routes.ready_ops(controls.definition.route,controls.done)==["wire"],"frames and controls run independently")
	for step in ["cut","weld","check-welds"]:
		var issue: String=Routes.complete_operation(definition,frame,step)
		check(issue.is_empty(),"frame %s: %s" % [step,issue])
	check(frame.status=="released" and Routes.skip_operation(definition,frame,"paint").is_empty() and frame.status=="complete","skipping the optional coat completes the frame")
	check(int(definition.staging.frame)==2 and int(definition.staging.get("controls",0))==0,"frames are staged apart from controls")
	var blocked: String=Routes.complete_operation(definition,unit,"join")
	check(blocked.begins_with("Waiting for components: Controls 0 of 2 staged, next Wire panel"),"the shortage names the component and its next operation: "+blocked)
	check(int(definition.staging.frame)==2 and int(unit.done.get("join",0))==0,"a blocked merge consumes nothing")
	check(Routes.complete_operation(definition,controls,"wire").is_empty() and controls.status=="complete" and int(definition.staging.controls)==2,"finishing the controls stages them")
	check(Routes.complete_operation(definition,unit,"join").is_empty() and int(definition.staging.frame)==0 and int(definition.staging.controls)==0,"the merge consumes the tracked quantities")
	check(Routes.complete_operation(definition,unit,"final").is_empty() and unit.status=="complete" and int(definition.staging.unit)==2,"the assembly completes and is staged")
	check(Routes.definition_issue(definition).is_empty(),"the run definition validates: "+Routes.definition_issue(definition))
	definition.staging.frame=3
	var twice: Array=Routes.shortages(definition,{"consumes":[{"item":"frame","qty":1},{"item":"frame","qty":1}]},2)
	check(twice.size()==1 and twice[0].needed==4,"a part listed twice needs both lines' quantity")

func revisions_saves_and_migration() -> void:
	var definition: Dictionary=sample_definition()
	var first: Dictionary=Routes.release_work_order(definition,"bracket",5)
	var bracket: Dictionary=Items.find(definition.items,"bracket")
	var revised: Dictionary=bracket.revisions[0].duplicate(true)
	revised.bom=[{"item":"tube","qty":2,"issue_op":"cut"}]
	revised.route="bracket-r2"
	var r2: Dictionary={"id":"bracket-r2","revision":2,"ops":[op("cut","saw",[],6),op("bend","bend",["cut"],2)]}
	definition.routes.append(r2)
	check(Items.add_revision(bracket,revised).is_empty() and int(bracket.default_revision)==2,"ACC-136 a new revision becomes the future default")
	var second: Dictionary=Routes.release_work_order(definition,"bracket",5)
	check(int(first.revision)==1 and first.definition.item.bom[0].qty==1 and first.definition.route.id=="bracket-r1","the in-flight order keeps revision 1")
	check(int(second.revision)==2 and second.definition.item.bom[0].qty==2 and second.definition.route.ops[0].time.cycle==6,"the next order uses revision 2")
	r2.ops[0].time.cycle=9
	check(second.definition.route.ops[0].time.cycle==6,"editing the master route later does not change a released order")
	Routes.complete_operation(definition,first,"cut")
	var pool: Dictionary=task_pool()
	var reserved: Dictionary=Routes.reserve_task(definition,pool,{"work_order":0,"op":"bend","machine":"brake-1","destination":"dock","qualification":"brake-setter","materials":{"tube":1},"fixture":"frame-jig"})
	Routes.start_task(reserved.task,40)
	Routes.pause_task(reserved.task,45,"Waiting for crane")
	var model=Model.new()
	model.start_business(1)
	model.s[Routes.KEY]=definition
	check(model.validate_state() and Save.check_state(model.s),"a model with a production definition validates")
	var restored: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	check(Save.check_state(restored) and Routes.valid_state(restored),"the definition validates after a save round trip")
	var copy=Model.new()
	copy.s=Model.migrate_state(restored)
	check(copy.validate_state() and int(copy.s[Routes.KEY].work_orders[0].revision)==1,"a restored model keeps the released revision")
	var mutations: Array=[
		["item kind",func(d): d.items[0].kind="borrowed"],
		["item unit",func(d): d.items[1].revisions[0].unit="crate"],
		["item lot policy",func(d): d.items[1].revisions[0].lot_policy="pallet"],
		["item yield",func(d): d.items[1].revisions[0].yield_percent=0],
		["item dims",func(d): d.items[1].revisions[0].dims_cm=[1,2]],
		["item mass",func(d): d.items[1].revisions[0].mass_kg="heavy"],
		["item stage",func(d): d.items[1].revisions[0].stages=[{"after_op":"weld","dims_cm":[1,1,1],"mass_kg":0}]],
		["item default",func(d): d.items[1].default_revision=7],
		["item bom",func(d): d.items[1].revisions[0].bom=[{"item":"bolt","qty":1}]],
		["item route",func(d): d.items[1].revisions[0].route="missing-route"],
		["duplicate item",func(d): d.items.append(d.items[0].duplicate(true))],
		["route op id",func(d): d.routes[0].ops[1].id="cut"],
		["route predecessor",func(d): d.routes[0].ops[1].predecessors=["missing"]],
		["route rework",func(d): d.routes[0].ops[2].rework_to="paint"],
		["route time",func(d): d.routes[0].ops[0].time.cycle=-1],
		["route source",func(d): d.routes[0].ops[0].time.source="guess"],
		["route override",func(d): d.routes[0].ops[0].overrides={"brake-2":{"cycle":"fast"}}],
		["route batch",func(d): d.routes[0].ops[0].batch=[5,2]],
		["route consumes",func(d): d.routes[3].ops[0].consumes=[{"item":"ghost","qty":1}]],
		["machine",func(d): d.machines=[{"id":"m","name":"M","capabilities":[],"envelope_cm":[1,1,1],"max_kg":1}]],
		["staging",func(d): d.staging={"tube":-1}],
		["staging item",func(d): d.staging={"ghost":1}],
		["work order revision",func(d): d.work_orders[0].revision=9],
		["work order status",func(d): d.work_orders[0].status="complete"],
		["work order progress",func(d): d.work_orders[0].done={"anneal":1}],
		["work order snapshot",func(d): d.work_orders[0].definition.route.ops[0].predecessors=["bend"]],
		["work order id",func(d): d.work_orders[1].id=0],
		["task status",func(d): d.tasks[0].status="lost"],
		["task start",func(d): d.tasks[0].actual_start=-1],
		["task finish",func(d): d.tasks[0].actual_finish=50],
		["task pause",func(d): d.tasks[0].pauses[0].to=44],
		["task pause reason",func(d): d.tasks[0].pauses[0].reason=""],
		["task materials",func(d): d.tasks[0].materials={"tube":-2}],
		["task work order",func(d): d.tasks[0].work_order=9],
		["unknown field",func(d): d.notes="free text"],
	]
	for case in mutations:
		var crafted: Dictionary=model.s.duplicate(true)
		case[1].call(crafted[Routes.KEY])
		check(not Save.check_state(crafted),"check_state rejects "+case[0])
		var candidate=Model.new()
		candidate.s=crafted
		check(not candidate.validate_state(),"validate_state rejects "+case[0])
	var not_object: Dictionary=model.s.duplicate(true)
	not_object[Routes.KEY]=[]
	check(not Save.check_state(not_object),"check_state rejects a non-object definition")
	# Old saves: the baseline and build-4 fixtures migrate and validate with no definition added.
	for path in ["res://fixtures/baseline-2026-11-18-campaign-save.json","res://fixtures/build4-crew-r2-campaign-save.json"]:
		var envelope: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		var state=Model.migrate_state(envelope.current)
		check(Save.check_state(state) and not state.has(Routes.KEY),"%s migrates and validates without a definition" % path.get_file())
	# A definition written before the optional item fields existed gains their defaults.
	var legacy: Dictionary=model.s.duplicate(true)
	for record in legacy[Routes.KEY].items:
		for revision in record.revisions:
			for field in ["unit","lot_policy","yield_percent","stages","substitutes"]: revision.erase(field)
	for order in legacy[Routes.KEY].work_orders:
		for field in ["unit","lot_policy","yield_percent","stages","substitutes"]: order.definition.item.erase(field)
	legacy[Routes.KEY].erase("staging")
	check(not Save.check_state(legacy),"control: the legacy definition is incomplete before migration")
	Model.migrate_state(legacy)
	check(Save.check_state(legacy) and legacy[Routes.KEY].items[1].revisions[0].unit=="ea" and int(legacy[Routes.KEY].items[1].revisions[0].yield_percent)==100,"migration adds unit, lot policy, yield, stages and substitutes")
	check(JSON.stringify(Model.migrate_state(legacy.duplicate(true)))==JSON.stringify(legacy),"migration is idempotent")
	# Authored scenarios carry items, routes and machines.
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	var authored: Dictionary=sample_definition()
	scenario.production={"items":authored.items,"routes":authored.routes,"machines":machines()}
	var parsed: Dictionary=Scenario.parse(JSON.stringify(scenario))
	check(parsed.has("model") and parsed.model.s[Routes.KEY].machines.size()==4 and parsed.model.validate_state(),"a scenario authors a production definition: "+str(parsed.get("error","")))
	scenario.production.routes[0].ops[1].predecessors=["missing"]
	check(str(Scenario.parse(JSON.stringify(scenario)).get("error","")).begins_with("Production definition:"),"an invalid authored route is rejected with a reason")
	scenario.production={"items":[],"work_orders":[]}
	check(not Scenario.parse(JSON.stringify(scenario)).get("error","").is_empty(),"authored scenarios cannot inject live work orders")

func task_pool() -> Dictionary:
	return {"people":[{"id":"Ana","qualifications":["welder"],"busy":false},{"id":"Ben","qualifications":["brake-setter"],"busy":false}],
		"machines":machines(),"materials":{"tube":3},"fixtures":{"frame-jig":1},
		"destinations":{"dock":{"capacity":2,"used":0},"buffer-a":{"capacity":1,"used":1}}}

func task_reservation() -> void:
	var definition: Dictionary=sample_definition()
	var pool: Dictionary=task_pool()
	var request: Dictionary={"work_order":-1,"op":"bend","machine":"brake-1","destination":"dock","qualification":"brake-setter","materials":{"tube":2},"fixture":"frame-jig"}
	var short: Dictionary=request.duplicate(true)
	short.materials={"tube":5}
	var waits: Array=[
		[short,"material","Waiting for material: tube (3 of 5)."],
		[request.merged({"qualification":"crane-ticket"},true),"operator","Waiting for a qualified operator (crane-ticket)."],
		[request.merged({"destination":"buffer-a"},true),"downstream","Waiting: downstream buffer buffer-a is full."],
		[request.merged({"fixture":"cabinet-jig"},true),"fixture","Waiting for the cabinet-jig fixture."],
	]
	for case in waits:
		var result: Dictionary=Routes.reserve_task(definition,pool,case[0])
		check(result.get("wait")==case[1] and result.get("reason")==case[2],"ACC-137 the wait is named: %s / %s" % [case[1],str(result)])
	check(int(pool.materials.tube)==3 and not pool.people[1].busy and int(pool.fixtures["frame-jig"])==1 and definition.tasks.is_empty(),"a refused reservation holds nothing")
	var reserve_result: Dictionary=Routes.reserve_task(definition,pool,request)
	var task: Dictionary=reserve_result.get("task",{})
	check(task.person=="Ben" and task.machine=="brake-1" and int(pool.materials.tube)==1 and int(pool.fixtures["frame-jig"])==0 and int(pool.destinations.dock.used)==1,"a reservation holds person, machine, material, fixture and destination together")
	check(Routes.reserve_task(definition,pool,request.merged({"materials":{}},true)).wait=="operator","the reserved operator is not offered twice")
	pool.people.append({"id":"Cy","qualifications":["brake-setter"],"busy":false})
	check(Routes.reserve_task(definition,pool,request.merged({"materials":{}},true)).wait=="machine","the reserved machine is not offered twice")
	check(task.location=="store" and Routes.start_task(task,30).is_empty() and task.actual_start==30 and task.location=="brake-1","starting moves the material to the machine")
	check(Routes.pause_task(task,40,"Die change").is_empty() and task.location=="brake-1","an interrupted task leaves the material at the machine")
	check(Routes.finish_task(pool,task,45,8).contains("running"),"a paused task cannot finish")
	check(Routes.resume_task(task,52).is_empty() and Routes.paused_minutes(task,60)==12,"the pause is recorded")
	check(Routes.finish_task(pool,task,70,7,1).is_empty() and task.actual_finish==70 and task.good==7 and task.scrap==1 and task.location=="dock","actual finish, counts and destination recorded")
	check(not pool.people[1].busy and not pool.machines[2].get("busy",false) and int(pool.fixtures["frame-jig"])==1,"finishing releases the person, machine and fixture")
	check(Routes.definition_issue(definition).is_empty(),"the task record validates: "+Routes.definition_issue(definition))

## #21 slice (WIM-BOM-REF-001): a released revision's finished output enters stock under that revision
## and leaves on split shipments; refusals change nothing; the journey survives a save round trip.
func timed_task_reservation() -> void:
	var definition: Dictionary=sample_definition()
	var pool: Dictionary=task_pool()
	var request: Dictionary={"work_order":-1,"op":"bend","machine":"brake-1","destination":"dock","qualification":"brake-setter","materials":{"tube":1},"fixture":"frame-jig","required_minutes":3}
	var opening: Dictionary=pool.duplicate(true)
	var invalid: Dictionary=request.merged({"required_minutes":-1},true)
	check(Routes.reserve_task(definition,pool,invalid).get("wait")=="duration","invalid duration is refused")
	check(pool==opening and definition.tasks.is_empty(),"invalid duration reserves nothing")
	var reservation: Dictionary=Routes.reserve_task(definition,pool,request)
	check(reservation.has("task"),"timed reservation succeeds")
	if not reservation.has("task"): return
	var task: Dictionary=reservation.task
	check(Routes.start_task(task,30).is_empty(),"timed task starts")
	var held: Dictionary=pool.duplicate(true)
	var before: Dictionary=task.duplicate(true)
	check(not Routes.finish_task(pool,task,30,1).is_empty(),"immediate completion is refused")
	check(task==before and pool==held,"premature completion changes nothing")
	Routes.advance_timed_task(task,31,true)
	Routes.advance_timed_task(task,31,true)
	check(task.worked_minutes==1,"duplicate ticks earn no extra work")
	Routes.advance_timed_task(task,32,false)
	Routes.advance_timed_task(task,34,true)
	check(task.worked_minutes==1,"unavailable and skipped minutes earn no work")
	Routes.advance_timed_task(task,35,true)
	check(task.worked_minutes==2,"eligible time advances production")
	check(Routes.pause_task(task,36,"Waiting for tooling").is_empty(),"timed task pauses")
	Routes.advance_timed_task(task,37,true)
	check(task.worked_minutes==2,"paused work does not advance")
	check(Routes.resume_task(task,40).is_empty(),"timed task resumes")
	Routes.advance_timed_task(task,41,true)
	check(task.worked_minutes==3,"required working duration completed")
	check(Routes.finish_task(pool,task,41,1).is_empty(),"completed timed task can finish")
	check(task.actual_finish==41 and task.good==1,"actual completion recorded")
	check(not pool.people[1].busy and int(pool.fixtures["frame-jig"])==1,"completion releases resources")
	var restored: Dictionary=JSON.parse_string(JSON.stringify(definition))
	check(Routes.definition_issue(restored).is_empty(),"timed task survives JSON round trip")
	restored.tasks[0].worked_minutes=4
	check(not Routes.definition_issue(restored).is_empty(),"corrupt working duration is rejected")

func revisioned_order_to_split_shipment() -> void:
	var definition: Dictionary={"items":[item("guard-panel","purchased"),item("guard-rail","purchased"),
		item("guard","manufactured","guard-r1",[{"item":"guard-panel","qty":1,"issue_op":"assemble"},{"item":"guard-rail","qty":2,"issue_op":"assemble"}])],
		"routes":[{"id":"guard-r1","revision":1,"ops":[op("assemble","assemble"),op("inspect","inspect",["assemble"],4,{"check":true,"rework_to":"assemble"}),op("pack","pack",["inspect"])]}],
		"machines":[],"work_orders":[],"staging":{},"tasks":[]}
	var model=Model.new()
	model.start_business(1)
	var setup: String=Ledger.configure(model,{"items":{"guard-panel@1":{"unit":"ea"},"guard-rail@1":{"unit":"ea"},"guard@1":{"unit":"ea"}},
		"zones":[{"id":"Line","kind":"lineside","capacity":100,"cell":[0,0]},{"id":"FG","kind":"finished","capacity":20,"cell":[2,0]}],
		"opening":[{"item":"guard-panel@1","quantity":12,"zone":"Line"},{"item":"guard-rail@1","quantity":30,"zone":"Line"}]})
	check(setup.is_empty(),"the reference ledger configures: "+setup)
	model.s[Routes.KEY]=definition
	var ledger: Dictionary=model.s[Ledger.KEY]
	var a: Dictionary=Routes.release_work_order(definition,"guard",4)
	var before: String=JSON.stringify(ledger)
	check(Ledger.complete_work_order(ledger,a,10,"FG").error=="Work order 1 has not finished its route." and JSON.stringify(ledger)==before,"an unfinished order cannot be stocked and changes nothing")
	for line in [["guard-panel@1",4],["guard-rail@1",8]]:
		check(Ledger.issue(ledger,int(Ledger.reserve(ledger,"WO 1",line[0],line[1],5).reservation.id),0,5).is_empty(),"order A draws "+line[0])
	for step in ["assemble","inspect","pack"]: Routes.complete_operation(definition,a,step)
	var made: Dictionary=Ledger.complete_work_order(ledger,a,20,"FG")
	check(made.has("lot") and made.lot.item=="guard@1" and int(made.lot.quantity)==4 and made.lot.route=="guard-r1 r1","order A stocks four revision-1 guards: "+str(made))
	before=JSON.stringify(ledger)
	check(Ledger.complete_work_order(ledger,a,21,"FG").has("error") and JSON.stringify(ledger)==before,"a finished order is stocked once")
	check(Ledger.ship(ledger,int(made.lot.id),1,"A1",20).has("lot"),"shipment A1 takes one unit")
	# Save after the first shipment and continue from the restored state.
	var restored: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and Ledger.valid_state(restored) and Routes.valid_state(restored),"the journey validates after a save round trip")
	definition=restored[Routes.KEY]
	ledger=restored[Ledger.KEY]
	check(Ledger.ship(ledger,int(made.lot.id),3,"A2",50).has("lot"),"shipment A2 takes the other three after reload")
	var guard: Dictionary=Items.find(definition.items,"guard")
	var revised: Dictionary=guard.revisions[0].duplicate(true)
	revised.bom=[{"item":"guard-panel","qty":1,"issue_op":"assemble"},{"item":"guard-rail","qty":3,"issue_op":"assemble"}]
	check(Items.add_revision(guard,revised).is_empty(),"revision 2 becomes the default")
	var b: Dictionary=Routes.release_work_order(definition,"guard",6)
	check(int(b.revision)==2 and int(definition.work_orders[0].revision)==1,"order B is revision 2; order A stays revision 1")
	before=JSON.stringify(ledger)
	check(Ledger.reserve(ledger,"WO 2","guard-rail@1",23,60).has("error") and JSON.stringify(ledger)==before,"too few rails refuses and changes nothing")
	for line in [["guard-panel@1",6],["guard-rail@1",18]]:
		check(Ledger.issue(ledger,int(Ledger.reserve(ledger,"WO 2",line[0],line[1],60).reservation.id),int(b.id),60).is_empty(),"order B draws "+line[0])
	for step in ["assemble","inspect","pack"]: Routes.complete_operation(definition,b,step)
	before=JSON.stringify(ledger)
	check(Ledger.complete_work_order(ledger,b,65,"nowhere").has("error") and JSON.stringify(ledger)==before,"a refused revision 2 output does not add guard@2 as a stocked item")
	made=Ledger.complete_work_order(ledger,b,65,"FG")
	check(made.has("lot") and made.lot.item=="guard@2" and int(made.lot.quantity)==6,"order B stocks six revision-2 guards, not revision 1")
	check(Ledger.ship(ledger,int(made.lot.id),2,"B1",70).has("lot") and Ledger.ship(ledger,int(made.lot.id),4,"B2",90).has("lot"),"order B ships as two and four")
	before=JSON.stringify(ledger)
	check(Ledger.ship(ledger,int(made.lot.id),1,"B3",95).has("error") and JSON.stringify(ledger)==before,"an emptied lot cannot ship again")
	var shipped: Dictionary={}
	for record in ledger.lots:
		if record.state=="shipped": shipped[record.shipment]=[record.item,int(record.quantity)]
	check(shipped=={"A1":["guard@1",1],"A2":["guard@1",3],"B1":["guard@2",2],"B2":["guard@2",4]},"each shipment keeps its revision and quantity: "+str(shipped))
	check(Ledger.on_hand(ledger,"guard-panel@1",100)==2 and Ledger.on_hand(ledger,"guard-rail@1",100)==4,"closing parts are two panels and four rails")
	check(Ledger.valid_state(restored) and Save.check_state(restored),"the finished journey still validates")
