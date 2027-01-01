extends Texture2D
## A saved group as a small picture of its floor, its areas and its machines, for a card on a shelf (#1901).
const SitePlan=preload("res://game/planner/site_plan.gd")
const Group=preload("res://game/planner/plan_group.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const SpriteArt=preload("res://game/render/sprite_art.gd")
const SIZE=Vector2i(128,96)

var group: Dictionary
var origin: Vector2
var zoom: float

func _init(blueprint: Dictionary) -> void:
	group=Group.from_blueprint(blueprint)
	group.items.sort_custom(func(a,b): return a.item.x+a.item.y<b.item.x+b.item.y)

func _get_width() -> int: return SIZE.x
func _get_height() -> int: return SIZE.y
func _has_alpha() -> bool: return true

func iso(cell: Vector2) -> Vector2: return origin+Vector2((cell.x-cell.y)*SitePlan.HALF.x,(cell.x+cell.y)*SitePlan.HALF.y)*zoom

func _draw_rect(canvas: RID, rect: Rect2, _tile: bool, modulate: Color, _transpose: bool) -> void:
	var size: Vector2i=group.size
	var whole=Vector2((size.x+size.y)*SitePlan.HALF.x,(size.x+size.y)*SitePlan.HALF.y+SitePlan.HEADROOM)
	zoom=minf(rect.size.x/whole.x,rect.size.y/whole.y)
	origin=rect.position+(rect.size-whole*zoom)/2.0+Vector2(size.y*SitePlan.HALF.x,SitePlan.HEADROOM+SitePlan.HALF.y)*zoom
	floor_part(canvas,Rect2i(Vector2i.ZERO,size),Color("d9cbb0")*modulate)
	for entry in group.items:
		if entry.id[0]=="zones": floor_part(canvas,Rect2i(entry.id[1],Vector2i.ONE),SitePlan.ZONE_TINTS[entry.item.zone]*modulate)
	for entry in group.items:
		if entry.id[0]!="stations": continue
		var corners: Dictionary=SpriteArt.footprint_corners(self,SitePlan.corner(entry.item),SitePlan.size_of(entry.item))
		var id: String=MachineArt.machine_id(entry.item)
		var sprite: Dictionary=MachineArt.meta().machines[id]
		var at: Dictionary=MachineArt.placement(sprite,corners.corners,corners.view_size,zoom)
		var extent: Vector2=Vector2(sprite.w,sprite.h)*at.scale
		var corner: Vector2=at.top-Vector2(sprite.w-sprite.ax if at.mirror else sprite.ax,sprite.ay)*at.scale
		MachineArt.texture(id).draw_rect(canvas,Rect2(corner,Vector2(-extent.x if at.mirror else extent.x,extent.y)),false,modulate)

func floor_part(canvas: RID, tiles: Rect2i, fill: Color) -> void:
	var from: Vector2=Vector2(tiles.position)-Vector2(0.5,0.5)
	var to: Vector2=from+Vector2(tiles.size)
	RenderingServer.canvas_item_add_polygon(canvas,PackedVector2Array([iso(from),iso(Vector2(to.x,from.y)),iso(to),iso(Vector2(from.x,to.y))]),PackedColorArray([fill]))
