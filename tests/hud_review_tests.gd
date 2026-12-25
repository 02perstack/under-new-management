extends "res://tests/test_case.gd"
## HUD review proofs (ACC-031..ACC-034): locale number and money formatting, the Orders
## overdue badge at every window size, tooltips on the visible rail and HUD buttons, large-text
## settings that really change font sizes, the roster fatigue badge, preflight modal fit without a
## display, Q/E/W through real key events, and the HUD zoom buttons with their zoom anchor.

const L=preload("res://game/ui/localization.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Preflight=preload("res://game/planner/scenario_preflight_dialog.gd")

var proved: Array[String]=[]
var preflight_effective_font: float=0.0

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	number_checks()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	await cash_chip_checks(game)
	await overdue_badge_checks(game)
	at_risk_alert_checks(game)
	await tooltip_checks(game)
	await text_scale_checks(game)
	await roster_badge_checks(game)
	await camera_input_checks(game)
	await zoom_checks(game)
	await preflight_fit_checks(game)
	await goals_checks(game)
	L.select_locale("en")
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: %s." % "; ".join(proved))
		quit(0)
	else:
		print("FAIL: %d HUD review checks failed." % failures.size())
		quit(1)

# --- ACC-031: locale-aware numbers and money ---------------------------------------------------

func number_checks() -> void:
	L.select_locale("en")
	check(L.number(12000)=="12,000" and L.number(1234567)=="1,234,567" and L.number(999)=="999","English groups digits with commas")
	check(L.money(12000)=="$12,000" and L.money(-1500)=="-$1,500","English money has its sign before the symbol (G-036)")
	L.select_locale("es")
	check(L.number(9000)=="9000","Spanish leaves four-digit numbers ungrouped (CLDR es): "+L.number(9000))
	check(L.number(12000)=="12.000" and L.number(1234567)=="1.234.567","Spanish groups five digits and more with full stops")
	check(L.number(-25000)=="-25.000","Spanish negative numbers lead with a minus")
	check(L.money(12000)=="12.000 $" and L.money(-1500)=="-1500 $","Spanish money puts the symbol after the amount: "+L.money(12000))
	L.select_locale("en")
	proved.append("English $12,000 and Spanish 12.000 $ number and money formats")

func cash_chip_checks(game) -> void:
	game.model.s.cash=12345
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.refresh()
		await settle(1)
		var shown: String=game.hud.cash_value.text
		check(shown==("$12,345" if locale=="en" else "12.345 $"),"%s cash chip uses the locale format: %s" % [locale,shown])
	L.select_locale("en")
	game.refresh()
	proved.append("the HUD cash chip follows the locale")

# --- ACC-032: the overdue badge on Orders -------------------------------------------------------

func badge_problems(game, button: Button, label: String) -> Array[String]:
	var problems: Array[String]=[]
	var badge: Label=game.alert_badge(button)
	if badge==null or not badge.is_visible_in_tree():
		problems.append("%s: no visible alert badge on %s" % [label,button.name])
		return problems
	if not badge.text.begins_with("!") or not badge.text.substr(1).is_valid_int():
		problems.append("%s: badge shows \"%s\", not a ! with a count" % [label,badge.text])
	var box: Rect2=button.get_global_rect()
	var mark: Rect2=badge.get_global_rect()
	if not box.grow(0.5).encloses(mark): problems.append("%s: badge %s sticks out of the button %s" % [label,mark,box])
	if not Rect2(Vector2.ZERO,game.ui.size).grow(0.5).encloses(mark): problems.append("%s: badge is off screen %s" % [label,mark])
	var needed: Vector2=badge.get_combined_minimum_size()
	if badge.size.x<needed.x-0.5 or badge.size.y<needed.y-0.5: problems.append("%s: badge %s is smaller than its text %s" % [label,badge.size,needed])
	# The title is laid out (and ellipsised) inside the face's content margins, so the reserved right
	# margin keeps the text clear of the badge in every button state.
	# #68: a strip button puts its caption under the icon, so the corner badge must stay above the caption.
	if button.has_meta("corner_badge"):
		var line: float=button.get_theme_font("font").get_height(button.get_theme_font_size("font_size"))
		var face: StyleBox=button.get_theme_stylebox("normal")
		if mark.end.y>box.end.y-face.get_margin(SIDE_BOTTOM)-line+0.5: problems.append("%s: badge covers the caption" % label)
	for state in ([] if button.has_meta("corner_badge") else ["normal","hover","pressed","focus"]):
		var face: StyleBox=button.get_theme_stylebox(state)
		if button.size.x-face.get_margin(SIDE_RIGHT)>badge.position.x+0.5:
			problems.append("%s: %s text area runs under the badge" % [label,state])
	var spoken: String=str(button.get("accessibility_name")) if "accessibility_name" in button else ""
	if not spoken.contains(badge.text.substr(1)): problems.append("%s: accessible name \"%s\" omits the count" % [label,spoken])
	return problems

func overdue_badge_checks(game) -> void:
	var job: Dictionary=game.model.s.jobs[0]
	var due: int=job.due
	job.due=-1
	var cases: Array=[[Vector2i(1440,900),false],[Vector2i(800,600),false],[Vector2i(800,600),true],[Vector2i(960,600),true],[Vector2i(640,360),true]]
	var checked: int=0
	for entry in cases:
		for locale in ["en","es"]:
			root.size=entry[0]
			game.shell.settings.set_value("accessibility","floor_text",entry[1])
			L.select_locale(locale)
			game.apply_floor_text(2 if entry[1] else 0)
			game.layout_floor_toolbar()
			game.refresh()
			await settle()
			var label: String="%d × %d %s%s" % [entry[0].x,entry[0].y,locale," large text" if entry[1] else ""]
			check(game.hud.compact==(entry[0].x<1000 or entry[0].y<625),"%s uses the expected HUD" % label)
			var problems: Array[String]=badge_problems(game,game.orders_toggle,label)
			check(problems.is_empty(),"; ".join(problems))
			check(game.order_issue(job)=="Overdue","the fixture order is overdue")
			checked+=1
	job.due=due+100000
	game.refresh()
	await settle()
	check(not game.alert_badge(game.orders_toggle).visible,"the badge clears when no order needs attention")
	job.due=due
	root.size=Vector2i(1440,900)
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.apply_floor_text(0)
	game.layout_floor_toolbar()
	L.select_locale("en")
	game.refresh()
	await settle()
	proved.append("an overdue order shows a visible, unclipped !N badge on Orders in %d window, text-size and language cases" % checked)

## #1213 (ACC-2651): an open order due within 30 minutes is on the alert board before it is late.
func at_risk_alert_checks(game) -> void:
	const Investigation=preload("res://game/ui/investigation.gd")
	var job: Dictionary=game.model.s.jobs[0]
	var due: int=job.due
	var minute: int=int(game.model.s.minute)
	# G-029: within the last half hour an order is named only when the forecast ends after its promise.
	var stage: int=int(job.stage)
	job.stage=game.model.INSPECTION # one step left, so half an hour is enough
	var steps: int=game.model.remaining_operations(job).size()
	# The forecast takes orders by due time: with the others out of the way, only this order's own promise changes.
	var promised: Array=game.model.s.jobs.map(func(other): return int(other.due))
	for other in game.model.s.jobs: other.due=int(other.due)+1000
	job.due=minute
	var finish: int=int(Daily.estimate(game.model).filter(func(row): return int(row.id)==int(job.id))[0].finish)+Investigation.WALK_MINUTES*steps
	check(finish>minute and finish<minute+30,"the first order can be made within half an hour: %d" % finish)
	for entry in [[minute,"At risk"],[finish-1,"At risk"],[finish,""],[minute+31,""],[minute-1,"Overdue"]]:
		job.due=entry[0]
		var issues: Array=Investigation.alerts(game).filter(func(alert): return alert.category=="Delivery" and int(alert.index)==int(job.id)).map(func(alert): return alert.issue)
		check(issues==([] if entry[1]=="" else [entry[1]]),"order due %d at minute %d raises %s: %s" % [entry[0],minute,entry[1],issues])
	job.due=minute+5
	game.report_dialogs.show_alert_board()
	check(game.report_links.get_children().any(func(link): return link is Button and link.text.ends_with("At risk")),"the alert board lists the at-risk order")
	check(game.report_text.text!=L.t("No stoppages or risks right now."),"the board does not say no risks")
	game.report_panel.hide()
	game.inspector_history.clear()
	for index in promised.size(): game.model.s.jobs[index].due=promised[index]
	job.due=due
	job.stage=stage
	game.refresh()
	proved.append("an order that is due soon and that the forecast misses is on the alert board as At risk")

# --- ACC-033: tooltips on the visible rail and HUD buttons ---------------------------------------

func tooltip_checks(game) -> void:
	check(not game.floor_cursor_button.is_visible_in_tree(),"the legacy floor cursor button stays hidden (its key still toggles the cursor)")
	check(game.hud.rail.map(func(button): return button.get_meta("tool"))==["Select","Machines","Lenses","Undo","Redo"],"the rail holds the five floor tools")
	var buttons: Array=game.hud.rail+game.hud.camera_buttons+game.hud.overlay_chips+game.hud.wall_buttons+[game.hud.speed_chip]+[game.hud.minimap,game.play_button,game.mode_button,game.crew_toggle,
		game.orders_toggle,game.floor_tools,game.game_menu,game.station_toggle,game.release_rule_button,game.clearance_button,game.priorities_button]+game.optional_toolbar
	var visible: Array=buttons.filter(func(button): return button.is_visible_in_tree())
	check(visible.size()>=17,"most HUD buttons are visible for the tooltip proof (%d; the speed control is one chip)" % visible.size())
	for button in visible:
		var tip: String=button.get_tooltip(button.size*0.5)
		check(not tip.strip_edges().is_empty(),"%s has a tooltip" % button.name)
		check(tip.strip_edges()!=button.text.strip_edges(),"ACC-081: %s tooltip says what it does, not just its caption \"%s\"" % [button.name,button.text])
		# B5: the rail label is already on the button, so its tooltip is the description alone.
		if button in game.hud.rail: check(tip.length()>10 and not tip.begins_with(button.text.strip_edges()+"\n"),"rail %s tooltip describes the tool without repeating its caption: %s" % [button.name,tip])
		if button in game.hud.camera_buttons: check(tip.contains("Rotate") or tip.contains("Zoom"),"camera %s tooltip names the action: %s" % [button.name,tip])
	for button in [game.hud.catalogue_button,game.station_toggle,game.receiving_button,game.shipping_button,game.safety_button,game.warehouse_button,game.cap_button,game.policy_button]:
		var spoken: String=button.get_tooltip(button.size*0.5).strip_edges()
		check(spoken!=button.text.strip_edges() and not spoken.is_empty(),"ACC-081: %s tooltip is not its caption \"%s\"" % [button.name,button.text])
	proved.append("%d visible rail, camera, overlay, wall and toolbar buttons (rail Cursor included) carry tooltips" % visible.size())
	await drawer_tooltip_checks(game)
	await key_hint_checks(game)

## Machine drawer buttons from button_at (Inspect work queue, Investigate stoppage…, …) and
## the upgrade button explain what they do instead of repeating their captions.
func drawer_tooltip_checks(game) -> void:
	game.hud_panels.focus_station(0)
	game.set_floor_drawer("machine")
	game.refresh()
	game.localise_toolbar()
	await settle()
	var drawer: Array=game.station_drawer.filter(func(node): return node is Button and node.has_meta("source_text"))
	check(drawer.size()>=10,"the machine drawer has its button_at buttons (%d)" % drawer.size())
	for button in drawer+[game.station_investigate_button,game.station_queue_button,game.upgrade_button]:
		var tip: String=button.tooltip_text.strip_edges()
		check(not tip.is_empty(),"drawer %s has a tooltip" % button.get_meta("source_text"))
		check(tip!=button.text.strip_edges() and tip!=str(button.get_meta("source_text")).strip_edges(),"drawer %s tooltip says what it does, not its caption: %s" % [button.get_meta("source_text"),tip])
		check(tip.length()>str(button.get_meta("source_text")).length()+15,"drawer %s tooltip is a sentence: %s" % [button.get_meta("source_text"),tip])
	check(game.station_queue_button.tooltip_text.contains("waiting"),"Inspect work queue explains the queue: "+game.station_queue_button.tooltip_text)
	check(game.station_investigate_button.tooltip_text.contains("stopped"),"Investigate stoppage explains the stoppage: "+game.station_investigate_button.tooltip_text)
	check(game.upgrade_button.tooltip_text.contains("Mk") and game.upgrade_button.tooltip_text.contains(game.upgrade_button.text),"upgrade tooltip explains the upgrade and keeps the quote: "+game.upgrade_button.tooltip_text)
	proved.append("%d machine drawer buttons and the upgrade button carry tooltips that differ from their captions" % drawer.size())

## floor_hud.gd:shown_keys replaces each default "(W)/(Q)/(E)/(V)" hint with the key the
## player bound, in the shown tooltips (rail and camera).
func key_hint_checks(game) -> void:
	var shell=game.shell
	var saved: Dictionary={}
	for hint in game.hud.KEY_HINTS: saved[game.hud.KEY_HINTS[hint]]=shell.settings.get_value("controls",game.hud.KEY_HINTS[hint]) if shell.settings.has_section_key("controls",game.hud.KEY_HINTS[hint]) else null
	for hint in game.hud.KEY_HINTS:
		var action: String=game.hud.KEY_HINTS[hint]
		var default_text: String="Press %s now" % hint
		check(game.hud.shown_keys(default_text)=="Press (%s) now" % OS.get_keycode_string(shell.shortcut(action)),"default %s hint names the bound key" % action)
		shell.settings.set_value("controls",action,KEY_K)
		check(game.hud.shown_keys(default_text)=="Press (K) now","remapped %s shows (K): %s" % [action,game.hud.shown_keys(default_text)])
		if saved[action]==null: shell.settings.erase_section_key("controls",action)
		else: shell.settings.set_value("controls",action,saved[action])
	check(game.hud.shown_keys("No key here")=="No key here","text without a key hint is unchanged")
	shell.settings.set_value("controls","camera_left",KEY_J)
	game.hud.localise()
	var cameras: Array=game.hud.camera_buttons.map(func(button): return button.get_tooltip(button.size*0.5))
	for action in saved:
		if saved[action]==null:
			if shell.settings.has_section_key("controls",action): shell.settings.erase_section_key("controls",action)
		else: shell.settings.set_value("controls",action,saved[action])
	game.hud.localise()
	game.localise_toolbar()
	check(cameras.any(func(tip): return tip.contains("(J)")),"camera tooltips name the remapped rotate key (J): %s" % [cameras])
	proved.append("shown_keys shows remapped W/Q/E/V keys in rail and camera tooltips")

# --- ACC-033: large-text settings change real font sizes ----------------------------------------

func text_scale_checks(game) -> void:
	var shell=game.shell
	for window in [Vector2i(640,360),Vector2i(1440,900)]:
		root.size=window
		var sizes: Dictionary={}
		for large in [false,true]:
			shell.settings.set_value("accessibility","floor_text",large)
			shell.apply_settings()
			game.layout_floor_toolbar()
			game.show_report()
			await settle()
			sizes[large]={"report":game.report_text.get_theme_font_size("font_size"),"status":game.status.get_theme_font_size("font_size"),
				"rail":game.hud.rail[0].get_theme_font_size("font_size"),"orders":game.orders_toggle.get_theme_font_size("font_size")}
			game.report_panel.hide()
		for part in sizes[false]:
			check(sizes[true][part]>sizes[false][part],"Floor text: Larger enlarges %s text at %s (%d → %d)" % [part,window,sizes[false][part],sizes[true][part]])
		var menu: Dictionary={}
		for points in [16,24]:
			shell.settings.set_value("accessibility","menu_text_size",points)
			shell.apply_settings()
			shell.open_pause()
			shell.open_settings()
			await settle()
			var first: Button=shell.menu_box.get_children().filter(func(node): return node is Button)[0]
			menu[points]=first.get_theme_font_size("font_size")
		check(menu[24]>menu[16] and absf(float(menu[24])/menu[16]-1.5)<0.15,"the 24-point menu setting enlarges menu buttons 1.5× at %s (%d → %d)" % [window,menu[16],menu[24]])
		shell.settings.set_value("accessibility","menu_text_size",16)
		shell.settings.set_value("accessibility","floor_text",false)
		shell.apply_settings()
		for step in 3:
			if shell.is_open(): shell.close_menu()
		check(not shell.is_open(),"the menus close back to the floor")
	root.size=Vector2i(1440,900)
	game.layout_floor_toolbar()
	await settle()
	proved.append("Floor text and the 24-point menu setting each change real font sizes at 640 × 360 and 1440 × 900 when compared off and on in the same window")

# --- ACC-034: roster fatigue badge, real key events, zoom buttons and preflight fit -------------

func roster_badge_checks(game) -> void:
	Wellbeing.ensure(game.model)
	game.model.s.workers[1].wellbeing.fatigue=650
	game.model.s.workers[2].wellbeing.fatigue=850
	game.model.s.workers[3].wellbeing.fatigue=200
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.open_people()
		await settle()
		var rows: Array=range(game.people_roster.item_count).map(func(row): return game.people_roster.get_item_text(row))
		var tired: String="Tired 65%" if locale=="en" else "Cansancio 65 %"
		var exhausted: String="Exhausted 85%" if locale=="en" else "Agotamiento 85 %"
		check(rows[1].ends_with(" · "+tired),"%s roster shows %s: %s" % [locale,tired,rows[1]])
		check(rows[2].ends_with(" · "+exhausted),"%s roster shows %s: %s" % [locale,exhausted,rows[2]])
		check(not rows[3].contains("20") and not rows[3].contains("Tired"),"%s roster has no fatigue badge below the tired band: %s" % [locale,rows[3]])
		game.people_panel.hide()
	L.select_locale("en")
	for index in [1,2,3]: game.model.s.workers[index].wellbeing.fatigue=0
	game.refresh()
	proved.append("the Crew roster shows Tired/Exhausted n% badges in English and Spanish")

func key(code: Key) -> void:
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event)
		await settle(1)

