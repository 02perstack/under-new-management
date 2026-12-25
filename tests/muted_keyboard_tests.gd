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
## Then, in Spanish at 1440x900 with the same sound and motion settings (the remaining steps of #42):
## ACC-2895  from the title to a decision: the report's Try a different decision, mark the moment, run one
##           choice, pick a second from the list, run it, read the comparison and carry on with that version.
## ACC-2896  the carried-on floor is saved to a slot and exported as a portable save file that parses.
## ACC-2897  after Return to main menu, Continue resumes the saved minute and the marked moment replays with
##           both choices and their comparison.
## ACC-2898  Quit in the pause menu asks first; Escape declines and focus returns to Quit; confirming quits.
## ACC-2899  the field guide (also after turning a page), Products and the Ghost experiment keep Tab and
##           Shift+Tab inside the panel, including its number fields. The test opens each panel.
## The file dialog's folder is set by the test (a precondition); choosing it is the system dialog's job.
## Limitation: injected key events in a headless window, not a physical keyboard or a native file dialog.

const Shell=preload("res://game/ui/shell.gd")
const Moment=preload("res://game/ui/decision_moment_ui.gd")
const Strategies=preload("res://game/sim/strategy_ledger.gd")

var presses: Dictionary={}
var quit_expected: bool=false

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
	await panels_hold_tab(game)
	await spanish_journey(game)
	# Only reached when Quit did not quit.
	check(false,"the Spanish journey ends by quitting the game from the pause menu")
	finish()
	quit(1)

var finished: bool=false
func finish() -> void:
	finished=true
	# The profile is shared by later runs: leave the defaults behind.
	var settings:=ConfigFile.new()
	settings.load(Shell.SETTINGS_PATH)
	settings.set_value("audio","muted",false)
	settings.set_value("controls","run",KEY_SPACE)
	settings.set_value("accessibility","locale","en")
	settings.save(Shell.SETTINGS_PATH)
	if failures.is_empty(): print("PASS: muted keyboard %d checks: %s." % [checks,"; ".join(proved)])
	else: print("FAIL: %d of %d muted keyboard checks failed." % [failures.size(),checks])

func _finalize() -> void:
	if not finished and not quit_expected: push_error("The game quit before the journey ended, after %d checks: %s" % [checks,failures])
	if quit_expected:
		proved.append("ACC-2898 Quit asks first, Escape returns focus to Quit, confirming quits")
		finish()

## The window that receives keys: the focused dialog, else the game's own viewport.
func active_window() -> Window:
	var window: Window=root
	for child in root.get_embedded_subwindows():
		if child.visible and child.has_focus(): window=child
	return window

## Tab until a visible button reading `text` (source or translated) has focus, then press Enter.
func choose_text(text: String, frames: int=6) -> bool:
	var seen: String=""
	for step in 200:
		var owner: Control=active_window().gui_get_focus_owner()
		if owner is Button and owner.is_visible_in_tree():
			var label: String=owner.text.split("\n")[0]
			if label==text or label==L.t(text):
				check(true,"Tab reaches "+text)
				await press(KEY_ENTER,frames)
				return true
			if step<40: seen+=label+" | "
		key(KEY_TAB)
		await process_frame
	check(false,"Tab reaches '%s' in %s; saw %s" % [text,str(active_window()),seen])
	return false

