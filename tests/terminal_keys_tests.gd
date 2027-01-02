extends "res://tests/terminal_screen_tests.gd"
## The keys and the hints of the container terminal (#1906, #1909): ACC-6627 to ACC-6631 and ACC-6634 to ACC-6636. A suite of its
## own, so that each stays well under the time limit.

func passed() -> String: return "PASS: terminal keys %d checks: ACC-6627 ACC-6628 ACC-6629 ACC-6630 ACC-6631 ACC-6634 ACC-6635 ACC-6636"

func parts() -> void:
	await with_the_keys_of_the_browser_test()
	await by_keys_alone()
	await every_line_by_keys()
	await every_driver_by_tab()
	await hints_of_the_first_shift()
	await the_hint_stays()
	await said_once_in_a_small_window()

func with_the_keys_of_the_browser_test() -> void:
	shell.remove_meta(Screen.PLAY)
	for spoiled in ["x",-3,2.5]:
		shell.settings.set_value("terminal","last_shift",spoiled)
		check(Screen.last_shift(shell)==1,"a spoiled setting begins with shift 1")
	shell.settings.set_value("terminal","last_shift",6)
	check(Screen.last_shift(shell)==6,"a new start of the game goes on with the last shift")
	if shell.settings.has_section("terminal"): shell.settings.erase_section("terminal")
	shell.save_settings()
	check(not FileAccess.get_file_as_string(shell.SETTINGS_PATH).contains("last_shift"),"nothing else leaves it")
	load("res://game/ui/calm_start.gd").turn(shell,true) # the browser test is a first launch
	shell.open_landing()
	await settle()
	var keys: String=RegEx.create_from_string("TO_TERMINAL = '([^']+)'").search(FileAccess.get_file_as_string("res://harness/web_smoke.py")).get_string(1)
	for key in keys.split(" "):
		await press_key(KEY_ENTER if key=="Enter" else KEY_TAB,key.begins_with("Shift"))
		await settle()
	check(shell.screen==Screen.PLAY and root.gui_get_focus_owner()==view().wait,"they end on Wait for the next event: %s, %s" % [shell.screen,root.gui_get_focus_owner()])
	await press_key(KEY_ENTER)
	check(shell.get_meta(Screen.PLAY).s.time>0,"and the shift goes on")
	var sign: String=RegEx.create_from_string("def terminal[\\s\\S]*?'view_settings.cfg', 0, '([^']+)'").search(FileAccess.get_file_as_string("res://harness/web_smoke.py")).get_string(1)
	check(FileAccess.get_file_as_string(shell.SETTINGS_PATH).contains(sign),"and leaves the sign that the browser test looks for: "+sign)
	load("res://game/ui/calm_start.gd").turn(shell,false)

## Tab until the focus is on it. Only key events move it.
func tab_to(control: Control) -> void:
	for step in 80:
		if root.gui_get_focus_owner()==control: return
		await press_key(KEY_TAB)
	check(false,"Tab reaches %s: the focus is on %s" % [control.name,root.gui_get_focus_owner()])

func enter_on(control: Control) -> void:
	await tab_to(control)
	await press_key(KEY_ENTER)

func button(caption: String) -> Button:
	var all: Array=shell.menu_box.find_children("*","Button",true,false)+shell.page_bar.get_children()+[shell.back_button]
	return all.filter(func(b): return b is Button and b.is_visible_in_tree() and b.text.begins_with(L.t(caption)))[0]

