extends SceneTree
## ACC-020: crew floor-marker accessibility and Crew Clipboard keyboard journeys.
## Fatigue bands carry a word and a shape as well as colour; markers stack so NOTICE is never hidden;
## marker text follows the large-floor-text setting; the crew avatars (a focusable list) give screen
## readers the same marker text; Clipboard links are reached with Tab/Shift+Tab and pressed with
## Enter/Space using real key events, and focus is never stranded afterwards.

const Model=preload("res://game/sim/simulation.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const L=preload("res://game/ui/localization.gd")

var failures: Array[String]=[]


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)


func settle(frames: int=3) -> void:
	for frame in frames: await process_frame


func key(code: Key, shift: bool=false) -> void:
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.shift_pressed=shift
		event.pressed=down
		root.push_input(event)
		await settle(1)


func worker_index(model, name: String) -> int:
	for index in model.s.workers.size():
		if model.s.workers[index].name==name: return index
	return -1


func run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.reset_shift(false)
	game.shell.enter_session()
	game.model=Model.new()
	game.model.start_business(1)
	game.model.tick()
	game.refresh()
	await settle()
	marker_checks(game)
	await drawing_checks(game)
	await screen_reader_checks(game)
	await clipboard_keyboard_checks(game)
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: crew markers show a word and shape for every fatigue band incl. 30–59%, stack so NOTICE is never hidden, grow with large floor text, are spoken by the focusable crew avatars, and Clipboard links work with Tab, Shift+Tab, Enter, Space and Escape.")
		quit(0)
	else:
		print("FAIL: %d crew accessibility checks failed." % failures.size())
		quit(1)


func fresh_record(worker: Dictionary) -> void:
	worker.wellbeing.fatigue=0
	worker.wellbeing.erase("notice")
	worker.erase("break_until")


func ids(markers: Array) -> Array:
	return markers.map(func(marker): return marker.id)


func marker_checks(game) -> void:
	var model=game.model
	var sam: Dictionary=model.s.workers[worker_index(model,"Sam")]
	fresh_record(sam)
	check(not ids(game.crew_markers(sam)).any(func(id): return id in ["STEADY","TIRED","EXHAUSTED"]),"no fatigue marker below 30%")
	var shapes: Dictionary={}
	for case in [[300,"STEADY"],[450,"STEADY"],[599,"STEADY"],[600,"TIRED"],[799,"TIRED"],[800,"EXHAUSTED"],[1000,"EXHAUSTED"]]:
		sam.wellbeing.fatigue=case[0]
		var markers: Array=game.crew_markers(sam)
		var band: Array=markers.filter(func(marker): return marker.id==case[1])
		check(band.size()==1,"fatigue %d%% shows the %s marker" % [case[0]/10,case[1]])
		if band.is_empty(): continue
		check(band[0].text.begins_with(case[1]) and band[0].text.contains("%d%%" % (case[0]/10)),"fatigue %d%% marker names the band and percentage in text: %s" % [case[0]/10,band[0].text])
		shapes[case[1]]=band[0].shape
	check(shapes.size()==3 and shapes.values().all(func(shape): return shapes.values().count(shape)==1),"each fatigue band has its own shape: %s" % str(shapes))
	check(not shapes.values().has("ring"),"fatigue shapes differ from the plain status ring")
	# NOTICE stacked with another state and a fatigue band: nothing hides it.
	sam.wellbeing.fatigue=700
	sam.wellbeing.notice={"given_shift":1,"leave_shift":3,"cause":"long shift"}
	sam.break_until=model.s.minute+10
	var stacked: Array=ids(game.crew_markers(sam))
	check(stacked==["NOTICE","BREAK","TIRED"],"NOTICE, BREAK and TIRED all show, NOTICE nearest the head: %s" % str(stacked))
	sam.erase("break_until")
	sam.personal_leave=[[model.s.minute,model.s.minute+30]]
	stacked=ids(game.crew_markers(sam))
	check(stacked.size()==3 and stacked[0]=="NOTICE" and stacked[1]=="TIME OFF","NOTICE survives a time-off window: %s" % str(stacked))
	sam.erase("personal_leave")
	check(game.crew_marker_text(sam).contains("NOTICE") and game.crew_marker_text(sam).contains("TIRED 70%"),"marker text lists every line: "+game.crew_marker_text(sam))


