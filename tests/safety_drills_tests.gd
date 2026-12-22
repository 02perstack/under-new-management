extends "res://tests/test_case.gd"
## #448: emergency drills. Scenarios are defined; a drill reads the live floor and crew; the debrief lists
## gaps and fixes in plain, non-graphic words; fixing the gaps shows on the next run; nothing else moves.
const Model=preload("res://game/sim/simulation.gd")
const Drills=preload("res://game/sim/safety_drills.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(Drills.SCENARIOS.size()>=4 and Drills.SCENARIOS.values().all(func(s): return s.needs.all(func(n): return Drills.GAPS.has(n))),"scenarios defined, each need has a debrief line and fix")
	check(Drills.debrief(m,"fire").is_empty(),"no debrief before a drill")
	var untouched: String=JSON.stringify([m.s.cash,m.s.minute,m.s.completed,m.s.workers.map(func(w): return w.get("wellbeing",{}))])
	check(Drills.run(m,"fire").contains("3 gaps"),"unprepared fire drill finds three gaps")
	check(JSON.stringify([m.s.cash,m.s.minute,m.s.completed,m.s.workers.map(func(w): return w.get("wellbeing",{}))])==untouched,"a drill moves no money, time, work or morale")
	var first: Dictionary=Drills.debrief(m,"fire")
	check(first.gaps.size()==3 and first.seconds==Drills.SCENARIOS.fire.seconds+3*Drills.GAP_SECONDS,"gaps cost response time")
	# Prepare: warden on shift, alarm tested, a clear marked route (from the hazard model).
	check(Drills.assign(m,"wardens",0).contains("named") and Drills.assign(m,"wardens",0).contains("Already"),"warden named once")
	Drills.prepare(m,"alarm_tested",true)
	check(not Drills.route_clear(m),"an unmarked route is not clear")
	var tile: Array=[]
	for y in m.MAX_SITE_SIZE:
		for x in m.MAX_SITE_SIZE:
			if not tile.is_empty() or not m.floor_has(Vector2i(x,y)): continue
			Hazards.mark_egress(m,[[x,y]])
			if Drills.route_clear(m): tile=[x,y]
	check(not tile.is_empty(),"a free floor tile marks a clear route")
	check(Drills.run(m,"fire").contains("0 gaps"),"prepared drill finds no gaps")
	var second: Dictionary=Drills.debrief(m,"fire")
	check(second.gaps.is_empty() and second.closed.size()==3 and second.seconds<first.seconds,"the debrief shows the gaps closed and a faster response")
	check(Hazards.place(m,"Pallet","pallet",tile,100).contains("placed") and not Drills.route_clear(m),"a pallet on the route is seen by the drill")
	check(Drills.run(m,"fire").contains("1 gap,") and Drills.debrief(m,"fire").gaps[0].gap=="route","blocked route reported as the gap")
	# Debrief language: conditions and actions, no graphic harm.
	var words: String=JSON.stringify(Drills.GAPS).to_lower()+JSON.stringify(Drills.SCENARIOS).to_lower()
	for banned in ["blood","burn","dead","death","died","kill","injur","wound","fatal","screams"]: check(not words.contains(banned),"no graphic harm: "+banned)
	# Save and load.
	check(Drills.valid_state(m.s) and Model.valid_systems(m.s),"state valid and registered")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Drills.valid_state(copy.s) and JSON.stringify(Drills.debrief(copy,"fire"))==JSON.stringify(Drills.debrief(m,"fire")),"debrief survives save and load")
	copy.s[Drills.KEY].runs[0].gaps.append("spill_kit")
	check(not Model.valid_systems(copy.s),"a gap the scenario does not have is rejected")
	var source: String=FileAccess.get_file_as_string("res://game/sim/safety_drills.gd")
	for banned in ["randf","randi","RandomNumberGenerator","shuffle"]: check(not source.contains(banned),"no random source: "+banned)
	for text in english(source): check(L.TABLES.any(func(t): return t.has(text)),"Spanish: "+text)
	if failures.is_empty(): print("Safety drills: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)

## Player-visible sentences in a source: double-quoted literals that start with a capital or %s and hold a space.
static func english(source: String) -> Array:
	var found: Array=[]
	var re:=RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"")
	for hit in re.search_all(source):
		var text: String=hit.get_string(1)
		if not text.begins_with("res://") and text not in found: found.append(text)
	return found
