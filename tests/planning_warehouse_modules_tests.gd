extends "res://tests/test_case.gd"
## Method modules PR3 (material requirements), PR2 (master schedule), WA1 (slotting), WA2 (picking), WA4
## (putaway and refill rules) and WA5 (rotation by date), ACC-4620.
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
	pr2()
	wa1()
	wa2()
	wa4()
	wa5()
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

## One cell changed from the right answer must name this misconception, and only then. `plan` fills the cells left free;
## `empty` are the fields that the sheet tells the player to leave empty.
func slips(m: Dictionary, sid: String, plan: Dictionary={}, empty: Dictionary={}) -> void:
	var good: Dictionary=right_cells(m,sid).merged(plan,true)
	var clean: Dictionary=judge(m,sid,good)
	check(clean.cells_pct==100.0 and judge(m,sid,good.merged(empty)).complete and not clean.keys().any(func(k): return k.begins_with("misconception.")),"%s %s: the right table is accepted and names no slip" % [m.id,sid])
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
		var found: bool=x.detect.get("any",x.detect.get("all",[])).any(func(c): return not str(c.metric).begins_with("misconception."))
		for sid in x.exposed_by:
			var s: Dictionary=Module.scenario(m,sid)
			if s.task.get("criteria",[]).any(func(c): return x.id in c.get("slips",{}).values()): found=true
			for i in s.task.get("items",[]):
				if i.get("errors",[]).any(func(e): return e.get("misconception","")==x.id): found=true
			if s.task.type=="register":
				for rule in Module.register_spec(m,sid).get("answer",{}).get("cells",{}).values():
					if rule.get("errors",{}).values().any(func(e): return str(e.get("misconception",""))==x.id): found=true
		check(found,"%s: a wrong answer triggers '%s'" % [m.id,x.id])

## plans: {scenario id: cells} where the player's own plan is judged, not one stored answer.
func finish(m: Dictionary, file: String, played: Dictionary, plans: Dictionary) -> void:
	for s in Walk.scenarios_of(m):
		if s.task.type=="calculation": continue
		if s.task.type=="decision":
			var top: Dictionary=s.task.options.reduce(func(a,b): return a if int(a.level)>=int(b.level) else b)
			Rubric.record(played.book,s.id,Module.check_task(m,s.id,{"choice":top.id},"en").metrics,10)
		var cells: Dictionary=plans.get(s.id,right_cells(m,s.id))
		if s.task.type=="register": Rubric.record(played.book,s.id,judge(m,s.id,cells),10)
		var empty: Dictionary=Module.check_task(m,s.id,{"state":{"cells":{},"order":[]}},"en").metrics
		Rubric.record(played.wrong,s.id,empty,10)
	Walk.grade(self,file,played)
	check(Rubric.misconceptions(m,played.book,"en").is_empty(),file+": right work shows no misconception")
	all_slips_named(m)

## The map drawn of a plan shows the same metres as the criterion counts, names every place, and a blank page draws nothing.
func drawn(m: Dictionary, sid: String, cells: Dictionary, metres: float) -> void:
	var plan: Dictionary=Module.check_task(m,sid,{"state":{"cells":cells,"order":[]}},"es").floor
	check(is_equal_approx(plan.trips.reduce(func(sum,trip): return sum+trip.times*trip.metres,0.0),metres),"%s %s: the map shows %s m" % [m.id,sid,metres])
	check(plan.trips.all(func(trip): return not trip.stops.is_empty() and trip.stops.all(func(stop): return plan.places.has(stop))),"%s %s: every trip ends at a place on the map" % [m.id,sid])
	check(not Module.check_task(m,sid,{"state":{"cells":{},"order":[]}},"en").has("floor"),"%s %s: a blank page draws no map" % [m.id,sid])

func grid(columns: Dictionary) -> Dictionary: # {column: [week 1, week 2, ...]} to cells
	var cells: Dictionary={}
	for col in columns:
		for i in columns[col].size(): cells["w%d.%s" % [i+1,col]]=float(columns[col][i])
	return cells

## The one walking rule of the warehouse map: along the front, into each aisle as far as the furthest stop, back the same way.
## `stops` are places such as "B2"; aisles open 5, 15 and 25 m from the dock and places lie 5, 10 and 15 m inside.
func round_trip(stops: Array) -> float:
	var front: float=0.0
	var deep: Dictionary={}
	for stop in stops:
		front=maxf(front,{"A":5.0,"B":15.0,"C":25.0}[stop[0]])
		deep[stop[0]]=maxf(deep.get(stop[0],0.0),5.0*int(stop[1]))
	return 2.0*(front+deep.values().reduce(func(a,b): return a+b,0.0))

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
	finish(m,file,p,{"s5":late_plan})