## #1906: from the Play page over a whole shift to the next one with nothing but keys.
func by_keys_alone() -> void:
	shell.remove_meta(Screen.PLAY)
	Save.clear()
	shell.settings.set_value("terminal","last_shift",3)
	shell.open_door("Play")
	await settle()
	await enter_on(button("Container terminal"))
	await settle()
	await enter_on(bar("Start the shift"))
	await settle()
	var yard=shell.get_meta(Screen.PLAY)
	var page=view()
	var all: Array=page.lanes+page.piles+[page.train]
	var shapes: Array=range(yard.s.trains.size()+1).map(func(i): return page.look(yard.s.boxes.map(func(box): return box.train).find(i if i<yard.s.trains.size() else Yard.NO_TRAIN)).shape)
	check(shapes==[0,1,2,4] and words().contains("square: train A · diamond: train B · plus: train C · two bars: R, by road"),"each destination has a shape, and the page names it: %s" % [shapes])
	# The arrows lead from one end to every lane, stack and the train, and the ring shows where one stands.
	var seen: Array=[page.lanes[0]]
	var at: int=0
	while at<seen.size():
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
			var next: Control=seen[at].find_valid_focus_neighbor(side)
			if next!=null and not next in seen: seen.append(next)
		at+=1
	check(all.all(func(one): return one in seen),"the arrows reach each lane, stack and the train")
	check(all.all(func(one): return one.get_theme_stylebox("focus").border_width_left>=3),"with a ring around the one in focus")
	await tab_to(page.lanes[0])
	await press_key(KEY_RIGHT)
	check(root.gui_get_focus_owner()==page.lanes[1],"an arrow goes to the next lane")
	var twin=Yard.new()
	twin.start(yard.s.site,3)
	var steps: int=0
	var before: int=failures.size()
	while shell.screen==Screen.PLAY and steps<400 and failures.size()==before:
		steps+=1
		while not twin.s.over and not twin.crane_free(): twin.advance_to_next()
		var choice=Plays.pick(twin,"ahead",RandomNumberGenerator.new())
		if choice==null:
			twin.advance_to_next()
			await enter_on(page.wait)
			continue
		var from: int=twin.s.boxes[choice.box].place
		twin.act(choice)
		await enter_on(place(page,yard,from,choice.box))
		await enter_on(place(page,yard,choice.to,choice.box))
	await settle()
	while not twin.s.over: twin.advance_to_next()
	check(shell.screen==Screen.RESULT and var_to_str(twin.s)==var_to_str(yard.s),"a whole shift with keys only is the shift of the rules, after %d steps" % steps)
	await enter_on(button("Other containers stood"))
	await settle()
	check(shell.screen==Screen.JOURNEY,"a late container opens its journey")
	await enter_on(bar("Back to the result"))
	await settle()
	await enter_on(bar("Next shift"))
	await settle()
	check(shell.screen==Screen.PLAY and shell.get_meta(Screen.PLAY).s.number==4,"and the next shift begins")
	await enter_on(shell.back_button)
	await settle()
	check(shell.screen=="door_Play","Back leaves by key")
	Save.clear()
	if shell.settings.has_section("terminal"): shell.settings.erase_section("terminal")

## Presses a key until it changes nothing any more, and returns what was read: its first and its last pixel stood in view at
## some moment. One press never moves the page by more than its height, so the middle did too.
func lines_seen(key: int) -> Array:
	var tops: Array=[]
	var ends: Array=[]
	var lines: Array=shell.menu_box.find_children("*","Control",true,false)
	for press in 300:
		var room: Rect2=shell.menu_scroll.get_global_rect().grow(1)
		for line in lines:
			var spot: Rect2=line.get_global_rect()
			if not line in tops and spot.position.y>=room.position.y and spot.position.y<=room.end.y: tops.append(line)
			if not line in ends and spot.end.y>=room.position.y and spot.end.y<=room.end.y: ends.append(line)
		var was: Array=[shell.menu_scroll.scroll_vertical,root.gui_get_focus_owner()]
		await press_key(key)
		if was==[shell.menu_scroll.scroll_vertical,root.gui_get_focus_owner()]: return tops.filter(func(line): return line in ends)
	check(false,"the key never comes to an end")
	return []

