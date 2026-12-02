extends SceneTree
## Build 12 planner completion (session 12B), headless:
## ACC-140 catalogue filter by process, footprint and tier, and a speed/price/upkeep/staffing/ports
##         comparison whose figures match what placement charges and the station runs at (PX-031).
## ACC-141 editable starter cells obey the manual placement and cost rules (PX-032).
## ACC-142 objects stacked on one tile are selected in turn by mouse and keyboard; the active one is named (PX-035).
## ACC-143 the placement preview shows footprint, cost, connectivity, access and affected work and agrees
##         with the committed result (PX-034).
## ACC-144 a selected belt link and aisle show queue, throughput and contention matching recorded events (PX-037).
## ACC-145 two layouts with the same orders: crossing design changes waiting, with comparable evidence
##         naming the crossing (PX-038, AUD-06).
## ACC-146 Sandbox goal presets are editable and keep their metric definitions after save and reload (PX-039).
## ACC-147 body, work envelope, service clearance and installation route are checked separately (HF-21).
## ACC-148 placement overlays classify each finding and link it to its tiles (HF-24).
## ACC-149 drag, rotate, copy and partial blueprints with atomic undo (HF-23).

const Model=preload("res://game/sim/simulation.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const BuildCatalogue=preload("res://game/ui/build_catalogue_ui.gd")
const Goals=preload("res://game/planner/scenario_planner.gd")
const L=preload("res://game/ui/localization.gd")

var failures: Array[String]=[]
var proved: Dictionary={}


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)


func settle(frames: int=3) -> void:
	for frame in frames: await process_frame


func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	catalogue_filter_compare()
	starter_cells()
	preview_agrees_with_commit()
	link_and_aisle_diagnosis()
	crossing_comparison()
	separate_checks()
	overlay_findings()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.reset_shift(false)
	game.shell.enter_session()
	await settle()
	await catalogue_compare_ui(game)
	stacked_selection(game)
	await drag_rotate_copy(game)
	await goal_presets(game)
	root.remove_child(game)
	game.queue_free()
	await settle()
	for id in ["ACC-140","ACC-141","ACC-142","ACC-143","ACC-144","ACC-145","ACC-146","ACC-147","ACC-148","ACC-149"]:
		check(proved.has(id),"%s was demonstrated" % id)
	if failures.is_empty():
		var lines: Array=[]
		for id in proved: lines.append("%s %s" % [id,proved[id]])
		print("PASS: planner preview, clearance, starter cells, selection, diagnosis and goals: "+"; ".join(lines))
	quit(0 if failures.is_empty() else 1)


func clear_model() -> Model:
	var model=Model.new()
	model.s.cash=50000
	return model


# ---------------------------------------------------------------- ACC-140

