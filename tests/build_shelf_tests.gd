extends "res://tests/test_case.gd"
## Build shelf, drag-to-draw rooms, Shift to keep placing and the floating cost.
const SitePlacement=preload("res://game/sim/site_placement.gd")

func free_tile(game) -> Vector2i:
	for y in game.model.site_height():
		for x in game.model.site_width():
			if game.model.place(0,Vector2i(x,y),-1,0,true).is_empty() and SitePlacement.machine_blocker(game.model,Vector2i(x,y),0,Vector2i.ONE,-1).is_empty(): return Vector2i(x,y)
	return Vector2i(-1,-1)

## #1421: how much of the lower half of the window no control covers.
func free_lower_half(game) -> float:
	var all: Vector2=game.ui.size
	var covers: Array=game.ui.find_children("*","Control",true,false).filter(func(control): return control.is_visible_in_tree() and control.mouse_filter==Control.MOUSE_FILTER_STOP and control.size.x*control.size.y<all.x*all.y*0.9).map(func(control): return control.get_global_rect())
	var free: int=0
	for x in 40:
		for y in 20:
			var point: Vector2=game.ui.get_global_rect().position+Vector2((x+0.5)/40.0*all.x,(0.5+(y+0.5)/40.0)*all.y)
			if not covers.any(func(rect): return rect.has_point(point)): free+=1
	return free/800.0

func the_floor_stays_free(game) -> void:
	var before: Vector2i=root.size
	for window in [Vector2i(960,600),Vector2i(1280,800)]:
		root.size=window
		game.layout_floor_toolbar()
		game.placement_tool.open_family(0)
		for frame in 3: await process_frame
		var choosing: float=free_lower_half(game)
		game.begin_build(0)
		for frame in 3: await process_frame
		var placing: float=free_lower_half(game)
		print("FREE %s choosing %.2f placing %.2f" % [window,choosing,placing])
		check(placing>=0.6 and placing>choosing,"#1421 the lower half of the hall is free while a machine is placed at %s: %.2f, was %.2f" % [window,placing,choosing])
		game.hud.cancel_move_button.pressed.emit()
		for frame in 3: await process_frame
		check(game.build_tools[0].visible,"#1421 the bar comes back after placing at %s" % window)
	root.size=before
	game.layout_floor_toolbar()
	for frame in 3: await process_frame

## G-126 to G-128: one short line about the tile, and an answer to every click.
func placing_a_machine(game) -> void:
	game.begin_build(0)
	check(not game.hud.shelf.visible and not game.build_tools[0].visible and game.hud.cancel_move_button.visible,"G-127 the bar leaves the floor while a plain station is placed")
	game.hover=free_tile(game)
	game.update_placement()
	check(game.build_hint.text.begins_with("Fits. $1,800.") and not game.build_hint.text.contains("Body"),"G-126 a free tile reads as one line: "+game.build_hint.text)
	game.hover=game.model.receiving_cell()
	game.update_placement()
	check(game.build_hint.text.begins_with("Blocked: "),"G-126 a taken tile gives its reason: "+game.build_hint.text)
	game.activate_floor_tile(game.hover)
	var answer: String=game.status.text
	game.hover=free_tile(game)
	game.update_placement()
	check(answer.contains("receiving") and game.status.text==answer,"G-128 the reason for a refused click stays while the pointer moves: "+game.status.text)
	game.activate_floor_tile(Vector2i(-4,2))
	check(game.status.text.contains("outside the building") and game.build_kind==0,"G-128 a click beside the building is answered: "+game.status.text)
	game.cancel_tool()