## ACC-6636: the three pages of text, read to the last line with the arrows alone and with Page Down alone, and back up.
func every_line_by_keys() -> void:
	shell.set_meta("real_text_scale",true)
	var longer: int=0
	var yard=await begin(2)
	Plays.play(yard,"near",2) # one shift for all pages: the Ghost plays it only once
	for window in [Vector2i(1440,900),Vector2i(800,600),Vector2i(844,390)]:
		root.size=window
		shell.settings.set_value("accessibility","locale","en" if window.x==1440 else "es")
		shell.settings.set_value("accessibility","menu_text_size",16 if window.x==1440 else 24)
		shell.apply_settings()
		for page in Screen.TEXT_PAGES:
			for key in [KEY_DOWN,KEY_PAGEDOWN]:
				shell.remove_meta(Screen.PLAY)
				Save.clear()
				if page==Screen.START: Screen.open(shell)
				else:
					shell.set_meta(Screen.PLAY,yard)
					Screen.show_result(shell)
					if page==Screen.JOURNEY: Screen.show_journey(shell,yard.result().missed[0].box)
				await settle(6)
				var at: String="%s %s %s" % [window,page,OS.get_keycode_string(key)]
				longer+=int(shell.menu_scroll.get_v_scroll_bar().max_value>shell.menu_scroll.size.y+1)
				await lines_seen(KEY_UP if key==KEY_DOWN else KEY_PAGEUP) # a page opens on its first button, which may stand below its first lines
				var seen: Array=await lines_seen(key)
				var missed: Array=shell.menu_box.find_children("*","Label",true,false).filter(func(line): return not line in seen)
				check(missed.is_empty(),"%s: every line comes into view, not: %s" % [at,missed.map(func(line): return line.text)])
				if key==KEY_DOWN:
					check(root.gui_get_focus_owner()==shell.page_bar.get_children().filter(func(one): return one is Button).back(),"%s: the arrows end on the last button: %s" % [at,root.gui_get_focus_owner()])
					seen=await lines_seen(KEY_UP)
					check(root.gui_get_focus_owner()==shell.back_button and shell.menu_scroll.scroll_vertical==0,"%s: and lead back to the top" % at)
				else:
					await lines_seen(KEY_PAGEUP)
					check(shell.menu_scroll.scroll_vertical==0,"%s: Page Up leads back to the top" % at)
	check(longer>=12,"most of these pages are longer than the window: %d of 18" % longer)
	shell.remove_meta("real_text_scale")
	root.size=Vector2i(1440,900)
	shell.settings.set_value("accessibility","locale","en")
	shell.settings.set_value("accessibility","menu_text_size",16)
	shell.apply_settings()
	await settle(6)

## ACC-6627: once round with Tab, and every driver who waits was on the way, in the order of the page; who has left is not.
func every_driver_by_tab() -> void:
	for window in [Vector2i(1440,900),Vector2i(844,390)]:
		root.size=window
		await settle(6)
		await begin_by_the_clock()
		var page=view()
		var most: int=0
		while page.yard.result().back+page.yard.result().empty==0 or page.yard.s.time<3600:
			page.wait.grab_focus()
			await press_key(KEY_ENTER)
			var here: Array=page.waiters.get_children().filter(func(line): return line.visible)
			if here.size()==most: continue
			most=here.size()
			var met: Array=[]
			for step in 40:
				await press_key(KEY_TAB)
				var now: Control=root.gui_get_focus_owner()
				if now==page.wait: break
				if page.waiters.is_ancestor_of(now): met.append(now)
			check(met==here and root.gui_get_focus_owner()==page.wait,"%s at %s: Tab meets the %d drivers who wait: %s" % [window,page.headline(),here.size(),met])
	root.size=Vector2i(1440,900)
	await settle(6)
	Save.clear()

func hint_line() -> String:
	var line: Label=shell.page_bar.get_node_or_null("Hint")
	return line.text if line!=null and line.is_visible_in_tree() else ""

func wait_for(start: String) -> void:
	while shell.screen==Screen.PLAY and not hint_line().contains(start) and shell.get_meta(Screen.PLAY).s.time<6000:
		view().wait.pressed.emit()
	await settle(2)

## Chooses a container and puts it on the first stack that takes it.
func put_away(box: int) -> void:
	var yard=shell.get_meta(Screen.PLAY)
	var page=view()
	place(page,yard,yard.s.boxes[box].place,box).pressed.emit()
	for i in yard.s.stacks.size():
		if yard.goal_problem(box,yard.s.stacks[i].part).is_empty():
			page.piles[i].pressed.emit()
			return

