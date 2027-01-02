extends "res://tests/test_case.gd"
## #290 #291 #292 (ACC-620..ACC-629): resize, renovate and demolish a room while the factory runs. Quotes (cost, refund,
## minutes, blockers by name), timed projects that finish by the minute count, the closed state and what it switches
## off, refunds on balanced books, undo before time passes, no silent loss, save round trips, Ghost determinism, and the
## Room works dialog driven from the floor.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Works=preload("res://game/sim/room_works.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Save=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")


func run() -> void:
	resize_costs_takes_time_and_keeps_working()
	resize_blocked_by_equipment_names_it()
	renovation_closes_the_room_and_changes_its_use()
	renovation_flags_equipment_that_no_longer_fits()
	demolition_blocks_then_closes_refunds_and_opens_floor()
	undo_before_time_passes_and_no_silent_loss()
	save_reload_and_ghost_determinism()
	walls_keep_off_machines()
	await dialog_from_the_floor()
	await the_window_fits()
	await walls_pulled_on_the_floor()
	if failures.is_empty():
		print("PASS: room works: resize, renovation and demolition quote cost, refund, time and blockers; closed rooms switch work and abilities off; refunds balance the books; undo, save, reload and Ghost copies agree; the Room works dialog drives them from the floor (%d checks)" % checks)
	quit(1 if not failures.is_empty() else 0)


func site_model(cash: float=60000) -> Model:
	var model=Model.new()
	set_cash(model,cash)
	return model


func run_until(model, minute: int) -> void:
	while int(model.s.minute)<minute: model.tick()


func room_uid(model, index: int=0) -> int:
	return int(model.s.site_items[index].uid)


## Cash of a twin that ran the same minutes without the works: wages and upkeep cancel out of the comparison.
func control_cash(model, minutes: int) -> float:
	var twin=Model.new()
	twin.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	twin.s.erase(Works.KEY)
	for room in twin.s.site.get("rooms",[]): room.erase("closed")
	run_until(twin,int(twin.s.minute)+minutes)
	return twin.s.cash


func healthy(model) -> bool:
	return model.state_problem().is_empty() and model.Ledger.reconciles(model.s)


func resize_costs_takes_time_and_keeps_working() -> void:
	var model=site_model()
	check(Placement.place(model,"r10",Vector2i(4,0)).begins_with("Placed"),"a maintenance bay is placed (3 × 2)")
	var uid: int=room_uid(model)
	check(Rooms.repair_minutes(model,26)==13,"the bay halves repairs")
	var offer: Dictionary=Works.quote(model,uid,"resize",[4,0,5,2])
	check(offer.ok and offer.cost>0 and offer.credit==0 and offer.minutes>20,"a wider room has a price and a time: %s" % str(offer))
	check(not Works.quote(model,uid,"resize",[4,0,3,2]).ok,"an unchanged room is not a resize")
	check(not Works.quote(model,uid,"resize",[4,0,13,2]).ok,"a room over the area limit is refused")
	var cash: float=model.s.cash
	var start_minute: int=int(model.s.minute)
	var message: String=Works.start(model,uid,"resize",[4,0,5,2])
	check(Works.succeeded(model) and message.contains("Started"),"the resize starts: "+message)
	check(is_equal_approx(model.s.cash,cash-offer.cost),"growth is paid up front")
	check(model.s.site.rooms[0].bounds==[4,0,3,2] and not model.s.site.rooms[0].has("closed"),"the walls stay put and the room stays open while the project runs")
	check(Rooms.repair_minutes(model,26)==13,"work inside the room carries on")
	check(not Works.start(model,uid,"resize",[4,0,6,2]).is_empty() and not Works.succeeded(model),"a second project on the same room is refused")
	check(Placement.move(model,uid,Vector2i(8,4)).contains("under works"),"a room under works cannot be moved")
	var other: String=Placement.place(model,"r12",Vector2i(7,0),0,Vector2i(1,2))
	check(not other.begins_with("Placed"),"another room cannot take the tiles the new walls need: "+other)
	run_until(model,int(model.s.minute)+int(offer.minutes)-1)
	check(model.s.site.rooms[0].bounds==[4,0,3,2],"nothing changes before the time is up")
	run_until(model,start_minute+int(offer.minutes))
	check(model.s.site.rooms[0].bounds==[4,0,5,2] and model.s.site_items[0].size==[5,2] and not model.s.has(Works.KEY),"the new walls stand when the time is up")
	check(model.s.site_items[0].cost==Placement.price("r10",Vector2i(5,2)),"the room's recorded value follows its size: %d" % model.s.site_items[0].cost)
	check(healthy(model),"books balance and the state is valid after growth")
	var shrink: Dictionary=Works.quote(model,uid,"resize",[4,0,3,2])
	check(shrink.ok and shrink.credit>0 and shrink.cost==0,"a smaller room earns a credit, not a charge")
	var twin: float=control_cash(model,int(shrink.minutes))
	Works.start(model,uid,"resize",[4,0,3,2])
	run_until(model,int(model.s.minute)+int(shrink.minutes))
	check(model.s.site.rooms[0].bounds==[4,0,3,2] and absf(model.s.cash-(twin+shrink.credit))<0.01,"the credit lands when the smaller walls are built: %s" % str(model.s.cash-twin))
	check(healthy(model),"books balance after the shrink")


