extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules MA15 (root cause analysis), PE6 (skills matrix) and QU13 (faulty goods and corrective action), ACC-5869 to ACC-5871.
## Every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	ma15()
	pe6()
	qu13()
	if failures.is_empty(): print("PASS: problem and skill modules %d checks: ACC-5869 ACC-5870 ACC-5871" % checks)
	quit(0 if failures.is_empty() else 1)

func near(a: float, b: float, by: float=0.001) -> bool: return absf(a-b)<=by

func ma15() -> void:
	var file:="ma15-root-cause-analysis.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# NIST/SEMATECH 8.4.5.1, as printed: no failure in 800 hours, factor 0.3338, so 267 hours at 95%. One third is the same rule.
	check(roundi(800*0.3338)==267 and roundi(800/3.0)==267 and near(-log(0.05),3.0,0.01),"MA15 published: 800 hours without a failure give 267")
	# s1: every figure again from the log and the sheet.
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var sheet: String=" ".join(Module.scenario(m,"s1").sheet.map(func(line): return line.en))
	for part in ["for 4 hours","costs $300","cost $160","for 2 hours each","at $35 an hour","three usual intervals"]: check(sheet.contains(part),"MA15 s1: the sheet says "+part)
	var same: Array=Module.scenario(m,"s1").tables[0].rows.filter(func(r): return r[1].en.contains("bearing changed"))
	var usual: float=float(same.back()[0])/same.size()
	var once: float=4*300+160+2*2*35
	check(want.times==same.size() and near(want.usual,usual) and near(want.once,once),"MA15 s1: six failures, 30 days apart, $1,500 each")
	check(near(want.year,300/usual*once) and near(want.quiet,3*usual) and want.nist==267,"MA15 s1: $15,000 a year and 90 days to watch")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: what stands in the bracket decides what the answer is based on.
	var step: Dictionary=right_cells(m,"s2")
	for row in Module.register_spec(m,"s2").rows:
		var note: String=row.label.en.get_slice("(",1)
		var base: String="nothing" if note.begins_with("Nobody") else ("said" if note.contains("heard") else "seen")
		check(step[row.id+".base"]==base,"MA15 s2 %s: based on %s" % [row.id,base])
		check(base=="seen" or step[row.id+".flaw"]!="none","MA15 s2 %s: an unchecked step never holds" % row.id)
	# s3: an idea is open exactly when no fact decides it, and at least two causes stay.
	var idea: Dictionary=right_cells(m,"s3")
	var stay: int=0
	for row in Module.register_spec(m,"s3").rows:
		check((idea[row.id+".state"]=="open")==(idea[row.id+".fact"]=="no"),"MA15 s3 %s: open without a fact" % row.id)
		if idea[row.id+".state"]=="for": stay+=1
	check(stay==3 and Module.scenario(m,"s3").tables[0].rows.size()==6,"MA15 s3: three ideas stay, six facts")
	# s4: all 3125 plans are judged from the prices in the table.
	var rows: Array=["bearing","seal","basket","full","notice"]
	var picks: Array=["none","talk","once","good","watch"]
	var price: Dictionary={"bearing":[0,20,160,900,250],"seal":[0,20,90,700,250],"basket":[0,20,30,1500,250],"full":[0,20,40,1100,400],"notice":[0,20,60,600,150]}
	var printed: Array=Module.scenario(m,"s4").tables[0].rows
	for i in rows.size():
		for k in 3: check(printed[i][k+1].en.ends_with(": %d" % price[rows[i]][k+2]),"MA15 s4: the table shows the price of %s, %s" % [rows[i],picks[k+2]])
	var fits: Array=[]
	var wrong: int=0
	for n in 3125:
		var cells: Dictionary={}
		var spent: int=0
		var left: int=n
		for row in rows:
			cells[row+".do"]=picks[left%5]
			cells[row+".see"]="No new groove in the seal after 30 days"
			spent+=price[row][left%5]
			left=left/5
		var good: bool=spent<=1500 and ["bearing","seal","basket"].all(func(r): return cells[r+".do"] in ["once","good"]) and cells["full.do"] in ["good","watch"] and cells["notice.do"] in ["talk","good","watch"]
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["run","chips","stay","notice","money","see"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==7,"MA15 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for pick in picks: check(not fits.any(func(c): return rows.all(func(r): return c[r+".do"]==pick)),"MA15 s4: %s everywhere is no plan" % pick)
	check(not judge(m,"s4",fits[0].merged({"full.see":"It works"},true))["crit.see"],"MA15 s4: two words are no sign")
	# s5: 40 days less 14 of holiday are 26, fewer than the usual 30, and 64 are left until 90.
	var options: Array=Module.scenario(m,"s5").task.options
	var by_id:=func(id: String) -> Dictionary: return options.filter(func(o): return o.id==id)[0]
	check(40-14<usual and by_id.call("look").why.en.contains("only %d days" % (40-14)) and by_id.call("wait").why.en.contains("for %d days" % (int(want.quiet)-(40-14))),"MA15 s5: 26 running days, 64 to go")
	# f1: the waiting time again from the words of each row.
	var hotel: Dictionary=right_cells(m,"f1")
	for row in Module.register_spec(m,"f1").rows:
		var said: String=row.label.en.get_slice(": ",1)
		var times: int=said.get_slice(" times",0).to_int()
		var span: int=said.get_slice(" in ",1).get_slice(" ",0).to_int()
		check(hotel[row.id+".wait"]*times==3*span,"MA15 f1 %s: three usual intervals" % row.id)
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func pe6() -> void:
	var file:="pe6-skills-matrix.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Psychological Bulletin 151(6), as printed in the abstract: half the gain is lost after about 6.5 months (accuracy) and 13 months (speed), 457 reports.
	for part in ["457 reports","6.5 months for accuracy","13 months for speed"]: check(m.disagreements[2].en.contains(part),"PE6 published: "+part)
	# s1: a level is given exactly when somebody who may judge it was there.
	var shown: Dictionary=right_cells(m,"s1")
	for row in Module.register_spec(m,"s1").rows:
		var text: String=row.label.en
		var judged: bool=text.contains("level 3") or text.contains("signed off")
		check((shown[row.id+".proof"]=="seen")==judged and (shown[row.id+".level"]!="none")==judged,"PE6 s1 %s: a level only for what was seen" % row.id)
	# s2: every count again from the matrix on the page. Dev has not cleaned for eleven months; Ben and Carla are away on Friday.
	var table: Dictionary=Module.scenario(m,"s2").tables[0]
	var crew: Array=table.columns.slice(1).map(func(c): return c.en)
	var read: Dictionary=right_cells(m,"s2")
	var tasks: Array=Module.register_spec(m,"s2").rows
	for i in tasks.size():
		var row: Array=table.rows[i]
		var id: String=tasks[i].id
		check(row[0].en==tasks[i].label.en,"PE6 s2 %s: the matrix and the questions are in the same order" % id)
		var count: int=0
		var friday: int=0
		var teachers: int=0
		for j in crew.size():
			var mark: int=str(row[j+1]).to_int()
			if mark<2 or (id=="clean" and crew[j]=="Dev"): continue
			count+=1
			if mark==3: teachers+=1
			if not crew[j] in ["Ben","Carla"]: friday+=1
		var gap: String="date" if id=="truck" else "fade" if id=="clean" else "one" if count==1 else "teach" if teachers==0 else "none"
		check(read[id+".can"]==count and read[id+".left"]==friday and read[id+".gap"]==gap,"PE6 s2 %s: %d count, %d on Friday, %s" % [id,count,friday,gap])
	# s3: each person is away on 10% of 200 days. Every pattern of who is there is added up one by one.
	var fewer:=func(people: int, wanted: int) -> float:
		var sum: float=0.0
		for pattern in 1<<people:
			var here: int=0
			var chance: float=1.0
			for i in people:
				var there: bool=(pattern>>i)&1==1
				chance*=0.9 if there else 0.1
				if there: here+=1
			if here<wanted: sum+=chance
		return sum
	var want: Dictionary=Walk.right(Module.scenario(m,"s3"))
	check(near(want.one,200*fewer.call(1,1)) and near(want.two,200*fewer.call(2,1)) and near(want.pair,100*fewer.call(3,2)),"PE6 s3: 20 days, 2 days and 2.8%")
	check(200*fewer.call(int(want.goal),1)<1 and 200*fewer.call(int(want.goal)-1,1)>=1,"PE6 s3: three people for less than one day a year")
	check(fewer.call(int(want.need),2)<=0.01 and fewer.call(int(want.need)-1,2)>0.01 and near(100*fewer.call(4,2),0.37),"PE6 s3: four people for the oven")
	check(want.same==10 and Module.scenario(m,"s3").task.items[5].label.en.contains("same 10 days"),"PE6 s3: the days off that two people share")
	# f1: 125 days, each person away on 20% of them. The gap follows from the words on the card.
	var pool: Dictionary=right_cells(m,"f1")
	for row in Module.register_spec(m,"f1").rows:
		var text: String=row.label.en
		var n: int=int(pool[row.id+".can"])
		var gap: String="date" if text.contains("runs out") else "fade" if text.contains("months ago") else "teach" if text.contains("ever taught") else "one" if n==1 else "none"
		check(near(pool[row.id+".days"],125*pow(0.2,n)) and pool[row.id+".gap"]==gap,"PE6 f1 %s: %d count, %s" % [row.id,n,gap])
	for sid in ["s1","s2","f1"]: slips(m,sid)
	# s4: which of the 15625 plans fit is worked out here from the sheet. The game judges each fitting plan and every plan one change away.
	var who: Array=["ana","ben","carla","dev","eva","felix"]
	var learn: Array=["none","mix","teach","truck","clean"]
	var able: Array=["carla.mix","dev.truck","ana.clean","felix.clean"]
	var hours:=func(name: String, what: String) -> int:
		if what=="none": return 0
		if name+"."+what in able: return 4
		return {"eva.mix":16,"ana.teach":8,"eva.teach":8,"ben.truck":6,"dev.clean":4}.get(name+"."+what,{"mix":24,"teach":30,"truck":30,"clean":20}[what])
	var fit:=func(plan: Array) -> bool:
		var sum: int=0
		for i in who.size():
			if who[i]+"."+plan[i] in able: return false
			sum+=hours.call(who[i],plan[i])
		return sum<=40 and plan[2]=="none" and plan[5]!="mix" and "mix" in plan and "teach" in plan and "truck" in plan
	var filled:=func(plan: Array) -> Dictionary:
		var cells: Dictionary={}
		for i in who.size():
			cells[who[i]+".do"]=plan[i]
			cells[who[i]+".say"]="What would you like to learn next?"
		return cells
	var goals: Array=["mix","teach","truck","hours","gain","asked","say"]
	var fits: Array=[]
	for n in 15625:
		var plan: Array=[]
		var left: int=n
		for i in who.size():
			plan.append(learn[left%5])
			left=left/5
		if fit.call(plan): fits.append(plan)
	var wrong: int=0
	for plan in fits:
		for i in who.size():
			for what in learn:
				var other: Array=plan.duplicate()
				other[i]=what
				var marked: Dictionary=judge(m,"s4",filled.call(other))
				if fit.call(other)!=goals.all(func(c): return marked["crit."+c]): wrong+=1
	check(wrong==0 and fits.size()==5,"PE6 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for what in learn: check(not goals.all(func(c): return judge(m,"s4",filled.call([what,what,what,what,what,what]))["crit."+c]),"PE6 s4: %s for everybody is no plan" % what)
	check(not judge(m,"s4",filled.call(fits[0]).merged({"carla.say":"Thanks"},true))["crit.say"],"PE6 s4: a single word is not enough")
	all_slips_named(m)
	finish(m,file,p,{"s4":filled.call(fits[0])})

func qu13() -> void:
	var file:="qu13-nonconformance-and-capa.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# FDA slides of 2014, as printed: a moulding process that rises from 5 to 10 percent rejected must be investigated.
	check(m.disagreements[3].en.contains("normally rejects 5%, and now it is 10%"),"QU13 published: the FDA example")
	# s1: every cost again from the printed table.
	var f: Array=Module.scenario(m,"s1").tables[0].rows.map(func(r): return float(r[1]))
	var lost: float=f[2]-f[3]
	var faulty: float=f[0]*f[1]/100.0
	var redo:=func(n: float) -> float: return n*(f[6]+f[7])*f[4]+n/20.0*lost
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(Module.scenario(m,"s1").sheet[1].en.begins_with("1 in 20"),"QU13 s1: the sheet gives the spoiled share")
	check(near(want.scrap,f[0]*lost) and near(want.work,f[0]*(f[6]+f[7])*f[4]) and near(want.redo,redo.call(f[0])),"QU13 s1: scrap and rework")
	check(near(want.sort,f[0]*f[5]*f[4]+redo.call(faulty)) and near(want.sort,467) and near(want.asis,f[0]*f[8]),"QU13 s1: sorting and the price cut")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: who has to agree follows from the decision, the value on the card and the order.
	var pile: Dictionary=right_cells(m,"s2")
	for row in Module.register_spec(m,"s2").rows:
		var text: String=row.label.en
		var what: String=pile[row.id+".what"]
		var who: String="shift"
		if what=="back": who="sign"
		elif what=="scrap": who="sign" if text.get_slice("$",1).get_slice(" ",0).replace(",","").to_int()>500 else "shift"
		elif what=="asis": who="cust" if text.contains("The order says") else "sign"
		check(pile[row.id+".who"]==who,"QU13 s2 %s: %s agrees" % [row.id,who])
		check((what=="back")==text.contains("bought"),"QU13 s2 %s: only bought goods go back" % row.id)
	# s3: the next step again from the table by the three rules of the sheet.
	var table: Array=Module.scenario(m,"s3").tables[0].rows
	var read: Dictionary=right_cells(m,"s3")
	var cases: Array=Module.register_spec(m,"s3").rows
	for i in cases.size():
		var t: Array=table[i]
		check(cases[i].label.en.begins_with(t[0].en+":"),"QU13 s3: table and register name the same case")
		var next: String="back"
		if t[1]<=t[2]: next="close"
		elif t[4]<4 or t[5]<1000: next="wait"
		elif t[3]<=t[2]: next="close"
		check(read[cases[i].id+".next"]==next,"QU13 s3 %s: %s by the rules" % [cases[i].id,next])
	# s4: which of the 262144 plans fit is worked out here from the hours and dollars on the buttons. The game judges each fitting plan and every plan one change away.
	var rows: Array=[]
	var hours: Dictionary={}
	var price: Dictionary={}
	for row in Module.register_spec(m,"s4").rows:
		var inside: String=row.label.en.get_slice("(",1)
		rows.append(str(row.id))
		hours[row.id]=inside.get_slice(" h",0).to_int()
		price[row.id]=inside.get_slice("$",1).get_slice(")",0).replace(",","").to_int()
	var whens: Array=["no","today","week","six"]
	var at: Dictionary={}
	for i in rows.size(): at[rows[i]]=i
	var fit:=func(plan: Array) -> bool:
		if plan[at.tag]!="today" or plan[at.store]!="today" or plan[at.count]!="six" or plan.count("six")!=1: return false
		if not plan[at.others] in ["today","week"] or not (plan[at.holder] in ["today","week"] or plan[at.away] in ["today","week"]): return false
		var today: int=0
		var week: int=0
		var money: int=0
		for i in rows.size():
			if plan[i]=="today": today+=hours[rows[i]]
			if plan[i] in ["today","week"]: week+=hours[rows[i]]
			if plan[i]!="no": money+=price[rows[i]]
		return today<=4 and week<=8 and money<=500
	var filled:=func(plan: Array) -> Dictionary:
		var cells: Dictionary={}
		for i in rows.size():
			cells[rows[i]+".when"]=plan[i]
			cells[rows[i]+".say"]="Ana does it, the card shows it"
		return cells
	var goals: Array=["goods","cause","elsewhere","effect","late","today","week","money","say"]
	var fits: Array=[]
	for n in 262144:
		var plan: Array=[]
		var left: int=n
		for i in rows.size():
			plan.append(whens[left%4])
			left=left/4
		if fit.call(plan): fits.append(plan)
	var wrong: int=0
	for plan in fits:
		for i in rows.size():
			for w in whens:
				var other: Array=plan.duplicate()
				other[i]=w
				var marked: Dictionary=judge(m,"s4",filled.call(other))
				if fit.call(other)!=goals.all(func(c): return marked["crit."+c]): wrong+=1
	check(wrong==0 and fits.size()==13,"QU13 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for w in whens: check(not goals.all(func(c): return judge(m,"s4",filled.call(rows.map(func(_r): return w)))["crit."+c]),"QU13 s4: %s for everything is no plan" % w)
	check(not judge(m,"s4",filled.call(fits[0]).merged({"tag.say":"Ana"},true))["crit.say"],"QU13 s4: a name alone is no record")
	# s5: twice in 52 weeks is once in 26, so six quiet weeks were likely anyway; the camera costs twelve faults of about $500.
	var options: Array=Module.scenario(m,"s5").task.options
	check(52/2==26 and 6/26.0<0.25 and options[0].why.en.contains("once in 26 weeks") and 6000/500==12 and options[3].why.en.contains("twelve"),"QU13 s5: the rare fault and the price of the camera")
	# f1: the costs again from the figures on each pile.
	var pay: Dictionary={"labels":80*(2+1)*0.5,"pages":30,"stamp":0,"discs":200*0.5,"mould":10*20,"cards":40*(1+1)*0.5}
	var piles: Dictionary=right_cells(m,"f1")
	for r in pay: check(near(piles[r+".cost"],pay[r]),"QU13 f1 %s: the cost" % r)
	all_slips_named(m)
	finish(m,file,p,{"s4":filled.call(fits[0])})
