extends "res://tests/test_case.gd"
## Wave 1 lean method modules LE13 (takt and line balancing), LE4 (standard work), LE16 (OEE) and LE2 (the eight wastes),
## ACC-1950 to ACC-1953. Every expected number is rechecked against the game's own formulas (standard_work.gd, maintenance.gd),
## by hand or against a printed figure from a named source. Nothing scored uses a random number.
const Walk=preload("res://tests/module_walk.gd")
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Standard=preload("res://game/sim/standard_work.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")

func near(a: float, b: float, tol: float=0.005) -> bool:
	return absf(a-b)<=tol

func scenario_of(m: Dictionary, sid: String) -> Dictionary:
	for s in Walk.scenarios_of(m):
		if s.id==sid: return s
	return {}

func want(m: Dictionary, sid: String, item_id: String) -> float:
	for item in scenario_of(m,sid).task.items:
		if item.id==item_id: return float(Module.expected_value(item))
	return NAN

func seq_of(m: Dictionary, sid: String) -> Array:
	return scenario_of(m,sid).data.sequence.map(func(e): return {"name":e.name,"kind":e.kind,"from":e.from,"to":e.to,"unattended":e.kind=="machine"})

## Plays one Create scenario with a plan and returns the metrics; reasons are filled in.
func plan(m: Dictionary, sid: String, column: String, choices: Dictionary) -> Dictionary:
	var cells: Dictionary={}
	for row in choices:
		cells[Reg.key(row,column)]=str(choices[row])
		cells[Reg.key(row,"reason")]="Chosen to fit the limit and the order"
	return Module.check_task(m,sid,{"state":{"cells":cells,"order":[]}},"en").metrics

## Two different plans pass every criterion, each bad plan fails the one named.
func create(m: Dictionary, sid: String, column: String, goods: Array, bads: Array, misconception: String, played: Dictionary) -> void:
	# The walk only records calculations, so the Create scenario is recorded here.
	Rubric.record(played.book,sid,plan(m,sid,column,goods[0]),10)
	Rubric.record(played.wrong,sid,Module.check_task(m,sid,{"state":{"cells":{},"order":[]}},"en").metrics,10)
	var slipped: Dictionary=Rubric.new_book()
	Rubric.record(slipped,sid,plan(m,sid,column,bads[0][1]),1)
	check(Rubric.misconceptions(m,slipped,"en").any(func(x): return x.id==misconception),"%s %s: the slip names '%s'" % [m.id,sid,misconception])
	for good in goods:
		var r: Dictionary=plan(m,sid,column,good)
		check(r.keys().filter(func(k): return str(k).begins_with("crit.")).all(func(k): return r[k]),"%s %s: a workable plan passes: %s" % [m.id,sid,str(r)])
	check(goods[0]!=goods[1],m.id+": two different plans")
	for bad in bads:
		check(plan(m,sid,column,bad[1]).get("crit."+bad[0],true)==false,"%s %s: an unsafe or infeasible plan fails %s" % [m.id,sid,bad[0]])
	check(Module.sourced(m) and m.disagreements.size()>=2,m.id+" has three confirmed sources and two disagreements")

