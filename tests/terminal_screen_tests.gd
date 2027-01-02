extends "res://tests/test_case.gd"
## The page of the container terminal (#2222, #2225, #2227, #2230, #2235, #2241): ACC-6607 to ACC-6609, ACC-6612, ACC-6617, ACC-6621, ACC-6625, ACC-6626 for #1906 ACC-6627 to ACC-6629, and for #1909 ACC-6630 and ACC-6631.
const L=preload("res://game/ui/localization.gd")
const Screen=preload("res://game/ui/terminal_screen.gd")
const Ghost=preload("res://game/sim/terminal/ghost.gd")
const Yard=preload("res://game/sim/terminal/yard.gd")
const Save=preload("res://game/sim/terminal/terminal_save.gd")
const Plays=preload("res://tests/terminal_plays.gd")

var game
var shell

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	shell=game.shell
	Save.folder="user://terminal_screen_tests_%d" % Time.get_ticks_usec()
	every_sentence_has_spanish()
	await the_way_in()
	await what_a_place_costs()
	await by_hand("key")
	await by_hand("finger")
	await by_hand("pad")
	await drivers_who_wait()
	await a_whole_shift()
	await why_late()
	await beside_the_ghost()
	await leave_and_return()
	await close_and_go_on()
	await with_the_keys_of_the_browser_test()
	await by_keys_alone()
	await hints_of_the_first_shift()
	await the_hint_stays()
	await said_once_in_a_small_window()
	await it_fits()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: terminal screen %d checks: ACC-6607 ACC-6608 ACC-6609 ACC-6612 ACC-6617 ACC-6621 ACC-6625 ACC-6626 ACC-6627 ACC-6628 ACC-6629 ACC-6630 ACC-6631 ACC-6634 ACC-6635" % checks)
	quit(0 if failures.is_empty() else 1)

func view(): return shell.menu_box.get_node("Terminal")
func words() -> String: return "\n".join(shell.find_children("*","Label",true,false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text))
## The lines and the buttons of a page, without those below it.
func all_words() -> String: return words()+"\n"+"\n".join(shell.menu_box.get_children().filter(func(b): return b is Button).map(func(b): return b.text))
func bar(caption: String) -> Button: return shell.page_bar.get_children().filter(func(b): return b is Button and b.text==L.t(caption))[0]

func begin(number: int=1):
	Screen.begin(shell,Yard.Site.read(Screen.FIRST).site,number)
	await settle()
	return shell.get_meta(Screen.PLAY)

func every_sentence_has_spanish() -> void:
	var found:=RegEx.create_from_string("L\\.[tf]\\(\"((?:[^\"\\\\]|\\\\.)+)\"")
	var said:=RegEx.create_from_string("return \"([A-Z][^\"]+)\"")
	var keys: Dictionary={}
	for hit in found.search_all(FileAccess.get_file_as_string("res://game/ui/terminal_screen.gd")): keys[hit.get_string(1)]=true
	for file in ["yard.gd","terminal_site.gd","terminal_save.gd"]: for hit in said.search_all(FileAccess.get_file_as_string("res://game/sim/terminal/"+file)): keys[hit.get_string(1)]=true
	for text in Screen.SHORT.values()+Screen.SHORT.keys()+[Ghost.RULE]+Screen.MISSED.values()+Screen.HELD.values()+Screen.STEPS.values()+Screen.SHAPES+[Screen.FIRST_WORDS,Screen.SAVED,Screen.UNSAVED,Save.DAMAGED,"The saved shift could not be read.","The saved shift was made by another version of the game.","The saved shift is damaged, or the rules have changed since it was saved."]: keys[text]=true
	for text in RegEx.create_from_string("\\[\"(Trucks bring[\\s\\S]*?)\\]:").search(FileAccess.get_file_as_string("res://game/ui/terminal_screen.gd")).get_string(1).trim_suffix("\"").split("\",\n\t\t\""): keys[text]=true
	check(keys.size()>90,"the texts were found: %d" % keys.size())
	for text in keys: check(L.has_spanish(text),"has Spanish: "+text)
	L.select_locale("es")
	check(L.dynamic("Part 3 lies outside the site.")=="La pieza 3 está fuera de la terminal." and L.dynamic("Train B has more containers than places.")=="El tren B tiene más contenedores que sitios.","a sentence about a damaged site is translated with its number")
	L.select_locale("en")

