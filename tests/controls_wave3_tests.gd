extends "res://tests/test_case.gd"
## Wave 3 controls, headless against the real game scene:
## ACC-520 (#227) Build is complete by mouse: a right click rotates the machine being placed or moved, Ctrl+drag
##         copies a machine (the blueprint follows the pointer, releasing pastes at the normal price) and
##         a drag released on its origin cancels without cost.
## ACC-521 (#228) clicking again, or Shift+click, steps forward or back through objects stacked on one tile and
##         the floor badge names which one of how many is selected.
## ACC-522 (#221) hover tips of the Run button and the wall buttons end with the key the player has bound.
## ACC-523 (#222) a new alert raises one notification with a jump link to its cause; it does not repeat while open,
##         is kept in the alert inbox after it clears or is dismissed, and the inbox filters by state and category.

const SitePlacement=preload("res://game/sim/site_placement.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const L=preload("res://game/ui/localization.gd")

var proved: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.reset_shift(false)
	game.shell.enter_session()
	await settle()
	await mouse_build(game)
	await stacked_badge(game)
	await shortcut_tips(game)
	await notifications(game)
	root.remove_child(game)
	game.queue_free()
	await settle()
	L.select_locale("en")
	if failures.is_empty(): print("PASS: "+"; ".join(proved))
	else: for failure in failures: printerr("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)

func key(code: int, shift: bool=false) -> InputEventKey:
	var event:=InputEventKey.new()
	event.physical_keycode=code as Key
	event.pressed=true
	event.shift_pressed=shift
	return event

func screen(game, cell: Vector2i) -> Vector2: return game.floor_camera.iso(Vector2(cell))

func click(game, position: Vector2, pressed: bool, button: int=MOUSE_BUTTON_LEFT, ctrl: bool=false, shift: bool=false) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=button as MouseButton
	event.pressed=pressed
	event.position=position
	event.ctrl_pressed=ctrl
	event.shift_pressed=shift
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
	game._gui_input(event)

func motion(game, position: Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=position
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	game._gui_input(event)

func ok_cell(model, kind: int, avoid: Vector2i=Vector2i(-1,-1)) -> Vector2i:
	for y in model.site_height():
		for x in model.site_width():
			var preview: Dictionary=SitePlacement.machine_preview(model,kind,Vector2i(x,y),0,Vector2i.ONE,-1)
			if preview.ok and preview.connectivity.ok and Vector2i(x,y)!=avoid: return Vector2i(x,y)
	return Vector2i(-1,-1)

# ---------------------------------------------------------------- ACC-520

func mouse_build(game) -> void:
	var model=game.model
	model.s.cash=50000
	game.set_build_mode(true)
	await settle()
	var start: Vector2i=model.cell_vec(model.s.stations[0].cell)
	var target: Vector2i=ok_cell(model,model.s.stations[0].kind)
	check(target.x>=0,"a free tile exists for the mouse build")
	# Rotate by right click while a machine is being moved.
	click(game,screen(game,start),true)
	motion(game,screen(game,target))
	check(game.moving,"dragging picks the machine up")
	var before: int=game.placement_rotation
	click(game,screen(game,target),true,MOUSE_BUTTON_RIGHT)
	check(game.placement_rotation==(before+1)%4,"a right click rotates the machine being moved")
	click(game,screen(game,target),false)
	# Ctrl+drag copies.
	game.placement_tool.cancel_tool()
	game.selected_station=-1
	var stations: int=model.s.stations.size()
	var cash: float=model.s.cash
	start=model.cell_vec(model.s.stations[1].cell)
	var spot: Vector2i=ok_cell(model,model.s.stations[1].kind,start)
	click(game,screen(game,start),true,MOUSE_BUTTON_LEFT,true)
	motion(game,screen(game,spot))
	check(not game.pending_paste.is_empty() and game.floor_camera.dragging,"Ctrl+drag lifts a copy that follows the pointer")
	check(model.s.stations.size()==stations,"the preview adds nothing yet")
	click(game,screen(game,spot),false)
	check(model.s.stations.size()==stations+1 and model.s.cash<cash,"releasing pastes the copy and charges its price (%d to %d machines)" % [stations,model.s.stations.size()])
	check(game.pending_paste.is_empty(),"the copy tool ends after one paste")
	# A copy dropped back on its own tile cancels.
	var machines: int=model.s.stations.size()
	click(game,screen(game,start),true,MOUSE_BUTTON_LEFT,true)
	motion(game,screen(game,spot+Vector2i(0,1)))
	click(game,screen(game,start),false)
	check(model.s.stations.size()==machines and game.pending_paste.is_empty() and game.status.text==L.t("Copy cancelled. Nothing was placed."),"a copy dropped on its origin cancels: "+game.status.text)
	# Right click with no tool does nothing.
	# An idle right click may turn the next placement; it must not place, pay or start a paste.
	var floor_before: int=model.s.stations.size()
	var cash_before=model.s.cash
	click(game,screen(game,start),true,MOUSE_BUTTON_RIGHT)
	check(model.s.stations.size()==floor_before and model.s.cash==cash_before and game.pending_paste.is_empty(),"idle right click is harmless")
	game.set_build_mode(false)
	proved.append("ACC-520 right click rotates, Ctrl+drag copies and pastes, a drag back cancels")

# ---------------------------------------------------------------- ACC-521

func stacked_badge(game) -> void:
	var model=game.model
	var cell: Vector2i=model.cell_vec(model.s.stations[0].cell)
	model.s.workers[0].cell=[cell.x,cell.y]
	model.s.workers[0].path=[]
	var camera=game.floor_camera
	camera.pick_cell=Vector2i(-1,-1)
	check(camera.stack_chip().is_empty(),"no badge before anything is picked")
	camera.activate_floor_tile(cell)
	var chip: Dictionary=camera.stack_chip()
	check(chip.get("count",0)==2 and chip.get("nth",-1)==0 and chip.text.begins_with("1 / 2"),"the badge says 1 of 2: %s" % chip)
	camera.activate_floor_tile(cell)
	check(camera.stack_chip().get("nth",-1)==1 and camera.stack_chip().text.begins_with("2 / 2"),"clicking again moves the badge to 2 of 2")
	camera.pick_backwards=true
	camera.activate_floor_tile(cell)
	camera.pick_backwards=false
	check(camera.stack_chip().get("nth",-1)==0,"Shift+click steps back to the machine")
	camera._unhandled_key_input(key(KEY_C,true))
	check(camera.stack_chip().get("nth",-1)==1,"Shift+C steps back too (wraps to the person)")
	game.queue_redraw()
	await settle()
	game.select_worker(-1)
	game.selected_station=-1
	check(camera.stack_chip().is_empty(),"the badge goes when nothing is selected")
	proved.append("ACC-521 stacked objects cycle both ways and a floor badge names the selected one of N")

# ---------------------------------------------------------------- ACC-522

func shortcut_tips(game) -> void:
	game.refresh()
	var run_tip: String=game.play_button.tooltip_text
	check(run_tip.ends_with("(%s)" % OS.get_keycode_string(game.shell.shortcut("run"))) or run_tip.contains("["+OS.get_keycode_string(game.shell.shortcut("run"))+"]"),"Run names its key: "+run_tip)
	var wall: Button=game.hud.wall_buttons[0]
	check(wall.tooltip_text.ends_with("(%s)" % OS.get_keycode_string(game.shell.shortcut("walls"))),"wall buttons name the walls key: "+wall.tooltip_text)
	game.shell.settings.set_value("controls","walls",KEY_K)
	game.refresh()
	game.refresh()
	check(wall.tooltip_text.ends_with("(K)") and not wall.tooltip_text.contains("(W)"),"a remapped key replaces the hint without stacking: "+wall.tooltip_text)
	game.shell.settings.erase_section_key("controls","walls")
	game.refresh()
	check(wall.tooltip_text.ends_with("(W)"),"the default key returns: "+wall.tooltip_text)
	proved.append("ACC-522 Run and wall tooltips end with the bound key and follow a remap")

# ---------------------------------------------------------------- ACC-523

func notifications(game) -> void:
	var model=game.model
	var inbox=game.alert_inbox
	game.set_build_mode(false)
	model.s.stations[0].broken=true
	model.s.stations[0].service_left=0
	game.refresh()
	await settle()
	var raised: Array=inbox.toasts()
	check(raised.size()>=1 and inbox.stack!=null and inbox.stack.visible,"a stoppage raises a notification in the corner stack")
	var count: int=inbox.inbox.size()
	game.refresh()
	game.refresh()
	check(inbox.inbox.size()==count,"an alert that stays open is not repeated (%d entries)" % count)
	var machine: Dictionary=raised.filter(func(entry): return entry.entity=="machine").front()
	var link: Button=inbox.stack.get_child(0).get_child(0).get_child(0)
	check(link.text.contains(L.dynamic(str(machine.name))) or link.text.begins_with("! "),"the notification links to its cause: "+link.text)
	game.pan=Vector2(500,500)
	game.selected_station=-1
	link.pressed.emit()
	await settle()
	check(game.report_panel.visible and game.selected_station==int(machine.index),"the link opens the machine's investigation card and selects it")
	var cell: Vector2i=model.cell_vec(model.s.stations[int(machine.index)].cell)
	check(game.floor_camera.iso(Vector2(cell)).distance_to(Vector2(720,490))<2.0,"the link centres the floor on the cause")
	check(not machine.toast,"a followed notification leaves the stack")
	# It clears: kept in the inbox as resolved.
	game.report_panel.hide()
	model.s.stations[0].broken=false
	game.refresh()
	check(not machine.open,"a cleared alert is marked resolved")
	inbox.filter="Resolved"
	check(inbox.filtered().has(machine) and not inbox.filtered().any(func(entry): return entry.open),"the Resolved filter lists it and no open alert")
	inbox.filter="Open"
	check(not inbox.filtered().has(machine),"the Open filter hides it")
	inbox.filter="Equipment"
	check(inbox.filtered().all(func(entry): return entry.category=="Equipment"),"a category filter keeps one category")
	inbox.filter="All"
	inbox.open_inbox()
	await settle()
	check(game.report_text.text.contains(L.t("All")) and game.report_links.get_children().any(func(node): return node is Button and node.name=="InboxFilterResolved"),"the inbox view shows its filters")
	# It returns: one entry, with a count.
	model.s.stations[0].broken=true
	game.refresh()
	check(machine.open and machine.count==2 and inbox.inbox.filter(func(entry): return entry.key==machine.key).size()==1,"a returning alert reopens its entry with a count")
	inbox.dismiss(machine)
	check(machine.open and not inbox.toasts().has(machine) and inbox.inbox.has(machine),"dismissing hides the toast but keeps it in the inbox")
	model.s.stations[0].broken=false
	game.refresh()
	# ACC-4843: orders with the same trouble share one pop-up.
	inbox.inbox.clear()
	for index in [1,5,6]: inbox.inbox.append({"key":"risk%d" % index,"category":"Delivery","entity":"order","index":index,"issue":"At risk","name":"Guard panel","count":1,"open":true,"toast":true})
	inbox.inbox.append({"key":"stop","category":"Equipment","entity":"machine","index":0,"issue":"Breakdown","name":"Cutting","count":1,"open":true,"toast":true})
	game.report_panel.hide()
	inbox.rebuild()
	check(inbox.stack.get_child_count()==2,"three orders at risk and a stopped machine are two pop-ups, not %d" % inbox.stack.get_child_count())
	var many: Node=inbox.stack.get_child(1).get_child(0)
	check(many.get_child(0).text=="! At risk ×3\n#02 · #06 · #07","one pop-up names every order: "+many.get_child(0).text)
	many.get_child(1).pressed.emit()
	check(inbox.toasts().size()==1 and inbox.inbox.size()==4,"closing it closes all three and keeps them in the inbox")
	inbox.inbox.clear()
	game.refresh()
	game.report_panel.hide()
	proved.append("ACC-523 alerts raise one jump-linked notification, are kept in a filtered inbox and do not repeat")
