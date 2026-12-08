extends "res://tests/test_case.gd"
## ACC-301..305: the four methods are distinguishable, and the improvement-projects screen is reachable.
## Each probe breaks one method's CORE mechanism; only that method must refuse it. Removing the mechanism from
## a method turns its probe into an accepted step and fails here (and in that method's own suite).

const R=preload("res://game/sim/project_record.gd")
const Model=preload("res://game/sim/simulation.gd")

func button(game, label: String):
	for b in game.report_links.get_children():
		if b is Button and b.text==label: return b
	return null

func run() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for f in 3: await process_frame
	if game.shell.is_open(): game.shell.enter_session()
	game.launch_business(1)
	for f in 3: await process_frame
	var model=game.model
	model.s.minute=20

	# Distinct step sequences.
	var seqs: Array=[]
	for key in R.PATHS: seqs.append(R.method(key).STEPS)
	check(seqs.size()==4 and seqs[0]!=seqs[1] and seqs[1]!=seqs[2] and seqs[2]!=seqs[3] and seqs[0]!=seqs[3],"four different step sequences")
	check(R.method("pdca").STEPS.size()==4 and R.method("dmaic").STEPS.size()==5 and R.method("a3").STEPS.size()==5 and R.method("8d").STEPS.size()==8,"step counts 4/5/5/8")

	# Core-mechanism probes, each refused by its own method.
	R.open(model,"pdca","p","o")
	R.step(model,0,"plan",{"change":"c","base_d":20,"base_n":200,"scope_n":200,"predicted_rate":0.03})
	check(R.step(model,0,"plan",{"change":"c","base_d":20,"base_n":200,"scope_n":200,"predicted_rate":0.01})!="","PDCA: a prediction cannot be re-locked once recorded")
	R.open(model,"dmaic","d","o")
	R.step(model,1,"define",{"definition":"d","unit":"u","target_rate":0.05})
	R.step(model,1,"measure",{"gauge_agree":18,"gauge_trials":20,"gauge_ok":true,"base":[["A",0,100],["B",20,100]]})
	R.step(model,1,"analyse",{"cause":"c","stratum":"B"})
	model.s.minute+=1
	check(R.step(model,1,"improve",{"cost":1,"after":[["A",0,160],["C",8,40]],"claim":"improved"})!="","DMAIC: an unmatched stratum (mix/denominator change) is refused")
	R.open(model,"a3","a","o")
	R.step(model,2,"current",{"metric":"m","value":30,"evidence":[["e1","x"]]})
	R.step(model,2,"target",{"metric":"m","value":10})
	check(R.step(model,2,"cause",{"hypothesis":"h","supports":["nope"]})!="","A3: a cause with a broken evidence link is refused")
	R.open(model,"8d","e","o")
	R.step(model,3,"d1_team",{"team":["a","b"],"leader":"a"})
	R.step(model,3,"d2_problem",{"ncr":"n","problem":"p","affected":3})
	check(R.step(model,3,"d4_cause",{"occurrence":"x","escape":"y"})!="","8D: cause analysis before containment is refused")
	# Same decision data has a different meaning in each method: a first step of one is never the first of another.
	for i in 4:
		var others: Array=R.PATHS.keys().filter(func(k): return k!=R.PATHS.keys()[i])
		check(others.all(func(k): return R.method(k).STEPS[0]!=R.method(R.PATHS.keys()[i]).STEPS[0]),"method %d starts with its own step" % i)

	# The screen: the shift report links to it, it starts a project and lists it with its next step.
	game.report_dialogs.show_report()
	var link=button(game,"Improvement projects")
	check(link!=null,"the shift report links to Improvement projects")
	if link!=null:
		link.pressed.emit()
		check(game.report_text.text.contains("PDCA") and game.report_text.text.contains("Next step: do"),"the screen lists projects with the next step: "+game.report_text.text.left(200))
		var before: int=model.s[R.KEY].size()
		button(game,"Start A3 project").pressed.emit()
		check(model.s[R.KEY].size()==before+1 and game.report_text.text.contains("A3 project at minute"),"the screen starts an A3 project")
	if failures.is_empty(): print("PASS: improvement project methods and screen (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)
