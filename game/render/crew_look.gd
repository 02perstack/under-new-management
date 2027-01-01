extends "res://game/sim/crew_profile.gd"
## The procedural crew figure, drawn by department and appearance (after work/design-renderer/people.py).
## Departments and appearance rules are inherited from game/sim/crew_profile.gd.
const Batched=preload("res://game/render/batched.gd")

const IdleDuties=preload("res://game/sim/idle_duties.gd")

# --- Procedural figure ------------------------------------------------------------------------

static func look_key(worker: Dictionary) -> String:
	var id: String=department(worker)
	var look: Dictionary=appearance(worker)
	if id=="fabrication" and (look.headwear=="welding_helmet" or "welding_apron" in look.ppe): return "welding"
	if id=="assembly" and "esd_smock" in look.ppe: return "esd"
	return id if DRESS.has(id) else "logistics"


## Figure as drawing primitives in people.py units (origin at the feet, y up is negative, ~52 tall).
## Each entry: {"t":"rect"|"circle"|"line"|"poly", ...}. Pure data so tests can inspect it.
## `motion` (optional): {"swing": -1|0|1 lifts the left or right foot a step, "lift": 0..1 raises the
## carried box from the ground (pickup) to chest height (carried)}. Empty keeps the old static figure.
static func expression(worker: Dictionary) -> int:
	var state: Dictionary=worker.get("wellbeing",{})
	if int(state.get("fatigue",0))>=600: return -2
	var mood=int(state.get("morale",65))
	return -1 if mood<45 else (1 if mood>=70 else 0)

