extends "res://tests/test_case.gd"

## #80 (ACC-2148): the shift plan and regional transfer panels work from the model and plain callbacks, with
## no main scene loaded. (The SCORM launch is covered the same way in scorm_tests.gd.)
const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const ShiftPlan=preload("res://game/ui/shift_plan_ui.gd")
const LayoutRoutes=preload("res://game/ui/layout_routes_ui.gd")
const DebriefBoard=preload("res://game/ui/debrief_board.gd")
const RegionalNetworkUI=preload("res://game/ui/regional_network_ui.gd")
const PipelinePage=preload("res://game/ui/pipeline_page.gd")
const Farewell=preload("res://game/ui/farewell.gd")
const RoomWorksUi=preload("res://game/ui/room_works_ui.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")

var status: String=""
var refreshed: int=0

func run() -> void:
	shift_plan()
	await regional_transfer()
	material_routes()
	projects()
	await debrief()
	await small_windows()
	if failures.is_empty(): print("PASS: panel callbacks %d checks: ACC-2148 " % checks)
	quit(0 if failures.is_empty() else 1)

## The report's text, links and open call, without a game behind them.
class Report extends RefCounted:
	var box:=Node.new()
	var buttons: Dictionary={}
	var text: String=""
	var opened: int=0
	func clear_report_links() -> void:
		buttons.clear()
		for child in box.get_children():
			box.remove_child(child)
			child.free()
	func report_link(label: String, action: Callable) -> void: buttons[label]=action
	func report_navigation_link(label: String, _reopen: Callable, action: Callable) -> void: buttons[label]=action
	func links() -> Node: return box
	func say_report(words: String) -> void: text=words
	func open_detail_report() -> void: opened+=1

func projects() -> void:
	var current: Array=[Model.new()]
	var report:=Report.new()
	ProjectPanel.show(report,func(): return current[0])
	check(report.opened==1 and report.text.contains("No projects yet"),"The projects screen reads the model it is given.")
	report.buttons["Start PDCA project"].call()
	check(current[0].s.projects.size()==1 and report.buttons.keys().any(func(label): return label.begins_with("Open 1")),"A project starts on the model and is listed.")
	report.buttons[report.buttons.keys().filter(func(label): return label.begins_with("Open 1"))[0]].call()
	report.box.get_node("change").text="A stop on the saw"
	report.buttons["Record plan"].call()
	check(report.text.begins_with("Fill in: ") and current[0].s.projects[0].steps.is_empty(),"An unfinished step is refused with its reason.")
	for entry in [["base_d","8"],["base_n","100"],["scope_n","50"],["predicted_rate","0.02"]]: report.box.get_node(entry[0]).text=entry[1]
	report.buttons["Record plan"].call()
	check(current[0].s.projects[0].steps.size()==1,"The finished step is on the model: "+report.text)
	current[0]=Model.new()
	ProjectPanel.show(report,func(): return current[0])
	check(report.text.contains("No projects yet"),"After a load the screen reads the new model.")
	report.clear_report_links()
	report.box.free()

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

## #80: the route comparison and the tile diagnosis fill a page through callbacks alone.
func material_routes() -> void:
	var branches: Array=[Model.new(),null]
	var page: Dictionary={"title":"","text":"","links":{}}
	var routes=LayoutRoutes.new(func(): return branches[0],func(): return branches[1],func(title: String): page.title=title,
		func(label: String, action: Callable): page.links[label]=action,func(text: String): page.text=text,func(event: Dictionary): page.jumped=event.cell,func(): return false)
	routes.open()
	check(page.title=="MATERIAL ROUTES" and page.text.begins_with("Save a Ghost first"),"#80: without a Ghost the page says what to do first")
	for index in 2:
		branches[index]=Model.new()
		branches[index].s.links=[{"from":[2,2],"to":[5,2]}]
	routes.open()
	check(page.text.contains("Link 1 (2, 2) to (5, 2)") and page.links.has("Show link 1 on the floor"),"#80: each link has a line and a floor link: "+page.text)
	if page.links.has("Show link 1 on the floor"): page.links["Show link 1 on the floor"].call()
	check(page.get("jumped")==[2,2],"#80: the floor link jumps to where the link starts")
	check(not routes.inspect_tile(Vector2i(0,0)) and page.title=="MATERIAL ROUTES","#80: a plain tile opens nothing")
	check(routes.inspect_tile(Vector2i(2,2)) and page.title=="FLOOR DIAGNOSIS" and page.text.begins_with("BELT OR LINK 1"),"#80: a link tile opens its diagnosis")
	page.clear()  # its links hold the routes object, which holds this page

