extends "res://tests/test_case.gd"
## Build shelf, drag-to-draw rooms, Shift to keep placing and the floating cost.
const SitePlacement=preload("res://game/sim/site_placement.gd")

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
	game.begin_build(0)
	check(shelf.visible and shelf.cards.get_child_count()==10,"choosing a family shows its ten machines")
	check(shelf.cards.get_children().all(func(card): return card.icon!=null),"every card has a picture")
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
	check(shelf.visible and shelf.cards.get_child_count()==rooms.size(),"Draw room puts every room type on the shelf")
	shelf.cards.get_child(0).pressed.emit()
	check(game.placement_tool.drawable() and shelf.visible,"picking a room type arms the floor drawing")
	game.hud.rooms_button.pressed.emit()
	check(not shelf.visible and game.site_build_id.is_empty(),"the button closes the rooms again")
	game.queue_free()
	for frame in 3: await process_frame
	if failures.is_empty(): print("PASS: build shelf, drawn rooms and keep-placing (%d checks)." % checks)
	quit(0 if failures.is_empty() else 1)
