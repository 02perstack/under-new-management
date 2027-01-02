extends "res://tests/test_case.gd"

## #1898, ACC-6503: several machines, people and area tiles are selected, moved, turned, copied and removed as one step,
## with the mouse, with single clicks and with the keyboard; what blocks a group is named and nothing changes then.
## #1910, ACC-6506: the running floor has the same actions with the same keys, at the prices of a running floor.
const Editor=preload("res://game/planner/site_editor.gd")
const Builder=preload("res://game/ui/builder_actions.gd")
const Group=preload("res://game/planner/plan_group.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")
const L=preload("res://game/ui/localization.gd")

var editor: Editor
var source: TextEdit

func plan() -> Dictionary: return JSON.parse_string(source.text)

func chosen() -> Array: return editor.grid.selected.items

func at(kind: String, index: int) -> Vector2i:
	var item: Dictionary=plan()[kind][index]
	return Vector2i(int(item.x),int(item.y))

func tile(point: Array) -> Vector2i: return Vector2i(int(point[0]),int(point[1]))

func button(id: String) -> Button: return editor.details.find_child(id+"Picked",true,false)

func press_tile(cell: Vector2i) -> void: editor.grid.tile_at(cell).pressed.emit()

func screen(cell: Vector2i) -> Vector2: return editor.grid.get_global_transform_with_canvas()*editor.grid.iso(Vector2(cell))

## A real mouse, through the window: down on one tile, over the others, up on the last.
func drag(cells: Array, shift: bool=false) -> void:
	for index in cells.size():
		var move=InputEventMouseMotion.new()
		move.position=screen(cells[index])
		move.global_position=move.position
		move.button_mask=MOUSE_BUTTON_MASK_LEFT if index>0 else 0
		root.push_input(move)
		for down in [true,false]:
			if index!=(0 if down else cells.size()-1): continue
			var event=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
			event.position=move.position
			event.global_position=move.position
			event.pressed=down
			event.shift_pressed=shift
			root.push_input(event)
	await process_frame

func key(code: int, control: bool=false, shift: bool=false) -> void:
	var event=InputEventKey.new()
	event.keycode=code
	event.ctrl_pressed=control
	event.shift_pressed=shift
	event.pressed=true
	root.push_input(event)
	if code!=KEY_ENTER or shift: return
	var up=event.duplicate() # a button answers when the key comes up
	up.pressed=false
	root.push_input(up)

## Three machines with a drawn belt between the first two, a person at the first one's work tile, and an area.
func fresh() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.dispatch=[11,8]
	draft.site.zones={"storage":[[1,5],[2,5]],"aisle":[[6,8]]}
	draft.site.aisle_rules=[{"tile":[6,8],"direction":"east","width":2}]
	draft.stations=[{"kind":0,"x":2,"y":1},{"kind":1,"x":5,"y":1},{"kind":2,"x":9,"y":7}]
	draft.workers[0].merge({"x":2,"y":2},true)
	draft.links=[{"from":[2,2],"to":[5,2],"route":[[2,2],[3,2],[4,2],[5,2]],"buffer":2,"minutes":1,"capacity":1},{"from":[5,2],"to":[9,8],"minutes":2,"capacity":1}]
	editor.open_plan(JSON.stringify(draft,"\t"))
	editor.use_tool("pick")
	check(Scenario.parse(source.text).has("model"),"The plan of this test starts: %s" % Scenario.parse(source.text).get("error",""))

## #2202
func selecting() -> void:
	fresh()
	await drag([Vector2i(0,0),Vector2i(3,2),Vector2i(5,3)])
	check(chosen()==[["stations",0],["stations",1],["workers",0]],"A box selects the machines and the people in it: %s" % [chosen()])
	check(editor.details.get_child(0).text=="Selected: 3" and "Mara" in editor.details.get_child(1).text and "Cutting" in editor.details.get_child(1).text,"The panel names them.")
	await drag([Vector2i(1,4),Vector2i(2,6)])
	check(chosen()==[["zones",Vector2i(1,5)],["zones",Vector2i(2,5)]],"A box selects area tiles: %s" % [chosen()])
	await drag([Vector2i(9,7)])
	check(chosen()==[["stations",2]],"A click selects one thing.")
	await drag([Vector2i(5,1)],true)
	await drag([Vector2i(1,5)],true)
	check(chosen()==[["stations",2],["stations",1],["zones",Vector2i(1,5)],["zones",Vector2i(2,5)]],"Shift adds a machine, and a whole area: %s" % [chosen()])
	await drag([Vector2i(1,5)],true)
	check(chosen()==[["stations",2],["stations",1]],"Shift takes it out again.")
	await drag([Vector2i(5,1)])
	check(chosen()==[["stations",1]],"A click on one of a group selects only that one.")
	editor.grid.tile_at(Vector2i(2,1)).grab_focus()
	key(KEY_ENTER,false,true)
	check(chosen()==[["stations",1],["stations",0]],"Shift and Enter add the tile that the keyboard is on: %s" % [chosen()])
	editor.pick([])
	button("Box").pressed.emit()
	press_tile(Vector2i(5,3))
	check(editor.feedback.text.contains("opposite") and chosen().is_empty(),"The first corner waits for the second.")
	press_tile(Vector2i(0,0))
	check(chosen().size()==3 and editor.choosing.is_empty(),"Two single clicks make the same box.")
	button("Box").pressed.emit()
	await drag([Vector2i(5,3)])
	await drag([Vector2i(0,0)])
	check(chosen().size()==3,"Also with the mouse.")
	editor.pick([])
	button("Add").pressed.emit()
	for cell in [Vector2i(2,1),Vector2i(9,7),Vector2i(6,8)]: await drag([cell])
	check(chosen()==[["stations",0],["stations",2],["zones",Vector2i(6,8)]],"Select several adds one thing with each click.")
	check(button("Add").button_pressed,"The button shows that it is on.")
	button("Add").pressed.emit()
	check(editor.choosing.is_empty() and chosen().size()==3,"Pressed again it ends, and the selection stays.")

