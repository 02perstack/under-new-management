extends RefCounted
## The realistic floor: pictures path traced once from the angle the game is played from (harness/art_source/render_real.py and
## render_real_walls.py), shown where the drawn sprites stand. The computer only shows pictures, so a light one or a browser can too.
## A machine has a picture for each way it stands (a: length along the view's x, b: along y) and for each condition.
const FOLDER="res://Art/Real"
const Batched=preload("res://game/render/batched.gd")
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
	return _textures[id]

## 0 clean, 1 used, 2 service overdue, 3 broken or left far too long. The steps are the ones the game itself warns at.
static func condition(station: Dictionary, model) -> int:
	if station.get("broken",false): return 3
	var wear: float=float(station.get("wear",0))
	if wear>=(model.SERVICE_INTERVAL+model.FAILURE_WEAR)*0.5: return 3
	return 2 if wear>=model.SERVICE_INTERVAL else 1 if wear>=model.SERVICE_INTERVAL*0.4 else 0

## Draws a machine's picture with its footprint's top corner at `top`. False when there is none, and the drawn sprite stands in.
static func machine(canvas: CanvasItem, id: String, level: int, top: Vector2, view_size: Vector2i, footprint: Vector2i, zoom: float) -> bool:
	if not on: return false
	var name: String="%s_%s%d" % [id,"b" if footprint.x!=footprint.y and view_size==Vector2i(footprint.y,footprint.x) else "a",level]
	var rec: Dictionary=picture(name)
	if rec.is_empty(): return false
	var scale: float=0.5*zoom
	canvas.draw_texture_rect(texture(name),Rect2(top-Vector2(rec.ax,rec.ay)*scale,Vector2(rec.w,rec.h)*scale),false)
	return true

## A rectangle of ground, in view tiles, covered with a repeating picture that lies still when the floor is moved.
static func ground(canvas: CanvasItem, id: String, from: Vector2, to: Vector2, origin: Vector2, zoom: float, period: float=GROUND) -> void:
	var axes:=Transform2D(Vector2(31,15.5)*zoom,Vector2(-31,15.5)*zoom,origin)
	canvas.draw_primitive(PackedVector2Array([axes*from,axes*Vector2(to.x,from.y),axes*to,axes*Vector2(from.x,to.y)]),PackedColorArray([Color.WHITE]),
		PackedVector2Array([from/period,Vector2(to.x,from.y)/period,to/period,Vector2(from.x,to.y)/period]),texture(id)) # the canvas repeats its textures

## A wall from `start` to `finish` on screen, `length` tiles long: strips of the repeating picture, each cut at the wall's end.
static func wall(canvas: CanvasItem, kind: String, start: Vector2, finish: Vector2, length: float, zoom: float) -> bool:
	var right: bool=finish.x>start.x # along the view's x, else along its y
	if finish.y<start.y: return wall(canvas,kind,finish,start,length,zoom)
	var id: String="wall_%s_%s" % [kind,"x" if right else "y"]
	var rec: Dictionary=picture(id)
	if rec.is_empty(): return false
	var tex: Texture2D=texture(id)
	var scale: float=0.5*zoom
	var done: float=0.0
	while done<length-0.01:
		var part: float=minf(PERIOD,length-done)/PERIOD
		var foot: Vector2=start.lerp(finish,done/length)-Vector2(0,rec.above)*scale
		var size:=Vector2(rec.w*part,rec.h)*scale
		var piece:=Vector2(tex.get_width()*part,tex.get_height())
		canvas.draw_texture_rect_region(tex,Rect2(foot if right else foot-Vector2(size.x,0),size),Rect2(Vector2.ZERO if right else Vector2(tex.get_width()-piece.x,0),piece))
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
	if task in ["Processing","Coaching","Training","Mentoring"]: return "%s_work%d" % [view,(ms/420)%4]
	return "front_stand0" if heading==Vector2.ZERO else view+"_stand0"

## Draws a worker with their feet at `foot`. False when there is no picture for their clothes, and the drawn figure stands in.
static func person(canvas: CanvasItem, foot: Vector2, zoom: float, dress: String, look: Dictionary, frame: String, mirror: bool, colours: Dictionary, tint: Color=Color.WHITE) -> bool:
	if not on: return false
	var cut: String=HAIR_CUTS[int(look.hair_style)%HAIR_CUTS.size()]
	var sex: String="f" if cut in WOMEN else "m"
	var body: String="crew_%s_%s" % [dress,sex]
	var rec: Dictionary=picture(body)
	if rec.is_empty() or not rec.frames.has(frame): return false
	var at: Array=rec.frames[frame]
	var size: float=0.5*zoom/float(rec.sharp)
	canvas.draw_set_transform(foot,0.0,Vector2(-size if mirror else size,size))
	layer(canvas,body,frame,Vector2.ZERO,tint)
	layer(canvas,body+"_skin",frame,Vector2.ZERO,colours.skin*tint)
	var held: String=frame.get_slice("_",0)+("_work" if "work" in frame else "_stand")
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
