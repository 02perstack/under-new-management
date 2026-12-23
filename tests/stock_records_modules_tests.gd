extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules on records you can trust: SU14 (invoice matching), SU17 (cycle counts), SU16 (lead times), ACC-4800 to ACC-4802,
## SA10 (incident timeline, #609), ACC-4964 and ACC-4965, and LE19 (go and see, #669), ACC-5052 to ACC-5054.
## The helpers come from the planning and warehouse suite. Published examples are asserted as printed; the module's own cases
## are worked out again here from the papers, not read from the answers.

func run() -> void:
	su14()
	su17()
	su16()
	sa10()
	le19()
	for file in ["le19-go-and-see","sa10-incident-timeline","su14-invoice-matching","su16-lead-time-variation","su17-cycle-counting"]: spanish_numbers(file)
	if failures.is_empty(): print("PASS: stock records modules %d checks: ACC-4800, ACC-4801, ACC-4802, ACC-4964, ACC-4965, ACC-5052, ACC-5053, ACC-5054" % checks)
	quit(0 if failures.is_empty() else 1)

## Spanish amounts read as the game writes them, "8.000 $": no "$8", no "8,000", no "0.4".
func spanish_numbers(file: String) -> void:
	var line:=RegEx.create_from_string("\"es\": \".*")
	var english:=RegEx.create_from_string("\\$\\d|\\d,\\d{3} \\$|\\d,000|\\d\\.\\d{1,2}(?!\\d)")
	var lines: Array=line.search_all(FileAccess.get_file_as_string("res://Training/modules/%s.json" % file))
	var bad: Array=lines.map(func(m): return m.get_string()).filter(func(t): return english.search(t)!=null)
	check(not lines.is_empty() and bad.is_empty(),"%s: Spanish numbers in the Spanish style %s" % [file,bad])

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

func su17() -> void:
	var file:="su17-cycle-counting.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Trusted Institute prints 2,000 x 12 + 3,000 x 4 + 5,000 x 2 = 46,000 counts a year and 184 a day over 250 days.
	var work: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(work.year==2000*12+3000*4+5000*2 and work.year==46000 and work.day==184 and work.day==work.year/250 and work.light==(2000*4+3000*2+5000)/250.0 and work.people==ceilf(work.day*5/400),"SU17 s1: the published workload "+str(work))
	# GAO-02-447G, key factor 12: accurate records x 100 / records counted. [limit, price, record, count]
	var shelves: Array=[[0,0,40,40],[0,30,30,29],[0.03,0,200,195],[0.03,8,100,96],[0.03,20,50,54],[0.05,0,250,241],[0.05,0,100,100],[0.05,0,6000,5760],[0.05,3,60,54],[0.05,0,900,900]]
	var bad: Array=shelves.filter(func(s): return absf(s[3]-s[2])>s[0]*s[2])
	var worth: Array=bad.map(func(s): return (s[3]-s[2])*s[1])
	var seen: Dictionary=Walk.right(Module.scenario(m,"s2"))
	check(seen.acc==100.0*(10-bad.size())/10 and seen.strict==10.0*shelves.filter(func(s): return s[2]==s[3]).size() and worth.reduce(func(a,b): return a+b)==0 and seen.gross==worth.reduce(func(a,b): return a+absf(b),0.0) and is_equal_approx(seen.three,pow(seen.acc/100,3)*100),"SU17 s2: ten shelves, no net difference, "+str(seen))
	# What the record must change by now: what stands in the building, in the unit of the record, less what the record says by now.
	for pair in [["s3",{"bear":[52,40+12],"glove":[20*12,240],"s10":[76,80],"s12":[54,50],"filt":[18+12,30],"hose":[452,500],"gear":[6,6],"drill":[51,60]}],["f1",{"band":[15*10,150],"oxy":[4+2,6],"adren":[9,12],"mask":[250,200+50],"g7":[90,100],"g8":[110,100],"torch":[6,8]}]]:
		var cells: Dictionary=right_cells(m,pair[0])
		check(cells.size()==pair[1].size()*2,"SU17 %s: every shelf is marked" % pair[0])
		for r in pair[1]: check(cells[r+".fix"]==pair[1][r][0]-pair[1][r][1],"SU17 %s %s: the record changes by %s" % [pair[0],r,cells[r+".fix"]])
		slips(m,pair[0])
	# s4: 43 of the 3,125 plans fit both limits. Every one removes at least one cause; none leaves the machine stoppers for a year.
	var names: Array=["year","quarter","month","yearfix","quarterfix"]
	var groups: Array=["dear","alike","small","stop","cut"]
	var rules: Array=Module.scenario(m,"s4").task.criteria
	var fit: int=0
	var sound: bool=true
	for i in 3125:
		var picks: Array=[]
		var n: int=i
		for g in groups:
			picks.append(names[n%5])
			n/=5
		var hours: float=0
		var loss: float=0
		for j in 5:
			hours+=rules[0].amounts[groups[j]][picks[j]]
			loss+=rules[1].amounts[groups[j]][picks[j]]
		if hours<=rules[0].max and loss<=rules[1].max:
			fit+=1
			sound=sound and picks.any(func(x): return x.ends_with("fix")) and picks[3]!="year" and picks[1]!="month" and picks[2]!="month"
	check(fit==43 and sound,"SU17 create: %d plans fit, and no wrong idea is among them" % fit)
	var plan=func(picks: Array) -> Dictionary:
		var cells: Dictionary={}
		for j in 5:
			cells[groups[j]+".do"]=picks[j]
			cells[groups[j]+".reason"]="It saves more than another count."
		return cells
	var lean: Dictionary=plan.call(["yearfix","yearfix","year","quarterfix","yearfix"])
	for cells in [lean,plan.call(["quarter","quarterfix","year","quarterfix","quarterfix"])]:
		var r: Dictionary=judge(m,"s4",cells)
		check(r["crit.hours"] and r["crit.loss"] and r["crit.why"],"SU17 create: two different plans pass")
	var count_only: Dictionary=judge(m,"s4",plan.call(["month","month","month","month","month"]))
	var once: Dictionary=judge(m,"s4",plan.call(["year","year","year","year","year"]))
	check(not count_only["crit.hours"] and not once["crit.loss"] and once["crit.hours"],"SU17 create: counting everything every month, or once a year, fails")
	finish(m,file,p,{"s4":lean})

