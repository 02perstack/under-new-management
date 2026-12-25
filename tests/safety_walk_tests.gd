extends "res://tests/test_case.gd"
## #533: the hazard-hunt safety walk. Findings come from real floor conditions and stay hidden; thoughtful
## notes outscore fast clicking; the debrief lists what was missed and where to look; nothing rewards hiding.
const Model=preload("res://game/sim/simulation.gd")
const Walk=preload("res://game/sim/safety_walk.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(Walk.note(m,0,"layout","Pallet").contains("Start"),"no notes before a walk")
	Hazards.add_area(m,0,"guarding",4)
	Hazards.add_area(m,1,"spill",3)
	var cell: Vector2i=m.service_cell(0)
	Hazards.place(m,"Pallet","pallet",[cell.x,cell.y],100)
	check(Walk.start(m).contains("started") and Walk.start(m).contains("already"),"one walk at a time")
	var key: Array=m.s[Walk.KEY].key
	check(key.any(func(k): return k.station==0 and k.category=="equipment") and key.any(func(k): return k.station==1 and k.category=="materials") and key.any(func(k): return k.station==0 and k.category=="layout"),"findings come from the real conditions")
	check(Walk.debrief(m).is_empty(),"findings stay hidden until the walk ends")
	# Thoughtful player: right machine and category with a reason.
	var careful=Model.new()
	careful.s=JSON.parse_string(JSON.stringify(m.s))
	for k in key: Walk.note(careful,int(k.station),k.category,"Seen and asked about")
	var good: Dictionary=Walk.finish(careful)
	check(good.found==good.total and good.missed.is_empty() and good.score==good.best,"careful walk finds everything")
	# Fast clicker: notes every machine with one category until the cap.
	var fast=Model.new()
	fast.s=JSON.parse_string(JSON.stringify(m.s))
	var stopped: bool=false
	for station in fast.s.stations.size():
		for category in ["exposure","organisation","layout","materials","equipment"]:
			if Walk.note(fast,station,category,"x").contains("full"): stopped=true
	check(stopped,"notes are capped, so clicking everything cannot sweep the floor")
	var quick: Dictionary=Walk.finish(fast)
	check(quick.score<good.score,"thoughtful findings score over fast clicking")
	check(quick.missed.all(func(row): return row.why in Walk.WHY.values()),"the debrief says where to look for each miss")
	check(Walk.note(careful,0,"layout","late").contains("Start"),"a closed walk takes no notes")
	var held: int=careful.s[Walk.KEY].notes.size()
	var first: Dictionary=careful.s[Walk.KEY].notes[0].duplicate()
	check(not Walk.take_back(careful,int(first.station),first.category) and not Walk.explain(careful,int(first.station),first.category,"Later") and careful.s[Walk.KEY].notes.size()==held and careful.s[Walk.KEY].notes[0]==first,"nor gives any back or changes its reason")
	check(Walk.note(m,0,"layout","").contains("why"),"a note needs a reason")
	check(Walk.note(m,0,"layout","Pallet at service side").contains("Noted") and Walk.note(m,0,"layout","again").contains("already"),"one note per place and kind")
	# A walk on a floor with nothing found: noting a concern scores zero, never negative.
	var empty=Model.new()
	empty.start_business(1)
	Walk.start(empty)
	Walk.note(empty,0,"materials","I think it smells odd")
	var nothing: Dictionary=Walk.finish(empty)
	check(nothing.score==0 and nothing.total==0 and nothing.not_found==1,"reporting is never penalised")
	check(L.has_spanish(Walk.NOTHING) and Walk.NOTHING.contains("no planted hazards"),"ACC-5733: a floor with nothing planted has a line of its own, in both languages")
	var source: String=FileAccess.get_file_as_string("res://game/sim/safety_walk.gd")
	for banned in ["minute)-","elapsed","seconds","speed","randf","randi","shuffle"]: check(not source.contains(banned),"no time or chance term: "+banned)
	# Save and load.
	check(Walk.valid_state(careful.s) and Model.valid_systems(careful.s),"state valid and registered")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(careful.s))
	check(JSON.stringify(Walk.debrief(copy))==JSON.stringify(Walk.debrief(careful)),"debrief survives save and load")
	copy.s[Walk.KEY].key[0].category="luck"
	check(not Model.valid_systems(copy.s),"corrupt finding rejected")
	for text in english(source): check(L.TABLES.any(func(t): return t.has(text)),"Spanish: "+text)
	if failures.is_empty(): print("Safety walk: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)

## Player-visible sentences in a source: double-quoted literals that start with a capital or %s and hold a space.
static func english(source: String) -> Array:
	var found: Array=[]
	var re:=RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"")
	for hit in re.search_all(source):
		var text: String=hit.get_string(1)
		if not text.begins_with("res://") and text not in found: found.append(text)
	return found