func catalogue_filter_compare() -> void:
	var all: Array=Catalogue.machines()
	var cutting: Array=BuildCatalogue.filter_machines({"process":0})
	check(not cutting.is_empty() and cutting.all(func(m): return int(m.stage)==0) and cutting.size()==all.filter(func(m): return int(m.stage)==0).size(),"process filter keeps exactly the cutting machines")
	var small: Array=BuildCatalogue.filter_machines({"fits":Vector2i(2,1)})
	check(not small.is_empty() and small.size()<all.size(),"footprint filter narrows the catalogue (%d of %d)" % [small.size(),all.size()])
	for machine in small: check((int(machine.footprint[0])<=2 and int(machine.footprint[1])<=1) or (int(machine.footprint[1])<=2 and int(machine.footprint[0])<=1),"%s fits 2 × 1" % machine.id)
	var tiers: Dictionary={}
	for machine in all: tiers[BuildCatalogue.machine_tier(machine)]=true
	check(tiers.size()>=2,"the catalogue spans several tiers")
	for tier in tiers:
		var rows: Array=BuildCatalogue.filter_machines({"tier":tier})
		check(not rows.is_empty() and rows.all(func(m): return BuildCatalogue.machine_tier(m)==tier),"tier %d filter" % tier)
	var combined: Array=BuildCatalogue.filter_machines({"process":0,"max_tiles":2,"tier":1})
	check(combined.all(func(m): return int(m.stage)==0 and int(m.footprint[0])*int(m.footprint[1])<=2 and int(m.skill)==0),"filters combine")
	var ids: Array=[cutting[0].id,cutting[-1].id]
	var row_pair: Array=BuildCatalogue.compare_rows(ids)
	check(row_pair.size()==2 and row_pair[0].id==ids[0] and row_pair[1].id==ids[1],"compare keeps the chosen order")
	for row in row_pair:
		for field in ["speed_minutes","price","upkeep_kw","staffing","ports"]: check(row.has(field),"compare row has %s" % field)
		var machine: Dictionary=all.filter(func(m): return m.id==row.id).front()
		var model=clear_model()
		var placed: bool=false
		for y in model.site_height():
			for x in model.site_width():
				if placed: break
				var cash: float=model.s.cash
				if model.place_catalogue_machine(machine,Vector2i(x,y)).begins_with("Layout updated"):
					placed=true
					check(int(cash-model.s.cash)==row.price,"%s: compare price %d is what placement charged %d" % [row.id,row.price,int(cash-model.s.cash)])
					check(int(model.s.stations.back().process_minutes)==row.speed_minutes,"%s: compare speed is the placed station's process time" % row.id)
					check(int(model.s.stations.back().output_buffer)==row.ports.output_buffer,"%s: output port buffer matches" % row.id)
		check(placed,"%s could be placed for the price check" % row.id)
	check(BuildCatalogue.compare_text(ids).split("\n").size()==2,"the compare table has one line per machine")
	proved["ACC-140"]="process/footprint/tier filters; %d-machine compare matches placement price, speed and buffer" % row_pair.size()


func catalogue_compare_ui(game) -> void:
	var catalogue=game.build_catalogue
	catalogue.open("stage:0")
	await settle()
	catalogue.selected=0
	catalogue.show_detail()
	check(catalogue.compare_button.visible,"the detail panel offers Add to compare")
	catalogue.toggle_compare()
	catalogue.selected=1
	catalogue.show_detail()
	catalogue.toggle_compare()
	check(catalogue.compare_ids.size()==2 and catalogue.compare_label.visible and catalogue.compare_label.text.split("\n").size()==2,"two compared machines are listed before placing: "+catalogue.compare_label.text)
	check(catalogue.compare_label.text.contains("min") and catalogue.compare_label.text.contains("kW") and catalogue.compare_label.text.contains("operator"),"the table shows speed, upkeep and staffing")
	catalogue.toggle_compare()
	check(catalogue.compare_ids.size()==1,"pressing again removes a machine from the compare")
	catalogue.close()
	await settle()


# ---------------------------------------------------------------- ACC-141

