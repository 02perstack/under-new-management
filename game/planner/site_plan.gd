extends Container
## T-110: the site designer's plan, drawn as the floor the game plays on. Every tile is a real button laid over its
## diamond, so the keyboard and a screen reader reach it; this container draws what stands there behind them.
## It answers the few questions the floor's drawing code asks of a running shift (site_width, floor_has, s.site).
signal pointed(cell: Vector2i, point: Vector2, phase: String)
signal played(minute: int)
## The pointer or the keyboard reached or left a tile.
signal aimed

const LayoutTest=preload("res://game/sim/layout_trial.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const CrewLook=preload("res://game/render/crew_look.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const FloorGeometry=preload("res://game/render/floor_geometry.gd")
const SpriteArt=preload("res://game/render/sprite_art.gd")
const Terrain=preload("res://game/sim/planner_terrain.gd")
const Rooms=preload("res://game/sim/planner_rooms.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const Model=preload("res://game/sim/simulation.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const Builder=preload("res://game/ui/builder_actions.gd")
const HALF=Vector2(31,15.5)
## Room above the back corner for walls and tall machines, and below the front corner for name plates.
const HEADROOM=64.0
const FOOTROOM=26.0
const NOWHERE=Vector2i(-1,-1)
const ZONE_TINTS={"storage":Color("e0a63c"),"handoff":Color("4e8fc9"),"aisle":Color("6fae7f")}

var columns: int=1
var rows: int=1
var zoom: float=0.9
var s: Dictionary={"site":{}}
var draft: Dictionary={}
var zones: Dictionary={}
var structure: Dictionary={}
## What is selected, as ["stations"|"workers", index] or ["zones", tile]. `picked` is it when it is one thing, else empty.
var selected=Builder.new()
var picked: Array:
	get: return selected.single()
	set(value): selected.items=[value] if not value.is_empty() else []
## Two opposite corners of the box that is being drawn round things, or empty. `marked` is the tile a check points at.
var box: Array=[]
## Where the pointer was last on the plan.
var pointer=Vector2.ZERO
var marked=Vector2i(-1,-1)
## While something is dragged: how far it has moved, in tiles.
var shift=Vector2i.ZERO
var underlay_drawing: Callable
## Set while the building's outline is worked out: a wall inside it is drawn as a block, not as a hole with a rim.
var inner_as_floor: bool=false
## A tested shift: its minutes as recorded, the one shown now, and what the floor shows about it afterwards.
var frames: Array=[]
var minute: float=0.0
var pace: float=0.0
var layer: String=""
var walked: Dictionary={}
var notes: Dictionary={}
## What a tool is about to place, following the pointer, the keyboard or a dragged card; and why it cannot stand there.
var ghost: Dictionary={}
var ghost_kind: String="stations"
var ghost_cell=NOWHERE
var ghost_problem: Callable
## The way of the work through what is in the hand or being dragged, as [from tile, to tile] (#1904).
var flow: Array=[]
## The heads of the arrows as they were last drawn, tip first.
var arrows: Array[PackedVector2Array]=[]
## The floor of what was just placed: there the preview waits until the pointer is somewhere else (#2190).
var just_placed=Rect2i()
var warnings: Array=[]
var remarks: Array=[]    # what the crew says about places: [{"cell","text","fear"}]
var geometry=FloorGeometry.new()
var walls=WallView.new()
var plates: Array[Rect2]=[]

class Tile extends Button:
	## Only the diamond answers to the mouse; the corners of the rectangle belong to the neighbours.
	func _has_point(point: Vector2) -> bool:
		var from_middle: Vector2=((point-size/2.0)/(size/2.0)).abs()
		return from_middle.x+from_middle.y<=1.0
	## The note about a tile stands at the edge of the plan, never beside the pointer (#2191).
	func _get_tooltip(_at: Vector2) -> String: return ""

func site_width() -> int: return columns
func site_height() -> int: return rows
func cell_vec(value) -> Vector2i: return Vector2i(int(value[0]),int(value[1]))
func receiving_cell() -> Vector2i: return cell_vec(s.site.receiving)
func dispatch_cell() -> Vector2i: return cell_vec(s.site.dispatch)

func floor_has(cell: Vector2i) -> bool:
	if inner_as_floor and structure.has(cell): return true
	return cell.x>=0 and cell.y>=0 and cell.y<s.site.mask.size() and str(s.site.mask[cell.y]).substr(cell.x,1)=="."

func iso(cell: Vector2) -> Vector2:
	return Vector2(rows*HALF.x,HEADROOM+HALF.y)*zoom+Vector2((cell.x-cell.y)*HALF.x,(cell.x+cell.y)*HALF.y)*zoom

func cell_at(point: Vector2) -> Vector2i:
	var flat: Vector2=(point/zoom-Vector2(rows*HALF.x,HEADROOM+HALF.y))/HALF
	return Vector2i(roundi((flat.x+flat.y)/2.0),roundi((flat.y-flat.x)/2.0))

func _get_minimum_size() -> Vector2:
	return Vector2((columns+rows)*HALF.x,(columns+rows)*HALF.y+HEADROOM+FOOTROOM)*zoom

func _ready() -> void: set_process(false)

func _notification(what: int) -> void:
	if what!=NOTIFICATION_SORT_CHILDREN: return
	for index in get_child_count():
		fit_child_in_rect(get_child(index),Rect2(iso(Vector2(index%columns,int(index/float(columns))))-HALF*zoom,HALF*2.0*zoom))
	queue_redraw()

## Largest size at which the whole plan shows in `room`.
func whole_zoom(room: Vector2) -> float:
	var whole: Vector2=_get_minimum_size()/zoom
	room-=Vector2(2,2) # a rounded size that is one pixel over brings scroll bars, which make the room smaller still
	return clampf(minf(room.x/whole.x,room.y/whole.y),0.4,2.0)

func set_zoom(next: float) -> void:
	if is_equal_approx(next,zoom): return
	zoom=next
	update_minimum_size()
	queue_sort()

## One button per tile. They are kept while the size stays the same, so a drag and the keyboard focus survive an edit.
## Returns whether the buttons are new.
func lay_out(across: int, deep: int) -> bool:
	if across==columns and deep==rows and get_child_count()==across*deep: return false
	columns=across
	rows=deep
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var clear=StyleBoxEmpty.new()
	for index in columns*rows:
		var tile=Tile.new()
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]: tile.add_theme_stylebox_override(state,clear)
		tile.clip_text=true
		tile.mouse_filter=Control.MOUSE_FILTER_PASS # the wheel and the middle button go on to the view around the plan
		# The letter on a tile is drawn with the floor, so that walls and machines stand in front of it.
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]: tile.add_theme_color_override(state,Color.TRANSPARENT)
		tile.gui_input.connect(func(event: InputEvent): mouse(tile,event))
		for moment in [tile.mouse_entered,tile.mouse_exited,tile.focus_entered,tile.focus_exited]:
			moment.connect(queue_redraw)
			moment.connect(aimed.emit)
		add_child(tile)
	for index in get_child_count():
		var cell=Vector2i(index%columns,int(index/float(columns)))
		for side in [["left",Vector2i.LEFT],["right",Vector2i.RIGHT],["top",Vector2i.UP],["bottom",Vector2i.DOWN]]:
			var next: Vector2i=cell+side[1]
			var inside: bool=next.x>=0 and next.y>=0 and next.x<columns and next.y<rows
			get_child(index).set("focus_neighbor_"+side[0],get_child(index).get_path_to(tile_at(next) if inside else get_child(index)))
	update_minimum_size()
	queue_sort()
	return true