static func shapes(worker: Dictionary, pose: String="stand", motion: Dictionary={}) -> Array:
	var look: Dictionary=appearance(worker)
	var key: String=look_key(worker)
	var dress: Array=DRESS[key]
	var shirt: Color=motion.get("cloth",Color(dress[0])) # #1940: the company colour
	var pants: Color=Color(dress[1])
	var ink: Color=Color(INK)
	var skin: Color=Color(SKIN[int(look.skin)])
	var hair: Color=Color(HAIR[int(look.hair_colour)])
	var gloves: bool="gloves" in look.ppe or not str(dress[2]).is_empty()
	var hand: Color=Color(dress[2]) if gloves and not str(dress[2]).is_empty() else (Color("#454A50") if gloves else skin)
	var out: Array=[]
	out.append({"t":"circle","c":Vector2(0,0.5),"r":8.0,"color":Color(0,0,0,0.17),"part":"shadow"})
	var stride: float=3.0 if pose=="walk" else 0.0
	for side in [-1.0,1.0]:
		var hip=Vector2(2.6*side,-19)
		var foot=Vector2((2.8+stride)*side,-1.5)
		if int(motion.get("swing",0))==int(side): foot.y-=2.4
		out.append({"t":"line","a":hip,"b":foot,"w":5.6,"color":ink,"part":"leg"})
		out.append({"t":"line","a":hip,"b":foot,"w":4.2,"color":pants,"part":"leg"})
		out.append({"t":"circle","c":foot+Vector2(0.8,0.6),"r":2.2,"color":Color("#2A2622"),"part":"boot"})
	var top: float=-34.0
	var bottom: float=-18.0
	if "lab_coat" in look.ppe: bottom=-11.0
	elif "esd_smock" in look.ppe: bottom=-14.0
	out.append({"t":"rect","r":Rect2(-7.2,top,14.4,bottom-top),"color":ink,"part":"torso_outline","grow":1.0})
	out.append({"t":"rect","r":Rect2(-7.2,top,14.4,bottom-top),"color":shirt,"part":"torso"})
	if "lab_coat" in look.ppe:
		out.append({"t":"poly","p":PackedVector2Array([Vector2(-3.4,top),Vector2(0,top+6),Vector2(3.4,top)]),"color":Color("#6A4FB0"),"part":"collar"})
		out.append({"t":"line","a":Vector2(0,top+6),"b":Vector2(0,bottom-1),"w":0.8,"color":Color("#C9CCCF"),"part":"coat_seam"})
	if "esd_smock" in look.ppe:
		out.append({"t":"line","a":Vector2(0,top+1),"b":Vector2(0,bottom-1),"w":1.0,"color":Color("#2E8C80"),"part":"smock_seam"})
	if "hi_vis" in look.ppe:
		out.append({"t":"rect","r":Rect2(-7.2,top,5.7,bottom-top),"color":Color("#D6E83A"),"part":"vest"})
		out.append({"t":"rect","r":Rect2(1.5,top,5.7,bottom-top),"color":Color("#D6E83A"),"part":"vest"})
		for y in [top+8,top+12]: out.append({"t":"rect","r":Rect2(-7.2,y,14.4,1.6),"color":Color("#E9ECEE"),"part":"reflective"})
	if "welding_apron" in look.ppe:
		out.append({"t":"rect","r":Rect2(-6.2,top+3,12.4,bottom-top+4),"color":Color("#7A4E2D"),"part":"apron"})
	if "overalls" in look.ppe:
		for x in [-4.0,4.0]: out.append({"t":"line","a":Vector2(x,top),"b":Vector2(x,top+7),"w":1.4,"color":Color("#20365A"),"part":"straps"})
	if "tool_belt" in look.ppe:
		out.append({"t":"rect","r":Rect2(-7.2,bottom-3.2,14.4,2.6),"color":Color("#7A4E2D"),"part":"tool_belt"})
		out.append({"t":"rect","r":Rect2(3,bottom-3.2,3.6,4.4),"color":Color("#6A4126"),"part":"tool_pouch"})
	if "lanyard" in look.ppe:
		out.append({"t":"line","a":Vector2(-2.4,top),"b":Vector2(0,top+9),"w":0.8,"color":Color("#2F4A7A"),"part":"lanyard"})
		out.append({"t":"line","a":Vector2(2.4,top),"b":Vector2(0,top+9),"w":0.8,"color":Color("#2F4A7A"),"part":"lanyard"})
		out.append({"t":"rect","r":Rect2(-1.7,top+8.6,3.4,4.4),"color":Color.WHITE,"part":"badge"})
	var sleeve: Color=Color("#7A4E2D") if "welding_apron" in look.ppe else shirt
	var arms: Array=[[Vector2(-8.5,-26),Vector2(-8,-18.5)],[Vector2(8.5,-26),Vector2(8,-18.5)]]
	if pose=="work": arms=[[Vector2(-9,-27),Vector2(-3.5,-23)],[Vector2(9,-27),Vector2(3.5,-23)]]
	elif pose in ["explain","point"]:
		arms[1]=[Vector2(10,-30),Vector2(14,-36) if pose=="explain" else Vector2(17,-29)]
	elif pose in ["observe","try"]:
		arms[0]=[Vector2(-9,-28),Vector2(-5,-34) if pose=="observe" else Vector2(-3,-26)]
		arms[1]=[Vector2(9,-27),Vector2(3,-24)]
	elif pose=="carry": arms=[[Vector2(-9,-28),Vector2(-5.5,-25)],[Vector2(9,-28),Vector2(5.5,-25)]]
	for i in 2:
		var shoulder=Vector2(-6.4 if i==0 else 6.4,top+2.5)
		for segment in [[shoulder,arms[i][0]],[arms[i][0],arms[i][1]]]:
			out.append({"t":"line","a":segment[0],"b":segment[1],"w":5.4,"color":ink,"part":"arm"})
			out.append({"t":"line","a":segment[0],"b":segment[1],"w":4.0,"color":sleeve,"part":"arm"})
		out.append({"t":"circle","c":arms[i][1],"r":2.1,"color":hand,"part":"glove" if hand!=skin else "hand"})
	if pose=="carry":
		out.append({"t":"rect","r":Rect2(-8,-31+(1.0-clampf(float(motion.get("lift",1.0)),0.0,1.0))*14.0,16,9.5),"color":Color("#C79A63"),"part":"box"})
	var feeling=expression(worker)
	var hy: float=-40.5 if feeling==-2 else -42.0
	out.append({"t":"rect","r":Rect2(-2,hy+4,4,3.4),"color":skin,"part":"neck"})
	var head_start=out.size()
	out.append({"t":"circle","c":Vector2(0,hy),"r":7.2,"color":ink,"part":"head_outline"})
	out.append({"t":"circle","c":Vector2(0,hy),"r":6.4,"color":skin,"part":"head"})
	if look.headwear!="welding_helmet":
		out.append_array(hair_shapes(int(look.hair_style),hair,hy))
		out.append({"t":"circle","c":Vector2(-2.2,hy-0.3),"r":0.85,"color":Color("#2A2622"),"part":"eye"})
		out.append({"t":"circle","c":Vector2(2.2,hy-0.3),"r":0.85,"color":Color("#2A2622"),"part":"eye"})
		var smile=0.85*signi(feeling)
		for side in [-1,1]:
			out.append({"t":"line","a":Vector2(side*2,hy+2.9),"b":Vector2(0,hy+2.9+smile),"w":0.95,"color":ink,"part":"expression"})
			if feeling<0:
				out.append({"t":"line","a":Vector2(side,hy-1.8),"b":Vector2(side*3.6,hy-2.4),"w":0.85,"color":ink,"part":"brow"})
	if (look.glasses or "safety_glasses" in look.ppe) and look.headwear!="welding_helmet":
		out.append({"t":"rect","r":Rect2(-5.2,hy-1.6,10.4,2.4),"color":Color(0.65,0.85,0.9,0.8),"part":"glasses"})
	if "ear_defenders" in look.ppe:
		for x in [-6.7,6.7]: out.append({"t":"circle","c":Vector2(x,hy),"r":2.4,"color":Color("#D9412E"),"part":"ear_defenders"})
	match look.headwear:
		"hard_hat", "hi_vis_hat":
			var shell: Color=Color("#F4F4F0") if look.headwear=="hard_hat" else Color("#F2C21B")
			out.append({"t":"poly","p":arc(Vector2(0,hy-1.6),7.6,9.0),"color":shell,"part":"hat"})
			out.append({"t":"line","a":Vector2(-8.8,hy-1.6),"b":Vector2(8.8,hy-1.6),"w":1.6,"color":ink,"part":"hat_brim"})
		"cap":
			out.append({"t":"poly","p":arc(Vector2(0,hy-2.2),6.8,8.2),"color":Color("#20365A"),"part":"hat"})
			out.append({"t":"line","a":Vector2(3,hy-3),"b":Vector2(10,hy-2.2),"w":2.0,"color":ink,"part":"hat_brim"})
		"welding_helmet":
			out.append({"t":"rect","r":Rect2(-7.6,hy-8.6,15.2,14),"color":Color("#2B2F33"),"part":"hat"})
			out.append({"t":"rect","r":Rect2(-4.6,hy-4,9.2,3.6),"color":Color("#1F7A64"),"part":"visor"})
		"face_shield":
			out.append({"t":"rect","r":Rect2(-7,hy-3.4,14,8),"color":Color(0.65,0.85,0.9,0.55),"part":"hat"})
	# Enlarge the whole head together so accessories stay registered to the face.
	var pivot=Vector2(0,hy+5)
	var factor=1.27
	var transform=Transform2D.IDENTITY.scaled(Vector2.ONE*factor)
	transform.origin=pivot*(1.0-factor)
	for index in range(head_start,out.size()):
		var shape: Dictionary=out[index]
		match shape.t:
			"circle":
				shape.c=transform*shape.c
				shape.r*=factor
			"line":
				shape.a=transform*shape.a
				shape.b=transform*shape.b
				shape.w*=factor
			"rect": shape.r=transform*shape.r
			"poly": shape.p=transform*shape.p
	return out


