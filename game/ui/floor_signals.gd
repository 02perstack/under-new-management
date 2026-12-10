extends RefCounted
## #295 / #296 / #298: what the floor says above people and machines.
##  - Emergencies (an icon that never fades; shape and colour both differ) and important statuses stay on screen.
##  - Every other floor label (worker names, non-urgent status marks) fades over FADE_SECONDS, comes back while the
##    pointer is on its person or while it is selected, and under reduced motion simply hides after the same time.
##  - Machine names show only for the selected machine (floor_painter.gd).
##  - Screen readers reach every label through one description node whether or not it is faded.

const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const IdleDuties=preload("res://game/sim/idle_duties.gd")

const FADE_SECONDS=3.0
const ICON_SIZE=24.0
## Statuses that stay on screen even when nothing is selected.
const IMPORTANT=["NOTICE","EXHAUSTED","AWAY"]

## One small mark per non-urgent worker status: glyph, colour and what it means (shown when the worker is clicked).
const WORKER_MARKS={
	"BREAK":{"glyph":"cup","color":Color("6fa8a0"),"say":"%s is on a break and comes back by themselves."},
	"TIME OFF":{"glyph":"moon","color":Color("8a8fc4"),"say":"%s is on approved time off."},
	"OFF SHIFT":{"glyph":"moon","color":Color("8a8fc4"),"say":"%s is off shift until the roster calls them in."},
	"TRAINING":{"glyph":"book","color":Color("4a8fd9"),"say":"%s is training and cannot work a machine until it finishes."},
	"MENTOR":{"glyph":"book","color":Color("4a8fd9"),"say":"%s is mentoring and is not free for machine work."},
	"SIGN-OFF":{"glyph":"question","color":Color("e8b54a"),"say":"%s has a question for you: a practice step is ready to be signed off."},
	"AISLE WAIT":{"glyph":"hourglass","color":Color("c98a4a"),"say":"%s waits for an aisle to clear."},
	"TIRED":{"glyph":"hourglass","color":Color("d99a2b"),"say":"%s is getting tired. A break or a lighter task helps."},
}

## Emergencies. Each has a shape of its own (sides, turn) as well as a colour, so colour is never the only cue.
const EMERGENCIES={
	"breakdown":{"scope":"machine","sides":6,"turn":0.0,"color":Color("f08a3c"),"glyph":"cross","text":"Breakdown","say":"%s has broken down. It needs a repair before it can work."},
	"stop_work":{"scope":"machine","sides":8,"turn":0.3927,"color":Color("d9534f"),"glyph":"bar","text":"Stop work","say":"%s is held by a stop-work or blocked access. Clear the cause to restart it."},
	"safety_incident":{"scope":"machine","sides":5,"turn":0.0,"color":Color("c0392b"),"glyph":"bang","text":"Safety incident","say":"%s has an open safety incident. Close it with evidence before work resumes."},
	"injured":{"scope":"worker","sides":12,"turn":0.0,"color":Color("2e8b57"),"glyph":"plus","text":"Injured","say":"%s is away after an injury."},
	"collapse":{"scope":"worker","sides":3,"turn":3.14159,"color":Color("b03a48"),"glyph":"down","text":"Collapse risk","say":"%s is exhausted and at risk of collapsing. Send them on a break."},
}

var main
## Label key -> {text, since}; the clock can be driven by tests.
var seen: Dictionary={}
var now_ms: int=-1
## True while a drawn label is still fading, so the floor keeps redrawing.
var fading: bool=false
var reader: Control
var reader_text: String=""

func _init(host) -> void:
	main=host

func clock() -> int:
	return now_ms if now_ms>=0 else Time.get_ticks_msec()

## Opacity 0..1 of one floor label. `pinned` (emergency, important, hovered or selected) keeps it fully shown and restarts
## its fade; a label that is new or whose text changed also starts at full. Reduced motion holds full, then hides.
func alpha(key: String, text: String, pinned: bool) -> float:
	var entry=seen.get(key)
	if pinned or entry==null or entry.text!=text:
		seen[key]={"text":text,"since":clock()}
		return 1.0
	var age: float=float(clock()-int(entry.since))/1000.0
	if age>=FADE_SECONDS: return 0.0
	# A paused floor is not redrawn every frame for a fade; the paused backstop redraw steps it along.
	if main.running: fading=true
	return 1.0 if main.reduced_motion else 1.0-age/FADE_SECONDS

func worker_hovered(w: Dictionary) -> bool:
	return main.hover==main.model.cell_vec(IdleDuties.shown_cell(w))

func worker_pinned(index: int) -> bool:
	return main.selected_worker==index or worker_hovered(main.model.s.workers[index])

# ---------------------------------------------------------------- emergencies