func pr2() -> void:
	var file:="pr2-master-schedule.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# ETH Zurich, OPESS: figure 5.3.5.1 (product PR) and exercise 5.7.2 (can openers): stock left, then the running promise.
	var promise=func(left: Array) -> Array: return range(left.size()).map(func(i): return left.slice(i).min())
	var pr: Array=Stats.project(12,[0,30,0,30,0],[5,3,25,20,10])
	check(pr==[7.0,34.0,9.0,19.0,9.0] and promise.call(pr)==[7.0,9.0,9.0,9.0,9.0],"PR2 published: ETH figure 5.3.5.1 "+str(pr))
	var openers: Array=Stats.project(800,[600,600,600,600,450,450],[0,1200,0,1400,0,450])
	check(openers==[1400.0,800.0,1400.0,600.0,1050.0,1050.0] and promise.call(openers)==[600.0,600.0,600.0,600.0,1050.0,1050.0],"PR2 published: ETH exercise 5.7.2 "+str(openers))
	var s1: Dictionary=right_cells(m,"s1")
	for i in 6: check(float(s1["left.m%d" % (i+1)])==openers[i] and float(s1["free.m%d" % (i+1)])==promise.call(openers)[i],"PR2 s1: month %d as published" % (i+1))
	# s3: what is free comes from the agreed plan and real orders only; each request is judged against it.
	var free: Array=promise.call(Stats.project(20,[40,20,60,20,60,40],[25,50,20,10,5,0]))
	var s3: Dictionary=right_cells(m,"s3")
	for ask in [["hotel",2,5,"yes"],["shop",1,20,"later"],["clinic",2,10,"change"],["dealer",3,40,"yes"],["export",4,60,"batch"]]:
		check(float(s3[ask[0]+".free"])==free[ask[1]-1] and s3[ask[0]+".say"]==ask[3] and (ask[3]=="yes")==(ask[2]<=free[ask[1]-1]),"PR2 s3: "+ask[0])
	var right: Dictionary=Walk.right(Module.scenario(m,"s4"))
	var change: float=3*30+120
	check(right.open==10*change and right.frozen==change+3*250 and right.hours==9*3 and change+right.limit*250>right.open and change+(right.limit-1)*250<right.open,"PR2 s4: both lines priced, and the turning point "+str(right))
	var crit=func(sid: String, plan: Array) -> Array: # the criteria and cells that fail
		var cells: Dictionary=right_cells(m,sid)
		for i in plan.size(): cells["%s%d.make" % ["w" if sid=="s2" else "d",i+1]]=float(plan[i])
		var r: Dictionary=judge(m,sid,cells)
		return r.keys().filter(func(k): return (k.begins_with("crit.") or k.begins_with("ok.")) and not r[k])
	for plan in [[40,20,60,20,60,40],[40,20,40,40,60,40],[40,20,60,60,40,20]]: check(crit.call("s2",plan).is_empty(),"PR2 create: a different good plan passes %s %s" % [plan,crit.call("s2",plan)])
	check(crit.call("s2",[40,20,40,20,60,60])==["crit.stock"],"PR2 create: waiting for week 5 leaves it short")
	check(crit.call("s2",[40,20,60,60,60,60])==["crit.stock"],"PR2 create: running flat out overfills the store")
	check(crit.call("s2",[40,20,45,45,60,40])==["ok.w3.make","ok.w4.make"],"PR2 create: half a batch is refused")
	check(crit.call("s2",[60,0,60,20,60,40]).has("ok.w1.make"),"PR2 create: a frozen week is not the place to add")
	for plan in [[40,80,80,40,80],[40,80,80,80,40]]: check(crit.call("f1",plan).is_empty(),"PR2 f1: a different good plan passes "+str(plan))
	check(crit.call("f1",[40,80,80,80,80])==["crit.stock"] and crit.call("f1",[40,40,80,80,80])==["crit.stock"],"PR2 f1: too much and too little fail")
	for sid in ["s1","s2","s3","f1"]: slips(m,sid)
	var good: Dictionary=right_cells(m,"s2")
	good.merge({"w3.make":60.0,"w4.make":20.0,"w5.make":60.0,"w6.make":40.0},true)
	var kitchen: Dictionary=right_cells(m,"f1")
	kitchen.merge({"d2.make":80.0,"d3.make":80.0,"d4.make":40.0,"d5.make":80.0},true)
	finish(m,file,p,{"s2":good,"f1":kitchen})