func the_way_in() -> void:
	shell.open_door("Play")
	await settle()
	var card: Button=shell.menu_box.get_children().filter(func(b): return b is Button and b.text.begins_with("Container terminal"))[0]
	card.pressed.emit()
	await settle()
	check(shell.screen==Screen.START and words().contains("no forecast for a real site") and words().contains("invented"),"the first page says what is invented and that it is training")
	check(root.gui_get_focus_owner()==bar("Start the shift"),"and stands on its button")
	shell.back_button.pressed.emit()
	await settle()
	check(shell.screen=="door_Play","Back leads to Play")
	Screen.open(shell)
	await settle()
	bar("Start the shift").pressed.emit()
	await settle()
	check(shell.screen==Screen.PLAY and shell.message.text=="Time 06:00 · Next departure: train A at 07:10, cut-off 07:05","time and next departure stand above the yard: "+shell.message.text)
	check(not shell.menu_box.is_ancestor_of(shell.message) and not shell.menu_box.is_ancestor_of(view().said),"and outside what scrolls")

## Shift 1 by the clock alone, as on a site that does not wait for the player.
func begin_by_the_clock():
	var yard=await begin()
	yard.s.site.shift.erase("one_problem_at_a_time")
	return yard

## A yard with known stacks: A1 and B1 on stack 1, the rest as it came is taken away.
func planted():
	var yard=await begin_by_the_clock()
	for stack in yard.s.stacks: stack.boxes=[]
	for box in yard.s.boxes: if box.place>0: box.place=Yard.ROAD
	yard.s.events=yard.s.events.filter(func(event): return event.kind!="truck_in" or not yard.s.trucks[event.who].collects)
	for row in [[0,0],[0,6],[1,12],[1,13],[1,7],[2,8]]: # A1 B1 | C1 C2 B2 | B3
		yard.s.stacks[row[0]].boxes.append(row[1])
		yard.s.boxes[row[1]].place=yard.s.stacks[row[0]].part
	view().kept.text=Screen.UNSAVED # no choices lead to this yard, so it cannot be saved; that is said only once
	view().refresh()
	await settle()
	check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(view().wait.get_global_rect()),"a new page stands on the screen")
	return yard

func what_a_place_costs() -> void:
	var yard=await planted()
	var page=view()
	check(page.piles[0].accessibility_description=="from the top: B1; A1 · on top of it: 1 · leaves before one that stands on it","a screen reader hears what is buried: "+page.piles[0].accessibility_description)
	check(page.piles[0].boxes[0].on_top==1 and page.piles[0].boxes[0].first and page.piles[0].boxes[1].on_top==0,"A1 is marked with the number on it and the sign that B1 must step aside")
	check(page.piles[1].boxes[0].on_top==2 and not page.piles[1].boxes[0].first and page.piles[1].boxes[1].on_top==1,"C1 and C2 are buried, and nothing needs to step aside")
	# The page shows the yard's own count.
	for i in 5: for one in yard.s.stacks[i].boxes: check(page.piles[i].boxes[yard.s.stacks[i].boxes.find(one)].on_top==yard.lifts(one)-1,"the page shows the count of the yard")
	var before: String=var_to_str(yard.s)
	page.piles[2].pressed.emit()
	check(page.held==8 and page.said.text.begins_with("You chose B3."),"B3 is in the hand")
	check(page.piles[0].under.text=="6 min\nBuries 2\n! At least +1 lift" and page.piles[0].warns=="!","before it is put down the page says what it buries: "+page.piles[0].under.text)
	check(page.piles[3].under.text=="6 min\nBuries none" and page.piles[3].warns=="","an empty stack buries nothing: "+page.piles[3].under.text)
	check(page.piles[1].under.text=="Full" and page.piles[1].accessibility_description.contains("This stack is full."),"a full one says so")
	check(page.piles[0].accessibility_description.contains("At least +1 lift") and page.train.accessibility_description.contains("No train on the track"),"and a screen reader hears the same")
	page.piles[1].pressed.emit()
	check(page.said.text=="This stack is full." and page.held==8,"a refused place says why")
	page.train.pressed.emit()
	check(page.said.text=="No train stands on the track.","the track too: "+page.said.text)
	page.piles[2].pressed.emit()
	check(page.held==-1 and var_to_str(yard.s)==before,"looking, choosing and refusals change nothing in the yard")
	page.piles[4].pressed.emit()
	check(page.said.text=="This stack is empty.","an empty stack has nothing to choose")
	page.lanes[0].pressed.emit()
	check(page.said.text=="This lane is empty.","nor has an empty lane")
	page.train.pressed.emit()
	check(page.said.text=="Choose a container first.","the train needs a container")
	# The hidden arrival times are nowhere on the page.
	var seen: String=words()
	for truck in yard.s.trucks: truck.arrives+=600
	page.refresh()
	check(words()==seen,"the page does not show when a truck will come")

