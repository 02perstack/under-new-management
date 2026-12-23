extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules LE1 (value stream map) and LE10 (kanban loops), ACC-4880 to ACC-4884. The helpers come from the planning
## and warehouse suite. Published examples are asserted as printed; the module's own cases are worked out again here.
const Flow=preload("res://game/sim/flow_metrics.gd")
const Vsm=preload("res://game/sim/value_stream.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	le1()
	le10()
	await on_the_page()
	if failures.is_empty(): print("PASS: stream modules %d checks: ACC-4880, ACC-4881, ACC-4882, ACC-4883, ACC-4884" % checks)
	quit(0 if failures.is_empty() else 1)

func le1() -> void:
	var file:="le1-value-stream-mapping.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Sousa, Dinis-Carvalho and Hines (2026), section 4.2: 1,900 parts at 350 a day are 5.4 days, wrongly 3.1 at 45 s and 460 min.
	# Section 4.3: 100 subassemblies, two a product. Figure 16: 960, 960 and 1,920 parts at 960 a day are 4 days; 25 + 48 = 73 s.
	var pile: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(snappedf(1900.0/350,0.1)==5.4 and is_equal_approx(pile.days,1900.0/350) and snappedf(1900.0/(460*60/45.0),0.1)==3.1 and Module.scenario(m,"s1").task.items[0].errors[0].near==3.1,"LE1 s1: the published 5.4 days, and 3.1 at the pace of the machine")
	check(pile.units==100/2 and pile.lead==(960+960+1920)/960.0 and pile.work==25+48 and absf(pile.share-100.0*73/(4*27600))<0.0001,"LE1 s1: the published line of 4 days and 73 seconds "+str(pile))
	# s2: every figure follows from the notes, and the finished map is what the game's own value stream map measures on such a flow.
	var walked: Dictionary=right_cells(m,"s2")
	var days: Dictionary={"cut":300*4/200.0,"weld":500/200.0,"paint":(600-240)/200.0,"pack":640/200.0,"ship":900/200.0}
	var work: Dictionary={"cut":40,"weld":70,"paint":1200,"pack":25,"ship":0}
	var at: int=0
	var spans: Array=[]
	for step in days:
		check(Reg.accepts(rule(m,"s2",step+".days"),days[step]) and Reg.accepts(rule(m,"s2",step+".work"),work[step]),"LE1 s2 %s: %s days, %d s" % [step,days[step],work[step]])
		walked[step+".days"]=days[step]
		walked[step+".work"]=float(work[step])
		for part in [["queue",roundi(days[step]*27000)],["processing",work[step]]]:
			if part[1]>0: spans.append({"kind":part[0],"from":at,"to":at+part[1]})
			at+=part[1]
	slips(m,"s2")
	var measured: Dictionary=Vsm.current_state(Flow.timed_flow([{"id":"bracket","started":0,"finished":at,"intervals":spans}],at))
	var stream: Dictionary=Module.scenario(m,"s2").task.stream
	var spec: Dictionary=Module.register_spec(m,"s2")
	var map: Dictionary=Module.stream_map(stream,spec,walked,"en")
	var sum=func(steps: Array, part: String) -> float: return steps.reduce(func(all,step): return all+step[part],0.0)
	check(is_equal_approx(sum.call(map.steps,"days")*27000,measured.queue) and sum.call(map.steps,"work")==measured.processing and is_equal_approx(sum.call(map.steps,"days"),18.0),"LE1 s2: the player's map is the game's own map of the same flow "+str(measured))
	check(map.steps.map(func(step): return step.name)==["Cutting","Welding","Painting","Packing","Shipping"] and Module.stream_map(stream,spec,{},"es").steps.all(func(step): return step.days==null and step.work==null),"LE1 s2: the map has the steps in order and starts empty")
	var chart=PageChart.stream("Map",map)
	check(chart.legend[0][2]=="Waiting: 18 days in all" and chart.legend[1][2]=="Work: 1,335 s in all = 0.27% of that time","LE1 s2: the map adds up what is filled in "+str(chart.legend))
	chart.free()
	check(Module._stream_issue(stream.merged({"day":0},true),spec)!="" and Module._stream_issue(stream.merged({"days":{"column":"none"}},true),spec)!="","LE1: the checker refuses a map without a day or a column")
	# s3: piles over 50 pumps a day.
	var today: float=(400+150+50+200)/50.0
	for idea in {"robot":today,"weekly":today-200/50.0,"setup":today-80/50.0,"tester":today-30/50.0,"bare":today-150/50.0}:
		check(Reg.accepts(rule(m,"s3",idea+".lead"),{"robot":today,"weekly":today-200/50.0,"setup":today-80/50.0,"tester":today-30/50.0,"bare":today-150/50.0}[idea]),"LE1 s3 "+idea)
	slips(m,"s3")
	# s4: all 3,125 plans. None that passes buys speed or cuts a pile without a reason, and one answer for every step never passes.
	var ways: Array=["keep","fast","bare","shelf","flow"]
	var steps: Array=["sheet","weld","paint","assy","done"]
	var rules: Array=Module.scenario(m,"s4").task.criteria
	var fit: Array=[]
	for i in 3125:
		var picks: Array=[]
		var n: int=i
		var sums: Array=[0.0,0.0,0.0]
		for step in steps:
			var way: String=ways[n%5]
			picks.append(way)
			for k in 3: sums[k]+=rules[k].amounts[step][way]
			n/=5
		if range(3).all(func(k): return sums[k]<=rules[k].max+0.000001): fit.append(picks)
	check(fit.size()==15 and fit.all(func(picks): return not "fast" in picks and not "bare" in picks and picks.any(func(way): return way!=picks[0])),"LE1 create: 15 future lines pass, none by a wrong idea or by one answer for all (%d)" % fit.size())
	var plan=func(picks: Array) -> Dictionary:
		var cells: Dictionary={}
		for i in steps.size():
			cells[steps[i]+".do"]=picks[i]
			cells[steps[i]+".reason"]="Orders jump, so this one stays."
		return cells
	for picks in fit:
		var got: Dictionary=judge(m,"s4",plan.call(picks))
		check(got["crit.days"] and got["crit.cost"] and got["crit.late"] and got["crit.why"],"LE1 create: %s passes" % [picks])
	for way in ways:
		var got: Dictionary=judge(m,"s4",plan.call([way,way,way,way,way]))
		check(not (got["crit.days"] and got["crit.cost"] and got["crit.late"]),"LE1 create: %s everywhere fails" % way)
	var beside: Dictionary=Module.compared(m,"s4",{"state":{"cells":plan.call(fit[0]),"order":[]}},"en")
	check(beside.rows.size()==3 and beside.rows[0].values[1]==22.0 and beside.rows[2].values[2]==57.0,"LE1 create: the plan stands beside today's line and the bare cut "+str(beside))
	slips(m,"f1")
	finish(m,file,p,{"s4":plan.call(fit[0])})

func rule(m: Dictionary, sid: String, cell: String): return Module.register_spec(m,sid).answer.cells[cell].accept[0]

func le10() -> void:
	var file:="le10-kanban-loops.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# King Saud University, JIT sheet 1. Problem 1: 17.25, so 18 cards, and 50 cards. Problem 3c: 15 cards (its own figures give 14.72).
	var loops: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(is_equal_approx(loops.exact,300/5.0*5*1.15/20) and loops.exact==17.25 and loops.cards==ceilf(loops.exact) and loops.second==150*10/30.0 and loops.second==50 and loops.comp==ceilf(80*2*2*1.15/25) and loops.comp==15 and loops.most==18*20,"LE10 s1: the published cards "+str(loops))
	# The loop itself, by hand: 3 bins of 10. Day 1 takes 25: two bins empty, there on day 3. The open bin keeps its card.
	var one: Dictionary={"columns":[{"id":"cards","kind":"number"},{"id":"size","kind":"number"}],"rows":[{"id":"a","label":"A"}]}
	var play=func(item: Dictionary, cards: float, size: float) -> Dictionary: return Module.refills({"lead":1,"items":{"a":item}},one,{"cells":{"a.cards":cards,"a.size":size}})[0]
	var hand: Dictionary=play.call({"pack":1,"demand":[25,10,20,0]},3.0,10.0)
	check(hand.left==[5.0,0.0,0.0,10.0] and hand.short==[0.0,5.0,0.0,0.0] and hand.calls==3 and not hand.has("min"),"LE10: a loop played by hand "+str(hand))
	var held: Dictionary=play.call({"pack":1,"demand":[25,10,20,0],"late":{"1":1}},3.0,10.0)
	check(held.left==[5.0,0.0,0.0,30.0] and held.short==[0.0,5.0,20.0,0.0],"LE10: the two bins called on day 1 come a day late, with the one of day 2 "+str(held))
	check(Module.refills({"lead":1,"items":{"a":{"pack":1,"demand":[1]}}},one,{"cells":{"a.cards":2.0}}).is_empty() and Module.refills({"lead":1,"items":{"a":{"pack":1,"demand":[1]}}},one,{"cells":{"a.cards":2.0,"a.size":0.0}}).is_empty(),"LE10: a loop without a bin size is not played")
	var set_cards=func(numbers: Dictionary) -> Dictionary:
		var cells: Dictionary={}
		for k in numbers: cells[k+".cards"]=float(numbers[k])
		return cells
	# s2 and f1: every number of cards from 1 to 12 in each loop. The formula on averages never passes, and neither does the same number for all.
	for case in [["s2",["bracket","hinge","cover"],[7,3,6],[5,3,4],10],["f1",["dress","drip","glove"],[7,5,4],[6,3,3],10]]:
		var fit: int=0
		var least: Array=[99,99,99]
		var same: int=0
		for i in 1728:
			var tried: Array=[1+i%12,1+(i/12)%12,1+i/144]
			var got: Dictionary=judge(m,case[0],set_cards.call({case[1][0]:tried[0],case[1][1]:tried[1],case[1][2]:tried[2]}))
			if not (got["crit.dry"] and got["crit.rack"]): continue
			fit+=1
			for k in 3: least[k]=mini(least[k],tried[k])
			if tried[0]==tried[1] and tried[1]==tried[2]: same+=1
		check(fit==case[4] and least==case[2] and same==0,"LE10 %s: %d plans pass, none below %s: %s" % [case[0],fit,case[2],least])
		var average: Dictionary=judge(m,case[0],set_cards.call({case[1][0]:case[3][0],case[1][1]:case[3][1],case[1][2]:case[3][2]}))
		check(average["crit.rack"] and not average["crit.dry"] and average["misconception.average_is_enough"],"LE10 %s: the formula on averages runs dry" % case[0])
	var week: Dictionary=Module.scenario(m,"f1").task.faces.items.dress
	check(Module.refills({"lead":1,"items":{"a":{"pack":10,"demand":week.demand}}},{"columns":[{"id":"cards","kind":"number"}],"rows":one.rows},{"cells":{"a.cards":5.0}})[0].short.max()==0.0,"LE10 f1: without the closed Sunday five boxes would do, so the weekend matters")
	slips(m,"s2")
	slips(m,"s3")
	slips(m,"f1")
	# s4: cards and bins, played on the module's own days.
	var design=func(numbers: Dictionary) -> Dictionary:
		var cells: Dictionary={}
		for k in numbers:
			cells[k+".cards"]=float(numbers[k][0])
			cells[k+".size"]=float(numbers[k][1])
			cells[k+".reason"]="It lasts two busy days."
		return cells
	var fails=func(numbers: Dictionary) -> Array:
		var got: Dictionary=judge(m,"s4",design.call(numbers))
		return got.keys().filter(func(k): return (k.begins_with("crit.") or k.begins_with("ok.")) and not got[k])
	var good: Dictionary={"cast":[5,10],"plate":[11,20],"screw":[2,500],"motor":[3,10]}
	for numbers in [good,{"cast":[5,10],"plate":[11,20],"screw":[2,700],"motor":[2,16]}]: check(fails.call(numbers).is_empty(),"LE10 create: %s passes %s" % [numbers,fails.call(numbers)])
	check(fails.call(good.merged({"plate":[9,20]},true))==["crit.dry"],"LE10 create: the late lorry empties a shelf that would do without it")
	check(fails.call(good.merged({"motor":[8,10]},true))==["crit.money"],"LE10 create: many dear motors tie up too much money")
	check(fails.call(good.merged({"screw":[10,50]},true))==["crit.trips"],"LE10 create: small bins of screws wear out the runner")
	check(fails.call(good.merged({"cast":[3,25]},true)).has("ok.cast.size"),"LE10 create: 25 castings are too heavy for a bin")
	for plan in Module.scenario(m,"s4").task.rivals:
		var got: Dictionary=judge(m,"s4",plan.cells)
		check(not (got["crit.dry"] and got["crit.money"] and got["crit.trips"]),"LE10 create: %s fails" % plan.label.en)
	for size in [5,10,12,20,50]: # one bin and one number of cards for every part
		for cards in range(1,60): check(not fails.call({"cast":[cards,size],"plate":[cards,size],"screw":[cards,size],"motor":[cards,size]}).is_empty(),"LE10 create: %d cards of %d everywhere fails" % [cards,size])
	var beside: Dictionary=Module.compared(m,"s4",{"state":{"cells":design.call(good),"order":[]}},"en")
	check(beside.rows.size()==3 and beside.rows[0].values==[0.0,85.0,0.0] and beside.rows[1].values[2]==5120.0 and beside.rows[2].values==[32.0,38.0,39.0],"LE10 create: missing pieces, money and trips beside the two plain rules "+str(beside))
	# Cards without end never run dry, and still reach no level: not in the rubric and not in the new case.
	var flood: Dictionary={"s2":judge(m,"s2",set_cards.call({"bracket":99,"hinge":99,"cover":99})),"s4":judge(m,"s4",design.call({"cast":[99,12],"plate":[99,50],"screw":[99,1000],"motor":[99,20]}))}
	for pair in [["play","s2"],["design","s4"]]:
		var outcome: Dictionary=m.rubric.outcomes.filter(func(o): return o.id==pair[0])[0]
		check(flood[pair[1]]["crit.dry"] and Rubric.outcome_level(outcome,func(key): return flood[pair[1]].get(str(key).get_slice(":",1)))==0,"LE10 %s: 99 cards everywhere reach no level" % pair[1])
	check(not judge(m,"f1",set_cards.call({"dress":99,"drip":99,"glove":99}))["crit.rack"],"LE10 f1: 99 cards do not fit the cupboard")
	finish(m,file,p,{"s2":set_cards.call({"bracket":7,"hinge":3,"cover":7}),"s4":design.call(good),"f1":set_cards.call({"dress":7,"drip":5,"glove":4})})

## The map on the lesson page grows with the figures typed into the table, and a loop is told by the day.
func on_the_page() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	var Player=load("res://game/ui/module_player.gd")
	var page: AcceptDialog=Player.open(game,"le1-value-stream-mapping")
	page.find_child("scenario_s2",true,false).pressed.emit()
	await process_frame
	var said=func() -> String: return page.find_child("StreamMap",true,false).get_child(1).text
	check(said.call().contains("Cutting: waits ? days, work ? s"),"LE1 page: the map starts with open questions: "+said.call())
	var table=page.find_child("Register",true,false)
	table.enter("cut","days",6.0)
	table.enter("cut","work",40.0)
	check(said.call().contains("Cutting: waits 6 days, work 40 s") and said.call().contains("Waiting: 6 days in all"),"LE1 page: the map grows with the player's figures: "+said.call())
	check(page.find_child("StreamMap",true,false).get_child_count()==2,"LE1 page: one map, not one for every figure")
	page.find_child("scenario_s4",true,false).pressed.emit()
	await process_frame
	check(page.find_children("*","Label",true,false).any(func(l): return l.text.begins_with("The line today.") and l.text.contains("Waiting: 22 days in all")),"LE1 page: today's line is drawn beside the new one")
	page.queue_free()
	await process_frame
	page=Player.open(game,"le10-kanban-loops")
	page.find_child("scenario_s2",true,false).pressed.emit()
	await process_frame
	table=page.find_child("Register",true,false)
	for row in [["bracket",5.0],["hinge",3.0],["cover",4.0]]: table.enter(row[0],"cards",row[1])
	table.check_now()
	await process_frame
	var lines: Array=page.find_children("*","Label",true,false).map(func(l): return l.text)
	check(lines.any(func(t): return t.begins_with("Brackets. Left after each day:") and t.contains("missing on day 4.")) and not lines.any(func(t): return t.contains("round")),"LE10 page: the player reads on which day a shelf ran dry "+str(lines.filter(func(t): return t.begins_with("Brackets."))))
	page.queue_free()
	game.queue_free()
	for i in 4: await process_frame
