extends SceneTree

const Editor=preload("res://game/planner/site_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Zones=preload("res://game/sim/planner_zones.gd")

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.mask=[]
	for row in range(10): draft.site.mask.append("............")
	draft.site.dispatch=[11,8]
	draft.stations[0].outages=[[15,20]]
	var editor=Editor.new()
	root.add_child(editor)
	var source=TextEdit.new()
	root.add_child(source)
	source.text=JSON.stringify(draft)
	editor.setup(source)
	editor.open_equipment_editor("stations")
	var dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog)[0]
	var fields=dialog.get_child(0).get_child(0).get_child(1)
	fields.get_child(1).text="Cutter A"
	fields.get_child(9).value=2
	fields.get_child(15).value=17
	dialog.confirmed.emit()
	draft=JSON.parse_string(source.text)
	assert(draft.stations[0].name=="Cutter A")
	assert(draft.stations[0].footprint==[2.0,1.0])
	assert(draft.stations[0].process_minutes==17)
	assert(draft.stations[0].outages==[[15.0,20.0]])
	await process_frame
	editor.open_equipment_editor("links")
	dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog)[0]
	fields=dialog.get_child(0).get_child(0).get_child(1)
	fields.get_child(3).value=5
	fields.get_child(5).value=8
	fields.get_child(7).value=3
	fields.get_child(9).value=9
	fields.get_child(11).value=2
	dialog.confirmed.emit()
	var result=Scenario.parse(source.text)
	assert(result.has("model"),str(result))
	assert(result.model.s.links[0].capacity==2)
	assert(result.model.s.stations[0].process_minutes==17)
	await process_frame
	await plan_changes(editor,source.text)
	editor.open_event_editor()
	dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog)[0]
	var body=dialog.get_child(0)
	var timeline=body.get_child(1)
	fields=body.get_child(2)
	var actions=body.get_child(3)
	var status=body.get_child(4)
	assert(timeline.item_count==1)
	fields.get_child(3).value=16
	fields.get_child(5).value=30
	actions.get_child(0).pressed.emit()
	assert(timeline.item_count==1)
	assert(not status.text.is_empty())
	draft=JSON.parse_string(source.text)
	fields.get_child(1).select(draft.stations.size()+draft.links.size())
	fields.get_child(3).value=30
	fields.get_child(5).value=45
	actions.get_child(0).pressed.emit()
	assert(timeline.item_count==2)
	assert(JSON.parse_string(source.text).workers[0].get("incident_absences",[]).is_empty())
	dialog.confirmed.emit()
	draft=JSON.parse_string(source.text)
	assert(draft.workers[0].incident_absences==[[30.0,45.0]])
	assert(draft.stations[0].outages==[[15.0,20.0]])
	result=Scenario.parse(source.text)
	assert(result.has("model"),str(result))
	await process_frame
	editor.open_equipment_editor("links")
	dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog)[0]
	body=dialog.get_child(0).get_child(0)
	var preview=body.get_child(2)
	var tiles=preview.get_child(1).get_child(0)
	var buttons=preview.get_child(2)
	assert(tiles.get_child(2+2*12).disabled)
	tiles.get_child(2+3*12).pressed.emit()
	dialog.confirmed.emit()
	assert(not JSON.parse_string(source.text).links[0].has("route"))
	assert(body.get_child(-1).text.contains("different endpoints"))
	tiles.get_child(4+3*12).pressed.emit()
	assert(tiles.get_child(4+3*12).text=="·")
	for x in range(3,9): tiles.get_child(x+3*12).pressed.emit()
	assert(tiles.get_child(8+3*12).text=="■" and tiles.get_child(8+3*12).tooltip_text.contains("route step 7"))
	buttons.get_child(0).pressed.emit()
	assert(tiles.get_child(8+3*12).text=="S+")
	tiles.get_child(8+3*12).pressed.emit()
	assert(not JSON.parse_string(source.text).links[0].has("route"))
	dialog.confirmed.emit()
	result=Scenario.parse(source.text)
	assert(result.has("model"),str(result))
	assert(result.model.s.links[0].route.size()==7)
	assert(result.model.s.links[0].from==[2,3])
	assert(result.model.s.links[0].to==[8,3])
	await process_frame
	var model=result.model
	var start: Vector2i=model.receiving_cell()
	var finish: Vector2i=model.service_cell(0)
	var primary: Array=model.path_between(start,finish).map(model.cell_vec)
	assert(primary.size()>1)
	var closed: Vector2i=primary[0]
	var detour=editor.clearance_detour(model,start,finish,closed)
	assert(not detour.is_empty() and detour[-1]==finish and closed not in detour)
	var previous= start
	for cell in detour:
		assert(not model.blocked(cell) and (cell-previous).abs().x+(cell-previous).abs().y==1)
		previous=cell
	var draft_before: String=source.text
	editor.check_clearance()
	var clearance=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Walkway clearance")[0]
	var view=clearance.get_child(0)
	assert(view.get_child(1).text.contains("Shortest walk"))
	assert(view.get_child(2).get_child(0).get_children().any(func(tile): return tile.text=="X"))
	view.get_child(0).item_selected.emit(model.s.stations.size())
	assert(source.text==draft_before,"Clearance inspection preserves the authored site.")
	clearance.confirmed.emit()
	await process_frame

	var area=Vector2i(1,4)
	var blocked_aisle=Vector2i(4,3)
	editor.brush.select(3)
	editor.grid.get_child(area.x+area.y*12).pressed.emit()
	assert(editor.grid.get_child(area.x+area.y*12).text=="S")
	editor.brush.select(4)
	editor.grid.get_child(area.x+area.y*12).pressed.emit()
	result=Scenario.parse(source.text)
	assert(result.has("model") and result.model.s.site.zones=={"handoff":[[1,4]]})
	var duplicate: Dictionary=JSON.parse_string(source.text)
	duplicate.site.zones.aisle=[[1,4]]
	assert(Scenario.parse(JSON.stringify(duplicate)).has("error"))
	editor.brush.select(5)
	editor.grid.get_child(blocked_aisle.x+blocked_aisle.y*12).pressed.emit()
	result=Scenario.parse(source.text)
	var measured=result.model
	var opening: Dictionary=measured.s.duplicate(true)
	var study=Traffic.analyze(measured,120)
	assert(study.minutes==120 and study.material_steps>0 and study.unladen_steps>0 and study.peak>=1)
	assert(study.belt_batch_minutes>0 and study.blocked_aisle_tiles==1)
	assert(measured.s==opening and study==Traffic.analyze(measured,120))
	assert(study.aisle_capacity==0 and study.aisle_wait_minutes==0)
	editor.aisle_limit.value=1
	assert(JSON.parse_string(source.text).site.aisle_capacity==1)
	var limited=Scenario.parse(source.text).model
	limited.s.site.zones={"aisle":[[1,4]]}
	limited.s.workers[0].cell=[1,5]
	limited.s.workers[1].cell=[2,4]
	for index in 2:
		limited.s.workers[index].merge({"task":"To pickup","path":[[1,4]],"job":index,"station":index},true)
		limited.s.stations[index].busy=index
		limited.s.jobs[index].status="Assigned"
	var capacity_study=Traffic.analyze(limited,1)
	assert(capacity_study.aisle_wait_minutes==1 and capacity_study.tiles[Vector2i(1,4)].aisle_wait_minutes==1)
	assert(limited.s.workers[1].get("aisle_wait",0)==0,"Study leaves the live model alone.")
	var widened=limited.copy_model()
	Zones.set_rule(widened.s.site,Vector2i(1,4),"both",2)
	assert(Traffic.analyze(widened,1).aisle_wait_minutes==0,"A second lane admits a second worker.")
	var older=limited.copy_model()
	older.s.workers[1].aisle_wait_tile=[1,4]
	older.s.workers[1].aisle_queue_since=0
	older.tick()
	assert(older.s.workers[1].cell==[1,4] and older.s.workers[0].has("aisle_wait_tile"),"An older waiting request beats a new entry request.")
	limited.tick()
	assert(limited.s.workers[1].aisle_wait==1 and limited.s.jobs[1].wait==1)
	assert(limited.reason(limited.s.jobs[1]).contains("marked aisle"))
	editor.aisle_limit.value=0
	assert(not JSON.parse_string(source.text).site.has("aisle_capacity"))
	var opposing=study.duplicate(true)
	var movements: Dictionary={}
	Traffic.measure_crossing(movements,Vector2i(4,4),Vector2i(5,4),true,opposing)
	Traffic.measure_crossing(movements,Vector2i(5,4),Vector2i(4,4),false,opposing)
	assert(opposing.crossings==study.crossings+1 and opposing.mixed_crossings==study.mixed_crossings+1)
	var unloading=measured.copy_model()
	unloading.s.workers[0].cell=[8,3]
	unloading.s.jobs[0].merge({"status":"Automated transfer","transfer_link":0,"transfer_remaining":1,"stage":1,"cell":[2,3]},true)
	var unloading_study=Traffic.analyze(unloading,1)
	assert(unloading_study.terminal_worker_minutes==1 and unloading_study.terminal_overlap_tiles==1)
	assert(unloading_study.tiles[Vector2i(8,3)].terminal_worker_minutes==1)
	assert(unloading.s.jobs[0].status=="Automated transfer","Unload study cannot advance the original scenario.")
	var backed_up=unloading.copy_model()
	backed_up.s.links[0].buffer=1
	backed_up.s.stations[1].outages=[[0,10]]
	backed_up.s.jobs[1].merge({"status":"Waiting","stage":1,"cell":[8,3]},true)
	var belt_wait=Traffic.analyze(backed_up,1)
	assert(belt_wait.belt_buffer_minutes==1 and belt_wait.tiles[Vector2i(8,3)].belt_buffer_minutes==1)
	assert(Traffic.hotspots(belt_wait).front()==Vector2i(8,3),"Output delay sorts above exposure-only tiles.")
	var blocked_station=Scenario.Model.new()
	blocked_station.set_station_output_buffer(0,1)
	for worker in blocked_station.s.workers: worker.skills=[0]
	var station_wait=Traffic.analyze(blocked_station,120)
	assert(station_wait.station_block_minutes>0 and station_wait.delivered==0)
	assert(station_wait.tiles[blocked_station.service_cell(0)].station_block_minutes==station_wait.station_block_minutes)
	draft_before=source.text
	editor.open_traffic_study()
	var traffic=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Factory traffic study")[0]
	view=traffic.get_child(0)
	assert(view.get_child(1).text.contains("120 simulated minutes"))
	assert(view.get_child(1).text.contains("Marked aisle tiles blocked by belts: 1"))
	var layers=view.get_child(0).get_child(3)
	layers.select(2)
	layers.item_selected.emit(2)
	assert(view.get_child(3).get_child(0).get_child(blocked_aisle.x+blocked_aisle.y*12).text=="#")
	layers.select(1)
	layers.item_selected.emit(1)
	assert(view.get_child(3).get_child(0).get_child(blocked_aisle.x+blocked_aisle.y*12).text=="B")
	view.get_child(3).get_child(0).get_child(area.x+area.y*12).pressed.emit()
	assert(view.get_child(4).text.contains("Handoff"))
	view.get_child(0).get_child(1).value=20
	view.get_child(0).get_child(2).pressed.emit()
	assert(view.get_child(1).text.contains("20 simulated minutes"))
	assert(source.text==draft_before)
	view.get_child(5).get_child(1).pressed.emit()
	assert(view.get_child(6).text.contains("Delivered +0"))
	assert(view.get_child(5).get_child(0).item_count>1)
	view.get_child(5).get_child(0).item_selected.emit(1)
	assert(view.get_child(4).text.begins_with("(%d, %d)" % [blocked_aisle.x,blocked_aisle.y]))
	traffic.confirmed.emit()
	await process_frame
	editor.brush.select(6)
	editor.grid.get_child(area.x+area.y*12).pressed.emit()
	editor.grid.get_child(blocked_aisle.x+blocked_aisle.y*12).pressed.emit()
	assert(not JSON.parse_string(source.text).site.has("zones"))
	editor.open_traffic_study()
	traffic=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Factory traffic study")[0]
	view=traffic.get_child(0)
	assert(view.get_child(6).text.contains("Blocked aisle tiles -1"))
	assert(view.get_child(6).text.contains("2h horizon"))
	view.get_child(5).get_child(2).pressed.emit()
	assert(not view.get_child(6).text.contains("Change vs reference"))
	traffic.confirmed.emit()

	route_direction(editor)
	print("PASS: visual machine, handoff, belt routing with direction and service points, zones, event edits and read-only traffic study.")
	quit()



