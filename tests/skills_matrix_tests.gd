extends SceneTree
## ACC-320: skills matrix, single points of failure, absence cover and suggested training.

const Model=preload("res://game/sim/simulation.gd")
const Skills=preload("res://game/sim/skills_matrix.gd")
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
	print("Skills matrix: %d checks, %d failures." % [checks,failures.size()])
	for failure in failures: print("FAIL: "+failure)
	quit(0 if failures.is_empty() else 1)
