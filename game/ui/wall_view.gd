extends RefCounted
## Building and room walls for the isometric floor, with three display modes and a camera that turns
## in 90° steps. Up: every wall stands. Cutaway (default): walls whose outside faces the camera drop
## to knee-high stubs with a visible top edge; back walls keep windows and signage. Down: every wall
## becomes a floor outline. In Up and Cutaway, full walls between the camera and the selected person
## drop automatically. All geometry is in cell space; view space is cell space turned by `turn`.
const RealArt=preload("res://game/render/real_art.gd")
const Batched=preload("res://game/render/batched.gd")

const UP=0
const CUTAWAY=1
const DOWN=2
const L=preload("res://game/ui/localization.gd")
const MODE_NAMES=["Up","Cutaway","Down"]
const MODE_HELP=[
	"Walls up: every wall stands at full height with doors, windows and signage.",
	"Cutaway: walls facing you drop to knee height so rooms stay readable. Back walls stay up.",
	"Walls down: every wall becomes a floor outline for planning and measuring."
]
const FULL_HEIGHT=47.0
const STUB_HEIGHT=11.0
## Depth (view x+y) within which a wall in front of a person hides them.
const OCCLUDE_DEPTH=4.5

const WALL_FACE=Color("e2b98a")
const WALL_SIDE=Color("cf9f6c")
const ROOM_FACE=Color("f1dcbc")
const ROOM_SIDE=Color("dfc297")
const CAP=Color("fff4e2")
const INK=UiTheme.INK
const GLASS=Color("9fcfd0")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Works=preload("res://game/sim/room_works.gd")

var mode: int=CUTAWAY
var turn: int=0
var width: int=1
var height: int=1


func set_site(columns: int, rows: int) -> void:
	width=maxi(1,columns)
	height=maxi(1,rows)


func cycle() -> int:
	mode=(mode+1)%MODE_NAMES.size()
	return mode


func set_mode(value: int) -> void:
	mode=clampi(value,0,MODE_NAMES.size()-1)



## Turns the camera by `step` quarter turns (positive is clockwise on screen).
func rotate_view(step: int) -> int:
	turn=posmod(turn+step,4)
	return turn


func view_size() -> Vector2i:
	return Vector2i(width,height) if turn%2==0 else Vector2i(height,width)


func to_view(cell: Vector2) -> Vector2:
	match turn:
		1: return Vector2(height-1-cell.y,cell.x)
		2: return Vector2(width-1-cell.x,height-1-cell.y)
		3: return Vector2(cell.y,width-1-cell.x)
	return cell


func from_view(point: Vector2) -> Vector2:
	match turn:
		1: return Vector2(point.y,height-1-point.x)
		2: return Vector2(width-1-point.x,height-1-point.y)
		3: return Vector2(width-1-point.y,point.x)
	return point


func turn_vector(direction: Vector2) -> Vector2:
	match turn:
		1: return Vector2(-direction.y,direction.x)
		2: return -direction
		3: return Vector2(direction.y,-direction.x)
	return direction


## Converts a direction on screen (view space) back to cell space, e.g. for arrow keys.
func cell_direction(view_direction: Vector2i) -> Vector2i:
	var cell=Vector2(view_direction)
	match turn:
		1: cell=Vector2(view_direction.y,-view_direction.x)
		2: cell=-Vector2(view_direction)
		3: cell=Vector2(-view_direction.y,view_direction.x)
	return Vector2i(roundi(cell.x),roundi(cell.y))


func depth(cell: Vector2) -> float:
	var view=to_view(cell)
	return view.x+view.y


## A wall faces the camera when its outside (normal) points toward the viewer, i.e. +x or +y in view.
func faces_camera(segment: Dictionary) -> bool:
	var normal=turn_vector(segment.normal)
	return normal.x>0.5 or normal.y>0.5


## True when the full-height wall would hide a person standing on `cell`.
func occludes(segment: Dictionary, cell: Vector2) -> bool:
	var a=to_view(segment.a)
	var b=to_view(segment.b)
	var target=to_view(cell)
	if is_equal_approx(a.y,b.y):
		var x=target.x-target.y+a.y
		if x<minf(a.x,b.x)-0.7 or x>maxf(a.x,b.x)+0.7: return false
		var ahead=2.0*(a.y-target.y)
		return ahead>0.0 and ahead<=OCCLUDE_DEPTH
	var y=target.y-target.x+a.x
	if y<minf(a.y,b.y)-0.7 or y>maxf(a.y,b.y)+0.7: return false
	var depth_ahead=2.0*(a.x-target.x)
	return depth_ahead>0.0 and depth_ahead<=OCCLUDE_DEPTH


