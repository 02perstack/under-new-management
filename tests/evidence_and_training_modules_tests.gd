extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules: SA11 (near-miss reporting), QU8 (cost of poor quality) and TR2 (job instruction), ACC-5887 to ACC-5889.
## Every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	sa11()
	qu8()
	tr2()
	if failures.is_empty(): print("PASS: evidence and training modules %d checks: ACC-5887 ACC-5888 ACC-5889" % checks)
	quit(0 if failures.is_empty() else 1)

func near(a: float, b: float, by: float=0.001) -> bool: return absf(a-b)<=by

func sa11() -> void:
	var file:="sa11-near-miss-reporting.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Published. NASA: 400 reports a month at first, 10,094 in 2025 (121,128 in the year). The seafarers: 95.5% and 38.5%. HSE through Rebbitt, table 3 (its food row is left out: 48 to 5 is not the 1:24 it states).
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(roundi(121128/12.0)==10094 and near(want.nasa,10094/400.0,0.5) and near(want.sea,95.5-38.5),"SA11 published: 25 times as many, 57 points")
	var ratios: Array=Module.scenario(m,"s5").tables[0].rows
	var counts: Array=ratios.map(func(r): return [int(r[1]),int(r[2]),str(r[3].en).replace(",","").to_int()])
	check(counts==[[1,29,300],[1,4,126],[1,10,195],[1,56,3569]],"SA11 published: Heinrich and three British industries")
	# s1: every figure again from the table of 80 people.
	var groups: Array=Module.scenario(m,"s1").tables[0].rows.map(func(r): return [int(r[1]),int(r[2])])
	var all: int=groups.reduce(func(sum,g): return sum+g[0],0)
	var again: int=groups.reduce(func(sum,g): return sum+g[1],0)
	check(all==80 and near(want.quick,100.0*groups[0][0]/all) and near(100.0*groups[0][0]/(all-groups[3][0]),40),"SA11 s1: 30% of all, 40% of the answered ones")
	check(near(want.fast,100.0*groups[0][1]/groups[0][0]) and near(want.slow,100.0*(groups[2][1]+groups[3][1])/(groups[2][0]+groups[3][0])),"SA11 s1: 75% and 25% report again")
	check(near(want.more,all*want.fast/100.0-again) and near(want.rate,all*1000000/400000.0/100.0),"SA11 s1: 23 more, and twice the rate of the sister plant")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: an accident comes with the person first, a note that is no safety report is passed on, and nothing is ever just forgotten.
	var notes: Dictionary=right_cells(m,"s2")
	for row in Module.register_spec(m,"s2").rows:
		var kind: String=notes[row.id+".kind"]
		var step: String=notes[row.id+".first"]
		check(step!="forget" and (kind=="accident")==(step=="care") and (kind=="none")==(step=="pass"),"SA11 s2 %s: kind and first step belong together" % row.id)
	# s3: the year from the four quarters, and who looks into it by the rule on the sheet.
	var by_rule:=func(worst: String, year: int) -> String: return "team" if worst=="dead" else ("short" if worst=="days" else ("group" if year>=10 else "fix"))
	var log: Dictionary=right_cells(m,"s3")
	var printed: Array=Module.scenario(m,"s3").tables[0].rows
	var spec_rows: Array=Module.register_spec(m,"s3").rows
	var teams: int=0
	for i in printed.size():
		var id: String=spec_rows[i].id
		check(printed[i][0].en==spec_rows[i].label.en,"SA11 s3: the rows stand in order")
		var year: int=int(printed[i][2])+int(printed[i][3])+int(printed[i][4])+int(printed[i][5])
		check(near(log[id+".year"],year) and log[id+".look"]==by_rule.call(log[id+".worst"],year),"SA11 s3 %s: %d in the year, by the rule" % [id,year])
		if log[id+".look"]=="team": teams+=1
	check(teams==3 and log["ankle.look"]!="team" and log["finger.look"]!="team","SA11 s3: three teams, none for the worst injury or the most frequent report")
	# s4: all 1024 schemes are judged from the table of options.
	var rows: Array=["send","name","sort","answer","show"]
	var picks: Array=["a","b","c","d"]
	var option: Dictionary={}
	var offers: Array=Module.scenario(m,"s4").tables[0].rows
	for i in offers.size():
		var letter: String=offers[i][1].en.left(1).to_lower()
		check(letter==picks[i%4],"SA11 s4: the options stand in order")
		var wait: String=offers[i][4].en if offers[i][4] is Dictionary else str(offers[i][4])
		option[rows[floori(i/4.0)]+letter]=[str(offers[i][2]).replace("+","").to_int(),str(offers[i][3]).to_int(),30 if wait=="never" else wait.to_int()]
	var fits: Array=[]
	var wrong: int=0
	for n in 1024:
		var cells: Dictionary={}
		var sum: Array=[0,0,0]
		var left: int=n
		for row in rows:
			var pick: String=picks[left%4]
			cells[row+".do"]=pick
			cells[row+".see"]="Ana, every Friday: count the open reports"
			for k in 3: sum[k]+=option[row+pick][k]
			left=floori(left/4.0)
		var good: bool=6+sum[0]>=20 and sum[1]<=500 and sum[2]<=7 and cells["sort.do"] in ["c","d"] and cells["name.do"]!="c" and cells["show.do"]!="a"
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["more","time","days","worst","blame","see"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==10,"SA11 s4: %d schemes fit, %d judged differently" % [fits.size(),wrong])
	for pick in picks: check(not fits.any(func(c): return rows.all(func(r): return c[r+".do"]==pick)),"SA11 s4: %s everywhere is no scheme" % pick)
	if fits.is_empty(): return
	check(not judge(m,"s4",fits[0].merged({"show.see":"We will see"},true))["crit.see"],"SA11 s4: three words name no early sign")
	# f1: the share of all reports, and who looks into it by the same rule.
	var tail: Dictionary=right_cells(m,"f1")
	var worst: Dictionary={"birth":"dead","surgery":"dead","kids":"plaster","emergency":"days","pharmacy":"plaster","kitchen":"days"}
	var wards: Array=m.follow_up_case.tables[0].rows
	for i in wards.size():
		var id: String=Module.register_spec(m,"f1").rows[i].id
		var row: Array=wards[i]
		check(int(row[1])==int(row[2])+int(row[3])+int(row[4]) and near(tail[id+".share"],100.0*row[2]/row[1]),"SA11 f1 %s: share of all reports" % id)
		check(tail[id+".look"]==by_rule.call(worst[id],int(row[6])),"SA11 f1 %s: by the rule" % id)
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func qu8() -> void:
	var file:="qu8-cost-of-poor-quality.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var dollars:=func(text: String) -> Array: # every amount in a line: "$2,600" is 2600
		var sums_read: Array=[]
		for bit in text.split("$").slice(1): sums_read.append(bit.get_slice(" ",0).trim_suffix(".").trim_suffix(",").replace(",","").to_float())
		return sums_read
	# Published, laboratory in Fez: 9,268 of 55,343 dollars went on failures, printed as 17%. Raytheon: rework from about 41% to about 20% of project cost.
	var s2: Dictionary=Module.scenario(m,"s2")
	var want: Dictionary=Walk.right(s2)
	var fez: Array=s2.tables[1].rows[0]
	check(fez.map(func(x): return int(x))==[22821,23254,5754,3514] and roundi(100.0*(fez[2]+fez[3])/(fez[0]+fez[1]+fez[2]+fez[3]))==17 and want.fez==17,"QU8 published: the laboratory in Fez")
	check(m.disagreements[2].en.contains("from about 41% to about 20%") and m.disagreements[1].en.contains("2.6% on average") and m.disagreements[4].en.contains("$0.8 billion for defects, but $100.2 billion") and m.disagreements[4].en.contains("from $33.5 to $166.8 billion"),"QU8 published: the lesson prints the figures of Raytheon, Erlangen and NIST")
	# s1: the ten lines add up to the March of case 2, and only a line that a fault made necessary would be gone.
	var group: Dictionary=right_cells(m,"s1")
	var sums: Dictionary={"prev":0.0,"appr":0.0,"int":0.0,"ext":0.0,"not":0.0}
	for row in Module.register_spec(m,"s1").rows:
		sums[group[row.id+".group"]]+=dollars.call(row.label.en).back()
		check((group[row.id+".still"]=="no")==(group[row.id+".group"] in ["int","ext"]),"QU8 s1 %s: a failure would be gone without faults" % row.id)
	var march: Array=s2.tables[0].rows[0].slice(1)
	var august: Array=s2.tables[0].rows[1].slice(1)
	check(["prev","appr","int","ext"].map(func(g): return sums[g])==march.slice(1).map(func(x): return float(x)),"QU8 s1: the lines are the March of case 2")
	# s2: shares of sales, and the August that would have been as faulty as March.
	var part:=func(row: Array, from: int) -> float: return 100.0*row.slice(from).reduce(func(sum,x): return sum+x,0)/row[0]
	check(near(want.mar,part.call(march,1)) and near(want.aug,part.call(august,1)) and near(want.fmar,part.call(march,3)) and near(want.faug,part.call(august,3)),"QU8 s2: four shares of sales")
	check(near(want.same,part.call(march,3)+100.0*(august[1]+august[2])/august[0]) and want.aug<want.same and want.aug>want.mar,"QU8 s2: August is better than March, although its share is higher")
	check(near(want.lost,400/50.0*100*9) and want.idle==0,"QU8 s2: 8 hours of a full line, and 3 of an empty one")
	for sid in ["s1","s3","f1"]: slips(m,sid)
	# s3: every sentence that the table can judge, from the table.
	var s3: Dictionary=Module.scenario(m,"s3")
	var rows3: Array=s3.tables[0].rows
	var total: Array=rows3.map(func(r): return r[1]+r[2]+r[3]+r[4])
	var fail: Array=rows3.map(func(r): return r[3]+r[4])
	var faulty: Array=rows3.map(func(r): return r[5]+r[6])
	var said: Dictionary=right_cells(m,"s3")
	check(s3.task.charts[0].value.map(func(x): return int(x))==total.map(func(x): return int(x)),"QU8 s3: the chart shows the totals")
	var holds: Dictionary={"dear":total[1]==total.max(),"proof":total[3]>=total[0] and total[4]>=total[0],"check":rows3[4][2]>rows3[0][2],"best":near(faulty[3],2.0) and total[4]>total[3],
		"back":total[1]+total[2]+total[3]+total[4]<4*total[0],"shift":near(fail[0]/float(total[0]),2/3.0,0.02) and near(fail[4]/float(total[4]),0.4)}
	for id in holds: check(said[id+".verdict"]==("shows" if holds[id] else "against"),"QU8 s3 %s: judged by the figures" % id)
	for id in ["found","zero","steel"]: check(said[id+".verdict"]=="open","QU8 s3 %s: the table cannot tell" % id)
	check(faulty.min()>1.2 and total[1]+total[2]+total[3]>3*total[0],"QU8 s3: nobody has been at zero, and after Q4 the money was not back yet")
	# s4: every one of the 6561 plans, from the amounts on the lines. The game judges each fitting one and every one a single change away.
	var rows: Array=[]
	var cost: Dictionary={}
	var month: Dictionary={}
	for row in Module.register_spec(m,"s4").rows:
		var found: Array=dollars.call(row.label.en)
		rows.append(str(row.id))
		cost[row.id]=found[0]
		month[row.id]=0.0 if found.size()==1 else (found[1] if found.size()==2 else found[1]-found[2]-found[3])
	check(cost=={"rim":6000.0,"jig":24000.0,"course":5000.0,"parts":4500.0,"box":7000.0,"dents":3000.0,"test":2000.0,"poster":5000.0} and month.test==-500 and month.poster==0,"QU8 s4: costs and savings are read from the lines")
	var claimed: Dictionary={"rim":400,"jig":0,"course":0,"parts":1200,"box":1400,"dents":500,"test":600,"poster":0} # what customers claim less each month
	var back: Dictionary=right_cells(m,"s4")
	for r in rows: check(near(back[r+".back"],cost[r]/month[r] if month[r]>0 else 0.0),"QU8 s4 %s: months until the money is back" % r)
	var whens: Array=["jan","jul","no"]
	var fit:=func(plan: Dictionary) -> bool:
		if plan.rim!="jan" or plan.test!="no" or plan.poster!="no" or (plan.jig!="no" and plan.course!="no"): return false
		var spent: Dictionary={"jan":0.0,"jul":0.0,"no":0.0}
		var earned: float=0.0
		var spared: float=0.0
		for r in rows:
			spent[plan[r]]+=cost[r]
			if plan[r]=="no": continue
			earned+=month[r]*(12 if plan[r]=="jan" else 6)-cost[r]
			spared+=claimed[r]
		return spent.jan<=35000 and spent.jul<=12000 and spared>=3000 and earned>=40000
	var filled:=func(plan: Dictionary) -> Dictionary:
		var cells: Dictionary=back.duplicate()
		for r in rows:
			cells[r+".when"]=plan[r]
			cells[r+".say"]="Rita counts the leaks every Friday"
		return cells
	var good:=func(plan: Dictionary) -> bool:
		var marked: Dictionary=judge(m,"s4",filled.call(plan))
		return ["safe","once","idle","jan","jul","cust","net","say"].all(func(c): return marked["crit."+c])
	var fits: Array=[]
	for n in 6561:
		var plan: Dictionary={}
		var left: int=n
		for r in rows:
			plan[r]=whens[left%3]
			left=left/3
		if fit.call(plan): fits.append(plan)
	var wrong: int=0
	for plan in fits:
		for r in rows:
			for w in whens:
				var other: Dictionary=plan.duplicate()
				other[r]=w
				if fit.call(other)!=good.call(other): wrong+=1
	check(wrong==0 and fits.size()==7,"QU8 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	if fits.is_empty(): return
	check(fits.any(func(x): return x.jig!="no") and fits.any(func(x): return x.course!="no"),"QU8 s4: there is a way with the frame and one without")
	for w in whens:
		var same: Dictionary={}
		for r in rows: same[r]=w
		check(not good.call(same),"QU8 s4: %s for everything is no plan" % w)
	check(not judge(m,"s4",filled.call(fits[0]).merged({"jig.say":"Rita"},true))["crit.say"],"QU8 s4: a name alone is no plan")
	slips(m,"s4",filled.call(fits[0]))
	# s5: 20,000 cans, 2 of 100 leak, nine in ten go out untested; $45 outside against $20 inside, and the first complaint after three months.
	var out: float=20000*0.02*0.9
	var options: Array=Module.scenario(m,"s5").task.options
	check(near(out,360) and near(out*(45-20),9000) and options[0].why.en.contains("$9,000 a month"),"QU8 s5: cutting the test costs more than it saves")
	check(near(6000+out*20,13200) and near(out*3,1080) and near(out*3*45,48600) and options[1].why.en.contains("$13,200 a month less") and options[1].why.en.contains("1,080 leaking cans are out, and they will cost $48,600"),"QU8 s5: the trial looks like a saving")
	check(near(20000*0.005*0.9*25,2250) and near(6000/25.0/18000*100,1.3,0.04) and options[2].why.en.contains("costs $2,250 a month outside and saves $6,000"),"QU8 s5: from about 1.3 of 100 on, less testing pays")
	# f1: every amount again from the note.
	var hour: float=18.0
	var amounts: Dictionary={"cards":5*hour,"taste":26*15/60.0*hour,"tray":24*2.5,"again":2*hour,"steaks":14*(8+3),"party":30*(40-18),"fridge":30*2*4/60.0*hour,"flowers":4*35}
	var tail: Dictionary=right_cells(m,"f1")
	check(m.follow_up_case.sheet[0].en.contains("costs $18"),"QU8 f1: the hour on the sheet")
	for id in amounts: check(near(tail[id+".cost"],amounts[id]),"QU8 f1 %s: the amount follows from the note" % id)
	all_slips_named(m)
	finish(m,file,p,{"s4":filled.call(fits[0])})

func tr2() -> void:
	var file:="tr2-job-instruction.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# s1: a key point has a reason, a step or a sentence left out has none.
	var said: Dictionary=right_cells(m,"s1")
	for row in Module.register_spec(m,"s1").rows: check((said[row.id+".kind"]=="key")==(said[row.id+".because"]!="none"),"TR2 s1 %s: a key point, and only a key point, has a reason" % row.id)
	# s2: what is known about each person, by the rule on the sheet, from the table as printed.
	var s2: Dictionary=Module.scenario(m,"s2")
	check(s2.sheet[0].en.contains("at least 9 of 10") and s2.sheet[0].en.contains("all 5 key points"),"TR2 s2: the sheet gives the rule")
	var known: Dictionary=right_cells(m,"s2")
	for row in s2.tables[0].rows:
		var who: String=str(row[0]).to_lower()
		var truth: String="none" if row[2] is String else ("can" if row[2]>=9 and row[3]==5 else "part")
		check(known[who+".sign"]==truth,"TR2 s2 %s: %s by the figures" % [who,truth])
		check((known[who+".next"]=="alone")==(truth=="can") and (known[who+".next"]=="do")==(truth=="none"),"TR2 s2 %s: the next step fits" % who)
	# s3 published. Baddeley and Longman 1978, table 1: 34.9, 42.6, 43.2 and 49.7 hours with 1, 2, 2 and 4 hours a day.
	var s3: Dictionary=Module.scenario(m,"s3")
	var schedules: Array=s3.tables[0].rows
	check(schedules.map(func(r): return [int(r[1]),float(r[2])])==[[1,34.9],[2,42.6],[2,43.2],[4,49.7]],"TR2 published: hours until the keyboard was learned")
	var want: Dictionary=Walk.right(s3)
	var days: Array=schedules.map(func(r): return ceili(float(r[2])/float(r[1])))
	check(days==[35,22,22,13] and want.slow==days[0] and want.fast==days[3],"TR2 s3: working days for each schedule")
	var in_time: float=INF
	for i in 4:
		if days[i]<=25: in_time=minf(in_time,float(schedules[i][2]))
	check(near(want.extra,49.7-34.9) and near(want.cheap,in_time) and near(want.trainer,18/6.0*(49.7-in_time)) and want.rounds==ceili(14/4.0),"TR2 s3: extra hours, the cheapest schedule in time, trainer hours and rounds")
	# s4: which of the 16384 timetables fit is worked out here from the sheet. The game judges each fitting one and every one a change away.
	var crew: Array=["lars","kim","noa","gil","zoe","yan","tess"]
	var hours: Array=[3,6,6,6,4,4,4]
	var times: Array=["a","b","c","no"]
	for i in crew.size():
		var row: Dictionary=Module.register_spec(m,"s4").rows[i]
		check(row.id==crew[i] and row.label.en.contains("%d hours" % hours[i]),"TR2 s4 %s: the row shows the hours" % crew[i])
	var fit:=func(plan: Array) -> bool:
		if "c" in plan or plan[1]=="a" or plan[6]!="no" or plan[0]!="a": return false
		if plan[2]!="a" and plan[3]!="a": return false
		if plan.slice(0,4).count("no")>1 or plan.slice(4,6).count("no")>1: return false
		for half in ["a","b"]:
			var spent: int=0
			for i in crew.size():
				if plan[i]==half: spent+=hours[i]
			if spent>10: return false
		return true
	var filled:=func(plan: Array) -> Dictionary:
		var cells: Dictionary={}
		for i in crew.size():
			cells[crew[i]+".when"]=plan[i]
			cells[crew[i]+".say"]="Show me what you know already"
		return cells
	var goals: Array=["early","late","three","print","first","second","gap","friday","say"]
	var fits: Array=[]
	for n in 16384:
		var plan: Array=[]
		var left: int=n
		for i in crew.size():
			plan.append(times[left%4])
			left=left/4
		if fit.call(plan): fits.append(plan)
	var wrong: int=0
	for plan in fits:
		for i in crew.size():
			for time in times:
				var other: Array=plan.duplicate()
				other[i]=time
				var marked: Dictionary=judge(m,"s4",filled.call(other))
				if fit.call(other)!=goals.all(func(c): return marked["crit."+c]): wrong+=1
	check(wrong==0 and fits.size()==8,"TR2 s4: %d timetables fit, %d judged differently" % [fits.size(),wrong])
	for time in times: check(not goals.all(func(c): return judge(m,"s4",filled.call([time,time,time,time,time,time,time]))["crit."+c]),"TR2 s4: %s for everybody is no timetable" % time)
	check(not judge(m,"s4",filled.call(fits[0]).merged({"gil.say":"Later"},true))["crit.say"],"TR2 s4: a single word is not enough")
	# f1: only those who do it without help and know every reason are left alone, and only they are visited now and then.
	var tail: Dictionary=right_cells(m,"f1")
	for row in Module.register_spec(m,"f1").rows:
		var able: bool=row.label.en.contains("every reason")
		check((tail[row.id+".next"]=="alone")==able and (tail[row.id+".check"]!="stay")==able,"TR2 f1 %s: alone only with every reason" % row.id)
	for sid in ["s1","s2","f1"]: slips(m,sid)
	all_slips_named(m)
	finish(m,file,p,{"s4":filled.call(fits[0])})
