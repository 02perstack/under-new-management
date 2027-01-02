extends RefCounted
## The realistic floor: pictures path traced once from the angle the game is played from (harness/art_source/render_real.py and
## render_real_walls.py), shown where the drawn sprites stand. The computer only shows pictures, so a light one or a browser can too.
## A machine has a picture for each way it stands (a: length along the view's x, b: along y) and for each condition.
const FOLDER="res://Art/Real"
const Batched=preload("res://game/render/batched.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const LIST=FOLDER+"/pictures.json"
const PERIOD=4.0 # tiles of wall in one picture
const GROUND=4.0 # tiles of ground in one picture
const WEAR=22.0 # tiles in the picture of stains that lies over it

static var on: bool=false
static var _list: Dictionary={}
static var _textures: Dictionary={}

static func picture(id: String) -> Dictionary:
	if _list.is_empty():
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(LIST)) if FileAccess.file_exists(LIST) else null
		_list=parsed if parsed is Dictionary else {"":{}}
	return _list.get(id,{})

static func texture(id: String) -> Texture2D:
	if not _textures.has(id): _textures[id]=load("%s/%s.webp" % [FOLDER,id])
	if id.begins_with("m"): _seen[id]=_frame
	return _textures[id]

## False in the browser version until its player has fetched the pictures (real_download.gd).
static func available() -> bool:
	return ResourceLoader.exists(FOLDER+"/ground_concrete.webp")

## Only the live floor and its still layer are realistic. The site designer and the saves' small pictures share the drawing of
## machines and racks, but keep their drawn style.
static func covers(canvas) -> bool:
	return on and ("floor_painter" in canvas or ("host" in canvas and "floor_painter" in canvas.host))

## Counts the floor's frames and lets go of machine pictures no machine has shown for KEEP of them. A machine has eight pictures of up
## to 18 MB, one for each condition, and all of them together would fill a small computer. Everything else is drawn into the still
## layer, which goes on showing a picture without asking for it, so it stays.
const KEEP=600
static var _frame: int=0
static var _seen: Dictionary={}
static func next_frame() -> void:
	_frame+=1
	if _frame%KEEP!=0: return
	for id in _seen.keys():
		if _frame-int(_seen[id])>KEEP:
			_textures.erase(id)
			_seen.erase(id)

## 0 clean, 1 used, 2 service overdue, 3 broken or left far too long. The steps are the ones the game itself warns at.
static func condition(station: Dictionary, model) -> int:
	if station.get("broken",false): return 3
	var wear: float=float(station.get("wear",0))
	if wear>=(model.SERVICE_INTERVAL+model.FAILURE_WEAR)*0.5: return 3
	return 2 if wear>=model.SERVICE_INTERVAL else 1 if wear>=model.SERVICE_INTERVAL*0.4 else 0

## Draws a machine's picture with its footprint's top corner at `top`. False when there is none, and the drawn sprite stands in.
static func machine(canvas: CanvasItem, id: String, level: int, top: Vector2, view_size: Vector2i, footprint: Vector2i, zoom: float, step: int=-1, tint: Color=Color.WHITE) -> bool:
	if not covers(canvas): return false
	var name: String="%s_%s%d" % [id,"b" if footprint.x!=footprint.y and view_size==Vector2i(footprint.y,footprint.x) else "a",level]
	var rec: Dictionary=picture(name)
	if rec.is_empty(): return false
	var scale: float=0.5*zoom
	var corner: Vector2=top-Vector2(rec.ax,rec.ay)*scale
	if step<0 or not rec.has("work"):
		canvas.draw_texture_rect(texture(name),Rect2(corner,Vector2(rec.w,rec.h)*scale),false,tint)
		return true
	# While it works, the part where something moves comes from the strip beside the picture and the rest from the picture.
	var hole:=Rect2(rec.work[0],rec.work[1],rec.work[2],rec.work[3])
	var tex: Texture2D=texture(name)
	var fine:=Vector2(tex.get_width()/float(rec.w),tex.get_height()/float(rec.h))
	for part in [Rect2(0,0,rec.w,hole.position.y),Rect2(0,hole.end.y,rec.w,rec.h-hole.end.y),Rect2(0,hole.position.y,hole.position.x,hole.size.y),Rect2(hole.end.x,hole.position.y,rec.w-hole.end.x,hole.size.y)]:
		if part.size.x>0.0 and part.size.y>0.0: canvas.draw_texture_rect_region(tex,Rect2(corner+part.position*scale,part.size*scale),Rect2(part.position*fine,part.size*fine))
	var strip: Texture2D=texture(name+"_work")
	var wide: float=strip.get_width()/float(rec.work[4])
	canvas.draw_texture_rect_region(strip,Rect2(corner+hole.position*scale,hole.size*scale),Rect2(wide*(step%int(rec.work[4])),0,wide,strip.get_height()))
	return true