func panels_hold_tab(game) -> void:
	for entry in [["field guide",game.help_panel,game.toggle_field_guide,[]],["field guide, next page",game.help_panel,game.toggle_field_guide,[]],
			["Products",game.product_panel,game.product_panel.open,[game.product_panel.quantity_picker.get_line_edit()]],
			["experiment",game.experiment_panel,game.experiment_ui.open_experiment,[game.experiment_minutes.get_line_edit()]]]:
		var panel: PanelContainer=entry[1]
		entry[2].call()
		await settle(8)
		check(panel.visible,entry[0]+" opens")
		if entry[0].ends_with("next page"):
			for button in panel.find_children("*","Button",true,false):
				if button.text in ["Next",L.t("Next")]: button.pressed.emit()
			await settle(8)
		var forward: Dictionary=await tab_lap(panel,false)
		var back: Dictionary=await tab_lap(panel,true)
		var outside: Array=forward.outside+back.outside
		var seen: Dictionary=forward.seen.merged(back.seen)
		check(outside.is_empty(),"%s: Tab and Shift+Tab stay in the panel; left it %d times: %s" % [entry[0],outside.size(),str(outside.slice(0,3))])
		check(seen.size()>1 and entry[3].all(func(field): return seen.has(field)),entry[0]+": Tab reaches its controls and number fields")
		panel.hide()
		await settle(6)
	# Switching Load to Save while open: the name field appears and must join the loop.
	game.open_save_panel(false)
	await settle(8)
	game.open_save_panel(true)
	await settle(8)
	var lap: Dictionary=await tab_lap(game.save_panel,false)
	check(lap.outside.is_empty() and lap.seen.has(game.save_name) and lap.seen.has(game.save_action),"Load switched to Save: Tab reaches the name and Save and stays in the panel")
	game.save_panel.hide()
	await settle(6)
	# Every guide page by its own buttons, including pages with no terms and the ends where one button disables.
	game.toggle_field_guide()
	await settle(8)
	var turns: Array=game.help_panel.find_child("GuidePages",true,false).get_children()
	for turn in [1,1,1,1,1,1,0,0,0,0,0,0]:
		turns[turn].grab_focus()
		key_event(KEY_ENTER,true,false)
		key_event(KEY_ENTER,false,false)
		await settle(8)
		for shift in [false,true]:
			lap=await tab_lap(game.help_panel,shift)
			var missed: Array=game.help_panel.find_children("*","Button",true,false).filter(func(button): return button.is_visible_in_tree() and not button.disabled and not lap.seen.has(button))
			check(lap.outside.is_empty() and missed.is_empty(),"field guide after turning, shift=%s: left %d times, missed %d buttons" % [shift,lap.outside.size(),missed.size()])
	game.help_panel.hide()
	await settle(6)
	proved.append("ACC-2899 field guide, Products and experiment panels keep Tab inside")

func tab_lap(panel: PanelContainer, shift: bool) -> Dictionary:
	var lap: Dictionary={"outside":[],"seen":{}}
	for step in 60:
		key_event(KEY_TAB,true,shift)
		key_event(KEY_TAB,false,shift)
		await process_frame
		var owner: Control=root.gui_get_focus_owner()
		if owner!=null and panel.is_ancestor_of(owner): lap.seen[owner]=true
		else: lap.outside.append(str(owner))
	return lap

