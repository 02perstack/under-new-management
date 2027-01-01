extends "res://tests/test_case.gd"
## #295 #296 #298 #316 #317: only important floor labels stay; non-urgent worker marks fade; each emergency has its own
## icon; the foreman points at each guided step; one job ticket lists every objective.

const L=preload("res://game/ui/localization.gd")
const JobTicket=preload("res://game/ui/job_ticket.gd")
const Signals=preload("res://game/ui/floor_signals.gd")
const Foreman=preload("res://game/ui/foreman_guide.gd")

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func fresh() -> void:
	game.shell.close_menu()
	game.reset_shift(false)
	game.selected_station=-1
	game.selected_worker=-1
	game.hover=Vector2i(-1,-1)
	game.floor_signals.seen.clear()
	game.floor_signals.now_ms=1000
	game.reduced_motion=false

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await label_checks()
	await case_overlap_checks()
	await desk_space_checks()
	await mark_checks()
	await emergency_checks()
	await foreman_checks()
	await ticket_checks()
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: %d checks. Floor labels fade over three seconds, return on hover and selection and hide under reduced motion; machine names show only when selected; each non-urgent worker status draws its own mark and each emergency its own shaped icon that never fades and selects its subject; the foreman marks, speaks and confirms every guided step; one job ticket gathers guided, challenge, case and shift goals." % checks)
		quit(0)
	else:
		print("FAIL: %d floor readability checks failed." % failures.size())
		quit(1)

func label_checks() -> void:
	fresh()
	var signals=game.floor_signals
	check(is_equal_approx(signals.alpha("k","BREAK",false),1.0),"a new label starts fully shown")
	signals.now_ms=2500
	check(is_equal_approx(signals.alpha("k","BREAK",false),0.5),"halfway through three seconds it is half shown")
	signals.now_ms=4100
	check(signals.alpha("k","BREAK",false)==0.0,"after three seconds it has faded out")
	check(signals.alpha("k","BREAK",true)==1.0,"hover or selection brings it back")
	signals.now_ms=9000
	check(signals.alpha("k","BREAK",true)==1.0,"it stays while selected however long")
	check(signals.alpha("k","BREAK",false)>0.9,"and starts fading again only after it is released")
	check(is_equal_approx(signals.alpha("k","TRAINING",false),1.0),"a changed status text shows in full again")
	game.reduced_motion=true
	signals.now_ms=10000
	signals.alpha("r","BREAK",false)
	signals.now_ms=11800
	check(signals.alpha("r","BREAK",false)==1.0,"under reduced motion a label stays fully shown, not dimmed")
	signals.now_ms=13100
	check(signals.alpha("r","BREAK",false)==0.0,"under reduced motion it is hidden plainly after three seconds")
	game.reduced_motion=false
	# Machine names: only the selected machine.
	game.zoom=1.4
	game.queue_redraw()
	await settle()
	check(game.floor_painter.caption_rects.is_empty(),"no machine name shows when nothing is selected, even zoomed in")
	game.selected_station=0
	game.queue_redraw()
	await settle()
	check(game.floor_painter.caption_rects.size()==1,"the selected machine shows its name")
	game.selected_station=-1
	# #62: names clear the selection ring, progress bars, waiting tags and each other.
	var busy: Dictionary=game.model.s.stations[0]
	var first: Dictionary=game.model.s.workers[0]
	var home: Array=first.cell.duplicate()
	var spot: Vector2i=game.model.service_cell(0)
	for index in 2: game.model.s.workers[index].cell=[spot.x,spot.y]
	game.model.s.jobs[0].status="Waiting"
	game.model.s.jobs[0].stage=busy.kind
	game.selected_worker=0
	game.floor_signals.seen.clear()
	game.queue_redraw()
	await settle()
	var painter=game.floor_painter
	var names: Array=painter.name_rects
	check(names.size()>=2 and not game.queue_badges.is_empty(),"names and a waiting tag are drawn")
	var ring: float=game.floor_camera.worker_screen_position(first).y+3.0+15.0*game.zoom
	check(not names.is_empty() and names[0].position.y>=ring,"the selected worker's name sits under the ring")
	for a in names.size():
		for tag in game.queue_badges.values()+painter.bar_rects+names.slice(a+1):
			check(not names[a].intersects(tag),"name %d clears %s" % [a,tag])
	first.cell=home
	game.selected_worker=-1
	# #62: a long machine name stays over its own machine.
	busy.name="Inspection desk"
	game.selected_station=0
	game.queue_redraw()
	await settle()
	var column: float=maxf(68.0*game.zoom,game.font.get_string_size("INSPECTION",HORIZONTAL_ALIGNMENT_LEFT,-1,game.station_name_font_size()).x+6.0)
	check(painter.caption_rects.any(func(rect: Rect2): return rect.size.x<=column+0.5 and rect.size.y>2*game.station_name_font_size()),"the long name stacks within %.0f pixels: %s" % [column,painter.caption_rects])
	game.selected_station=-1
	fresh()
	game.zoom=1.4
	# A worker's name fades unless hovered or selected.
	var worker: Dictionary=game.model.s.workers[0]
	game.hover=Vector2i(-1,-1)
	check(not signals.worker_pinned(0),"an idle worker's name is not pinned")
	game.hover=game.model.cell_vec(worker.cell)
	check(signals.worker_pinned(0),"hovering a worker pins their name")
	game.hover=Vector2i(-1,-1)
	game.selected_worker=0
	check(signals.worker_pinned(0),"selecting a worker pins their name")
	game.selected_worker=-1
	# Screen readers reach every label, faded or not.
	signals.update_reader()
	var spoken: String=str(signals.reader.get("accessibility_description")) if signals.reader!=null else ""
	check(spoken.contains(str(worker.name)),"the screen-reader node lists every worker: "+spoken)