func wa1() -> void:
	var file:="wa1-slotting.json"
	var p: Dictionary=Walk.walk(self,file,3,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Kay, NC State, ISE 453 slides 163-164: A, B, C fill 4, 5 and 3 places with 24, 7 and 21 trips. Printed: density 6.00,
	# 1.40 and 7.00; total distance 436 in order of density and 460 in order of trips alone.
	var kay: Dictionary={"A":[4,24],"B":[5,7],"C":[3,21]}
	var walked=func(order: Array) -> float:
		var before: float=0.0
		var total: float=0.0
		for i in order:
			total+=kay[i][1]*(2*before+kay[i][0])
			before+=kay[i][0]
		return total
	check(walked.call(["C","A","B"])==436.0 and walked.call(["A","C","B"])==460.0 and 7.0/5==1.4,"WA1 published: 436 by trips for each place, 460 by trips alone")
	var first: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(first.paper==24.0/4 and first.glue==21.0/3 and first.busy==460 and first.best==436,"WA1 s1: the figures of the published example "+str(first))
	var spec: Dictionary=Module.register_spec(m,"s2")
	var walk: Dictionary=Module.scenario(m,"s2").task.criteria.filter(func(c): return c.id=="walk")[0]
	var picks: Dictionary={"gloves":60,"tape":45,"filters":30,"oil":20,"valves":15,"hoses":10,"acid":8,"signs":4}
	for i in picks:
		for place in walk.amounts[i]: check(walk.amounts[i][place]==picks[i]*round_trip([place]),"WA1 s2: %s in %s follows the walking rule" % [i,place])
	var today: Dictionary={"gloves":"C2","tape":"B2","filters":"C3","oil":"B1","valves":"A1","hoses":"A2","acid":"C1","signs":"A3"}
	check(picks.keys().reduce(func(sum,i): return sum+walk.amounts[i][today[i]],0.0)==10890.0 and spec.rows.all(func(r): return str(r.label.en).contains("%d picks a day, now in %s" % [picks[r.id],today[r.id]])),"WA1 s2: today's layout walks 10,890 m, and the rows say so")
	var lay=func(sid: String, col: String, places: Dictionary) -> Array:
		var cells: Dictionary=right_cells(m,sid)
		for i in places: cells[i+"."+col]=places[i]
		var r: Dictionary=judge(m,sid,cells)
		return r.keys().filter(func(k): return (k.begins_with("crit.") or k.begins_with("ok.")) and not r[k])
	var good: Dictionary={"gloves":"A1","tape":"A2","filters":"B1","oil":"C1","valves":"B2","hoses":"B3","acid":"C2","signs":"A3"}
	var other: Dictionary={"gloves":"A1","tape":"B1","filters":"A2","oil":"C1","valves":"A3","hoses":"B2","acid":"C3","signs":"C2"}
	var third: Dictionary={"gloves":"A2","tape":"A3","filters":"B2","oil":"A1","valves":"B1","hoses":"B3","acid":"C3","signs":"C1"}
	check(lay.call("s2","place",good).is_empty() and lay.call("s2","place",other).is_empty(),"WA1 create: two different layouts pass %s %s" % [lay.call("s2","place",good),lay.call("s2","place",other)])
	check(lay.call("s2","place",third)==["crit.walk","crit.queue"],"WA1 create: drums in the best place cost metres and jam aisle A "+str(lay.call("s2","place",third)))
	check(lay.call("s2","place",today)==["crit.walk"],"WA1 create: today's layout is safe but walks too far")
	var crowded: Dictionary=good.merged({"filters":"A3","signs":"B1"},true)
	check(lay.call("s2","place",crowded)==["crit.queue"],"WA1 create: the same metres with everything fast in aisle A jam it")
	check(lay.call("s2","place",good.merged({"signs":"A2"},true))==["crit.one_each"],"WA1 create: two items cannot share a place")
	check(lay.call("s2","place",good.merged({"oil":"A3","signs":"C1"},true)).has("ok.oil.place"),"WA1 create: drums stay where the pallet truck can go")
	var cells: Dictionary={}
	for i in good: cells[i+".place"]=good[i]
	check(Module.check_task(m,"s2",{"state":{"cells":cells,"order":[]}},"en").criteria[1].text.ends_with("Yours: 7020."),"WA1 create: the player sees the metres of their own layout")
	drawn(m,"s2",cells,7020.0)
	# s3: what each move saves on the same map, less what the item that makes room loses.
	var s3: Dictionary=right_cells(m,"s3")
	var gain=func(n: int, from: String, to: String) -> float: return n*(round_trip([from])-round_trip([to]))
	check(s3["gloves.saved"]==gain.call(60,"C2","A1")+gain.call(4,"A1","C2") and s3["valves.saved"]==gain.call(15,"B3","B2")+gain.call(10,"B2","B3") and s3["lights.saved"]==gain.call(40,"C1","A2") and s3["drums.saved"]==gain.call(20,"B1","A2") and s3["filters.saved"]==gain.call(30,"C3","B2"),"WA1 s3: metres saved on the map")
	check(2*s3["gloves.saved"]/50>90 and s3["gloves.saved"]/50<90 and s3["lights.saved"]/50<45,"WA1 s3: the gloves pay back on day two, the lights never")
	var store: Dictionary={"masks":"h1","syringes":"h3","drip":"h2","meds":"h5","splints":"h4"}
	var swap: Dictionary={"masks":"h2","syringes":"h1","drip":"h4","meds":"h5","splints":"h3"}
	check(lay.call("f1","shelf",store).is_empty() and lay.call("f1","shelf",swap).is_empty(),"WA1 f1: two different stores pass")
	var shelves: Dictionary={}
	for i in store: shelves[i+".shelf"]=store[i]
	var trips: Dictionary=Module.scenario(m,"f1").task.criteria.filter(func(c): return c.id=="walk")[0].amounts
	drawn(m,"f1",shelves,store.keys().reduce(func(sum,i): return sum+float(trips[i][store[i]]),0.0))
	check(lay.call("f1","shelf",{"masks":"h6","syringes":"h4","drip":"h2","meds":"h5","splints":"h1"})==["crit.walk"],"WA1 f1: the old store walks too far")
	var ward: Dictionary=right_cells(m,"f1")
	for i in store: ward[i+".shelf"]=store[i]
	slips(m,"s2",cells)
	slips(m,"s3")
	slips(m,"f1",ward)
	finish(m,file,p,{"s2":cells,"f1":ward})

## Seconds of one round in the published example: up one aisle and down the next, back out of the last one if the count is odd.
## The places are read from its map; 3 m between aisles, 16 m through one and 1 m to the depot are fitted to its printed times.
func through(items: Array) -> int:
	var aisles: Dictionary={}
	for i in items: aisles[i[0]]=maxi(aisles.get(i[0],0),i[1])
	var last: int=aisles.keys().max()
	var odd: int=aisles.size()%2
	return 2+6*(last-1)+16*(aisles.size()-odd)+2*odd*aisles[last]

## Erasmus University (ERIM), "Batching strategies": seven orders, a cart for 8 items, the savings of every pair that fits, and the rounds.
func published_batches(m: Dictionary) -> void:
	var orders: Array=[[[2,7],[4,2],[6,13]],[[1,11],[3,6]],[[1,2],[2,11],[4,13],[4,6],[5,10],[6,3]],[[1,14],[1,6],[5,5],[6,6]],[[4,8],[5,2]],[[1,8],[3,1],[4,12],[5,7],[6,12]],[[4,3]]]
	var printed: Dictionary={[1,2]:14,[2,3]:21,[1,4]:44,[2,4]:26,[1,5]:52,[2,5]:14,[3,5]:58,[4,5]:38,[1,6]:82,[2,6]:46,[5,6]:58,[1,7]:26,[2,7]:14,[3,7]:26,[4,7]:6,[5,7]:26,[6,7]:26}
	var off: Array=[]
	for i in range(1,8): for j in range(i+1,8):
		var a: Array=orders[i-1]
		var b: Array=orders[j-1]
		check(printed.has([i,j])==(a.size()+b.size()<=8),"WA2 example: orders %d and %d fit the cart as printed" % [i,j])
		if printed.has([i,j]) and through(a)+through(b)-through(a+b)!=printed[[i,j]]: off.append([i,j])
	check(off==[[2,3]] and through(orders[2])==102 and through(orders[4])==58 and through(orders[2]+orders[4])==102,"WA2 example: the printed times and savings come out; only 2 with 3 prints 21 where the rule gives 20: "+str(off))
	var rounds: Array=[0]
	for o in orders:
		if rounds[-1]+o.size()>8: rounds.append(0)
		rounds[-1]+=o.size()
	var best: Array=printed.keys().filter(func(k): return printed[k]==printed.values().max())
	var good: Dictionary=Walk.right(Module.scenario(m,"example"))
	check(rounds==[5,6,6,6] and good.as_they_come==rounds.size() and best==[[1,6]] and good.save_16==printed[[1,6]] and good.save_35==printed[[3,5]],"WA2 example: four rounds as they come, and the printed savings "+str(good))
	check(orders[0].size()+orders[5].size()==8 and orders[2].size()+orders[4].size()==8 and orders[1].size()+orders[3].size()+orders[6].size()==7 and good.chosen==3,"WA2 example: the three printed rounds fit the cart")
	var sheet: String=" ".join(Module.scenario(m,"example").sheet.map(func(x): return str(x.en)))
	check([through(orders[0]),through(orders[2]),through(orders[4]),through(orders[5]),through(orders[0]+orders[5])].all(func(x): return sheet.contains(str(x))) and sheet.contains(", ".join(orders.slice(0,6).map(func(o): return str(o.size())))),"WA2 example: the player reads the same sizes and times")

func wa2() -> void:
	var file:="wa2-picking-methods.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	published_batches(m)
	# The other cases use the module's own figures, and it says so. Every length is reworked here with the map of WA1.
	check(m.scope.covers.any(func(x): return str(x.en).contains("other cases are the module's own")),"WA2 says which figures are its own")
	var first: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var four: Array=[["A1","B2"],["A3"],["A2","B2"],["A1","C1"]]
	var together: Array=four.reduce(func(all,o): return all+o,[])
	check(four.map(round_trip)==[60.0,40.0,70.0,70.0] and first.single==240 and first.together==round_trip(together) and is_equal_approx(first.single_min,240/50.0) and is_equal_approx(first.together_min,round_trip(together)/50+together.size()*0.5) and first.together_min>first.single_min,"WA2 s1: the shared round is shorter and still slower")
	var day: Dictionary=Walk.right(Module.scenario(m,"s3"))
	var round_min: float=700/50.0+4*2
	var zone_min: float=450/50.0+4*3
	check(day.single==20*400/50.0 and day.batch==5*round_min and day.zone==15*zone_min/3 and day.uneven==15*zone_min/2 and day.wave_first==2*round_min and day.wave_all==day.batch,"WA2 s3: minutes for each way "+str(day))
	check(day.single>120 and day.batch<=120 and day.uneven>120 and day.wave_first<=60 and day.batch>60,"WA2 s3: which lorry each way catches")
	var walk: Dictionary=Module.scenario(m,"s2").task.criteria.filter(func(c): return c.id=="walk")[0]
	check(walk.places.keys().all(func(x): return round_trip([x])==2.0*(walk.places[x][0]+walk.places[x][1])),"WA2 uses the map of WA1")
	check(walk.stops.values().reduce(func(sum,x): return sum+round_trip(x),0.0)==460.0 and Module.register_spec(m,"s2").rows.all(func(r): return str(r.label.en).contains(": "+", ".join(walk.stops[r.id])+",")),"WA2 s2: 460 m one by one, and the rows show the same places")
	var fails=func(sid: String, plan: Array) -> Array:
		var cells: Dictionary=right_cells(m,sid)
		for i in plan.size(): cells["%s%d.round" % ["o" if sid=="s2" else "t",i+1]]="r%d" % plan[i]
		var r: Dictionary=judge(m,sid,cells)
		return r.keys().filter(func(k): return (k.begins_with("crit.") or k.begins_with("ok.")) and not r[k])
	for plan in [[2,3,1,2,3,1,1,2],[2,2,1,3,2,1,1,3],[2,3,1,4,3,1,1,4]]: check(fails.call("s2",plan).is_empty(),"WA2 create: a different good plan passes %s %s" % [plan,fails.call("s2",plan)])
	check(fails.call("s2",[1,2,1,2,2,3,1,3])==["crit.walk"],"WA2 create: orders as they came walk too far "+str(fails.call("s2",[1,2,1,2,2,3,1,3])))
	check(fails.call("s2",[2,3,2,2,3,1,1,4]).has("ok.o3.round"),"WA2 create: an order for the 10:00 lorry cannot wait")
	check(fails.call("s2",[1,3,1,1,3,2,1,3]).has("crit.boxes"),"WA2 create: a fourth order does not fit the cart")
	var plans: Dictionary={}
	for sid in ["s2","f1"]:
		plans[sid]=right_cells(m,sid)
		var plan: Array=[2,3,1,2,3,1,1,2] if sid=="s2" else [2,1,3,2,3,1,1]
		for i in plan.size(): plans[sid]["%s%d.round" % ["o" if sid=="s2" else "t",i+1]]="r%d" % plan[i]
		slips(m,sid,plans[sid])
	check(fails.call("f1",[2,1,3,2,3,1,1]).is_empty() and fails.call("f1",[3,1,2,3,2,1,1]).is_empty() and fails.call("f1",[2,1,2,3,2,1,1]).is_empty(),"WA2 f1: different rounds pass")
	check(fails.call("f1",[1,1,2,2,3,1,3])==["crit.walk"],"WA2 f1: trays as they came walk too far "+str(fails.call("f1",[1,1,2,2,3,1,3])))
	check(Module.check_task(m,"s2",{"state":{"cells":plans.s2,"order":[]}},"es").criteria[2].text.ends_with("= 240."),"WA2 create: the player sees the metres of each round")
	var one: Dictionary={}
	for i in 8: one["o%d.round" % (i+1)]="r1"
	check(Module.check_task(m,"s2",{"state":{"cells":one,"order":[]}},"en").criteria[2].text.ends_with("Yours: 140."),"WA2 create: one round is not shown as a sum")
	drawn(m,"s2",plans.s2,240.0)
	slips(m,"s4")
	finish(m,file,p,plans)

func wa4() -> void:
	var file:="wa4-putaway-replenishment.json"
	var p: Dictionary=Walk.walk(self,file,5,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Bartholdi and Hackman, example 8.1: flows 16 and 1, one unit of shelf. Printed: 32 + 2 = 34 refills with equal space, 20 + 5 = 25 with 4/5 and 1/5.
	# De Vries et al., section 6.1: 30.25 + 1.5 x 17.17, printed as 56. Aerts et al., section 3.2.3: 22 wanted, bins of 10, three bins, 8 left.
	var first: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(first.equal==16/0.5+1/0.5 and first.equal==34 and is_equal_approx(first.fair,16/0.8+1/0.2) and first.fair==25 and roundi(first.low)==56 and first.cartons==ceili(22/10.0) and first.rest==3*10-22,"WA4 s1: the printed figures "+str(first))
	# Aerts et al., table 2: an empty place, 9 wanted. One bin of 10 leaves 1; a broken bin of 8 leaves 1 missing; no bin leaves 9 missing.
	var two: Dictionary={"columns":[{"id":"min","kind":"number"},{"id":"max","kind":"number"}],"rows":[{"id":"sku","label":"SKU"}]}
	var play=func(faces: Dictionary, low: float, high: float) -> Dictionary: return Module.refills(faces,two,{"cells":{"sku.min":low,"sku.max":high}})[0]
	for row in [[10,1.0,0.0],[8,0.0,1.0],[0,0.0,9.0]]:
		var bin: Dictionary=play.call({"lead":0,"items":{"sku":{"pack":10,"opening":row[0],"demand":[9]}}},0.0,10.0)
		check(bin.left==[row[1]] and bin.short==[row[2]],"WA4 published: Antwerp table 2, %d brought %s" % [row[0],bin])
	# A refill is called below the minimum, not at it, and what is on its way counts: the same rule as the game's own reorder rule.
	var ledger: Dictionary=Inventory.empty_ledger()
	ledger.items={"gloves":{"suppliers":[],"reorder":{"point":20,"quantity":10}}}
	ledger.lots=[{"item":"gloves","state":"available","quantity":12,"expires_at":-1},{"item":"gloves","state":"in_transit","next_state":"available","quantity":20,"expires_at":-1},{"item":"gloves","state":"quarantined","quantity":40,"expires_at":-1}]
	for point in [20,32,33]:
		ledger.items.gloves.reorder.point=point
		var called: bool=play.call({"lead":0,"items":{"sku":{"pack":10,"opening":32,"demand":[0]}}},float(point),50.0).calls==1
		check(called==(point==33) and (not Inventory.reorder_due(ledger,"gloves",1).is_empty())==called,"WA4: lesson and game call a refill at the same moment, minimum %d" % point)
	# One wave is missed while a refill is on its way; it brings whole packs and never overfills.
	var slow: Dictionary=play.call({"lead":1,"items":{"sku":{"pack":10,"demand":[25,10,20]}}},30.0,48.0)
	check(slow.left==[23.0,13.0,13.0] and slow.short==[0.0,0.0,0.0] and slow.calls==2,"WA4: a refill of 20 called after wave 1 arrives for wave 3 "+str(slow))
	var fails=func(sid: String, cells: Dictionary) -> Array:
		var all: Dictionary=right_cells(m,sid).merged(cells,true)
		var r: Dictionary=judge(m,sid,all)
		return r.keys().filter(func(k): return (k.begins_with("crit.") or k.begins_with("ok.")) and not r[k])
	var rules=func(values: Dictionary) -> Dictionary:
		var cells: Dictionary={}
		for i in values:
			cells[i+".min"]=float(values[i][0])
			cells[i+".max"]=float(values[i][1])
		return cells
	var good: Dictionary={"gloves":[60,120],"tape":[40,70],"filters":[30,50],"valves":[16,35],"signs":[8,25]}
	var other: Dictionary={"gloves":[58,100],"tape":[38,80],"filters":[30,60],"valves":[16,35],"signs":[8,25]}
	for plan in [good,other]: check(fails.call("s3",rules.call(plan)).is_empty(),"WA4 create: a good set of rules passes %s %s" % [plan,fails.call("s3",rules.call(plan))])
	check(fails.call("s3",rules.call({"gloves":[47,120],"tape":[31,70],"filters":[21,50],"valves":[11,35],"signs":[5,25]}))==["crit.short"],"WA4 create: hardly more than the average leaves places empty")
	check(fails.call("s3",rules.call({"gloves":[60,60],"tape":[40,60],"filters":[30,60],"valves":[16,60],"signs":[8,60]})).has("crit.short"),"WA4 create: equal space for all starves the gloves")
	check(fails.call("s3",rules.call(good.merged({"gloves":[60,80],"signs":[8,65]},true)))==["crit.calls"],"WA4 create: a narrow gap at the busiest item wears out the refiller")
	check(fails.call("s3",rules.call(good.merged({"gloves":[60,140]},true)))==["crit.space"],"WA4 create: 320 boxes do not fit")
	var shown: Dictionary=Module.check_task(m,"s3",{"state":{"cells":rules.call(good.merged({"valves":[8,35]},true)),"order":[]}},"es")
	check(shown.refills.size()==5 and shown.refills[3].name=="Válvulas" and shown.refills[3].short.max()>0.0 and shown.refills[0].short.max()==0.0,"WA4 create: the player sees which place ran empty, and when "+str(shown.refills[3]))
	check(not Module.check_task(m,"s3",{"state":{"cells":{},"order":[]}},"en").has("refills"),"WA4 create: a blank page plays nothing")
	# s2: every figure follows from the screen; two lines hide something that the screen does not know.
	var s2: Dictionary=right_cells(m,"s2")
	for row in [["gloves",10,12,20,20,50,25],["tape",10,35,0,40,80,20],["filters",10,30,0,30,60,20],["lights",10,20,0,15,40,90]]:
		var position: int=row[2]+row[3]
		check(s2[row[0]+".short"]==maxi(0,row[6]-row[2]) and s2[row[0]+".bring"]==(floori((row[5]-position)/float(row[1]))*row[1] if position<row[4] else 0),"WA4 s2: "+row[0])
	# s4: of the 32 ways to spend the time, those that pass refill belts and seals.
	var time: Dictionary={"belts":[6,9],"bolts":[8,2],"seals":[4,5],"lamps":[5,1],"fans":[6,0]}
	for n in 32:
		var cells: Dictionary={}
		var spent: int=0
		var lost: int=0
		for i in 5:
			var id: String=time.keys()[i]
			var now: bool=n & (1<<i)!=0
			cells[id+".do"]="now" if now else "after"
			if now: spent+=time[id][0]
			else: lost+=time[id][1]
		var r: Dictionary=judge(m,"s4",cells)
		check(r["crit.minutes"]==(spent<=15) and r["crit.orders"]==(lost<=3) and (r["crit.minutes"] and r["crit.orders"])==(cells["belts.do"]=="now" and cells["seals.do"]=="now" and spent<=15),"WA4 s4: %d minutes, %d orders" % [spent,lost])
	# s5: metres of each load, dock to row and row to shelf.
	var walk: Dictionary=Module.scenario(m,"s5").task.criteria.filter(func(c): return c.id=="walk")[0].amounts
	var loads: Dictionary={"gloves":[2,12],"tape":[1,9],"filters":[1,6],"valves":[1,3],"motors":[1,4],"loose":[1,2]}
	for i in loads: check([walk[i].near,walk[i].mid,walk[i].dock]==[80.0*loads[i][0]+10*loads[i][1],50.0*loads[i][0]+40*loads[i][1],20.0*loads[i][0]+70*loads[i][1]],"WA4 s5: metres of "+i)
	var put=func(places: Array) -> Dictionary:
		var cells: Dictionary={}
		for i in 6: cells[loads.keys()[i]+".place"]=places[i]
		return cells
	var rows: Dictionary=put.call(["near","near","mid","mid","mid","dock"])
	check(fails.call("s5",rows).is_empty() and fails.call("s5",put.call(["near","mid","dock","mid","mid","near"]))==["crit.walk"] and fails.call("s5",put.call(["near","near","mid","dock","mid","mid"])).is_empty(),"WA4 s5: two different layouts pass")
	check(fails.call("s5",put.call(["dock","dock","dock","dock","dock","dock"])).has("crit.walk"),"WA4 s5: everything beside the dock walks too far later")
	check(fails.call("s5",put.call(["near","near","near","mid","mid","dock"])).has("crit.near"),"WA4 s5: four loads do not fit in three places")
	check(fails.call("s5",put.call(["near","near","mid","mid","near","dock"])).has("ok.motors.place"),"WA4 s5: 900 kg may not go into the near row")
	var van: Dictionary=rules.call({"water":[72,108],"juice":[42,84],"milk":[24,60],"soup":[12,36]})
	check(fails.call("f1",van).is_empty() and fails.call("f1",rules.call({"water":[70,120],"juice":[42,84],"milk":[24,48],"soup":[12,36]})).is_empty(),"WA4 f1: two different sets of rules pass")
	check(fails.call("f1",rules.call({"water":[48,120],"juice":[28,84],"milk":[16,48],"soup":[8,36]})).has("crit.short"),"WA4 f1: covering two busy days is not enough")
	# Asked for on Monday evening (after day 1), there on Thursday morning (day 4), as the lesson tells the player.
	var van_trip: Dictionary=play.call({"lead":int(Module.scenario(m,"f1").task.faces.lead),"items":{"sku":{"pack":12,"demand":[12,0,0,0]}}},12.0,12.0)
	check(van_trip.left==[0.0,0.0,0.0,12.0] and Module.scenario(m,"f1").sheet.any(func(x): return str(x.en).contains("Monday evening arrives on Thursday morning")),"WA4 f1: the van comes on the day the lesson says "+str(van_trip.left))
	var plans: Dictionary={"s3":rules.call(good),"s4":right_cells(m,"s4"),"s5":right_cells(m,"s5").merged(rows,true),"f1":right_cells(m,"f1").merged(van,true)}
	plans.s4["lamps.do"]="now"
	for sid in ["s2","s3","s4","s5","f1"]: slips(m,sid,plans.get(sid,{}))
	finish(m,file,p,plans)

func wa5() -> void:
	var file:="wa5-stock-rotation.json"
	var p: Dictionary=Walk.walk(self,file,6,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Pauls-Worm, table 2.3, periods 1 to 4: made 2941, 470, 0, 275 and sold 1900, 950, 40, 80, oldest first, good for three periods.
	# Printed: 91 of age two after period 2, waste 51 after period 3 and 390 after period 4. The lesson's own engine must find the same.
	var first: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(first.left==91 and first.waste3==51 and first.waste4==390 and absf(first.share-39000.0/470.0)<0.01,"WA5 s1: the printed figures "+str(first))
	var sauce: Dictionary={"columns":[{"id":"P1","kind":"number","label":"P1"},{"id":"P2","kind":"number","label":"P2"},{"id":"P4","kind":"number","label":"P4"}],"rows":[]}
	for n in 4: sauce.rows.append({"id":"t%d" % (n+1),"label":"t"})
	var made: Dictionary={"end":6,"lots":{"P1":{"units":2941,"from":1,"until":3},"P2":{"units":470,"from":2,"until":4},"P4":{"units":275,"from":4,"until":6}},"orders":{}}
	for row in [["t1",1,1900],["t2",2,950],["t3",3,40],["t4",4,80]]: made.orders[row[0]]={"day":row[1],"units":row[2],"life":0}
	var sold: Dictionary=Module.issue_lots(made,sauce,{"cells":{"t1.P1":1900.0,"t2.P1":950.0,"t3.P1":40.0,"t4.P2":80.0}})
	check(sold.short==0 and sold.over==0 and sold.rows[0].left[1]==91 and sold.rows[0].short[3]==51 and sold.rows[1].short[4]==390,"WA5 published: Wageningen table 2.3 played day by day "+str(sold.rows))
	# s2 and the game's own picking rule agree: by arrival A, B; by date B, A; the lot on hold in neither.
	var ledger: Dictionary=Inventory.empty_ledger()
	ledger.items={"box":{}}
	ledger.lots=[]
	for lot in [["A",1,20,40,"available"],["B",2,12,30,"available"],["C",3,10,20,"quarantined"]]:
		ledger.lots.append({"id":ledger.lots.size(),"item":"box","state":lot[4],"zone":"","quantity":lot[3],"received_at":lot[1],"expires_at":lot[2]+1})
	var s2: Dictionary=right_cells(m,"s2")
	for rule in ["fifo","fefo"]:
		var need: int=50
		var take: Dictionary={"A":0,"B":0,"C":0}
		for lot in Inventory.pick_order(ledger,"box",5,rule):
			var id: String=["A","B","C"][int(lot.id)]
			take[id]=mini(need,int(lot.quantity))
			need-=take[id]
		for id in take: check(s2[id+"."+rule]==take[id],"WA5 s2: the game picks lot %s by %s as the lesson does: %d" % [id,rule,take[id]])
	# The last good day is the same day in lesson and game: still there on day 12, gone on day 13.
	for day in [12,13]:
		var one: Dictionary={"end":day,"lots":{"P1":{"units":30,"from":2,"until":12}},"orders":{}}
		var gone: bool=Module.issue_lots(one,{"columns":[{"id":"P1","kind":"number","label":"B"}],"rows":[]},{"cells":{}}).expired>0
		check(gone==(day==13) and Inventory.pick_order(ledger,"box",day,"fefo").any(func(x): return int(x.id)==1)==(day==12),"WA5: lot B on day %d" % day)
	# s4: every figure again from the lots, 12 cans a day from day 21, ten days of life for the customer.
	var s4: Dictionary=right_cells(m,"s4")
	var next: int=21
	var room: int=12
	for lot in [["a",60,36],["r",30,36],["b",80,40],["d",100,60]]:
		var here: int=lot[1]
		while here>0 and next<=lot[2]-10:
			var go: int=mini(here,room)
			here-=go
			room-=go
			if room==0:
				next+=1
				room=12
		check(s4[lot[0]+".last"]==lot[2]-10 and s4[lot[0]+".over"]==here and (s4[lot[0]+".do"]=="offer")==(here>0),"WA5 s4: lot %s, %d left" % [lot[0],here])
	var fails=func(sid: String, cells: Dictionary) -> Array:
		var r: Dictionary=judge(m,sid,cells)
		return r.keys().filter(func(k): return k.begins_with("crit.") and not r[k])
	var named=func(sid: String, cells: Dictionary) -> Array:
		var r: Dictionary=judge(m,sid,cells)
		return r.keys().filter(func(k): return k.begins_with("misconception.") and r[k])
	# s5: the plan by date and two other good ones; by arrival, by sticker, and with too few days each fail for their own reason.
	var soup: Dictionary={"d2.B":30.0,"d4.A":40.0,"d6.R":20.0,"d7.C":30.0,"d9.D":30.0,"d10.C":20.0,"d10.D":10.0}
	var others: Array=[{"d7.C":20.0,"d7.D":10.0,"d10.C":30.0,"d10.D":0.0},{"d7.C":25.0,"d7.D":5.0,"d10.C":25.0,"d10.D":5.0}]
	for change in [{}]+others: check(fails.call("s5",soup.merged(change,true)).is_empty(),"WA5 s5: a good plan passes %s %s" % [change,fails.call("s5",soup.merged(change,true))])
	var arrival: Dictionary={"d2.A":30.0,"d4.A":10.0,"d6.B":20.0,"d7.C":30.0,"d9.D":30.0,"d10.C":20.0,"d10.D":10.0}
	check("crit.expired" in fails.call("s5",arrival) and named.call("s5",arrival)==["misconception.arrival_is_date"],"WA5 s5: by arrival, lot R and part of B reach their date %s %s" % [fails.call("s5",arrival),named.call("s5",arrival)])
	var sticker: Dictionary=soup.merged({"d4.R":30.0,"d4.A":10.0,"d6.R":0.0,"d6.A":20.0},true)
	check("crit.life" in fails.call("s5",sticker) and named.call("s5",sticker)==["misconception.new_label_new_date"],"WA5 s5: the shops send repacked soup back %s %s" % [fails.call("s5",sticker),named.call("s5",sticker)])
	var short: Dictionary=soup.merged({"d9.D":0.0,"d9.C":20.0,"d9.A":10.0,"d10.C":0.0,"d10.D":30.0},true)
	check("crit.life" in fails.call("s5",short) and "misconception.any_life_will_do" in named.call("s5",short),"WA5 s5: three days left is not ten")
	check(fails.call("s5",soup.merged({"d10.D":0.0},true))==["crit.short"] and fails.call("s5",soup.merged({"d10.D":30.0},true))==["crit.over"],"WA5 s5: too few and too many boxes")
	# No plan can lose fewer than ten boxes: lots B and R hold 60, and only the canteen on days 2 and 6 may take them, 50 in all.
	var stock: Dictionary=Module.scenario(m,"s5").task.stock
	var takers: int=0
	for o in stock.orders.values():
		if int(o.day)+int(o.life)<=int(stock.lots.B.until): takers+=int(o.units)
	check(takers==50 and stock.lots.B.units+stock.lots.R.units-takers==10,"WA5 s5: ten boxes are lost whatever you do")
	var run: Dictionary=Module.check_task(m,"s5",{"state":{"cells":soup,"order":[]}},"es")
	check(run.issued.size()==5 and run.issued[2].name=="R" and run.issued[2].short[8]==10.0 and run.issued[4].left[9]==10.0,"WA5 s5: the player sees what each lot holds and what passed its date "+str(run.issued[2]))
	check(not Module.check_task(m,"s5",{"state":{"cells":{},"order":[]}},"en").has("issued"),"WA5 s5: a blank page plays nothing")
	# f1: every way to serve the first three days, with the best finish: only plans that lend the theatre the youngest bags pass.
	var bags: Dictionary={"d1.P":4.0,"d2.S":5.0,"d3.Q":5.0,"d4.U":4.0,"d5.S":5.0,"d6.S":1.0,"d6.U":2.0}
	check(fails.call("f1",bags).is_empty() and named.call("f1",bags).is_empty(),"WA5 f1: a good plan passes "+str(fails.call("f1",bags)))
	var tried: Array=[]
	for theatre in ["Q","S"]:
		for q3 in 6:
			for s5 in 6:
				for s6 in 4:
					var cells: Dictionary={"d1.P":4.0,"d2."+theatre:5.0,"d3.Q":float(q3),"d3.S":5.0-q3,"d4.U":4.0,"d5.S":float(s5),"d5.U":5.0-s5,"d6.S":float(s6),"d6.U":3.0-s6}
					if fails.call("f1",cells).is_empty(): tried.append(theatre)
	check(tried.has("S") and not tried.has("Q"),"WA5 f1: of 288 plans %d pass, and none lends the older bags" % tried.size())
	var lent: Dictionary=bags.merged({"d2.S":0.0,"d2.Q":5.0,"d3.Q":1.0,"d3.S":4.0,"d5.S":2.0,"d5.U":2.0,"d6.S":0.0,"d6.U":0.0},true)
	check(named.call("f1",lent)==["misconception.oldest_to_standby"],"WA5 f1: the oldest bags wait in the theatre "+str(named.call("f1",lent)))
	for sid in ["s2","s3"]: slips(m,sid)
	slips(m,"s4",{},{"n.last":0.0,"n.over":0.0})
	finish(m,file,p,{"s5":soup,"f1":bags})