func resize_blocked_by_equipment_names_it() -> void:
	var model=site_model()
	var station: Dictionary=model.s.stations[0]
	var cell: Vector2i=model.cell_vec(station.cell)
	check(Placement.place(model,"r11",cell,0,Vector2i(3,3)).begins_with("Placed"),"a tool crib is built over the first machine")
	var uid: int=room_uid(model)
	var bounds: Array=model.s.site.rooms[0].bounds
	var offer: Dictionary=Works.quote(model,uid,"resize",[bounds[0]+1,bounds[1]+1,bounds[2]-1,bounds[3]-1])
	if cell.x==bounds[0] and cell.y==bounds[1]:
		check(not offer.ok and offer.blockers.has(model.station_name(station)),"pulling the walls through %s is blocked and names it: %s" % [model.station_name(station),str(offer)])
		check(Works.start(model,uid,"resize",[bounds[0]+1,bounds[1]+1,bounds[2]-1,bounds[3]-1]).contains(model.station_name(station)) and not model.s.has(Works.KEY),"the refusal names the machine and nothing starts")
	var growing: Dictionary=Works.quote(model,uid,"resize",[bounds[0],bounds[1],bounds[2]+1,bounds[3]])
	check(growing.ok,"growing around a machine is allowed: %s" % str(growing))
	check(Works.cut_by(model,Works.rect_of(bounds),Rect2i(bounds[0]+1,bounds[1]+1,bounds[2]-1,bounds[3]-1)).machines.has(model.station_name(station)),"the cut-through check names the machine")


