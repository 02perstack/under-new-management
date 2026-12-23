extends "res://tests/test_case.gd"
## The conversation lessons PE3 (feedback on a mistake) and PE2 (a coaching talk), ACC-4920 to ACC-4925: every path of every
## talk is played, so no wrong idea can win, kind but vague words fail as surely as harsh ones, and one sentence works with
## one person and fails with another for a reason the sheet tells.
const Walk=preload("res://tests/module_walk.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Module=preload("res://game/sim/method_module.gd")
const Conversation=preload("res://game/sim/conversation.gd")
const Player=preload("res://game/ui/module_player.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	engine()
	pe3()
	pe2()
	await screen()
	if failures.is_empty(): print("PASS: talk modules %d checks: ACC-4920 ACC-4921 ACC-4922 ACC-4924 ACC-4925" % checks)
	quit(0 if failures.is_empty() else 1)

func both(text: String) -> Dictionary: return {"en":text,"es":text+"."}

func judge(m: Dictionary, sid: String, response: Dictionary) -> Dictionary: return Module.check_task(m,sid,response,"en").metrics

func keyed(m: Dictionary, sid: String, words: Array) -> Dictionary:
	var cells: Dictionary={}
	var spec: Dictionary=Module.register_spec(m,sid)
	for k in spec.answer.cells: cells[k]=spec.answer.cells[k].accept[0]
	for r in spec.rows: for w in words: cells["%s.%s" % [r.id,w]]="On Thursday the sheet had no machine states. What got in the way?"
	return cells

func state(cells: Dictionary) -> Dictionary: return {"state":{"cells":cells,"order":[]}}

## Plays every path of one talk. The model talk wins, some others do too, and few do; a line that is not in the model talk
## never wins a larger share of its talks than the model lines, counted where both are on offer (a line that is only on
## offer later, when more is known, has it easier); a talk that shows a listed mistake never wins.
func every_path(m: Dictionary, sid: String) -> void:
	var task: Dictionary=Module.scenario(m,sid).task
	var at: String="%s %s: " % [m.id,sid]
	var paths: Array=Walk.talks(task)
	var duels: Dictionary={} # other line -> model line -> [talks and wins with the model line, talks and wins with the other]
	var offers: Dictionary={}
	var won: int=0
	var slipped: Dictionary={}
	for said in paths:
		var r: Dictionary=judge(m,sid,{"said":said})
		var names: Array=r.keys().filter(func(k): return k.begins_with("misconception."))
		for n in names: slipped[n]=slipped.get(n,0)+1
		if r["ok.talk"]:
			won+=1
			check(names.is_empty(),at+"a talk with a named mistake wins: "+str(said))
		for i in said.size():
			var before: Array=said.slice(0,i)
			if not offers.has(before): offers[before]=Conversation.play(task,before).options.map(func(o): return str(o.id))
			for model in offers[before]:
				if not model in task.best: continue
				for other in offers[before]:
					if other in task.best or not said[i] in [model,other]: continue
					var duel: Array=duels.get_or_add(other,{}).get_or_add(model,[0,0,0,0])
					var side: int=0 if said[i]==model else 2
					duel[side]+=1
					if r["ok.talk"]: duel[side+1]+=1
	check(won>=2 and won*100<=paths.size()*15,at+"several talks win, and not by luck: %d of %d" % [won,paths.size()])
	for other in duels: check(duels[other].values().any(func(d): return d[3]*d[0]<=d[1]*d[2]),at+"%s wins more often than the model line: %s" % [other,duels[other]])
	for slip in task.slips: check(slipped.has("misconception."+str(slip.id)),at+"no talk shows "+str(slip.id))
	print("%s%d talks, %d meet every goal" % [at,paths.size(),won])

## Someone who does not read, always the first, second, third or last line, or always the longest or the shortest one, in
## either language, meets at most 60% of the goals.
func blind(m: Dictionary, sid: String) -> void:
	var task: Dictionary=Module.scenario(m,sid).task
	var rules: Dictionary={"last":func(open: Array): return open.back()}
	for n in 3: rules["line %d" % (n+1)]=func(open: Array): return open[mini(n,open.size()-1)]
	for lang in ["en","es"]:
		for side in [1,-1]: rules["%s %s" % [lang,"longest" if side==1 else "shortest"]]=func(open: Array):
			return open.reduce(func(a,b): return b if side*(b.say[lang].length()-a.say[lang].length())>0 else a)
	for rule in rules:
		var said: Array=[]
		var played: Dictionary=Conversation.play(task,said)
		while not played.done:
			said.append(str(rules[rule].call(played.options).id))
			played=Conversation.play(task,said)
		var met: int=Conversation.check(task,said,"en").items.filter(func(i): return i.ok).size()
		check(met*100<=task.goals.size()*60,"%s %s: always %s meets %d of %d goals" % [m.id,sid,rule,met,task.goals.size()])

func after(m: Dictionary, sid: String, said: Array) -> String:
	return " ".join(Module.check_task(m,sid,{"said":said},"en").talk.after)

func engine() -> void:
	var task: Dictionary={"type":"talk","who":"A","start":{"trust":50,"voice":50,"clarity":0},"open":both("Hi"),"after":[[{"text":both("End")}]],"best":["a"],
		"turns":[{"id":"t","ask":both("?"),"options":[{"id":"a","say":both("a"),"why":both("w"),"approach":"specific_firm","sets":["f"],"replies":[{"text":both("r")}]},{"id":"b","say":both("b"),"why":both("w"),"replies":[{"text":both("r")}]}]}],
		"goals":[{"id":"g","text":both("g"),"why":both("w"),"if":{"has":["f"],"at_least":{"trust":53}}}]}
	check(Conversation.issue(task)=="","a small talk is well formed: "+Conversation.issue(task))
	check(Conversation.play(task,["a"]).now=={"trust":53,"voice":51,"clarity":25},"a sentence lands as difficult_conversation.gd says")
	var second: Dictionary=task.duplicate(true)
	second.recent=2
	check(Conversation.play(second,["a"]).now.trust==47,"the third talk in a short time costs trust, by the same rule")
	check(Conversation.issue(second).contains("model talk"),"a model talk that misses a goal is refused")
	var typo: Dictionary=task.duplicate(true)
	typo.goals[0]["if"].has=["nowhere"]
	check(Conversation.issue(typo).contains("nowhere"),"a flag that nothing sets is refused")
	check(Conversation.play(task,["z"]).lost and not Conversation.check(task,["z"],"en").metrics.complete,"a line that is not on offer ends nothing")
	var twice: Dictionary=task.duplicate(true)
	twice.turns[0]["times"]=2
	twice.best=["b","a"]
	check(Conversation.play(twice,["b"]).time==2 and Conversation.play(twice,["b"]).options.map(func(o): return o.id)==["a"],"a turn that comes twice offers each line once")
	check(Conversation.play(twice,["b","b"]).lost and Conversation.play(twice,["b","a"]).done and Conversation.issue(twice)=="","and then the talk goes on")
	check(not Conversation.check(task,[],"en").metrics["ok.g"] and Conversation.check(task,[],"en").metrics.keys().all(func(k): return not k.begins_with("misconception.")),"an empty talk meets nothing and names nothing")

func pe3() -> void:
	var file:="pe3-feedback-on-a-mistake.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	for sid in ["s2","s3","s4","f1"]:
		every_path(m,sid)
		blind(m,sid)
	# One sentence, two people: the same words, and the reason is on Milo's sheet.
	var dana: Dictionary=Module.scenario(m,"s2").task
	var milo: Dictionary=Module.scenario(m,"s3").task
	var to_dana: Dictionary=Conversation.play(dana,["t1_office","t2_fact"]).steps[1]
	var to_milo: Dictionary=Conversation.play(milo,["t1_fact"]).steps[0]
	check(to_dana.option.say==to_milo.option.say and to_dana.trust>dana.start.trust and to_milo.trust<milo.start.trust and "cause" in to_dana.reply.sets,"PE3: word for word the same sentence, it lands with Dana and not with Milo")
	check(Module.scenario(m,"s3").sheet.any(func(l): return l.en.contains("in front of six people")) and Module.scenario(m,"s3").sheet.any(func(l): return l.en.contains("single words")),"PE3: Milo's sheet shows why")
	# Kind but vague fails like harsh: the same number of goals or fewer, and the same second bill.
	var vague: Array=["t1_office","t2_vague","t3_careful","t4_leave","t5_door"]
	var harsh: Array=["t1_office","t2_judge","t3_careful","t4_leave","t5_threat"]
	var met: Callable=func(said: Array) -> int: return Module.check_task(m,"s2",{"said":said},"en").items.filter(func(i): return i.ok).size()
	check(met.call(vague)<=met.call(harsh) and after(m,"s2",vague).contains("two more pallets") and after(m,"s2",harsh).contains("two more pallets"),"PE3: vague words cost as much as harsh ones")
	check(judge(m,"s2",{"said":vague})["misconception.vague_is_kind"] and judge(m,"s2",{"said":harsh})["misconception.person_not_work"],"PE3: each is named for what it is")
	# Listening first is not always the answer, and doing it right costs money.
	check(judge(m,"s4",{"said":["t1_chat","t2_both","t3_why","t4_mine","t5_true"]})["misconception.talk_before_stop"],"PE3: a friendly question while the crate is loaded comes too late")
	check(after(m,"s4",Module.scenario(m,"s4").task.best).contains("$220"),"PE3: the best talk with Vera costs a van")
	# The plan: two different plans pass, one start for everyone does not.
	var plan: Dictionary=keyed(m,"s5",["words"])
	var other: Dictionary=plan.merged({"noor.check":"tonight","lin.check":"tonight"},true)
	for cells in [plan,other]: check(judge(m,"s5",state(cells)).cells_pct==100.0 and judge(m,"s5",state(cells))["crit.words"],"PE3 create: two different plans pass")
	var same: Dictionary=judge(m,"s5",state(plan.merged({"pavel.start":"fact","lin.start":"fact"},true)))
	check(same.get("misconception.same_for_all",false) and same.get("misconception.pile_up",false) and not judge(m,"s5",state(plan.merged({"noor.words":"Hi"},true)))["crit.words"],"PE3 create: the same start for all three is named, two letters are no sentence")
	grade(file,p,{"s1":state(keyed(m,"s1",[])),"s5":state(plan)},{"s2":vague})

func pe2() -> void:
	var file:="pe2-grow-coaching.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	for sid in ["s2","s3","s4","f1"]:
		every_path(m,sid)
		blind(m,sid)
	# One question, word for word, with three people.
	var rosa: Dictionary=Module.scenario(m,"s2").task
	var theo: Dictionary=Module.scenario(m,"s3").task
	var clara: Dictionary=Module.scenario(m,"f1").task
	var last: Callable=func(task: Dictionary, said: Array) -> Dictionary: return Conversation.play(task,said).steps.back()
	var asked: Dictionary=last.call(rosa,["t1_sit","t2_facts","t2_ideas"])
	check("ideas" in asked.reply.sets and "early" in last.call(rosa,["t1_sit","t2_ideas"]).reply.sets,"PE2: Rosa has ideas once she knows the facts, and guesses before")
	var guessed: Dictionary=last.call(theo,["t1_ideas"])
	check(guessed.option.say==asked.option.say and guessed.trust<theo.start.trust and judge(m,"s3",{"said":["t1_ideas","t2_show","t2_you","t3_where","t4_five"]})["misconception.ask_who_cannot_know"],"PE2: the same words make Theo guess, and that is named")
	check(last.call(clara,["t1_after","t2_ideas"]).option.say==asked.option.say and "idea" in last.call(clara,["t1_after","t2_eight","t2_ideas"]).reply.sets,"PE2: Clara can answer them after a look at the morning")
	# Show first, then ask: the question that failed works for Theo when he has done one himself.
	check("thinks" in last.call(theo,["t1_known","t2_show","t2_you","t3_where"]).reply.sets and "blind" in last.call(theo,["t1_known","t2_tell","t2_clear","t2_show","t3_where"]).reply.sets,"PE2: a question to Theo works after he has done a part, not before")
	# A goal she sets and a goal you set with a reason both pass; a step you set for her does not.
	for goal in ["t2_goal","t2_target"]: check(judge(m,"s2",{"said":["t1_sit",goal,"t2_facts","t2_ideas","t3_which","t4_both","t5_ten"]})["ok.talk"],"PE2: %s passes" % goal)
	check(judge(m,"s2",{"said":["t1_sit","t2_goal","t2_facts","t2_ideas","t3_down","t5_ten"]})["misconception.commit_for_them"],"PE2: a promise made for Rosa is named")
	# The best talk with Ana costs orders; a later start with a date passes too; a promised job never does.
	var later: Array=Module.scenario(m,"s4").task.best.map(func(id): return "t4_later" if id=="t4_less" else id)
	check(after(m,"s4",Module.scenario(m,"s4").task.best).contains("Two orders a week") and judge(m,"s4",{"said":later})["ok.talk"] and after(m,"s4",later).contains("No order is late"),"PE2: Ana's hour costs orders now, or waits until January")
	# The course does not shorten the queue.
	check(after(m,"f1",["t1_book","t2_lists","t2_wish","t2_ideas","t3_yours","t4_hold","t5_soon"]).contains("$390") and judge(m,"f1",{"said":["t1_book","t2_lists","t2_wish","t2_ideas","t3_yours","t4_hold","t5_soon"]})["misconception.person_for_system"],"PE2: the course costs $390 and the queue stays")
	# The week: two different plans pass, too many minutes do not, and questions for everyone are named.
	var plan: Dictionary=keyed(m,"s5",["words"])
	for cells in [plan,plan.merged({"eli.time":"forty","jo.step":"mine"},true)]:
		var good: Dictionary=judge(m,"s5",state(cells))
		check(good.cells_pct==100.0 and good["crit.time"] and good["crit.words"],"PE2 create: two different weeks pass")
	check(not judge(m,"s5",state(plan.merged({"eli.time":"forty","mika.time":"sixty"},true)))["crit.time"],"PE2 create: 110 minutes do not fit into 90")
	var ask_all: Dictionary=judge(m,"s5",state(plan.merged({"mika.kind":"ask","jo.kind":"ask"},true)))
	check(ask_all["misconception.ask_who_cannot_know"] and ask_all["misconception.ask_what_is_fixed"],"PE2 create: questions for everyone are named twice")
	grade(file,p,{"s1":state(keyed(m,"s1",[])),"s5":state(plan)},{"s2":["t1_mine","t2_advice","t2_ideas","t2_goal","t3_nice","t5_door"]})

func grade(file: String, p: Dictionary, right: Dictionary, wrong: Dictionary) -> void:
	var m: Dictionary=p.module
	for s in Walk.scenarios_of(m):
		var sid: String=str(s.id)
		Rubric.record(p.book,sid,judge(m,sid,right.get(sid,{"said":s.task.get("best",[])})),10)
		Rubric.record(p.wrong,sid,judge(m,sid,{"said":wrong.get(sid,Walk.talks(s.task)[-1])} if s.task.type=="talk" else state({})),10)
	Walk.grade(self,file,p)
	check(Rubric.misconceptions(m,p.book,"en").is_empty(),file+": right work shows no misconception")

func words(node: Node) -> String: return " ".join(node.find_children("*","Label",true,false).map(func(l): return l.text))

## The page: the talk grows line by line, marks itself at the end, and can be started again without a second attempt.
func screen() -> void:
	L.install()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	L.select_locale("es") # after the launch, which sets the language of the game
	var id:="pe3-feedback-on-a-mistake"
	var dialog: AcceptDialog=Player.open(game,id)
	dialog.find_child("scenario_s2",true,false).pressed.emit()
	await process_frame
	var talk: Node=dialog.find_child("Talk",true,false)
	var task: Dictionary=talk.task
	check(dialog.find_child("CheckButton",true,false)==null and words(talk).contains(task.open.es),"the talk opens with the other person's first words, in Spanish")
	for said in task.best:
		check(not game.model.s.get("method_modules",{}).has(id),"nothing is saved before the last line")
		var button: Button=talk.find_child("say_"+said,true,false)
		check(button!=null and button.custom_minimum_size.y>=44 and button.autowrap_mode!=TextServer.AUTOWRAP_OFF,"a line is a button that wraps")
		button.pressed.emit()
		for frame in 3: await process_frame
	var text: String=words(dialog)
	check(game.model.s.method_modules[id].attempts.size()==1 and text.contains("Objetivos de la charla cumplidos: 5 de 5") and text.contains("Confianza en ti: 73, antes 60"),"the last line marks the talk and shows how things stand")
	check(text.contains(task.after[0][0].text.es) and task.turns[0].options.any(func(o): return o.id==task.best[0] and text.contains(o.why.es)),"what came of it, and why each line worked")
	check(not game.model.s.get("leadership",{}).has("trust"),"the learner's own crew is not touched")
	talk.find_child("TalkAgain",true,false).pressed.emit()
	for frame in 3: await process_frame
	check(talk.said.is_empty() and dialog.find_child("Feedback",true,false).get_child_count()==0 and game.model.s.method_modules[id].attempts.size()==1,"starting again clears the page and saves nothing")
	# In the check before the lesson the same page gives no marks.
	dialog.find_child("CheckFirst",true,false).pressed.emit()
	await process_frame
	dialog.find_child("CheckButton",true,false).pressed.emit()
	await process_frame
	talk=dialog.find_child("Talk",true,false)
	for said in task.best:
		talk.find_child("say_"+said,true,false).pressed.emit()
		for frame in 2: await process_frame
	check(dialog.find_child("Feedback",true,false).get_child_count()==0 and game.model.s.method_modules[id].attempts.size()==1,"no marks and no attempt in the check before the lesson")
	dialog.find_child("CheckButton",true,false).pressed.emit()
	await process_frame
	dialog.queue_free()
	await process_frame
	L.select_locale("en")
