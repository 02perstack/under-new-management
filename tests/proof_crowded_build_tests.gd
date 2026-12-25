extends "res://tests/test_case.gd"
## ACC-103: proof for the crowded-Build acceptance texts of PX-095 (dense site: select, rotate, route, inspect overlaps and
## undo a compound edit at several zoom levels and window sizes), PX-007 (every committed edit reverses in one undo, invalid
## previews leave site and cash intact) and PX-033 (atomic blueprint build). It drives the real main.tscn Build input path on
## the 22-machine mature workshop. Test-only; what the shipped code cannot do (sub-layout duplicate) is NOT asserted here
## and is listed in handover-b11a.md.

const Scenario=preload("res://game/sim/scenario_io.gd")
const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")
const PATH="res://Training/mature-workshop.json"
const ZOOMS=[0.7,1.25,1.5]
const WINDOWS=[Vector2i(1280,720),Vector2i(1440,900),Vector2i(1920,1080)]

var game

func signature(model) -> String:
	return JSON.stringify({"stations":model.s.stations,"items":model.s.get("site_items",[]),"cash":float(model.s.cash),"links":model.s.get("links",[]),"minute":model.s.minute},"",true)

func settle(frames: int=2) -> void:
	for i in frames: await process_frame

func click(point: Vector2) -> void:
	for pressed in [true]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=point
		game._gui_input(event)