func drawing_checks(game) -> void:
	var model=game.model
	var index: int=worker_index(model,"Sam")
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.crew_marker_cache.clear()
	game.queue_redraw()
	await settle()
	var normal: Dictionary=game.crew_marker_cache.get(index,{})
	check(not normal.is_empty(),"Sam's markers were drawn on the floor")
	if normal.is_empty(): return
	var drawn: Array=normal.lines.map(func(line): return line.id)
	check(drawn==["NOTICE","TIRED"],"the floor draws every marker line, NOTICE included: %s" % str(drawn))
	for a in normal.lines.size():
		for b in range(a+1,normal.lines.size()):
			check(normal.lines[a].rect.intersection(normal.lines[b].rect).get_area()<1.0,"stacked marker plates do not cover each other")
	check(normal.size==game.crew_marker_font_size(),"marker size follows crew_marker_font_size()")
	game.shell.settings.set_value("accessibility","floor_text",true)
	game.apply_floor_text(2)
	game.crew_marker_cache.clear()
	game.queue_redraw()
	await settle()
	var large: Dictionary=game.crew_marker_cache.get(index,{})
	check(not large.is_empty() and large.size>=normal.size+4,"large floor text enlarges markers (%s → %s)" % [str(normal.size),str(large.get("size"))])
	if not large.is_empty():
		check(large.lines[0].rect.size.y>normal.lines[0].rect.size.y,"marker plates grow with the text")
		for a in large.lines.size():
			for b in range(a+1,large.lines.size()):
				check(large.lines[a].rect.intersection(large.lines[b].rect).get_area()<1.0,"large stacked plates do not cover each other")
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.apply_floor_text(0)
	await settle()


func screen_reader_checks(game) -> void:
	var model=game.model
	game.hud.sync()
	await settle()
	var seen: int=0
	for avatar in game.hud.avatars:
		if not avatar.visible: continue
		var worker: Dictionary=model.s.workers[int(avatar.get_meta("worker",-1))]
		var spoken: String=str(avatar.get("accessibility_name")) if "accessibility_name" in avatar else avatar.tooltip_text
		for marker in game.crew_markers(worker):
			check(spoken.contains(marker.text),"%s's avatar speaks the %s marker: %s" % [worker.name,marker.id,spoken])
		check(avatar.tooltip_text.contains(worker.name),"%s's avatar tooltip names the person" % worker.name)
		check(avatar.focus_mode==Control.FOCUS_ALL,"%s's avatar is focusable" % worker.name)
		seen+=1
	check(seen==Wellbeing.active_count(model.s.workers),"every active worker has an avatar in the crew list")
	var sam_avatar=null
	for avatar in game.hud.avatars:
		if avatar.visible and int(avatar.get_meta("worker",-1))==worker_index(model,"Sam"): sam_avatar=avatar
	check(sam_avatar!=null and str(sam_avatar.get_meta("markers","")).contains("NOTICE"),"NOTICE reaches the screen-reader name")
	var chain: Array=[]
	var control: Control=game.play_button
	for step in 400:
		chain.append(control)
		control=control.get_node(control.focus_next)
		if control==game.play_button: break
	check(game.hud.avatars.filter(func(avatar): return avatar.visible).all(func(avatar): return chain.has(avatar)),"every crew avatar is in the Tab order")
	if sam_avatar!=null:
		sam_avatar.grab_focus()
		await settle(1)
		await key(KEY_ENTER)
		check(game.selected_worker==worker_index(model,"Sam") and game.hud.worker_card.visible,"Enter on an avatar opens that person's card")
		check(game.hud.worker_notice_box.visible and not game.hud.worker_notice.text.is_empty(),"the worker card states the notice in words")
		game.select_worker(-1)


func links(game) -> Array:
	return game.report_links.get_children().filter(func(child): return child is Button and not child.is_queued_for_deletion() and child.is_visible_in_tree())


