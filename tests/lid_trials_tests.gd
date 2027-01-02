extends "res://tests/test_case.gd"
## ACC-6873 (#1694): a lid improved by about thirty trials of one change each; the notebook never claims more than the trials prove.
const Ui=preload("res://game/ui/lid_trials_ui.gd")
const Lid=preload("res://game/sim/lid_trials.gd")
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
	check(button!=null and not button.disabled,"the page offers "+node_name)
	if button!=null: button.pressed.emit()
	await settle()

func run() -> void:
	L.install()
	L.select_locale("en")
	learners()
	var began: int=Time.get_ticks_msec()
	second_check()
	print("second check: %d ms" % (Time.get_ticks_msec()-began))
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d lid trial checks: thirty trials of one change, and nothing claimed that they do not prove." % checks)
	quit(0 if failures.is_empty() else 1)

## The careful way: walk one setting up until the count rises, then the next. The careless way: back and forth on one setting.
func learners() -> void:
	var book: Dictionary=Lid.fresh()
	check(book.rows[0].count==0,"nothing works at first")
	for s in 6:
		var won:=false
		while not won and book.rows[-1].design[s]<8:
			var before: int=book.rows[-1].count
			book=Lid.change(book,s,1)
			won=book.rows[-1].count>before
	var trials: int=book.rows.size()-1
	check(book.rows[-1].count==6 and trials==30 and book.left.size()==1,"the careful learner reaches the end in %d trials" % trials)
	# the one exception: Clip length 8 was already proven by the failures at 1 to 7
	check(book.rows.slice(1).filter(func(row): return row.after==row.before).size()==1 and book.rows.all(func(row): return not row.repeat),"each other trial ruled something out")
	for i in range(1,book.rows.size()):
		check(range(6).filter(func(s): return book.rows[i].design[s]!=book.rows[i-1].design[s]).size()==1,"trial %d changes one thing" % i)
	var careless: Dictionary=Lid.fresh()
	for i in 40: careless=Lid.change(careless,0,1 if i%2==0 else -1)
	check(careless.rows[-1].count<6 and careless.left.size()>10000,"forty careless trials end nowhere")
	check(careless.rows[1].after<careless.rows[1].before and careless.rows.slice(3).all(func(row): return row.after==row.before and row.repeat),"a repeated trial rules nothing out")
	check(Ui.verdict(careless.rows[1]).begins_with("Well done") and not Ui.verdict(careless.rows[3]).contains("Well done"),"praise only for the first")
	check(Lid.change(Lid.fresh(),0,-1).rows.size()==1,"a step below 1 is no trial")

## A search of its own: every design that agrees with all the counts of the rows.
func search(rows: Array, design: Array, matched: Array, found: Dictionary) -> void:
	var at: int=design.size()
	if at==6:
		found.count+=1
		for s in 6: found.steps[s][design[s]]=true
		return
	for step in range(1,9):
		var next: Array=matched.duplicate()
		var fits:=true
		for r in rows.size():
			next[r]+=int(rows[r].design[at]==step)
			if next[r]>rows[r].count or next[r]+5-at<rows[r].count: fits=false; break
		if fits: search(rows,design+[step],next,found)

func second_check() -> void:
	var random:=RandomNumberGenerator.new()
	random.seed=1694
	for notebook in 30:
		var book: Dictionary=Lid.fresh()
		# random walks, some from near the answer so that much is proven
		var design: Array=range(6).map(func(s): return Lid.RIGHT[s] if random.randf()<float(notebook%3)*0.4 else random.randi_range(1,8))
		book=Lid.add(book,design)
		for i in random.randi_range(1,12): book=Lid.change(book,random.randi_range(0,5),[1,-1][random.randi_range(0,1)])
		var found: Dictionary={"count":0,"steps":range(6).map(func(_s): return {})}
		var none: Array=book.rows.map(func(_row): return 0)
		search(book.rows,[],none,found)
		var claimed: Array=range(6).map(func(_s): return range(1,9))
		for row in book.rows:
			for pair in row.ruled: for step in pair[1]: claimed[pair[0]].erase(step)
			for pair in row.proven: claimed[pair[0]]=[pair[1]]
		var true_open: Array=found.steps.map(func(steps): var keys: Array=steps.keys(); keys.sort(); return keys)
		check(claimed==true_open and found.count==book.left.size(),"notebook %d claims what its trials prove: %s, %s" % [notebook,claimed,true_open])

func screen() -> void:
	root.size=Vector2i(1440,900)
	await settle()
	game.shell.open_door("Learn")
	await settle()
	var cards: Array=game.shell.menu_box.get_children().filter(func(b): return b is Button and b.text.begins_with("A lid that does not leak"))
	check(cards.size()==1,"the Learn page has the lid")
	if cards.is_empty(): return
	cards[0].pressed.emit()
	await settle()
	var save: String=var_to_str(game.model.s)
	var text: Callable=func(): return game.report_text.text
	check(text.call().contains("Not reviewed") and text.call().contains("0 of 6") and link("Step_0_down").disabled,"it starts failing, and no step goes below 1")
	link("Step_0_up").grab_focus()
	await press("Step_0_up")
	check(link("Step_0_up").has_focus(),"the keys stay on the button")
	check(text.call().contains("Trial 1. Rim height from 1 to 2.") and text.call().contains("Rim height 2, Seal thickness 1") and text.call().contains("Well done") and text.call().contains("Rim height is not 2.") and text.call().contains("Rim height is not 1."),"the entry: "+text.call())
	await press("Step_0_down")
	await press("Step_0_up")
	check(text.call().contains("tried this exact lid before"),"a repeat is not praised")
	check(text.call().find("Trial 3.")<text.call().find("NOTEBOOK") and text.call().rfind("Trial 3.")>text.call().find("Trial 2."),"the latest trial stands above the notebook, and ends it")
	check(not text.call().to_lower().contains("hint"),"no hint")
	check(var_to_str(game.model.s)==save,"nothing is saved in the factory")
	var book: Dictionary=Lid.fresh()
	for i in 30: book=Lid.change(book,i%6,1)
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=size
		game.shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.max())
		game.shell.apply_settings()
		L.select_locale("es")
		Ui.show(game,book)
		await settle()
		for s in 6:
			var button: Button=link("Step_%d_up" % s)
			button.grab_focus()
			await settle()
			check(button.has_focus() and Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(button.get_global_rect()),"button %d can be reached at %s" % [s,size])
		var scroll: ScrollContainer=game.report_scroll
		check(game.report_text.size.x<=scroll.size.x and game.report_text.size.x>200,"the text is not cut at the side at %s: %s in %s" % [size,game.report_text.size,scroll.size])
		link("ReadBack").grab_focus()
		await settle()
		for i in 80: link("ReadBack").pressed.emit()
		await settle()
		check(scroll.scroll_vertical==0 and link("ReadBack").has_focus(),"the keys can read back to the first of thirty entries at %s" % size)
		link("ReadOn").pressed.emit()
		await settle()
		check(scroll.scroll_vertical>0,"and on again")
	check(game.report_text.text.contains("CUADERNO") and game.report_text.text.contains("Ensayo 30."),"in Spanish too")
	check(game.report_text.text.rfind("Ensayo 29.")<game.report_text.text.rfind("Ensayo 30."),"the newest entry is the last one, above the buttons")
	L.select_locale("en")