func wall_height(segment: Dictionary, focus=null) -> float:
	if mode==DOWN: return 0.0
	if segment.has("rise"): return float(segment.rise)*(STUB_HEIGHT if mode==CUTAWAY and faces_camera(segment) else FULL_HEIGHT) # #1943
	if mode==CUTAWAY and faces_camera(segment): return STUB_HEIGHT
	if focus is Vector2 and occludes(segment,focus): return STUB_HEIGHT
	return FULL_HEIGHT


## Building perimeter and room walls as merged, axis-aligned segments with outward normals.
func segments(model) -> Array:
	set_site(model.site_width(),model.site_height())
	var openings: Dictionary={model.receiving_cell():true,model.dispatch_cell():true}
	var building: Array=[]
	for y in height:
		for x in width:
			var cell=Vector2i(x,y)
			if not model.floor_has(cell) or openings.has(cell): continue
			for direction in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				if not model.floor_has(cell+direction): building.append([cell,direction])
	var result: Array=merge(building,"building","")
	var rising: Dictionary=Works.rising(model)
	for room in model.s.get("site",{}).get("rooms",[]):
		var edges: Array=[]
		for edge in PlannerRooms.room_edges(model,room):
			if not edge[2] and model.floor_has(edge[0]) and model.floor_has(edge[0]+edge[1]):
				edges.append([edge[0],edge[1]])
		var sides: Array=merge(edges,"room",str(room.get("name","")))
		var id: int=result.size() # unique per room, even when two rooms share a name
		for side in sides:
			side.room=id
			if rising.has(side.name): side.rise=rising[side.name]
			if room.get("look",{}).has("wall"): side.paint=PlannerRooms.finish_of(room,"wall").colour
		result.append_array(sides)
	for plan in Works.planned(model): # #1943: the walls a resize is building
		var stands: Array=PlannerRooms.room_edges(model,Works.room_of(model.s,{"link":plan[0].name})).map(func(edge): return [edge[0],edge[1]])
		var edges: Array=PlannerRooms.room_edges(model,plan[0]).filter(func(edge): return not edge[2] and [edge[0],edge[1]] not in stands and model.floor_has(edge[0]) and model.floor_has(edge[0]+edge[1]))
		for side in merge(edges,"room",""): result.append(side.merged({"room":result.size(),"rise":plan[1],"planned":true}))
	# #1935: the windows a builder put in, as the middle of each pane on its wall.
	var panes: Array=window_middles(model.s.get("site",{}))
	if not panes.is_empty():
		for segment in result: segment.panes=panes.filter(func(pane): return is_equal_approx(segment.a.distance_to(pane)+pane.distance_to(segment.b),segment.a.distance_to(segment.b)))
	return result


static func window_middles(site: Dictionary) -> Array:
	var records: Array=site.get("windows",[]).duplicate()
	for room in site.get("rooms",[]): records.append_array(room.get("windows",[]))
	return records.map(func(record): return Vector2(int(record[0]),int(record[1]))+Vector2(PlannerRooms.DOOR_DIRECTIONS[record[2]])*0.5)


## Where the builder's windows stand in a wall, in tiles from its start.
static func middles(segment: Dictionary) -> Array: return segment.get("panes",[]).map(func(pane): return segment.a.distance_to(pane))