func su16() -> void:
	var file:="su16-lead-time-variation.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Chopra, Reinhardt and Dada, Table 1, rows 4 to 6: demand 20 a day, SD 15; safety stocks 182, 153 and 179 at 95% are printed.
	var buy: Dictionary=Walk.right(Module.scenario(m,"s1"))
	for row in [["now",10.0,5.0,182],["steady",10.0,4.0,153],["fast",8.0,5.0,179]]:
		check(buy[row[0]]==row[3] and roundf(Stats.reorder_policy(20,15,row[1],row[2],0.95).safety_stock)==row[3],"SU16 s1: the published %s units come out of the shared formula" % row[3])
	check(absf(buy.sd-Stats.lead_time_demand_sd(20,15,10,5))<0.1,"SU16 s1: spread of what is sold while waiting")
	# s2: [ordered, usable or today, belongs]. The five finished orders are the ones case 3 averages.
	var dates: Dictionary={"p21":[2,6,"count"],"p22":[10,15,"count"],"p23":[18,24,"count"],"p24":[25,34,"count"],"p25":[40,54,"count"],"p26":[58,66,"open"],"p27":[60,61,"other"]}
	var cells: Dictionary=right_cells(m,"s2")
	var days: Array=[5,6,7,7]
	for r in dates:
		check(cells[r+".days"]==dates[r][1]-dates[r][0] and cells[r+".use"]==dates[r][2],"SU16 s2 %s: days and use follow the dates" % r)
		if dates[r][2]=="count": days.append(int(cells[r+".days"]))
	slips(m,"s2")
	days.sort()
	check(", ".join(days.map(func(x): return str(x)))=="4, 5, 5, 6, 6, 7, 7, 9, 14" and Module.scenario(m,"s3").sheet[0].en.contains("4, 5, 5, 6, 6, 7, 7, 9, 14"),"SU16: case 3 uses the days measured in case 2")
	# s3 and f1: the measured days through the same formula as SU1, then replayed on the real deliveries.
	var point: Dictionary=Walk.right(Module.scenario(m,"s3"))
	var policy: Dictionary=Stats.reorder_policy(40,8,Stats.mean(days),Stats.stdev(days),0.95)
	check(point.mean==Stats.mean(days) and is_equal_approx(point.sd,Stats.stdev(days)) and absf(point.safety-policy.safety_stock)<0.1 and absf(point.rop-policy.reorder_point)<0.1,"SU16 s3: "+str(policy))
	check(point.covered==days.filter(func(x): return x*40<=481).size() and days.filter(func(x): return x*40<=230).size()==3 and absf(Stats.reorder_policy(40,8,5,0,0.95).reorder_point-229.4)<0.1,"SU16 s3: 481 bearings outlast 8 of 9 deliveries, SU1's point outlasts 3")
	var ships: Array=[4,6,7,7,8,10]
	var tyres: Dictionary=Walk.right(Module.scenario(m,"f1"))
	policy=Stats.reorder_policy(30,6,Stats.mean(ships),Stats.stdev(ships),0.95)
	check(tyres.mean==Stats.mean(ships) and is_equal_approx(tyres.sd,Stats.stdev(ships)) and absf(tyres.safety-policy.safety_stock)<0.1 and absf(tyres.rop-policy.reorder_point)<0.1 and absf(tyres.save-(policy.safety_stock-Stats.reorder_policy(30,6,7,1,0.95).safety_stock))<0.1,"SU16 f1: "+str(policy))
	# s4: every cost and every count of empty shelves comes from the shared formula, rounded to $5 and to one or two decimals.
	# demand a day, SD, promised days, measured days, their SD, $ to hold one a year, orders a year, fee, SD of the steadier delivery
	var parts: Dictionary={"bearing":[40,8,5,7,3,4,10,300,1],"motor":[2,1,15,20,10,30,6,400,3],"film":[100,40,5,5,0.5,2,20,300,0.2],"seal":[15,5,8,10,5,3,12,300,2],"pump":[1,1,28,30,2,50,4,350,1]}
	var rules: Array=Module.scenario(m,"s4").task.criteria
	for k in parts:
		var q: Array=parts[k]
		var trust: Dictionary=Stats.reorder_policy(q[0],q[1],q[2],0,0.95)
		var late: float=q[6]*(1.0-Stats.normal_cdf((trust.reorder_point-q[0]*q[3])/Stats.lead_time_demand_sd(q[0],q[1],q[3],q[4])))
		var cost: Dictionary={"promise":q[5]*trust.safety_stock,"b95":q[5]*Stats.reorder_policy(q[0],q[1],q[3],q[4],0.95).safety_stock,"b99":q[5]*Stats.reorder_policy(q[0],q[1],q[3],q[4],0.99).safety_stock,"steady":q[7]+q[5]*Stats.reorder_policy(q[0],q[1],q[3],q[8],0.95).safety_stock}
		for way in cost: check(absf(rules[0].amounts[k][way]-cost[way])<=2.6,"SU16 s4 %s %s: costs $%.0f" % [k,way,cost[way]])
		var empty: Dictionary=rules[1].amounts[k]
		check(absf(empty.promise-late)<=0.051 and absf(empty.b95-q[6]*0.05)<=0.051 and absf(empty.b99-q[6]*0.01)<=0.0051 and empty.steady==empty.b95,"SU16 s4 %s: empty shelves a year" % k)
	for j in [5,6,7,8]:
		var line: String=" / ".join(parts.values().map(func(q): return str(q[j])))
		check(Module.scenario(m,"s4").sheet.any(func(t): return t.en.contains(line)),"SU16 s4: the sheet gives what the figures are made of: "+line)
	var names: Array=["promise","b95","b99","steady"]
	var keys: Array=parts.keys()
	var fit: int=0
	var sound: bool=true
	for i in 1024:
		var picks: Array=[]
		var n: int=i
		var cost: float=0
		var empty: float=0
		for k in keys:
			picks.append(names[n%4])
			cost+=rules[0].amounts[k][names[n%4]]
			empty+=rules[1].amounts[k][names[n%4]]
			n/=4
		if cost<=rules[0].max and empty<=rules[1].max+0.000001:
			fit+=1
			sound=sound and picks[0]!="promise" and picks[1]!="promise" and picks[3]!="promise" and picks[4]!="steady"
	check(fit==18 and sound,"SU16 create: %d plans fit, and no wrong idea is among them" % fit)
	var plan=func(picks: Array) -> Dictionary:
		var out: Dictionary={}
		for j in 5:
			out[keys[j]+".way"]=picks[j]
			out[keys[j]+".reason"]="The swing comes from the supplier."
		return out
	var lean: Dictionary=plan.call(["steady","steady","b95","b95","promise"])
	for tried in [lean,plan.call(["b95","steady","b95","b95","b95"])]:
		var r: Dictionary=judge(m,"s4",tried)
		check(r["crit.cost"] and r["crit.empty"] and r["crit.why"],"SU16 create: two different plans pass")
	for way in names:
		var r: Dictionary=judge(m,"s4",plan.call([way,way,way,way,way]))
		check(not (r["crit.cost"] and r["crit.empty"]),"SU16 create: the same way for every part (%s) fails" % way)
	finish(m,file,p,{"s4":lean})

