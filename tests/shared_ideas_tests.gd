extends "res://tests/test_case.gd"
## ACC-6160 (#1756): wrong answers lead to the idea behind them, each idea says how many learners share it, and each has an activity.
const L=preload("res://game/ui/localization.gd")
const Ideas=preload("res://game/sim/shared_ideas.gd")
const Text=preload("res://game/sim/module_text.gd")
const Module=preload("res://game/sim/method_module.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")
const Tools=preload("res://game/ui/trainer_tools.gd")

var cases: Array=[]
var taken: int=0

func hazard(lesson: String, response: String, day: int) -> Dictionary:
	var entry: Dictionary=Hazards.find_case(lesson,cases)
	var made: Dictionary=Results.attempt(entry,entry.responses.filter(func(r): return r.id==response)[0])
	made.finished="2026-12-%02dT09:00:00" % day
	made.competency={"verified":false,"verified_by":null}
	return made

func lesson(id: String, ideas) -> Dictionary:
	taken+=1
	var body: Dictionary={"kind":"module","id":id,"title":id,"result":"not passed yet"}
	if ideas!=null: body.ideas=ideas
	return {"attempt_id":"m%d" % taken,"scenario":"module/"+id,"status":"completed","finished":"2026-12-01T09:00:00","lesson":body,"competency":{"verified":false,"verified_by":null}}

func learner(id: String, attempts: Array) -> Dictionary:
	var record: Dictionary={"version":1,"learner_id":id,"display_name":"Name of "+id,"attempts":attempts}
	check(Record.validate(record).is_empty(),"the record of %s is valid: %s" % [id,Record.validate(record)])
	return record

func run() -> void:
	L.install()
	L.select_locale("en")
	cases=Hazards.cases()
	links()
	var records: Array=counts()
	stored()
	await screen(records)
	if failures.is_empty(): print("PASS: %d shared idea checks: every wrong hazard answer has an idea, ideas are counted by learner, and each has an activity." % checks)
	quit(0 if failures.is_empty() else 1)

func links() -> void:
	var linked: Array=[]
	for idea in Ideas.hazard_ideas():
		linked.append_array(idea.answers)
		check(Text.has_both(idea.title) and Text.has_both(idea.explain) and idea.activity.en.size()==3 and idea.activity.es.size()==3 and int(idea.minutes) in range(3,11),idea.id+" has its words and a short activity in both languages")
	var wrong: Array=[]
	for entry in cases: for response in entry.responses: if not response.defensible: wrong.append("%s:%s" % [entry.id,response.id])
	linked.sort()
	wrong.sort()
	check(wrong.size()>30 and linked==wrong,"every hazard answer that is not defensible leads to one idea, and nothing else does: %s | %s" % [linked.filter(func(a): return not a in wrong),wrong.filter(func(a): return linked.count(a)!=1)])
	for id in Module.list():
		var module: Dictionary=Module.load_file(Module.DIR+id+".json").module
		check(module.misconceptions.size()<=Record.IDEAS_MAX,id+" fits the learner record")
		for idea in module.misconceptions:
			var row: Dictionary=Ideas.of_module(module,idea,2,3,"es")
			check(row.steps.size()==3 and not Module.scenario(module,row.scenario).is_empty() and not row.title.is_empty() and not row.explain.is_empty(),"%s: %s has an activity with a task of its lesson" % [id,idea.id])