## Which moving picture a machine shows: -1 at rest. What builds up (a loom, a coat of paint, a pressure, a cover on its hoist) follows
## the batch's own progress, also while the shift is paused. A press or a wheel repeats its stroke while the clock runs, and all others
## (a torch from joint to joint, a gantry over its plate) go through their steps at a pace the eye can follow.
const BY_PROGRESS=["m01","m42","m44","m46","m47","m50","m51","m54","m56","m57","m59","m61","m64","m66","m67","m69","m70","m71","m73","m74","m75","m76","m77","m79"]
const STROKES=["m13","m14","m15","m33","m40","m41","m43","m48","m49","m78"]
static func work_step(id: String, progress: float, ms: int) -> int:
	if progress<0.0: return -1
	return clampi(int(progress*4.0),0,3) if id in BY_PROGRESS else (ms/(140 if id in STROKES else 700))%4

## How far a machine's batch is, 0 to 1, or -1 when nobody works at it.
static func progress(station: Dictionary, model) -> float:
	var by: int=int(station.get("busy",-1))
	if by<0 or by>=model.s.workers.size() or model.s.workers[by].task!="Processing" or int(model.s.workers[by].job)<0: return -1.0
	var w: Dictionary=model.s.workers[by]
	return clampf(1.0-float(w.remaining)/maxf(1.0,float(w.get("processing_total",model.processing_time(model.s.jobs[w.job])))),0.0,1.0)

# --- vehicles and dock doors ------------------------------------------------------------------------------------------
## They have a picture for each way they can head on the screen: a right-down, b right-up, c left-up, d left-down.
static func side(out: Vector2) -> String:
	if out.y<0.0: return "b" if out.x>0.0 else "c"
	return "a" if out.x>=0.0 else "d"

## One picture with the vehicle's middle, or the door's sill, at `at`.
static func turned(canvas: CanvasItem, id: String, heads: String, at: Vector2, zoom: float) -> bool:
	if not covers(canvas): return false
	var name: String="%s_%s0" % [id,heads]
	var rec: Dictionary=picture(name)
	if rec.is_empty(): return false
	var scale: float=0.5*zoom
	canvas.draw_texture_rect(texture(name),Rect2(at-Vector2(rec.ax,rec.ay)*scale,Vector2(rec.w,rec.h)*scale),false)
	return true

## The layers of a vehicle from back to front when it comes towards the camera and when it goes away from it. "driver" is the
## person, "load" what it carries; those with a + ride up with the forks.
const LAYERS={
	"h00":[["driver","load"],["load","driver"]],"h01":[["driver","load"],["load","driver"]],"h02":[["driver","load"],["load","driver"]],
	"h03":[["body","driver","front","over","+load"],["+load","front","body","driver","over"]],
	"h04":[["body","driver","front","over","+load"],["+load","front","body","driver","over"]],
	"h05":[["body","+panel","+floor","+driver","+load"],["+load","+floor","+driver","+panel","body"]],
	"h06":[["load","driver","front"],["load","driver"]]}
## Where the driver is, in metres before the vehicle's middle and above the floor, and the picture of the pose.
const DRIVER={"h00":[-0.93,0.0,"walk0"],"h01":[-1.35,0.0,"walk0"],"h02":[-1.5,0.0,"walk0"],"h03":[-0.75,0.85,"sit0"],"h04":[-0.9,0.42,"ride0"],"h05":[0.05,0.19,"stand0"],"h06":[1.68,0.53,"sit0"]}
const DRIVER_LOOK={"ppe":["safety_glasses"],"glasses":false,"headwear":"","hair_style":0}
const DRIVER_COLOURS={"skin":Color("a06a47"),"hair":Color("2a2420")}
const HEIGHT=37.97 # picture units a metre of height takes

