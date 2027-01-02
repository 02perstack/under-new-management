extends "res://tests/test_case.gd"
## ACC-6856, ACC-6859 (#1679): thirty ordinary days before any judgement, ten days to react to or wait out, and both ways from the same days;
## then three lines of which two have really changed, and how much to correct.
const Days=preload("res://game/sim/ordinary_days.gd")
const Ui=preload("res://game/ui/ordinary_days_ui.gd")
const L=preload("res://game/ui/localization.gd")

const Shell=preload("res://game/ui/shell.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Button:
	for b in game.report_links.get_children()+[game.session_panels.primary_action]: if b is Button and b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func press(node_name: String) -> void:
	var button: Button=link(node_name)
	check(button!=null,"the page offers "+node_name)
	if button!=null: button.pressed.emit()
	await settle()

func chart() -> Control:
	var found: Control=null
	for part in game.session_panels.briefing.get_children(): if part.get_script()==Ui.PageChart and not part.is_queued_for_deletion(): found=part
	return found

func run() -> void:
	L.install()
	L.select_locale("en")
	figures()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d ordinary days checks: react and wait computed from the same days." % checks)
	quit(0 if failures.is_empty() else 1)

## A second calculation, without Days.run: the draws are what waiting shows less the usual, and a line that is corrected every day
## ends each day at the aim plus today's draw less yesterday's.
func figures() -> void:
	var seen: Array=Days.seen()
	var aim: int=roundi(seen.reduce(func(a,b): return a+b)/30.0)
	check(seen.size()==30 and aim==Days.aim() and Days.draws()==Days.draws(),"thirty days, the same each time")
	var waited: Array=Days.run(Days.LONG,[])
	var draw: Array=waited.map(func(value): return value-Days.USUAL)
	var reacted: Array=Days.run(Days.LONG,Days.every_day(Days.LONG))
	var expected: Array=range(Days.LONG).map(func(i): return Days.USUAL+draw[0] if i==0 else aim+draw[i]-draw[i-1])
	check(reacted==expected,"reacting every day is today's chance less yesterday's")
	check((waited+reacted+seen).all(func(v): return v>=0 and v<=100),"every output is a share of the plan")
	var off=func(values: Array) -> float: return values.reduce(func(sum,v): return sum+absi(v-aim),0)/float(values.size())
	check(is_equal_approx(off.call(waited),Days.off(waited)) and off.call(reacted)>1.2*off.call(waited),"reacting is clearly worse over %d days: %s against %s" % [Days.LONG,off.call(reacted),off.call(waited)])
	check(off.call(reacted.slice(0,10))>off.call(waited.slice(0,10)),"and already over the ten watched days")
	check(Days.signal_day(seen)==-1 and Days.signal_day(waited.slice(0,Days.WATCHED))==-1,"no ordinary day shown looks like a change")
	# The rule of eight, by a second way: no eight days in a row on one side in the days shown, and one such row in the 200.
	var rows=func(values: Array) -> Array: return range(7,values.size()).filter(func(i): return values.slice(i-7,i+1).all(func(v): return v>aim) or values.slice(i-7,i+1).all(func(v): return v<aim))
	check(rows.call(waited)[0]==15 and Days.signal_day(waited)==15 and draw.all(func(d): return absi(d)<=Days.limit()),"chance alone gives eight in a row now and then, here on day 46: %d" % Days.signal_day(waited))
	var moves: float=range(1,30).reduce(func(sum,i): return sum+absi(seen[i]-seen[i-1]),0)/29.0
	check(Days.limit()==roundi(2.66*moves),"the limits are the average and 2.66 mean moving ranges")
	# Three lines, by the draws themselves. The best answer is not always the same.
	var all: Array=Days.draws()
	var signs: Array=[]
	for at in Days.LINES.size():
		var line: Dictionary=Days.LINES[at]
		var days: Array=Days.line(at)
		check(days.size()==12 and range(12).all(func(i): return days[i]==75+all[line.start+i]+(line.change if i>=line.from else 0)),"line %d is ordinary days with its change" % (at+1))
		var outside: Array=range(12).filter(func(i): return absi(days[i]-aim)>Days.limit())
		signs.append([(outside+[null])[0],(rows.call(days)+[null])[0]])
		check((outside.is_empty() and rows.call(days).is_empty())==(line.change==0),"line %d shows a sign just when it has changed: %s" % [at+1,signs.back()])
		check(line.start>=30 and (signs.back()[0]==null or signs.back()[0]>=line.from) and (signs.back()[1]==null or signs.back()[1]-7>=line.from),"and the sign is of the change, in days not seen before")
	check(signs[0]==[null,null] and signs[1][0]==null and signs[1][1]!=null and signs[2][0]!=null,"one only chance, one by the row, one by the limits: %s" % [signs])
	check(Days.line(0).min()<=65,"the line without a change has a day that looks bad")
	# The correction: the day of the sign alone, and the average of the five days after it.
	var long: Array=Days.line(2,Days.AFTER)
	var first: int=signs[2][0]
	var alone: int=long[first]-aim
	var five: int=roundi((long[first+1]+long[first+2]+long[first+3]+long[first+4]+long[first+5])/5.0)-aim
	check(Days.gaps(long,first)==[alone,five],"the two corrections: %s" % [[alone,five]])
	var after=func(gap: int) -> Array: return long.slice(first+6).map(func(v): return v-gap)
	check(absf(Days.mean(after.call(five))-aim)<=2.0 and Days.signal_day(after.call(five))==-1,"by five days the line is usual again: %s" % Days.mean(after.call(five)))
	check(absf(Days.mean(after.call(alone))-aim)>5.0 and Days.signal_day(after.call(alone))>=0,"by one day it is not, and there is a new sign: %s" % Days.mean(after.call(alone)))
	var sums: Array=[0.0,0.0]
	for start in range(30,220):
		var hit: int=range(start,230).filter(func(i): return absi(all[i]-20+75-aim)>Days.limit())[0]
		sums[0]+=absi(all[hit]+75-aim)/190.0
		sums[1]+=absi(roundi((all[hit+1]+all[hit+2]+all[hit+3]+all[hit+4]+all[hit+5])/5.0-20+75-aim)+20)/190.0
	var missed: Dictionary=Days.misses(-20)
	check(missed.starts==190 and is_equal_approx(missed.one,sums[0]) and is_equal_approx(missed.several,sums[1]) and sums[0]>1.5*sums[1],"wherever the fall begins, one day misses it by more: %s, %s" % [sums,missed])

func screen() -> void:
	root.size=Vector2i(1440,900)
	await settle()
	game.shell.open_door("Learn")
	await settle()
	var cards: Array=game.shell.menu_box.get_children().filter(func(b): return b is Button and b.text.begins_with("An ordinary day or a change"))
	check(cards.size()==1,"the Learn page has the practice")
	if cards.is_empty(): return
	cards[0].pressed.emit()
	await settle()
	var text: String=game.report_text.text
	check(text.contains(Ui.listed(1,Days.seen())) and text.contains("Not reviewed") and link("React")==null and chart()!=null and chart().data.points.size()==30,"thirty days are shown before any can be judged")
	check(chart().legend[0][2].begins_with("Finished") and chart().accessibility_name.contains("Output by day"),"the chart has a name for a screen reader and a legend: "+chart().accessibility_name)
	check(text.contains("between 61 and 89 per cent") and text.contains("chance seldom explains") and chart().kind=="control" and chart().data.points.all(func(point): return point.lower==0.61 and point.upper==0.89) and is_equal_approx(chart().data.center,0.75) and chart().legend[2][2]=="Average 75%" and chart().legend[3][2]=="Limits 61% and 89%","the average and the limits are in the words and the chart before day 31")
	await press("Start")
	link("React").grab_focus()
	check(link("React").has_focus() and link("Wait")!=null,"the keys reach both answers")
	var chosen: Array=[]
	for i in 10:
		var today: int=Days.run(i+1,chosen).back()
		check(game.report_text.text.contains("Day %d: %d per cent" % [31+i,today]),"day %d shows its figure" % (31+i))
		var react: bool=i%3==0
		await press("React" if react else "Wait")
		chosen.append(react)
	text=game.report_text.text
	check(text.contains("You reacted on 4 days"),"the choices are counted")
	var three: Array=Ui.ways(chosen)
	check(three.all(func(values): return text.contains(Ui.listed(31,values)) and text.contains("Off: %s." % Ui.one(Days.off(values)))),"every figure of the three lines is written")
	# Markers differ in shape, so the lines can be told apart without colour.
	var shapes: Array=chart().legend.map(func(entry): return entry[1])
	check(shapes==[0,1,2] and chart().data.rows.map(func(row): return roundi(row.values[2]*100))==three[2],"the chart has the three lines, each with its own marker: "+str(shapes))
	check(text.contains("first sign comes on day 46, and nothing had changed") and not text.contains("does not explain"),"the page says that the rule of eight is not certain")
	await three_lines()
	Ui.show(game,chosen)
	await settle()
	await press("Again")
	check(link("React")!=null and game.report_text.text.contains("Day 31"),"the days can be judged again")
	await press("React")
	for i in 9: await press("Wait")
	check(game.report_text.text.contains("You reacted on one day."),"one day has its own sentence")
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=size
		game.shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.max())
		game.shell.apply_settings()
		L.select_locale("es")
		Ui.show(game,[])
		await settle()
		for name_now in ["React","Wait","Lines","Chance","Change","Next"]:
			if name_now=="Lines": Ui.show(game,Days.every_day(10))
			if name_now=="Chance": Ui.judge(game,[])
			if name_now=="Next": Ui.judge(game,[true],true)
			await settle()
			link(name_now).grab_focus()
			await settle()
			check(link(name_now).has_focus() and Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(link(name_now).get_global_rect()),"%s can be reached in large Spanish text at %s" % [name_now,size])
	check(game.report_text.text.contains("No acertaste"),"a wrong answer is told in Spanish")
	Ui.show(game,[])
	await settle()
	check(game.report_text.text.contains("Día 31") and chart().legend[0][2].begins_with("Terminado"),"in Spanish too")
	L.select_locale("en")