## #2203: all of it moves as one step, and belts and starting places go along.
func changing() -> void:
	fresh()
	var before: String=source.text
	var steps: int=editor.undo_drafts.size()
	editor.select([["stations",0],["stations",1],["zones",Vector2i(6,8)]])
	await drag([Vector2i(2,1),Vector2i(3,2)])
	check(at("stations",0)==Vector2i(3,2) and at("stations",1)==Vector2i(6,2) and at("stations",2)==Vector2i(9,7),"Dragging one of the group moves all of it.")
	check(at("workers",0)==Vector2i(3,3),"Who starts at the machine goes with it: %s" % at("workers",0))
	var links: Array=plan().links
	check(tile(links[0].from)==Vector2i(3,3) and tile(links[0].to)==Vector2i(6,3) and links[0].route.map(tile)==[Vector2i(3,3),Vector2i(4,3),Vector2i(5,3),Vector2i(6,3)],"The belt between them keeps its drawn way: %s" % [links[0]])
	check(tile(links[1].from)==Vector2i(6,3) and tile(links[1].to)==Vector2i(9,8),"A belt to a machine that stays keeps that end.")
	check(plan().site.zones.aisle.map(tile)==[Vector2i(7,9)] and tile(plan().site.aisle_rules[0].tile)==Vector2i(7,9) and plan().site.aisle_rules[0].direction=="east","The area moves with its rule: %s" % [plan().site.get("aisle_rules")])
	check(Scenario.parse(source.text).has("model"),"The plan still starts: %s" % Scenario.parse(source.text).get("error",""))
	check(editor.undo_drafts.size()==steps+1,"That was one step.")
	key(KEY_Z,true)
	check(source.text==before,"One undo brings everything back.")
	editor.select([["stations",0],["stations",1]])
	key(KEY_R)
	check(at("stations",0)==Vector2i(2,1) and at("stations",1)==Vector2i(2,4) and int(plan().stations[1].rotation)==1,"A group turns to the right as one piece: %s" % [plan().stations])
	links=plan().links
	check(links[0].route.map(tile)==[Vector2i(1,1),Vector2i(1,2),Vector2i(1,3),Vector2i(1,4)] and tile(links[1].from)==Vector2i(1,4),"The belt turns with them: %s" % [links])
	for turn in 3: key(KEY_R)
	check(at("stations",1)==Vector2i(5,1) and int(plan().stations[1].rotation)==0 and plan().links[0].route.map(tile)==[Vector2i(2,2),Vector2i(3,2),Vector2i(4,2),Vector2i(5,2)],"Four turns end where they began.")
	editor.open_plan(before)
	editor.select([["stations",1]])
	button("Move").pressed.emit()
	press_tile(Vector2i(6,4))
	check(tile(plan().links[0].to)==Vector2i(6,5) and not plan().links[0].has("route") and editor.feedback.text.contains("drawn way: 1"),"A belt that no longer fits becomes a handoff, and the page says so: "+editor.feedback.text)
	check(Scenario.parse(source.text).has("model"),"That plan starts too: %s" % Scenario.parse(source.text).get("error",""))
	editor.open_plan(before)
	editor.select([["stations",0],["stations",1],["workers",1],["zones",Vector2i(1,5)]])
	steps=editor.undo_drafts.size()
	button("Copy").pressed.emit()
	check(editor.grid.ghost.group.items.size()==4 and editor.ghost_problem(Vector2i(1,1)).contains("already"),"The copy is in the hand, and its preview says where it does not fit: "+editor.ghost_problem(Vector2i(1,1)))
	editor.open_plan(before)
	editor.select([["stations",0],["stations",1],["zones",Vector2i(6,8)]])
	steps=editor.undo_drafts.size()
	key(KEY_C,true)
	press_tile(Vector2i(2,1))
	check(source.text==before,"Nothing is placed where it does not fit.")
	var spot: Vector2i=free_spot()
	press_tile(spot)
	check(plan().stations.size()==5 and plan().links.size()==3 and plan().site.zones.aisle.size()==2 and editor.undo_drafts.size()==steps+1,"A group is copied with its belt and its area in one step: "+editor.feedback.text)
	check(chosen().size()==3 and chosen()[0]==["stations",3],"The copy is selected.")
	key(KEY_Z,true)
	check(source.text==before,"One undo takes the whole copy away.")
	editor.use_tool("pick")
	editor.select([["stations",0],["workers",1],["workers",3],["zones",Vector2i(1,5)]])
	key(KEY_DELETE)
	check(plan().stations.size()==2 and plan().workers.map(func(worker): return worker.name)==["Mara","Ren"] and plan().site.zones.storage.map(tile)==[Vector2i(2,5)] and plan().links.size()==1,"Everything selected goes away, with the belt of the machine.")
	key(KEY_Z,true)
	check(source.text==before,"One undo brings everything back.")

func free_spot() -> Vector2i:
	for index in editor.grid.get_child_count():
		var cell=Vector2i(index%editor.grid.columns,int(index/float(editor.grid.columns)))
		if editor.ghost_problem(cell).is_empty(): return cell
	return Vector2i(-1,-1)

## #2204: all of them or none, and the one that does not fit has its name in the answer.
func refusing() -> void:
	fresh()
	var before: String=source.text
	editor.select([["stations",0],["stations",1]])
	editor.move_picked(Vector2i(4,6))
	check(source.text==before and editor.feedback.text.contains("Assembly") and editor.feedback.text.contains("Inspection already stands there"),"The thing that does not fit and the thing in its way are named: "+editor.feedback.text)
	editor.move_picked(Vector2i(0,-2))
	check(source.text==before and editor.feedback.text.contains("Cutting: It does not fit there"),"So is one that leaves the floor: "+editor.feedback.text)
	editor.move_picked(Vector2i(3,0))
	check(at("stations",0)==Vector2i(5,1) and at("stations",1)==Vector2i(8,1),"Things of the group do not block each other: "+editor.feedback.text)
	editor.open_plan(before)
	editor.select([["zones",Vector2i(1,5)],["zones",Vector2i(2,5)]])
	editor.move_picked(Vector2i(4,3))
	check(source.text==before and editor.feedback.text.contains("Another area"),"An area never covers another: "+editor.feedback.text)
	editor.select([["workers",0],["workers",1],["workers",2],["workers",3]])
	key(KEY_DELETE)
	check(source.text==before and editor.feedback.text.contains("at least one person"),"Somebody stays.")
	var draft: Dictionary=plan()
	draft.safety_incidents=[{"station":1}]
	editor.open_plan(JSON.stringify(draft,"\t"))
	before=source.text
	editor.select([["stations",0],["stations",1]])
	key(KEY_DELETE)
	check(source.text==before and editor.feedback.text.contains("Assembly") and editor.feedback.text.contains("safety incidents"),"A machine that cannot go is named, and the others stay: "+editor.feedback.text)

## #2205: each action of the list has a button and a key, and nothing needs a drag.
func buttons() -> void:
	fresh()
	var before: String=source.text
	editor.select([["stations",0],["stations",1]])
	for action in Builder.ON_SELECTION+["add","box"]:
		var found: Button=button(action.capitalize())
		check(found!=null and found.text==Builder.ACTIONS[action].text and found.focus_mode==Control.FOCUS_ALL and not found.tooltip_text.is_empty(),"%s has a button that names its key." % action)
	var keys: Array=Builder.ACTIONS.values().map(func(row): return [row.key,row.get("control",false)])
	check(range(keys.size()).all(func(index): return keys.count(keys[index])==1),"No two actions share a key.")
	button("Turn").pressed.emit()
	check(at("stations",1)==Vector2i(2,4),"Turn")
	editor.open_plan(before)
	editor.select([["stations",0],["stations",1]])
	button("Move").pressed.emit()
	check(editor.moving and editor.ghost_problem(Vector2i(3,2)).is_empty(),"Move shows where the group would stand.")
	var asked: Array=[]
	editor.grid.ghost_problem=func(cell: Vector2i):
		asked.append(cell)
		return editor.ghost_problem(cell)
	editor.grid.tile_at(Vector2i(3,2)).grab_focus()
	for frame in 3: await process_frame
	check(Vector2i(3,2) in asked and failures.is_empty(),"The preview of the group is drawn at the tile in use.")
	editor.grid.ghost_problem=editor.ghost_problem
	key(KEY_R)
	press_tile(Vector2i(3,2))
	check(at("stations",0)==Vector2i(3,2) and at("stations",1)==Vector2i(3,5) and editor.grid.ghost.is_empty(),"It can turn before it is put down: %s %s" % [plan().stations,editor.feedback.text])
	editor.undo_button.pressed.emit()
	check(source.text==before,"One undo.")
	editor.select([["stations",0],["stations",1]])
	button("Remove").pressed.emit()
	check(plan().stations.size()==1,"Remove")
	editor.pick(["workers",1])
	check(button("Turn")==null and not editor.act("turn") and button("Copy")!=null,"One person has no Turn.")

## #2197: what each action does, seen in both builders. An action that is not here, or has no key, fails.
func press(action: String) -> void:
	var row: Dictionary=Builder.ACTIONS[action]
	key(row.key,row.get("control",false))