## ACC-2905..2907 #62: in "Your First Shift Away" the selected machine's name stays off the other machines, worker
## names stay off the HUD, and the open order book never shares space with the promise strip.
func case_overlap_checks() -> void:
	const Status=preload("res://game/ui/status_vocabulary.gd")
	fresh()
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json")).is_empty(),"the case loads")
	game.shell.close_menu()
	await settle()
	var painter=game.floor_painter
	for view in [[Vector2i(1440,900),false],[Vector2i(1440,900),true],[Vector2i(960,600),false],[Vector2i(960,600),true],[Vector2i(844,390),false]]:
		root.size=view[0]
		var floor_text: bool=view[1]
		await settle(4)
		game.shell.settings.set_value("accessibility","floor_text",floor_text)
		for index in game.model.s.stations.size():
			game.selected_station=index
			game.refresh()
			game.queue_redraw()
			await settle()
			var plate: Rect2=painter.station_name_rect
			var named: bool=game.floor_callouts.last.placed.any(func(spot): return spot.station==index and spot.kind=="selected")
			check(plate.has_area() or named,"station %d keeps its name on the floor or in its callout" % index)
			for cover in painter.label_obstacles(): check(not plate.intersects(cover),"%s: station %d's name %s is not under a callout or a control at %s" % [view[0],index,plate,cover])
			for other in game.model.s.stations.size():
				if other!=index:
					check(not plate.intersects(Status.station_rect(game.floor_callouts.station_point(other),game.zoom)),"station %d name %s clears station %d" % [index,plate,other])
		game.selected_station=-1
		game.floor_signals.seen.clear()
		game.refresh()
		game.queue_redraw()
		await settle()
		for name_rect in painter.name_rects:
			for control_rect in game.floor_callouts.control_rects():
				check(not name_rect.intersects(control_rect),"worker name %s clears the HUD at %s" % [name_rect,control_rect])
	game.shell.settings.set_value("accessibility","floor_text",false)
	# With work on the floor, the callout of the selected machine leaves the "waiting" tags whole.
	for minute in 40: game.model.tick()
	var tags: int=0
	for window in [Vector2i(1440,900),Vector2i(844,390)]:
		root.size=window
		await settle(4)
		for index in game.model.s.stations.size():
			game.selected_station=index
			game.refresh()
			game.queue_redraw()
			await settle()
			for tag in game.queue_badges.values():
				tags+=1
				for spot in game.floor_callouts.last.placed: check(not tag.intersects(spot.rect),"%s: the waiting tag %s is clear of the callout %s" % [window,tag,spot.rect])
	check(tags>0,"setup: orders wait at a machine")
	game.selected_station=-1
	root.size=Vector2i(1440,900)
	for window in [Vector2i(1440,900),Vector2i(960,600)]:
		root.size=window
		fresh()
		game.hud.ticket_chosen=true
		game.hud.ticket_open=true
		game.refresh()
		check(game.rush_promise_button.is_visible_in_tree(),"%s: setup: the promise shows on the open ticket" % window)
		# Opening the book does not refresh the floor, so the strip must go and return without one.
		game.set_floor_drawer("orders",false)
		check(not game.rush_promise_button.visible,"%s: the promise strip gives way as the order book opens" % window)
		game.set_floor_drawer("",false)
		check(game.rush_promise_button.is_visible_in_tree(),"%s: and returns as it closes" % window)
		game.hud.ticket_chosen=false
		game.open_floor_drawer("orders")
		game.refresh()
		await settle(4)
		check(not game.rush_promise_button.visible,"#62: the promise strip gives way to the open order book")
		for node in game.orders_drawer:
			if node is Control and node.is_visible_in_tree():
				check(not node.get_global_rect().intersects(game.alerts_button.get_global_rect()),"%s: Alerts stays off the order book (%s)" % [window,node.get_global_rect()])
		for language in ["es","en"]:
			L.select_locale(language)
			for policy in ["High value","Due date"]:
				game.model.s.policy=policy
				game.refresh()
				await settle()
				for below in [game.release_rule_button,game.priorities_button]:
					check(not game.policy_button.get_global_rect().intersects(below.get_global_rect()),"%s %s: the %s dispatch button stays off %s (%s, %s)" % [window,language,policy,below.text,game.policy_button.get_global_rect(),below.get_global_rect()])
		game.open_floor_drawer("orders")
	await desk_close_checks()
	await desk_text_checks()
	await build_row_checks()