## Always the same answer is right once or twice, never three times.
func three_lines() -> void:
	for answers in [[false,true,true],[true,true,true],[false,false,false]]:
		await press("Lines")
		for at in 3:
			var text: String=game.report_text.text
			check(text.contains("Line %d of 3" % (at+1)) and text.contains(Ui.listed(1,Days.line(at))) and text.contains("between 61 and 89") and not text.contains("really"),"line %d shows its days and the limits, and not the answer" % (at+1))
			link("Change").grab_focus()
			check(link("Change").has_focus() and link("Chance")!=null,"the keys reach both answers")
			await press("Change" if answers[at] else "Chance")
			text=game.report_text.text
			check(text.contains("You were right.")==(answers[at]==[false,true,true][at]),"line %d is judged" % (at+1))
			check(text.contains(["Nothing had changed.","From day 4 on, this line really gained 7 points. No day lies outside the limits, but days 4 to 11 all lie on one side","From day 7 on, this line really lost 20 points. Day 7, with 48 per cent, lies outside"][at]),"and explained: "+text)
			await press("Next")
		var last: String=game.report_text.text
		check(last.contains("Lines judged right: %d of 3." % {[false,true,true]:3,[true,true,true]:2,[false,false,false]:1}[answers]),"the answers are counted")
		check(last.contains("lay 27 points low") and last.contains("The 5 days after it lay 20 points low") and last.contains("gives 82.6 per cent") and last.contains("it gives 75.6.") and last.contains("any one of 190 days"),"both corrections are shown with what they give: "+last)
		check(chart().data.rows.size()==Days.AFTER-12 and chart().legend.size()==2,"and drawn")