func press_key(key: int, shift: bool=false) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=key
		event.physical_keycode=key
		event.shift_pressed=shift
		event.pressed=down
		root.push_input(event)
	await settle(2)

func tap(control: Control, finger: bool) -> void:
	if shell.menu_scroll.is_ancestor_of(control): shell.menu_scroll.ensure_control_visible(control)
	await settle(2)
	for down in [true,false]:
		if finger:
			var touch:=InputEventScreenTouch.new()
			touch.position=control.get_global_rect().get_center()
			touch.pressed=down
			root.push_input(touch)
		var mouse:=InputEventMouseButton.new()
		if finger: mouse.device=InputEvent.DEVICE_ID_EMULATION
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.position=control.get_global_rect().get_center()
		mouse.global_position=mouse.position
		mouse.pressed=down
		root.push_input(mouse)
	await settle(2)

func pad(button: int) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=button
		event.pressed=down
		Input.parse_input_event(event)
		await settle(2)

## The same lift, B1 from stack 1 to stack 4 and then A1 to stack 5, with each way to play.
func by_hand(how: String) -> void:
	var yard=await planted()
	var page=view()
	for lift in [[0,3],[0,4]]:
		match how:
			"finger":
				await tap(page.piles[lift[0]],true)
				await tap(page.piles[lift[1]],false)
			_:
				page.piles[lift[0]].grab_focus()
				await settle(2)
				if how=="key": await press_key(KEY_ENTER)
				else: await pad(JOY_BUTTON_A)
				for step in lift[1]-lift[0]:
					if how=="key": await press_key(KEY_RIGHT)
					else: await pad(JOY_BUTTON_DPAD_RIGHT)
				check(root.gui_get_focus_owner()==page.piles[lift[1]],"%s: the arrows walk along the stacks" % how)
				if how=="key": await press_key(KEY_ENTER)
				else: await pad(JOY_BUTTON_A)
		if lift[1]==3:
			check(yard.s.cranes[0].box==6 and page.said.text=="A crane takes B1." and page.cranes.text=="Crane 1: B1 to stack 4 until 06:06 · Crane 2: free",how+": the crane has B1: "+page.cranes.text)
			await tap(page.wait,false)
	check(yard.s.stacks[3].boxes==[6] and yard.s.log.filter(func(one): return one.reason=="moved").size()>=1 and yard.s.boxes[0].place!=yard.s.stacks[0].part,how+": both were moved: %s, %s, %s" % [page.said.text,page.headline(),yard.s.stacks])

## The planted yard with R1 under B3 on stack 3 and R2 on stack 4. Drivers come for both in the same second, then a truck brings A4.
func planted_drivers():
	var yard=await planted()
	for row in [[2,18],[3,19]]:
		yard.s.stacks[row[0]].boxes.push_front(row[1])
		yard.s.boxes[row[1]].place=yard.s.stacks[row[0]].part
	yard.s.events=yard.s.events.filter(func(event): return event.kind!="truck_in")
	for call in [[18,60],[19,60],[3,120]]:
		for i in yard.s.trucks.size(): if yard.s.trucks[i].box==call[0]: Yard.Events.add(yard.s.events,call[1],"truck_in",i)
	view().refresh()
	await settle()
	return yard

