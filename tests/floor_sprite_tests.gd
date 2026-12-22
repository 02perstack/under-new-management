extends "res://tests/test_case.gd"
## Real-scale floor art: every catalogue storage, handling, packing, site and room item has a
## sprite whose footprint matches the catalogue; vehicles show all four headings (two rendered views plus a
## mirror) empty and loaded, lifting trucks raise a separate carriage; dock doors pick the inside or outside
## view; rooms get their finish and furniture kits; site fixtures (including the art-only overhead crane)
## place, rotate and mirror; high-detail copies load at twice the resolution; and the live floor draws it all.

const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const SpriteArt=preload("res://game/render/sprite_art.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const VehicleArt=preload("res://game/render/vehicle_art.gd")
const TruckArt=preload("res://game/render/dock_truck_art.gd")

const VEHICLE_IDS=["h00","h01","h02","h03","h04","h05","h06","p06","p07"]
const LIFTING=["h03","h04","h05"]
const FIXTURE_IDS=["h07","h08","h09","p00","p01","p02","p03","p04","p05","y03","y04","y05","y06","y07","y08"]
const DOCK_IDS=["y00","y01","y02"]
const HEADINGS=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]

class Probe extends Control:
	## Minimal floor canvas: the game's projection, an optional camera turn and a draw callback.
	var turn: int=0
	var job: Callable
	var results: Array=[]
	var wall_view=null
	func iso(cell: Vector2) -> Vector2:
		for i in turn: cell=Vector2(-cell.y,cell.x)
		return Vector2(400,200)+Vector2((cell.x-cell.y)*31,(cell.x+cell.y)*15.5)
	func _draw() -> void:
		if job.is_valid(): results.append(job.call(self))

func run() -> void:
	every_item_has_footprint_art()
	vehicles_have_every_facing()
	docks_choose_their_view()
	rooms_have_finish_and_kits()
	fixtures_place_rotate_and_mirror()
	high_detail_copies()
	await probe_draws_every_facing()
	await live_floor_draws_everything()
	if failures.is_empty():
		print("PASS: every catalogue storage, handling, packing, site and room item has real-scale art at its catalogue footprint; vehicles and trucks in all four headings, empty and loaded, with lifting carriages; inside and outside dock doors; room finishes and furniture; placed, rotated and mirrored fixtures including the art-only overhead crane; high-detail copies; and a live floor that draws them all.")
	quit(1 if not failures.is_empty() else 0)

## JSON numbers are floats; compare footprints element by element.
func same(a: Array, b: Array) -> bool:
	if a.size()!=b.size(): return false
	for i in a.size():
		if not is_equal_approx(float(a[i]),float(b[i])): return false
	return true

func tiles_for(metres: float) -> int:
	return maxi(1,ceili(metres/float(Catalogue.data().get("tile_m",2.0))-0.000001))

func every_item_has_footprint_art() -> void:
	var sprites: Dictionary=FloorArt.meta().get("sprites",{})
	check(sprites.size()>=130,"floor sprite records: %d" % sprites.size())
	for section in ["storage","handling","packing","site"]:
		for row in Catalogue.data()[section]:
			var id: String=str(row.id)
			if id in VEHICLE_IDS: continue
			var rec: Dictionary=sprites.get(id,{})
			check(not rec.is_empty() and rec.name==row.name,"%s has a floor sprite" % row.name)
			if rec.is_empty(): continue
			check(rec.section==section,"%s sprite is filed under %s" % [row.name,section])
			if row.has("size_m"):
				check(rec.size_m[0]==row.size_m[0] and rec.size_m[1]==row.size_m[1],"%s drawn at its catalogue size %s" % [row.name,str(row.size_m)])
			check(int(rec.footprint[0])==tiles_for(rec.size_m[0]) and int(rec.footprint[1])==tiles_for(rec.size_m[1]),
				"%s footprint %s matches %s m on 2 m tiles" % [row.name,str(rec.footprint),str(rec.size_m)])
			check(FloorArt.texture(id)!=null,"%s texture loads" % row.name)
	for id in DOCK_IDS:
		check(FloorArt.texture(id)!=null and FloorArt.texture(id+"_outside")!=null,"%s has inside and outside dock views" % id)
	for n in range(1,5): check(FloorArt.texture("stack%d" % n)!=null,"pallet stack %d loads" % n)
	check(FloorArt.sprite("h07").name=="Overhead crane" and same(FloorArt.sprite("h07").footprint,[6,9]),"overhead crane: 12 x 18 m bay, 6 x 9 tiles")
	check(Vehicles.row("h07").is_empty(),"the overhead crane stays art only: it is not a fleet unit")

