extends "res://tests/test_case.gd"
## #450: psychosocial risk through work design. Five team factors, demands read from the crew model,
## design controls lower their factor, effects projected over several shifts, no person rated or diagnosed.
const Model=preload("res://game/sim/simulation.gd")
const Psy=preload("res://game/sim/safety_psychosocial.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	Wellbeing.ensure(m)
	var base: Dictionary=Psy.factors(m)
	check(base.keys()==Psy.FACTORS,"five team factors, no per-person rows")
	check(base.control==Psy.START and base.support==Psy.START and base.clarity==Psy.START and base.change==Psy.START,"untouched factors start in the middle")
	var rested: int=base.demands
	for worker in m.s.workers: worker.wellbeing.fatigue=700
	check(Psy.factors(m).demands==rested+2 or Psy.factors(m).demands==4,"tired crew raises demands, read from the crew model")
	var plan: Array=Psy.projection(m,6,["workload_cap","check_ins","role_cards"])
	check(plan.size()==6 and plan[5].current>plan[0].current,"high factors build pressure shift by shift")
	check(plan[5].proposed<plan[5].current,"design controls show a lower path over several shifts")
	var snapshot: String=JSON.stringify(m.s)
	check(Psy.projection(m,3).size()==3 and JSON.stringify(m.s)==snapshot,"projection changes nothing")
	check(Psy.put_in_place(m,"check_ins").contains("in place") and Psy.put_in_place(m,"check_ins").contains("already"),"a control is put in place once")
	check(Psy.factors(m).support==0,"check-ins lower the support factor")
	for control in Psy.CONTROLS: Psy.put_in_place(m,control)
	for worker in m.s.workers: worker.wellbeing.fatigue=0
	var eased: Array=Psy.projection(m,4,[],60)
	check(eased[3].current<60,"with every control and a rested crew, pressure eases from where it was")
	# Not diagnosis: the module names work, not people or conditions.
	var source: String=FileAccess.get_file_as_string("res://game/sim/safety_psychosocial.gd")
	var shown: String=(JSON.stringify(Psy.CONTROLS)+" "+str(Psy.FACTORS)).to_lower()
	for banned in ["depress","anxiety","burnout","disorder","mental illness","stress level","resilien"]: check(not shown.contains(banned),"no clinical label: "+banned)
	check(Psy.NOTE.contains("not a diagnosis"),"the screen note says it is not a diagnosis")
	# Save and load.
	check(Psy.valid_state(m.s) and Model.valid_systems(m.s),"state valid and registered")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Model.valid_systems(copy.s) and JSON.stringify(Psy.factors(copy))==JSON.stringify(Psy.factors(m)),"same factors after save and load")
	copy.s[Psy.KEY].controls.append("check_ins")
	check(not Model.valid_systems(copy.s),"duplicate control rejected")
	for banned in ["randf","randi","RandomNumberGenerator","shuffle"]: check(not source.contains(banned),"no random source: "+banned)
	for text in english(source): check(L.TABLES.any(func(t): return t.has(text)),"Spanish: "+text)
	if failures.is_empty(): print("Safety psychosocial: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)

## Player-visible sentences in a source: double-quoted literals that start with a capital or %s and hold a space.
static func english(source: String) -> Array:
	var found: Array=[]
	var re:=RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"")
	for hit in re.search_all(source):
		var text: String=hit.get_string(1)
		if not text.begins_with("res://") and text not in found: found.append(text)
	return found