func drivers_who_wait() -> void:
	var yard=await planted_drivers()
	var page=view()
	check(page.nobody.visible and page.waiters.get_child_count()==0 and words().contains("No driver is waiting."),"nobody waits yet")
	check(page.piles[2].accessibility_description.contains("R1 · on top of it: 1 · a driver may ask for it at any time"),"R1 may be wanted, and that is said: "+page.piles[2].accessibility_description)
	page.piles[0].pressed.emit()
	check(page.piles[3].under.text=="7 min\nBuries 1\n? By road: 1" and page.piles[3].warns=="?","what nobody can know has a sign of its own: "+page.piles[3].under.text)
	page.piles[0].pressed.emit()
	page.wait.pressed.emit()
	page.wait.pressed.emit()
	await settle()
	check(yard.s.time==120 and page.said.text=="06:02 A truck brings A4.","the third truck is here: "+page.said.text)
	var lines: Array=page.waiters.get_children().map(func(line): return line.text)
	check(lines==["Collects R1 · it stands on stack 3 · on top of it: 1 · here for 1 min · waits until 06:41","Collects R2 · it stands on stack 4 · here for 1 min · waits until 06:41","Brings A4 · here for 0 min · waits until 06:42 · behind the gate"],"who waits, for what and for how long: %s" % [lines])
	check(not page.nobody.visible and page.waiters.get_child(0).accessibility_name==lines[0],"a screen reader hears the same")
	check(page.lanes[0].accessibility_description=="Collects R1 · waits until 06:41" and page.lanes[0].boxes[0].awaited,"the lane shows what the driver wants: "+page.lanes[0].accessibility_description)
	check(page.piles[2].boxes[0].first and page.piles[2].boxes[0].called and page.piles[2].accessibility_description.contains("its driver is here"),"and the container shows that its driver is here")
	check(words().contains("Extra lifts that this yard still costs, at least: 2."),"B1 over A1 and B3 over R1")
	# The keyboard alone: down the list, and the second driver gets the container.
	var before: String=var_to_str(yard.s)
	page.waiters.get_child(0).grab_focus()
	await press_key(KEY_ENTER)
	check(page.said.text=="R1 is buried on stack 3. Lifts until it hangs on the crane: 2." and var_to_str(yard.s)==before,"a buried one says how deep: "+page.said.text)
	await press_key(KEY_DOWN)
	check(root.gui_get_focus_owner()==page.waiters.get_child(1),"the arrows walk along the list")
	await press_key(KEY_ENTER)
	check(page.held==19 and page.lanes[1].under.text=="7 min to hand it over" and page.said.text.contains("the lane of its driver"),"R2 is chosen: %s, %s" % [page.lanes[1].under.text,page.said.text])
	page.lanes[0].pressed.emit()
	check(page.said.text=="This driver has come for R1." and page.held==19,"the other driver does not want it")
	page.train.pressed.emit()
	check(page.said.text=="This container leaves by road, with its driver." and var_to_str(yard.s)==before,"nor does a train take it")
	await press_key(KEY_ENTER)
	check(yard.s.cranes[0].box==19 and page.cranes.text.begins_with("Crane 1: R2 to its driver until 06:0"),"a second press hands it over: "+page.cranes.text)
	# The other crane digs, with a finger; then a press on the lane does both.
	await tap(page.piles[2],true)
	await tap(page.piles[4],false)
	check(page.said.text.contains("B3 stands on stack 5."),"dug out: "+page.said.text)
	page.wait.pressed.emit()
	check(yard.s.boxes[19].place==Yard.AWAY and page.said.text.contains("R2 leaves with its driver."),"R2 is away: "+page.said.text)
	await tap(page.lanes[0],true)
	await tap(page.lanes[0],false)
	while yard.s.boxes[18].place!=Yard.AWAY and yard.s.time<4000: page.wait.pressed.emit()
	check(yard.result().road.left==2 and page.waiters.get_children().filter(func(line): return line.visible).size()<=1,"both drivers are served")
	# A full yard: the page says that R1 cannot be reached, and no place offers a sign that it cannot keep.
	yard=await planted_drivers()
	page=view()
	yard.advance(60)
	for stack in yard.s.stacks: while stack.boxes.size()<3: stack.boxes.append(9)
	page.refresh()
	page.press_truck(yard.waiting()[0])
	check(page.said.text.contains("too little room to reach it"),"a full yard: "+page.said.text)
	page.held=8
	page.refresh()
	check(page.piles.all(func(pile): return pile.warns==""),"a full stack carries no warning, because it is refused anyway")
	# Nobody is served: the drivers leave, and the words blame nobody.
	yard=await planted_drivers()
	page=view()
	page.lanes[0].grab_focus()
	while yard.result().empty<2: page.wait.pressed.emit()
	check(words().contains("The driver who came for R") and yard.s.boxes[18].missed=="missed_driver","who leaves with empty hands is in the news: "+page.said.text)
	L.select_locale("es")
	page.refresh()
	yard.act({"box":8,"to":yard.s.stacks[4].part})
	check(page.crane_text(0)=="Grúa 1: B3 a la pila 5 hasta las "+page.clock(yard,yard.s.cranes[0].until),"Spanish: "+page.crane_text(0))
	yard.s.cranes[0].to=yard.track
	check(page.crane_text(0).contains("B3 al tren hasta las"),"Spanish: "+page.crane_text(0))
	L.select_locale("en")

