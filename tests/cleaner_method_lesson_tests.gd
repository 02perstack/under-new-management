extends "res://tests/talk_modules_tests.gd"
## #1760 (ACC-6172), lesson EV13: each person has a worry of their own, the order of the three talks decides what can be
## asked in the next one, and a small trial with its bad morning changes what each of them says.
const FILE:="ev13-win-support-cleaner-method.json"
const ID:="ev13-win-support-cleaner-method"

func run() -> void:
	var p: Dictionary=Walk.walk(self,FILE,3)
	if not p.is_empty():
		var m: Dictionary=p.module
		every_path(m,"s2")
		blind(m,"s2")
		worries(m)
		order(m)
		trial(m)
		figures(m)
		grade(FILE,p,{"s1":state(keyed(m,"s1",[])),"s3":{"values":Walk.right(Module.scenario(m,"s3"))},"f1":state(keyed(m,"f1",[]))},{"s2":["v1_nora","n1_right","v2_paula","p2_green","v3_ivo","i3_told","t3_them"]})
		await pages(m)
	if failures.is_empty(): print("PASS: cleaner method lesson %d checks: ACC-6172" % checks)
	quit(0 if failures.is_empty() else 1)

func met(m: Dictionary, said: Array) -> Array:
	return Module.check_task(m,"s2",{"said":said},"en").items.filter(func(i): return i.ok).map(func(i): return i.id)

func worries(m: Dictionary) -> void:
	var cells: Dictionary=Module.register_spec(m,"s1").answer.cells
	var found: Array=["nora","ivo","paula","tilda"].map(func(who): return cells[who+".concern"].accept[0])
	check(found==["money","work","part","name"],"four people, four different worries: %s" % [found])
	for who in ["nora","ivo","paula"]:
		var wrong: Dictionary=keyed(m,"s1",[]).merged({who+".concern":"planet"},true)
		check(judge(m,"s1",state(wrong)).get("misconception.own_reason",false),"your own reason given to %s is named" % who)

## The same good questions in all six orders.
func order(m: Dictionary) -> void:
	var good: Dictionary={"ivo":"i%d_ask","paula":"p%d_ask","nora":"n%d_bad"}
	var won: Array=[]
	for a in good:
		for b in good:
			for c in good:
				if a==b or b==c or a==c: continue
				var said: Array=[]
				for k in 3: said.append_array(["v%d_%s" % [k+1,[a,b,c][k]],good[[a,b,c][k]] % (k+1)])
				var open: Array=Conversation.play(Module.scenario(m,"s2").task,said).options.map(func(o): return o.id)
				said.append_array(["t1_ask","t2_all"] if "t1_ask" in open else ["t3_again"])
				if met(m,said).size()==5: won.append(a+b+c)
				if a=="nora": check(not "trial" in met(m,said),"finance first: no money, whatever you say later (%s%s%s)" % [a,b,c])
	won.sort()
	check(won==["ivonorapaula","ivopaulanora"],"the same words win only when the work was heard first: %s" % [won])
	check(Module.scenario(m,"s2").task.turns[0].options.size()==3,"all three can be first")

func trial(m: Dictionary) -> void:
	var task: Dictionary=Module.scenario(m,"s2").task
	var start: Array=task.best.slice(0,6)
	var told:=func(rest: Array) -> String: return after(m,"s2",start+rest)
	var fine: String=told.call(["t1_ask","t2_all"])
	for who in ["Ivo","Paula","Nora"]: check(fine.contains(who+" before:") and fine.contains(who+" after:"),"the trial changes what %s says" % who)
	check(not told.call(["t1_hide","t2_good"]).contains("Nora after:") and met(m,start+["t1_hide","t2_all"]).size()==3,"hidden spots change nobody's mind")
	check(not "learn" in met(m,start+["t1_stop"]),"one bad morning is no reason to stop")
	check(judge(m,"s2",{"said":start+["t1_ask","t2_plan"]})["misconception.too_big"],"five factories after one tank is named")

func figures(m: Dictionary) -> void:
	var hours: float=1500*4/60.0
	var saving: float=(1800+3000)-(900+300+600)-hours*15
	var want: Dictionary={"hours":hours,"saving":saving,"payback":4500/saving,"spots":6*100.0/120}
	for item in Module.scenario(m,"s3").task.items: check(is_equal_approx(float(Module.expected_value(item)),want[item.id]),"worked out again: %s = %s" % [item.id,want[item.id]])
	check(is_equal_approx(4500/3000.0,1.5),"the brochure's 18 months")

func pages(m: Dictionary) -> void:
	L.install()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	var dialog: AcceptDialog=Player.open(game,ID)
	var was: Vector2i=root.size
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		root.size=size
		for language in ["en","es"]:
			L.select_locale(language)
			dialog.queue_free()
			await process_frame
			preload("res://game/sim/lesson_place.gd").drop("module/"+ID) # a lesson opens where it stopped (#1689); this one starts again
			dialog=Player.open(game,ID)
			dialog.find_child("scenario_s2",true,false).pressed.emit()
			for frame in 4: await process_frame
			var talk: Node=dialog.find_child("Talk",true,false)
			check(words(talk).contains(talk.pick(talk.task.who)+": "+talk.pick(talk.task.open)),"%s %s: Tilda begins" % [size,language])
			# With the keyboard alone: the first line has the focus once one was said.
			talk.find_child("say_v1_ivo",true,false).pressed.emit()
			for frame in 4: await process_frame
			check(words(talk).contains("Ivo (washes the parts): " if language=="en" else "Ivo (lava las piezas): "),"%s %s: Ivo speaks for himself" % [size,language])
			check(dialog.gui_get_focus_owner()==talk.find_child("say_i1_told",true,false),"%s %s: the keyboard is on the first answer" % [size,language])
			for option in Conversation.play(talk.task,talk.said).options:
				var button: Button=talk.find_child("say_"+option.id,true,false)
				check(button.get_global_rect().end.x<=dialog.size.x+1,"%s %s: %s fits the page" % [size,language,option.id])
	root.size=was
	L.select_locale("en")
	dialog.queue_free()
	await process_frame
	preload("res://game/sim/lesson_place.gd").drop("module/"+ID)
	dialog=Player.open(game,ID)
	dialog.find_child("scenario_s2",true,false).pressed.emit()
	for frame in 3: await process_frame
	var talk: Node=dialog.find_child("Talk",true,false)
	for said in talk.task.best:
		talk.find_child("say_"+said,true,false).pressed.emit()
		for frame in 2: await process_frame
	var text: String=words(dialog)
	check(text.contains("Goals of the talk met: 5 of 5") and text.contains("Paula (customer): The ten parts are on my desk") and text.contains("Nora after:"),"the whole talk works on the page")
	check(text.contains("not reviewed"),"the lesson says that nobody has reviewed it")
