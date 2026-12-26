extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules: QU4 (process FMEA), LE25 (Little's law) and DA16 (is and is not), ACC-5879 to ACC-5881.
## Every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	qu4()
	le25()
	da16()
	if failures.is_empty(): print("PASS: risk and flow modules %d checks: ACC-5879 ACC-5880 ACC-5881" % checks)
	quit(0 if failures.is_empty() else 1)

func near(a: float, b: float, by: float=0.001) -> bool: return absf(a-b)<=by

func qu4() -> void:
	var file:="qu4-process-fmea.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Published, Barsalou 2022, p. 62: 10 x 6 x 2 and 2 x 6 x 10 are both 120, 9 x 3 x 7 is 189. VHA guidebook, table 3: 4 x 4 = 16 is the top, action from 8.
	check(10*6*2==120 and 2*6*10==120 and 9*3*7==189,"QU4 published: two different risks with the same 120")
	check(m.disagreements[1].en.contains("10 x 6 x 2 and 2 x 6 x 10 both give 120") and m.disagreements[1].en.contains("8 of 16"),"QU4 published: the lesson prints both")
	for sid in ["s1","s2","f1"]: slips(m,sid)
	# s1: the score follows from what the card is.
	var sorted: Dictionary=right_cells(m,"s1")
	var counts_for: Dictionary={"mode":"none","effect":"sev","cause":"occ","stop":"occ","find":"det"}
	for row in Module.register_spec(m,"s1").rows: check(sorted[row.id+".score"]==counts_for[sorted[row.id+".kind"]],"QU4 s1 %s: the score fits the kind" % row.id)
	# s2 and f1: every score again from the printed counts, the printed tests and the printed scale.
	var plain:=func(x) -> String: return str(x.en) if x is Dictionary else str(x)
	var lowest:=func(x) -> int:
		var text: String=plain.call(x)
		return 0 if text.begins_with("fewer") else text.replace(",","").get_slice("-",0).get_slice(" ",0).to_int()
	var scored: Dictionary={}
	var share: Dictionary={} # found of 100, 0 when nobody knows or it is too late
	var rate: Dictionary={} # faulty of 10,000
	for sid in ["s2","f1"]:
		var s: Dictionary=Module.scenario(m,sid)
		var right: Dictionary=right_cells(m,sid)
		var lines: Array=Module.register_spec(m,sid).rows
		for i in lines.size():
			var id: String=lines[i].id
			var row: Array=s.tables[0].rows[i]
			check(lines[i].label.en.begins_with(row[0].en),"QU4 %s: table and register name the same failure" % sid)
			rate[id]=float(row[2])/20000.0*10000.0
			var test: String=row[3].en
			var found: float=test.get_slice("Test: ",1).get_slice(" of ",0).to_int()/40.0*100.0 if test.contains("Test: ") else -1.0
			share[id]=maxf(0.0,found)
			var o: int=0
			var d: int=10
			for step in s.tables[1].rows: # from score 10 down: the first line whose lower end is reached
				if o==0 and rate[id]>=lowest.call(step[2]): o=int(step[0])
			if found>=0:
				for step in s.tables[1].rows:
					if int(step[0]) in range(2,10) and found>=lowest.call(step[3]): d=int(step[0])
			check(right[id+".o"]==o and right[id+".d"]==d,"QU4 %s %s: occurrence %d and detection %d by the scale" % [sid,id,o,d])
			scored[id]=[int(right[id+".s"]),o,d]
	var times:=func(t: Array) -> int: return t[0]*t[1]*t[2]
	check(["hinge","book","bag","scratch","tray","strap"].map(func(r): return times.call(scored[r]))==[360,250,240,168,84,60],"QU4 s2: the gravest failure has the smallest product")
	check(["syrup","allergy","fridge","late","strong"].map(func(r): return times.call(scored[r]))==[288,270,210,96,60],"QU4 f1: again the gravest is at the bottom")
	# s3: every figure from the printed list.
	var s3: Dictionary=Module.scenario(m,"s3")
	var want: Dictionary=Walk.right(s3)
	var list: Array=s3.tables[0].rows
	for i in list.size():
		check(int(list[i][4])==times.call([int(list[i][1]),int(list[i][2]),int(list[i][3])]),"QU4 s3: product of line %d" % i)
		if i>0: check(list[i-1][4]>=list[i][4],"QU4 s3: sorted by the product")
	var handle: Array=list.filter(func(r): return r[0].en.begins_with("Handle"))[0]
	check(want.hidden==list.filter(func(r): return r[1]>=9 and r[4]<100).size() and want.place==1+list.filter(func(r): return r[1]>handle[1]).size(),"QU4 s3: hidden below 100, second by severity")
	check(want.swap==5*5*7 and want.swap>list[0][4] and near(23/40.0*100,57.5) and near(26/40.0*100,65),"QU4 s3: three pieces turn the order round")
	var possible: Dictionary={}
	for a in range(1,11):
		for b in range(1,11):
			for c in range(1,11): possible[a*b*c]=true
	var values: Array=possible.keys()
	values.sort()
	check(values.size()==120 and want.next==values[-2],"QU4 s3: 120 possible products, 900 below 1,000")
	check(near(want.eye,8*10*0.15) and near(want.paint,120*10*0.75) and near(want.times,want.paint/want.eye) and want.looks==15-5,"QU4 s3: what gets out")
	# s4: the money and the families from the printed tables, then every one of the 729 plans.
	var s4: Dictionary=Module.scenario(m,"s4")
	var rows: Array=Module.register_spec(m,"s4").rows.map(func(r): return str(r.id))
	var cost: Dictionary={}
	var out: Dictionary={}
	var price:=func(text: Dictionary) -> int: return text.en.get_slice("$",1).replace(",","").to_int()
	for i in rows.size():
		var id: String=rows[i]
		var row: Array=s4.tables[0].rows[i]
		check(int(row[1])==scored[id][0] and int(row[2])==times.call(scored[id]),"QU4 s4 %s: scores as in case 2" % id)
		cost[id]={"leave":0,"check":price.call(row[3]),"cause":price.call(row[4])}
		var gone: Array=s4.tables[1].rows[i]
		check(near(gone[1],rate[id]*(100-share[id])/100.0),"QU4 s4 %s: what gets out today" % id)
		out[id]={"leave":gone[1],"check":gone[2],"cause":gone[3]}
	var goals: Array=["severe","first","wait","money","say"]
	var ways: Array=["leave","check","cause"]
	var filled:=func(plan: Dictionary) -> Dictionary:
		var cells: Dictionary={}
		for r in rows:
			cells[r+".do"]=plan[r]
			cells[r+".say"]="Eva, by the end of March"
		return cells
	var good:=func(plan: Dictionary) -> bool:
		var marked: Dictionary=judge(m,"s4",filled.call(plan))
		return goals.all(func(c): return marked["crit."+c])
	var fits: Array=[]
	var wrong: int=0
	for n in 729:
		var plan: Dictionary={}
		var left: int=n
		for r in rows:
			plan[r]=ways[left%3]
			left=left/3
		var fit: bool=plan.strap=="cause" and plan.hinge=="cause" and out.book[plan.book]+out.bag[plan.bag]<=30 and rows.reduce(func(sum,r): return sum+cost[r][plan[r]],0)<=12000
		if fit: fits.append(plan)
		if fit!=good.call(plan): wrong+=1
	check(wrong==0 and fits.size()==8,"QU4 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for way in ways:
		var lazy: Dictionary={}
		for r in rows: lazy[r]=way
		check(not good.call(lazy),"QU4 s4: %s in every line is no plan" % way)
	# The list from the top, by the product, until the money is gone.
	var ranked: Array=rows.duplicate()
	ranked.sort_custom(func(a,b): return times.call(scored[a])>times.call(scored[b]))
	var spent: int=0
	var down: Dictionary={}
	for r in ranked:
		down[r]="cause" if spent+cost[r].cause<=12000 else "leave"
		spent+=cost[r][down[r]]
	check(down.strap=="leave" and not good.call(down),"QU4 s4: whoever follows the product forgets the strap")
	check(not judge(m,"s4",filled.call(fits[0]).merged({"tray.say":"Eva"},true))["crit.say"],"QU4 s4: a name alone is no plan")
	# s5: what 600 and 4,000 hinges would have shown with the old edge.
	var s5: Dictionary=Module.scenario(m,"s5")
	check(near(rate.hinge,15) and near(600*rate.hinge/10000.0,0.9) and near(4000*rate.hinge/10000.0,6) and near(pow(1-rate.hinge/10000.0,600),0.4,0.01),"QU4 s5: 0.9 and 6 expected, none in two of five counts")
	check(s5.brief.en.contains("9 x 4 x 10 = 360") and times.call(scored.hinge)==360 and 9*1*3==27,"QU4 s5: from 360 to 27")
	finish(m,file,p,{"s4":filled.call(fits[0])})

func le25() -> void:
	var file:="le25-littles-law.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Published. Little and Graves: 45,000 wafers at 1,000 a day are 45 days, 5 mothers a day for 2.5 days are 12.5, 160 bottles at 96 a year are 1.67 years.
	check(near(45000/1000.0,45) and near(5*2.5,12.5) and near(160/96.0,1.67,0.01) and m.scope.simplifications[0].en.contains("12.5 mothers"),"LE25 published: wafers, maternity ward and wine cellar")
	# Adan and Resing, table 5.1, worked out again with the Erlang B recursion (the script uses the sum for Erlang C).
	var wait:=func(c: int, busy: float) -> float: # average wait in work times
		var lost: float=1.0
		for k in range(1,c+1): lost=busy*c*lost/(k+busy*c*lost)
		return lost/(1.0-busy*(1.0-lost))/(c*(1.0-busy))
	var printed: Dictionary={1:9.00,2:4.26,5:1.53,10:0.67,20:0.28}
	for c in printed: check(near(wait.call(c,0.9),printed[c],0.006),"LE25 published: %d stations at 90%%" % c)
	check(m.disagreements[2].en.contains("9.00") and m.disagreements[2].en.contains("4.26 with two and 1.53 with five"),"LE25 published: the lesson prints the figures of Eindhoven")
	# MIT 2.854: Ls = rate / (speed - rate), Lq = rate squared / (speed x (speed - rate)), and the law links each to its own time.
	check(near(5.4/(6-5.4),wait.call(1,0.9)) and near(5.4*5.4/(6*(6-5.4)),5.4*wait.call(1,0.9)/6.0),"LE25 published: number in the system and in the queue")
	# s1: the log, minute by minute, and the four places.
	var s1: Dictionary=Module.scenario(m,"s1")
	var want: Dictionary=Walk.right(s1)
	var minute:=func(t: String) -> int: return t.get_slice(":",0).to_int()*60+t.get_slice(":",1).to_int()
	var times: Array=s1.tables[0].rows.map(func(r): return [minute.call(str(r[1])),minute.call(str(r[2]))])
	var average:=func(from: int, to: int) -> float:
		var sum: int=0
		for t in range(from,to): sum+=times.filter(func(o): return o[0]<=t and t<o[1]).size()
		return sum/float(to-from)
	var stay: float=times.reduce(func(sum,o): return sum+o[1]-o[0],0)/60.0/times.size()
	check(times.size()==8 and near(want.count,average.call(480,720)) and near(want.time,stay) and near(want.early,average.call(480,600)),"LE25 s1: number and time from the log")
	check(near(average.call(480,720),times.size()/4.0*stay),"LE25 s1: the law holds for the whole morning")
	var ready: Array=times.filter(func(o): return o[1]<=600)
	check(ready.size()==3 and near(ready.size()/2.0*ready.reduce(func(sum,o): return sum+o[1]-o[0],0)/60.0/ready.size(),2),"LE25 s1: with the finished orders alone it gives 2")
	var clipped: float=times.filter(func(o): return o[0]<600).reduce(func(sum,o): return sum+mini(o[1],600)-o[0],0)/60.0
	check(near(clipped/2.0,want.early),"LE25 s1: with all hours until 10:00 it is exact")
	var places: Array=s1.tables[1].rows
	check(places[0][1]==96 and places[0][2].en=="48 a day" and places[1][2].en=="3 an hour" and places[1][3].en=="90 minutes" and places[2][1]==15 and places[2][3].en=="2.5 working days" and places[3][2].en=="240 a week" and places[3][3].en=="10 working days","LE25 s1: the table gives the figures")
	check(near(want.assembly,96*16/48.0) and near(want.paint,3/60.0*90) and near(want.waiting,3/60.0*(90-40)) and near(want.repair,15/2.5) and near(want.promise,240*10/5.0),"LE25 s1: three directions")
	for sid in ["s2","f1"]: slips(m,sid)
	# s2: [what the card must say, time on the card, real time (INF: nobody knows yet, but longer)]
	var cards: Dictionary={
		"doors":["10 a day in and 10 out. “30 / 10",30/10.0,30/10.0],"start":["8 a day started since Monday morning, none finished",24/8.0,INF],
		"final":["12 a day come in, 9 go out. In four weeks the pile has gone from 20 to 80",50/12.0,80/9.0],"glass":["100 panes a day come in, 20 break",200/80.0,200/100.0],
		"special":["24 are special sizes, and 2 of them a day",60/20.0,24/2.0],"lorry":["40 in the hall / 20 a day",40/20.0,(40+30)/20.0],
		"glaze":["12 of the 24 belong to paint",24/12.0,(24-12)/12.0],"fix":["15 inside, 5 a day in and out",3.0,15/5.0],"goods":["30 of the 48 deliveries",2.0,12/(48/8.0)]}
	check(20+4*5*(12-9)==80,"LE25 s2: the pile grows by 3 a day for 20 days")
	var said: Dictionary=right_cells(m,"s2")
	for row in Module.register_spec(m,"s2").rows:
		var card: Array=cards[row.id]
		check(row.label.en.contains(card[0]),"LE25 s2 %s: the card gives the figures" % row.id)
		var truth: String="same" if near(card[1],card[2]) else ("longer" if card[2]>card[1] else "shorter")
		check(said[row.id+".truth"]==truth and (said[row.id+".flaw"]=="fits")==(truth=="same"),"LE25 s2 %s: %s by the figures" % [row.id,truth])
	# s3: every wait in the table, then the seven figures.
	var s3: Dictionary=Module.scenario(m,"s3")
	var table: Dictionary={}
	for row in s3.tables[0].rows:
		var busy: float=row[0]/100.0
		table[int(row[0])]=row
		check(near(row[1],wait.call(1,busy),0.005) and near(row[2],wait.call(1,busy)/2.0,0.005) and near(row[3],wait.call(3,busy),0.05 if row[0]==99 else 0.005),"LE25 s3: the table at %d%%" % row[0])
	want=Walk.right(s3)
	check(near(want.now,10*table[90][1]) and near(want.more,10*table[95][1]) and near(want.even,10*table[95][2]) and near(want.shared,10*table[90][3]),"LE25 s3: four waits from the table")
	check(near(want.queue,6*0.95*want.more/60.0) and near(want.busy,3*5.4*11/180.0*100),"LE25 s3: motors in the queue, and the busy share with 11 minutes")
	check(near(want.slow,11*table[99][3],0.01) and near(want.slow,11*wait.call(3,0.99),0.5) and want.slow/want.now>3.9 and want.slow/want.now<4.1,"LE25 s3: sharing with slower tests is four times worse")
	# s4: all 625 plans, from the two printed tables.
	var s4: Dictionary=Module.scenario(m,"s4")
	var rows: Array=Module.register_spec(m,"s4").rows.map(func(r): return str(r.id))
	var hows: Array=["leave","more","limit","small","hours"]
	var dollars:=func(t: Dictionary) -> int: return t.en.replace("$","").replace(",","").to_int()
	check(rows==["cut","join","paint","pack"] and s4.tables[0].rows.reduce(func(sum,r): return sum+r[1],0)==420 and near(420/40.0,10.5),"LE25 s4: 420 doors are 10.5 days today")
	var fits: Array=[]
	var wrong: int=0
	for n in 625:
		var cells: Dictionary={}
		var doors: float=0.0
		var cost: int=0
		var rate: float=40.0
		var left: int=n
		for i in 4:
			var pick: int=left%5
			left=left/5
			cells[rows[i]+".how"]=hows[pick]
			cells[rows[i]+".say"]="Count the doors here every Friday"
			doors+=s4.tables[0].rows[i][pick+1]
			if pick>=3: cost+=dollars.call(s4.tables[1].rows[i][pick-2])
			if pick==2: rate=minf(rate,s4.tables[1].rows[i][3])
		var ok: bool=doors/40.0<=7.5 and rate>=40 and cost<=1200
		var marked: Dictionary=judge(m,"s4",cells)
		if ok!=["days","rate","cost","say"].all(func(c): return marked["crit."+c]): wrong+=1
		if ok: fits.append(cells)
	check(wrong==0 and fits.size()==6,"LE25 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for how in hows: check(not fits.any(func(c): return rows.all(func(r): return c[r+".how"]==how)),"LE25 s4: %s everywhere is no plan" % how)
	check(fits.all(func(c): return c["join.how"]!="limit" and c["paint.how"]!="limit" and rows.all(func(r): return c[r+".how"]!="more")),"LE25 s4: no plan that fits shows a misconception")
	check(not judge(m,"s4",fits[0].merged({"cut.say":"Good"},true))["crit.say"],"LE25 s4: one word is no reason")
	# s5: 48 released, 42 come out.
	var options: Array=Module.scenario(m,"s5").task.options
	check((48-42)*20==120 and near((300+120)/42.0,10) and near(300/40.0,7.5) and options[0].why.en.contains("120 more after 20 working days"),"LE25 s5: 420 doors and 10 days")
	# f1: every figure again; the two scales with p squared / (1 - p squared).
	var pair:=func(busy: float) -> float: return busy*busy/(1.0-busy*busy)
	for row in m.follow_up_case.tables[0].rows: check(near(row[1],wait.call(1,row[0]/100.0),0.005) and near(row[2],pair.call(row[0]/100.0),0.005),"LE25 f1: the table at %d%%" % row[0])
	var figures: Dictionary={"yard":[45*60/30.0,90],"hall":[30*40/60.0,1200],"cattle":[8*60/2.0,90],"papers":[(11-6)*(20-12),16],"search":[20*60/10.0,150],"scale":[6*0.9/0.1,27],"one":[6*pair.call(0.9),54],"detour":[6.6*pair.call(0.99),28]}
	var tail: Dictionary=right_cells(m,"f1")
	for id in figures:
		var typed: Dictionary=tail.duplicate()
		typed[id+".fig"]=snappedf(figures[id][0],0.1)
		check(judge(m,"f1",typed)["ok."+id+".fig"],"LE25 f1 %s: the figure worked out again counts" % id)
		var claim: String="right" if near(figures[id][0],figures[id][1]) else ("more" if figures[id][0]>figures[id][1] else "less")
		check(tail[id+".claim"]==claim,"LE25 f1 %s: %s by the figures" % [id,claim])
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func da16() -> void:
	var file:="da16-is-is-not.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var pair:=func(text: Dictionary) -> Array: return [text.en.get_slice(" of ",0).to_int(),text.en.get_slice(" of ",1).replace(",","").to_int()] # "45 of 5,000"
	var plus:=func(a: Array, b: Array) -> Array: return [a[0]+b[0],a[1]+b[1]]
	var share:=func(x: Array) -> float: return 100.0*x[0]/x[1]
	# Published, University of Toronto, "Confounding variables and Simpson's paradox": six majors as [men, % admitted, women, % admitted].
	var berkeley: Dictionary={"A":[825,62,108,82],"B":[560,63,25,68],"C":[325,37,593,34],"D":[417,33,375,35],"E":[191,28,393,24],"F":[373,6,341,7]}
	var s2: Dictionary=Module.scenario(m,"s2")
	var want: Dictionary=Walk.right(s2)
	var men: int=0
	var women: int=0
	var spread: float=0.0
	var higher: int=0
	for row in s2.tables[2].rows:
		if row[0] is Dictionary: # the total
			check(row.slice(1).map(func(x): return int(x))==[2691,44,1835,30] and men==2691 and women==1835,"DA16 published: 2,691 men, 44%; 1,835 women, 30%")
			continue
		check(row.slice(1).map(func(x): return int(x))==berkeley[row[0]],"DA16 published: major %s as Toronto prints it" % row[0])
		men+=int(row[1])
		women+=int(row[3])
		spread+=row[1]*row[4]/100.0
		if row[4]>row[2]: higher+=1
	check(want.majors==higher and near(want.easy,100.0*(108+25)/women,0.5) and near(want.spread,100.0*spread/men,0.1),"DA16 s2: the three figures from Berkeley")
	check(100.0*(825+560)/men>50 and 100.0*(women-108-25)/women>90,"DA16 published: over half of the men chose A or B, over 90% of the women the other four")
	# Published, PHR 250 handout, tables 5 and 7: turkey 73 against 8, dressing 73 against 30, and with turkey 73 against 75.
	check(roundi(97/133.0*100)==73 and roundi(2/25.0*100)==8 and roundi(88/121.0*100)==73 and roundi(11/37.0*100)==30 and roundi(9/12.0*100)==75,"DA16 published: turkey and dressing")
	check(m.disagreements[3].en.contains("73 of 100") and m.disagreements[3].en.contains("65 points") and m.instructor.discussion[1].en.contains("75 without"),"DA16 published: the lesson prints those figures")
	# s2: the plant, from the first two tables.
	var made: Array=s2.tables[0].rows.map(func(r): return [int(r[2]),int(r[1])])
	check(near(want.one,share.call(made[0])) and near(want.four,share.call(made[3]),0.06) and near(want.five,100.0*(made[4][0]-1)/made[4][1]),"DA16 s2: machines 1, 4 and 5")
	var grain: Array=s2.tables[1].rows.map(func(r): return [pair.call(r[1]),pair.call(r[2])]) # new, old: machines 1 and 2, machines 3 and 4
	check(plus.call(grain[0][0],grain[1][0])==plus.call(made[0],made[1]) and plus.call(grain[0][1],grain[1][1])==plus.call(made[2],made[3]),"DA16 s2: both tables count the same clips")
	var all_new: float=share.call(plus.call(grain[0][0],grain[0][1]))
	var all_old: float=share.call(plus.call(grain[1][0],grain[1][1]))
	check(near(want.new,all_new) and near(want.old,share.call(grain[1][1])),"DA16 s2: new granulate in all, old one on machines 3 and 4")
	check(all_new>2*all_old and range(2).all(func(i): return share.call(grain[0][i])<share.call(grain[1][i])),"DA16 s2: the total turns round")
	for sid in ["s1","s3","f1"]: slips(m,sid)
	# s3: only machines 3 and 4 before 8:00 leave the usual rate; every verdict follows from the three answers beside it.
	var s3: Dictionary=Module.scenario(m,"s3")
	var hours: Array=s3.tables[0].rows.map(func(r): return r.slice(1).map(pair))
	for g in 2:
		var sum: Array=[0,0]
		for h in 3: sum=plus.call(sum,hours[g][h])
		check(sum==plus.call(made[2*g],made[2*g+1]),"DA16 s3: the hours add up to the clips of case 2")
		for h in 4: check(near(share.call(hours[g][h]),20.0 if g==1 and h==0 else 1.0),"DA16 s3: rate in row %d, column %d" % [g,h])
	var said: Dictionary=right_cells(m,"s3")
	for row in Module.register_spec(m,"s3").rows:
		var three: Array=["machine","hour","since"].map(func(c): return said["%s.%s" % [row.id,c]])
		check(said[row.id+".verdict"]==("out" if "no" in three else ("extra" if "if" in three else "all")),"DA16 s3 %s: the verdict follows from the facts" % row.id)
	# s4: every one of the 6561 plans from the prices on the lines. The game judges each fitting one and every one a single change away.
	var rows: Array=[]
	var price: Dictionary={}
	for row in Module.register_spec(m,"s4").rows:
		rows.append(str(row.id))
		price[row.id]=row.label.en.get_slice("($",1).to_int()
	var changes: Dictionary={"timer":1,"chill":1,"spray":1,"all":3}
	var whens: Array=["no","tue","wed"]
	var fit:=func(plan: Dictionary) -> bool:
		if plan.timer!="tue" and plan.moist!="tue": return false
		if (plan.chill=="no" and plan.temp=="no") or plan.spray=="no" or plan.lab!="no" or plan.more!="no": return false
		for day in ["tue","wed"]:
			if changes.keys().reduce(func(sum,r): return sum+(changes[r] if plan[r]==day else 0),0)>1: return false
		return rows.reduce(func(sum,r): return sum+(price[r] if plan[r]!="no" else 0),0)<=160
	var proof: Dictionary=right_cells(m,"s4")
	var filled:=func(plan: Dictionary) -> Dictionary:
		var cells: Dictionary=proof.duplicate()
		for r in rows:
			cells[r+".when"]=plan[r]
			cells[r+".say"]="The night crew does it, Rita reads the result"
		return cells
	var good:=func(plan: Dictionary) -> bool:
		var marked: Dictionary=judge(m,"s4",filled.call(plan))
		return ["first","chiller","mould","tue","wed","idle","cost","say"].all(func(c): return marked["crit."+c])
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
	check(wrong==0 and fits.size()==8,"DA16 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for w in whens:
		var same: Dictionary={}
		for r in rows: same[r]=w
		check(not good.call(same),"DA16 s4: %s for everything is no plan" % w)
	check(fits.all(func(x): return not (x.timer!="no" and x.moist!="no") and not (x.chill!="no" and x.temp!="no")),"DA16 s4: no plan takes a reading of something it changes")
	check(not judge(m,"s4",filled.call(fits[0]).merged({"spray.say":"Rita"},true))["crit.say"],"DA16 s4: a name alone is no plan")
	slips(m,"s4",filled.call(fits[0]))
	# s5: the figures on the sheet are those of case 2.
	var sheet: String=Module.scenario(m,"s5").sheet[2].en
	check(sheet.contains("%.1f of 100 clips crack with the new granulate and %.1f with the old" % [all_new,all_old]) and sheet.contains("0.9 against 1.0") and sheet.contains("3.3 against 3.8"),"DA16 s5: the sheet repeats case 2")
	# f1: both rates from the first table, the verdict from both tables.
	var party: Dictionary=right_cells(m,"f1")
	var printed: Array=m.follow_up_case.tables[0].rows
	var inside: Dictionary={}
	for row in m.follow_up_case.tables[1].rows: inside[row[0].en]=row.slice(1).map(pair)
	var dishes: Array=Module.register_spec(m,"f1").rows
	var typed: Dictionary=party.duplicate()
	for i in dishes.size():
		var id: String=dishes[i].id
		var a: Array=pair.call(printed[i][1])
		var b: Array=pair.call(printed[i][2])
		check(dishes[i].label.en==printed[i][0].en and a[0]+b[0]==44 and a[1]+b[1]==100,"DA16 f1 %s: 100 guests, 44 ill" % id)
		typed[id+".ate"]=snappedf(share.call(a),0.1)
		typed[id+".not"]=snappedf(share.call(b),0.1)
		var verdict: String="source"
		if mini(a[1],b[1])<10: verdict="few"
		elif absf(share.call(a)-share.call(b))<10: verdict="same"
		elif inside.has(printed[i][0].en):
			var x: Array=inside[printed[i][0].en]
			if near(share.call(x[0]),share.call(x[1])): verdict="along"
		if inside.has(printed[i][0].en):
			var x: Array=inside[printed[i][0].en]
			check(plus.call(x[0],x[2])==a and plus.call(x[1],x[3])==b and plus.call(x[0],x[1])==[40,50] and plus.call(x[2],x[3])==[4,50],"DA16 f1 %s: both tables agree" % id)
		check(party[id+".verdict"]==verdict,"DA16 f1 %s: %s by the figures" % [id,verdict])
	check(judge(m,"f1",typed).cells_pct==100.0,"DA16 f1: rates with one decimal count")
	finish(m,file,p,{"s4":filled.call(fits[0])})