func a_whole_shift() -> void:
	var yard=await begin(3)
	var twin=Yard.new()
	twin.start(yard.s.site,3)
	var steps: int=0
	while shell.screen==Screen.PLAY and steps<400:
		steps+=1
		var page=view()
		# Both yards get the same choices; the page waits by itself while every crane works.
		while not twin.s.over and not twin.crane_free(): twin.advance_to_next()
		var choice=Plays.pick(twin,"ahead",RandomNumberGenerator.new())
		if choice==null:
			twin.advance_to_next()
			page.wait.pressed.emit()
			continue
		var from: int=twin.s.boxes[choice.box].place
		twin.act(choice)
		place(page,yard,from,choice.box).pressed.emit()
		place(page,yard,choice.to,choice.box).pressed.emit()
	await settle()
	while not twin.s.over: twin.advance_to_next()
	check(shell.screen==Screen.RESULT and var_to_str(twin.s)==var_to_str(yard.s),"a whole shift on the page is the shift of the rules, after %d steps" % steps)
	var seen: String=all_words()
	var result: Dictionary=yard.result()
	for text in ["What left","What waited","What was not away on time","By road: %d of 4 containers left with their drivers." % result.road.left,"Train A to Ashmere: left with %d of 6 containers." % result.trains[0].left,"Trucks at the gate: 13.","Extra lifts, from one stack to another: %d." % result.extra,"no forecast for a real site"]: check(seen.contains(text),"the result says: "+text)
	for one in result.missed: check(seen.contains(yard.s.boxes[one.box].name),"and names each that missed its train")
	check((result.missed.is_empty())==seen.contains("Nothing. Every container left on time."),"or says that none did")
	# Shift 3 played by this plan, to the second: another computer or a change of the rules would show here.
	check([result.missed.map(func(one): return yard.s.boxes[one.box].name),result.waited,result.longest,result.extra]==[["A2","A3"],2885,798,10],"the numbers of shift 3: %s" % [[result.missed.map(func(one): return yard.s.boxes[one.box].name),result.waited,result.longest,result.extra]])
	# A shift in which nobody does anything: every reason has words, and nobody is blamed.
	yard=await begin_by_the_clock()
	var page=view()
	while shell.screen==Screen.PLAY: page.wait.pressed.emit()
	check(all_words().count("could not wait longer and had taken it back")+all_words().count("still on its truck at the gate")==9 and all_words().contains("Drivers who could not wait longer and drove back: 9."),"nine drivers left: "+all_words())
	check(all_words().count("Other containers stood on top of")+all_words().count("stood free and was not loaded")==9,"and nine containers never left the yard")
	bar("Next shift").pressed.emit()
	await settle()
	check(shell.get_meta(Screen.PLAY).s.number==2 and shell.screen==Screen.PLAY,"the next shift brings other trucks")

func place(page, yard, part: int, box: int) -> Button:
	if part==yard.track: return page.train
	if part==yard.gate: return page.lanes[yard.waiting().map(func(i): return yard.s.trucks[i].box).find(box)]
	return page.piles[range(5).filter(func(i): return yard.s.stacks[i].part==part)[0]]

## The planted yard: B3 is put on A1's stack, so A1 misses its train under two others.
func why_late() -> void:
	var yard=await planted()
	var page=view()
	page.piles[2].pressed.emit()
	page.piles[0].pressed.emit()
	while shell.screen==Screen.PLAY: page.wait.pressed.emit()
	await settle()
	var line: Array=shell.menu_box.get_children().filter(func(one): return one is Button and one.text=="Other containers stood on top of A1.")
	check(line.size()==1,"each late container is one button: "+words())
	line[0].grab_focus()
	await press_key(KEY_ENTER)
	check(shell.screen==Screen.JOURNEY and shell.heading.text=="Why was A1 late?","Enter opens its journey: "+shell.heading.text)
	var seen: String=words()
	for text in ["What held it longest","20 min: B1 stood on top of it. It stood there from the start.","Counted from 06:40, when it could first have left, to 06:59, the last moment for a lift.","07:05 Cut-off: Other containers stood on top of A1.","06:00 B1 stood on top of it.","06:00 It stood on stack 1 when the shift began."]: check(seen.contains(text),"the journey says: %s · %s" % [text,seen])
	check(seen.find("07:05 Cut-off")<seen.find("06:00 B1 stood"),"the last thing comes first")
	shell.back_button.pressed.emit()
	await settle()
	check(shell.screen==Screen.RESULT and shell.get_meta(Screen.PLAY)==yard,"Back leads to the result")
	shell.back_button.pressed.emit()
	await settle()
	Screen.open(shell)
	await settle()
	check(shell.screen==Screen.RESULT and shell.get_meta(Screen.PLAY)==yard,"and the result is still there after the Play page")
	# Every late container of some shifts, in both languages: no gap in the words, and nobody is blamed.
	for number in [1,2,3]:
		yard=await begin(number)
		Plays.play(yard,["near","gate","random"][number-1],number)
		for locale in ["en","es"]:
			L.select_locale(locale)
			for one in yard.result().missed:
				Screen.show_journey(shell,one.box)
				var said: String=words()
				check(not said.contains("%"),"no gap: "+said)
				for blame in ["fault","mistake","you ","You ","planner","culpa","error"]: check(not said.contains(blame),"nobody is blamed: %s · %s" % [blame,said])
				if locale=="es": for english in ["stood","stack","Cut-off","min: it","truck"]: check(not said.contains(english),"Spanish: %s · %s" % [english,said])
	L.select_locale("en")