static func vehicle(canvas: CanvasItem, id: String, centre: Vector2, heading: Vector2, zoom: float, loaded: bool, lift_m: float, driven: bool) -> bool:
	if not covers(canvas): return false
	var heads: String=side(heading)
	var full: String="loaded" if loaded else "empty"
	var lifts: bool=not picture("%s_carriage_%s_%s0" % [id,full,heads]).is_empty()
	if not lifts and picture("%s_%s_%s0" % [id,full,heads]).is_empty(): return false
	var away: bool=heads in ["b","c"]
	var forward:=Vector2(31.0 if heads in ["a","b"] else -31.0,-15.5 if away else 15.5)*0.5*zoom
	var up:=Vector2(0,maxf(0.0,lift_m-0.1)*HEIGHT*0.5*zoom)
	for layer_name in LAYERS.get(id,[["load"],["load"]])[1 if away else 0]:
		var part: String=layer_name.trim_prefix("+")
		var at: Vector2=centre-up if layer_name.begins_with("+") else centre
		if part!="driver":
			turned(canvas,"%s_%s" % [id,part if part!="load" else "carriage_"+full if lifts else full],heads,at,zoom)
		elif driven:
			var stands: Array=DRIVER[id]
			person(canvas,at+forward*float(stands[0])-Vector2(0,float(stands[1])*HEIGHT*0.5*zoom),zoom,"logistics",DRIVER_LOOK,"%s_%s" % ["away" if away else "toward",stands[2]],heading.x<0.0,DRIVER_COLOURS)
	return true

# --- the work leaves its marks ------------------------------------------------------------------------------------
## What a batch looks like at its place in the route: 0 raw bar and sheet, 1 cut blanks, 2 half built, 3 finished, 4 packed.
static func batch_stage(job: Dictionary) -> int:
	if job.has("packed_at") or job.status in ["Ready to dispatch","Dispatched"]: return 4
	var length: int=job.route.size() if job.has("route") else 3
	var done: int=int(job.get("route_index",0)) if job.has("route") else int(job.stage)
	return 0 if done<=0 else 4 if done>=length else clampi(1+int(2.0*done/length+0.01),1,3)

static func batch(canvas: CanvasItem, point: Vector2, zoom: float, job: Dictionary, size: float=1.0) -> bool:
	return machine(canvas,"work%d" % batch_stage(job),0,point-Vector2(0,15.5)*zoom*size,Vector2i.ONE,Vector2i.ONE,zoom*size)

## The pallet at receiving is as full as the store: empty, or one layer of cartons for every six units of material.
static func stock(canvas: CanvasItem, point: Vector2, zoom: float, units: int) -> bool:
	return machine(canvas,"stack%d" % clampi(ceili(units/6.0),0,4),0,point-Vector2(0,15.5)*zoom,Vector2i.ONE,Vector2i.ONE,zoom)

## Places for up to four batches on one tile, back to front.
const SPOTS=[Vector2(0,-8),Vector2(-15,0),Vector2(15,0),Vector2(0,8)]

## Walking polishes the concrete and carries dirt along: a soft mark on each tile, stronger the more steps it took.
static func path(canvas: CanvasItem, model, iso: Callable, zoom: float) -> void:
	var steps: Dictionary=model.s.get("footfall",{})
	for tile in steps:
		var used: float=1.0-exp(-float(steps[tile])/260.0)
		if used<0.08: continue
		var cell:=Vector2(int(str(tile).get_slice(",",0)),int(str(tile).get_slice(",",1)))
		if not model.floor_has(Vector2i(cell)): continue
		var p: Vector2=iso.call(cell)
		var half:=Vector2(50,25)*zoom # wider than the tile, so neighbours run into one line
		var mark: int=hash(cell)
		var uv:=PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)])
		if mark&1: uv.reverse()
		var turned:=PackedVector2Array()
		for i in 4: turned.append(uv[(i+(mark>>1))%4])
		canvas.draw_primitive(PackedVector2Array([p-Vector2(0,half.y),p+Vector2(half.x,0),p+Vector2(0,half.y),p-Vector2(half.x,0)]),PackedColorArray([Color(1,1,1,0.75*used)]),turned,texture("ground_path"))

