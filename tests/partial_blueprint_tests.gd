extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const Partial=preload("res://game/sim/partial_blueprints.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
var failures: Array=[]

func check(ok: bool, message: String) -> void:
	if not ok: failures.append(message)

func empty_floor():
	var model=Model.new()
	model.start_business(0)
	model.Ledger.move(model,100000-model.s.cash,"cash","equity","adjust")
	model.s.finance.opening_cash=100000
	return model

func _initialize() -> void:
	var source=empty_floor()
	check(source.place(0,Vector2i(2,2)).begins_with("Layout updated"),"source first machine")
	check(source.place(1,Vector2i(5,2)).begins_with("Layout updated"),"source second machine")
	check(Scenario.apply_links(source,[{"from":[2,3],"to":[5,3],"minutes":2,"capacity":1,"route":[[2,3],[3,3],[4,3],[5,3]],"buffer":2}]).is_empty(),"source belt")
	source.s.site={"width":source.site_width(),"height":source.site_height(),"receiving":Partial.pair(source.receiving_cell()),"zones":{"storage":[[2,4]],"aisle":[[3,4]]},"aisle_rules":[{"tile":[3,4],"direction":"both","width":2}]}
	var blueprint=Partial.capture(source,"Linked cell",Rect2i(1,1,6,5))
	check(not blueprint.is_empty(),"capture")
	if blueprint.is_empty():
		printerr(failures)
		quit(1)
		return
	check(blueprint.stations.size()==2 and blueprint.links.size()==1 and blueprint.zones.size()==2,"capture topology")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(blueprint))
	check(Partial.validate(saved),"JSON blueprint round trip")
	var rotated=Partial.rotate(saved)
	check(rotated.size==[5,6] and rotated.stations[0].rotation==1,"quarter turn dimensions/orientation")
	check(Partial.rotate(saved,4)==saved,"four quarter turns")
	var target=empty_floor()
	var before: Dictionary=target.s.duplicate(true)
	var result=Partial.paste(target,rotated,Vector2i(2,1))
	check(result.is_empty(),"rotated paste: "+result)
	if not result.is_empty():
		printerr(failures)
		quit(1)
		return
	check(target.s.stations.size()==2 and target.s.get("links",[]).size()==1,"placed machines/link")
	check(target.s.cash==before.cash-Partial.cost(target,rotated),"exact cost")
	check(target.validate_state(),"valid placed factory")
	var restored=Model.new()
	restored.s=Save.normalize(JSON.parse_string(JSON.stringify(target.s)))
	check(Save.check_state(restored.s) and restored.validate_state() and restored.s.links==target.s.links and restored.s.site==target.s.site,"factory save/load topology")
	check(target.undo_layout()=="Layout change undone.","undo")
	check(target.s.stations==before.stations and target.s.cash==before.cash and target.layout_context()==context(before),"undo restores all topology and cash")
	check(target.redo_layout()=="Layout change redone.","redo")
	var stable: Dictionary=target.s.duplicate(true)
	var history: Array=target.layout_history.duplicate(true)
	check(not Partial.paste(target,rotated,Vector2i(2,1)).is_empty(),"collision rejected")
	check(target.s==stable and target.layout_history==history,"failed paste is atomic including history")
	target.s.site.zones.storage.append([0,0])
	check(target.undo_layout().begins_with("Undo requires"),"topology edit blocks stale undo")
	var existing=source.copy_model()
	check(Partial.paste(existing,rotated,Vector2i(7,1)).is_empty(),"duplicate onto existing floor")
	check(existing.s.stations.size()==4 and existing.s.links.size()==2 and existing.validate_state(),"existing topology retained")
	var outside=Partial.capture(source,"Exclude external",Rect2i(2,2,2,3))
	check(outside.stations.size()==1 and outside.links.is_empty(),"external link excluded")
	var malformed=saved.duplicate(true)
	malformed.stations[0].cost=-1
	check(not Partial.validate(malformed),"negative cost rejected")
	malformed=saved.duplicate(true)
	malformed.stations[0].max_workpiece={"kg":"bad","cm":1}
	check(not Partial.validate(malformed),"malformed capability rejected")
	malformed=saved.duplicate(true)
	malformed.links[0].source=99
	check(not Partial.validate(malformed),"dangling link rejected")
	var poor=empty_floor()
	poor.Ledger.move(poor,0-poor.s.cash,"cash","equity","adjust")
	poor.s.finance.opening_cash=0
	var poor_before: Dictionary=poor.s.duplicate(true)
	check(not Partial.paste(poor,saved,Vector2i(1,1)).is_empty() and poor.s==poor_before,"insufficient cash atomic")
	var wide=empty_floor()
	check(wide.place(0,Vector2i(2,2),-1,0,false,Vector2i(2,1)).begins_with("Layout updated"),"wide source")
	check(Partial.capture(wide,"Clipped",Rect2i(2,2,1,1)).is_empty(),"partial machine footprint excluded")
	var full=Partial.capture(wide,"Wide",Rect2i(1,1,5,5))
	check(Partial.rotate(full).stations[0].cell==[3,1] and Partial.rotate(full).stations[0].rotation==1,"wide footprint rotated")
	var zones=Partial.capture(source,"Zones only",Rect2i(2,4,2,1))
	check(not zones.is_empty() and zones.stations.is_empty(),"zone-only capture")
	var zone_target=empty_floor()
	check(Partial.paste(zone_target,zones,Vector2i(3,5)).is_empty(),"zone-only paste")
	check(zone_target.undo_layout()=="Layout change undone." and zone_target.redo_layout()=="Layout change redone.","zone-only undo redo")
	if not failures.is_empty():
		for failure in failures: printerr(failure)
		quit(1)
		return
	print("PASS: partial blueprints preserve rotated topology, costs, persistence and atomic undo.")
	quit()

func context(state: Dictionary) -> Dictionary:
	var result={}
	for key in ["site","links"]:
		if state.has(key): result[key]=state[key]
	return result
