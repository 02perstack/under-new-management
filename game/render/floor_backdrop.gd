extends Control
## The floor's still layer: ground, floor mesh and finishes, sector dressing, safety exclusions, back walls,
## structure and edge marks. It draws behind main's own floor drawing, exactly where it was drawn before,
## and is redrawn only when something it shows changes, instead of every frame (floor_painter.backdrop_key).

var host
var key: int=0

## Drawing helpers reach the floor through their canvas; this layer answers as main does.
var wall_view:
	get: return host.wall_view

func _init(game) -> void:
	host=game
	name="FloorBackdrop"
	show_behind_parent=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE

func iso(cell: Vector2) -> Vector2:
	return host.iso(cell)

## Called before every frame is drawn, so the layer and main's drawing never show different moments.
func sync() -> void:
	position=Vector2.ZERO
	size=host.size
	var now: int=host.floor_painter.backdrop_key()
	if now!=key:
		key=now
		queue_redraw()

func _draw() -> void:
	host.floor_painter.draw_backdrop(self)