## Chips, offcuts and packing round a machine. They grow with its wear, so they are gone after it is serviced.
const LITTER={0:[0,1,5,0],1:[2,3,5,4],2:[2,4,2,3]} # saw: chips and offcuts; assembly: card, ties and screws; inspection: paper and rags
static func litter(canvas: CanvasItem, station: Dictionary, model, centre: Vector2, reach: Vector2, zoom: float) -> void:
	var kinds: Array=LITTER.get(int(station.kind),[0,3,5,4])
	var seed: int=hash([station.cell[0],station.cell[1],station.kind])
	for i in mini(14,int(12.0*float(station.get("wear",0))/model.SERVICE_INTERVAL)):
		var roll: int=hash([seed,i])
		var angle: float=float(roll%628)/100.0
		var out: float=0.82+float((roll>>10)%40)/100.0
		var p: Vector2=centre+Vector2(cos(angle)*reach.x,sin(angle)*reach.y)*out*zoom
		machine(canvas,"litter%d" % kinds[(roll>>18)%4],0,p-Vector2(0,15.5)*zoom,Vector2i.ONE,Vector2i.ONE,zoom)

## Sun through the windows, on the floor where the hour puts it: low and long at the ends of the day, short and pale at noon.
## The sun goes round the building, so one wall has the morning and the other the afternoon.
static func sunlight(canvas: CanvasItem, start: Vector2, finish: Vector2, length: float, hour: float, zoom: float) -> void:
	if hour<=6.0 or hour>=19.0: return
	var right: bool=finish.x>start.x
	if finish.y<start.y:
		var held: Vector2=start
		start=finish
		finish=held
		right=finish.x>start.x
	var day: float=(hour-12.5)/6.5 # -1 at sunrise, 1 at sunset
	var strength: float=clampf(0.75+(-day if right else day)*0.9,0.0,1.0)*(1.0-pow(absf(day),6.0))
	if strength<=0.02: return
	var along: Vector2=(finish-start)/length*0.5 # one metre
	var into: Vector2=(Vector2(-31,15.5) if right else Vector2(31,15.5))*zoom*0.5
	var height: float=maxf(0.35,1.5*(1.0-absf(day)*0.8)) # how high the sun stands, as a slope
	var side: float=day*1.1
	var colour: Color=Color("fff3d9").lerp(Color("ffb765"),absf(day))
	colour.a=0.34*strength
	for strip in int(ceil(length/PERIOD)):
		if WALLS[(strip+(0 if right else 2))%WALLS.size()]=="back3": continue
		var from: float=strip*PERIOD*2.0+2.6
		if from+2.8>length*2.0: continue
		var near: float=1.6/height
		var far: float=3.1/height
		var foot: Vector2=start+along*from
		canvas.draw_primitive(PackedVector2Array([foot+into*near+along*side*near,foot+along*(2.8+side*near)+into*near,foot+along*(2.8+side*far)+into*far,foot+along*side*far+into*far]),
			PackedColorArray([colour]),PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]),texture("light_pane"))

## A rectangle of ground, in view tiles, covered with a repeating picture that lies still when the floor is moved.
static func ground(canvas: CanvasItem, id: String, from: Vector2, to: Vector2, origin: Vector2, zoom: float, period: float=GROUND) -> void:
	var axes:=Transform2D(Vector2(31,15.5)*zoom,Vector2(-31,15.5)*zoom,origin)
	canvas.draw_primitive(PackedVector2Array([axes*from,axes*Vector2(to.x,from.y),axes*to,axes*Vector2(from.x,to.y)]),PackedColorArray([Color.WHITE]),
		PackedVector2Array([from/period,Vector2(to.x,from.y)/period,to/period,Vector2(from.x,to.y)/period]),texture(id)) # the canvas repeats its textures

## The order of the different stretches of outer wall, so that the same one does not come twice in a row.
const WALLS=["back","back3","back2","back4"]

const BLANK_WALL="back3"     # the one without a window
const GLASS_FROM=1.2         # where the window of the others begins and ends, in tiles
const GLASS_TO=2.85

## The stretch of outer wall that begins `done` tiles from the start; where the builder's own window would lie over the one
## in the picture, it is the stretch without one.
static func back_strip(done: float, right: bool, middles: Array) -> String:
	if middles.any(func(at): return at+PlannerRooms.PANE_REACH>done+GLASS_FROM and at-PlannerRooms.PANE_REACH<done+GLASS_TO): return BLANK_WALL
	return WALLS[(roundi(done/PERIOD)+(0 if right else 2))%WALLS.size()]

const CUTS=[1.21,1.29,2.9]   # where a stretch can be cut: between the notices and the sill, behind their shadow, behind the window
const PLAIN=0.1              # so far along BLANK_WALL is plain wall to lie over that shadow
const BOARDS=[[0.25,1.25],[2.9,3.85]] # the notices and the tools on BLANK_WALL