## Emergencies lasting now: [{scope, index, id, text}]; workers first, then machines.
func emergencies() -> Array:
	var found: Array=[]
	var model=main.model
	for index in model.s.workers.size():
		var w: Dictionary=model.s.workers[index]
		if w.has("departed"): continue
		if model.worker_incident_active(w): found.append({"scope":"worker","index":index,"id":"injured"})
		elif int(w.get("wellbeing",{}).get("fatigue",0))>=Wellbeing.EXHAUSTED: found.append({"scope":"worker","index":index,"id":"collapse"})
	for index in model.s.stations.size():
		var st: Dictionary=model.s.stations[index]
		if st.get("broken",false): found.append({"scope":"machine","index":index,"id":"breakdown"})
		elif not model.active_safety_hold(st).is_empty(): found.append({"scope":"machine","index":index,"id":"safety_incident"})
		elif st.get("stop_work",false) or st.get("holds",{}).has("obstruction"): found.append({"scope":"machine","index":index,"id":"stop_work"})
	return found

func subject_name(mark: Dictionary) -> String:
	if mark.scope=="worker": return str(main.model.s.workers[int(mark.index)].name)
	return main.model.station_name(main.model.s.stations[int(mark.index)])

func explain(mark: Dictionary) -> String:
	return L.f(EMERGENCIES[mark.id].say,subject_name(mark))

## Screen rectangle of an emergency icon: above the person's markers or above the machine's name, left of any #319 sign.
func icon_rect(mark: Dictionary) -> Rect2:
	var side: float=ICON_SIZE*maxf(main.zoom,1.0)
	if mark.scope=="worker":
		var w: Dictionary=main.model.s.workers[int(mark.index)]
		var p: Vector2=main.floor_camera.worker_screen_position(w)
		var lines: int=main.floor_painter.crew_markers(w).size()
		return Rect2(p+Vector2(-side*0.5,-51.0*main.zoom-lines*(main.floor_painter.crew_marker_font_size()+5.0)-side-6.0),Vector2.ONE*side)
	var st: Dictionary=main.model.s.stations[int(mark.index)]
	var point: Vector2=main.floor_camera.iso(Vector2(int(st.cell[0]),int(st.cell[1])))
	return Rect2(point+Vector2(-side*1.9,-76.0*main.zoom-side),Vector2.ONE*side)

func emergency_at(point: Vector2) -> Dictionary:
	if main.build_mode: return {}
	for mark in emergencies():
		if icon_rect(mark).grow(4.0).has_point(point): return mark
	return {}

func regular_polygon(centre: Vector2, radius: float, sides: int, turn: float) -> PackedVector2Array:
	var points=PackedVector2Array()
	for i in sides: points.append(centre+Vector2(0,-radius).rotated(turn+TAU*i/sides))
	return points

func draw_icon(mark: Dictionary) -> void:
	var spec: Dictionary=EMERGENCIES[mark.id]
	var rect: Rect2=icon_rect(mark)
	var centre: Vector2=rect.get_center()
	var half: float=rect.size.x*0.5
	main.draw_colored_polygon(regular_polygon(centre,half+3.0,spec.sides,spec.turn),UiTheme.INK)
	main.draw_colored_polygon(regular_polygon(centre,half,spec.sides,spec.turn),spec.color)
	var u: float=half/12.0
	var width: float=2.4*maxf(u,0.8)
	var white: Color=Color("fffaf0")
	match spec.glyph:
		"cross":
			main.draw_line(centre+Vector2(-5,-5)*u,centre+Vector2(5,5)*u,white,width,true)
			main.draw_line(centre+Vector2(5,-5)*u,centre+Vector2(-5,5)*u,white,width,true)
		"bar": main.draw_line(centre+Vector2(-6,0)*u,centre+Vector2(6,0)*u,white,width*1.5,true)
		"bang":
			main.draw_line(centre+Vector2(0,-6)*u,centre+Vector2(0,2)*u,white,width,true)
			main.draw_circle(centre+Vector2(0,6)*u,1.5*u,white)
		"plus":
			main.draw_line(centre+Vector2(-6,0)*u,centre+Vector2(6,0)*u,white,width*1.3,true)
			main.draw_line(centre+Vector2(0,-6)*u,centre+Vector2(0,6)*u,white,width*1.3,true)
		"down":
			main.draw_line(centre+Vector2(0,-5)*u,centre+Vector2(0,3)*u,white,width,true)
			main.draw_polyline(PackedVector2Array([centre+Vector2(-4,0)*u,centre+Vector2(0,5)*u,centre+Vector2(4,0)*u]),white,width,true)
	var hovered: bool=rect.grow(4.0).has_point(main.get_local_mouse_position())
	if hovered: main.floor_painter.floor_tag(rect.position+Vector2(rect.size.x+6.0,0.0),L.t(spec.text))

# ---------------------------------------------------------------- worker status marks

