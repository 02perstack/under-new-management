extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	var original=Model.new()
	var blueprint=LayoutTools.from_model(original,"First factory")
	# The real blueprint file round trip converts integer fields to JSON numbers.
	var serialized: Dictionary=JSON.parse_string(JSON.stringify(blueprint))
	var target=Model.new()
	target.start_business(0)
	var baseline=target.copy_model()
	var bad=serialized.duplicate(true)
	bad.stations[2].cell=bad.stations[0].cell
	if not LayoutTools.apply_to(target,bad).contains("could not") or target.s!=baseline.s:
		printerr("Failed blueprint modified the factory.")
		quit(1)
		return
	if not LayoutTools.apply_to(target,serialized).is_empty() or target.s.stations.size()!=3:
		printerr("Valid blueprint did not build all three stations.")
		quit(1)
		return
	if target.s.cash!=baseline.s.cash-5400 or not target.validate_state():
		printerr("Built blueprint has invalid costs or floor.")
		quit(1)
		return
	target.undo_layout()
	if target.s.cash!=baseline.s.cash or not target.s.stations.is_empty() or not baseline.s.stations.is_empty():
		printerr("Undo did not restore the floor and cost, or baseline was changed.")
		quit(1)
		return
	target.redo_layout()
	target.dismantle_station(0)
	target.undo_layout()
	target.undo_layout()
	target.redo_layout()
	target.redo_layout()
	if target.s.stations.size()!=2 or target.s.cash!=baseline.s.cash-5400+720 or not target.validate_state():
		printerr("Multi-step undo and redo lost layout or cash state.")
		quit(1)
		return
	target.undo_layout()
	target.dismantle_station(1)
	if target.redo_layout()=="Layout change redone.":
		printerr("A new edit did not invalidate redo history.")
		quit(1)
		return
	var stem="user://blueprint_test_%d" % Time.get_ticks_usec()
	var legacy_path=stem+"_legacy.json"
	var library_path=stem+"_library.json"
	var legacy_file=FileAccess.open(legacy_path,FileAccess.WRITE)
	if legacy_file==null:
		printerr("Could not create legacy test fixture.")
		quit(1)
		return
	legacy_file.store_string(JSON.stringify(blueprint))
	legacy_file.close()
	var library=LayoutTools.load_library(library_path,legacy_path)
	var imported: bool=library.size()==1 and library[0].name=="First factory"
	var second=LayoutTools.from_model(original,"Second factory")
	var added: bool=LayoutTools.upsert(library,second)==1
	var written: bool=LayoutTools.write_library(library,library_path)
	var replacement=LayoutTools.from_model(original,"FIRST FACTORY")
	var replaced: bool=LayoutTools.upsert(library,replacement)==0
	written=LayoutTools.write_library(library,library_path) and written
	var restored=LayoutTools.load_library(library_path,legacy_path)
	var damaged=FileAccess.open(library_path,FileAccess.WRITE)
	damaged.store_string("{")
	damaged.close()
	var recovered=LayoutTools.load_library(library_path,legacy_path)
	var rewritten: bool=LayoutTools.write_library(recovered,library_path)
	var backup_kept: bool=LayoutTools.read_library(library_path+".backup")!=null
	var damaged_kept: bool=FileAccess.get_file_as_string(library_path+".damaged")=="{"
	for path in [legacy_path,library_path,library_path+".backup",library_path+".damaged"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not imported or not added or not written or not replaced or restored.size()!=2 or restored[0].name!="FIRST FACTORY" or restored[1].name!="Second factory":
		printerr("Legacy import, independent slots or named replacement failed.")
		quit(1)
		return
	if recovered.size()!=2 or not rewritten or not backup_kept or not damaged_kept:
		printerr("A damaged blueprint library did not recover from its backup.")
		quit(1)
		return
	print("PASS: blueprint library migration, named replacement, atomic build, cost, Ghost independence and undo.")
	quit()