## #62: at each supported window, in English and in Spanish with large text, no floor control shows where an open
## desk stands, and every one comes back when the desk closes.
func desk_space_checks() -> void:
	fresh()
	game.launch_business(1)
	await settle()
	var hud=game.hud
	var desks: Dictionary={"report":game.show_report,"business":game.open_business,"stock":game.open_inventory,"people":game.open_people,
		"finance":game.finance_surface.open_desk,"help":game.help_panel.show,"save":game.open_save_panel.bind(true),"products":game.product_panel.open,"experiment":game.open_experiment}
	var tools: Array=hud.rail+[hud.camera_box,hud.minimap,hud.crew_box]
	for large in [false,true]:
		game.shell.settings.set_value("accessibility","locale","es" if large else "en")
		game.shell.settings.set_value("accessibility","floor_text",large)
		game.shell.apply_settings()
		for window in [Vector2i(800,600),Vector2i(960,600),Vector2i(1440,900)]:
			root.size=window
			game.layout_floor_toolbar()
			await settle()
			check(tools.all(func(control): return control.is_visible_in_tree()),"%s: every floor tool shows with no desk open" % window)
			if hud.compact: check(hud.rail.all(func(button): return button.size==hud.rail[0].size),"%s: the rail buttons are one size" % window)
			for desk in desks:
				desks[desk].call()
				await settle(5)
				var open: Array=hud.dock_panels().filter(func(panel): return panel.visible)
				check(open.size()==1,"%s: the %s desk opens alone" % [window,desk])
				for control in tools+hud.top_buttons+[game.play_button,hud.status_box]:
					if control.is_visible_in_tree() and control.modulate.a>0.0: check(not control.get_global_rect().intersects(open[0].get_global_rect()),"%s: %s does not show under the %s desk" % [window,control.name,desk])
				hud.close_panels()
				await settle()
				check(tools.all(func(control): return control.is_visible_in_tree()),"%s: the floor tools return after the %s desk" % [window,desk])
			# The machine card grows to the left and the callout beside it keeps clear.
			game.selected_station=0
			game.open_floor_drawer("machine")
			await settle(8)
			var card: Rect2=hud.worker_card.get_global_rect()
			check(card.end.x<=game.ui.size.x and card.position.x>0.0,"%s: the machine card is inside the window (%s)" % [window,card])
			for label in game.floor_callouts.labels:
				if label.visible: check(not label.get_global_rect().intersects(card),"%s: the machine's callout keeps off its card" % window)
			game.open_floor_drawer("machine")
			# Long names and prices make the build tools taller; no row covers the next.
			game.set_build_mode(true)
			await settle(5)
			for index in game.build_tools.size():
				for other in range(index+1,game.build_tools.size()):
					check(not game.build_tools[index].get_global_rect().intersects(game.build_tools[other].get_global_rect()),"%s: %s clears %s" % [window,game.build_tools[index].text,game.build_tools[other].text])
			game.set_build_mode(false)
			game.show_report()
			await settle(5)
			var stamp: Control=game.session_panels.report_header.get_node("ShiftStamp")
			check(stamp.size.y<=game.session_panels.report_header.size.y+0.5,"%s: Delivery history stays in the report heading" % window)
			game.report_panel.hide()
			# A report opened from the order book: the book leaves the screen and Back brings it back.
			game.open_floor_drawer("orders")
			game.show_report()
			await settle(5)
			check(game.active_drawer=="orders" and not game.orders_drawer.any(func(node): return node.is_visible_in_tree()),"%s: the order book does not show under the report" % window)
			game.report_panel.hide()
			check(game.orders_drawer[0].is_visible_in_tree(),"%s: the order book is back at once" % window)
			game.open_floor_drawer("orders")
			await settle()
			check(not game.orders_drawer.any(func(node): return node.is_visible_in_tree()),"%s: the order book still closes" % window)
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.shell.settings.set_value("accessibility","locale","en")
	game.shell.apply_settings()
	root.size=Vector2i(1440,900)
	game.layout_floor_toolbar()
	await settle()