## T-112 and T-114: a smaller floor keeps everybody on it and says who moved; a machine number off the floor is refused.
func plan_changes(editor, before: String) -> void:
	editor.source.text=Scenario.template()
	editor.draw_grid()
	var start: Dictionary=JSON.parse_string(editor.source.text)
	start.site.dispatch=[11,8]
	editor.write_draft(start)
	editor.width_input.value=9
	editor.height_input.value=8
	editor.resize_site()
	var small: Dictionary=JSON.parse_string(editor.source.text)
	assert(editor.feedback.text.contains("Still to put right") and editor.feedback.text.contains("Inspection"),"the machine that lost its access tile is named: "+editor.feedback.text)
	small.stations[2].merge({"x":6.0,"y":4.0},true) # JSON numbers, so that the comparison below holds
	editor.source.text=JSON.stringify(small,"\t")
	assert(Scenario.parse(editor.source.text).has("model"),str(Scenario.parse(editor.source.text)))
	for person in ["Mara","Jules","Ren","Sam","Exit"]: assert(editor.feedback.text.contains(person),editor.feedback.text)
	var tiles: Array=small.workers.map(func(worker): return [worker.x,worker.y])
	assert(tiles.all(func(tile): return tile[0]<9 and tile[1]<8) and range(4).all(func(i): return tiles.count(tiles[i])==1),str(tiles))
	editor.open_equipment_editor("stations")
	var dialog=editor.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())[0]
	var picker: OptionButton=dialog.find_child("EquipmentPicker",true,false)
	assert(picker.get_item_text(0)=="1 · Cutting (2, 2)",picker.get_item_text(0))
	dialog.find_child("x",true,false).value=99
	dialog.confirmed.emit()
	assert(dialog.find_children("*","Label",true,false).any(func(label): return label.text.contains("X goes from 0 to 8 and Y from 0 to 7")) and JSON.parse_string(editor.source.text)==small,"refused with the numbers that fit, and nothing changed")
	dialog.canceled.emit()
	await process_frame
	editor.source.text=before
	editor.draw_grid()

