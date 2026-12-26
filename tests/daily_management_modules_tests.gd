extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules OP1 (daily meetings), OP2 (daily board), OP3 (shift handover) and OP4 (calling for help and passing it on), ACC-5856 to ACC-5859.
## Each published figure is asserted here as printed, and every answer of a lesson is worked out again from its own sheet.

func run() -> void:
	op1()
	op2()
	op3()
	op4()
	if failures.is_empty(): print("PASS: daily management modules %d checks: ACC-5856 ACC-5857 ACC-5858 ACC-5859" % checks)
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
