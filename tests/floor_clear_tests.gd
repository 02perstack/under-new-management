extends "res://tests/test_case.gd"
## ACC-6512 to ACC-6515 (#62): what lies over the floor leaves the words under it whole: lens words and alert cards, the names of areas, the
## message line, and the bottom row of the floor while a workshop runs. Three windows, two languages, normal and large text.

const L=preload("res://game/ui/localization.gd")
const Workshop=preload("res://game/ui/workshop_session_ui.gd")
const WINDOWS=[Vector2i(1440,900),Vector2i(960,600),Vector2i(800,500)]

var game
var place: String

func settle(frames: int=5) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	root.size=WINDOWS[0]
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	for locale in ["en","es"]:
		for large in [0,1]:
			game.shell.settings.set_value("accessibility","locale",locale)
			game.shell.settings.set_value("accessibility","floor_text",large)
			game.shell.apply_settings()
			for window in WINDOWS:
				root.size=window
				place="%s %s%s" % [window,locale," large" if large else ""]
				await settle()
				await fresh()
				await lens_words()
				await message_line()
				await area_names()
				await workshop_bar()
	if failures.is_empty(): print("PASS: ACC-6512 to ACC-6515 the floor's words and controls are clear of what lies over them, %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func fresh() -> void:
	game.launch_business(1)
	game.shell.enter_session()
	game.fork_baseline(true)
	for station in 2: game.model.s.stations[station].broken=true
	game.refresh()
	await settle()

func at(control: Control) -> Rect2: return control.get_global_rect().grow(-1)

func name_of(control: Control) -> String: return "%s '%s'" % [control.get_class() if str(control.name).begins_with("@") else str(control.name),str(control.get("text")).left(20)]

func apart(boxes: Array, what: String) -> void:
	var shown: Array=boxes.filter(func(box): return box!=null and box.is_visible_in_tree() and box.modulate.a>0.0)
	for one in shown.size():
		check(root.get_visible_rect().encloses(at(shown[one])),"%s, %s: %s is on the screen: %s" % [place,what,name_of(shown[one]),at(shown[one])])
		for two in range(one+1,shown.size()):
			check(not at(shown[one]).intersects(at(shown[two])),"%s, %s: %s %s is clear of %s %s" % [place,what,name_of(shown[one]),at(shown[one]),name_of(shown[two]),at(shown[two])])

func bottom_row() -> Array:
	return [game.hud.goals_box,game.alerts_button,game.hud.happening_button,game.hud.ghost_button,game.hud.camera_box,game.hud.minimap,game.hud.crew_box]

func lens_words() -> void:
	check(game.alert_inbox.stack.is_visible_in_tree() and game.alert_inbox.stack.get_child_count()==2,place+": two alert cards show")
	for view in range(1,game.FLOOR_LEGENDS.size()):
		game.floor_camera.set_floor_view(view)
		await settle(3)
		check(game.overlay_legend.is_visible_in_tree(),"%s: view %d has its words" % [place,view])
		apart([game.overlay_legend,game.alert_inbox.stack]+game.hud.rail+bottom_row(),"view %d" % view)
		for spot in game.floor_callouts.last.placed: check(not at(game.overlay_legend).intersects(spot.rect),"%s: the words of view %d are clear of the callout %s" % [place,view,spot.text])
	game.open_floor_drawer("orders")
	await settle()
	apart([game.overlay_legend,game.orders_drawer[0],game.alert_inbox.stack],"a view beside the order book")
	check(game.overlay_legend.get_visible_line_count()==game.overlay_legend.get_line_count(),place+": beside the order book the words are whole")
	game.set_floor_drawer("",false)
	game.floor_camera.set_floor_view(0)
	await settle()

func message_line() -> void:
	for text in [game.status.text,"Equipment is needed for this job. Open Machines, choose the station, then assign a forklift and a licensed operator before the truck leaves.","Short."]:
		game.set_status(text)
		await settle()
		apart([game.hud.status_box]+bottom_row(),"message")
		var label: Label=game.status
		var high: float=label.get_visible_line_count()*label.get_line_height()+(label.get_visible_line_count()-1)*label.get_theme_constant("line_spacing")
		check(label.get_visible_line_count()==mini(2,label.get_line_count()) and label.size.y>=high,"%s: the line has room for its %d of %d lines of %d: %s" % [place,label.get_visible_line_count(),label.get_line_count(),label.get_line_height(),label.size])
		check(game.hud.status_box.get_global_rect().grow(2).encloses(label.get_global_rect()),"%s: the message stands inside its plate: %s in %s" % [place,label.get_global_rect(),game.hud.status_box.get_global_rect()])

func names_are_readable(what: String) -> Array:
	game.queue_redraw()
	await settle()
	var painter=game.floor_painter
	for sign in painter.dock_signs:
		for cover in painter.label_obstacles()+([game.overlay_legend.get_global_rect()] if game.overlay_legend.visible else []):
			check(not sign[0].intersects(cover),"%s, %s: the name %s %s is clear of %s" % [place,what,sign[2],sign[0],cover])
	return painter.dock_signs.map(func(sign): return sign[2])

func area_names() -> void:
	var both: Array=[L.t("Receiving").to_upper(),L.t("Dispatch").to_upper()]
	check((await names_are_readable("floor")).has(both[0]),place+": the plain floor names receiving")
	game.open_floor_drawer("orders")
	await names_are_readable("order book")
	game.set_floor_drawer("",false)
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json")).is_empty(),"the case starts")
	game.shell.close_menu()
	await settle()
	check(game.workshop_guide.is_visible_in_tree(),"the card of the case shows")
	for station in range(-1,game.model.s.stations.size()):
		game.selected_station=station
		game.refresh()
		var names: Array=await names_are_readable("case, machine %d" % station)
		for name in both: check(names.has(name),"%s: %s found a free place beside the card of the case" % [place,name])
	game.selected_station=-1
	game.floor_camera.set_floor_view(1)
	await settle()
	apart([game.overlay_legend,game.workshop_guide,game.alert_inbox.stack],"a view beside the card of a case")
	game.floor_camera.set_floor_view(0)

func workshop_bar() -> void:
	check(Workshop.start(game,Workshop.Session.prepared(0)).is_empty(),"a workshop session starts")
	await settle()
	for dialog in game.find_children("SessionBriefPage","AcceptDialog",true,false): dialog.free()
	game.fork_baseline(true)
	var session: Node=game.get_node("WorkshopSession")
	for step in range(1,4):
		await beside_bar(session,"step %d" % step)
		session.move_on()
	game.floor_camera.set_floor_view(4)
	await beside_bar(session,"a view")
	game.floor_camera.set_floor_view(0)
	game.open_floor_drawer("orders")
	await beside_bar(session,"order book",game.orders_drawer.filter(func(node): return node is BaseButton))
	game.set_floor_drawer("",false)
	game.selected_worker=0
	game.refresh()
	await beside_bar(session,"worker card")
	game.selected_worker=-1
	game.set_build_mode(true)
	await beside_bar(session,"build",game.build_tools)
	game.set_build_mode(false)
	session.live.prepare(30,20)
	await beside_bar(session,"preparation")
	check(session.live.state.is_visible_in_tree() and ["30:00","29:5"].any(func(left): return session.live.state.text.contains(left)),place+": the countdown is read: "+session.clock.text+" / "+session.live.state.text)
	for view in [1,2]:
		game.floor_camera.set_floor_view(view)
		await beside_bar(session,"preparation, view %d" % view)
	session.live.prep_left=1
	await settle()
	await beside_bar(session,"hands off")
	check(session.live.locked() and session.live.state.is_visible_in_tree() and game.alerts_button.is_visible_in_tree() and game.alert_inbox.stack.is_visible_in_tree(),place+": hands off, the group sees the lock and the alerts")
	session.live.reveal()
	session.free()
	await settle()
	check(absf(game.hud.minimap.get_global_rect().end.y-886.0)<1.0,"%s: without the bar the row goes back down: %s" % [place,game.hud.minimap.get_global_rect()])

func beside_bar(session: Node, what: String, more: Array=[]) -> void:
	await settle()
	apart([session.panel,game.alert_inbox.stack,game.overlay_legend]+game.hud.rail+bottom_row(),what)
	var bar: Rect2=session.panel.get_global_rect()
	for control in more+[game.hud.status_box,game.hud.worker_card]:
		if control.is_visible_in_tree(): check(not at(control).intersects(bar) and at(control).position.y>game.hud.top_buttons[0].get_global_rect().end.y,"%s, %s: %s %s is between the top row and the bar %s" % [place,what,name_of(control),at(control),bar])
	for sign in game.floor_painter.dock_signs: check(not sign[0].intersects(bar),"%s, %s: the name %s is clear of the bar" % [place,what,sign[2]])
	for part in session.panel.find_children("*","Control",true,false):
		if part.is_visible_in_tree(): check(bar.encloses(at(part)),"%s, %s: %s is inside the bar" % [place,what,name_of(part)])
	check(session.clock.text.contains(":"),"%s, %s: the time of the workshop is read: %s" % [place,what,session.clock.text])
	if game.hud.compact: check(bar.size.y<=(210.0 if not what.begins_with("preparation") else 265.0),"%s, %s: the bar is low: %s" % [place,what,bar])
	for part in ["SessionClock","PauseTimer","EndSession"]+([] if game.hud.compact and session.live.state.visible else ["SessionTask"]): check(session.find_child(part,true,false).is_visible_in_tree(),"%s, %s: %s shows" % [place,what,part])
