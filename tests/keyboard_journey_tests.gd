extends "res://tests/test_case.gd"
## Keyboard-only journey in the real game (main.tscn): every step is a pushed key event.
##
## ACC-268 PX-081 HF-32  from the title, Tab and Enter start Sandbox practice, which opens a working sample
##                 shop (machines, crew, orders and stock) without configuring a materials database; F6 enters
##                 the floor cursor, the arrows move it and Enter selects and inspects a machine; Build, a
##                 machine tool, the cursor and Enter place a new machine; Space runs the shift; Review opens
##                 the shift report; the Game menu saves to a slot; after returning to the title, Continue
##                 resumes the saved floor.
## PX-082          Tab and Shift+Tab inside the Sandbox setup dialog never leave it.
## ACC-269 PX-086  on the Controls page a key is remapped by keyboard, a key already used is refused and the
##                 earlier choice kept, the Run button and floor tooltips show the new key, a relaunch keeps
##                 it, Reset shortcuts restores the defaults, and the defaults hold after another relaunch.
## Limitation: injected key events in a headless window, not a physical keyboard on a real display.

const L=preload("res://game/ui/localization.gd")

var proved: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		root.push_input(event)

func press(code: Key, frames: int=2) -> void:
	key(code)
	await settle(frames)

## Tab (then Shift+Tab is never needed) until the control has focus.
func tab_to(control: Control, label: String) -> bool:
	var steps: int=0
	while root.gui_get_focus_owner()!=control and steps<300:
		key(KEY_TAB)
		steps+=1
		await process_frame
	var ok: bool=root.gui_get_focus_owner()==control
	check(ok,"Tab reaches %s (%d presses, focus on %s)" % [label,steps,str(root.gui_get_focus_owner())])
	return ok

func activate(control: Control, label: String) -> bool:
	if control==null:
		check(false,label+" exists")
		return false
	if not await tab_to(control,label): return false
	await press(KEY_ENTER,3)
	return true

func menu_button(shell, label: String) -> Button:
	for child in shell.menu_box.get_children():
		if child is Button and child.text.split("\n")[0]==label: return child
	return null

func new_game():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	return game

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=await new_game()
	await journey(game)
	await dialog_focus(game)
	game=await remap_keys(game)
	game.queue_free()
	await settle()
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: keyboard journey %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d keyboard journey checks failed." % [failures.size(),checks])
		quit(1)

# ---------------------------------------------------------------- ACC-268 core journey by keyboard

