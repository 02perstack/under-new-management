extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules: LE6 (solving a problem on one page) and LE8 (DMAIC), ACC-5875 to ACC-5876.
## Every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	le6()
	le8()
	if failures.is_empty(): print("PASS: improvement modules %d checks: ACC-5875 ACC-5876" % checks)
	quit(0 if failures.is_empty() else 1)

func near(a: float, b: float, by: float=0.001) -> bool: return absf(a-b)<=by

func le6() -> void:
	var file:="le6-a3-problem-solving.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# "60 of 400" is a share in %, "4 days, the average of 40" is 4. to_int() would join all digits of a text, so cut first.
	var is_share:=func(text: String) -> bool: return text.get_slice(" ",1)=="of"
	var figure:=func(text: String) -> float:
		var one: float=text.get_slice(" ",0).to_int()
		return 100.0*one/text.get_slice(" of ",1).to_int() if is_share.call(text) else one
	# s1: every figure again from the 20 orders. Sobek's case study, as printed: 56 minutes from request to delivery, 5 of them transport.
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var log: Array=Module.scenario(m,"s1").tables[0].rows
	var late: Array=log.filter(func(r): return int(r[2])>int(r[1]))
	var paint: int=late.filter(func(r): return r[3].en=="Paint booth").size()
	var on_time: float=100.0*(log.size()-late.size())/log.size()
	check(log.size()==20 and want.late==late.size() and near(want.ontime,on_time) and near(want.gap,90-on_time),"LE6 s1: 8 late, 60% on time, 30 points to go")
	check(want.paint==paint and near(want.best,100.0*(log.size()-late.size()+paint)/log.size()) and near(want.may,60*0.1),"LE6 s1: 6 waited for paint, 90% at best, 6 of 60 may be late")
	check(want.hospital==56-5,"LE6 published: 51 of 56 minutes were not transport")
	for sid in ["s2","s4","f1"]: slips(m,sid)
	# s2 and f1: a page that holds needs no question, and every other page needs one.
	for sid in ["s2","f1"]:
		var told: Dictionary=right_cells(m,sid)
		for row in Module.register_spec(m,sid).rows:
			check((told[row.id+".box"]=="none")==(told[row.id+".ask"]=="none") and told[row.id+".ask"]!="tell","LE6 %s %s: box and question belong together" % [sid,row.id])
	# s3: all 625 plans are judged from the table of options.
	var rows: Array=["colour","form","filter","hinges"]
	var picks: Array=["none","a","b","c","d"]
	var option: Dictionary={}
	var printed: Array=Module.scenario(m,"s3").tables[0].rows
	for i in printed.size():
		var letter: String=printed[i][1].en.left(1).to_lower()
		check(letter==picks[i%4+1],"LE6 s3: the options stand in order")
		option[rows[floori(i/4.0)]+letter]=[int(printed[i][2]),printed[i][3].en.replace("$","").replace(",","").to_int(),printed[i][4].en.get_slice(":",0).to_int()]
	var fits: Array=[]
	var wrong: int=0
	for n in 625:
		var cells: Dictionary={}
		var sum: Array=[0,0,0]
		var left: int=n
		for row in rows:
			var pick: String=picks[left%5]
			cells[row+".do"]=pick
			cells[row+".see"]="Ana, by 1 May: late orders in the quarter"
			for k in 3: sum[k]+=option.get(row+pick,[0,0,0])[k]
			left=floori(left/5.0)
		var good: bool=24-sum[0]<=int(want.may) and sum[1]<=2500 and sum[2]<=1 and ["colour","hinges"].all(func(r): return cells[r+".do"] in ["b","c","d"])
		var marked: Dictionary=judge(m,"s3",cells)
		if good!=["effect","cause","money","risk","see"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==10,"LE6 s3: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for pick in picks: check(not fits.any(func(c): return rows.all(func(r): return c[r+".do"]==pick)),"LE6 s3: %s everywhere is no plan" % pick)
	check(not judge(m,"s3",fits[0].merged({"colour.see":"Will be done"},true))["crit.see"],"LE6 s3: three words are no follow-up")
	# s4: the share of the gap from the table, and the next step from work and result.
	var back: Dictionary=right_cells(m,"s4")
	var results: Array=Module.scenario(m,"s4").tables[0].rows
	var spec_rows: Array=Module.register_spec(m,"s4").rows
	for i in results.size():
		var id: String=spec_rows[i].id
		var before: float=figure.call(results[i][2].en)
		var closed: float=100*(before-figure.call(results[i][4].en))/(before-figure.call(results[i][3].en))
		check(judge(m,"s4",back.merged({id+".closed":closed},true))["ok."+id+".closed"],"LE6 s4 %s: %.1f%% of the gap" % [id,closed])
		var done: bool=results[i][1].en.begins_with("All")
		var few: bool=is_share.call(results[i][4].en) and results[i][4].en.get_slice(" of ",1).to_int()<50
		var step: String="count" if few else (("keep" if closed>99.9 else ("more" if closed>0.1 else "back")) if done else ("else" if closed>0.1 else "do"))
		check(back[id+".next"]==step,"LE6 s4 %s: next is %s" % [id,step])
	check(roundi(100*pow(0.96,10))==66,"LE6 s4: ten chairs without a fault happen two times in three at 4%")
	# f1: the gap again from the words of each page.
	var town: Dictionary=right_cells(m,"f1")
	var offices: Array=Module.scenario(m,"f1").tables[0].rows
	for i in offices.size():
		var id: String=Module.register_spec(m,"f1").rows[i].id
		var half: String=offices[i][1].en
		var now: float=100.0*half.trim_prefix("Today: ").get_slice(" ",0).to_int()/half.get_slice(" of ",1).get_slice(" ",0).to_int()
		check(near(town[id+".gap"],now-half.get_slice("Goal: ",1).get_slice("%",0).to_int()),"LE6 f1 %s: gap in points" % id)
	all_slips_named(m)
	finish(m,file,p,{"s3":fits[0]})

func le8() -> void:
	var file:="le8-dmaic.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Published, MIT 16.660J "Six Sigma Basics", slide 23: faults per million on target and with the mean shifted by 1.5, worked out again from the bell curve.
	var beyond:=func(z: float) -> float: # one side, Simpson's rule
		var sum: float=0.0
		for i in 2001: sum+=exp(-pow(z+i*0.005,2)/2.0)*(1 if i in [0,2000] else (4 if i%2==1 else 2))
		return sum*0.005/3.0/sqrt(TAU)*1000000.0
	var shifted:=func(level: float) -> float: return beyond.call(level-1.5)+beyond.call(level+1.5)
	check(near(shifted.call(6.0),3.4,0.01) and near(shifted.call(4.0),6210,1.0) and near(shifted.call(3.0),66811,1.0),"LE8 published: 3.4, 6,210 and 66,811 with the shift")
	check(near(2*beyond.call(6.0),0.00197,0.00001) and near(2*beyond.call(3.0),2700,0.5),"LE8 published: 0.00197 and 2,700 on target")
	check(m.disagreements[0].en.contains("66,811 against 2,700") and m.disagreements[0].en.contains("0.00197"),"LE8 published: the lesson prints the figures of MIT")
	var spread:=func(n: float, share: float) -> float: return sqrt(n*share*(1.0-share))
	# s2: every figure again from the two tables and the sheet.
	var s2: Dictionary=Module.scenario(m,"s2")
	var want: Dictionary=Walk.right(s2)
	var looks: Array=s2.tables[0].rows.map(func(r): return [r[0].en,r[1].en,r[2].en,r[3].en,r[4].en,int(r[5])])
	var doors:=func(which: Callable) -> int: return looks.filter(which).reduce(func(sum,r): return sum+r[5],0)
	check(doors.call(func(_r): return true)==50 and doors.call(func(r): return r[0]=="faulty")==10,"LE8 s2: 50 doors, 10 of them faulty")
	check(want.same==2*doors.call(func(r): return r[3]==r[4]) and want.right==2*doors.call(func(r): return r[3]==r[0] and r[4]==r[0]),"LE8 s2: Omar with Omar and with the truth")
	check(doors.call(func(r): return r[3]=="faulty")==15 and doors.call(func(r): return r[1]=="faulty")==10,"LE8 s2: the first look finds 15 and 10")
	check(s2.sheet[1].en.contains("5,000 doors, 300 of them faulty, with 360 faults") and s2.sheet[2].en.contains("4 places"),"LE8 s2: the sheet gives the count")
	check(near(want.dpmo,360/(5000*4.0)*1000000) and near(360/(5000*8.0)*1000000,9000) and near(want.still,300/50.0),"LE8 s2: faults per million places")
	var closest: float=0.0
	var gap: float=1000000.0
	for row in s2.tables[1].rows:
		check(near(float(row[1]),beyond.call(float(row[0])),0.6),"LE8 s2: level %s in the table" % row[0])
		if absf(row[1]-want.dpmo)<gap:
			gap=absf(row[1]-want.dpmo)
			closest=row[0]
	check(near(want.level,closest) and near(want.custom,closest+1.5),"LE8 s2: the level with and without the custom")
	check(near(want.usual,400*0.06) and near(spread.call(400,0.06),4.75,0.001) and want.low==ceilf(24-3*spread.call(400,0.06)),"LE8 s2: the ordinary range")
	for sid in ["s1","s3","f1"]: slips(m,sid)
	# s3: the shares from the first table, the verdict from the second.
	var said: Dictionary=right_cells(m,"s3")
	var tables: Array=Module.scenario(m,"s3").tables
	var claims: Array=Module.register_spec(m,"s3").rows
	var count:=func(text: Dictionary) -> Array: return [text.en.get_slice(" of ",0).to_int(),text.en.get_slice(" of ",1).replace(",","").to_int()]
	var share:=func(pair: Array) -> float: return 100.0*pair[0]/pair[1]
	var inside: Dictionary={}
	for row in tables[1].rows: inside[row[0].en]=row.slice(1).map(count)
	for i in claims.size():
		var row: Array=tables[0].rows[i]
		var id: String=claims[i].id
		check(claims[i].label.en.begins_with(row[0].en+":"),"LE8 s3: table and register name the same group")
		var a: Array=count.call(row[1])
		var b: Array=count.call(row[2])
		check(a[0]+b[0]==300 and a[1]+b[1]==5000,"LE8 s3 %s: all doors are there" % id)
		var typed: Dictionary=said.duplicate()
		typed[id+".group"]=snappedf(share.call(a),0.1)
		typed[id+".others"]=snappedf(share.call(b),0.1)
		var marked: Dictionary=judge(m,"s3",typed)
		check(marked["ok."+id+".group"] and marked["ok."+id+".others"],"LE8 s3 %s: the rounded shares count" % id)
		var verdict: String="fits"
		if a[1]<100: verdict="few"
		elif absf(a[0]/float(a[1])-b[0]/float(b[1]))<3*sqrt(0.06*0.94*(1.0/a[1]+1.0/b[1])): verdict="chance"
		elif inside.has(row[0].en):
			var x: Array=inside[row[0].en]
			check(x[0][0]+x[1][0]==240 and x[0][1]+x[1][1]==2000 and x[2][0]+x[3][0]==60 and x[2][1]+x[3][1]==3000,"LE8 s3 %s: thick and thin add up" % id)
			check(x[0][0]+x[2][0]==a[0] and x[0][1]+x[2][1]==a[1],"LE8 s3 %s: both tables agree" % id)
			if near(share.call(x[0]),share.call(x[1])) and near(share.call(x[2]),share.call(x[3])): verdict="looks"
		check(said[id+".verdict"]==verdict,"LE8 s3 %s: %s by the figures" % [id,verdict])
	# s4: the ranges on the sheet, and what 50 doors can show.
	check(6-3*spread.call(50,0.12)<0 and floorf(6+3*spread.call(50,0.12))==12 and ceilf(48-3*spread.call(400,0.12))==29 and floorf(48+3*spread.call(400,0.12))==67,"LE8 s4: 0 to 12 of 50, 29 to 67 of 400")
	check(Module.scenario(m,"s4").sheet[1].en.contains("0 to 12 of 50 doors, or 29 to 67 of 400"),"LE8 s4: the sheet says so")
	# s5: the new level, then every one of the 4096 timetables from the minutes on the lines. The game judges each fitting one and every one a single change away.
	var now: float=(3000*0.02+2000*14/400.0)/5000.0
	check(near(now,0.026,0.0001) and roundi(400*now)==10 and floorf(400*now+3*spread.call(400,now))==19,"LE8 s5: about 10 of 400, up to 19 ordinary")
	var rows: Array=[]
	var minutes: Dictionary={}
	for row in Module.register_spec(m,"s5").rows:
		rows.append(str(row.id))
		minutes[row.id]=row.label.en.get_slice("(",1).get_slice(" min",0).to_int()
	var times: Dictionary={"no":0,"shift":40,"week":4,"month":1}
	var whens: Array=times.keys()
	var acts: Array=["each","out","old"]
	var fit:=func(plan: Dictionary) -> bool:
		if plan.chain!="shift" and plan.heat!="shift": return false
		if not plan.count in ["shift","week"] or plan.samples=="no" or plan.all!="no" or plan.gun!="no": return false
		return rows.reduce(func(sum,r): return sum+minutes[r]*times[plan[r]],0)<=600
	var filled:=func(plan: Dictionary, act: Dictionary) -> Dictionary:
		var cells: Dictionary={}
		for r in rows:
			cells[r+".when"]=plan[r]
			cells[r+".act"]=act[r]
			cells[r+".say"]="Rita looks and sets the chain right"
		return cells
	var goals: Array=["cause","effect","trust","first","limit","idle","time","say"]
	var good:=func(plan: Dictionary, act: Dictionary) -> bool:
		var marked: Dictionary=judge(m,"s5",filled.call(plan,act))
		return goals.all(func(c): return marked["crit."+c])
	var react: Dictionary={"chain":"each","heat":"each","count":"out","samples":"each","all":"each","gun":"each"}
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
				if fit.call(other)!=good.call(other,react): wrong+=1
	check(wrong==0 and fits.size()==7,"LE8 s5: %d timetables fit, %d judged differently" % [fits.size(),wrong])
	var passing: int=0
	for n in 729:
		var act: Dictionary={}
		var left: int=n
		for r in rows:
			act[r]=acts[left%3]
			left=left/3
		var ok: bool=good.call(fits[0],act)
		if ok: passing+=1
		if ok!=(act.chain=="each" and act.heat=="each" and act.count=="out"): wrong+=1
	check(wrong==0 and passing==27,"LE8 s5: %d of 729 reactions pass" % passing)
	for w in whens: check(not good.call(dict_of(rows,w),react),"LE8 s5: %s for everything is no plan" % w)
	for a in acts: check(not good.call(fits[0],dict_of(rows,a)),"LE8 s5: %s in every line is no plan" % a)
	check(not judge(m,"s5",filled.call(fits[0],react).merged({"count.say":"Rita"},true))["crit.say"],"LE8 s5: a name alone is no plan")
	# f1: expected number, range and next step from the printed table; calls and wheelchairs beat the range, but the card says why it proves nothing.
	var hospital: Dictionary=right_cells(m,"f1")
	var printed: Array=m.follow_up_case.tables[0].rows
	var cards: Array=Module.register_spec(m,"f1").rows
	for i in cards.size():
		var id: String=cards[i].id
		check(cards[i].label.en.get_slice(":",0)==printed[i][0].en,"LE8 f1: table and register name the same trial")
		var n: float=printed[i][2]
		var before: float=printed[i][1]/100.0
		var low: float=maxf(0,n*before-3*spread.call(n,before))
		check(near(hospital[id+".expect"],n*before) and near(hospital[id+".low"],low),"LE8 f1 %s: expected and smallest ordinary number" % id)
		var next: String="longer"
		if printed[i][3]<low: next="fair" if cards[i].label.en.contains("only in the quiet") else ("count" if cards[i].label.en.contains("disagreed") else "keep")
		check(hospital[id+".next"]==next,"LE8 f1 %s: %s by the figures" % [id,next])
	finish(m,file,p,{"s5":filled.call(fits[0],react)})

func dict_of(keys: Array, value: String) -> Dictionary:
	var out: Dictionary={}
	for k in keys: out[k]=value
	return out
