extends "res://tests/test_case.gd"
## ACC-6315 (#1574): one bench, ten layers of waste. The next layer opens only after a measured gain, the last gains are seconds
## and need more timing, and all ten changes stand on one page at the end.
const Bench=preload("res://game/sim/same_bench.gd")
const Ui=preload("res://game/ui/same_bench_ui.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Text=preload("res://game/sim/module_text.gd")
const L=preload("res://game/ui/localization.gd")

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

func right(layer: Dictionary) -> int:
	return range(3).filter(func(i): return layer.options[i].saves>0)[0]

func run() -> void:
	L.install()
	L.select_locale("en")
	DirAccess.remove_absolute(Journal.PATH)
	content()
	timing()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	DirAccess.remove_absolute(Journal.PATH)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d same bench checks: ten layers of waste, each opened by a measured gain." % checks)
	quit(0 if failures.is_empty() else 1)

func content() -> void:
	var data: Dictionary=Bench.file()
	check(data.layers.size()==10,"there are ten layers")
	var sizes: Array=data.layers.map(func(layer): return int(layer.seconds))
	check(range(9).all(func(i): return sizes[i]>sizes[i+1]) and sizes[0]>=120 and sizes[-1]<=3,"each layer is smaller, from minutes to seconds: "+str(sizes))
	check(Bench.seconds(data,0)==585.0 and Bench.seconds(data,10)==float(data.work),"without the ten layers only the work is left")
	for layer in data.layers:
		check(Text.has_both(layer.see) and Text.has_both(layer.change) and layer.options.size()==3 and layer.options.all(func(option): return Text.has_both(option.text) and Text.has_both(option.why)),"both languages: "+layer.change.en)
		check(layer.options.filter(func(option): return option.saves>0).size()==1 and int(layer.options[right(layer)].saves)==int(layer.seconds),"one change takes the layer away: "+layer.change.en)

	for lang in ["en","es"]:
		var at=func(pick: Callable) -> int: return data.layers.filter(func(layer):
			var lengths: Array=layer.options.map(func(option): return option.text[lang].length())
			return lengths[right(layer)]==pick.call(lengths)).size()
		var longest: int=at.call(func(sizes): return sizes.max())
		var shortest: int=at.call(func(sizes): return sizes.min())
		check(longest<=5 and shortest<=5,"the length of a change does not give it away (%s: %d longest, %d shortest of 10)" % [lang,longest,shortest])
	check(not data.layers[4].change.en.contains("one side") and data.layers[4].change.en.contains("once"),"the fifth change says what it is: one turn is left")

func timing() -> void:
	var data: Dictionary=Bench.file()
	var wrong: Array=[]
	var small: Array=[]
	for at in 10:
		for pick in 3:
			for units in Bench.SAMPLES:
				var said: String=Bench.verdict(Bench.timed(data,at,pick,units))
				if data.layers[at].options[pick].saves==0 and said in ["gain","loss"]: wrong.append([at,pick,units,said])
				if said=="loss" and units<Bench.SAMPLES[-1]: wrong.append([at,pick,units,said])
				if said=="gain" and data.layers[at].options[pick].saves<=0: wrong.append([at,pick,units])
				if units==Bench.SAMPLES[-1] and pick==right(data.layers[at]) and said!="gain": wrong.append([at,pick,units,said])
				if units==Bench.SAMPLES[-1] and pick!=right(data.layers[at]) and not said in ["none","loss"]: wrong.append([at,pick,units,said])
				if units==Bench.SAMPLES[0] and pick==right(data.layers[at]) and said!="gain": small.append(at)
	check(wrong.is_empty(),"no timing finds a gain that is not there, and the longest finds each that is: "+str(wrong))
	check(small.has(9) and not small.any(func(at): return at<5),"ten pumps prove the large gains and not the smallest: "+str(small))
	check(Bench.timed(data,9,0,50)==Bench.timed(data,9,0,50),"the same timing gives the same figures")
	for bad in [{},{"done":[],"pick":5,"units":0,"tries":0},{"done":[{"units":10}],"pick":-1,"units":0,"tries":0},{"done":[],"pick":-1,"units":7,"tries":0},{"done":range(11),"pick":-1,"units":0,"tries":0},[]]:
		check(not Journal.valid({"version":1,"notes":[],"practised":{},"bench":bad}),"a wrong bench is refused: "+str(bad))

func chart() -> Control:
	for part in game.session_panels.briefing.get_children(): if part.get_script()==Ui.PageChart: return part
	return null

func screen() -> void:
	var data: Dictionary=Bench.file()
	Journal.add("case/x","a note")
	root.size=Vector2i(1440,900)
	await settle()
	game.shell.open_door("Learn")
	await settle()
	var card: Button=game.shell.menu_box.get_children().filter(func(b): return b is Button and b.text.begins_with("The same bench, ten times"))[0]
	check(card.text.contains("0 of 10 done"),"the card on the Learn page counts the visits: "+card.text)
	card.pressed.emit()
	await settle()
	check(game.report_text.text.contains("Visit 1 of 10. One pump takes 585 seconds now.") and game.report_text.text.contains(data.layers[0].see.en) and game.report_text.text.contains("Not reviewed"),"the first visit shows the bench")
	# A change without a gain opens nothing.
	await press("Change%d" % range(3).filter(func(i): return data.layers[0].options[i].saves<0)[0])
	check(link("NextVisit")==null and link("Time250")!=null,"a change alone is no gain")
	await press("Time10")
	check(link("NextVisit")==null and link("Time50")!=null and link("Time250")!=null and not game.report_text.text.contains("takes longer than before"),"ten slower pumps are no proof, and longer timings stay open: "+game.report_text.text)
	await press("Time250")
	check(link("NextVisit")==null and game.report_text.text.contains("takes longer than before"),"and a loss opens no further layer")
	await press("PutBack")
	check(Bench.kept().done.is_empty() and Bench.kept().tries==1.0 and link("Change0")!=null,"it is put back and counted")
	for at in 10:
		await press("Change%d" % right(data.layers[at]))
		await press("Time10")
		if at==9:
			check(link("NextVisit")==null and game.report_text.text.contains("not a measured gain yet") and link("Time10")==null,"two seconds do not show in ten pumps")
			game.shell.open_door("Learn")
			await settle()
			Ui.show(game)
			await settle()
			check(game.report_text.text.contains("not a measured gain yet"),"a visit that was left goes on at the same place")
		for units in [50,250]: if link("NextVisit")==null: await press("Time%d" % units)
		check(link("NextVisit").text==("Show all ten changes" if at==9 else "Come back to the bench"),"a measured gain opens the next visit: %d" % (at+1))
		await press("NextVisit")
		check(Bench.kept().done.size()==at+1,"visit %d is kept on this device" % (at+1))
		if at in [0,8,9]: check(chart()!=null and game.report_scroll.get_global_rect().encloses(chart().get_global_rect()),"at 1440x900 the whole chart is seen without scrolling, visit %d: %s" % [at+1,game.report_scroll.get_global_rect()])
	var text: String=game.report_text.text
	check(data.layers.all(func(layer): return text.contains(layer.change.en)) and text.contains("585 seconds at first and takes 180 now") and text.contains("Changes you put back: 1"),"the end shows all ten changes")
	# One kind of number: the sentences add up the measured gains of the list.
	var gains: Array=Bench.kept().done.map(func(row): return snappedf(row.before-row.after,0.1))
	var sum=func(part: Array) -> String: return Ui.one(part.reduce(func(a,b): return a+b,0.0))
	check(text.contains("took away %s seconds and the last five %s, as you timed them" % [sum.call(gains.slice(0,5)),sum.call(gains.slice(5))]) and text.contains("The last one saved %s seconds" % Ui.one(gains[9])),"and how the gains became smaller, in the numbers of the list: "+text)
	check(text.contains("The first line and the chart"),"and it says which numbers are not measured")
	check(chart()!=null and game.session_panels.briefing.visible,"with the chart of the bench")
	L.select_locale("es")
	Ui.show(game)
	await settle()
	check(data.layers.all(func(layer): return game.report_text.text.contains(layer.change.es)) and game.report_text.text.contains("Los diez cambios"),"in Spanish too")
	var length: Callable=Ui.length
	check(L.f("Time %d pumps before and %d after (%s of work)",[10,10,length.call(12)]).contains("unos 12 minutos") and L.f("Time %d pumps before and %d after (%s of work)",[250,250,length.call(600)]).contains("unas 10 horas"),"minutes and hours each have their own article")
	L.select_locale("en")
	check(Journal.notes().size()==1,"the notes beside it are untouched")
	Ui.show(game)
	await settle()
	link("Again").grab_focus()
	check(link("Again").has_focus(),"the keys reach the button")
	await press("Again")
	check(Bench.kept()=={"done":[],"pick":-1.0,"units":0.0,"tries":0.0} and game.report_text.text.contains("Visit 1 of 10"),"the bench can begin again")