func counts() -> Array:
	var records: Array=[
		learner("a",[hazard("machine-guarding","keep-running",1),hazard("electrical-hazard","tape-and-continue",2),lesson("le12-bottleneck",["biggest_pile"])]),
		learner("b",[hazard("electrical-hazard","tape-and-continue",3),hazard("hot-work","quick-weld",4),lesson("le12-bottleneck",["biggest_pile","any_faster"])]),
		learner("c",[hazard("machine-guarding",Hazards.find_case("machine-guarding",cases).responses.filter(func(r): return r.defensible)[0].id,1),hazard("machine-guarding","keep-running",2),lesson("le12-bottleneck",[])]),
		learner("d",[lesson("le12-bottleneck",null)])]
	var found: Array=Ideas.shared(records)
	var by_id:={}
	for row in found: by_id[row.id]=row
	check(by_id.keys().size()==2 and by_id.has("after_the_work") and by_id.has("le12-bottleneck:biggest_pile"),"only ideas of two learners or more are shown: "+str(by_id.keys()))
	check(by_id.after_the_work.learners==2 and by_id.after_the_work.asked==3,"two lessons with one idea count a learner once, and a first right answer is not a wrong idea: "+str(by_id.after_the_work))
	check(by_id["le12-bottleneck:biggest_pile"].learners==2 and by_id["le12-bottleneck:biggest_pile"].asked==3,"a lesson kept without its ideas is not counted as free of them")
	check(Ideas.shared(records+[records[0].duplicate(true)])==found,"a file read twice changes nothing")
	check(not JSON.stringify(found).contains("Name of"),"no names go out")
	return records

## The first tries count, so an idea that was put right later is still known to the trainer.
func stored() -> void:
	var module: Dictionary=Module.load_file(Module.DIR+"le12-bottleneck.json").module
	var idea: Dictionary=module.misconceptions.filter(func(m): return m.id=="biggest_pile")[0]
	var at: String=str(idea.exposed_by[0])
	var book: Dictionary={"attempts":[{"n":1,"scenario":at,"metrics":{"misconception.biggest_pile":true},"minute":0},{"n":2,"scenario":at,"metrics":{},"minute":0}]}
	check(Ideas.of_book(module,book)==["biggest_pile"],"the first try names the idea: "+str(Ideas.of_book(module,book)))
	book.attempts.reverse()
	check(Ideas.of_book(module,book)==[],"a slip in a later try is not the idea somebody came with")
	for bad in ["biggest_pile",[1],["x".repeat(41)],range(21).map(str)]:
		var record: Dictionary={"version":1,"learner_id":"x","display_name":"","attempts":[lesson("le12-bottleneck",bad)]}
		check(Record.validate(record)=="bad lesson","refused: "+str(bad).left(40))

func press(game, label: String) -> void:
	for link in game.report_links.find_children("*","Button",true,false):
		if link.text.begins_with(label) and not link.is_queued_for_deletion():
			link.pressed.emit()
			return
	check(false,"no button "+label)

func screen(records: Array) -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.close_menu()
	game.report_dialogs.show_cohort_view()
	press(game,"Wrong ideas that learners share")
	check(game.report_text.text.contains("No idea is shared by two learners yet."),"an empty class is told what to do: "+game.report_text.text)
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		root.size=size
		Tools.show_ideas(game,records,game.report_dialogs.show_cohort_view)
		await process_frame
		await process_frame
		check(game.get_viewport_rect().encloses(game.report_panel.get_global_rect()),"the page fits %s" % size)
	check(game.report_text.text.contains("2 of 3 learners who met it"),"the page says how many share the idea: "+game.report_text.text)
	check(game.session_panels.briefing.find_children("*","",true,false).any(func(node): return node.get("kind")=="chances"),"the ideas are drawn as one simple picture")
	press(game,"Activity, 5 min: It can wait until the work is done")
	check(game.report_text.text.contains("Draw a line for the shift.") and game.report_text.text.contains("The correction: "),"one press opens the activity: "+game.report_text.text)
	press(game,"Back")
	press(game,"Activity, 5 min: "+str(Module.load_file(Module.DIR+"le12-bottleneck.json").module.misconceptions.filter(func(m): return m.id=="biggest_pile")[0].title.en))
	press(game,"Open the task in the lesson")
	await process_frame
	var player=game.get_node_or_null("ModulePlayer")
	check(player!=null,"a lesson's own task opens from the activity")
	if player!=null: player.free()
	L.select_locale("es")
	Tools.show_ideas(game,records,game.report_dialogs.show_cohort_view)
	check(game.report_text.text.contains("Puede esperar a que termine el trabajo") and not game.report_text.text.contains("learners"),"the page is in Spanish: "+game.report_text.text)
	press(game,"Actividad, 5 min: Puede esperar")
	check(game.report_text.text.contains("Dibuja una línea para el turno."),"the activity is in Spanish")
	L.select_locale("en")
	game.free()