func designer_by_keyboard() -> void:
	fresh()
	var before: String=source.text
	var away=InputEventMouseMotion.new() # the mouse is not on the plan, so the focused tile counts
	away.position=editor.undo_button.get_global_rect().get_center()
	away.global_position=away.position
	root.push_input(away)
	var seen: Array=[]
	var tiles=func(cell): editor.grid.tile_at(cell).grab_focus()
	tiles.call(Vector2i(2,1))
	press("add")
	key(KEY_ENTER)
	tiles.call(Vector2i(5,1))
	key(KEY_ENTER)
	if chosen()==[["stations",0],["stations",1]]: seen.append("add")
	press("add")
	editor.pick([])
	tiles.call(Vector2i(0,0))
	press("box")
	key(KEY_ENTER)
	tiles.call(Vector2i(5,3))
	key(KEY_ENTER)
	if chosen().size()==3: seen.append("box")
	press("turn")
	if source.text!=before: seen.append("turn")
	var turned: String=source.text
	press("undo")
	if source.text==before: seen.append("undo")
	press("redo")
	if source.text==turned: seen.append("redo")
	for action in ["move","copy","take"]:
		editor.open_plan(before)
		editor.use_tool("pick")
		editor.select([["stations",0]])
		tiles.call(Vector2i(2,1))
		press(action)
		tiles.call(Vector2i(7,4))
		key(KEY_ENTER)
		if plan().stations.any(func(station): return int(station.x)==7 and int(station.y)==4) and plan().stations.size()==(3 if action=="move" else 4): seen.append(action)
	editor.open_plan(before)
	editor.use_tool("pick")
	editor.select([["stations",0]])
	press("remove")
	if plan().stations.size()==2: seen.append("remove")
	seen.sort()
	var all: Array=Builder.ACTIONS.keys()
	all.sort()
	check(seen==all,"Every action works by keyboard in the designer: %s" % [seen])

var game

func at_floor(index: int) -> Vector2i: return game.model.cell_vec(game.model.s.stations[index].cell)

func floor_key(code: int, control: bool=false, shift: bool=false) -> void:
	var event=InputEventKey.new()
	event.keycode=code
	event.ctrl_pressed=control
	event.shift_pressed=shift
	event.pressed=true
	game.floor_camera._unhandled_key_input(event)

func floor_press(action: String) -> void:
	var row: Dictionary=Builder.ACTIONS[action]
	floor_key(row.key,row.get("control",false))

## Enter with the floor cursor on this tile.
func enter(cell: Vector2i, shift: bool=false) -> void:
	game.floor_camera.set_keyboard_floor(true)
	game.hover=cell
	var event=InputEventKey.new()
	event.keycode=KEY_ENTER
	event.shift_pressed=shift
	event.pressed=true
	game.floor_camera.handle_floor_cursor(event)

## The first tile where what is in the hand fits as a whole.
func floor_spot() -> Vector2i:
	var held: Dictionary=game.pending_paste
	for y in game.model.site_height():
		for x in game.model.site_width():
			var cell=Vector2i(x,y)
			var error: String=LayoutTools.move_together(game.model.copy_model(),held,cell) if held.has("move") else LayoutTools.paste_at(game.model.copy_model(),held,cell)
			if error.is_empty() and (not held.has("move") or cell+LayoutTools.Partial.vec(held.stations[0].cell)!=at_floor(held.move[0])): return cell
	return Vector2i(-1,-1)

func fresh_floor() -> void:
	game.restart()
	game.shell.enter_session()
	set_cash(game.model,500000)
	game.set_build_mode(true)

func cells() -> Array: return range(game.model.s.stations.size()).map(at_floor)

func floor_by_keyboard() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	fresh_floor()
	var model=game.model
	var seen: Array=[]
	var home: Array=cells()
	var before: Array=model.s.stations.duplicate(true)
	var cash: float=model.s.cash
	floor_press("add")
	for index in [0,1]: enter(at_floor(index))
	if game.selected.items==[["stations",0],["stations",1]]: seen.append("add")
	check(game.selected_station==-1 and game.selected_item==-1,"A group is no single machine.")
	floor_press("add")
	check(game.placement_tool.choosing.is_empty() and game.selected.items.size()==2,"Pressed again it ends, and the selection stays.")
	enter(at_floor(1),true)
	check(game.selected_station==0,"Shift and Enter take one out again.")
	floor_press("box")
	var area=Rect2i(home[0],Vector2i.ONE).expand(home[1])
	enter(area.position)
	enter(area.end)
	if ["stations",0] in game.selected.items and ["stations",1] in game.selected.items: seen.append("box")
	# a group is moved for the usual price of each machine, and one undo brings all of it back
	game.selected.items=[["stations",0],["stations",1]]
	floor_press("move")
	check(game.pending_paste.get("move",[])==[0,1] and model.s.cash==cash,"The group is in the hand and nothing is paid yet: "+game.status.text)
	var spot: Vector2i=floor_spot()
	check(spot.x>=0,"There is room for the group.")
	enter(spot)
	if at_floor(0)!=home[0] and at_floor(1)-at_floor(0)==home[1]-home[0] and model.s.cash==cash-200 and model.s.stations.size()==before.size(): seen.append("move")
	var moved: Array=cells()
	floor_press("undo")
	if cells()==home and model.s.cash==cash: seen.append("undo")
	floor_press("redo")
	if cells()==moved and model.s.cash==cash-200: seen.append("redo")
	floor_press("undo")
	# turning takes the group up at its own place
	game.selected.items=[["stations",0],["stations",1]]
	floor_press("turn")
	if game.pending_paste.get("move",[])==[0,1] and int(game.pending_paste.stations[0].rotation)==(int(before[0].get("rotation",0))+1)%4 and model.s.cash==cash: seen.append("turn")
	spot=floor_spot()
	if spot.x>=0:
		enter(spot)
		check(int(model.s.stations[0].rotation)==(int(before[0].get("rotation",0))+1)%4 and int(model.s.stations[1].rotation)==(int(before[1].get("rotation",0))+1)%4,"The group stands turned: "+game.status.text)
		floor_press("undo")
	check(model.s.stations==before and model.s.cash==cash,"One undo.")
	game.cancel_tool()
	game.selected.items=[["stations",0],["stations",1]]
	floor_press("copy")
	var price: int=LayoutTools.paste_cost(model,game.pending_paste)
	spot=floor_spot()
	check(spot.x>=0 and not game.pending_paste.has("move"),"There is room for the copy.")
	enter(spot)
	if model.s.stations.size()==before.size()+2 and price>0 and model.s.cash==cash-price: seen.append("copy")
	floor_press("undo")
	check(model.s.stations==before and model.s.cash==cash,"One undo takes the whole copy away.")
	game.hover=home[0]
	floor_press("take")
	if game.pending_paste.get("stations",[]).size()==1: seen.append("take")
	game.cancel_tool()
	# removing pays what removing them one by one pays
	var alone=model.copy_model()
	var refusals: Array=[1,0].map(func(index): return alone.dismantle_station(index)).filter(func(message): return not message.begins_with("Dismantled"))
	game.selected.items=[["stations",0],["stations",1]]
	floor_press("remove")
	if refusals.is_empty() and model.s.stations.size()==before.size()-2 and model.s.cash==alone.s.cash: seen.append("remove")
	check(game.selected.items.is_empty(),"Nothing that is gone stays selected.")
	floor_press("undo")
	check(model.s.stations==before and model.s.cash==cash,"One undo brings all of them back: "+game.status.text)
	floor_press("redo")
	check(model.s.stations.size()==before.size()-2,"One redo.")
	floor_press("undo")
	seen.sort()
	var all: Array=Builder.ACTIONS.keys()
	all.sort()
	check(seen==all,"Every action works by keyboard on the running floor: %s %s" % [seen,refusals])