func tile_at(cell: Vector2i) -> Button: return get_child(cell.y*columns+cell.x)

## The tile under the pointer, else the one the keyboard is on.
func aimed_cell() -> Vector2i:
	for test in ["is_hovered","has_focus"]:
		for index in get_child_count():
			if get_child(index).call(test): return Vector2i(index%columns,int(index/float(columns)))
	return NOWHERE

## The machine or person that the pointer or the keyboard is on, as a click there finds it.
func aimed_item() -> Array:
	var cell: Vector2i=aimed_cell()
	return item_at(pointer) if cell!=NOWHERE and tile_at(cell).is_hovered() else standing(draft,cell)

## A held button keeps getting the mouse, so its movement tells which tile the pointer is over now.
func mouse(tile: Button, event: InputEvent) -> void:
	var phase: String=""
	if event is InputEventMouse: pointer=tile.position+event.position
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT: phase=("add" if event.shift_pressed else "press") if event.pressed else "release"
	elif event is InputEventKey and event.shift_pressed and not event.echo and event.is_action_pressed("ui_accept"):
		tile.accept_event()
		var cell=Vector2i(tile.get_index()%columns,int(tile.get_index()/float(columns)))
		pointed.emit(cell,iso(Vector2(cell)),"add")
		pointed.emit(cell,iso(Vector2(cell)),"release")
		return
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT: phase="drag"
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed: phase="cancel"
	if phase.is_empty(): return
	var point: Vector2=tile.position+event.position
	tile.accept_event()
	pointed.emit(cell_at(point),point,phase)