func renovation_closes_the_room_and_changes_its_use() -> void:
	var model=site_model()
	Placement.place(model,"r10",Vector2i(4,0))
	var uid: int=room_uid(model)
	check(Works.renovation_types(model.s.site_items[0]).size()==15 and not Works.renovation_types(model.s.site_items[0]).has("r10"),"every other room type is offered")
	var offer: Dictionary=Works.quote(model,uid,"renovate","r11")
	check(offer.ok and offer.cost>=150 and offer.minutes>30 and offer.summary.contains("closed"),"the offer shows price, time and closure: %s" % offer.summary)
	check(not Works.quote(model,uid,"renovate","r10").ok and not Works.quote(model,uid,"renovate","y00").ok,"the same type and non-room items are not offered")
	var cash: float=model.s.cash
	Works.start(model,uid,"renovate","r11")
	check(Works.succeeded(model) and model.s.site.rooms[0].get("closed",false) and is_equal_approx(model.s.cash,cash-offer.cost),"the room closes and the price is paid")
	check(Rooms.repair_minutes(model,26)==26,"a closed room's ability is off")
	var tiles: Dictionary=PlannerRooms.parse(model.s.site).tiles
	check(PlannerRooms.access_issue(model,tiles,0,0).is_empty(),"machines outside the closed room keep working")
	model.s.stations[0].cell=[4,0]
	check(PlannerRooms.access_issue(model,tiles,0,0).contains("closed"),"work routed to a machine in the closed room waits: "+PlannerRooms.access_issue(model,tiles,0,0))
	model.s.stations[0].cell=[2,2]
	var cell: Vector2i=Vector2i(4,0)
	var closed_room: Dictionary=PlannerRooms.parse(model.s.site).tiles[cell]
	check(closed_room.get("closed",false) and healthy(model),"the closed room parses and the state stays valid")
	check(not Works.quote(model,uid,"demolish").ok,"a room cannot be demolished while it is being renovated")
	run_until(model,int(model.s.minute)+int(offer.minutes))
	var room: Dictionary=model.s.site.rooms[0]
	check(not room.has("closed") and room.kind=="r11" and model.s.site_items[0].id=="r11" and room.name==model.s.site_items[0].link,"the room reopens as a tool crib")
	check(Rooms.ability(model.s,"setup_time").get("type","")=="Tool crib" and Rooms.repair_minutes(model,26)==26,"it has its new ability and not the old one")
	check(healthy(model) and Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))),"the renovated room saves valid")
	# A busy machine in the room holds the renovation back.
	var busy=site_model()
	var station: Dictionary=busy.s.stations[0]
	Placement.place(busy,"r10",busy.cell_vec(station.cell),0,Vector2i(2,2))
	station.busy=0
	var busy_offer: Dictionary=Works.quote(busy,room_uid(busy),"renovate","r11")
	check(not busy_offer.ok and busy_offer.error.contains("still working"),"a machine mid-job blocks a renovation: "+busy_offer.error)


func renovation_flags_equipment_that_no_longer_fits() -> void:
	var model=site_model()
	var station: Dictionary=model.s.stations[0]
	Placement.place(model,"r10",model.cell_vec(station.cell),0,Vector2i(2,2))
	check(Works.misfits(model).is_empty(),"a work room holds machines without a flag")
	var uid: int=room_uid(model)
	Works.start(model,uid,"renovate","r00")
	run_until(model,int(model.s.minute)+80)
	check(not model.s.has(Works.KEY) and model.s.site.rooms[0].purpose=="break","the room is now a break room")
	var flags: Array[String]=Works.misfits(model)
	check(flags.size()>=1 and flags[0].contains(model.station_name(station)),"the machine that no longer fits is flagged by name: %s" % str(flags))
	check(model.s.events.any(func(line): return str(line).contains("does not fit")),"the event log flags it when the room reopens")


