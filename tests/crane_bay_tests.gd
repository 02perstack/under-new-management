extends "res://tests/test_case.gd"
## G-065, chapter 3: the hall grows by a bay with a crane, heavy frames leave only through it, one lift at a time, and a
## campaign started before this keeps its hall, its steps and its way out.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const Crane=preload("res://game/sim/crane_bay.gd")
const Progress=preload("res://game/ui/campaign_progress_ui.gd")
const OrderPath=preload("res://game/ui/order_path.gd")
const L=preload("res://game/ui/localization.gd")
var game: Node

func run() -> void:
	opening()
	older_campaigns()
	odd_halls()
	one_lift_at_a_time()
	await the_screens()
	if failures.is_empty(): print("PASS: crane bay %d checks: the hall grows, heavy frames wait for the one lift, and older campaigns keep their hall." % checks)
	quit(0 if failures.is_empty() else 1)

## A working shop at the end of the shift that opens the industrial chapter.
func ready_to_open(steps: int=3) -> Model:
	var model=Model.new()
	model.start_business(1,1,true)
	if steps==0: model.s.business.chapters.erase("steps")
	else: model.s.business.chapters.steps=steps
	model.s.business.sector=1
	model.s.business.chapters.current.kind="electrical"
	model.s.business.trust=4
	model.s.business.project=1
	model.s.business.check_commissioning=false
	model.s.cash=20000.0
	model.s.supply.stock[2]=60
	model.s.minute=model.shift_start()+Model.SHIFT_LENGTH
	var first: int=model.s.business.chapters.current.first_order
	for id in range(first,mini(first+6,model.s.jobs.size())):
		model.s.jobs[id].status="Delivered"
		model.s.jobs[id].finished=mini(model.s.jobs[id].due,model.s.minute)
		model.s.completed+=1
	return model

func opened(steps: int=3) -> Model:
	var model: Model=ready_to_open(steps)
	var message: String=model.next_business_shift()
	check(message.begins_with("New shift") and int(model.s.business.sector)==2,"the industrial chapter opens: %s, sector %s" % [message,model.s.business.sector])
	return model

func opening() -> void:
	var before: Model=ready_to_open()
	var width: int=before.site_width()
	var model: Model=opened()
	check(model.site_width()==width+Crane.BAY_WIDTH,"the hall is four columns wider")
	check(model.dispatch_cell()==Vector2i(model.site_width()-1,model.receiving_cell().y) and model.valid_layout(),"the way out is at its far wall, and everybody can walk there")
	check(Crane.bay(model.s)==Rect2i(width,0,Crane.BAY_WIDTH,model.site_height()),"the bay is the new part")
	check(model.product_route(2,0,false)==[1,2],"a frame arrives cut")
	check(model.s.jobs.filter(func(job): return int(job.sector)==2).all(func(job): return Crane.heavy(model.s,job)),"every order of this chapter is heavy")
	check(Save.check_state(model.s),"the shop saves: "+Save.problem(model.s))
	check(Save.check_state(JSON.parse_string(JSON.stringify(model.s))),"and loads")
	Crane.open(model)
	check(model.site_width()==width+Crane.BAY_WIDTH,"it opens only once")
	var damaged: Dictionary=model.s.duplicate(true)
	damaged.site.crane_bay=[width,0,9,9]
	check(not Save.check_state(damaged),"a bay outside the hall is not a save of this game")
	damaged=model.s.duplicate(true)
	damaged.business.crane.free_at=-1
	check(not Save.check_state(damaged),"nor is a crane that is free before the start")

func older_campaigns() -> void:
	for steps in [0,2]:
		var width: int=ready_to_open(steps).site_width()
		var model: Model=opened(steps)
		check(model.site_width()==width and not model.s.business.has("crane") and not model.s.get("site",{}).has("dispatch"),"steps %d: the hall stays as it was" % steps)
		check(model.product_route(2,0,false)==[0,1,0,2] and Crane.lift_minutes(model.s,model.s.jobs.back())==0,"steps %d: and so do the frames" % steps)
		check(Save.check_state(model.s),"steps %d: it saves" % steps)

