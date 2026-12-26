extends "res://tests/test_case.gd"
## Real-scale machine art, per-machine prices and catalogue card layout.

const Model=preload("res://game/sim/simulation.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const Templates=preload("res://game/sim/planner_equipment_templates.gd")
const Save=preload("res://game/sim/save_validation.gd")

func run() -> void:
	every_machine_has_art()
	placement_geometry()
	prices_are_per_machine()
	await catalogue_cards_fit()
	if failures.is_empty():
		print("PASS: 80 real-scale machine sprites, footprint placement and mirroring, per-machine prices charged, refunded and validated, and catalogue cards that keep their price chips inside the card.")
	quit(1 if not failures.is_empty() else 0)

func every_machine_has_art() -> void:
	var sprites: Dictionary=MachineArt.meta().get("machines",{})
	check(sprites.size()==80,"80 sprite records")
	for machine in Catalogue.machines():
		var record: Dictionary=sprites.get(machine.id,{})
		check(not record.is_empty() and record.footprint==machine.footprint,"%s sprite matches its footprint" % machine.name)
		check(MachineArt.texture(str(machine.id))!=null,"%s sprite texture loads" % machine.name)
		check(top_is_attached(MachineArt.texture(str(machine.id)).get_image()),"%s (%s): the warning tower stands on the machine" % [machine.name,machine.id])
	for kind in Model.TYPES.size():
		check(not MachineArt.machine_id({"kind":kind}).is_empty(),"stage %s has default art" % Model.TYPES[kind])
	# G-157: the food, moulding and test shops do not look like the metal shop.
	for name in MachineArt.LOOKS:
		var look: String=MachineArt.machine_id({"kind":0,"name":name})
		check(MachineArt.meta().machines.has(look) and look!=MachineArt.machine_id({"kind":0}),"%s has a picture of its own" % name)
	check(MachineArt.machine_id({"kind":0,"name":"Fibre laser cutter"})==Catalogue.machines(0).filter(func(m): return m.name=="Fibre laser cutter")[0].id,"named stations use their own catalogue art")

## #62: follows solid pixels down from the highest one; a tower in mid-air is a small island.
func top_is_attached(image: Image) -> bool:
	if image.is_compressed(): image.decompress()
	var open: Array[Vector2i]=[]
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).a>0.6:
				open=[Vector2i(x,y)]
				break
		if not open.is_empty(): break
	var seen: Dictionary={open[0]:true}
	while not open.is_empty() and seen.size()<900:
		var at: Vector2i=open.pop_back()
		for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next: Vector2i=at+step
			if seen.has(next) or not Rect2i(Vector2i.ZERO,image.get_size()).has_point(next) or image.get_pixelv(next).a<=0.6: continue
			seen[next]=true
			open.append(next)
	return seen.size()>=900

func placement_geometry() -> void:
	var laser: Dictionary={"footprint":[5,2]}
	var corners: Array=[Vector2(100,50),Vector2(255,127.5),Vector2(193,158.5),Vector2(38,81)]
	var along_x: Dictionary=MachineArt.placement(laser,corners,Vector2i(5,2),1.0)
	check(along_x.top==Vector2(100,50) and not along_x.mirror and is_equal_approx(along_x.scale,0.5),"length along x: top corner, no mirror, half-scale sprites")
	var along_y: Dictionary=MachineArt.placement(laser,corners,Vector2i(2,5),2.0)
	check(along_y.mirror and is_equal_approx(along_y.scale,1.0),"rotated footprint mirrors the sprite and follows zoom")
	var small: Dictionary=MachineArt.placement(laser,corners,Vector2i(1,1),1.0)
	check(small.scale<0.5,"a smaller footprint shrinks the sprite to fit")

func prices_are_per_machine() -> void:
	var all: Array=Templates.all_process()
	var saw: Array=all.filter(func(spec): return spec[0]=="Horizontal band saw")[0]
	var boring: Array=all.filter(func(spec): return spec[0]=="Boring mill")[0]
	check(saw.size()==9 and saw[8]==1050 and boring[8]==23750,"catalogue prices are a quarter of the reference cost (band saw $1,050, boring mill $23,750)")
	check(saw[8]!=Model.PRICES[0],"machines no longer share one stage price")
	var model=Model.new()
	var cash: float=model.s.cash
	check(model.place(0,Vector2i(5,5),-1,0,false,Vector2i(2,1),saw[8]).begins_with("Layout updated"),"place a band saw at its own price")
	var station: Dictionary=model.s.stations.back()
	check(is_equal_approx(model.s.cash,cash-1050) and station.cost==1050,"charged and recorded $1,050")
	check(Save.check_state(model.s),"priced station validates")
	var bad: Dictionary=model.s.duplicate(true); bad.stations.back().cost=0
	check(not Save.check_state(bad),"zero station price rejected")
	var before: float=model.s.cash
	model.dismantle_station(model.s.stations.size()-1)
	check(is_equal_approx(model.s.cash,before+420),"dismantling refunds 40% of what was paid")
	var legacy=Model.new(); var legacy_cash: float=legacy.s.cash
	legacy.place(1,Vector2i(5,5))
	check(is_equal_approx(legacy.s.cash,legacy_cash-Model.PRICES[1]) and not legacy.s.stations.back().has("cost"),"plain stage placement keeps the stage price")

func catalogue_cards_fit() -> void:
	root.size=Vector2i(800,600)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.open_build_catalogue()
	for i in 3: await process_frame
	var screen=game.build_catalogue
	check(screen.visible and not screen.cards.is_empty(),"catalogue screen shows cards")
	for card in screen.cards:
		var tags: Control=card.find_child("Tags",true,false)
		var does: Control=card.find_child("Does",true,false)
		if tags==null or does==null: continue
		var box: Rect2=card.get_global_rect().grow(0.5)
		check(box.encloses(tags.get_global_rect()),"price chips stay inside the card: "+str(card.get("tooltip_text")))
		check(does.get_global_rect().end.y<=tags.get_global_rect().position.y+0.5,"description ends above the chips")
	var place_text: String=screen.place_button.text
	check(place_text.begins_with("Place · $") and not place_text.ends_with("$1,800"),"Place shows the selected machine's own price: "+place_text)
	game.queue_free()
	await process_frame