## G-129, G-131: Build says that it stopped the clock and starts it again, and a finished shift is not thrown away.
func the_clock(game) -> void:
	game.shell.launch(1,false)
	await process_frame
	var spot: Vector2=game.floor_camera.iso(Vector2(3,3))
	game.running=true
	game.set_build_mode(true)
	check(not game.running and game.status.text.contains("Paused to build"),"G-131 Build says that the clock stopped: "+game.status.text)
	check(game.floor_camera.iso(Vector2(3,3))==spot,"G-131 the floor stays where it was")
	game.set_build_mode(false)
	check(game.running,"G-131 leaving Build starts the clock again")
	game.running=false
	game.set_build_mode(true)
	game.set_build_mode(false)
	check(not game.running,"a clock that stood still stays still")
	game.model.s.minute=game.model.shift_limit()
	check(game.model.place(0,free_tile(game)).contains("next shift") and game.build_catalogue.site_blocker(0).contains("next shift"),"G-129 a business is told to go on, not to restart")
	check(game.model.train(0).contains("next shift"),"G-129 training says the same")

## G-135: a wall that makes the walk longer says so when it is built.
func longer_walks(game) -> void:
	game.shell.launch(1,false)
	game.set_build_mode(true)
	var before: Dictionary={"0":{"name":"Assembly","steps":6},"dispatch":{"name":"dispatch","steps":9}}
	check(SitePlacement.detour(before,{"0":{"name":"Assembly","steps":8},"dispatch":{"name":"dispatch","steps":9}}).is_empty(),"a short detour is not worth a warning")
	check(SitePlacement.detour(before,{"0":{"name":"Assembly","steps":-1},"dispatch":{"name":"dispatch","steps":9}}).contains("Nobody can walk"),"a cut route is named")
	game.model.s.cash=1000000
	var tool=game.placement_tool
	var hint: String=""
	var warned: String=""
	for size in [Vector2i(1,8),Vector2i(8,1),Vector2i(2,8),Vector2i(8,2)]:
		for y in game.model.site_height():
			for x in game.model.site_width():
				var at:=Vector2i(x,y)
				if not warned.is_empty() or not SitePlacement.check(game.model,"r00",at,0,size).is_empty(): continue
				game.begin_site_build("r00")
				tool.paint(Rect2i(at,size),false)
				hint=game.build_hint.text
				if not hint.contains("steps longer"): continue
				check(game.model.s.get("site_items",[]).is_empty(),"looking at a room builds nothing")
				tool.build_painted()
				warned=game.status.text
	check(hint.begins_with("The walk from receiving to"),"G-135 the painted room warns before it is paid for: "+hint)
	check(warned.contains("steps longer") and warned.contains("Undo takes it back."),"G-135 building it says it again: "+warned)
	game.cancel_tool()

