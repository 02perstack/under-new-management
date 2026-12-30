extends "res://tests/test_case.gd"
## ACC-4325 to ACC-4330 and ACC-4340 to ACC-4345: the 3D view shows what the simulation holds, changes nothing in it, and every model loads.
const Scene=preload("res://game/render/workshop_3d_scene.gd")
const View=preload("res://game/ui/workshop_3d.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const L=preload("res://game/ui/localization.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const SafetyWalk=preload("res://game/sim/safety_walk.gd")

var game

func key(code: int) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event)

func run() -> void:
	library()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.close_menu()
	positions()
	hazards()
	past_an_item()
	walk_page()
	await every_case()
	await screen()
	await same_result()
	Scene.unload()
	game.queue_free()
	await process_frame
	print("PASS: workshop 3D (%d checks)" % checks if failures.is_empty() else "FAIL: %s" % "\n".join(failures))
	quit(0 if failures.is_empty() else 1)

## Every listed model opens, has something to draw, and has the movements its record names.
func library() -> void:
	check(Scene.records().size()==296,"the library lists 296 models (%d)" % Scene.records().size())
	var clips: int=0
	for id in Scene.records():
		var node: Node3D=Scene.make(id)
		check(node!=null and not node.find_children("*","MeshInstance3D",true,false).is_empty(),"%s opens and has a mesh" % id)
		if node==null: continue
		var player: AnimationPlayer=node.find_child("AnimationPlayer",true,false)
		for clip in Scene.records()[id].clips:
			clips+=1
			check(player!=null and player.has_animation(clip),"%s has its movement %s" % [id,clip])
		node.free()
		Scene.unload()
	check(clips==80,"the library has 80 movements (%d)" % clips)
	for id in DirAccess.get_directories_at(Scene.FOLDER+"/materials"): check(Scene.finish(id,2.0).albedo_texture!=null,"the floor finish has its picture")
	L.install()
	L.select_locale("es")
	for id in Scene.records():
		var english: String=Scene.records()[id].name
		check(L.has_spanish(english) or L.catalogue(id+".name","")!="","%s (%s) has a Spanish name" % [id,english])
	L.select_locale("en")

## Machines, people and batches stand on the tiles the simulation gives them, and looking changes nothing.
func positions() -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).is_empty(),"the large workshop opens")
	var model=game.model
	for minute in 25: model.tick()
	var before: int=hash(var_to_str(model.s))
	var found: Dictionary=Scene.things(model)
	check(hash(var_to_str(model.s))==before,"looking at the floor in 3D leaves the simulation as it was")
	var size: float=Scene.tile_m(model)
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		var row: Dictionary=found["station:%d" % index]
		check(row.id==MachineArt.machine_id(station),"station %d is drawn as its own machine" % index)
		var cells: Array=model.station_cells(station)
		var middle:=Vector2.ZERO
		for cell in cells: middle+=Vector2(cell)/cells.size()
		check(row.at.distance_to(Vector3(middle.x,0,middle.y)*size)<0.01,"station %d stands in the middle of its tiles" % index)
		var bulk: Vector3=Scene.size_of(row.id)*row.scale
		var box: Vector2=Vector2(bulk.x,bulk.z) if absf(sin(row.turn))<0.5 else Vector2(bulk.z,bulk.x)
		var tiles: Vector2=Vector2(model.footprint_size(station))*size
		check(box.x<=tiles.x+0.01 and box.y<=tiles.y+0.01,"station %d stays inside its tiles" % index)
		var front:=Vector2(sin(row.turn),cos(row.turn))
		check(front.dot(Vector2(model.service_cell(index))-middle)>0.0,"station %d faces its operator" % index)
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		check(found.has("crew:%d" % index)!=worker.has("departed"),"person %d is shown while employed" % index)
		if int(worker.job)>=0 and worker.task=="Carrying": check(found["job:%d" % int(worker.job)].on=="crew:%d" % index,"a carried batch goes with its carrier")
	var shown: int=found.keys().filter(func(k): return str(k).begins_with("job:") and not str(k).ends_with(":goods")).size()
	check(shown>0,"batches are shown")
	for job in model.floor_jobs():
		if job.status in ["Waiting","Blocked output","Ready to dispatch","Assigned"] and not found["job:%d" % int(job.id)].has("on"):
			var at: Vector3=found["job:%d" % int(job.id)].at/size
			check(Vector2i(roundi(at.x),roundi(at.z))==model.cell_vec(job.cell),"batch %d stands on its tile" % int(job.id))