## Glass with a frame at full height, a light strip on a low wall, and a mark on an outline.
func draw_panes(canvas: CanvasItem, iso: Callable, zoom: float, segment: Dictionary, lift: float) -> void:
	for pane in segment.get("panes",[]):
		var reach: Vector2=(segment.b-segment.a).normalized()*PlannerRooms.PANE_REACH
		var left: Vector2=iso.call(pane-reach)
		var right: Vector2=iso.call(pane+reach)
		if lift<FULL_HEIGHT:
			var top:=Vector2(0,-lift)*zoom
			Batched.line(canvas,left+top,right+top,INK,maxf(4.0,7.0*zoom),true)
			Batched.line(canvas,left+top,right+top,GLASS,maxf(2.0,4.0*zoom),true)
			continue
		var sill:=Vector2(0,-lift*0.34)*zoom
		var lintel:=Vector2(0,-lift*0.8)*zoom
		Batched.polygon(canvas,PackedVector2Array([left+sill,right+sill,right+lintel,left+lintel]),GLASS)
		Batched.polyline(canvas,PackedVector2Array([left+sill,right+sill,right+lintel,left+lintel,left+sill]),INK,maxf(1.5,2.4*zoom),true)
		Batched.line(canvas,(left+right)*0.5+sill,(left+right)*0.5+lintel,INK,maxf(1.0,1.6*zoom),true)


static func merge(edges: Array, kind: String, label: String) -> Array:
	var lines: Dictionary={}
	for edge in edges:
		var cell: Vector2i=edge[0]
		var direction: Vector2i=edge[1]
		var horizontal: bool=direction.y!=0
		var key=[direction,cell.y if horizontal else cell.x]
		if not lines.has(key): lines[key]=[]
		lines[key].append(cell.x if horizontal else cell.y)
	var result: Array=[]
	for key in lines:
		var direction: Vector2i=key[0]
		var horizontal: bool=direction.y!=0
		var steps: Array=lines[key]
		steps.sort()
		var start: int=steps[0]
		for index in range(1,steps.size()+1):
			if index<steps.size() and steps[index]==steps[index-1]+1: continue
			var finish: int=steps[index-1]
			var offset=Vector2(direction)*0.5
			var a: Vector2
			var b: Vector2
			if horizontal:
				a=Vector2(start-0.5,key[1])+offset
				b=Vector2(finish+0.5,key[1])+offset
			else:
				a=Vector2(key[1],start-0.5)+offset
				b=Vector2(key[1],finish+0.5)+offset
			result.append({"a":a,"b":b,"normal":Vector2(direction),"kind":kind,"name":label})
			if index<steps.size(): start=steps[index]
	return result