static func arc(base: Vector2, radius: float, height: float) -> PackedVector2Array:
	var points: PackedVector2Array=PackedVector2Array()
	for i in 9:
		var angle: float=PI+PI*i/8.0
		points.append(base+Vector2(cos(angle)*radius,sin(angle)*height))
	return points


static func hair_shapes(style: int, colour: Color, hy: float) -> Array:
	var out: Array=[{"t":"poly","p":arc(Vector2(0,hy-1.5),6.7,7.6),"color":colour,"part":"hair"}]
	match style:
		1: out=[{"t":"poly","p":arc(Vector2(0,hy-2.5),6.4,6.0),"color":colour,"part":"hair"}]
		2: out.append({"t":"circle","c":Vector2(0,hy-9),"r":3.2,"color":colour,"part":"hair"})
		3: out.append({"t":"circle","c":Vector2(6.3,hy-1),"r":2.6,"color":colour,"part":"hair"})
		4:
			out=[]
			for p in [Vector2(-4.2,-5.5),Vector2(0,-7.3),Vector2(4.2,-5.5),Vector2(-6.2,-1.5),Vector2(6.2,-1.5)]:
				out.append({"t":"circle","c":Vector2(p.x,hy+p.y),"r":3.6,"color":colour,"part":"hair"})
		5: out.append({"t":"rect","r":Rect2(-7.6,hy-2,2.8,10),"color":colour,"part":"hair"})
		6: out=[{"t":"poly","p":PackedVector2Array([Vector2(-5.6,hy+2),Vector2(0,hy+10.5),Vector2(5.6,hy+2)]),"color":colour,"part":"beard"}]
		7: out.append({"t":"rect","r":Rect2(-6.9,hy-2,2.6,5),"color":colour,"part":"hair"})
	return out