## #62: with the largest text the rows of machine buttons are clear of each other the first time Build opens, with nothing else moving.
func build_row_checks() -> void:
	fresh()
	await settle()
	var settings=game.shell.settings
	settings.set_value("accessibility","locale","en")
	settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	settings.set_value("accessibility","floor_text",true)
	game.shell.apply_settings()
	root.size=Vector2i(960,600)
	await settle(12)
	game.shell.launch(1,false)
	await settle(10)
	game.running=false
	game.set_build_mode(true)
	await settle(12)
	var shown: Array=game.build_tools.filter(func(tool): return tool.is_visible_in_tree())
	check(shown.size()>=8,"the machine buttons show")
	for a in shown.size():
		for b in range(a+1,shown.size()):
			check(not shown[a].get_global_rect().intersects(shown[b].get_global_rect()),"largest text at 960x600: %s clears %s" % [shown[a].text,shown[b].text])
	game.set_build_mode(false)
	# The guide's own words follow the text size, as its buttons do.
	game.toggle_field_guide()
	await settle(4)
	var button_text: int=game.help_panel.find_child("GuidePages",true,false).get_child(0).get_theme_font_size("font_size")
	for label in game.help_panel.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and not label.text.is_empty(): check(label.get_theme_font_size("font_size")>=button_text,"largest text: the guide shows '%s' in %d, its buttons in %d" % [label.text.left(30),label.get_theme_font_size("font_size"),button_text])
	game.toggle_field_guide()
	# Spanish has the longest lines: the Products window still ends on the screen.
	settings.set_value("accessibility","locale","es")
	game.shell.apply_settings()
	await settle(4)
	game.product_panel.open()
	await settle(6)
	check(game.product_panel.visible and game.get_viewport().get_visible_rect().encloses(game.product_panel.get_global_rect()),"largest text in Spanish: the Products window %s stays on the screen %s" % [game.product_panel.get_global_rect(),game.get_viewport().get_visible_rect()])
	game.product_panel.hide()
	settings.set_value("accessibility","locale","en")
	settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES[0])
	settings.set_value("accessibility","floor_text",false)
	game.shell.apply_settings()

