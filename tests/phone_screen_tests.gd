extends "res://tests/test_case.gd"
## V04, #62: on a phone held sideways the canvas grows to the window's width, so no black bars are left at the sides;
## every larger window keeps the plain 1440 x 900 canvas. Presses and drags reach the tile under the finger at every size.

const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const PHONES=[Vector2i(844,390),Vector2i(932,430)]
const DESKTOPS=[Vector2i(1440,900),Vector2i(1280,720),Vector2i(960,600),Vector2i(800,600),Vector2i(390,844)]
const Shell=preload("res://game/ui/shell.gd")
const WIDE_PAGES=[Vector2i(1920,1080),Vector2i(1920,950),Vector2i(1366,650),Vector2i(2560,950)]

var game

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func resize(window: Vector2i) -> void:
	root.size=window
	await settle()

## Where a canvas point sits in the real window, black bars included.
func window_point(canvas: Vector2) -> Vector2:
	return root.get_final_transform()*canvas

func move(canvas: Vector2, held: bool=false, from: Vector2=Vector2.INF) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=window_point(canvas)
	event.global_position=event.position
	if from!=Vector2.INF: event.relative=event.position-window_point(from)
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event)

func press(canvas: Vector2, down: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed=down
	event.position=window_point(canvas)
	event.global_position=event.position
	root.push_input(event)

## Tiles whose middle is on the canvas and under no button or card.
func open_tiles() -> Array:
	var rects: Array=game.floor_callouts.control_rects()
	var found: Array=[]
	for x in game.model.site_width():
		for y in game.model.site_height():
			var point: Vector2=game.floor_camera.iso(Vector2(x,y))
			if root.get_visible_rect().grow(-20.0).has_point(point) and not rects.any(func(rect): return rect.grow(4.0).has_point(point)): found.append(Vector2i(x,y))
	return found

func check_canvas(window: Vector2i, phone: bool) -> void:
	await resize(window)
	var canvas: Vector2=root.get_visible_rect().size
	if phone:
		check(absf(canvas.x-900.0*window.x/window.y)<=2.0 and absf(canvas.y-900.0)<=1.0,"%s: the canvas has the window's shape (%s)" % [window,canvas])
		check(window_point(Vector2.ZERO).length()<=1.0 and window_point(canvas).distance_to(Vector2(window))<=2.0,"%s: the picture reaches both edges" % window)
	else: check(canvas==Vector2(1440,900) and game.extra_width==0.0,"%s: the canvas stays 1440 x 900 (%s)" % [window,canvas])
	var view: Rect2=Rect2(Vector2.ZERO,canvas)
	for part in game.hud.top_buttons+game.hud.rail+[game.play_button,game.hud.minimap,game.hud.camera_box,game.hud.crew_box,game.hud.status_box,game.alerts_button]:
		if part.is_visible_in_tree(): check(view.encloses(part.get_global_rect()),"%s: %s is on the screen (%s)" % [window,part.name,part.get_global_rect()])
	check(absf(game.hud.minimap.get_global_rect().end.x-(canvas.x-20.0))<=1.0,"%s: the mini-map stands at the right edge" % window)
	check(absf(game.hud.top_buttons.back().get_global_rect().end.x-(canvas.x-20.0))<=1.0,"%s: Menu stands at the right edge" % window)

func check_floor(window: Vector2i) -> void:
	game.floor_camera.fit_site_camera()
	await settle()
	var middle: Vector2=game.floor_camera.iso(Vector2(game.model.site_width()-1,game.model.site_height()-1)*0.5)
	check(absf(middle.x-root.get_visible_rect().size.x*0.5)<=60.0,"%s: the floor is centred (%s)" % [window,middle])
	var tiles: Array=open_tiles()
	check(tiles.size()>=20,"%s: enough open tiles to press (%d)" % [window,tiles.size()])
	var wrong: Array=[]
	for tile in tiles:
		move(game.floor_camera.iso(Vector2(tile)))
		if game.hover!=tile: wrong.append([tile,game.hover])
	check(wrong.is_empty(),"%s: the pointer finds the tile under it (%s)" % [window,str(wrong.slice(0,4))])
	# A press on a machine's tile selects that machine.
	for index in game.model.s.stations.size():
		var cell: Vector2i=game.model.cell_vec(game.model.s.stations[index].cell)
		if cell not in tiles: continue
		game.selected_station=-1
		press(game.floor_camera.iso(Vector2(cell)),true)
		press(game.floor_camera.iso(Vector2(cell)),false)
		check(game.selected_station==index,"%s: a press on machine %d selects it (%d)" % [window,index,game.selected_station])
	game.selected_station=-1
	game.set_floor_drawer("",false)
	await settle()
	# A drag on open floor moves the view as far as the finger went.
	var from: Vector2=game.floor_camera.iso(Vector2(tiles[tiles.size()/2]))
	var before: Vector2=game.pan
	press(from,true)
	move(from+Vector2(30,0),true,from)
	move(from+Vector2(60,24),true,from+Vector2(30,0))
	press(from+Vector2(60,24),false)
	check((game.pan-before).distance_to(Vector2(60,24))<=1.5,"%s: a drag moves the floor with the finger (%s)" % [window,game.pan-before])
	game.floor_camera.fit_site_camera()

## In Build mode a machine dragged to a free tile lands on that tile.
func check_machine_drag(window: Vector2i) -> void:
	game.set_build_mode(true)
	game.floor_camera.fit_site_camera()
	await settle()
	var tiles: Array=open_tiles()
	var index: int=-1
	for i in game.model.s.stations.size():
		if index<0 and game.model.cell_vec(game.model.s.stations[i].cell) in tiles: index=i
	if index<0:
		# Upright, the Build buttons cover the small floor, as they did before.
		check(window.y>window.x,"%s: a machine stands clear of the buttons" % window)
		game.set_build_mode(false)
		return
	var station: Dictionary=game.model.s.stations[index]
	var start: Vector2i=game.model.cell_vec(station.cell)
	var target: Vector2i=Vector2i(-1,-1)
	for tile in tiles:
		if tile!=start and game.model.place(int(station.kind),tile,index,int(station.get("rotation",0)),true).is_empty():
			target=tile
			break
	var a: Vector2=game.floor_camera.iso(Vector2(start))
	var b: Vector2=game.floor_camera.iso(Vector2(target))
	press(a,true)
	move(a.lerp(b,0.5),true,a)
	move(b,true,a.lerp(b,0.5))
	check(game.hover==target,"%s: the dragged machine is over tile %s (%s)" % [window,target,game.hover])
	press(b,false)
	check(game.model.cell_vec(game.model.s.stations[index].cell)==target,"%s: it lands on tile %s (%s, %s)" % [window,target,game.model.s.stations[index].cell,game.status.text])
	game.placement_tool.cancel_tool()
	game.set_build_mode(false)
	await settle()

## The shift report on a phone: its figures and the next lines are in view above the actions, and nothing leaves the screen.
func check_report(window: Vector2i, locale: String) -> void:
	L.select_locale(locale)
	await resize(window)
	for ghost in [false,true]:
		if ghost: game.fork_baseline(true)
		game.show_report()
		await settle(8)
		var name: String="%s %s%s" % [window,locale," with a Ghost" if ghost else ""]
		var panel: Rect2=game.report_panel.get_global_rect()
		check(root.get_visible_rect().encloses(panel),"%s: the report is on the screen (%s)" % [name,panel])
		check(panel.position.y>=game.hud.strip_under-1.0 and panel.position.x>=game.hud.rail[0].get_global_rect().end.x,"%s: it stands clear of the top strip and the tool rail (%s)" % [name,panel])
		check(panel.encloses(game.report_back.get_global_rect()),"%s: Back to floor is in view" % name)
		var page: Rect2=game.report_scroll.get_global_rect()
		check(page.size.y>=panel.size.y*0.5,"%s: at least half of the report is reading room (%.0f of %.0f)" % [name,page.size.y,panel.size.y])
		var figures: Array=game.session_panels.report_totals.get_children().filter(func(tile): return tile.visible)
		check(figures.size()>=3 and figures.all(func(tile): return page.grow(1.0).encloses(tile.get_global_rect())),"%s: every key figure is in view without scrolling (%s)" % [name,str(figures.map(func(tile): return tile.get_global_rect()))])
		var toggle: Button=game.report_panel.find_child("DetailToggle",true,false)
		toggle.button_pressed=true
		await settle()
		check(game.report_text.is_visible_in_tree() and game.report_text.get_theme_font_size("font_size")*window.y/900.0>=12.0,"%s: the details open at a readable size (%d)" % [name,game.report_text.get_theme_font_size("font_size")])
		for label in game.report_panel.find_children("*","Label",true,false):
			if label.is_visible_in_tree() and not label.text.is_empty():
				var shown: float=label.get_theme_font_size("font_size")*window.y/900.0
				check(shown>=11.0,"%s: '%s' is at least 11 pixels on screen (%.1f)" % [name,label.text.left(30),shown])
		toggle.button_pressed=false
		game.report_panel.hide()
	game.ghost=null
	L.select_locale("en")

## #62: every word on the floor, its cards and the open drawer is drawn at a size that can be read.
func check_words(name: String, window: Vector2i) -> void:
	var small: Array=[]
	var least: float=10.3 if UiTheme.phone_window(window) else 9.9
	for label in game.ui.find_children("*","Label",true,false)+game.ui.find_children("*","Button",true,false):
		if not label.is_visible_in_tree() or label.text.strip_edges().is_empty() or label.modulate.a==0.0: continue
		var shown: float=label.get_theme_font_size("font_size")*UiTheme.window_scale(window)
		if shown<least: small.append("'%s' %.1f" % [label.text.left(30),shown])
	check(small.is_empty(),"%s: no text is drawn under %.1f pixels (%s)" % [name,least,str(small)])

## #62: the floor's drawers, cards and wide dialogs in a small window: readable, inside the window, nothing covered.
func check_small(window: Vector2i, locale: String) -> void:
	L.select_locale(locale)
	await resize(window)
	game.layout_floor_toolbar()
	game.launch_business(1)
	for minute in 150: game.model.tick()
	game.refresh()
	await settle()
	var name: String="%s %s" % [window,locale]
	var view: Rect2=root.get_visible_rect()
	var hud=game.hud
	check_words(name+" floor",window)
	for index in range(1,hud.chips.size()):
		for label in hud.chips[index].find_children("*","Label",true,false):
			if label.is_visible_in_tree(): check(label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x<=label.size.x+0.5,"%s: '%s' is whole on its chip" % [name,label.text])
	for card in [func(): game.selected_worker=0; game.refresh(),func(): game.selected_station=0; game.open_floor_drawer("machine"),func(): game.inspected_order=0; game.refresh()]:
		card.call()
		await settle(8)
		var box: Rect2=hud.worker_card.get_global_rect()
		check(hud.worker_card.visible and view.encloses(box),"%s: the %s card is on the screen (%s)" % [name,hud.card_kind,box])
		check(not hud.camera_box.visible or not box.intersects(hud.camera_box.get_global_rect()),"%s: the %s card leaves the camera buttons free (%s, %s)" % [name,hud.card_kind,box,hud.camera_box.get_global_rect()])
		check_words(name+" "+hud.card_kind+" card",window)
		# A phone has no room for the notices beside a card: they leave with it open and come back.
		var notices: Control=game.alert_inbox.stack
		if game.extra_width>0.0: check(not notices.is_visible_in_tree(),"%s: the notices make room for the %s card" % [name,hud.card_kind])
		hud.close_inspector()
		await settle()
		check(notices.is_visible_in_tree(),"%s: the notices show with no card open" % name)
	game.open_floor_drawer("orders")
	await settle(6)
	check_words(name+" order book",window)
	var book: Rect2=game.orders_drawer[0].get_global_rect()
	check(view.encloses(book) and book.position.x>=hud.rail[0].get_global_rect().end.x and book.position.y>=hud.top_buttons[0].get_global_rect().end.y,"%s: the order book stands clear of the rail and the top strip (%s)" % [name,book])
	var parts: Array=game.orders_drawer.slice(1).filter(func(node): return node.modulate.a>0.0)
	for part in parts:
		check(book.encloses(part.get_global_rect()),"%s: %s is inside the order book (%s)" % [name,part.name,part.get_global_rect()])
		for other in parts:
			if other!=part: check(not part.get_global_rect().grow(-1.0).intersects(other.get_global_rect().grow(-1.0)),"%s: %s does not cover %s" % [name,part.name,other.name])
	check(game.order_scroll.size.y>=2.0*game.order_box.get_child(0).size.y,"%s: at least two orders are in view (%.0f)" % [name,game.order_scroll.size.y])
	check(not game.alerts_button.visible or game.alerts_button.get_global_rect().position.x>=book.end.x,"%s: Alerts stands beside the order book" % name)
	game.set_floor_drawer("",false)
	game.open_experiment()
	await settle()
	check(view.encloses(game.experiment_panel.get_global_rect()),"%s: the experiment desk is on the screen (%s)" % [name,game.experiment_panel.get_global_rect()])
	game.experiment_panel.hide()
	var plan: Window=game.find_children("*","AcceptDialog",true,false).filter(func(node): return node.has_method("open_plan")).front()
	plan.open_plan()
	game.blueprint_panel.open_blueprints()
	for opened in [game.blueprint_panel,plan]:
		if not opened.visible: opened.popup_centered()
		await settle(8)
		check(Rect2i(Vector2i.ZERO,Vector2i(view.size)).encloses(Rect2i(opened.position,opened.size)),"%s: %s is on the screen (%s, %s)" % [name,opened.title,opened.position,opened.size])
		opened.hide()
	game.placement_tool.set_build_mode(true)
	await settle(6)
	check_words(name+" build mode",window)
	var strip: Rect2=hud.top_buttons[1].get_global_rect()
	check(game.mode_button.size.y<=strip.size.y+0.5 and not game.mode_button.get_global_rect().grow(-1.0).intersects(strip),"%s: '%s' fits its place in the strip (%s)" % [name,game.mode_button.text,game.mode_button.get_global_rect()])
	game.placement_tool.set_build_mode(false)
	game.shell.start_guide()
	await settle(6)
	check(game.shell.guide_card.is_visible_in_tree(),"%s: the first-shift card shows" % name)
	check_words(name+" guide",window)
	game.shell.stop_guide()
	L.select_locale("en")

## #62: a phone held upright asks once to be turned: readable, whole, gone after turning, and never again once closed.
func check_turn_notice() -> void:
	for window in PHONES+DESKTOPS.filter(func(size): return size.x>size.y):
		await resize(window)
		check(not is_instance_valid(game.turn_notice),"%s: a wide window shows no notice" % window)
	for locale in ["en","es"]:
		L.select_locale(locale)
		await resize(Vector2i(844,390))
		check(not is_instance_valid(game.turn_notice),"%s: no notice with the phone held sideways" % locale)
		game.running=true
		await resize(Vector2i(390,844))
		await settle(6)
		var shown: bool=is_instance_valid(game.turn_notice) and game.turn_notice.visible
		check(shown and not game.running,"%s: a phone held upright stops the game and asks to be turned" % locale)
		if not shown: continue
		var notice: AcceptDialog=game.turn_notice
		var scale: float=UiTheme.window_scale(Vector2i(390,844))
		var words: Label=notice.get_label()
		check(notice.dialog_text.begins_with("The game is wider" if locale=="en" else "El juego es más ancho"),"%s: the notice is in the player's language" % locale)
		check(words.get_theme_font_size("font_size")*scale>=13.5 and notice.get_ok_button().size.y*scale>=43.5,"%s: its text and button are large enough for a finger (%.1f, %.1f)" % [locale,words.get_theme_font_size("font_size")*scale,notice.get_ok_button().size.y*scale])
		check(words.get_visible_line_count()==words.get_line_count() and Rect2(Vector2.ZERO,notice.size).encloses(words.get_rect()) and Rect2(Vector2.ZERO,notice.size).encloses(notice.get_ok_button().get_global_rect()),"%s: every line and its button are inside it" % locale)
		check(Rect2i(0,0,1440,900).encloses(Rect2i(notice.position,notice.size)),"%s: it is whole on the screen (%s, %s)" % [locale,notice.position,notice.size])
	await resize(Vector2i(844,390))
	check(not is_instance_valid(game.turn_notice),"turning the phone closes the notice")
	var dialog:=AcceptDialog.new()
	preload("res://game/ui/dialog_fit.gd").present(game,dialog,Vector2i(600,300))
	await resize(Vector2i(390,844))
	await settle(6)
	check(is_instance_valid(game.turn_notice) and not game.turn_notice.exclusive and dialog.visible,"the notice does not fight a dialog that is already open for the input")
	await resize(Vector2i(844,390))
	dialog.queue_free()
	await resize(Vector2i(390,844))
	await settle(6)
	game.turn_notice.get_ok_button().pressed.emit()
	await settle()
	check(not is_instance_valid(game.turn_notice),"Close closes it")
	for window in [Vector2i(844,390),Vector2i(390,844)]+DESKTOPS:
		await resize(window)
		check(not is_instance_valid(game.turn_notice),"%s: it is not asked again" % window)
	L.select_locale("en")

## #62: the cards that stand over the floor leave Alerts and the other shortcuts free, at every step of the first shift.
func check_cards(window: Vector2i, locale: String) -> void:
	L.select_locale(locale)
	await resize(window)
	var hud=game.hud
	var shell=game.shell
	var shortcuts: Array=[game.alerts_button,hud.happening_button,hud.ghost_button,hud.goals_box]
	var clear:=func(card: Control, name: String) -> void:
		for control in shortcuts:
			if control.is_visible_in_tree(): check(not control.get_global_rect().intersects(card.get_global_rect()),"%s: the card leaves %s free (%s, %s)" % [name,control.name,card.get_global_rect(),control.get_global_rect()])
	shell.start_guide()
	shell.set_process(false) # the test sets the step
	var card: Control=shell.guide_card
	for step in 6:
		shell.guide_step=step
		shell.update_guide()
		for selected in [-1,0]:
			game.selected_station=selected
			game.refresh()
			await settle(8)
			var name: String="%s %s guide step %d%s" % [window,locale,step+1," with a machine card" if selected==0 else ""]
			check(card.is_visible_in_tree() and card.get_global_rect().end.y<=hud.notice_rect.position.y,"%s: the card ends above the notices (%s)" % [name,card.get_global_rect()])
			check(card.size.y<=card.get_combined_minimum_size().y+1.0,"%s: the card is no taller than its text (%s)" % [name,card.size])
			check(selected==0 or game.alerts_button.is_visible_in_tree(),"%s: Alerts is there" % name)
			clear.call(card,name)
			if hud.worker_card.visible: clear.call(hud.worker_card,name)
			check(root.get_visible_rect().encloses(game.alerts_button.get_global_rect()),"%s: Alerts is on the screen (%s)" % [name,game.alerts_button.get_global_rect()])
			if step==4 and selected<0:
				var middle: Vector2=game.alerts_button.get_global_rect().get_center()
				move(middle)
				press(middle,true)
				press(middle,false)
				await settle()
				check(game.report_panel.visible,"%s: a press on Alerts opens it" % name)
				game.report_panel.hide()
				await settle()
	shell.set_process(true)
	shell.stop_guide()
	game.launch_business(1)
	for minute in 60: game.model.tick()
	game.fork_baseline()
	for worker in game.model.s.workers.size():
		game.selected_worker=worker
		game.refresh()
		await settle(8)
		check(hud.worker_card.visible,"%s %s: the card of worker %d shows" % [window,locale,worker])
		clear.call(hud.worker_card,"%s %s worker %d" % [window,locale,worker])
	game.selected_worker=-1
	game.refresh()
	await settle()
	check(shortcuts.all(func(control): return control.is_visible_in_tree()),"%s %s: with no card open every shortcut is there" % [window,locale])
	L.select_locale("en")

## #62: a desk is read at the same size as the floor, and a message about the floor stands beside it, never on it.
func check_desks(window: Vector2i, locale: String) -> void:
	L.select_locale(locale)
	await resize(window)
	game.launch_business(1)
	for minute in 150: game.model.tick()
	var name: String="%s %s" % [window,locale]
	for desk in [[game.business_panel,game.open_business],[game.people_panel,game.open_people],[game.inventory_panel,game.hud_panels.open_inventory]]:
		desk[1].call()
		await settle(8)
		check(desk[0].is_visible_in_tree() and root.get_visible_rect().encloses(desk[0].get_global_rect()),"%s: the desk is on the screen (%s)" % [name,desk[0].get_global_rect()])
		if UiTheme.phone_window(window): check_words(name+" desk",window)
		# Business fills a window of 800 or 960 pixels: there a message may lie on it, clear of its buttons (#1214, caption_soundscape).
		if desk[0]==game.inventory_panel or desk[0]==game.business_panel and not window in [Vector2i(800,600),Vector2i(960,600)]:
			for cue in ["late","fault"]: game.hud.show_caption(cue,"","warning")
			await settle(4)
			var shown: Array=game.hud.visible_captions()
			check(not shown.is_empty(),"%s: a message shows beside the desk" % name)
			for row in shown:
				check(not row.rect.intersects(desk[0].get_global_rect()),"%s: the message %s stands clear of the desk %s" % [name,row.rect,desk[0].get_global_rect()])
				check(row.label.get_visible_line_count()==row.label.get_line_count(),"%s: the message '%s' shows every line (%d of %d)" % [name,row.text,row.label.get_visible_line_count(),row.label.get_line_count()])
				check(root.get_visible_rect().encloses(row.rect),"%s: the message is on the screen (%s)" % [name,row.rect])
		if desk[0]==game.inventory_panel:
			game.material_buttons[0].pressed.emit()
			await settle()
			check(game.status.modulate.a>0.0 and not game.hud.status_box.get_global_rect().intersects(desk[0].get_global_rect()),"%s: the answer to an order shows under the page ('%s')" % [name,game.status.text])
		desk[0].hide()
	for row in game.hud.caption_rows.duplicate(): row.until=0
	await settle(4)
	L.select_locale("en")

## #62: the title menu shows every door without scrolling, and no caption is cut.
func check_title(window: Vector2i, locale: String) -> void:
	L.select_locale(locale)
	await resize(window)
	var shell=game.shell
	shell.open_title()
	await settle(8)
	var name: String="%s %s title" % [window,locale]
	check(root.get_visible_rect().encloses(shell.shell_panel.get_global_rect()),"%s: the menu is on the screen (%s)" % [name,shell.shell_panel.get_global_rect()])
	var page: Rect2=shell.menu_scroll.get_global_rect().grow(1.0)
	for button in shell.menu_box.find_children("*","BaseButton",true,false):
		if not button.is_visible_in_tree(): continue
		check(page.encloses(button.get_global_rect()),"%s: '%s' is whole without scrolling (%s in %s)" % [name,str(button.get("text")).left(20),button.get_global_rect(),page])
		check(button.size.x>=button.get_combined_minimum_size().x-0.5,"%s: '%s' has room for its caption" % [name,str(button.get("text")).left(20)])
	shell.close_menu()
	await settle()
	L.select_locale("en")

## #62: the words drawn in every lesson chart and diagram are as large as the small text around them, and names stay in their boxes.
func check_drawings(window: Vector2i, locale: String) -> void:
	const PageChart=preload("res://game/ui/page_chart.gd")
	const Player=preload("res://game/ui/module_player.gd")
	L.select_locale(locale)
	await resize(window)
	var scale: float=UiTheme.window_scale(window)
	var least: float=11.0 if UiTheme.phone_window(window) else 12.5
	var dialog: AcceptDialog=Player.open(game,"pj1-critical-path")
	await settle(6)
	var body: Control=dialog.find_child("Feedback",true,false).get_parent()
	var bars: Array=[{"name":"A","from":0,"to":2,"open":false,"max":4.0,"left":[4,2],"short":[0,0]}]
	for chart in [PageChart.network("x",bars),PageChart.refills("x",bars),PageChart.readings("x",[1.0,2.0]),PageChart.compare("x",["a"],[{"name":"r","values":[1.0],"shown":["1"]}],-1),
			PageChart.floor_map("x",{"places":{"A1":[5,3]},"trips":[{"name":"a","stops":["A1"],"metres":10.0,"times":2}]}),
			PageChart.stream("x",{"steps":[{"name":"a","days":1.0,"work":1.0}],"day":480.0,"unit":"min"})]:
		body.add_child(chart)
		await settle(2)
		check(chart.words*scale>=least,"%s %s: the %s chart is drawn at %.1f pixels" % [window,locale,chart.kind,chart.words*scale])
		check(scale<1.0 or chart.words==14,"%s: the %s chart keeps its size in a full window (%d)" % [window,chart.kind,chart.words])
	var checked: int=0
	for file in ["pj1-critical-path","ma11-reliability-block-diagrams","sa10-incident-timeline"]:
		dialog.queue_free()
		await settle(2)
		dialog=Player.open(game,file)
		for button in dialog.find_children("scenario_*","Button",true,false).map(func(b): return str(b.name)):
			dialog.find_child(button,true,false).pressed.emit()
			await settle(3)
			var builder=dialog.find_child("Diagram",true,false)
			if builder==null: continue
			checked+=1
			for link in builder.task.accept[0]: builder.link(link[0],link[1])
			await settle(2)
			check(builder.words()*scale>=least,"%s %s: the diagram of %s is drawn at %.1f pixels" % [window,file,button,builder.words()*scale])
			var font: Font=builder.get_theme_default_font()
			var boxes: Dictionary=builder.boxes()
			for id in boxes:
				# The width counts the space a line breaks at, so it may run into the margin.
				var needs: Vector2=font.get_multiline_string_size(builder.names[id],HORIZONTAL_ALIGNMENT_LEFT,boxes[id].size.x-12.0,builder.words())
				check(needs.x<=boxes[id].size.x and needs.y<=boxes[id].size.y,"%s %s: '%s' is whole in its box (%s in %s)" % [window,file,builder.names[id],needs,boxes[id].size])
				for other in boxes: check(other==id or not boxes[id].intersects(boxes[other]),"%s %s: box %s stands clear of %s" % [window,file,id,other])
				check(Rect2(Vector2.ZERO,builder.drawing.custom_minimum_size).encloses(boxes[id]),"%s %s: box %s is inside the drawing" % [window,file,id])
	check(checked>=3,"%s: diagrams were checked (%d)" % [window,checked])
	dialog.queue_free()
	game.operations_desk.show_bullwhip()
	await settle(4)
	var curve=game.report_links.get_node("BullwhipChart")
	check(curve.words*scale>=least and curve.point(0,0.0,1.0).y<curve.size.y-curve.line_height()*curve.series.size(),"%s %s: the order curves are named at %.1f pixels, below the curves" % [window,locale,curve.words*scale])
	game.report_panel.hide()
	L.select_locale("en")

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	await check_turn_notice()
	check(PHONES.all(UiTheme.phone_window) and not DESKTOPS.any(UiTheme.phone_window),"only a phone held sideways counts as a phone")
	var room: Vector2i=Vector2i(2832,1792)
	check(Shell.window_for(Vector2i(960,600),2.0,room)==Vector2i(1920,1200) and Shell.window_for(Vector2i(960,600),1.0,room)==Vector2i(960,600),"G-002: a screen at 200% gives a window twice the pixels")
	var most: Vector2i=Shell.window_for(Vector2i(1440,900),2.0,room)
	check(most.x<=room.x and most.y<=room.y and most.x>2700,"G-002: and never more than there is room for: "+str(most))
	for window in PHONES+DESKTOPS:
		game.launch_business(1)
		await check_canvas(window,window.x*900>window.y*1440)
		await check_floor(window)
		await check_machine_drag(window)
	# #46, G-003: any other window wider than 16:10 is filled the same way.
	for window in WIDE_PAGES:
		game.launch_business(1)
		await check_canvas(window,true)
		await check_floor(window)
		await check_machine_drag(window)
	await check_canvas(Vector2i(1440,900),false)
	for window in PHONES:
		game.launch_business(1)
		for minute in 150: game.model.tick()
		await check_report(window,"en")
		await check_report(window,"es")
	for window in [Vector2i(800,600),Vector2i(960,600),PHONES[0]]:
		for locale in ["en","es"]: await check_small(window,locale)
	for window in [PHONES[0],Vector2i(800,600),Vector2i(960,600),Vector2i(1440,900)]:
		for locale in ["en","es"]:
			await check_title(window,locale)
			await check_desks(window,locale)
			await check_cards(window,locale)
	for window in [PHONES[0],Vector2i(960,600),Vector2i(1440,900)]:
		for locale in ["en","es"]: await check_drawings(window,locale)
	# Turning the phone or resizing the window puts everything back where it was.
	await resize(Vector2i(1440,900))
	var home: Array=[game.origin,game.help_panel.position,game.save_panel.position,game.hud.minimap.position]
	await resize(PHONES[0])
	check(game.origin.x>home[0].x+200.0,"the floor moves to the middle of the wider canvas")
	await resize(Vector2i(1440,900))
	check(home==[game.origin,game.help_panel.position,game.save_panel.position,game.hud.minimap.position],"back at full size everything stands where it was")
	for turned in [Vector2i(390,844),Vector2i(1440,900)]:
		await resize(PHONES[0])
		game.open_build_catalogue()
		await settle()
		await resize(turned)
		await settle(12)
		check(game.build_catalogue.size.x<=root.get_visible_rect().size.x,"the build catalogue opened on a phone fits after a change to %s: %s" % [turned,game.build_catalogue.size])
		game.build_catalogue.hide()
	if failures.is_empty(): print("PASS: phone screen %d checks: ACC-4080, ACC-4081, ACC-4082, ACC-4220, ACC-4221, ACC-4222, ACC-4324" % checks)
	quit(1 if not failures.is_empty() else 0)
