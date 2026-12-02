extends SceneTree
## Build 13A scheduling model. Model and schema only; 14B surfaces it.
## ACC-167 PX-065: release, dispatch and assignment are separate rules; changing one changes only its decision.
## ACC-168 MF-014/PX-064: a capacity-aware schedule across machines, people, tooling, components, docks
##   and packing names each late order's constraint as shift, resource or material; a floor diagnosis
##   tells processing capacity, qualification shortage, starvation and blockage apart with evidence.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Scheduling=preload("res://game/sim/scheduling.gd")
const L=preload("res://game/ui/localization.gd")

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	independent_rules()
	capacity_schedule()
	floor_constraint()
	rules_schema()
	spanish_messages()
	print("Scheduling: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty():
		print("PASS: release, dispatch and assignment rules change independently; capacity-aware schedule names shift, resource and material constraints; floor diagnosis separates capacity, qualification, starvation and blockage; rules save and validate.")
		quit(0)
	else:
		quit(1)

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func floor_orders() -> Array:
	return [
		{"id":"A","arrival":1,"due":90,"work":30,"status":"queued","material_ready":true,"qualification":"weld"},
		{"id":"B","arrival":2,"due":40,"work":50,"status":"queued","material_ready":true,"qualification":"weld"},
		{"id":"C","arrival":3,"due":70,"work":10,"status":"queued","material_ready":true,"qualification":"paint"},
		{"id":"D","arrival":4,"due":60,"work":20,"status":"backlog","material_ready":false,"qualification":"weld"},
		{"id":"E","arrival":5,"due":80,"work":20,"status":"backlog","material_ready":true,"qualification":"weld"},
		{"id":"F","arrival":6,"due":95,"work":20,"status":"backlog","material_ready":true,"qualification":"paint"},
	]

func crew() -> Array:
	return [{"id":"Ana","skills":{"weld":1,"paint":2},"load":3},{"id":"Ben","skills":{"weld":3},"load":1},{"id":"Cy","skills":{"paint":3,"weld":2},"load":0}]

func independent_rules() -> void:
	var orders: Array=floor_orders()
	var people: Array=crew()
	var base: Dictionary=Scheduling.default_rules()
	var first: Dictionary=Scheduling.decide(orders,people,base)
	check(first.released==["D","E","F"] and first.next=="A" and first.assignee=="Ana","ACC-167 default rules: all backlog released, FIFO sends A, first qualified welder Ana: "+str(first))
	var variants: Array=[
		["release",{"kind":"wip_cap","limit":4},{"released":["D"]}],
		["release",{"kind":"material_ready","limit":0},{"released":["E","F"]}],
		["dispatch","due",{"next":"B"}],
		["dispatch","shortest",{"next":"C","assignee":"Ana"}],
		["assignment","least_loaded",{"assignee":"Cy"}],
		["assignment","most_skilled",{"assignee":"Ben"}],
	]
	for variant in variants:
		var rules: Dictionary=base.duplicate(true)
		rules[variant[0]]=variant[1]
		check(Scheduling.rules_issue(rules).is_empty(),"rule %s is valid" % str(variant[1]))
		var result: Dictionary=Scheduling.decide(orders,people,rules)
		var expected: Dictionary=first.duplicate(true)
		expected.merge(variant[2],true)
		check(result==expected,"ACC-167 changing %s to %s changes only %s: %s" % [variant[0],str(variant[1]),str(variant[2].keys()),str(result)])
	check(Scheduling.release(orders,{"kind":"wip_cap","limit":3}).is_empty(),"a full WIP cap releases nothing")
	check(Scheduling.assign("crane",people,"first_qualified").reason=="No one is qualified for crane.","an unqualified operation names the missing qualification")
	var shortest: Dictionary=base.duplicate(true)
	shortest.dispatch="shortest"
	shortest.assignment="most_skilled"
	check(Scheduling.decide(orders,people,shortest).assignee=="Cy","assignment follows the dispatched order's qualification (paint for C)")

## Two machines, a welding fixture (tool), one dock door, packing and two shifts.
func plan_inputs() -> Dictionary:
	var resources: Dictionary={"brake":{"kind":"machine","name":"Press brake"},"cell":{"kind":"machine","name":"Weld cell"},"jig":{"kind":"tool","name":"Frame jig"},
		"dock":{"kind":"dock","name":"Dock door 1"},"pack":{"kind":"packing","name":"Pack bench"}}
	var people: Array=[{"id":"Ana","qualifications":["weld"]},{"id":"Ben","qualifications":["pack"]},{"id":"Dee","qualifications":["bend"]}]
	var jobs: Array=[
		{"id":"Frame 1","due":100,"release":0,"ops":[{"id":"bend","minutes":30,"uses":["brake"],"qualification":"bend"},{"id":"weld","minutes":40,"uses":["cell","jig"],"qualification":"weld"},{"id":"pack","minutes":10,"uses":["pack"],"qualification":"pack"}]},
		{"id":"Frame 2","due":110,"release":0,"ops":[{"id":"bend","minutes":30,"uses":["brake"],"qualification":"bend"},{"id":"weld","minutes":40,"uses":["cell","jig"],"qualification":"weld"},{"id":"pack","minutes":10,"uses":["pack"],"qualification":"pack"}]},
		{"id":"Bracket","due":60,"release":0,"ops":[{"id":"weld","minutes":20,"uses":["cell"],"qualification":"weld","material":{"item":"plate@2","ready_at":50}}]},
		{"id":"Cabinet","due":200,"release":0,"ops":[{"id":"weld","minutes":60,"uses":["jig"],"qualification":"weld"}]},
		{"id":"Outbound","due":20,"release":5,"ops":[{"id":"load","minutes":15,"uses":["dock"],"qualification":"pack"}]},
	]
	return {"resources":resources,"people":people,"jobs":jobs,"shifts":[[0,240],[480,720]]}

func capacity_schedule() -> void:
	var inputs: Dictionary=plan_inputs()
	var plan: Dictionary=Scheduling.schedule(inputs.jobs,inputs.resources,inputs.people,inputs.shifts)
	check(not plan.has("error"),"the schedule builds: "+str(plan.get("error","")))
	var frame2: Dictionary=Scheduling.find_job(plan,"Frame 2")
	check(frame2.ops[0].start==30 and frame2.ops[1].start==70 and frame2.finish==120 and frame2.late==10,"ACC-168 Frame 2 waits for the press brake, then the weld cell: "+str(frame2.ops))
	check(frame2.constraint.kind=="resource" and frame2.constraint.name in ["machine Press brake","machine Weld cell","tool Frame jig","people weld"] and frame2.text.contains("resource constraint"),"a resource constraint is named: "+frame2.text)
	var shared: Dictionary=Scheduling.find_job(Scheduling.schedule(inputs.jobs,inputs.resources,[{"id":"Ana","qualifications":["weld"]},{"id":"Ben","qualifications":["bend","pack"]}],inputs.shifts),"Frame 2")
	check(shared.ops[0].start==80 and shared.constraint.name=="people bend","one person who both bends and packs is the named people constraint: "+shared.text)
	var bracket: Dictionary=Scheduling.find_job(plan,"Bracket")
	check(bracket.constraint.kind in ["resource","material"],"the bracket is constrained: "+bracket.text)
	var cabinet: Dictionary=Scheduling.find_job(plan,"Cabinet")
	check(cabinet.ops[0].waits.any(func(w): return w.name=="tool Frame jig"),"tooling is a scheduled resource: "+str(cabinet.ops[0].waits))
	var outbound: Dictionary=Scheduling.find_job(plan,"Outbound")
	check(outbound.ops[0].start>=5 and outbound.ops[0].person=="Ben","docks and packing people are scheduled: "+str(outbound.ops[0]))

	# Material: a part arriving late is the bracket's constraint when its machine is otherwise free.
	var alone: Dictionary=Scheduling.schedule([inputs.jobs[2]],inputs.resources,inputs.people,inputs.shifts)
	var row: Dictionary=alone.jobs[0]
	check(row.ops[0].start==50 and row.late==10 and row.constraint.kind=="material" and row.constraint.name=="plate@2","ACC-168 a component dependency is a material constraint: "+row.text)
	check(row.text=="Bracket finishes at minute 70, 10 min late; material constraint: plate@2, 50 min.","the material explanation reads: "+row.text)
	# Shift: work that cannot finish before the window ends starts in the next shift.
	var long_job: Array=[{"id":"Tank","due":300,"release":200,"ops":[{"id":"weld","minutes":60,"uses":["cell"],"qualification":"weld"}]}]
	var shifted: Dictionary=Scheduling.schedule(long_job,inputs.resources,inputs.people,inputs.shifts).jobs[0]
	check(shifted.ops[0].start==480 and shifted.constraint.kind=="shift" and shifted.text.contains("shift constraint"),"ACC-168 a shift boundary is a shift constraint: "+shifted.text)
	# Resource: two jobs on one dock door; the second waits for the door, not a person or a shift.
	var docks: Array=[{"id":"Truck A","due":30,"release":0,"ops":[{"id":"load","minutes":20,"uses":["dock"]}]},{"id":"Truck B","due":30,"release":0,"ops":[{"id":"load","minutes":20,"uses":["dock"]}]}]
	var docked: Dictionary=Scheduling.schedule(docks,inputs.resources,inputs.people,inputs.shifts)
	check(docked.jobs[1].constraint.kind=="resource" and docked.jobs[1].constraint.name=="dock Dock door 1" and docked.jobs[1].late==10,"a dock is a resource constraint: "+docked.jobs[1].text)
	check(int(docked.busy.dock)==40,"resource load is reported")
	check(Scheduling.schedule([{"id":"X","due":1,"release":0,"ops":[{"id":"a","minutes":10,"uses":["laser"]}]}],inputs.resources,inputs.people,inputs.shifts).has("error"),"an unknown resource is rejected")
	check(Scheduling.schedule([{"id":"X","due":1,"release":0,"ops":[{"id":"a","minutes":300,"uses":[]}]}],inputs.resources,inputs.people,inputs.shifts).has("error"),"work longer than any shift is rejected")
	check(Scheduling.schedule([{"id":"X","due":1,"release":0,"ops":[{"id":"a","minutes":10,"uses":[],"qualification":"crane"}]}],inputs.resources,inputs.people,inputs.shifts).has("error"),"a missing qualification is rejected")

	# Changing one policy affects only its decision: a second press brake shortens only the brake wait.
	var more: Dictionary=inputs.resources.duplicate(true)
	more["brake-2"]={"kind":"machine","name":"Press brake 2"}
	var jobs: Array=inputs.jobs.duplicate(true)
	jobs[1].ops[0].uses=["brake-2"]
	var replanned: Dictionary=Scheduling.find_job(Scheduling.schedule(jobs,more,inputs.people+[{"id":"Eve","qualifications":["bend"]}],inputs.shifts),"Frame 2")
	check(replanned.ops[0].start==0 and replanned.constraint.name in ["machine Weld cell","tool Frame jig","people weld"],"with a second brake and bender, Frame 2's constraint moves to welding: "+replanned.text)

func floor_constraint() -> void:
	var stations: Array=[
		{"id":"Saw","cell":[1,2],"busy":40,"starved":0,"blocked":70,"unstaffed":0},
		{"id":"Brake","cell":[3,2],"busy":112,"starved":4,"blocked":0,"unstaffed":0},
		{"id":"Weld","cell":[5,2],"busy":45,"starved":70,"blocked":0,"unstaffed":0},
		{"id":"Paint","cell":[7,2],"busy":20,"starved":5,"blocked":0,"unstaffed":60},
	]
	var report: Dictionary=Scheduling.diagnose(stations,120)
	check(report.constraint.id=="Brake" and report.constraint.cause=="capacity" and report.constraint.cell==[3,2],"ACC-168 the press brake is the constraint by processing capacity: "+str(report.constraint))
	check(report.constraint.text=="Brake is the constraint: limited processing capacity, busy 112 of 120 min.","the constraint evidence reads: "+report.constraint.text)
	var causes: Dictionary={}
	for row in report.stations: causes[row.id]=row.cause
	check(causes=={"Saw":"blocked","Brake":"capacity","Weld":"starved","Paint":"qualification"},"PX-064 starvation, blockage, qualification shortage and capacity are distinguished: "+str(causes))
	check(report.stations[0].text=="Saw: blocked, output full 70 of 120 min." and report.stations[2].text=="Weld: starved, waiting for input 70 of 120 min." and report.stations[3].text.contains("no qualified operator 60 of 120"),"each station shows its evidence")
	stations[3].unstaffed=100
	var staffing: Dictionary=Scheduling.diagnose(stations,120)
	check(staffing.constraint.id=="Paint" and staffing.constraint.cause=="qualification" and staffing.constraint.evidence=="no qualified operator 100 of 120 min","a qualification shortage can be the constraint: "+str(staffing.constraint))
	check(Scheduling.diagnose([],60).has("error"),"an empty floor is rejected")

func rules_schema() -> void:
	var model=Model.new()
	model.start_business(1)
	check(model.validate_state() and Save.check_state(model.s),"saves without scheduling rules stay valid")
	model.s[Scheduling.KEY]={"release":{"kind":"wip_cap","limit":3},"dispatch":"due","assignment":"most_skilled"}
	check(model.validate_state() and Save.check_state(model.s),"scheduling rules validate")
	var loaded=Model.new()
	loaded.s=JSON.parse_string(JSON.stringify(model.s))
	check(loaded.validate_state() and Save.check_state(loaded.s),"scheduling rules survive a JSON round trip")
	var corruptions: Array=[
		func(r): r.release.kind="push",
		func(r): r.release.limit=-1,
		func(r): r.release={"kind":"wip_cap","limit":0},
		func(r): r.dispatch="random",
		func(r): r.assignment=7,
		func(r): r.erase("assignment"),
		func(r): r.extra=true,
	]
	for index in corruptions.size():
		var bad=model.copy_model()
		corruptions[index].call(bad.s[Scheduling.KEY])
		check(not bad.validate_state() and not Save.check_state(bad.s),"corrupt scheduling rules %d are rejected by both validators" % (index+1))
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	scenario.scheduling={"dispatch":"shortest"}
	var parsed: Dictionary=Scenario.parse(JSON.stringify(scenario))
	check(parsed.has("model") and parsed.model.s[Scheduling.KEY].dispatch=="shortest" and parsed.model.s[Scheduling.KEY].release.kind=="all","a scenario authors scheduling rules: "+str(parsed.get("error","")))
	scenario.scheduling={"dispatch":"loudest"}
	check(str(Scenario.parse(JSON.stringify(scenario)).get("error","")).begins_with("Scheduling:"),"an invalid authored rule is rejected with a reason")

func spanish_messages() -> void:
	L.install()
	L.select_locale("es")
	var samples: Dictionary={
		"Bracket finishes at minute 70, 10 min late; material constraint: plate@2, 50 min.":"Bracket termina en el minuto 70, 10 min tarde; restricción de material: plate@2, 50 min.",
		"Tank finishes at minute 540 on time.":"Tank termina en el minuto 540 a tiempo.",
		"Brake is the constraint: limited processing capacity, busy 112 of 120 min.":"Brake es la restricción: capacidad de proceso limitada, ocupada 112 de 120 min.",
		"Weld: starved, waiting for input 70 of 120 min.":"Weld: sin material, esperando entrada 70 de 120 min.",
	}
	for english in samples:
		check(L.dynamic(english)==samples[english],"Spanish: %s -> %s" % [english,L.dynamic(english)])
	L.select_locale("en")
	check(L.dynamic("Tank finishes at minute 540 on time.")=="Tank finishes at minute 540 on time.","English stays the source")
