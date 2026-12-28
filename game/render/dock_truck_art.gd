extends RefCounted
const Batched=preload("res://game/render/batched.gd")

const L=preload("res://game/ui/localization.gd")
const Shipping=preload("res://game/sim/shipping.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const RealArt=preload("res://game/render/real_art.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const APPROACH_MINUTES=3
const EXIT_MINUTES=5

static func outbound_pose(config: Dictionary, jobs: Array, minute: float) -> Dictionary:
	if config.is_empty(): return {}
	if config.has("yard_gate"): return physical_pose(config,jobs,minute)
	var departure: int=Shipping.next_pickup(config,ceili(minute))
	var dwell: int=config.get("carrier",{}).get("dock_window",0)
	var arrival: int=departure-dwell
	var last_departure: int=-1
	var loads: int=0
	for job in jobs:
		var history: Array=job.get("partial_departures",[])
		for stamp in [job.get("dispatched_at",-1),history.back() if not history.is_empty() else -1]:
			if stamp>minute or stamp<last_departure or stamp<0: continue
			if stamp>last_departure:
				last_departure=int(stamp)
				loads=0
			loads+=1
	if last_departure>=0 and minute-last_departure<EXIT_MINUTES:
		return {"offset":lerpf(0.8,4.0,(minute-last_departure)/EXIT_MINUTES),"label":L.t("DEPARTING"),"loads":loads}
	loads=0
	if minute>=arrival:
		for job in jobs:
			var loading: Dictionary=job.get("carrier_loading",{})
			if not loading.is_empty() and loading.departure==departure and loading.finish<=minute: loads+=1
		return {"offset":0.8,"label":L.t("AT DOCK"),"loads":loads}
	if minute>=arrival-APPROACH_MINUTES:
		return {"offset":lerpf(4.0,0.8,1.0-(arrival-minute)/APPROACH_MINUTES),"label":L.t("ARRIVING"),"loads":0}
	return {}

static func physical_pose(config: Dictionary, jobs: Array, minute: float) -> Dictionary:
	var truck: Dictionary=config.get("yard_truck",{})
	if truck.is_empty(): return {}
	var loads: int=0
	for job in jobs:
		var loading: Dictionary=job.get("carrier_loading",{})
		if loading.get("departure")==truck.departure and loading.finish<=minute: loads+=1
		elif job.get("dispatched_at")==truck.departure or truck.departure in job.get("partial_departures",[]): loads+=1
	return {"cell":truck.cell,"label":L.t("DEPARTING") if truck.phase=="Departing" else L.t("CARRIER"),"loads":loads}

## Real-scale 7.5 t box truck (floor_art.gd sprite "p06") heading along the site's +x, as the dispatch truck
## drives off; inbound trucks arrive loaded, outbound ones show their load once anything is on.
static func draw_at(canvas: CanvasItem, point: Vector2, zoom: float, font: Font, pose: Dictionary) -> void:
	var heading: Vector2=Vector2(31,15.5)
	if canvas.has_method("iso"): heading=canvas.iso(Vector2(1,0))-canvas.iso(Vector2.ZERO)
	var loaded: bool=pose.get("inbound",false) or int(pose.get("loads",0))>0
	# shortcut: the van has pictures for two of the four ways, so on a turned floor it backs in; render two more if that looks wrong
	var along:=Vector2i(2,1) if heading.x*heading.y>0.0 else Vector2i(1,2)
	if RealArt.machine(canvas,"van0",0,point-Vector2(0,15.5)*zoom,along,Vector2i(2,1),zoom) or FloorArt.draw_vehicle(canvas,"p06",point,heading,zoom,loaded):
		var count: String=" · %d" % pose.loads if pose.get("loads",0)>0 else ""
		label(canvas,font,point+Vector2(0,-62)*zoom,pose.label+count,12)
		return
	var shell=Color("89664a") if pose.get("inbound",false) else Color("547772")
	var roof=Color("d1aa76") if pose.get("inbound",false) else Color("a1b8a1")
	var shade=Color("374f4e")
	Batched.polygon(canvas,polygon(point,zoom,[Vector2(-43,-13),Vector2(16,-43),Vector2(40,-30),Vector2(-18,0)]),roof)
	Batched.polygon(canvas,polygon(point,zoom,[Vector2(-43,-13),Vector2(-18,0),Vector2(-18,23),Vector2(-43,10)]),shade)
	Batched.polygon(canvas,polygon(point,zoom,[Vector2(-18,0),Vector2(40,-30),Vector2(40,-7),Vector2(-18,23)]),shell)
	Batched.polygon(canvas,polygon(point,zoom,[Vector2(40,-30),Vector2(59,-22),Vector2(59,-4),Vector2(40,-7)]),roof)
	Batched.polygon(canvas,polygon(point,zoom,[Vector2(44,-24),Vector2(55,-20),Vector2(55,-13),Vector2(44,-15)]),Color("36515b"))
	for axle in [Vector2(-30,16),Vector2(-6,18),Vector2(46,-3)]:
		Batched.circle(canvas,point+axle*zoom,5*zoom,Color("192b2b"))
		Batched.circle(canvas,point+axle*zoom,2*zoom,Color("9da79a"))
	var manifest: String=" · %d" % pose.loads if pose.loads>0 else ""
	label(canvas,font,point+Vector2(0,-31)*zoom,pose.label+manifest,12)

static func polygon(point: Vector2, zoom: float, corners: Array) -> PackedVector2Array:
	var vertices=PackedVector2Array()
	for corner in corners: vertices.append(point+corner*zoom)
	return vertices

## #62: a truck, door or vehicle name centred on `centre`. On the floor it joins the painter's plates, which draw over
## the walls and follow the Larger floor text setting (B5).
static func label(canvas, font: Font, centre: Vector2, caption: String, size: int) -> void:
	if "floor_painter" in canvas: canvas.floor_painter.name_plate(centre,caption,size)
	else: canvas.draw_string(font,centre-Vector2(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5,0),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,size,UiTheme.INK)