## A crane at work at a stack keeps its other containers where they are for a while.
func when_free(box: int) -> void:
	var yard=shell.get_meta(Screen.PLAY)
	while shell.screen==Screen.PLAY and not yard.pick_problem(box).is_empty(): view().wait.pressed.emit()

func named(name: String) -> int: return shell.get_meta(Screen.PLAY).s.boxes.map(func(box): return box.name).find(name)

## #1909: placing, then digging, then a driver without a booking, each once, in the first shift only.
func hints_of_the_first_shift() -> void:
	if shell.settings.has_section("terminal"): shell.settings.erase_section("terminal")
	var yard=await begin(1)
	var comes: Array=yard.s.trucks.filter(func(truck): return not truck.collects).map(func(truck): return truck.arrives)
	var calls: Array=yard.s.trucks.filter(func(truck): return truck.collects).map(func(truck): return truck.arrives)
	var first_train: int=yard.s.site.shift.trains[0].arrives
	check(comes.min()<first_train and first_train<calls.min() and yard.over(named("A2"))>0,"the first shift brings placing, then digging, then a driver: %d, %d, %d" % [comes.min(),first_train,calls.min()])
	check(hint_line()=="","no hint before there is something to do: "+hint_line())
	await wait_for("A truck brings")
	check(hint_line()=="A truck brings B5: choose it in its lane, then the stack where it should stand.","placing comes first: "+hint_line())
	var before: String=var_to_str(yard.s)
	var switch: Button=shell.menu_box.get_node("Hints")
	switch.grab_focus()
	await press_key(KEY_ENTER)
	check(hint_line()=="" and switch.text=="Turn hints on" and var_to_str(yard.s)==before,"the keyboard switches hints off, and the yard is as before")
	check(not shell.settings.get_value("terminal","hints",true) and FileAccess.get_file_as_string(shell.SETTINGS_PATH).contains("hints=false"),"and that stays")
	await press_key(KEY_ENTER)
	check(hint_line().begins_with("A truck brings B5") and switch.text=="Turn hints off","and on again")
	L.select_locale("es")
	view().refresh()
	check(hint_line().begins_with("Un camión trae B5"),"Spanish: "+hint_line())
	L.select_locale("en")
	put_away(named("B5"))
	check(not hint_line().begins_with("A truck brings"),"placed once, the hint is gone: "+hint_line())
	while yard.train_here()<0: view().wait.pressed.emit()
	check(hint_line()=="","a wanted container with nothing but wanted ones on it needs no hint: "+hint_line())
	place(view(),yard,yard.s.boxes[named("A1")].place,named("A1")).pressed.emit()
	view().train.pressed.emit()
	await wait_for("is wanted")
	check(hint_line().contains("is wanted, but") and yard.train_here()==0,"then digging, when the train is here: "+hint_line())
	var first_top: String=hint_line().get_slice("but ",1).get_slice(" stands",0)
	put_away(named(first_top))
	await wait_for("A driver has come")
	var called_for: String=hint_line().get_slice("come for ",1).get_slice(" without",0)
	check(called_for.begins_with("R") and yard.in_lane(named(called_for)) and hint_line().contains("bring it to this driver before "),"then the driver, once one stands in a lane: "+hint_line())
	check(yard.s.log.any(func(record): return record.reason=="moved"),"after the dig")
	# A shift that is read again from its file has the same hint.
	var said_before: String=hint_line()
	shell.remove_meta(Screen.PLAY)
	shell.open_title()
	await settle()
	Screen.open(shell)
	await settle()
	check(hint_line()==said_before,"a saved shift keeps its place in the hints: "+hint_line())
	yard=shell.get_meta(Screen.PLAY)
	var wanted: int=named(hint_line().get_slice("come for ",1).get_slice(" without",0))
	for tries in 3:
		if yard.over(wanted)==0: break
		var top: int=yard.stack_at(yard.s.boxes[wanted].place).boxes.back()
		when_free(top)
		put_away(top)
	when_free(wanted)
	place(view(),yard,yard.s.boxes[wanted].place,wanted).pressed.emit()
	view().lanes[yard.waiting().map(func(i): return yard.s.trucks[i].box).find(wanted)].pressed.emit()
	while yard.s.boxes[wanted].place!=Yard.AWAY and shell.screen==Screen.PLAY: view().wait.pressed.emit()
	var seen: Array=[]
	while shell.screen==Screen.PLAY:
		seen.append(hint_line())
		view().wait.pressed.emit()
	check(yard.s.boxes[wanted].place==Yard.AWAY and seen.all(func(line): return line==""),"each problem solved once, no hint comes again: %s" % [seen.filter(func(line): return line!="")])
	await begin(2)
	view().wait.pressed.emit()
	check(hint_line()=="" and not shell.menu_box.has_node("Hints"),"the second shift has none")
	Save.clear()
	if shell.settings.has_section("terminal"): shell.settings.erase_section("terminal")

