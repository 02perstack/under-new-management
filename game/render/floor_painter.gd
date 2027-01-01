extends RefCounted
const Company=preload("res://game/sim/company.gd")
const Batched=preload("res://game/render/batched.gd")

## Floor drawing pipeline: the isometric floor, machines, crew markers, routes, queue badges,
## overlays and the placement preview, drawn on main's canvas from main._draw().
## Split out of main.gd as a pure refactor: `main` is the floor scene (main.gd); every
## main.gd member is reached through it. Callers outside keep using main.gd, which forwards.

const Model = preload("res://game/sim/simulation.gd")
const WorkplaceCatalogue = preload("res://game/sim/workplace_catalogue.gd")
const UiTheme = preload("res://game/ui/ui_theme.gd")
const WallView = preload("res://game/ui/wall_view.gd")
const SitePlacement = preload("res://game/sim/site_placement.gd")
const RoomWorks = preload("res://game/sim/room_works.gd")
const Openings = preload("res://game/sim/wall_openings.gd")
const FloorArt = preload("res://game/render/floor_art.gd")
const FLOOR_INK = UiTheme.FLOOR_INK
const FLOOR_GOLD = UiTheme.FLOOR_GOLD
const FLOOR_TEAL = UiTheme.FLOOR_TEAL
const CRATE = Color("b98a55")
static var COLORS: Array=WorkplaceCatalogue.stage_column("color").map(func(hex): return Color(hex))
const Wellbeing = preload("res://game/sim/crew_wellbeing.gd")
const CrewLook = preload("res://game/render/crew_look.gd")
const RealArt = preload("res://game/render/real_art.gd")
const OWNER_LOOK={"hair_style":1,"headwear":"hard_hat","glasses":false,"ppe":[]}
const MachineArt = preload("res://game/render/machine_art.gd")
const MotionArt = preload("res://game/render/motion_art.gd")
const SectorArt = preload("res://game/render/sector_art.gd")
const Practice = preload("res://game/sim/supervised_practice.gd")
const L = preload("res://game/ui/localization.gd")
const Signals=preload("res://game/ui/floor_signals.gd")
const DockTruckArt=preload("res://game/render/dock_truck_art.gd")
const VehicleArt=preload("res://game/render/vehicle_art.gd")
const PlannerZones=preload("res://game/sim/planner_zones.gd")
const StatusVocabulary=preload("res://game/ui/status_vocabulary.gd")
## Crew floor markers (ACC-020). Every marker that applies is stacked above the worker, NOTICE nearest
## the head so it is never hidden by another state. Each line has a word and a distinct shape, the
## 30–59% fatigue band included, and the text grows with the large-floor-text setting. The same lines
## are given to the crew avatars as their accessible names (floor_hud.gd).
const MARKER_SHAPES={"NOTICE":"square","STEADY":"circle","TIRED":"triangle","EXHAUSTED":"diamond"}
const MARKER_OUTLINE=Color("342f29")
const LABEL_INK=Color("263438")
const WARNING_RED=Color("fa8d78")
const NOTICE_RED=Color("c9503c")
const PROGRESS_TRACK=Color("18272e")
const SCREEN_DARK=Color("17313b")
const YARD=Color("bdb9a6")
const ROAD=Color("626d6c")
const SECTOR_TINTS=[Color.WHITE,Color("a8e0d8"),Color("d6bdf0")]
const LABEL_COLOURS=[Color("e8743b"),Color("2e9c90"),Color("7a5cc2"),Color("c9503c")]
const GHOST_TINT=Color(0.55,0.95,0.9)
const GHOST_LINE=Color("0f6f66")
## #62: below this zoom a name covers what it names, so only alarms and the two dock signs stay.
const FAR_ZOOM=0.6
## #62: the Quality and Services views tint the whole floor, so they never look like the plain floor.
const LENS_WASH={3:Color(0.70,0.50,0.95,0.22),5:Color(0.30,0.75,0.85,0.25)}

var main
## Sweep (HC-32, AUD-12): wall segments depend only on the site outline, rooms and the two openings,
## yet merging them cost about 10 ms a frame on the mature workshop. They are rebuilt only when that
## signature changes. floor_painter.gd:wall_segments
var wall_cache_key: int=0
var wall_cache: Array=[]
## Station names, queue badges and floor tags drawn this frame; later captions move clear of them.
var caption_rects: Array[Rect2]=[]
## #62: progress bars and the worker names drawn this frame; names move down off these and the captions.
var bar_rects: Array[Rect2]=[]
var name_rects: Array[Rect2]=[]
var dock_labels: Array[Rect2]=[]
## G-034: the round and square problem marks over machines; names and captions stay off them.
var icon_rects: Array[Rect2]=[]
var dock_signs: Array=[]
## Room names and the middle of the wall each hangs on, rebuilt only when the walls, view or language change.
var room_names: Array=[]
var room_names_key: int=0
## Door, truck and vehicle names waiting for a free spot once docks, rooms, tags and crew names have theirs.
var plate_requests: Array=[]
var station_name_rect: Rect2
## #59: the Ghost baseline's people and work drawn over the floor. Reads main.ghost, never writes it.
var show_ghost: bool=false
## #1687: the marks beside a coloured tile in this frame, [layer, mark, point], for the tests.
var tile_marks: Array=[]


var company_sign: Rect2=Rect2()

func _init(host) -> void:
	main=host


func wall_segments() -> Array:
	var site: Dictionary=main.model.s.get("site",{})
	var key: int=hash([main.model.site_width(),main.model.site_height(),site.get("mask",[]),site.get("rooms",[]),site.get("windows",[]),
		main.model.receiving_cell(),main.model.dispatch_cell(),RoomWorks.picture(main.model)])
	if key!=wall_cache_key or wall_cache.is_empty():
		wall_cache=main.wall_view.segments(main.model)
		wall_cache_key=key
	return wall_cache


func small_window_extra() -> int:
	return maxi(0,main.hud.least_text-15) if main.hud!=null else 0


## The floor text setting, plus what a small window adds so machine, crew and waiting labels stay readable (#62).
func floor_text_extra() -> int:
	return small_window_extra()+(4*main.shell.floor_text_step() if main.shell!=null else 0)


## Station name captions on the floor: zoom-scaled, plus the Larger floor text setting.
func station_name_font_size() -> int:
	return maxi(9,int(11*name_zoom()))+floor_text_extra()

## The realistic floor comes twice as close as the drawn one; names stop growing where the drawn floor stops.
func name_zoom() -> float: return minf(main.zoom,main.floor_camera.MAX_ZOOM)


func crew_marker_font_size() -> int:
	return maxi(9,mini(14,int(11*main.zoom)))+floor_text_extra()


func crew_status_marker(w: Dictionary) -> String: return status_for(main.model,w)

## The duty marker over a person's head; headless tests read it without a floor.
static func status_for(model, w: Dictionary) -> String:
	if model.worker_incident_active(w): return "AWAY"
	if model.window_active(w.get("personal_leave",[])): return "TIME OFF"
	if not model.roster_window_active(w): return "OFF SHIFT"
	if model.calendar_break_active(w): return "BREAK"
	if w.task=="Dock duty": return "DOCK"
	if w.task=="Inbound dock duty": return "UNLOAD"
	if w.task in ["Equipment duty","Vehicle duty"]: return "EQUIPMENT"
	# HC-20: the walk to the purchasing office shows on the floor like the other duties.
	if w.task=="To purchasing office": return "OFFICE"
	if w.has("aisle_wait_tile"): return "AISLE WAIT"
	if w.training>0: return "MENTOR" if w.task=="Mentoring" else "TRAINING"
	if w.get("break_until",0)>model.s.minute: return "BREAK"
	if Practice.ready(w): return "SIGN-OFF"
	return ""


## PX-024: the dispatch lead, or the holder of a delegated lead role.
static func is_lead(model, w: Dictionary) -> bool:
	var holders: Array=[int(model.s.get("business",{}).get("lead",-1))]
	var roles: Dictionary=model.s.get("delegation",{}).get("roles",{})
	for role in ["dock","floor","quality"]: holders.append(int(roles.get(role,{}).get("holder",-1)))
	return holders.any(func(index): return index>=0 and index<model.s.workers.size() and is_same(model.s.workers[index],w))


## Marker lines for one worker, nearest the head first: [{id, text, shape}].
func crew_markers(w: Dictionary) -> Array[Dictionary]:
	var lines: Array[Dictionary]=[]
	if w.has("departed"): return lines
	var wellbeing: Dictionary=w.get("wellbeing",{})
	if wellbeing.has("notice"): lines.append({"id":"NOTICE","text":L.t("NOTICE"),"shape":"square"})
	var status: String=crew_status_marker(w)
	if not status.is_empty(): lines.append({"id":status,"text":L.t(status),"shape":"ring"})
	if is_lead(main.model,w): lines.append({"id":"LEAD","text":L.t("LEAD"),"shape":"diamond"})
	var fatigue: int=int(wellbeing.get("fatigue",0))
	if fatigue>=300:
		var band: String="EXHAUSTED" if fatigue>=Wellbeing.EXHAUSTED else ("TIRED" if fatigue>=Wellbeing.TIRED else "STEADY")
		lines.append({"id":band,"text":"%s %d%%" % [L.t(band),fatigue/10],"shape":MARKER_SHAPES[band]})
	return lines


func crew_marker_text(w: Dictionary) -> String:
	return ", ".join(crew_markers(w).map(func(marker): return marker.text))


func draw_marker_shape(centre: Vector2, radius: float, shape: String, colour: Color) -> void:
	match shape:
		"square":
			main.draw_rect(Rect2(centre-Vector2.ONE*radius,Vector2.ONE*radius*2),colour)
			Batched.rect(main,Rect2(centre-Vector2.ONE*radius,Vector2.ONE*radius*2),MARKER_OUTLINE,false,1.0)
		"triangle":
			var points=PackedVector2Array([centre+Vector2(0,-radius*1.1),centre+Vector2(radius*1.1,radius*0.9),centre+Vector2(-radius*1.1,radius*0.9)])
			Batched.polygon(main,points,colour)
			points.append(points[0])
			Batched.polyline(main,points,MARKER_OUTLINE,1.0,true)
		"diamond":
			var points=PackedVector2Array([centre+Vector2(0,-radius*1.2),centre+Vector2(radius*1.2,0),centre+Vector2(0,radius*1.2),centre+Vector2(-radius*1.2,0)])
			Batched.polygon(main,points,colour)
			points.append(points[0])
			Batched.polyline(main,points,MARKER_OUTLINE,1.0,true)
		"circle":
			Batched.circle(main,centre,radius,colour)
			Batched.arc(main,centre,radius,0,TAU,14,MARKER_OUTLINE,1.0,true)
		_:
			Batched.arc(main,centre,radius,0,TAU,14,MARKER_OUTLINE,1.5,true)


