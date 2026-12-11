extends Label
## #71: when the delivered figures change, a note on the floor marks the station the order left from.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const SHOWN_MS=4000

var model_now: Callable
var iso: Callable
var seen: int=-1
var model_seen
var until_ms: int=0
var cell: Vector2i
var station: int=-1

func _init(current_model: Callable, floor_point: Callable) -> void:
	model_now=current_model
	iso=floor_point
	name="ChangeMarker"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	add_theme_color_override("font_outline_color",Color.WHITE)
	add_theme_constant_override("outline_size",6)
	hide()

func sync() -> void:
	var model=model_now.call()
	var completed: int=int(model.s.completed)
	# A new or loaded game is not a change.
	if is_same(model_seen,model.s) and completed>seen:
		var newest: Dictionary={}
		for job in model.s.jobs:
			if job.status=="Delivered" and (newest.is_empty() or int(job.finished)>=int(newest.finished)): newest=job
		if not newest.is_empty(): mark(newest)
	model_seen=model.s
	seen=completed

func mark(job: Dictionary) -> void:
	var model=model_now.call()
	cell=model.cell_vec(job.cell)
	station=-1
	for index in model.s.stations.size():
		if model.service_cell(index)==cell or cell in model.station_cells(model.s.stations[index]): station=index
	var late: bool=int(job.finished)>int(job.due)
	text="▲ "+L.f("Order %02d delivered late" if late else "Order %02d delivered on time",int(job.id)+1)
	if station>=0: text+=" · "+L.dynamic(model.station_name(model.s.stations[station]))
	until_ms=Time.get_ticks_msec()+SHOWN_MS
	show()
	place()

func place() -> void:
	reset_size()
	position=iso.call(Vector2(cell))-Vector2(size.x*0.5,52)

func _process(_delta: float) -> void:
	if not visible: return
	if Time.get_ticks_msec()>until_ms: hide()
	else: place()