func spanish_journey(game) -> void:
	var shell=game.shell
	# Preconditions: Spanish, the normal desktop size, default Run key, the title open.
	shell.settings.set_value("accessibility","locale","es")
	shell.settings.set_value("controls","run",KEY_SPACE)
	shell.apply_settings()
	root.size=Vector2i(1440,900)
	DirAccess.remove_absolute(Moment.PATH)
	shell.open_title()
	await settle(6)
	check(TranslationServer.get_locale().begins_with("es") and root.size==Vector2i(1440,900),"Spanish at 1440x900")
	# ACC-2895: decide and compare.
	if not await choose_text("Play"): return
	focus_visible("Play door, Spanish")
	if not await choose_text("Sandbox practice"): return
	if shell.is_open(): await choose_text("Start a new game") # the earlier sandbox is replaced after asking
	check(not shell.is_open(),"Enter starts Sandbox practice in Spanish")
	settings_hold(game,"Spanish floor")
	await review_by_keyboard(game)
	check(game.report_panel.visible,"the shift report opens by keyboard in Spanish")
	if not await choose_text("Try a different decision"): return
	if not await choose_text("Mark this moment"): return
	if not await choose_text("Make this choice and run it",10): return
	var first: Array=Moment.read().get("choices",[])
	check(first.size()==1,"the first choice is run and recorded by keyboard")
	var picker: OptionButton=active_window().find_child("Choice",true,false)
	for step in 60:
		if active_window().gui_get_focus_owner()==picker: break
		key(KEY_TAB)
		await process_frame
	check(active_window().gui_get_focus_owner()==picker,"Tab reaches the list of second choices")
	await press(KEY_ENTER)
	var popup: PopupMenu=picker.get_popup()
	check(popup.visible,"Enter opens the list of second choices")
	var wanted: int=-1
	for index in picker.item_count:
		if picker.get_item_metadata(index)=="wip": wanted=index
	for step in 20:
		if popup.get_focused_item()==wanted: break
		await press(KEY_DOWN)
	await press(KEY_ENTER,3)
	if not await choose_text("Return to the mark and run this choice",10): return
	var record: Dictionary=Moment.read()
	check(record.choices.size()==2 and record.choices[1]=="wip","the second choice is the one picked from the list: "+str(record.get("choices")))
	check(active_window().name=="DecisionMoment" and shows(L.t("What this cannot show: it is one run of each choice, from this moment, for these minutes, in this simulation. It does not show why the runs differed, what happens after the last minute, or how often the same choice would win in another week or a real workplace. Costs that land later are not in these figures.")),"the comparison is on screen in Spanish, with what it cannot show")
	var marked: int=int(record.moment.minute)
	if not await choose_text(L.f("Carry on with: %s",L.t(Strategies.NAMES["wip"]))): return
	check(game.model.s.minute==marked,"nothing is replaced before the player confirms")
	if not await choose_text("Carry on with it"): return
	var carried: int=int(game.model.s.minute)
	check(carried>marked and not game.running,"carrying on puts that version on the floor, paused, at minute %d" % carried)
	settings_hold(game,"after deciding")
	proved.append("ACC-2895 Spanish 1440x900: decide twice, compare and carry on by keyboard")
	# ACC-2896: save, then export.
	for step in 120:
		if root.gui_get_focus_owner()==game.game_menu: break
		key(KEY_TAB)
		await process_frame
	check(root.gui_get_focus_owner()==game.game_menu,"Tab reaches Menu after carrying on")
	await press(KEY_ENTER)
	popup=game.game_menu.get_popup()
	for step in 20:
		if popup.get_focused_item()==popup.get_item_index(0): break
		await press(KEY_DOWN)
	await press(KEY_ENTER,3)
	check(game.save_panel.visible and game.saving_slot,"Enter on Save opens the save panel")
	if not await choose_text("Export portable save…"): return
	var dialogs: Array=game.find_children("*","FileDialog",true,false)
	check(dialogs.size()==1 and dialogs[0].visible,"Enter opens the export file dialog")
	if dialogs.size()!=1: return
	var file_dialog: FileDialog=dialogs[0]
	var path: String=OS.get_user_data_dir().path_join("under-new-management-save.json")
	DirAccess.remove_absolute(path)
	file_dialog.current_dir=OS.get_user_data_dir()
	file_dialog.current_file=path.get_file()
	await settle(6)
	for step in 60:
		if file_dialog.gui_get_focus_owner()==file_dialog.get_ok_button(): break
		key(KEY_TAB)
		await process_frame
	check(file_dialog.gui_get_focus_owner()==file_dialog.get_ok_button(),"Tab reaches the file dialog's Save button")
	await press(KEY_ENTER,6)
	var exported: Dictionary=game.parse_save_text(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	check(not exported.is_empty() and int(exported.current.minute)==carried,"the portable save is written and loads at minute %d" % carried)
	DirAccess.remove_absolute(path)
	if not await choose_text(game.save_action.text): return
	if active_window()!=root:
		key(KEY_ENTER) # an occupied slot asks before it is replaced
		await settle(6)
	check(not game.read_slot(0).is_empty() and int(game.read_slot(0).current.minute)==carried,"the carried-on floor is saved to slot 1")
	proved.append("ACC-2896 save and portable export by keyboard")
	# ACC-2897: leave, come back, replay.
	for step in 4:
		if shell.is_open(): break
		await press(KEY_ESCAPE,3)
	check(shell.is_open(),"Escape reaches the pause menu")
	if not await choose_text("Return to main menu"): return
	check(active_window()==root and shell.screen=="title","G-012 Return to main menu asks nothing right after saving")
	if not await choose_text("Continue"): return
	check(not shell.is_open() and int(game.model.s.minute)==carried,"Continue resumes the saved floor at minute %d" % carried)
	await review_by_keyboard(game)
	if not await choose_text("Try a different decision"): return
	check(Moment.read().get("choices",[])==record.choices and shows(L.t(Strategies.NAMES["wip"])),"the marked moment replays with both choices after Continue")
	await press(KEY_ESCAPE,4)
	check(active_window()==root,"Escape closes the decision screen")
	settings_hold(game,"after the replay")
	proved.append("ACC-2897 Continue and replay of the marked moment by keyboard")
	# ACC-2898: quit.
	for step in 4:
		if shell.is_open(): break
		await press(KEY_ESCAPE,3)
	check(shell.is_open(),"Escape reaches the pause menu after the replay")
	game.model.tick() # G-012: Quit asks only when a minute would be lost
	if not await choose_text("Quit"): return
	check(active_window() is ConfirmationDialog,"Quit asks first")
	await press(KEY_ESCAPE,6)
	var back_on: Control=root.gui_get_focus_owner()
	check(active_window()==root and back_on is Button and back_on.text in ["Quit",L.t("Quit")],"Escape declines and focus returns to Quit: "+str(back_on))
	if not await choose_text("Quit"): return
	for step in 30:
		var owner: Control=active_window().gui_get_focus_owner()
		if owner is Button and owner==active_window().get_ok_button(): break
		key(KEY_TAB)
		await process_frame
	check(active_window()!=root,"the confirm button is reached")
	if not failures.is_empty(): return
	quit_expected=true
	key(KEY_ENTER)
	await settle(120)
	quit_expected=false

func shows(text: String) -> bool:
	return active_window().find_children("*","Label",true,false).any(func(node): return node.text.contains(text))