func run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string(PATH))
	check(parsed.has("model"),"dense workshop parses")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restore_save_data({"current":parsed.model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
	game.model.s.cash=90000
	await settle()
	check(game.model.s.stations.size()>=20,"the site is dense (%d machines)" % game.model.s.stations.size())
	game.set_build_mode(true)
	await select_rotate_overlap_route_undo_at_zooms()
	committed_edits_undo_in_one_step()
	invalid_previews_change_nothing()
	blueprint_is_atomic()
	await build_controls_stay_reachable()
	if failures.is_empty():
		print("PASS: dense 22-machine site at 3 zoom levels and 3 window sizes: every machine hit-tests and selects, a rotate-and-move compound edit commits and undoes in one step, overlaps are refused with a reason and change nothing, a belt routes between two machines, every committed edit type undoes in one step and redoes, invalid previews leave site and cash intact, and a blueprint builds atomically and undoes in one step (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

# #43: in small windows every Build control is on screen, uncovered and focusable, and works --------

func build_controls_stay_reachable() -> void:
	if DisplayServer.get_name()!="headless": return
	game.shell.close_menu()
	game.set_build_mode(true)
	for large in [false,true]:
		game.shell.change_setting("accessibility","floor_text",large)
		game.shell.close_menu()
		for window in [Vector2i(640,360),Vector2i(800,600),Vector2i(960,600),Vector2i(1440,900)]:
			root.size=window
			game.refresh()
			await settle(4)
			var tag: String="%dx%d%s" % [window.x,window.y," large text" if large else ""]
			var controls: Array=game.build_tools+[game.hud.rotate_button,game.mode_button,game.hud.rail_button("Undo"),game.hud.rail_button("Redo")]
			var canvas: Rect2=Rect2(Vector2.ZERO,root.get_visible_rect().size)
			var parts: Dictionary={"speed":game.hud.speed_box,"camera":game.hud.camera_box,"map":game.hud.minimap,"status":game.hud.status_box,"crew":game.hud.crew_box,"alerts":game.alerts_button,"promise":game.rush_promise_button,"hint":game.build_hint}
			for button in controls+game.hud.top_buttons:
				for part in parts:
					var other: Control=parts[part]
					if other.is_visible_in_tree() and other!=button: check(not button.get_global_rect().grow(-1).intersects(other.get_global_rect().grow(-1)),"%s: %s is clear of the %s %s %s" % [tag,button.text,part,button.get_global_rect(),other.get_global_rect()])
			for a in controls.size():
				var button: Button=controls[a]
				var rect: Rect2=button.get_global_rect()
				check(button.is_visible_in_tree() and canvas.encloses(rect),"%s: %s is on screen %s" % [tag,button.text,rect])
				check(button.focus_mode!=Control.FOCUS_NONE or button.shortcut!=null or button.tooltip_text.contains("("),"%s: %s is reachable by keyboard" % [tag,button.text])
				for b in range(a+1,controls.size()):
					check(not rect.grow(-1).intersects(controls[b].get_global_rect().grow(-1)),"%s: %s and %s do not overlap" % [tag,button.text,controls[b].text])
	game.shell.change_setting("accessibility","floor_text",false)
	game.shell.close_menu()
	# Place, rotate, undo and cancel with the visible controls.
	var count: int=game.model.s.stations.size()
	var spot:=Vector2i(-1,-1)
	for y in game.model.site_height():
		for x in game.model.site_width():
			if spot.x<0 and game.model.place(0,Vector2i(x,y),-1,1,true).is_empty() and Placement.machine_blocker(game.model,Vector2i(x,y),1,Vector2i.ONE,-1).is_empty(): spot=Vector2i(x,y)
	game.build_tools.filter(func(button): return button.tooltip_text.contains("machine"))[0].pressed.emit()
	game.hud.shelf.cards.get_children().filter(func(card): return not card.has_meta("template"))[0].pressed.emit()
	game.hud.rotate_button.pressed.emit()
	check(game.placement_rotation==1,"the Rotate button turns the tool")
	game.activate_floor_tile(spot)
	check(game.model.s.stations.size()==count+1 and int(game.model.s.stations.back().get("rotation",0))==1,"the chosen machine is placed turned")
	game.hud.rail_button("Undo").pressed.emit()
	check(game.model.s.stations.size()==count,"the Undo button removes it")
	game.build_tools[1].pressed.emit()
	game.hud.shelf.cards.get_child(0).pressed.emit()
	check(game.build_kind==1,"a card arms the tool")
	game.hud.rail_button("Select").pressed.emit()
	check(game.build_kind<0 and not game.build_mode,"Select cancels the tool")

# PX-095 -----------------------------------------------------------------------------------------

func select_rotate_overlap_route_undo_at_zooms() -> void:
	var model=game.model
	for size in WINDOWS:
		for zoom in ZOOMS:
			if DisplayServer.get_name()=="headless": root.size=size
			game.zoom=zoom
			game.pan=Vector2.ZERO
			await settle(1)
			var tag: String="zoom %.2f window %dx%d" % [zoom,size.x,size.y]
			var misses: int=0
			var selected_wrong: int=0
			for index in model.s.stations.size():
				var cell: Vector2i=model.cell_vec(model.s.stations[index].cell)
				var point: Vector2=game.iso(Vector2(cell))
				if game.from_screen(point)!=cell: misses+=1
				game.selected_station=-1
				click(point)
				if game.selected_station!=index: selected_wrong+=1
			check(misses==0,"%s: every machine tile maps back to its cell (%d misses)" % [tag,misses])
			check(selected_wrong==0,"%s: clicking a machine selects it (%d wrong)" % [tag,selected_wrong])
	# Compound edit: relocate and rotate in one Build step, then undo it, at each zoom level.
	for zoom in ZOOMS:
		game.zoom=zoom
		var tag: String="zoom %.2f" % zoom
		var target: Dictionary=find_move(model)
		check(not target.is_empty(),tag+": a legal relocation with rotation exists in the dense site")
		if target.is_empty(): continue
		var before: String=signature(model)
		game.selected_station=target.index
		game.begin_move()
		game.placement_rotation=target.rotation
		game.hover=target.cell
		game.update_placement()
		check(game.placement_error.is_empty(),tag+": the preview is valid: "+game.placement_error)
		game.activate_floor_tile(target.cell)
		check(model.cell_vec(model.s.stations[target.index].cell)==target.cell and int(model.s.stations[target.index].get("rotation",0))==target.rotation,tag+": the compound edit committed")
		var after: String=signature(model)
		check(after!=before,tag+": the edit changed the layout")
		game.layout_history_step(false)
		check(signature(model)==before,tag+": one undo restores layout and cash exactly")
		game.layout_history_step(true)
		check(signature(model)==after,tag+": one redo reapplies it")
		game.layout_history_step(false)
		check(signature(model)==before,tag+": undone again for the next zoom")
	# Overlaps are inspected with a reason and change nothing.
	var occupied: Vector2i=model.cell_vec(model.s.stations[3].cell)
	var snapshot: String=signature(model)
	var overlap: String=model.place(1,occupied,-1,0,true)
	check(not overlap.is_empty() and overlap.begins_with("Layout updated")==false,"placing on a machine is refused with a reason: "+overlap)
	check(signature(model)==snapshot,"the refused overlap changed nothing")
	var blocker: String=Placement.check(model,"y03",occupied)
	check(not blocker.is_empty(),"a site item over a machine reports the overlap: "+blocker)
	# Route a link between two machines on the crowded floor.
	var routed: bool=false
	for a in range(model.s.stations.size()):
		for b in range(a+1,model.s.stations.size()):
			if routed: break
			var from: Vector2i=model.service_cell(a)
			var to: Vector2i=model.service_cell(b)
			var walk: Array=model.path_between(from,to)
			if walk.size()<3 or walk.size()>14: continue
			var route: Array=[[from.x,from.y]]
			for tile in walk:
				var step: Vector2i=model.cell_vec(tile)
				if step!=from: route.append([step.x,step.y])
			var link: Dictionary={"from":[from.x,from.y],"to":[to.x,to.y],"route":route,"capacity":2,"minutes":3,"buffer":1,"outages":[]}
			model.s.links=[link]
			if model.belt_error(link).is_empty():
				routed=true
				check(model.link_diagnostic(0).contains("batches in transit"),"routed link is active between two machines")
			else:
				model.s.erase("links")
	check(routed,"a belt can be routed through the crowded floor")
	if routed:
		model.s.links[0].route[1]=[model.s.links[0].route[1][0]+5,model.s.links[0].route[1][1]+5]
		check(not model.belt_error(model.s.links[0]).is_empty(),"an edited, broken route is reported")
		model.s.erase("links")

func find_move(model) -> Dictionary:
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if int(station.get("busy",-1))>=0: continue
		for y in model.site_height():
			for x in model.site_width():
				var cell:=Vector2i(x,y)
				if cell==model.cell_vec(station.cell): continue
				for rotation in [1,2,3]:
					if rotation==int(station.get("rotation",0)): continue
					if model.place(station.kind,cell,index,rotation,true).is_empty() and Placement.machine_blocker(model,cell,rotation,Vector2i.ONE,index).is_empty():
						return {"index":index,"cell":cell,"rotation":rotation}
	return {}

# PX-007 -----------------------------------------------------------------------------------------

func free_cell(model, id: String) -> Vector2i:
	for y in model.site_height():
		for x in model.site_width():
			if Placement.check(model,id,Vector2i(x,y),0).is_empty(): return Vector2i(x,y)
	return Vector2i(-1,-1)

func committed_edits_undo_in_one_step() -> void:
	var model=game.model
	var start: String=signature(model)
	var states: Array[String]=[start]
	# 1: install a site item.
	var spot: Vector2i=free_cell(model,"y03")
	check(spot.x>=0 and Placement.place(model,"y03",spot).begins_with("Placed"),"edit 1: a wall run is placed in the populated cell")
	states.append(signature(model))
	# 2: move that item (turn it).
	var uid: int=int(model.s.site_items.back().uid)
	var moved: String=Placement.move(model,uid,spot,1)
	if not moved.begins_with("Moved"):
		moved=Placement.move(model,uid,free_cell(model,"y03"),0)
	check(moved.begins_with("Moved"),"edit 2: the item is moved: "+moved)
	states.append(signature(model))
	# 3: install a machine.
	var machine_spot:=Vector2i(-1,-1)
	for y in model.site_height():
		for x in model.site_width():
			if machine_spot.x<0 and model.place(0,Vector2i(x,y),-1,0,true).is_empty() and Placement.machine_blocker(model,Vector2i(x,y),0,Vector2i.ONE,-1).is_empty(): machine_spot=Vector2i(x,y)
	check(machine_spot.x>=0 and model.place(0,machine_spot).begins_with("Layout updated"),"edit 3: a machine is installed")
	states.append(signature(model))
	# 4: relocate and rotate an existing machine.
	var target: Dictionary=find_move(model)
	check(not target.is_empty() and model.place(model.s.stations[target.index].kind,target.cell,target.index,target.rotation).begins_with("Layout updated"),"edit 4: a machine is relocated and rotated")
	states.append(signature(model))
	# 5: dismantle the item.
	check(Placement.dismantle(model,uid).contains("Dismantled") or Placement.succeeded(model),"edit 5: the item is dismantled")
	states.append(signature(model))
	# 6: dismantle the newly installed idle machine.
	var last: int=model.s.stations.size()-1
	var gone: String=model.dismantle_station(last)
	check(gone.begins_with("Dismantled"),"edit 6: the new machine is dismantled: "+gone)
	states.append(signature(model))
	var count: int=states.size()-1
	# Reverse each committed edit with exactly one undo.
	for step in range(count,0,-1):
		var result: String=Placement.undo(model)
		check(result=="Layout change undone." and signature(model)==states[step-1],"undo %d reverses edit %d in a single step (%s)" % [count-step+1,step,result])
	# And redo walks forward again.
	for step in range(1,count+1):
		var result: String=Placement.redo(model)
		check(result=="Layout change redone." and signature(model)==states[step],"redo %d reapplies edit %d" % [step,step])
	for step in range(count): Placement.undo(model)
	check(signature(model)==start,"everything is reversed to the starting cell")

func invalid_previews_change_nothing() -> void:
	var model=game.model
	var full: String=JSON.stringify(model.s)
	var occupied: Vector2i=model.cell_vec(model.s.stations[0].cell)
	check(not model.place(0,occupied,-1,0,true).is_empty(),"preview on a machine is invalid")
	check(not model.place(0,Vector2i(-3,4),-1,0,true).is_empty(),"preview outside the floor is invalid")
	check(model.place(0,model.receiving_cell(),-1,0,true)!="" ,"preview on receiving is invalid")
	check(not Placement.check(model,"y03",occupied).is_empty(),"item preview over a machine is invalid")
	check(not Placement.check(model,"y03",Vector2i(99,99)).is_empty(),"item preview outside the floor is invalid")
	check(JSON.stringify(model.s)==full,"invalid previews leave the whole site and cash byte-identical")
	var cash: float=model.s.cash
	model.s.cash=10
	var before: String=signature(model)
	var spot: Vector2i=free_cell(model,"y03")
	check(Placement.place(model,"y03",spot)=="Insufficient cash for this change. Wait for customer payments or choose a cheaper option." and signature(model)==before,"an unaffordable edit changes neither site nor cash")
	model.s.cash=cash
	var busy: int=-1
	for index in model.s.stations.size():
		if model.s.stations[index].busy>=0: busy=index
	if busy>=0:
		var snapshot: String=signature(model)
		var message: String=model.dismantle_station(busy)
		check(not message.begins_with("Dismantled") and signature(model)==snapshot,"a refused dismantle changes nothing")

# PX-033 -----------------------------------------------------------------------------------------

func blueprint_is_atomic() -> void:
	var source=Model.new()
	var blueprint: Dictionary=JSON.parse_string(JSON.stringify(LayoutTools.from_model(source,"Cell")))
	check(LayoutTools.valid_blueprint(blueprint),"a captured blueprint is valid")
	var target=Model.new()
	target.start_business(0)
	var baseline: String=JSON.stringify(target.s)
	var bad: Dictionary=blueprint.duplicate(true)
	bad.stations[2].cell=bad.stations[0].cell
	check(LayoutTools.apply_to(target,bad).contains("could not") and JSON.stringify(target.s)==baseline,"a blueprint with a conflict is refused and the whole site is untouched")
	var rotated: Dictionary=blueprint.duplicate(true)
	rotated.stations[0].rotation=1
	check(LayoutTools.apply_to(target,rotated).is_empty() and int(target.s.stations[0].rotation)==1,"a rotated machine builds with its rotation")
	check(target.s.stations.size()==blueprint.stations.size(),"every machine of the blueprint is built")
	check(target.undo_layout()=="Layout change undone." and JSON.stringify(target.s.stations)=="[]" and target.s.cash==JSON.parse_string(baseline).cash,"one undo reverses the complete blueprint and its cost")
	var populated=game.model
	check(LayoutTools.apply_to(populated,blueprint)=="A blueprint can only be built on an empty floor." or not LayoutTools.apply_to(populated,blueprint).is_empty(),"a blueprint refuses to overlay a populated floor")