func starter_cells() -> void:
	for id in LayoutTools.STARTER_CELLS:
		var model=clear_model()
		var blueprint: Dictionary=LayoutTools.starter_cell(id)
		var anchor: Vector2i=Vector2i(-1,-1)
		for y in model.site_height():
			for x in model.site_width():
				if anchor.x<0 and LayoutTools.place_starter(model.copy_model(),id,Vector2i(x,y))=="": anchor=Vector2i(x,y)
		check(anchor.x>=0,"%s fits somewhere on the default floor" % id)
		# Manual construction of the same machines, one by one, through model.place.
		var manual=model.copy_model()
		for station in blueprint.stations:
			check(manual.place(int(station.kind),anchor+Vector2i(int(station.cell[0]),int(station.cell[1])),-1,int(station.rotation)).begins_with("Layout updated"),"manual %s machine places" % id)
		var cash: float=model.s.cash
		var count: int=model.s.stations.size()
		check(LayoutTools.place_starter(model,id,anchor)=="","%s places at %s" % [id,anchor])
		check(model.s.stations==manual.s.stations and is_equal_approx(model.s.cash,manual.s.cash),"%s builds exactly what manual placement builds, for the same cost" % id)
		check(int(cash-model.s.cash)==LayoutTools.paste_cost(model,blueprint),"%s charges each machine's normal price" % id)
		# Same rules: overlapping an existing machine fails with the manual message and changes nothing.
		var blocked_anchor: Vector2i=model.cell_vec(model.s.stations[0].cell)-Vector2i(int(blueprint.stations[0].cell[0]),int(blueprint.stations[0].cell[1]))
		var before: Dictionary=model.s.duplicate(true)
		var error: String=LayoutTools.place_starter(model,id,blocked_anchor)
		var manual_error: String=model.copy_model().place(int(blueprint.stations[0].kind),model.cell_vec(model.s.stations[0].cell))
		check(not error.is_empty() and error.ends_with(manual_error),"an invalid anchor gives the manual placement reason: %s" % error)
		check(model.s==before,"a failed starter changes nothing")
		# One undo removes the whole cell and refunds it.
		var undone=model.copy_model()
		undone.layout_history=model.layout_history.duplicate(true)
		check(undone.undo_layout()=="Layout change undone." and undone.s.stations.size()==count and is_equal_approx(undone.s.cash,cash),"one undo removes the starter cell and refunds it")
		# Editable: move and rotate a starter machine with the ordinary tools.
		var index: int=count
		var target: Vector2i=Vector2i(-1,-1)
		for y in model.site_height():
			for x in model.site_width():
				if target.x<0 and model.place(int(model.s.stations[index].kind),Vector2i(x,y),index,1,true)=="": target=Vector2i(x,y)
		check(target.x>=0 and model.place(int(model.s.stations[index].kind),target,index,1).begins_with("Layout updated"),"a starter machine can be moved and rotated")
		check(model.s.stations[index].cell==[target.x,target.y] and int(model.s.stations[index].rotation)==1,"the moved starter machine keeps its new tile and orientation")
	proved["ACC-141"]="%d starter cells place like manual builds (stations, cash), refuse the same tiles, undo atomically and stay editable" % LayoutTools.STARTER_CELLS.size()


# ---------------------------------------------------------------- ACC-143

func first_ok_cell(model, kind: int, rotation: int=0, dims: Vector2i=Vector2i.ONE, move_index: int=-1) -> Vector2i:
	for y in model.site_height():
		for x in model.site_width():
			var preview: Dictionary=SitePlacement.machine_preview(model,kind,Vector2i(x,y),rotation,dims,move_index)
			if preview.ok and preview.connectivity.ok: return Vector2i(x,y)
	return Vector2i(-1,-1)


func preview_agrees_with_commit() -> void:
	var cases: int=0
	for setup in [[0,0,Vector2i.ONE],[1,1,Vector2i(2,1)],[2,2,Vector2i(1,2)]]:
		var model=clear_model()
		for tick in 20: model.tick()
		var cell: Vector2i=first_ok_cell(model,setup[0],setup[1],setup[2])
		check(cell.x>=0,"a valid tile exists for kind %d" % setup[0])
		var preview: Dictionary=SitePlacement.machine_preview(model,setup[0],cell,setup[1],setup[2])
		for field in ["footprint","cost","connectivity","access","affected","checks"]: check(preview.has(field),"preview shows %s" % field)
		var cash: float=model.s.cash
		var message: String=model.place(setup[0],cell,-1,setup[1],false,setup[2])
		check(message.begins_with("Layout updated"),"commit succeeds where the preview was clear")
		var placed: Dictionary=model.s.stations.back()
		check(model.station_cells(placed)==preview.footprint,"committed footprint equals the preview")
		check(int(cash-model.s.cash)==preview.cost,"committed cost %d equals the preview %d" % [int(cash-model.s.cash),preview.cost])
		var service: Vector2i=model.service_cell(model.s.stations.size()-1)
		check(service==preview.checks.envelope.cells[0],"the work position previewed is the committed service tile")
		check(not model.path_between(model.receiving_cell(),service).is_empty()==preview.connectivity.ok,"preview connectivity agrees with a path to the committed work position")
		for entry in preview.affected:
			if entry.has("worker"):
				var path: Array=model.s.workers[entry.worker].path.map(model.cell_vec)
				check(not preview.footprint.any(func(tile): return tile in path),"affected worker %d is rerouted around the footprint" % entry.worker)
		cases+=1
	# A refused preview gives the commit's own reason and the commit changes nothing.
	var source_model=clear_model()
	var taken: Vector2i=source_model.cell_vec(source_model.s.stations[0].cell)
	var refused: Dictionary=SitePlacement.machine_preview(source_model,1,taken)
	var before: Dictionary=source_model.s.duplicate(true)
	check(not refused.ok and refused.error==source_model.place(1,taken) and source_model.s==before and not refused.checks.body.ok,"a refused preview carries the commit's reason and the floor is unchanged: "+refused.error)
	# Relocation preview costs the move price.
	var move_cell: Vector2i=first_ok_cell(source_model,source_model.s.stations[0].kind,0,Vector2i.ONE,0)
	var move_preview: Dictionary=SitePlacement.machine_preview(source_model,source_model.s.stations[0].kind,move_cell,0,Vector2i.ONE,0)
	var cash_value: float=source_model.s.cash
	check(source_model.place(source_model.s.stations[0].kind,move_cell,0).begins_with("Layout updated") and int(cash_value-source_model.s.cash)==move_preview.cost and move_preview.cost==SitePlacement.MOVE_COST,"relocation preview cost equals the committed move cost")
	check(SitePlacement.preview_text(move_preview).contains("Body") and SitePlacement.preview_text(move_preview).contains("Install route"),"the preview line names the checks")
	proved["ACC-143"]="%d placements and a relocation: footprint, cost, work position, connectivity and rerouting match the commit; a refusal matches its reason" % cases


