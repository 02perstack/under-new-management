extends "res://tests/test_case.gd"
## ACC-3055 (#21): in a new campaign game the Production routing page sets up the product's revisions, the player
## creates a new revision in a dialog and releases it, and each work order shows the revision it is built to.

const L=preload("res://game/ui/localization.gd")
const Items=preload("res://game/sim/item_master.gd")
const Save=preload("res://game/sim/save_validation.gd")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func press(game, prefix: String) -> bool:
	for node in game.report_links.find_children("*","Button",true,false):
		if not node.is_queued_for_deletion() and node.text.begins_with(prefix):
			node.pressed.emit()
			return true
	return false

func dialog(game) -> ConfirmationDialog:
	for node in game.find_children("*","ConfirmationDialog",true,false):
		if node.visible and not node.is_queued_for_deletion(): return node
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	game.model.start_business(1)
	var surface=game.production_surface
	check(not surface.has_definition(),"a new campaign game starts without a production definition")
	surface.open()
	await settle()
	check(press(game,"Set up revisions for "),"the routing page offers to set up revisions")
	await settle()
	check(surface.has_definition(),"setting up gives the game a production definition")
	if not surface.has_definition():
		finish()
		return
	var item: Dictionary=surface.definition().items.filter(func(entry): return entry.kind=="manufactured")[0]
	var first: int=int(item.default_revision)
	var order: Dictionary=surface.release(item.id,2)
	check(not order.has("error") and int(order.revision)==first,"the first work order is built to the first revision: "+str(order.get("error","")))
	surface.show_page()
	await settle()
	check(press(game,"New revision of "),"the routing page offers a new revision")
	await settle()
	var form: ConfirmationDialog=dialog(game)
	check(form!=null,"the new revision dialog opens")
	if form==null:
		finish()
		return
	var yield_box: SpinBox=form.find_child("yield_percent",true,false)
	var mass_box: SpinBox=form.find_child("mass_kg",true,false)
	var height_box: SpinBox=form.find_child("dim_2",true,false)
	var bill_box: SpinBox=form.find_child("bom_0",true,false)
	check(yield_box!=null and mass_box!=null and height_box!=null and bill_box!=null and form.find_child("route",true,false)!=null and form.find_child("make_default",true,false)!=null,"the dialog has yield, size, mass, bill, route and default fields")
	yield_box.value=90
	mass_box.value=50
	height_box.value=70
	bill_box.value=3
	form.get_ok_button().pressed.emit()
	await settle()
	check(int(item.default_revision)==first+1,"the new revision is the default for new work orders")
	var record: Dictionary=Items.revision(item,first+1)
	check(int(record.get("yield_percent",0))==90 and int(record.get("mass_kg",0))==50 and int(record.dims_cm[2])==70 and int(record.bom[0].qty)==3,"yield, mass, size and bill quantity are the ones entered: "+str(record))
	check(int(Items.revision(item,first).yield_percent)==100,"the earlier revision is unchanged")
	check(surface.definition().get("changes",[]).size()==1,"making it the default records an engineering change, so its first release is readiness-checked")
	var second: Dictionary=surface.release(item.id,2)
	check(not second.has("error") and int(second.get("revision",0))==first+1,"the next work order is built to the new revision: "+str(second.get("error","")))
	surface.show_page()
	var page: String=game.report_text.text
	check(page.contains("approved rev %d; future orders use rev %d" % [first,first+1]),"the earlier work order shows it is still built to its revision: "+page)
	check(page.contains("2 pcs · approved rev %d ·" % (first+1)),"the new work order shows the new revision: "+page)
	check(Save.check_state(JSON.parse_string(JSON.stringify(game.model.s))),"the game saves with both revisions")
	# Not made the default: the revision exists and new work orders stay where they were.
	check(surface.new_revision(item.id,{},false).begins_with("Saved") and int(item.default_revision)==first+1,"a revision can be saved without making it the default")
	var count: int=item.revisions.size()
	check(not surface.new_revision(item.id,{"yield_percent":0},true).begins_with("Saved") and item.revisions.size()==count,"an invalid revision is refused and nothing is added")
	await draw_operations(game,surface,item)
	L.select_locale("es")
	surface.show_page()
	check(press(game,"Nueva revisión de "),"the action is in Spanish")
	await settle()
	dialog(game).queue_free()
	await settle()
	check(press(game,"Dibujar las operaciones de "),"drawing the operations is in Spanish")
	await settle()
	var spanish: ConfirmationDialog=dialog(game)
	check(spanish.find_child("Effect",true,false).text.begins_with("Una pieza: ") and spanish.find_children("*","Label",true,false).any(func(node): return node.text.begins_with("Enlaza lo que")),"the builder explains itself in Spanish")
	spanish.queue_free()
	await settle()
	L.select_locale("en")
	# The business changes what it sells: the configurator opens the drawing of the new product beside the old one.
	game.model.set_product_plan(8,1)
	var known: int=surface.definition().items.size()
	game.product_panel.open()
	game.product_panel.find_child("DrawOperations",true,false).pressed.emit()
	await settle()
	form=dialog(game)
	check(form!=null and form.title.contains("Powder-coated finish") and surface.definition().items.size()==known+1,"the configurator draws the product being sold: "+(form.title if form!=null else ""))
	check(form!=null and form.find_child("Effect",true,false).text.contains("machine on the floor yet"),"a missing machine is named before saving")
	if form!=null: form.queue_free()
	check(Save.check_state(JSON.parse_string(JSON.stringify(game.model.s))),"the game saves with both products")
	await settle()
	# Set up before any machine is bought: machines added afterwards must count.
	game.model.start_business(1)
	var floor_machines: Array=game.model.s.stations.duplicate(true)
	game.model.s.stations.clear()
	game.model.s.erase("production_definition")
	surface.setup_revisions()
	check(surface.has_definition() and surface.definition().machines.is_empty() and not floor_machines.is_empty(),"revisions are set up on an empty floor")
	game.model.s.stations.assign(floor_machines)
	item=surface.definition().items.filter(func(entry): return entry.kind=="manufactured")[0]
	surface.new_revision(item.id,{"mass_kg":50},true)
	surface.show_page()
	check(not game.report_text.text.contains("no machine is tooled"),"the change readiness counts machines bought after setup")
	var later: Dictionary=surface.release(item.id,2)
	check(not later.has("error"),"a changed revision releases on machines bought after setup: "+str(later.get("error","")))
	check(Save.check_state(JSON.parse_string(JSON.stringify(game.model.s))),"the game saves with the added machines")
	finish()