func run() -> void:
	var source: String=FileAccess.get_file_as_string("res://tests/lean_modules_tests.gd")
	for banned in ["rand"+"f","rand"+"i","Random"+"Number"]: check(not source.contains(banned),"no random call: "+banned)

	# LE13: takt and line balancing, checked against standard_work.gd
	var p13: Dictionary=Walk.walk(self,"le13-takt-line-balancing.json",4)
	var m13: Dictionary=p13.module
	# Printed figure: Lean Enterprise Institute, Lexicon, "Takt Time": 480 minutes / 240 widgets = 2 minutes.
	check(near(want(m13,"s1","lei_takt"),2.0),"LE13: the Lean Enterprise Institute takt example gives 2 minutes")
	# Printed solved exercise: King Saud University IE 314, Lecture 5: 200 min / 60 units = 3.33 min, 13 min of work, 4 stations at least, 78% against takt and 86.7% against the slowest station.
	check(near(snappedf(Standard.takt(200,60).takt,0.01),3.33) and int(ceil(13.0/Standard.takt(200,60).takt))==4 and near(want(m13,"s2","ksu_pct"),100.0*13.0/(5*3),0.05) and near(13.0/(5*Standard.takt(200,60).takt),0.78),"LE13: the King Saud University exercise gives 4 stations and 86.7%")
	# Printed table: Reginato et al. 2016, 480 min / 37 products = 12.97 min; 66.3 min of work needs 5.11, so 6 stations.
	check(near(Standard.takt(480,37).takt,12.97) and near(66.3/Standard.takt(480,37).takt,5.11) and int(ceil(66.3/Standard.takt(480,37).takt))==6,"LE13: the published mixed-line table gives 6 stations")
	var one: Dictionary={"a":1,"b":1,"c":2,"d":2,"e":3,"f":3,"g":4,"h":4}
	var two: Dictionary={"a":1,"c":1,"e":1,"b":2,"g":2,"d":3,"f":4,"h":4}
	create(m13,"s4","station",[one,two],[["takt",one.merged({"b":2,"d":1},true)],["takt",one.merged({"f":2},true)],["four",one.merged({"h":5},true)]],"sum_only",p13)
	var t1: Dictionary=Standard.takt(440,220)
	check(near(t1.takt*60.0,want(m13,"s1","takt_s")) and near(Standard.takt(480,220).takt*60.0,130.909,0.001),"LE13 s1: takt 440 min / 220 units = 2.0 min = 120 s (130.9 s if breaks are wrongly kept)")
	var e1: Array=scenario_of(m13,"s1").data.elements_s
	check(near(e1.reduce(func(a,b): return a+b),want(m13,"s1","content_s")) and int(ceil(450.0/120.0))==int(want(m13,"s1","min_stations")),"LE13 s1: content 450 s, 3.75 rounds up to 4 stations")
	var b2: Dictionary=Standard.balance(scenario_of(m13,"s2").data.elements_s,60.0)
	check(b2.loads==[55.0,55.0,55.0,45.0] and b2.stations==int(want(m13,"s2","stations")) and near(b2.line_cycle,want(m13,"s2","line_cycle_s")) and near(b2.efficiency*100.0,want(m13,"s2","eff_pct"),0.005) and near(b2.idle,want(m13,"s2","idle_s")),"LE13 s2: balance() gives loads 55 55 55 45, cycle 55, efficiency 95.45%, idle 10 s")
	check(near(Standard.takt(440,440).takt*60.0,want(m13,"s2","takt_s")) and b2.line_cycle<60.0,"LE13 s2: takt 60 s is not the cycle 55 s")
	var t3: float=Standard.takt(440,528).takt*60.0
	var b3: Dictionary=Standard.balance(scenario_of(m13,"s3").data.elements_s,t3)
	var cap: float=26400.0/55.0
	check(near(t3,want(m13,"s3","takt_s")) and b3.loads==[25.0,50.0,50.0,40.0,45.0] and b3.stations==int(want(m13,"s3","min_stations")) and near(b3.line_cycle,want(m13,"s3","new_cycle_s")),"LE13 s3: takt 50 s needs 5 stations, loads 25 50 50 40 45")
	check(near(cap,want(m13,"s3","capacity_units")) and near(528.0-cap,want(m13,"s3","short_units")) and near(528.0*55.0/60.0-440.0,want(m13,"s3","overtime_min")) and near(55.0-t3,want(m13,"s3","overload_s")),"LE13 s3: 480 units, 48 short, 44 min overtime, 5 s over takt")
	var b4: Dictionary=Standard.balance(scenario_of(m13,"f1").data.elements_s,Standard.takt(420,252).takt*60.0)
	check(near(Standard.takt(420,252).takt*60.0,want(m13,"f1","takt_s")) and b4.stations==2 and near(b4.line_cycle-100.0,want(m13,"f1","spare_s")) and b4.loads==[100.0,100.0],"LE13 follow-up: takt 100 s, 2 stations, no spare time")
	check(Standard.balance([70.0],60.0).has("error") and Standard.balance([],60.0).has("error") and Standard.balance([10.0],0.0).has("error"),"balance() refuses an element longer than takt, empty work and no takt")
	Walk.grade(self,"le13-takt-line-balancing.json",p13)

	# LE4: standard work, checked against standard_work.gd
	var p4: Dictionary=Walk.walk(self,"le4-standard-work.json",4)
	var m4: Dictionary=p4.module
	# Printed figure: MIT ESD.60 module 8.1 (Ducharme and Ruddick), 8 hours / 4 units = takt of 2 hours.
	check(near(want(m4,"s1","mit_takt"),2.0),"LE4: the MIT takt example gives 2 hours")
	# Printed figure: Santos, Santos and Santos 2021, Gestão & Produção 28(1): 510 minutes for 3 routes = 170 minutes a route.
	check(near(Standard.takt(510,3).takt,170.0),"LE4: the published case study's takt of 170 minutes a route")
	var keep: Dictionary={"load":"before","deburr":"during","gauge":"after","walk":"after","unload":"after"}
	var move: Dictionary={"load":"before","deburr":"next","gauge":"during","walk":"during","unload":"after"}
	create(m4,"s4","when",[keep,move],[["check",move.merged({"gauge":"next"},true)],["check",move.merged({"gauge":"before"},true)],["safe",move.merged({"load":"during"},true)],["during",keep.merged({"walk":"during"},true)],["outside",move.merged({"deburr":"after","gauge":"after","walk":"after"},true)]],"drop_the_check",p4)
	var d1: Dictionary=scenario_of(m4,"s1").data
	var takt1: float=Standard.takt(450,300).takt*60.0
	var c1: Dictionary=Standard.check_sequence(seq_of(m4,"s1"))
	check(near(takt1,want(m4,"s1","takt_s")) and c1.feasible and c1.cycle==int(want(m4,"s1","cycle_s")) and c1.serial_cycle==102 and near(takt1-c1.cycle,want(m4,"s1","margin_s")) and near(100.0*c1.operator_minutes/takt1,want(m4,"s1","busy_pct")),"LE4 s1: takt 90 s, cycle 72 s (serial 102 s), margin 18 s, operator 80% busy")
	var d2: Dictionary=scenario_of(m4,"s2").data
	var sa: Dictionary=Standard.stats(d2.a,90.0)
	var sb: Dictionary=Standard.stats(d2.b,90.0)
	check(near(sa.mean,want(m4,"s2","mean_a")) and near(sb.mean,want(m4,"s2","mean_b")) and near(sb.max-sb.min,want(m4,"s2","range_b")) and near(sb.over_takt*10.0,want(m4,"s2","over_b")) and near(sb.over_takt*100.0,want(m4,"s2","over_pct_b")) and sa.over_takt==0.0,"LE4 s2: A averages 72 s, B 82 s with range 40 s and 4 of 10 cycles over takt: the mean hides the misses")
	check(sb.mean<90.0 and sb.over_takt>0.0 and sb.sd>sa.sd*5.0,"LE4 s2: B's average is under takt, yet B misses it and spreads more than five times as wide")
	var d3: Dictionary=scenario_of(m4,"s3").data
	var after: Array=[
		{"name":"Load","kind":"manual","from":0,"to":15},{"name":"Machine","kind":"machine","from":15,"to":45,"unattended":true},
		{"name":"Check","kind":"check","from":15,"to":30},{"name":"Walk","kind":"walk","from":30,"to":37},{"name":"Unload","kind":"manual","from":45,"to":55}]
	var c3: Dictionary=Standard.check_sequence(after)
	check(c3.feasible and c3.cycle==int(want(m4,"s3","new_cycle_s")) and c3.operator_minutes==47 and near(d3.current_cycle_s-d3.takt_s,want(m4,"s3","gap_s")) and near(d3.takt_s-c3.cycle,want(m4,"s3","margin_s")) and near(d3.next_own_s+d3.moved_s,want(m4,"s3","next_s")),"LE4 s3: after moving the deburr the cycle is 55 s (operator work 47 s, the machine sets the floor), margin 5 s, next station 55 s")
	var cf: Dictionary=Standard.check_sequence(seq_of(m4,"f1"))
	check(cf.feasible and cf.cycle==int(want(m4,"f1","cycle_s")) and cf.serial_cycle==135 and near(Standard.takt(420,210).takt*60.0,want(m4,"f1","takt_s")) and near(120.0-cf.cycle,want(m4,"f1","margin_s")),"LE4 follow-up: takt 120 s, cycle 105 s (serial 135 s), margin 15 s")
	var overlap: Dictionary=Standard.check_sequence([{"name":"A","kind":"manual","from":0,"to":10},{"name":"B","kind":"check","from":5,"to":15}])
	check(not overlap.feasible,"the sequence checker still refuses two jobs for one operator at once")
	Walk.grade(self,"le4-standard-work.json",p4)

	# LE16: OEE, checked against maintenance.gd oee()
	var p16: Dictionary=Walk.walk(self,"le16-oee.json",4)
	var m16: Dictionary=p16.module
	# Printed figure: Lean Enterprise Institute, Lexicon, "Overall Equipment Effectiveness": 0.90 x 0.95 x 0.99 = 84.6%.
	check(near(want(m16,"s1","lei_pct"),84.6) and near(0.90*0.95*0.99*100.0,84.6,0.05),"LE16: the Lean Enterprise Institute OEE example gives 84.6%")
	# Printed worked example: Vorne, oee.com: 420 planned min, 47 down, 1.0 s ideal, 19,271 made, 423 rejected = 88.81%, 86.11%, 97.80%, 74.79%. In seconds.
	var printed: Dictionary=Maintenance.oee(420*60,47*60,373*60,373*60-19271,423)
	check([printed.availability,printed.performance,printed.quality,printed.oee].map(func(x): return snappedf(x*100.0,0.01))==[88.81,86.11,97.8,74.79],"LE16: the published worked example, factor by factor "+str(printed))
	check(Module.scenario(m16,"f1").task.items.all(func(i): return m16.rubric.follow_up.outcomes[0].when.all.any(func(w): return w.metric=="ok."+i.id)),"LE16: the unfamiliar case must get all three factors and OEE right")
	var small: Dictionary={"l1":"leave","l2":"fix","l3":"fix","l4":"fix","l5":"leave","l6":"leave"}
	var rejects: Dictionary=small.merged({"l4":"leave","l5":"fix"},true)
	create(m16,"s4","action",[small,rejects],[["demand",small.merged({"l1":"fix","l2":"leave","l3":"leave","l6":"fix"},true)],["budget",small.merged({"l1":"fix"},true)]],"visible_loss_first",p16)
	for pair in [[small.merged({"l3":"leave"},true),[]],[small.merged({"l1":"fix"},true),["visible_loss_first"]]]: # too few minutes without breakdowns is a miss, not this slip
		var plan_book: Dictionary=Rubric.new_book()
		Rubric.record(plan_book,"s4",plan(m16,"s4","action",pair[0]),1)
		check(Rubric.misconceptions(m16,plan_book,"en").map(func(x): return x.id)==pair[1],"LE16 s4: 'fix what everyone notices' is named only when money goes to breakdowns: "+str(pair[0]))
	var o1: Dictionary=Maintenance.oee(400,50,350,70,14)
	check(near(o1.availability*100.0,want(m16,"s1","avail_pct")) and near(o1.performance*100.0,want(m16,"s1","perf_pct")) and near(o1.quality*100.0,want(m16,"s1","qual_pct")) and near(o1.oee*100.0,want(m16,"s1","oee_pct")) and near(o1.oee,266.0/400.0,1e-9),"LE16 s1: 87.5% x 80% x 95% = 66.5% = 266 good units in 400 min")
	check(480-80==int(want(m16,"s1","planned_min")) and near(350.0/480.0*100.0,72.917,0.001),"LE16 s1: planned time 400 min; 72.9% is the wrong 480 denominator")
	var o2: Dictionary=Maintenance.oee(400,50,350,60,20)
	var losses: Array=scenario_of(m16,"s2").data.losses_min
	check(near(o2.availability*100.0,want(m16,"s2","avail_pct")) and near(o2.performance*100.0,want(m16,"s2","perf_pct")) and near(o2.quality*100.0,want(m16,"s2","qual_pct")) and near(o2.oee*100.0,want(m16,"s2","oee_pct")) and near(o2.oee,(400.0-losses.reduce(func(a,b): return a+b))/400.0,1e-9),"LE16 s2: availability 87.5%, performance 82.86%, quality 93.10%, OEE 67.5% = (400 - 130) / 400")
	check(losses.find(losses.max())+1==int(want(m16,"s2","top_loss")) and losses[0]<losses[2],"LE16 s2: the biggest single loss is small stops (3), not breakdowns (1)")
	var good3: float=0.75*420.0
	check(near(good3,want(m16,"s3","good_now")) and near(300.0/420.0*100.0,want(m16,"s3","oee_needed_pct")) and near(0.85*420.0-300.0,want(m16,"s3","excess_units")) and near((0.85*420.0-300.0)*12.0,want(m16,"s3","stock_cash")),"LE16 s3: 315 units now, 71.43% needed, 57 extra units at 85%, $684 of stock a shift")
	var of: Dictionary=Maintenance.oee(360,45,315,45,13)
	check(near(of.availability*100.0,want(m16,"f1","avail_pct")) and near(of.performance*100.0,want(m16,"f1","perf_pct")) and near(of.quality*100.0,want(m16,"f1","qual_pct")) and near(of.oee*100.0,want(m16,"f1","oee_pct")) and near(of.oee,514.0/720.0,1e-9),"LE16 follow-up: 87.5%, 85.71%, 95.19%, OEE 71.39% = 514 / 720 ideal units")
	Walk.grade(self,"le16-oee.json",p16)

	# LE2: the eight wastes (register and a follow-up calculation)
	var p2: Dictionary=Walk.walk(self,"le2-eight-wastes.json",3,false)
	var m2: Dictionary=p2.module
	check(m2.tier=="C" and m2.scenarios.size()==3 and m2.registers.walk.columns[0].choices.size()==8,"LE2 is a tier C lesson with a sorting case, a planning case, a judging case and the eight wastes as choices")
	var spec: Dictionary=Module.register_spec(m2,"s1")
	var cells: Dictionary={}
	var rows_minutes: Array=[]
	for r in Reg.rows(spec):
		for col in ["waste","minutes"]:
			var k: String=Reg.key(str(r.id),col)
			cells[k]=spec.answer.cells[k].accept[0]
		rows_minutes.append(int(cells[Reg.key(str(r.id),"minutes")]))
	var order: Array=spec.answer.rank.accept[0]
	var good: Dictionary=Module.check_task(m2,"s1",{"state":{"cells":cells,"order":order}},"en")
	check(good.metrics.cells_pct==100.0 and good.metrics.rank_ok and good.metrics.rank_consistent and good.metrics.complete,"LE2 s1: the answer key and its ranking are accepted")
	check(rows_minutes==[25,30,40,60,18,20] and order==["r4","r3","r2","r1","r6","r5"],"LE2 s1: ranked by minutes 60, 40, 30, 25, 20, 18")
	var follow: Dictionary=Module.check_task(m2,"f1",{"values":{"waiting_min":60,"processing_min":23,"total_min":93}},"en")
	check(follow.metrics.complete and follow.metrics.items_pct==100.0 and 40+20==60 and 15+8==23 and 60+23+10==93,"LE2 follow-up: waiting 60, extra processing 23, total 93 minutes")
	var book: Dictionary=Rubric.new_book()
	Rubric.record(book,"s1",good.metrics,1)
	Rubric.record(book,"f1",follow.metrics,2)
	var fixes: Dictionary={"r1":"leave","r2":"fix","r3":"fix","r4":"fix","r5":"leave","r6":"leave"}
	create(m2,"s2","action",[fixes,fixes.merged({"r2":"leave","r6":"fix"},true)],[["recover",fixes.merged({"r4":"leave"},true)],["hours",fixes.merged({"r1":"fix"},true)]],"easiest_first",{"book":book,"wrong":Rubric.new_book()})
	var verdicts: Dictionary={"p1":"needed","p2":"moves","p3":"removes","p4":"moves","p5":"removes"}
	Rubric.record(book,"s3",plan(m2,"s3","verdict",verdicts),12)
	for slip in [["p1","removes","needed_is_waste"],["p2","removes","overproduction_is_good"],["p4","removes","moved_is_removed"]]:
		var judged: Dictionary=Rubric.new_book()
		Rubric.record(judged,"s3",plan(m2,"s3","verdict",verdicts.merged({slip[0]:slip[1]},true)),1)
		check(Rubric.misconceptions(m2,judged,"en").map(func(x): return x.id)==[slip[2]],"LE2 s3: a wrong judgement on %s names '%s'" % [slip[0],slip[2]])
	var pallets: Dictionary=cells.duplicate()
	pallets[Reg.key("r6","waste")]="transport"
	check(Module.check_task(m2,"s1",{"state":{"cells":pallets,"order":order}},"en").metrics["ok.r6.waste"],"LE2 s1: the moved pallets are accepted as transportation too")
	var score: Dictionary=Rubric.evaluate(m2,book,"en")
	check(score.status=="passed" and score.pct>=99.0 and Rubric.misconceptions(m2,book,"en").is_empty(),"LE2: right work passes with no misconception")
	# each slip is named by its row
	for slip in [["r1","motion","transport_is_motion"],["r3","inventory","stock_not_the_run"],["r5","processing","rework_is_a_step"]]:
		var wrong: Dictionary=cells.duplicate()
		wrong[Reg.key(slip[0],"waste")]=slip[1]
		var bk: Dictionary=Rubric.new_book()
		Rubric.record(bk,"s1",Module.check_task(m2,"s1",{"state":{"cells":wrong,"order":order}},"en").metrics,1)
		check(Rubric.misconceptions(m2,bk,"en").any(func(x): return x.id==slip[2]),"LE2 s1: a wrong type on %s names '%s'" % [slip[0],slip[2]])
	var bad: Dictionary=cells.duplicate()
	for r in Reg.rows(spec):
		bad[Reg.key(str(r.id),"waste")]="talent"
		bad[Reg.key(str(r.id),"minutes")]=1
	var wb: Dictionary=Rubric.new_book()
	Rubric.record(wb,"s1",Module.check_task(m2,"s1",{"state":{"cells":bad,"order":order.duplicate()}},"en").metrics,1)
	Rubric.record(wb,"f1",Module.check_task(m2,"f1",{"values":{"waiting_min":1,"processing_min":1,"total_min":1}},"en").metrics,2)
	Rubric.record(wb,"s2",Module.check_task(m2,"s2",{"state":{"cells":{},"order":[]}},"en").metrics,1)
	Rubric.record(wb,"s3",Module.check_task(m2,"s3",{"state":{"cells":{},"order":[]}},"en").metrics,1)
	check(Rubric.evaluate(m2,wb,"en").status=="not_passed","LE2: all-wrong sorting does not pass")
	check(Module.export_markdown(m2,"en").contains("**%s**" % Walk.label_of(m2)) and Module.spanish_gaps(m2).is_empty(),"LE2: instructor export and Spanish are complete")

	for id in ["le13-takt-line-balancing","le4-standard-work","le16-oee","le2-eight-wastes"]:
		check(Module.list().has(id),id+" is listed by Module.list(), so the module player opens it")

	if failures.is_empty():
		print("PASS: lean modules %d checks: ACC-1950 ACC-1951 ACC-1952 ACC-1953" % checks)
		quit(0)
	else:
		for f in failures: printerr("FAIL: "+f)
		print("FAIL: lean modules %d of %d checks failed" % [failures.size(),checks])
		quit(1)