func demolition_blocks_then_closes_refunds_and_opens_floor() -> void:
	var model=site_model()
	var station: Dictionary=model.s.stations[0]
	Placement.place(model,"r11",model.cell_vec(station.cell),0,Vector2i(2,2))
	var uid: int=room_uid(model)
	var offer: Dictionary=Works.quote(model,uid,"demolish")
	check(not offer.ok and offer.blockers.has(model.station_name(station)) and offer.error.contains(model.station_name(station)),"a machine inside blocks demolition and is named: "+offer.error)
	check(Placement.dismantle(model,uid).contains("Room works"),"the old instant dismantle no longer takes a room down")
	var empty=site_model()
	Placement.place(empty,"r12",Vector2i(0,0))
	var empty_uid: int=room_uid(empty)
	var plan: Dictionary=Works.quote(empty,empty_uid,"demolish")
	check(plan.ok and plan.credit==Placement.refund(empty.s.site_items[0]) and plan.minutes>20,"an empty room quotes a refund and a time")
	var cash: float=empty.s.cash
	Works.start(empty,empty_uid,"demolish")
	check(empty.s.site.rooms[0].get("closed",false) and is_equal_approx(empty.s.cash,cash),"the area is closed during demolition and nothing is paid")
	check(not Placement.place(empty,"r12",Vector2i(0,0)).begins_with("Placed"),"the closed area cannot be built on yet")
	check(not Placement.dismantle(empty,empty_uid,false).begins_with("Dismantled"),"the room cannot be dismantled around the project")
	var twin: float=control_cash(empty,int(plan.minutes))
	run_until(empty,int(empty.s.minute)+int(plan.minutes))
	check(not empty.s.has("site_items") and not empty.s.site.has("rooms") and not empty.s.has(Works.KEY),"the room is gone when the time is up")
	check(absf(empty.s.cash-(twin+plan.credit))<0.01,"the resale credit lands: %s" % str(empty.s.cash-twin))
	check(healthy(empty),"books balance after the demolition")
	check(Placement.place(empty,"r12",Vector2i(0,0)).begins_with("Placed"),"the cleared floor can be built on again")
	# Crew standing in the room block it too.
	var crowded=site_model()
	Placement.place(crowded,"r12",Vector2i(0,0))
	var worker: Dictionary=crowded.s.workers[0]
	worker.cell=[0,0]
	var crew_offer: Dictionary=Works.quote(crowded,room_uid(crowded),"demolish")
	check(not crew_offer.ok and crew_offer.blockers.has(str(worker.name)),"crew inside block demolition and are named: "+crew_offer.error)
	var stocked=site_model()
	Placement.place(stocked,"r12",Vector2i(0,0))
	check(Works.contents(stocked,Rect2i(0,0,2,2)).stock.is_empty(),"an empty room holds no stock")


func undo_before_time_passes_and_no_silent_loss() -> void:
	var model=site_model()
	Placement.place(model,"r10",Vector2i(4,0))
	var uid: int=room_uid(model)
	var cash: float=model.s.cash
	var before: Dictionary=model.s.site.duplicate(true)
	Works.start(model,uid,"renovate","r11")
	check(Placement.undo(model).contains("undone"),"undo is one step")
	check(not model.s.has(Works.KEY) and is_equal_approx(model.s.cash,cash) and model.s.site==before and healthy(model),"undo returns the price, the walls and the open room")
	Placement.redo(model)
	check(model.s.has(Works.KEY) and model.s.site.rooms[0].get("closed",false),"redo starts it again")
	# A resize whose walls are taken by equipment before it finishes is cancelled with the cost returned.
	var late=site_model()
	var station: Dictionary=late.s.stations[0]
	var cell: Vector2i=late.cell_vec(station.cell)
	Placement.place(late,"r11",cell,0,Vector2i(2,2))
	var item_bounds: Array=late.s.site.rooms[0].bounds
	var shrink: Array=[item_bounds[0],item_bounds[1],item_bounds[2]-1,item_bounds[3]]
	var offer: Dictionary=Works.quote(late,room_uid(late),"resize",shrink)
	check(offer.ok,"the late-blocker scenario starts from a valid resize: "+str(offer))
	if offer.ok:
		var twin: float=control_cash(late,int(offer.minutes))
		Works.start(late,room_uid(late),"resize",shrink)
		late.s.stations[0].cell=[item_bounds[0]+item_bounds[2]-1,item_bounds[1]]
		# The machine now sits in the cut column: the room keeps its walls and the cost comes back.
		run_until(late,int(late.s.minute)+int(offer.minutes))
		check(not late.s.has(Works.KEY) and late.s.events.any(func(line): return str(line).contains("cancelled")),"a project that cannot finish says so in the log")
		check(absf(late.s.cash-twin)<0.01 and late.s.site.rooms[0].bounds==item_bounds,"a cancelled project returns its cost and leaves the walls where they were")
	check(healthy(model),"state is valid with a project running")


