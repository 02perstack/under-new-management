extends "res://tests/test_case.gd"
## ACC-1303 (#14): removing a machine is previewed, the commit matches it, undo restores floor and cash, a stale preview is
## revalidated and records that name machines by position block removal.
## ACC-1304 (#17): two machines with the same footprint but different service access give different findings.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const CatalogueUi=preload("res://game/ui/build_catalogue_ui.gd")

func run() -> void:
	removal()
	access()
	await button()
	if failures.is_empty(): print("PASS: removal preview, undo and access findings.")
	quit(0 if failures.is_empty() else 1)

func removal() -> void:
	var model=Model.new()
	var opening: Dictionary=model.s.duplicate(true)
	var preview: Dictionary=Placement.removal_preview(model,0)
	check(model.s==opening,"ACC-1303 previewing changes nothing")
	check(preview.ok and preview.cells==model.station_cells(model.s.stations[0]) and preview.credit>0 and preview.remaining==0,"ACC-1303 footprint, credit and lost capacity are shown: "+Placement.removal_text(preview))
	var cash: float=model.s.cash
	check(model.dismantle_station(0).begins_with("Dismantled") and roundi(model.s.cash-cash)==preview.credit,"ACC-1303 the commit pays the previewed credit")
	check(model.undo_layout()=="Layout change undone." and model.s.stations==opening.stations and model.s.cash==cash,"ACC-1303 one undo restores machines and cash")
	# Stale: the machine takes work after the preview; the commit revalidates.
	var stale: Dictionary=Placement.removal_preview(model,0)
	model.s.stations[0].busy=0
	var before: Dictionary=model.s.duplicate(true)
	check(stale.ok and not model.dismantle_station(0).begins_with("Dismantled") and model.s==before,"ACC-1303 a stale preview is refused and nothing changes")
	check(not Placement.removal_preview(model,0).ok,"ACC-1303 the next preview says why")
	model.s.stations[0].busy=-1
	model.s.hazards={"areas":[{"id":1,"station":1,"kind":"noise"}]}
	before=model.s.duplicate(true)
	check(model.dismantle_station(0).contains("by position") and model.s==before,"ACC-1303 a record on a later machine blocks removal instead of pointing at the wrong one")

func access() -> void:
	var one: Dictionary=Catalogue.machines().filter(func(m): return m.name=="Horizontal band saw").front()
	var two: Dictionary=Catalogue.machines().filter(func(m): return m.name=="Hydraulic guillotine").front()
	check(one.footprint==two.footprint and int(one.stage)==int(two.stage),"ACC-1304 the pair shares footprint and stage")
	var dims=Vector2i(int(one.footprint[0]),int(one.footprint[1]))
	for rotation in 4:
		var model=Model.new()
		model.s.stations=[]
		model.s.workers=[]
		model.s.jobs=[]
		# A room one tile wider than the machine on every side: one clear tile exists, two never do.
		var size: Vector2i=model.footprint_size({"footprint":[dims.x,dims.y],"rotation":rotation})
		var rows: Array=[]
		for y in size.y+2: rows.append(".".repeat(size.x+2))
		model.s.site={"width":size.x+2,"height":size.y+2,"mask":rows,"receiving":[0,0]}
		var cash: float=model.s.cash
		var a: Dictionary=Placement.machine_preview(model,int(one.stage),Vector2i.ONE,rotation,dims,-1,-1,one.name)
		var b: Dictionary=Placement.machine_preview(model,int(two.stage),Vector2i.ONE,rotation,dims,-1,-1,two.name)
		check(a.checks.service.ok and not b.checks.service.ok and b.checks.service.reason.contains("2 clear tiles") and a.checks.body.ok and b.checks.body.ok,
			"ACC-1304 rotation %d: the same body fits, only one keeps its access: %s" % [rotation,b.checks.service.reason])
		check(model.s.stations.is_empty() and model.s.cash==cash,"ACC-1304 previews leave floor and cash")
	var table: String=CatalogueUi.compare_text([one.id,two.id],Model.new())
	check(table.contains("2 clear tile(s)") and table.contains("bottleneck"),"ACC-1304 the comparison names access and whether speed pays: "+table)

func button() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.selected_station=0
	game.station_dismantle_button.focus_entered.emit()
	check(game.station_dismantle_button.tooltip_text.begins_with("Removing"),"ACC-1303 focusing Dismantle shows the preview: "+game.station_dismantle_button.tooltip_text)