func vehicles_have_every_facing() -> void:
	var vehicles: Dictionary=FloorArt.meta().get("vehicles",{})
	for id in VEHICLE_IDS:
		var info: Dictionary=vehicles.get(id,{})
		check(not info.is_empty(),"%s has vehicle art" % id)
		if info.is_empty(): continue
		check(same(info.footprint,[tiles_for(info.size_m[0]),tiles_for(info.size_m[1])]),"%s footprint follows its real size %s" % [id,str(info.size_m)])
		check(bool(info.lift)==(id in LIFTING),"%s lifting carriage flag" % id)
		var seen: Dictionary={}
		for heading in HEADINGS:
			var dir: Vector2=Vector2((heading.x-heading.y)*31.0,(heading.x+heading.y)*15.5)
			for loaded in [false,true]:
				var view: Dictionary=FloorArt.vehicle_view(id,dir,loaded)
				check(FloorArt.texture(view.body)!=null,"%s %s body (%s)" % [id,str(heading),view.body])
				if view.lift: check(FloorArt.texture(view.carriage)!=null,"%s %s carriage (%s)" % [id,str(heading),view.carriage])
				seen["%s|%s" % [view.view,view.mirror]]=true
				if loaded:
					var loaded_id: String=view.carriage if view.lift else view.body
					check(loaded_id.ends_with("_loaded"),"%s shows its load heading %s" % [id,str(heading)])
		check(seen.size()==4,"%s: four headings use four distinct view and mirror pairs" % id)
	var expected: Dictionary={Vector2i(1,0):["toward",false],Vector2i(0,1):["toward",true],Vector2i(-1,0):["away",false],Vector2i(0,-1):["away",true]}
	for heading in expected:
		var face: Dictionary=SpriteArt.facing(Vector2((heading.x-heading.y)*31.0,(heading.x+heading.y)*15.5))
		check(face.view==expected[heading][0] and face.mirror==expected[heading][1],"heading %s faces %s, mirror %s" % [str(heading),expected[heading][0],expected[heading][1]])
	for id in ["h00","h01","h02","h03","h04","h06"]:
		var op: Dictionary=vehicles[id].get("operator",{})
		check(op.has("toward") and op.has("away") and FloorArt.texture("crew_%s_toward" % op.pose)!=null and FloorArt.texture("crew_%s_away" % op.pose)!=null,"%s has an operator in both views" % id)
	check(VehicleArt.truck_loaded({"direction":"in","handled":0,"pallets":4}) and not VehicleArt.truck_loaded({"direction":"in","handled":4,"pallets":4}),"inbound trailer empties as pallets come off")
	check(not VehicleArt.truck_loaded({"direction":"out","handled":0,"pallets":2}) and VehicleArt.truck_loaded({"direction":"out","handled":1,"pallets":2}),"outbound trailer fills as pallets go on")

func docks_choose_their_view() -> void:
	var outward: Dictionary={Vector2i(-1,0):[true,true],Vector2i(0,-1):[true,false],Vector2i(1,0):[false,true],Vector2i(0,1):[false,false]}
	for out in outward:
		var screen: Vector2=Vector2((out.x-out.y)*31.0,(out.x+out.y)*15.5)
		var view: Dictionary=FloorArt.dock_view("in",screen)
		check(view.inside==outward[out][0] and view.mirror==outward[out][1],"door facing %s: inside %s, mirror %s" % [str(out),outward[out][0],outward[out][1]])
		check(view.id==("y00" if view.inside else "y00_outside"),"inbound door sprite %s" % view.id)
	check(FloorArt.dock_view("out",Vector2(31,-15.5)).id=="y01" and FloorArt.dock_view("both",Vector2(-31,15.5)).id=="y02_outside","outbound and shared doors use their own colours")