## #62: names keep off the rectangles of the last callout update, so a closed desk must bring a second paused
## redraw, and a settled paused floor must then stop redrawing.
func desk_close_checks() -> void:
	root.size=Vector2i(1440,900)
	fresh()
	game.refresh()
	game.floor_signals.now_ms=100000
	game.selected_worker=0
	await settle(10)
	var shown: int=game.floor_painter.name_rects.size()
	check(shown>0,"a selected worker is named on the floor")
	var near: float=game.zoom
	var tall: Array=[]
	for zoom in [game.floor_camera.MAX_ZOOM,game.floor_camera.REAL_MAX_ZOOM]:
		game.zoom=zoom
		game.floor_camera.centre_floor(game.model.cell_vec(game.model.s.workers[0].cell))
		await settle(4)
		tall.append(game.floor_painter.name_rects.map(func(rect): return rect.size.y).max())
	check(tall[0]!=null and tall[0]==tall[1],"close to the floor a name is no larger than on the drawn floor: %s" % [tall])
	game.zoom=near
	game.floor_camera.centre_floor(game.model.cell_vec(game.model.s.workers[0].cell))
	await settle(10)
	var draws: Array=[0]
	var count: Callable=func(): draws[0]+=1
	game.draw.connect(count)
	await settle(10)
	check(draws[0]==0,"#62: a settled paused floor is not redrawn (%d draws)" % draws[0])
	game.draw.disconnect(count)
	game.business_panel.show()
	game.selected_worker=0
	game.queue_redraw()
	await settle(10)
	game.business_panel.hide()
	game.selected_worker=0
	game.queue_redraw()
	await settle(10)
	check(game.floor_painter.name_rects.size()==shown,"#62: closing a desk brings the names back (%d of %d)" % [game.floor_painter.name_rects.size(),shown])
	game.selected_worker=-1

## ACC-2908, ACC-2909 #62: in a small Spanish window with large text the order book keeps its heading and figures
## inside itself, and no machine callout is drawn over an open desk.
func desk_text_checks() -> void:
	root.size=Vector2i(960,600)
	fresh()
	L.select_locale("es")
	game.shell.settings.set_value("accessibility","floor_text",true)
	game.apply_floor_text(2)
	game.open_floor_drawer("orders")
	game.refresh()
	await settle(4)
	var heading: Array=game.orders_drawer.filter(func(node): return node is Label and node.text=="THE ORDER BOOK")
	check(not heading.is_empty() and heading[0].size.y>=heading[0].get_theme_font("font").get_height(heading[0].get_theme_font_size("font_size")),"large text leaves the order book heading a whole line")
	var figures: Control=game.hud.figure_rows.orders
	check(figures.get_global_rect().end.x<=game.order_scroll.get_global_rect().end.x+1.0,"the order figures stay inside the order book: %s within %s" % [figures.get_global_rect(),game.order_scroll.get_global_rect()])
	game.open_floor_drawer("orders")
	game.model.s.stations[0].broken=true
	game.refresh()
	await settle(4)
	check(not game.floor_callouts.last.placed.is_empty(),"a broken machine has a callout on the floor")
	game.business_panel.show()
	game.refresh()
	await settle(4)
	check(game.floor_callouts.last.placed.is_empty(),"no callout is drawn over the Business desk")
	game.business_panel.hide()
	game.model.s.stations[0].erase("broken")
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.apply_floor_text(0)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	await settle(4)

func mark_checks() -> void:
	fresh()
	var model=game.model
	var signals=game.floor_signals
	var w: Dictionary=model.s.workers[0]
	var cases: Array=[
		["BREAK",func(): w.break_until=model.s.minute+30],
		["TRAINING",func(): w.training=10],
		["MENTOR",func(): w.training=10; w.task="Mentoring"],
		["AISLE WAIT",func(): w.aisle_wait_tile=[0,0]],
		["TIRED",func(): w.wellbeing=w.get("wellbeing",{}); w.wellbeing.fatigue=650],
	]
	var glyphs: Array=[]
	for entry in cases:
		var saved: Dictionary=w.duplicate(true)
		entry[1].call()
		var ids: Array=signals.worker_marks(w).map(func(mark): return mark.status)
		check(entry[0] in ids,"%s draws its own mark above the worker" % entry[0])
		check(Signals.WORKER_MARKS[entry[0]].say.contains("%s"),"%s has a description shown when the worker is clicked" % entry[0])
		glyphs.append(Signals.WORKER_MARKS[entry[0]].glyph)
		for key in w.keys(): if not saved.has(key): w.erase(key)
		for key in saved: w[key]=saved[key]
	for status in ["BREAK","TRAINING","TIRED","SIGN-OFF","AISLE WAIT"]:
		check(Signals.WORKER_MARKS.has(status),"%s has a mark" % status)
	check(glyphs.has("cup") and glyphs.has("book") and glyphs.has("hourglass"),"break, training and waiting use different marks")
	check(not Signals.WORKER_MARKS.has("AWAY") and not Signals.WORKER_MARKS.has("NOTICE"),"emergencies and important statuses are not among the fading marks")
	# Clicking a mark selects the worker and says what the status means.
	w.break_until=model.s.minute+30
	game.floor_signals.now_ms=1000
	game.queue_redraw()
	await settle()
	var drawn: Array=game.crew_marker_cache.get(0,{}).get("lines",[])
	var plate: Rect2=Rect2()
	for line in drawn: if line.id=="BREAK": plate=line.rect
	check(plate.size.x>0.0,"the break mark was drawn on the floor")
	check(signals.click_status(plate.get_center()),"clicking the mark is handled")
	check(game.selected_worker==0 and str(game.status.text).contains("break"),"it selects the worker and describes the status: "+str(game.status.text))
	w.erase("break_until")