func draw_crew_markers(font: Font, p: Vector2, index: int) -> void:
	var w: Dictionary=main.model.s.workers[index]
	var lines: Array[Dictionary]=crew_markers(w)
	var size: int=crew_marker_font_size()
	var colours: Dictionary={"NOTICE":NOTICE_RED,"STEADY":Color("7f9a6b"),"TIRED":Color("d99a2b"),"EXHAUSTED":NOTICE_RED,"LEAD":FLOOR_GOLD}
	var origin: Vector2=p+Vector2(-21,-51)*main.zoom
	var step: float=size+5.0
	var drawn: Array=[]
	for row in lines.size():
		var marker: Dictionary=lines[row]
		var baseline: Vector2=origin-Vector2(0,step*row)
		var width: float=font.get_string_size(marker.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var plate=Rect2(baseline+Vector2(-3,-size-1),Vector2(width+size*1.2+8,size+5))
		# #295/#296: important statuses stay; the others fade (or hide under reduced motion) unless hovered or selected.
		var a: float=main.floor_signals.status_alpha(index,marker.id)
		if a>0.0:
			caption_rects.append(plate)
			main.draw_rect(plate,Color(1,0.98,0.94,0.82*a))
			if Signals.WORKER_MARKS.has(marker.id): main.floor_signals.draw_status_mark(baseline+Vector2(size*0.5,-size*0.35),size*0.45,marker.id,a)
			else: draw_marker_shape(baseline+Vector2(size*0.4,-size*0.35),size*0.32,marker.shape,Color(colours.get(marker.id,Color("d8d2c4")),a))
			main.draw_string(font,baseline+Vector2(size*1.15,0),marker.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(MARKER_OUTLINE,a))
		drawn.append({"id":marker.id,"text":marker.text,"rect":plate})
	main.crew_marker_cache[index]={"size":size,"lines":drawn}
	var fatigue: int=int(w.get("wellbeing",{}).get("fatigue",0))
	if fatigue>=300:
		var bar=Rect2(p+Vector2(-14,22)*main.zoom,Vector2(28,3)*main.zoom+Vector2(0,floor_text_extra()*0.5))
		main.draw_rect(bar,PROGRESS_TRACK)
		main.draw_rect(Rect2(bar.position,Vector2(bar.size.x*fatigue/Wellbeing.FATIGUE_MAX,bar.size.y)),colours["EXHAUSTED" if fatigue>=Wellbeing.EXHAUSTED else ("TIRED" if fatigue>=Wellbeing.TIRED else "STEADY")])
		for threshold in [300,Wellbeing.TIRED,Wellbeing.EXHAUSTED]:
			var x: float=bar.position.x+bar.size.x*threshold/Wellbeing.FATIGUE_MAX
			main.draw_line(Vector2(x,bar.position.y-1),Vector2(x,bar.end.y+1),UiTheme.CREAM,1.0)


func diamond(p: Vector2, color: Color, outline: Color = Color.TRANSPARENT, canvas: CanvasItem=null) -> void:
	if canvas==null: canvas=main
	var pts=PackedVector2Array([p+Vector2(0,-15.5)*main.zoom,p+Vector2(31,0)*main.zoom,p+Vector2(0,15.5)*main.zoom,p+Vector2(-31,0)*main.zoom])
	Batched.polygon(canvas,pts,color)
	if outline.a>0:
		pts.append(pts[0])
		Batched.polyline(canvas,pts,outline,1.0,true)


## #1687: what a coloured tile means, as strokes on a tile 62 wide and 31 high, so that nobody needs the colour.
## cross: not here, or stopped · ring: waiting, or room to work · bars: keep clear · notice, alarm: medium and high risk.
const TILE_MARKS={
	"cross":[[Vector2(-10,-5),Vector2(10,5)],[Vector2(-10,5),Vector2(10,-5)]],
	"ring":[[Vector2(0,-6),Vector2(8.5,-4.2),Vector2(12,0),Vector2(8.5,4.2),Vector2(0,6),Vector2(-8.5,4.2),Vector2(-12,0),Vector2(-8.5,-4.2),Vector2(0,-6)]],
	"tick":[[Vector2(-8,0),Vector2(-2,4),Vector2(9,-5)]],
	"bars":[[Vector2(-12,-1),Vector2(0,5)],[Vector2(0,-5),Vector2(12,1)]],
	"notice":[[Vector2(0,-7),Vector2(0,2)],[Vector2(0,5),Vector2(0,6.5)]],
	"alarm":[[Vector2(-4,-7),Vector2(-4,2)],[Vector2(-4,5),Vector2(-4,6.5)],[Vector2(4,-7),Vector2(4,2)],[Vector2(4,5),Vector2(4,6.5)]]}

func mark_tile(point: Vector2, mark: String, colour: Color, canvas=null) -> void:
	if mark.is_empty(): return
	if canvas==null: canvas=main
	for pass_now in [[UiTheme.INK,4.5],[colour,2.0]]: # the dark edge keeps the mark readable on every floor finish
		for stroke in TILE_MARKS[mark]:
			Batched.polyline(canvas,PackedVector2Array(stroke.map(func(at): return point+at*main.zoom)),pass_now[0],maxf(1.0,pass_now[1]*main.zoom),true)
	tile_marks.append([canvas,mark,point])


# Low-profile mounting shoe with a brass tag and recessed ventilation.
func machine_mount(center: Vector2,kind: int) -> void:
	if main.floor_3d.on: return
	var z: float=main.zoom
	var enamel: Color=Color(["e57832","269884","468cca","b05837","547098","9567af","67a788","cca035"][kind%8])
	block(center,5,enamel,1.16)
	block(center-Vector2(0,4)*z,1,Color("b6c6c2"),1.07)
	Batched.line(main,center+Vector2(-26,-5)*z,center+Vector2(0,8)*z,Color("ecfbef"),1.4*z,true)
	for sign_x in [-1,1]:
		Batched.circle(main,center+Vector2(22*sign_x,-4)*z,1.45*z,Color("334041"))
	Batched.line(main,center+Vector2(8,7)*z,center+Vector2(19,1.5)*z,Color("ffbf58"),2*z,true)
	for x in [6,10,14,18]:
		var v: Vector2=center+Vector2(-x,11-x*0.5)*z
		Batched.line(main,v,v+Vector2(0,2.5)*z,Color("162e34"),2*z,true)

func block(p: Vector2, height: float, color: Color, scale_value: float = 1.0) -> void:
	if not main.floor_3d.on: solid_block(p,height,color,scale_value)

func solid_block(p: Vector2, height: float, color: Color, scale_value: float = 1.0) -> void:
	var sx=25*main.zoom*scale_value
	var sy=12.5*main.zoom*scale_value
	var h=height*main.zoom
	var top=PackedVector2Array([p+Vector2(0,-sy-h),p+Vector2(sx,-h),p+Vector2(0,sy-h),p+Vector2(-sx,-h)])
	Batched.polygon(main,PackedVector2Array([p+Vector2(-sx,-h),p+Vector2(0,sy-h),p+Vector2(0,sy),p+Vector2(-sx,0)]),color.darkened(0.35))
	Batched.polygon(main,PackedVector2Array([p+Vector2(sx,-h),p+Vector2(0,sy-h),p+Vector2(0,sy),p+Vector2(sx,0)]),color.darkened(0.18))
	Batched.polygon(main,top,color)


## The still part of the floor, drawn on the backdrop layer (floor_backdrop.gd) behind everything below.
func draw_backdrop(canvas: CanvasItem) -> void:
	tile_marks=tile_marks.filter(func(row): return row[0]!=canvas)
	var solid: bool=main.floor_3d.on  # the 3D models stand behind this layer, so only its marks are drawn
	if main.floor_3d.eyes: return
	var real: bool=RealArt.on and not solid
	if not solid: canvas.draw_rect(Rect2(Vector2.ZERO,main.size),UiTheme.GROUND)
	main.wall_view.set_site(main.model.site_width(),main.model.site_height())
	main.floor_geometry.prepare(main.model.site_width(),main.model.site_height(),main.model.s.get("site",{}).get("mask",[]),main.wall_view.turn,int(main.model.s.get("factory_finish",0)))
	if real: draw_real_ground(canvas)
	elif not solid: draw_yard(canvas)
	canvas.draw_set_transform(main.origin+main.pan,0.0,Vector2.ONE*main.zoom)
	if not solid and not real: canvas.draw_mesh(main.floor_geometry.mesh,null)
	if not (solid or real) or main.build_mode or main.strong_grid: canvas.draw_multiline(main.floor_geometry.seams,Color("514c44") if main.build_mode or main.strong_grid else Color("a59e8e"))
	canvas.draw_set_transform(Vector2.ZERO)
	if not solid: FloorArt.draw_floors(canvas,main.model,main.zoom)
	if LENS_WASH.has(main.floor_view):
		canvas.draw_mesh(main.floor_geometry.mesh,null,Transform2D(0.0,Vector2.ONE*main.zoom,0.0,main.origin+main.pan),LENS_WASH[main.floor_view])
	# Window light falls only on occupied floor tiles. Cache with the static floor.
	if not solid and not real and not main.build_mode and not main.strong_grid:
		for x in range(main.model.site_width()):
			for y in range(mini(5,main.model.site_height())):
				if not main.model.floor_has(Vector2i(x,y)): continue
				var phase=posmod(x+1,4)
				var point: Vector2=main.floor_camera.iso(Vector2(x,y))
				var light=Color(1.0,0.86,0.48,0.42-y*0.08) if phase in [1,2] else Color(0.15,0.27,0.33,0.09-y*0.015)
				diamond(point,light,Color.TRANSPARENT,canvas)
				if phase in [1,2] and y<3:
					var bar: Vector2=main.floor_camera.iso(Vector2(x+0.44,y))-point
					var inset: Vector2=main.floor_camera.iso(Vector2(x,y+0.04))-point
					Batched.line(canvas,point-bar+inset,point+bar+inset,Color(0.31,0.25,0.19,0.12),2.5*main.zoom,true)
				if phase==1:
					var edge: Vector2=main.floor_camera.iso(Vector2(x-0.42,y))
					var axis: Vector2=main.floor_camera.iso(Vector2(x,y+0.48))-point
					Batched.line(canvas,edge-axis,edge+axis,Color(0.26,0.25,0.21,0.14),2*main.zoom,true)
	var exclusion=Color("8d463e")
	for tile in Model.SafetyIncidents.restricted_tiles(main.model.s):
		var point=main.floor_camera.iso(Vector2(tile))
		diamond(point,Color(exclusion,0.37),exclusion,canvas)
		for slope in [-1,1]:
			var arm=Vector2(10,5*slope)*main.zoom
			Batched.line(canvas,point-arm,point+arm,exclusion,2.0,true)
	# A safety walk (#533) hides the marks: they would give its findings away.
	var marks: Dictionary={} if Model.SafetyWalk.active(main.model) else Model.SafetyWork.floor_marks(main.model)
	for tile in marks:
		var tone=Color("c9892c") if marks[tile]=="medium" else Color("b3342b")
		diamond(main.floor_camera.iso(Vector2(tile)),Color(tone,0.22),tone,canvas)
		mark_tile(main.floor_camera.iso(Vector2(tile)),"notice" if marks[tile]=="medium" else "alarm",tone.lightened(0.45),canvas)
	var walls: Array=wall_segments()
	var wall_focus=main.floor_camera.wall_focus_cell()
	if not solid: main.wall_view.draw(canvas,main.floor_camera.iso,main.zoom,walls,false,wall_focus)
	# Storage stands against the back walls, so it draws after them and the walls never cut it off.
	if not solid and not real: SectorArt.draw_dressing(canvas,main.model,main.zoom)
	for structure in main.model.s.get("site",{}).get("structure",[]):
		var point: Vector2=main.floor_camera.iso(Vector2(main.model.cell_vec(structure.tile)))
		match structure.kind:
			"wall":
				var rise: float=0.0 if main.wall_view.mode==WallView.DOWN else (WallView.STUB_HEIGHT if main.wall_view.mode==WallView.CUTAWAY else 23.0)
				Batched.line(canvas,point+Vector2(-23,11)*main.zoom,point+Vector2(23,-11)*main.zoom,Color("527571"),maxf(2,9*main.zoom),true)
				if rise>0: Batched.line(canvas,point+Vector2(-23,11-rise)*main.zoom,point+Vector2(23,-11-rise)*main.zoom,Color("fff4e2"),maxf(2,4*main.zoom),true)
			"column":
				Batched.circle(canvas,point,8*main.zoom,Color("314748"))
				Batched.line(canvas,point,point-Vector2(0,23)*main.zoom,Color("b0a893"),maxf(2,8*main.zoom),true)
			"door":
				diamond(point,Color("75866b"),FLOOR_GOLD,canvas)
				canvas.draw_string(main.font,point+Vector2(-16,4)*main.zoom,L.t("DOOR"),HORIZONTAL_ALIGNMENT_LEFT,-1,10+floor_text_extra(),UiTheme.TANGERINE_DARK)
	# HF-20: the planner's yards and ramps show on the floor too.
	for region in main.model.s.get("site",{}).get("terrain",[]):
		var bounds: Array=region.bounds
		var tint: Color=Color("8f8a76") if region.surface=="gravel" else Color("7d8489")
		for y in int(bounds[3]):
			for x in int(bounds[2]):
				var point: Vector2=main.floor_camera.iso(Vector2(int(bounds[0])+x,int(bounds[1])+y))
				diamond(point,Color(tint,0.55),tint.darkened(0.3),canvas)
				if region.kind=="ramp": canvas.draw_line(point+Vector2(-12,0)*main.zoom,point+Vector2(12,0)*main.zoom,FLOOR_GOLD,maxf(1.0,2.0*main.zoom))
		var first: Vector2=main.floor_camera.iso(Vector2(int(bounds[0]),int(bounds[1])))
		canvas.draw_string(main.font,first+Vector2(-20,-4)*main.zoom,L.site_name(str(region.name)),HORIZONTAL_ALIGNMENT_LEFT,-1,10+floor_text_extra(),LABEL_INK)
	for y in range(main.model.site_height()):
		if not main.model.floor_has(Vector2i(0,y)): continue
		var p=main.floor_camera.iso(Vector2(-0.6,y))
		Batched.line(canvas,p+Vector2(-9,0),p+Vector2(0,5),FLOOR_GOLD.darkened(0.3),3,true)


## The realistic floor's ground: asphalt all round and concrete inside, both lying still under the camera.
func draw_real_ground(canvas: CanvasItem) -> void:
	canvas.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	var view: Vector2=main.wall_view.view_size()
	var origin: Vector2=main.origin+main.pan
	RealArt.ground(canvas,"ground_asphalt",Vector2(-40,-40),view+Vector2(40,40),origin,main.zoom)
	if main.floor_geometry.mask.is_empty():
		RealArt.ground(canvas,"ground_concrete",Vector2(-0.5,-0.5),view-Vector2(0.5,0.5),origin,main.zoom)
		RealArt.ground(canvas,"ground_wear",Vector2(-0.5,-0.5),view-Vector2(0.5,0.5),origin,main.zoom,RealArt.WEAR)
	else:
		for y in main.model.site_height():
			for x in main.model.site_width():
				if not main.model.floor_has(Vector2i(x,y)): continue
				var at: Vector2=main.floor_geometry.view_cell(x,y)
				RealArt.ground(canvas,"ground_concrete",at-Vector2(0.5,0.5),at+Vector2(0.5,0.5),origin,main.zoom)
				RealArt.ground(canvas,"ground_wear",at-Vector2(0.5,0.5),at+Vector2(0.5,0.5),origin,main.zoom,RealArt.WEAR)

## What the shift does to the floor: worn walking lines, scraps round the machines and the sun as it moves.
func draw_real_marks(walls: Array) -> void:
	RealArt.path(main,main.model,main.floor_camera.iso,main.zoom)
	var clock: Dictionary=main.model.calendar_snapshot()
	for wall in walls:
		if wall.kind!="room" and not main.wall_view.faces_camera(wall): RealArt.sunlight(main,main.floor_camera.iso(wall.a),main.floor_camera.iso(wall.b),wall.a.distance_to(wall.b),float(clock.hour)+float(clock.minute)/60.0,main.zoom)
	for st in main.model.s.stations:
		var span: Vector2=Vector2(main.model.footprint_size(st))
		RealArt.litter(main,st,main.model,main.floor_camera.iso(Vector2(st.cell[0],st.cell[1])+(span-Vector2.ONE)*0.5),Vector2(31,15.5)*(0.5+0.35*(span.x+span.y)*0.5+0.15),main.zoom)

## #73: the yard around the building, with a road beyond the dispatch end.
func draw_yard(canvas: CanvasItem) -> void:
	var width: float=main.model.site_width()
	var height: float=main.model.site_height()
	var quad=func(a: Vector2, b: Vector2, colour: Color):
		Batched.polygon(canvas,PackedVector2Array([main.floor_camera.iso(a),main.floor_camera.iso(Vector2(b.x,a.y)),main.floor_camera.iso(b),main.floor_camera.iso(Vector2(a.x,b.y))]),colour)
	quad.call(Vector2(-3.5,-1.5),Vector2(width+4.5,height+1.5),YARD)
	# Paving joints, planted verge and kerbs live in the cached yard, behind the playable mesh.
	for y in range(0,int(height)+1,2):
		quad.call(Vector2(-3.5,y-0.5),Vector2(width+1.5,y-0.45),Color("a5a595"))
	quad.call(Vector2(-3.42,-1.42),Vector2(-2.15,height+1.42),Color("858e76"))
	quad.call(Vector2(-3.36,-1.36),Vector2(-2.25,height+1.36),Color("98b17d"))
	for row in range(0,int(height)+1,3):
		var base: Vector2=main.floor_camera.iso(Vector2(-2.85,row))
		draw_verge_tree(canvas,base,main.zoom*(0.85 if row%2 else 1.0))
		for i in range(6):
			var bud: Vector2=main.floor_camera.iso(Vector2(-3.18+0.12*(i%3),row+0.38+0.16*i))
			Batched.circle(canvas,bud,3.0*main.zoom,Color("568157"))
			Batched.circle(canvas,bud-Vector2(0,2)*main.zoom,1.8*main.zoom,Color("ffd474") if i%2 else Color("fff5cc"))
	quad.call(Vector2(width+1.38,-1.5),Vector2(width+3.62,height+1.5),Color("eee4c9"))
	quad.call(Vector2(width+1.5,-1.5),Vector2(width+3.5,height+1.5),ROAD)
	var dock: float=main.model.dispatch_cell().y
	quad.call(Vector2(width-0.5,dock-0.6),Vector2(width+1.5,dock+0.6),ROAD)
	# A narrow shadow grounds the slab without painting over the dispatch apron.
	quad.call(Vector2(-0.74,-0.55),Vector2(width-0.43,height-0.28),Color("35444332"))
	canvas.draw_dashed_line(main.floor_camera.iso(Vector2(width+2.5,-1.5)),main.floor_camera.iso(Vector2(width+2.5,height+1.5)),YARD,maxf(1.0,2.0*main.zoom),9.0*main.zoom)


## Small faceted crowns use the same projection and outline weight as the workshop.
func draw_verge_tree(canvas: CanvasItem, base: Vector2, scale: float) -> void:
	var v=func(x: float,y: float): return base+Vector2(x,y)*scale
	Batched.polygon(canvas,PackedVector2Array([v.call(-24,4),v.call(-5,-5),v.call(12,2),v.call(-8,12)]),Color("31473650"))
	Batched.line(canvas,base,v.call(0,-29),Color("634a37"),5*scale,true)
	for tuft in [Vector3(-8,-25,12),Vector3(7,-29,14),Vector3(-2,-40,13)]:
		var top: Vector2=base+Vector2(tuft.x,tuft.y)*scale
		var r: float=tuft.z*scale
		var a=top+Vector2(-1,-0.35)*r
		var b=top+Vector2(0,0.1)*r
		var c=top+Vector2(1,-0.35)*r
		var d=Vector2.DOWN*r*0.85
		Batched.polygon(canvas,PackedVector2Array([a,b,b+d,a+d*0.8]),Color("507c61"))
		Batched.polygon(canvas,PackedVector2Array([b,c,c+d*0.8,b+d]),Color("77a366"))
		Batched.polygon(canvas,PackedVector2Array([a,top+Vector2(0,-0.95)*r,c,b]),Color("b6cf76"))

## Trucks for sites that model no carrier yard: they follow the orders waiting or leaving and the next
## supplier delivery. A site with its own shipping or yard truck keeps that one only.
static func yard_trucks(model, minute: float) -> Array[Dictionary]:
	var trucks: Array[Dictionary]=[]
	if model.s.get("shipping",{}).is_empty():
		var loads: int=0
		var gone: float=INF
		for job in model.s.jobs:
			if job.status=="Ready to dispatch": loads+=1
			elif job.status=="In transit":
				var left: float=minute-(int(job.delivery_due)-Model.TRANSIT_TIME)
				if left>=0.0 and left<DockTruckArt.EXIT_MINUTES: gone=minf(gone,left)
		var dispatch:=Vector2(model.dispatch_cell())
		var edge: float=model.site_width()-dispatch.x
		if gone<INF: trucks.append({"at":dispatch+Vector2(lerpf(edge,edge+4.0,gone/DockTruckArt.EXIT_MINUTES),0),"label":L.t("DEPARTING"),"loads":1})
		elif loads>0: trucks.append({"at":dispatch+Vector2(edge+0.8,0),"label":L.t("AT DOCK"),"loads":loads})
	var supply: Dictionary=model.s.get("supply",{})
	var incoming: Array=supply.get("incoming",[])
	if not incoming.is_empty() and supply.get("receiving",{}).get("yard_truck",{}).is_empty():
		var wait: float=float(incoming[0].arrival)-minute
		if wait<=DockTruckArt.APPROACH_MINUTES:
			var receiving:=Vector2(model.receiving_cell())
			trucks.append({"at":receiving+Vector2(-receiving.x-1.8-clampf(wait/DockTruckArt.APPROACH_MINUTES,0.0,1.0)*2.0,0),"label":L.t("ARRIVING"),"loads":0,"inbound":true})
	return trucks


## Everything draw_backdrop() shows. Room walls follow the selected worker; the rest follows the camera and layout.
func backdrop_key() -> int:
	var site: Dictionary=main.model.s.get("site",{})
	return hash([main.size,main.origin,main.pan,main.zoom,main.wall_view.turn,main.wall_view.mode,main.floor_camera.wall_focus_cell(),
		main.build_mode,main.strong_grid,LENS_WASH.get(main.floor_view),floor_text_extra(),main.model.site_width(),main.model.site_height(),site,RoomWorks.picture(main.model),main.model.s.get("factory_finish",0),
		SectorArt.dressing_of(main.model),Model.SafetyIncidents.restricted_tiles(main.model.s),main.font,TranslationServer.get_locale()])

## While the shift is paused nothing on the floor animates, so the floor is redrawn only when this changes.
## Changes made through the interface also ask for a redraw directly; this catches the rest.
var next_state_hash_ms: int=0
var paused_state_hash: int=0

func paused_key(now_ms: int=Time.get_ticks_msec()) -> int:
	if now_ms>=next_state_hash_ms:
		paused_state_hash=hash([main.model.s,main.ghost.s if main.ghost!=null else null])
		next_state_hash_ms=now_ms+250
	var tool=main.placement_tool
	return hash([backdrop_key(),paused_state_hash,main.hover,main.selected_station,main.selected_worker,
		main.tracked_order,main.build_kind,main.moving,main.floor_view,main.keyboard_floor,main.placement_rotation,main.placement_error,
		main.placement_preview,main.placement_findings,main.pending_paste,main.owner_pos,main.walking,main.reduced_motion,main.active_drawer,
		tool.selecting_region if "selecting_region" in tool else null,main.running,show_ghost,main.building_show.picture()])

func _draw() -> void:
	tile_marks=tile_marks.filter(func(row): return row[0]!=main)
	caption_rects.clear()
	station_name_rect=Rect2()
	bar_rects.clear()
	name_rects.clear()
	icon_rects.assign(main.inventory_surface.pictogram_marks().map(main.inventory_surface.pictogram_rect))
	if not main.build_mode: for mark in main.floor_signals.emergencies(): icon_rects.append(main.floor_signals.icon_rect(mark).grow(3))
	var walls: Array=wall_segments()
	var wall_focus=main.floor_camera.wall_focus_cell()
	if RealArt.on:
		RealArt.next_frame()
		draw_real_marks(walls)
	draw_receiving_and_docks(walls,wall_focus)
	draw_links_and_batches()
	draw_floor_objects()
	draw_overlays(walls,wall_focus)
	draw_dock_signs()
	draw_company_sign()

func dock_label(at: Vector2,caption: String,size: int,ink: Color) -> void:
	var extent=main.font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
	var top=at-Vector2(0,main.font.get_ascent(size))
	place_sign(below(Rect2(top,extent).grow(3),dock_labels+icon_rects),caption,size,ink)

## #62: a name that a card, a button or a callout would cut goes to a free place close by, or is left out.
func place_sign(sign: Rect2, caption: String, size: int, ink: Color) -> void:
	var taken: Array[Rect2]=dock_labels+icon_rects
	for cover in label_obstacles(): taken.append(cover)
	sign=free_spot(sign,taken)
	if sign.has_area(): add_sign(sign,caption,size,ink)

func add_sign(sign: Rect2, caption: String, size: int, ink: Color) -> void:
	if Company.chosen(main.model.s): ink=Company.SIGN_TEXT # #1940: on a plate in the company colour
	dock_labels.append(sign)
	dock_signs.append([sign,sign.position+Vector2(3,3+main.font.get_ascent(size)),caption,size,ink])

func names_shown() -> bool: return main.zoom>=FAR_ZOOM

## #62: a vehicle, door or truck name on the same plate as the dock signs, centred on `centre`.
func name_plate(centre: Vector2, caption: String, size: int) -> void:
	if names_shown(): plate_requests.append([centre,caption,size+plate_text_extra()])

## Room, door and vehicle names grow less, or on a phone they would hide the floor they name.
func plate_text_extra() -> int: return floor_text_extra()-maxi(0,small_window_extra()-5)

func place_name_plates() -> void:
	if plate_requests.is_empty(): return
	var taken: Array[Rect2]=dock_labels+caption_rects+icon_rects
	for cover in label_obstacles(): taken.append(cover)
	for name_rect in name_rects: taken.append(name_rect.grow(3))
	for entry in plate_requests:
		var extent: Vector2=main.font.get_string_size(entry[1],HORIZONTAL_ALIGNMENT_LEFT,-1,entry[2])
		var sign: Rect2=free_spot(Rect2(entry[0]-extent*0.5,extent).grow(3),taken)
		if not sign.has_area(): continue
		taken.append(sign)
		add_sign(sign,entry[1],entry[2],LABEL_INK)

## The rect moved at most two rows or most of its width until it is clear; an empty rect when the spot is too crowded.
static func free_spot(rect: Rect2, taken: Array[Rect2]) -> Rect2:
	for row in [0,-1,1,-2,2]:
		for column in [0.0,-0.6,0.6]:
			var moved:=Rect2(rect.position+Vector2(rect.size.x*column,(rect.size.y+2)*row),rect.size)
			var clear: bool=true
			for other in taken:
				if other.intersects(moved):
					clear=false
					break
			if clear: return moved
	return Rect2()

## #62: each room's name stands on its back wall, clear of the other plates and of the crew in front of the wall.
func draw_room_names(walls: Array, wall_focus) -> void:
	if not names_shown(): return
	var key: int=hash([wall_cache_key,main.wall_view.turn,main.wall_view.mode,wall_focus,TranslationServer.get_locale()])
	if key!=room_names_key:
		room_names_key=key
		room_names=main.wall_view.sign_walls(walls,wall_focus).map(func(wall): return {"at":(wall.a+wall.b)*0.5,"text":WallView.sign_caption(str(wall.name))})
	var size: int=maxi(9,int(10*name_zoom()))+plate_text_extra()
	for room in room_names:
		var extent: Vector2=main.font.get_string_size(room.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
		var top: Vector2=main.floor_camera.iso(room.at)-Vector2(extent.x*0.5,WallView.FULL_HEIGHT*main.zoom+extent.y)
		var plate: Rect2=Rect2(top,extent).grow(3)
		var sign: Rect2=free_spot(plate,dock_labels)
		place_sign(sign if sign.has_area() else WallView.clear_of(plate,dock_labels),room.text,size,LABEL_INK)

## #62: drawn after the walls, so the front wall never crosses out a dock sign.
func draw_dock_signs() -> void:
	place_name_plates()
	for entry in dock_signs:
		main.draw_rect(entry[0],Company.colour_of(main.model.s) if Company.chosen(main.model.s) else UiTheme.CREAM)
		Batched.rect(main,entry[0],UiTheme.TEAL_DARK,false,1.0)
		main.draw_string(main.font,entry[1],entry[2],HORIZONTAL_ALIGNMENT_LEFT,-1,entry[3],entry[4])

## #1303: the company's sign stands above the back corner of the floor, clear of the machines.
func draw_company_sign() -> void:
	company_sign=Rect2()
	var named: String=Company.name_of(main.model.s)
	if named.is_empty(): return
	var size: int=16+floor_text_extra()
	var extent: Vector2=main.font.get_string_size(named,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
	var at: Vector2=main.floor_camera.iso(Vector2(-0.5,-0.5))+Vector2(-extent.x*0.5,-48*main.zoom)
	company_sign=Rect2(at-Vector2(0,main.font.get_ascent(size)),extent).grow(6)
	main.draw_rect(company_sign,Company.colour_of(main.model.s))
	Batched.rect(main,company_sign,Company.SIGN_TEXT,false,2.0)
	main.draw_string(main.font,at,named,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Company.SIGN_TEXT)

## Receiving, the dock and inbound truck, dispatch and the outbound truck, fixtures and the fleet.
func draw_receiving_and_docks(walls: Array, wall_focus) -> void:
	dock_labels.clear()
	dock_signs.clear()
	plate_requests.clear()
	var receiving=main.floor_camera.iso(Vector2(main.model.receiving_cell()))
	var clear: float=0.0 if main.floor_3d.on else 1.0
	diamond(receiving,Color(Color("737853"),0.0 if RealArt.on else clear),FLOOR_GOLD)
	if not RealArt.stock(main,receiving,main.zoom,main.model.s.get("supply",{}).get("stock",[]).reduce(func(sum,n): return sum+int(n),0)): draw_workshop_sprite(main.workshop_art.pallet,receiving,122.0)
	var dock_size: int=maxi(11+floor_text_extra(),main.hud.figure_body)
	var receiving_text: String=L.t("Receiving").to_upper()
	var dock_width=main.font.get_string_size(receiving_text,HORIZONTAL_ALIGNMENT_LEFT,-1,dock_size).x
	var dock_baseline=receiving-Vector2(dock_width/2,48*main.zoom)
	dock_label(dock_baseline,receiving_text,dock_size,UiTheme.TANGERINE_DARK)
	var dock: Dictionary=main.model.s.get("supply",{}).get("receiving",{}).get("dock",{})
	if not dock.is_empty():
		draw_workshop_sprite(main.workshop_art.crate,receiving+Vector2(18,-5)*main.zoom,42.0)
		dock_label(dock_baseline-Vector2(0,main.font.get_height(dock_size)+8),L.t("CHECK IN") if Model.Receiving.ready(dock,main.model.s.minute) else L.t("UNLOADING"),dock_size,UiTheme.TANGERINE_DARK)
	var inbound_truck: Dictionary=main.model.s.get("supply",{}).get("receiving",{}).get("yard_truck",{})
	if not inbound_truck.is_empty():
		var label: String=L.f("INBOUND · %s",[L.t(str(inbound_truck.phase)).to_upper()])
		DockTruckArt.draw_at(main,main.floor_camera.iso(Vector2(main.model.cell_vec(inbound_truck.cell))),main.zoom,main.font,
			{"label":label,"loads":0,"inbound":true})
	if not main.floor_3d.on: SectorArt.draw_bay_floor(main,main.model,main.zoom)
	if main.model.s.get("site",{}).has("dispatch"):
		var dispatch=main.floor_camera.iso(Vector2(main.model.dispatch_cell()))
		diamond(dispatch,Color(Color("78958d"),clear),Color("32594f"))
		var dispatch_text: String=L.t("Dispatch").to_upper()
		var dispatch_width=main.font.get_string_size(dispatch_text,HORIZONTAL_ALIGNMENT_LEFT,-1,dock_size).x
		dock_label(dispatch+Vector2(-dispatch_width/2,31),dispatch_text,dock_size,LABEL_INK)
		var shipping_config: Dictionary=main.model.s.get("shipping",{})
		var truck_art=DockTruckArt
		var truck_minute: float=float(main.model.s.minute)
		if main.running and not main.reduced_motion: truck_minute+=clampf(main.accumulator/main.SECONDS_PER_TICK,0.0,1.0)
		var truck_pose: Dictionary=truck_art.outbound_pose(shipping_config,main.model.s.jobs,truck_minute)
		if not truck_pose.is_empty():
			var truck_cell=Vector2(main.model.cell_vec(truck_pose.cell)) if truck_pose.has("cell") else Vector2(main.model.dispatch_cell())+Vector2(truck_pose.offset,0)
			truck_art.draw_at(main,main.floor_camera.iso(truck_cell),main.zoom,main.font,truck_pose)
	var yard_minute: float=float(main.model.s.minute)
	if main.running and not main.reduced_motion: yard_minute+=clampf(main.accumulator/main.SECONDS_PER_TICK,0.0,1.0)
	for truck in yard_trucks(main.model,yard_minute):
		DockTruckArt.draw_at(main,main.floor_camera.iso(truck.at),main.zoom,main.font,truck)
	draw_room_names(walls,wall_focus)
	FloorArt.draw_fixtures(main,main.model,main.zoom)
	VehicleArt.draw_fleet(main,main.model,main.zoom,main.font)

## Belts and transfers, Ghost stations, batches waiting on the floor, carts, zones and routes.
func draw_links_and_batches() -> void:
	var links: Array=main.model.s.get("links",[])
	for index in links.size():
		var link: Dictionary=links[index]
		var start=main.floor_camera.iso(Vector2(main.model.cell_vec(link.from)))
		var end=main.floor_camera.iso(Vector2(main.model.cell_vec(link.to)))
		var stopped: bool=main.model.link_outage_active(link) or main.model.link_diagnostic(index).begins_with("Inactive")
		var stripe=Color("ffd08b") if stopped else Color("b4e0d2")
		var route: Array=link.get("route",[])
		if route.is_empty():
			main.draw_dashed_line(start,end,stripe,2*main.zoom,7*main.zoom)
			for job in main.model.floor_jobs():
				if job.status=="Automated transfer" and job.transfer_link==index:
					draw_batch(start.lerp(end,clampf(1.0-float(job.transfer_remaining)/float(maxi(1,int(link.minutes))),0,1)),38.0,job)
		else:
			for tile_index in range(1,route.size()):
				var a=main.floor_camera.iso(Vector2(main.model.cell_vec(route[tile_index-1])))
				var b=main.floor_camera.iso(Vector2(main.model.cell_vec(route[tile_index])))
				if main.floor_3d.on: continue
				Batched.line(main,a,b,Color("303a3a"),12*main.zoom,true)
				Batched.line(main,a,b,stripe,7*main.zoom,true)
				main.draw_dashed_line(a,b,Color("455456"),3*main.zoom,4*main.zoom)
			for job in main.model.floor_jobs():
				if job.status!="Automated transfer" or job.transfer_link!=index: continue
				var progress=clampf(1.0-float(job.transfer_remaining)/float(link.minutes),0,1)*(route.size()-1)
				var segment=mini(int(progress),route.size()-2)
				var a=main.floor_camera.iso(Vector2(main.model.cell_vec(route[segment])))
				var b=main.floor_camera.iso(Vector2(main.model.cell_vec(route[segment+1])))
				draw_batch(a.lerp(b,progress-segment),38.0,job)
		Batched.circle(main,end,3*main.zoom,stripe)
		if stopped: mark_tile(start.lerp(end,0.5) if route.is_empty() else main.floor_camera.iso(Vector2(main.model.cell_vec(route[route.size()/2]))),"cross",stripe)
	if main.keyboard_floor:
		diamond(main.floor_camera.iso(Vector2(main.hover)),Color(1,1,1,0.16),Color.WHITE)
	if main.ghost!=null and (show_ghost or not RealArt.on):
		for st in main.ghost.s.stations:
			diamond(main.floor_camera.iso(Vector2(st.cell[0],st.cell[1])),Color(0.4,0.85,0.8,0.04),Color(0.4,0.85,0.8,0.55))
	var on_tile: Dictionary={}
	for j in main.model.floor_jobs():
		if j.status in ["Waiting","Blocked output","Ready to dispatch"] or (j.status=="Assigned" and main.model.s.workers.any(func(worker): return worker.job==j.id and worker.task=="To pickup")):
			var p=main.floor_camera.iso(Vector2(j.cell[0],j.cell[1]))+Vector2((j.id%3-1)*8,-j.id%2*5)
			if main.handoffs.has(int(j.id)):
				var handoff: Dictionary=main.handoffs[int(j.id)]
				var from=main.floor_camera.iso(handoff.from)+Vector2((j.id%3-1)*8,-j.id%2*5)
				p=MotionArt.handoff_point(from,p,Time.get_ticks_msec()/1000.0-float(handoff.at),main.running and not main.reduced_motion)
			if j.has("outbound_cart_progress") and not j.get("outbound_cart_empty",false):
				draw_outbound_cart(p)
				p.y-=5*main.zoom
			if RealArt.on: # batches on one tile stand side by side, then on top of each other
				var place: int=int(on_tile.get(j.cell,0))
				on_tile[j.cell]=place+1
				if not main.handoffs.has(int(j.id)): p=main.floor_camera.iso(Vector2(j.cell[0],j.cell[1]))+(RealArt.SPOTS[place%4]-Vector2(0,9*(place/4)))*main.zoom
			draw_batch(p,54.0,j)
		elif internal_dispatch(j):
			var p=dispatch_batch_position(j)
			Batched.circle(main,p+Vector2(0,3)*main.zoom,9*main.zoom,Color(0.12,0.16,0.15,0.35))
			draw_batch(p,47.0,j)
	var shipping: Dictionary=main.model.s.get("shipping",{})
	if shipping.has("cart_cell") and not main.model.s.jobs.any(func(job): return job.has("outbound_cart_progress") and not job.get("outbound_cart_empty",false)):
		draw_outbound_cart(main.floor_camera.iso(Vector2(main.model.cell_vec(shipping.cart_cell))))
	var fleet: Array=shipping.get("fleet_positions",[])
	for index in fleet.size():
		if not main.model.s.jobs.any(func(job): return job.get("outbound_unit",-1)==index and not job.get("outbound_cart_empty",false)):
			draw_outbound_cart(main.floor_camera.iso(Vector2(main.model.cell_vec(fleet[index].cart_cell)))+Vector2(index*4,0)*main.zoom)
	if main.floor_view==1 or main.floor_view==4:
		var zones: Dictionary=PlannerZones.tiles(main.model.s.get("site",{}))
		var zone_tints={"storage":Color(0.92,0.62,0.24,0.25),"handoff":Color(0.22,0.75,0.62,0.28),"aisle":Color(0.40,0.66,0.91,0.25)}
		for tile in zones:
			var tint: Color=zone_tints[zones[tile]]
			diamond(main.floor_camera.iso(Vector2(tile)),tint,Color(tint,0.65))
			# The site designer's own letters; the legend explains them.
			main.draw_string_outline(main.font,main.floor_camera.iso(Vector2(tile))+Vector2(-5,5),PlannerZones.SYMBOLS[zones[tile]],HORIZONTAL_ALIGNMENT_LEFT,-1,14+floor_text_extra(),4,UiTheme.CREAM)
			main.draw_string(main.font,main.floor_camera.iso(Vector2(tile))+Vector2(-5,5),PlannerZones.SYMBOLS[zones[tile]],HORIZONTAL_ALIGNMENT_LEFT,-1,14+floor_text_extra(),UiTheme.INK)
	if main.floor_view==1: draw_worker_routes()

## Machines and crew, back to front.
func draw_floor_objects() -> void:
	var objects: Array=[]
	for i in main.model.s.stations.size():
		var st=main.model.s.stations[i]
		var span: Vector2=Vector2(main.model.footprint_size(st)-Vector2i.ONE)
		objects.append({"depth":main.wall_view.depth(Vector2(st.cell[0],st.cell[1])+span*0.5),"type":"station","index":i})
	for i in main.model.s.workers.size():
		var w=main.model.s.workers[i]
		if w.has("departed"): continue
		var shown: Array=Model.IdleDuties.shown_cell(w)
		objects.append({"depth":main.wall_view.depth(Vector2(shown[0],shown[1]))+0.2,"type":"worker","index":i})
	objects.sort_custom(func(a,b):return a.depth<b.depth)
	for obj in objects:
		if obj.type=="station":
			var st=main.model.s.stations[obj.index]
			var p=main.floor_camera.iso(Vector2(st.cell[0],st.cell[1]))
			var c=COLORS[st.kind]
			var arrived: int=main.building_show.station_step(st)
			if arrived<2: # #1943: a closed crate on each tile, then an open one
				var tiles: Array=main.model.station_cells(st)
				tiles.sort_custom(func(a,b): return main.wall_view.depth(Vector2(a))<main.wall_view.depth(Vector2(b)))
				for tile in tiles: solid_block(main.floor_camera.iso(Vector2(tile)),[26.0,10.0][arrived],CRATE)
				continue
			var solid: bool=main.floor_3d.on or RealArt.on
			if not solid: diamond(p+Vector2(5,4)*main.zoom,Color(0.18,0.14,0.1,0.24))
			for tile in main.model.station_cells(st):
				if solid and obj.index==main.selected_station: diamond(main.floor_camera.iso(Vector2(tile)),Color(FLOOR_GOLD,0.18),FLOOR_GOLD)
				if not solid: diamond(main.floor_camera.iso(Vector2(tile)),Color("466151") if obj.index==main.selected_station else Color("96998d"),FLOOR_GOLD if obj.index==main.selected_station else Color("797f74"))
				if not st.has("shape") and not solid: machine_mount(main.floor_camera.iso(Vector2(tile)),int(st.kind))
			if not RealArt.on or main.build_mode or obj.index==main.selected_station: diamond(main.floor_camera.iso(Vector2(main.model.service_cell(obj.index))),Color(0.4,0.8,0.7,0.08),Color("6c8c84"))
			if not solid: SectorArt.draw_mat(main,main.model,st,main.zoom)
			if st.has("shape"):
				# HC-11: the catalogue sprite fills the whole box, so a shaped machine is built from its own tiles.
				var tiles: Array=main.model.station_cells(st)
				tiles.sort_custom(func(a,b): return main.wall_view.depth(Vector2(a))<main.wall_view.depth(Vector2(b)))
				for tile in tiles: block(main.floor_camera.iso(Vector2(tile)),24.0,c)
			elif not draw_catalogue_machine(st): draw_machine(p,st.kind,c,main.model.station_level(st))
			if not solid: SectorArt.draw_topper(main,main.model,st,main.zoom)
			if not solid and main.model.s.has("supply") and not st.has("shape"):
				var wear_fraction=clampf(float(st.get("wear",0))/main.model.SERVICE_INTERVAL,0,1)
				for i in range(int(6*wear_fraction)):
					var start: Vector2=p+Vector2(-12+4*i,-8+posmod(i*7,5))*main.zoom
					var end=start+Vector2(3,-1.5)*main.zoom
					Batched.line(main,start,end,Color("724832"),1.8*main.zoom,true)
					Batched.line(main,start+Vector2.DOWN*main.zoom,end+Vector2.DOWN*main.zoom,Color("f5ddac"),0.75*main.zoom,true)
			var activity: String=main.model.station_activity(obj.index)
			var state: String=machine_state(obj.index)
			# Realistic floor: the moving machine, its lamp and its bar say "working"; every other state keeps its sign.
			if not RealArt.on or state!="working": draw_station_status(p+Vector2(20,-21)*main.zoom,activity,state)
			draw_stack_light(p+Vector2(-27,-22)*main.zoom,signal_state(activity,state))
			var level: int=main.model.station_level(st)
			for tier in range(1,level):
				main.draw_rect(Rect2(p+Vector2(-20+tier*7,-24)*main.zoom,Vector2(5,4)*main.zoom),FLOOR_GOLD)
			if obj.index==main.selected_station:  # #295: machine names show only for the selected machine
				draw_station_name(p,st,level)
			if st.busy>=0 and main.model.s.workers[st.busy].task=="Processing":
				var w=main.model.s.workers[st.busy]
				var total: int=w.get("processing_total",main.model.processing_time(main.model.s.jobs[w.job]))
				var amount=clampf(1.0-float(w.remaining)/maxi(1,total),0.0,1.0)
				var bar: Vector2=Vector2(30,2) if RealArt.on else Vector2(46,4)
				bar_rects.append(Rect2(p+Vector2(-bar.x*0.5,19)*main.zoom,bar*main.zoom))
				main.draw_rect(bar_rects.back(),PROGRESS_TRACK)
				main.draw_rect(Rect2(bar_rects.back().position,Vector2(bar.x*amount,bar.y)*main.zoom),c)
				if not solid and state=="working" and activity=="Working":
					var ms: int=Time.get_ticks_msec()
					MotionArt.draw(main,p,main.zoom,st.kind,activity,amount,float(ms)/1000.0,main.running and not main.reduced_motion,ms/120)
					# Follow the live batch along the feed bed. The stock stays still when paused.
					var feed: float=0.5 if main.reduced_motion else amount
					var part=p+Vector2(lerpf(-16.0,12.0,feed),10.0)*main.zoom
					draw_stock(part,st.kind,amount,main.model.s.jobs[w.job])
			if st.get("service_left",0)>0 or st.get("fixture_ready",0)>main.model.s.minute:
				draw_station_maintenance(p,st)
		else:
			var w=main.model.s.workers[obj.index]
			var p=main.floor_camera.worker_screen_position(w)
			if not main.floor_3d.on and not RealArt.on: Batched.circle(main,p+Vector2(0,3),8*main.zoom,Color(0,0,0,0.25))
			var taking_steps: bool=main.running and not main.reduced_motion and (not w.path.is_empty() or Model.IdleDuties.walking(w)) and not w.has("aisle_wait_tile") and main.model.within_worker_calendar(w)
			var step: int=floori(Time.get_ticks_msec()/190.0)+obj.index if taking_steps else 0
			if w.task in ["Training","Mentoring"] and not taking_steps:
				step=floori(Time.get_ticks_msec()/340.0)
			if not main.floor_3d.on and not draw_real_worker(w,obj.index,p,taking_steps): CrewLook.draw_worker(main,p,main.zoom,w,main.workshop_art.crew_texture(obj.index,w.task,taking_steps,step),true,
				CrewLook.motion_for(str(w.task),taking_steps,step,w.path.size(),main.running and not main.reduced_motion and (w.task not in ["Training","Mentoring"] or Practice.present(main.model,w))).merged(crew_cloth()))
			# #73: a carried batch shows the same product label as one standing on the floor.
			if w.task=="Carrying" and int(w.job)>=0:
				var look: Dictionary=product_look(main.model.s.jobs[w.job])
				if not look.is_empty(): draw_product_mark(p+Vector2(0,-15)*main.zoom,4.0*main.zoom,look)
			for skill in w.skills.size() if not RealArt.on or obj.index==main.selected_worker else 0:
				main.draw_rect(Rect2(p+Vector2(-10+skill*7,6)*main.zoom,Vector2(5,3)*main.zoom),COLORS[int(w.skills[skill])])
			draw_crew_markers(main.font,p,obj.index)

## #1940: clothing in the company colour, when the builder chose one.
func crew_cloth() -> Dictionary: return {"cloth":Company.colour_of(main.model.s)} if Company.chosen(main.model.s) else {}

## What the picture shows a worker doing: their task, or their duty between two tasks, or how tired they are.
func real_task(w: Dictionary) -> String:
	if Model.IdleDuties.working(w): return "Cleaning" if Model.IdleDuties.label(w)!="Calibrating" else "Processing"
	if w.task=="Available" and int(w.get("wellbeing",{}).get("fatigue",0))>=Wellbeing.TIRED: return "Tired"
	return str(w.task)

## The realistic picture of a worker, turned the way they walk or towards the station they work at.
func draw_real_worker(w: Dictionary, index: int, p: Vector2, moving: bool) -> bool:
	if not RealArt.on: return false
	var heading:=Vector2.ZERO
	if not w.path.is_empty(): heading=main.floor_camera.iso(Vector2(w.path[0][0],w.path[0][1]) if w.path[0] is Array else Vector2(w.path[0]))-p
	elif int(w.get("station",-1))>=0 and int(w.station)<main.model.s.stations.size():
		var cell: Array=main.model.s.stations[int(w.station)].cell
		heading=main.floor_camera.iso(Vector2(cell[0],cell[1]))-p
	var look: Dictionary=CrewLook.appearance(w)
	var still: bool=main.reduced_motion or not main.running
	return RealArt.person(main,p,main.zoom,CrewLook.look_key(w),look,RealArt.frame_name(real_task(w),moving,heading,0 if still else Time.get_ticks_msec()+index*170),
		heading.x<0.0,{"skin":Color(CrewLook.SKIN[int(look.skin)]),"hair":Color(CrewLook.HAIR[int(look.hair_colour)])}.merged({"cloth":Company.colour_of(main.model.s).lerp(Color.WHITE,0.35)} if Company.chosen(main.model.s) else {}))

## The owner, overhead walls, daylight, selection, tracked order, badges, overlays and placement preview.
func draw_overlays(walls: Array, wall_focus) -> void:
	var op=main.floor_camera.iso(main.owner_pos)
	if RealArt.person(main,op,main.zoom,"logistics",OWNER_LOOK,"front_stand0",false,{"skin":Color(CrewLook.SKIN[2]),"hair":Color(CrewLook.HAIR[0])}): pass
	elif not main.floor_3d.on: Batched.circle(main,op,8*main.zoom,Color("17272d"))
	if not RealArt.on and main.workshop_art.workers.size()>4: draw_workshop_sprite(main.workshop_art.workers[4],op,91.0)
	if RealArt.on:
		if names_shown(): floor_tag(op+Vector2(-13,10)*main.zoom,L.t("YOU"))
	elif names_shown(): main.draw_string(main.font,op+Vector2(-13,20)*main.zoom,L.t("YOU"),HORIZONTAL_ALIGNMENT_LEFT,-1,11+floor_text_extra(),Color("234e45"))
	FloorArt.draw_overhead(main,main.model,main.zoom)
	if not main.floor_3d.on: SectorArt.draw_crane(main,main.model,main.zoom)
	if not main.floor_3d.on: main.wall_view.draw(main,main.floor_camera.iso,main.zoom,walls,true,wall_focus)
	draw_daylight()
	draw_ghost_layer()
	draw_selected_worker()
	draw_tracked_order(main.font)
	draw_queue_badges()
	draw_worker_names(walls,wall_focus)
	draw_floor_view()
	if main.model.floor_has(main.hover) and (main.moving or main.build_kind>=0):
		var color: Color=FLOOR_TEAL if main.placement_error.is_empty() else WARNING_RED
		var base: Vector2i=main.build_footprint if not main.moving or main.selected_station<0 else main.model.cell_vec(main.model.s.stations[main.selected_station].get("footprint",[1,1]))
		var service=Model.service_tile(main.hover,main.placement_rotation,base)
		var p=main.floor_camera.iso(Vector2(main.hover))
		var access=main.floor_camera.iso(Vector2(service))
		diamond(p,Color(color,0.25),color)
		diamond(access,Color(color,0.12),color)
		Batched.line(main,p,access,color,2,true)
		if not main.placement_error.is_empty(): mark_tile(p,"cross",color)
		access_label(access,color)
		draw_placement_findings()
	draw_room_works()
	draw_site_preview()
	if main.placement_tool.drawable() and main.placement_tool.painted.is_empty() and main.model.floor_has(main.hover):
		# Size and price follow the corner being dragged.
		var size_text: String="%d × %d · %s" % [main.site_size.x,main.site_size.y,L.money(SitePlacement.price(main.site_build_id,main.site_size))]
		var corner: Vector2=main.floor_camera.iso(Vector2(main.hover+main.site_size-Vector2i.ONE))+Vector2(-50,34)*main.zoom
		main.draw_string_outline(main.font,corner,size_text,HORIZONTAL_ALIGNMENT_LEFT,-1,17+floor_text_extra(),6,UiTheme.CREAM)
		main.draw_string(main.font,corner,size_text,HORIZONTAL_ALIGNMENT_LEFT,-1,17+floor_text_extra(),UiTheme.INK)
	for pop in main.cost_pops:
		var age: float=0.0 if main.reduced_motion else clampf(float(Time.get_ticks_msec()-pop.at)/main.POP_MS,0.0,1.0)
		var spot: Vector2=main.floor_camera.iso(Vector2(pop.cell))
		if not main.reduced_motion: Batched.arc(main,spot,(10+34*age)*main.zoom,0,TAU,24,Color(FLOOR_GOLD,1.0-age),3*main.zoom,true)
		var at: Vector2=spot+Vector2(-24,-44-30*age)*main.zoom
		main.draw_string_outline(main.font,at,pop.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18+floor_text_extra(),6,UiTheme.CREAM)
		main.draw_string(main.font,at,pop.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18+floor_text_extra(),WARNING_RED)


func works_caption(work: Dictionary) -> String:
	return L.f("%s: %s · %s · ready at minute %d",[L.site_name(str(work.room)),{"resize":L.t("resizing"),"renovate":L.t("closed for renovation"),"demolish":L.t("closed for demolition")}[work.kind],L.t(RoomWorks.STAGES[work.kind][RoomWorks.stage(work,int(main.model.s.minute))]),int(work.finish)])


## #290-#292: a room under works is hatched red and tagged closed; a resize shows the new walls in gold.
func draw_room_works() -> void:
	for work in main.model.s.get(RoomWorks.KEY,[]):
		var room: Dictionary=RoomWorks.room_of(main.model.s,RoomWorks.room_item(main.model.s,int(work.uid)))
		if room.is_empty(): continue
		var closed: bool=work.kind!="resize"
		var area: Rect2i=RoomWorks.rect_of(room.bounds if closed else work.to)
		var color: Color=WARNING_RED if closed else FLOOR_GOLD
		var cells: Array=SitePlacement.cells_of(area.position,area.size)
		for index in cells.size():
			var point: Vector2=main.floor_camera.iso(Vector2(cells[index]))
			diamond(point,Color(color,0.28 if closed else 0.14),color)
			if closed and index>=cells.size()*RoomWorks.stage(work,int(main.model.s.minute))/3: Batched.line(main,point+Vector2(-12,0)*main.zoom,point+Vector2(12,0)*main.zoom,color,1.5*main.zoom,true)
		var caption: String=works_caption(work)
		floor_tag(main.floor_camera.iso(Vector2(area.position))+Vector2(-30,-34)*main.zoom,caption)


## Sweep (HC-19, HF-18): the one shared clock shown on the floor. Evening and night shifts dim the
## floor under a cool wash (dusk 18:00–20:00, night 20:00–06:00, dawn 06:00–07:00); markers, callouts
## and labels drawn after it stay at full contrast. floor_painter.gd:daylight
func daylight() -> Dictionary:
	var clock: Dictionary=main.model.calendar_snapshot()
	var hour: float=float(clock.hour)+float(clock.minute)/60.0
	if hour>=20.0 or hour<6.0: return {"phase":"night","alpha":0.26}
	if hour>=18.0: return {"phase":"dusk","alpha":0.26*(hour-18.0)/2.0}
	if hour<7.0: return {"phase":"dawn","alpha":0.26*(7.0-hour)}
	return {"phase":"day","alpha":0.0}


## #62: an ended shift gets a warm evening light at any hour, so it never looks like the middle of one.
func floor_light() -> Color:
	var alpha: float=float(daylight().alpha)
	return Color(0.36,0.13,0.20,0.24) if alpha<0.24 and main.session_ended() else Color(0.06,0.10,0.24,alpha)


func draw_daylight() -> void:
	var light: Color=floor_light()
	if light.a>0.0: main.draw_rect(Rect2(Vector2.ZERO,main.size),light)
	# G-048: the hall is lit at night, the yard is not.
	var dark: float=float(daylight().alpha)*2.0
	if dark<=0.0: return
	for part in yard_shade(): Batched.polygon(main,part,Color(0.02,0.04,0.12,dark))

## The screen without the hall and its back walls, in two halves so that neither has a hole.
## shortcut: a hall that is not a rectangle counts as its bounding box.
func yard_shade() -> Array:
	var to:=Vector2(main.model.site_width(),main.model.site_height())-Vector2.ONE*0.5
	var hall: PackedVector2Array=[]
	var rise: float=0.0 if main.wall_view.mode==WallView.DOWN else WallView.FULL_HEIGHT*main.zoom
	if main.floor_3d.on and rise>0.0: rise=main.floor_3d.Scene.WALL_HEIGHT*31.0*main.zoom*sqrt(2.0)*cos(PI/6)/main.floor_3d.Scene.tile_m(main.model)
	for corner in [Vector2(-0.5,-0.5),Vector2(to.x,-0.5),to,Vector2(-0.5,to.y)]:
		var foot: Vector2=main.floor_camera.iso(corner)
		hall.append_array([foot,foot-Vector2(0,rise)])
	hall=Geometry2D.convex_hull(hall)
	var middle: float=clampf(main.floor_camera.iso(to*0.5).x,1.0,main.size.x-1.0)
	var parts: Array=[]
	for half in [Rect2(0,0,middle,main.size.y),Rect2(middle,0,main.size.x-middle,main.size.y)]:
		parts.append_array(Geometry2D.clip_polygons([half.position,Vector2(half.end.x,0),half.end,Vector2(half.position.x,half.end.y)],hall))
	return parts


func draw_outbound_cart(point: Vector2) -> void:
	if main.floor_3d.on: return
	Batched.line(main,point+Vector2(-18,5)*main.zoom,point+Vector2(16,5)*main.zoom,Color("607a7b"),maxf(2,5*main.zoom),true)
	for offset in [-10,10]: Batched.circle(main,point+Vector2(offset,9)*main.zoom,3*main.zoom,Color("172b2e"))
	Batched.line(main,point+Vector2(15,4)*main.zoom,point+Vector2(21,-11)*main.zoom,FLOOR_GOLD,maxf(1,2*main.zoom),true)


func draw_tracked_order(font: Font) -> void:
	if main.tracked_order<0 or main.tracked_order>=main.model.s.jobs.size(): return
	var job: Dictionary=main.model.s.jobs[main.tracked_order]
	if job.status in ["Backlog","Scheduled","Delivered"] or (job.status=="In transit" and not internal_dispatch(job)): return
	var point=main.floor_camera.iso(Vector2(main.model.cell_vec(job.cell)))
	if internal_dispatch(job):
		point=dispatch_batch_position(job)
	elif job.status=="Automated transfer":
		var link: Dictionary=main.model.s.links[job.transfer_link]
		var route: Array=link.get("route",[link.from,link.to])
		if route.size()>=2:
			var progress=clampf(1.0-float(job.transfer_remaining)/float(link.minutes),0,1)*(route.size()-1)
			var segment=mini(int(progress),route.size()-2)
			var start=main.floor_camera.iso(Vector2(main.model.cell_vec(route[segment])))
			var finish=main.floor_camera.iso(Vector2(main.model.cell_vec(route[segment+1])))
			point=start.lerp(finish,progress-segment)
	else:
		for worker in main.model.s.workers:
			if worker.job==main.tracked_order and worker.task!="To pickup":
				point=main.floor_camera.worker_screen_position(worker)
				break
	var tag="#%02d" % (main.tracked_order+1)
	var offset=Vector2(0,-40)*main.zoom
	var anchor=point+offset
	Batched.line(main,point,anchor,FLOOR_GOLD,1.5*main.zoom,true)
	main.draw_rect(Rect2(anchor+Vector2(-18,-12)*main.zoom,Vector2(36,20)*main.zoom),Color("242922"))
	main.draw_string(font,anchor+Vector2(-13,3)*main.zoom,tag,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(10,int(12*main.zoom))+floor_text_extra(),FLOOR_GOLD)


func internal_dispatch(job: Dictionary) -> bool:
	return job.status=="In transit" and job.has("dispatch_route") and main.model.s.minute<job.delivery_due-Model.TRANSIT_TIME


func dispatch_batch_position(job: Dictionary) -> Vector2:
	var route: Array=job.dispatch_route
	var step: int=clampi(main.model.s.minute-int(job.dispatched_at),0,route.size()-2)
	var start=main.floor_camera.iso(Vector2(main.model.cell_vec(route[step])))
	if main.reduced_motion or not main.running or main.speed>4: return start
	var finish=main.floor_camera.iso(Vector2(main.model.cell_vec(route[step+1])))
	return start.lerp(finish,clampf(main.accumulator/main.SECONDS_PER_TICK,0.0,1.0))


## Stock changes shape with operation progress, never with wall time.
static func stock_profile(kind: int, amount: float) -> Vector2:
	if kind==0: return Vector2(15.0-6.0*clampf(amount,0.0,1.0),5)
	if kind==1: return Vector2(9,5+3*clampf(amount,0.0,1.0))
	if kind==2: return Vector2(9,8)
	return Vector2(9,5)


func draw_stock(part: Vector2, kind: int, amount: float, job: Dictionary) -> void:
	if main.floor_3d.on: return
	var z: float=main.zoom
	var size:=stock_profile(kind,amount)
	var origin:=part-Vector2(0,size.y-5)*z
	var colour: Color=product_look(job).get("colour",Color("f9be55"))
	main.draw_rect(Rect2(origin,size*z),Color("352e29"))
	main.draw_rect(Rect2(origin+Vector2.ONE*z,(size-Vector2(2,2))*z),colour)
	if kind in [1,2]:
		main.draw_rect(Rect2(origin+Vector2(0,size.y-5)*z,Vector2(size.x,1)*z),Color("352e29"))
	if kind==2:
		# Scan stripe indicates inspection progress, never a quality verdict.
		main.draw_rect(Rect2(origin+Vector2(1+6*amount,0)*z,Vector2(1.5,size.y)*z),Color("bffff1"))
	Batched.line(main,origin,origin+Vector2.RIGHT*size.x*z,Color("fff1c6"),z,true)


## #73: each product type has its own look: the crate is tinted by sector and carries its module's label.
static func product_look(job: Dictionary) -> Dictionary:
	if not job.has("product"): return {}
	var module: int=int(job.product.module)
	return {"tint":SECTOR_TINTS[int(job.get("sector",0))%SECTOR_TINTS.size()],"shape":MARKER_SHAPES.values()[module%4],"colour":LABEL_COLOURS[(module/4)%LABEL_COLOURS.size()]}


## #40: a batch is waiting, busy (someone is coming for it) or held up (no room to leave, or stock on hold).
static func material_state(model, job: Dictionary) -> String:
	if job.status=="Blocked output" or (job.has("material_lots") and not model.held_material_lots(job).is_empty()): return "held"
	return "busy" if job.status in ["Assigned","Automated transfer","In transit"] else "waiting"


## The product label of a batch. On the realistic floor it is printed on a paper job ticket.
func draw_product_mark(centre: Vector2, radius: float, look: Dictionary) -> void:
	if RealArt.on:
		var paper:=Rect2(centre-Vector2(0.8,1.0)*radius,Vector2(1.6,2.0)*radius)
		main.draw_rect(paper,Color("f3f0e6"))
		Batched.rect(main,paper,Color(MARKER_OUTLINE,0.6),false,maxf(0.5,0.4*main.zoom))
		radius*=0.5
	draw_marker_shape(centre,radius,look.shape,look.colour)


func draw_batch(point: Vector2, size: float, job: Dictionary) -> void:
	if main.tracked_order>=0 and int(job.get("id",-1))==main.tracked_order:
		var radius=size*0.41*main.zoom
		Batched.arc(main,point,radius,0,TAU,24,UiTheme.INK,5*main.zoom,true)
		Batched.arc(main,point,radius,0,TAU,24,FLOOR_GOLD,2.5*main.zoom,true)
	var look: Dictionary=product_look(job)
	var texture: Texture2D=main.workshop_art.crate
	if RealArt.on and RealArt.batch(main,point,main.zoom,job,size/54.0*0.8): pass
	elif texture!=null and not main.floor_3d.on:
		main.draw_texture_rect(texture,Rect2(point-Vector2(0.5,0.672)*size*main.zoom,Vector2.ONE*size*main.zoom),false,look.get("tint",Color.WHITE))
	if not look.is_empty(): draw_product_mark(point+Vector2(0,-size*0.2)*main.zoom,size*0.09*main.zoom,look)
	match material_state(main.model,job):
		"held":
			var at: Vector2=point+Vector2(size*0.22,-size*0.42)*main.zoom
			Batched.circle(main,at,6.0*main.zoom,LABEL_INK)
			for side in [-1.8,1.8]: Batched.line(main,at+Vector2(side,-3)*main.zoom,at+Vector2(side,3)*main.zoom,FLOOR_GOLD,1.8*main.zoom,true)
		"busy":
			var at: Vector2=point+Vector2(size*0.22,-size*0.42)*main.zoom
			Batched.circle(main,at,5.0*main.zoom,LABEL_INK)
			Batched.polyline(main,PackedVector2Array([at+Vector2(-3,1)*main.zoom,at+Vector2(0,-2.5)*main.zoom,at+Vector2(3,1)*main.zoom]),FLOOR_INK,1.5*main.zoom,true)


## #73: a three-lamp stack light on every machine. Lamp 0 is the bottom (green), 2 the top (red); each of the
## five states lights its own lamps, so position alone tells them apart, paused or without colour.
const STACK_LAMPS={"working":[0],"starved":[1],"material":[0,1,2],"blocked":[1,2],"failed":[2],"serviced":[0,1]}
const LAMP_COLOURS=[Color("4cb050"),Color("ffc23d"),Color("e0533c")]

## A reservation holds capacity but does not process a part. The hollow diamond distinguishes it from idle.
static func signal_state(activity: String, state: String) -> String:
	return "starved" if state=="working" and activity=="Reserved" else state

func draw_stack_light(point: Vector2, state: String) -> void:
	var zoom: float=main.zoom
	if RealArt.on:
		RealArt.stack_light(main,point+Vector2(0,10)*zoom,zoom,STACK_LAMPS[state],LAMP_COLOURS)
		return
	Batched.line(main,point,point+Vector2(0,10)*zoom,LABEL_INK,2.0*zoom,true)
	for lamp in 3:
		var rect=Rect2(point+Vector2(-3,-5.0*(lamp+1))*zoom,Vector2(6,4.4)*zoom)
		main.draw_rect(rect.grow(0.8*zoom),LABEL_INK)
		if lamp in STACK_LAMPS[state]:
			var lens: Color=LAMP_COLOURS[lamp]
			Batched.circle(main,rect.get_center(),6.5*zoom,Color(lens,0.22))
			main.draw_rect(rect,lens)
			main.draw_rect(Rect2(rect.position,Vector2(rect.size.x,1.3*zoom)),lens.lightened(0.48))
		else:
			main.draw_rect(rect,Color("394746"))


## #59: what the Ghost layer shows: the baseline's people and the batches on its floor, by the same rules
## as the player's own. Read-only.
static func ghost_figures(ghost) -> Dictionary:
	var figures: Dictionary={"workers":[],"work":[]}
	if ghost==null: return figures
	for worker in ghost.s.workers:
		if not worker.has("departed"): figures.workers.append({"cell":Model.IdleDuties.shown_cell(worker),"worker":worker})
	for job in ghost.s.jobs:
		if job.status in ["Waiting","Assigned","Blocked output","Ready to dispatch"]: figures.work.append({"cell":job.cell,"job":job})
	return figures


func toggle_ghost() -> void:
	if main.ghost==null:
		main.refuse(L.t("Save a Ghost first (Menu, Manage)."))
		return
	show_ghost=not show_ghost
	main.set_status(L.t("Ghost layer on: the Ghost's people and work are see-through." if show_ghost else "Ghost layer off."))
	main.refresh()
	main.queue_redraw()


func draw_ghost_layer() -> void:
	if not show_ghost or main.ghost==null: return
	var zoom: float=main.zoom
	var alpha: float=0.75 if main.strong_grid else 0.5
	var figures: Dictionary=ghost_figures(main.ghost)
	for entry in figures.work:
		var point: Vector2=main.floor_camera.iso(Vector2(main.model.cell_vec(entry.cell)))+Vector2(-12,6)*zoom
		var texture: Texture2D=main.workshop_art.crate
		if texture!=null: main.draw_texture_rect(texture,Rect2(point-Vector2(0.5,0.672)*44.0*zoom,Vector2.ONE*44.0*zoom),false,Color(GHOST_TINT,alpha))
		diamond(point,Color.TRANSPARENT,Color(GHOST_LINE,alpha+0.25))
	for entry in figures.workers:
		var point: Vector2=main.floor_camera.iso(Vector2(main.model.cell_vec(entry.cell)))+Vector2(-12,6)*zoom
		Batched.arc(main,point+Vector2(0,3)*zoom,10*zoom,0,TAU,24,Color(GHOST_LINE,alpha+0.25),2.0,true)
		CrewLook.draw_worker(main,point,zoom,entry.worker,null,true,{},Color(GHOST_TINT,alpha),true)
		main.draw_string(main.font,point+Vector2(-16,18)*zoom,L.t("GHOST"),HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(9,int(9*zoom))+floor_text_extra(),Color(GHOST_LINE,1.0))


## Real-scale catalogue machine sprite on the station footprint (rotation and camera turn aware).
func draw_catalogue_machine(st: Dictionary) -> bool:
	if main.floor_3d.on: return true
	var size: Vector2i=main.model.footprint_size(st)
	var a: Vector2=Vector2(st.cell[0],st.cell[1])-Vector2(0.5,0.5)
	var corners: Array=[main.floor_camera.iso(a),main.floor_camera.iso(a+Vector2(size.x,0)),main.floor_camera.iso(a+Vector2(size)),main.floor_camera.iso(a+Vector2(0,size.y))]
	var view_size: Vector2i=Vector2i(size.y,size.x) if main.wall_view.turn%2==1 else size
	return MachineArt.draw(main,st,corners,view_size,main.zoom)


func draw_workshop_sprite(texture: Texture2D, p: Vector2, size: float) -> void:
	if main.floor_3d.on: return
	if texture!=null:
		main.draw_texture_rect(texture,Rect2(p-Vector2(0.5,0.672)*size*main.zoom,Vector2.ONE*size*main.zoom),false)


func station_title(station: Dictionary) -> String:
	var name: String=main.model.station_name(station)
	return (L.t(name) if L.has_spanish(name) else L.site_name(name)).to_upper()

## Everything on screen that a floor label must stay off: the HUD and the placed machine callouts.
func label_obstacles() -> Array:
	var rects: Array=main.floor_callouts.avoid.duplicate()
	for spot in main.floor_callouts.last.placed: rects.append(spot.rect)
	return rects

## #62: a name that would cover a neighbouring machine, or lie under a callout or a HUD control, takes a free spot by the callout placement rule.
## With no free spot the plate gives way to the machine's callout, which already names it; with no callout
## either it stays above its own machine rather than disappear. An empty rect means "do not draw".
func clear_of_machines(plate: Rect2, point: Vector2) -> Rect2:
	var own: int=main.selected_station
	var stations: Array=[]
	for index in main.model.s.stations.size(): stations.append(StatusVocabulary.station_rect(main.floor_callouts.station_point(index),main.zoom))
	if not range(stations.size()).any(func(index): return index!=own and plate.intersects(stations[index])) and not label_obstacles().any(func(rect): return rect.intersects(plate)): return plate
	var request: Dictionary={"station":own,"kind":"name","text":"","anchor":StatusVocabulary.station_rect(point,main.zoom),"size":plate.size}
	var placed: Array=StatusVocabulary.place_callouts([request],main.get_viewport_rect(),label_obstacles(),stations).placed
	if not placed.is_empty(): return placed[0].rect
	var named: bool=main.floor_callouts.last.placed.any(func(spot): return spot.station==own and spot.kind=="selected")
	return Rect2() if named else plate

func draw_station_name(point: Vector2, station: Dictionary, level: int) -> void:
	if main.hud!=null and main.hud.hunts.any(func(walk): return walk.near>=0): return  # #533: the card names it, and the plate would lie under the mark
	var title: String=station_title(station)+StatusVocabulary.twin_number(main.model,main.selected_station)
	var font_size: int=station_name_font_size()
	# #62: a long name stacks one word per line, so it stays over its own machine.
	var lines: PackedStringArray=[title]
	if main.font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>68*main.zoom: lines=title.split(" ")
	var width: float=29*main.zoom
	for line in lines: width=maxf(width,main.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var step: float=font_size+2.0
	var height: float=step*lines.size()+14*main.zoom+2.0
	var plate=Rect2(point+Vector2(-width/2.0-3.0,-54*main.zoom-height),Vector2(width+6.0,height))
	plate=clear_of_machines(plate,point)
	if not plate.has_area(): return
	station_name_rect=plate
	caption_rects.append(plate)
	main.draw_rect(plate,Color(1,0.98,0.94,0.82))
	for index in lines.size():
		main.draw_string(main.font,plate.position+Vector2(3,step*index+font_size),lines[index],HORIZONTAL_ALIGNMENT_CENTER,width,font_size,LABEL_INK)
	var badge_at=Vector2(plate.get_center().x-14.5*main.zoom,plate.end.y-13*main.zoom)
	main.draw_rect(Rect2(badge_at,Vector2(29,12)*main.zoom),Color("354b44"))
	main.draw_string(main.font,badge_at+Vector2(3,9)*main.zoom,"MK %d" % level,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(8,int(8*main.zoom))+floor_text_extra(),Color("f3e2b0"))


func draw_machine(p: Vector2, kind: int, color: Color, level: int) -> void:
	if main.floor_3d.on: return
	var texture: Texture2D=main.workshop_art.station_texture(kind,level)
	if texture!=null:
		draw_workshop_sprite(texture,p,122.0)
		return
	match kind:
		0:
			block(p,25,color.darkened(0.25))
			block(p-Vector2(0,23)*main.zoom,17,color,0.62)
			Batched.line(main,p+Vector2(-12,-31)*main.zoom,p+Vector2(11,-43)*main.zoom,FLOOR_INK,2.0,true)
		1:
			block(p,17,color.darkened(0.25))
			block(p-Vector2(0,16)*main.zoom,5,color,1.0)
			block(p+Vector2(-8,-26)*main.zoom,17,color.darkened(0.1),0.31)
			Batched.line(main,p+Vector2(-7,-42)*main.zoom,p+Vector2(8,-34)*main.zoom,FLOOR_INK,3.0,true)
		2:
			block(p,21,color.darkened(0.25))
			block(p-Vector2(0,19)*main.zoom,23,color,0.58)
			main.draw_rect(Rect2(p+Vector2(-7,-35)*main.zoom,Vector2(15,8)*main.zoom),SCREEN_DARK)
			main.draw_line(p+Vector2(-4,-31)*main.zoom,p+Vector2(4,-31)*main.zoom,FLOOR_INK,1.0)
		_:
			block(p,23,color.darkened(0.3))
			block(p-Vector2(0,21)*main.zoom,17,color,0.7)
			main.draw_rect(Rect2(p+Vector2(4,-30)*main.zoom,Vector2(8,10)*main.zoom),SCREEN_DARK)
			Batched.circle(main,p+Vector2(-6,-44)*main.zoom,2.6*main.zoom,Color("4cb050"))


func draw_station_maintenance(point: Vector2, station: Dictionary) -> void:
	var commissioning: bool=station.get("fixture_ready",0)>main.model.s.minute
	var anchor=point+Vector2(-16,-12)*main.zoom
	var width: float=32*main.zoom
	var stripe=Color("ddad57") if commissioning else Color("b66d41")
	main.draw_rect(Rect2(anchor,Vector2(width,7*main.zoom)),Color("30332b"))
	var offset=0.0
	if main.running and not main.reduced_motion: offset=fmod(float(Time.get_ticks_msec())*0.007,4.0)
	for index in range(6):
		var x=anchor.x+(2+index*4+offset)*main.zoom
		# Stripes that lean left: a new machine is being set up. That lean right: it is being repaired or serviced.
		var ends: Array=[x+3*main.zoom,x] if commissioning else [x,x+3*main.zoom]
		Batched.line(main,Vector2(ends[0],anchor.y+6*main.zoom),Vector2(ends[1],anchor.y+main.zoom),stripe,1.5*main.zoom,true)


## Sweep (PX-027): the five machine states a player reads on the floor. Failed and serviced machines
## used to share the "Offline" cross; each state now has its own glyph and colour.
## floor_painter.gd:machine_state
const MACHINE_STATES={"working":"Working","starved":"Starved","material":"Waiting for material","blocked":"Blocked","failed":"Failed","serviced":"Being serviced"}

func machine_state(index: int) -> String:
	var station: Dictionary=main.model.s.stations[index]
	if station.get("broken",false): return "failed"
	if station.get("service_left",0)>0 or station.get("fixture_ready",0)>main.model.s.minute or station.get("control_until",0)>main.model.s.minute 		or station.get("holds",{}).has("maintenance"): return "serviced"
	var activity: String=main.model.station_activity(index)
	if activity=="Working" or activity=="Reserved": return "working"
	if activity in ["Blocked output","Interrupted","Offline"]: return "blocked"
	if activity=="Available" and not main.model.ClaimWalk.active(main.model) and main.model.material_waiting(index): return "material"
	return "starved"


func draw_station_status(point: Vector2, activity: String, state: String="") -> void:
	var radius: float=(3.4 if RealArt.on else 5.0)*main.zoom
	Batched.circle(main,point,radius+(1.2 if RealArt.on else 2.0)*main.zoom,LABEL_INK)
	var diagonal=Vector2.ONE*radius*0.65
	if state=="failed":
		Batched.circle(main,point,radius+0.6*main.zoom,NOTICE_RED)
		Batched.line(main,point-diagonal,point+diagonal,FLOOR_INK,1.9*main.zoom,true)
		Batched.line(main,point+Vector2(-diagonal.x,diagonal.y),point+Vector2(diagonal.x,-diagonal.y),FLOOR_INK,1.9*main.zoom,true)
		return
	if state=="material":
		# A small open box: the order's material is not here yet.
		var a=point-diagonal
		var b=point+diagonal
		for edge in [[a,Vector2(b.x,a.y)],[Vector2(b.x,a.y),b],[b,Vector2(a.x,b.y)],[Vector2(a.x,b.y),a]]:
			Batched.line(main,edge[0],edge[1],FLOOR_INK,1.6*main.zoom,true)
		return
	if state=="serviced":
		Batched.circle(main,point,radius+0.6*main.zoom,Color("2f7f73"))
		Batched.line(main,point+Vector2(-diagonal.x,diagonal.y),point+diagonal*0.3,FLOOR_INK,2.0*main.zoom,true)
		Batched.arc(main,point+diagonal*0.45,radius*0.42,0.0,TAU*0.75,10,FLOOR_INK,1.5*main.zoom,true)
		return
	match activity:
		"Working": main.draw_rect(Rect2(point-diagonal,diagonal*2.0),FLOOR_INK)
		"Reserved":
			var top=point+Vector2.UP*radius
			Batched.polyline(main,PackedVector2Array([top,point+Vector2.RIGHT*radius,point+Vector2.DOWN*radius,point+Vector2.LEFT*radius,top]),FLOOR_INK,1.4*main.zoom,true)
		"Interrupted":
			for side in [-1,1]:
				var center=point+Vector2(side*radius*0.4,0)
				Batched.line(main,center+Vector2.UP*radius*0.65,center+Vector2.DOWN*radius*0.65,FLOOR_GOLD,1.7*main.zoom,true)
		"Blocked output":
			Batched.line(main,point-Vector2(radius,0),point+Vector2(radius,0),FLOOR_GOLD,2*main.zoom,true)
		"Offline":
			# #40: stopped is a power sign; only a failed machine shows a cross.
			Batched.arc(main,point,radius*0.7,-PI*0.25,PI*1.25,16,FLOOR_GOLD,1.7*main.zoom,true)
			Batched.line(main,point+Vector2.UP*radius,point,FLOOR_GOLD,1.7*main.zoom,true)
		_: Batched.arc(main,point,radius*0.62,0.0,TAU,16,FLOOR_INK,1.4*main.zoom,true)


## A booking may carry over between shifts. Show only a live, reciprocal pair.
static func practice_partner(model, selected: int) -> int:
	var crew: Array=model.s.workers
	if selected<0 or selected>=crew.size(): return -1
	var worker: Dictionary=crew[selected]
	var learner: int=int(worker.get("practice_learner",selected))
	if learner<0 or learner>=crew.size(): return -1
	var practice: Dictionary=crew[learner].get("practice",{})
	if int(practice.get("remaining",0))<=0: return -1
	var mentor: int=int(practice.get("mentor",-1))
	if mentor<0 or mentor>=crew.size() or mentor==learner: return -1
	if selected!=learner and selected!=mentor: return -1
	if int(crew[mentor].get("practice_learner",-1))!=learner: return -1
	for index in [learner,mentor]:
		if crew[index].has("departed") or not Practice.present(model,crew[index]): return -1
	return mentor if selected==learner else learner


func draw_selected_worker() -> void:
	var focus=main.floor_camera.wall_focus_cell()
	if focus==null: return
	var partner:=practice_partner(main.model,main.selected_worker)
	if partner>=0:
		# Broken ring distinguishes the partner even without colour or motion.
		var centre: Vector2=main.floor_camera.worker_screen_position(main.model.s.workers[partner])+Vector2(0,3)
		for quadrant in 4:
			var start: float=quadrant*PI/2.0+0.18
			Batched.arc(main,centre,15*main.zoom,start,start+1.2,8,UiTheme.INK,4.0,true)
			Batched.arc(main,centre,15*main.zoom,start,start+1.2,8,UiTheme.TANGERINE,2.0,true)
	var point: Vector2=main.floor_camera.worker_screen_position(main.model.s.workers[main.selected_worker])
	Batched.arc(main,point+Vector2(0,3),15*main.zoom,0,TAU,28,UiTheme.INK,4.0,true)
	Batched.arc(main,point+Vector2(0,3),15*main.zoom,0,TAU,28,UiTheme.TANGERINE,2.0,true)


## #1936: the room as it would be, with the wall in hand as a bar.
func draw_pulled_room() -> void:
	var area: Rect2i=RoomWorks.rect_of(main.placement_tool.pulling.to)
	var tint: Color=FLOOR_TEAL if main.placement_error.is_empty() else FLOOR_GOLD if main.placement_tool.pulling.to==main.placement_tool.pulling.from else WARNING_RED
	for cell in SitePlacement.cells_of(area.position,area.size):
		diamond(main.floor_camera.iso(Vector2(cell)),Color(tint,0.22),tint)
		if tint==WARNING_RED: mark_tile(main.floor_camera.iso(Vector2(cell)),"cross",tint)
	var low:=Vector2(area.position)-Vector2(0.5,0.5)
	var high:=Vector2(area.end)-Vector2(0.5,0.5)
	var wall: Array=[[Vector2(low.x,high.y),high],[low,Vector2(low.x,high.y)],[low,Vector2(high.x,low.y)],[Vector2(high.x,low.y),high]][main.placement_rotation%4]
	for stroke in [[UiTheme.INK,11.0],[tint,6.0]]: Batched.line(main,main.floor_camera.iso(wall[0]),main.floor_camera.iso(wall[1]),stroke[0],stroke[1],true)


## Ghost footprint, access tile and sprite for the site tool; outline for the selected placed item.
func draw_site_preview() -> void:
	if main.selected_item>=0 and not main.placement_tool.site_tool_active():
		var index: int=SitePlacement.find(main.model.s,main.selected_item)
		if index>=0:
			for cell in SitePlacement.item_cells(main.model.s.site_items[index]): diamond(main.floor_camera.iso(Vector2(cell)),Color(FLOOR_GOLD,0.12),FLOOR_GOLD)
	var painted: Dictionary=main.placement_tool.painted
	if not painted.is_empty():
		var tint: Color=FLOOR_TEAL if main.placement_tool.paint_error().is_empty() else WARNING_RED
		for cell in painted:
			diamond(main.floor_camera.iso(Vector2(cell)),Color(tint,0.4),tint)
			if tint==WARNING_RED: mark_tile(main.floor_camera.iso(Vector2(cell)),"cross",tint)
		if main.floor_camera.area_start==main.floor_camera.NO_CELL: return
	if not main.placement_tool.site_tool_active(): return
	var id: String=main.placement_tool.site_tool_id()
	if id==main.placement_tool.PULL: # before the next line: a pulled wall stays in sight when the pointer leaves the floor
		draw_pulled_room()
		return
	if not Rect2i(0,0,main.model.site_width(),main.model.site_height()).has_point(main.hover): return
	var dims: Vector2i=SitePlacement.dims_for(main.model,id,main.hover,main.placement_rotation,main.site_size)
	var color: Color=FLOOR_TEAL if main.placement_error.is_empty() else WARNING_RED
	if main.floor_camera.area_start!=main.floor_camera.NO_CELL and main.floor_camera.erasing: color=WARNING_RED
	var copied: Array=main.placement_tool.copied_at(main.hover)
	for cell in SitePlacement.cells_of(main.hover,dims) if copied.is_empty() else copied:
		diamond(main.floor_camera.iso(Vector2(cell)),Color(color,0.22),color)
		if color==WARNING_RED: mark_tile(main.floor_camera.iso(Vector2(cell)),"cross",color)
	if SitePlacement.layer(id)=="object":
		var access: Vector2i=SitePlacement.access_tile(main.hover,dims,main.placement_rotation)
		diamond(main.floor_camera.iso(Vector2(access)),Color(color,0.1),color)
		access_label(main.floor_camera.iso(Vector2(access)),color)
	if Openings.KINDS.has(id):
		var side:=Vector2(SitePlacement.SERVICE[main.placement_rotation%4])*0.5
		var along:=Vector2(side.y,side.x)*0.72
		for stroke in [[UiTheme.INK,9.0],[color,5.0]]: Batched.line(main,main.floor_camera.iso(Vector2(main.hover)+side-along),main.floor_camera.iso(Vector2(main.hover)+side+along),stroke[0],stroke[1],true)
	var ghost_tint: Color=Color(1,1,1,0.55)
	if id=="h07": FloorArt.draw_runway(main,main.hover,dims,main.zoom,ghost_tint)
	elif SitePlacement.layer(id) in ["object","floor"]: FloorArt.draw_placed(main,{"id":id,"cell":main.hover,"size":dims,"rotation":main.placement_rotation},main.zoom,ghost_tint)


func draw_floor_view() -> void:
	match main.floor_view:
		2:
			for index in main.model.s.stations.size():
				var service: Vector2i=main.model.service_cell(index)
				var state: String=machine_state(index)
				var colour: Color=WARNING_RED if output_full(index) or state in ["blocked","failed"] else (FLOOR_TEAL if state=="working" else FLOOR_GOLD)
				var point: Vector2=main.floor_camera.iso(Vector2(service))
				diamond(point,Color(colour,0.4),colour)
				mark_tile(point,{WARNING_RED:"cross",FLOOR_GOLD:"ring"}.get(colour,""),colour)
				var detail: bool=index==main.selected_station or main.hover==service or main.hover in main.model.station_cells(main.model.s.stations[index])
				# The short number sits on its own tile; the full text hangs below it.
				floor_tag(point+(Vector2(10,12) if detail else Vector2(-10,-10-floor_text_extra()*0.5)),capacity_text(index,detail))
		3:
			for index in main.model.s.stations.size():
				if int(main.model.s.stations[index].kind)!=2: continue
				var bench: Vector2=main.floor_camera.iso(Vector2(main.model.service_cell(index)))
				diamond(bench,Color(FLOOR_TEAL,0.4),FLOOR_TEAL)
				floor_tag(bench+Vector2(-32,12),L.t("INSPECTION"))
			var marked: Dictionary=quality_marks(main.model)
			for cell in marked:
				floor_tag(main.floor_camera.iso(Vector2(cell))+Vector2(-32,-30),L.t("HOLD" if marked[cell] else "REWORK"))
		4:
			draw_warehouse_overlay()
			var piles: Dictionary=waiting_batches(main.model)
			for cell in piles:
				var spot: Vector2=main.floor_camera.iso(Vector2(cell))
				diamond(spot,Color(FLOOR_GOLD,0.45),FLOOR_GOLD)
				floor_tag(spot+Vector2(8,8),L.f("%d to carry",piles[cell]))
			var site: Dictionary=main.model.s.get("site",{})
			var aisles=Model.Zones.direction_map(site)
			for tile in aisles:
				var point=main.floor_camera.iso(Vector2(tile))
				var direction=(main.floor_camera.iso(Vector2(Vector2i(tile)+Vector2i(aisles[tile])))-point).normalized()
				var tip=point+direction*11*main.zoom
				Batched.line(main,point-direction*11*main.zoom,tip,FLOOR_INK,2.0,true)
				Batched.polyline(main,PackedVector2Array([tip-direction.rotated(0.55)*7*main.zoom,tip,tip-direction.rotated(-0.55)*7*main.zoom]),FLOOR_INK,2.0,true)
			var links: Array=main.model.s.get("links",[])
			for index in links.size():
				var state: String=main.model.link_diagnostic(index).split(":")[0]
				floor_tag(main.floor_camera.iso(Vector2(main.model.cell_vec(links[index].to)))+Vector2(10,-28),state)
			for job in main.model.floor_jobs():
				if internal_dispatch(job): floor_tag(dispatch_batch_position(job)+Vector2(10,-30),"DISPATCH %02d" % (job.id+1))
		5:
			draw_services()


func output_full(index: int) -> bool:
	var limit: int=int(main.model.s.stations[index].get("output_buffer",0))
	return limit>0 and main.model.station_output_count(index)>=limit

## #62: the Capacity view shows one short number per machine, the finished batches waiting there and any limit;
## pointing at the machine or selecting it adds what the machine is doing.
func capacity_text(index: int, detail: bool) -> String:
	var limit: int=int(main.model.s.stations[index].get("output_buffer",0))
	var waiting: int=main.model.station_output_count(index)
	if not detail: return L.f("%d done, room for %d",[waiting,limit]) if limit>0 else L.f("%d done",waiting)
	return L.t(main.model.station_activity(index))+" · "+(L.f("%d/%d out",[waiting,limit]) if limit>0 else L.t("Free output"))

## Cells the Quality view tags: true where a batch is on hold, false where it was reworked.
static func quality_marks(model) -> Dictionary:
	var marked: Dictionary={}
	for job in model.floor_jobs():
		if job.status not in ["Waiting","Assigned","Blocked output","Ready to dispatch","Automated transfer"]: continue
		var held: bool=not model.held_material_lots(job).is_empty()
		if not held and not job.get("reworked",false): continue
		var cell: Vector2i=model.cell_vec(job.cell)
		if marked.has(cell) and (marked[cell] or not held): continue
		marked[cell]=held
	return marked

## The Logistics view: where batches stand and wait to be moved, and how many.
static func waiting_batches(model) -> Dictionary:
	var piles: Dictionary={}
	for job in model.floor_jobs():
		if job.status in ["Waiting","Blocked output","Ready to dispatch"]:
			var cell: Vector2i=model.cell_vec(job.cell)
			piles[cell]=int(piles.get(cell,0))+1
	return piles

## #62: what the open floor view shows; the Quality view says so when there is nothing to tag.
func lens_legend() -> String:
	if main.floor_view==3 and quality_marks(main.model).is_empty(): return L.t("No batches on hold or reworked now · INSPECTION marks where parts are checked")
	var says: String=L.t(main.FLOOR_LEGENDS[main.floor_view])
	if main.floor_view==1: says+=" · "+L.f("%d tiles walked so far",int(main.model.s.travel))
	if main.floor_view in [1,4] and not PlannerZones.tiles(main.model.s.get("site",{})).is_empty(): says+=" · "+L.t("S storage · H handoff · A aisle")
	return says


## HF-21/22/24: supply points, ports, which orders each machine can take and what is in each area.
func draw_services() -> void:
	var model=main.model
	var site: Dictionary=model.s.get("site",{})
	var exits: Array=model.s.get("hazards",{}).get("egress",[])
	for tile in exits:
		diamond(main.floor_camera.iso(Vector2(model.cell_vec(tile))),Color(0.25,0.7,0.35,0.35),Color("2f7d43"))
		mark_tile(main.floor_camera.iso(Vector2(model.cell_vec(tile))),"bars",Color("9fe0ae"))
	if not exits.is_empty(): floor_tag(main.floor_camera.iso(Vector2(model.cell_vec(exits[0])))+Vector2(8,10),L.t("EXIT ROUTE"))
	for kind in site.get("utilities",{}):
		for point in site.utilities[kind]:
			var at: Vector2=main.floor_camera.iso(Vector2(model.cell_vec(point)))
			draw_marker_shape(at,6.0*main.zoom,"square",FLOOR_GOLD)
			floor_tag(at+Vector2(8,-8),L.t(Model.MachineServices.KIND_NAMES[kind]))
	var tags: Array=service_tags(model)
	for index in model.s.stations.size():
		var home: Vector2i=model.cell_vec(model.s.stations[index].cell)
		var colour: Color=WARNING_RED if tags.any(func(tag): return tag.colour==WARNING_RED and tag.at==home) else FLOOR_TEAL
		var service: Vector2=main.floor_camera.iso(Vector2(model.service_cell(index)))
		diamond(service,Color(colour,0.4),colour)
		if colour==WARNING_RED: mark_tile(service,"cross",colour)
		var fit: Dictionary=Model.MachineServices.compatibility(model,model.s.stations[index])
		floor_tag(service+Vector2(8,8),L.f("fits %d of %d orders",[int(fit.waiting)-fit.refused.size(),int(fit.waiting)]))
	for tag in tags:
		for cell in tag.cells:
			diamond(main.floor_camera.iso(Vector2(cell)),Color(tag.colour,0.2),tag.colour)
			if tag.colour==WARNING_RED: mark_tile(main.floor_camera.iso(Vector2(cell)),"cross",tag.colour)
		if not tag.text.is_empty(): floor_tag(main.floor_camera.iso(Vector2(tag.at))+Vector2(8,-26),tag.text)


## What the Services view marks: [{at, cells, text, colour}]. Static so a test can read it without a floor.
static func service_tags(model) -> Array:
	var tags: Array=[]
	for station in model.s.stations:
		var at: Vector2i=model.cell_vec(station.cell)
		var lines: Array=[]
		for finding in Model.MachineServices.findings(model,station):
			var colour: Color=FLOOR_TEAL if finding.ok else (FLOOR_GOLD if finding["class"]=="unknown" else WARNING_RED)
			if finding.check in Model.MachineServices.PORTS: tags.append({"at":finding.cells[0],"cells":finding.cells,"text":L.t(finding.check.to_upper()),"colour":colour})
			if not finding.ok: lines.append(L.dynamic(finding.text))
		var fit: Dictionary=Model.MachineServices.compatibility(model,station)
		if not fit.refused.is_empty(): lines.append(L.f("Too big for this machine: %d of %d open order(s)",[fit.refused.size(),fit.waiting]))
		for row in lines.size(): tags.append({"at":at-Vector2i(row,row),"cells":[],"text":lines[row],"colour":WARNING_RED})
	for area in model.s.get("site",{}).get("areas",[]):
		var seen: Dictionary=Model.SiteAreas.occupancy(model,area)
		var cells: Array=area.tiles.map(func(point): return model.cell_vec(point))
		var text: String=L.f("%s · %d people · %d/%d batches",[L.site_name(str(area.name)),seen.people.size(),seen.loads.size(),int(area.capacity)])
		if not seen.breaches.is_empty(): text+=" · "+L.dynamic(seen.breaches[0])
		tags.append({"at":cells[0],"cells":cells,"text":text,"colour":WARNING_RED if not seen.breaches.is_empty() else FLOOR_TEAL})
	return tags


func draw_warehouse_overlay() -> void:
	var warehouse: Dictionary=main.model.s.get("supply",{}).get("warehouse",{})
	if warehouse.is_empty(): return
	for index in range(-1,warehouse.locations.size()):
		var point=main.floor_camera.iso(Vector2(main.model.warehouse_location_cell(index)))
		var stored: int=main.model.warehouse_load(index)
		var capacity: int=main.model.warehouse_capacity(index)
		if index>=0:
			diamond(point,Color(0.21,0.64,0.64,0.42),FLOOR_TEAL)
			if stored>0: draw_workshop_sprite(main.workshop_art.crate,point+Vector2(-10,-2)*main.zoom,48.0)
		floor_tag(point+Vector2(8,5)*main.zoom,"%s · %d/%d" % [L.site_name(main.model.warehouse_location_name(index)),stored,capacity])
	var move: Dictionary=warehouse.move
	if not move.is_empty():
		var start=main.floor_camera.iso(Vector2(main.model.warehouse_location_cell(move.from)))
		var finish=main.floor_camera.iso(Vector2(main.model.warehouse_location_cell(move.to)))
		main.draw_dashed_line(start,finish,FLOOR_GOLD,2,6)
		floor_tag(start.lerp(finish,0.5),L.f("MOVE %02d · %dm",[move.lot+1,maxi(0,move.ready_at-main.model.s.minute)]))


func floor_tag(point: Vector2, caption: String) -> void:
	var font_size: int=13+floor_text_extra()
	var width: float=main.font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+12.0
	var spot:=Rect2(point,Vector2(width,font_size+8))
	if spot.intersects(Rect2(Vector2.ZERO,main.size)): spot.position.x=maxf(4.0,minf(point.x,main.size.x-width-4.0)) # cut off by the window it says nothing
	var tag: Rect2=reserve_caption(spot)
	main.draw_rect(tag,Color("1b3338"))
	main.draw_string(main.font,tag.position+Vector2(6,font_size+2),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,FLOOR_GOLD)


## Moves a floor caption down until it clears the machine callouts and the names and captions already drawn this frame.
func reserve_caption(rect: Rect2) -> Rect2:
	rect=below(rect,caption_rects+dock_labels+icon_rects+main.floor_callouts.last.placed.map(func(spot): return spot.rect))
	caption_rects.append(rect)
	return rect


static func below(rect: Rect2, taken: Array) -> Rect2:
	for attempt in 6:
		if not taken.any(func(other: Rect2): return other.intersects(rect)): break
		rect.position.y+=rect.size.y+2
	return rect


## Project the wall only across the label's horizontal span. The full bounding
## box of a diagonal wall would exclude much of the usable floor.
static func crosses_wall(rect: Rect2, edges: Array) -> bool:
	for edge in edges:
		var left: Vector2=edge[0]
		var right: Vector2=edge[1]
		if rect.end.x<left.x or rect.position.x>right.x: continue
		var span=maxf(0.001,right.x-left.x)
		var a=lerpf(left.y,right.y,clampf((rect.position.x-left.x)/span,0,1))
		var b=lerpf(left.y,right.y,clampf((rect.end.x-left.x)/span,0,1))
		if rect.end.y>=minf(a,b)-edge[2] and rect.position.y<=maxf(a,b): return true
	return false

func draw_worker_names(walls: Array,wall_focus) -> void:
	var size: int=maxi(int(11*name_zoom()),maxi(main.hud.figure_body,main.hud.least_text))+floor_text_extra()-small_window_extra()
	var taken: Array=caption_rects+bar_rects+dock_labels+label_obstacles()
	var edges: Array=[]
	var bounds=Rect2(Vector2.ZERO,main.size)
	for worker in main.model.s.workers:
		if worker.has("departed"): continue
		var feet: Vector2=main.floor_camera.worker_screen_position(worker)
		taken.append(Rect2(feet-Vector2(11,42)*main.zoom,Vector2(22,48)*main.zoom))
	var order=range(main.model.s.workers.size())
	if main.selected_worker in order:
		order.remove_at(main.selected_worker)
		order.push_front(main.selected_worker)
	for index in order:
		var w: Dictionary=main.model.s.workers[index]
		if w.has("departed"): continue
		if main.hud.dense_crew and not main.floor_signals.worker_pinned(index) and not Input.is_key_pressed(KEY_ALT):
			continue
		var alpha: float=main.floor_signals.alpha("worker:%d:name" % index,str(w.name),main.floor_signals.worker_pinned(index))
		if alpha<=0.0: continue
		if edges.is_empty():
			for wall in walls:
				var a: Vector2=main.floor_camera.iso(wall.a)
				var b: Vector2=main.floor_camera.iso(wall.b)
				var height: float=main.wall_view.wall_height(wall,wall_focus)*main.zoom
				edges.append([a,b,height] if a.x<b.x else [b,a,height])
		var p: Vector2=main.floor_camera.worker_screen_position(w)
		var caption: String=w.name
		if main.hud.dense_crew:
			var badge: String=main.hud.crew_badge(index)
			caption=badge+" · "+caption if main.floor_signals.worker_pinned(index) else badge
		var extent: Vector2=main.font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
		var top: float=maxf(25.0*main.zoom+floor_text_extra()*0.5,3.0+17.0*main.zoom)
		var rect=Rect2(p+Vector2(-extent.x/2.0,top+1.0),extent)
		var above=p.y-45.0*main.zoom-extent.y
		var found=false
		var centre_x=rect.position.x
		var offsets=[0.0,-extent.x*0.55,extent.x*0.55,-extent.x,extent.x]
		if main.hud.dense_crew and caption.length()<=3:
			offsets.append_array([-extent.x*1.6,extent.x*1.6,-extent.x*2.2,extent.x*2.2])
		var pitch=extent.y+6
		for y in [rect.position.y,rect.position.y+pitch,above,above-pitch,above-2*pitch,above-3*pitch]:
			rect.position.y=y
			for offset in offsets:
				rect.position.x=centre_x+offset
				var padded=rect.grow(3.0)
				if not bounds.encloses(padded) or crosses_wall(padded,edges): continue
				var origin=Vector2(rect.get_center().x,rect.end.y+1 if y<p.y else y-1)
				var target_point=p+Vector2(0,-41 if y<p.y else 12)*main.zoom
				var leader=Rect2(origin,target_point-origin).abs().grow(1)
				if dock_labels.any(func(zone): return zone.intersects(leader)): continue
				if taken.any(func(other): return other.intersects(padded)): continue
				found=true
				break
			if found: break
		if not found: continue
		var overhead=rect.position.y<p.y
		var anchor_y=rect.end.y+1 if overhead else rect.position.y-1
		var target=p+Vector2(0,-41 if overhead else 12)*main.zoom
		Batched.line(main,Vector2(rect.get_center().x,anchor_y),target,Color(LABEL_INK,alpha),1.0,true)
		var plate=rect.grow(2)
		main.draw_rect(plate,Color(FLOOR_GOLD if index==main.selected_worker else UiTheme.CREAM,alpha))
		Batched.line(main,plate.position,Vector2(plate.position.x,plate.end.y),Color(UiTheme.TEAL_DARK,alpha),3.0,true)
		Batched.rect(main,plate,Color(UiTheme.TEAL_DARK,alpha),false,1.0)
		taken.append(plate)
		name_rects.append(rect)
		main.draw_string_outline(main.font,rect.position+Vector2(0,main.font.get_ascent(size)),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,size,3,Color(1,0.98,0.94,0.85*alpha))
		main.draw_string(main.font,rect.position+Vector2(0,main.font.get_ascent(size)),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(LABEL_INK,alpha))


func draw_worker_routes() -> void:
	for index in main.model.s.workers.size():
		var worker: Dictionary=main.model.s.workers[index]
		if worker.path.is_empty(): continue
		var point=main.floor_camera.iso(Vector2(main.model.cell_vec(worker.cell)))
		var color: Color=COLORS[index%COLORS.size()]
		for tile in worker.path:
			var next=main.floor_camera.iso(Vector2(main.model.cell_vec(tile)))
			if worker.task=="To pickup":
				main.draw_dashed_line(point,next,UiTheme.INK,6.0,10.0)
				main.draw_dashed_line(point,next,color,3.5,10.0)
			else:
				Batched.line(main,point,next,UiTheme.INK,6.0,true)
				Batched.line(main,point,next,color,3.5,true)
			point=next
		Batched.circle(main,point,6.0,color)
		floor_tag(point+Vector2(8,6),str(worker.name)+" · "+L.f("%d tiles",worker.path.size())) # the lines repeat their colours after eight people


func draw_queue_badges() -> void:
	main.queue_badges.clear()
	var counts: Array=[]
	counts.resize(Model.TYPES.size()); counts.fill(0)
	for job in main.model.floor_jobs():
		if job.status=="Waiting" and job.stage<counts.size(): counts[job.stage]+=1
	for index in main.model.s.stations.size():
		var kind: int=main.model.s.stations[index].kind
		if counts[kind]==0 or main.queue_badges.has(kind): continue
		var caption: String=String(TranslationServer.translate("%d waiting")) % counts[kind]
		var font_size: int=13+floor_text_extra()
		var width: float=maxf(84.0,main.font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+16.0)
		var badge: Rect2=reserve_caption(Rect2(main.floor_camera.iso(Vector2(main.model.service_cell(index)))+Vector2(-36,22),Vector2(width,font_size+10)))
		main.queue_badges[kind]=badge
		main.draw_rect(badge,Color("17272e"))
		Batched.rect(main,badge,FLOOR_GOLD,false,1.0)
		main.draw_string(main.font,badge.position+Vector2(8,font_size+3),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,FLOOR_GOLD)


## HF-24: placement overlays from main.placement_findings: blocked body tiles, the work position,
## the service side kept clear (or the ring that is not), and the install route the machine travels.
const FINDING_COLOURS={"body":WARNING_RED,"envelope":FLOOR_GOLD,"service":Color("86abe1"),"install":FLOOR_TEAL}

## The tile where somebody stands to work the machine. The dark edge keeps the words readable on a light floor.
func access_label(at: Vector2, colour: Color) -> void:
	main.draw_string_outline(main.font,at+Vector2(-21,4),L.t("Access"),HORIZONTAL_ALIGNMENT_LEFT,-1,11+floor_text_extra(),5,UiTheme.INK)
	main.draw_string(main.font,at+Vector2(-21,4),L.t("Access"),HORIZONTAL_ALIGNMENT_LEFT,-1,11+floor_text_extra(),colour)

func draw_placement_findings() -> void:
	for finding in main.placement_findings:
		if not FINDING_COLOURS.has(finding.check): continue
		var colour: Color=FINDING_COLOURS[finding.check] if finding.ok else WARNING_RED
		if finding.check=="body" and finding.ok: continue
		for cell in finding.cells:
			var point: Vector2=main.floor_camera.iso(Vector2(cell))
			if finding.check=="install": Batched.circle(main,point,maxf(2.0,3.0*main.zoom),Color(colour,0.8))
			else: diamond(point,Color(colour,0.14),colour)
			if not finding.ok: mark_tile(point,"cross",colour)
			elif finding.check!="install": mark_tile(point,"bars" if finding.check=="service" else "ring",colour)
