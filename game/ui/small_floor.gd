extends RefCounted
## #1702: an empty room, four machines and one order, before any lesson. The player builds, presses Run and sees what
## happens; the result leads to the first lesson. It keeps nothing: no autosave, no record and no score.
const L=preload("res://game/ui/localization.gd")
const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const NAME="Design a small floor"
const ROUTE=[0,3,1,2] # Cutting, Forming, Assembly, Inspection
## Set by trying layouts (tests/small_floor_tests.gd): machines in the far corners miss it, a short path makes it.
const DUE=80

static func on(model) -> bool: return model!=null and model.s.get("workplace",{}).get("small_floor",false)

static func source() -> Dictionary:
	var plan: Dictionary=JSON.parse_string(Scenario.template())
	plan.merge({"name":NAME,"cash":10000,"stock":[2,0,0],
		"site":{"width":12,"height":8,"receiving":[0,4],"dispatch":[11,4],"mask":range(8).map(func(_row): return "............")},
		"stations":[{"kind":0,"x":3,"y":3},{"kind":1,"x":6,"y":3},{"kind":2,"x":9,"y":3}], # a scenario file needs three; start() clears the room
		"workers":[{"name":"Mara","skills":[0,3],"x":1,"y":6,"hourly_wage":30},{"name":"Ren","skills":[1,2],"x":2,"y":6,"hourly_wage":30}],
		"orders":[{"name":"Panel batch","material":0,"units":2,"due":DUE,"price":820,"setup":0,"route":ROUTE}]},true)
	return plan

static func start(game) -> void:
	var error: String=game.start_workplace_case(JSON.stringify(source()))
	if not error.is_empty(): return game.refuse(error)
	var model=game.model
	model.s.workplace.small_floor=true
	model.s.stations.clear()
	game.ghost=null
	game.opening_shift=model.s.duplicate(true)
	game.set_build_mode(true)
	game.set_status(prompt(game))

## The steps of the order that no machine on the floor can do.
static func missing(model) -> Array:
	return ROUTE.filter(func(kind): return not model.s.stations.any(func(station): return int(station.kind)==kind))

static func prompt(game) -> String:
	var left: Array=missing(game.model)
	if not left.is_empty(): return L.f("Place a machine for: %s.",[", ".join(left.map(func(kind): return L.t(Model.TYPES[kind])))])
	return L.t("Watch the floor. Pause any time to plan." if game.running else "Press Run to start the shift clock.")

static func over(model) -> bool:
	return on(model) and (model.s.jobs[0].status=="Delivered" or model.shift_ended())

## What happened, in facts: why it took that long is for the player to find out.
static func result(model) -> String:
	var job: Dictionary=model.s.jobs[0]
	var gap: int=int(job.due)-int(job.finished)
	var lines: Array=[L.t("The order did not reach the customer before the shift ended.")]
	if job.status=="Delivered": lines=[L.f("Delivered at %s, on time with %s to spare.",[model.clock_at(int(job.finished)),L.duration(gap)]) if gap>=0 else L.f("Delivered at %s, %s late.",[model.clock_at(int(job.finished)),L.duration(-gap)])]
	lines.append(L.f("The machines worked for %s. The crew walked %d tiles.",[L.duration(model.s.stations.reduce(func(sum,station): return sum+int(station.worked),0)),int(model.s.travel)]))
	return "\n".join(lines)

static func show_result(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("YOUR FLOOR")
	game.report_text.text=result(game.model)
	game.session_panels.pin_report_action(game.report_link(L.t("Next: start your first shift"),game.shell.start_guide))
	game.report_link(L.t("Build it again"),start.bind(game)).name="BuildAgain"
	game.report_link(L.t("All lessons"),func():
		game.report_panel.hide()
		game.shell.open_title()
		game.shell.open_door("Learn"))
	game.open_detail_report()