func camera_input_checks(game):
	var focused=root.gui_get_focus_owner()
	if focused!=null: focused.release_focus()
	await settle(1)
	var start: int=game.wall_view.turn
	await key(KEY_Q)
	check(game.wall_view.turn==posmod(start-1,4),"Q turns the camera left through a real key event")
	await key(KEY_E)
	await key(KEY_E)
	check(game.wall_view.turn==posmod(start+1,4),"E turns the camera right through a real key event")
	await key(KEY_Q)
	var mode: int=game.wall_view.mode
	await key(KEY_W)
	check(game.wall_view.mode==(mode+1)%3,"W cycles walls through a real key event")
	await key(KEY_W)
	await key(KEY_W)
	check(game.wall_view.mode==mode and game.wall_view.turn==start,"three W presses and Q, E, E, Q return to the starting view")
	proved.append("Q, E and W work through pushed key events")

func click(button: Button) -> void:
	var centre: Vector2=button.get_global_rect().get_center()
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=centre
		event.global_position=centre
		event.pressed=down
		root.push_input(event,true)
		await settle(1)

func zoom_checks(game) -> void:
	var anchor=Vector2(720,470)
	var zoom_in: Button=game.hud.camera_buttons.filter(func(button): return button.name=="ZoomIn")[0]
	var zoom_out: Button=game.hud.camera_buttons.filter(func(button): return button.name=="ZoomOut")[0]
	game.zoom=1.0
	var cell: Vector2i=game.from_screen(anchor)
	var point: Vector2=game.floor_camera.floor_point(anchor)
	await click(zoom_in)
	check(is_equal_approx(game.zoom,1.1),"the HUD + button zooms in by a tenth (%s)" % game.zoom)
	# B5: the exact floor point under the anchor holds still, not the centre of its tile.
	check(game.from_screen(anchor)==cell and game.floor_camera.floor_point(anchor).distance_to(point)<0.01,"zooming in keeps the anchored point at the view centre")
	var wheel_at=Vector2(410,300)
	var held: Vector2=game.floor_camera.floor_point(wheel_at)
	game.floor_camera.zoom_camera(0.1,wheel_at)
	check(game.floor_camera.floor_point(wheel_at).distance_to(held)<0.01,"wheel zoom holds the exact point under the cursor")
	game.floor_camera.zoom_camera(-0.1,wheel_at)
	await click(zoom_out)
	await click(zoom_out)
	check(is_equal_approx(game.zoom,0.9),"the HUD - button zooms out by a tenth (%s)" % game.zoom)
	check(game.from_screen(anchor)==cell,"zooming out keeps the same tile under the anchor")
	for step in 10: await click(zoom_out)
	check(is_equal_approx(game.zoom,0.7),"zoom out stops at 0.7")
	for step in 12: await click(zoom_in)
	check(is_equal_approx(game.zoom,1.5),"zoom in stops at 1.5")
	game.zoom=game.DEFAULT_ZOOM
	proved.append("the HUD zoom buttons step by 0.1 within 0.7–1.5 and keep the anchored tile in place")