## Nothing changes and nothing is paid when one machine of the group cannot take part; it has its name in the answer.
func floor_refuses() -> void:
	fresh_floor()
	var model=game.model
	model.s.stations[1].planned_service={"minute":60}
	var before: Array=model.s.stations.duplicate(true)
	var cash: float=model.s.cash
	game.selected.items=[["stations",0],["stations",1],["stations",2]]
	floor_press("remove")
	check(model.s.stations==before and model.s.cash==cash and game.status.text.contains(model.station_name(before[1])) and game.status.text.contains("maintenance"),"The machine that must stay is named, and the others stay too: "+game.status.text)
	model.s.stations[1].erase("planned_service")
	before=model.s.stations.duplicate(true)
	game.selected.items=[["stations",0],["stations",1]]
	floor_press("move")
	enter(Vector2i(model.site_width()-1,model.site_height()-1))
	check(model.s.stations==before and model.s.cash==cash and model.layout_history.is_empty() and not game.pending_paste.is_empty(),"A group that does not fit stays in the hand: "+game.status.text)
	var spot: Vector2i=floor_spot()
	set_cash(model,150)
	enter(spot)
	check(model.s.stations==before and model.s.cash==150,"Money for one of two moves none: "+game.status.text)
	set_cash(model,500000)
	floor_key(KEY_ESCAPE)
	check(game.pending_paste.is_empty(),"Escape puts it back.")
	# one machine turns at its own tile, and only a click pays
	game.selected_station=0
	floor_press("turn")
	check(game.moving and game.hover==at_floor(0) and model.s.cash==500000 and model.s.stations==before,"One machine is taken up turned: "+game.status.text)
	floor_key(KEY_ESCAPE)
	game.set_build_mode(false)
	game.selected_station=0
	for action in ["add","box","take","move","remove"]: floor_press(action)
	check(model.s.stations==before and not game.moving and game.placement_tool.choosing.is_empty() and not game.placement_tool.selecting_region,"Outside Build these keys change nothing.")

## ACC-6560: a group, a saved part and a starter cell keep off placed racks and dock doors, as one machine does.
func groups_keep_off() -> void:
	fresh_floor()
	var model=game.model
	check(SitePlacement.place(model,"s00",Vector2i(4,4)).begins_with("Placed") and SitePlacement.place(model,"y00",Vector2i(0,7)).begins_with("Placed"),"A rack and a dock door stand on the floor.")
	var taken: Array=[]
	for item in model.s.site_items: taken+=SitePlacement.item_cells(item)
	game.selected.items=[["stations",0],["stations",1]]
	floor_press("move")
	var moves: Dictionary=game.pending_paste
	game.cancel_tool()
	game.selected.items=[["stations",0],["stations",1]]
	floor_press("copy")
	var copies: Dictionary=game.pending_paste
	game.cancel_tool()
	for held in [moves,copies,LayoutTools.starter_cell("line")]:
		var fits: int=0
		var covered: int=0
		for y in model.site_height():
			for x in model.site_width():
				var sample=model.copy_model()
				var error: String=LayoutTools.move_together(sample,held,Vector2i(x,y)) if held.has("move") else LayoutTools.paste_at(sample,held,Vector2i(x,y))
				if not error.is_empty(): continue
				fits+=1
				covered+=int(sample.s.stations.any(func(station): return sample.station_cells(station).any(func(cell): return cell in taken)))
		check(fits>0 and covered==0,"%s stands on a placed item in %d of %d places." % [held.name,covered,fits])

## What a player can lose with an undo: the machines, what stands on the site, and the money.
func standing() -> Array: return [game.model.s.stations.duplicate(true),game.model.s.get("site_items",[]).duplicate(true),game.model.s.cash]

func hold(chosen: Array, action: String) -> void:
	game.cancel_tool()
	game.selected.items=chosen.map(func(index): return ["stations",index])
	floor_press(action)

## ACC-6561: a group is one step, so undo gives back exactly what was paid, in any order and however large the group is.
func group_is_one_step() -> void:
	fresh_floor()
	var model=game.model
	# the credit of two machines pays a room: the room goes first, then the machines come back for their credit
	set_cash(model,0)
	var start: Array=standing()
	hold([0,1],"remove")
	var sold: Array=standing()
	check(model.s.stations.size()==start[0].size()-2 and model.s.cash>0,"Two machines are sold: "+game.status.text)
	var room: String=""
	for y in model.site_height():
		for x in model.site_width(): if not room.begins_with("Placed"): room=SitePlacement.place(model,"r12",Vector2i(x,y),0,Vector2i.ONE)
	check(room.begins_with("Placed") and model.s.cash<sold[2],"The credit pays a room: "+room)
	var built: Array=standing()
	for round in 2:
		floor_press("undo")
		check(standing()==sold,"The room is undone first: "+game.status.text)
		floor_press("undo")
		check(standing()==start,"Then the machines: "+game.status.text)
		floor_press("redo")
		check(standing()==sold,"Redo sells the machines: "+game.status.text)
		floor_press("redo")
		check(standing()==built,"Redo builds the room: "+game.status.text)
	# twelve moves of three machines are more single steps than the history holds
	fresh_floor()
	model=game.model
	var home: Array=cells()
	var seen: Array=[standing()]
	hold([0,1,2],"move")
	var spot: Vector2i=floor_spot()
	var back: Vector2i=home[0]-LayoutTools.Partial.vec(game.pending_paste.stations[0].cell)
	check(spot.x>=0,"There is room for three.")
	for turn in 12:
		hold([0,1,2],"move")
		enter(spot if turn%2==0 else back)
		seen.append(standing())
	check(cells()==home and model.s.cash==seen[0][2]-3600 and model.layout_history.size()==12,"Each of twelve moves is one step, %d: %s" % [model.layout_history.size(),game.status.text])
	for turn in 12:
		floor_press("undo")
		check(standing()==seen[11-turn],"Undo %d gives back what that move cost." % (turn+1))
	for turn in 12: floor_press("redo")
	check(standing()==seen[12],"Twelve redos pay for all of them again.")
	# one machine, a group, a room and a sale, walked back and forth
	fresh_floor()
	model=game.model
	seen=[standing()]
	hold([2],"move")
	for y in model.site_height():
		for x in model.site_width(): if game.moving: enter(Vector2i(x,y))
	seen.append(standing())
	hold([0,1],"move")
	enter(floor_spot())
	seen.append(standing())
	for y in model.site_height():
		for x in model.site_width(): if not room.is_empty() and SitePlacement.place(model,"s00",Vector2i(x,y)).begins_with("Placed"): room=""
	seen.append(standing())
	hold([0,1],"remove")
	seen.append(standing())
	var costs: Array=seen.map(func(state): return state[2])
	check(costs[1]==costs[0]-100 and costs[2]==costs[1]-200 and costs[3]<costs[2] and costs[4]>costs[3],"Four changes, each with its price: %s" % [costs])
	var place: int=4
	for step in [-1,-1,1,-1,-1,1,1,1,-1,-1,-1,-1,1,1,1,1]:
		floor_press("undo" if step<0 else "redo")
		place+=step
		check(standing()==seen[place],"After %s the floor and the money are those of change %d: %s" % ["undo" if step<0 else "redo",place,game.status.text])
	# money that is gone: the whole sale stays, not half of it
	set_cash(model,0)
	var poor: Array=standing()
	floor_press("undo")
	check(standing()==poor and game.status.text.contains("resale credit"),"Undo without the money changes nothing: "+game.status.text)
	# a save keeps what stands and the money; it never held the steps, so nothing can be taken back twice
	set_cash(model,3000)
	var kept: Dictionary=game.parse_save_text(game.portable_save_text())
	check(not kept.is_empty(),"The save can be read: "+game.save_problem)
	if not kept.is_empty(): game.restore_save_data(kept)
	check(game.model!=model and game.model.s.stations.size()==poor[0].size() and game.model.s.cash==3000,"The save holds the changed floor.")
	for action in ["undo","redo"]:
		floor_press(action)
		check(game.status.text.contains("There is no") and game.model.s.cash==3000 and game.model.s.stations.size()==poor[0].size(),"After loading there is no step to %s: %s" % [action,game.status.text])
	# a group larger than the history
	fresh_floor()
	model=game.model
	start=standing()
	spot=floor_any(model)
	check(model.layout_together(func(copy):
		for turn in 40:
			var message: String=copy.place(int(copy.s.stations[0].kind),spot if turn%2==0 else home[0],0,0)
			if not message.begins_with("Layout updated"): return message
		return "").is_empty() and model.s.cash==start[2]-4000 and model.layout_history.size()==1,"Forty changes in one step.")
	floor_press("undo")
	check(model.s.cash==start[2] and cells()==home,"One undo takes all forty back.")

