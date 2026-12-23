extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules on records you can trust: SU14 (invoice matching), ACC-4800.
## The helpers come from the planning and warehouse suite. Published examples are asserted as printed; the module's own cases
## are worked out again here from the papers, not read from the answers.

func run() -> void:
	su14()
	if failures.is_empty(): print("PASS: stock records modules %d checks: ACC-4800" % checks)
	quit(0 if failures.is_empty() else 1)

func su14() -> void:
	var file:="su14-invoice-matching.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# OpenStax, Principles of Accounting 1, section 6.3: 80 printers at $100, 15 returned, 4 with $30 off, 5% within 15 days; $6,380 is printed.
	var owed: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(owed.owed==8000-1500-120 and owed.owed==6380 and is_equal_approx(owed.early,owed.owed*0.95) and owed.late==owed.owed,"SU14 s1: the published printers "+str(owed))
	# order price, units accepted, price billed, units billed, paid or billed before, limit a line
	var desk: Dictionary={"n1":[10,80,10,100,false],"d7b":[25,40,25,40,true],"s20":[4,120+80,4,200,false],"v3":[300,10,330,10,false],"p9":[0,0,450,1,false],"n5":[12,60-12,12,60,false],"l2":[8,50,8.2,50,false],"t4":[20,0,20,30,false]}
	var kitchen: Dictionary={"m31":[1.2,180,1.2,180,false],"m32":[1.2,120,1.2,140,false],"may":[1.2,300,1.2,320,true],"b8":[2,90-10,2,90,false],"c5":[250,1,250,1,false],"f2":[14,50,15.5,50,false],"t1":[0,0,96,1,false]}
	for pair in [["s2",desk,50.0],["f1",kitchen,20.0]]:
		var cells: Dictionary=right_cells(m,pair[0])
		check(cells.size()==pair[1].size()*2,"SU14 %s: every paper is marked" % pair[0])
		for r in pair[1]:
			var q: Array=pair[1][r]
			var over: float=(q[2]-q[0])*q[3]
			var found: String="none" if q[0]==0 else "twice" if q[4] else "wait" if q[1]==0 else "price" if over>pair[2] else "short" if q[1]<q[3] else "ok"
			var pay: float=0.0 if found in ["none","twice","wait","price"] else mini(q[1],q[3])*q[2]
			check(cells[r+".find"]==found and is_equal_approx(float(cells[r+".pay"]),pay),"SU14 %s %s: the papers give %s and $%s" % [pair[0],r,found,pay])
		slips(m,pair[0])
	var nothing: Dictionary=right_cells(m,"s2")
	for k in nothing:
		if k.ends_with(".pay"): nothing[k]=0.0
	var held: Dictionary=Rubric.new_book()
	Rubric.record(held,"s2",judge(m,"s2",nothing),10)
	check(Rubric.evaluate(m,held,"en").outcomes.any(func(o): return o.id=="match" and o.level==0),"SU14 s2: paying nobody at all earns no level")
	var way: Dictionary=Walk.right(Module.scenario(m,"s3"))
	check(way.agreed==3000*0.98 and is_equal_approx(way.a,(3300-3000)*0.98*0.4) and way.b==3000*0.02+500 and is_equal_approx(way.save,way.a-45),"SU14 s3: what each way costs "+str(way))
	# s4: the player's own rule. Six of the 243 plans with full checks on equipment fit both limits.
	var plan=func(picks: Dictionary) -> Dictionary:
		var cells: Dictionary={"equip.check":"three"}
		for r in ["rent","small","parts","equip","repair","new"]: cells[r+".reason"]="It is worth the minutes."
		for r in picks: cells[r+".check"]=picks[r]
		return cells
	var fit: int=0
	for i in 243:
		var picks: Dictionary={}
		var n: int=i
		for r in ["rent","small","parts","repair","new"]:
			picks[r]=["inv","two","three"][n%3]
			n/=3
		var got: Dictionary=judge(m,"s4",plan.call(picks))
		if got["crit.time"] and got["crit.loss"]: fit+=1
	check(fit==6,"SU14 create: six rules fit both limits (%d)" % fit)
	var lean: Dictionary=plan.call({"rent":"inv","small":"inv","parts":"three","repair":"three","new":"three"})
	var other: Dictionary=plan.call({"rent":"two","small":"two","parts":"three","repair":"two","new":"three"})
	for cells in [lean,other]:
		var r: Dictionary=judge(m,"s4",cells)
		check(r["crit.time"] and r["crit.loss"] and r["crit.why"] and r.cells_pct==100.0,"SU14 create: two different rules pass")
	var loose: Dictionary=judge(m,"s4",plan.call({"rent":"two","small":"two","parts":"two","repair":"two","new":"two"}))
	var strict: Dictionary=judge(m,"s4",plan.call({"rent":"three","small":"three","parts":"three","repair":"three","new":"three"}))
	check(not loose["crit.loss"] and loose["crit.time"] and strict["crit.loss"] and not strict["crit.time"],"SU14 create: the same check for every bill fails, light or full")
	finish(m,file,p,{"s4":lean})
