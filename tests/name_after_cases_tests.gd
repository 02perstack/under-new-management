extends "res://tests/test_case.gd"
## Name-after-assessment cases for SPC, kanban, heijunka, standard work, 5S and poka-yoke (#244 #246 #242 #247 #240 #241;
## ACC-298 ACC-302 ACC-303 ACC-306 ACC-307 ACC-350). Each scenario loads and activates its case, the method name is
## hidden until the behaviour is shown, a wrong choice leaves it hidden, and the right one reveals it and survives a save.
## Reference numbers were worked by hand: kanban lead 25 with two containers serves 0/10/25/35/50 (20 min late), three are on time;
## standard work takt 420/70=6, overlapped cycle 6 with 2 units in process, serial 9; level mix ends 58 with B at 14, batch ends 50 with B at 30.

const Cases=preload("res://game/sim/name_after_cases.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const FiveS=preload("res://game/sim/five_s.gd")
const PokaYoke=preload("res://game/sim/poka_yoke.gd")
const L=preload("res://game/ui/localization.gd")

func load_case(id: String):
	var c: Dictionary=Cases.case_of(id)
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+c.scenario))
	check(not parsed.has("error"),c.scenario+" parses "+str(parsed.get("error","")))
	return parsed.get("model") if parsed.has("model") else null

func pick(id: String, label_part: String) -> int:
	var options: Array=Cases.case_of(id).options
	for i in options.size():
		if options[i].label.contains(label_part): return i
	return -1