func floor_any(model) -> Vector2i:
	for y in model.site_height():
		for x in model.site_width():
			if model.place(int(model.s.stations[0].kind),Vector2i(x,y),0,0,true).is_empty() and Vector2i(x,y)!=at_floor(0): return Vector2i(x,y)
	return Vector2i(-1,-1)

## ACC-6562: a machine that is bought in a group works at the catalogue's pace, as one bought alone; the preview says so.
func bought_at_catalogue_pace() -> void:
	fresh()
	var draft: Dictionary=plan()
	var press_row: Dictionary=SitePlacement.Catalogue.machines(3)[0]
	draft.stations=[{"kind":0,"x":2,"y":1,"process_minutes":1},{"kind":3,"x":5,"y":1,"name":press_row.name,"process_minutes":1,"footprint":press_row.footprint}]
	draft.links=[]
	editor.open_plan(JSON.stringify(draft,"\t"))
	var fast: Dictionary=Group.to_blueprint(Group.cut(plan(),[["stations",0],["stations",1]]),"Fast pair")
	var kept: Dictionary=fast.duplicate(true)
	fresh_floor()
	var model=game.model
	var cash: float=model.s.cash
	game.placement_tool.begin_paste(fast)
	check(game.status.text.contains("catalogue's working time: 2"),"The preview says that two machines change: "+game.status.text)
	TranslationServer.set_locale("es")
	game.placement_tool.update_paste_preview()
	check(game.status.text.contains("tiempo de trabajo del catálogo: 2"),"In Spanish too: "+game.status.text)
	TranslationServer.set_locale("en")
	enter(floor_spot())
	var bought: Array=model.s.stations.slice(-2)
	check(not bought[0].has("process_minutes") and int(bought[1].get("process_minutes",0))==int(press_row.minutes),"Both work at the catalogue's pace: %s" % [bought])
	check(cash-model.s.cash==model.PRICES[0]+SitePlacement.Catalogue.game_price(press_row),"For the catalogue's price.")
	check(fast==kept and Group.from_blueprint(fast).items[0].item.process_minutes==1,"The saved group keeps the minutes of its plan, for the designer.")
	# a machine of the floor that somebody made faster is copied as a new one
	model.s.stations[0].process_minutes=1
	game.cancel_tool()
	game.selected_station=0
	floor_press("copy")
	check(game.status.text.contains("catalogue's working time: 1"),"A single copy says it too: "+game.status.text)
	enter(floor_spot())
	check(not model.s.stations[-1].has("process_minutes"),"And is a new machine.")
	# what already has the catalogue's minutes needs no words, and a move changes nothing
	game.placement_tool.begin_paste(LayoutTools.starter_cell("line"))
	check(not game.status.text.contains("working time"),"Nothing is said about ordinary machines: "+game.status.text)
	hold([0,1],"move")
	check(not game.status.text.contains("working time"),"Nor about a move: "+game.status.text)
	enter(floor_spot())
	check(int(model.s.stations[0].process_minutes)==1,"A moved machine stays as it is.")

## ACC-6566: a whole floor built from the library costs what its summary says and works at the catalogue's pace.
func whole_floor_price() -> void:
	fresh_floor()
	var row: Dictionary=SitePlacement.Catalogue.machines(0).filter(func(machine): return machine.name=="Fibre laser cutter")[0]
	var blueprint: Dictionary=LayoutTools.from_model(game.model,"Whole floor")
	blueprint.stations=[{"kind":0,"cell":[2,1],"rotation":0,"name":row.name,"footprint":row.footprint.duplicate(),"process_minutes":1},{"kind":1,"cell":[2,5],"rotation":0,"process_minutes":1},{"kind":2,"cell":[6,5],"rotation":0}]
	blueprint=JSON.parse_string(JSON.stringify(blueprint)) # as the library keeps it
	var model=LayoutTools.Model.new()
	model.start_business(0)
	set_cash(model,50000)
	var price: int=SitePlacement.Catalogue.game_price(row)+model.PRICES[1]+model.PRICES[2]
	check(LayoutTools.paste_cost(model,blueprint)==price,"The summary asks the catalogue's price.")
	var kept: Dictionary=blueprint.duplicate(true)
	check(LayoutTools.apply_to(model,blueprint).is_empty(),"The floor is built.")
	check(50000-model.s.cash==price,"The floor costs what the summary says, %d: %d" % [price,50000-model.s.cash])
	check(int(model.s.stations[0].process_minutes)==int(row.minutes) and not model.s.stations[1].has("process_minutes"),"The machines work at the catalogue's pace: %s" % [model.s.stations])
	check(model.s.stations[0].get("max_workpiece")=={"kg":int(row.max_kg),"cm":int(row.max_cm)} and model.s.stations[0].get("output_buffer")==clampi(int(row.output_buffer),0,8),"It has the limits and the output buffer of the machine that was paid for: %s" % [model.s.stations[0]])
	check(model.undo_layout()=="Layout change undone." and model.s.cash==50000 and model.s.stations.is_empty(),"Undo gives back exactly that.")
	check(model.redo_layout()=="Layout change redone." and model.s.cash==50000-price,"Redo takes exactly that.")
	check(blueprint==kept,"The saved blueprint keeps its own minutes.")
	var panel=game.blueprint_panel
	panel.blueprints=[blueprint]
	panel.refresh_selector(0)
	check(panel.summary.text.contains(L.money(price)) and panel.summary.text.contains("catalogue's working time: 2"),"The summary names the price and the machines that change: "+panel.summary.text)
	panel.blueprints=[LayoutTools.from_model(game.model,"Plain")]
	panel.refresh_selector(0)
	check(not panel.summary.text.contains("working time"),"Ordinary machines need no words: "+panel.summary.text)
	# a case is no purchase
	var written: Dictionary=JSON.parse_string(Scenario.template())
	written.stations[0].process_minutes=1
	check(int(Scenario.parse(JSON.stringify(written)).model.s.stations[0].get("process_minutes",0))==1,"A scenario starts with the minutes that are written in it.")