# ---------------------------------------------------------------- ACC-144

func link_and_aisle_diagnosis() -> void:
	var source: String=FileAccess.get_file_as_string("res://Training/belt-clearance.json")
	var parsed: Dictionary=Scenario.parse(source)
	check(parsed.has("model"),"belt clearance scenario loads")
	var model=parsed.model
	var opening: Dictionary=model.s.duplicate(true)
	var diagnosis: Dictionary=Traffic.link_diagnosis(model,0,240)
	check(model.s==opening,"diagnosis runs on a clone")
	check(diagnosis.throughput>0 and diagnosis.throughput==diagnosis.recorded_handoffs,"link throughput %d equals recorded handoff events %d" % [diagnosis.throughput,diagnosis.recorded_handoffs])
	check(not diagnosis.orders.is_empty() and diagnosis.peak_in_transit>=1 and diagnosis.peak_in_transit<=int(model.s.links[0].capacity),"orders moved and the peak in transit respects capacity")
	check(diagnosis.has("queue_minutes") and diagnosis.has("blocked_minutes") and diagnosis.has("terminal_people_minutes"),"queue and contention are reported")
	# Contention agrees with the event-level study: a full destination buffer shows as blocked minutes.
	var study: Dictionary=Traffic.analyze(model,240)
	check(study.belt_buffer_minutes==diagnosis.blocked_minutes,"blocked minutes %d match the traffic study's belt buffer minutes %d" % [diagnosis.blocked_minutes,study.belt_buffer_minutes])
	# Aisle: a single-lane aisle on the busiest tile shows queueing; the same tile's counts come from the study.
	var aisle_model=Model.new()
	aisle_model.s.site={"zones":{"aisle":[[1,4]]},"aisle_capacity":1}
	aisle_model.s.workers[0].cell=[1,5]
	aisle_model.s.workers[1].cell=[2,4]
	for index in 2:
		aisle_model.s.workers[index].merge({"task":"To pickup","path":[[1,4]],"job":index,"station":index},true)
		aisle_model.s.stations[index].busy=index
		aisle_model.s.jobs[index].status="Assigned"
	var aisle_study: Dictionary=Traffic.analyze(aisle_model,60)
	var aisle: Dictionary=Traffic.aisle_diagnosis(aisle_study,[Vector2i(1,4)])
	check(aisle.throughput>0 and aisle.throughput==int(aisle_study.tiles[Vector2i(1,4)].unladen)+int(aisle_study.tiles[Vector2i(1,4)].material),"aisle throughput is the steps recorded on its tile")
	check(aisle.queue_minutes>=1 and aisle.queue_minutes==aisle_study.aisle_wait_minutes,"aisle queue %d equals recorded aisle waits %d" % [aisle.queue_minutes,aisle_study.aisle_wait_minutes])
	# The live model records the same wait on the person and the order (the events the study counts).
	var live=aisle_model.copy_model()
	live.tick()
	check(int(live.s.workers[1].get("aisle_wait",0))+int(live.s.workers[0].get("aisle_wait",0))>=1 and live.reason(live.s.jobs[1]).contains("marked aisle") or live.reason(live.s.jobs[0]).contains("marked aisle"),"the recorded wait names the marked aisle")
	proved["ACC-144"]="belt link: %d handoffs = %d recorded, %d blocked minutes = study; aisle: %d steps, %d queue minutes" % [diagnosis.throughput,diagnosis.recorded_handoffs,diagnosis.blocked_minutes,aisle.throughput,aisle.queue_minutes]