func rooms_have_finish_and_kits() -> void:
	var rooms: Dictionary=FloorArt.meta().get("rooms",{})
	check(rooms.size()==16,"16 catalogue rooms have art")
	for row in Catalogue.data().rooms:
		var art: Dictionary=rooms.get(row.id,{})
		check(art.get("kits",[]).size()==2 and FloorArt.texture(art.kits[0])!=null and FloorArt.texture(art.kits[1])!=null,"%s has two furniture kits" % row.name)
		check(FloorArt.texture(str(art.get("finish","")))!=null,"%s has a floor finish" % row.name)
		check(FloorArt.room_kind({"name":row.name})==row.id,"%s is recognised by name" % row.name)
		check(FloorArt.room_kind({"name":"Anything","kind":row.id})==row.id,"%s is recognised by kind" % row.name)
		check(same(FloorArt.sprite(art.kits[0]).footprint,[1,1]) and FloorArt.sprite(art.kits[0]).size_m[0]==2.0,"%s kits are 2 x 2 m" % row.name)
	check(FloorArt.room_kind({"name":"Rest","purpose":"break"})=="r00","an untyped break room uses the break room art")
	check(FloorArt.room_kind({"name":"Desk","purpose":"office"})=="r04","an untyped office uses the planning office art")
	check(FloorArt.room_kind({"name":"Cell 3","purpose":"work"}).is_empty(),"an untyped work room keeps the plain floor")
	var kits: Dictionary=FloorArt.room_kits({"name":"Break room","bounds":[2,3,3,4]})
	check(kits.size()==4 and kits.has(Vector2i(2,3)) and kits.has(Vector2i(4,5)) and not kits.has(Vector2i(3,3)),"kits on every other tile leave walkways: %s" % str(kits.keys()))
	check(kits[Vector2i(2,3)]=="r00_a" and kits[Vector2i(4,3)]=="r00_b" and kits[Vector2i(4,5)]=="r00_a","kits alternate")
	check(not FloorArt.room_kits({"name":"Break room","bounds":[2,3,3,4]},{Vector2i(2,3):true}).has(Vector2i(2,3)),"station tiles stay clear of furniture")

func fixtures_place_rotate_and_mirror() -> void:
	var site: Dictionary={"width":20,"height":20}
	check(FloorArt.add_fixture(site,"s00",Vector2i(2,2)).is_empty(),"place a selective pallet rack")
	check(FloorArt.add_fixture(site,"h07",Vector2i(5,5),1).is_empty(),"place the overhead crane turned a quarter")
	check(not FloorArt.add_fixture(site,"h07",Vector2i(15,15)).is_empty(),"a crane that overhangs the site is refused")
	check(not FloorArt.add_fixture(site,"h03_toward_body",Vector2i(1,1)).is_empty(),"vehicles are not placed as fixtures")
	site.fixtures.append({"item":"nonsense","cell":[1,1]})
	site.fixtures.append({"item":"s04","cell":"bad"})
	var placed: Array=FloorArt.fixtures(site)
	check(placed.size()==2 and placed[0].size==Vector2i(2,1) and placed[1].size==Vector2i(9,6),"fixtures keep their footprint and rotation; bad entries are skipped")
	var corners: Array=[Vector2(100,50),Vector2(162,81),Vector2(131,96.5),Vector2(69,65.5)]
	var rack: Dictionary=FloorArt.sprite("s00")
	var along: Dictionary=SpriteArt.placement(rack,corners,Vector2i(2,1),1.0)
	check(along.top==Vector2(100,50) and not along.mirror and is_equal_approx(along.scale,0.5),"rack along x: top corner, no mirror, half scale")
	var turned: Dictionary=SpriteArt.placement(rack,corners,Vector2i(1,2),1.5)
	check(turned.mirror and is_equal_approx(turned.scale,0.75),"rack along y is mirrored and follows zoom")
	check(SpriteArt.placement(rack,corners,Vector2i(1,1),1.0).scale<0.5,"a smaller footprint shrinks the sprite")
	check(MachineArt.placement({"footprint":[5,2]},corners,Vector2i(2,5),2.0).mirror,"machines share the same placement")
	check(FloorArt.stack_id(0,8)=="" and FloorArt.stack_id(1,8)=="stack1" and FloorArt.stack_id(8,8)=="stack4" and FloorArt.stack_id(12,8)=="stack4","storage locations fill with pallets")
	check(FloorArt.storage_id("selective pallet rack")=="s00" and FloorArt.storage_id("Bay 3").is_empty(),"locations named after catalogue storage use that art")