## ACC-6570: a bigger output buffer or workpiece limit from the designer is not sold with the machine, in a group or a
## whole floor: the bought machine has what the catalogue says, and its buffer is changed on the floor like any other.
func bought_with_catalogue_limits() -> void:
	fresh()
	var row: Dictionary=SitePlacement.Catalogue.machines(0).filter(func(machine): return machine.name=="Fibre laser cutter")[0]
	var sold: Dictionary={"kg":int(row.max_kg),"cm":int(row.max_cm)}
	var buffer: int=clampi(int(row.output_buffer),0,8)
	var draft: Dictionary=plan()
	var cutter: Dictionary={"kind":0,"x":2,"y":1,"name":row.name,"process_minutes":int(row.minutes),"footprint":row.footprint,"output_buffer":0,"max_workpiece":{"kg":10000,"cm":2000}}
	draft.stations=[cutter]
	draft.links=[]
	editor.open_plan(JSON.stringify(draft,"\t"))
	var group: Dictionary=Group.to_blueprint(Group.cut(plan(),[["stations",0]]),"Big cutter")
	check(int(group.stations[0].output_buffer)==0 and int(group.stations[0].max_workpiece.kg)==10000,"The saved group keeps what the designer set: %s" % [group.stations])
	fresh_floor()
	var model=game.model
	game.placement_tool.begin_paste(group)
	check(game.status.text.contains("output buffer and workpiece limit: 1"),"The preview says which machines change: "+game.status.text)
	TranslationServer.set_locale("es")
	game.placement_tool.update_paste_preview()
	check(game.status.text.contains("límite de pieza del catálogo: 1"),"In Spanish too: "+game.status.text)
	TranslationServer.set_locale("en")
	var cash: float=model.s.cash
	enter(floor_spot())
	var bought: Dictionary=model.s.stations[-1]
	check(cash-model.s.cash==LayoutTools.paste_cost(model,group) and cash-model.s.cash==SitePlacement.Catalogue.game_price(row),"For the price that was shown.")
	check(bought.max_workpiece==sold and int(bought.output_buffer)==buffer,"It has the limits of the machine that was paid for: %s" % [bought])
	check(model.undo_layout()=="Layout change undone." and model.s.cash==cash,"Undo gives the money back.")
	check(model.redo_layout()=="Layout change redone." and model.s.stations[-1].max_workpiece==sold,"Redo brings the same machine.")
	game.cancel_tool()
	# less than the catalogue sells costs nothing and stays
	var small: Dictionary=group.duplicate(true)
	var kept=LayoutTools.Model.new()
	kept.s.stations[0].merge({"output_buffer":2,"max_workpiece":{"kg":10,"cm":20}},true)
	var floor_plan: Dictionary=LayoutTools.from_model(kept,"Small")
	check(floor_plan.stations[0].get("output_buffer")==2 and floor_plan.stations[0].get("max_workpiece")=={"kg":10,"cm":20} and LayoutTools.valid_blueprint(JSON.parse_string(JSON.stringify(floor_plan))),"A saved whole floor keeps a smaller buffer and limit: %s" % [floor_plan.stations[0]])
	small.stations[0].merge({"output_buffer":1,"max_workpiece":{"kg":10,"cm":2000}},true)
	var less: Dictionary=LayoutTools.Partial.sold(small.stations[0])
	check(int(less.output_buffer)==mini(1,buffer) and less.max_workpiece=={"kg":10,"cm":sold.cm},"A smaller limit stays: %s" % [less])
	check(LayoutTools.Partial.sold({"kind":0,"cell":[0,0],"rotation":0,"output_buffer":3}).output_buffer==3,"So does the buffer of a plain machine, which has none to pay for.")
	# the same machine in a whole floor, also one that somebody wrote the limits into
	var whole: Dictionary={"version":1,"name":"Whole","stations":[{"kind":0,"cell":[2,1],"rotation":0,"name":row.name,"footprint":row.footprint.duplicate(),"output_buffer":0,"max_workpiece":{"kg":10000,"cm":2000}},{"kind":1,"cell":[2,5],"rotation":0},{"kind":2,"cell":[6,5],"rotation":0}]}
	whole=JSON.parse_string(JSON.stringify(whole))
	var fresh_site=LayoutTools.Model.new()
	fresh_site.start_business(0)
	set_cash(fresh_site,50000)
	check(LayoutTools.apply_to(fresh_site,whole).is_empty() and fresh_site.s.stations[0].max_workpiece==sold and int(fresh_site.s.stations[0].output_buffer)==buffer,"A whole floor gets the same machine: %s" % [fresh_site.s.stations])
	check(50000-fresh_site.s.cash==LayoutTools.paste_cost(fresh_site,whole),"For the price in the summary.")
	var panel=game.blueprint_panel
	panel.blueprints=[whole]
	panel.refresh_selector(0)
	check(panel.summary.text.contains("output buffer and workpiece limit: 1"),"The summary says it too: "+panel.summary.text)
	whole.stations[0].max_workpiece="huge"
	check(not LayoutTools.valid_blueprint(whole),"A damaged limit is refused.")
	# a machine that stands already keeps what it has
	model.s.stations[0].output_buffer=8
	hold([0],"move")
	check(not game.status.text.contains("workpiece limit"),"A move changes nothing: "+game.status.text)
	enter(floor_spot())
	check(int(model.s.stations[0].output_buffer)==8,"And the machine keeps its buffer.")

## Machines that stand on a placed item.
func overlaps() -> Array:
	var model=game.model
	var taken: Dictionary=SitePlacement.layer_tiles(model.s,["object","wall","unit","door"])
	return range(model.s.stations.size()).filter(func(index): return model.station_cells(model.s.stations[index]).any(func(cell): return taken.has(cell)))

func rack_at(cell: Vector2i) -> bool: return SitePlacement.place(game.model,"s00",cell).begins_with("Placed")

func move_to(index: int, cell: Vector2i) -> bool:
	return game.model.place(int(game.model.s.stations[index].kind),cell,index,0).begins_with("Layout updated")

## A tile where a rack fits, and machine 0 too once the rack is gone.
func shared_spot() -> Vector2i:
	for y in game.model.site_height():
		for x in game.model.site_width():
			var cell=Vector2i(x,y)
			if cell==at_floor(0) or not SitePlacement.check(game.model,"s00",cell).is_empty(): continue
			if game.model.place(int(game.model.s.stations[0].kind),cell,0,0,true).is_empty(): return cell
	return Vector2i(-1,-1)

## ACC-6567: a new edit of either kind ends what could be redone of both.
func redo_keeps_off() -> void:
	fresh_floor()
	var model=game.model
	var spot: Vector2i=shared_spot()
	check(rack_at(spot),"A rack stands.")
	floor_press("undo")
	check(move_to(0,spot),"The machine goes there.")
	var after: Array=standing()
	floor_press("redo")
	check(standing()==after and overlaps().is_empty(),"The rack does not come back on the machine, and costs nothing: "+game.status.text)
	floor_press("undo")
	floor_press("redo")
	check(standing()==after,"The move itself can be undone and redone: "+game.status.text)
	# the other way round
	fresh_floor()
	model=game.model
	check(move_to(0,spot),"The machine goes there.")
	floor_press("undo")
	check(rack_at(spot),"The rack takes its place.")
	after=standing()
	floor_press("redo")
	check(standing()==after and overlaps().is_empty(),"The machine does not come back on the rack: "+game.status.text)

