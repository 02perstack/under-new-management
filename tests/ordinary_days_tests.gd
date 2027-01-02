extends "res://tests/test_case.gd"
## ACC-6856 (#1679): thirty ordinary days before any judgement, ten days to react to or wait out, and both ways from the same days.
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
	var fallen: Array=Days.run(Days.AFTER,[],Days.FALL)
	var found: int=Days.signal_day(fallen)
	check(found>=Days.FALL_AT and range(Days.AFTER).all(func(i): return fallen[i]==waited[i]-(Days.FALL if i>=Days.FALL_AT else 0)),"the real change is the same days, lower, and its sign comes after it: %d" % found)
	var mended: Array=Days.run(Days.AFTER,range(Days.AFTER).map(func(i): return i==found),Days.FALL)
	check(range(Days.AFTER).all(func(i): return mended[i]==fallen[i]+(aim-fallen[found] if i>found else 0)),"one correction moves the later days by the gap of the sign")
	check(off.call(mended.slice(found+1))<off.call(fallen.slice(found+1))/2.0,"and there reacting is right")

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
	check(text.contains(Ui.listed(1,Days.seen())) and text.contains("Not reviewed") and link("React")==null and chart()!=null and chart().data.rows.size()==30,"thirty days are shown before any can be judged")
	check(chart().legend[0][2].begins_with("Finished") and chart().accessibility_name.contains("Output by day"),"the chart has a name for a screen reader and a legend: "+chart().accessibility_name)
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
		for name_now in ["React","Wait"]:
			link(name_now).grab_focus()
			await settle()
			check(link(name_now).has_focus() and Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(link(name_now).get_global_rect()),"%s can be reached in large Spanish text at %s" % [name_now,size])
	check(game.report_text.text.contains("Día 31") and chart().legend[0][2].begins_with("Terminado"),"in Spanish too")
	L.select_locale("en")
