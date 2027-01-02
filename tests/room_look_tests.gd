extends "res://tests/test_case.gd"
## #1940, ACC-6519: the floor and walls of a room and one company colour: every choice is drawn, keeps text readable,
## is saved with the site, can be undone and changes nothing else.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const SiteLook=preload("res://game/sim/site_look.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Company=preload("res://game/sim/company.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const LayoutChange=preload("res://game/sim/layout_change.gd")
const Painter=preload("res://game/render/floor_painter.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const CrewLook=preload("res://game/render/crew_look.gd")
const Scene3D=preload("res://game/render/workshop_3d_scene.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	every_choice_is_readable()
	saved_with_the_site()
	changes_nothing_else()
	await on_the_floor()
	chosen_floors_lie_on_top()
	if failures.is_empty(): print("PASS: ACC-6519 room look %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

## How high the widest flat surface of a model near the ground lies.
func floor_height(piece: Array) -> float:
	var shape: Node3D=Scene3D.make(piece[0])
	var areas: Dictionary={}
	for part in shape.find_children("*","MeshInstance3D",true,false):
		var at: Transform3D=part.transform
		var above: Node=part.get_parent()
		while above!=shape and above is Node3D:
			at=above.transform*at
			above=above.get_parent()
		at=piece[1]*shape.transform*at if part!=shape else piece[1]*at
		for index in part.mesh.get_surface_count():
			var arrays: Array=part.mesh.surface_get_arrays(index)
			if arrays[Mesh.ARRAY_INDEX]==null: continue
			for corner in range(0,arrays[Mesh.ARRAY_INDEX].size(),3):
				var points: Array=range(3).map(func(step): return at*arrays[Mesh.ARRAY_VERTEX][arrays[Mesh.ARRAY_INDEX][corner+step]])
				var across: Vector3=(points[2]-points[0]).cross(points[1]-points[0])
				if across.y>0.0 and across.normalized().y>0.99 and points[0].y<0.5:
					var height: float=snappedf(points[0].y,0.001)
					areas[height]=areas.get(height,0.0)+across.length()
	shape.free()
	return areas.keys().reduce(func(best,height): return height if areas[height]>areas[best] else best)

## ACC-6529: the model of a room has a slab of its own; a floor that was chosen lies on it, in every kind of room.
func chosen_floors_lie_on_top() -> void:
	var model=Model.new()
	set_cash(model,60000)
	Placement.place(model,"r10",Vector2i(4,0))
	for kind in Scene3D.ROOM_FLOORS:
		model.s.site.rooms[0].kind=kind
		for finish in PlannerRooms.FINISHES.floor:
			model.s.site.rooms[0].look={"floor":finish}
			var pieces: Array=Scene3D.surroundings(model)
			var room: Array=pieces.filter(func(piece): return piece[0]==kind)
			var tiles: Array=pieces.filter(func(piece): return piece[0]=="kit_floor_"+PlannerRooms.FINISHES.floor[finish].model)
			check(room.size()==1 and tiles.size()>0,"%s stands with its floor" % kind)
			if room.is_empty() or tiles.is_empty(): continue
			var gap: float=floor_height(tiles[0])-floor_height(room[0])
			check(gap>0.003 and gap<0.05,"%s in %s lies on the slab: %.3f m" % [finish,kind,gap])
	Scene3D.unload()

func luminance(color: Color) -> float:
	var channel=func(value: float): return value/12.92 if value<=0.03928 else pow((value+0.055)/1.055,2.4)
	return 0.2126*channel.call(color.r)+0.7152*channel.call(color.g)+0.0722*channel.call(color.b)

func contrast(a: Color, b: Color) -> float:
	return (maxf(luminance(a),luminance(b))+0.05)/(minf(luminance(a),luminance(b))+0.05)

func bay() -> Model:
	var model=Model.new()
	set_cash(model,60000)
	check(Placement.place(model,"r10",Vector2i(4,0)).begins_with("Placed"),"a room is placed")
	return model

func average(art: String) -> Color:
	var image: Image=FloorArt.texture(art).get_image()
	if image.is_compressed(): image.decompress()
	var sum:=Vector3.ZERO
	var count: int=0
	for y in image.get_height():
		for x in image.get_width():
			var pixel: Color=image.get_pixel(x,y)
			if pixel.a<0.95: continue
			sum+=Vector3(pixel.r,pixel.g,pixel.b)
			count+=1
	sum/=maxi(1,count)
	return Color(sum.x,sum.y,sum.z)

func every_choice_is_readable() -> void:
	check(PlannerRooms.FINISHES.floor.size()>=4 and PlannerRooms.FINISHES.wall.size()>=4,"a small set of floors and walls")
	for id in PlannerRooms.FINISHES.floor:
		var finish: Dictionary=PlannerRooms.FINISHES.floor[id]
		var tone: Color=average(finish.art)
		check(contrast(Painter.LABEL_INK,tone)>=4.5,"%s keeps ink at 4.5:1 (%.1f on %s)" % [id,contrast(Painter.LABEL_INK,tone),tone.to_html(false)])
		check(Vector3(tone.r-finish.colour.r,tone.g-finish.colour.g,tone.b-finish.colour.b).length()<0.12,"the swatch of %s shows what it is: %s and %s" % [id,finish.colour.to_html(false),tone.to_html(false)])
		check(not Scene3D.records().get("kit_floor_"+finish.model,{}).is_empty(),"%s has a 3D floor" % id)
	for id in PlannerRooms.FINISHES.wall:
		for shade in [0.0,0.08]: check(contrast(Painter.LABEL_INK,PlannerRooms.FINISHES.wall[id].colour.darkened(shade))>=4.5,"ink on a %s wall" % id)
	for sign in Company.SIGNS:
		check(contrast(Company.SIGN_TEXT,sign[1])>=4.5,"the words of a %s sign keep 4.5:1" % sign[0])
		var worker: Dictionary=Model.new().s.workers[0]
		var torso: Array=CrewLook.shapes(worker,"stand",{"cloth":sign[1]}).filter(func(shape): return shape.get("part")=="torso")
		check(torso.size()==1 and torso[0].color==sign[1],"clothing in %s" % sign[0])

func saved_with_the_site() -> void:
	var model=bay()
	var room: Dictionary=model.s.site.rooms[0]
	var cash: float=model.s.cash
	check(SiteLook.set_room(model,room,"floor","tile") and SiteLook.set_room(model,room,"wall","sage") and SiteLook.set_colour(model,2),"a floor, a wall and a colour are chosen")
	check(not SiteLook.set_room(model,room,"floor","marble") and not SiteLook.set_room(model,room,"roof","tile") and not SiteLook.set_colour(model,99),"what does not exist is refused")
	check(is_equal_approx(model.s.cash,cash),"it is free")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(saved) and saved.site.rooms[0].look=={"floor":"tile","wall":"sage"} and Company.colour_of(saved)==Company.SIGNS[2][1],"the look is saved with the site: "+Save.problem(saved))
	check(Layout.SITE_FIELDS.has("look"),"and with a layout")
	for broken in [[{"colour":9}],[{"colour":"red"}],[{}],[{"floor":"marble"}]]:
		var copy: Dictionary=saved.duplicate(true)
		if broken[0].has("floor"): copy.site.rooms[0].look=broken[0]
		else: copy.site.look=broken[0]
		check(not Save.check_state(copy),"a broken look is refused: "+str(broken))
	for step in 3: Placement.undo(model)
	check(not model.s.site.rooms[0].has("look") and not model.s.site.has("look") and not Company.chosen(model.s),"undo takes each choice back")
	Placement.undo(model)
	check(model.s.get("site_items",[]).is_empty(),"and then the room that was built before")
	# An old save with a named company keeps its sign colour until another is chosen.
	var old=Model.new()
	old.s.business={"company":"Hale","sign":3}
	check(Company.colour_of(old.s)==Company.SIGNS[3][1] and not Company.chosen(old.s),"an old sign keeps its colour")
	check(LayoutChange.plain({"rooms":[{"name":"Bay","look":{"wall":"sage"}}]},"rooms")==LayoutChange.plain({"rooms":[{"name":"Bay"}]},"rooms"),"paint closes no floor in a change plan")

func changes_nothing_else() -> void:
	var plain=bay()
	var painted=plain.copy_model()
	SiteLook.set_room(painted,painted.s.site.rooms[0],"floor","carpet")
	SiteLook.set_colour(painted,1)
	for minute in 180:
		plain.tick()
		painted.tick()
	painted.s.site.rooms[0].erase("look")
	painted.s.site.erase("look")
	check(JSON.stringify(plain.s)==JSON.stringify(painted.s),"three hours with and without the look are the same")

func settle() -> void:
	for frame in 3: await process_frame

func pick(box: Node, caption: String, index: int) -> void:
	var list: Array=box.find_children("*","OptionButton",true,false).filter(func(one): return one.accessibility_name==L.t(caption))
	check(list.size()==1,"the picker is there: "+caption)
	if list.is_empty(): return
	list[0].select(index)
	list[0].item_selected.emit(index)

func on_the_floor() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	set_cash(game.model,60000)
	Placement.place(game.model,"r10",Vector2i(4,0))
	game.set_build_mode(true)
	L.select_locale("es")
	game.placement_tool.open_room_works(int(game.model.s.site_items[0].uid))
	await settle()
	var dialog: Node=game.find_children("RoomWorksDialog","AcceptDialog",true,false)[0]
	check(dialog.find_children("*","Label",true,false).any(func(label): return label.text=="Suelo de la sala"),"the pickers are in Spanish")
	pick(dialog,"Floor of the room",2)
	pick(dialog,"Walls of the room",3)
	var colours: OptionButton=dialog.find_children("*","OptionButton",true,false).filter(func(one): return one.accessibility_name==L.t("Company colour: signs, vehicles and clothing"))[0]
	check(colours.selected==0 and colours.text=="Sin color de empresa","with nothing chosen the picker says so: "+colours.text)
	pick(dialog,"Company colour: signs, vehicles and clothing",1)
	check(Company.chosen(game.model.s) and Company.colour_of(game.model.s)==Company.SIGNS[0][1],"the first colour can be chosen")
	pick(dialog,"Company colour: signs, vehicles and clothing",0)
	check(not Company.chosen(game.model.s) and not game.model.s.site.has("look"),"and taken back")
	pick(dialog,"Company colour: signs, vehicles and clothing",5)
	L.select_locale("en")
	dialog.queue_free()
	check(game.model.s.site.rooms[0].look=={"floor":"tile","wall":"sky"} and Company.colour_of(game.model.s)==Company.SIGNS[4][1],"the dialog sets all three: "+str(game.model.s.site))
	var walls: Array=WallView.new().segments(game.model).filter(func(wall): return wall.kind=="room")
	check(not walls.is_empty() and walls.all(func(wall): return wall.paint==PlannerRooms.FINISHES.wall.sky.colour),"the walls are painted")
	check(Scene3D.walls(game.model).any(func(wall): return wall[5]==PlannerRooms.FINISHES.wall.sky.colour) and Scene3D.surroundings(game.model).any(func(piece): return piece[0]=="kit_floor_tile"),"on the 3D floor too")
	var tiles: Array=Scene3D.surroundings(game.model).filter(func(piece): return piece[0]=="kit_floor_tile")
	check(not tiles.is_empty() and tiles.all(func(piece): return piece.size()==3 and piece[2]=="blue"),"and Blue tiles get blue paint there")
	var tile: Node3D=Scene3D.make("kit_floor_tile")
	var mesh: Mesh=tile.find_children("*","MeshInstance3D",true,false)[0].mesh
	tile.free()
	var tone: Color=mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR][0].srgb_to_linear()*Scene3D.BLUE_TILES
	check(tone.b>tone.r*1.5 and tone.b>tone.g,"which makes them blue: %s" % tone)
	check(Scene3D.things(game.model)["crew:0"].get("company")==Company.SIGNS[4][1],"with the clothing")
	check(game.floor_painter.crew_cloth()=={"cloth":Company.SIGNS[4][1]},"and on the drawn floor")
	game.queue_redraw()
	await settle()
	check(not game.floor_painter.dock_signs.is_empty() and game.floor_painter.dock_signs.all(func(sign): return sign[4]==Company.SIGN_TEXT),"every sign has light words on the company colour")
	game.shell.open_display_settings()
	pick(game.shell.menu_box,"Company colour: signs, vehicles and clothing",0)
	check(not Company.chosen(game.model.s),"the settings take it back too")
	pick(game.shell.menu_box,"Company colour: signs, vehicles and clothing",3)
	check(Company.colour_of(game.model.s)==Company.SIGNS[2][1],"and choose one")
	game.queue_free()
	await settle()
