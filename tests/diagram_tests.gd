extends "res://tests/test_case.gd"
## ACC-3410 (#989): a module's diagram task. The player builds and edits a network; the check reads meaning, not drawing,
## and accepts equivalent and alternative diagrams. Worked example (original): A 3 days, B 4, C 2 after A, D 1 after B.
const Diagram=preload("res://game/sim/diagram.gd")
const Module=preload("res://game/sim/method_module.gd")
const Builder=preload("res://game/ui/diagram_builder.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	var task: Dictionary={"type":"diagram","meaning":"order","why":"C follows A and D follows B; the end waits for C and D.",
		"nodes":["a","b","c","d","end"].map(func(i): return {"id":i,"label":i.to_upper()}),
		"accept":[[["a","c"],["b","d"],["c","end"],["d","end"]]]}
	check(Diagram.task_issue(task)=="","the worked example is a usable task: "+Diagram.task_issue(task))
	var right: Array=[["d","end"],["b","d"],["c","end"],["a","c"]]
	check(Diagram.check(task,right).ok,"link order does not matter")
	check(Diagram.check(task,right+[["a","end"]]).ok,"a link already implied is the same precedence network")
	var wrong: Dictionary=Diagram.check(task,[["a","d"],["b","c"],["c","end"],["d","end"]])
	check(not wrong.ok and ["a","c"] in wrong.missing and ["a","d"] in wrong.extra,"swapped predecessors name what is missing and extra")
	var links: Array=[["a","c"],["c","end"]]
	check(Diagram.add_link(task,links,"end","a")=="That link would make a loop.","a schedule refuses a loop")
	check(Diagram.add_link(task,links,"a","a")!="" and Diagram.add_link(task,links,"a","c")!="" and Diagram.add_link(task,links,"a","zz")!="","self, repeat and unknown links are refused")
	var flow: Dictionary=task.duplicate(true)
	flow["meaning"]="links"
	check(not Diagram.check(flow,right+[["a","end"]]).ok,"where each link means something, an extra one is wrong")
	flow["accept"].append(right+[["a","end"]])
	check(Diagram.check(flow,right+[["a","end"]]).ok,"a second accepted diagram is accepted")
	flow["acyclic"]=false
	check(Diagram.add_link(flow,[["a","c"]],"c","a")=="","a feedback diagram may loop")

	# Through the module checker and marking.
	var m: Dictionary=Module.load_file(Module.DIR+"framework-example.json").module
	m.scenarios[0].task=task
	for o in m.rubric.outcomes:
		for level in o.levels: level.erase("when")
	m.misconceptions=[]
	m.rubric.erase("follow_up")
	var issue: String=Module._task_issue(m,m.scenarios[0],"x")
	check(issue=="","the module checker accepts a diagram task: "+issue)
	var marked: Dictionary=Module.check_task(m,str(m.scenarios[0].id),{"links":right},"en")
	check(marked.metrics["ok.diagram"] and marked.metrics.complete,"marking records the evidence")
	var missed: Dictionary=Module.check_task(m,str(m.scenarios[0].id),{"links":[]},"en")
	check(not missed.metrics.complete and missed.items[0].explain.contains("C follows A") and missed.items[0].explain.contains("A → C"),"a miss says why and which link")
	check(Module.export_markdown(m,"en").contains("A → C"),"the instructor pack shows the accepted diagram")

	# The screen: build, edit, remove, by ordinary controls.
	var builder=Builder.new()
	root.add_child(builder)
	builder.setup(task)
	await process_frame
	var add: Button=builder.find_child("AddLink",true,false)
	builder.find_child("From",true,false).select(0)
	builder.find_child("To",true,false).select(2)
	add.pressed.emit()
	check(builder.links==[["a","c"]] and add.custom_minimum_size.y>=44,"a link is added with two pickers and a button")
	check(builder.boxes()["c"].position.x>builder.boxes()["a"].position.x,"the drawing places a successor to the right")
	add.pressed.emit()
	check(builder.message.text=="That link is already there.","a refused link says why")
	builder.find_child("remove_a_c",true,false).pressed.emit()
	await process_frame
	check(builder.links.is_empty(),"a link is removed")
	await process_frame
	var rows: Dictionary=builder.boxes()
	check(rows.b.position.y==rows.a.position.y and rows.b.position.x>rows.a.position.x and rows.values().all(func(box): return box.end.x<=builder.drawing.size.x),"ACC-5725: boxes without links stand in rows inside the drawing: "+str(rows))
	for id in ["a","b"]:
		var press:=InputEventMouseButton.new()
		press.button_index=MOUSE_BUTTON_LEFT
		press.pressed=true
		press.position=builder.boxes()[id].get_center()
		builder.click(press)
	check(builder.links==[["a","b"]] and builder.picked=="","ACC-5725: a click on one box and then on another adds the link: "+str(builder.links))
	builder.links.clear()
	builder.refresh()
	for pair in [["a","b"],["b","c"],["c","d"],["d","end"]]: builder.link(pair[0],pair[1])
	check(builder.drawing.custom_minimum_size.x>=builder.boxes()["end"].end.x,"a long chain stays inside the scrollable drawing")
	if failures.is_empty():
		print("PASS: diagram %d checks: ACC-3410 ACC-5725" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d diagram checks failed." % failures.size())
		quit(1)