## That stretch in pieces, [picture, from, to, how far along the picture it is taken from] in tiles: a board on BLANK_WALL makes room for a window of the builder.
static func back_pieces(done: float, right: bool, middles: Array) -> Array:
	var look: String=back_strip(done,right,middles)
	if look!=BLANK_WALL: return [[look,0.0,PERIOD]]
	var ends: Array=BOARDS.map(func(board): return WALLS[0] if middles.any(func(at): return at+PlannerRooms.PANE_REACH>done+board[0] and at-PlannerRooms.PANE_REACH<done+board[1]) else look)
	if ends==[look,look]: return [[look,0.0,PERIOD]]
	return [[ends[0],0.0,CUTS[0]],[look,CUTS[0],CUTS[1],0.0 if ends[0]==look else PLAIN],[look,CUTS[1],CUTS[2]],[ends[1],CUTS[2],PERIOD]]

## A wall from `start` to `finish` on screen, `length` tiles long: strips of the repeating picture, each cut at the wall's end.
static func wall(canvas: CanvasItem, kind: String, start: Vector2, finish: Vector2, length: float, zoom: float, paint: Color=Color.WHITE, middles: Array=[]) -> bool:
	var right: bool=finish.x>start.x # along the view's x, else along its y
	if finish.y<start.y: return wall(canvas,kind,finish,start,length,zoom,paint,middles.map(func(at): return length-at))
	var axis: String="x" if right else "y"
	if picture("wall_%s_%s" % [kind,axis]).is_empty(): return false
	var scale: float=0.5*zoom
	var done: float=0.0
	while done<length-0.01:
		for row in (back_pieces(done,right,middles) if kind=="back" else [[kind,0.0,PERIOD]]):
			var from: float=row[1]/PERIOD
			var part: float=minf(row[2],length-done)/PERIOD-from
			if part<=0.0: break
			var id: String="wall_%s_%s" % [row[0],axis]
			if picture(id).is_empty(): id="wall_%s_%s" % [kind,axis]
			var rec: Dictionary=picture(id)
			var tex: Texture2D=texture(id)
			var moved: float=row[3] if row.size()>3 else 0.0
			var foot: Vector2=start.lerp(finish,done/length)-Vector2(0,rec.above)*scale-Vector2(0,(finish.y-start.y)*moved/length) # of the whole picture, which is cut upright
			var size:=Vector2(rec.w*part,rec.h)*scale
			var piece:=Vector2(tex.get_width()*part,tex.get_height())
			var across: float=rec.w*from*scale
			var cut: float=tex.get_width()*(from+moved/PERIOD)
			canvas.draw_texture_rect_region(tex,Rect2(foot+Vector2(across,0) if right else foot-Vector2(across+size.x,0),size),Rect2(Vector2(cut,0) if right else Vector2(tex.get_width()-cut-piece.x,0),piece),paint)
		done+=PERIOD
	return true

# --- people ---------------------------------------------------------------------------------------------------
## A worker is four layers from render_real_people.py: the body in its department's clothes, the skin and the hair as pale
## layers that take the worker's own colours, and what they wear on their head. In the order of the game's hair styles:
const HAIR_CUTS=["short02","short01","ponytail01","bob01","afro01","long01","short04","braid01"]
const WOMEN=["ponytail01","bob01","long01","braid01"]
const HATS=["hard_hat","hi_vis_hat","cap","welding_helmet","face_shield"]
const STRIDE=95 # milliseconds for one of the eight walking pictures

## The frame's name for what a worker does; `heading` is the way they move or look on screen.
static func frame_name(task: String, moving: bool, heading: Vector2, ms: int) -> String:
	var view: String="toward" if heading.y>0.0 else "away"
	if task=="Carrying": return "%s_carry%d" % [view,(ms/STRIDE)%8 if moving else 0]
	if moving: return "%s_walk%d" % [view,(ms/STRIDE)%8]
	if task=="Cleaning": return "%s_sweep%d" % [view,(ms/300)%4]
	if task=="Tired": return view+"_tired0"
	if task in ["Processing","Coaching","Training","Mentoring"]: return "%s_work%d" % [view,(ms/420)%4]
	return "front_stand0" if heading==Vector2.ZERO else view+"_stand0"