func save_reload_and_ghost_determinism() -> void:
	var model=site_model()
	Placement.place(model,"r10",Vector2i(4,0))
	Placement.place(model,"r12",Vector2i(0,0))
	Works.start(model,room_uid(model,0),"renovate","r11")
	Works.start(model,room_uid(model,1),"demolish")
	var text: String=JSON.stringify(model.s)
	var loaded: Dictionary=Save.normalize(JSON.parse_string(text))
	check(Save.check_state(loaded),"a save with projects running validates")
	var restored=Model.new()
	restored.s=loaded
	check(restored.s[Works.KEY]==model.s[Works.KEY] and restored.s.site.rooms[0].get("closed",false) and restored.s.site.rooms[1].get("closed",false),"projects and closed rooms survive the round trip")
	var bad: Array=[
		func(s): s[Works.KEY][0].kind="paint",
		func(s): s[Works.KEY][0].uid=99,
		func(s): s[Works.KEY][1].uid=s[Works.KEY][0].uid,
		func(s): s[Works.KEY][0].finish=s[Works.KEY][0].start,
		func(s): s[Works.KEY][0].type="y00",
		func(s): s[Works.KEY][0].cost=-5,
		func(s): s.site.rooms[0].erase("closed"),
		func(s): s.site.rooms[0].closed="yes",
		func(s): s[Works.KEY][1].room="Elsewhere"
	]
	for index in bad.size():
		var copy: Dictionary=Save.normalize(JSON.parse_string(text))
		bad[index].call(copy)
		check(not Save.check_state(copy),"tampered room works %d is rejected" % index)
	var stray: Dictionary=Save.normalize(JSON.parse_string(text))
	stray.erase(Works.KEY)
	check(not Save.check_state(stray),"a closed room with no project behind it is rejected")
	var ghost=Model.new()
	ghost.s=Save.normalize(JSON.parse_string(text))
	run_until(model,int(model.s.minute)+120)
	run_until(ghost,int(ghost.s.minute)+120)
	check(JSON.stringify(model.s.site)==JSON.stringify(ghost.s.site) and is_equal_approx(model.s.cash,ghost.s.cash) and not ghost.s.has(Works.KEY),"a reloaded copy finishes the same works at the same minute and cash")
	check(healthy(ghost),"the reloaded copy stays valid")
	var resize=site_model()
	Placement.place(resize,"r10",Vector2i(4,0))
	Works.start(resize,room_uid(resize),"resize",[4,0,5,2])
	var copy=Model.new()
	copy.s=Save.normalize(JSON.parse_string(JSON.stringify(resize.s)))
	check(Save.check_state(copy.s) and copy.s[Works.KEY][0].to==[4,0,5,2],"a running resize survives a save")
	run_until(copy,int(copy.s.minute)+int(copy.s[Works.KEY][0].finish)-int(copy.s.minute))
	check(copy.s.site.rooms[0].bounds==[4,0,5,2],"the reloaded resize completes")