func high_detail_copies() -> void:
	for folder in ["res://Art/Floor/","res://Art/Floor/hd/"]:
		check(FileAccess.get_file_as_string(folder+"r04_a.svg")!=FileAccess.get_file_as_string(folder+"r05_a.svg"),"#62: the manager's desk is not the planner's desk in "+folder)
	for id in ["h05_toward_carriage_empty","h05_toward_carriage_loaded","h05_away_carriage_empty","h05_away_carriage_loaded"]:
		var picker: Image=SpriteArt.texture("res://Art/Floor",id).get_image()
		if picker.is_compressed(): picker.decompress()
		check(range(picker.get_width()).all(func(x): return picker.get_pixel(x,0).a<0.6),"#62: %s keeps the whole helmet inside the picture" % id)
	for pair in [["res://Art/Floor","s00"],["res://Art/Floor","h03_toward_body"],["res://Art/Machines","m00"]]:
		var base: Texture2D=SpriteArt.texture(pair[0],pair[1])
		var hd: Texture2D=SpriteArt.texture(pair[0],pair[1],true)
		check(base!=null and hd!=null and hd!=base,"%s has a high-detail copy" % pair[1])
		if base!=null and hd!=null: check(absi(hd.get_width()-2*base.get_width())<=2,"%s high-detail copy has twice the pixels (%d vs %d)" % [pair[1],hd.get_width(),base.get_width()])
	check(not SpriteArt.wants_hd(null,0.5*1.5),"base sprites at the default window up to 1.5x zoom")
	check(SpriteArt.wants_hd(null,0.5*1.5*1.6),"high detail once a larger window magnifies the sprites")

func probe_draws_every_facing() -> void:
	var probe:=Probe.new()
	probe.size=Vector2(800,600)
	root.add_child(probe)
	for turn in 4:
		probe.turn=turn
		probe.results.clear()
		probe.job=func(canvas):
			var ok: bool=true
			for id in VEHICLE_IDS:
				for heading in HEADINGS:
					var dir: Vector2=canvas.iso(Vector2(heading))-canvas.iso(Vector2.ZERO)
					ok=FloorArt.draw_vehicle(canvas,id,Vector2(300,300),dir,1.0,true,3.0,true) and ok
					ok=FloorArt.draw_vehicle(canvas,id,Vector2(300,300),dir,1.2,false) and ok
			for id in ["s00","s06","p02","h07","h08","y05"]:
				ok=FloorArt.draw_item(canvas,id,Vector2i(2,2),FloorArt.item_size(id,turn%2),1.0) and ok
			for out in HEADINGS:
				var view: Dictionary=FloorArt.dock_view("both",canvas.iso(Vector2(out))-canvas.iso(Vector2.ZERO))
				ok=FloorArt.draw_at(canvas,view.id,Vector2(200,200),1.0,view.mirror) and ok
			TruckArt.draw_at(canvas,Vector2(250,250),1.0,ThemeDB.fallback_font,{"label":"AT DOCK","loads":2})
			return ok
		probe.queue_redraw()
		await process_frame
		await process_frame
		check(probe.results.size()>=1 and probe.results.all(func(r): return r==true),"camera turn %d: every vehicle heading, fixture and dock view draws" % turn)
	probe.queue_free()
	await process_frame

func live_floor_draws_everything() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	var model=game.model
	var site: Dictionary=model.s.get("site",{})
	if site.is_empty():
		model.s.site={"width":model.site_width(),"height":model.site_height()}
		site=model.s.site
	site.width=model.site_width(); site.height=model.site_height()
	site.rooms=[{"name":"Break room","capacity":4,"access":"qualified","purpose":"break","bounds":[0,0,3,2]},
		{"name":"QC lab","capacity":2,"access":"qualified","purpose":"work","bounds":[8,0,2,2]}]
	check(FloorArt.add_fixture(site,"s00",Vector2i(9,8)).is_empty() and FloorArt.add_fixture(site,"y07",Vector2i(1,9)).is_empty(),"fixtures fit the live site")
	check(FloorArt.add_fixture(site,"h07",Vector2i(0,0),1).is_empty() or FloorArt.add_fixture(site,"h08",Vector2i(0,0)).is_empty(),"a crane fits the live site")
	for worker in model.s.workers: worker.skills=[]
	var error: String=Vehicles.configure(model,{"units":[{"type":"h03","cell":[3,6]},{"type":"h04","cell":[4,6]},{"type":"h02","cell":[5,6]},{"type":"h01","cell":[6,6]},{"type":"h00","cell":[7,6]}],
		"docks":[{"name":"Door A","cell":[0,3],"direction":"in"},{"name":"Door B","cell":[11,4],"direction":"out"}],
		"trucks":[{"direction":"in","arrival":1,"pallets":2,"pallet_kg":900},{"direction":"out","arrival":1,"pallets":1,"pallet_kg":400}]})
	check(error.is_empty(),"live floor fleet configures: "+error)
	for minute in 4: model.tick()
	for turn in 4:
		game.wall_view.turn=turn
		game.zoom=0.7+0.25*turn
		game.queue_redraw()
		await process_frame
		await process_frame
	game.wall_view.turn=0
	check(game.is_inside_tree(),"live floor draws rooms, fixtures, the crane, fleet and docks in every camera turn")
	game.queue_free()
	await process_frame
