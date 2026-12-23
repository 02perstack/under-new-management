extends "res://tests/test_case.gd"
## ACC-1860, ACC-1861: the module player. The save section method_modules keeps small, validated attempt books; the player
## screen opens a module from the case files, takes the player's numbers, marks them, saves the evidence and shows the result.
const Model=preload("res://game/sim/simulation.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Player=preload("res://game/ui/module_player.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")

func find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name,true,false)

## Every name and word in a scenario's data.
func data_words(value) -> Array:
	if value is String: return [value]
	var out: Array=[]
	if value is Dictionary:
		for key in value: out.append_array([str(key)]+data_words(value[key]))
	elif value is Array:
		for entry in value: out.append_array(data_words(entry))
	return out

func run() -> void:
	L.install()
	L.select_locale("en")
	var m: Dictionary=Module.load_file(Module.DIR+"framework-example.json").module
	var model=Model.new()
	model.start_business(1)
	check(Modules.valid_state(model.s) and not model.s.has(Modules.KEY),"an old save with no section is valid and stays without one")
	# Marking and saving.
	var wrong: Dictionary=Modules.attempt(model,m,"s1",{"values":{"mtbf":300}},"en")
	check(wrong.metrics["misconception.average_failed_only"] and wrong.items[0].explain.contains("failed lives only"),"a known slip is named")
	var right: Dictionary=Modules.attempt(model,m,"s1",{"values":{"mtbf":900}},"en")
	check(right.metrics["ok.mtbf"] and model.s[Modules.KEY]["framework-example"].attempts.size()==2,"both attempts are saved")
	check(Modules.attempt(model,m,"nope",{},"en").has("error"),"an unknown scenario is refused")
	for i in 30: Modules.attempt(model,m,"s2",{"values":{"availability":0.5}},"en")
	var saved: Dictionary=model.s[Modules.KEY]["framework-example"]
	check(saved.attempts.size()==Modules.MAX_ATTEMPTS and Rubric.latest(saved).has("s1") and Rubric.latest(saved).has("s2"),"the book is capped, and the latest attempt of each scenario is kept")
	check(Rubric.first(saved).attempts[0].metrics["misconception.average_failed_only"],"ACC-4100: the first attempt of a scenario survives the cap")
	for id in Module.list(): check((Module.load_file(Module.DIR+id+".json").module.scenarios.size()+1)*2<=Modules.MAX_ATTEMPTS,"ACC-4100: the cap leaves room for the first and latest attempt of every scenario: "+id)
	check(JSON.stringify(model.s[Modules.KEY]).length()<2500,"the section is small: %d bytes" % JSON.stringify(model.s[Modules.KEY]).length())
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and Modules.valid_state(restored) and model.validate_state(),"the section survives a save round trip")
	for bad in [{"nope":{"attempts":[]}},{"framework-example":{"attempts":[{"n":1,"scenario":"zz","metrics":{},"minute":0}]}},{"framework-example":{"attempts":[{"n":1,"scenario":"s1","metrics":{"x":[1]},"minute":0}]}},{"framework-example":{"attempts":[]," extra":1}},"text"]:
		check(not Modules.valid_state({Modules.KEY:bad}),"crafted section refused: "+JSON.stringify(bad))
	# The screen: reachable from the case files, takes numbers, saves, shows feedback.
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	CasesUi.show_list(game)
	check(game.report_links.get_children().any(func(b): return b.text==L.t("Method modules (draft, not reviewed)")),"the case files link to the module list")
	Player.show_list(game)
	check(game.report_text.text.contains("Research-based, not reviewed by a qualified person") and game.report_links.get_children().size()>=Module.list().size()-1 and not game.report_links.get_children().any(func(b): return b.text.begins_with("FRAMEWORK EXAMPLE")) and not game.report_text.text.contains("FRAMEWORK EXAMPLE"),"the list shows the method modules with their label and not the framework example")
	var dialog: AcceptDialog=Player.open(game,"framework-example")
	await process_frame
	var box: LineEdit=find(dialog,"item_mtbf")
	check(box!=null and find(dialog,"CheckButton").custom_minimum_size.y>=44,"the calculation task has an entry box and a 44-pixel check button")
	var page: Node=box.get_parent().get_parent()
	check(find(dialog,"TaskRibbon").get_index()<find(dialog,"TaskCard").get_index() and find(dialog,"TaskCard").get_index()<find(dialog,"CheckButton").get_index(),"ACC-3746: the task leads, then its facts, then the work")
	check(find(dialog,"InstructorPack").get_index()==page.get_child_count()-1,"ACC-3746: the answers come last")
	box.text="300"
	find(dialog,"CheckButton").pressed.emit()
	await process_frame
	var text: String=" ".join(dialog.find_children("*","Label",true,false).map(func(l): return l.text))
	check(find(dialog,"Compare_calc")==null,"ACC-4100: one try has nothing to compare")
	check(find(dialog,"Weakest")!=null and find(dialog,"Practise").custom_minimum_size.y>=44,"ACC-4101: the weakest outcome has a practice button")
	check(text.contains("Not tried yet.") and text.contains("0 of 1 correct") and text.contains("Needs another look") and text.contains("failed lives only"),"wrong work shows the explanation in words")
	check(text.contains(Module.scenario(m,"s1").task.items[0].label.en+": Needs another look") and not text.contains("mtbf: "),"the feedback names the question, not its data name")
	check(game.model.s[Modules.KEY]["framework-example"].attempts.size()==1,"the screen saves the attempt")
	find(dialog,"item_mtbf").text="900"
	find(dialog,"CheckButton").pressed.emit()
	await process_frame
	text=" ".join(dialog.find_children("*","Label",true,false).map(func(l): return l.text))
	check(text.contains("1 of 1 correct") and text.contains("Your progress") and text.contains("MTBF is the average life of the units that failed"),"right work is marked, progress and the misconception are shown")
	check(find(dialog,"Compare_calc").text=="First saved try: Not yet. Latest try: Partly. That is better than before.","ACC-4100: two tries are compared in words")
	check(find(dialog,"Practise")==null,"ACC-4101: nothing tried falls short, so nothing to practise")
	find(dialog,"item_mtbf").text="300"
	find(dialog,"CheckButton").pressed.emit()
	await process_frame
	find(dialog,"scenario_s2").pressed.emit()
	await process_frame
	var attempts: String=JSON.stringify(game.model.s[Modules.KEY])
	find(dialog,"Practise").pressed.emit()
	for frame in 3: await process_frame
	check(find(dialog,"item_mtbf")!=null and find(dialog,"item_mtbf").text=="" and find(dialog,"scenario_s1").has_focus() and page.get_parent().scroll_vertical==0,"ACC-4101: Practise opens the weak scenario empty, from the top, with the keyboard on it")
	check(JSON.stringify(game.model.s[Modules.KEY])==attempts,"ACC-4100: looking and opening practice change no attempt")
	find(dialog,"scenario_s3").pressed.emit()
	await process_frame
	check(find(dialog,"Register")!=null and find(dialog,"scenario_s3").custom_minimum_size.y>=44,"a register task shows the register table")
	dialog.queue_free()
	for frame in 2: await process_frame
	var ma1: AcceptDialog=Player.open(game,"ma1-asset-criticality")
	await process_frame
	find(ma1,"scenario_s3").pressed.emit()
	await process_frame
	var ma1_text: String=" ".join(ma1.find_children("*","Label",true,false).map(func(l): return l.text))
	check(find(ma1,"Register")!=null and ma1_text.contains("20 hours of planned service") and ma1_text.contains("Scoring guide"),"a real module shows its facts sheet and register")
	ma1.queue_free()
	for frame in 2: await process_frame
	var wa1: AcceptDialog=Player.open(game,"wa1-slotting")
	find(wa1,"scenario_s2").pressed.emit()
	await process_frame
	find(wa1,"Register").checked.emit({})
	await process_frame
	check(wa1.find_children("*","Label",true,false).any(func(l): return l.text==L.t("Your plan does not pass yet. Fix what is not met.")),"a plan without costs is not called cheap")
	wa1.queue_free()
	for frame in 2: await process_frame
	var qu1: AcceptDialog=Player.open(game,"qu1-control-charts")
	for pair in [["s1",1],["f1",2]]:
		find(qu1,"scenario_"+pair[0]).pressed.emit()
		for frame in 2: await process_frame
		var charts: Array=qu1.find_children("*","Control",true,false).filter(func(part): return part.get_script()==load("res://game/ui/page_chart.gd"))
		var told: Array=[] # the numbers after the colon of each reading line of the sheet
		for line in Module.scenario(Module.load_file(Module.DIR+"qu1-control-charts.json").module,pair[0]).sheet.slice(0,pair[1]): told.append_array(Array(line.en.get_slice(": ",1).split(", ")).map(func(word): return float(word)))
		check(charts.size()==1 and charts[0].data.values==told,"ACC-3745: the control chart lesson plots the readings its sheet lists: "+pair[0])
		check(charts.size()==1 and charts[0].legend.is_empty(),"the plot does not give the limits away")
	qu1.queue_free()
	for frame in 2: await process_frame
	L.select_locale("es")
	var es: AcceptDialog=Player.open(game,"framework-example")
	await process_frame
	text=" ".join(es.find_children("*","Label",true,false).map(func(l): return l.text))
	check(text.contains("Borrador, no revisado por una persona cualificada; fuentes aún sin registrar") and not text.contains("Draft, not reviewed by a qualified person; sources not yet recorded"),"the screen shows Spanish when Spanish is chosen")
	check(find(es,"CheckButton").text!="Check my answer","screen words are translated")
	# ACC-4284: every figure name and word a shipped module shows as data has Spanish; codes such as A or H1 stay.
	for id in Module.list():
		var shipped: Dictionary=Module.load_file(Module.DIR+id+".json").module
		var untouched: String=JSON.stringify(shipped)
		for s in shipped.scenarios+[shipped.follow_up_case]:
			if s.has("sheet"): continue
			for word in data_words(s.get("data",{})): check(word.length()<=2 or word=="start" or L.has_spanish(word.left(1).to_upper()+word.substr(1).replace("_"," ")),"ACC-4284: %s %s has no Spanish for the figure \"%s\"" % [id,s.id,word])
			var shown: String="\n".join(Player.data_lines(s.get("data",{})))
			check(not shown.contains("_") and not shown.contains("{") and not shown.contains("true") and not shown.contains("false"),"ACC-4284: no raw data on the page: %s %s" % [id,s.id])
		check(JSON.stringify(shipped)==untouched,"showing the data does not change it: "+id)
	check(Player.data_lines({"fixed_cost":20000.0,"rate":0.1,"runs":[{"hours":200.0,"failed":true}],"scores":{"H1":[12.0,15.0]}})==(["Costo fijo: 20.000","Tasa: 0,1","Periodos en marcha:","  1. Horas 200, Averiado sí","Puntuaciones:","  H1: 12 · 15"] as Array[String]),"ACC-4284: names, numbers and yes or no are Spanish: "+str(Player.data_lines({"fixed_cost":20000.0,"rate":0.1,"runs":[{"hours":200.0,"failed":true}],"scores":{"H1":[12.0,15.0]}})))
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: module player %d checks: ACC-1860 ACC-1861 ACC-4100 ACC-4101 ACC-4284" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d module player checks failed." % failures.size())
		quit(1)
