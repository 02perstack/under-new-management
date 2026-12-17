extends "res://tests/keyboard_journey_tests.gd"
## Muted keyboard journey by actual input (#42 Stage 73), in the real game (main.tscn).
## Preconditions, set before the journey and labelled as such: sound muted, reduced motion, largest menu
## text, Run remapped to J, the title open. From then on every step is a pushed key event: no programmatic
## focus, no direct button press and no direct _process call.
##
## ACC-2162  key presses are counted per task (title to Play, Play to Sandbox practice); after each
##           transition the focus owner is a visible control inside the window; Tab then Shift+Tab returns
##           to the same control; navigating the title and the floor's controls never starts the shift or
##           moves the clock.
## ACC-2163  holding the Run key (one press, repeated echoes, one release) toggles the shift once; typing the
##           Run key into the order search types the letter and does not start the shift; after Tab leaves
##           the field the same key runs it once.
## ACC-2164  Escape closes the shift report opened by keyboard without opening the pause menu, and focus
##           returns to a visible control; sound stays muted and reduced motion on throughout.
## Limitation: injected key events in a headless window, not a physical keyboard; 960x600 English only.

const Shell=preload("res://game/ui/shell.gd")

var presses: Dictionary={}

func key_event(code: Key, pressed: bool, shift: bool=false, echo: bool=false, unicode: int=0) -> void:
	var event=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	event.shift_pressed=shift
	event.echo=echo
	event.unicode=unicode
	root.push_input(event)

## Tab until the control has focus, counting presses for `task`.
func counted_tab(control: Control, task: String) -> bool:
	var steps: int=0
	while root.gui_get_focus_owner()!=control and steps<120:
		key(KEY_TAB)
		steps+=1
		await process_frame
	presses[task]=steps+1 # the Tabs and the Enter that follows
	var ok: bool=root.gui_get_focus_owner()==control
	check(ok,"Tab reaches %s in %d presses" % [task,steps])
	return ok

func focus_visible(label: String) -> void:
	var owner: Control=root.gui_get_focus_owner()
	var inside: bool=owner!=null and owner.is_visible_in_tree() and root.get_visible_rect().grow(1).encloses(owner.get_global_rect())
	check(inside,"%s: focus is on a visible control inside the window (%s %s %s in %s)" % [label,str(owner),owner.text if owner is Button else "",str(owner.get_global_rect()) if owner!=null else "",str(root.size)])

func settings_hold(game, label: String) -> void:
	check(AudioServer.is_bus_mute(0) and game.reduced_motion,label+": sound muted and reduced motion on")

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Shell.WINDOW_SIZES[0]
	var game=await new_game()
	var shell=game.shell
	# Preconditions.
	shell.settings.set_value("audio","muted",true)
	shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.back())
	shell.settings.set_value("controls","run",KEY_J)
	shell.apply_settings()
	game.reduced_motion=true
	shell.open_title()
	await settle()
	settings_hold(game,"before the journey")
	# ACC-2162: title to the floor by keys, counted.
	var play: Button=menu_button(shell,"Play")
	if await counted_tab(play,"Play"):
		await press(KEY_TAB)
		var next: Control=root.gui_get_focus_owner()
		key_event(KEY_TAB,true,true)
		key_event(KEY_TAB,false,true)
		await settle()
		check(next!=play and root.gui_get_focus_owner()==play,"Tab then Shift+Tab returns to Play")
		await press(KEY_ENTER,3)
	check(shell.screen=="door_Play","Enter opens the Play door")
	await settle(10)
	focus_visible("Play door")
	if await counted_tab(menu_button(shell,"Sandbox practice"),"Sandbox practice"): await press(KEY_ENTER,3)
	check(not shell.is_open(),"Enter starts Sandbox practice")
	await settle(3)
	# The title's invoker is gone, so focus starts on the floor itself; the first Tab is the fallback.
	check(root.gui_get_focus_owner()==null,"on the floor focus starts on the floor canvas, not a hidden control")
	var minute: int=game.model.s.minute
	await press(KEY_TAB)
	focus_visible("floor, first Tab")
	for step in 12: await press(KEY_TAB,1)
	for step in 12:
		key_event(KEY_TAB,true,true)
		key_event(KEY_TAB,false,true)
		await process_frame
	check(not game.running and game.model.s.minute==minute,"Tab and Shift+Tab through the floor controls never start the shift or move the clock")
	settings_hold(game,"on the floor")
	proved.append("ACC-2162 counted keys %s, visible focus, reverse Tab, navigation is read-only" % str(presses))
	# ACC-2163: held Run key, and the Run key typed into a text field.
	key_event(KEY_ESCAPE,true) # leaves any control focus to the floor; Escape with nothing open is the pause menu
	key_event(KEY_ESCAPE,false)
	await settle()
	if shell.is_open():
		await press(KEY_ESCAPE)
	check(not shell.is_open(),"Escape returns from the pause menu to the floor")
	key_event(KEY_J,true)
	for repeat in 5:
		key_event(KEY_J,true,false,true)
		await process_frame
	key_event(KEY_J,false)
	await settle()
	check(game.running,"holding J (one press, five repeats) runs the shift once, not five times")
	await press(KEY_J)
	check(not game.running,"J again pauses it")
	await press(shell.shortcut("orders"))
	if await counted_tab(game.order_filter,"order search"):
		key_event(KEY_J,true,false,false,"j".unicode_at(0))
		key_event(KEY_J,false)
		await settle()
		check(game.order_filter.text=="j" and not game.running,"typing J in the order search types it and does not start the shift: '%s'" % game.order_filter.text)
		await press(KEY_TAB)
		check(root.gui_get_focus_owner()!=game.order_filter,"Tab leaves the search")
		await press(KEY_J)
		check(game.running,"outside the field J runs the shift once")
		await press(KEY_J)
		check(not game.running,"and J pauses it")
	proved.append("ACC-2163 held Run key toggles once, typed in a field it does not run")
	# ACC-2164: Escape closes the report and focus comes back.
	await review_by_keyboard(game)
	check(game.report_panel.visible,"the shift report opens by keyboard")
	await press(KEY_ESCAPE,3)
	check(not game.report_panel.visible and not shell.is_open(),"Escape closes the report without opening the pause menu")
	focus_visible("after closing the report")
	settings_hold(game,"after the journey")
	proved.append("ACC-2164 Escape closes the report and focus returns, muted and reduced motion throughout")
	shell.settings.set_value("audio","muted",false)
	shell.settings.set_value("controls","run",KEY_SPACE)
	shell.apply_settings()
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: muted keyboard %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d muted keyboard checks failed." % [failures.size(),checks])
		quit(1)
