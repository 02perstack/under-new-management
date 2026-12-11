extends RefCounted
## The shapes of CanvasItem's draw_circle, draw_colored_polygon, draw_polyline, draw_arc, antialiased draw_line and
## outlined draw_rect, sent as 3- and 4-point primitives and rectangles, which the renderer batches. The built-ins
## make a GPU buffer and a draw call for every shape; on the 50-worker floor in a browser that was most of the frame
## (docs/PERFORMANCE.md). Floor drawing goes through here: batched_draw_tests.gd fails on a direct call.

const FEATHER=1.25 # the width of the engine's own antialiasing edge
static var rings: Dictionary={}

static func polygon(canvas, points: PackedVector2Array, color: Color) -> void:
	var indices: PackedInt32Array=Geometry2D.triangulate_polygon(points)
	var colors:=PackedColorArray([color])
	for i in range(0,indices.size(),3):
		canvas.draw_primitive(PackedVector2Array([points[indices[i]],points[indices[i+1]],points[indices[i+2]]]),colors,PackedVector2Array())

static func circle(canvas, centre: Vector2, radius: float, color: Color, filled: bool=true, width: float=-1.0, antialiased: bool=false) -> void:
	var count: int=clampi(int(radius)+5,6,24)*2 # even, and fine enough that the edge looks round at its size
	if not filled:
		arc(canvas,centre,radius,0.0,TAU,count+1,color,width,antialiased)
		return
	if not rings.has(count):
		var unit:=PackedVector2Array()
		for i in count: unit.append(Vector2.from_angle(TAU*i/count))
		rings[count]=unit
	var ring: PackedVector2Array=rings[count]
	var colors:=PackedColorArray([color])
	var first: Vector2=centre+ring[0]*radius
	for i in range(1,count-1,2):
		canvas.draw_primitive(PackedVector2Array([first,centre+ring[i]*radius,centre+ring[i+1]*radius,centre+ring[(i+2)%count]*radius]) \
			if i+2<count else PackedVector2Array([first,centre+ring[i]*radius,centre+ring[i+1]*radius]),colors,PackedVector2Array())

static func line(canvas, from: Vector2, to: Vector2, color: Color, width: float=-1.0, antialiased: bool=false) -> void:
	if not antialiased or width<0.0: canvas.draw_line(from,to,color,width)
	else: polyline(canvas,PackedVector2Array([from,to]),color,width,true)

## One strip with mitred joins, as the engine draws it. The antialiased form was matched by measurement to the
## engine's: about half a pixel more ink than its width, with a soft edge each side.
static func polyline(canvas, points: PackedVector2Array, color: Color, width: float=-1.0, antialiased: bool=false) -> void:
	var count: int=points.size()
	if count<2: return
	if width<0.0:
		for i in range(1,count): canvas.draw_line(points[i-1],points[i],color)
		return
	var half: float=(maxf(width-0.8,width*0.2) if antialiased else width)*0.5
	var edge: float=minf(FEATHER,maxf(width,0.5))
	var normals:=PackedVector2Array()
	for i in count-1: normals.append((points[i+1]-points[i]).orthogonal().normalized())
	var closed: bool=count>2 and points[0].is_equal_approx(points[count-1])
	var joins:=PackedVector2Array()
	for i in count:
		var before: Vector2=normals[i-1] if i>0 else normals[count-2 if closed else 0]
		var after: Vector2=normals[i] if i<count-1 else normals[0 if closed else count-2]
		var mitre: Vector2=(before+after).normalized()
		joins.append(mitre/maxf(mitre.dot(after),0.35) if mitre!=Vector2.ZERO else after)
	var solid:=PackedColorArray([color])
	var fade:=PackedColorArray([color,color,Color(color,0.0),Color(color,0.0)])
	for i in count-1:
		var a: Vector2=points[i]
		var b: Vector2=points[i+1]
		var u: Vector2=joins[i]
		var v: Vector2=joins[i+1]
		canvas.draw_primitive(PackedVector2Array([a+u*half,b+v*half,b-v*half,a-u*half]),solid,PackedVector2Array())
		if not antialiased: continue
		for side in [1.0,-1.0]:
			canvas.draw_primitive(PackedVector2Array([a+u*half*side,b+v*half*side,b+v*(half+edge)*side,a+u*(half+edge)*side]),fade,PackedVector2Array())

static func arc(canvas, centre: Vector2, radius: float, start: float, end: float, count: int, color: Color, width: float=-1.0, antialiased: bool=false) -> void:
	var points:=PackedVector2Array()
	for i in count: points.append(centre+Vector2.from_angle(lerpf(start,end,float(i)/(count-1)))*radius)
	polyline(canvas,points,color,width,antialiased)

static func rect(canvas, area: Rect2, color: Color, filled: bool=true, width: float=-1.0) -> void:
	if filled:
		canvas.draw_rect(area,color)
		return
	var w: float=width if width>0.0 else 1.0
	var outer: Rect2=area.grow(w*0.5)
	canvas.draw_rect(Rect2(outer.position,Vector2(outer.size.x,w)),color)
	canvas.draw_rect(Rect2(Vector2(outer.position.x,outer.end.y-w),Vector2(outer.size.x,w)),color)
	canvas.draw_rect(Rect2(Vector2(outer.position.x,outer.position.y+w),Vector2(w,outer.size.y-w*2.0)),color)
	canvas.draw_rect(Rect2(Vector2(outer.end.x-w,outer.position.y+w),Vector2(w,outer.size.y-w*2.0)),color)