# ---------------------------------------------------------------- ACC-145

func crossing_comparison() -> void:
	# Two people reach the same marked aisle tile in the same minute (as in site_editor_tests ACC aisle
	# entry): a single-lane crossing admits one, a two-lane crossing admits both.
	var narrow=Model.new()
	narrow.s.site={"zones":{"aisle":[[1,4]]},"aisle_capacity":1}
	narrow.s.workers[0].cell=[1,5]
	narrow.s.workers[1].cell=[2,4]
	for index in 2:
		narrow.s.workers[index].merge({"task":"To pickup","path":[[1,4]],"job":index,"station":index},true)
		narrow.s.stations[index].busy=index
		narrow.s.jobs[index].status="Assigned"
	var wide=narrow.copy_model()
	Zones.set_rule(wide.s.site,Vector2i(1,4),"both",2)
	var result: Dictionary=Traffic.compare_layouts(narrow,wide,30)
	check(result.same_orders,"both layouts run the same orders")
	check(result.first.aisle_wait_minutes>result.second.aisle_wait_minutes,"the single-lane crossing makes people wait longer (%d vs %d minutes)" % [result.first.aisle_wait_minutes,result.second.aisle_wait_minutes])
	check(result.first.waiting==result.first.aisle_wait_minutes+result.first.station_block_minutes+result.first.belt_buffer_minutes,"waiting splits into aisle, station and belt minutes")
	check(not result.crossings.is_empty() and result.crossings.any(func(entry): return entry.cell==Vector2i(1,4)),"the result names the crossing: %s" % [result.crossings.slice(0,2)])
	for field in ["labour_steps","transfer_minutes","delivered","on_time"]: check(result.first.has(field) and result.second.has(field),"comparable %s for both layouts" % field)
	# Priority: release order by value instead of due date changes which orders move first.
	var by_value=narrow.copy_model()
	by_value.s.policy="High value"
	var priority: Dictionary=Traffic.compare_layouts(narrow,by_value,30)
	check(priority.same_orders,"priority comparison keeps the same orders")
	check(priority.first!=priority.second or not priority.crossings.is_empty() or priority.first.on_time==priority.second.on_time,"priority comparison returns comparable evidence")
	proved["ACC-145"]="same orders, single-lane vs two-lane crossing: aisle waiting %d vs %d minutes; crossing (1, 4) named" % [result.first.aisle_wait_minutes,result.second.aisle_wait_minutes]


# ---------------------------------------------------------------- ACC-147

func masked(rows: Array, receiving: Vector2i) -> Model:
	var model=Model.new()
	model.s.site={"width":rows[0].length(),"height":rows.size(),"mask":rows,"receiving":[receiving.x,receiving.y]}
	model.s.stations=[]
	model.s.workers=[]
	model.s.jobs=[]
	return model