func beside_the_ghost() -> void:
	var said: Dictionary={}
	for number in range(1,9):
		var yard=await begin(number)
		Plays.play(yard,["planned","near"][number%2],number)
		Screen.show_result(shell)
		var ghost=Ghost.again(yard)
		Ghost.finish(ghost)
		var mine: Dictionary=yard.result()
		var its: Dictionary=ghost.result()
		var seen: String=words()
		check(seen.contains(Ghost.RULE) and seen.contains("The Ghost met the same trucks and trains."),"the rule of the Ghost stands there in words")
		var table: Array=shell.menu_box.get_node("Ghost").get_children().map(func(cell): return cell.text)
		for row in [["On train A, of 6",mine.trains[0].left,its.trains[0].left],["Left by road, of 4",mine.road.left,its.road.left],["Not away on time",mine.missed.size(),its.missed.size()],["Extra lifts",mine.extra,its.extra]]:
			var at: int=table.find(row[0])
			check(at>=0 and table.slice(at+1,at+3)==[str(row[1]),str(row[2])],"shift %d: %s, got %s" % [number,row,table])
		var verdict: String=shell.menu_box.get_node("Verdict").text
		var late: int=mine.missed.size()-its.missed.size()
		check(verdict.begins_with("You did better than the Ghost" if late<0 else "You did worse than the Ghost" if late>0 else "As many containers were late"),"shift %d says it openly: %s" % [number,verdict])
		said[signi(late)]=true
		check(shell.menu_box.get_node("Turn").text.contains("It helped.") or shell.menu_box.get_node("Turn").text.contains("It cost time."),"what made the largest difference: "+shell.menu_box.get_node("Turn").text)
	check(said.has(-1) and said.has(1),"better and worse both came up: %s" % [said])
	check(shell.menu_box.get_node("Ghost").get_child(4).accessibility_name.begins_with("On train A, of 6, You: "),"a screen reader hears what a number belongs to: "+shell.menu_box.get_node("Ghost").get_child(4).accessibility_name)
	# Nobody did anything: the page says since when a crane was free.
	var yard=await begin(1)
	while shell.screen==Screen.PLAY: view().wait.pressed.emit()
	check(shell.menu_box.get_node("Turn").text.begins_with("From 06:") and shell.menu_box.get_node("Turn").text.contains(" a crane was free and waited. It cost time. More containers late: "),"doing nothing is a choice too: "+shell.menu_box.get_node("Turn").text)
	# Who plays by the rule hears that nothing differs.
	yard=await begin(2)
	Ghost.finish(yard)
	Screen.show_result(shell)
	check(words().contains("You did exactly as well as the Ghost.") and words().contains("Every choice had the same worth"),"the same play has the same result")
	L.select_locale("es")
	yard=await begin(3)
	Plays.play(yard,"near",3)
	Screen.show_result(shell)
	var seen: String=words()
	for english in ["crane","stack","driver","late","waited"]: check(not seen.contains(english),"Spanish: %s · %s" % [english,seen])
	L.select_locale("en")

func leave_and_return() -> void:
	var yard=await begin(4)
	view().wait.pressed.emit()
	var before: String=var_to_str(yard.s)
	shell.back_button.pressed.emit()
	await settle()
	check(shell.screen=="door_Play","Back leaves the yard")
	Screen.open(shell)
	await settle()
	check(shell.screen==Screen.PLAY and shell.get_meta(Screen.PLAY)==yard and var_to_str(yard.s)==before,"and the same shift stands there again")
	var again: Button=view().get_node("../Again") if view().has_node("../Again") else null
	check(again!=null,"a shift can be started again")
	again.pressed.emit()
	await settle()
	var question: Array=shell.find_children("*","ConfirmationDialog",true,false).filter(func(one): return one.visible)
	check(question.size()==1 and var_to_str(yard.s)==before,"after a question")
	question[0].confirmed.emit()
	await settle()
	check(shell.get_meta(Screen.PLAY)!=yard and shell.get_meta(Screen.PLAY).s.time==0,"then it begins anew")