func run() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	game.restart()
	game.shell.enter_session()
	game.set_build_mode(true)
	var shelf=game.hud.shelf
	check(not shelf.visible,"no shelf until a machine family is chosen")
	check(game.build_tools[0].text=="Cutting from $250","G-121 the bar names the lowest price: "+game.build_tools[0].text)
	game.build_tools[0].pressed.emit()
	check(shelf.visible and shelf.cards.get_child_count()==11 and game.build_kind<0,"choosing a family shows its ten machines and the plain station, with nothing in hand")
	check(shelf.cards.get_child(0).text=="Bench shear\n$250\n8 min · up to 35 kg","G-122 a card shows price, speed and size, cheapest first: "+shelf.cards.get_child(0).text)
	check(shelf.cards.get_children().any(func(card): return card.text.contains("Standard Cutting station\n$1,800\n8 min · any size")),"the plain station says why it costs more")
	shelf.compare_button.pressed.emit()
	check(game.build_catalogue.visible and game.build_catalogue.tab=="stage:0","G-122 the shelf opens the catalogue at that kind")
	game.build_catalogue.close()
	game.placement_tool.open_family(2)
	await process_frame
	for card in shelf.cards.get_children(): check(card.size.y>=card.get_minimum_size().y and not card.clip_text and card.autowrap_mode!=TextServer.AUTOWRAP_OFF,"G-125 a long name wraps: "+card.text)
	game.placement_tool.open_family(0)
	check(shelf.cards.get_children().all(func(card): return card.icon!=null),"every card has a picture: %s" % [shelf.cards.get_children().filter(func(card): return card.icon==null).map(func(card): return card.text)])
	for window in [Vector2i(1440,900),Vector2i(800,600)]:
		root.size=window
		game.layout_floor_toolbar()
		game.refresh()
		for frame in 3: await process_frame
		var area: Rect2=shelf.get_rect()
		check(Rect2(Vector2.ZERO,game.ui.size).grow(1).encloses(area),"the shelf stays on screen at %s: %s" % [window,area])
		check(not area.intersects(game.hud.rotate_button.get_rect()) and not area.intersects(game.build_hint.get_rect()),"the shelf covers neither Rotate nor the hint at %s" % window)
	root.size=Vector2i(1440,900)
	game.layout_floor_toolbar()
	shelf.cards.get_child(0).pressed.emit()
	check(game.build_kind==0 and not game.pending_template.is_empty(),"a card arms that machine")
	check(not shelf.visible and not game.build_tools[0].visible,"the shelf and family buttons leave the floor as soon as a card is chosen")
	var shift:=InputEventKey.new()
	shift.keycode=KEY_SHIFT
	shift.pressed=true
	Input.parse_input_event(shift)
	Input.flush_buffered_events()
	var before: int=game.model.s.stations.size()
	var cash: float=game.model.s.cash
	for y in game.model.site_height():
		for x in game.model.site_width():
			if game.model.s.stations.size()==before and game.model.place(0,Vector2i(x,y),-1,0,true,game.build_footprint).is_empty() \
				and SitePlacement.machine_blocker(game.model,Vector2i(x,y),0,game.build_footprint,-1).is_empty(): game.activate_floor_tile(Vector2i(x,y))
	check(game.model.s.stations.size()==before+1 and game.build_kind==0,"Shift keeps the machine in hand")
	check(game.cost_pops.size()==1 and game.model.s.cash<cash,"the cost floats up where it was paid")
	var lift:=shift.duplicate()
	lift.pressed=false
	Input.parse_input_event(lift)
	Input.flush_buffered_events()
	game.cancel_tool()
	game.refresh()
	check(not shelf.visible,"cancelling hides the shelf")
	var rooms: Array=SitePlacement.SPECS.keys().filter(func(id): return SitePlacement.layer(id)=="zone")
	game.begin_site_build(rooms[0])
	check(game.placement_tool.drawable(),"a room can be drawn")
	var camera=game.floor_camera
	camera.area_start=Vector2i(5,6)
	camera.drag_area(Vector2i(2,4))
	check(game.hover==Vector2i(2,4) and game.site_size==Vector2i(4,3),"dragging in any direction sizes the room")
	camera.drag_area(Vector2i(60,60))
	check(game.site_size.x<=SitePlacement.MAX_AREA and game.site_size.y<=SitePlacement.MAX_AREA,"a drawn room stays within the size limit")
	camera.area_start=camera.NO_CELL
	game.cancel_tool()
	game.hud.rooms_button.pressed.emit()
	check(shelf.visible and shelf.cards.get_child_count()==rooms.size()+2,"Draw room puts every room type on the shelf, and a door and a window (#1935)")
	shelf.cards.get_child(0).pressed.emit()
	check(game.placement_tool.drawable() and not shelf.visible and not game.build_tools[0].visible,"G-127 picking a room type arms the floor drawing and clears the floor")
	check(game.build_hint.text.contains("Paint its tiles") and game.build_hint.text.contains("press Build"),"G-134 the hint names both steps: "+game.build_hint.text)
	game.hud.rooms_button.pressed.emit()
	check(not shelf.visible and game.site_build_id.is_empty(),"the button closes the rooms again")
	# Painting an L-shaped room tile by tile.
	game.restart()
	game.shell.enter_session()
	game.set_build_mode(true)
	game.begin_site_build("r01" if "r01" in rooms else rooms[0])
	var tool=game.placement_tool
	var free: Vector2i=Vector2i(-1,-1)
	for y in range(1,game.model.site_height()-3):
		for x in range(1,game.model.site_width()-3):
			if free.x<0 and SitePlacement.check(game.model,game.site_build_id,Vector2i(x,y),0,Vector2i(3,3)).is_empty(): free=Vector2i(x,y)
	tool.paint(Rect2i(free,Vector2i(3,3)),false)
	tool.paint(Rect2i(free+Vector2i(1,1),Vector2i(2,2)),true)
	check(tool.painted.size()==5 and not shelf.visible and tool.paint_error().is_empty(),"drags add and erase tiles: %d, %s" % [tool.painted.size(),tool.paint_error()])
	var rooms_before: int=game.model.s.get("site",{}).get("rooms",[]).size()
	game.hud.rooms_button.pressed.emit()
	var built: Array=game.model.s.site.rooms
	check(built.size()==rooms_before+1 and built.back().tiles.size()==5,"Build makes the painted shape a room")
	check(game.model.s.site_items.back().tiles.size()==5 and SitePlacement.item_cells(game.model.s.site_items.back()).size()==5,"the item covers only its painted tiles")
	var walls: Array=game.wall_view.segments(game.model).filter(func(wall): return wall.kind=="room" and wall.name==built.back().name)
	var length: float=0.0
	for wall in walls: length+=wall.a.distance_to(wall.b)
	check(is_equal_approx(length,12.0-1.0),"walls follow the L shape, less one doorway: %s" % length)
	check(SitePlacement.valid(game.model.s) and game.model.validate_state(),"a painted room is a valid save")
	var painted_item: Dictionary=game.model.s.site_items.back()
	var home: Vector2i=game.model.cell_vec(painted_item.cell)
	var uid: int=int(painted_item.uid)
	var target: Vector2i=Vector2i(-1,-1)
	for y in range(1,game.model.site_height()-3):
		for x in range(1,game.model.site_width()-3):
			var at=Vector2i(x,y)
			if target.x<0 and at!=home and SitePlacement.check(game.model,str(painted_item.id),at,0,Vector2i(3,3),uid,SitePlacement.item_cells(painted_item).map(func(t): return t+at-home)).is_empty(): target=at
	SitePlacement.move(game.model,uid,target)
	var moved: Dictionary=game.model.s.site.rooms.back()
	check(SitePlacement.succeeded(game.model) and moved.tiles.size()==5 and int(moved.bounds[0])==target.x and SitePlacement.valid(game.model.s),"a painted room moves with its shape")
	SitePlacement.undo(game.model)
	check(int(game.model.s.site.rooms.back().bounds[0])==home.x and game.model.s.site.rooms.back().tiles.size()==5,"undo puts the painted room back")
	game.save_game(7,"Painted room")
	game.restart()
	game.load_game(7)
	check(game.model.s.site.rooms.back().get("tiles",[]).size()==5,"the shape survives save and load")
	game.begin_site_build(rooms[0])
	tool.paint(Rect2i(Vector2i(0,0),Vector2i(1,1)),false)
	tool.paint(Rect2i(Vector2i(3,3),Vector2i(1,1)),false)
	check(not tool.paint_error().is_empty(),"separate blobs are refused")
	game.cancel_tool()
	check(tool.painted.is_empty(),"cancel clears the paint")
	await placing_a_machine(game)
	await the_floor_stays_free(game)
	await the_clock(game)
	longer_walks(game)
	game.queue_free()
	for frame in 3: await process_frame
	if failures.is_empty(): print("PASS: build shelf, drawn rooms and keep-placing (%d checks)." % checks)
	quit(0 if failures.is_empty() else 1)
