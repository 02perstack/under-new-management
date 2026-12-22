extends Control
## PX-019: a small picture of the shop in the save about to be resumed, drawn with the floor's own machine, rack and
## crew art. Nothing is stored in the save, so the picture cannot disagree with what Continue (or a recovered backup) opens.
const L=preload("res://game/ui/localization.gd")
const Model=preload("res://game/sim/simulation.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const SpriteArt=preload("res://game/render/sprite_art.gd")
const CrewLook=preload("res://game/render/crew_look.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const TILES=[Color("f1e3cb"),Color("dfcaa4")]
const WALL_HEIGHT=52.0  ## at zoom 1, like the tile steps in iso()

var model=Model.new()
var zoom: float=1.0
var origin: Vector2

static func node(state: Dictionary) -> Control:
	var picture=new()
	picture.name="SaveThumbnail"
	picture.model.s=state
	picture.custom_minimum_size=Vector2(132,78)
	picture.tooltip_text=L.t("The shop as it was saved.")
	return picture

## The floor's own projection, so its art modules draw here as they do on the floor.
func iso(cell: Vector2) -> Vector2:
	return origin+Vector2((cell.x-cell.y)*31.0,(cell.x+cell.y)*15.5)*zoom

## The largest zoom at which the whole site and its back walls fit in the picture.
func fit() -> void:
	var site: Vector2=Vector2(model.site_width(),model.site_height())
	var extent: Vector2=Vector2((site.x+site.y)*31.0,(site.x+site.y)*15.5+WALL_HEIGHT)
	zoom=minf((size.x-4)/extent.x,(size.y-4)/extent.y)
	origin=(size-extent*zoom)*0.5+Vector2(site.y*31.0,WALL_HEIGHT+15.5)*zoom

func _draw() -> void:
	fit()
	var ink: float=maxf(1.0,3.0*zoom)
	for y in model.site_height():
		for x in model.site_width():
			var cell: Vector2i=Vector2i(x,y)
			if not model.floor_has(cell): continue
			var at: PackedVector2Array=PackedVector2Array(SpriteArt.footprint_corners(self,cell,Vector2i.ONE).corners)
			draw_colored_polygon(at,TILES[(x+y)%2])
			for side in [[Vector2i.UP,0,1],[Vector2i.LEFT,3,0]]:
				if model.floor_has(cell+side[0]): continue
				var up: Vector2=Vector2(0,-WALL_HEIGHT*zoom)
				draw_colored_polygon(PackedVector2Array([at[side[1]],at[side[2]],at[side[2]]+up,at[side[1]]+up]),WallView.WALL_FACE if side[1]==0 else WallView.WALL_SIDE)
				draw_line(at[side[1]]+up,at[side[2]]+up,UiTheme.INK,ink,true)
			for side in [[Vector2i.DOWN,2,3],[Vector2i.RIGHT,1,2]]:
				if not model.floor_has(cell+side[0]): draw_line(at[side[1]],at[side[2]],UiTheme.INK,ink,true)
	if not model.s.has("stations"): return
	FloorArt.draw_floors(self,model,zoom)
	FloorArt.draw_fixtures(self,model,zoom)
	var things: Array=model.s.stations+model.s.get("workers",[]).filter(func(worker): return not worker.has("departed"))
	things.sort_custom(func(a,b): return a.cell[0]+a.cell[1]<b.cell[0]+b.cell[1])
	for thing in things:
		var cell: Vector2i=model.cell_vec(thing.cell)
		if thing.has("kind"):
			var spot: Dictionary=SpriteArt.footprint_corners(self,cell,model.footprint_size(thing))
			MachineArt.draw(self,thing,spot.corners,spot.view_size,zoom)
		else: CrewLook.draw_worker(self,iso(Vector2(cell)),zoom,thing,null,true)
