extends "res://tests/test_case.gd"
## #146 curriculum catalogue over existing cases.

const Cat=preload("res://game/sim/curriculum_catalogue.gd")

func run() -> void:
	var cat=Cat.load_catalogue()
	assert(Cat.problem(cat)=="","shipped catalogue is consistent: "+Cat.problem(cat))
	assert(cat.tracks==["frontline","manager","executive","mba"])
	for t in cat.tracks:
		var cases=Cat.track_cases(cat,t)
		assert(not cases.is_empty(),t+" has cases")
		for c in cases: assert(not c.objectives.is_empty())
	# order respects prerequisites inside a track
	var fl=Cat.track_cases(cat,"frontline").map(func(c): return c.scenario)
	assert(fl.find("parts-at-the-bench.json")<fl.find("fit-check.json"))
	# one case in two tracks is one identity with one primary track
	var in_two=cat.cases.filter(func(c): return c.tracks.size()>1)
	assert(not in_two.is_empty())
	for c in in_two: assert(cat.cases.filter(func(x): return x.scenario==c.scenario).size()==1 and c.primary_track in c.tracks)
	# missing metadata is reported, not guessed
	var files: Array=Array(DirAccess.get_files_at("res://Training/")).filter(func(f): return f.ends_with(".json") and f!="curriculum-catalogue.json")
	assert(Cat.untagged(cat,files).has("held-shipment.json") and Cat.untagged(cat,["x.json"])==["x.json"])
	# broken catalogues are refused
	var bad=cat.duplicate(true); bad.cases[0].objectives=[]
	assert(Cat.problem(bad).contains("objective"))
	bad=cat.duplicate(true); bad.cases[0].primary_track="mba"
	assert(Cat.problem(bad).contains("primary"))
	bad=cat.duplicate(true); bad.cases[0].prerequisites=["night-shift-fabrication.json"]
	assert(Cat.problem(bad).contains("cycle"))
	bad=cat.duplicate(true); bad.cases[1].prerequisites=["nope.json"]
	assert(Cat.problem(bad).contains("not in the catalogue"))
	bad=cat.duplicate(true); bad.cases[0].scenario="ghost.json"
	assert(Cat.problem(bad).contains("no scenario file"))
	print("PASS: curriculum catalogue tags cases once, orders tracks and reports untagged cases")
	quit(0)
