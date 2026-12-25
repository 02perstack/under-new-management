extends "res://tests/test_case.gd"
## A pass needs knowledge: every goal of a plan counts (T-040), an empty row is named and the rest is still judged (T-041), entries stay
## when the learner looks at another case (T-042), a written reason is left to the trainer (T-043), and the good answer has no fixed
## place in a list, so clicking the same place again is no way through (T-030, T-040).
const Module=preload("res://game/sim/method_module.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Text=preload("res://game/sim/module_text.gd")
const Player=preload("res://game/ui/module_player.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const L=preload("res://game/ui/localization.gd")
const REASON="A tested spare takes over within the hour."

func load_module(id: String) -> Dictionary:
	return Module.load_file(Module.DIR+id+".json").module

func run() -> void:
	L.install()
	L.select_locale("en")
	one_verdict()
	empty_rows()
	mixed_lists()
	await in_the_game()
	for text in ["Not judged yet"]: check(L.spanish_entry(text)!="","no Spanish for: "+text)
	if failures.is_empty(): print("PASS: no pass by clicking %d checks: one verdict, empty rows named, mixed lists, entries kept" % checks)
	quit(int(not failures.is_empty()))

func goal(result: Dictionary, id: String) -> Dictionary:
	return result.criteria.filter(func(c): return c.id==id)[0]

func one_verdict() -> void:
	var m: Dictionary=load_module("sa25-electrical-safety")
	var cells: Dictionary={"plan.now":"remove","plan.who":"electrician","plan.dead":"tested","plan.back":"repair","plan.trace":"system"}
	var nonsense: Dictionary=Module.check_task(m,"s2",{"state":{"cells":cells.merged({"plan.stop":"zzzz","plan.reason":"zzzz"}),"order":[]}})
	check(not nonsense.metrics.done and nonsense.not_done!="","a plan with a goal that is not met does not count as done")
	check(goal(nonsense,"reason").text.contains("Too short: ") and goal(nonsense,"reason").text.contains("at least 30 characters"),"the length rule is said: "+goal(nonsense,"reason").text)
	var written: Dictionary=Module.check_task(m,"s2",{"state":{"cells":cells.merged({"plan.stop":REASON,"plan.reason":REASON}),"order":[]}})
	check(written.metrics.done,"the same plan with its reasons written counts: "+written.not_done)
	check(goal(written,"reason").text.contains("Your trainer judges what it says."),"the game does not claim to have judged the words")

func empty_rows() -> void:
	var m: Dictionary=load_module("ma10-run-to-failure")
	var cells: Dictionary={}
	for pair in [["lamp","rtf"],["pump_a","rtf"],["pump_b","test"],["standby","test"],["printer","rtf"]]:
		cells[pair[0]+".policy"]=pair[1]
		cells[pair[0]+".reason"]=REASON
		cells[pair[0]+".trigger"]=REASON
	var judge:=func(without: Array) -> Dictionary:
		var some: Dictionary=cells.duplicate()
		for key in without: some.erase(key)
		return Module.check_task(m,"s2",{"state":{"cells":some,"order":[]}})
	check(judge.call([]).metrics.done,"the whole plan counts")
	var one: Dictionary=judge.call(["lamp.policy"])
	check(goal(one,"safety").ok and goal(one,"hidden").ok,"an empty row that cannot change a goal leaves that goal met")
	check(not goal(one,"budget").ok and goal(one,"budget").open and goal(one,"budget").text.contains("Still empty: Conveyor end lamp") and goal(one,"budget").explain=="","a goal that needs the row names it: "+goal(one,"budget").text)
	check(not one.metrics.done,"a plan with an empty row does not count")
	check(goal(judge.call(cells.keys()),"budget").text.contains("Still empty: 5 rows."),"many empty rows are counted, not listed")
	# A plan whose goals are all met without the empty row is still unfinished.
	var small: Dictionary=m.duplicate(true)
	Module.scenario(small,"s2").task.criteria=Module.scenario(small,"s2").task.criteria.filter(func(c): return c.id=="safety")
	var some: Dictionary=cells.duplicate()
	some.erase("lamp.policy")
	var left: Dictionary=Module.check_task(small,"s2",{"state":{"cells":some,"order":[]}})
	check(goal(left,"safety").ok and not left.metrics.done and left.not_done.contains("Conveyor end lamp"),"an empty row keeps a plan open even when every goal is met: "+left.not_done)

func mixed_lists() -> void:
	var first: Dictionary={}
	for tries in 40:
		var order: Array=Text.mixed(4,["case",tries])
		check(order==Text.mixed(4,["case",tries]),"a list stands still while it is read")
		var sorted: Array=order.duplicate()
		sorted.sort()
		check(sorted==range(4),"a mixed list keeps every answer: "+str(order))
		first[order[0]]=true
	check(first.size()==4,"every answer comes first in some try: "+str(first.keys()))
	# With every list in a safety lesson mixed, always taking the first answer fails.
	for id in ["sa25-electrical-safety","sa28-lifting-operations"]:
		var m: Dictionary=load_module(id)
		for s in m.scenarios:
			if not s.task.has("criteria"): continue
			var spec: Dictionary=Module.register_spec(m,str(s.id))
			for tries in 6:
				var cells: Dictionary={}
				for c in Reg.columns(spec):
					for r in Reg.rows(spec):
						if str(c.kind)=="text": cells[Reg.key(str(r.id),str(c.id))]=REASON
						elif c.has("choices"): cells[Reg.key(str(r.id),str(c.id))]=str(c.choices[Text.mixed(c.choices.size(),[spec.get("id",""),str(c.id),tries])[0] if c.get("mixed",false) else 0].id)
				check(not Module.check_task(m,str(s.id),{"state":{"cells":cells,"order":[]}}).metrics.done,"%s %s: the first answer in every list does not pass, try %d" % [id,s.id,tries])

func in_the_game() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	var dialog: AcceptDialog=Player.open(game,"sa25-electrical-safety")
	await process_frame
	dialog.find_child("scenario_s2",true,false).pressed.emit()
	await process_frame
	dialog.find_child("Register",true,false).enter("plan","now","remove")
	dialog.find_child("scenario_s1",true,false).pressed.emit()
	await process_frame
	dialog.find_child("item_dry",true,false).text="0.6"
	dialog.find_child("item_dry",true,false).text_changed.emit("0.6")
	dialog.find_child("scenario_s2",true,false).pressed.emit()
	await process_frame
	check(dialog.find_child("Register",true,false).state.cells.get("plan.now","")=="remove","a table keeps its entries while another case is open")
	dialog.find_child("scenario_s1",true,false).pressed.emit()
	await process_frame
	check(dialog.find_child("item_dry",true,false).text=="0.6","a number stays in its box")
	dialog.find_child("scenario_s3",true,false).pressed.emit()
	await process_frame
	var options: Array=dialog.find_children("option_*","Button",true,false)
	check(options.size()>=2 and options.all(func(b): return not b.button_pressed),"no answer is chosen beforehand")
	options[1].button_pressed=true
	options[1].pressed.emit()
	var picked: String=options[1].name
	dialog.find_child("scenario_s1",true,false).pressed.emit()
	await process_frame
	dialog.find_child("scenario_s3",true,false).pressed.emit()
	await process_frame
	check(dialog.find_child(picked,true,false).button_pressed,"a decision stays chosen")
	dialog.hide()
	# A case file: the next try has another order, and a list never loses an answer.
	var id: String="the_customer_return"
	var orders: Dictionary={}
	for tries in 6:
		game.model.s[Cases.KEY]={id:{"answers":[],"best":0,"tries":tries}}
		CasesUi.show_case(game,id)
		await process_frame
		var texts: Array=game.report_links.get_children().map(func(b): return b.text).slice(0,Cases.cases()[id].questions[0].options.size())
		orders[str(texts)]=true
		texts.sort()
		orders["all "+str(texts)]=true
	check(orders.keys().filter(func(k): return k.begins_with("all ")).size()==1 and orders.size()>=4,"a case file shows the same answers in another order on another try: %d orders" % (orders.size()-1))