## Draws back walls (`front`=false) before floor objects, or near walls (`front`=true) after them. Room names are
## plates the floor painter draws last (draw_room_names), so no wall or machine crosses them out.
func draw(canvas: CanvasItem, iso: Callable, zoom: float, walls: Array, front: bool, focus=null) -> void:
	var ordered: Array=walls.filter(func(segment): return faces_camera(segment)==front)
	ordered.sort_custom(func(first,second): return depth((first.a+first.b)*0.5)<depth((second.a+second.b)*0.5))
	for segment in ordered:
		var start: Vector2=iso.call(segment.a)
		var finish: Vector2=iso.call(segment.b)
		var lift: float=wall_height(segment,focus)
		if lift<=0.0:
			Batched.line(canvas,start,finish,INK,maxf(2.0,4.0*zoom),true)
			Batched.line(canvas,start,finish,CAP,maxf(1.0,1.6*zoom),true)
			draw_panes(canvas,iso,zoom,segment,lift)
			continue
		if RealArt.covers(canvas):
			var kind: String="room" if segment.kind=="room" else "out" if front else "back"
			if lift<FULL_HEIGHT: kind="roomstub" if segment.kind=="room" else "stub"
			if RealArt.wall(canvas,kind,start,finish,segment.a.distance_to(segment.b),zoom,segment.get("paint",Color.WHITE),middles(segment)):
				draw_panes(canvas,iso,zoom,segment,lift)
				continue
		var up=Vector2(0,-lift)*zoom
		var turned=turn_vector(segment.normal)
		var room: bool=segment.kind=="room"
		var face: Color=(ROOM_FACE if room else WALL_FACE) if absf(turned.y)>0.5 else (ROOM_SIDE if room else WALL_SIDE)
		Batched.polygon(canvas,PackedVector2Array([start,finish,finish+up,start+up]),face)
		if segment.has("paint"): Batched.polygon(canvas,PackedVector2Array([start,finish,finish+up,start+up]),segment.paint.darkened(0.08*absf(turned.x)))
		var length: float=segment.a.distance_to(segment.b)
		if lift>=FULL_HEIGHT and not room:
			for index in range(1,roundi(length)):
				var point=start.lerp(finish,float(index)/length)
				canvas.draw_line(point,point+up,face.darkened(0.12),1.0)
		if lift>=FULL_HEIGHT and not front and not room and length>=3.0:
			var bays=maxi(1,floori(length/3.0))
			Batched.line(canvas,start+up*0.89,finish+up*0.89,Color("995933"),maxf(2.0,4.0*zoom),true)
			for post in range(bays+1):
				var foot=start.lerp(finish,float(post)/bays)
				Batched.line(canvas,foot,foot+up,Color("285353"),maxf(2.0,5.0*zoom),true)
				Batched.line(canvas,foot+up*0.02,foot+up*0.24,Color("163a3d"),maxf(3.0,7.0*zoom),true)
			for glass in PlannerRooms.open_glass(length,middles(segment)): # a window of the builder takes the place of this one
				var left=start.lerp(finish,glass[0]/length)
				var right=start.lerp(finish,glass[1]/length)
				var sill=up*0.32
				var lintel=up*0.79
				Batched.polygon(canvas,PackedVector2Array([left+sill,right+sill,right+lintel,left+lintel]),GLASS)
				Batched.polyline(canvas,PackedVector2Array([left+sill,right+sill,right+lintel,left+lintel,left+sill]),INK,maxf(1.0,1.6*zoom),true)
				var centre=left.lerp(right,0.5)
				var rail=up*0.62
				Batched.polygon(canvas,PackedVector2Array([left+rail,right+rail,right+lintel,left+lintel]),Color("ffedba"))
				Batched.line(canvas,left+rail,right+rail,Color("356963"),maxf(1.0,1.6*zoom),true)
				Batched.line(canvas,centre+sill,centre+lintel,Color("214b48"),maxf(1.0,2.0*zoom),true)
				Batched.line(canvas,left+up*0.27,right+up*0.27,Color("845432"),maxf(1.0,3.0*zoom),true)
				Batched.line(canvas,left+sill,right+sill,Color("fff0cb"),maxf(1.0,2.0*zoom),true)
			Batched.line(canvas,start+up*0.11,finish+up*0.11,Color("326961"),maxf(2.0,4.0*zoom),true)
		elif lift>=FULL_HEIGHT and not front and length>=3.0 and not middles(segment).any(func(at): return at+PlannerRooms.PANE_REACH>length*0.25 and at-PlannerRooms.PANE_REACH<length*0.46):
			var pane_start=start.lerp(finish,0.25)+up*0.35
			var pane_end=start.lerp(finish,0.46)+up*0.35
			Batched.polygon(canvas,PackedVector2Array([pane_start,pane_end,pane_end+up*0.42,pane_start+up*0.42]),GLASS)
			Batched.polyline(canvas,PackedVector2Array([pane_start,pane_end,pane_end+up*0.42,pane_start+up*0.42,pane_start]),INK,maxf(1.0,1.5*zoom),true)
		Batched.polyline(canvas,PackedVector2Array([start,start+up,finish+up,finish]),INK,maxf(1.0,1.6*zoom),true)
		Batched.line(canvas,start+up,finish+up,INK,maxf(3.0,6.0*zoom),true)
		Batched.line(canvas,start+up,finish+up,CAP,maxf(1.5,3.2*zoom),true)
		Batched.line(canvas,start,finish,INK,maxf(1.5,2.5*zoom),true)
		draw_panes(canvas,iso,zoom,segment,lift)


## One sign per room: its longest back wall standing at full height (a doorway splits a wall in pieces).
func sign_walls(walls: Array, focus=null) -> Array:
	var best: Dictionary={}
	for segment in walls:
		var length: float=segment.a.distance_to(segment.b)
		if segment.kind!="room" or str(segment.name).is_empty() or length<2.0: continue
		if faces_camera(segment) or wall_height(segment,focus)<FULL_HEIGHT: continue
		if not best.has(segment.room) or length>best[segment.room].a.distance_to(best[segment.room].b): best[segment.room]=segment
	return best.values()


## #62: a room sign that would cover an earlier one moves up above it.
static func clear_of(rect: Rect2, taken: Array) -> Rect2:
	for attempt in 6:
		if not taken.any(func(other: Rect2): return other.intersects(rect)): break
		rect.position.y-=rect.size.y+2
	return rect


## Room signage text: catalogue room names are shown in the player's language (ACC-022).
static func sign_caption(room_name: String) -> String:
	return L.site_name(room_name).to_upper()
