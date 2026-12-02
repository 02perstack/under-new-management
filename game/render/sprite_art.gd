extends RefCounted
## Shared placement for the real-scale isometric sprites (machines and floor art). Sprites are rendered
## at twice the game's scale (31 px per metre along an iso axis); each one also has a high-detail copy
## in an `hd/` folder imported at svg/scale=2, used whenever the base texture would be magnified on
## screen (zoomed in, or a window larger than the 1440 x 900 design size).

const HD_THRESHOLD=1.05

static var _textures: Dictionary={}


## Base texture, or its high-detail copy when `hd` is true and one exists.
static func texture(folder: String, id: String, hd: bool=false) -> Texture2D:
	var key: String="%s|%s|%s" % [folder,id,hd]
	if not _textures.has(key):
		var path: String="%s/%s%s.svg" % [folder,"hd/" if hd else "",id]
		_textures[key]=load(path) if ResourceLoader.exists(path) else null
		if _textures[key]==null and hd: _textures[key]=texture(folder,id,false)
	return _textures[key]


## On-screen size of one base-texture pixel drawn at `scale` (the canvas zoom and window stretch included).
static func screen_scale(canvas, scale: float) -> float:
	var stretch: float=1.0
	if canvas is CanvasItem and canvas.is_inside_tree():
		stretch=absf(canvas.get_screen_transform().get_scale().x)
	return absf(scale)*stretch


static func wants_hd(canvas, scale: float) -> bool:
	return screen_scale(canvas,scale)>HD_THRESHOLD


## Level-of-detail texture for a sprite drawn at `scale`.
static func pick(canvas, folder: String, id: String, scale: float) -> Texture2D:
	return texture(folder,id,wants_hd(canvas,scale))


## Footprint placement, pure geometry: `corners` are the screen positions of the footprint's four outer
## corners, `view_size` the footprint in view tiles. The sprite is drawn from the top corner; a footprint
## turned a quarter (length along the view's y) mirrors the sprite; a smaller footprint shrinks it to fit.
static func placement(sprite: Dictionary, corners: Array, view_size: Vector2i, zoom: float, base_scale: float=0.5) -> Dictionary:
	var top: Vector2=corners[0]
	for corner in corners:
		if corner.y<top.y: top=corner
	var fw: int=int(sprite.footprint[0]); var fd: int=int(sprite.footprint[1])
	var mirror: bool=fw!=fd and view_size.x==fd and view_size.y==fw
	var along: Vector2i=Vector2i(fd,fw) if mirror else Vector2i(fw,fd)
	var fit: float=minf(float(view_size.x)/float(along.x),float(view_size.y)/float(along.y))
	return {"top":top,"scale":base_scale*zoom*minf(1.0,fit),"mirror":mirror}


## Which rendered view shows a vehicle moving along `screen_dir` (its heading after the camera turn):
## "toward" = nose to the viewer (down the screen), "away" = up the screen; mirror for the other diagonal.
static func facing(screen_dir: Vector2) -> Dictionary:
	var toward: bool=screen_dir.y>0.0 or (is_zero_approx(screen_dir.y) and screen_dir.x>=0.0)
	var mirror: bool=screen_dir.x<0.0 if toward else screen_dir.x>0.0
	return {"view":"toward" if toward else "away","mirror":mirror}


## Draws `tex` so the sprite's anchor (ax, ay in SVG units) lands on `at`.
static func blit(canvas: CanvasItem, tex: Texture2D, sprite: Dictionary, at: Vector2, scale: float, mirror: bool, tint: Color=Color.WHITE) -> void:
	var k: Vector2=Vector2(float(sprite.w)/tex.get_width(),float(sprite.h)/tex.get_height())
	canvas.draw_set_transform(at,0.0,Vector2(-scale if mirror else scale,scale)*k)
	canvas.draw_texture(tex,-Vector2(float(sprite.ax),float(sprite.ay))/k,tint)
	canvas.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)


## Screen corners and view size of a footprint of `size` tiles whose first cell is `cell`, through the
## canvas's iso() (which applies the camera turn).
static func footprint_corners(canvas, cell: Vector2i, size: Vector2i) -> Dictionary:
	var a: Vector2=Vector2(cell)-Vector2(0.5,0.5)
	var corners: Array=[canvas.iso(a),canvas.iso(a+Vector2(size.x,0)),canvas.iso(a+Vector2(size)),canvas.iso(a+Vector2(0,size.y))]
	var turn: int=0
	if "wall_view" in canvas and canvas.wall_view!=null: turn=int(canvas.wall_view.turn)
	return {"corners":corners,"view_size":Vector2i(size.y,size.x) if turn%2==1 else size}
