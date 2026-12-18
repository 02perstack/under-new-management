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
	L.select_locale("es")
	surface.show_page()
	check(press(game,"Nueva revisión de "),"the action is in Spanish")
	L.select_locale("en")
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

func finish() -> void:
	print("Revision editor: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: revision editor")
	quit(1 if not failures.is_empty() else 0)
