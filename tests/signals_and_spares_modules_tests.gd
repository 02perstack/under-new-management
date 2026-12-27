extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules: SA15 (safety indicators), MA13 (Weibull analysis) and MA16 (critical spares), ACC-5890 to ACC-5892.
## Every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	sa15()
	ma13()
	ma16()
	if failures.is_empty(): print("PASS: signals and spares modules %d checks: ACC-5890 ACC-5891 ACC-5892" % checks)
	quit(0 if failures.is_empty() else 1)

func near(a: float, b: float, by: float=0.001) -> bool: return absf(a-b)<=by

func sa15() -> void:
	var file:="sa15-leading-lagging-indicators.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Published. Hallowell and others 2021: firm B 7 injuries in 980,000 hours, 0.69 to 2.95; firm C 24 in 6,000,000, 0.54 to 1.19.
	var spread:=func(n: float, hours: float) -> Array: return [-1,1].map(func(s): return snappedf((n+1.96*1.96/2.0+s*1.96*sqrt(n+1.96*1.96/4.0))/hours*200000.0,0.01))
	var b: Array=spread.call(7,980000)
	var c: Array=spread.call(24,6000000)
	check(near(b[0],0.69) and near(b[1],2.95) and near(c[0],0.54) and near(c[1],1.19),"SA15 published: the ranges of firms B and C")
	# s1: the chance table is Poisson with 25 injuries in ten years; the answers come from it.
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var chance: Array=Module.scenario(m,"s1").tables[0].rows.map(func(r): return int(r[1]))
	var term: float=exp(-2.5)
	var left: float=1.0
	for k in 6:
		check(chance[k]==roundi(100*term),"SA15 s1: %d of 100 years with %d injuries" % [chance[k],k])
		left-=term
		term*=2.5/(k+1)
	check(chance[6]==roundi(100*left) and chance.reduce(func(x,y): return x+y,0)==100,"SA15 s1: the table adds up to 100")
	check(near(want.last,4/250000.0*200000) and near(want.now,1/250000.0*200000),"SA15 s1: 3.2 and 0.8 per 200,000 hours")
	check(want.luck==chance[0]+chance[1] and want.bad==chance[4]+chance[5]+chance[6],"SA15 s1: 29 lucky years and 24 bad ones")
	check(near(want.small,2.5*100000/250000.0) and near(want.firm,7/980000.0*200000,0.05) and near(want.years,300000000/250000.0),"SA15 s1: the branch, the firm, 1,200 years")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: an activity is never called safe from polishing, and only what a device stores is.
	var wall: Dictionary=right_cells(m,"s2")
	var texts: Array=Module.scenario(m,"s2").tables[0].rows
	var rows2: Array=Module.register_spec(m,"s2").rows
	for i in rows2.size():
		var stored: bool=str(texts[i][1].en).contains("store")
		check((wall[rows2[i].id+".polish"]=="hard")==stored,"SA15 s2 %s: hard to polish only where a device records it" % rows2[i].id)
	# s3: each figure again from the eight halls: the four with the most against the four with the least.
	var halls: Dictionary=right_cells(m,"s3")
	var by_rule:=func(gap: float, late: bool) -> String: return "after" if late else ("none" if absf(gap)<2 else ("warns" if gap>0 else "good"))
	var names: Array=[["talks","before","stops"],["overdue","order","visits"]]
	for t in 2:
		var data: Array=Module.scenario(m,"s3").tables[t].rows
		for i in 3:
			var id: String=names[t][i]
			var order: Array=data.duplicate()
			order.sort_custom(func(x,y): return x[i+1]>y[i+1])
			check(order[3][i+1]>order[4][i+1],"SA15 s3 %s: no tie between the halves" % id)
			var mean:=func(part: Array) -> float: return part.reduce(func(sum,r): return sum+float(r[4]),0.0)/4.0
			var high: float=mean.call(order.slice(0,4))
			var low: float=mean.call(order.slice(4))
			check(near(halls[id+".high"],high) and near(halls[id+".low"],low) and halls[id+".read"]==by_rule.call(high-low,id=="visits"),"SA15 s3 %s: %.2f against %.2f, by the rule" % [id,high,low])
	# s4: all 1024 plans are judged from the table of options.
	var rows: Array=["repairs","guards","sensors","leaks","red"]
	var picks: Array=["a","b","c","d"]
	var option: Dictionary={}
	var offers: Array=Module.scenario(m,"s4").tables[0].rows
	for i in offers.size():
		check(offers[i][1].en.left(1).to_lower()==picks[i%4],"SA15 s4: the options stand in order")
		option[rows[floori(i/4.0)]+picks[i%4]]=[2,3,4].map(func(k): return str(offers[i][k]).to_int())
	var fits: Array=[]
	var wrong: int=0
	for n in 1024:
		var cells: Dictionary={}
		var sum: Array=[0,0,0]
		var gas: int=0
		var rest: int=n
		for row in rows:
			var pick: String=picks[rest%4]
			cells[row+".do"]=pick
			cells[row+".who"]="Ana goes to look and asks what is needed"
			for k in 3: sum[k]+=option[row+pick][k]
			if row in ["sensors","leaks"]: gas+=option[row+pick][0]
			rest=floori(rest/4.0)
		var good: bool=sum[0]>=12 and sum[1]<=8 and sum[2]<=140 and gas>=7
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["warn","false","time","gas","who"].all(func(x): return marked["crit."+x]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==5,"SA15 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for pick in picks: check(not fits.any(func(f): return rows.all(func(r): return f[r+".do"]==pick)),"SA15 s4: %s everywhere is no plan" % pick)
	check(not fits.any(func(f): return f["red.do"] in ["a","b"] or f["repairs.do"] in ["a","d"] or f["guards.do"] in ["a","d"]),"SA15 s4: no plan that fits punishes, or has a line that is always or never red")
	if fits.is_empty(): return
	check(not judge(m,"s4",fits[0].merged({"red.who":"Somebody"},true))["crit.who"],"SA15 s4: a red light without a name does not count")
	# s5: with the rate of South, North would expect 0.57 injuries.
	var offer: Array=Module.scenario(m,"s5").tables[0].rows
	var expected: float=float(offer[0][2])/2000000.0*60000.0
	check(near(expected,0.57) and roundi(100*exp(-expected))==57,"SA15 s5: 0.57 expected, zero in 57 of 100 cases")
	# f1: the gap for each pool, by the same rule.
	var pools: Dictionary=right_cells(m,"f1")
	var tail: Array=m.follow_up_case.tables[0].rows
	for i in tail.size():
		var id: String=Module.register_spec(m,"f1").rows[i].id
		var gap: float=(float(tail[i][2])-float(tail[i][3]))/5.0
		check(int(tail[i][2])+int(tail[i][3])==44 and near(pools[id+".gap"],gap) and pools[id+".read"]==by_rule.call(gap,id=="visits"),"SA15 f1 %s: gap %.1f, by the rule" % [id,gap])
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func ma13() -> void:
	var file:="ma13-weibull-analysis.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var failed:=func(t: float, shape: float, size: float) -> float: return 1.0-exp(-pow(t/size,shape))
	var place:=func(i: float, n: int) -> float: return (i-0.3)/(n+0.4)
	# Order numbers with parts that left without failing: the share still alive falls by r/(r+1) at each failure (Herd-Johnson, as Scholz prints it).
	var orders:=func(units: Array) -> Array: # [[age, failed], ...] by age, a failure first where two are equal
		var alive: float=1.0
		var out: Array=[]
		for k in units.size():
			if not units[k][1]: continue
			var left: float=units.size()-k
			alive*=left/(left+1.0)
			out.append([float(units[k][0]),(units.size()+1)*(1.0-alive)])
		return out
	# Least squares through the dots: [shape, scale, mean x, mean y].
	var line:=func(dots: Array) -> Array:
		var mx: float=0.0
		var my: float=0.0
		for d in dots:
			mx+=d[0]/dots.size()
			my+=d[1]/dots.size()
		var xx: float=0.0
		var xy: float=0.0
		for d in dots:
			xx+=(d[0]-mx)*(d[0]-mx)
			xy+=(d[0]-mx)*(d[1]-my)
		return [xy/xx,exp(mx-my*xx/xy),mx,my]
	var weibull:=func(units: Array) -> Array: return line.call(orders.call(units).map(func(d): return [log(d[0]),log(-log(1.0-place.call(d[1],units.size())))]))
	# Published. NIST 8.2.2.1: 20 parts, 10 failed, slope 1.46, scale 657 from the printed figures. NIST 8.1.6.2: 0.08556 at 1,000.
	var nist: Array=[54,187,216,240,244,335,361,373,375,386].map(func(t): return [t,true])
	var alone: Array=weibull.call(nist)
	for i in 10: nist.append([500,false])
	var want: Dictionary=Walk.right(Module.scenario(m,"s2"))
	check(near(weibull.call(nist)[0],1.46,0.005) and roundi(pow(10,4.114/1.46))==657 and want.nist==657 and near(alone[1],335,1),"MA13 published: the NIST test, with and without the ten that still ran")
	check(near(failed.call(1000,1.5,5000),0.08556,0.00001),"MA13 published: NIST share failed at 1,000 hours")
	# Scholz, table 1 (after Nelson): shape 1.986 and scale 123.3 from 16 windings, 7 of them failed, dots at i/(n+1).
	var wind: Array=[[31.7,true],[39.2,true],[57.5,true],[65.0,false],[65.8,true],[70.0,true],[75.0,false],[75.0,false],[87.5,false],[88.3,false],[94.2,false],[101.7,false],[105.8,true],[109.2,false],[110.0,true],[130.0,false]]
	var winding: Array=line.call(orders.call(wind).map(func(d): return [log(d[0]),log(-log(1.0-d[1]/17.0))]))
	check(near(winding[0],1.986,0.002) and near(winding[1],123.3,0.1),"MA13 published: the windings of Scholz")
	check(m.disagreements[0].en.contains("shape 1.99 or 2.06") and m.disagreements[1].en.contains("gave 3.1 in the middle, and maximum likelihood 4.6") and m.disagreements[3].en.contains("0.49 and 0.47"),"MA13 published: the lesson prints the figures of Scholz, Virginia Tech and Durham")
	# s1: ages, median ranks and dots again from the words of the log.
	var hours:=func(text: String) -> Array: # "Station 1: fitted at 2,300, burnt out at 3,520"
		return Array(text.split(" at ").slice(1)).map(func(bit): return bit.get_slice(", burnt",0).replace(",","").to_float())
	var mine: Dictionary=right_cells(m,"s1")
	var ages: Dictionary={}
	for row in Module.register_spec(m,"s1").rows:
		var read: Array=hours.call(row.label.en)
		ages[row.id]=read[1]-read[0]
	var sorted_ages: Array=ages.values()
	sorted_ages.sort()
	check(sorted_ages==[620.0,880.0,1060.0,1220.0,1390.0,1680.0],"MA13 s1: the ages follow from the log")
	for r in ages:
		var f: float=place.call(sorted_ages.find(ages[r])+1.0,6)
		check(mine[r+".age"]==ages[r] and near(mine[r+".rank"],100*f,0.16) and near(mine[r+".x"],log(ages[r]),0.021) and near(mine[r+".y"],log(-log(1.0-f)),0.031),"MA13 s1 %s: age, rank and dot" % r)
	# s2: the line of these six, and the second hall from its table.
	var six: Array=weibull.call(sorted_ages.map(func(t): return [t,true]))
	check(near(want.shape,six[0],0.05) and near(want.scale,six[1],15),"MA13 s2: shape and scale of the six")
	check(near(want.f500,100*failed.call(500,3,1280),0.1) and near(100*failed.call(want.b10,3,1280),10,0.1) and near(want.ratio,pow(2,3-1)),"MA13 s2: share, B10 life and rate")
	var hall: Array=[]
	for row in Module.scenario(m,"s2").tables[0].rows:
		var burnt: bool=row[1].en=="burnt out"
		if row[0] is Dictionary: # "1,500 (three heaters)"
			for i in 3: hall.append([1500.0,burnt])
		else: hall.append([float(row[0]),burnt])
	var third: Array=orders.call(hall)[2]
	check(hall.size()==8 and third[0]==1300 and near(want.order,third[1],0.01) and near(want.rank,100*place.call(third[1],8),0.1),"MA13 s2: the third failure among eight heaters")
	for sid in ["s1","s3"]: slips(m,sid)
	# s3: where the row prints a shape, the kind follows from it, unless the log tells of two kinds or of two failures only.
	var said: Dictionary=right_cells(m,"s3")
	for row in Module.register_spec(m,"s3").rows:
		var shape: float=row.label.en.get_slice("shape ",1).to_float()
		var kind: String="mixed" if row.label.en.contains("dots bend") else ("few" if row.label.en.contains(": 2 failures") else ("early" if shape<0.9 else ("random" if shape<1.2 else "wear")))
		check(said[row.id+".kind"]==kind,"MA13 s3 %s: the kind follows from shape and log" % row.id)
		check(said[row.id+".help"]!="age" or kind=="wear","MA13 s3 %s: only a part that wears out is changed by age" % row.id)
	check(near(1/failed.call(5000,3.2,40000),800,30),"MA13 s3: about 1 fan in 800 fails before the line is scrapped")
	# s4: a year of every part and every age, from the two tables. A part stays in place until its age or its failure.
	var s4: Dictionary=Module.scenario(m,"s4")
	var rows: Array=Module.register_spec(m,"s4").rows.map(func(r): return str(r.id))
	var whens: Array=["500","1000","2000","run"]
	var mean_of: Dictionary={"heater":0.892980,"hose":0.906402,"card":1.0,"gasket":1.504575,"chain":0.886227,"blade":0.899747} # G(1 + 1/shape)
	var cost: Dictionary={}
	var work: Dictionary={}
	var early: Dictionary={}
	var shares: Dictionary=right_cells(m,"s4")
	for i in rows.size():
		var r: String=rows[i]
		var shape: float=s4.tables[0].rows[i][1]
		var size: float=s4.tables[0].rows[i][2]
		var planned: float=s4.tables[1].rows[i][1]
		var after: float=s4.tables[1].rows[i][2]
		check(near(shares[r+".share"],100*failed.call(1000,shape,size),0.31) and near(s4.tables[0].rows[i][3],100*failed.call(500,shape,size),0.051) and near(s4.tables[0].rows[i][4],100*failed.call(2000,shape,size),0.051),"MA13 s4 %s: the shares" % r)
		cost[r]={"run":6000.0/(size*mean_of[r])*after}
		work[r]={"run":0.0}
		early[r]={"run":1.0}
		for w in ["500","1000","2000"]:
			var age: float=float(w)
			var stays: float=0.0
			for step in 1000: stays+=(1.0-failed.call((step+0.5)*age/1000.0,shape,size))*age/1000.0
			early[r][w]=failed.call(age,shape,size)
			cost[r][w]=6000.0/stays*(planned+early[r][w]*(after-planned))
			work[r][w]=6000.0/age*float(s4.tables[1].rows[i][3])
	for c in s4.task.criteria:
		if c.id=="cost": check(rows.all(func(r): return whens.all(func(w): return near(c.amounts[r][w],cost[r][w],3))),"MA13 s4: the amounts in the plan are a year of each part")
		if c.id=="work": check(rows.all(func(r): return whens.all(func(w): return near(c.amounts[r][w],work[r][w]))),"MA13 s4: the crew hours")
	var fit:=func(plan: Dictionary) -> bool:
		if early.hose[plan.hose]>0.02 or plan.card!="run" or plan.gasket!="run" or plan.blade!="run": return false
		var spent: float=0.0
		var busy: float=0.0
		for r in rows:
			spent+=cost[r][plan[r]]
			busy+=work[r][plan[r]]
		return spent<=7100 and busy<=45
	var filled:=func(plan: Dictionary) -> Dictionary:
		var cells: Dictionary=shares.duplicate()
		for r in rows:
			cells[r+".when"]=plan[r]
			cells[r+".say"]="Two more failures, and we fit it again"
		return cells
	var good:=func(plan: Dictionary) -> bool:
		var marked: Dictionary=judge(m,"s4",filled.call(plan))
		return ["safe","idle","cost","work","say"].all(func(c): return marked["crit."+c])
	var fits: Array=[]
	for n in 4096:
		var plan: Dictionary={}
		var left: int=n
		for r in rows:
			plan[r]=whens[left%4]
			left=left/4
		if fit.call(plan): fits.append(plan)
	var wrong: int=0
	for plan in fits:
		for r in rows:
			for w in whens:
				var other: Dictionary=plan.duplicate()
				other[r]=w
				if fit.call(other)!=good.call(other): wrong+=1
	check(wrong==0 and fits.size()==4,"MA13 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	if fits.is_empty(): return
	for w in whens:
		var same: Dictionary={}
		for r in rows: same[r]=w
		check(not good.call(same),"MA13 s4: %s for everything is no plan" % w)
	slips(m,"s4",filled.call(fits[0]))
	# s5: 24 valves, three failed; $60 planned, $240 after a failure.
	var valves: Array=[[400,true],[700,true],[900,true]]
	var three: Array=weibull.call(valves)
	for i in 21: valves.append([1500,false])
	var fitted: Array=weibull.call(valves)
	check(near(three[0],2.3,0.05) and near(three[1],770,5) and near(fitted[0],1.7,0.05) and near(fitted[1],3200,20),"MA13 s5: the line with and without the 21")
	var stay: float=0.0
	for step in 1000: stay+=(1.0-failed.call((step+0.5)*0.3,fitted[0],fitted[1]))*0.3
	var options: Array=Module.scenario(m,"s5").task.options
	check(near(1000/stay*(60+180*failed.call(300,fitted[0],fitted[1])),212,1) and options[0].why.en.contains("$212") and roundi(100*failed.call(1500,three[0],three[1]))==99,"MA13 s5: a change every 300 hours")
	var soon: float=1.0-(1.0-failed.call(1800,fitted[0],fitted[1]))/(1.0-failed.call(1500,fitted[0],fitted[1]))
	check(near(21*soon,2,0.05) and options[1].why.en.contains("$480") and options[1].why.en.contains("$1,260"),"MA13 s5: two of the 21 in the next 300 hours")
	# f1: ten batteries from the table, and a lock that does not age.
	var tail: Dictionary=Walk.right(m.follow_up_case)
	var bikes: Array=[]
	for row in m.follow_up_case.tables[0].rows:
		if row[0] is Dictionary: # "36 (four batteries)"
			for i in 4: bikes.append([36.0,false])
		else: bikes.append([float(row[0]),row[1].en=="failed"])
	var second: Array=orders.call(bikes)[1]
	var ride: Array=weibull.call(bikes)
	check(bikes.size()==10 and second[0]==22 and near(tail.order,second[1],0.01) and near(tail.rank,100*place.call(second[1],10),0.1),"MA13 f1: the second failure among ten batteries")
	check(near(ride[0],2.6,0.05) and near(ride[2],3.115) and near(ride[3],-1.494) and near(tail.scale,ride[1],1),"MA13 f1: the sheet gives the line of these batteries")
	check(near(tail.f24,100*failed.call(24,2.6,40),0.1) and failed.call(tail.change,2.6,40)<=0.1 and failed.call(tail.change+1,2.6,40)>0.1,"MA13 f1: share before 24 months, and the last whole month")
	check(near(tail.new,100*failed.call(12,1,50),0.1) and near(tail.old,100*(1.0-(1.0-failed.call(36,1,50))/(1.0-failed.call(24,1,50))),0.1),"MA13 f1: an old lock is as good as a new one")
	all_slips_named(m)
	finish(m,file,p,{"s4":filled.call(fits[0])})

func ma16() -> void:
	var file:="ma16-critical-spares-min-max.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# s1 published. Trieste, Spare Parts Management: 0.9 pieces a year and 3 months of waiting give 0, 1 and 2 pieces for 80, 90 and 99%.
	var mean: float=0.9*3/12
	var chance: Array=[exp(-mean),exp(-mean)*mean,exp(-mean)*mean*mean/2.0].map(func(x): return roundi(100*x))
	var table: Array=Module.scenario(m,"s1").tables[0].rows
	check(chance==[80,18,2] and range(3).all(func(i): return int(table[i][1])==chance[i]),"MA16 published: the Poisson chances as whole percentages "+str(chance))
	var pieces:=func(level: int) -> int:
		var sum: int=0
		for i in 3:
			sum+=chance[i]
			if sum>=level: return i
		return 3
	check([80,90,99].map(func(l): return pieces.call(l))==[0,1,2],"MA16 published: 0, 1 and 2 pieces")
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(near(want.need,mean) and want.ninety==1 and want.ninetynine==2 and near(want.bare,0.9*16*350),"MA16 s1: need, pieces and the cost of waiting")
	check(near(want.first,5040*(1.0-0.20)-0.2*2400) and near(want.second,5040*(0.20-0.02)-0.2*2400) and 5040*0.02<0.2*2400,"MA16 s1: the first and the second motor pay, a third cannot")
	# s2: value class and way of stocking follow from the table and the sheet; the wait is longer than a day exactly when it is given in weeks.
	var sorted: Dictionary=right_cells(m,"s2")
	var ids: Array=Module.register_spec(m,"s2").rows.map(func(r): return r.id)
	var store: Array=Module.scenario(m,"s2").tables[0].rows
	for i in ids.size():
		var used: float=0.0 if ids[i]=="shaft" else (0.3 if ids[i]=="fan" else float(store[i][2]))
		var worth: float=float(store[i][1])*used
		var long_wait: bool=str(store[i][3].en).contains("week")
		var ved: String=sorted[ids[i]+".ved"]
		check(sorted[ids[i]+".abc"]==("a" if worth>=5000 else ("b" if worth>=1000 else "c")),"MA16 s2 %s: value class" % ids[i])
		check(sorted[ids[i]+".way"]==("one" if ved=="v" and used<1 and long_wait else ("range" if ved!="d" and used>=2 and long_wait else "order")),"MA16 s2 %s: way of stocking" % ids[i])
	# s3: what each line says, and the money, again from the list as printed.
	var read: Dictionary=right_cells(m,"s3")
	var lines: Array=Module.scenario(m,"s3").tables[0].rows
	var names: Array=Module.register_spec(m,"s3").rows.map(func(r): return r.id)
	var value: int=0
	for i in names.size():
		var most: int=str(lines[i][1]).get_slice("–",1).to_int()
		var there: int=int(lines[i][2])
		var price: int=int(lines[i][5])
		value+=there*price
		var gone: bool=Module.register_spec(m,"s3").rows[i].label.en.contains("scrapped")
		check(int(read[names[i]+".free"])==price*(there if gone else maxi(0,there-most)),"MA16 s3 %s: money to free" % names[i])
		check((read[names[i]+".says"]=="low")==(int(lines[i][4])>0) and (read[names[i]+".says"]=="over")==(there>most) and (read[names[i]+".says"]=="gone")==gone,"MA16 s3 %s: what the line says" % names[i])
	check(value==17820 and Module.scenario(m,"s3").title.en.contains("17,820"),"MA16 s3: the title gives the sum of the shelf")
	# s4: twelve months are played here on their own. An order at the end of a month misses the next one and is there for the one after.
	var task: Dictionary=Module.scenario(m,"s4").task
	var parts: Array=["knife","switch","shaft","seal","display"]
	var price4: Dictionary={"knife":620,"switch":85,"shaft":7800,"seal":90,"display":2600}
	var last: Array=Module.scenario(m,"s4").tables[0].rows
	for i in parts.size():
		var asked: Array=task.faces.items[parts[i]].demand
		var two: int=range(11).map(func(k): return int(asked[k])+int(asked[k+1])).max()
		check(asked.size()==12 and int(last[i][1])==int(asked.reduce(func(a,b): return a+b,0)) and int(last[i][2])==two and int(last[i][3])==price4[parts[i]],"MA16 s4 %s: the table fits the year that is played" % parts[i])
	var year:=func(part: String, low: int, high: int) -> Array:
		var there: int=high
		var due: Dictionary={}
		var short: int=0
		var calls: int=0
		for month in 12:
			there+=int(due.get(month,0))
			due.erase(month)
			var asked: int=int(task.faces.items[part].demand[month])
			short+=maxi(0,asked-there)
			there=maxi(0,there-asked)
			var all: int=there+int(due.get(month+1,0))
			if all<low and high>all:
				calls+=1
				due[month+2]=high-all
		return [short,calls]
	var fit:=func(plan: Dictionary) -> bool:
		var short: int=0
		var calls: int=0
		var money: int=0
		for part in parts:
			var ran: Array=year.call(part,plan[part][0],plan[part][1])
			short+=ran[0]
			calls+=ran[1]
			money+=plan[part][1]*price4[part]
		return plan.knife[0]>=4 and plan.switch[0]>=2 and plan.shaft[1]>=1 and short<=2 and calls<=8 and money<=12600
	var filled:=func(plan: Dictionary) -> Dictionary:
		var cells: Dictionary={}
		for part in parts:
			cells[part+".min"]=float(plan[part][0])
			cells[part+".max"]=float(plan[part][1])
		return cells
	var goals: Array=["knife","door","shaft","short","calls","cash"]
	var passed:=func(plan: Dictionary) -> bool:
		var marked: Dictionary=judge(m,"s4",filled.call(plan))
		return goals.all(func(c): return marked["crit."+c])
	# Every plan with a minimum up to its maximum. The shaft leaves $4,800: at most 7 knife sets, one display, 20 switches or 20 seals are tried.
	var fits: Array=[]
	for knife_high in range(4,8):
		for knife_low in range(4,knife_high+1):
			var knives: Array=year.call("knife",knife_low,knife_high)
			for display in [[0,0],[0,1],[1,1]]:
				var screens: Array=year.call("display",display[0],display[1])
				for switch_high in range(2,21):
					if 7800+knife_high*620+display[1]*2600+switch_high*85>12600 or knives[1]+screens[1]>8: break
					for switch_low in range(2,switch_high+1):
						if knives[1]+screens[1]+year.call("switch",switch_low,switch_high)[1]>8: continue
						for seal_high in 21:
							if 7800+knife_high*620+display[1]*2600+switch_high*85+seal_high*90>12600: break
							for seal_low in seal_high+1:
								var plan: Dictionary={"knife":[knife_low,knife_high],"switch":[switch_low,switch_high],"shaft":[1,1],"seal":[seal_low,seal_high],"display":display}
								if fit.call(plan): fits.append(plan)
	check(fits.size()==113 and fits.all(func(plan): return plan.display==[0,0]),"MA16 s4: %d plans fit with a shaft from 1 to 1, none of them with a display" % fits.size())
	var wrong: int=0
	for n in range(0,fits.size(),8):
		if not passed.call(fits[n]): wrong+=1
		for part in parts:
			for side in 2:
				for step in [-1,1]:
					var other: Dictionary=fits[n].duplicate(true)
					other[part][side]=maxi(0,other[part][side]+step)
					if fit.call(other)!=passed.call(other): wrong+=1
	check(wrong==0,"MA16 s4: the game judges these plans and their neighbours the same way, %d differ" % wrong)
	var good: Dictionary={"knife":[4,6],"switch":[2,3],"shaft":[1,1],"seal":[5,9],"display":[0,0]}
	check(good in fits and passed.call(good),"MA16 s4: a plan by the rule of the sheet passes")
	for high in 13:
		for low in high+1:
			var same: Dictionary={}
			for part in parts: same[part]=[low,high]
			check(not passed.call(same),"MA16 s4: %d to %d for everything is no plan" % [low,high])
	check(not passed.call(good.merged({"shaft":[0,0]},true)) and task.rivals.all(func(r): return not goals.all(func(c): return judge(m,"s4",r.cells)["crit."+c])),"MA16 s4: no shaft, the maker's list and the bare average all fail")
	# s5: 20% of $18,000 a year here; there $1,800 and one failure in eight years, by the promise and by the record.
	var here: float=0.2*18000
	var promise: float=1800+16*400/8.0
	var record: float=1800+(0.3*1+0.7*4)*16*400/8.0
	var best: Dictionary=Module.scenario(m,"s5").task.options.filter(func(o): return int(o.level)==2)[0]
	check(near(here,3600) and near(promise,2600) and near(record,4280) and ["$3,600","$2,600","$4,280"].all(func(x): return best.why.en.contains(x)),"MA16 s5: here, by the promise and by the record")
	# f1: the right minimum and the change follow from class, average, most and the minimum now.
	var ship: Dictionary=right_cells(m,"f1")
	var rows: Array=Module.register_spec(m,"f1").rows
	for i in rows.size():
		var line: Array=Module.scenario(m,"f1").tables[0].rows[i]
		var id: String=rows[i].id
		var least: int={"v":maxi(1,int(line[3])),"e":int(line[2]),"d":0}[ship[id+".ved"]]
		var now: int=str(line[1]).get_slice("–",0).to_int()
		check(int(ship[id+".least"])==least,"MA16 f1 %s: the minimum" % id)
		check(ship[id+".do"]==("out" if rows[i].label.en.contains("taken out") else ("up" if least>now else ("down" if least<now else "same"))),"MA16 f1 %s: the change" % id)
	for sid in ["s2","s3","f1"]: slips(m,sid)
	all_slips_named(m)
	finish(m,file,p,{"s4":filled.call(good)})