static func items(plan: Dictionary, kind: String) -> Array:
	var list=plan.get(kind,[])
	return list if list is Array and list.all(func(item): return item is Dictionary) else []

## Size on the floor as it stands: a quarter turn swaps the sides.
static func size_of(item: Dictionary) -> Vector2i:
	var size=item.get("footprint",[1,1])
	if not size is Array or size.size()!=2: return Vector2i.ONE
	return Vector2i(int(size[1]),int(size[0])) if int(item.get("rotation",0))%2==1 else Vector2i(int(size[0]),int(size[1]))

static func corner(item: Dictionary) -> Vector2i: return Vector2i(int(item.get("x",0)),int(item.get("y",0)))

## The machine or person on a tile as ["stations"|"workers", index], or empty.
static func standing(plan: Dictionary, cell: Vector2i) -> Array:
	for index in items(plan,"stations").size():
		var item: Dictionary=plan.stations[index]
		if Rect2i(corner(item),size_of(item)).has_point(cell): return ["stations",index]
	for index in items(plan,"workers").size():
		if corner(plan.workers[index])==cell: return ["workers",index]
	return []

## The same for every tile at once, without what is in `skip`: {tile: ["stations"|"workers", index]}.
static func all_standing(plan: Dictionary, skip: Array=[]) -> Dictionary:
	var found: Dictionary={}
	for kind in ["workers","stations"]: # a machine goes before a person, and the first before the next
		var list: Array=items(plan,kind)
		for index in range(list.size()-1,-1,-1):
			if [kind,index] in skip: continue
			var size: Vector2i=size_of(list[index]) if kind=="stations" else Vector2i.ONE
			for y in size.y:
				for x in size.x: found[corner(list[index])+Vector2i(x,y)]=[kind,index]
	return found

## What the pointer is on: pictures are taller than their tile, so the tiles in front of the point are tried first.
func item_at(point: Vector2) -> Array:
	for lift in [40,30,20,10,0]:
		var found: Array=standing(draft,cell_at(point+Vector2(0,lift)*zoom))
		if not found.is_empty(): return found
	return []

## The rooms without the windows that cannot be drawn, or none when something else is wrong with one.
static func sound_rooms(site: Dictionary) -> Array:
	var rooms=site.get("rooms",[])
	if not rooms is Array or not rooms.all(func(room): return room is Dictionary): return []
	var bare: Array=rooms.map(func(room): return room.merged({"windows":[]},true))
	if Rooms.parse(site.merged({"rooms":bare},true)).has("error"): return []
	return rooms.map(func(room):
		var windows: Array=room.windows if room.get("windows") is Array else []
		return room.merged({"windows":windows.filter(func(window): return Rooms.valid_openings(room.merged({"windows":[window]},true),site,"windows"))},true))

func show_plan(plan: Dictionary, zone_tiles: Dictionary, structure_tiles: Dictionary) -> void:
	draft=plan
	# An unfinished plan is drawn too: what cannot be drawn yet is left out of this copy.
	var site: Dictionary=plan.site.duplicate()
	site.mask=site.mask.map(func(row): return str(row).left(columns).rpad(columns,"#"))
	for door in ["receiving","dispatch"]:
		if site[door].size()!=2: site[door]=[-1,-1]
	if Terrain.parse(plan.site).has("error"): site.terrain=[]
	if not Rooms.valid_windows(site):
		site.windows=(site.windows if site.windows is Array else []).filter(func(window): return Rooms.valid_windows(site.merged({"windows":[window]},true)))
	if Rooms.parse(site).has("error"): site.rooms=sound_rooms(site)
	s={"site":site}
	zones=zone_tiles
	structure=structure_tiles
	queue_redraw()

