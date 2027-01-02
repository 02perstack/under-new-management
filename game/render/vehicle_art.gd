extends RefCounted
## Drawing for the handling fleet: counterbalance forklift with a carriage that lifts, reach truck,
## order picker, electric pallet truck and pallet jack with their operators, hand carts, tugger trains, and
## articulated trucks backed onto dock doors. Units, doors and trucks use the real-scale sprites from
## floor_art.gd (rendered by harness/art_source/render_floor.py); the procedural Frame drawing below is the
## fallback for a unit type without a sprite.
const Batched=preload("res://game/render/batched.gd")
const L=preload("res://game/ui/localization.gd")

const Vehicles=preload("res://game/sim/vehicles.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const Company=preload("res://game/sim/company.gd")
const DockTruckArt=preload("res://game/render/dock_truck_art.gd")
const PX_PER_M=17.0
const INK=UiTheme.INK
const STEEL=Color("3a3f44")
const STEEL_LIGHT=Color("5c656c")
const PALLET=Color("b07a44")
const WRAP=Color("dfe6e9")
const BODY={"h00":BODY_GREY,"h01":Color("c8402e"),"h02":SAFETY_YELLOW,"h03":SAFETY_YELLOW,"h04":Color("2c6fb0"),"h05":Color("e07b2a"),"h06":STRIPE_TEAL}
const UiTheme=preload("res://game/ui/ui_theme.gd")
const SAFETY_YELLOW=Color("f2b51b")
const STRIPE_TEAL=Color("2e8c80")
const BODY_GREY=Color("8a9499")
const MAST_STEEL=Color("4a525a")


static func tile_m() -> float:
	return float(Vehicles.Catalogue.data().get("tile_m",2.0))

## A box in local metres (u along heading, v across, z up) anchored at a floor point in tile units.
class Frame:
	var canvas
	var anchor: Vector2
	var along: Vector2
	var across: Vector2
	var zoom: float
	var scale: float

	func _init(target, at: Vector2, heading: Vector2, view_zoom: float, metres_per_tile: float) -> void:
		canvas=target
		anchor=at
		along=heading.normalized()
		across=Vector2(-along.y,along.x)
		zoom=view_zoom
		scale=1.0/metres_per_tile

	func project(u: float, v: float, z: float) -> Vector2:
		var floor_point: Vector2=anchor+(along*u+across*v)*scale
		return canvas.iso(floor_point)-Vector2(0,z*PX_PER_M*zoom)

	func box(u: float, v: float, z: float, lu: float, lv: float, lz: float, color: Color) -> void:
		var base: Array=[Vector2(u,v),Vector2(u+lu,v),Vector2(u+lu,v+lv),Vector2(u,v+lv)]
		var faces: Array=[]
		for i in 4:
			var a: Vector2=base[i]
			var b: Vector2=base[(i+1)%4]
			var quad=PackedVector2Array([project(a.x,a.y,z),project(b.x,b.y,z),project(b.x,b.y,z+lz),project(a.x,a.y,z+lz)])
			var depth: float=(quad[0].y+quad[1].y)*0.5
			faces.append({"quad":quad,"depth":depth,"shade":0.18+0.12*float(i%2)})
		faces.sort_custom(func(x,y): return x.depth<y.depth)
		for face in faces:
			Batched.polygon(canvas,face.quad,color.darkened(face.shade))
		var top=PackedVector2Array()
		for corner in base: top.append(project(corner.x,corner.y,z+lz))
		Batched.polygon(canvas,top,color)
		top.append(top[0])
		Batched.polyline(canvas,top,INK.lerp(color,0.4),maxf(1.0,zoom),true)

	func person(u: float, v: float, shirt: Color) -> void:
		var feet: Vector2=project(u,v,0.0)
		var hip: Vector2=project(u,v,0.9)
		var neck: Vector2=project(u,v,1.45)
		Batched.line(canvas,feet,hip,INK,maxf(2.0,4.0*zoom),true)
		Batched.line(canvas,hip,neck,shirt,maxf(3.0,7.0*zoom),true)
		Batched.circle(canvas,project(u,v,1.62),maxf(2.0,3.4*zoom),Color("e2b48f"))
		Batched.circle(canvas,project(u,v,1.7),maxf(1.5,2.4*zoom),SAFETY_YELLOW)


static func draw_fleet(canvas, model, zoom: float, font: Font) -> void:
	if not model.s.has("fleet"): return
	var fleet: Dictionary=model.s.fleet
	for index in fleet.docks.size(): draw_dock(canvas,model,index,zoom,font)
	var waiting: int=fleet.trucks.filter(func(truck): return truck.phase=="Yard").size()
	if waiting>0 and not fleet.docks.is_empty():
		var at: Vector2=canvas.iso(Vector2(model.cell_vec(fleet.docks[0].cell)))
		DockTruckArt.label(canvas,font,at+Vector2(0,50)*zoom,L.f("YARD · %d WAITING",[waiting]),11)
	var order: Array=range(fleet.units.size())
	order.sort_custom(func(a,b): return int(fleet.units[a].cell[0])+int(fleet.units[a].cell[1])<int(fleet.units[b].cell[0])+int(fleet.units[b].cell[1]))
	for index in order: draw_unit(canvas,model,index,zoom,font)


static func outward(model, cell: Vector2i) -> Vector2:
	if cell.x==0: return Vector2.LEFT
	if cell.y==0: return Vector2.UP
	if cell.x==model.site_width()-1: return Vector2.RIGHT
	if cell.y==model.site_height()-1: return Vector2.DOWN
	return Vector2.LEFT


static func draw_dock(canvas, model, index: int, zoom: float, font: Font) -> void:
	var fleet: Dictionary=model.s.fleet
	var dock: Dictionary=fleet.docks[index]
	var cell: Vector2i=model.cell_vec(dock.cell)
	var out: Vector2=outward(model,cell)
	var edge: Vector2=Vector2(cell)+out*0.5
	var truck: Dictionary={}
	if dock.occupant.begins_with("truck:"): truck=fleet.trucks[int(dock.occupant.trim_prefix("truck:"))]
	var view: Dictionary=FloorArt.dock_view(dock.direction,canvas.iso(edge+out)-canvas.iso(edge))
	var own: String=own_vehicle(model,str(dock.name)) if truck.is_empty() else ""
	if not own.is_empty() and view.inside: draw_parked(canvas,own,edge,out,zoom)
	if not FloorArt.sprite(view.id).is_empty():
		# Doors in the far walls hide the truck parked beyond them; doors in the near walls stand behind it.
		if not truck.is_empty() and view.inside: draw_docked_truck(canvas,edge,out,zoom,truck)
		FloorArt.draw_at(canvas,view.id,canvas.iso(edge),zoom,view.mirror)
		if not truck.is_empty() and not view.inside: draw_docked_truck(canvas,edge,out,zoom,truck)
		if not own.is_empty() and not view.inside: draw_parked(canvas,own,edge,out,zoom)
	else:
		var frame=Frame.new(canvas,edge,out,zoom,tile_m())
		# Door frame and dock shelter (3.4 m wide opening, 4.2 m high).
		frame.box(0.0,-1.7,0.0,0.25,0.2,4.2,STEEL)
		frame.box(0.0,1.5,0.0,0.25,0.2,4.2,STEEL)
		frame.box(0.0,-1.7,4.0,0.25,3.4,0.3,STEEL_LIGHT)
		if not truck.is_empty(): draw_truck(Frame.new(canvas,edge,out,zoom,tile_m()),truck)
	var point: Vector2=canvas.iso(Vector2(cell))
	DockTruckArt.label(canvas,font,point+Vector2(0,24)*zoom,"%s · %s" % [L.site_name(dock.name).to_upper(),L.t(dock.direction.to_upper())],10)
	if truck.is_empty():
		if dock.occupant!="": DockTruckArt.label(canvas,font,point+Vector2(0,38)*zoom,L.t(dock.occupant.capitalize()).to_upper(),10)
		return
	DockTruckArt.label(canvas,font,point+Vector2(0,38)*zoom,"%s · %d/%d" % [L.site_name(truck.carrier).to_upper(),int(truck.handled),int(truck.pallets)],10)


## The site's own box truck (p06) or trailer (p07) placed at this door, or "".
static func own_vehicle(model, door: String) -> String:
	for item in FloorArt.Placement.items(model.s):
		if item.get("effect","") in ["carrier","none"] and FloorArt.Placement.layer(str(item.id))=="truck" and str(item.get("link",""))==door: return str(item.id)
	return ""


static func draw_parked(canvas, id: String, edge: Vector2, out: Vector2, zoom: float) -> void:
	var length: float=float(FloorArt.meta().get("vehicles",{}).get(id,{}).get("size_m",[7.5])[0])
	var centre: Vector2=edge+out*(length*0.5/tile_m())
	FloorArt.draw_vehicle(canvas,id,canvas.iso(centre),canvas.iso(centre+out)-canvas.iso(centre),zoom,false)


## Articulated truck (13.6 m curtain-side trailer on a 6 m tractor, 17.6 m overall) reversed onto the door:
## trailer doors at the dock edge, cab pointing outward. Inbound trailers stay loaded until the last pallet
## is off; outbound trailers show their load once the first pallet is on.
static func truck_loaded(truck: Dictionary) -> bool:
	if truck.direction=="in": return int(truck.handled)<int(truck.pallets)
	return int(truck.handled)>0


static func draw_docked_truck(canvas, edge: Vector2, out: Vector2, zoom: float, truck: Dictionary) -> void:
	var length: float=float(FloorArt.meta().get("vehicles",{}).get("p07",{}).get("size_m",[17.6])[0])
	var centre: Vector2=edge+out*(length*0.5/tile_m())
	if not FloorArt.draw_vehicle(canvas,"p07",canvas.iso(centre),canvas.iso(centre+out)-canvas.iso(centre),zoom,truck_loaded(truck)):
		draw_truck(Frame.new(canvas,edge,out,zoom,tile_m()),truck)


## Curtain-side trailer 13.6 x 2.55 x 4.0 m with rear doors at the dock and a 6.0 m tractor beyond it.
static func draw_truck(frame, truck: Dictionary) -> void:
	var stripe: Color=Color("89664a") if truck.direction=="in" else STRIPE_TEAL
	var length: float=13.6
	var depth: float=2.55
	for axle in [length-3.2,length-2.0,length+1.0,length+4.4]:
		frame.box(axle,-depth/2+0.05,0.0,0.9,depth-0.1,0.95,Color("192b2b"))
	frame.box(0.3,-depth/2+0.2,0.95,length-0.5,depth-0.4,0.3,STEEL)
	frame.box(0.0,-depth/2,1.25,length,depth,2.75,Color("e7eaec"))
	frame.box(0.0,-depth/2-0.01,3.3,length,0.06,0.35,stripe)
	frame.box(length+0.2,-1.25,0.6,5.8,2.5,0.45,Color("2e3338"))
	frame.box(length+3.5,-1.25,0.6,2.3,2.5,2.4,stripe)
	frame.box(length+5.5,-1.0,1.5,0.3,2.0,1.1,Color("36515b"))


## Where each unit was drawn last and the tile it left, keyed by model and unit, so a unit glides
## between tiles during the minute it moves, as people do, instead of hopping 2-2.5 m at once.
static var glides: Dictionary={}

static func glide_point(canvas, model, index: int, cell: Vector2i) -> Vector2:
	var key: String="%d:%d" % [model.get_instance_id(),index]
	var seen: Dictionary=glides.get(key,{"cell":cell,"from":cell,"minute":-1})
	if seen.cell!=cell: seen={"cell":cell,"from":seen.cell,"minute":int(model.s.minute)}
	glides[key]=seen
	var animate: bool=canvas.get("running")==true and canvas.get("reduced_motion")==false and int(canvas.get("speed"))<=4
	if not animate or int(seen.minute)!=int(model.s.minute) or Vector2(seen.from).distance_to(Vector2(cell))>1.01: return Vector2(cell)
	return Vector2(seen.from).lerp(Vector2(cell),clampf(float(canvas.get("accumulator"))/0.3,0.0,1.0))

static func draw_unit(canvas, model, index: int, zoom: float, font: Font) -> void:
	var fleet: Dictionary=model.s.fleet
	var unit: Dictionary=fleet.units[index]
	var cell: Vector2i=model.cell_vec(unit.cell)
	var at_cell: Vector2=glide_point(canvas,model,index,cell)
	var heading: Vector2=Vector2(int(unit.heading[0]),int(unit.heading[1]))
	var move: Dictionary=Vehicles.move_by_id(fleet,int(unit.move)) if int(unit.move)>=0 else {}
	var carrying: bool=move.get("status","")=="Carrying"
	var lift: float=0.15
	if not move.is_empty():
		var end: Dictionary=move.from if move.status=="To pickup" else move.to
		if end.kind=="rack" and Vehicles.endpoint_cell(model,end)==cell: lift=maxf(lift,float(move.lift_m))
	var driven: bool=int(unit.operator)>=0
	var shirt: Color=STRIPE_TEAL
	var screen_dir: Vector2=canvas.iso(at_cell+heading)-canvas.iso(at_cell)
	if FloorArt.draw_vehicle(canvas,str(unit.type),canvas.iso(at_cell),screen_dir,zoom,carrying,lift,driven):
		company_disc(canvas,model.s,canvas.iso(at_cell)+Vector2(0,-24)*zoom,zoom)
		DockTruckArt.label(canvas,font,canvas.iso(at_cell)+Vector2(0,-50)*zoom,L.site_name(unit.name),10)
		return
	var frame=Frame.new(canvas,at_cell,heading,zoom,tile_m())
	frame.anchor=at_cell-frame.along*(1.1/tile_m())
	var body: Color=BODY.get(unit.type,BODY_GREY)
	match unit.type:
		"h03": draw_forklift(frame,body,lift,carrying,driven,shirt)
		"h04": draw_reach_truck(frame,body,lift,carrying,driven,shirt)
		"h01","h02": draw_pallet_truck(frame,body,unit.type=="h02",carrying,driven,shirt)
		"h00": draw_hand_cart(frame,carrying,driven,shirt)
		_: draw_generic(frame,body,lift,carrying,driven,shirt)
	company_disc(canvas,model.s,canvas.iso(at_cell)+Vector2(0,-24)*zoom,zoom)
	DockTruckArt.label(canvas,font,canvas.iso(at_cell)+Vector2(0,-50)*zoom,L.site_name(unit.name),10)


## #1940: a vehicle wears the company colour as a round plate; the 3D floor has a flag for it.
static func company_disc(canvas, state: Dictionary, at: Vector2, zoom: float) -> void:
	if not Company.chosen(state) or "floor_3d" in canvas and canvas.floor_3d.on: return
	Batched.circle(canvas,at,6.0*zoom,Company.SIGN_TEXT)
	Batched.circle(canvas,at,4.6*zoom,Company.colour_of(state))


static func draw_load(frame, u: float, v: float, z: float, length: float, depth: float) -> void:
	frame.box(u,v,z,length,depth,0.14,PALLET)
	frame.box(u+0.05,v+0.05,z+0.14,length-0.1,depth-0.1,0.85,WRAP)


## Counterbalance forklift, 1.15 m wide: counterweight, chassis, overhead guard, mast and forks.
static func draw_forklift(frame, body: Color, lift: float, carrying: bool, driven: bool, shirt: Color) -> void:
	var width: float=1.15
	frame.box(0.0,-width/2+0.02,0.15,0.55,width-0.04,0.95,STEEL)
	frame.box(0.5,-width/2,0.15,1.55,width,0.65,body)
	for u in [0.55,1.85]:
		for v in [-width/2+0.1,width/2-0.16]:
			frame.box(u,v,0.8,0.06,0.06,1.35,STEEL)
	frame.box(0.5,-width/2,2.15,1.45,width,0.05,STEEL)
	if driven: frame.person(1.15,0.0,shirt)
	var mast: float=2.2+maxf(0.0,lift-1.5)
	for v in [-0.4,0.3]: frame.box(2.05,v,0.15,0.1,0.1,mast,STEEL)
	frame.box(2.15,-0.45,lift,0.08,0.9,0.45,STEEL_LIGHT)
	for v in [-0.35,0.23]: frame.box(2.2,v,lift,1.1,0.12,0.05,MAST_STEEL)
	if carrying: draw_load(frame,2.25,-0.5,lift+0.05,1.15,1.0)


## Reach truck, 1.2 m wide: tall mast between outriggers; the carriage reaches forward to the rack.
static func draw_reach_truck(frame, body: Color, lift: float, carrying: bool, driven: bool, shirt: Color) -> void:
	var width: float=1.2
	for v in [-width/2,width/2-0.15]: frame.box(1.3,v,0.0,1.3,0.15,0.15,body)
	frame.box(0.0,-width/2,0.1,1.3,width,1.25,body)
	frame.box(0.05,-width/2+0.05,1.35,0.9,width-0.1,0.06,STEEL)
	frame.box(0.05,-width/2,2.2,1.0,width,0.05,STEEL)
	if driven: frame.person(0.55,0.0,shirt)
	var mast: float=2.4+maxf(0.0,lift-1.8)
	for v in [-0.45,0.35]: frame.box(1.45,v,0.15,0.1,0.1,mast,STEEL)
	frame.box(1.75,-0.5,lift,0.06,1.0,0.75,STEEL)
	for v in [-0.4,0.28]: frame.box(1.81,v,lift,1.1,0.12,0.05,MAST_STEEL)
	if carrying: draw_load(frame,1.85,-0.52,lift+0.05,1.1,1.04)


## Pallet jack (manual, red) or electric pallet truck (yellow power head); the operator walks behind.
static func draw_pallet_truck(frame, body: Color, electric: bool, carrying: bool, driven: bool, shirt: Color) -> void:
	if electric:
		frame.box(0.0,-0.37,0.0,0.55,0.75,0.95,body)
		frame.box(0.05,-0.3,0.6,0.45,0.6,0.25,INK)
	else:
		frame.box(0.0,-0.35,0.02,0.3,0.7,0.3,body)
	var start: float=0.55 if electric else 0.25
	for v in [-0.35,0.19]: frame.box(start,v,0.02,1.15,0.16,0.08,body if not electric else STEEL)
	if carrying: draw_load(frame,start+0.05,-0.48,0.1,1.15,0.95)
	var handle: Vector2=frame.project(-0.45,0.0,1.1)
	Batched.line(frame.canvas,frame.project(0.12,0.0,0.3),handle,INK,maxf(1.5,3.0*frame.zoom),true)
	if driven: frame.person(-0.75,0.0,shirt)


static func draw_hand_cart(frame, carrying: bool, driven: bool, shirt: Color) -> void:
	frame.box(0.2,-0.3,0.15,0.9,0.6,0.05,STEEL_LIGHT)
	frame.box(0.15,-0.3,0.15,0.05,0.6,0.9,STEEL)
	if carrying: frame.box(0.3,-0.25,0.2,0.7,0.5,0.45,PALLET)
	if driven: frame.person(-0.35,0.0,shirt)


static func draw_generic(frame, body: Color, lift: float, carrying: bool, driven: bool, shirt: Color) -> void:
	frame.box(0.0,-0.5,0.1,1.8,1.0,1.1,body)
	frame.box(0.1,-0.45,2.1,1.2,0.9,0.05,STEEL)
	if driven: frame.person(0.7,0.0,shirt)
	if lift>0.2: frame.box(1.85,-0.4,0.1,0.08,0.8,lift+0.4,STEEL)
	if carrying: draw_load(frame,1.95,-0.5,minf(lift,1.0)+0.05,1.1,1.0)