## Per-frame motion for a worker: foot swing while walking and box lift at pickup and putdown.
## With `animate` false (paused or reduced motion) the swing stops and the lift snaps to its two end states.
static func motion_for(task: String, moving: bool, step: int, path_left: int, animate: bool) -> Dictionary:
	var swing: int=0
	if moving and animate: swing=-1 if step%2==0 else 1
	var lift: float=1.0
	if task=="Carrying" and path_left<=1: lift=0.5
	if not animate: lift=1.0 if lift>=0.5 else 0.0
	var motion: Dictionary={"swing":swing,"lift":lift}
	# Fixed pose names bound the mesh cache. Demonstration precedes imitation.
	if not moving and task in ["Training","Mentoring"]:
		var beat: int=step%8 if animate else 0
		if task=="Mentoring": motion.pose="point" if beat<3 else "explain"
		else: motion.pose="try" if beat>=3 and beat<7 else "observe"
	return motion


static func pose_for(task: String) -> String:
	if task=="Carrying": return "carry"
	if task in ["Processing","Coaching","Training","Mentoring"]: return "work"
	return "stand"


## main.gd hook. Draws the existing crew sprite when there is one and overlays the department tag and
## dress-code headwear marker; with no sprite (or `procedural`), draws the full procedural figure.
## Workers are drawn at about 1.25x real height to sit with the real-scale machine art.
const REAL_SCALE=0.8

## Figures are pure data that only change with the worker's look, pose, foot swing and box lift, so the
## list is built once per distinct combination (50 workers were rebuilding ~70 dictionaries every frame).
static var _figures: Dictionary={}
const FIGURE_CACHE_LIMIT=256

static func cached_shapes(worker: Dictionary, pose: String, motion: Dictionary) -> Array:
	var key: int=hash([expression(worker),worker.get("name",""),worker.get("department",""),worker.get("skills",[]),worker.get("appearance",null),pose,int(motion.get("swing",0)),int(float(motion.get("lift",1.0))*4.0),motion.get("cloth")])
	var list=_figures.get(key)
	if list==null:
		if _figures.size()>=FIGURE_CACHE_LIMIT: _figures.clear()
		list=bake(shapes(worker,pose,motion))
		_figures[key]=list
	return list


## Flattens figure shapes to [kind, colour, ...] rows in figure units (rect grow already applied) so a draw
## is one canvas transform and a plain loop. kinds: 0 rect, 1 circle, 2 line, 3 polygon.
static func bake(list: Array) -> Array:
	var out: Array=[]
	for shape in list:
		match shape.t:
			"rect":
				var r: Rect2=shape.r
				var grow: float=float(shape.get("grow",0.0))
				out.append([0,shape.color,Rect2(r.position-Vector2.ONE*grow*0.5,r.size+Vector2.ONE*grow)])
			"circle": out.append([1,shape.color,shape.c,float(shape.r)])
			"line": out.append([2,shape.color,shape.a,shape.b,float(shape.w)])
			"poly": out.append([3,shape.color,shape.p])
	return out


## Draws a baked figure with its feet at `origin`, `scale` screen pixels per figure unit.
static func draw_baked(canvas: CanvasItem, baked: Array, origin: Vector2, scale: float) -> void:
	canvas.draw_set_transform(origin,0.0,Vector2(scale,scale))
	var thin: float=1.0/scale
	for row in baked:
		match row[0]:
			0: canvas.draw_rect(row[2],row[1])
			1: Batched.circle(canvas,row[2],row[3],row[1])
			2: Batched.line(canvas,row[2],row[3],row[1],maxf(thin,row[4]),true)
			3: Batched.polygon(canvas,row[2],row[1])
	canvas.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)


## Sweep (HC-32, AUD-12): each baked figure is also kept as one vertex-coloured mesh, so a worker is a
## single draw call instead of ~32 (50 workers cost about 5 ms a frame headless). Same shapes, same order.
static var _meshes: Dictionary={}
const CIRCLE_SEGMENTS=14

