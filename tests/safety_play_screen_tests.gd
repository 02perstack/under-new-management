extends "res://tests/safety_management_tests.gd"
## #448 #533 #534 #535 #536 #537 #538 #539: the drill, walk, event, team, control and idea tabs of Safety
## management, driven by their visible controls in main.tscn, in English and once more in Spanish.
const Drills=preload("res://game/sim/safety_drills.gd")
const Walk=preload("res://game/sim/safety_walk.gd")
const Work=preload("res://game/sim/safety_work.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Exercise=preload("res://game/sim/safety_evidence_exercises.gd")
const TITLES=["Emergency drills","Safety walk","Rebuild an event","Team exercise","Try a control","Worker ideas"]

func fresh():
	var m=business()
	m.s.business.lead=0
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	return m

func offered(prefix: String) -> bool:
	return links().any(func(button): return button.text.begins_with(prefix) and not button.disabled)

func run() -> void:
	L.install()
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	empty_floor()
	drills()
	walk()
	hunt()
	card_comes_back()
	await stepping_up()
	await hunt_by_keys()
	event_chain()
	team()
	control_trial()
	worker_ideas()
	spanish()
	if failures.is_empty(): print("PASS: safety play tabs (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func empty_floor() -> void:
	var m=fresh()
	for title in TITLES:
		open_tab(title)
		check(page().contains("SAFETY MANAGEMENT · "+title) and page().contains("Draft, not reviewed by a qualified person"),"the tab opens on a floor with no safety records: "+title)
	open_tab("Safety walk")
	check(not links()[0].text.begins_with("Authorised work"),"a tab's own actions come before the list of tabs: "+links()[0].text)
	check(Model.valid_systems(m.s),"opening every tab leaves a valid save")

func drills() -> void:
	var m=fresh()
	var cash: float=float(m.s.cash)
	open_tab("Emergency drills")
	check(page().contains("NEXT DRILL · Fire alarm") and page().contains("Not run yet") and not page().contains("Fix: "),"the gaps are not given away before a drill")
	press("Run this drill now")
	check(page().contains("Fix: Test the alarm") and page().contains("Fix: Name a warden") and page().contains("Fix: Mark the route"),"the debrief names each gap and its fix")
	press("Test the alarm")
	press("Name %s as a warden" % str(m.s.workers[0].name))
	check(not offered("Name %s as a warden" % str(m.s.workers[0].name)),"nobody is named twice")
	press("Run this drill now")
	check(page().contains("Closed since the drill before: alarm, warden on shift") and Drills.data(m).runs.size()==2,"the second debrief shows what preparation closed")
	press("Hazards and egress: mark the emergency route")
	press("Mark the emergency route")
	open_tab("Emergency drills")
	press("Run this drill now")
	check(page().contains("No gaps found"),"a prepared drill finds no gaps: "+page().right(900))
	for id in Drills.SCENARIOS.size()-1:
		press("Choose another drill")
		press("Run this drill now")
	for id in Drills.SCENARIOS: check(not Drills.debrief(m,id).is_empty(),"every scenario can be run from the tab: "+id)
	for banned in ["blood","burned","dead","death","killed"]: check(not page().to_lower().contains(banned),"no graphic harm: "+banned)
	check(is_equal_approx(float(m.s.cash),cash) and Model.valid_systems(m.s),"a drill costs nothing and saves")

func walk() -> void:
	var m=fresh()
	Hazards.add_area(m,0,"spill",4)
	Hazards.add_area(m,1,"guarding",4)
	open_tab("Safety walk")
	press("Start a safety walk")
	check(Walk.active(m) and not page().contains("Missed"),"the walk starts and gives nothing away")
	game.operations_desk.show_hazards()
	check(page().contains("Hidden while your safety walk is under way") and not page().contains(L.f(Work.T.materials,["Spills and slips",0])),"the hazards page does not give the answers away")
	game.selected_station=1
	open_tab("Safety walk")
	check(offered("Machine: %s (change)" % m.station_name(m.s.stations[1])),"the machine selected on the floor is the one noted")
	press("Note this at ")
	check(m.s[Walk.KEY].notes.is_empty() and page().contains("Say why in 1–160 characters. Type it in the box on this page"),"a note needs a reason, and the page says where to write it")
	choose("What kind:","What kind: Equipment and energy (change)")
	fill("What did you see?","The guard is loose")
	press("Note this at ")
	check(m.s[Walk.KEY].notes.size()==1 and page().contains("The guard is loose"),"the note is kept in the player's words")
	choose("What kind:","What kind: Time spent at a hazard (change)")
	fill("What did you see?","Long hours here")
	press("Note this at ")
	press("Go and look at the floor")
	check(not game.report_panel.visible,"the player can go back to the floor")
	open_tab("Safety walk")
	press("Finish the walk and see the debrief")
	check(page().contains("Found: %s · Equipment and energy" % m.station_name(m.s.stations[1])),"the debrief credits the right find")
	check(page().contains("No evidence in the game for: ") and page().contains("Worth asking about all the same"),"a wrong guess is not punished")
	check(page().contains("Missed: %s · Materials on the floor or in the air" % m.station_name(m.s.stations[0])) and page().contains(Walk.WHY.materials),"what was missed is shown with where to look")
	game.operations_desk.show_hazards()
	check(not page().contains("Hidden while your safety walk"),"the evidence is back after the walk")
	check(Model.valid_systems(m.s),"the walk saves")

## The walk as a hunt on the floor: one press on a machine's card notes a kind, and the floor is the debrief.
func hunt() -> void:
	var m=fresh()
	Hazards.add_area(m,0,"spill",4)
	Hazards.add_area(m,1,"guarding",4)
	open_tab("Safety walk")
	press("Start a safety walk")
	var hunt=game.hud.hunt
	check(not game.report_panel.visible and hunt.bar.visible and hunt.finish_button.text=="Finish","starting goes to the floor, with the bar in view")
	game.activate_floor_tile(m.cell_vec(m.s.stations[1].cell))
	check(hunt.kinds.is_visible_in_tree() and hunt.buttons.size()==Work.CATEGORIES.size() and not game.hud.ask_button.visible,"a pressed machine offers every kind, and nothing that gives a hint")
	var card: String=game.hud.worker_card.find_children("*","Label",true,false).filter(func(label): return label.is_visible_in_tree()).reduce(func(all,label): return all+label.text+" ","")
	check(not card.contains("Missed") and not card.contains("Found"),"the card gives nothing away during the walk: "+card)
	check(card.contains("You can talk normally here. In use: %d min." % int(m.s.stations[1].worked)),"it says what a walker would hear and be told: "+card)
	hunt.buttons.equipment.pressed.emit()
	check(m.s[Walk.KEY].notes.size()==1 and hunt.bar_text.text.contains("1") and hunt.reason.visible,"one press notes it, without a reason first")
	hunt.reason.text_changed.emit("The guard is loose")
	check(m.s[Walk.KEY].notes[0].reason=="The guard is loose","a reason can follow")
	hunt.reason.text_changed.emit("")
	check(not m.s[Walk.KEY].notes[0].reason.is_empty() and Model.valid_systems(m.s),"an emptied reason leaves a note that saves")
	hunt.buttons.layout.pressed.emit()
	hunt.buttons.layout.pressed.emit()
	check(m.s[Walk.KEY].notes.size()==1,"a second press takes a note back")
	hunt.finish_button.pressed.emit()
	check(not Walk.active(m) and hunt.bar.visible and hunt.bar_text.text.contains("You found 1 of ") and hunt.bar_text.text.contains("Next time: "),"the bar gives the result and one thing to look at next time: "+hunt.bar_text.text)
	check(hunt.finish_button.disabled,"a double press on Finish does not start another walk over the debrief")
	check(hunt.results.keys()==[0,1] and hunt.results[0].missed.size()==1 and hunt.results[1].found.size()==1,"the floor marks exactly the found and the missed machine")
	check(hunt.intro.text.contains("Found: Equipment and energy") and not hunt.kinds.visible,"the found machine says so on its card: "+hunt.intro.text)
	game.activate_floor_tile(m.cell_vec(m.s.stations[0].cell))
	check(hunt.intro.text.contains("Missed: Materials") and hunt.intro.text.contains(Walk.WHY.materials),"a missed machine gives the reason: "+hunt.intro.text)
	check(hunt.intro.text.contains("Spills and slips is recorded here"),"and says what was there: "+hunt.intro.text)
	hunt.finish_button.pressed.emit()
	check(Walk.active(m) and m.s[Walk.KEY].notes.is_empty(),"the bar starts another walk")
	hunt.finish_button.pressed.emit()
	check(hunt.bar_text.text.contains("The walk before: 1 of "),"a second walk is set against the first")
	m.s[Walk.KEY].key=[]
	m.s[Walk.KEY].notes=[]
	m.s[Walk.KEY].closed=false
	hunt.finish_button.disabled=false
	hunt.finish_button.pressed.emit()
	check(hunt.bar_text.text.contains(Walk.NOTHING) and not hunt.bar_text.text.contains("0 of 0") and game.status.text=="Walk finished.","ACC-5733: a floor with nothing planted has no score: "+hunt.bar_text.text)
	hunt.close_button.pressed.emit()
	check(not hunt.bar.visible and not hunt.section.visible,"closing gives the floor and the card back")
	game.set_floor_drawer("",false)

## The parts of the card that a walk hides, and whether the player sees each.
func card_parts() -> Dictionary:
	var parts: Dictionary={}
	for node in game.hud.worker_section+[game.hud.ask_button,game.hud.card_hint]+game.hud.machine_proxies: parts[node]=node.is_visible_in_tree()
	return parts

func select(index: int) -> void: game.activate_floor_tile(game.model.cell_vec(game.model.s.stations[index].cell))

## The walk hides parts of the shared card in every update; all of them are back afterwards, whichever card is open when it ends.
func card_comes_back() -> void:
	var m=fresh()
	Hazards.add_area(m,1,"guarding",4)
	var hunt=game.hud.hunt
	var cards: Dictionary={"machine":func(): select(1),"worker":func(): game.select_worker(0),"order":func(): game.inspected_order=0; game.refresh()}
	var clear: Callable=func(): game.selected_worker=-1; game.selected_station=-1; game.set_floor_drawer("",false); game.refresh()
	if m.s.jobs.is_empty(): m.s.jobs.append(m.new_order(0,0))
	var before: Dictionary={}
	for kind in cards:
		clear.call()
		cards[kind].call()
		check(game.hud.card_kind==kind,"setup: the %s card opens" % kind)
		before[kind]=card_parts()
	check(before.machine[game.hud.ask_button] and before.machine[game.hud.worker_section[0]] and before.machine.values().count(true)>4,"setup: a machine's card shows its parts")
	clear.call()
	for kind in cards:
		hunt.start()
		select(1)
		check(not game.hud.ask_button.visible and game.hud.worker_section.all(func(node): return not node.visible) and not game.hud.machine_proxies.any(func(proxy): return proxy.is_visible_in_tree()),"the walk keeps the machine's card to the question")
		game.refresh_station_details()
		check(not game.hud.ask_button.visible and hunt.kinds.is_visible_in_tree(),"an update of the card alone gives no hint back")
		clear.call()
		cards[kind].call()
		if kind!="machine": check(not hunt.section.visible and card_parts()==before[kind],"during the walk the %s card is whole" % kind)
		hunt.finish()
		if kind!="machine": check(card_parts()==before[kind],"the walk ends under an open %s card and leaves it whole" % kind)
		hunt.close()
		check(not hunt.section.visible and card_parts()==before[kind],"after the walk every part of the %s card is back" % kind)
		clear.call()
		for other in cards:
			cards[other].call()
			check(card_parts()==before[other],"a walk that ended on the %s card leaves the %s card whole" % [kind,other])
			clear.call()

## A pressed machine is looked at from near by; closing its card goes back to the player's own view.
func stepping_up() -> void:
	var m=fresh()
	Hazards.add_area(m,1,"guarding",4)
	var hunt=game.hud.hunt
	var motion: bool=game.reduced_motion
	game.reduced_motion=true
	var was: Vector2i=root.size
	root.size=Vector2i(1440,900)
	for frame in 4: await process_frame
	var view: Array=[game.zoom,game.pan]
	select(1)
	check(view==[game.zoom,game.pan],"without a walk a pressed machine leaves the view alone")
	game.hud.close_inspector()
	game.hud.lens_menu.id_pressed.emit(105)
	check(hunt.walking() and hunt.bar.visible,"the Lenses menu starts a walk")
	select(1)
	var at: Vector2=game.iso(Vector2(m.cell_vec(m.s.stations[1].cell)))
	check(game.zoom>=hunt.CLOSE_ZOOM and at.x>game.hud.rail[0].get_global_rect().end.x and at.x<game.hud.worker_card.position.x and at.y>hunt.bar.get_global_rect().end.y and at.y<game.size.y*0.8,"the machine stands large between the tools and its card: %s zoom %s bar %s card %s size %s" % [at,game.zoom,hunt.bar.get_global_rect(),game.hud.worker_card.get_global_rect(),game.size])
	game.hud.open_lens_menu()
	check(game.hud.lens_menu.is_item_disabled(game.hud.lens_menu.get_item_index(105)),"a walk under way cannot be started again")
	game.hud.lens_menu.hide()
	select(0)
	hunt.back_button.pressed.emit()
	check(game.active_drawer=="" and view[0]==game.zoom and view[1].is_equal_approx(game.pan),"Close steps back to the view before the first machine")
	select(1)
	game.pan+=Vector2(50,0)
	var moved: Vector2=game.pan
	game.hud.close_inspector()
	check(game.pan==moved,"a view the player moved stays")
	game.zoom=view[0]
	game.pan=view[1]
	select(1)
	hunt.finish()
	check(view[0]==game.zoom and view[1].is_equal_approx(game.pan),"the debrief shows the whole floor again")
	hunt.close()
	game.hud.close_inspector()
	# Noise cannot be seen on the floor, so the card lets it be heard; it is noted as equipment, where it comes from.
	m.s.hazards.areas.clear()
	Hazards.add_area(m,1,"noise",4)
	hunt.start()
	select(1)
	check(hunt.intro.text.contains("raise your voice") and not hunt.intro.text.contains("Noise"),"a loud machine is heard, not named: "+hunt.intro.text)
	hunt.buttons.equipment.pressed.emit()
	hunt.finish()
	check(hunt.result.found==1,"noise counts as equipment")
	hunt.close()
	game.hud.close_inspector()
	m.s.hazards.areas.clear()
	Hazards.add_area(m,1,"guarding",4)
	# Many findings at one machine, and the bar without a card, on a desktop and on a phone.
	for kind in ["spill","dust","noise","lifting","hot_work"]: Hazards.add_area(m,1,kind,4)
	for area in m.s.hazards.areas: area.exposed={"Ren":40}
	for size in [Vector2i(1440,900),Vector2i(844,390)]:
		root.size=size
		for language in ["en","es"]:
			L.select_locale(language)
			for frame in 4: await process_frame
			hunt.start()
			select(1)
			hunt.buttons.equipment.pressed.emit()
			for frame in 4: await process_frame
			var card: Rect2=game.hud.worker_card.get_global_rect()
			check(hunt.reason.visible and not card.intersects(game.hud.ghost_button.get_global_rect()),"%s %s: the card with its reason field keeps clear of the buttons below: %s and %s" % [size,language,card,game.hud.ghost_button.get_global_rect()])
			hunt.buttons.equipment.pressed.emit()
			game.hud.close_inspector()
			hunt.finish()
			for frame in 4: await process_frame
			var rect: Rect2=hunt.bar.get_global_rect()
			check(rect.position.x>game.hud.rail[0].get_global_rect().end.x and rect.end.x<game.size.x-game.hud.worker_card.custom_minimum_size.x,"%s %s: the debrief's bar keeps clear of the tools: %s" % [size,language,rect])
			select(1)
			for frame in 4: await process_frame
			check(hunt.results[1].missed.size()==4 and game.hud.worker_card.get_global_rect().end.y<game.size.y,"%s %s: a card with four kinds missed fits the window: %s of %s" % [size,language,game.hud.worker_card.get_global_rect(),game.size])
			if language=="en": check(hunt.intro.text.contains("Missed · Materials: Spills and slips, Dust and fume"),"it still names everything that was there: "+hunt.intro.text)
			hunt.close()
			game.hud.close_inspector()
	L.select_locale("en")
	game.reduced_motion=motion
	root.size=was
	for frame in 4: await process_frame

func press_key(code: int) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=down
		root.push_input(event)
	for frame in 3: await process_frame

## A whole walk with the keyboard's keys, which are also what the controller's buttons send.
func hunt_by_keys() -> void:
	var m=fresh()
	Hazards.add_area(m,1,"guarding",4)
	game.shell.close_menu()
	var hunt=game.hud.hunt
	hunt.start()
	for turn in 2:
		game.set_keyboard_floor(true)
		game.hover=m.cell_vec(m.s.stations[1].cell)
		await press_key(KEY_ENTER)
		check(root.gui_get_focus_owner()==hunt.buttons.layout,"Enter on a machine puts the focus on the first kind")
		if turn==0:
			await press_key(KEY_RIGHT)
			await press_key(KEY_ENTER)
			check(m.s[Walk.KEY].notes.size()==1 and m.s[Walk.KEY].notes[0].category=="equipment","the arrows and Enter note a kind")
		await press_key(KEY_ESCAPE)
		check(game.active_drawer=="" and Walk.active(m),"Escape closes the card, not the walk")
	for step in 60:
		if root.gui_get_focus_owner()==hunt.finish_button: break
		await press_key(KEY_TAB)
	check(root.gui_get_focus_owner()==hunt.finish_button,"Tab reaches Finish")
	await press_key(KEY_ENTER)
	check(hunt.debriefing() and hunt.result.found==1,"Enter finishes the walk")
	await press_key(KEY_ENTER)
	check(hunt.debriefing(),"a second Enter does not wipe the debrief")
	hunt.close()

## Two reports at one machine, a minute apart, one restarted.
func recorded(m) -> void:
	Safety.report(m,0,0,"Spill","Liquid near the press","concern",false)
	m.s.minute+=5
	Safety.report(m,1,0,"Guard fault","Guard rattled","concern",false)
	var id: int=int(Safety.reports(m.s)[0].id)
	Safety.investigate(m,id,0,"Look under the saw")
	Safety.correct(m,id,"Fit a tray")
	Safety.record_evidence(m,id,0,"Dry")
	m.s.minute+=5
	Safety.authorise_restart(m,id,0)

func event_chain() -> void:
	var m=fresh()
	open_tab("Rebuild an event")
	check(page().contains("Nothing to rebuild yet"),"an uneventful floor says what the tab needs")
	recorded(m)
	Hazards.add_area(m,0,"spill",3)
	var before: String=JSON.stringify(m.s)
	open_tab("Rebuild an event")
	check(page().contains("Liquid near the press") and page().contains("Guard rattled") and not page().contains(L.clock(int(m.s.minute))+" ·"),"the records show with their times hidden")
	check(not offered("Check my chain"),"every record is placed before the check")
	press("Next: Restart record")
	press("Next: %s reported Spill" % str(m.s.workers[0].name))
	press("Next: %s reported Guard fault" % str(m.s.workers[1].name))
	press("Check my chain")
	check(page().contains("THE RECORDED TIMES DISAGREE") and page().contains("You put this first: %s · Restart record" % L.clock(int(m.s.minute))),"a wrong order is shown against the records")
	check(page().contains("Order is not cause") and page().contains("These accounts name different hazards") and page().contains("The machine as it is now"),"what stays uncertain is listed")
	press("Start the chain again")
	press("Next: %s reported Spill" % str(m.s.workers[0].name))
	press("Next: Restart record")
	press("Take back the last one")
	press("Next: %s reported Guard fault" % str(m.s.workers[1].name))
	press("Next: Restart record")
	press("Check my chain")
	check(page().contains("YOUR CHAIN FITS") and page().contains("Order is not cause"),"the right order fits, and uncertainty is still shown")
	check(JSON.stringify(m.s)==before,"rebuilding an event changes nothing")
	for extra in 14: Safety.report(m,0,0,"Noise","Report %d" % extra,"concern",false)
	check(Exercise.dated(Exercise.event_cards(m,Exercise.events(m)[0])).size()==Exercise.MAX_CARDS,"a long history is cut to its newest records")

func team() -> void:
	var m=fresh()
	recorded(m)
	Hazards.add_area(m,0,"spill",3)
	open_tab("Team exercise") # opening the page first makes the drill and authorisation books
	var before: String=JSON.stringify(m.s)
	check(page().contains("step 1 of 3") and not page().contains("Liquid near"),"no evidence shows before a role is chosen")
	press("Show the screen for: Worker")
	check(page().contains("Liquid near the press") and not page().contains("Restart record"),"the worker sees only the worker's records")
	press("Show the screen for: Supervisor")
	check(page().contains("Restart record") and not page().contains("Liquid near"),"the supervisor sees only the supervisor's")
	press("Show the screen for: Investigator")
	press("Hide this and talk")
	check(not page().contains("Restart record") and not page().contains("Liquid near"),"the screen hides the records while the group talks")
	press("Everyone has shared: go on")
	check(page().contains("step 2 of 3") and page().contains("These accounts name different hazards"),"the group challenges the evidence together")
	press("The group is ready: go on")
	press("08:")
	press("Team A is done: next team")
	for text in ["Keep every report","Keep the danger area","Ask the people","Check the conditions","Check later"]: press(text)
	fill("How will you protect people now?","Keep it stopped and taped off")
	fill("How will you check the fix?","Look again next shift")
	press("Compare the teams")
	check(page().contains("TEAM A · used 1 of") and page().contains("No plan to protect people now."),"team A's gaps are shown")
	check(page().contains("Protect people now: Keep it stopped") and page().contains("Check the fix: Look again"),"team B's plan is shown in its own words")
	check(page().contains("Neither plan restarts the machine") and JSON.stringify(m.s)==before,"the exercise changes nothing and restarts nothing")

func control_trial() -> void:
	var m=fresh()
	open_tab("Try a control")
	check(page().contains("No hazard is recorded"),"a floor with no hazard says what to do")
	Hazards.add_area(m,0,"spill",4)
	var id: int=int(m.s.hazards.areas[0].id)
	open_tab("Try a control")
	check(page().contains("Bunded drip trays · $600") and page().contains("Spill-kit rounds each hour · $0"),"the choices show their costs")
	var before: String=JSON.stringify(m.s)
	choose("Budget:","Budget: $0 (change)")
	choose("Control:","Control: Bunded drip trays (change)")
	press("Run 2h")
	check(page().contains("over your budget or your cash. Press Budget to raise it") and not page().contains("DESIGNS YOU HAVE TRIED"),"a control over the budget is refused")
	choose("Budget:","Budget: $600 (change)")
	choose("I expect:","I expect: higher exposure (change)")
	press("Run 2h")
	check(page().contains("You expected higher exposure. The run showed lower exposure.") and page().contains("Guesses are never marked"),"a wrong guess is compared, not marked: "+page().left(1500))
	choose("Control:","Control: Spill-kit rounds each hour (change)")
	choose("I expect:","I expect: no prediction (change)")
	press("Run 2h")
	check(not page().contains("You expected"),"a prediction is optional")
	check(page().contains("DESIGNS YOU HAVE TRIED HERE") and page().count("Still exposed: ")==2,"both designs show what they leave exposed")
	check(page().contains("does not count or predict injuries"),"the limits are stated")
	check(JSON.stringify(m.s)==before,"trials change nothing on the live floor")
	Hazards.apply_control(m,id,"bunding")
	var effect: Dictionary=Work.kept_control_effect(m,id,"bunding",120)
	check(effect.recognised and float(effect.avoided)>0.0 and int(effect.with.worked_minutes)>0,"a fitted control is compared with the same floor without it: "+str(effect))
	check(Work.kept_control_effect(m,id,"spill_round",120).is_empty(),"a control that is not fitted prevents nothing")
	before=JSON.stringify(m.s)
	open_tab("Try a control")
	check(page().contains("PREVENTION ALREADY IN PLACE") and not page().contains("DESIGNS YOU HAVE TRIED"),"fitting a control starts a fresh comparison")
	press("See what this prevents: Bunded drip trays")
	check(page().contains("ACHIEVEMENT · Quiet work at") and page().contains("does not count or predict injuries"),"prevention is shown as an achievement, with its limits")
	check(JSON.stringify(m.s)==before,"looking at prevention changes nothing")
	# A work rule adds minutes to each operation; the run without it takes them off again.
	Hazards.apply_control(m,id,"spill_round")
	check(Work.kept_control_effect(m,id,"spill_round",60).recognised,"a work rule's effect is measured too")

func worker_ideas() -> void:
	var m=fresh()
	Hazards.add_area(m,0,"spill",3)
	open_tab("Worker ideas")
	check(page().contains("No open report has an idea to try") and page().contains("None checked yet"),"ideas need a report about a recorded hazard")
	Safety.report(m,0,0,"Spill","A tray could catch the fluid","concern",false)
	var id: int=int(Safety.reports(m.s)[0].id)
	var who: String=str(m.s.workers[0].name)
	m.s.business.lead=-1
	open_tab("Worker ideas")
	check(page().contains("Nobody owns this report yet") and not offered("Pay ") and not offered("Give report"),"a report needs an owner first")
	press("Name who may approve a restart")
	press("Name %s as business lead" % who)
	check(m.s.business.lead==0 and page().contains("Nobody owns this report yet"),"with nobody named, the page lets you name somebody and comes back")
	press("Give report %d to " % id)
	check(not offered("Pay "),"the worker is asked before any money is spent")
	choose("Idea:","Idea: Bunded drip trays (change)")
	press("Ask %s: is this what you would do?" % who)
	var cash: float=float(m.s.cash)
	press("Pay $600 and try %s's idea" % who)
	check(is_equal_approx(float(m.s.cash),cash-600.0) and "bunding" in m.s.hazards.areas[0].controls,"the trial is paid for and the control fitted: "+page().left(1200))
	check(page().contains("Waiting: %s's idea is fitted" % who) and page().contains("None checked yet"),"no credit before a later check")
	var owner: int=int(Safety.find_report(m,id).investigation.owner)
	Safety.record_evidence(m,id,owner,"Tray in place")
	Safety.authorise_restart(m,id,owner)
	m.s.minute=int(Safety.find_report(m,id).restart.verify_from)
	Safety.verify_report(m,id,owner,true,"Still dry")
	open_tab("Worker ideas")
	check(page().contains("%s · Bunded drip trays at " % who),"the worker's name is on the idea")
	check(Work.worker_credits(m,0)[0].name==who and Model.valid_systems(m.s),"and at the machine, and it saves")

func spanish() -> void:
	var m=fresh()
	recorded(m)
	Hazards.add_area(m,0,"spill",3)
	L.select_locale("es")
	for title in TITLES:
		open_tab(L.t(title))
		check(page().contains(L.t(title)) and L.t(title)!=title,"the tab is in Spanish: "+title)
		for english in ["Draft","Choose","records","machine","Nobody","budget","evidence","hazard "]: check(not page().contains(english),"no English '%s' on %s: %s" % [english,title,page()])
	for line in ["Walk finished.","Trial finished.","Comparison finished.","They said yes.","The idea worked in the trial and is now fitted.","%s named." % str(m.s.workers[0].name)]: check(L.dynamic(line)!=line,"an action result shows in Spanish: "+line)
	L.select_locale("en")
