extends "res://tests/test_case.gd"
## PF-90: the placement preview marks the tile where the operator will stand, for machines of any footprint and turn.
const Model=preload("res://game/sim/simulation.gd")

func run() -> void:
	var model=Model.new()
	model.start_business(1,1,true)
	var cell:=Vector2i(2,2)
	for rotation in 4:
		for footprint in [Vector2i(1,1),Vector2i(2,1),Vector2i(3,2)]:
			var staged=Model.new()
			staged.start_business(1,1,true)
			staged.s.stations.clear()
			staged.s.stations.append({"cell":[cell.x,cell.y],"rotation":rotation,"footprint":[footprint.x,footprint.y],"kind":0})
			check(Model.service_tile(cell,rotation,footprint)==staged.service_cell(0),"Preview access tile matches the operator tile at rotation %d, footprint %s." % [rotation,str(footprint)])
	if failures.is_empty(): print("PASS: access marker %d checks: PF-90" % checks)
	quit(0 if failures.is_empty() else 1)