## #2246: the next problem waits, so a player who has not solved one reads at every step what is missing.
func the_hint_stays() -> void:
	var yard=await begin(1)
	await wait_for("A truck brings")
	var without: Array=[]
	while yard.s.time<yard.latest(yard.s.trucks[0]):
		if not yard.waiting().is_empty() and not hint_line().begins_with("A truck brings"): without.append(view().headline())
		view().wait.pressed.emit()
	check(without.is_empty(),"the hint for placing stays until one is placed: %s" % [without])
	yard=await begin(1)
	await wait_for("A truck brings")
	put_away(yard.s.trucks[yard.waiting()[0]].box)
	await wait_for("Drivers will soon come")
	check(hint_line().begins_with("Drivers will soon come for containers that stand under others. Try it before: put ") and not yard.s.trucks.any(func(truck): return truck.collects and truck.came>=0),"no train needs a dig now and a driver is kept: the page says what is missing: "+hint_line())
	L.select_locale("es")
	view().refresh()
	check(hint_line().begins_with("Pronto vendrán conductores"),"Spanish: "+hint_line())
	L.select_locale("en")
	view().refresh()
	var top: int=named(hint_line().get_slice("put ",1).get_slice(" on",0))
	check(yard.over(top)==0 and yard.pick_problem(top).is_empty(),"and names one that can be lifted")
	put_away(top)
	await wait_for("A driver has come")
	check(hint_line().begins_with("A driver has come") and yard.s.trucks.filter(func(truck): return truck.collects and truck.came>=0).size()==1,"done as told, and the first driver comes: "+hint_line())
	Save.clear()
	if shell.settings.has_section("terminal"): shell.settings.erase_section("terminal")

func times_said(text: String) -> int: return words().split("\n").count(text)

func said_once_in_a_small_window() -> void:
	shell.set_meta("real_text_scale",true)
	root.size=Vector2i(844,390)
	await settle(6)
	var yard=await begin(1)
	var page=view()
	while page.hint().is_empty(): page.wait.pressed.emit()
	await settle()
	var hint: String=page.hint()
	check(times_said(hint)==1 and page.said.text==hint,"a new hint is said once, in the line that stays in view: %d" % times_said(hint))
	page.train.pressed.emit()
	check(page.said.text=="Choose a container first." and times_said(hint)==1,"when other words take that line, the hint stands above the yard: %d" % times_said(hint))
	page.choose(yard.s.trucks[yard.waiting()[0]].box)
	check(page.said.text.begins_with("You chose") and times_said(hint)==1,"and stays there: %d" % times_said(hint))
	var switch: Button=shell.menu_box.get_node("Hints")
	switch.pressed.emit()
	check(times_said(hint)==0,"switched off, it is nowhere")
	switch.pressed.emit()
	check(times_said(hint)==1,"and on again, once: %d" % times_said(hint))
	switch.pressed.emit()
	check(times_said(hint)==0 and not page.said.text.is_empty(),"off at once after it was said: "+page.said.text)
	shell.remove_meta("real_text_scale")
	root.size=Vector2i(1440,900)
	await settle(6)
	Save.clear()
	if shell.settings.has_section("terminal"): shell.settings.erase_section("terminal")