func sa10() -> void:
	var file:="sa10-incident-timeline.json"
	var p: Dictionary=Walk.walk(self,file,4)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Leveson, CAST Handbook, Table 1: events 1, 2, 3, 4, 6 and 8 in the printed order; the reaction and the gas are both in event 3.
	var printed: Array=[["stop","warm"],["warm","react"],["react","gas"],["gas","flare"],["flare","burst"],["burst","hit"]]
	var told: Array=Module.scenario(m,"s1").task.nodes.map(func(n): return n.id)
	var as_told: Array=range(told.size()-1).map(func(i): return [told[i],told[i+1]])
	var line: Dictionary=Module.check_task(m,"s1",{"links":printed},"en").metrics
	check(line["ok.diagram"] and not Module.check_task(m,"s1",{"links":as_told},"en").metrics["ok.diagram"],"SA10 s1: the printed order is right, the order the notes are told in is not")
	Rubric.record(p.book,"s1",line,10)
	# The clocks, from the comparison on the sheet: shown minus the right clock at the same moment.
	var camera: int=4
	var truck: int=-10
	var day: Dictionary=right_cells(m,"s2")
	for row in [["park",44-camera],["walk",73-camera],["load",56-truck],["stop",60-truck],["truck",62],["mail",81]]: check(is_equal_approx(float(day[row[0]+".min"]),row[1]),"SA10 s2: %s happened at minute %d" % row)
	var night: Dictionary=right_cells(m,"f1")
	for row in [["bags",18-3],["scan",87-3],["weigh",20+60],["lamp",40]]: check(is_equal_approx(float(night[row[0]+".min"]),row[1]),"SA10 f1: %s happened at minute %d" % row)
	check(day["stop.min"]>day["truck.min"] and night["weigh.min"]>night["lamp.min"],"SA10: once corrected, the truck is there before the forklift stops, and the scale stood in the dark")
	slips(m,"s2",{},{"horn.min":0.0})
	slips(m,"s3")
	slips(m,"f1",{},{"rude.min":0.0,"who.min":0.0})
	# Every choice of actions, 625 in all. Blame, signs and courses alone never pass, and each condition has more than one way out except the corner.
	var acts: Array=["talk","memo","train","place","plan"]
	var rows: Array=["corner","pallets","rush","reports"]
	var fill=func(picks: Dictionary, who: String="site", look: String="watch") -> Dictionary:
		var cells: Dictionary={}
		for r in rows: cells.merge({r+".act":picks[r],r+".owner":who,r+".check":look})
		return cells
	var fits: Array=[]
	for i in 625:
		var picks: Dictionary={}
		var n: int=i
		for r in rows:
			picks[r]=acts[n%5]
			n/=5
		var got: Dictionary=judge(m,"s4",fill.call(picks))
		if ["root","fair","money","hours"].all(func(c): return got["crit."+c]): fits.append(picks)
	check(fits.size()==12 and fits.all(func(f): return f.corner=="place" and "talk" not in f.values() and f.values().filter(func(a): return a in ["place","plan"]).size()>=3),"SA10 create: twelve of 625 plans fit, and each changes the corner and two more conditions (%d)" % fits.size())
	var good: Dictionary=fill.call({"corner":"place","pallets":"plan","rush":"plan","reports":"plan"})
	good.merge({"pallets.owner":"sup","reports.owner":"sup"},true)
	var got: Dictionary=judge(m,"s4",good)
	for c in ["root","fair","money","hours","power","share","proof"]: check(got["crit."+c],"SA10 create: a plan that changes every condition meets "+c)
	var weak: Dictionary=judge(m,"s4",fill.call({"corner":"place","pallets":"plan","rush":"plan","reports":"plan"},"driver","quiet"))
	check(not weak["crit.power"] and not weak["crit.proof"],"SA10 create: the driver cannot change it, and a quiet month proves nothing")
	check(not judge(m,"s4",good.merged({"pallets.owner":"site"},true))["crit.share"],"SA10 create: the site manager cannot see to three of them")
	finish(m,file,p,{"s4":good})