## keyboard_journey_tests.gd:journey
func journey(game) -> void:
	var shell=game.shell
	shell.open_title()
	await settle()
	check(shell.screen=="title","the title is open")
	await activate(menu_button(shell,"Play"),"Play")
	check(shell.screen=="door_Play","Enter opens the Play door")
	await activate(menu_button(shell,"Sandbox practice"),"Sandbox practice")
	var model=game.model
	check(not shell.is_open() and model.s.get("business",{}).get("sandbox",false),"Enter starts Sandbox practice")
	check(model.s.stations.size()>=3 and model.s.workers.size()>=3 and model.s.jobs.size()>=3 and model.s.has("supply"),"HF-32 the sandbox opens a working sample shop: %d machines, %d crew, %d orders" % [model.s.stations.size(),model.s.workers.size(),model.s.jobs.size()])
	check(not model.s.has("production_definition") and not model.s.has("workplace"),"no materials database had to be configured")
	# Floor cursor: select and inspect a machine.
	await press(game.shell.floor_shortcut())
	check(game.keyboard_floor,"F6 enters the floor cursor")
	var target: Vector2i=Vector2i(model.cell_vec(model.s.stations[0].cell))
	var guard: int=0
	while game.hover!=target and guard<80:
		var step: Vector2i=target-game.hover
		var code: Key=KEY_RIGHT if step.x>0 else (KEY_LEFT if step.x<0 else (KEY_DOWN if step.y>0 else KEY_UP))
		var before: Vector2i=game.hover
		key(code)
		await process_frame
		if game.hover==before:
			# The wall view may turn the arrows; try the other axis direction.
			for alternative in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
				key(alternative)
				await process_frame
				if (target-game.hover).length_squared()<(target-before).length_squared(): break
				if game.hover!=before:
					key({KEY_UP:KEY_DOWN,KEY_DOWN:KEY_UP,KEY_LEFT:KEY_RIGHT,KEY_RIGHT:KEY_LEFT}[alternative])
					await process_frame
		guard+=1
	check(game.hover==target,"the arrow keys move the cursor to the first machine: %s → %s" % [str(game.hover),str(target)])
	await press(KEY_ENTER,3)
	check(game.selected_station==0,"Enter selects the machine under the cursor")
	check(game.active_drawer=="machine" or game.station_drawer.any(func(node): return node.visible),"the machine is inspected")
	await press(KEY_TAB)
	check(not game.keyboard_floor,"Tab leaves the floor cursor and returns to the controls")
	# Build a machine by keyboard.
	var count: int=model.s.stations.size()
	await activate(game.mode_button,"Build")
	check(game.build_mode,"Enter on Build opens build mode")
	await activate(game.build_tools.filter(func(tool): return tool.is_visible_in_tree() and tool.text.begins_with(L.t(model.TYPES[0])))[0] if game.build_tools.any(func(tool): return tool.is_visible_in_tree() and tool.text.begins_with(L.t(model.TYPES[0]))) else null,"the first machine tool")
	check(game.hud.shelf.visible and game.hud.shelf.family==0 and game.build_kind<0,"Enter opens the shelf of cutting machines")
	await activate(game.hud.shelf.cards.get_children().filter(func(card): return card is Button and card.is_visible_in_tree() and not card.disabled)[0],"the first machine")
	check(game.build_kind==0,"Enter picks the machine to place")
	await press(game.shell.floor_shortcut())
	var placed: bool=false
	for attempt in 60:
		await press(KEY_ENTER,2)
		if model.s.stations.size()>count:
			placed=true
			break
		await press(KEY_RIGHT if attempt%12<11 else KEY_DOWN,1)
	check(placed,"Enter places the machine at the cursor: "+game.status.text)
	await press(game.shell.floor_shortcut())
	if game.build_mode: await activate(game.mode_button,"Live floor")
	check(not game.build_mode,"back on the live floor")
	# Run the shift.
	game.play_button.grab_focus()
	game.play_button.release_focus()
	await press(game.shell.shortcut("run"))
	check(game.running,"Space runs the shift")
	for frame in 30: game._process(game.SECONDS_PER_TICK)
	await press(game.shell.shortcut("run"))
	check(not game.running and model.s.minute>0,"Space pauses it after %d minutes" % model.s.minute)
	# Review.
	await review_by_keyboard(game)
	check(game.report_panel.visible and game.session_panels.report_header.text=="SHIFT REPORT","Enter on Review opens the shift report")
	# B8: Tab through the report links; the scroll follows so the focus ring stays on screen.
	var links: Array=game.report_links.get_children().filter(func(node): return node is Control and node.visible and node.focus_mode!=Control.FOCUS_NONE)
	if not links.is_empty():
		var last: Control=links[-1]
		await tab_to(last,"last report link")
		await settle(3)
		check(game.report_scroll.get_global_rect().grow(1).encloses(last.get_global_rect()),"the focused report link is scrolled into view")
	game.report_panel.hide()
	await settle()
	# Save from the Game menu.
	var saved_minute: int=model.s.minute
	var saved_stations: int=model.s.stations.size()
	await tab_to(game.game_menu,"Menu")
	await press(KEY_ENTER)
	var popup: PopupMenu=game.game_menu.get_popup()
	check(popup.visible,"Enter opens the Game menu")
	var steps: int=0
	while popup.get_focused_item()!=popup.get_item_index(0) and steps<20:
		key(KEY_DOWN)
		steps+=1
		await process_frame
	await press(KEY_ENTER,3)
	check(game.save_panel.visible and game.saving_slot,"Enter on Save opens the save panel")
	await activate(game.save_action,"Save")
	await settle(3)
	for node in game.get_children():
		if node is ConfirmationDialog and node.visible:
			await press(KEY_ENTER,3)
	check(not game.read_slot(0).is_empty() and int(game.read_slot(0).current.minute)==saved_minute,"the shift is saved to slot 1 at minute %d" % saved_minute)
	# Resume from the title.
	game.save_panel.hide()
	shell.open_title()
	await settle()
	var resume: Button=menu_button(shell,"Continue")
	check(resume!=null and not resume.disabled,"Continue is offered on the title")
	await activate(resume,"Continue")
	check(not shell.is_open() and game.model.s.minute==saved_minute and game.model.s.stations.size()==saved_stations,"Continue resumes the saved floor: minute %d, %d machines" % [game.model.s.minute,game.model.s.stations.size()])
	proved.append("ACC-268 start, floor cursor select and inspect, build, run, review, save and resume by keyboard; sample sandbox")