func large_workshop() -> Object:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
	game.model.s.erase("hazards")
	return game.model

## The box a drawn piece fills. Shapes are centred on their place; models stand on it.
func box_of(piece: Array) -> AABB:
	if not Scene.SHAPES.has(piece[0]):
		var size: Vector3=Scene.size_of(piece[0])
		return piece[1]*AABB(Vector3(-size.x*0.5,0,-size.z*0.5),size)
	return piece[1]*Scene.shape(piece[0]).get_aabb()

## Items left on the floor, hazard areas, fitted controls and the emergency route can be seen; nothing else is added.
func hazards() -> void:
	var model=large_workshop()
	var size: float=Scene.tile_m(model)
	check(Scene.safety_props(model).is_empty(),"a floor without recorded hazards shows none")
	var free: Array=[]
	for y in model.site_height(): for x in model.site_width(): if not model.blocked(Vector2i(x,y)): free.append(Vector2i(x,y))
	for kind in Hazards.OBSTRUCTION_KINDS:
		for high in [10,120,Hazards.MAX_HEIGHT_CM]:
			model.s.erase("hazards")
			Hazards.place(model,"Left here",kind,[free[7].x,free[7].y],high)
			var whole: AABB=box_of(Scene.safety_props(model)[0])
			for piece in Scene.safety_props(model): whole=whole.merge(box_of(piece))
			check(absf(whole.end.y-high/100.0)<0.02 and absf(whole.position.y)<0.02,"a %s of %d cm is drawn that high (%.2f m)" % [kind,high,whole.end.y])
			var tile:=Rect2((Vector2(free[7])-Vector2(0.5,0.5))*size,Vector2.ONE*size)
			check(tile.encloses(Rect2(whole.position.x,whole.position.z,whole.size.x,whole.size.z)),"a %s stays on its tile" % kind)
	for kind in Hazards.KINDS:
		for rotation in 4:
			model.s.erase("hazards")
			model.s.stations[6].rotation=rotation
			Hazards.add_area(model,6,kind,5)
			var bare: Array=Scene.safety_props(model)
			check(bare.is_empty()==(kind=="noise"),"%s %s" % [kind,"has nothing to see" if kind=="noise" else "can be seen"])
			for control in Hazards.KINDS[kind].controls:
				var spec: Dictionary=Hazards.KINDS[kind].controls[control]
				model.s.hazards.areas[0].controls=[control]
				var fitted: Array=Scene.safety_props(model)
				if spec.type=="design": check(fitted!=bare and not fitted.is_empty(),"%s can be seen once fitted" % spec.title)
				else: check(fitted.size()==bare.size(),"%s is a way of working, so no new object stands for it" % spec.title)
				var middle: Vector2=(Vector2(model.cell_vec(model.s.stations[6].cell))+Vector2(model.service_cell(6)))*0.5*size
				for piece in bare+fitted:
					var box: AABB=box_of(piece)
					check(Rect2(middle,Vector2.ZERO).grow(size*1.1).encloses(Rect2(box.position.x,box.position.z,box.size.x,box.size.z)),"%s stays at its machine, turn %d" % [kind,rotation])
	model.s.stations[6].rotation=0
	model.s.erase("hazards")
	Hazards.mark_egress(model,[[free[0].x,free[0].y],[free[1].x,free[1].y]])
	check(free[1]==free[0]+Vector2i.RIGHT and Scene.safety_props(model).size()==6,"the emergency route is lined on its outside only")
	model.s.erase("hazards")
	for kind in Hazards.KINDS: Hazards.add_area(model,Hazards.KINDS.keys().find(kind),kind,5)
	Hazards.place(model,"Left here","pallet",[free[7].x,free[7].y],150)
	var before: int=hash(var_to_str(model.s))
	var seen: Array=Scene.safety_props(model)
	check(hash(var_to_str(model.s))==before,"drawing hazards leaves the simulation as it was")
	check(Scene.missing(model).has("kit_crate") or Scene._shapes.has("kit_crate"),"their models are loaded with the rest")
	SafetyWalk.start(model)
	check(Scene.safety_props(model)==seen,"a safety walk neither adds nor takes away anything on the floor")
	var scene:=Scene.new()
	root.add_child(scene)
	scene.refresh(model,Callable())
	var drawn: Node=scene.props
	check(drawn.get_child_count()>0,"the hazards are drawn")
	model.s.hazards.areas[0].exposure=900
	model.s.hazards.areas[0].exposed["Someone"]=9
	scene.refresh(model,Callable())
	check(scene.props==drawn,"another minute of exposure rebuilds nothing")
	Hazards.relocate(model,1,[free[9].x,free[9].y])
	scene.refresh(model,Callable())
	check(scene.props!=drawn,"moving the pallet draws it at its new place")
	model.s.erase("hazards")
	scene.refresh(model,Callable())
	check(scene.props.get_child_count()==0,"cleared hazards are gone from the floor")
	scene.free()