## #80: the debrief board opens, reads whichever game is running, and goes back to the report through callbacks.
func debrief() -> void:
	var branches: Array=[Model.new(),Model.new()]
	var calls: Array[String]=[]
	var parent=Control.new()
	parent.size=Vector2(1440,900)
	root.add_child(parent)
	var board=DebriefBoard.new()
	board.setup(parent,func(): return branches[0],func(): return branches[1],func(): calls.append("cover"),func(): calls.append("report"),func(_event): calls.append("jump"),func(_text): calls.append("status"))
	await process_frame
	check(not board.visible and board.get_parent()==parent,"#80: the board joins the parent it is given and starts closed")
	branches[0]=Model.new()
	branches[0].s.workshop_guide={"notes":{"prediction":"Two on time."}}
	board.open()
	check(board.visible and calls==["cover"] and board.data.prediction=="Two on time.","#80: opening covers the report and reads the game that is running now")
	board.find_child("BoardBack",true,false).pressed.emit()
	check(not board.visible and calls==["cover","report"],"#80: Back returns to the report")
	parent.free()

func pressed(dialog: Node, text: String) -> void:
	for button in dialog.find_children("*","Button",true,false):
		if button.text==text:
			button.pressed.emit()
			return
	check(false,"#80: there is a button %s" % text)

func close_all(parent: Node) -> void:
	await process_frame
	for child in parent.get_children(): child.free()

## #80: the sales pipeline, the goodbye and the room works need a parent, the model and what to do afterwards.
func small_windows() -> void:
	var parent=Control.new()
	parent.size=Vector2(1440,900)
	root.add_child(parent)
	var said: Array=[]
	var current: Array=[Model.new()]
	PipelinePage.open(parent,func(): return current[0],func(text: String): said.append(text),func(_text): pass)
	check(said.size()==1 and parent.get_child_count()==0,"#80: without a campaign the pipeline refuses and opens nothing")
	current[0].start_business(0,1)
	PipelinePage.open(parent,func(): return current[0],Callable(),func(text: String): said.append(text))
	var first=current[0]
	var before: Dictionary=first.s.business.pipeline.duplicate(true)
	current[0]=Model.new()
	current[0].start_business(0,1)
	pressed(parent,"Find new enquiries (30m)")
	check(said.size()==1 and first.s.business.pipeline==before and current[0].s.business.pipeline==before,"#80: a page of an older game changes nothing: %s" % [said])
	await process_frame
	pressed(parent,"Find new enquiries (30m)")
	check(said.size()==2 and not said[1].is_empty() and first.s.business.pipeline==before and current[0].s.business.pipeline!=before,"#80: then it acts on the game that is running, and what it said is passed on: %s" % [said])
	await close_all(parent)
	var worker: Dictionary=current[0].s.workers[0]
	worker.departed={"minute":5,"cause":"exhaustion"}
	Farewell.show(parent,current[0],6)
	check(not parent.has_node("Farewell"),"#80: nobody who left earlier gets a second goodbye")
	Farewell.show(parent,current[0],5)
	check(parent.has_node("Farewell") and parent.get_node("Farewell").title.contains(worker.name),"#80: the goodbye names who left")
	await close_all(parent)
	current[0]=Model.new()
	current[0].s.cash=60000
	Placement.place(current[0],"r10",Vector2i(4,0))
	var ended: Array=[]
	var uid: int=int(current[0].s.site_items[0].uid)
	var dialog: AcceptDialog=RoomWorksUi.open(parent,func(): return current[0],uid,func(text: String, began: bool): ended.append([text,began]))
	pressed(dialog,"East wall out")
	pressed(dialog,"Start resize")
	check(ended.size()==1 and ended[0][1] and ended[0][0].contains("Started") and current[0].s.room_works.size()==1,"#80: the works begin on the model and the caller hears it: %s" % [ended])
	await process_frame
	parent.free()