func odd_halls() -> void:
	var masked: Model=ready_to_open()
	Model.SitePlacement.ensure_site(masked)
	masked.s.site.mask=range(masked.site_height()).map(func(_y): return ".".repeat(masked.site_width()))
	masked.next_business_shift()
	check(masked.s.site.mask.all(func(row): return row.length()==masked.site_width()) and Save.check_state(masked.s),"a hall with a drawn outline grows too")
	var widest: Model=ready_to_open()
	Model.SitePlacement.ensure_site(widest)
	widest.s.site.width=Model.MAX_SITE_SIZE
	widest.next_business_shift()
	check(widest.site_width()==Model.MAX_SITE_SIZE and Crane.bay(widest.s).end.x==Model.MAX_SITE_SIZE and Save.check_state(widest.s),"the widest hall keeps its size and gets its crane")

func finished_order(model: Model, due: int, sector: int=2, quantity: int=1) -> Dictionary:
	var job: Dictionary=model.new_order(model.s.jobs.size(),0)
	job.merge({"name":"Test frame","sector":sector,"units":2,"due":due,"status":"Ready to dispatch","cell":[model.site_width()-3,5],"stage":8,
		"product":{"catalog_version":1,"module":0,"quantity":quantity,"revision":1}},true)
	model.s.jobs.append(job)
	return job

func one_lift_at_a_time() -> void:
	var model: Model=opened()
	for job in model.s.jobs: if job.status=="Backlog": job.status="Scheduled"; job.scenario_arrival=100000
	var start: int=model.s.minute
	var first: Dictionary=finished_order(model,start+200)
	var second: Dictionary=finished_order(model,start+201,2,2)
	var light: Dictionary=finished_order(model,start+202,0)
	model.advance_logistics()
	check(first.status=="In transit" and second.status=="Ready to dispatch","one frame hangs on the crane, the next one waits")
	var walk: int=first.dispatch_route.size()-1
	check(first.delivery_due==start+walk+Crane.LIFT_MINUTES+Model.TRANSIT_TIME,"the lift adds its minutes to the delivery")
	check(Save.check_state(model.s),"a lift in progress saves: "+Save.problem(model.s))
	check(model.reason(second)=="Passed inspection. Waiting for the crane: it lifts one order at a time and is free at minute %d." % (start+walk+Crane.LIFT_MINUTES),"the waiting order names the crane: "+model.reason(second))
	model.s.minute=start+Model.DISPATCH_INTERVAL
	model.advance_logistics()
	check(light.status=="In transit" and not light.has("lift"),"an order that needs no crane passes")
	model.s.minute=start+walk+Crane.LIFT_MINUTES-1
	model.advance_logistics()
	check(second.status=="Ready to dispatch","the crane is busy to its last minute")
	model.s.minute=start+Model.DISPATCH_INTERVAL+walk+Crane.LIFT_MINUTES
	model.advance_logistics()
	check(second.status=="In transit" and int(second.lift)==2*Crane.LIFT_MINUTES,"then the next lift starts, and two frames take twice as long")

func the_screens() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(1440,900)
	await process_frame
	game.model=opened()
	game.refresh()
	Progress.show_brief(game)
	await process_frame
	check(game.report_text.text.contains("the crane lifts them out") and game.report_text.text.contains("no safety professional has reviewed it"),"the brief explains the crane and says who has not reviewed it")
	var link: Array=game.report_links.get_children().filter(func(node): return node is Button and node.text=="Show me the crane bay")
	check(link.size()==1,"and leads to the bay")
	if link.size()==1:
		link[0].pressed.emit()
		await process_frame
		check(not game.report_panel.visible,"the floor is in view")
	var job: Dictionary=finished_order(game.model,game.model.s.minute+200)
	check(OrderPath.text(game.model,job).contains("the crane lifts it out"),"the order's story names the lift")
	TranslationServer.set_locale("es")
	var line:="Passed inspection. Waiting for the crane: it lifts one order at a time and is free at minute 30."
	check(L.dynamic(line)!=line,"Spanish: "+L.dynamic(line))
	TranslationServer.set_locale("en")
	game.queue_free()
	await process_frame
