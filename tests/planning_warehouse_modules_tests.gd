extends "res://tests/test_case.gd"
## Method modules PR3 (material requirements), PR2 (master schedule), WA1 (slotting) and WA2 (picking), ACC-4620.
## Each published worked example is asserted here as printed, then reworked by the shared statistics engine, and the
## module's own cases are checked against what the simulation does with the same numbers.
const Walk=preload("res://tests/module_walk.gd")
const Stats=preload("res://game/sim/stats.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Module=preload("res://game/sim/method_module.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Inventory=preload("res://game/sim/inventory_policy.gd")

func run() -> void:
	pr3()
	if failures.is_empty(): print("PASS: planning and warehouse modules %d checks: ACC-4620" % checks)
	quit(0 if failures.is_empty() else 1)

## The accepted answer of every cell a register marks.
func right_cells(m: Dictionary, sid: String) -> Dictionary:
	var cells: Dictionary={}
	var answers: Dictionary=Module.register_spec(m,sid).get("answer",{}).get("cells",{})
	for k in answers:
		var first=answers[k].accept[0]
		cells[k]=first if not first is Dictionary else first.get("min",0)
	return cells

func judge(m: Dictionary, sid: String, cells: Dictionary) -> Dictionary:
	return Module.check_task(m,sid,{"state":{"cells":cells,"order":[]}},"en").metrics

## One cell changed from the right answer must name this misconception, and only then.
func slips(m: Dictionary, sid: String) -> void:
	var good: Dictionary=right_cells(m,sid)
	var clean: Dictionary=judge(m,sid,good)
	check(clean.cells_pct==100.0 and clean.complete and not clean.keys().any(func(k): return k.begins_with("misconception.")),"%s %s: the right table is accepted and names no slip" % [m.id,sid])
	var answers: Dictionary=Module.register_spec(m,sid).answer.cells
	for k in answers:
		for given in answers[k].get("errors",{}):
			var cells: Dictionary=good.duplicate()
			cells[k]=float(given) if str(given).is_valid_float() else given
			var marked: Dictionary=judge(m,sid,cells)
			check(not marked["ok."+k],"%s %s: %s in %s is wrong" % [m.id,sid,given,k])
			if answers[k].errors[given].has("misconception"): check(marked.get("misconception."+str(answers[k].errors[given].misconception),false),"%s %s: %s in %s names its slip" % [m.id,sid,given,k])

## Every misconception is named by at least one wrong answer in a case it lists.
func all_slips_named(m: Dictionary) -> void:
	for x in m.misconceptions:
		var found: bool=x.detect.any.any(func(c): return not str(c.metric).begins_with("misconception."))
		for sid in x.exposed_by:
			var s: Dictionary=Module.scenario(m,sid)
			for i in s.task.get("items",[]):
				if i.get("errors",[]).any(func(e): return e.misconception==x.id): found=true
			if s.task.type=="register":
				for rule in Module.register_spec(m,sid).get("answer",{}).get("cells",{}).values():
					if rule.get("errors",{}).values().any(func(e): return str(e.get("misconception",""))==x.id): found=true
		check(found,"%s: a wrong answer triggers '%s'" % [m.id,x.id])

func finish(m: Dictionary, file: String, played: Dictionary, create: String, plan: Dictionary) -> void:
	for s in Walk.scenarios_of(m):
		if s.task.type=="calculation": continue
		var cells: Dictionary=plan if s.id==create else right_cells(m,s.id)
		if s.task.type=="register": Rubric.record(played.book,s.id,judge(m,s.id,cells),10)
		var empty: Dictionary=Module.check_task(m,s.id,{"state":{"cells":{},"order":[]}},"en").metrics
		Rubric.record(played.wrong,s.id,empty,10)
	Walk.grade(self,file,played)
	check(Rubric.misconceptions(m,played.book,"en").is_empty(),file+": right work shows no misconception")
	all_slips_named(m)

func grid(columns: Dictionary) -> Dictionary: # {column: [week 1, week 2, ...]} to cells
	var cells: Dictionary={}
	for col in columns:
		for i in columns[col].size(): cells["w%d.%s" % [i+1,col]]=float(columns[col][i])
	return cells

func pr3() -> void:
	var file:="pr3-bill-of-materials.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Beasley, OR-Notes, MRP: chairs 135, 90 and 60 started in weeks 3, 5 and 6; seats 25, 90, 60; backs 85 and legs 460 first.
	var chairs: Dictionary=Stats.mrp([150,0,70,0,175,0,90,60],[],260,2)
	check(chairs.projected==[110.0,110.0,40.0,40.0,0.0,0.0,0.0,0.0] and chairs.releases==[0.0,0.0,135.0,0.0,90.0,60.0,0.0,0.0],"PR3 published: chairs left and chair starts "+str(chairs))
	var starts: Array=[0,0,135,0,90,60]
	var seats: Array=Stats.mrp(starts,[50],60,2).releases
	var backs: Array=Stats.mrp(starts,[10],40,2).releases
	var legs: Array=Stats.mrp(starts.map(func(x): return x*4),[],80,1).releases
	check(seats.slice(0,4)==[25.0,0.0,90.0,60.0] and backs[0]==85.0 and legs[1]==460.0,"PR3 published: seats, backs and legs "+str([seats,backs,legs]))
	var s1: Dictionary=right_cells(m,"s1")
	var s2: Dictionary=right_cells(m,"s2")
	for i in 8: check(float(s1["left.w%d" % (i+1)])==chairs.projected[i] and float(s1["start.w%d" % (i+1)])==chairs.releases[i],"PR3 s1: week %d as published" % (i+1))
	for i in 5: check(float(s2["seat.w%d" % (i+1)])==seats[i] and float(s2["back.w%d" % (i+1)])==backs[i] and float(s2["leg.w%d" % (i+1)])==legs[i],"PR3 s2: parts for week %d" % (i+1))
	# s3 is what the game's own forecast says about the same stock, late delivery and demand.
	var ledger: Dictionary=Inventory.empty_ledger()
	ledger.items={"back":{"suppliers":[]}}
	ledger.lots=[{"item":"back","state":"available","quantity":50,"expires_at":-1}]
	ledger.orders=[{"id":1,"item":"back","status":"open","ordered":85,"received":0,"window":[4,4],"supplier":"B"}]
	var late: Dictionary=Inventory.forecast(ledger,"back",[{"order":"Chairs","qty":135,"due":3}],2).shortages[0]
	var right: Dictionary=Walk.right(Module.scenario(m,"s3"))
	check(late.short==85 and late.covered_at==4 and right.start_now==135-late.short and right.ready==late.covered_at+2 and right.missing==175-40-right.start_now and right.idle_cash==late.short*(12+4*3) and is_equal_approx(right.crew,late.short*0.5),"PR3 s3: the game's stock forecast finds the same 85 missing backs until week 4 "+str(late))
	# s4: held stock and late orders, by the same forecast.
	var parts: Dictionary=right_cells(m,"s4")
	ledger.lots=[{"item":"back","state":"available","quantity":25,"expires_at":-1},{"item":"back","state":"quarantined","quantity":15,"expires_at":-1}]
	ledger.orders=[]
	check(Inventory.forecast(ledger,"back",[{"order":"Shaft","qty":30,"due":2}],1).shortages[0].short==int(parts["shaft.short"]),"PR3 s4: the game does not count held stock either")
	check(Stats.project(0,[0,0,0,20],[0,20,0,0])==[0.0,-20.0,-20.0,0.0] and Stats.mrp([0,0,0,200],[],120,1).releases[2]==float(parts["bolt.short"]),"PR3 s4: motors come two weeks late, 80 bolts are ordered in week 3")
	for sid in ["s1","s2","s4","f1"]: slips(m,sid)
	var kits: Dictionary=right_cells(m,"f1")
	var kit: Array=Stats.mrp([0,0,0,50,0,40],[],15,1).releases
	var pouch: Array=Stats.mrp(kit,[],10,2).releases
	var roll: Array=Stats.mrp(kit.map(func(x): return x*3),[],30,1,50).releases
	for i in 5: check(float(kits["kit.w%d" % (i+1)])==kit[i] and float(kits["pouch.w%d" % (i+1)])==pouch[i] and float(kits["roll.w%d" % (i+1)])==roll[i],"PR3 f1: week %d" % (i+1))
	# s5: the player's own plan. Early and late plans pass; each unworkable one fails for its own reason.
	var late_plan: Dictionary=grid({"bench":[0,20,30,30,30,0],"frame":[20,30,30,0,0,0],"slat":[30,180,180,180,0,0]})
	var early: Dictionary=grid({"bench":[10,20,30,30,20,0],"frame":[30,30,20,0,0,0],"slat":[90,180,180,120,0,0]})
	var crit=func(cells: Dictionary) -> Array:
		var r: Dictionary=judge(m,"s5",cells)
		return r.keys().filter(func(k): return k.begins_with("crit.") and not r[k]).map(func(k): return k.substr(5))+(["crew"] if r.cells_pct<100.0 else [])
	check(crit.call(late_plan).is_empty() and crit.call(early).is_empty(),"PR3 create: a late and an early plan both pass %s %s" % [crit.call(late_plan),crit.call(early)])
	var broken=func(col: String, weeks: Array) -> Array:
		var cells: Dictionary=late_plan.duplicate()
		cells.merge(grid({col:weeks}),true)
		return crit.call(cells)
	check(broken.call("bench",[0,0,30,40,30,10])==["deliver","crew"] or broken.call("bench",[0,0,30,40,30,10]).has("deliver"),"PR3 create: starting in the week of need leaves customers waiting")
	check(broken.call("bench",[0,10,30,40,30,0]).has("crew"),"PR3 create: 40 benches a week is more than the crew can start")
	check(broken.call("bench",[30,30,30,20,0,0]).has("deliver"),"PR3 create: building everything early blocks the fire exit")
	check(broken.call("frame",[15,30,30,0,0,0])==["frames"],"PR3 create: counting the 5 bent frames leaves the crew short")
	check(broken.call("frame",[80,0,0,0,0,0])==["frame_room"],"PR3 create: one big frame order overfills the rack")
	check(broken.call("slat",[0,30,30,30,0,0]).has("slats"),"PR3 create: one slat a bench stops the crew")
	check(broken.call("slat",[570,0,0,0,0,0])==["slat_room"],"PR3 create: all slats at once do not fit")
	var blank: Dictionary=late_plan.duplicate()
	blank.erase("w6.slat")
	check(judge(m,"s5",blank)["crit.slats"]==false,"PR3 create: an empty week is not a plan")
	check(Module.check_task(m,"s5",{"state":{"cells":late_plan,"order":[]}},"es").criteria[0].text.contains("Los tuyos, fila a fila: 10, 10, 10, 10, 0, 0."),"PR3 create: the player sees their own stock week by week, in Spanish")
	finish(m,file,p,"s5",late_plan)