## ACC-6569: what is older than a forgotten step is not undone, whichever kind it is.
func long_history() -> void:
	# a machine moves away, a rack takes its place, and the rack's step is forgotten
	for forgotten in ["full","changed"]:
		fresh_floor()
		var home: Vector2i=at_floor(0)
		var away: Vector2i=Vector2i(-1,-1)
		for y in game.model.site_height():
			for x in game.model.site_width():
				var sample=game.model.copy_model()
				if away.x<0 and Vector2i(x,y)!=home and sample.place(int(sample.s.stations[0].kind),Vector2i(x,y),0,0).begins_with("Layout updated") and SitePlacement.check(sample,"s00",home).is_empty(): away=Vector2i(x,y)
		check(move_to(0,away) and rack_at(home),"The machine makes room for a rack.")
		var seen: Array=[standing()]
		if forgotten=="changed": game.model.s.site_item_next+=1 # something else changed the site in the same minute
		for y in game.model.site_height():
			for x in game.model.site_width():
				if seen.size()<=(32 if forgotten=="full" else 1) and SitePlacement.place(game.model,"y07",Vector2i(x,y),0,Vector2i.ONE).begins_with("Placed"): seen.append(standing())
		check(seen.size()==(33 if forgotten=="full" else 2),"The other items are placed: %d" % seen.size())
		for turn in range(seen.size()-2,-1,-1):
			floor_press("undo")
			check(standing()==seen[turn],"%s: undo goes back to change %d: %s" % [forgotten,turn,game.status.text])
		for turn in 2: floor_press("undo")
		check(standing()==seen[0] and overlaps().is_empty(),"%s: then undo stops, and no machine comes back on the rack: %s" % [forgotten,game.status.text])
		for turn in range(1,seen.size()):
			floor_press("redo")
			check(standing()==seen[turn],"%s: redo %d: %s" % [forgotten,turn,game.status.text])
	# a rack is sold, a machine takes its place, and the machine's step is forgotten
	fresh_floor()
	var spot: Vector2i=shared_spot()
	check(rack_at(spot) and SitePlacement.dismantle(game.model,int(game.model.s.site_items[0].uid)).begins_with("Dismantled") and move_to(0,spot),"A machine stands where the rack was.")
	var at_last: Array=[standing()]
	var homes: Array=[at_floor(1),floor_of(1)]
	for turn in 32:
		check(move_to(1,homes[1-turn%2]),"Move %d." % turn)
		at_last.append(standing())
	for turn in range(31,-1,-1):
		floor_press("undo")
		check(standing()==at_last[turn],"Undo goes back to move %d: %s" % [turn,game.status.text])
	for turn in 2: floor_press("undo")
	check(standing()==at_last[0] and overlaps().is_empty(),"Then undo stops, and no rack comes back on the machine: "+game.status.text)

## Another tile where machine `index` may go.
func floor_of(index: int) -> Vector2i:
	for y in game.model.site_height():
		for x in game.model.site_width():
			if Vector2i(x,y)!=at_floor(index) and game.model.place(int(game.model.s.stations[index].kind),Vector2i(x,y),index,0,true).is_empty(): return Vector2i(x,y)
	return Vector2i(-1,-1)

## ACC-6568: the belts of a pasted group keep off placed items and dock doors, and leave their access tiles open.
func belts_keep_off() -> void:
	fresh_floor()
	var model=game.model
	var held: Dictionary={"version":2,"partial":true,"name":"Linked pair","size":[6,2],"stations":[{"kind":0,"cell":[0,0],"rotation":0},{"kind":1,"cell":[5,0],"rotation":0}],
		"links":[{"from":[0,1],"to":[5,1],"minutes":1,"capacity":1,"buffer":1,"source":0,"target":1,"route":range(6).map(func(x): return [x,1])}],"zones":{},"aisle_rules":[]}
	check(LayoutTools.valid_blueprint(held),"The pair is a blueprint.")
	check(SitePlacement.place(model,"s00",Vector2i(4,4)).begins_with("Placed") and SitePlacement.place(model,"y00",Vector2i(5,0)).begins_with("Placed"),"A rack and a dock door stand on the floor.")
	var taken: Dictionary=SitePlacement.layer_tiles(model.s,["object","door"])
	var faces: Array=model.s.site_items.filter(func(item): return item.id=="s00").map(func(item): return SitePlacement.access_tile(model.cell_vec(item.cell),LayoutTools.Partial.vec(item.size),int(item.rotation)))
	var fits: int=0
	var crossed: int=0
	for turns in 4:
		var turned: Dictionary=LayoutTools.Partial.rotate(held,turns)
		for y in model.site_height():
			for x in model.site_width():
				var sample=model.copy_model()
				if not LayoutTools.paste_at(sample,turned,Vector2i(x,y)).is_empty(): continue
				fits+=1
				if sample.belt_occupancy().keys().any(func(cell): return taken.has(cell) or cell in faces): crossed+=1
	check(fits>0 and crossed==0,"A belt crosses a placed item or its access tile in %d of %d places." % [crossed,fits])

## The mouse on the floor: the button goes down and up on one tile.
func floor_click(cell: Vector2i) -> void:
	game.floor_camera.set_keyboard_floor(false)
	game.hover=cell
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=game.floor_camera.iso(Vector2(cell))
		event.pressed=down
		game.floor_camera._gui_input(event)

## ACC-6563: a copied room is put down in its own size and shape with one click or Enter.
func copied_room() -> void:
	var corner=Vector2i(0,0)
	for shape in [SitePlacement.cells_of(corner,Vector2i(4,3)),[corner,corner+Vector2i(0,1),corner+Vector2i(0,2),corner+Vector2i(1,2)]]:
		for by_mouse in [true,false]:
			fresh_floor()
			var model=game.model
			var span: Rect2i=game.placement_tool.span_of(shape)
			var homes: Array=[]
			for y in model.site_height():
				for x in model.site_width(): if SitePlacement.check(model,"r12",Vector2i(x,y),0,span.size).is_empty(): homes.append(Vector2i(x,y))
			var home: Vector2i=homes[0]
			SitePlacement.place(model,"r12",home,0,span.size,shape.map(func(cell): return home+cell))
			check(SitePlacement.succeeded(model),"A room of %d tiles stands." % shape.size())
			var price: int=model.s.site_items[0].cost
			var cash: float=model.s.cash
			var others: Array=homes.filter(func(cell): return SitePlacement.check(model,"r12",cell,0,span.size).is_empty())
			check(not others.is_empty(),"There is room for a copy.")
			if others.is_empty(): continue
			var spot: Vector2i=others[-1]
			game.hover=home
			floor_press("take")
			game.hover=spot
			game.update_placement()
			check(game.placement_error.is_empty() and game.build_hint.text.contains(L.money(price)),"The preview names its price: "+game.build_hint.text)
			if by_mouse: floor_click(spot)
			else: enter(spot)
			var made: Array=SitePlacement.item_cells(model.s.site_items[-1]).map(func(cell): return cell-spot)
			check(model.s.site_items.size()==2 and made.size()==shape.size() and shape.all(func(cell): return cell in made),"%s puts down the same room: %s" % ["A click" if by_mouse else "Enter",made])
			check(model.s.cash==cash-price and not game.placement_tool.site_tool_active(),"For its price, and the hand is empty.")
	# a rectangle in the hand can still grow; a painted shape says why not
	game.hover=game.model.cell_vec(game.model.s.site_items[0].cell)
	floor_press("take")
	floor_key(KEY_BRACKETRIGHT)
	check(game.site_size==Vector2i(2,3) and game.status.text.contains("keeps its shape"),"A painted shape stays as it is: "+game.status.text)
	game.cancel_tool()
	game.begin_site_build("r12")
	check(game.placement_tool.drawable(),"A new room is still painted.")
	game.cancel_tool()

func editor_key(code: int) -> void:
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=true
	editor._unhandled_key_input(event)