## Plays the recorded minutes in 4 to 12 seconds; at rest it shows the last one.
func play(film: Array, still: bool=false) -> void:
	frames=film
	minute=float(film.size()-1) if still else 0.0
	pace=0.0 if still or film.size()<2 else (film.size()-1)/clampf(film.size()/18.0,4.0,12.0)
	set_process(pace>0.0)
	queue_redraw()
	played.emit(int(minute))

func stop_play() -> void:
	frames=[]
	remarks=[]
	layer=""
	set_process(false)
	queue_redraw()

func _process(delta: float) -> void:
	if frames.is_empty(): return
	minute=minf(minute+delta*pace,frames.size()-1.0)
	if minute>=frames.size()-1.0:
		pace=0.0
		set_process(false)
	queue_redraw()
	played.emit(int(minute))

## Where a person is on the plan: at their start, or walking along in the film.
func crew_at(index: int) -> Vector2:
	if frames.is_empty() or index>=frames[0].crew.size(): return Vector2(corner(draft.workers[index]))
	var now: int=int(minute)
	return frames[now].crew[index][0].lerp(frames[mini(now+1,frames.size()-1)].crew[index][0],minute-now)

func diamond(cell: Vector2, fill: Color, edge: Color=Color.TRANSPARENT, line: float=2.0) -> void:
	var at: Vector2=iso(cell)
	var corners=PackedVector2Array([at-Vector2(0,HALF.y)*zoom,at+Vector2(HALF.x,0)*zoom,at+Vector2(0,HALF.y)*zoom,at-Vector2(HALF.x,0)*zoom])
	if fill.a>0: draw_colored_polygon(corners,fill)
	corners.append(corners[0])
	if edge.a>0: draw_polyline(corners,edge,line,true)

func block(cell: Vector2, height: float, share: float, face: Color, top: Color) -> void:
	var at: Vector2=iso(cell)
	var side: Vector2=HALF*share*zoom
	var up=Vector2(0,-height*zoom)
	draw_colored_polygon(PackedVector2Array([at+Vector2(-side.x,0),at+Vector2(0,side.y),at+Vector2(0,side.y)+up,at+Vector2(-side.x,0)+up]),face)
	draw_colored_polygon(PackedVector2Array([at+Vector2(side.x,0),at+Vector2(0,side.y),at+Vector2(0,side.y)+up,at+Vector2(side.x,0)+up]),face.darkened(0.14))
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-side.y)+up,at+Vector2(side.x,0)+up,at+Vector2(0,side.y)+up,at+Vector2(-side.x,0)+up]),top)

## Where a name may stand, nearest first: across in halves of its width, down in lines.
const ASIDE=[[0,0],[0,1],[0,-1],[-1,0],[1,0],[-1,1],[1,1],[-1,-1],[1,-1],[0,2],[0,-2]]

## A name on a small plate, centred on a point.
## A name gives way to the names already drawn: it moves aside, and is left out only where nothing near is free. The machine under the pointer or picked is named first.
func plate(at: Vector2, words: String, fill: Color=UiTheme.CREAM, gives_way: bool=false) -> void:
	var font: Font=get_theme_default_font()
	var size: int=roundi(get_theme_default_font_size()*0.8)
	var wide: float=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var box=Rect2(at-Vector2(wide/2.0+5.0,size*0.7),Vector2(wide+10.0,size*1.35))
	if gives_way:
		var free: Array=ASIDE.map(func(step): return Rect2(box.position+Vector2(step[0]*box.size.x*0.55,step[1]*(box.size.y+1.0)),box.size)).filter(
			func(place): return not plates.any(func(other): return other.grow(-1.0).intersects(place)))
		if free.is_empty(): return
		box=free[0]
	plates.append(box)
	draw_style_box(UiTheme.panel_style(fill,4,Color.TRANSPARENT,1,0),box)
	draw_string(font,Vector2(box.position.x+5.0,box.position.y+size*1.02),words,HORIZONTAL_ALIGNMENT_LEFT,-1,size,UiTheme.INK)