func preflight_fit_checks(game) -> void:
	for window in [Vector2i(1440,900),Vector2i(1280,720),Vector2i(800,600)]:
		root.size=window
		game.open_site_setup()
		await settle()
		var setup: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup" and node.visible).back()
		var opener: Button=setup.find_child("OpenPreflight",true,false)
		var editor: Node=opener.get_parent().get_parent()
		opener.pressed.emit()
		await settle()
		var dialog: Preflight=editor.get_children().filter(func(node): return node is Preflight and not node.is_queued_for_deletion())[0]
		var screen=Rect2(Vector2.ZERO,root.get_visible_rect().size)
		var frame=Rect2(Vector2(dialog.position),Vector2(dialog.size))
		check(screen.encloses(frame),"preflight %s fits the %s viewport %s" % [frame,window,screen])
		var inside=Rect2(Vector2.ZERO,Vector2(dialog.size))
		for control in [dialog.get_ok_button(),dialog.action,dialog.list,dialog.summary]:
			check(control.is_visible_in_tree() and inside.grow(0.5).encloses(control.get_global_rect()),"preflight %s is inside the dialog at %s: %s in %s" % [control.name,window,control.get_global_rect(),inside])
		# ACC-085: effective text size (font × stretch scale) stays legible on small windows.
		var factor: float=minf(window.x/1440.0,window.y/900.0)
		var sizes: Array=[]
		for control in [dialog.summary,dialog.detail,dialog.action,dialog.list,dialog.category,dialog.get_ok_button()]+dialog.find_children("*","Label",true,false):
			var points: int=control.get_theme_font_size("font_size")
			sizes.append(points*factor)
			if factor<0.72: check(points*factor>=12.0,"ACC-085: preflight %s effective font %.1f is at least 12 at %s" % [control.name,points*factor,window])
		if window==Vector2i(800,600): preflight_effective_font=sizes.min()
		dialog.close(false)
		setup.hide()
		setup.queue_free()
		await settle()
	root.size=Vector2i(1440,900)
	check(preflight_effective_font>=12.0,"ACC-085: the smallest preflight text at 800 × 600 is at least 12 effective points (%.1f)" % preflight_effective_font)
	proved.append("the Sandbox preflight dialog and its buttons stay inside the viewport at 1440 × 900, 1280 × 720 and 800 × 600 headless, with at least 12 effective points of text at 800 × 600 (smallest %.1f)" % preflight_effective_font)