## What a new start of the game does: nothing in memory, only the files.
func reopen() -> void:
	shell.remove_meta(Screen.PLAY)
	shell.open_title()
	await settle()

func title_button() -> Button: return shell.menu_box.get_children().filter(func(b): return b is Button)[0]

func close_and_go_on() -> void:
	game.save_game(1)
	var factory: PackedByteArray=FileAccess.get_file_as_bytes(game.slot_paths(1)[0])
	check(Save.parse(factory.get_string_from_utf8()).has("problem"),"a save of the factory is no shift of the terminal")
	await create_timer(1.1).timeout # files are dated by the second
	var yard=await begin(5)
	check(not FileAccess.file_exists(Save.path()),"a shift in which nothing was done is not saved")
	for i in 3: view().wait.pressed.emit()
	check(words().contains(Screen.SAVED),"the page says that the shift is saved")
	var before: String=var_to_str(yard.s)
	for locale in ["es","en"]: # English last
		for window in [Vector2i(960,600),Vector2i(1440,900)]:
			L.select_locale(locale)
			root.size=window
			await reopen()
			var card: Control=shell.menu_box.get_node("ContinueCard")
			var seen: String="\n".join(card.find_children("*","Label",true,false).map(func(l): return l.text))
			check(seen.contains(L.f("Shift %d",[5])) and seen.contains(L.t("Container terminal")),"Continue says what it opens: "+seen)
			check(root.get_visible_rect().encloses(shell.menu_box.get_node("UtilityRow").get_global_rect()),"%s %s: the last row of the title is in view" % [window,locale])
	title_button().pressed.emit()
	await settle()
	yard=shell.get_meta(Screen.PLAY)
	check(shell.screen==Screen.PLAY and var_to_str(yard.s)==before,"one press goes on from the same minute with the same yard")
	check(FileAccess.get_file_as_bytes(game.slot_paths(1)[0])==factory and not game.read_slot(1).is_empty(),"and the save of the factory is untouched")
	# A save of the factory leaves the shift alone, and the later of the two is offered.
	await create_timer(1.1).timeout
	var shift: String=FileAccess.get_file_as_string(Save.path())
	game.save_game(1)
	check(FileAccess.get_file_as_string(Save.path())==shift,"a save of the factory leaves the shift untouched")
	await reopen()
	check(not shell.find_children("SaveThumbnail","",true,false).is_empty(),"the newer factory stands on the title")
	Screen.open(shell)
	await settle()
	check(shell.screen==Screen.PLAY and var_to_str(shell.get_meta(Screen.PLAY).s)==before,"and the page Play still goes on with the shift")
	# A new shift asks first.
	view().get_node("../Again").pressed.emit()
	await settle()
	var question: ConfirmationDialog=shell.find_children("*","ConfirmationDialog",true,false).filter(func(one): return one.visible)[0]
	check(FileAccess.get_file_as_string(Save.path())==shift,"the saved shift stays while the question stands")
	question.confirmed.emit()
	await settle()
	check(not FileAccess.file_exists(Save.path()),"and is given up only after a yes")
	# A disk that refuses: said once, and the last good save stays.
	view().wait.pressed.emit()
	shift=FileAccess.get_file_as_string(Save.path())
	DirAccess.make_dir_recursive_absolute(Save.path()+".tmp/x")
	view().wait.pressed.emit()
	check(view().said.text==Screen.UNSAVED and words().contains(Screen.UNSAVED) and FileAccess.get_file_as_string(Save.path())==shift,"a write that fails is said, and the last save stays")
	view().wait.pressed.emit()
	check(view().said.text!=Screen.UNSAVED and words().contains(Screen.UNSAVED),"then the news go on, and the note stays")
	DirAccess.remove_absolute(Save.path()+".tmp/x")
	DirAccess.remove_absolute(Save.path()+".tmp")
	view().wait.pressed.emit()
	check(view().said.text==Screen.SAVED,"and it is said when saving works again")
	# The end of the shift: nothing is left to go on with.
	while shell.screen==Screen.PLAY: view().wait.pressed.emit()
	check(shell.screen==Screen.RESULT and not FileAccess.file_exists(Save.path()),"a finished shift is no longer offered")
	# A damaged file: no Continue, a sentence, and the file stays.
	FileAccess.open(Save.path(),FileAccess.WRITE).store_string(shift.left(300))
	await reopen()
	check(not shell.find_children("SaveThumbnail","",true,false).is_empty(),"the title offers the factory instead of a damaged shift")
	Screen.open(shell)
	await settle()
	check(shell.screen==Screen.START and words().contains(Save.DAMAGED),"the start page says what is wrong")
	bar("Start the shift").pressed.emit()
	await settle()
	view().wait.pressed.emit()
	check(Array(DirAccess.get_files_at(Save.folder)).any(func(name): return name.contains(".corrupt-") and FileAccess.get_file_as_string(Save.folder.path_join(name))==shift.left(300)) and Save.read().has("yard"),"the damaged file is kept beside the new shift")
	Save.clear()
	for file in game.slot_paths(1): DirAccess.remove_absolute(file) # the browser test has no save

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