## #989: the player draws the order of operations of their own product; new work orders run it, released ones do not.
func draw_operations(game, surface, item: Dictionary) -> void:
	surface.show_page()
	await settle()
	var before: int=int(item.default_revision)
	var old: Dictionary=surface.Routes.find_route(surface.definition(),str(Items.revision(item,before).route))
	var ids: Array=old.ops.map(func(op): return op.id)
	check(ids.size()>=3,"the product has operations to arrange: "+str(ids))
	check(press(game,"Draw the operations of "),"the routing page offers to draw the operations")
	await settle()
	var form: ConfirmationDialog=dialog(game)
	var builder=form.find_child("Operations",true,false)
	var effect: Label=form.find_child("Effect",true,false)
	check(builder.get_parent().size.y>=200 and builder.drawing.size.y>=40 and Rect2(Vector2.ZERO,Vector2(form.size)).encloses(builder.get_parent().get_global_rect()),"the drawing is on screen inside the dialog: %s in %s" % [builder.get_parent().get_global_rect(),form.size])
	check(builder.links==surface.Routes.links(old),"the drawing opens on the route in use: "+str(builder.links))
	form.get_ok_button().pressed.emit()
	check(form.visible and effect.text=="That is the order you already use." and int(item.default_revision)==before,"an unchanged drawing is refused and stays open")
	var routes: int=surface.definition().routes.size()
	var check_id: String=str(old.ops.filter(func(op): return op.get("check",false))[0].id)
	builder.links=[[check_id,ids[0]]]
	builder.refresh()
	form.get_ok_button().pressed.emit()
	check(form.visible and effect.text.contains("has to come after it") and surface.definition().routes.size()==routes,"an inspection cannot come before the work it checks: "+effect.text)
	# The first two operations side by side, both before the third; the rest as it was.
	builder.links=[]
	for link in [[ids[0],ids[2]],[ids[1],ids[2]]]: builder.link(link[0],link[1])
	for index in range(3,ids.size()): builder.link(ids[index-1],ids[index])
	var chain: Dictionary=surface.Routes.redrawn(old,surface.Routes.links(old)+[[ids[0],ids[2]]])
	check(chain.ops[2].predecessors==[ids[1]],"a link the others already imply is left out: "+str(chain.ops[2].predecessors))
	var now: Dictionary=surface.Routes.span(old)
	var next: Dictionary=surface.Routes.span(surface.Routes.redrawn(old,builder.links))
	check(next.work==now.work and next.earliest<now.earliest and effect.text.contains("%dm at the soonest" % next.earliest),"side by side is the same work, finished sooner: "+effect.text)
	form.get_ok_button().pressed.emit()
	await settle()
	var saved: int=int(item.revisions.back().revision)
	check(saved>before and int(item.default_revision)==saved and dialog(game)==null,"the drawing is saved as the revision new orders use")
	var made: Dictionary=surface.Routes.find_route(surface.definition(),str(Items.revision(item,saved).route))
	check(made.ops[1].predecessors==[] and made.ops[2].predecessors==[ids[0],ids[1]],"the operations follow the drawing: "+str(made.ops.map(func(op): return op.predecessors)))
	check(surface.Routes.links(surface.Routes.find_route(surface.definition(),str(old.id))).size()==ids.size()-1,"the old route is untouched")
	check(game.report_text.text.contains("operations run in a new order"),"the page says what the revision changed")
	var order: Dictionary=surface.release(item.id,1)
	check(not order.has("error"),"an order is released to the drawing: "+str(order.get("error","")))
	if not order.has("error"):
		check(surface.Routes.ready_ops(surface.order_route(order),{})==[ids[0],ids[1]],"both first operations are open at once: "+str(surface.Routes.ready_ops(surface.order_route(order),{})))
	check(Save.check_state(JSON.parse_string(JSON.stringify(game.model.s))),"the game saves with the drawn route")
	await edit_operations(game,surface,item,ids)