func place_worker_away(w: Dictionary) -> void:
	w.incident_absences=[[game.model.s.minute,game.model.s.minute+60]]

func emergency_checks() -> void:
	fresh()
	var model=game.model
	var signals=game.floor_signals
	check(signals.emergencies().is_empty(),"a calm floor shows no emergency icon")
	model.s.stations[0].broken=true
	model.s.stations[1].stop_work=true
	model.s.safety_incidents=[{"station":2,"minute":0,"control_minutes":5}]
	place_worker_away(model.s.workers[0])
	model.s.workers[1].wellbeing=model.s.workers[1].get("wellbeing",{})
	model.s.workers[1].wellbeing.fatigue=900
	var found: Dictionary={}
	for mark in signals.emergencies(): found[mark.id]=mark
	for id in Signals.EMERGENCIES:
		check(found.has(id),"the %s emergency shows its icon while it lasts" % id)
	var signature: Array=Signals.EMERGENCIES.values().map(func(spec): return [spec.sides,spec.turn])
	check(signature.all(func(sig): return signature.count(sig)==1),"every emergency has its own shape, not only its own colour")
	var colours: Array=Signals.EMERGENCIES.values().map(func(spec): return spec.color)
	check(colours.all(func(colour): return colours.count(colour)==1),"and its own colour")
	var rects: Array=[]
	for id in found:
		var rect: Rect2=signals.icon_rect(found[id])
		check(rect.size.x>=24.0,"the %s icon is at least 24 pixels" % id)
		rects.append(rect)
		var subject: Vector2=game.floor_camera.worker_screen_position(model.s.workers[int(found[id].index)]) if found[id].scope=="worker" else game.floor_camera.iso(Vector2(int(model.s.stations[int(found[id].index)].cell[0]),int(model.s.stations[int(found[id].index)].cell[1])))
		check(rect.end.y<subject.y,"the %s icon sits above what it names" % id)
	for a in rects.size():
		for b in range(a+1,rects.size()):
			check(not rects[a].intersects(rects[b]),"emergency icons do not cover each other")
	# They never fade: the same icons are listed however much time passes.
	signals.now_ms=60000
	check(signals.emergencies().size()==found.size(),"emergency icons never fade")
	# Clicking selects what the icon is above.
	game.selected_station=-1
	check(signals.click_emergency(signals.icon_rect(found.breakdown).get_center()),"the breakdown icon takes the click")
	check(game.selected_station==int(found.breakdown.index),"clicking a machine icon selects that machine")
	check(signals.click_emergency(signals.icon_rect(found.collapse).get_center()) and game.selected_worker==int(found.collapse.index),"clicking a worker icon selects that worker")
	check(str(game.status.text).contains("exhausted"),"and says what happened: "+str(game.status.text))
	# Spanish text exists for each.
	L.select_locale("es")
	for id in Signals.EMERGENCIES:
		check(L.t(Signals.EMERGENCIES[id].text)!=Signals.EMERGENCIES[id].text,"%s has Spanish text" % id)
	L.select_locale("en")
	# The icons end with the emergency.
	model.s.stations[0].erase("broken")
	check(not signals.emergencies().any(func(mark): return mark.id=="breakdown"),"the icon goes when the emergency ends")
	game.queue_redraw()
	await settle()