func dialog_from_the_floor() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.model.s.cash=60000
	await settle()
	game.set_build_mode(true)
	game.begin_site_build("r12")
	game.hover=Vector2i(0,0)
	game.update_placement()
	game.activate_floor_tile(Vector2i(0,0))
	check(game.model.s.get("site_items",[]).size()==1,"a room is placed from the floor tool")
	game.activate_floor_tile(Vector2i(0,0))
	check(game.selected_item>=0 and game.status.text.contains("click it again"),"the first click selects the room and says how to reach its works: "+game.status.text)
	check(game.find_children("RoomWorksDialog","AcceptDialog",true,false).is_empty(),"a first click opens no dialog")
	game.activate_floor_tile(Vector2i(0,0))
	await settle()
	var dialogs: Array=game.find_children("RoomWorksDialog","AcceptDialog",true,false)
	check(dialogs.size()==1,"a second click opens Room works")
	var dialog: AcceptDialog=dialogs[0]
	var buttons: Array=dialog.find_children("*","Button",true,false)
	var by_text=func(text: String):
		for button in buttons:
			if button.text==text: return button
		return null
	check(by_text.call("East wall out")!=null and by_text.call("Start renovation")!=null and by_text.call("Start demolition")!=null,"the dialog offers wall handles, renovation and demolition")
	var labels: Array=dialog.find_children("*","Label",true,false).map(func(label): return label.text)
	check(labels.any(func(text): return str(text).begins_with("New size")),"the dialog previews the new size, price and time")
	by_text.call("East wall out").emit_signal("pressed")
	labels=dialog.find_children("*","Label",true,false).map(func(label): return label.text)
	check(labels.any(func(text): return str(text).contains("New size 3 × 2") and str(text).contains("minutes")),"moving a wall updates the preview: "+str(labels))
	by_text.call("Start resize").emit_signal("pressed")
	await settle()
	check(game.model.s.has(Works.KEY) and game.model.s[Works.KEY][0].kind=="resize" and game.status.text.contains("Started"),"Start resize begins the project")
	game.queue_redraw()
	await settle()
	# Spanish dialog text.
	L.select_locale("es")
	game.activate_floor_tile(Vector2i(0,0))
	await settle()
	var spanish: Array=game.find_children("RoomWorksDialog","AcceptDialog",true,false)
	check(not spanish.is_empty() and spanish.back().find_children("*","Label",true,false).any(func(label): return str(label.text).contains("en curso")),"the dialog is in Spanish while works are under way")
	L.select_locale("en")
	game.queue_free()
	await settle()


## ACC-6527: in every window, language and text size the whole window and Close are on the screen, its headings can be
## read, a button the keyboard reaches scrolls into sight, and running work is named in plain words.
func the_window_fits() -> void:
	L.install()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	set_cash(game.model,60000)
	Placement.place(game.model,"r10",Vector2i(4,0))
	game.set_build_mode(true)
	for locale in ["en","es"]:
		for large in [0,1]:
			game.shell.settings.set_value("accessibility","locale",locale)
			game.shell.settings.set_value("accessibility","floor_text",large)
			game.shell.apply_settings()
			for window in [Vector2i(1440,900),Vector2i(960,600),Vector2i(800,600)]:
				root.size=window
				await settle()
				for kind in ["","resize","renovate"]:
					var place: String="%s %s %d %s" % [window,locale,large,kind]
					if not kind.is_empty(): Works.start(game.model,room_uid(game.model),kind,[4,0,5,2] if kind=="resize" else "r04")
					game.placement_tool.open_room_works(room_uid(game.model))
					await settle()
					await settle()
					var dialog: AcceptDialog=game.get_node("RoomWorksDialog")
					var screen:=Rect2(Vector2.ZERO,root.get_visible_rect().size)
					check(screen.encloses(Rect2(dialog.position,dialog.size)),"%s: the window is on the screen: %s in %s" % [place,Rect2(dialog.position,dialog.size),screen])
					var close: Rect2=dialog.get_ok_button().get_global_rect()
					check(screen.encloses(Rect2(close.position+Vector2(dialog.position),close.size)),"%s: and so is Close: %s" % [place,close])
					var words: String="\n".join(PackedStringArray(dialog.find_children("*","Label",true,false).map(func(label): return label.text)))
					if kind.is_empty():
						var scroll: ScrollContainer=dialog.find_children("*","ScrollContainer",true,false)[0]
						var last: Button=dialog.find_children("*","Button",true,false).filter(func(button): return button.text==L.t("Start demolition"))[0]
						last.grab_focus()
						await settle()
						check(scroll.get_global_rect().grow(1).encloses(last.get_global_rect()),"%s: the last button scrolls into sight" % place)
						for label in dialog.find_children("*","Label",true,false):
							if label.has_theme_color_override("font_color"): check(contrast(label.get_theme_color("font_color"),UiTheme.CREAM)>=4.5,"%s: the heading %s can be read" % [place,label.text])
					else:
						var named: String={"resize":"Resize under way","renovate":"Renovation under way"}[kind] if locale=="en" else {"resize":"Redimensionado en curso","renovate":"Reforma en curso"}[kind]
						check(words.contains(named),"%s: the work is named: %s" % [place,words])
						check(words.contains(L.t("What the crew say about this room"))==(kind=="resize"),"%s: while people still work in the room, their remarks stand there" % place)
						Placement.undo(game.model)
					dialog.queue_free()
					await settle()
	# A room that came with the site has no works; the keyboard hears its crew all the same.
	game.shell.settings.set_value("accessibility","locale","en")
	game.shell.apply_settings()
	game.model.s.site.rooms.append({"name":"Old hall","bounds":[0,0,2,2],"purpose":"work"})
	game.set_keyboard_floor(true)
	var free: Array=[Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)].filter(func(tile): return not game.model.blocked(tile) and not game.model.s.workers.any(func(worker): return game.model.cell_vec(worker.cell)==tile))
	game.activate_floor_tile(free[0])
	await settle()
	check(game.has_node("RoomRemarks") and game.get_node("RoomRemarks").find_children("*","Label",true,false).any(func(label): return label.text.contains("Windows to the outside")),"Enter on its floor in Build lists the remarks with their causes")
	game.queue_free()
	root.size=Vector2i(1440,900)
	await settle()