func tool(form: Node, text: String) -> Button:
	for node in form.find_children("*","Button",true,false):
		if node.text.begins_with(text) and not node.is_queued_for_deletion(): return node
	return null

## #989: the player adds an operation of their own; only that one can be taken out again, and customer orders of the
## next shift run what was drawn while the orders already on the floor keep their route.
func edit_operations(game, surface, item: Dictionary, ids: Array) -> void:
	surface.show_page()
	await settle()
	check(press(game,"Draw the operations of "),"the drawing opens again")
	await settle()
	var form: ConfirmationDialog=dialog(game)
	var builder=form.find_child("Operations",true,false)
	var effect: Label=form.find_child("Effect",true,false)
	check(tool(form,"Take out")==null,"an operation the customer pays for cannot be taken out")
	tool(form,"Add operation").pressed.emit()
	await settle()
	check(builder.names.values().count("Inspection 2")==1 and builder.from_pick.item_count==ids.size()+1,"the added check is a box to link: "+str(builder.names))
	check([ids[0],"added-1"] in builder.links and [ids[1],"added-1"] in builder.links and ["added-1",ids[2]] in builder.links,"it goes in before the last inspection: "+str(builder.links))
	check(effect.text.contains("Cutting → Assembly → Inspection → Inspection"),"the dialog says what customer orders will do: "+effect.text)
	tool(form,"Take out Inspection 2").pressed.emit()
	await settle()
	check(builder.from_pick.item_count==ids.size() and [ids[0],ids[2]] in builder.links and tool(form,"Take out")==null,"taking it out joins what was either side: "+str(builder.links))
	form.find_child("NewOperation",true,false).select(1)
	tool(form,"Add operation").pressed.emit()
	builder.links=builder.links.filter(func(l): return l[0]!="added-1")
	for id in [ids[0],ids[1]]: builder.link(id,ids[2])
	form.get_ok_button().pressed.emit()
	check(form.visible and effect.text.begins_with("Nothing checks Assembly"),"work that nothing checks is refused: "+effect.text)
	builder.link("added-1",ids[2])
	var before: Array=game.model.s.jobs.map(func(job): return job.route)
	form.get_ok_button().pressed.emit()
	await settle()
	check(dialog(game)==null and game.report_text.text.contains("adds Assembly"),"the page says the revision adds an operation")
	check(game.model.s.jobs.map(func(job): return job.route)==before,"orders already on the floor keep their route")
	check(game.model.product_route(int(game.model.s.business.sector),int(game.model.s.business.product_plan.module),false)==[0,1,1,2],"the next shift's customer orders run the drawing: "+str(game.model.product_route(0,0,false)))
	check(Save.check_state(JSON.parse_string(JSON.stringify(game.model.s))),"the game saves with the added operation")

func finish() -> void:
	print("Revision editor: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: revision editor")
	quit(1 if not failures.is_empty() else 0)