## Small windows as they are on a screen: the canvas stays large and shrinks with the picture, so sizes are counted in screen pixels.
func it_fits() -> void:
	shell.set_meta("real_text_scale",true)
	for window in [Vector2i(1440,900),Vector2i(960,600),Vector2i(800,600),Vector2i(844,390)]:
		root.size=window
		await settle(6)
		var scale: float=root.get_final_transform().get_scale().x
		for locale in ["en","es"]:
			for text in [16,24]:
				shell.settings.set_value("accessibility","locale",locale)
				shell.settings.set_value("accessibility","menu_text_size",text)
				shell.apply_settings()
				var at: String="%s %s %d" % [window,locale,text]
				var yard=await begin(1)
				yard.advance(2400) # train A stands there, trucks wait
				var page=view()
				page.choose(yard.s.trucks[yard.waiting()[0]].box)
				await settle(6)
				check(page.hint()!="" and (page.said.text==page.hint() or shell.page_bar.has_node("Hint")),"%s: the hint is where it is seen: %s" % [at,page.said.text])
				if text==24: page.say(" ".join(page.tell([{"time":1,"kind":"driver_leaves","who":0},{"time":2,"kind":"train_out","who":0},{"time":3,"kind":"driver_leaves","who":1},{"time":4,"kind":"lift_ends","who":0,"box":3,"to":2}]))) # four pieces of news at once
				await settle(6)
				var screen:=Rect2(Vector2.ZERO,root.get_visible_rect().size).grow(1)
				for control in [shell.back_button,shell.message,page.said,page.wait,shell.menu_scroll]: check(screen.encloses(control.get_global_rect()),"%s: %s is on the screen: %s in %s" % [at,control.name,control.get_global_rect(),screen])
				check(shell.menu_scroll.size.y*scale>=130,"%s: room for the yard: %.0f pixels" % [at,shell.menu_scroll.size.y*scale])
				check(page.size.x<=shell.menu_scroll.size.x+1,"%s: nothing stands out to the right: %.0f of %.0f" % [at,page.size.x,shell.menu_scroll.size.x])
				for one in page.lanes+page.piles+[page.train,page.wait]+page.waiters.get_children():
					check(one.size.y*scale>=43.9 and one.size.x*scale>=43.5,"%s: %s can be hit with a finger: %s pixels" % [at,one.name,one.size*scale])
				for one in page.lanes+page.piles+[page.train]:
					var font: Font=one.under.get_theme_font("font")
					for word in one.under.text.replace("\n"," ").split(" "): check(font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,one.under.get_theme_font_size("font_size")).x<=one.under.size.x+1,"%s: “%s” fits under %s" % [at,word,one.name])
				# Every button of the page can be reached by keyboard and is then in view.
				for one in page.lanes+page.piles+[page.train]+page.waiters.get_children():
					one.grab_focus()
					await settle(1)
					check(root.gui_get_focus_owner()==one and one.get_global_rect().intersects(shell.menu_scroll.get_global_rect()),"%s: %s comes into view" % [at,one.name])
				if locale=="es": for text_en in ["Train ","Crane","Buries","Stack","cut-off"]: check(not words().contains(text_en),"%s: no English: %s" % [at,text_en])
				# The result and a journey: what can be pressed can be reached.
				Plays.play(yard,"near",1)
				Screen.show_result(shell)
				await settle(4)
				for one in shell.menu_box.get_children().filter(func(b): return b is Button)+shell.page_bar.get_children():
					check(one.size.y*scale>=43.5,"%s: “%s” can be hit with a finger: %.0f pixels" % [at,one.text,one.size.y*scale])
				for one in shell.menu_box.get_children()+shell.page_bar.get_children(): check(one.size.x<=shell.menu_scroll.size.x+1,"%s: “%s” is not cut off" % [at,one.name])
	shell.remove_meta("real_text_scale")
	root.size=Vector2i(1440,900)
	shell.settings.set_value("accessibility","locale","en")
	shell.settings.set_value("accessibility","menu_text_size",16)
	shell.apply_settings()