func luminance(color: Color) -> float:
	var line: Color=color.srgb_to_linear()
	return 0.2126*line.r+0.7152*line.g+0.0722*line.b


func contrast(a: Color, b: Color) -> float:
	return (maxf(luminance(a),luminance(b))+0.05)/(minf(luminance(a),luminance(b))+0.05)


## #1936, ACC-6518: machines stay where they are, and the one a pulled wall would run through is named.
func walls_keep_off_machines() -> void:
	var two=site_model()
	Placement.place(two,"r10",Vector2i(4,0))
	Placement.place(two,"r12",Vector2i(8,0),0,Vector2i(1,1))
	var said: String=Works.quote(two,room_uid(two),"resize",[4,0,5,2]).error
	check(said.contains("may not overlap") and said.contains(str(two.s.site.rooms[1].name)),"the room in the way of a wall is named: "+said)
	check(Placement.move(two,room_uid(two),Vector2i(6,0)).contains(str(two.s.site.rooms[1].name)),"also when a room is moved")
	var model=site_model()
	var checked: int=0
	for index in model.s.stations.size():
		var body: Array=model.station_cells(model.s.stations[index])
		var service: Vector2i=model.service_cell(index)
		var far:=Rect2i(-9,-9,1,1)
		var name: String=model.station_name(model.s.stations[index])
		var half:=Rect2i(body[0],Vector2i.ONE)
		check(name in Works.crossed(model,far,half),"a wall between %s and its operator names it" % name)
		var whole:=Rect2i(mini(body[0].x,service.x)-3,mini(body[0].y,service.y)-3,12,12)
		check(name not in Works.crossed(model,far,whole),"a wall around both does not")
		check(name not in Works.crossed(model,half,half),"a wall that stands already is no news")
		checked+=1
	check(checked>=3,"all machines were tried")


class Seen extends "res://game/render/floor_painter.gd":
	var pulled: int=0
	func draw_pulled_room() -> void: pulled+=1

