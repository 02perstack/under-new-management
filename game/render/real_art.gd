extends RefCounted
## The realistic floor: pictures path traced once from the angle the game is played from (harness/art_source/render_real.py and
## render_real_walls.py), shown where the drawn sprites stand. The computer only shows pictures, so a light one or a browser can too.
## A machine has a picture for each way it stands (a: length along the view's x, b: along y) and for each condition.
const FOLDER="res://Art/Real"
const LIST=FOLDER+"/pictures.json"
const PERIOD=4.0 # tiles of wall in one picture
const GROUND=4.0 # tiles of ground in one picture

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
static func ground(canvas: CanvasItem, id: String, from: Vector2, to: Vector2, origin: Vector2, zoom: float, tint: Color=Color.WHITE) -> void:
	var axes:=Transform2D(Vector2(31,15.5)*zoom,Vector2(-31,15.5)*zoom,origin)
	canvas.draw_primitive(PackedVector2Array([axes*from,axes*Vector2(to.x,from.y),axes*to,axes*Vector2(from.x,to.y)]),PackedColorArray([tint]),
		PackedVector2Array([from/GROUND,Vector2(to.x,from.y)/GROUND,to/GROUND,Vector2(from.x,to.y)/GROUND]),texture(id)) # the canvas repeats its textures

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