func station_name(item: Dictionary) -> String:
	return LayoutTest.shown_name(str(item.get("name",Model.TYPES[clampi(int(item.get("kind",0)),0,Model.TYPES.size()-1)])))

func _draw() -> void:
	if not s.site.has("mask") or get_child_count()==0: return
	geometry.prepare(columns,rows,s.site.mask)
	draw_set_transform(iso(Vector2.ZERO),0.0,Vector2.ONE*zoom)
	draw_mesh(geometry.mesh,null)
	draw_multiline(geometry.seams,Color("a59e8e"))
	draw_set_transform(Vector2.ZERO)
	if underlay_drawing.is_valid(): underlay_drawing.call()
	FloorArt.draw_floors(self,self,zoom)
	for region in s.site.get("terrain",[]):
		for y in int(region.bounds[3]):
			for x in int(region.bounds[2]): diamond(Vector2(int(region.bounds[0])+x,int(region.bounds[1])+y),Color("8f8a76",0.5))
	for cell in zones: diamond(cell,Color(ZONE_TINTS[zones[cell]],0.42),ZONE_TINTS[zones[cell]].darkened(0.25),1.0)
	if layer=="walking" and not walked.is_empty():
		var most: float=walked.values().max()
		for cell in walked: diamond(cell,Color("e8743b",0.12+0.68*walked[cell]/most))
	for index in get_child_count():
		if get_child(index).text not in ["S","H","A","U"]: continue
		var size: int=roundi(get_theme_default_font_size()*0.9)
		draw_string(get_theme_default_font(),iso(Vector2(index%columns,int(index/float(columns))))+Vector2(-size*0.33,size*0.36),get_child(index).text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,UiTheme.INK)
	for door in [receiving_cell(),dispatch_cell()]: diamond(door,Color("f4bb61"),UiTheme.INK)
	inner_as_floor=true
	var edges: Array=walls.segments(self)
	inner_as_floor=false
	walls.draw(self,iso,zoom,edges,false)
	for link in items(draft,"links"):
		var points: Array=link.get("route",[]) if link.get("route",[]).size()>1 else [link.get("from",[]),link.get("to",[])]
		if points.any(func(point): return not point is Array or point.size()!=2): continue
		var line=PackedVector2Array(points.map(func(point): return iso(Vector2(cell_vec(point)))))
		draw_polyline(line,UiTheme.INK,5.0*zoom,true)
		draw_polyline(line,Color("e8743b"),2.5*zoom,true)
	draw_items()
	walls.draw(self,iso,zoom,edges,true)
	draw_selection()
	draw_names()
	draw_remarks()
	if frames.is_empty(): draw_warnings()
	draw_ghost()
	if shift!=Vector2i.ZERO: draw_flow()

## Machines, people, walls and columns from the back to the front.
func draw_items() -> void:
	var order: Array=[]
	for cell in structure: order.append([float(cell.x+cell.y),structure[cell],cell])
	for kind in ["stations","workers"]:
		for index in items(draft,kind).size():
			var item: Dictionary=draft[kind][index]
			var moved: bool=selected.has(kind,index)
			var at: Vector2i=corner(item)+(shift if moved else Vector2i.ZERO)
			if kind=="workers" and not frames.is_empty():
				var seen: Dictionary=item.duplicate()
				if index<frames[0].crew.size(): seen.task=frames[int(minute)].crew[index][1]
				order.append([crew_at(index).x+crew_at(index).y,kind,crew_at(index),seen,false])
				continue
			order.append([at.x+at.y+(size_of(item).x+size_of(item).y-2)/2.0,kind,at,item,moved])
	order.sort_custom(func(a,b): return a[0]<b[0])
	for entry in order:
		var cell=entry[2]
		match entry[1]:
			"wall": block(cell,34,1.0,WallView.WALL_FACE,WallView.CAP)
			"column": block(cell,40,0.4,Color("b0a893"),Color("d8d2c2"))
			"door": diamond(cell,Color("75866b"),UiTheme.INK)
			"stations":
				var size: Vector2i=size_of(entry[3])
				for y in size.y:
					for x in size.x: diamond(cell+Vector2i(x,y),Color("ffd98a") if entry[4] else Color("d9cbb0"),UiTheme.INK if entry[4] else Color.TRANSPARENT)
				# The tile where people stand to work the machine.
				var turn: int=clampi(int(entry[3].get("rotation",0)),0,3)
				diamond(Model.service_tile(cell,turn,Vector2i(size.y,size.x) if turn%2==1 else size),Color("0f6f66",0.22),Color("0f6f66"),1.5)
				var corners: Dictionary=SpriteArt.footprint_corners(self,cell,size)
				MachineArt.draw(self,entry[3],corners.corners,corners.view_size,zoom)
			"workers":
				if entry[4]: diamond(cell,Color("ffd98a"),UiTheme.INK)
				CrewLook.draw_worker(self,iso(cell),zoom,entry[3],null)