## Twice the standard error of a share, both in percent: the rule on the sheet of LE19. `times` is 1.96 in the course slides.
func points(share: float, looks: float, times: float=2.0) -> float:
	return times*sqrt(share*(100.0-share)/looks)

func le19() -> void:
	var file:="le19-go-and-see.json"
	var p: Dictionary=Walk.walk(self,file,3)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# King Saud University, Work Sampling: example 1, 75 of 500 looks is 0.15; example 2, standard deviation 0.01597, limits 0.1187
	# and 0.1813; example 3, a margin of 3 points at 20% needs 684 looks (683 without the slide's rounding).
	var share: float=100.0*75/500
	check(is_equal_approx(share,15.0) and absf(points(share,500,1.0)-1.597)<0.0005 and absf(share-points(share,500,1.96)-11.87)<0.005 and absf(share+points(share,500,1.96)-18.13)<0.005,"LE19: the published share and its limits")
	check(points(20,684,1.96)<=3.0 and points(20,681,1.96)>3.0,"LE19: the published number of looks")
	check(Module.scenario(m,"s2").sheet[2].en.contains("75 of 500 looks is 15%") and absf(points(15,500)-3.0)<0.25,"LE19 s2: the sheet shows that example, rounded")
	# The four places again from the counts in the rows: looks, still, the share claimed.
	var counted: Dictionary=right_cells(m,"s2")
	var told: Dictionary={"press":[100,20,50.0],"oven":[16,8,50.0],"saw":[100,10,100.0/8],"pack":[400,80,25.0]}
	for row in Module.register_spec(m,"s2").rows:
		var q: Array=told[row.id]
		check(str(row.label.en).ends_with("%d looks, %d still" % [q[0],q[1]]) and str(row.label.es).contains("%d miradas, %d parad" % [q[0],q[1]]),"LE19 s2 %s: the row gives the count" % row.id)
		var part: float=100.0*q[1]/q[0]
		var wide: float=points(part,q[0])
		check(is_equal_approx(counted[row.id+".share"],part) and counted[row.id+".rule"]==("more" if wide>10 else "fits" if absf(q[2]-part)<=wide else "wrong"),"LE19 s2 %s: %s%% and %s points give the ruling" % [row.id,part,wide])
		for margin in [wide,points(part,q[0],1.96)]: check(judge(m,"s2",counted.merged({row.id+".margin":snappedf(margin,0.1)},true))["ok.%s.margin" % row.id],"LE19 s2 %s: the margin with 2 and with 1.96 both count" % row.id)
	check(points(50,4)==50.0 and right_cells(m,"f1")["fold.rule"]=="open","LE19 f1: two of four looks say nothing")
	for sid in ["s1","s2","f1"]: slips(m,sid)
	# Every plan for the half hour, 3,125 in all: two fit, and no way that is the same for every claim does.
	var ways: Array=["screen","ask","look","check","tally"]
	var claims: Array=Module.register_spec(m,"s3").rows.map(func(r): return r.id)
	var plan=func(picks: Array, say: String="I came to look, not to judge you.") -> Dictionary:
		var cells: Dictionary={}
		for i in claims.size(): cells.merge({claims[i]+".way":picks[i],claims[i]+".say":say})
		return cells
	var fits: Array=[]
	for i in 3125:
		var picks: Array=range(5).map(func(at): return ways[(i/int(pow(5,at)))%5])
		var got: Dictionary=judge(m,"s3",plan.call(picks))
		if ["seen","habit","source","time"].all(func(c): return got["crit."+c]): fits.append(picks)
	check(fits==[["look","check","check","tally","ask"],["check","check","check","tally","ask"]],"LE19 create: the plans that fit "+str(fits))
	check(not judge(m,"s3",plan.call(fits[0],"Hi"))["crit.say"] and judge(m,"s3",plan.call(["check","check","check","check","ask"]))["crit.time"]==false,"LE19 create: a list for everything takes too long, and the words must be ready")
	# The same answer in every row of a column, with everything else right, never passes the lesson.
	var good: Dictionary=plan.call(fits[0])
	for sid in ["s1","s2","s3","f1"]:
		for column in Module.register_spec(m,sid).columns:
			if column.kind!="choice": continue
			for one in column.choices:
				var book: Dictionary=Rubric.new_book()
				for other in ["s1","s2","s3","f1"]:
					var cells: Dictionary=good.duplicate() if other=="s3" else right_cells(m,other)
					if other==sid: for row in Module.register_spec(m,sid).rows: cells["%s.%s" % [row.id,column.id]]=str(one.id)
					Rubric.record(book,other,judge(m,other,cells),10)
				var result: Dictionary=Rubric.evaluate(m,book,"en")
				check(result.pct<100.0 or result.status=="not_passed","LE19 %s: \"%s\" in every row of %s is not full marks" % [sid,one.id,column.id])
				if column.id!="says": check(result.status=="not_passed","LE19 %s: \"%s\" in every row of %s does not pass" % [sid,one.id,column.id])
	finish(m,file,p,{"s3":good})