## First person is stopped by a pallet, can always pass it, and is never held in it.
func past_an_item() -> void:
	var model=large_workshop()
	var walker=game.floor_3d
	var tile:=Vector2i(-1,-1)
	for y in range(1,model.site_height()-1): for x in range(1,model.site_width()-1):
		var around: Array=[Vector2i(x,y),Vector2i(x+1,y),Vector2i(x-1,y),Vector2i(x,y+1),Vector2i(x,y-1)]
		if tile.x<0 and around.all(func(cell): return walker.can_stand(cell) and model.walking_step_allowed(Vector2i(x,y),cell)): tile=Vector2i(x,y)
	check(tile.x>0,"setup: a tile with open floor around it")
	Hazards.place(model,"Left here","pallet",[tile.x,tile.y],150)
	var middle: Vector2=Scene.item_rect(Vector2(tile),Scene.tile_m(model)).get_center()
	walker.at=Vector2(middle.x,tile.y+0.45)
	for push in 100: walker.step(Vector2(0,-0.02))
	check(walker.at.y>middle.y+0.2,"a pallet stops you")
	for route in [[Vector2(-0.9,0.25),Vector2(0.02,0)],[Vector2(0.9,0.25),Vector2(-0.02,0)],[Vector2(-0.2,-0.9),Vector2(0,0.02)],[Vector2(-0.2,0.9),Vector2(0,-0.02)]]:
		walker.at=Vector2(tile)+route[0]
		for push in 90: walker.step(route[1])
		check(walker.at.distance_to(Vector2(tile)+route[0]*Vector2(-1 if route[1].x!=0.0 else 1,-1 if route[1].y!=0.0 else 1))<0.05,"there is a way past it going %s" % route[1])
	for way in [Vector2.LEFT,Vector2.DOWN]:
		walker.at=middle
		for push in 30: walker.step(way*0.02)
		check(not Scene.item_rect(Vector2(tile),Scene.tile_m(model)).has_point(walker.at),"an item put down where you stand lets you out")

func walk_page() -> void:
	var model=large_workshop()
	SafetyWalk.start(model)
	game.operations_desk.safety_management.open_walk()
	check(game.report_text.text.contains("ask the people who work there"),"the walk says that some hazards cannot be seen")
	check(not game.report_text.text.contains("the emergency route is"),"no route is explained where none is marked")
	Hazards.mark_egress(model,[[0,4]])
	game.operations_desk.safety_management.open_walk()
	check(game.report_text.text.contains("the emergency route is the strip of floor inside a painted outline"),"the walk says how the emergency route is marked")
	game.report_panel.hide()

