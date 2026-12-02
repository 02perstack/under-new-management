extends RefCounted
## Real-scale machine art for the floor. Each catalogue machine has an isometric SVG sprite
## (Art/Machines/<id>.svg, rendered from the approved design models by
## harness/art_source/render_sprites.py) placed inside its footprint. Sprites are rendered at
## twice the game's scale and with their length along +x; a horizontal mirror shows the same
## machine with its length along +y. Stations without a catalogue name use a default per stage.
## Art/Machines/hd holds the same sprites imported at twice the resolution for magnified views.

const META_PATH="res://Art/Machines/sprites.json"
const FOLDER="res://Art/Machines"
const DEFAULTS=["Cold saw","Assembly bench","Gauge bench","Punch press","Drill and tap station","Spot welder","Deburr station","ESD bench"]
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const SpriteArt=preload("res://game/render/sprite_art.gd")

static var _meta: Dictionary={}
static var _by_name: Dictionary={}


static func meta() -> Dictionary:
	if _meta.is_empty():
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
		_meta=parsed if parsed is Dictionary else {"scale":0.5,"machines":{}}
		for machine in Catalogue.machines(): _by_name[str(machine.name)]=str(machine.id)
	return _meta


## Catalogue machine id drawn for a station: its own name if it is a catalogue machine, else the stage default.
static func machine_id(station: Dictionary) -> String:
	meta()
	var name: String=str(station.get("name",""))
	if _by_name.has(name): return _by_name[name]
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
	SpriteArt.blit(canvas,SpriteArt.pick(canvas,FOLDER,id,at.scale),sprite,at.top,at.scale,at.mirror)
	return true