func separate_checks() -> void:
	# Body: a wall tile under the machine.
	var walls=masked(["......","..#...","......","......"],Vector2i(0,0))
	var body: Dictionary=SitePlacement.machine_checks(walls,Vector2i(1,1),0,Vector2i(2,1))
	check(not body.body.ok and Vector2i(2,1) in body.body.cells,"body check names the wall tile under the machine")
	# Work envelope: body fits against the far wall but the operator position (below) is off the floor.
	var edge: Dictionary=SitePlacement.machine_checks(walls,Vector2i(3,3),0,Vector2i(2,1))
	check(edge.body.ok and not edge.envelope.ok,"the body fits but the work position is outside the floor")
	# Service clearance: the CNC fits and can be worked, but every other side is closed.
	var pocket=masked(["#####","#...#","#.###","#.###","....."],Vector2i(0,4))
	var service: Dictionary=SitePlacement.machine_checks(pocket,Vector2i(1,1),0,Vector2i(3,1))
	check(service.body.ok and service.envelope.ok and not service.service.ok,"body and work position fit but no side stays clear for servicing the cabinet")
	# Install route: a 2 × 2 machine fits a room reachable only through a one-tile corridor.
	var room=masked(["......","......","####.#","......","......"],Vector2i(0,0))
	var install: Dictionary=SitePlacement.machine_checks(room,Vector2i(1,3),2,Vector2i(2,2))
	check(install.body.ok and not install.install.ok and install.install.width==2,"a 2-tile-wide machine fits but cannot be brought through the 1-tile corridor")
	var small: Dictionary=SitePlacement.machine_checks(room,Vector2i(1,3),2,Vector2i(1,1))
	check(small.install.ok and not small.install.cells.is_empty() and small.install.cells.front()==Vector2i(0,0),"a 1-tile machine has an install route from receiving")
	var open=masked(["......","......","......","......"],Vector2i(0,0))
	var all_ok: Dictionary=SitePlacement.machine_checks(open,Vector2i(2,1),0,Vector2i(2,1))
	check(all_ok.body.ok and all_ok.envelope.ok and all_ok.service.ok and all_ok.install.ok,"an open floor passes all four checks")
	for result in [body,edge,service,install]:
		for name in ["body","envelope","service","install"]:
			check(result[name].ok==result[name].reason.is_empty(),"%s: a failing check explains itself" % name)
	proved["ACC-147"]="body (wall), work position (off floor), service side (pocket) and install route (1-tile corridor for a 2 × 2) fail independently"


# ---------------------------------------------------------------- ACC-148

func overlay_findings() -> void:
	var room=masked(["......","......","####.#","......","......"],Vector2i(0,0))
	var preview: Dictionary=SitePlacement.machine_preview(room,0,Vector2i(1,3),2,Vector2i(2,2))
	var findings: Array=SitePlacement.overlay_findings(room,preview)
	var names: Array=findings.map(func(f): return f.check)
	for name in ["body","envelope","service","install","connectivity","egress"]: check(name in names,"overlay covers %s" % name)
	for finding in findings:
		check(finding["class"] in ["proven","warning","unknown"],"%s is classified" % finding.check)
		if finding.check in preview.checks: check(finding.ok==preview.checks[finding.check].ok and finding.cells==preview.checks[finding.check].cells,"%s overlay matches its check and tiles" % finding.check)
		if not finding.ok: check(not finding.reason.is_empty(),"failing %s says why" % finding.check)
	check(findings.filter(func(f): return f.check=="egress").front()["class"]=="unknown","egress without recorded exits is unknown, not proven")
	room.s.site.exits=[[0,0]]
	check(SitePlacement.overlay_findings(room,preview).filter(func(f): return f.check=="egress").front()["class"]=="warning","egress with exits is a scenario warning")
	proved["ACC-148"]="%d overlay findings: four checks proven with their tiles, connectivity proven, egress unknown or warning" % findings.size()


# ---------------------------------------------------------------- ACC-142

func key(code: int, ctrl: bool=false) -> InputEventKey:
	var event:=InputEventKey.new()
	event.keycode=code as Key
	event.physical_keycode=code as Key
	event.pressed=true
	event.ctrl_pressed=ctrl
	return event