## ACC-6564: the keys a player chose work in both builders, and no button names a key that does something else.
func own_keys() -> void:
	fresh_floor()
	var shell=game.shell
	game.open_site_setup()
	await process_frame
	var opened: Node=game.find_children("SiteEditor","",true,false)[0]
	check(opened.get("shell")==shell,"The designer knows the keys of the player.")
	var dialog: Node=opened
	while not dialog is ConfirmationDialog: dialog=dialog.get_parent()
	dialog.free()
	editor.set("shell",shell)
	editor.show()
	shell.settings.set_value("controls","rotate",KEY_T)
	fresh()
	editor.select([["stations",0]])
	editor_key(KEY_R)
	check(int(plan().stations[0].get("rotation",0))==0,"R turns nothing any more.")
	editor_key(KEY_T)
	check(int(plan().stations[0].get("rotation",0))==1,"T turns in the designer too.")
	check(button("Turn").tooltip_text.ends_with(": T") and button("Move").tooltip_text.ends_with(": M"),"The button names it: "+button("Turn").tooltip_text)
	var copies: int=plan().stations.size()
	editor_key(KEY_C)
	check(editor.grid.ghost.has("group") and plan().stations.size()==copies,"Other keys stay.")
	editor.use_tool("pick")
	# L belongs to the box: the Controls page says so
	shell.open_controls()
	var picker: Button=shell.menu_box.find_child("Key_run",true,false)
	var event=InputEventKey.new()
	event.keycode=KEY_L
	event.pressed=true
	picker.pressed.emit()
	picker.gui_input.emit(event)
	check(shell.shortcut("run")==KEY_SPACE and shell.message.text.contains("Select a box"),"L for Run is refused with the reason: "+shell.message.text)
	picker=shell.menu_box.find_child("Key_rotate",true,false)
	event.keycode=KEY_T
	picker.pressed.emit()
	picker.gui_input.emit(event)
	check(shell.shortcut("rotate")==KEY_T and not shell.message.text.contains("assigned"),"The same key again is no conflict: "+shell.message.text)
	shell.enter_session()
	# somebody gave it to Run before the box had a key
	shell.settings.set_value("controls","run",KEY_L)
	game.blueprint_panel.open_blueprints()
	var tips: Dictionary={}
	for action in Builder.ACTIONS: tips[action]=game.blueprint_panel.find_child("Edit_"+action,true,false).tooltip_text
	check(tips.box.is_empty() and tips.turn.ends_with(": T") and tips.take.ends_with(": I"),"No button names L: %s" % [tips])
	game.blueprint_panel.hide()
	editor.pick([])
	check(button("Box").tooltip_text.is_empty(),"Nor in the designer.")
	editor_key(KEY_L)
	check(editor.choosing.is_empty(),"And there L does not start a box.")
	shell.settings.erase_section("controls")
	editor.hide()

## Each action has a button on the floor too, with the same text and its key.
func floor_buttons() -> void:
	fresh_floor()
	game.blueprint_panel.open_blueprints()
	for action in Builder.ACTIONS:
		var found: Button=game.blueprint_panel.find_child("Edit_"+action,true,false)
		check(found!=null and found.text==Builder.ACTIONS[action].text and found.tooltip_text.contains(Builder.key_text(action)) and found.disabled==(action in Builder.ON_SELECTION),"%s has a button." % action)
	game.blueprint_panel.find_child("Edit_add",true,false).pressed.emit()
	check(not game.blueprint_panel.visible and game.placement_tool.choosing=="add","A button closes the window and starts.")
	for index in [0,2]: game.floor_camera.activate_floor_tile(at_floor(index))
	check(game.selected.items==[["stations",0],["stations",2]],"Single clicks select several.")
	game.blueprint_panel.open_blueprints()
	game.blueprint_panel.find_child("Edit_move",true,false).pressed.emit()
	check(game.pending_paste.get("move",[])==[0,2],"Move by button.")
	game.cancel_tool()
	game.blueprint_panel.open_blueprints()
	game.blueprint_panel.find_child("Edit_take",true,false).pressed.emit()
	game.floor_camera.activate_floor_tile(at_floor(2))
	check(game.pending_paste.get("stations",[]).size()==1,"Pick up a copy by button and click.")
	game.cancel_tool()
	game.queue_redraw()
	for frame in 2: await process_frame

## ACC-6507: a wall over an area takes that tile out of the area, though numbers read from a plan's text have decimals.
func wall_over_area() -> void:
	fresh()
	for tool in ["wall","column"]:
		for cell in ([Vector2i(1,5),Vector2i(6,8)] if tool=="wall" else [Vector2i(2,5)]):
			editor.use_tool(tool)
			press_tile(cell)
			check(not editor.grid.zones.has(cell) and Scenario.parse(source.text).has("model"),"A %s on the area tile %s leaves a plan that starts: %s" % [tool,cell,Scenario.parse(source.text).get("error","")])
	check(not plan().site.has("zones") and not plan().site.has("aisle_rules"),"The covered areas and their rule are gone: %s" % [plan().site])

## ACC-6507: a test of the layout ends a move, so the next click moves nothing without its belts and people.
func test_ends_move() -> void:
	fresh()
	var before: String=source.text
	editor.select([["stations",0]])
	key(KEY_M)
	check(editor.moving,"The machine is in the hand.")
	editor.test.start()
	check(not editor.moving and editor.grid.ghost.is_empty(),"The test ends the move.")
	editor.point_at(Vector2i(4,5),editor.grid.iso(Vector2(4,5)),"press")
	editor.point_at(Vector2i(4,5),editor.grid.iso(Vector2(4,5)),"release")
	check(source.text==before,"A click after the test moves nothing.")

## ACC-6507: the right button during a drag puts everything back, also when the mouse goes on.
func cancelling() -> void:
	for what in [[["stations",0]],[["stations",0],["stations",1]]]:
		fresh()
		var before: String=source.text
		editor.select(what)
		for step in [[Vector2i(2,1),"press"],[Vector2i(3,2),"drag"],[Vector2i(3,2),"cancel"],[Vector2i(3,3),"drag"],[Vector2i(3,3),"release"]]:
			editor.point_at(step[0],editor.grid.iso(Vector2(step[0])),step[1])
			if step[1]=="cancel": check(editor.grid.shift==Vector2i.ZERO,"The right button puts what is dragged back.")
		check(source.text==before,"After the right button, letting go moves nothing (%d selected)." % what.size())

## ACC-6507: the pointer may slip a tile on the second corner of the box.
func slipping() -> void:
	for corner in [Vector2i(5,1),Vector2i(8,4)]:
		fresh()
		var before: String=source.text
		editor.act("box")
		await drag([Vector2i(1,0)])
		await drag([corner,corner+Vector2i(0,1)])
		check(source.text==before and chosen().has(["stations",0]) and chosen().has(["stations",1]),"A slip on the second corner %s moves nothing and keeps the selection: %s" % [corner,chosen()])

## ACC-6507: names of chosen people give way to each other.
func crowd() -> void:
	fresh()
	var draft: Dictionary=plan()
	draft.workers=range(8).map(func(index): return draft.workers[0].merged({"name":"Alexandra %d" % index,"skills":[0,1,2],"x":2+index%4,"y":5+int(index/4.0)},true))
	editor.open_plan(JSON.stringify(draft,"\t"))
	editor.select(range(8).map(func(index): return ["workers",index]))
	for frame in 3: await process_frame
	var plates: Array=editor.grid.plates
	check(plates.size()>8,"The names are drawn: %d" % plates.size())
	for index in plates.size():
		for other in index: check(not plates[index].grow(-1.0).intersects(plates[other].grow(-1.0)),"Names %d and %d do not cover each other." % [other,index])

func run() -> void:
	root.size=Vector2i(1440,900)
	source=TextEdit.new()
	source.text=Scenario.template()
	root.add_child(source)
	source.hide()
	editor=Editor.new()
	root.add_child(editor)
	editor.setup(source)
	editor.size=Vector2(1200,640)
	for frame in 4: await process_frame
	await selecting()
	await changing()
	refusing()
	wall_over_area()
	test_ends_move()
	cancelling()
	await buttons()
	await slipping()
	await crowd()
	fresh()
	editor.use_tool("wall")
	await drag([Vector2i(8,3),Vector2i(8,4)],true)
	check(plan().site.get("structure",[]).size()==2,"Shift changes nothing for a tool that paints.")
	designer_by_keyboard()
	editor.hide()
	await floor_by_keyboard()
	floor_refuses()
	groups_keep_off()
	group_is_one_step()
	bought_at_catalogue_pace()
	whole_floor_price()
	bought_with_catalogue_limits()
	redo_keeps_off()
	belts_keep_off()
	long_history()
	copied_room()
	await floor_buttons()
	await own_keys()
	if failures.is_empty(): print("PASS: ACC-6503, ACC-6506 builder actions %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
