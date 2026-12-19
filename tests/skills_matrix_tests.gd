extends SceneTree
## ACC-320: skills matrix, single points of failure, absence cover and suggested training.

const Model=preload("res://game/sim/simulation.gd")
const Skills=preload("res://game/sim/skills_matrix.gd")
const People=preload("res://game/sim/people.gd")
var failures: Array[String]=[]
var checks: int=0

func check(ok: bool, what: String) -> void:
	checks+=1
	if not ok: failures.append(what)

func _initialize() -> void:
	var crew: Array=[{"name":"A","skills":[0,1]},{"name":"B","skills":[0]},{"name":"C","skills":[2]},{"name":"D","skills":[0,1,2]}]
	var kinds: Array=[0,1,2]
	var cells: Dictionary=Skills.matrix(crew,kinds).cells
	check(cells[0].A and cells[0].B and not cells[0].C and cells[0].D and cells[2].C and not cells[2].A,"matrix cells")
	var rows: Array=Skills.coverage(crew,kinds)
	check(not rows[0].single_point and not rows[1].single_point and not rows[2].single_point,"every process has two qualified")
	crew[3].departed=true
	rows=Skills.coverage(crew,kinds)
	check(rows[1].single_point and rows[2].single_point and not rows[0].single_point,"leaver makes stages 1 and 2 single points")
	check(Skills.coverage(crew,kinds,["C"])[2].uncovered and not Skills.coverage(crew,kinds,["A"])[0].uncovered,"named absence leaves stage 2 uncovered")
	var scenarios: Array=Skills.absence_scenarios(crew,kinds)
	check(scenarios.size()==3 and scenarios[0].uncovered==[1] and scenarios[1].uncovered.is_empty() and scenarios[2].uncovered==[2],"single-absence scenarios")
	# Suggestion only: fewest skills first, one new skill each, nothing mutated.
	var before: String=JSON.stringify(crew)
	var plan: Array=Skills.suggest_training(crew,kinds)
	check(plan.size()==2 and plan[0].kind==1 and plan[0].worker=="B" and plan[1].kind==2 and plan[1].worker=="A","suggestion picks fewest-skill workers, once each")
	check(JSON.stringify(crew)==before,"suggestion does not change workers")
	crew[0].skills=[0,1,3]
	check(Skills.suggest_training(crew,[2]).all(func(row): return row.worker!="A"),"nobody past the skill cap")
	var model=Model.new()
	model.start_business(1)
	var snap: String=JSON.stringify(model.s)
	var result: Dictionary=Skills.from_model(model)
	check(result.matrix.workers.size()==4 and result.coverage.size()==model.workplace_stages().size() and JSON.stringify(model.s)==snap,"model adapter reads without writing")
	model.s.workers[2].incident_absences=[[0,100]]
	check("%s" % model.s.workers[2].name in Skills.absent_now(model),"existing incident absence is read")
	# #119: staffing actions are limited to what the matrix lists.
	var cutters: Array=model.s.workers.filter(func(worker): return 0 in worker.skills)
	var options: Array=Skills.staffing_options(model,0).filter(func(option): return option.action=="overtime")
	check(options.size()==cutters.size() and options.all(func(option): return 0 in model.s.workers[option.worker].skills),"overtime options are exactly the qualified people")
	var other: int=model.s.workers.find_custom(func(worker): return 0 not in worker.skills)
	if other>=0: check(Skills.staff(model,0,"overtime",other).begins_with("Refused"),"unqualified worker cannot be staffed")
	var cash: float=model.s.cash
	var who: int=int(options[0].worker)
	var booked: String=Skills.staff(model,0,"overtime",who,60)
	check(booked.contains("approved") and model.s.cash==cash-int(options[0].cost) and cash-model.s.cash==ceili(60*model.worker_wage(model.s.workers[who])*1.5),"overtime books 60m at time and a half")
	check(Skills.staffing_options(model,0).filter(func(option): return option.action=="overtime" and option.worker==who).is_empty()==(60+60>People.OVERTIME_LIMIT) and Skills.staff(model,0,"overtime",who,120).begins_with("Refused"),"overtime limit applies per person")
	var restricted: int=int(Skills.staffing_options(model,0).filter(func(option): return option.action=="overtime")[0].worker)
	People.set_restricted(model,restricted,["operators"],1,"test")
	check(Skills.staffing_options(model,0).any(func(option): return option.worker==restricted),"restriction ending this shift does not bar the target shift")
	People.set_restricted(model,restricted,["operators"],2,"test")
	check(not Skills.staffing_options(model,0).any(func(option): return option.worker==restricted and option.action=="overtime"),"restriction running into the target shift bars overtime")
	# #1288: successors come from practice evidence only; qualified and departed people are not listed.
	var pool: Array=[{"name":"Q","skills":[2]},{"name":"P","skills":[0],"practice":{"kind":2,"remaining":0}},{"name":"R","skills":[0],"practice":{"kind":2,"remaining":15}},{"name":"S","skills":[0],"practice":{"kind":1,"remaining":5}},{"name":"T","skills":[0]},{"name":"L","skills":[0],"departed":true}]
	var succession: Array=Skills.successors(pool,[2])[0].successors
	var readiness: Dictionary={}
	for row in succession: readiness[row.worker]=row.readiness
	check(readiness=={"P":"awaiting_sign_off","R":"in_practice","S":"untrained","T":"untrained"},"successors read practice evidence per process: %s" % str(readiness))
	check(succession[0].worker=="P" and succession[1].worker=="R","awaiting sign-off ranks before in practice")
	check(Skills.from_model(model).has("successors"),"model adapter includes successors")
	print("Skills matrix: %d checks, %d failures." % [checks,failures.size()])
	for failure in failures: print("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)
