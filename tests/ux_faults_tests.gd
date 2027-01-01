extends SceneTree
## Regressions for the eight faults in the 1 December 2026 interface review (commit 01287ea).
## Each check drives the real screen: menus, dialogs, panels and captions at 1440 x 900.

const Investigation=preload("res://game/ui/investigation.gd")
const ScenarioRosterEditor=preload("res://game/planner/scenario_roster_editor.gd")
const StatusVocabulary=preload("res://game/ui/status_vocabulary.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const SiteEditor=preload("res://game/planner/site_editor.gd")
const Localization=preload("res://game/ui/localization.gd")
const SCREEN=Rect2(0,0,1440,900)

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void: call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func run() -> void:
	root.size=Vector2i(1440,900)
	root.gui_embed_subwindows=true
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.enter_session()
	await session_loss(game)
	await dialogs(game)
	await planner_order(game)
	await tutorial(game)
	await plan(game)
	await status(game)
	await captions(game)
	await crew(game)
	await ghost(game)
	await main_menu(game)
	if failures.is_empty():
		print("PASS: interface fault regressions, %d checks." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d interface fault checks failed." % [failures.size(),checks])
		quit(1)

func button(parent: Node, text: String) -> Button:
	for node in parent.find_children("*","Button",true,false):
		if node.text==text: return node
	return null

func question(game) -> ConfirmationDialog:
	for node in game.shell.get_children():
		if node is ConfirmationDialog and not node.is_queued_for_deletion(): return node
	return null

## V14 (ACC-3762): the plan is seen before any tool, whole and without scrolling, and the tools sit in four named groups.
func planner_order(game) -> void:
	for view in [[Vector2i(1440,900),"en"],[Vector2i(960,600),"en"],[Vector2i(960,600),"es"]]:
		root.size=view[0]
		Localization.select_locale(view[1])
		game.open_site_setup()
		await settle(8)
		var where: String="%s %s" % [view[0],view[1]]
		var scroller: ScrollContainer=root.find_children("ScenarioSetupScroll","ScrollContainer",true,false).back()
		var editor: Control=scroller.get_child(0).get_children().filter(func(node): return node is SiteEditor)[0]
		var seen: Rect2=scroller.get_global_rect().intersection(editor.grid_scroll.get_global_rect()).grow(1.0)
		var hidden: int=editor.grid.get_children().filter(func(tile): return not seen.encloses(tile.get_global_rect())).size()
		check(editor.grid.get_child_count()==120 and hidden==0,"V14: every plan tile shows without scrolling at %s, %d hidden" % [where,hidden])
		check(scroller.get_h_scroll_bar().max_value<=scroller.get_h_scroll_bar().page,"V14: the planner fits its width at "+where)
		var filled: float=editor.plan_view.get_global_rect().get_area()/Vector2(root.get_visible_rect().size).x/root.get_visible_rect().size.y
		print("The plan has %d%% of the window at %s, drawn at %.2f" % [roundi(filled*100.0),where,editor.grid.zoom])
		check(filled>=(0.4 if view[0].x==1440 else 1.0/3.0),"#1895: the plan has the largest part of the window at %s: %.2f" % [where,filled])
		check(editor.side.size.y>=150.0,"#1895: the panel beside the plan keeps room to read at %s: %s" % [where,editor.side.size])
		check(editor.rail.get_child_count()==8 and not editor.pages.has("More"),"#1895: every group of tools has its own name, none is behind More, at "+where)
		for open in editor.rail.get_children():
			open.pressed.emit()
			await settle(3)
			var page: Control=editor.pages[open.text]
			check(open.get_global_rect().position.y>=editor.grid_scroll.get_global_rect().end.y and scroller.get_global_rect().encloses(open.get_global_rect()),"T-111: %s is in view under the plan at %s" % [open.text,where])
			check(page.is_visible_in_tree() and editor.pages.values().filter(func(other): return other.visible).size()==1 and page.find_children("*","Button",true,false).size()>=3,"T-111: %s opens its own tools" % open.text)
			check(editor.tray.get_child(0).size.x<=editor.tray.size.x and scroller.get_global_rect().encloses(editor.tray.get_global_rect()),"T-111: the tools of %s fit at %s" % [open.text,where])
			check(editor.grid.get_child(0).find_next_valid_focus()==page.find_children("*","Button",true,false)[0],"V14: Tab goes from the plan to the first tool at "+where)
		var setup: Window=scroller.get_window()
		setup.hide()
		setup.canceled.emit()
		await settle()
	Localization.select_locale("en")
	root.size=Vector2i(1440,900)
	await settle()

func session_loss(game) -> void:
	# #310: new campaigns start from the title screen, never from the Operations Desk mid-shift.
	for label in ["Open empty site","Take over functioning shop","Take on turnaround","Open practice sandbox"]:
		check(button(game.business_panel,label)==null,"the Operations Desk does not offer %s" % label)
	game.launch_business(1)
	for minute in 30: game.model.tick()
	game.handle_game_menu(2)
	await settle()
	check(game.model.s.minute==30 and question(game)!=null,"Menu > Restart asks first")
	question(game).confirmed.emit()
	await settle()
	check(game.model.s.minute==0,"confirming restarts the shift")
	game.handle_game_menu(2)
	await settle()
	check(question(game)==null,"nothing is asked when there is nothing to lose")

func fits(dialog: AcceptDialog, label: String) -> void:
	var ok: Rect2=Rect2(Vector2(dialog.position)+dialog.get_ok_button().global_position,dialog.get_ok_button().size)
	check(SCREEN.encloses(ok),"%s: the main button is on screen: %s" % [label,ok])
	check(SCREEN.encloses(Rect2(Vector2(dialog.position),Vector2(dialog.size))),"%s stays on screen" % label)

func shown_dialog(title: String) -> AcceptDialog:
	for node in root.find_children("*","AcceptDialog",true,false):
		if node.visible and node.title==title: return node
	return null

func dialogs(game) -> void:
	game.launch_business(1)
	ScenarioRosterEditor.open_live(game,game.crew_toggle,0)
	await settle()
	var roster=shown_dialog("Weekly roster")
	check(roster!=null,"the roster opens")
	fits(roster,"Weekly roster")
	roster.canceled.emit()
	await settle()
	game.open_site_setup()
	await settle()
	for pair in [["Belts & handoffs","Belts and handoffs"],["Check clearance","Walkway clearance"],["Machines","Machine editor"],["Weekly roster","Weekly roster"]]:
		var opener: Button=null
		for node in root.find_children("*","Button",true,false):
			if node.text!=pair[0] or node.get_window().title!="Site designer": continue
			var editor: Node=node.find_parent("SiteEditor")
			for key in editor.pages:
				if editor.pages[key].is_ancestor_of(node) and not node.is_visible_in_tree(): editor.show_group(key)
			if node.is_visible_in_tree(): opener=node
		check(opener!=null,"the designer offers "+pair[0])
		if opener==null: continue
		opener.pressed.emit()
		await settle(6)
		var dialog=shown_dialog(pair[1])
		check(dialog!=null,pair[1]+" opens")
		if dialog==null: continue
		fits(dialog,pair[1])
		dialog.hide()
		dialog.queue_free()
		await settle()
	# G-222: the longest page, in Spanish and in the small window.
	var designer: Node=root.find_child("SiteEditor",true,false)
	Localization.select_locale("es")
	root.size=Vector2i(960,600)
	await settle(8)
	for kind in ["links","stations"]:
		designer.open_equipment_editor(kind)
		await settle(8)
		var page: ConfirmationDialog=designer.get_children().filter(func(node): return node is ConfirmationDialog and node.visible).back()
		var room: Vector2=root.get_visible_rect().size
		check(page.position.y>=0 and page.position.y+page.size.y<=room.y and page.position.x+page.size.x<=room.x,"960x600, Spanish: %s fits, %s %s in %s" % [kind,page.position,page.size,room])
		page.hide()
		page.queue_free()
		await settle()
	Localization.select_locale("en")
	root.size=Vector2i(1440,900)
	await settle(8)
	var setup=shown_dialog("Site designer")
	if setup!=null:
		setup.hide()
		setup.queue_free()
	await settle()

func finish(model) -> int:
	while not model.shift_ended(): model.tick()
	return model.on_time()

func tutorial(game) -> void:
	game.shell.start_guide()
	await settle()
	check(finish(game.model.copy_model())==2,"an untouched First Shift keeps two promises")
	for cell in [Vector2i(4,3),Vector2i(4,2),Vector2i(5,4),Vector2i(6,2),Vector2i(3,3)]:
		var plan_entry=game.model.copy_model()
		check(plan_entry.place(1,cell,1).begins_with("Layout updated"),"Assembly can move to %s" % cell)
		check(finish(plan_entry)==8,"moving Assembly closer to Cutting at %s keeps all eight" % cell)
	game.selected_station=1
	await settle()
	check(game.shell.guide_step==2 and game.ghost!=null and int(game.ghost.s.minute)==0,"G-021: looking at a machine leads to the move; the Ghost is saved already")
	game.shell.stop_guide()

func plan(game) -> void:
	game.launch_business(1)
	var rows: Array[String]=game.inventory_surface.likely_lines()
	var actual=game.model.copy_model()
	finish(actual)
	for job in actual.s.jobs:
		var line: String=rows.filter(func(text): return text.begins_with("  Order %02d:" % (int(job.id)+1)))[0]
		if job.finished<0: check(line.contains("not delivered"),"an unfinished order is forecast as unfinished: "+line)
		elif job.finished>job.due: check(line.contains("%s, %d min late" % [game.model.clock_at(job.finished),job.finished-job.due]),"a late order is forecast late: "+line)
		else: check(line.contains("%s, on time" % game.model.clock_at(job.finished)),"an on-time order is forecast on time: "+line)
	var before: Dictionary=game.model.s.duplicate(true)
	game.inventory_surface.open_rules()
	await settle()
	check(game.report_text.text.contains("Earliest possible times.") and game.report_text.text.contains("LIKELY RESULT"),"the page labels the ideal plan and the likely result")
	check(not game.report_text.text.contains("finishes at 08:28 on time"),"the ideal plan no longer promises on-time delivery")
	check(game.model.s==before,"forecasting changes nothing")
	game.report_panel.hide()
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	check(game.inventory_surface.likely_lines()[1].contains("Not shown in scenarios"),"a scenario's scheduled events stay hidden")

func status(game) -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	await settle()
	check(Investigation.risk(game.model,game.model.s.jobs[0])=="Waiting for materials","a rush order with no kits is not On track")
	check(game.rush_promise_button.text.contains("Waiting for materials"),"the pinned promise says so: "+game.rush_promise_button.text)
	check(not StatusVocabulary.motion_rows(game.model)[0].text.contains("On track"),"the machine board agrees")
	# ACC-4668: an order whose machine is not on the floor names that machine.
	game.launch_business(1)
	var kept: Array=game.model.s.stations
	game.model.s.stations=kept.filter(func(station): return int(station.kind)!=1)
	var job: Dictionary=game.model.s.jobs[0]
	check(Investigation.risk(game.model,job)=="No machine for Assembly","a promise the floor cannot make names the machine: "+Investigation.risk(game.model,job))
	check(preload("res://game/ui/job_ticket.gd").progress_line(game.model,job).contains("needs a machine you do not have: Assembly."),"and so does the ticket")
	game.model.s.stations=kept
	check(not Investigation.risk(game.model,job).contains("No machine"),"with the machine the line is gone")

func captions(game) -> void:
	var hud=game.hud
	for mode in ["report","business","build","drawer"]:
		game.launch_business(1)
		await settle()
		match mode:
			"report": game.show_report()
			"business": game.open_business()
			"build": game.set_build_mode(true)
			"drawer":
				game.selected_station=0
				game.set_floor_drawer("machine",false)
		game.refresh()
		await settle(6)
		hud.sync_caption(Time.get_ticks_msec()+600000)
		OS.delay_msec(200)
		for cue in ["late","delivery"]: game.workshop_audio.play_cue(cue)
		await settle(3)
		var blocked: Array=hud.caption_obstacles()
		check(hud.visible_captions().size()==2,"%s: both captions show" % mode)
		for row in hud.visible_captions():
			check(SCREEN.encloses(row.rect),"%s: the %s caption is on screen: %s" % [mode,row.cue,row.rect])
			check(not blocked.any(func(rect): return rect.intersects(row.rect)),"%s: the %s caption covers no open control: %s" % [mode,row.cue,row.rect])
		game.report_panel.hide()
		game.business_panel.hide()
		game.set_build_mode(false)
		game.set_floor_drawer("",false)
	hud.sync_caption(Time.get_ticks_msec()+600000)

func crew(game) -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
	game.refresh()
	await settle(6)
	var hud=game.hud
	var bar: Rect2=hud.crew_box.get_global_rect()
	check(not bar.intersects(hud.minimap.get_global_rect()) and SCREEN.encloses(bar),"the crew bar stays clear of the mini-map and on screen: %s" % bar)
	var shown: Array=hud.avatars.filter(func(avatar): return avatar.visible)
	check(shown.size()==50 and hud.crew_next.visible,"fifty portraits with scroll arrows")
	var reached: Dictionary={}
	for step in 20:
		for avatar in shown:
			if hud.crew_scroll.get_global_rect().grow(1).encloses(avatar.get_global_rect()): reached[avatar]=true
		hud.crew_next.pressed.emit()
		await settle(2)
	check(reached.size()==50,"every portrait can be brought into view with the arrow: %d of 50" % reached.size())
	check(hud.crew_next.disabled,"the arrow stops at the last portrait")
	hud.crew_back.pressed.emit()
	await settle(2)
	check(not hud.crew_next.disabled,"the bar scrolls back")
	var last=shown.back()
	last.grab_focus()
	await settle(3)
	check(hud.crew_scroll.get_global_rect().grow(2).encloses(last.get_global_rect()),"keyboard focus brings a portrait into view")

func ghost(game) -> void:
	game.open_experiment()
	await settle(4)
	if game.experiment_panel.visible:
		check(SCREEN.encloses(game.experiment_panel.get_global_rect()),"the Ghost experiment panel fits: %s" % game.experiment_panel.get_global_rect())
	else: check(false,"the Ghost experiment opens")
	game.experiment_panel.hide()
	game.fork_baseline()
	var page=game.ghost_evidence
	var live: Dictionary=game.model.s.duplicate(true)
	# Show progress from the first step: on a fast machine the study can finish inside the usual 400 ms quiet time.
	page.study_quiet_ms=0
	page.study_slice_usec=0
	page.vary("rush_orders")
	var waited: int=0
	while shown_dialog("Running sensitivity tests")==null and game.experiment_running and waited<600:
		await process_frame
		waited+=1
	var dialog=shown_dialog("Running sensitivity tests")
	check(dialog!=null and dialog.dialog_text.contains("test 1 of 4"),"a long study shows its progress")
	if dialog!=null: dialog.canceled.emit()
	page.study_quiet_ms=400
	page.study_slice_usec=12000
	await settle(4)
	check(not game.experiment_running and page.sweep.cancelled and shown_dialog("Running sensitivity tests")==null,"the study can be cancelled")
	check(game.model.s==live,"a cancelled study leaves the live plan unchanged")
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	game.fork_baseline()
	page.vary("rush_orders")
	while game.experiment_running: await process_frame
	var direct: Dictionary=Experiment.threshold_sweep(game.model,game.ghost,"rush_orders",page.SWEEP_VALUES.rush_orders,page.horizon())
	check(page.sweep.trials==direct.trials and page.sweep.reversals==direct.reversals,"running in steps gives the same result as running at once")
	# Slow machine: every study runs in steps. One study ending and the next starting in the same frame must
	# never leave two progress dialogs holding the screen.
	page.study_quiet_ms=0
	page.study_slice_usec=0
	page.check_survival_in_steps()
	while game.experiment_running: await process_frame
	var open: Array=root.find_children("*","AcceptDialog",true,false).filter(func(node): return node.visible and node.title=="Running sensitivity tests")
	check(open.is_empty(),"a finished study leaves no progress dialog on screen")
	page.vary("supplier_delay")
	await process_frame
	open=root.find_children("*","AcceptDialog",true,false).filter(func(node): return node.visible and node.title=="Running sensitivity tests")
	check(open.size()==1,"the next study shows exactly one progress dialog: %d" % open.size())
	while game.experiment_running: await process_frame
	page.study_quiet_ms=400
	page.study_slice_usec=12000

func main_menu(game) -> void:
	# The top-bar Menu offers a way back to the title, asking first when a shift is under way.
	var popup: PopupMenu=game.game_menu.get_popup()
	check(popup.get_item_index(100)>=0 and popup.get_item_text(popup.get_item_index(100))=="Main menu","Menu lists Main menu")
	# G-010: three headings, and every entry under the one it belongs to.
	var under: Dictionary={}
	var heading: String=""
	for at in popup.item_count:
		if popup.is_item_separator(at):
			heading=popup.get_item_text(at)
			under[heading]=[]
		else: under.get(heading,[]).append(popup.get_item_id(at))
	check(under=={"Game":[0,1,2,7,17,4,100],"Desks":[8,9,10,11,12,13,14,15,16].filter(func(id): return not game.desk_missing(id)),"Help and view":[3,19,18,5,6]},"the Menu has three headed groups: "+str(under))
	check(["Game","Desks","Help and view"].all(func(words): return not Localization.spanish_entry(words).is_empty()),"the headings have Spanish")
	for flip in 2: # the entries that change their words are found by id, not by place
		game.handle_game_menu(5)
		check(popup.get_item_text(popup.get_item_index(5))==("Motion: reduced" if game.reduced_motion else "Motion: smooth") and popup.get_item_text(popup.get_item_index(3))=="Field guide","Motion names its state and nothing else is renamed")
	game.restart()
	for minute in 10: game.model.tick()
	game.handle_game_menu(100)
	await settle()
	check(question(game)!=null and not game.shell.is_open(),"Menu > Main menu asks before leaving a running shift")
	question(game).confirmed.emit()
	await settle()
	check(game.shell.is_open() and game.shell.screen==game.shell.TITLE,"confirming returns to the main menu")