func foreman_checks() -> void:
	fresh()
	game.shell.start_guide()
	game.shell.close_menu()
	await settle()
	var foreman=game.foreman
	check(foreman.active(),"the foreman is on duty during the guided shift")
	var kinds: Array=["station","","station","button","button","button"]
	for step in Foreman.STEPS.size():
		if step==1: continue # saving the copy by hand went (G-021); saves keep the numbers
		game.shell.guided_model=game.model
		game.shell.guide_step=step
		game.shell.update_guide()
		foreman.shown_step=step
		foreman.shown_model=game.model
		foreman.confirm_until=0
		var aim: Dictionary=foreman.target()
		check(aim.kind==kinds[step],"step %d marks a %s: %s" % [step+1,kinds[step],str(aim.kind)])
		if aim.kind!="none": check(aim.rect.size.x>0.0 and aim.rect.size.y>0.0,"step %d has a marked area" % [step+1])
		var say: String=foreman.speech()
		check(not say.is_empty() and not say.to_lower().contains("baseline"),"step %d is said in plain words: %s" % [step+1,say])
	game.shell.guide_step=2
	check(foreman.target().tile.x>=0 and not game.model.blocked(foreman.target().tile,foreman.station_index("Assembly")),"the move step tapes a clear floor tile")
	# ACC-4981: the marks follow the three presses of the move, and nothing says "Press Run" while the plans run.
	foreman.confirm_text="That is the comparison. Well done."
	foreman.confirm_until=foreman.clock()+60000
	foreman.shown_model=null
	foreman.sync()
	check(not foreman.confirming(),"praise for the shift before does not greet a new one")
	await foreman_move(foreman)
	# Completing a step makes the foreman confirm it, then the next instruction.
	foreman.now_ms=5000
	game.shell.guide_step=0
	foreman.shown_step=0
	game.shell.guide_step=2
	foreman.sync()
	check(foreman.confirming() and foreman.speech()==L.t(Foreman.STEPS[0].done),"finishing a step is confirmed: "+foreman.speech())
	foreman.now_ms=5000+Foreman.CONFIRM_MS+1
	check(not foreman.confirming() and foreman.speech()==L.t(Foreman.STEPS[2].say),"then the next instruction follows")
	foreman.now_ms=-1
	# Reduced motion keeps the markings still; Spanish speech; screen reader text.
	game.reduced_motion=true
	game.queue_redraw()
	await settle()
	check(not foreman.animating,"reduced motion stops the bobbing arrow")
	game.reduced_motion=false
	L.select_locale("es")
	check(foreman.speech()!=Foreman.STEPS[2].say,"the foreman speaks Spanish")
	foreman.update_reader()
	check(str(foreman.reader.get("accessibility_description"))==foreman.speech(),"the screen reader hears the foreman")
	L.select_locale("en")
	game.shell.stop_guide()
	check(foreman.speech().is_empty() and foreman.target().kind=="none","no foreman outside the guided shift")

func foreman_move(foreman) -> void:
	game.shell.guide_step=2
	foreman.shown_step=2
	foreman.confirm_until=0
	game.selected_station=-1
	check(foreman.target().kind=="station" and foreman.target().name=="Assembly","first the machine")
	game.selected_station=foreman.station_index("Assembly")
	game.set_floor_drawer("machine",true)
	game.refresh()
	await settle()
	var button: Button=game.hud.move_action()
	check(foreman.target().kind=="button" and foreman.target().rect==button.get_global_rect() and button.theme_type_variation=="AccentButton","then Move on its card: "+str(foreman.target()))
	check(foreman.speech()==L.t("Now press Move on this card."),foreman.speech())
	check(foreman.bubble.has_area() and not foreman.bubble.intersects(game.hud.worker_card.get_global_rect()) and not foreman.bubble.intersects(game.shell.guide_card.get_global_rect()),"the bubble stands clear of both cards")
	for spot in game.floor_callouts.last.placed: check(not spot.rect.intersects(foreman.bubble),"no machine tag covers the bubble")
	button.pressed.emit()
	await settle()
	check(game.moving and foreman.target().kind=="tile" and foreman.target().tile==foreman.move_tile() and button.theme_type_variation=="IconButton","then the taped tile: "+str(foreman.target()))
	check(foreman.speech()==L.t("Now click the taped tile, closer to Cutting."),foreman.speech())
	check(foreman.bubble.has_area() and not foreman.bubble.intersects(game.hud.worker_card.get_global_rect()),"nor does the machine card cover it then")
	game.placement_tool.cancel_tool()
	game.shell.guide_step=3
	game.running=true
	game.shell.update_guide()
	check(foreman.speech().is_empty() and foreman.target().kind=="none" and not game.shell.guide_text.text.contains("Press Run"),"nothing asks for Run while the shift runs: "+game.shell.guide_text.text)
	game.running=false
	game.shell.update_guide()
	check(foreman.target().kind=="button" and game.shell.guide_text.text.contains("Press Run"),"paused, it does")
	game.ghost=null
	game.selected_station=-1
	game.refresh()