# ---------------------------------------------------------------- ACC-269 remap, conflict, reset, relaunch

func open_controls(game) -> void:
	var shell=game.shell
	shell.open_settings()
	await settle()
	shell.open_controls()
	await settle()

func picker_for(shell, caption: String) -> Button:
	for row in shell.menu_box.get_children():
		if row is HBoxContainer and row.get_child_count()>1 and row.get_child(0) is Label and row.get_child(0).text==caption: return row.get_child(1)
	return null

## Choose a key on the Controls page by keyboard: focus, Enter, then the key itself.
func choose_key(picker: Button, code: int, label: String) -> void:
	if not await tab_to(picker,label): return
	await press(KEY_ENTER)
	check(picker.text=="Press a key…","Enter on %s waits for a key: %s" % [label,picker.text])
	await press(code,3)

## keyboard_journey_tests.gd:remap_keys
func remap_keys(game):
	await open_controls(game)
	var run_picker: Button=picker_for(game.shell,"Run or pause the clock")
	check(run_picker!=null,"the Controls page lists Run")
	# B5: the site keys (M, Delete, [ and ]) are on the Controls page with the other shortcuts.
	for caption in ["Move a wall, door or room","Take down a wall, door or room","Make the wall or room in hand narrower","Make the wall or room in hand wider"]:
		check(picker_for(game.shell,caption)!=null,"the Controls page lists "+caption)
	# G-221: a key the floor needs is refused in words, and Escape keeps the old key and the page.
	await choose_key(run_picker,KEY_TAB,"Run")
	check(game.shell.shortcut("run")==KEY_SPACE and run_picker.has_focus() and game.shell.message.text.contains("cannot be used here"),"Tab is refused: "+game.shell.message.text)
	await choose_key(run_picker,KEY_ESCAPE,"Run")
	check(game.shell.screen=="controls" and run_picker.text=="Space" and game.shell.shortcut("run")==KEY_SPACE,"Escape keeps the old key: "+run_picker.text)
	await choose_key(run_picker,KEY_J,"Run")
	check(game.shell.shortcut("run")==KEY_J and run_picker.text=="J","Run is remapped to J by keyboard")
	var walls: Button=picker_for(game.shell,"Walls up, cut away or down")
	await choose_key(walls,KEY_J,"Cycle walls")
	check(game.shell.shortcut("walls")==KEY_W and game.shell.message.text.contains("assigned to Run or pause the clock."),"a key already used is refused and the earlier choice kept: "+game.shell.message.text)
	walls=picker_for(game.shell,"Walls up, cut away or down")
	await choose_key(walls,KEY_N,"Cycle walls")
	check(game.shell.shortcut("walls")==KEY_N,"Cycle walls is remapped to N")
	game.shell.enter_session()
	game.refresh()
	await settle()
	check(game.play_button.text.contains("[J]"),"the Run button shows the new key: "+game.play_button.text)
	game.hud.open_lens_menu()
	var walls_tip: String=game.hud.lens_menu.get_item_tooltip(game.hud.lens_menu.get_item_index(101))
	game.hud.lens_menu.hide()
	check(walls_tip.contains("(N)") and not walls_tip.contains("(W)") and game.hud.walls_caption.text=="WALLS · N","the Walls tool tip and the walls caption show N: %s / %s" % [walls_tip,game.hud.walls_caption.text])
	# Relaunch keeps the remap.
	game.queue_free()
	await settle()
	game=await new_game()
	game.shell.enter_session()
	game.refresh()
	await settle()
	check(game.shell.shortcut("run")==KEY_J and game.play_button.text.contains("[J]"),"after relaunch the remap holds: "+game.play_button.text)
	var running: bool=game.running
	await press(KEY_J)
	check(game.running!=running,"the remapped key runs the shift")
	await press(KEY_J)
	await press(KEY_SPACE)
	check(game.running==running,"the old key no longer runs it")
	game.running=false
	# Reset and relaunch.
	await open_controls(game)
	await activate(menu_button(game.shell,"Reset shortcuts"),"Reset shortcuts")
	check(game.shell.shortcut("run")==KEY_SPACE and game.shell.shortcut("walls")==KEY_W,"Reset shortcuts restores the defaults")
	check(menu_button(game.shell,"Reset shortcuts")!=null and picker_for(game.shell,"Run or pause the clock").text==OS.get_keycode_string(KEY_SPACE),"the Controls page shows the default Run key after reset")
	game.queue_free()
	await settle()
	game=await new_game()
	game.shell.enter_session()
	game.refresh()
	await settle()
	check(game.shell.shortcut("run")==KEY_SPACE and game.play_button.text.contains("[Space]"),"after another relaunch the defaults hold: "+game.play_button.text)
	game.hud.open_lens_menu()
	var tips: String=game.hud.lens_menu.get_item_tooltip(game.hud.lens_menu.get_item_index(101))
	game.hud.lens_menu.hide()
	check(tips.contains("(W)") and game.hud.walls_caption.text=="WALLS · W","the Lenses walls tooltip and walls caption show the default key")
	proved.append("ACC-269 remap by keyboard, conflict refused, Run label updated, kept after relaunch, reset to defaults after relaunch")
	return game

