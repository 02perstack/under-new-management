extends "res://tests/test_case.gd"

## T-110, T-111, ACC-5847, ACC-5848: the site designer shows the plan as the floor, and what you pick beside it.
const Editor=preload("res://game/planner/site_editor.gd")
const Localization=preload("res://game/ui/localization.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const WallView=preload("res://game/ui/wall_view.gd")

var editor: Editor
var source: TextEdit

func plan() -> Dictionary: return JSON.parse_string(source.text)

func press_tile(cell: Vector2i) -> void: editor.grid.tile_at(cell).pressed.emit()

## A real mouse, through the window: down on one tile, over the others, up on the last.
func drag(cells: Array, lift: float=0.0) -> void:
	for index in cells.size():
		var at: Vector2=editor.grid.get_global_transform_with_canvas()*(editor.grid.iso(Vector2(cells[index]))-Vector2(0,lift)*editor.grid.zoom)
		var move=InputEventMouseMotion.new()
		move.position=at
		move.global_position=at
		move.button_mask=MOUSE_BUTTON_MASK_LEFT if index>0 else 0
		root.push_input(move)
		if index==0: click(at,true)
		if index==cells.size()-1: click(at,false)
	await process_frame

func click(at: Vector2, down: bool) -> void:
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=at
	event.global_position=at
	event.pressed=down
	root.push_input(event)

func machines() -> void:
	check(editor.grid.get_child_count()==120,"One button for each tile.")
	await drag([Vector2i(2,2)])
	check(editor.grid.picked==["stations",0] and editor.details.get_child(0).text=="Cutting","A click picks the machine and names it.")
	await drag([Vector2i(2,2)],25.0)
	check(editor.grid.picked==["stations",0],"A click on the picture above its tile picks it too.")
	await drag([Vector2i(8,2)])
	check(editor.details.get_child(1).text.contains("14 min") and editor.details.get_child(1).text.contains("steps from Cutting"),"Its minutes and its walk stand beside the plan: "+editor.details.get_child(1).text)
	var steps: int=editor.undo_drafts.size()
	await drag([Vector2i(8,2),Vector2i(7,3),Vector2i(6,4)])
	check(plan().stations[1].x==6 and plan().stations[1].y==4 and editor.undo_drafts.size()==steps+1,"A drag moves it, in one step to undo.")
	var before: String=source.text
	await drag([Vector2i(6,4),Vector2i(2,2)])
	check(source.text==before and editor.feedback.text.contains("already stands"),"It cannot be dropped on another machine.")
	await drag([Vector2i(6,4),Vector2i(0,5)])
	check(source.text==before and editor.feedback.text.contains("entry"),"Nor on the entry.")
	editor.details.find_child("TurnPicked",true,false).grab_focus()
	editor.details.find_child("TurnPicked",true,false).pressed.emit()
	check(plan().stations[1].rotation==1,"Turn turns it.")
	check(root.gui_get_focus_owner()==editor.details.find_child("TurnPicked",true,false),"The keyboard stays on Turn.")
	editor.details.find_child("MovePicked",true,false).pressed.emit()
	press_tile(Vector2i(8,3))
	check(plan().stations[1].x==8 and plan().stations[1].y==3,"Move and a tile do the same without a mouse.")
	editor.use_tool("machine:m01")
	press_tile(Vector2i(5,5))
	check(plan().stations.size()==4 and plan().stations[3].kind==0 and editor.grid.picked==["stations",3],"A new machine stands where you clicked and is picked.")
	check(Scenario.parse(source.text).has("model"),"The plan still starts.")
	editor.details.find_child("RemovePicked",true,false).pressed.emit()
	check(plan().stations.size()==3 and editor.grid.picked.is_empty(),"Remove takes it away.")

func people() -> void:
	editor.show_group("People")
	press_tile(Vector2i(1,8))
	check(editor.details.get_child(0).text=="Mara","A person is picked by the tile they stand on.")
	editor.details.find_child("Skill0",true,false).button_pressed=false
	check(plan().workers[0].skills.size()==1 and editor.feedback.text.contains("at least one skill"),"The last skill stays.")
	editor.details.find_child("Skill2",true,false).button_pressed=true
	check(plan().workers[0].skills.map(func(skill): return int(skill))==[0,2],"A tick adds a skill.")
	editor.details.find_child("Wage",true,false).value=35
	check(int(plan().workers[0].hourly_wage)==35,"The pay changes.")
	editor.use_tool("person")
	press_tile(Vector2i(6,8))
	var names: Array=plan().workers.map(func(worker): return worker.name)
	check(names.size()==5 and names.count(names[4])==1 and Scenario.parse(source.text).has("model"),"A new person has a name of their own and the plan starts.")

func painting() -> void:
	editor.grid.picked=["stations",0]
	editor.show_group("Building")
	editor.use_tool("wall")
	check(editor.grid.picked.is_empty() and editor.details.get_child_count()==1,"A painting tool lets go of what was picked.")
	var steps: int=editor.undo_drafts.size()
	await drag([Vector2i(5,0),Vector2i(5,1),Vector2i(5,2)])
	check(plan().site.structure.size()==3 and editor.undo_drafts.size()==steps+1,"A drag builds a wall, in one step to undo: %s" % [plan().site.get("structure")])
	var cell=Vector2i(int(plan().stations[0].x),int(plan().stations[0].y))
	press_tile(cell)
	check(plan().site.structure.size()==3 and editor.feedback.text.contains("Move the machine"),"A wall never covers a machine.")
	editor.undo_button.pressed.emit()
	check(not plan().site.has("structure"),"Undo takes the whole wall away.")
	editor.show_group("Building")
	await drag([Vector2i(11,0),Vector2i(10,0),Vector2i(11,0)])
	check(plan().site.mask[0]=="..........##","A drag over floor takes it away and never puts it back.")
	editor.use_tool("receiving")
	press_tile(Vector2i(0,3))
	check(plan().site.receiving==[0.0,3.0] and editor.grid.receiving_cell()==Vector2i(0,3),"The entry moves, and the plan draws it there.")

## ACC-5852, ACC-5853: machines come from a row of pictures, a preview shows where they fit, and mistakes are marked where they are.
func easier() -> void:
	source.text=Scenario.template()
	editor.draw_grid()
	editor.show_group("Machines")
	await process_frame
	var cards: Array=editor.pages["Machines"].find_children("Card_*","Button",true,false)
	check(cards.size()==Editor.cards().size() and cards.size()>=20 and cards.all(func(card): return card.icon!=null and "$" in card.text),"Every machine has its picture, minutes and price: %d." % cards.size())
	editor.use_tool("machine:m00")
	check(editor.ghost_problem(Vector2i(5,5))=="" and editor.ghost_problem(Vector2i(2,2)).contains("already") and editor.ghost_problem(Vector2i(11,5)).contains("fit"),"The preview knows where a wide machine fits.")
	key(KEY_R)
	check(editor.grid.ghost.rotation==1 and editor.ghost_problem(Vector2i(11,5))=="","R turns it before it is placed, and then it fits by the wall.")
	press_tile(Vector2i(5,5))
	var placed: Dictionary=plan().stations[3]
	check(placed.name=="Horizontal band saw" and placed.rotation==1 and placed.process_minutes==9 and not Scenario.parse(source.text).has("error"),"It stands as shown and the plan still opens: %s" % Scenario.parse(source.text).get("error",""))
	var card: Button=editor.find_child("Card_m50",true,false)
	var drag_at=func(cell: Vector2i,pressed: bool):
		var at: Vector2=card.get_global_transform().affine_inverse()*(editor.grid.get_global_transform()*editor.grid.iso(Vector2(cell)))
		var event: InputEvent=InputEventMouseMotion.new() if pressed else InputEventMouseButton.new()
		event.position=at
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
		if not pressed: event.button_index=MOUSE_BUTTON_LEFT
		card.gui_input.emit(event)
	drag_at.call(Vector2i(6,8),true)
	check(editor.grid.ghost_cell==Vector2i(6,8) and editor.grid.ghost.name=="Assembly bench","A dragged card carries its machine over the plan.")
	drag_at.call(Vector2i(6,8),false)
	check(plan().stations.size()==5 and plan().stations[4].name=="Assembly bench" and editor.brush_key()=="pick" and editor.grid.picked==["stations",4],"Letting go places it and leaves it picked.")
	key(KEY_C)
	press_tile(Vector2i(8,8))
	check(plan().stations.size()==6 and plan().stations[5].name=="Assembly bench","C copies the picked machine.")
	editor.point_at(Vector2i(1,1),Vector2.ZERO,"cancel")
	check(editor.grid.ghost.is_empty(),"The right button lets go.")
	key(KEY_DELETE)
	check(plan().stations.size()==5,"Delete removes what is picked.")
	key(KEY_Z,true)
	check(plan().stations.size()==6,"Ctrl+Z brings it back.")
	check(editor.grid.station_name({"kind":0,"name":"Old Bertha"})=="Old Bertha","A made-up name stays.")
	Localization.install()
	Localization.select_locale("es")
	check(editor.grid.station_name({"kind":0,"name":"Cold saw"})!="Cold saw" and editor.grid.station_name({"kind":0})=="Corte","Machines have their Spanish names on the plan.")
	Localization.select_locale("en")
	var standard: Dictionary=JSON.parse_string(Scenario.template())
	standard.erase("workers")
	standard.erase("input_sources")
	editor.open_plan(JSON.stringify(standard))
	check(editor.problems.is_empty(),"A plan without people gets the standard crew, so nothing is missing.")
	var sick: Dictionary=JSON.parse_string(Scenario.template())
	for worker in sick.workers: worker.skills=[0,2]
	editor.open_plan(JSON.stringify(sick))
	check(editor.grid.warnings.size()==1 and editor.grid.warnings[0].text.contains("Assembly") and editor.details.find_child("Teach",true,false)!=null,"A machine nobody can work is marked, with a way to fix it.")
	editor.details.find_child("Teach",true,false).pressed.emit()
	check(editor.problems.is_empty() and plan().workers.any(func(worker): return worker.skills.any(func(skill): return int(skill)==1)),"Teaching one person clears it.")

func key(code: int, control: bool=false) -> void:
	var event=InputEventKey.new()
	event.keycode=code
	event.ctrl_pressed=control
	event.pressed=true
	editor._unhandled_key_input(event)

## What the plan draws is where the buttons are, for every tile and size, and an unfinished plan is drawn too.
func geometry() -> void:
	for size in [Vector2i(4,4),Vector2i(24,7),Vector2i(12,10)]:
		editor.width_input.value=size.x
		editor.height_input.value=size.y
		editor.resize_site()
		await process_frame
		await process_frame
		var same: bool=editor.grid.get_child_count()==size.x*size.y
		for index in editor.grid.get_child_count():
			var tile: Button=editor.grid.get_child(index)
			var cell=Vector2i(index%size.x,int(index/float(size.x)))
			if editor.grid.cell_at(tile.get_rect().get_center())!=cell or not tile._has_point(tile.size/2.0) or tile._has_point(Vector2.ONE): same=false
		check(same,"Every button lies on its drawn tile at %s." % size)
	var whole: Dictionary=plan()
	var broken: Dictionary=plan()
	broken.site.rooms=[{"name":""}]
	broken.site.terrain="none"
	broken.site.dispatch=[]
	source.text=JSON.stringify(broken)
	editor.draw_grid()
	await process_frame
	check(editor.grid.s.site.rooms.is_empty() and editor.grid.dispatch_cell()==Vector2i(-1,-1),"A plan with faults is still drawn, without them.")
	# #1935: one window that cannot be drawn takes no room and no other window with it.
	var rooms: Array=[{"name":"Bay","bounds":[2,2,3,2],"access":"qualified","capacity":2,"windows":[[2,2,"west"]]},{"name":"Rest","bounds":[6,2,2,2],"access":"qualified","capacity":2}]
	for windows in [[[1,0,"north"],[99,0,"north"]],[[1,0,"north"],[3]],[[1,0,"north"],[3,0,"up"]],[[1,0,"north"],"none"]]:
		broken=whole.duplicate(true)
		broken.site.rooms=rooms.duplicate(true)
		broken.site.windows=windows
		await draw(broken)
		check(editor.grid.s.site.rooms.size()==2 and WallView.window_middles(editor.grid.s.site).size()==2,"Only the bad window is missing: %s" % [windows])
	broken.site.windows="none"
	broken.site.rooms[1].windows=[[6,2,"up"]]
	await draw(broken)
	check(editor.grid.s.site.rooms.size()==2 and WallView.window_middles(editor.grid.s.site).size()==1,"Also when it stands in a room.")
	# A narrower site drops the windows that it cuts off.
	broken.site.windows=[[1,0,"north"],[11,4,"east"],[10,0,"north"]]
	broken.site.rooms[1]={"name":"Rest","bounds":[6,2,2,2],"access":"qualified","capacity":2,"doors":[[6,2,"west"]],"windows":[[7,2,"east"],[6,3,"west"]]}
	await draw(broken)
	editor.width_input.value=8
	editor.height_input.value=10
	editor.resize_site()
	await process_frame
	check(plan().site.windows==[[1.0,0.0,"north"]] and plan().site.rooms[1].windows==[[6.0,3.0,"west"]],"A narrower site keeps the windows that still stand: %s %s" % [plan().site.get("windows"),plan().site.rooms[1]])
	check(not PlannerRooms.parse(plan().site).has("error") and editor.grid.s.site.rooms.size()==2,"and both rooms are drawn.")

func draw(broken: Dictionary) -> void:
	source.text=JSON.stringify(broken)
	editor.draw_grid()
	await process_frame

func hover(at: Vector2) -> void:
	var move=InputEventMouseMotion.new()
	move.position=at
	move.global_position=at
	root.push_input(move)
	for frame in 2: await process_frame

func screen(cell: Vector2i) -> Vector2: return editor.grid.get_global_transform_with_canvas()*editor.grid.iso(Vector2(cell))

## ACC-6501, #1891: the plan says only what is so, beside the place it is about and never over it.
func messages() -> void:
	editor.open_plan(Scenario.template())
	editor.show_group("Machines")
	var asked: Array=[]
	editor.grid.ghost_problem=func(cell: Vector2i):
		asked.append(cell)
		return editor.ghost_problem(cell)
	editor.use_tool("machine:m00")
	await hover(screen(Vector2i(5,5)))
	check(Vector2i(5,5) in asked,"The preview follows the pointer.")
	await drag([Vector2i(5,5)])
	asked.clear()
	for frame in 3: await process_frame
	await hover(screen(Vector2i(6,5)))
	check(plan().stations.size()==4 and asked.is_empty(),"What was just placed has no preview over it: %s" % [asked])
	await hover(screen(Vector2i(5,7)))
	check(Vector2i(5,7) in asked and editor.ghost_problem(Vector2i(5,7)).is_empty(),"The preview is back on another tile.")
	await hover(screen(Vector2i(5,5)))
	check(Vector2i(5,5) in asked and editor.ghost_problem(Vector2i(5,5)).contains("already"),"A machine that would not fit there is marked again.")
	await hover(Vector2.ZERO)
	editor.use_tool("machine:m50")
	editor.grid.tile_at(Vector2i(10,3)).grab_focus()
	press_tile(Vector2i(10,3))
	asked.clear()
	for frame in 3: await process_frame
	check(plan().stations.size()==5 and asked.is_empty(),"The same holds with the keyboard.")
	editor.undo_button.pressed.emit()
	for frame in 3: await process_frame
	check(Vector2i(10,3) in asked,"After Undo the tile is free, so its preview shows.")
	editor.grid.ghost_problem=editor.ghost_problem
	editor.use_tool("pick")
	var close: Dictionary=JSON.parse_string(Scenario.template())
	close.stations=[{"kind":0,"x":4,"y":4,"name":"Horizontal band saw"},{"kind":1,"x":5,"y":4,"name":"Assembly bench of the night shift"},{"kind":2,"x":6,"y":4,"name":"Inspection bench"},{"kind":2,"x":5,"y":6}]
	editor.open_plan(JSON.stringify(close))
	for frame in 3: await process_frame
	var plates: Array=editor.grid.plates
	check(plates.size()==6,"Machines side by side all keep their names: %d of 6 with the entry and the exit." % plates.size())
	check(range(plates.size()).all(func(a): return range(a).all(func(b): return not plates[a].grow(-1.0).intersects(plates[b].grow(-1.0)))),"No name covers another: %s" % [plates])
	for view in [[Vector2(1200,640),16],[Vector2(900,600),24]]:
		editor.theme=Theme.new()
		editor.theme.default_font_size=view[1]
		editor.size=view[0]
		for frame in 4: await process_frame
		var covered: Array=[]
		var told: int=0
		for cell in [Vector2i(0,0),Vector2i(5,0),Vector2i(11,0),Vector2i(11,5),Vector2i(11,9),Vector2i(5,9),Vector2i(0,9),Vector2i(0,5),Vector2i(5,4)]:
			var at: Vector2=screen(cell)
			if not editor.grid_scroll.get_global_rect().has_point(at): continue
			await hover(at)
			told+=1
			var tile: Button=editor.grid.tile_at(cell)
			if not editor.note.visible or editor.note.text!=tile.tooltip_text or editor.note.get_global_rect().has_point(at) or not editor.plan_view.get_global_rect().grow(1.0).encloses(editor.note.get_global_rect()): covered.append([cell,editor.note.text,editor.note.get_global_rect(),at])
			if not tile._get_tooltip(Vector2.ZERO).is_empty(): covered.append([cell,"a second note"])
		check(told>=7 and covered.is_empty(),"The note stands away from the pointer at %s with text of %d: %s" % [view[0],view[1],covered])
	await hover(Vector2.ZERO)
	root.gui_release_focus()
	await process_frame
	check(not editor.note.visible,"Without a tile in use there is no note.")
	editor.theme=null
	editor.size=Vector2(1200,640)
	await process_frame

func wheel(at: Vector2, up: bool) -> void:
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	event.position=at
	event.global_position=at
	event.pressed=true
	root.push_input(event)

func view() -> Rect2: return editor.grid_scroll.get_global_rect().grow(1.0)

func in_view(cell: Vector2i) -> bool: return view().encloses(editor.grid.tile_at(cell).get_global_rect())

func all_in_view() -> bool: return editor.grid.get_children().all(func(tile): return view().encloses(tile.get_global_rect()))

## ACC-6502, #1895: any part of the plan up close, and the whole of it again with one key.
func closer() -> void:
	editor.open_plan(Scenario.template())
	editor.show_group("Machines")
	key(KEY_HOME)
	for frame in 3: await process_frame
	check(all_in_view() and not editor.enlarged,"The plan opens whole.")
	var whole: float=editor.grid.zoom
	for cell in [Vector2i(5,4),Vector2i(1,8),Vector2i(10,1)]:
		var at: Vector2=screen(cell)
		await hover(at)
		var held: Array=[]
		for turn in 8:
			wheel(at,turn<5)
			held.append(screen(cell).distance_to(at))
			if turn%2==0: await process_frame
			held.append(screen(cell).distance_to(at))
			for index in editor.grid.get_child_count():
				if editor.grid.cell_at(editor.grid.get_child(index).get_rect().get_center())!=Vector2i(index%12,int(index/12.0)): held.append(999.0)
		check(held.max()<2.0 and editor.grid.zoom>whole,"The place under the pointer stays there at each size, and each tile answers for itself: %s" % [held])
		await drag([cell])
		check(editor.grid.picked==editor.grid.standing(plan(),cell),"A click on the enlarged plan finds its tile.")
		for turn in 9: wheel(at,false)
		check(is_equal_approx(editor.grid.zoom,whole) and not editor.enlarged,"The wheel back ends at the whole plan.")
	for turn in 12: key(KEY_EQUAL)
	check(is_equal_approx(editor.grid.zoom,Editor.MAX_ZOOM) and not all_in_view(),"The plus key enlarges up to a limit.")
	var before: Vector2=screen(Vector2i(5,5))
	var move=InputEventMouseMotion.new()
	move.position=view().get_center()
	move.global_position=move.position
	move.relative=Vector2(-60,-40)
	move.button_mask=MOUSE_BUTTON_MASK_MIDDLE
	root.push_input(move)
	check((screen(Vector2i(5,5))-before).distance_to(Vector2(-60,-40))<2.0,"The middle button moves the plan: %s" % (screen(Vector2i(5,5))-before))
	editor.grid.tile_at(Vector2i(0,5)).grab_focus()
	for step in 11:
		var arrow=InputEventKey.new()
		arrow.keycode=KEY_RIGHT
		arrow.pressed=true
		root.push_input(arrow)
		await process_frame
		check(editor.grid.tile_at(Vector2i(step+1,5)).has_focus() and in_view(Vector2i(step+1,5)),"The view follows the arrow keys to column %d." % (step+1))
	key(KEY_HOME)
	for frame in 2: await process_frame
	check(all_in_view() and is_equal_approx(editor.grid.zoom,whole),"Home shows the whole plan again.")
	for name in ["ZoomIn","ZoomOut","WholeSite"]: check(editor.find_child(name,true,false).focus_mode==Control.FOCUS_ALL,"%s is a button for the keyboard too." % name)
	editor.find_child("ZoomIn",true,false).pressed.emit()
	check(editor.grid.zoom>whole,"A button enlarges it.")
	editor.find_child("WholeSite",true,false).pressed.emit()
	check(is_equal_approx(editor.grid.zoom,whole),"A button shows it whole.")
	editor.grid.tile_at(Vector2i(0,5)).release_focus()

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
	await machines()
	await people()
	await painting()
	await easier()
	await messages()
	await closer()
	await geometry()
	if failures.is_empty(): print("PASS: ACC-5847 ACC-5848 ACC-5852 ACC-5853 ACC-6501 ACC-6502 site designer plan %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