# --- #72: shift goals above the notices ---------------------------------------------------------

func goals_checks(game) -> void:
	var hud=game.hud
	var model=game.model
	var saved: Dictionary=model.s.duplicate(true)
	var start: int=model.shift_start()
	var finish: int=model.shift_limit()
	game.refresh()
	await settle(1)
	check(hud.goals_box.is_visible_in_tree() and hud.goals_label.text.contains("Deliver 2 orders before mid-shift"),"the first shift goal shows on the floor: "+hud.goals_label.text)
	var panel: Rect2=hud.goals_box.get_global_rect()
	check(not panel.intersects(hud.status_box.get_global_rect()),"the job ticket clears the notice line")
	var orders: Array=model.s.jobs.filter(func(job): return not job.has("component_for"))
	orders[0].finished=start+5
	orders[1].finished=start+6
	model.s.minute=start+(finish-start)*3/4
	game.refresh()
	await settle(1)
	var lines: Array=Array(hud.goals_label.text.split("
")).filter(func(line): return line.begins_with("["))
	check(lines.size()==3 and lines[0].begins_with("[x] DONE · Deliver 2 orders"),"the last quarter shows three goals, the first marked done: "+hud.goals_label.text)
	check(str(game.status.text).begins_with("New shift goal: Ship one more order"),"a new goal is announced on the status line: "+str(game.status.text))
	check(not hud.goals_box.get_global_rect().intersects(hud.status_box.get_global_rect()),"three goals still clear the notice line")
	L.select_locale("es")
	game.refresh()
	await settle(1)
	check(hud.ticket_toggle.text.contains("FICHA DE PEDIDO") and hud.goals_label.text.contains("HECHO · Entrega 2 pedidos"),"the goals read in Spanish: "+hud.goals_label.text)
	L.select_locale("en")
	model.s.mode="sandbox"
	game.refresh()
	await settle(1)
	check(not hud.goals_label.text.contains("[ ]"),"Sandbox shows no shift goals: "+hud.goals_label.text)
	model.s=saved
	game.refresh()
	await settle(1)
	proved.append("shift goals show above the notices, mark met goals, announce new ones, translate, and stay hidden in Sandbox")