## Every shipped case can be shown, for the start of its shift.
func every_case() -> void:
	var opened: int=0
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json") or not game.start_workplace_case(FileAccess.get_file_as_string("res://Training/"+file)).is_empty(): continue
		opened+=1
		for minute in 5: game.model.tick()
		for row in Scene.things(game.model).values(): check(Scene.records().has(row.id) and row.at.is_finite() and row.scale>0.0,"%s: %s can be drawn" % [file,row.id])
		for piece in Scene.safety_props(game.model): check(Scene.SHAPES.has(piece[0]) or Scene.records().has(piece[0]),"%s: %s is a known safety model or shape" % [file,piece[0]])
		for piece in Scene.surroundings(game.model): check(Scene.records().has(piece[0]),"%s: %s is a known model" % [file,piece[0]])
		await process_frame
	check(opened>=1,"the shipped cases open (%d)" % opened)

## The Lenses menu opens the view; its keys and buttons work; the normal floor's shortcuts stay off under it.
func screen() -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
	game.hud.lens_menu.id_pressed.emit(102)
	await process_frame
	var view=game.view_3d
	check(view!=null and view.is_visible_in_tree() and not view.showing.is_empty(),"3D model drafts opens on the library")
	view.show_library(false)
	check(view.scene.figures.size()==Scene.things(game.model).size()+1,"everything on the floor, and you, have a figure")
	var was: Vector2i=root.size
	root.size=Vector2i(2560,1600)
	for frame in 4: await process_frame
	check(view.view.size==Vector2i(2560,1600) and (view.holder.size*view.holder.scale).distance_to(view.size)<1.0,"a large window draws the 3D view with its own pixels (%s)" % view.view.size)
	root.size=was
	for frame in 4: await process_frame
	var drawer: String=game.active_drawer
	key(KEY_SPACE)
	check(game.running,"Space runs the shift from the 3D view")
	key(KEY_SPACE)
	check(not game.running,"Space pauses it again")
	for code in [KEY_B,KEY_O,KEY_P,KEY_M]: key(code)
	check(game.active_drawer==drawer and not game.build_mode,"the floor's own shortcuts wait while the 3D view covers it")
	var minute: int=int(game.model.s.minute)
	var before: Vector3=view.scene.figures["crew:0"].node.position
	for step in 30: game.model.tick()
	view._process(0.0)
	check(int(view.scene.seen[0])==minute+30,"the 3D view follows the simulation's clock")
	check(view.scene.figures.size()==Scene.things(game.model).size()+1 and before.is_finite(),"figures come and go with the simulation")
	L.select_locale("es")
	var english: Array=game.model.s.stations.filter(func(st): return game.floor_painter.station_title(st)==str(game.model.station_name(st)).to_upper()).map(func(st): return game.model.station_name(st))
	check(english.is_empty(),"machine names on the floor are Spanish in Spanish: %s" % [english])
	L.select_locale("en")
	view.show_library(true)
	check(view.picker.item_count==296,"the library offers every model")
	for id in ["m20","crew_quality","world_mill"]:
		view.picker.select(Scene.records().keys().find(id))
		view.show_model()
		view._process(0.0)
		check(view.showing.id==id and view.movement.visible==not Scene.records()[id].clips.is_empty(),"%s is shown with its own movements" % id)
	view.show_library(false)
	check(view.showing.is_empty() and view.scene.figures["station:0"].node.visible,"Back to live floor shows the workshop again")
	key(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(game.view_3d==null and not is_instance_valid(view),"Escape goes back to the normal floor")
	check(Scene._shapes.is_empty(),"closing lets go of the models")

## The same shift gives the same result with the 3D view open.
func same_result() -> void:
	var results: Array=[]
	for open in [false,true]:
		game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
		var view=View.open(game) if open else null
		for minute in 40:
			game.model.tick()
			if open: view._process(0.02)
		results.append(hash(var_to_str(game.model.s)))
		if open: view.close()
		await process_frame
	check(results[0]==results[1],"a shift watched in 3D ends the same as one that was not")
