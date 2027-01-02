extends "res://tests/test_case.gd"
## #1223: six first-30-minutes fixes. ACC-2860 trainer switch and debug menu are opt-in, ACC-2861 the floor is clear while
## placing, ACC-2862 alert notifications stay off the speed buttons after a resize, ACC-2863 one marked first-shift entry,
## ACC-2864 the guide names the machine it points at, ACC-2865 the move price shows before the move.
const L=preload("res://game/ui/localization.gd")
const Scene3D=preload("res://game/render/workshop_3d_scene.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const Trend=preload("res://game/sim/performance_trend.gd")
const Scheduling=preload("res://game/sim/scheduling.gd")

func settle(frames: int=6) -> void:
	for frame in frames: await process_frame

func link(game, text: String) -> Button:
	for node in game.report_links.get_children():
		if node is Button and node.text==text: return node
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	for slot in range(4):
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)
	shell.settings.set_value("gameplay","trainer_controls",false)

	# ACC-2863
	shell.open_title()
	await settle()
	var marks: Array=shell.menu_box.find_children("StartHere","Label",true,false)
	check(marks.size()==1 and marks[0].get_parent().name=="FirstShift","Start here sits on Start your first shift")
	check(not shell.menu_box.get_children().any(func(c): return c is Button and c.text.to_lower().contains("first shift guide")),"the Learn door does not offer the first shift as a second start")

	# ACC-2860
	var menu: PopupMenu=game.game_menu.get_popup()
	check(menu.get_node_or_null("DebugMenu")==null,"a debug build without --debug-menu shows no Debug menu")
	shell.start_guide()
	await settle()
	var off: String="Trainer: reflection prompt is off (turn on)"
	game.show_report()
	check(link(game,off)==null,"a player's shift report has no trainer switch")
	check(link(game,"Teaching notes by case")==null,"a player's shift report has no teaching notes")
	shell.settings.set_value("gameplay","trainer_controls",true)
	game.show_report()
	check(link(game,off)!=null,"Trainer controls on in Settings brings the trainer switch back")
	check(link(game,"Teaching notes by case")!=null,"Trainer controls on brings the teaching notes back")
	shell.settings.set_value("gameplay","trainer_controls",false)
	game.report_panel.hide()
	shell.open_settings()
	await settle()
	var setting: Array=shell.menu_box.find_children("*","Button",true,false).filter(func(b): return b.text=="Trainer controls: Off")
	check(setting.size()==1,"Settings offers Trainer controls")
	if not setting.is_empty():
		setting[0].pressed.emit()
		check(shell.settings.get_value("gameplay","trainer_controls",false),"the Settings button turns trainer controls on")
	shell.settings.set_value("gameplay","trainer_controls",false)
	shell.store_settings()

	# ACC-2864
	shell.start_guide()
	await settle()
	shell.guide_step=2
	check(game.foreman.target().get("name","")=="Assembly","the move step labels its target Assembly")

	# ACC-2865
	game.selected_station=game.foreman.station_index("Assembly")
	game.begin_move()
	await settle()
	check(game.status.text.contains("Moving costs $100"),"starting a move says what it costs: "+game.status.text)
	game.cancel_tool()
	shell.stop_guide()

	# ACC-2861
	shell.launch(1,true)
	await settle()
	var hud=game.hud
	game.set_build_mode(true)
	game.build_tools[1].pressed.emit()
	await settle()
	check(hud.shelf.visible and game.build_tools[0].visible,"choosing a machine keeps the shelf and families")
	var spec: Array=load("res://game/sim/planner_equipment_templates.gd").all_process()[hud.shelf.cards.get_child(0).get_meta("template")]
	game.begin_catalogue_build(spec)
	game.refresh()
	await settle()
	check(not hud.shelf.visible and not game.build_tools.any(func(tool): return tool.visible),"placing a machine clears the shelf and the family buttons off the floor")
	check(hud.cancel_move_button.visible and hud.cancel_move_button.text=="Cancel placement" and hud.rotate_button.visible,"Rotate and Cancel placement stay on screen")
	hud.cancel_move_button.pressed.emit()
	game.refresh()
	await settle()
	check(game.pending_template.is_empty() and game.build_tools.all(func(tool): return tool.visible) and not hud.cancel_move_button.visible,"Cancel placement brings the build tools back")
	game.begin_catalogue_build(spec)
	game.model.s.cash=1000000
	var before: int=game.model.s.stations.size()
	for index in 400:
		game.hover=Vector2i(index%20,index/20)
		game.placement_tool.update_placement()
		if game.placement_error.is_empty(): break
	game.floor_camera.activate_floor_tile(game.hover)
	game.refresh()
	await settle()
	check(game.model.s.stations.size()==before+1 and game.pending_template.is_empty(),"the picked machine is placed")
	check(game.build_tools.all(func(tool): return tool.visible) and not hud.cancel_move_button.visible,"placing the machine brings the build tools back")
	game.begin_catalogue_build(spec)
	game.set_build_mode(false)
	await settle()
	check(not hud.cancel_move_button.visible,"leaving Build hides Cancel placement")

	# ACC-2862
	game.cancel_tool()
	for index in 3: game.model.s.jobs[index].due=-1
	game.alert_inbox.inbox.clear()
	game.alert_inbox.signature=""
	game.refresh()
	await settle()
	check(game.alert_inbox.stack.is_visible_in_tree(),"an alert notification shows")
	for window in [Vector2i(960,600),Vector2i(1440,900),Vector2i(960,600)]:
		root.size=window
		game.layout_floor_toolbar()
		await settle()
		var area: Rect2=game.alert_inbox.stack.get_global_rect()
		check(area.position.y>=hud.speed_box.get_global_rect().end.y,"%s: notifications %s start below the speed buttons %s" % [window,area,hud.speed_box.get_global_rect()])

	root.size=Vector2i(1440,900)

	# An Empty site shop with only a cutter could run a whole shift without finishing an order.
	game.launch_business(0)
	await settle()
	check(game.model.place(0,Vector2i(3,3)).is_empty() or game.model.s.stations.size()==1,"a cutter is on the floor")
	game.toggle_run()
	check(not game.running and game.build_mode and game.status.text.contains("Assembly") and game.status.text.contains("Inspection") and not game.status.text.contains("Cutting"),"Run names the machines the orders still need: "+game.status.text)
	game.toggle_run()
	check(game.running,"a second Run goes ahead without them")
	game.running=false

	clock_words()
	await costs(game)
	await rush_order(game)
	await machine_card(game)
	await what_is_happening(game)
	await time_controls(game)
	await figures(game)
	await lenses(game)
	game.queue_free()
	await settle()
	Scene3D.unload()
	if failures.is_empty():
		print("PASS: first 30 minutes polish %d checks (#1223)." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d first 30 minutes checks failed." % [failures.size(),checks])
		quit(1)

func rush(game) -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json")).is_empty(),"setup: The Rush Order opens")
	await settle()

func confirmation(game) -> ConfirmationDialog:
	for node in game.shell.get_children():
		if node is ConfirmationDialog and not node.is_queued_for_deletion(): return node
	return null

## G-050, T-006, G-052 to G-055, T-004.
func rush_order(game) -> void:
	await rush(game)
	var s: Dictionary=game.model.s
	var brief: String=game.shell.RUSH_BRIEF
	check(brief.contains("due at "+game.model.clock_at(int(s.jobs[0].due))) and brief.contains("It has no electrical kits") and int(s.supply.stock[1])==0,"the brief gives the first order's own time and its missing kits: "+brief)
	check(s.workers.filter(func(worker): return 1 in worker.skills).map(func(worker): return worker.name)==["Ren"] and brief.contains("Only one person, Ren, can run Assembly"),"it names the one person who can run Assembly")
	var away: Array=s.workers[3].incident_absences[0]
	check(brief.contains("away from %s to %s" % [game.model.clock_at(int(away[0])),game.model.clock_at(int(away[1]))]),"and Sam's absence, before the shift (T-006)")
	# G-054: need, shortfall and the first button.
	game.open_inventory()
	await settle()
	var stock: String=game.inventory_text.text+game.inventory_stock.text
	check(stock.contains("orders need 5: 5 short"),"the stock terminal says how many kits the orders need: "+stock)
	check(game.material_buttons[1].theme_type_variation=="AccentButton" and game.material_buttons[0].theme_type_variation!="AccentButton","the missing kit is the orange button")
	check(root.gui_get_focus_owner() in game.material_buttons+[game.supplier_picker],"focus starts on a purchase that matters: "+str(root.gui_get_focus_owner()))
	game.set_floor_drawer("",false)
	# G-053: teaching asks first, and says who learns what, for how much and how long.
	game.hud_panels.open_people(2)
	await settle()
	var teach: Button=game.people_panel.find_child("CrossTrain",true,false)
	var cash: int=int(s.cash)
	teach.pressed.emit()
	await settle()
	var asks: ConfirmationDialog=confirmation(game)
	check(asks!=null and int(s.cash)==cash and int(s.workers[2].training)==0,"nothing is paid before you agree")
	if asks!=null:
		check(asks.dialog_text.contains("$300") and asks.dialog_text.contains("Ren") and (asks.title+asks.dialog_text+asks.ok_button_text).contains("Teach Ren"),"the question names the person, the price and the time: "+asks.title+" / "+asks.dialog_text)
		asks.canceled.emit()
		asks.queue_free()
	await settle()
	# G-052, T-004: a stopped machine is a machine problem with a workplace cause, and only what can be done is offered.
	s.minute=50
	s.stations[2].busy=2
	s.workers[2].merge({"station":2,"job":0,"task":"Processing","remaining":5},true)
	var card: Dictionary=Investigation.machine_card(game,2)
	check(card.stalled and card.status=="Offline" and card.cause.contains("its drive belt snapped") and card.cause.contains("09:04"),"the card names the broken belt and the time it runs again: %s / %s" % [card.status,card.cause])
	check(not card.responses.any(func(response): return response.label==L.t("Assign qualified cover")),"it offers no cover, which would be refused: "+str(card.responses.map(func(response): return response.label)))
	check(not card.evidence.any(func(line): return line.contains("Wear")),"wear is no evidence for a snapped belt: "+str(card.evidence))
	for index in s.stations.size():
		var cover: Dictionary=game.model.cover_for(index)
		check(cover.has("refusal"),"nobody can be handed work here")
	# G-055: the first missed promise stops a challenge once, unless the player has chosen.
	await rush(game)
	if game.shell.settings.has_section_key("time","overdue"): game.shell.settings.erase_section_key("time","overdue")
	game.model.s.minute=91
	var before: Dictionary={"minute":90}
	check(not game.overdue_reason(before,{"minute":91}).is_empty(),"the first missed promise in a challenge stops the clock")
	game.shell.settings.set_value("time","overdue",false)
	check(game.overdue_reason(before,{"minute":91}).is_empty(),"unless the player switched it off")
	game.shell.settings.erase_section_key("time","overdue")
	game.model.s.minute=128
	check(game.overdue_reason({"minute":127},{"minute":128}).is_empty(),"and the second one runs on")

## G-031, G-033, G-034, G-035.
func machine_card(game) -> void:
	await rush(game)
	game.focus_station(1)
	await settle()
	var grid: GridContainer=game.hud.machine_actions
	var shown: Array=grid.get_children().filter(func(button): return button.visible)
	check(shown.size()>=6 and shown.all(func(button): return not button.text.is_empty()),"every action on the machine card has a word: "+str(shown.map(func(button): return button.text)))
	var above: Array=grid.get_parent().get_children().slice(0,grid.get_index()).filter(func(node): return node.visible) # each walk on the floor keeps a hidden block there
	check(above.size()==1,"the actions sit directly under the name and the state, above the lines that wrap (%d)" % above.size())
	check(Vector2(ProjectSettings.get_setting("display/mouse_cursor/tooltip_position_offset")).y>=42.0 and float(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec"))>=0.8,"tooltips open below the button, after a pause")
	game.begin_move()
	game.floor_callouts.update()
	await settle()
	check(game.moving and game.floor_callouts.last.placed.is_empty(),"no tag lies over the tiles while a machine is being placed")
	game.cancel_tool()
	for locale in ["en","es"]:
		L.select_locale(locale)
		for window in [Vector2i(960,600),Vector2i(1440,900)]:
			root.size=window
			await settle()
			for minute in [0,350,480]:
				game.model.s.minute=minute
				game.refresh()
				await settle(2)
				var caption: Label=game.hud.clock_caption
				check(caption.get_theme_font("font").get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x<=caption.size.x+1.0,"%s %s: the clock caption is whole: %s" % [window,locale,caption.text])
				check(game.hud.ontime_value.get_parent().get_parent().get_global_rect().end.x<=game.play_button.get_global_rect().position.x,"%s %s: the chips stay off Run" % [window,locale])
	L.select_locale("en")
	root.size=Vector2i(1440,900)

## G-038: the answer names what holds up most promises.
func what_is_happening(game) -> void:
	await rush(game)
	var says: String=Insights.happening(game.model).text
	check(says.contains("2 of 6"),"at the start two orders have no kits: "+says)
	game.model.s.minute=50
	says=Insights.happening(game.model).text
	check(says.contains("its drive belt snapped") and says.find("drive belt")<says.find("2 of 6"),"the stopped bench holds up more orders, so it comes first: "+says)
	game.launch_business(0)
	await settle()
	check(Insights.happening(game.model).text.contains("The floor has no machine for: "),"a floor without machines says so: "+Insights.happening(game.model).text)

## G-037, G-032: a moment reads as a clock time; a length, a count and a lesson's own minutes stay as they are.
func clock_words() -> void:
	for pair in [["Late: due minute 190, now at 200m.","Late: due 11:10, now at 11:20."],["Cover 10m–20m","Cover 08:10–08:20"],
		["Offline from minute 30 to 45.","Offline from 08:30 to 08:45."],["Back at minute 1450.","Back at 08:10 (Tue)."],
		["Repair takes 25m.","Repair takes 25m."],["It is minute 3 of 60.","It is minute 3 of 60."],["12 min walking, 4m setup","12 min walking, 4m setup"]]:
		check(L.dynamic(pair[0])==pair[1],"%s reads %s" % [pair[0],L.dynamic(pair[0])])
	check(L.f("Order %02d is due at minute %d.",[1,190])=="Order 01 is due at 11:10.","a template too")
	check(L.dynamic("Ready at minute 30.",true)=="Ready at minute 30.","a lesson that counts from its own start keeps its minutes")
	L.select_locale("es")
	check(L.f("due minute %d",[190]).contains("11:10"),"and in Spanish: "+L.f("due minute %d",[190]))
	for old in ["T1: arrives 30, unloaded 42 (dwell 12 min), usable at 50, waited for door.","Order 02 Bracket projected at minute 200, due 190","Assembly bench is offline for a scripted outage."]:
		check(L.dynamic(old)!=old and not L.dynamic(old).contains("arrives") and not L.dynamic(old).contains("projected"),"a line kept in an older save is still Spanish: "+L.dynamic(old))
	L.select_locale("en")
	typed_words()

## #1448: a name the player typed, and a length of time, never turn into a clock time.
func typed_words() -> void:
	var names: Array=["Lunch at 30m","Minute 45 Snacks","Pedido en el minuto 20"]
	L.keep_typed(names+["Mara"])
	check(L.typed_names==names,"only names that read like a moment are held: %s" % [L.typed_names])
	for locale in ["en","es"]:
		L.select_locale(locale)
		for name in names:
			var filled: String=L.f("Today: the rush order of %s is due at minute %d.",[name,190])
			check(filled.contains(name) and filled.contains("11:10"),"%s: a typed name stays in a template: %s" % [locale,filled])
			var logged: String=L.dynamic("%s · due minute 190" % name)
			check(logged.contains(name) and logged.contains("11:10"),"%s: and in a line of the log: %s" % [locale,logged])
		for length in ["Repair takes 25m.","Paid break · 12m","30m learner · 30m mentors","1h 5m"]:
			check(not L.dynamic(length).contains(":"),"%s: a length stays a length: %s" % [locale,L.dynamic(length)])
	L.keep_typed([])
	L.select_locale("en")

## G-027.
func costs(game) -> void:
	game.shell.start_guide()
	await settle()
	var model=game.model
	model.s.jobs[0].started=20
	model.s.minute=30
	game.cost_pops.clear()
	game.tell_costs(15)
	var said: Array=game.cost_pops.map(func(pop): return pop.text)
	check(said==["Materials -"+L.money(int(model.s.jobs[0].material)),"Wages -"+L.money(int(model.wage_per_minute()*30))],"released material and half an hour of wages rise from the floor: "+str(said))
	game.cost_pops.clear()
	game.tell_costs(30)
	check(game.cost_pops.is_empty(),"nothing is said twice")

## G-039, G-108, G-225.
func time_controls(game) -> void:
	await rush(game)
	game.toggle_run()
	game.running=false
	game.show_pause_notice("Paused: a test.")
	game.press_run()
	check(not game.running,"a press that crosses an automatic pause does not start the clock again")
	game.stopped_itself_ms-=game.RUN_GUARD_MS
	game.press_run()
	check(game.running,"half a second later Run works")
	game.press_run()
	check(not game.running,"and pausing by hand is never held back")
	var model=game.model
	# G-055, G-039: the first missed promise stops the clock once, and Run goes on at the same speed.
	game.speed_picker.select(game.speed_picker.get_item_index(12))
	game.set_speed(12)
	for id in [1,2]: model.s.jobs[id].due=int(model.s.minute)+1+id*2
	game.running=true
	for frame in 20:
		if game.running: game._process(game.SECONDS_PER_TICK/12.0)
	check(not game.running and game.status.text.contains("order 02"),"the clock stops at the first missed promise: "+game.status.text)
	check(game.speed==12 and game.speed_picker.get_selected_id()==12,"the speed is kept")
	game.toggle_run()
	for frame in 10: game._process(game.SECONDS_PER_TICK/12.0)
	check(game.running,"the second missed promise does not stop it")
	game.running=false
	game.launch_business(1)
	model=game.model
	model.s.business.history=[{"on_time":0}]
	model.s.completed=6
	for index in 6: model.s.jobs[index].merge({"status":"Delivered","finished":10,"due":20},true)
	check(Insights.turned_round(model).contains("last shift 0, in this one 6"),"a shop that recovers hears about it: "+Insights.turned_round(model))
	model.s.business.history[0].on_time=5
	check(Insights.turned_round(model).is_empty(),"an ordinary shift does not")

## T-007, T-008, T-009, G-046.
func figures(game) -> void:
	game.launch_business(1)
	await settle()
	var model=game.model
	model.s.business.shift_start=0
	for station in model.s.stations: station.broken=true
	for minute in 10: Trend.advance(model)
	model.s.minute=20
	check(Trend.measure(model).oee!=null and Trend.measure(model).oee.availability<=0.5,"broken machines cost availability: "+str(Trend.measure(model).oee))
	check(Trend.valid(model.s),"and the count can be saved")
	var row: Dictionary={"id":"Test desk","cell":[1,1],"busy":95,"starved":0,"blocked":0,"unstaffed":0,"queued":0}
	var idle: Dictionary=Scheduling.diagnose([row],100)
	check(idle.constraint.cause=="travel" and idle.constraint.text.contains("walking"),"a machine nothing waits for is not the constraint: "+idle.constraint.text)
	row.queued=40
	check(Scheduling.diagnose([row],100).constraint.id=="Test desk","with a queue it is")
	await rush(game)
	var surface=game.inventory_surface
	surface.sampled=100
	for index in game.model.s.stations.size(): surface.samples[index]={"busy":0,"starved":0,"blocked":0,"unstaffed":0,"queued":0}
	surface.samples[2]={"busy":10,"starved":0,"blocked":0,"unstaffed":80,"queued":90}
	check(surface.limit().stage=="Assembly" and surface.lacks_people(2),"the Machine board's constraint is the one Finance uses: "+str(surface.limit()))
	check("\n".join(surface.inspector_lines(2)).contains("nobody free can run Assembly"),"the inspector names the skill that is missing: "+str(surface.inspector_lines(2)))

## G-041, G-042, G-044, G-045, G-047 to G-049.
func lenses(game) -> void:
	await rush(game)
	var painter=game.floor_painter
	var model=game.model
	for minute in 47: model.tick()
	game.refresh()
	for view in range(1,6):
		game.set_floor_view(view)
		await settle(2)
		check(not painter.lens_legend().is_empty() and painter.lens_legend().length()>20,"%s says what its marks mean" % game.FLOOR_VIEWS[view])
	game.set_floor_view(1)
	check(painter.lens_legend().contains("%d tiles walked so far" % int(model.s.travel)),"Flow counts the walking: "+painter.lens_legend())
	game.set_floor_view(0)
	model.s.jobs[1].merge({"status":"Waiting","cell":[4,4]},true)
	model.s.jobs[2].merge({"status":"Waiting","cell":[4,4]},true)
	check(int(painter.waiting_batches(model).get(Vector2i(4,4),0))==2,"Logistics counts what waits to be carried")
	var plain: String=model.clearance_summary()
	check(not plain.contains("neighbours") and not plain.contains("footprint"),"Clearance speaks plainly: "+plain)
	# One flat colour for a Ghost.
	var look=preload("res://game/render/crew_look.gd")
	var colours: PackedColorArray=look.one_colour(look.figure_mesh(model.s.workers[0],"",{},1.0)).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	check(colours.size()>0 and Array(colours).all(func(colour): return colour==Color.WHITE),"a Ghost has one colour")
	# Night darkens the yard, never the hall.
	model.s.minute=16*60
	check(painter.daylight().phase=="night","setup: midnight")
	var middle: Vector2=game.floor_camera.iso(Vector2(6,5))
	var parts: Array=painter.yard_shade()
	check(parts.size()>0 and not parts.any(func(part): return Geometry2D.is_point_in_polygon(middle,part)) and parts.any(func(part): return Geometry2D.is_point_in_polygon(Vector2(2,2),part)),"the shade covers the yard and leaves the hall")
	# Claim marks go when the clock moves on.
	var claim=game.hud.hunts.filter(func(walk): return walk.has_method("decide"))[0]
	claim.shown=model
	model.s[claim.Claim.KEY]={"verdict":"true"}
	claim.ruled_at=int(model.s.minute)
	check(claim.debriefing(),"the marks stay to be read while the clock stands")
	model.s.minute+=1
	check(not claim.debriefing(),"and go when it moves on")
	model.s.erase(claim.Claim.KEY)
	await rush(game)
	if not game.floor_3d.Scene.available(): return
	game.floor_3d.enter_eyes()
	await settle()
	game.floor_3d.using="keys"
	game.floor_3d.looking_at={}
	game.floor_3d.woken_ms=Time.get_ticks_msec()-game.floor_3d.QUIET_MS
	game.floor_3d.fade_hud(1.0)
	check(game.ui.modulate.a==0.0 and game.floor_3d.prompt.modulate.a==0.0,"three quiet seconds clear the view")
	game.floor_3d.use()
	check(game.status.text.contains("Nothing to open here"),"Enter on nothing answers: "+game.status.text)
	game.floor_3d.fade_hud(1.0)
	check(game.ui.modulate.a==1.0,"and brings the buttons back")
	game.floor_3d.leave_eyes()
	game.floor_3d.woken_ms=0
	game.floor_3d.fade_hud(0.0)
	check(game.ui.modulate.a==1.0,"outside first person nothing is hidden")
	game.wall_view.mode=game.wall_view.DOWN
	game.floor_3d.scene.show_walls(game.wall_view.mode,Vector2.ONE)
	check(game.floor_3d.scene.shell_walls.all(func(wall): return wall[2] or not wall[0].visible),"Walls down hides the room walls too")
	game.wall_view.mode=game.wall_view.CUTAWAY
