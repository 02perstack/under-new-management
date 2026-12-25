extends RefCounted
## #295 / #296 / #298: what the floor says above people and machines.
##  - Emergencies (an icon that never fades; shape and colour both differ) and important statuses stay on screen.
##  - Every other floor label (worker names, non-urgent status marks) fades over FADE_SECONDS, comes back while the
##    pointer is on its person or while it is selected, and under reduced motion simply hides after the same time.
##  - Machine names show only for the selected machine (floor_painter.gd).
##  - Screen readers reach every label through one description node whether or not it is faded.
const Batched=preload("res://game/render/batched.gd")
const RealArt=preload("res://game/render/real_art.gd")

const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const IdleDuties=preload("res://game/sim/idle_duties.gd")
const Daily=preload("res://game/sim/daily_management.gd")

const FADE_SECONDS=3.0
const ICON_SIZE=24.0
## #60: how long an order effect and its notice stay.
const NEWS_SECONDS=3.0
## Trucks that leave closer together than this would be drawn over each other, so one truck stands for them.
const TRUCK_GAP_MS=1400
## Statuses that stay on screen even when nothing is selected.
const IMPORTANT=["NOTICE","EXHAUSTED","AWAY","LEAD"]

## One small mark per non-urgent worker status: glyph, colour and what it means (shown when the worker is clicked).
const WORKER_MARKS={
	"BREAK":{"glyph":"cup","color":Color("6fa8a0"),"say":"%s is on a break and comes back by themselves."},
	"TIME OFF":{"glyph":"moon","color":Color("8a8fc4"),"say":"%s is on approved time off."},
	"OFF SHIFT":{"glyph":"moon","color":Color("8a8fc4"),"say":"%s is off shift until the roster calls them in."},
	"TRAINING":{"glyph":"book","color":Color("4a8fd9"),"say":"%s is training and cannot work a machine until it finishes."},
	"MENTOR":{"glyph":"pair","color":Color("4a8fd9"),"say":"%s is mentoring and is not free for machine work."},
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
## Order events (#60): the state being watched, what has been told, and what is showing now.
var watched=null
var told: Dictionary={}
var risk_minute: int=-1
var effects: Array=[]
var watched_shift: int=-1
var notice: Label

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
	return L.dynamic(main.model.station_name(main.model.s.stations[int(mark.index)]))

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
	Batched.polygon(main,regular_polygon(centre,half+3.0,spec.sides,spec.turn),UiTheme.INK)
	Batched.polygon(main,regular_polygon(centre,half,spec.sides,spec.turn),spec.color)
	var u: float=half/12.0
	var width: float=2.4*maxf(u,0.8)
	var white: Color=Color("fffaf0")
	match spec.glyph:
		"cross":
			Batched.line(main,centre+Vector2(-5,-5)*u,centre+Vector2(5,5)*u,white,width,true)
			Batched.line(main,centre+Vector2(5,-5)*u,centre+Vector2(-5,5)*u,white,width,true)
		"bar": Batched.line(main,centre+Vector2(-6,0)*u,centre+Vector2(6,0)*u,white,width*1.5,true)
		"bang":
			Batched.line(main,centre+Vector2(0,-6)*u,centre+Vector2(0,2)*u,white,width,true)
			Batched.circle(main,centre+Vector2(0,6)*u,1.5*u,white)
		"plus":
			Batched.line(main,centre+Vector2(-6,0)*u,centre+Vector2(6,0)*u,white,width*1.3,true)
			Batched.line(main,centre+Vector2(0,-6)*u,centre+Vector2(0,6)*u,white,width*1.3,true)
		"down":
			Batched.line(main,centre+Vector2(0,-5)*u,centre+Vector2(0,3)*u,white,width,true)
			Batched.polyline(main,PackedVector2Array([centre+Vector2(-4,0)*u,centre+Vector2(0,5)*u,centre+Vector2(4,0)*u]),white,width,true)
	var hovered: bool=rect.grow(4.0).has_point(main.get_local_mouse_position())
	if hovered: main.floor_painter.floor_tag(rect.position+Vector2(rect.size.x+6.0,0.0),L.t(spec.text))

# ---------------------------------------------------------------- worker status marks

## Draws one small round mark with the status glyph, at `centre`, fully or partly faded by `a`.
func draw_status_mark(centre: Vector2, radius: float, status: String, a: float) -> void:
	var spec: Dictionary=WORKER_MARKS[status]
	var ink: Color=Color(UiTheme.INK,a)
	Batched.circle(main,centre,radius+1.5,ink)
	Batched.circle(main,centre,radius,Color(spec.color,a))
	var u: float=radius/9.0
	var width: float=maxf(1.4,1.6*u)
	var white: Color=Color(1,0.98,0.94,a)
	match spec.glyph:
		"cup":
			Batched.polyline(main,PackedVector2Array([centre+Vector2(-4,-2)*u,centre+Vector2(-3,4)*u,centre+Vector2(3,4)*u,centre+Vector2(4,-2)*u,centre+Vector2(-4,-2)*u]),white,width,true)
			Batched.arc(main,centre+Vector2(5,1)*u,2.0*u,-1.2,1.2,6,white,width,true)
		"moon":
			# A solid crescent; the arc it replaces read as the letter C.
			Batched.circle(main,centre+Vector2(-0.5,0)*u,6.0*u,white)
			Batched.circle(main,centre+Vector2(2.5,-1.5)*u,5.0*u,Color(spec.color,a))
		"pair":
			for figure in [[-2.6,-2.6,2.4],[3.4,-0.6,1.8]]:
				Batched.circle(main,centre+Vector2(figure[0],figure[1])*u,figure[2]*u,white)
				Batched.line(main,centre+Vector2(figure[0],figure[1]+figure[2]+1.2)*u,centre+Vector2(figure[0],5.4)*u,white,figure[2]*1.9*u,true)
		"book":
			Batched.rect(main,Rect2(centre+Vector2(-5,-4)*u,Vector2(10,8)*u),white,false,width)
			Batched.line(main,centre+Vector2(0,-4)*u,centre+Vector2(0,4)*u,white,width,true)
		"question":
			Batched.arc(main,centre+Vector2(0,-2)*u,3.0*u,3.3,TAU+1.0,10,white,width,true)
			Batched.circle(main,centre+Vector2(0,5)*u,1.2*u,white)
		"hourglass":
			Batched.polyline(main,PackedVector2Array([centre+Vector2(-4,-5)*u,centre+Vector2(4,-5)*u,centre+Vector2(-4,5)*u,centre+Vector2(4,5)*u,centre+Vector2(-4,-5)*u]),white,width,true)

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
	if not status in IMPORTANT and not main.floor_painter.names_shown() and not worker_pinned(index): return 0.0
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

# ---------------------------------------------------------------- order events (#60)

## Looks for new dispatches, deliveries, collections and at-risk orders and starts each effect once.
## A loaded or restarted shift is only learned, so old events never replay.
var orders_dirty=true
var watched_count=-1

func watch_frame() -> Array:
	var state: Dictionary=main.model.s
	if orders_dirty or not is_same(watched,state) or risk_minute!=state.minute or watched_count!=state.jobs.size():
		return watch()
	if not effects.is_empty(): age_notices()
	return []

func watch() -> Array:
	orders_dirty=false
	watched_count=main.model.s.jobs.size()
	var model=main.model
	var learning: bool=not is_same(watched,model.s)
	if learning:
		watched=model.s
		told={}
		effects=[]
		risk_minute=-1
	# Yesterday's news has no place on the next shift's floor.
	var shift: int=int(model.s.get("business",{}).get("shift",0))
	if shift!=watched_shift: effects=[]
	watched_shift=shift
	var found: Array=[]
	var credit: bool=model.s.has("finance")
	for job in model.s.jobs:
		if job.has("component_for"): continue
		var order: String="%02d" % (int(job.id)+1)
		if job.status in ["In transit","Delivered"]: tell(found,"truck",job,"")
		if job.status=="Delivered" and not told.has("delivered:%d:" % int(job.id)):
			var text: String=L.f("Order %s delivered",order)
			if not credit: text+=" · +"+L.money(int(job.price))
			tell(found,"delivered",job,text,"",0 if credit else int(job.price))
		if job.has("paid_at") and not told.has("paid:%d:" % int(job.id)): tell(found,"paid",job,L.f("Order %s paid · +%s",[order,L.money(int(job.price))]),"",int(job.price))
		for shipment in job.get("shipments",[]):
			if shipment.has("paid_at") and not told.has("paid:%d:%s" % [int(job.id),str(shipment.id)]): tell(found,"paid",job,L.f("Order %s paid · +%s",[order,L.money(int(shipment.amount))]),str(shipment.id),int(shipment.amount))
	if int(model.s.minute)!=risk_minute:
		risk_minute=int(model.s.minute)
		for row in Daily.estimate(model):
			var job: Dictionary=model.s.jobs[int(row.id)]
			if row.late and not job.has("component_for") and job.status!="Scheduled" and not told.has("risk:%d:" % int(job.id)):
				tell(found,"risk",job,L.f("Order %s at risk","%02d" % (int(row.id)+1)))
	if learning: found=[]
	for event in found:
		if event.kind!="truck" or not effects.any(func(other): return other.kind=="truck" and int(event.since)-int(other.since)<TRUCK_GAP_MS): effects.append(event)
		if event.kind=="paid": main.workshop_audio.play_cue("cash")
		elif event.kind=="risk": main.workshop_audio.play_cue("risk")
	age_notices()
	if not found.is_empty(): main.queue_redraw()
	return found

func age_notices() -> void:
	var now=clock()
	effects=effects.filter(func(event): return now-int(event.since)<int(NEWS_SECONDS*1000.0))
	update_notice()

func tell(found: Array, kind: String, job: Dictionary, text: String, part: String="", amount: int=0) -> void:
	var key: String="%s:%d:%s" % [kind,int(job.id),part]
	if told.has(key): return
	told[key]=true
	found.append({"kind":kind,"job":int(job.id),"text":text,"amount":amount,"since":clock(),"on_time":int(job.get("finished",-1))<=int(job.due)})

## 1 to 0 over the last second; reduced motion holds, then hides.
func news_alpha(event: Dictionary) -> float:
	var left: float=NEWS_SECONDS-float(clock()-int(event.since))/1000.0
	if left<=0.0: return 0.0
	return 1.0 if main.reduced_motion else minf(left,1.0)

## Good news at the bottom centre: deliveries and payments. Problems stay on the floor.
func update_notice() -> void:
	# An on-time delivery is told by its caption and by the stamp at the door, which names the cash; a third line said nothing new.
	var good: Array=effects.filter(func(event): return event.kind=="paid" or (event.kind=="delivered" and not event.on_time))
	if notice==null:
		if good.is_empty() or main.ui==null: return
		notice=Label.new()
		notice.name="GoodNews"
		notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
		notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		notice.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
		notice.grow_vertical=Control.GROW_DIRECTION_BEGIN
		notice.size=Vector2(500,90)
		notice.add_theme_color_override("font_color",Color("fffaf0"))
		notice.add_theme_color_override("font_outline_color",UiTheme.INK)
		notice.add_theme_constant_override("outline_size",8)
		main.ui.add_child(notice)
	notice.visible=not good.is_empty() and not main.session_panels.panels().any(func(panel): return panel.visible)
	if good.is_empty(): return
	# A small window enlarges the shortcut row, so the notice stands on that row and keeps letters of 12 pixels.
	notice.add_theme_font_size_override("font_size",maxi(20,int(UiTheme.on_screen(12.0,UiTheme.window_pixels(main.get_window())))))
	# Captions rise from the shortcut row too, so the line stands above them.
	var floor_y: float=main.hud.happening_button.position.y-14.0
	for caption in main.hud.caption_rows:
		if int(caption.shown)>=0 and caption.panel.is_visible_in_tree(): floor_y=minf(floor_y,caption.panel.get_global_rect().position.y-6.0)
	notice.position=Vector2(470.0+main.extra_width*0.5,floor_y-notice.size.y)
	notice.text="\n".join(good.slice(-2).map(func(event): return event.text))
	notice.modulate.a=news_alpha(good.back())

## The labels to draw: one for each kind of news at each place, counted, so a fast shift does not pile them up over the wall.
## `station` is -1 at the door. A warning ends when its order is delivered.
func floor_news() -> Array:
	var model=main.model
	var groups: Dictionary={}
	for kind in ["delivered","paid","risk"]:
		for event in effects:
			if event.kind!=kind or news_alpha(event)<=0.0 or (kind=="delivered" and not event.on_time): continue
			var station: int=-1
			if kind=="risk":
				if int(event.job)<model.s.jobs.size() and model.s.jobs[int(event.job)].status in ["In transit","Delivered"]: continue
				for w in model.s.workers:
					if int(w.job)==int(event.job) and int(w.station)>=0: station=int(w.station)
			var group: Dictionary=groups.get_or_add([kind,station],{"kind":kind,"station":station,"count":0,"amount":0,"text":event.text,"since":event.since,"order":int(event.job)+1})
			group.count+=1
			group.amount+=int(event.amount)
			group.since=maxi(int(group.since),int(event.since))
	for group in groups.values():
		match group.kind:
			"delivered": group.text=L.t("ON TIME")+(" ×%d" % group.count if group.count>1 else " · #%02d" % group.order)+(" · +"+L.money(int(group.amount)) if group.amount>0 else "")
			"paid": group.text="+"+L.money(int(group.amount))
			"risk": if group.count>1: group.text=L.f("%d orders at risk",group.count)
	return groups.values()

## The truck leaving, the ON TIME stamp and cash at dispatch; the at-risk sign over the order's machine.
func draw_effects() -> void:
	var model=main.model
	var door: Vector2=main.floor_camera.iso(Vector2(model.dispatch_cell()))
	for event in effects:
		var a: float=news_alpha(event)
		# Dock sites already animate their own truck (dock_truck_art.gd).
		if a<=0.0 or event.kind!="truck" or model.s.has("shipping"): continue
		fading=true
		var travel: float=0.0 if main.reduced_motion else float(clock()-int(event.since))/1000.0*40.0*main.zoom
		var at: Vector2=door+Vector2(travel,travel*0.5)
		var u: float=main.zoom
		if RealArt.machine(main,"van0",0,at-Vector2(0,15.5)*u,Vector2i(2,1),Vector2i(2,1),u,-1,Color(1,1,1,a)): continue
		main.draw_rect(Rect2(at+Vector2(-26,-30)*u,Vector2(34,22)*u),Color("ecd9a6",a))
		main.draw_rect(Rect2(at+Vector2(9,-22)*u,Vector2(14,14)*u),Color("4a8fd9",a))
		for wheel in [-18,14]: Batched.circle(main,at+Vector2(wheel,-6)*u,5.0*u,Color(UiTheme.INK,a))
	var row: int=0
	for news in floor_news():
		fading=true
		var spot: Vector2=door
		var lift: float=60.0*main.zoom
		if news.station>=0: spot=main.floor_camera.iso(Vector2(model.cell_vec(model.s.stations[news.station].cell)))
		else:
			lift+=row*maxf(28.0*main.zoom,26.0)
			row+=1
		if news.kind=="risk":
			var centre: Vector2=spot+Vector2(0,-lift-30.0*main.zoom)
			Batched.polygon(main,regular_polygon(centre,14.0*maxf(main.zoom,1.0),3,0.0),Color("e8b54a",news_alpha(news)))
			main.floor_painter.floor_tag(centre+Vector2(18,-8),news.text)
		else: main.floor_painter.floor_tag(door+Vector2(-40,-lift),news.text)

# ---------------------------------------------------------------- drawing and the screen-reader text

func draw() -> void:
	update_reader()
	draw_effects()
	if main.build_mode: return
	for mark in emergencies(): draw_icon(mark)
	if main.hud!=null: for walk in main.hud.hunts: walk.draw()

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
	# #231: every machine with its tile and state, so the floor can be read without the picture.
	for index in main.model.s.stations.size(): out.append(machine_text(index))
	return out

## #231: one machine as a screen reader hears it: name, tile and state (its problem first).
func machine_text(index: int) -> String:
	var model=main.model
	var station: Dictionary=model.s.stations[index]
	var cell: Vector2i=model.cell_vec(station.cell)
	var issue: String=main.hud_panels.machine_issue(index)
	return L.f("%s · tile %d,%d · %s",[L.dynamic(model.station_name(station)),cell.x,cell.y,L.t(issue if not issue.is_empty() else model.station_activity(index))])

## #231: what is on one floor tile, for the keyboard floor cursor: the tile, then any machine and people.
func cell_text(cell: Vector2i) -> String:
	var model=main.model
	var parts: Array=[L.f("Tile %d,%d",[cell.x,cell.y])]
	if not model.floor_has(cell): return L.f("%s · %s",[parts[0],L.t("Outside the floor")])
	var empty: bool=true
	for index in model.s.stations.size():
		if cell in model.station_cells(model.s.stations[index]):
			parts[0]=machine_text(index)
			empty=false
	for w in model.s.workers:
		if not w.has("departed") and model.cell_vec(IdleDuties.shown_cell(w))==cell:
			parts.append(str(w.name))
			empty=false
	if empty: parts.append(L.t("Empty floor"))
	return " · ".join(parts)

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