static func figure_mesh(worker: Dictionary, pose: String, motion: Dictionary, scale: float) -> ArrayMesh:
	var key: int=hash([expression(worker),worker.get("name",""),worker.get("department",""),worker.get("skills",[]),worker.get("appearance",null),pose,
		int(motion.get("swing",0)),int(float(motion.get("lift",1.0))*4.0),motion.get("cloth"),snappedf(scale,0.05)])
	var mesh=_meshes.get(key)
	if mesh==null:
		if _meshes.size()>=FIGURE_CACHE_LIMIT: _meshes.clear()
		mesh=mesh_from(cached_shapes(worker,pose,motion),1.0/maxf(scale,0.01))
		_meshes[key]=mesh
	return mesh

## G-045: the same figure all in white, so that its tint is its only colour.
static var _flat: Dictionary={}
static func one_colour(mesh: ArrayMesh) -> ArrayMesh:
	if not _flat.has(mesh):
		if _flat.size()>=FIGURE_CACHE_LIMIT: _flat.clear()
		var parts: Array=mesh.surface_get_arrays(0)
		var white: PackedColorArray=parts[Mesh.ARRAY_COLOR]
		white.fill(Color.WHITE)
		parts[Mesh.ARRAY_COLOR]=white
		_flat[mesh]=ArrayMesh.new()
		_flat[mesh].add_surface_from_arrays(mesh.surface_get_primitive_type(0),parts,[],{},mesh.surface_get_format(0)&Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return _flat[mesh]

static func mesh_from(baked: Array, thin: float) -> ArrayMesh:
	var points=PackedVector2Array()
	var colours=PackedColorArray()
	var add=func(triangle: Array, colour: Color):
		for point in triangle:
			points.append(point)
			colours.append(colour)
	for row in baked:
		var colour: Color=row[1]
		match row[0]:
			0:
				var r: Rect2=row[2]
				add.call([r.position,Vector2(r.end.x,r.position.y),r.end],colour)
				add.call([r.position,r.end,Vector2(r.position.x,r.end.y)],colour)
			1:
				var centre: Vector2=row[2]
				var radius: float=row[3]
				for index in CIRCLE_SEGMENTS:
					var a: float=TAU*index/CIRCLE_SEGMENTS
					var b: float=TAU*(index+1)/CIRCLE_SEGMENTS
					add.call([centre,centre+Vector2(cos(a),sin(a))*radius,centre+Vector2(cos(b),sin(b))*radius],colour)
			2:
				var start: Vector2=row[2]
				var finish: Vector2=row[3]
				var along: Vector2=finish-start
				if along.length()<=0.0001: continue
				var side: Vector2=along.normalized().orthogonal()*maxf(thin,float(row[4]))*0.5
				add.call([start+side,finish+side,finish-side],colour)
				add.call([start+side,finish-side,start-side],colour)
			3:
				var polygon: PackedVector2Array=row[2]
				var indices: PackedInt32Array=Geometry2D.triangulate_polygon(polygon)
				for index in range(0,indices.size()-2,3):
					add.call([polygon[indices[index]],polygon[indices[index+1]],polygon[indices[index+2]]],colour)
	var mesh=ArrayMesh.new()
	if points.is_empty(): return mesh
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=colours
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


static func draw_worker(canvas: CanvasItem, point: Vector2, zoom: float, worker: Dictionary, texture: Texture2D, procedural: bool=false, motion: Dictionary={}, tint: Color=Color.WHITE, flat: bool=false) -> void:
	if texture==null or procedural:
		var scale: float=zoom*REAL_SCALE
		canvas.draw_set_transform(point+Vector2(0,3)*zoom,0.0,Vector2(scale,scale))
		# #341: a worker at an idle duty (cleaning, calibrating, tidying) uses the working pose.
		var mesh: ArrayMesh=figure_mesh(worker,motion.get("pose",pose_for("Processing" if IdleDuties.working(worker) else str(worker.get("task","")))),motion,scale)
		canvas.draw_mesh(one_colour(mesh) if flat else mesh,null,Transform2D.IDENTITY,tint)
		canvas.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		return
	canvas.draw_texture_rect(texture,Rect2(point-Vector2(0.5,0.672)*91.0*zoom,Vector2.ONE*91.0*zoom),false)
	var row: Dictionary=department_row(department(worker))
	var tag: Rect2=Rect2(point+Vector2(9,-33)*zoom,Vector2(7,7)*zoom)
	canvas.draw_rect(tag.grow(1.0*zoom),Color(INK))
	canvas.draw_rect(tag,Color(str(row.get("colour","#D6E83A"))))