func ticket() -> Array:
	var step: int=game.shell.guide_step if game.shell.guided_model==game.model else -1
	return JobTicket.objectives(game.model,step,game.casual_mode.casual_goal,game.casual_mode.casual_goal_met)

func ticket_checks() -> void:
	fresh()
	var hud=game.hud
	# Guided steps.
	game.shell.start_guide()
	game.shell.close_menu()
	await settle()
	var guided: Array=ticket()
	check(guided.size()>=4 and guided.slice(0,4).all(func(goal): return goal.id.begins_with("guide_")),"the guided steps are on the ticket")
	check(guided[0].state=="active","the current guided step is not ticked yet")
	game.shell.guide_step=2
	guided=ticket()
	check(guided[0].state=="met" and guided[1].state=="active" and guided[2].state=="active","finished guided steps are stamped")
	game.shell.stop_guide()
	# Shift goals, met and missed.
	game.reset_shift(false)
	var model=game.model
	var start: int=model.shift_start()
	var finish: int=model.shift_limit()
	var orders: Array=model.s.jobs.filter(func(job): return not job.has("component_for"))
	orders[0].finished=start+5
	orders[1].finished=start+6
	model.s.minute=start+(finish-start)*3/4
	var goals: Array=ticket()
	check(JobTicket.line(goals[0]).begins_with("[x] DONE · Deliver 2 orders"),"a met goal is ticked and stamped: "+JobTicket.line(goals[0]))
	orders[0].finished=-1
	orders[1].finished=-1
	model.s.minute=finish
	goals=ticket()
	var missed: Dictionary=goals[0]
	check(missed.state=="missed" and JobTicket.line(missed).begins_with("[!] MISSED · ") and JobTicket.line(missed).contains("0 of 2 done"),"a missed goal says why in a few words: "+JobTicket.line(missed))
	check(JobTicket.line(JobTicket.goal("x","Deliver %d orders",[3],1,3,"active")).begins_with("[ ] Deliver 3 orders · 1/3"),"an open goal shows a tick box and progress")
	# The ticket is on the floor HUD, collapses and expands.
	game.reset_shift(false)
	game.refresh()
	await settle()
	check(hud.goals_box.is_visible_in_tree() and hud.goals_label.text.contains("Deliver 2 orders"),"the job ticket shows on the floor HUD")
	hud.ticket_toggle.pressed.emit()
	await settle()
	var open_height: float=hud.goals_box.size.y
	hud.ticket_toggle.pressed.emit()
	await settle()
	check(not hud.goals_label.visible and hud.goals_box.size.y<open_height,"the ticket collapses to its header")
	hud.ticket_toggle.pressed.emit()
	await settle()
	check(hud.goals_label.visible and is_equal_approx(hud.goals_box.size.y,open_height),"and expands again on click")
	# Casual Factory challenge.
	game.start_casual_factory("First Workshop")
	game.refresh()
	await settle()
	var casual: Array=ticket()
	check(casual.size()==1 and casual[0].id=="casual" and casual[0].target==4 and casual[0].state=="active","a Casual Factory challenge's goal, three orders and the upgrade, stays on the ticket: "+str(casual.map(func(g): return g.id)))
	check(hud.goals_box.is_visible_in_tree() and hud.goals_label.text.contains("Deliver three orders"),"and shows on the floor: "+hud.goals_label.text)
	# Workshop case objective.
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/late-kit.json")).is_empty(),"a workshop case loads")
	var case_goals: Array=ticket().filter(func(goal): return goal.id=="case")
	check(case_goals.size()==1 and not case_goals[0].text.is_empty(),"a workshop case's objective joins the ticket")
	game.refresh()
	await settle()
	L.select_locale("es")
	game.refresh()
	await settle()
	check(hud.ticket_toggle.text.contains("FICHA DE PEDIDO"),"the ticket header reads in Spanish: "+hud.ticket_toggle.text)
	L.select_locale("en")