## PX-036: the drawn belt shows its direction, its end, where it can continue and which service point it can
## end on next.
func route_direction(editor) -> void:
	var tiles: Dictionary={}
	for y in 3:
		for x in 4:
			var button=Button.new()
			button.disabled=Vector2i(x,y)==Vector2i(3,0)
			tiles[Vector2i(x,y)]=button
	var markers: Dictionary={Vector2i(2,1):"S","service (2, 1)":"Assembly 1",Vector2i(3,0):"M"}
	editor.paint_route_tiles(tiles,{"receiving":[0,2],"dispatch":[3,2]},"0,0; 1,0; 1,1",markers)
	assert(tiles[Vector2i(0,0)].text=="→" and tiles[Vector2i(1,0)].text=="↓" and tiles[Vector2i(1,1)].text=="■","each belt tile points to the next and the end is marked")
	assert(tiles[Vector2i(2,1)].text=="S+" and tiles[Vector2i(2,1)].tooltip_text.contains("service point for Assembly 1") and tiles[Vector2i(2,1)].tooltip_text.contains("can end here next"),"the adjacent service point is offered as the end")
	assert(tiles[Vector2i(0,1)].text=="+" and tiles[Vector2i(1,2)].text=="+","free neighbours of the end can extend the belt")
	assert(tiles[Vector2i(2,0)].text=="·" and tiles[Vector2i(3,0)].text=="M" and tiles[Vector2i(0,2)].text=="R","tiles off the belt keep their markers")
	for tile in tiles.values(): tile.free()