## Draws one small round mark with the status glyph, at `centre`, fully or partly faded by `a`.
func draw_status_mark(centre: Vector2, radius: float, status: String, a: float) -> void:
	var spec: Dictionary=WORKER_MARKS[status]
	var ink: Color=Color(UiTheme.INK,a)
	main.draw_circle(centre,radius+1.5,ink)
	main.draw_circle(centre,radius,Color(spec.color,a))
	var u: float=radius/9.0
	var width: float=maxf(1.4,1.6*u)
	var white: Color=Color(1,0.98,0.94,a)
	match spec.glyph:
		"cup":
			main.draw_polyline(PackedVector2Array([centre+Vector2(-4,-2)*u,centre+Vector2(-3,4)*u,centre+Vector2(3,4)*u,centre+Vector2(4,-2)*u,centre+Vector2(-4,-2)*u]),white,width,true)
			main.draw_arc(centre+Vector2(5,1)*u,2.0*u,-1.2,1.2,6,white,width,true)
		"moon": main.draw_arc(centre,4.0*u,0.9,TAU-0.2,12,white,width*1.4,true)
		"book":
			main.draw_rect(Rect2(centre+Vector2(-5,-4)*u,Vector2(10,8)*u),white,false,width)
			main.draw_line(centre+Vector2(0,-4)*u,centre+Vector2(0,4)*u,white,width,true)
		"question":
			main.draw_arc(centre+Vector2(0,-2)*u,3.0*u,3.3,TAU+1.0,10,white,width,true)
			main.draw_circle(centre+Vector2(0,5)*u,1.2*u,white)
		"hourglass":
			main.draw_polyline(PackedVector2Array([centre+Vector2(-4,-5)*u,centre+Vector2(4,-5)*u,centre+Vector2(-4,5)*u,centre+Vector2(4,5)*u,centre+Vector2(-4,-5)*u]),white,width,true)

## Non-urgent marks for a worker: [{status, text, say}] (the same statuses crew_markers lists, minus important ones).
func worker_marks(w: Dictionary) -> Array:
	var out: Array=[]
	for line in main.floor_painter.crew_markers(w):
		if line.id in IMPORTANT or not WORKER_MARKS.has(line.id): continue
		out.append({"status":line.id,"text":line.text,"say":WORKER_MARKS[line.id].say})
	return out

func status_description(index: int, status: String) -> String:
	return L.f(WORKER_MARKS[status].say,main.model.s.workers[index].name)

## Whether a status draws at all: pinned by emergency/important/hover/selection, or still inside its fade.
func status_alpha(index: int, status: String) -> float:
	return alpha("worker:%d:%s" % [index,status],status,status in IMPORTANT or worker_pinned(index))

## Click on a worker's small status mark (the plate drawn last frame): selects them and says what the status means.
func click_status(point: Vector2) -> bool:
	for index in main.crew_marker_cache:
		for line in main.crew_marker_cache[index].lines:
			if line.id in IMPORTANT or not WORKER_MARKS.has(line.id) or not line.rect.grow(3.0).has_point(point): continue
			if index>=main.model.s.workers.size() or status_alpha(index,line.id)<=0.0: continue
			main.select_worker(index)
			main.set_status(status_description(index,line.id))
			return true
	return false

## Click on an emergency icon: selects what it is above and says what happened. Returns true when handled.
func click_emergency(point: Vector2) -> bool:
	var mark: Dictionary=emergency_at(point)
	if mark.is_empty(): return false
	if mark.scope=="worker": main.select_worker(int(mark.index))
	else:
		main.selected_station=int(mark.index)
		main.set_floor_drawer("machine",false)
		main.refresh()
	main.set_status(explain(mark))
	return true

# ---------------------------------------------------------------- drawing and the screen-reader text

func draw() -> void:
	update_reader()
	if main.build_mode: return
	for mark in emergencies(): draw_icon(mark)

func reset_frame() -> void:
	fading=false

## Every floor label with its state, whether or not it is faded: what a screen reader announces.
func all_labels() -> Array:
	var out: Array=[]
	for mark in emergencies(): out.append(L.f("%s: %s",[L.t(EMERGENCIES[mark.id].text),subject_name(mark)]))
	for index in main.model.s.workers.size():
		var w: Dictionary=main.model.s.workers[index]
		if w.has("departed"): continue
		var marks: Array=worker_marks(w).map(func(m): return L.t(m.status))
		out.append(w.name+(" · "+", ".join(marks) if not marks.is_empty() else ""))
	return out

func update_reader() -> void:
	if main.ui==null: return
	if reader==null or not is_instance_valid(reader):
		reader=Control.new()
		reader.name="FloorLabelsReader"
		reader.mouse_filter=Control.MOUSE_FILTER_IGNORE
		reader.size=Vector2.ZERO
		main.ui.add_child(reader)
	var text: String="\n".join(all_labels())
	var key: String=text+str(L.spanish())
	if key==reader_text: return
	reader_text=key
	UiTheme.set_accessible(reader,L.t("Floor labels"),text)
