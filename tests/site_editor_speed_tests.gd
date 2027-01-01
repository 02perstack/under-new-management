extends "res://tests/test_case.gd"

## #1888, ACC-6500: painting follows the mouse on every size of plan. A stroke is kept in memory, redraws only the tiles
## it changed and is written once when it ends, however it ends.
const Editor=preload("res://game/planner/site_editor.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
## The most that one painted tile may take, as the middle of all painted tiles.
const TILE_MS=16.0
## The most that letting go may take, which is also the wait after a single click.
const END_MS=200.0
const Checks=preload("res://game/sim/scenario_preflight.gd")

var editor: Editor
var source: TextEdit

func plan() -> Dictionary: return JSON.parse_string(source.text)

func point(cell: Vector2i, phase: String) -> void: editor.point_at(cell,editor.grid.iso(Vector2(cell)),phase)

## A square floor with machines, people and areas, filled from the back.
static func site(side: int, machines: int, people: int) -> String:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site={"width":side,"height":side,"receiving":[0,side-1],"dispatch":[side-1,side-1],"mask":[],"zones":{"storage":[],"aisle":[]}}
	for y in side:
		draft.site.mask.append(".".repeat(side))
		draft.site.zones.storage.append([side-1,y] if y<side-1 else [side-2,y])
		draft.site.zones.aisle.append([side-3,y])
	draft.stations=range(machines).map(func(index): return {"kind":index%3,"x":(index*2)%(side-4),"y":int(index*2/float(side-4))*2,"footprint":[1,1]})
	draft.workers=range(people).map(func(index): return {"name":"P%d" % index,"skills":[0,1,2],"hourly_wage":30,"x":1+(index*2)%(side-4),"y":int(index*2/float(side-4))*2})
	return JSON.stringify(draft,"\t")

## What the plan shows: every tile, what stands there and what is marked.
func shown() -> Array:
	return editor.grid.get_children().map(func(tile): return [tile.text,tile.tooltip_text,tile.accessibility_name,tile.modulate.a])+[editor.grid.zones,editor.grid.structure,editor.grid.s.site.mask,editor.stood]

func speed() -> void:
	for size in [["small",12,4,4],["well filled",16,32,30],["largest",24,32,50]]:
		editor.open_plan(site(size[1],size[2],size[3]))
		await process_frame
		var tiles: Array=[]
		var ends: Array=[]
		for tool in ["wall","storage","floor"]:
			editor.use_tool(tool)
			for column in 3:
				var row: int=size[1]-2-column
				point(Vector2i(1,row),"press")
				for x in range(2,size[1]-3):
					var began: int=Time.get_ticks_usec()
					point(Vector2i(x,row),"drag")
					tiles.append((Time.get_ticks_usec()-began)/1000.0)
				var began: int=Time.get_ticks_usec()
				point(Vector2i(size[1]-4,row),"release")
				ends.append((Time.get_ticks_usec()-began)/1000.0)
				await process_frame
		tiles.sort()
		ends.sort()
		print("Painting, %s site of %d x %d: %.1f ms for one tile, %.1f ms to end a stroke (middle of %d and %d)" % [size[0],size[1],size[1],tiles[tiles.size()/2],ends[ends.size()/2],tiles.size(),ends.size()])
		check(tiles[tiles.size()/2]<=TILE_MS,"One painted tile on the %s site takes at most %d ms: %.1f" % [size[0],TILE_MS,tiles[tiles.size()/2]])
		check(ends[ends.size()/2]<=END_MS,"Letting go on the %s site takes at most %d ms: %.1f" % [size[0],END_MS,ends[ends.size()/2]])

## The one search for the whole floor gives the same answer as a way there and a way back for each tile.
func same_reach() -> void:
	for one_way in [false,true]:
		var draft: Dictionary=JSON.parse_string(site(12,4,4))
		for y in 12: if y!=6: draft.site.mask[y]=draft.site.mask[y].left(8)+"#"+draft.site.mask[y].substr(9)
		draft.site.zones={"aisle":[[8,6]]}
		if one_way: draft.site.aisle_rules=[{"tile":[8,6],"direction":"east","width":1}]
		draft.site.dispatch=[1,11]
		var result: Dictionary=Scenario.parse(JSON.stringify(draft))
		check(result.has("model"),"The plan is read: "+str(result.get("error","")))
		if not result.has("model"): continue
		var model=result.model
		var ways: Dictionary=model.path_context()
		ways.single=false
		var entry: Vector2i=model.receiving_cell()
		var beyond: int=0
		for index in 144:
			var cell=Vector2i(index%12,int(index/12.0))
			var both: bool=not model.blocked(cell) and (cell==entry or not model.path_between(entry,cell).is_empty() and not model.path_between(cell,entry).is_empty())
			check(Checks.reachable(model,cell,ways)==both,"Tile %s is reached as before (one way: %s)." % [cell,one_way])
			if both and cell.x>8: beyond+=1
		check((beyond==0)==one_way,"A one-way aisle cuts off the other side: %d tiles" % beyond)

## #1904: the estimate follows a machine over the plan as quickly as a painted tile.
func looking_ahead() -> void:
	for size in [["small",12,4,4],["well filled",16,32,30],["largest",24,30,50]]:
		editor.open_plan(site(size[1],size[2],size[3]))
		editor.use_tool("machine:m50")
		await process_frame
		var tiles: Array=[]
		for x in range(1,size[1]-4):
			var began: int=Time.get_ticks_usec()
			editor.show_note(Vector2i(x,size[1]-3))
			tiles.append((Time.get_ticks_usec()-began)/1000.0)
		check(editor.note.text.contains("Estimate") and not editor.grid.flow.is_empty(),"The %s site has an estimate: %s" % [size[0],editor.note.text])
		var first: float=tiles[0]
		tiles.sort()
		print("Estimate, %s site: %.1f ms for one tile, %.1f ms for the first" % [size[0],tiles[tiles.size()/2],first])
		check(tiles[tiles.size()/2]<=TILE_MS,"One estimate on the %s site takes at most %d ms: %.1f" % [size[0],TILE_MS,tiles[tiles.size()/2]])

## Each brush: the same picture as a full redraw, one write, one step to undo.
func strokes() -> void:
	editor.open_plan(site(12,4,4))
	check(editor.grid.tile_at(Vector2i(0,11)).text=="R","The entry has its letter.")
	for tool in Editor.PAINTS:
		editor.open_plan(site(12,4,4))
		editor.use_tool(tool)
		var before: String=source.text
		var cells: Array=[Vector2i(1,0),Vector2i(1,1),Vector2i(3,0)] if tool=="wall" else ([Vector2i(9,3),Vector2i(9,4),Vector2i(9,5)] if tool=="erase" else [Vector2i(6,3),Vector2i(6,4),Vector2i(6,5)])
		point(cells[0],"press")
		for cell in cells.slice(1): point(cell,"drag")
		check(source.text==before and LayoutTest.kept()==before,"%s: nothing is written while the button is down." % tool)
		check(editor.read_draft()!=JSON.parse_string(before),"%s: the plan in memory has changed." % tool)
		var painted: Array=shown().duplicate(true)
		point(cells[-1],"release")
		check(shown()==painted,"%s: a stroke shows the same as a full redraw." % tool)
		check(source.text!=before and LayoutTest.kept()==source.text,"%s: letting go writes it." % tool)
		check(editor.undo_drafts.back().before==before,"%s: one step to undo." % tool)
		var after: String=source.text
		editor.restore_draft(editor.undo_drafts,editor.redo_drafts,false)
		check(source.text==before,"%s: undo takes the whole stroke back." % tool)
		editor.restore_draft(editor.redo_drafts,editor.undo_drafts,true)
		check(source.text==after,"%s: redo brings it back." % tool)
	editor.open_plan(site(12,4,4))
	editor.use_tool("wall")
	point(Vector2i(1,1),"press")
	point(Vector2i(0,0),"drag")
	check(editor.feedback.text.contains("Move the machine"),"A refusal is said during the stroke: "+editor.feedback.text)
	point(Vector2i(0,11),"drag")
	check(editor.feedback.text.contains("Move the entry"),"A wall never covers the entry: "+editor.feedback.text)
	point(Vector2i(0,0),"drag")
	point(Vector2i(0,0),"release")
	check(editor.feedback.text.contains("Move the machine"),"It stays after the button is up.")

## Whatever ends a stroke also writes it.
func endings() -> void:
	var press_key=func():
		var event=InputEventKey.new()
		event.keycode=KEY_TAB
		event.pressed=true
		root.push_input(event)
	var ways: Dictionary={
		"The right button":func(): point(Vector2i(3,9),"cancel"),
		"A key":press_key,
		"Another tool":func(): editor.use_tool("floor"),
		"A second press":func(): point(Vector2i(11,11),"press"),
		"Another window":func(): editor.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT),
		"Closing the game":func(): editor.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST),
		"Hiding the page":func(): editor.hide(),
		"Leaving the page":func(): root.remove_child(editor),
	}
	for way in ways:
		editor.open_plan(site(12,4,4))
		editor.use_tool("wall")
		point(Vector2i(2,9),"press")
		point(Vector2i(3,9),"drag")
		check(not plan().site.has("structure"),"The stroke is still in memory.")
		ways[way].call()
		check(plan().site.get("structure",[]).size()==2,"%s writes the stroke: %s" % [way,plan().site.get("structure")])
		check(LayoutTest.kept()==source.text,"%s keeps the plan for next time." % way)
		editor.end_stroke()
		editor.show()
	editor.free()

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
	await speed()
	await looking_ahead()
	same_reach()
	strokes()
	endings()
	if failures.is_empty(): print("PASS: ACC-6500 painting on the plan %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