## Draws a worker with their feet at `foot`. False when there is no picture for their clothes, and the drawn figure stands in.
static func person(canvas: CanvasItem, foot: Vector2, zoom: float, dress: String, look: Dictionary, frame: String, mirror: bool, colours: Dictionary, tint: Color=Color.WHITE) -> bool:
	if not covers(canvas): return false
	var cut: String=HAIR_CUTS[int(look.hair_style)%HAIR_CUTS.size()]
	var sex: String="f" if cut in WOMEN else "m"
	var body: String="crew_%s_%s" % [dress,sex]
	var rec: Dictionary=picture(body)
	if rec.is_empty(): return false
	if not rec.frames.has(frame): frame=frame.get_slice("_",0)+"_stand0"
	if not rec.frames.has(frame): return false
	var at: Array=rec.frames[frame]
	var size: float=0.5*zoom/float(rec.sharp)
	canvas.draw_set_transform(foot,0.0,Vector2(-size if mirror else size,size))
	layer(canvas,body,frame,Vector2.ZERO,colours.get("cloth",Color.WHITE)*tint)
	layer(canvas,body+"_skin",frame,Vector2.ZERO,colours.skin*tint)
	var held: String=frame.get_slice("_",0)+("_work" if "work" in frame or "sweep" in frame or "tired" in frame else "_stand")
	var head:=Vector2(at[6],at[7])
	layer(canvas,"crew_hair",cut+"_"+held,head,colours.hair*tint,true)
	var wears: Array=[] if look.ppe.is_empty() else ["ear_defenders","safety_glasses"].filter(func(item): return item in look.ppe)
	if look.glasses and "safety_glasses" not in wears: wears.append("glasses")
	if look.headwear in HATS: wears.append(look.headwear)
	for item in wears: layer(canvas,"crew_headwear","%s_%s_%s" % [item,held,sex],head,tint,true)
	canvas.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	return true

## One layer; those for the head are placed from the middle of the head they were made on to that of this frame.
static func layer(canvas: CanvasItem, id: String, frame: String, head: Vector2, tint: Color, on_head: bool=false) -> void:
	var at: Array=picture(id).get("frames",{}).get(frame,[])
	if at.is_empty(): return # nothing of it shows from this side
	var place:=Vector2(at[4],at[5])
	if on_head: place+=head-Vector2(at[6],at[7])
	canvas.draw_texture_rect_region(texture(id),Rect2(place,Vector2(at[2],at[3])),Rect2(at[0],at[1],at[2],at[3]),tint)

# --- signal light -----------------------------------------------------------------------------------------------
## The three lamps on a steel pole, shaded as round parts. Drawn, not rendered, because its lamps change with the machine.
static func stack_light(canvas: CanvasItem, foot: Vector2, zoom: float, lit: Array, colours: Array) -> void:
	round_part(canvas,Rect2(foot+Vector2(-2.2,-1.2)*zoom,Vector2(4.4,1.6)*zoom),Color("3a3f42"))
	round_part(canvas,Rect2(foot+Vector2(-0.55,-14)*zoom,Vector2(1.1,13)*zoom),Color("aeb3b5"))
	for lamp in 3:
		var part:=Rect2(foot+Vector2(-1.7,-17.6-3.7*lamp)*zoom,Vector2(3.4,3.4)*zoom)
		var on_now: bool=lamp in lit
		if on_now:
			for ring in 3: Batched.circle(canvas,part.get_center(),(3.0+2.2*ring)*zoom,Color(colours[lamp],0.13))
		round_part(canvas,part,colours[lamp].lightened(0.35) if on_now else colours[lamp].darkened(0.62))
	round_part(canvas,Rect2(foot+Vector2(-1.8,-26.0)*zoom,Vector2(3.6,0.9)*zoom),Color("22272a"))

## An upright cylinder: dark at both edges, light left of the middle.
static func round_part(canvas: CanvasItem, area: Rect2, colour: Color) -> void:
	var stops: Array=[[0.0,colour.darkened(0.45)],[0.35,colour.lightened(0.25)],[1.0,colour.darkened(0.5)]]
	for i in 2:
		var a: float=area.position.x+area.size.x*float(stops[i][0])
		var b: float=area.position.x+area.size.x*float(stops[i+1][0])
		canvas.draw_primitive(PackedVector2Array([Vector2(a,area.position.y),Vector2(b,area.position.y),Vector2(b,area.end.y),Vector2(a,area.end.y)]),
			PackedColorArray([stops[i][1],stops[i+1][1],stops[i+1][1],stops[i][1]]),PackedVector2Array())
