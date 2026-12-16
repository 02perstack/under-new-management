extends "res://tests/test_case.gd"
## #447: ergonomic conditions. Reach, force, repetition and layout carry each change the demand score;
## design changes lower it; exposure builds shift by shift and the proposed design shows the difference.
const Model=preload("res://game/sim/simulation.gd")
const Ergo=preload("res://game/sim/safety_ergonomics.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	var heavy: Dictionary={"reach_cm":65,"force_kg":22,"reps_hour":650,"carry_m":25}
	check(Ergo.exposure_series(m,0,3,120).is_empty() and Ergo.options(m,0,120).is_empty(),"no task recorded, no exposure shown")
	check(Ergo.describe(m,0,{"reach_cm":-1,"force_kg":0,"reps_hour":0,"carry_m":0}).contains("whole numbers"),"bad demands refused")
	check(Ergo.describe(m,0,heavy).contains("12 of 12"),"worst task scores 12")
	# Each demand moves the score on its own.
	for demand in Ergo.DEMANDS:
		var lighter: Dictionary=heavy.duplicate()
		lighter[demand]=0
		check(Ergo.score(lighter)==9,"lowering %s alone lowers the score by its band" % demand)
	# Exposure over time.
	var series: Array=Ergo.exposure_series(m,0,5,120,["lift_assist"])
	check(series.size()==5 and series[0].current==Ergo.per_shift(Ergo.task(m,0),[],120),"first shift is one shift of exposure")
	var rising: bool=true
	for i in range(1,series.size()): rising=rising and series[i].current>series[i-1].current
	check(rising,"exposure builds shift by shift")
	check(series[4].proposed<series[4].current,"the proposed change shows less exposure over time")
	# Options are ranked by points saved and carry the hazard model's lifting controls.
	var opts: Array=Ergo.options(m,0,120)
	check(opts.size()==4 and opts[0].saved>=opts[3].saved,"four changes, largest saving first")
	check(Ergo.CHANGES.lift_assist.title==Hazards.KINDS.lifting.controls.lift_assist.title and Ergo.CHANGES.lift_assist.cost==Hazards.KINDS.lifting.controls.lift_assist.cost,"lift assist matches the hazard model")
	check(Ergo.CHANGES.rotation.title==Hazards.KINDS.lifting.controls.rotation.title and Ergo.CHANGES.rotation.cost==Hazards.KINDS.lifting.controls.rotation.cost,"rotation matches the hazard model")
	var before: int=Ergo.per_shift(Ergo.task(m,0),Ergo.task(m,0).changes,120)
	check(Ergo.apply(m,0,"move_rack").contains("9 of 12") and Ergo.apply(m,0,"move_rack").contains("already"),"layout change lowers carry and is made once")
	check(Ergo.per_shift(Ergo.task(m,0),Ergo.task(m,0).changes,120)<before,"made change lowers exposure per shift")
	Ergo.apply(m,0,"rotation")
	check(Ergo.score(Ergo.with_changes(Ergo.task(m,0),Ergo.task(m,0).changes))==9 and Ergo.per_shift(Ergo.task(m,0),Ergo.task(m,0).changes,120)*2<=before,"rotation cuts minutes, not the task's demands")
	# Save and load.
	check(Ergo.valid_state(m.s) and Model.valid_systems(m.s),"state valid and registered")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Ergo.valid_state(copy.s) and JSON.stringify(Ergo.exposure_series(copy,0,3,120))==JSON.stringify(Ergo.exposure_series(m,0,3,120)),"same exposure after save and load")
	copy.s[Ergo.KEY].tasks["0"].changes.append("magic")
	check(not Model.valid_systems(copy.s),"corrupt change rejected on load")
	var source: String=FileAccess.get_file_as_string("res://game/sim/safety_ergonomics.gd")
	for banned in ["randf","randi","RandomNumberGenerator","shuffle"]: check(not source.contains(banned),"no random source: "+banned)
	for text in english(source): check(L.TABLES.any(func(t): return t.has(text)),"Spanish: "+text)
	if failures.is_empty(): print("Safety ergonomics: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)

## Player-visible sentences in a source: double-quoted literals that start with a capital or %s and hold a space.
static func english(source: String) -> Array:
	var found: Array=[]
	var re:=RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"")
	for hit in re.search_all(source):
		var text: String=hit.get_string(1)
		if not text.begins_with("res://") and text not in found: found.append(text)
	return found
