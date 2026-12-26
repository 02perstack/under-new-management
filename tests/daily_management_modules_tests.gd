extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules OP1 (daily meetings), OP2 (daily board), OP3 (shift handover) OP4 (calling for help and passing it on), OP5 (job boards), OP6 (agendas and
## actions) and OP7 (problem huddles), ACC-5856 to ACC-5859 and ACC-5866 to ACC-5868.
## Each published figure is asserted here as printed, and every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	op1()
	op2()
	op3()
	op4()
	op5()
	op6()
	op7()
	if failures.is_empty(): print("PASS: daily management modules %d checks: ACC-5856 ACC-5857 ACC-5858 ACC-5859 ACC-5866 ACC-5867 ACC-5868" % checks)
	quit(0 if failures.is_empty() else 1)

func near(a: float, b: float, by: float=0.001) -> bool: return absf(a-b)<=by

func op1() -> void:
	var file:="op1-daily-meetings.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Veterans Affairs pilot, as printed: 81 of 120 possible meetings are 68%, and 80 of the 81 held (99%) began on time.
	check(roundi(81/120.0*100)==68 and roundi(80/81.0*100)==99,"OP1 published: 68% held, 99% on time")
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(want.reach==(7*60+45)-(6*60+10) and near(want.late,(24*60+30)/60.0) and near(want.held,81/120.0*100),"OP1 s1: times and share")
	check(near(want.cost,(8*9*10+3*6*15+8*15)/60.0) and near(want.drift,8*9*(18-10)/60.0),"OP1 s1: the meetings in working hours")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s4: every one of the 4096 agendas is judged from the minutes on the buttons.
	var rows: Array=["danger","numbers","today","old","new","clamp"]
	var minutes: Dictionary={"skip":0,"tell":1,"ask":2,"talk":6}
	for option in Module.register_spec(m,"s4").columns[0].choices: check(option.label.en.ends_with("(%d min)" % minutes[option.id]),"OP1 s4: the button shows its minutes: "+option.id)
	var fits: Array=[]
	var wrong: int=0
	for n in 4096:
		var cells: Dictionary={}
		var spent: int=0
		var left: int=n
		for row in rows:
			var how: String=minutes.keys()[left%4]
			left=left/4
			cells[row+".how"]=how
			cells[row+".say"]="What could stop you today?"
			spent+=minutes[how]
		var good: bool=spent<=10 and ["danger","today","new"].all(func(r): return cells[r+".how"] in ["ask","talk"]) and rows.all(func(r): return cells[r+".how"]!="skip")
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["time","voice","place","say"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==4,"OP1 s4: %d agendas fit, %d judged differently" % [fits.size(),wrong])
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func op2() -> void:
	var file:="op2-daily-board.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(near(want.quality,188/200.0*100) and near(want.week,(10+45+20)/100.0*100) and near(want.cost,10*60/200.0) and want.people==2,"OP2 s1: the figures follow from the notes")
	# s3: North Carolina's two signals, a day outside three steps and eight days on one side, applied to the rows as they are written.
	var labels: Dictionary={}
	for row in Module.register_spec(m,"s3").rows: labels[row.id]=row.label.en
	var read: Dictionary=right_cells(m,"s3")
	for case in [["a",[92],88,100,94],["b",[84],88,100,94],["c",[96],88,100,94],["d",[93,91,92,93,90,92,93,91],88,100,94],["f",[100],90,98,94]]:
		check(case[1].all(func(day): return labels[case[0]].contains(str(day))),"OP2 s3 %s: the row shows these days" % case[0])
		var outside: bool=case[1].any(func(day): return day<case[2] or day>case[3])
		var one_side: bool=case[1].size()>=8 and (case[1].all(func(day): return day<case[4]) or case[1].all(func(day): return day>case[4]))
		check(read[case[0]+".see"]==("signal" if outside or one_side else "usual"),"OP2 s3 %s: read by the rule" % case[0])
	# f1: the same rule on the ten days of the sheet.
	var days: Array=[41,37,46,39,54,35,47,40,38,42]
	check(m.follow_up_case.sheet[2].en.contains(", ".join(days.map(func(day): return str(day)))),"OP2 f1: the sheet shows the ten days")
	var tail: Dictionary=Walk.right(m.follow_up_case)
	check(tail.low==40-3*4 and tail.high==40+3*4 and tail.red==days.filter(func(day): return day>45).size() and tail.search==days.filter(func(day): return day<28 or day>52).size() and near(tail.share,1380/1500.0*100),"OP2 f1: range, red days, days worth a search and share")
	for sid in ["s2","s3"]: slips(m,sid)
	# s4: all 1024 ways to fill the board, judged from the minutes on the buttons.
	var rows: Array=["s","q","d","c","p"]
	var minutes: Dictionary={"hand":2,"list":1,"table":6,"month":0}
	for option in Module.register_spec(m,"s4").columns[0].choices: check(option.label.en.ends_with("(%d min)" % minutes[option.id]),"OP2 s4: the button shows its minutes: "+option.id)
	var fits: Array=[]
	var wrong: int=0
	for n in 1024:
		var cells: Dictionary={}
		var how: Array=[]
		var left: int=n
		for row in rows:
			how.append(minutes.keys()[left%4])
			left=left/4
			cells[row+".how"]=how.back()
			cells[row+".red"]="owner"
			cells[row+".say"]="Parts good the first time"
		var good: bool=how.reduce(func(sum,h): return sum+minutes[h],0)<=8 and not "month" in how and how.filter(func(h): return h in ["hand","table"]).size()>=3
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["time","fresh","own","act","say"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==10,"OP2 s4: %d boards fit, %d judged differently" % [fits.size(),wrong])
	check(not judge(m,"s4",fits[0].merged({"q.red":"mail"},true))["crit.act"],"OP2 s4: a message alone is no action")
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func op3() -> void:
	var file:="op3-shift-handover.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Royal College of Physicians: 2.5%, 85.5% and 99% are left after five handovers. Harvard: 24.5 to 18.8 is a fall of 23%.
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(near(want.said,200*0.025) and near(want.notes,200*0.855) and near(want.form,200*0.99),"OP3 s1: the published shares of 200 facts")
	check(roundi((24.5-18.8)/24.5*100)==23 and Module.scenario(m,"s4").sheet[1].en.contains("from 24.5 to 18.8 per 100 hospital stays"),"OP3 s4: the published fall in errors, 23%")
	check(near(want.five,100*pow(0.9,5),0.01) and near(want.week,100*pow(0.9,15),0.01),"OP3 s1: a tenth of what is left goes each time")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s4: which plans fit is worked out here from the minutes on the buttons, not from the file.
	var rows: Array=["press","alarm","steel","lot","call"]
	var minutes: Dictionary={"nod":1,"repeat":2,"look":4}
	for option in Module.register_spec(m,"s4").columns[0].choices: check(option.label.en.ends_with("(%d min)" % minutes[option.id]),"OP3 s4: the button shows its minutes: "+option.id)
	var fits: int=0
	for n in 243:
		var cells: Dictionary={}
		var spent: int=0
		var left: int=n
		for row in rows:
			var how: String=minutes.keys()[left%3]
			left=left/3
			cells[row+".how"]=how
			cells[row+".say"]="Press 1 is off, Omar tests it at 9:00"
			spent+=minutes[how]
		var good: bool=spent<=15 and cells["press.how"]=="look" and cells["alarm.how"]=="look" and rows.all(func(r): return cells[r+".how"]!="nod")
		var marked: Dictionary=judge(m,"s4",cells)
		check(good==["see","back","time","say"].all(func(c): return marked["crit."+c]),"OP3 s4: plan %d is judged by the sheet" % n)
		if good: fits+=1
	check(fits==1,"OP3 s4: the time leaves %d way to spend it on these dangers" % fits)
	var plan: Dictionary={}
	for row in rows: plan.merge({row+".how":"look" if row in ["press","alarm"] else "repeat",row+".say":"Press 1 is off, Omar tests it at 9:00"})
	check(not judge(m,"s4",plan.merged({"call.say":"call"},true))["crit.say"],"OP3 s4: a single word is no sentence")
	all_slips_named(m)
	finish(m,file,p,{"s4":plan})

## Adan and Resing 4.4, MIT and Png: the mean wait in the queue, for a mean service time and a load.
func wait_for(service: float, load: float) -> float: return service*load/(1.0-load)

func op4() -> void:
	var file:="op4-andon-escalation.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	for row in [[0.5,1],[0.8,4],[0.9,9],[0.95,19]]: check(near(wait_for(1,row[0]),row[1]),"OP4 published: table 4.1, load %s waits %s" % row)
	check(roundi(500+wait_for(500,500/800.0))==1333 and near(wait_for(400,0.5),400),"OP4 published: the switch of the Singapore note, 1333 and 400")
	var calls: Dictionary={"clip":[10,25],"bolt":[40,20],"hose":[30,10],"late":[50,5],"early":[20,5]}
	var cells: Dictionary=right_cells(m,"s1")
	for id in calls:
		var ready: int=calls[id][0]+15+calls[id][1]
		var label: String=Module.register_spec(m,"s1").rows.filter(func(r): return r.id==id)[0].label.en
		check(label.contains("called at second %d, %d seconds to fix" % calls[id]),"OP4 s1 %s: the row gives these seconds" % id)
		check(cells[id+".ready"]==ready and cells[id+".still"]==maxi(0,ready-60) and cells[id+".line"]==("stops" if ready>60 else "runs"),"OP4 s1 %s: solved at %d" % [id,ready])
	var want: Dictionary=Walk.right(Module.scenario(m,"s2"))
	check(near(want.load5,5*6/60.0*100) and near(want.wait5,wait_for(1,0.5)) and near(want.wait8,wait_for(1,0.8)) and near(want.wait9,wait_for(1,0.9)) and near(want.half,60*wait_for(0.5,0.4)),"OP4 s2: the waits follow from the calls")
	var tills: Dictionary=Walk.right(m.follow_up_case)
	check(near(tills.busy,62.5) and near(tills.wait,wait_for(500,0.625),0.5) and near(tills.new,wait_for(400,0.5)) and tills.spare==30+40+60-120,"OP4 f1: the tills")
	for sid in ["s1","s3","s4"]: slips(m,sid)
	# s4: the fitter has seen the press before the 12 minutes are over at the latest time that is accepted, and not a minute later.
	var fit: Dictionary=Module.register_spec(m,"s4").answer.cells["fit.at"].accept[0]
	check(int(fit.max)+6+2==12 and int(Module.register_spec(m,"s4").answer.cells["boss.at"].accept[0].max)<30,"OP4 s4: the ladder counts back from minute 12 and minute 30")
	# s5: the reasons use the figures of the sheet.
	var best: Dictionary=Module.scenario(m,"s5").task.options.filter(func(o): return int(o.level)==2)[0]
	check(best.why.en.contains("11 minutes are 11 pieces of the 60") and best.why.en.contains("the other %d" % (60-11)),"OP4 s5: 11 of the 60 pieces come from the calls")
	all_slips_named(m)
	finish(m,file,p,{})

func op5() -> void:
	var file:="op5-job-status-boards.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# NHS Improving Quality, as printed: 14 instruments of 40 minutes are more than nine hours a week and 485 hours a year; with 5 the unit saves 312 hours.
	check(14*40/60.0>9 and roundi(14*40/60.0*52)==485 and near((14-5)*40/60.0*52,312),"OP5 published: 9 hours a week, 485 and 312 hours a year")
	# Hertzum and Simonsen, table 1: 64.0 changes an hour is about one a minute, 35.2 about one every two minutes.
	check(roundi(60/64.0)==1 and roundi(60/35.2)==2 and m.disagreements[2].en.contains("64 times an hour, the whiteboard 35 times"),"OP5 published: how often the two boards are changed")
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	var sheet: String=" ".join(Module.scenario(m,"s1").sheet.map(func(line): return line.en))
	for part in ["from 6:00 to 14:00","12 jobs","30 times a shift","in 12 minutes","24 times a shift","for 5 minutes","took 2 minutes","takes 20 seconds","4 minutes after","ask 4 times","14 instruments","40 minutes each","it was 5"]: check(sheet.contains(part),"OP5 s1: the sheet says "+part)
	var shift: float=(14-6)*60
	check(near(want.ask,24*(5+2)) and near(want.age,shift/2) and near(want.missed,30*(10-6)*60/shift) and near(want.wrong,30*4/12.0),"OP5 s1: asking, age, missing moves and minutes a card is wrong")
	check(near(want.save,24*7+12-(4*7+30*20/60.0)) and near(want.scopes,312),"OP5 s1: minutes saved each shift and hours a year")
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s3: a card with a note is stuck, one over its usual days is too slow, and one with work left is not finished.
	var usual: Dictionary={"Cut":1,"Weld":3,"Paint":2,"Check":1}
	for step in usual: check(Module.scenario(m,"s3").sheet[0].en.contains("%s %d day" % [step,usual[step]]),"OP5 s3: the sheet gives the usual days of "+step)
	var read: Dictionary=right_cells(m,"s3")
	for row in Module.register_spec(m,"s3").rows:
		var label: String=row.label.en
		var step: String=label.get_slice(": in ",1).get_slice(" ",0)
		var days: int=label.get_slice(" for ",1).get_slice(" ",0).to_int() if label.contains(" for ") else 0
		var state: String="ok"
		if step=="Finished": state="open" if label.contains("still to") else "done"
		elif label.contains("Note:"): state="stuck"
		elif days>usual[step]: state="slow"
		check(read[row.id+".see"]==state,"OP5 s3 %s: read by the rule as %s" % [row.id,state])
	# f1: the minutes until 11:00 and the state follow from the time on each card.
	var minutes: Dictionary={"Waiting room":30,"Examination":20,"Laboratory":60,"Before operation":60,"Finished":0}
	var tail: Dictionary=right_cells(m,"f1")
	for row in Module.register_spec(m,"f1").rows:
		var label: String=row.label.en
		var clock: String=label.get_slice("since ",1).get_slice(".",0)
		var old: int=11*60-clock.get_slice(":",0).to_int()*60-clock.get_slice(":",1).to_int()
		var step: String=label.get_slice(": ",1).get_slice(" since",0)
		var state: String="slow" if old>minutes[step] else "ok"
		if step=="Finished": state="open"
		elif label.contains("is empty"): state="wrong"
		elif label.contains("Note:"): state="stuck"
		check(tail[row.id+".old"]==old and tail[row.id+".see"]==state,"OP5 f1 %s: %d minutes, %s" % [row.id,old,state])
	# s4: the two choice columns are judged by different goals, so all 1024 ways to show and all 243 ways to change are tried one after the other.
	var rows: Array=["where","stuck","next","full","done"]
	var width: Dictionary={"place":30,"word":10,"colour":5,"office":0}
	var whens: Array=["move","morning","month"]
	for option in Module.register_spec(m,"s4").columns[0].choices: check(option.label.en.ends_with("(%d cm)" % width[option.id]),"OP5 s4: the button shows its width: "+option.id)
	var plan: Dictionary={}
	for row in rows: plan.merge({row+".how":"place" if row in ["where","full"] else "word",row+".when":{"next":"morning","full":"month"}.get(row,"move"),row+".say":"The one who moves the job moves the card"})
	var shows: int=0
	var changes: int=0
	var wrong: int=0
	for n in 1024:
		var cells: Dictionary=plan.duplicate()
		var how: Array=[]
		var left: int=n
		for row in rows:
			how.append(width.keys()[left%4])
			left=left/4
			cells[row+".how"]=how.back()
		var good: bool=how.reduce(func(sum,h): return sum+width[h],0)<=120 and not "office" in how and not "colour" in how and how[0]=="place" and how[3]=="place"
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["width","floor","signal","far","fresh","hand","say"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: shows+=1
	for n in 243:
		var cells: Dictionary=plan.duplicate()
		var when: Array=[]
		var left: int=n
		for row in rows:
			when.append(whens[left%3])
			left=left/3
			cells[row+".when"]=when.back()
		var good: bool=when[0]=="move" and when[1]=="move" and when[4]=="move" and when[2]!="month" and when.count("move")<=3
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["width","floor","signal","far","fresh","hand","say"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: changes+=1
	check(wrong==0 and shows*changes==8,"OP5 s4: %d x %d boards fit, %d judged differently" % [shows,changes,wrong])
	check(not judge(m,"s4",plan.merged({"done.say":"finished"},true))["crit.say"],"OP5 s4: a single word is no rule")
	# s5: the reasons use the figures of the sheet: 30 moves in 8 hours are 15 in four, and 40 metres each way are 80.
	var options: Array=Module.scenario(m,"s5").task.options
	check(options[1].why.en.contains("up to %d moves" % (30*4/8)) and options[3].why.en.contains("walk %d metres" % (40*2)),"OP5 s5: 15 moves and 80 metres")
	all_slips_named(m)
	finish(m,file,p,{"s4":plan})

func op6() -> void:
	var file:="op6-agendas-and-actions.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# Health department's inspector general, as printed: 65 of 71 settled, and 34 of the 65 (52.3 percent) after the six months.
	var want: Dictionary=Walk.right(Module.scenario(m,"s2"))
	check(snappedf(34/65.0*100,0.1)==52.3 and near(want.office,(65-34)/71.0*100,0.05),"OP6 published: 52.3% of the settled ones late, 43.7% of all in time")
	# s2: every figure is worked out again from the list on the page.
	var today: int=50
	var due: int=0
	var in_time: int=0
	var ages: Array=[]
	for row in Module.scenario(m,"s2").tables[0].rows:
		var day: Array=row.slice(1).map(func(c): return -1 if c.en=="-" else int(c.en)) # given, first day, moved to, closed
		if day[1]<=today: due+=1
		if day[3]>=0 and day[3]<=day[1]: in_time+=1
		if day[3]<0: ages.append(today-day[0])
		if row[0].en=="Paint the forklift lane": check(day[3]<0 and want.late==today-day[1],"OP6 s2: the lane is late from its first day")
	check(due==8 and in_time==4 and near(want.share,in_time*100.0/due),"OP6 s2: %d of %d closed on time" % [in_time,due])
	check(ages.size()==4 and near(want.age,ages.reduce(func(sum,a): return sum+a,0)/4.0) and near(want.clean,in_time*100.0/(due-2),0.05),"OP6 s2: the age, and the share after two late lines are deleted")
	# f1: the days late follow from the first day in each row; a tick on a loose step does not count.
	var stage: Dictionary=right_cells(m,"f1")
	for row in Module.register_spec(m,"f1").rows:
		var first: int=int(row.label.en.get_slice("by day ",1).get_slice(" ",0).trim_suffix(",").trim_suffix("."))
		check(int(stage[row.id+".late"])==maxi(0,40-first),"OP6 f1 %s: late since day %d" % [row.id,first])
	for sid in ["s1","s3","f1"]: slips(m,sid)
	# s4: all 4096 agendas, judged from the minutes in the rows and the facts on the page.
	var minutes: Dictionary={"party":3,"numbers":6,"scrap":7,"overdue":6,"dock":3,"saturday":5}
	for row in Module.register_spec(m,"s4").rows: check(row.label.en.ends_with("(%d min)" % minutes[row.id]),"OP6 s4: the row shows its minutes: "+row.id)
	var rows: Array=minutes.keys()
	var places: Array=["first","second","message","later"]
	var aims: Dictionary=right_cells(m,"s4")
	var fits: Array=[]
	var wrong: int=0
	for n in 4096:
		var cells: Dictionary=aims.duplicate()
		var spent: Dictionary={"first":0,"second":0,"message":0,"later":0}
		var left: int=n
		for row in rows:
			var place: String=places[left%4]
			left=left/4
			cells[row+".slot"]=place
			cells[row+".end"]="Shipping. The number of the dock."
			spent[place]+=minutes[row]
		var good: bool=spent.first<=15 and spent.second<=10 and cells["saturday.slot"]=="first" and cells["dock.slot"]=="first" and cells["numbers.slot"]=="message" and ["scrap","overdue"].all(func(r): return cells[r+".slot"] in ["first","second"])
		var marked: Dictionary=judge(m,"s4",cells)
		if good!=["early","rest","urgent","today","message","end"].all(func(c): return marked["crit."+c]): wrong+=1
		if good: fits.append(cells)
	check(wrong==0 and fits.size()==6,"OP6 s4: %d agendas fit, %d judged differently" % [fits.size(),wrong])
	if fits.is_empty(): return
	slips(m,"s4",fits[0])
	check(not judge(m,"s4",fits[0].merged({"saturday.slot":"second"},true))["crit.urgent"],"OP6 s4: the Saturday list cannot wait for the second part")
	# s5: the reason counts the promises on the page, and the right option is not given away by its length.
	var options: Array=Module.scenario(m,"s5").task.options
	var best: Dictionary=options.filter(func(o): return int(o.level)==2)[0]
	check(best.label.en.length()<=1.45*options.filter(func(o): return int(o.level)<2).map(func(o): return o.label.en.length()).max(),"OP6 s5: the right option is no longer than the others")
	all_slips_named(m)
	finish(m,file,p,{"s4":fits[0]})

func op7() -> void:
	var file:="op7-problem-huddles.json"
	var p: Dictionary=Walk.walk(self,file,5)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# s1: every figure again from the table of checks, 120 lids an hour, the press stopped at 11:00 and assembly served at 10:30.
	var checks: Array=Module.scenario(m,"s1").tables[0].rows
	var share:=func(rows: Array) -> float: return 100.0*rows.reduce(func(sum,r): return sum+r[2],0)/rows.reduce(func(sum,r): return sum+r[1],0)
	var want: Dictionary=Walk.right(Module.scenario(m,"s1"))
	check(checks[2][0]=="9:00" and near(want.usual,share.call(checks.slice(0,3))) and near(want.now,share.call(checks.slice(3))) and near(want.gap,want.now-want.usual),"OP7 s1: normal, now and the gap follow from the checks")
	check(want.held==120*(11-9) and want.gone==120*1.5 and want.held-want.gone==60,"OP7 s1: 240 lids to hold, 180 of them at assembly")
	# s2: a sentence lacks its figures exactly when it names nothing normal, and "because" is the guess.
	var said: Dictionary=right_cells(m,"s2")
	for row in Module.register_spec(m,"s2").rows:
		var text: String=row.label.en
		check((said[row.id+".miss"]=="number")!=(text.contains("Normal is") or text.contains("instead of")),"OP7 s2 %s: figures now and normal" % row.id)
		check((said[row.id+".miss"]=="time")!=text.to_lower().contains("since"),"OP7 s2 %s: since when" % row.id)
		check((said[row.id+".much"]=="cause")==text.contains("because"),"OP7 s2 %s: the guess" % row.id)
	# f1: the gaps again from the two figures that each note shows.
	var bus: Dictionary=right_cells(m,"f1")
	var notes: Dictionary={"line4":[9,2],"cards":[30,5],"doors":[3,0],"wash":[24,40],"fuel":[18,10],"paper":[2,0],"line9":[12,4]}
	for row in Module.register_spec(m,"f1").rows:
		var pair: Array=notes[row.id]
		check(row.label.en.contains(str(pair[0])) and row.label.en.contains(str(pair[1])) and bus[row.id+".gap"]==absi(pair[0]-pair[1]),"OP7 f1 %s: the gap" % row.id)
	for sid in ["s2","s3","f1"]: slips(m,sid)
	# s4: which of the 15625 plans fit is worked out here from the sheet. The game judges each fitting plan and every plan one change away.
	var crew: Array=["ramon","omar","ines","marta","ana","paul"]
	var roles: Array=["after","just","hold","try","check"]
	var fit:=func(plan: Array) -> bool:
		if plan.count("hold")!=1 or plan.count("try")!=1 or plan.count("check")!=1 or plan.count("after")<2: return false
		return plan[0]!="after" and plan[5]=="after" and crew[plan.find("hold")] in ["ines","marta"] and crew[plan.find("try")] in ["omar","marta"] and crew[plan.find("check")]!="ramon"
	var filled:=func(plan: Array) -> Dictionary:
		var cells: Dictionary={}
		for i in crew.size():
			cells[crew[i]+".role"]=plan[i]
			cells[crew[i]+".ask"]="What did you hear at nine o'clock?"
		return cells
	var goals: Array=["saw","hold","try","check","room","line","ask"]
	var fits: Array=[]
	for n in 15625:
		var plan: Array=[]
		var left: int=n
		for i in crew.size():
			plan.append(roles[left%5])
			left=left/5
		if fit.call(plan): fits.append(plan)
	var wrong: int=0
	for plan in fits:
		for i in crew.size():
			for role in roles:
				var other: Array=plan.duplicate()
				other[i]=role
				var marked: Dictionary=judge(m,"s4",filled.call(other))
				if fit.call(other)!=goals.all(func(c): return marked["crit."+c]): wrong+=1
	check(wrong==0 and fits.size()==6,"OP7 s4: %d plans fit, %d judged differently" % [fits.size(),wrong])
	for role in roles: check(not goals.all(func(c): return judge(m,"s4",filled.call([role,role,role,role,role,role]))["crit."+c]),"OP7 s4: %s for everybody is no plan" % role)
	check(not judge(m,"s4",filled.call(fits[0]).merged({"omar.ask":"Ideas?"},true))["crit.ask"],"OP7 s4: a single word is no question")
	# s5: the reasons use the figures of the sheet: 14 of 100 are 7 of 50, and the test takes 10 + 25 minutes.
	var best: Dictionary=Module.scenario(m,"s5").task.options.filter(func(o): return int(o.level)==2)[0]
	check(best.why.en.contains("about %d of 50" % roundi(want.now/100.0*50)) and best.why.en.contains("%d minutes" % (10+25)) and 60*50/120==25,"OP7 s5: what the old roll would show, and what the test costs")
	all_slips_named(m)
	finish(m,file,p,{"s4":filled.call(fits[0])})