## A tick on each thing of a group and on each chosen area tile, and the box while it is drawn.
func draw_selection() -> void:
	for id in selected.items:
		if id[0]!="zones" and (selected.items.size()<2 or id[1]>=items(draft,id[0]).size()): continue
		var at: Vector2
		if id[0]=="zones":
			at=iso(Vector2(id[1]+shift))
			diamond(Vector2(id[1]+shift),Color("ffd98a",0.55),UiTheme.INK,2.5)
		else:
			var item: Dictionary=draft[id[0]][id[1]]
			at=iso(Vector2(corner(item)+shift)+Vector2(size_of(item)-Vector2i.ONE)/2.0)-Vector2(0,40)*zoom
		draw_circle(at,8.0,UiTheme.INK)
		draw_polyline(PackedVector2Array([at+Vector2(-4,0),at+Vector2(-1,3.5),at+Vector2(4,-3.5)]),UiTheme.CREAM,2.5,true)
	if box.size()<2: return
	var from=Vector2(mini(box[0].x,box[1].x),mini(box[0].y,box[1].y))-Vector2(0.5,0.5)
	var to=Vector2(maxi(box[0].x,box[1].x),maxi(box[0].y,box[1].y))+Vector2(0.5,0.5)
	var round_it=PackedVector2Array([iso(from),iso(Vector2(to.x,from.y)),iso(to),iso(Vector2(from.x,to.y))])
	draw_colored_polygon(round_it,Color("ffd98a",0.25))
	round_it.append(round_it[0])
	draw_polyline(round_it,UiTheme.INK,2.5,true)

func draw_names() -> void:
	plates.clear()
	plate(iso(receiving_cell()),L.t("Entry"))
	plate(iso(dispatch_cell()),L.t("Exit"),UiTheme.CREAM,true) # both can stand on one tile
	var order: Array=range(items(draft,"stations").size())
	var under: Array=[]
	for index in get_child_count():
		if get_child(index).is_hovered(): under=standing(draft,Vector2i(index%columns,int(index/float(columns))))
	var first=func(index): return selected.has("stations",index) or under==["stations",index]
	for index in order.filter(first)+order.filter(func(index): return not first.call(index)):
		var item: Dictionary=draft.stations[index]
		var at: Vector2i=corner(item)+(shift if selected.has("stations",index) else Vector2i.ZERO)
		var words: String=station_name(item)
		if layer=="machines" and notes.has(index): words+=" · "+notes[index]
		var busy: bool=not frames.is_empty() and index in frames[int(minute)].busy
		if busy: words+=" · "+L.t("Working")
		plate(iso(Vector2(at+size_of(item))-Vector2(0.5,0.5)),words,Color("bfe3d8") if busy else UiTheme.CREAM,true)
	for id in selected.items:
		if id[0]=="workers" and id[1]<items(draft,"workers").size(): plate(iso(corner(draft.workers[id[1]])+shift)+Vector2(0,14)*zoom,str(draft.workers[id[1]].get("name","")),UiTheme.CREAM,true)
	if floor_or_wall(marked): diamond(marked,Color("f4bb61",0.35),Color("c9503c"),4.0)
	for index in get_child_count():
		var tile: Button=get_child(index)
		if tile.has_focus(): diamond(Vector2(index%columns,int(index/float(columns))),Color.TRANSPARENT,Color("1a4bd0"),3.5)
		elif tile.is_hovered(): diamond(Vector2(index%columns,int(index/float(columns))),Color(1,1,1,0.25),UiTheme.INK)

