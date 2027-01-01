extends "res://tests/test_case.gd"
## #1935, ACC-6517: doors and windows that a builder puts into a wall: room walls, wall sections and outer walls, routes
## that follow at once, the warning before a way out goes, undo of every step, saves, and the tool with mouse and keys.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Openings=preload("res://game/sim/wall_openings.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Works=preload("res://game/sim/room_works.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const Scene3D=preload("res://game/render/workshop_3d_scene.gd")
const SiteEditor=preload("res://game/planner/site_editor.gd")
const L=preload("res://game/ui/localization.gd")

const DOWN=0
const LEFT=1
const UP=2
const RIGHT=3

func run() -> void:
	doors_in_a_room()
	a_way_out_is_not_lost_unseen()
	windows()
	wall_section()
	the_rest_of_the_structure_stays()
	people_on_their_way()
	a_door_keeps_off_what_stands()
	a_section_against_a_room()
	openings_go_along()
	await the_tool()
	if failures.is_empty(): print("PASS: ACC-6517 wall openings %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

## A maintenance bay of 3 x 2 tiles at 4,0, whose automatic door is below 5,1.
func bay() -> Model:
	var model=Model.new()
	set_cash(model,60000)
	check(Placement.place(model,"r10",Vector2i(4,0)).begins_with("Placed"),"a room is placed")
	return model

func healthy(model) -> bool:
	return model.state_problem().is_empty() and Save.check_state(model.s) and model.Ledger.reconciles(model.s)

func reloaded(model) -> Model:
	var copy=Model.new()
	copy.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	return copy

func doors_in_a_room() -> void:
	var model=bay()
	var inside:=Vector2i(4,1)
	var outside:=Vector2i(3,1)
	check(not model.walking_step_allowed(inside,outside),"the left wall is closed")
	var long: int=model.path_between(inside,outside).size()
	var cash: float=model.s.cash
	var before: Dictionary=model.s.site.duplicate(true)
	var said: String=Openings.place(model,"door",inside,LEFT)
	check(Placement.succeeded(model) and is_equal_approx(model.s.cash,cash-200),"a door goes in for its price: "+said)
	check(model.walking_step_allowed(inside,outside) and model.path_between(inside,outside).size()==1 and long>1,"the walk uses it at once: %d steps before" % long)
	check(model.walking_step_allowed(Vector2i(5,1),Vector2i(5,2)),"the door the room had stays")
	check(healthy(model),"the books and the save stay right: "+model.state_problem())
	var copy=reloaded(model)
	check(copy.state_problem().is_empty() and copy.walking_step_allowed(inside,outside),"the door is in the save")
	check(Openings.offer(copy,"door",outside,RIGHT).closes,"a loaded door is known, also from the other side")
	Placement.undo(model)
	check(JSON.stringify(model.s.site)==JSON.stringify(before) and is_equal_approx(model.s.cash,cash) and not model.walking_step_allowed(inside,outside),"undo takes the door and the price back")
	Placement.redo(model)
	check(model.walking_step_allowed(inside,outside) and is_equal_approx(model.s.cash,cash-200),"redo puts it in again")
	check(not Openings.place(model,"door",Vector2i(4,0),DOWN).is_empty() and not Placement.succeeded(model),"between two tiles of one room is no wall")
	# Two rooms with one wall between them: the door opens both.
	check(Placement.place(model,"r12",Vector2i(7,0),0,Vector2i(1,2)).begins_with("Placed"),"a second room shares a wall")
	check(not model.walking_step_allowed(Vector2i(6,0),Vector2i(7,0)),"the shared wall is closed")
	Openings.place(model,"door",Vector2i(6,0),RIGHT)
	check(model.walking_step_allowed(Vector2i(6,0),Vector2i(7,0)) and model.walking_step_allowed(Vector2i(7,1),Vector2i(8,1)),"one door opens the shared wall, and the second room keeps its own")
	check(healthy(model),"still a valid state")
	model.s.cash=10.0
	check(Openings.offer(model,"door",Vector2i(4,0),LEFT).error.contains("Insufficient"),"a door that is too dear is refused")

func a_way_out_is_not_lost_unseen() -> void:
	var model=bay()
	var only: Dictionary=Openings.offer(model,"door",Vector2i(5,1),DOWN)
	check(only.closes and only.error.contains("only way out"),"the one door of a room stays: "+only.error)
	Openings.place(model,"door",Vector2i(5,1),DOWN)
	check(not Placement.succeeded(model) and model.walking_step_allowed(Vector2i(5,1),Vector2i(5,2)),"and nothing changes")
	Openings.place(model,"door",Vector2i(4,1),LEFT)
	model.s.workers[0].cell=[5,0]
	var found: Dictionary=Openings.offer(model,"door",Vector2i(5,1),DOWN)
	check(found.error.is_empty() and found.warning.contains("way out") and found.warning.contains("People inside now: 1"),"with a second door it may go, after a warning that counts the people: "+found.warning)
	check(model.walking_step_allowed(Vector2i(5,1),Vector2i(5,2)),"the warning itself changes nothing")
	var cash: float=model.s.cash
	Openings.place(model,"door",Vector2i(5,1),DOWN)
	check(Placement.succeeded(model) and not model.walking_step_allowed(Vector2i(5,1),Vector2i(5,2)) and is_equal_approx(model.s.cash,cash-50),"the door is walled up")
	check(not model.path_between(Vector2i(5,0),model.receiving_cell()).is_empty(),"the person leaves by the other one")
	check(healthy(model),"valid after a door went")
	Placement.undo(model)
	check(model.walking_step_allowed(Vector2i(5,1),Vector2i(5,2)),"undo opens it again")
	# The remaining door leads into a closed-off corner: people need the other one.
	var trap=bay()
	Openings.place(trap,"door",Vector2i(4,1),LEFT)
	var rows: Array=[]
	for y in trap.site_height():
		var line: String=""
		for x in trap.site_width(): line+="#" if Vector2i(x,y) in [Vector2i(3,0),Vector2i(3,2),Vector2i(2,1)] else "."
		rows.append(line)
	trap.s.site.mask=rows
	trap.s.workers[0].cell=[5,0]
	check(Openings.offer(trap,"door",Vector2i(5,1),DOWN).error.contains("People need this way out"),"a door that others depend on is refused: "+str(Openings.offer(trap,"door",Vector2i(5,1),DOWN)))

func panes(model) -> int:
	var seen: Dictionary={}
	for segment in WallView.new().segments(model):
		for pane in segment.get("panes",[]): seen[pane]=true
	return seen.size()

func windows() -> void:
	var model=bay()
	var route: Array=model.path_between(Vector2i(4,1),Vector2i(3,1))
	var cash: float=model.s.cash
	Openings.place(model,"window",Vector2i(4,1),LEFT)
	check(Placement.succeeded(model) and is_equal_approx(model.s.cash,cash-150) and panes(model)==1,"a window goes into a room wall and is drawn")
	check(model.path_between(Vector2i(4,1),Vector2i(3,1))==route,"nobody walks through a window")
	Openings.place(model,"window",Vector2i(4,0),UP)
	check(Placement.succeeded(model) and panes(model)==2 and model.s.site.windows.size()==1,"and into an outer wall: "+str(model.s.site.get("windows")))
	check(Scene3D.walls(model).any(func(wall): return not wall[4].is_empty()),"the 3D floor gets them too")
	check(healthy(model) and reloaded(model).state_problem().is_empty() and panes(reloaded(model))==2,"windows are in the save")
	check(Openings.offer(model,"door",Vector2i(4,0),UP).error.contains("dock door"),"a door to the yard is a dock door")
	Openings.place(model,"door",Vector2i(4,1),LEFT)
	check(panes(model)==1 and model.walking_step_allowed(Vector2i(4,1),Vector2i(3,1)),"a door takes the place of a window")
	check(Openings.offer(model,"window",Vector2i(4,1),LEFT).error.contains("door"),"no window in a door")
	Openings.place(model,"window",Vector2i(4,0),UP)
	check(panes(model)==0 and not model.s.site.has("windows"),"a second click walls a window up")
	for step in 4: Placement.undo(model)
	check(panes(model)==0 and is_equal_approx(model.s.cash,cash) and not model.s.site.rooms[0].has("doors"),"undo goes back step by step")
	var broken=reloaded(model)
	broken.s.site.windows=[[4,0,"up"]]
	check(not Save.check_state(broken.s),"a broken window record is refused")
	broken.s.site.windows=[]
	broken.s.site.rooms[0].windows=[[5,1,"north"]]
	check(not Save.check_state(broken.s),"and one that stands in no wall")
	var draft: Dictionary={"site":{"windows":[[4,0,"north"]]}}
	check(Layout.pick_fields(draft.site,Layout.SITE_FIELDS).has("windows"),"a saved layout keeps them")

func wall_section() -> void:
	var model=Model.new()
	set_cash(model,60000)
	var at:=Vector2i(-1,-1)
	for y in range(1,model.site_height()-2):
		for x in range(1,model.site_width()-3):
			if at.x<0 and Placement.check(model,"y06",Vector2i(x,y)).is_empty() and not model.blocked(Vector2i(x,y-1)) and not model.blocked(Vector2i(x,y+1)): at=Vector2i(x,y)
	Placement.place(model,"y06",at)
	check(not model.floor_has(at) and model.path_between(at+Vector2i.UP,at+Vector2i.DOWN).size()>2,"a wall section is in the way")
	Openings.place(model,"window",at+Vector2i.UP,DOWN)
	check(Placement.succeeded(model) and model.s.site.windows.size()==1,"a window goes into it")
	Openings.place(model,"door",at+Vector2i.UP,DOWN)
	check(Placement.succeeded(model) and model.path_between(at+Vector2i.UP,at+Vector2i.DOWN).size()==2,"a door in it is walked through at once")
	check(not model.s.site.has("windows"),"its window is gone with that piece of wall")
	check(healthy(model) and reloaded(model).state_problem().is_empty(),"valid, also after loading: "+model.state_problem())
	check(Placement.check(model,"s04",at)!="","nothing is built in the doorway")
	check(Openings.offer(model,"door",at+Vector2i.DOWN,UP).warning.contains("way out"),"before it goes there is a warning")
	var uid: int=int(model.s.site_items[0].uid)
	var target:=Vector2i(-1,-1)
	for y in range(1,model.site_height()-2):
		for x in range(1,model.site_width()-3):
			if target.x<0 and Vector2i(x,y)!=at and Placement.check(model,"y06",Vector2i(x,y),1,Vector2i.ZERO,uid).is_empty(): target=Vector2i(x,y)
	Placement.move(model,uid,target,1)
	check(Placement.succeeded(model) and model.floor_has(target) and not model.floor_has(target+Vector2i.DOWN) and healthy(model),"a turned and moved section keeps its door")
	Placement.undo(model)
	Placement.undo(model)
	check(not model.floor_has(at) and healthy(model),"undo closes the door")
	Placement.redo(model)
	Placement.dismantle(model,uid)
	check(Placement.succeeded(model) and model.floor_has(at) and healthy(model),"a section with a door comes down: "+model.state_problem())

## ACC-6523: one section changes, and the record of every other wall, column and door stays.
func the_rest_of_the_structure_stays() -> void:
	var model=Model.new()
	set_cash(model,60000)
	Placement.ensure_site(model)
	var rows: Array=[]
	for y in model.site_height(): rows.append(".".repeat(model.site_width()))
	rows[0]=rows[0].left(-1)+"#"
	model.s.site.mask=rows
	model.s.site.structure=[{"tile":[model.site_width()-1,0],"kind":"column"}]
	Placement.place(model,"y06",Vector2i(3,1))
	Placement.place(model,"y06",Vector2i(3,6))
	check(model.s.site_items.size()==2 and model.s.site.structure.size()==5,"a column and two sections of two tiles: "+str(model.s.site.structure))
	var kinds:=func(floor):
		var found: Array=floor.s.site.get("structure",[]).map(func(record): return str(record.kind))
		found.sort()
		return found
	Openings.place(model,"door",Vector2i(3,2),UP)
	check(Placement.succeeded(model) and kinds.call(model)==["column","door","wall","wall","wall"],"a door changes one record: "+str(kinds.call(model)))
	check(kinds.call(reloaded(model))==kinds.call(model) and healthy(reloaded(model)),"the save has them all")
	Openings.place(model,"door",Vector2i(3,2),UP)
	check(kinds.call(model)==["column","wall","wall","wall","wall"],"walling it up again too: "+str(kinds.call(model)))
	Placement.move(model,int(model.s.site_items[0].uid),Vector2i(5,4))
	check(Placement.succeeded(model) and kinds.call(model).size()==5 and "column" in kinds.call(model) and healthy(model),"a moved section leaves the rest: "+str(kinds.call(model)))
	Placement.dismantle(model,int(model.s.site_items[0].uid))
	check(Placement.succeeded(model) and kinds.call(model).size()==3 and "column" in kinds.call(model) and healthy(model),"and so does one that comes down: "+str(kinds.call(model)))

## People who walk already take a new door, and nobody goes on through one that was walled up, at work or not.
func people_on_their_way() -> void:
	var model=bay()
	var worker: Dictionary=model.s.workers[0]
	worker.merge({"cell":[4,1],"task":"Carrying","station":0,"job":0},true)
	worker.path=model.path_between(Vector2i(4,1),model.service_cell(0))
	var long: int=worker.path.size()
	Openings.place(model,"door",Vector2i(4,1),LEFT)
	check(worker.path.front()==[3,1] and worker.path.size()<long and worker.path.back()==[model.service_cell(0).x,model.service_cell(0).y],"a walking worker takes the new door: %s, %d steps before" % [worker.path,long])
	Openings.place(model,"door",Vector2i(4,1),LEFT)
	check(Placement.succeeded(model) and worker.path.front()!=[3,1] and worker.path.size()==long,"and the old way once it is walled up: "+str(worker.path))
	# ACC-6525: somebody without work strolls through the door on a duty of their own.
	var idle=bay()
	Openings.place(idle,"door",Vector2i(4,1),LEFT)
	var person: Dictionary=idle.s.workers[1]
	person.cell=[4,0]
	person.duty={"kind":"Cleaning","until":40,"count":1,"route":[[4,1],[3,1],[2,1]]}
	Placement.place(idle,"r00",Vector2i(8,7),0,Vector2i(2,2))
	check(Placement.succeeded(idle) and person.duty.has("route"),"building elsewhere does not stop the stroll")
	Openings.place(idle,"door",Vector2i(4,1),LEFT)
	check(Placement.succeeded(idle) and not person.duty.has("route") and healthy(idle),"a stroll does not go on through a wall: "+str(person.duty))
	var spots: Array=[]
	for minute in 30:
		var from: Vector2i=idle.cell_vec(person.get("duty",{}).get("at",person.cell))
		idle.tick()
		var to: Vector2i=idle.cell_vec(person.get("duty",{}).get("at",person.cell))
		if from!=to and not idle.walking_step_allowed(from,to): spots.append([from,to])
	check(spots.is_empty(),"and for half an hour nobody steps through one: "+str(spots))

## ACC-6524: a rack or bench in the doorway.
func a_door_keeps_off_what_stands() -> void:
	for beside in [Vector2i(3,1),Vector2i(4,1)]:
		var model=bay()
		var said: String=Placement.place(model,"s00",beside if beside.x==3 else Vector2i(4,0),LEFT if beside.x==3 else RIGHT)
		check(said.begins_with("Placed") and not model.blocked(beside),"a rack stands at %s, which blocked() does not know: %s" % [beside,said])
		var cash: float=model.s.cash
		said=Openings.place(model,"door",Vector2i(4,1),LEFT)
		check(not Placement.succeeded(model) and said.contains("Something stands in that doorway") and is_equal_approx(model.s.cash,cash),"no door is sold onto it: "+said)
		Openings.place(model,"window",Vector2i(4,1),LEFT)
		check(Placement.succeeded(model),"a window may stand over it")

## ACC-6524: where a wall section stands against a room, one click goes through both, for the price that was shown.
func a_section_against_a_room() -> void:
	for outside in [false,true]:
		var model=bay()
		Openings.place(model,"door",Vector2i(6,1),RIGHT)
		Placement.place(model,"y06",Vector2i(3,2))
		check(model.s.site_items.size()==2 and not model.floor_has(Vector2i(4,2)),"a section stands under the room")
		var at:=Vector2i(4,3) if outside else Vector2i(4,1)
		var side: int=UP if outside else DOWN
		var found: Dictionary=Openings.offer(model,"door",at,side)
		var cash: float=model.s.cash
		var before: Dictionary=model.s.site.duplicate(true)
		Openings.place(model,"door",at,side)
		check(Placement.succeeded(model) and is_equal_approx(cash-model.s.cash,found.cost),"the price shown is the price paid: "+str(found))
		check(model.path_between(Vector2i(4,1),Vector2i(4,3)).size()==2,"and people walk through both walls")
		check(healthy(model) and healthy(reloaded(model)),"valid, also after loading: "+model.state_problem())
		check(Openings.offer(model,"door",at,side).closes and Openings.offer(model,"window",at,side).error.contains("door"),"it is one door from then on")
		Openings.place(model,"door",at,side)
		check(Placement.succeeded(model) and model.path_between(Vector2i(4,1),Vector2i(4,3)).size()>2 and not model.floor_has(Vector2i(4,2)),"which is walled up with one click")
		Placement.undo(model)
		Placement.undo(model)
		check(JSON.stringify(model.s.site)==JSON.stringify(before),"undo brings both walls back")
		Openings.place(model,"window",at,side)
		check(Placement.succeeded(model) and model.s.site.windows.size()==1 and healthy(model),"a window goes into the section")

func openings_go_along() -> void:
	var model=bay()
	Openings.place(model,"door",Vector2i(6,1),RIGHT)
	Openings.place(model,"window",Vector2i(4,1),LEFT)
	var uid: int=int(model.s.site_items[0].uid)
	check(Works.quote(model,uid,"resize",[4,0,4,2]).ok,"a room with doors can still grow: "+str(Works.quote(model,uid,"resize",[4,0,4,2])))
	Works.start(model,uid,"resize",[4,0,4,2])
	check(Openings.offer(model,"door",Vector2i(4,0),LEFT).error.contains("under works"),"no new doors during the works")
	while model.s.has(Works.KEY): model.tick()
	var room: Dictionary=model.s.site.rooms[0]
	check(room.bounds==[4,0,4,2] and [7,1,"east"] in room.doors and [4,1,"west"] in room.windows,"the door goes along with its wall: "+str(room))
	check(healthy(model),"valid after the works: "+model.state_problem())
	var free:=Vector2i(-1,-1)
	for y in range(1,model.site_height()-2):
		for x in range(1,model.site_width()-4):
			if free.x<0 and Placement.check(model,"r10",Vector2i(x,y),0,Vector2i(4,2),uid).is_empty(): free=Vector2i(x,y)
	Placement.move(model,uid,free)
	check(Placement.succeeded(model) and [free.x+3,free.y+1,"east"] in model.s.site.rooms[0].doors and healthy(model),"a moved room keeps its doors and windows: "+model.state_problem())

	var saved: Dictionary={"name":"Bay","bounds":[4,0,3,2],"access":"qualified","capacity":2}
	SiteEditor.keep_unshown({"name":"Bay","kind":"r10","bounds":[4.0,0.0,3.0,2.0],"purpose":"break","doors":[[4,1,"west"]]},saved)
	check(saved.get("kind")=="r10" and saved.has("doors") and not saved.has("purpose"),"the Work rooms form of the designer keeps the doors: "+str(saved))
	saved={"bounds":[4,0,4,2]}
	SiteEditor.keep_unshown({"kind":"r10","bounds":[4,0,3,2],"doors":[[6,1,"east"]]},saved)
	check(not saved.has("doors") and saved.kind=="r10","but not when it moved the walls")

func settle() -> void:
	for frame in 3: await process_frame

func the_tool() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	set_cash(game.model,60000)
	Placement.place(game.model,"r10",Vector2i(4,0))
	game.set_build_mode(true)
	game.hud.rooms_button.pressed.emit()
	var cards: Array=game.hud.shelf.cards.get_children().filter(func(card): return card.has_meta("opening"))
	check(cards.size()==2 and cards.all(func(card): return card.icon!=null),"the room shelf has a door and a window")
	cards[0].pressed.emit()
	check(game.site_build_id=="door" and not game.hud.shelf.visible and game.hud.rotate_button.is_visible_in_tree(),"the card puts the door in hand, with a button that turns it")
	game.hover=Vector2i(3,1)
	game.placement_rotation=0
	game.update_placement()
	check(game.placement_rotation==3 and game.placement_error.is_empty(),"the nearest wall is chosen by itself: %d %s" % [game.placement_rotation,game.build_hint.text])
	game.hover=Vector2i(4,0)
	game.update_placement()
	game.floor_camera.rotate_tool()
	check(game.placement_rotation==2 and game.placement_error.contains("dock door"),"turning goes to the next wall: "+game.build_hint.text)
	game.hover=Vector2i(4,1)
	game.placement_rotation=1
	game.update_placement()
	game.activate_floor_tile(Vector2i(4,1))
	check(game.model.walking_step_allowed(Vector2i(4,1),Vector2i(3,1)) and game.site_build_id=="door","a click puts it in and the tool stays")
	game.activate_floor_tile(Vector2i(4,1))
	check(game.model.walking_step_allowed(Vector2i(4,1),Vector2i(3,1)) and game.status.text.contains("way out") and game.status.text.contains("Click again"),"the first click on a door only warns: "+game.status.text)
	game.activate_floor_tile(Vector2i(4,1))
	check(not game.model.walking_step_allowed(Vector2i(4,1),Vector2i(3,1)),"the second walls it up")
	game.placement_tool.layout_history_step(false)
	check(game.model.walking_step_allowed(Vector2i(4,1),Vector2i(3,1)) and game.site_build_id.is_empty(),"undo from the floor brings it back")
	L.select_locale("es")
	game.begin_site_build("window")
	check(game.build_hint.text.contains("pared"),"Spanish: "+game.build_hint.text)
	game.hover=Vector2i(5,0)
	game.placement_rotation=2
	game.update_placement()
	check(game.build_hint.text.contains("Ventana en una pared"),"Spanish name and price: "+game.build_hint.text)
	game.activate_floor_tile(Vector2i(5,0))
	check(game.status.text.begins_with("Ventana abierta"),"Spanish answer: "+game.status.text)
	game.queue_redraw()
	await settle()
	L.select_locale("en")
	game.queue_free()
	await settle()