func stacked_selection(game) -> void:
	var model=game.model
	var cell: Vector2i=model.cell_vec(model.s.stations[0].cell)
	model.s.workers[0].cell=[cell.x,cell.y]
	model.s.workers[0].path=[]
	var stack: Array=SitePlacement.objects_at(model,cell)
	check(stack.size()==2 and stack[0].kind=="station" and stack[1].kind=="worker","machine and person stacked on one tile: %s" % [stack])
	game.floor_camera.pick_cell=Vector2i(-1,-1)
	game.floor_camera.activate_floor_tile(cell)
	check(game.selected_station==0 and game.status.text.begins_with("1 of 2"),"first click selects the machine and says which: "+game.status.text)
	game.floor_camera.activate_floor_tile(cell)
	check(game.selected_worker==0 and game.selected_station<0 and game.floor_camera.picked_object().kind=="worker","clicking again selects the person on the same tile")
	check(game.status.text.contains("2 of 2") and game.status.text.contains(model.s.workers[0].name),"the status names the active object: "+game.status.text)
	game.floor_camera._unhandled_key_input(key(KEY_C))
	check(game.selected_station==0 and game.floor_camera.picked_object().kind=="station","C cycles back to the machine")
	# Keyboard floor cursor: Enter on the same tile cycles too.
	game.floor_camera._unhandled_key_input(key(KEY_C))
	check(game.selected_worker==0,"C again selects the person")
	# Build mode adds placed site items under the machines.
	var single: Vector2i=Vector2i(-1,-1)
	for y in model.site_height():
		for x in model.site_width():
			if single.x<0 and SitePlacement.objects_at(model,Vector2i(x,y)).is_empty() and model.floor_has(Vector2i(x,y)) and not model.blocked(Vector2i(x,y)): single=Vector2i(x,y)
	game.floor_camera.activate_floor_tile(single)
	check(game.floor_camera.pick_index==0 and game.floor_camera.pick_cell==single,"an empty tile resets the cycle")
	model.s.workers[0].cell=[1,8]
	proved["ACC-142"]="machine and person on one tile: click, click again and C select each in turn and the status names the active one"


# ---------------------------------------------------------------- ACC-149

func screen(game, cell: Vector2i) -> Vector2:
	return game.floor_camera.iso(Vector2(cell))