func link(game, prefix: String) -> Button:
	for child in links(game):
		if child.text.begins_with(prefix): return child
	return null


## Presses Tab (or Shift+Tab) until `target` has focus; returns the presses, or -1 if it never did.
func tab_to(game, target: Control, backwards: bool=false) -> int:
	for presses in 40:
		if root.gui_get_focus_owner()==target: return presses
		var focused=root.gui_get_focus_owner()
		check(focused!=null and game.report_panel.is_ancestor_of(focused),"Tab keeps focus inside the Crew Clipboard")
		await key(KEY_TAB,backwards)
	return -1


func clipboard_keyboard_checks(game) -> void:
	var model=game.model
	var jules: int=worker_index(model,"Jules")
	model.s.workers[jules].wellbeing.request={"shift":1,"text":"a school play","start":150,"end":190,"status":"pending"}
	game.talk_to_worker(jules)
	await settle(4)
	check(game.report_panel.visible,"the Crew Clipboard opens")
	var focused=root.gui_get_focus_owner()
	check(focused!=null and game.report_panel.is_ancestor_of(focused),"opening the Clipboard moves keyboard focus into it")
	var approve: Button=link(game,"Approve time away")
	var decline: Button=link(game,"Decline the request")
	check(approve!=null and decline!=null,"request links are listed")
	if approve==null or decline==null: return
	check(approve.focus_mode==Control.FOCUS_ALL and decline.focus_mode==Control.FOCUS_ALL,"request links take keyboard focus")
	check(not approve.focus_next.is_empty() and not approve.focus_previous.is_empty(),"links are in the panel's Tab chain")
	check(await tab_to(game,decline)>=0,"Tab reaches Decline")
	check(await tab_to(game,approve,true)>=0,"Shift+Tab goes back to Approve")
	check(root.gui_get_focus_owner()==approve,"Approve has focus before Enter")
	await key(KEY_ENTER)
	await settle(3)
	check(model.s.workers[jules].wellbeing.request.status=="approved","Enter on Approve approves the request")
	check(model.s.workers[jules].get("personal_leave",[])==[[150,190]],"keyboard approval schedules the leave")
	check(game.report_text.text.begins_with("Approved Jules"),"approval feedback is shown")
	focused=root.gui_get_focus_owner()
	check(focused!=null and focused.is_visible_in_tree() and not focused.is_queued_for_deletion() and game.report_panel.is_ancestor_of(focused),"focus stays in the Clipboard after the links rebuild")
	# Retention links with Space.
	var sam: int=worker_index(model,"Sam")
	var record: Dictionary=model.s.workers[sam].wellbeing
	record.erase("notice")
	record.notice={"given_shift":1,"leave_shift":3,"cause":"long shift"}
	game.talk_to_worker(sam)
	await settle(4)
	var lighter: Button=link(game,"Agree a lighter load")
	var ambition: Button=link(game,"Commit to their ambition")
	check(lighter!=null and ambition!=null,"retention links are listed")
	if lighter==null: return
	check(await tab_to(game,lighter)>=0,"Tab reaches the lighter-load link")
	await key(KEY_SPACE)
	await settle(3)
	check(record.get("notice",{}).get("commitment","")=="rest","Space on the lighter-load link records the commitment")
	check(link(game,"Agree a lighter load")==null,"the answered commitment is no longer offered")
	focused=root.gui_get_focus_owner()
	check(focused!=null and focused.is_visible_in_tree() and game.report_panel.is_ancestor_of(focused),"focus stays in the Clipboard after the commitment")
	# Every remaining link is reachable, then Escape leaves without stranding focus.
	for button in links(game):
		check(await tab_to(game,button)>=0,"Tab reaches the link %s" % button.text)
	await key(KEY_ESCAPE)
	await settle(3)
	check(not game.report_panel.visible,"Escape closes the Clipboard")
	focused=root.gui_get_focus_owner()
	check(focused!=null and focused.is_visible_in_tree(),"after Escape keyboard focus returns to a visible floor control")