# ---------------------------------------------------------------- PX-082 focus stays in dialogs

## Tabs forwards then backwards through an open dialog; every focus owner is one of its own controls.
func tab_cycle(dialog: Window, label: String) -> void:
	await settle()
	var seen: Dictionary={}
	var escaped: int=0
	for shift in [false,true]:
		for step in 40:
			for pressed in [true,false]:
				var event=InputEventKey.new()
				event.keycode=KEY_TAB
				event.physical_keycode=KEY_TAB
				event.shift_pressed=shift
				event.pressed=pressed
				dialog.push_input(event)
			await process_frame
			var owner: Control=dialog.gui_get_focus_owner()
			if owner==null or not dialog.is_ancestor_of(owner): escaped+=1
			else: seen[owner]=true
	check(escaped==0 and seen.size()>=2,"PX-082: Tab and Shift+Tab stay inside the %s dialog (%d controls visited, %d escapes)" % [label,seen.size(),escaped])

func dialog_focus(game) -> void:
	game.open_site_setup()
	await settle()
	var setup: Window=game.get_children().filter(func(node): return node is ConfirmationDialog and node.visible and node.title=="Sandbox site setup")[0]
	await tab_cycle(setup,"Sandbox setup")
	setup.hide()
	setup.canceled.emit()
	await settle()
	game.shell.enter_session()
	await settle()
	proved.append("PX-082 Tab and Shift+Tab stay inside dialogs")

## Review from the toolbar, or (compact HUD below 1000 × 625) from the Manage menu: Tab to Manage, Enter
## opens it, arrows reach Review, Enter chooses it.
func review_by_keyboard(game) -> void:
	var review: Button=game.optional_toolbar.filter(func(button): return button.text in ["Shift report",L.t("Shift report")])[0]
	if review.is_visible_in_tree():
		await activate(review,"Shift report")
		return
	# #68: Review lives in the business desk, which the Business key opens.
	if game.business_panel.is_ancestor_of(review):
		await press(game.shell.shortcut("business"))
		check(game.business_panel.visible,"the Business key opens the business desk")
		await activate(review,"Shift report")
		return
	if not await activate(game.floor_tools,"Manage"): return
	var popup: PopupMenu=game.floor_tools.get_popup()
	check(popup.visible,"Enter on Manage opens its menu")
	var target: int=popup.get_item_index(game.optional_toolbar.find(review))
	for step in popup.item_count:
		if popup.get_focused_item()==target: break
		await press(KEY_DOWN)
	check(popup.get_focused_item()==target,"the arrows reach Review in the Manage menu")
	await press(KEY_ENTER,3)