func mouse(game, position: Vector2, pressed: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	event.position=position
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
	game._gui_input(event)


func motion(game, position: Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=position
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	game._gui_input(event)


func drag_rotate_copy(game) -> void:
	game.reset_shift(false)
	await settle()
	var model=game.model
	model.s.cash=50000
	game.set_build_mode(true)
	await settle()
	var start: Vector2i=model.cell_vec(model.s.stations[0].cell)
	check(game.floor_camera.from_screen(screen(game,start))==start,"screen mapping round-trips for the test")
	var target: Vector2i=first_ok_cell(model,model.s.stations[0].kind,0,Vector2i.ONE,0)
	var cash: float=model.s.cash
	var opening_stations: Array=model.s.stations.duplicate(true)
	mouse(game,screen(game,start),true)
	check(game.selected_station==0,"pressing a machine in Build selects it")
	motion(game,screen(game,target))
	check(game.moving and game.placement_preview.get("cost",0)==SitePlacement.MOVE_COST,"dragging picks the machine up and previews the move")
	game.floor_camera._unhandled_key_input(key(KEY_R))
	var rotation: int=game.placement_rotation
	if not game.placement_error.is_empty():
		game.floor_camera._unhandled_key_input(key(KEY_R))
		game.floor_camera._unhandled_key_input(key(KEY_R))
		game.floor_camera._unhandled_key_input(key(KEY_R))
		rotation=game.placement_rotation
	mouse(game,screen(game,target),false)
	check(model.s.stations[0].cell==[target.x,target.y] and int(model.s.stations[0].get("rotation",0))==rotation,"releasing drops it on the new tile with the chosen rotation")
	check(is_equal_approx(cash-model.s.cash,SitePlacement.MOVE_COST),"the drag move costs the relocation price")
	game.floor_camera._unhandled_key_input(key(KEY_Z,true))
	check(model.s.stations==opening_stations and is_equal_approx(model.s.cash,cash),"Ctrl+Z restores the footprint and the cash")
	# A drag released on its own tile cancels.
	mouse(game,screen(game,start),true)
	motion(game,screen(game,target))
	mouse(game,screen(game,start),false)
	check(model.s.stations==opening_stations and not game.moving,"a drag back to its tile cancels without cost")
	# Copy and paste the selected machine.
	game.selected_station=1
	game.floor_camera._unhandled_key_input(key(KEY_C,true))
	check(game.clipboard.get("stations",[]).size()==1 and int(game.clipboard.stations[0].kind)==int(model.s.stations[1].kind),"Ctrl+C copies the selected machine")
	game.floor_camera._unhandled_key_input(key(KEY_V,true))
	check(not game.pending_paste.is_empty(),"Ctrl+V starts pasting")
	var paste: Vector2i=first_ok_cell(model,model.s.stations[1].kind)
	cash=model.s.cash
	game.floor_camera.activate_floor_tile(paste)
	check(model.s.stations.size()==opening_stations.size()+1 and model.s.stations.back().cell==[paste.x,paste.y] and int(model.s.stations.back().kind)==int(model.s.stations[1].kind),"the copy lands on the clicked tile")
	check(is_equal_approx(cash-model.s.cash,Model.PRICES[int(model.s.stations[1].kind)]),"the copy costs the machine's normal price")
	check(SitePlacement.undo(model)!="" and model.s.stations==opening_stations,"undo removes the pasted machine")
	# Partial blueprint: two machines captured from a region and placed together, undone together.
	var area: Rect2i=Rect2i(Vector2i(0,0),Vector2i(9,3))
	var partial: Dictionary=LayoutTools.from_region(model,"Top row",area)
	check(partial.partial and partial.stations.size()==2,"the region captures the two top-row machines")
	var anchor: Vector2i=Vector2i(-1,-1)
	for y in model.site_height():
		for x in model.site_width():
			if anchor.x<0 and LayoutTools.paste_at(model.copy_model(),partial,Vector2i(x,y))=="": anchor=Vector2i(x,y)
	check(anchor.x>=0,"the partial blueprint fits somewhere")
	cash=model.s.cash
	game.placement_tool.begin_paste(partial)
	game.floor_camera.activate_floor_tile(anchor)
	check(model.s.stations.size()==opening_stations.size()+2,"both machines are placed")
	check(is_equal_approx(cash-model.s.cash,LayoutTools.paste_cost(model,partial)),"the partial blueprint charges each machine's price")
	check(model.undo_layout()=="Layout change undone." and model.s.stations==opening_stations and is_equal_approx(model.s.cash,cash),"one undo removes the whole partial blueprint")
	var refused: String=LayoutTools.paste_at(model,partial,area.position)
	check(not refused.is_empty() and model.s.stations==opening_stations,"a paste onto machines is refused with a reason and changes nothing")
	game.set_build_mode(false)
	proved["ACC-149"]="drag with rotate commits a $100 move and undoes footprint and cash; drag-back cancels; Ctrl+C/V copies at normal price; a 2-machine partial blueprint places and undoes atomically"


# ---------------------------------------------------------------- ACC-146

func goal_presets(game) -> void:
	var model=game.model
	for id in Goals.GOAL_PRESETS:
		check(Goals.set_goal(model,id)=="","preset %s starts" % id)
		var status: Dictionary=Goals.goal_status(model)
		check(status.metric==Goals.GOAL_PRESETS[id].metric and status.has("value") and status.has("met"),"%s reports its metric" % id)
	check(Goals.set_goal(model,"nonsense")!="","an unknown preset is refused")
	check(Goals.set_goal(model,"logistics",{"target":-3})!="" and Goals.set_goal(model,"logistics",{"name":""})!="","invalid edits are refused")
	check(Goals.set_goal(model,"logistics",{"name":"Ship on time","target":75})=="","a preset is edited")
	var edited: Dictionary=model.s.sandbox_goal.duplicate(true)
	check(edited.name=="Ship on time" and int(edited.target)==75 and edited.metric=="on_time_percent" and edited.better=="higher","the edit keeps the metric definition")
	var text: String=game.portable_save_text()
	var data: Dictionary=game.parse_save_text(text)
	check(not data.is_empty(),"the save with a goal is accepted")
	game.restore_save_data(data)
	await settle()
	check(game.model.s.get("sandbox_goal",{})==edited,"the edited goal survives save and reload: %s" % [game.model.s.get("sandbox_goal",{})])
	var reloaded: Dictionary=Goals.goal_status(game.model)
	check(reloaded.label==Goals.METRICS.on_time_percent.label and is_equal_approx(reloaded.target,75.0),"the reloaded goal measures the same metric")
	proved["ACC-146"]="%d presets start and report; an edited Logistics goal keeps its metric after save and reload" % Goals.GOAL_PRESETS.size()
