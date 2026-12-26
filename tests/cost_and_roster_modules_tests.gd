extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules FI2 (standard costs and variances), MA18 (planning maintenance work) and PE10 (rosters and overtime), ACC-5872 to ACC-5874.
## Every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	fi2()
	ma18()
	pe10()
	if failures.is_empty(): print("PASS: cost and roster modules %d checks: ACC-5872 ACC-5873 ACC-5874" % checks)
	quit(0 if failures.is_empty() else 1)

func near(a: float, b: float, by: float=0.001) -> bool: return absf(a-b)<=by

func fi2() -> void:
	var file:="fi2-standard-costing-and-variances.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Saylor, Managerial Accounting 10.3, as printed: 210,000 units x 2 pounds x $1 = $420,000; 399,000 pounds used are $21,000
	# favourable; 440,000 bought at $1.20 are $88,000 unfavourable. ACCA, April 2009: planning $43,175 less operational $10,450.
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(want.ice==210000*2 and 399000-210000*2==-21000 and near((1.20-1.00)*440000,88000.0,0.01),"FI2 published: $420,000, $21,000 F and $88,000 U")
	check(near(5*10*11000-108900*4.75,43175.0-10450.0,0.01),"FI2 published: the ACCA parts add up to $32,725")
	# s1: every figure again from the sheet.
	var sheet: String=" ".join(Module.scenario(m,"s1").sheet.map(func(line): return line.en))
	for part in ["9 m in a bench","another 1 m","costs $4","1.8 h of work, and 0.2 h","costs $20","400 benches were planned and 500 were made","$19,800 on wood and $23,100 on labour"]: check(sheet.contains(part),"FI2 s1: the sheet says "+part)
	check(near(want.metres,9+1) and near(want.hours,1.8+0.2) and near(want.cost,10*4+2*20),"FI2 s1: 10 m, 2 h, $80")
	check(near(want.flex,500*want.cost) and near(want.over,19800+23100-want.flex),"FI2 s1: $40,000 allowed, $2,900 over")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: price and rate at the real quantity, usage and efficiency at the standard price; the parts make the whole.
	var split: Dictionary=right_cells(m,"s2")
	var gap: Dictionary={"price":(3.6-4)*5500,"usage":(5500-500*10)*4.0,"rate":(21-20)*1100.0,"eff":(1100-500*2)*20.0}
	gap["wood"]=gap.price+gap.usage
	gap["labour"]=gap.rate+gap.eff
	gap["all"]=gap.wood+gap.labour
	for row in gap: check(near(split[row+".amount"],absf(gap[row])) and split[row+".dir"]==("F" if gap[row]<0 else "U"),"FI2 s2 %s: amount and direction" % row)
	check(near(gap["all"],want.over),"FI2 s2: the four parts add up to the gap of case 1")
	# s3: the three rules of the sheet, applied to the printed table.
	var hunt: Dictionary=right_cells(m,"s3")
	var ids: Array=Module.register_spec(m,"s3").rows.map(func(r): return r.id)
	var lines: Array=Module.scenario(m,"s3").tables[0].rows
	var figure:=func(text: String) -> int: return text.replace(",","").replace("$","").replace("+","").to_int()
	for i in ids.size():
		var cost: int=figure.call(lines[i][1].en)
		var months: Array=range(2,6).map(func(c): return figure.call(lines[i][c].en))
		var one_way: bool=months.all(func(x): return x>0) or months.all(func(x): return x<0)
		var grows: bool=range(1,4).all(func(k): return absi(months[k])>absi(months[k-1]))
		var reason: String="stays" if lines[i][6].en!="Nothing" else ("size" if absi(months[3])*100>5*cost else ("trend" if one_way and grows else "swing"))
		check(hunt[ids[i]+".reason"]==reason,"FI2 s3 %s: %s decides" % [ids[i],reason])
		check(hunt[ids[i]+".do"]=={"stays":"renew","size":"chase","trend":"chase","swing":"leave"}[reason],"FI2 s3 %s: what to do" % ids[i])
	# s4: all 243 plans are judged from [price, usage, saw hours].
	var rows: Array=["bench","table","crate","pallet","shelf"]
	var grades: Array=["cheap","standard","best"]
	var none: Array=[0,0,0]
	var effect: Dictionary={"bench":[[-2200,2000,100],none,[800,-500,-40]],"table":[[-1200,700,50],none,[600,-200,-30]],"crate":[[-1000,100,5],none,[900,-50,-5]],"pallet":[[-900,100,10],none,[700,-50,-5]],"shelf":[[-600,200,15],none,[500,-300,-25]]}
	var printed: Array=Module.scenario(m,"s4").tables[0].rows
	for i in printed.size():
		for k in 3:
			var text: String=printed[i][k+2].en
			check((-figure.call(text) if text.ends_with("less") else figure.call(text))==effect[rows[i/2]][i%2*2][k],"FI2 s4: the table shows %s, row %d" % [rows[i/2],i])
	var fits: Array=[]
	var wrong: int=0
	for n in 243:
		var cells: Dictionary={}
		var money: int=0
		var hours: int=0
		var clear: int=0
		var left: int=n
		for row in rows:
			var e: Array=effect[row][left%3]
			cells[row+".grade"]=grades[left%3]
			cells[row+".watch"]="Usage and hours: both must fall"
			money+=e[0]+e[1]+e[2]*20
			hours+=e[2]
			if left%3==2: clear+=1
			left=left/3
		var good: bool=money<=-1800 and hours<=-20 and clear<=2
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["save","hours","clear","watch"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==5,"FI2 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for grade in grades: check(not fits.any(func(c): return rows.all(func(r): return c[r+".grade"]==grade)),"FI2 s4: %s everywhere is no plan" % grade)
	check(not judge(m,"s4",fits[0].merged({"bench.watch":"Hours"},true))["crit.watch"],"FI2 s4: one word is no check")
	# s5: 800 paid hours less 300 x 2 leave 200, or $4,000; 100 benches for the yard take just as much in wood.
	var options: Array=Module.scenario(m,"s5").task.options
	var by_id:=func(id: String) -> Dictionary: return options.filter(func(o): return o.id==id)[0]
	check((800-300*2)*20==4000 and 200/2*10*4==4000 and by_id.call("full").why.en.contains("1,000 m of wood for $4,000") and by_id.call("use").level==2,"FI2 s5: $4,000 either way")
	# f1: standard per meal, standard price, used, paid; 1,200 meals.
	var kitchen: Dictionary=right_cells(m,"f1")
	var week: Dictionary={"vprice":(1.6-2)*700,"vusage":(700-1200*0.5)*2,"rate":(17-18)*150.0,"eff":(150-1200*0.1)*18,"rice":(1.8-1.5)*120,"juice":(240-1200*0.25)*1}
	var base: Dictionary={"vprice":1200.0,"vusage":1200.0,"rate":2160.0,"eff":2160.0,"rice":180.0,"juice":300.0}
	for row in week:
		check(near(kitchen[row+".amount"],absf(week[row])) and kitchen[row+".dir"]==("F" if week[row]<0 else "U"),"FI2 f1 %s: amount and direction" % row)
		var act: String="renew" if row=="rice" else ("chase" if absf(week[row])/base[row]>0.1 else "leave")
		check(kitchen[row+".do"]==act,"FI2 f1 %s: %s" % [row,act])
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func ma18() -> void:
	var file:="ma18-work-planning-and-scheduling.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# s1: every figure again from the 200 looks and the sheet. Berger's printed example: 300 of 1,000 looks are 30%.
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var sheet: String=" ".join(Module.scenario(m,"s1").sheet.map(func(line): return line.en))
	for part in ["240 paid hours","40 go to holidays","40 to urgent jobs","640 hours are open","170 new ones"]: check(sheet.contains(part),"MA18 s1: the sheet says "+part)
	var looks: Array=Module.scenario(m,"s1").tables[0].rows
	var all: int=0
	for row in looks: all+=int(row[1])
	var tools: int=int(looks[0][1])
	check(all==200 and near(want.sample,100.0*300/1000) and near(want.wrench,100.0*tools/all) and near(want.better,100.0*(tools+16)/all),"MA18 s1: 30%, 32% and 40%")
	var free: float=240-40-40
	var does: float=free*(tools+16)/tools
	check(near(want.weeks,640/free) and near(want.later,(640+8*(170-free))/free) and near(want.after,640-8*(does-170)),"MA18 s1: 4 weeks, 4.5 weeks, 400 hours")
	check(near(196.0*sqrt(0.32*0.68/200),6.5,0.05),"MA18 s1: chance shifts 32% of 200 looks by six or seven points")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: what is missing goes to the planner. A complete plan goes to the scheduler, except the emergency.
	var slip: Dictionary=right_cells(m,"s2")
	for row in Module.register_spec(m,"s2").rows:
		var turn: String="plan" if slip[row.id+".gap"]!="none" else ("now" if row.label.en.contains("has burst") else "sched")
		check(slip[row.id+".who"]==turn,"MA18 s2 %s: next is %s" % [row.id,turn])
	# s3: the deviation again from the words of each row; up to 20% the plan stays.
	var ran: Dictionary=right_cells(m,"s3")
	for row in Module.register_spec(m,"s3").rows:
		var plan: float=row.label.en.get_slice("planned ",1).get_slice(" h",0).to_float()
		var took: float=row.label.en.get_slice("took ",1).get_slice(" h",0).to_float()
		check(near(ran[row.id+".off"],100*(took-plan)/plan),"MA18 s3 %s: off by the share of the plan" % row.id)
		check((absf(took-plan)<=0.2*plan)==(ran[row.id+".learn"]=="keep"),"MA18 s3 %s: within 20%% the plan stays" % row.id)
	# s4: all 16384 weeks are worked out from the hours in the tables. The game judges every good one and a sample of the rest.
	var rows: Array=["chain","burner","slicer","mixer","lift","pump","fan"]
	var days: Array=["no","tue","wed","thu"]
	var hours: Array=[10,6,8,8,6,10,8]
	var here: Array=[24,32,24]
	var tables: Array=Module.scenario(m,"s4").tables
	for i in rows.size(): check(int(tables[0].rows[i][1])==hours[i],"MA18 s4: the table shows the hours of "+rows[i])
	for i in 3: check(int(tables[1].rows[0][i])==here[i],"MA18 s4: the table shows the hours of "+days[i+1])
	var fits: Array=[]
	var wrong: int=0
	for n in 16384:
		var pick: Array=[]
		var used: Array=[0,0,0,0]
		var left: int=n
		for i in 7:
			pick.append(left%4)
			used[left%4]+=hours[i]
			left=left>>2
		var good: bool=pick[0]>=2 and pick[4]==1 and pick[6]==0 and pick[3] in [0,3] and pick[0]==pick[1] and used[1]+used[2]+used[3]>=40
		for d in 3: good=good and used[d+1]*4<=here[d]*3
		if not good and n%37!=0: continue
		var cells: Dictionary={}
		for i in 7:
			cells[rows[i]+".day"]=days[pick[i]]
			cells[rows[i]+".say"]="It fits on this day"
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["due","ready","stop","tue","wed","thu","full","say"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==14,"MA18 s4: %d weeks fit, %d judged differently" % [fits.size(),wrong])
	for day in days: check(not fits.any(func(c): return rows.all(func(r): return c[r+".day"]==day)),"MA18 s4: %s everywhere is no week" % day)
	# s5: a kept promise and a growing backlog: 4 jobs of 10 hours stay undone in each of 8 weeks.
	var facts: String=" ".join(Module.scenario(m,"s5").sheet.map(func(line): return line.en))
	for part in ["20 jobs scheduled each week, 14 of them finished","10 scheduled, 10 finished","14 new jobs","was 640 hours. Now it is %d" % (640+8*(14-10)*10)]: check(facts.contains(part),"MA18 s5: the sheet says "+part)
	var target: Dictionary=Module.scenario(m,"s5").task.options.filter(func(o): return o.id=="target")[0]
	check(target.why.en.contains("from %d weeks to %d" % [int(640/free),int(960/free)]),"MA18 s5: 4 weeks became 6")
	# f1: wrench time and crew weeks again from the words of each row.
	var parks: Dictionary=right_cells(m,"f1")
	for row in Module.register_spec(m,"f1").rows:
		var said: String=row.label.en
		var seen: float=said.get_slice(": ",1).get_slice(" looks",0).to_float()
		var worked: float=said.get_slice("looks, ",1).get_slice(" with",0).to_float()
		var open: float=said.get_slice("Open: ",1).get_slice(" h",0).to_float()
		var paid: float=said.get_slice("Paid: ",1).get_slice(" h",0).to_float()
		var urgent: float=said.get_slice("a week, ",1).get_slice(" of",0).to_float()
		check(near(parks[row.id+".share"],100*worked/seen) and near(parks[row.id+".weeks"],open/(paid-urgent)),"MA18 f1 %s: share and crew weeks" % row.id)
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func pe10() -> void:
	var file:="pe10-rosters-and-overtime.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# s1: every figure again from the sheet, and the relief factor that Oklahoma prints (5.37, rounded in between).
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var sheet: String=" ".join(Module.scenario(m,"s1").sheet.map(func(line): return line.en))
	for part in ["40 hours a week","10% of the contract hours","4% illness","2% training"]: check(sheet.contains(part),"PE10 s1: the sheet says "+part)
	var there: float=40*(1-0.10-0.04-0.02)
	check(near(want.hours,7*24) and near(want.real,there) and near(want.need,7*24/there),"PE10 s1: 168 hours, 33.6 a person, five people")
	check(near(want.gap,7*24-4*there) and near(want.each,(7*24-4*there)/4),"PE10 s1: 33.6 hours are missing, 8.4 each")
	check(near(want.okl,365/(365-160.81)*3) and near(snappedf(365/204.19,0.01)*3,5.37),"PE10 published: Oklahoma's relief factor 1.79 x 3 = 5.37")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s2: both prices from the words of each row.
	var gap: Dictionary=right_cells(m,"s2")
	var dearer: int=0
	for row in Module.register_spec(m,"s2").rows:
		var said: String=row.label.en
		var hours: float=said.get_slice(" hours a week",0).get_slice(" ",said.get_slice(" hours a week",0).get_slice_count(" ")-1).to_float()
		var weeks: int=said.get_slice(" hours a week for ",1).get_slice(" ",0).to_int()
		check(near(gap[row.id+".ot"],hours*weeks*32) and near(gap[row.id+".new"],weeks*1000+3000),"PE10 s2 %s: both prices" % row.id)
		check({"overtime":"short","person":"lasts","work":"cause"}[gap[row.id+".what"]]==gap[row.id+".why"],"PE10 s2 %s: the reason fits the choice" % row.id)
		if gap[row.id+".ot"]>gap[row.id+".new"]: dearer+=1
	check(dearer==1,"PE10 s2: overtime is the cheaper sum in five of six rows, so the sum alone cannot decide")
	# s3: the shortest rest again, from start and length of each shift in hours since Monday 0:00.
	var least:=func(list: Array) -> float: return range(1,list.size()).map(func(i): return float(list[i][0]-list[i-1][0]-list[i-1][1])).min()
	var plans: Dictionary={"a":[[6,8],[30,8],[62,8],[86,8],[118,8],[142,8]],"b":[[14,8],[38,8],[54,8],[78,8]],"c":range(7).map(func(d): return [22+24*d,8]),"d":[[6,13],[30,13],[54,13]],
		"e":[[22,8],[46,8],[110,8],[134,8],[174,8],[198,8]],"f":[[6,8],[30,8],[46,8],[70,8]],"g":range(9).map(func(d): return [6+24*d,8])}
	var pattern: Dictionary=right_cells(m,"s3")
	for id in plans:
		check(near(pattern[id+".rest"],least.call(plans[id])),"PE10 s3 %s: shortest rest" % id)
		check((pattern[id+".rest"]<11)==(pattern[id+".flaw"]=="rest"),"PE10 s3 %s: under 11 hours is the flaw" % id)
	# s4: all 7776 plans are judged from the printed week and from what people said.
	var starts: Array=[6,14,22]
	var team: Array=["ana","ben","carla","dev"]
	var picks: Array=team+["temp","empty"]
	var rows: Array=["mon","wed","fri","sat","sun"]
	var planned: Dictionary={"ana":[],"ben":[],"carla":[],"dev":[]}
	var open: Array=[]
	var printed: Array=Module.scenario(m,"s4").tables[0].rows
	for d in 7:
		for k in 3:
			var name: String=printed[d][k+1].en.to_lower()
			if name=="open": open.append(24*d+starts[k])
			else: planned[name].append(24*d+starts[k])
	check(open.size()==5 and planned.values().all(func(list): return list.size()==4),"PE10 s4: five open shifts, four planned for each person")
	var row_of: Array=Module.register_spec(m,"s4").rows
	for i in 5: check(row_of[i].id==rows[i] and row_of[i].label.en.contains("%d:00 to" % (open[i]%24)) and row_of[i].label.en.begins_with(printed[open[i]/24][0].en),"PE10 s4: row %s is the open shift" % rows[i])
	var weekends: Array=Module.scenario(m,"s4").tables[1].rows.filter(func(r): return r[2]>=3).map(func(r): return r[0].en.to_lower())
	var longest:=func(days: Array) -> int:
		var best: int=0
		for d in days:
			var n: int=1
			while days.has(d+n): n+=1
			best=maxi(best,n)
		return best
	var fits: Array=[]
	var wrong: int=0
	for n in 7776:
		var cells: Dictionary={}
		var who: Array=[]
		var left: int=n
		for row in rows:
			who.append(picks[left%6])
			cells[row+".who"]=who.back()
			left=left/6
		var spent: int=0
		for w in who: spent+=360 if w=="temp" else (0 if w=="empty" else 8*32)
		var good: bool=not who.has("empty") and spent<=1400 and picks.all(func(w): return who.count(w)<=2) and who[0]!="ana" and who[2]!="carla" and not weekends.has(who[3]) and not weekends.has(who[4])
		if good:
			for w in team:
				var shifts: Array=planned[w].duplicate()
				for i in 5:
					if who[i]==w: shifts.append(open[i])
				shifts.sort()
				for i in range(1,shifts.size()): good=good and shifts[i]-shifts[i-1]-8>=11
				good=good and longest.call(shifts.filter(func(s): return s%24==22).map(func(s): return s/24))<=3 and longest.call(shifts.map(func(s): return s/24))<=6
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["cover","rest","nights","asked","fair","two","money"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==6,"PE10 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for pick in picks: check(not fits.any(func(c): return rows.all(func(r): return c[r+".who"]==pick)),"PE10 s4: %s everywhere is no plan" % pick)
	# s5: the twelve weeks in the table give the figures on the sheet.
	var sum: int=0
	for row in Module.scenario(m,"s5").tables[0].rows: sum+=int(row[1])
	var hire: Dictionary=Module.scenario(m,"s5").task.options.filter(func(o): return o.id=="hire")[0]
	check(sum==396 and sum/12==33 and 264/2/12==11 and hire.why.en.contains("$12,672") and sum*32==12672,"PE10 s5: 396 hours, 33 a week, $12,672")
	# f1: the rest again, evening 16:00 to 23:00 and night 23:00 to 8:00.
	var rota: Dictionary={"noor":[[16,7],[47,9],[71,9]],"paul":[[23,9],[40,7]],"rosa":range(5).map(func(d): return [23+24*d,9]),"sam":[[136,16],[184,7]],"tess":[[136,7],[160,7]],"uma":[[112,7],[184,7]],"viktor":[[16,7],[40,7],[95,9],[119,9]]}
	var shelter: Dictionary=right_cells(m,"f1")
	for id in rota: check(near(shelter[id+".rest"],least.call(rota[id])),"PE10 f1 %s: shortest rest" % id)
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})
