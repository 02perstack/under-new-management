extends "res://tests/test_case.gd"
## ACC-180..185: what can be proven mechanically about the art and animation pass. Process motion is
## distinct per stage and runs only while Working; crew handoff motion keeps a readable before and after when motion
## is reduced; sector dressing differs by shape and material and stays off the floor; the four screen illustrations
## differ in composition but share one frame and the UiTheme tokens; machine silhouettes differ across stages.
## Whether a person recognises a sector, machine family or screen at play zoom is a human check: PX-021, PX-022,
## PX-025, PX-026, PX-029, HF-25, HC-25, HC-26 and HC-29 stay open for owner review.

const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const Painter=preload("res://game/render/floor_painter.gd")
const MotionArt=preload("res://game/render/motion_art.gd")
const Model=preload("res://game/sim/simulation.gd")
const SectorArt=preload("res://game/render/sector_art.gd")
const ScreenArt=preload("res://game/render/screen_art.gd")
const CrewLook=preload("res://game/render/crew_look.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

class Canvas extends Control:
	var kind: String="title"
	func _draw() -> void:
		ScreenArt.draw(self,Rect2(Vector2.ZERO,size),kind)

func run() -> void:
	process_motion()
	handoff_motion()
	non_worker_handoff()
	figure_cache()
	sector_signatures()
	await live_sector_floor()
	await screen_illustrations()
	machine_silhouettes()
	if failures.is_empty():
		print("PASS: eight stage motions are distinct and run only while Working, handoff keeps before/after states without motion, sector dressing differs by shape and sits off the floor, four screen illustrations differ and share one frame and token set, machine silhouettes differ across stages.")
	quit(1 if not failures.is_empty() else 0)

func process_motion() -> void:
	for stage in 2:
		check(Painter.stock_profile(stage,1.0)==Painter.stock_profile(stage+1,0.0),"stock carries into the next stage")
	check(Painter.stock_profile(0,0.0).x>Painter.stock_profile(0,1.0).x,"cut stock shortens")
	check(Painter.stock_profile(1,0.0).y<Painter.stock_profile(1,1.0).y,"assembly adds a layer")
	var worker: Dictionary=Model.new().s.workers[0]
	var poses: Dictionary={}
	for task in ["Mentoring","Training"]:
		for beat in [0,4]:
			var action:=CrewLook.motion_for(task,false,beat,0,true)
			poses[hash(CrewLook.shapes(worker,action.pose,action))]=true
		check(CrewLook.motion_for(task,false,0,0,false)==CrewLook.motion_for(task,false,4,0,false),"still teaching pose")
		check(not CrewLook.motion_for(task,true,1,1,true).has("pose"),"walking takes precedence")
	check(poses.size()==4,"demonstration, explanation, observation and imitation are distinct")
	var names: Dictionary={}
	var shapes: Dictionary={}
	for kind in 8:
		var pose: Dictionary=MotionArt.pose(kind,"Working",0.25,0.0,true)
		check(not pose.is_empty(),"stage %d has a working motion" % kind)
		names[pose.get("motion","")]=true
		shapes[str([pose.get("a"),pose.get("b"),pose.get("width"),pose.get("colour")])]=true
		for activity in ["Available","Reserved","Interrupted","Blocked output","Offline",""]:
			check(MotionArt.pose(kind,activity,0.25,0.0,true).is_empty(),"stage %d does not move while %s" % [kind,activity if activity!="" else "idle"])
		var still_a: Dictionary=MotionArt.pose(kind,"Working",0.1,0.0,false)
		var still_b: Dictionary=MotionArt.pose(kind,"Working",0.1,7.3,false)
		check(still_a.a==still_b.a and still_a.b==still_b.b,"stage %d reduced motion ignores the clock" % kind)
		var early: Dictionary=MotionArt.pose(kind,"Working",0.1,0.0,false)
		var late: Dictionary=MotionArt.pose(kind,"Working",0.4,0.0,false)
		check(early.a!=late.a or early.b!=late.b,"stage %d reduced motion still shows progress (before differs from after)" % kind)
		var t0: Dictionary=MotionArt.pose(kind,"Working",0.1,0.0,true)
		var t1: Dictionary=MotionArt.pose(kind,"Working",0.1,0.6,true)
		check(t0.a!=t1.a or t0.b!=t1.b,"stage %d animates with time when motion is on" % kind)
	for kind in [1,3,7]:
		var start:=MotionArt.pose(kind,"Working",0.0,0.0,true)
		var contact:=MotionArt.pose(kind,"Working",0.58,0.0,true)
		var hold:=MotionArt.pose(kind,"Working",0.57 if kind==1 else 0.60,0.0,true)
		var end:=MotionArt.pose(kind,"Working",0.9999,0.0,true)
		check(contact.b==hold.b and contact.b.distance_to(start.b)>3.0,"stage %d holds contact" % kind)
		check(start.b.distance_to(end.b)<0.01,"stage %d returns smoothly" % kind)
		var first:=MotionArt.pose(kind,"Working",0.1,0.0,false)
		var last:=MotionArt.pose(kind,"Working",0.9,0.0,false)
		check(first.b.distance_to(last.b)>2.0,"stage %d has distinct mirrored progress stills" % kind)
		if kind==7:
			check(not start.contact and contact.contact and not end.contact,"solder glow follows contact")
	check(names.size()==8,"eight distinct motion names")
	check(shapes.size()==8,"eight distinct motion shapes at the same progress")
	check(MotionArt.pose(9,"Working",0.2,0.0,true).is_empty() and MotionArt.pose(-1,"Working",0.2,0.0,true).is_empty(),"unknown stages draw nothing")

func part_rects(list: Array, part: String) -> Array:
	return list.filter(func(shape): return shape.get("part","")==part)

func handoff_motion() -> void:
	var worker: Dictionary={"name":"Ada","skills":[0],"task":"Carrying","department":"fabrication"}
	var plain: Array=CrewLook.shapes(worker,"carry")
	var held: Array=CrewLook.shapes(worker,"carry",{"lift":1.0,"swing":0})
	check(str(plain)==str(held),"empty motion keeps the old figure exactly")
	check(part_rects(CrewLook.shapes(worker,"carry"),"box").size()==1,"cargo is part of the carrying figure")
	check(part_rects(CrewLook.shapes(worker,"work"),"box").is_empty() and part_rects(CrewLook.shapes(worker,"stand"),"box").is_empty(),"no cargo before pickup or after putdown")
	var high: Rect2=part_rects(CrewLook.shapes(worker,"carry",{"lift":1.0}),"box")[0].r
	var low: Rect2=part_rects(CrewLook.shapes(worker,"carry",{"lift":0.0}),"box")[0].r
	check(low.position.y>high.position.y and is_equal_approx(low.size.y,high.size.y),"cargo lowers toward the ground at pickup and putdown")
	var feet: Array=CrewLook.shapes(worker,"stand",{"swing":-1}).filter(func(shape): return shape.get("part","")=="boot")
	var feet_still: Array=CrewLook.shapes(worker,"stand").filter(func(shape): return shape.get("part","")=="boot")
	check(feet[0].c!=feet_still[0].c and feet[1].c==feet_still[1].c,"a step lifts one foot")
	var steps: Dictionary={}
	for step in 4: steps[CrewLook.motion_for("Available",true,step,5,true).swing]=true
	check(steps.has(-1) and steps.has(1) and steps.size()==2,"steps alternate feet")
	check(CrewLook.motion_for("Available",true,3,5,false).swing==0,"reduced motion holds the feet still")
	check(CrewLook.motion_for("Available",false,3,5,true).swing==0,"a standing worker does not step")
	check(is_equal_approx(CrewLook.motion_for("Carrying",false,0,1,true).lift,0.5),"cargo is half lowered at putdown")
	check(is_equal_approx(CrewLook.motion_for("Carrying",true,0,6,true).lift,1.0),"cargo is carried high while walking")
	for path_left in [6,1]:
		var snapped_minute: float=CrewLook.motion_for("Carrying",false,0,path_left,false).lift
		check(snapped_minute==0.0 or snapped_minute==1.0,"reduced motion shows only the before or after cargo height")

func figure_cache() -> void:
	var worker: Dictionary={"name":"Bea","skills":[1],"task":"Available","department":"assembly"}
	var one: Array=CrewLook.cached_shapes(worker,"stand",{})
	check(CrewLook.cached_shapes(worker,"stand",{})==one and not one.is_empty(),"a repeated look reuses its baked figure")
	check(CrewLook.cached_shapes(worker,"carry",{})!=one,"a different pose gets its own figure")
	var raw: Array=CrewLook.shapes(worker,"stand")
	check(one.size()==raw.size(),"baking keeps every shape")
	for index in raw.size():
		if raw[index].get("part","")=="torso_outline":
			check(is_equal_approx(one[index][2].size.x,raw[index].r.size.x+1.0),"baking applies the outline grow")
	for i in CrewLook.FIGURE_CACHE_LIMIT+10:
		CrewLook.cached_shapes({"name":"W%d" % i,"skills":[0],"department":"fabrication"},"stand",{})
	check(CrewLook._figures.size()<=CrewLook.FIGURE_CACHE_LIMIT,"the figure cache is bounded")

func sector_signatures() -> void:
	var seen_sizes: Dictionary={}
	var seen_pixels: Dictionary={}
	for sector in 3:
		var ids: Array=SectorArt.props(sector)
		check(ids.size()>=3,"sector %d has a signature of at least three props" % sector)
		for id in ids:
			var outline: Array=SectorArt.silhouette(str(id))
			check(not outline.is_empty() and FloorArt.texture(str(id))!=null,"%s has art" % id)
			var key: String=str(outline)
			check(not seen_sizes.has(key),"%s has a silhouette no other sector prop shares" % id)
			seen_sizes[key]=true
			var image: Image=FloorArt.texture(str(id)).get_image()
			var pixels: int=hash(image.get_data())
			check(not seen_pixels.has(pixels),"%s has pixels no other sector prop shares" % id)
			seen_pixels[pixels]=true
	check(SectorArt.props(7).is_empty() and SectorArt.NAMES.size()==3,"only the three sectors have signatures")

func live_sector_floor() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	var model=game.model
	model.start_business(0)
	var placed_ids: Dictionary={}
	for sector in 3:
		model.s.business.sector=sector
		var before: String=JSON.stringify(model.s)
		var items: Array=SectorArt.placements(model,sector)
		check(items.size()>=2,"sector %d stands storage inside a new site (%d props)" % [sector,items.size()])
		var again: Array=SectorArt.placements(model,sector)
		check(str(items)==str(again),"sector %d dressing is deterministic" % sector)
		for item in items:
			check(item.id in SectorArt.props(sector),"sector %d only places its own props" % sector)
			for dx in item.size.x:
				for dy in item.size.y:
					var tile: Vector2i=item.cell+Vector2i(dx,dy)
					check(model.floor_has(tile) and not model.blocked(tile) and not SectorArt.busy_tiles(model).has(tile),"sector %d prop %s stands inside, clear of machines and routes" % [sector,item.id])
			check(SectorArt.against_back_wall(model,item.cell),"sector %d prop %s stands against a back wall" % [sector,item.id])
			for tile in [model.receiving_cell()]:
				check(absi(item.cell.x-tile.x)>2 or absi(item.cell.y-tile.y)>2,"sector %d prop keeps clear of receiving" % sector)
			placed_ids[item.id]=sector
		game.queue_redraw()
		await process_frame
		await process_frame
		check(JSON.stringify(model.s)==before,"sector %d dressing is art only: drawing changes no state" % sector)
	check(placed_ids.values().size()>=3 and placed_ids.values().has(0) and placed_ids.values().has(1) and placed_ids.values().has(2),"all three sectors place props on a real floor")
	model.s.business.erase("sector")
	check(SectorArt.sector_of(model)==-1,"no business sector draws no dressing")
	game.queue_free()
	await process_frame

func screen_illustrations() -> void:
	var signatures: Dictionary={}
	var focal: Array=[]
	for kind in ScreenArt.KINDS:
		var list: Array=ScreenArt.layers(kind)
		check(list.size()>=10,"%s illustration has real content (%d layers)" % [kind,list.size()])
		var sig: Array=list.map(func(layer): return "%s:%s" % [layer.t,layer.c])
		sig.sort()
		signatures[kind]=sig
		focal.append(ScreenArt.focal(kind))
		for layer in list+ScreenArt.frame():
			check(layer.c in ScreenArt.TOKENS and (UiTheme as GDScript).get_script_constant_map().has(layer.c),"%s uses UiTheme token %s" % [kind,layer.c])
	for a in ScreenArt.KINDS:
		for b in ScreenArt.KINDS:
			if a<b:
				check(str(signatures[a])!=str(signatures[b]),"%s and %s are composed differently" % [a,b])
				var shared: int=0
				for item in signatures[a]:
					if item in signatures[b]: shared+=1
				check(shared<signatures[a].size(),"%s is not a recolour of %s" % [a,b])
	for i in focal.size():
		for j in range(i+1,focal.size()): check(focal[i].distance_to(focal[j])>0.1,"focal points differ")
	check(ScreenArt.frame().size()>=1,"one shared frame")
	check(ScreenArt.token_colour("NOT_A_TOKEN")==Color.MAGENTA,"unknown tokens are loud")
	var canvases: Array=[]
	for kind in ScreenArt.KINDS:
		var canvas: Canvas=Canvas.new()
		canvas.kind=kind
		canvas.size=Vector2(570,210)
		root.add_child(canvas)
		canvases.append(canvas)
	await process_frame
	await process_frame
	for canvas in canvases: canvas.queue_free()
	await process_frame

func mask(image: Image) -> String:
	var small: Image=image.duplicate()
	small.convert(Image.FORMAT_RGBA8)
	small.resize(20,20,Image.INTERPOLATE_NEAREST)
	var out: String=""
	for y in 20:
		for x in 20: out+="1" if small.get_pixel(x,y).a>0.35 else "0"
	return out

func machine_silhouettes() -> void:
	var by_mask: Dictionary={}
	var checked: int=0
	for machine in Catalogue.data().machines:
		var texture: Texture2D=MachineArt.texture(str(machine.id))
		if texture==null: continue
		var key: String=mask(texture.get_image())
		by_mask.get_or_add(key,[]).append(int(machine.stage))
		checked+=1
	check(checked==80,"all 80 machine silhouettes read")
	for key in by_mask:
		var stages: Dictionary={}
		for stage in by_mask[key]: stages[stage]=true
		check(stages.size()==1,"machines of different stages never share a silhouette")
	check(by_mask.size()>=40,"at least 40 distinct silhouettes among 80 machines (%d)" % by_mask.size())

## PX-025: an order that moves cell with nobody carrying it glides there; a carried one is left to the
## carrier's figure; the glide eases, ends on the new point, expires, and is still under reduced motion.
func non_worker_handoff() -> void:
	var model=Model.new()
	check(model.s.jobs.size()>=2,"the default shift has orders to move")
	if model.s.jobs.size()<2: return
	for worker in model.s.workers: worker.job=-1
	var before: Dictionary=MotionArt.job_cells(model)
	var free_job: Dictionary=model.s.jobs[0]
	var carried_job: Dictionary=model.s.jobs[1]
	free_job.cell=[int(free_job.cell[0])+2,int(free_job.cell[1])]
	carried_job.cell=[int(carried_job.cell[0])+1,int(carried_job.cell[1])]
	model.s.workers[0].job=int(carried_job.id)
	var handoffs: Dictionary={}
	MotionArt.record_handoffs(before,model,10.0,handoffs)
	check(handoffs.has(int(free_job.id)) and not handoffs.has(int(carried_job.id)),"only the uncarried move becomes a handoff")
	var from: Vector2=Vector2(0,0)
	var to: Vector2=Vector2(100,0)
	var mid: Vector2=MotionArt.handoff_point(from,to,MotionArt.HANDOFF_SECONDS*0.5,true)
	check(is_equal_approx(mid.x,50.0),"the glide is halfway at half time")
	check(MotionArt.handoff_point(from,to,MotionArt.HANDOFF_SECONDS*0.1,true).x<10.0,"the glide eases out of the machine")
	check(MotionArt.handoff_point(from,to,MotionArt.HANDOFF_SECONDS,true)==to,"the glide ends on the new point")
	check(MotionArt.handoff_point(from,to,0.1,false)==to,"reduced motion shows the new point at once")
	MotionArt.record_handoffs(MotionArt.job_cells(model),model,11.0,handoffs)
	check(handoffs.is_empty(),"finished handoffs are dropped")
