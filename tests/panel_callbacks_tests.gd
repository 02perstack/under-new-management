extends "res://tests/test_case.gd"

## #80 (ACC-2148): the shift plan and regional transfer panels work from the model and plain callbacks, with
## no main scene loaded. (The SCORM launch is covered the same way in scorm_tests.gd.)
const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const ShiftPlan=preload("res://game/ui/shift_plan_ui.gd")
const RegionalNetworkUI=preload("res://game/ui/regional_network_ui.gd")

var status: String=""
var refreshed: int=0

func run() -> void:
	shift_plan()
	await regional_transfer()
	if failures.is_empty(): print("PASS: panel callbacks %d checks: ACC-2148 " % checks)
	quit(0 if failures.is_empty() else 1)

func shift_plan() -> void:
	var model=Model.new()
	var paused: Array[bool]=[false]
	var dialog=ShiftPlan.new()
	root.add_child(dialog)
	dialog.setup(func(): return model,func(): paused[0]=true,func(): refreshed+=1,func(text: String): status=text)
	dialog.open_plan()
	check(paused[0] and refreshed==1,"Opening the plan pauses and refreshes through the callbacks.")
	check(dialog.summary.text.contains("Cutting: 2 qualified"),"The plan reads the model it is given.")
	dialog.pickers[0].select(dialog.pickers[0].get_item_index(2))
	dialog.save_plan()
	check(model.preferred_worker(0)==1 and not status.is_empty() and refreshed==2,"Saving sets the crew plan on the model and reports it.")
	dialog.free()

func regional_transfer() -> void:
	var model=Scenario.parse(FileAccess.get_file_as_string("res://Training/live-regional-network.json")).model
	# Lambdas capture locals by value, so the current game sits in an array the test can swap.
	var current: Array=[model]
	var links: Dictionary={}
	var reopened: Array[int]=[0]
	var parent=Node.new()
	root.add_child(parent)
	var lines: Array[String]=[]
	RegionalNetworkUI.add_controls(func(): return current[0],lines,func(label: String, action: Callable): links[label]=action,
		func(text: String): status=text,func(): reopened[0]+=1,parent)
	check(lines.any(func(line): return line.contains("North District Depot")),"The receiving lines describe the depot.")
	check(links.has("Dispatch from North District Depot"),"The dispatch link goes through the link callback.")
	if not links.has("Dispatch from North District Depot"): return
	links["Dispatch from North District Depot"].call()
	await process_frame
	var dialog: ConfirmationDialog=parent.get_child(0)
	dialog.find_children("*","SpinBox",true,false)[0].value=6
	dialog.confirmed.emit()
	await process_frame
	check(model.s.regional_network.transfers.size()==1 and status.begins_with("Dispatched") and reopened[0]==1,"Confirming dispatches on the model, reports and reopens receiving.")
	# A dialog left open across a load must not dispatch on the new game.
	links["Dispatch from North District Depot"].call()
	await process_frame
	var stale: ConfirmationDialog=parent.get_child(parent.get_child_count()-1)
	current[0]=model.copy_model()
	stale.confirmed.emit()
	check(model.s.regional_network.transfers.size()==1 and current[0].s.regional_network.transfers.size()==1 and reopened[0]==1,"A dialog from an older game changes nothing.")
	parent.free()