func run() -> void:
	var ids: Array=Cases.cases().map(func(c): return c.id)
	check(ids==["spc","kanban","heijunka","standard_work","five_s","poka_yoke","kaizen","gemba"],"eight cases")
	var models: Dictionary={}
	for id in ids:
		var model=load_case(id)
		check(model!=null and Cases.active(model)==[id],id+": its scenario activates only its own case")
		if model==null: continue
		models[id]=model
		var c: Dictionary=Cases.case_of(id)
		check(Cases.shown_name(model,id)==c.title and not c.title.contains(c.name.split(" ")[0]),id+": the problem is shown, not the method")
	check(Cases.kanban_run(2,25,[0,10,20,30,40])=={"served":[0,10,25,35,50],"late":3,"delay":20} and Cases.kanban_run(3,25,[0,10,20,30,40]).late==0 and Cases.kanban_run(2,12,[0,10,20,30,40]).late==0,"kanban loop matches the hand-worked cases")
	# Calculation cases: wrong choices leave the name hidden, the right one reveals it.
	for row in [["spc","hold and look"],["kanban","3 containers"],["heijunka","Pairs"],["standard_work","unattended"]]:
		var id: String=row[0]
		var model=models[id]
		var right: int=pick(id,row[1])
		check(right>=0,id+": right option exists")
		for i in Cases.case_of(id).options.size():
			if i==right: continue
			check(not Cases.evaluate(model,id,i).passed,"%s: option %d is not enough" % [id,i])
		check(Cases.submit(model,id,(right+1)%Cases.case_of(id).options.size()).contains("Not yet") and not Cases.done(model,id),id+": a wrong choice keeps the name hidden")
		check(Cases.shown_name(model,id)==Cases.case_of(id).title,id+": still the problem title")
		var message: String=Cases.submit(model,id,right)
		check(Cases.done(model,id) and message.contains(Cases.case_of(id).name) and Cases.shown_name(model,id)==Cases.case_of(id).name,id+": shown, then named")
		check(Cases.valid_state(model.s),id+": record validates")
	check(Cases.sequence_run("AABBAABBAABB",4,2)=={"end":58,"first_b":14,"changes":5} and Cases.sequence_run("AAAAAABBBBBB",4,2)=={"end":50,"first_b":30,"changes":1} and not Cases.evaluate(models.heijunka,"heijunka",3).passed,"heijunka oracle: level ends 58 with B at 14, batch ends 50 with B at 30; threes miss the first-B limit (B at 18)")
	# 5S: the learner works the bench; the name appears only when all five practices are shown.
	var five=models.five_s
	check(not Cases.submit(five,"five_s").is_empty() and not Cases.done(five,"five_s"),"5S: an untouched bench shows nothing")
	for item in ["old_vice","boxes","rags","scrap_bar","spare_cable"]: FiveS.sort(five,"bench",item); FiveS.dispose(five,"bench",item)
	for item in ["hammer","gauge","jig"]: FiveS.set_in_order(five,"bench",item)
	FiveS.shine(five,"bench")
	check(not Cases.done(five,"five_s") and not Cases.submit(five,"five_s").contains("has a name"),"5S: four practices without a sustain audit is not yet")
	FiveS.audit(five,"bench")
	check(Cases.submit(five,"five_s").contains("5S") and Cases.done(five,"five_s"),"5S: named after the sustain audit")
	# Poka-yoke: target the worst step, challenge, keep in use.
	var poka=models.poka_yoke
	check(not Cases.submit(poka,"poka_yoke").contains("has a name"),"poka-yoke: no device, no name")
	var worst: String=PokaYoke.assessment(poka.s).worst
	var step: Dictionary={}
	for candidate in poka.s.poka_yoke.steps: if candidate.name==worst: step=candidate
	check(PokaYoke.install(poka,step.id,"interlock").is_empty(),"device fitted at the worst step")
	check(not Cases.done(poka,"poka_yoke") and not Cases.submit(poka,"poka_yoke").contains("has a name"),"poka-yoke: an unchallenged device is not enough")
	PokaYoke.challenge(poka,step.id)
	check(Cases.submit(poka,"poka_yoke").contains("Poka-yoke") and Cases.done(poka,"poka_yoke"),"poka-yoke: named after the challenge")
	# Practice map and campaign map callers.
	var rows: Array=ConceptIndex.build()
	for id in ids:
		var row: Array=rows.filter(func(r): return r.id=="method_"+id)
		check(row.size()==1 and not row[0].scenarios.is_empty() and Cases.case_of(id).title==row[0].name,id+": the practice map lists the scenario under the problem title")
		check(not row[0].name.to_lower().contains(Cases.case_of(id).name.split(" ")[0].to_lower()),id+": the practice map does not name the method")
	check(Cases.map_lines(models.spc).size()==8 and Cases.map_lines(models.spc)[0].contains("Statistical process control") and Cases.map_lines(five)[4].contains("5S"),"campaign map lists problems and names only the ones shown")
	await desk()
	if failures.is_empty(): print("PASS: name-after cases %d checks: ACC-298 ACC-302 ACC-303 ACC-306 ACC-307 ACC-350 name-after-assessment gating, scenarios, practice map, campaign map, desk page." % checks)
	quit(1 if not failures.is_empty() else 0)

func desk() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=load_case("kanban")
	game.ghost=game.model.copy_model()
	game.refresh()
	game.operations_desk.open_desk()
	var buttons: Array=game.report_links.get_children().filter(func(node): return node is Button)
	var entry: Array=buttons.filter(func(node): return node.text=="Problems to solve on this floor")
	check(not entry.is_empty(),"the safety and quality desk links to the problems")
	if entry.is_empty(): return
	entry[0].pressed.emit()
	check(game.report_text.text.contains("Why does the line starve downstream?") and not game.report_text.text.contains("Kanban"),"the page shows the problem and not the method")
	buttons=game.report_links.get_children().filter(func(node): return node is Button and node.text=="2 containers")
	buttons[0].pressed.emit()
	check(not Cases.done(game.model,"kanban") and game.report_text.text.contains("Why does the line starve downstream?"),"a wrong container count leaves it unnamed")
	buttons=game.report_links.get_children().filter(func(node): return node is Button and node.text=="3 containers")
	buttons[0].pressed.emit()
	check(Cases.done(game.model,"kanban") and game.report_text.text.contains("Kanban"),"the right count names the method on the page")
