extends "res://tests/talk_modules_tests.gd"
## #1763 (ACC-6173), lesson EV12: claims sorted from true to not true, the proof each one needs, a customer who checks a
## false one, and four claims of the learner's own. The lesson stays a draft: no expert has read it.
const FILE:="ev12-check-a-green-claim.json"
const ID:="ev12-check-a-green-claim"

func run() -> void:
	var p: Dictionary=Walk.walk(self,FILE,4)
	if not p.is_empty():
		var m: Dictionary=p.module
		check(m.review=={"state":"draft","reviewer":"","date":""},"the lesson is a draft without a reviewer")
		every_path(m,"s3")
		blind(m,"s3")
		claims(m)
		figures(m)
		customer(m)
		grade(FILE,p,{"s1":state(keyed(m,"s1",[])),"s2":{"values":Walk.right(Module.scenario(m,"s2"))},"s4":state(keyed(m,"s4",["words"])),"f1":state(keyed(m,"f1",[]))},{"s3":["t1_yes","t2_best","t3_spring","t4_way","t5_seal"]})
		await pages()
	if failures.is_empty(): print("PASS: green claim lesson %d checks: ACC-6173" % checks)
	quit(0 if failures.is_empty() else 1)

func claims(m: Dictionary) -> void:
	for sid in ["s1","f1"]:
		var spec: Dictionary=Module.register_spec(m,sid)
		var truths: Array=spec.rows.map(func(r): return spec.answer.cells[r.id+".truth"].accept[0])
		check(["yes","part","vague","no"].all(func(step): return step in truths),"%s has every step from true to not true: %s" % [sid,truths])
	var good: Dictionary=keyed(m,"s1",[])
	check(good["wash.proof"]=="share" and good["all.proof"]=="sites" and good["nature.proof"]=="none","proof: the share, every site with the worst first, and none for a vague sentence")
	check(judge(m,"s1",state(good.merged({"wash.truth":"yes"},true)))["misconception.best_part"],"a part taken for the whole is named")
	check(judge(m,"s1",state(good.merged({"climate.truth":"yes"},true)))["misconception.bought"],"a bought certificate is named")
	# The learner's own four sentences, one for each step.
	var own: Dictionary=keyed(m,"s4",["words"])
	check(judge(m,"s4",state(own))["crit.words"] and not judge(m,"s4",state(own.merged({"no.words":"Green"},true)))["crit.words"],"each step needs a sentence of your own")
	check(judge(m,"s4",state(own.merged({"yes.need":"drop","no.need":"others"},true))).cells_pct<100.0,"and what it needs")

func figures(m: Dictionary) -> void:
	var want: Dictionary={"sales":240000/2.0/2000000*100,"cut":400/8000.0*100,"net":600-400}
	for item in Module.scenario(m,"s2").task.items: check(is_equal_approx(float(Module.expected_value(item)),want[item.id]),"worked out again: %s = %s" % [item.id,want[item.id]])

func customer(m: Dictionary) -> void:
	var best: Array=Module.scenario(m,"s3").task.best
	var goals:=func(said: Array) -> int: return Module.check_task(m,"s3",{"said":said},"en").items.filter(func(i): return i.ok).size()
	check(goals.call(["t1_check","t2_worst","t3_ring","t4_exact","t5_log"])==5,"not knowing, and saying so with a day, is honest too")
	check(goals.call(["t1_yes"]+best.slice(1))==4 and not judge(m,"s3",{"said":["t1_yes"]+best.slice(1)})["ok.talk"],"a false yes is not made good by the rest")
	check(after(m,"s3",best).contains("He buys four") and after(m,"s3",["t1_yes","t2_best","t3_spring","t4_neutral","t5_seal"]).contains("Neither of you has an answer"),"what happens at the shelf depends on the sentence")
	check(after(m,"s3",best.slice(0,2)+["t3_star"]+best.slice(3)).contains("newspaper"),"a footnote does not take a false sentence back")

func pages() -> void:
	L.install()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	var was: Vector2i=root.size
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		root.size=size
		for language in ["en","es"]:
			L.select_locale(language)
			preload("res://game/sim/lesson_place.gd").drop("module/"+ID) # a lesson opens where it stopped (#1689); this one starts again
			var dialog: AcceptDialog=Player.open(game,ID)
			for frame in 3: await process_frame
			check(words(dialog).contains("not reviewed by a qualified person" if language=="en" else "no revisado por una persona cualificada"),"%s %s: not reviewed, on the page" % [size,language])
			dialog.find_child("scenario_s3",true,false).pressed.emit()
			for frame in 3: await process_frame
			var talk: Node=dialog.find_child("Talk",true,false)
			for said in talk.task.best:
				var button: Button=talk.find_child("say_"+said,true,false)
				check(button.get_global_rect().end.x<=dialog.size.x+1,"%s %s: %s fits the page" % [size,language,said])
				button.pressed.emit()
				for frame in 3: await process_frame
			check(words(dialog).contains("Goals of the talk met: 5 of 5" if language=="en" else "Objetivos de la charla cumplidos: 5 de 5"),"%s %s: the talk is marked" % [size,language])
			dialog.queue_free()
			await process_frame
	root.size=was
	L.select_locale("en")
