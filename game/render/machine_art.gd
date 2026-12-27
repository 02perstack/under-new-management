extends RefCounted
## Real-scale machine art for the floor. Each catalogue machine has an isometric SVG sprite
## (Art/Machines/<id>.svg, rendered from the approved design models by
## harness/art_source/render_sprites.py) placed inside its footprint. Sprites are rendered at
## twice the game's scale and with their length along +x; a horizontal mirror shows the same
## machine with its length along +y. Stations without a catalogue name use a default per stage.
## Art/Machines/hd holds the same sprites imported at twice the resolution for magnified views.

const META_PATH="res://Art/Machines/sprites.json"
const FOLDER="res://Art/Machines"
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const RealArt=preload("res://game/render/real_art.gd")
const SpriteArt=preload("res://game/render/sprite_art.gd")
static var DEFAULTS: Array=Catalogue.stage_column("machine")

static var _meta: Dictionary={}
static var _by_name: Dictionary={}


static func meta() -> Dictionary:
	if _meta.is_empty():
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
		_meta=parsed if parsed is Dictionary else {"scale":0.5,"machines":{}}
		for machine in Catalogue.machines(): _by_name[str(machine.name)]=str(machine.id)
	return _meta


## G-157: machines of the food, moulding and test shops that the catalogue does not sell, and the picture closest to each.
const LOOKS={"Batch preparation":"m51","Filling and labelling line":"m65","Pack release check":"m79",
	"Small moulding press":"m18","Wide moulding press":"m18","Trim and deburr":"m40","Independent test bench":"m77"}

## Catalogue machine id drawn for a station: its own name if it is a catalogue machine, else its look, else the stage default.
static func machine_id(station: Dictionary) -> String:
	meta()
	var name: String=str(station.get("name",""))
	if _by_name.has(name): return _by_name[name]
	if LOOKS.has(name): return LOOKS[name]
	var kind: int=int(station.get("kind",0))
	return _by_name.get(DEFAULTS[kind] if kind>=0 and kind<DEFAULTS.size() else "","")


static func texture(id: String, hd: bool=false) -> Texture2D:
	return SpriteArt.texture(FOLDER,id,hd)


## Screen placement for a station: top corner of its footprint, scale and mirror. Pure geometry so it can be tested.
## `corners` are the screen positions of the footprint's four outer corners; `view_size` is the footprint in
## view tiles (x along the screen's right-down axis).
static func placement(sprite: Dictionary, corners: Array, view_size: Vector2i, zoom: float) -> Dictionary:
	return SpriteArt.placement(sprite,corners,view_size,zoom,float(meta().get("scale",0.5)))


## Draws the station's machine sprite. Returns false (so the caller can fall back) when no sprite exists.
static func draw(canvas: CanvasItem, station: Dictionary, corners: Array, view_size: Vector2i, zoom: float) -> bool:
	var id: String=machine_id(station)
	var sprite: Dictionary=meta().get("machines",{}).get(id,{})
	if sprite.is_empty() or texture(id)==null: return false
	var at: Dictionary=placement(sprite,corners,view_size,zoom)
	if RealArt.covers(canvas) and RealArt.machine(canvas,id,RealArt.condition(station,canvas.model),at.top,view_size,Vector2i(int(sprite.footprint[0]),int(sprite.footprint[1])),zoom,
		RealArt.work_step(id,RealArt.progress(station,canvas.model),Time.get_ticks_msec() if canvas.running and not canvas.reduced_motion else 0)): return true
	# Cast shadow, warm skylight and cool reflected light on the lower panels.
	var tex: Texture2D=SpriteArt.pick(canvas,FOLDER,id,at.scale)
	var axes=Vector2(-1 if at.mirror else 1,1)*float(at.scale)
	var origin: Vector2=at.top-Vector2(sprite.ax,sprite.ay)*axes
	var extent=Vector2(sprite.w,sprite.h)*axes
	var corners_uv=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var quad=PackedVector2Array()
	var shade=PackedVector2Array()
	var lights=PackedColorArray()
	var tints=[Color("ffdeba"),Color("aff3de"),Color("b5e7ff"),Color("f5cfaa"),Color("b8d3ef"),Color("d4c2fa"),Color("b4e2d1"),Color("ffdb97")]
	var tint: Color=tints[int(station.get("kind",0))%8]
	for uv in corners_uv:
		var point: Vector2=origin+uv*extent
		quad.append(point)
		shade.append(point+Vector2(6,4)*zoom)
		var x: float=1.0-uv.x if at.mirror else uv.x
		var light=Color(1.32,1.24,1.12).lerp(Color(0.70,0.80,0.93),uv.y).lerp(tint,0.18)
		lights.append(light.darkened(0.10*x))
	canvas.draw_primitive(shade,PackedColorArray([Color(0.15,0.12,0.12,0.24)]),corners_uv,tex)
	canvas.draw_primitive(quad,lights,corners_uv,tex)
	return true
