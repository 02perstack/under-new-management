extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules: DA14 (figures you can believe) and SA13 (safety culture and just culture), ACC-5877 to ACC-5878.
## Every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	da14()
	sa13()
	if failures.is_empty(): print("PASS: data and culture modules %d checks: ACC-5877 ACC-5878" % checks)
	quit(0 if failures.is_empty() else 1)

func near(a: float, b: float, by: float=0.001) -> bool: return absf(a-b)<=by

func da14() -> void:
	var file:="da14-kpi-design.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var sheet:=func(sid: String) -> Array: return Module.scenario(m,sid).tables[0].rows
	# A cell as the spreadsheet reads it, and as minutes: "1.5 h" is 1.5 for the one and 90 for the other.
	var as_typed:=func(x) -> float: return float(x) if not x is Dictionary else (0.0 if x.en=="(empty)" else x.en.get_slice(" ",0).to_float())
	var minute:=func(t: String) -> int: return t.get_slice(":",0).to_int()*60+t.get_slice(":",1).to_int()
	# s1: the log again, by clock times. Only lorry K stayed past midnight.
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var log: Array=sheet.call("s1")
	var seen: Dictionary={}
	var typed: float=0
	for line in log:
		typed+=as_typed.call(line[4])
		seen["%s %s" % [line[1],line[2]]]=line
	var known: Array=[]
	for line in seen.values():
		if line[3] is Dictionary: continue
		var took: int=minute.call(line[3])-minute.call(line[2])+(1440 if line[1]=="K" else 0)
		if took>0: known.append(took)
	var all: int=known.reduce(func(a,b): return a+b,0)
	check(near(want.raw,typed/log.size()) and near(want.raw,30),"DA14 s1: the raw average is 30")
	check(want.visits==seen.size() and want.usable==known.size() and seen.size()==12 and known.size()==10,"DA14 s1: 12 visits, 10 with a time")
	check(near(want.clean,all/10.0) and near(want.share,100.0*known.filter(func(t): return t<=60).size()/known.size()),"DA14 s1: 65 minutes on average, 60% within 60")
	check(near(want.quick,(all+2*known.min())/12.0,0.05) and want.quick>60,"DA14 s1: the two gaps cannot save the goal")
	check(want.phoenix==86-59,"DA14 published: 86% claimed, about 59% in the auditors' sample")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: both figures of every word, from the numbers in the table.
	var two: Dictionary=right_cells(m,"s2")
	var hot: Array=[204,208,231,226,207,205,206,209]
	var both: Dictionary={"dock":[minute.call("09:50")-minute.call("08:00"),minute.call("09:35")-minute.call("08:50")],"scrap":[100*40/500.0,100*10/500.0],"stock":[52,4*9+2],"oven":[hot.max(),maxi(hot[0],hot[-1])],"tidy":[100*18/20.0,100*11/20.0],"orders":[100*12/20.0,100*90/100.0],"visits":[31-2,31]}
	check(sheet.call("s2")[3][2].en.contains(", ".join(hot.map(func(x): return str(x)))),"DA14 s2: the oven readings stand in the table")
	for id in both:
		check(near(two[id+".ana"],both[id][0]) and near(two[id+".luis"],both[id][1]),"DA14 s2 %s: both figures" % id)
		check(two[id+".use"]!="mean" and two[id+".use"]!="both","DA14 s2 %s: one of the two answers the question" % id)
	# s3: a figure that needs no second one is the only one that really got better.
	var met: Dictionary=right_cells(m,"s3")
	for row in Module.register_spec(m,"s3").rows:
		check((met[row.id+".how"]=="better")==(met[row.id+".watch"]=="have") and not met[row.id+".watch"] in ["more","raise"],"DA14 s3 %s: cause and second figure belong together" % row.id)
	# s4: all 625 sets are judged from the table of options.
	var rows: Array=["time","right","safe","cost"]
	var picks: Array=["none","a","b","c","d"]
	var option: Dictionary={}
	var printed: Array=sheet.call("s4")
	for i in printed.size():
		var letter: String=printed[i][1].en.left(1).to_lower()
		check(letter==picks[i%4+1],"DA14 s4: the options stand in order")
		option[rows[floori(i/4.0)]+letter]=[int(printed[i][2]),int(printed[i][3].en=="the result"),printed[i][4].en.get_slice(":",0).to_int()]
	var fits: Array=[]
	var wrong: int=0
	for n in 625:
		var cells: Dictionary={}
		var sum: Array=[0,0,0]
		var left: int=n
		for row in rows:
			var pick: String=picks[left%5]
			cells[row+".do"]=pick
			cells[row+".def"]="Every visit once, gate to gate, by the gate clerk, daily, gate book"
			for k in 3: sum[k]+=option.get(row+pick,[0,0,0])[k]
			left=floori(left/5.0)
		var good: bool=sum[0]<=100 and sum[1]>=3 and sum[2]<=2 and ["right","safe"].all(func(r): return option.get(r+cells[r+".do"],[0,0,0])[1]==1)
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["result","must","time","cuts","def"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==13,"DA14 s4: %d sets fit, %d judged differently" % [fits.size(),wrong])
	check(fits.any(func(c): return rows.all(func(r): return c[r+".do"]!="none")),"DA14 s4: all four questions can have a figure")
	for pick in picks: check(not fits.any(func(c): return rows.all(func(r): return c[r+".do"]==pick)),"DA14 s4: %s everywhere is no set" % pick)
	check(not judge(m,"s4",fits[0].merged({"safe.def":"Accidents"},true))["crit.def"],"DA14 s4: one word is no definition")
	# s5: five months of 72% on average, then 25 points more.
	var months: Array=sheet.call("s5").map(func(r): return r[1].en.to_int())
	check(months.slice(0,5).reduce(func(a,b): return a+b)==5*72 and months[5]-72==25,"DA14 s5: 72% and then 97%")
	# f1: the fair figures.
	var bus: Dictionary=right_cells(m,"f1")
	var fair: Dictionary={"trips":100*304/400.0,"letters":48-12,"wash":(24+22+30+20)/4.0,"faults":(18+27)/9.0,"stops":100*(180-60)/200.0,"happy":100*(90+30)/200.0,"fuel":1800/50.0}
	for id in fair: check(near(bus[id+".fair"],fair[id]),"DA14 f1 %s: the fair figure" % id)
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func sa13() -> void:
	var file:="sa13-just-culture.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# "160,000", "$2,400" and "+6" as numbers. The signs go first, then to_int().
	var plain:=func(text: String) -> int: return text.replace(",","").replace("$","").replace("+","").to_int()
	var per:=func(count: float, hours: float) -> float: return 10000*count/hours
	# s1: every figure again from the table of two years. Lipscomb's survey, as printed: 592 of 1,020 are 58%.
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var years: Array=Module.scenario(m,"s1").tables[0].rows
	var last: Array=years.map(func(r): return plain.call(r[1].en))
	var newer: Array=years.map(func(r): return plain.call(r[2].en))
	check(near(want.before,per.call(last[1],last[0])) and near(want.now,per.call(newer[1],newer[0])) and near(want.drop,100*(want.before-want.now)/want.before),"SA13 s1: 6 and 3 reports per 10,000 hours, half")
	check(near(want.injury,per.call(newer[2],newer[0])) and near(want.injury,per.call(last[2],last[0])),"SA13 s1: for each hour as many are injured as last year")
	check(near(want.told,100.0*newer[4]/newer[3]) and near(want.silent,float(last[4])/last[3]*newer[3]-newer[4]),"SA13 s1: 35% told, 18 reports are missing")
	check(near(100.0*(last[1]-newer[1])/last[1],62.5) and Module.scenario(m,"s1").brief.en.contains("62.5%"),"SA13 s1: the poster leaves out the hours")
	check(roundi(100*592/1020.0)==58 and want.carp==58,"SA13 published: 58% of the carpenters")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: the deciding fact leads to one kind, whatever the damage was.
	var told: Dictionary=right_cells(m,"s2")
	var leads: Dictionary={"meant":"slip","others":"habit","unseen":"habit","knew":"reckless","noway":"rule","missing":"open"}
	for row in Module.register_spec(m,"s2").rows: check(leads.get(told[row.id+".fact"],"")==told[row.id+".kind"],"SA13 s2 %s: fact and kind belong together" % row.id)
	check(told["oil.kind"]==told["number.kind"] and told["belt.kind"]==told["vest.kind"],"SA13 s2: same act, same answer, with or without damage or rank")
	for sid in ["s2","f1"]:
		var done: Dictionary=right_cells(m,sid)
		for row in Module.register_spec(m,sid).rows:
			check(not done[row.id+".fix"] in ["none","remind"] and (done[row.id+".kind"]=="open")==(done[row.id+".fix"]=="facts"),"SA13 %s %s: the work changes too, once the facts are known" % [sid,row.id])
	# s3: rate and reading from the printed table, by the rule on the sheet.
	var halls: Dictionary=right_cells(m,"s3")
	var printed: Array=Module.scenario(m,"s3").tables[0].rows
	var spec_rows: Array=Module.register_spec(m,"s3").rows
	for i in printed.size():
		var id: String=spec_rows[i].id
		check(printed[i][0].en==spec_rows[i].label.en,"SA13 s3: the rows stand in order")
		var hours: int=plain.call(printed[i][1].en.get_slice(" in ",1).get_slice(" ",0))
		var now: float=per.call(printed[i][1].en.get_slice(" ",0).to_int(),hours)
		check(near(halls[id+".rate"],now),"SA13 s3 %s: rate" % id)
		var aid: Array=[printed[i][3].en.get_slice(",",0).to_int(),printed[i][3].en.get_slice("now ",1).to_int()]
		var trust: int=printed[i][4].en.get_slice("now ",1).to_int()-printed[i][4].en.get_slice("%",0).to_int()
		var read: String="more"
		if hours<5000: read="few"
		elif absi(trust)>=10: read="up" if trust>0 else "down"
		elif near(now,float(printed[i][2])): read="same"
		elif now<float(printed[i][2]) and aid[1]<aid[0]: read="less"
		check(halls[id+".read"]==read,"SA13 s3 %s: read as %s" % [id,read])
	# s4: all 1024 plans are judged from the table of options.
	var rows: Array=["bonus","rule","way","answer","talk"]
	var picks: Array=["a","b","c","d"]
	var quiet: Array=["bonusa","bonusb","ruled","talkd"] # somebody who speaks loses money or face
	var option: Dictionary={}
	var offers: Array=Module.scenario(m,"s4").tables[0].rows
	for i in offers.size():
		var letter: String=offers[i][1].en.left(1).to_lower()
		check(letter==picks[i%4],"SA13 s4: the options stand in order")
		option[rows[floori(i/4.0)]+letter]=[plain.call(offers[i][2].en),plain.call(offers[i][3].en),plain.call(offers[i][4].en)]
	var fits: Array=[]
	var wrong: int=0
	for n in 1024:
		var cells: Dictionary={}
		var sum: Array=[0,0,0]
		var left: int=n
		var silent: bool=false
		for row in rows:
			var pick: String=picks[left%4]
			cells[row+".do"]=pick
			cells[row+".see"]="Ana, by 1 May: first-aid visits and survey"
			for k in 3: sum[k]+=option[row+pick][k]
			silent=silent or row+pick in quiet
			left=floori(left/4.0)
		var good: bool=12+sum[0]>=30 and sum[1]>=30 and sum[2]<=6000 and not silent and cells["rule.do"]!="a"
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["more","answered","money","silence","promise","see"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==10,"SA13 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for pick in picks: check(not fits.any(func(c): return rows.all(func(r): return c[r+".do"]==pick)),"SA13 s4: %s everywhere is no plan" % pick)
	if fits.is_empty(): return
	check(not judge(m,"s4",fits[0].merged({"talk.see":"Will be done"},true))["crit.see"],"SA13 s4: three words are no follow-up")
	# f1: the rate again from the words of each depot.
	var bus: Dictionary=right_cells(m,"f1")
	var depots: Array=m.follow_up_case.tables[0].rows
	for i in depots.size():
		var id: String=Module.register_spec(m,"f1").rows[i].id
		check(near(bus[id+".rate"],per.call(depots[i][1].en.get_slice(" ",0).to_int(),plain.call(depots[i][1].en.get_slice(" in ",1).get_slice(" ",0)))),"SA13 f1 %s: rate" % id)
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})