## A place that several people talk about gets one plate under the other.
func draw_remarks() -> void:
	var said: Dictionary={}
	for remark in remarks:
		said[remark.cell]=int(said.get(remark.cell,0))+1
		plate(iso(remark.cell)+Vector2(0,18*said[remark.cell])*zoom,remark.text,Color("ffd9cc") if remark.fear else Color("bfe3d8"))

## A mark on what is wrong, with the words where they are short enough to stand on the plan.
func draw_warnings() -> void:
	for row in warnings:
		var at: Vector2=iso(row.cell)-Vector2(0,44)*zoom
		if row.has("station"): plate(at,row.text,Color("ffd9cc"))
		else:
			draw_circle(at,9.0,UiTheme.INK)
			draw_circle(at,7.5,Color("ffb49a"))
			draw_string(UiTheme.strong_font(),at+Vector2(-2.5,5),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,14,UiTheme.INK)

func draw_ghost() -> void:
	if ghost.is_empty(): return
	var cell: Vector2i=ghost_cell if ghost_cell!=NOWHERE else aimed_cell()
	if not floor_or_wall(cell) or just_placed.has_point(cell): return
	just_placed=Rect2i()
	var size: Vector2i=size_of(ghost)
	var problem: String=ghost_problem.call(cell)
	var tint=Color("2e9c90") if problem.is_empty() else Color("c9503c")
	if not ghost.has("group"): draw_held(ghost_kind,ghost,cell,tint)
	else:
		var held: Array=ghost.group.items.duplicate()
		held.sort_custom(func(a,b): return a.item.x+a.item.y<b.item.x+b.item.y)
		for entry in held: draw_held(entry.id[0],entry.item,cell+corner(entry.item),tint)
	plate(iso(Vector2(cell+size)-Vector2(0.5,0.5))+Vector2(0,12)*zoom,L.t(problem if not problem.is_empty() else "Fits here"),UiTheme.CREAM)
	draw_flow()

## An arrow for each way: the head shows the direction, and the dark edge shows it on every floor.
func draw_flow() -> void:
	arrows.clear()
	for way in flow:
		var to: Vector2=iso(Vector2(way[1]))
		var along: Vector2=iso(Vector2(way[0])).direction_to(to)
		var across: Vector2=along.orthogonal()
		for coat in [[9.0,UiTheme.INK,12.0],[4.0,UiTheme.CREAM,8.0]]:
			draw_line(iso(Vector2(way[0])),to-along*14.0,coat[1],coat[0],true)
			var head: Vector2=to-along*(12.0-coat[2])*0.5
			arrows.append(PackedVector2Array([head,head-along*coat[2]*1.7+across*coat[2],head-along*coat[2]*1.7-across*coat[2]]))
			draw_colored_polygon(arrows[-1],coat[1])

func draw_held(kind: String, item: Dictionary, cell: Vector2i, tint: Color) -> void:
	var size: Vector2i=size_of(item) if kind=="stations" else Vector2i.ONE
	for y in size.y:
		for x in size.x: diamond(Vector2(cell+Vector2i(x,y)),Color(tint,0.55),tint.darkened(0.3))
	if kind=="workers": CrewLook.draw_worker(self,iso(cell),zoom,item,null)
	elif kind=="stations":
		var turn: int=clampi(int(item.get("rotation",0)),0,3)
		diamond(Model.service_tile(cell,turn,Vector2i(size.y,size.x) if turn%2==1 else size),Color(tint,0.2),tint,1.5)
		var corners: Dictionary=SpriteArt.footprint_corners(self,cell,size)
		MachineArt.draw(self,item,corners.corners,corners.view_size,zoom)

func floor_or_wall(cell: Vector2i) -> bool: return cell.x>=0 and cell.y>=0 and cell.x<columns and cell.y<rows