func walls_pulled_on_the_floor() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	set_cash(game.model,60000)
	Placement.place(game.model,"r10",Vector2i(4,0))
	var uid: int=room_uid(game.model)
	var tool=game.placement_tool
	game.set_build_mode(true)
	tool.open_room_works(uid)
	await settle()
	var button: Array=game.find_children("*","Button",true,false).filter(func(one): return one.text=="Pull the walls on the floor")
	check(button.size()==1,"Room works leads to the walls on the floor")
	button[0].pressed.emit()
	await settle()
	check(game.site_build_id=="pull" and game.hud.rooms_button.visible and game.hud.rooms_button.text=="Build" and game.hud.rotate_button.visible and game.hud.cancel_move_button.visible,"Build, Rotate and Cancel are on the screen")
	var cash: float=game.model.s.cash
	var stood: String=JSON.stringify(game.model.s.stations.map(func(station): return station.cell))
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=game.floor_camera.iso(Vector2(6,1))
	game.floor_camera._gui_input(event)
	check(tool.pulling.has("press") and game.placement_rotation==3,"a press takes the nearest wall: %d" % game.placement_rotation)
	tool.pull_to(Vector2i(8,1))
	check(tool.pulling.to==[4,0,5,2] and game.build_hint.text.contains("5 × 2") and game.build_hint.text.contains("Takes 1h 10m") and game.build_hint.text.contains("costs $400") and game.build_hint.text.contains("goes on meanwhile"),"size, price and time follow the wall: "+game.build_hint.text)
	check(game.model.s.cash==cash and not game.model.s.has(Works.KEY),"looking costs nothing")
	# The pointer leaves the floor: the pulled wall stays in sight, other tools show nothing there.
	var painter=Seen.new(game)
	var hovered: Vector2i=game.hover
	for at in [Vector2i(8,1),Vector2i(-1,-1)]:
		game.hover=at
		painter.draw_site_preview()
	check(painter.pulled==2,"the preview stays when the pointer leaves the floor: %d of 2" % painter.pulled)
	game.hover=hovered
	tool.pull_to(Vector2i(30,1))
	check(tool.pulling.to[0]+tool.pulling.to[2]<=game.model.site_width() and tool.pulling.to[2]<=Placement.MAX_AREA,"a wall stops at the edge and at the limit: "+str(tool.pulling.to))
	tool.pull_to(Vector2i(-30,1))
	check(tool.pulling.to==[4,0,1,2],"and leaves one tile")
	tool.pulling.erase("press")
	tool.pulling.to=[4,0,3,2]
	tool.resize_site_tool(Vector2i(1,0))
	check(tool.pulling.to==[4,0,4,2],"the keys [ and ] move the wall too")
	game.floor_camera.rotate_tool()
	game.floor_camera.rotate_tool()
	tool.resize_site_tool(Vector2i(1,0))
	check(game.placement_rotation==1 and tool.pulling.to==[3,0,5,2],"R chooses another wall, which goes out to its own side")
	var station: Vector2i=game.model.cell_vec(game.model.s.stations[0].cell)
	tool.pulling.to=[station.x,station.y,1,1]
	tool.update_placement()
	check(game.build_hint.text.contains(game.model.station_name(game.model.s.stations[0])) and not game.placement_error.is_empty(),"what is in the way is named: "+game.build_hint.text)
	game.queue_redraw()
	await settle()
	game.hud.rooms_button.pressed.emit()
	check(not game.model.s.has(Works.KEY) and not tool.pulling.is_empty(),"and Build does not start then: "+game.status.text)
	tool.pulling.to=[4,0,4,2]
	tool.update_placement()
	game.queue_redraw()
	await settle()
	game.hud.rooms_button.pressed.emit()
	check(game.model.s.has(Works.KEY) and game.site_build_id.is_empty() and game.model.s.cash<cash and game.status.text.contains("Started"),"Build starts the work: "+game.status.text)
	check(JSON.stringify(game.model.s.stations.map(func(one): return one.cell))==stood,"no machine moved")
	Placement.undo(game.model)
	check(not game.model.s.has(Works.KEY) and is_equal_approx(game.model.s.cash,cash),"undo takes the work back")
	tool.begin_pull(uid)
	game.cancel_tool()
	check(tool.pulling.is_empty() and game.site_build_id.is_empty(),"Cancel leaves the room as it was")
	game.queue_free()
	await settle()


func settle(frames: int=3) -> void:
	for frame in frames: await process_frame
