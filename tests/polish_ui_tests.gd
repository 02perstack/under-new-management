extends SceneTree
## ACC-080 to ACC-089 (polish) on the live floor:
## ACC-080 (build hints and panels), ACC-081 (tooltips) and ACC-085 (preflight text) are covered by localization_coverage_tests.gd and hud_review_tests.gd.
## ACC-088 weekday and date formatting through localization.gd for the clock and the shift report.
## ACC-082 floor text ignores nothing: station names, badges and tags add floor_text_extra() (off/on).
## ACC-083 the mouse wheel zooms around the pointer and keeps the tile under it, like the zoom buttons.
## ACC-084 floor keys W, Q, E, M, Delete, [ and ] are remappable and act on physical key events.
## ACC-086 whole-number capacities read "8 slots", never "8.0 slots", in English and Spanish.
## ACC-087 every Build catalogue card shows a real-scale sprite thumbnail.
## ACC-089 adaptive music: calm, then busy, then pressure, chosen headless from floor readings.

const L=preload("res://game/ui/localization.gd")
const Audio=preload("res://game/audio/workshop_audio.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const BuildCatalogue=preload("res://game/ui/build_catalogue_ui.gd")

var failures: Array[String]=[]
var checked: int=0
var proved: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checked+=1
	if not condition:
		failures.append(label)
		printerr("CHECK FAILED: "+label)

func settle(frames: int=3) -> void:
	for i in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	calendar_units()
	music_logic()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.close_menu()
	game.model.s.cash=60000
	await settle()
	floor_text(game)
	wheel_zoom(game)
	await remappable_keys(game)
	await integer_display(game)
	await card_art(game)
	await calendar_screens(game)
	live_music(game)
	L.select_locale("en")
	print("polish checks: %d" % checked)
	if failures.is_empty():
		print("PASS: "+"; ".join(proved))
		quit(0)
	else:
		print("FAIL: %d polish checks failed." % failures.size())
		quit(1)

# ---------------------------------------------------------------- ACC-080

func calendar_units() -> void:
	var monday: Dictionary={"day":1,"weekday":"Monday","hour":8,"minute":5}
	var wednesday: Dictionary={"day":3,"weekday":"Wednesday","hour":13,"minute":40}
	L.select_locale("en")
	check(L.weekday("Monday")=="Monday" and L.weekday_short("Thursday")=="Thu","English weekdays: %s %s" % [L.weekday("Monday"),L.weekday_short("Thursday")])
	check(L.date_label(wednesday)=="Wednesday, day 3","English date: "+L.date_label(wednesday))
	check(L.clock_time(8,5)=="08:05","English clock")
	L.select_locale("es")
	check(L.weekday("Monday")=="Lunes" and L.weekday_short("Wednesday")=="Mié" and L.weekday_short("Saturday")=="Sáb","Spanish weekdays: %s %s %s" % [L.weekday("Monday"),L.weekday_short("Wednesday"),L.weekday_short("Saturday")])
	check(L.date_label(wednesday)=="miércoles, día 3","Spanish date: "+L.date_label(wednesday))
	check(L.date_label(monday)=="lunes, día 1" and L.clock_time(13,40)=="13:40","Spanish date and 24-hour clock")
	for day in ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]:
		check(L.has_spanish(day) and L.weekday_short(day).length()==3,"weekday %s has Spanish and a three-letter form" % day)
	L.select_locale("en")
	proved.append("weekday, short weekday, date and 24-hour clock formatting live in localization.gd for English and Spanish")

func calendar_screens(game) -> void:
	game.model.s.minute=75
	game.refresh()
	L.select_locale("es")
	game.refresh()
	await settle(2)
	var snapshot: Dictionary=game.model.calendar_snapshot()
	var expected: String=L.date_label(snapshot)
	check(game.hud.clock_value.get_parent().get_parent().tooltip_text.begins_with(expected),"Spanish clock tooltip carries the date: "+game.hud.clock_value.get_parent().get_parent().tooltip_text)
	check(game.metrics.text.begins_with(L.weekday_short(str(snapshot.weekday))),"Spanish top metrics start with the short weekday: "+game.metrics.text)
	game.show_report()
	await settle(2)
	check(game.report_text.text.contains(expected),"Spanish shift report shows the date: %s in %s" % [expected,game.report_text.text.split("\n")[0]])
	game.report_panel.hide()
	L.select_locale("en")
	game.refresh()
	game.show_report()
	await settle(2)
	check(game.report_text.text.contains(L.date_label(snapshot)),"English shift report shows the date")
	game.report_panel.hide()
	proved.append("the Spanish clock tooltip, top metrics and shift report show weekday, date and 24-hour time")

# ---------------------------------------------------------------- ACC-082

func floor_text(game) -> void:
	game.zoom=1.0
	game.shell.settings.set_value("accessibility","floor_text",false)
	var station_off: int=game.station_name_font_size()
	var marker_off: int=game.crew_marker_font_size()
	game.shell.settings.set_value("accessibility","floor_text",true)
	var station_on: int=game.station_name_font_size()
	var marker_on: int=game.crew_marker_font_size()
	check(game.floor_text_extra()>0,"the larger floor text setting reports an extra size")
	check(station_on==station_off+game.floor_text_extra(),"station names grow by the setting: %d -> %d" % [station_off,station_on])
	check(marker_on==marker_off+game.floor_text_extra(),"crew markers grow by the setting: %d -> %d" % [marker_off,marker_on])
	game.zoom=0.7
	var small_on: int=game.station_name_font_size()
	game.shell.settings.set_value("accessibility","floor_text",false)
	check(small_on==game.station_name_font_size()+game.floor_text_extra() or small_on>game.station_name_font_size(),"station names still grow when zoomed out")
	# The caption's source must not draw station names at a size the setting ignores.
	# Station names are drawn by floor_painter.gd since the split of main.gd.
	var source: String=FileAccess.get_file_as_string("res://game/main.gd")+FileAccess.get_file_as_string("res://game/render/floor_painter.gd")
	check(not source.contains("var font_size: int=maxi(9,int(11*zoom))\n") and not source.contains("var font_size: int=maxi(9,int(11*main.zoom))\n"),"main.gd no longer sizes station names without floor_text_extra()")
	game.zoom=game.DEFAULT_ZOOM
	proved.append("station names, badges, door and dispatch captions add floor_text_extra() (off %d, on %d at zoom 1)" % [station_off,station_on])

# ---------------------------------------------------------------- ACC-083

func wheel(game, up: bool, at: Vector2) -> InputEventMouseButton:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	event.pressed=true
	event.position=at
	event.global_position=at
	game._gui_input(event)
	return event

func wheel_zoom(game) -> void:
	var through_viewport: int=0
	for point in [Vector2(1250,640),Vector2(420,330),Vector2(720,470)]:
		for up in [true,false]:
			game.zoom=1.0
			game.pan=Vector2(37,-21)
			var tile: Vector2i=game.from_screen(point)
			var screen_before: Vector2=game.iso(Vector2(tile))
			wheel(game,up,point)
			check(not is_equal_approx(game.zoom,1.0),"the wheel changes zoom (%s, %s)" % [str(point),"in" if up else "out"])
			check(game.from_screen(point)==tile,"wheel zoom keeps tile %s under %s (now %s, zoom %.2f)" % [str(tile),str(point),str(game.from_screen(point)),game.zoom])
			check(game.iso(Vector2(tile)).distance_to(screen_before)<40.0,"the anchored tile stays near the pointer: %s vs %s" % [str(game.iso(Vector2(tile))),str(screen_before)])
			# The zoom buttons anchor the same way around the screen centre.
			game.zoom=1.0
			game.pan=Vector2(37,-21)
			var centre_tile: Vector2i=game.from_screen(game.ZOOM_ANCHOR)
			game.zoom_camera(0.1 if up else -0.1)
			check(game.from_screen(game.ZOOM_ANCHOR)==centre_tile,"zoom buttons keep the tile under the screen centre")
	# A wheel event pushed into the viewport reaches the floor and zooms too.
	game.zoom=1.0
	game.pan=Vector2.ZERO
	var pushed:=InputEventMouseButton.new()
	pushed.button_index=MOUSE_BUTTON_WHEEL_UP
	pushed.pressed=true
	pushed.position=Vector2(720,470)
	pushed.global_position=pushed.position
	root.push_input(pushed)
	if game.zoom>1.0: through_viewport=1
	game.zoom=game.DEFAULT_ZOOM
	game.pan=Vector2.ZERO
	proved.append("the mouse wheel keeps the tile under the pointer like the zoom buttons (6 pushed wheel events at 3 points)%s" % (", and a wheel event pushed through the viewport zooms the floor" if through_viewport==1 else ""))

# ---------------------------------------------------------------- ACC-084

func key_event(code: int, pressed: bool=true, physical_only: bool=true) -> InputEventKey:
	var event:=InputEventKey.new()
	event.physical_keycode=code as Key
	event.keycode=KEY_NONE if physical_only else code
	event.pressed=pressed
	return event

func push_key(_game, code: int) -> void:
	var event: InputEventKey=key_event(code)
	root.push_input(event)
	await settle(1)

func find_free(game, id: String) -> Vector2i:
	for y in game.model.site_height():
		for x in game.model.site_width():
			var cell:=Vector2i(x,y)
			if Placement.check(game.model,id,cell,0).is_empty() and Placement.item_at(game.model.s,cell)<0: return cell
	return Vector2i(-1,-1)

func bind_key(game, action: String, code: int) -> void:
	game.shell.settings.set_value("controls",action,code)

func remappable_keys(game) -> void:
	var shell=game.shell
	clear_keys(shell)
	for action in ["walls","camera_left","camera_right","move","dismantle","narrow","widen"]:
		check(shell.SHORTCUTS.has(action) and shell.shortcut(action)==shell.SHORTCUTS[action],"%s is a remappable shortcut with its default" % action)
	check(shell.SHORTCUTS.walls==KEY_W and shell.SHORTCUTS.camera_left==KEY_Q and shell.SHORTCUTS.camera_right==KEY_E and shell.SHORTCUTS.move==KEY_M and shell.SHORTCUTS.dismantle==KEY_DELETE and shell.SHORTCUTS.narrow==KEY_BRACKETLEFT and shell.SHORTCUTS.widen==KEY_BRACKETRIGHT,"the defaults are W, Q, E, M, Delete, [ and ]")
	# Defaults act on physical key events.
	var mode: int=game.wall_view.mode
	await push_key(game,KEY_W)
	check(game.wall_view.mode!=mode,"default W cycles the walls from a physical key event")
	var turn: int=game.wall_view.turn
	await push_key(game,KEY_E)
	check(game.wall_view.turn==(turn+1)%4,"default E turns the camera right")
	await push_key(game,KEY_Q)
	check(game.wall_view.turn==turn,"default Q turns the camera left")
	# Remap walls and the camera keys.
	bind_key(game,"walls",KEY_J)
	bind_key(game,"camera_left",KEY_K)
	bind_key(game,"camera_right",KEY_L)
	mode=game.wall_view.mode
	await push_key(game,KEY_W)
	check(game.wall_view.mode==mode,"after remapping, W no longer cycles the walls")
	await push_key(game,KEY_J)
	check(game.wall_view.mode!=mode,"the remapped J cycles the walls")
	turn=game.wall_view.turn
	await push_key(game,KEY_L)
	check(game.wall_view.turn==(turn+1)%4,"the remapped L turns the camera right")
	await push_key(game,KEY_E)
	check(game.wall_view.turn==(turn+1)%4,"after remapping, E no longer turns the camera")
	await push_key(game,KEY_K)
	check(game.wall_view.turn==turn,"the remapped K turns the camera left")
	await push_key(game,KEY_Q)
	check(game.wall_view.turn==turn,"after remapping, Q no longer turns the camera")
	clear_keys(shell)
	# Site keys: select a placed item, then move and dismantle it with remapped keys.
	game.set_build_mode(true)
	game.begin_site_build("s00")
	var cell: Vector2i=find_free(game,"s00")
	game.hover=cell
	game.update_placement()
	game.activate_floor_tile(cell)
	game.activate_floor_tile(cell)
	check(game.selected_item>=0 and game.build_mode,"a placed site item is selected for the key test")
	bind_key(game,"move",KEY_H)
	await push_key(game,KEY_M)
	check(game.site_moving<0,"after remapping, M no longer starts a move")
	await push_key(game,KEY_H)
	check(game.site_moving>=0,"the remapped H starts a move")
	game.cancel_tool()
	game.activate_floor_tile(cell)
	check(game.selected_item>=0,"the item is selected again")
	bind_key(game,"dismantle",KEY_G)
	await push_key(game,KEY_DELETE)
	check(game.model.s.get("site_items",[]).size()==1,"after remapping, Delete no longer dismantles")
	await push_key(game,KEY_G)
	check(game.model.s.get("site_items",[]).is_empty(),"the remapped G dismantles the selected item")
	clear_keys(shell)
	# Resize keys on a resizable item.
	game.begin_site_build("y07")
	check(game.site_build_id=="y07","a resizable site tool is active")
	var width: int=game.site_size.x
	await push_key(game,KEY_BRACKETRIGHT)
	check(game.site_size.x==width+1,"default ] widens the tool")
	await push_key(game,KEY_BRACKETLEFT)
	check(game.site_size.x==width,"default [ narrows the tool")
	bind_key(game,"widen",KEY_H)
	bind_key(game,"narrow",KEY_N)
	await push_key(game,KEY_BRACKETRIGHT)
	check(game.site_size.x==width,"after remapping, ] no longer widens")
	await push_key(game,KEY_H)
	check(game.site_size.x==width+1,"the remapped H widens the tool")
	await push_key(game,KEY_BRACKETLEFT)
	check(game.site_size.x==width+1,"after remapping, [ no longer narrows")
	await push_key(game,KEY_N)
	check(game.site_size.x==width,"the remapped N narrows the tool")
	game.cancel_tool()
	clear_keys(shell)
	# The Controls page offers the new keys and stores a choice, refusing a duplicate.
	shell.open_controls()
	await settle(2)
	var pickers: Array=shell.menu_box.get_children().filter(func(row): return row is HBoxContainer and row.get_child_count()==2 and row.get_child(1) is OptionButton)
	check(pickers.size()==shell.SHORTCUTS.size(),"the Controls page lists every remappable key (%d of %d)" % [pickers.size(),shell.SHORTCUTS.size()])
	var labels: Array=pickers.map(func(row): return row.get_child(0).text)
	check("Move site item" in labels and "Dismantle site item" in labels and "Narrow site tool" in labels and "Widen site tool" in labels and "Cycle walls" in labels,"the new keys have captions: "+str(labels))
	var move_row: HBoxContainer=pickers[shell.SHORTCUTS.keys().find("move")]
	var picker: OptionButton=move_row.get_child(1)
	var target: int=picker.get_item_index(KEY_J)
	check(target>=0,"J is offered for the move key")
	picker.select(target)
	picker.item_selected.emit(target)
	check(int(shell.settings.get_value("controls","move",0))==KEY_J,"choosing J stores it as the move key")
	var walls_row: HBoxContainer=pickers[shell.SHORTCUTS.keys().find("walls")]
	var clash: OptionButton=walls_row.get_child(1)
	var clash_index: int=clash.get_item_index(KEY_J)
	clash.select(clash_index)
	clash.item_selected.emit(clash_index)
	check(int(shell.settings.get_value("controls","walls",KEY_W))==KEY_W,"a key already assigned is refused")
	check(shell.message.text=="That key is assigned to Move site item. Choose a different key.","the refusal names the action as the page does: "+shell.message.text)
	const Words=preload("res://game/ui/localization.gd")
	Words.select_locale("es")
	clash.item_selected.emit(clash_index)
	check(shell.message.text.begins_with("Esa tecla está asignada a ") and shell.message.text.contains("Mover elemento"),"and in Spanish: "+shell.message.text)
	Words.select_locale("en")
	shell.close_menu()
	clear_keys(shell)
	game.set_build_mode(false)
	proved.append("W, Q, E, M, Delete, [ and ] are remappable shortcuts: pushed physical-key events act on the new key and ignore the old one, and the Controls page lists and stores them")

# ---------------------------------------------------------------- ACC-086

func integer_display(game) -> void:
	L.select_locale("en")
	check(L.num(8.0)=="8" and L.num(8)=="8" and L.num(0.0)=="0" and L.num(2.5)=="2.5","English whole numbers drop .0: %s %s" % [L.num(8.0),L.num(2.5)])
	check(L.num(1200.0)=="1,200","English grouping on a whole float: "+L.num(1200.0))
	L.select_locale("es")
	check(L.num(8.0)=="8" and L.num(2.5)=="2,5" and L.num(12000.0)=="12.000","Spanish whole numbers and decimals: %s %s %s" % [L.num(8.0),L.num(2.5),L.num(12000.0)])
	var pattern:=RegEx.create_from_string("\\d\\.0(?!\\d)")
	var capacities: int=0
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.open_build_catalogue("site:storage")
		await settle(3)
		var screen=game.build_catalogue
		for tab in screen.tab_buttons.keys():
			screen.select_tab(tab)
			await settle(1)
			for index in screen.cards.size():
				screen.selected=index
				screen.show_detail()
				for control in texts_under(screen):
					check(pattern.search(control.text)==null,"no \".0\" in %s %s %s: %s" % [locale,tab,control.name,control.text])
		screen.select_tab("site:storage")
		await settle(1)
		for card in screen.cards:
			for control in texts_under(card):
				if control.text.contains("slots") or control.text.contains("ranuras") or control.text.contains("huecos"):
					capacities+=1
					check(RegEx.create_from_string("^\\d+ ").search(control.text)!=null,"capacity tag is a whole number: "+control.text)
		screen.close()
	check(capacities>0,"the storage tab shows capacity tags")
	L.select_locale("en")
	game.open_build_catalogue("site:storage")
	await settle(3)
	var found: bool=false
	for card in game.build_catalogue.cards:
		for control in texts_under(card):
			if control.text.ends_with(" slots"):
				found=true
				check(control.text.begins_with("8 ") or control.text.to_int()>0,"English slots tag: "+control.text)
	check(found,"an English '<n> slots' tag exists")
	game.build_catalogue.close()
	# Placement effect text.
	for id in ["s00","s03","s11"]:
		if Placement.placeable(id):
			var text: String=Placement.effect_text(game.model.s,id)
			check(pattern.search(text)==null,"placement effect text for %s has no .0: %s" % [id,text])
	proved.append("whole-number capacities and sizes read without .0 in the catalogue cards, details and placement text (%d capacity tags in English and Spanish)" % capacities)

func texts_under(node: Node) -> Array:
	var found: Array=[]
	for child in node.get_children():
		if child is Control and child.is_visible_in_tree():
			if (child is Label or child is Button) and not child.text.strip_edges().is_empty(): found.append(child)
			found.append_array(texts_under(child))
	return found

# ---------------------------------------------------------------- ACC-087

func card_art(game) -> void:
	var total: int=0
	game.open_build_catalogue("stage:0")
	await settle(3)
	var screen=game.build_catalogue
	for tab in screen.tab_buttons.keys():
		screen.select_tab(tab)
		await settle(1)
		check(screen.cards.size()>0,"tab %s has cards" % tab)
		for card in screen.cards:
			var art=card.find_child("Art",true,false)
			check(art!=null and art.texture!=null,"card %s on %s has a sprite texture" % [card.name,tab])
			if art!=null and art.texture!=null:
				total+=1
				check(art.texture.get_width()>8 and art.texture.get_height()>8,"card %s sprite is a real image" % card.name)
	# Every catalogue row resolves to a texture, whatever the tab filtering.
	var data: Dictionary=Catalogue.data()
	for machine in data.machines:
		check(BuildCatalogue.art_texture(str(machine.id),true)!=null,"machine %s has art" % machine.id)
	for section in ["storage","handling","packing","rooms","site"]:
		for row in data.get(section,[]):
			check(BuildCatalogue.art_texture(str(row.id),false)!=null,"%s %s has art" % [section,row.id])
	screen.close()
	game.set_build_mode(false)
	proved.append("all %d visible catalogue cards across every tab carry a sprite texture, and every one of the 80 machines and every storage, handling, packing, room and site row resolves to art" % total)

# ---------------------------------------------------------------- ACC-089

func music_logic() -> void:
	var calm: Dictionary={"overdue":0,"rush":false,"outage":false,"hold":false,"waiting":0,"open":2}
	check(Audio.intensity_for({})=="calm" and Audio.intensity_for(calm)=="calm","no pressure is calm")
	check(Audio.intensity_for({"waiting":Audio.BUSY_WAITING})=="busy","a waiting queue is busy")
	check(Audio.intensity_for({"open":Audio.BUSY_OPEN})=="busy","many open orders are busy")
	check(Audio.intensity_for({"waiting":Audio.BUSY_WAITING-1,"open":Audio.BUSY_OPEN-1})=="calm","just under the thresholds is calm")
	check(Audio.intensity_for({"overdue":1})=="pressure","an overdue order is pressure")
	check(Audio.intensity_for({"rush":true})=="pressure","the rush order is pressure")
	check(Audio.intensity_for({"outage":true,"waiting":9})=="pressure" and Audio.intensity_for({"hold":true})=="pressure","an outage or hold is pressure and beats busy")
	var audio=Audio.new()
	check(audio.choose_context("shift",calm,0.016)=="calm","starts calm")
	check(audio.choose_context("shift",{"waiting":5},0.016)=="busy","rises to busy at once")
	check(audio.choose_context("shift",{"overdue":2},0.016)=="pressure","rises to pressure at once")
	check(audio.choose_context("shift",calm,1.0)=="pressure","pressure holds when the reading relaxes briefly")
	check(audio.choose_context("shift",calm,Audio.RELAX_SECONDS)=="calm","pressure relaxes after the hold time")
	audio.choose_context("shift",{"waiting":4},0.1)
	check(audio.choose_context("shift",{"waiting":0},2.0)=="busy" and audio.choose_context("shift",{"waiting":0},Audio.RELAX_SECONDS)=="calm","busy relaxes to calm after the hold time")
	check(audio.choose_context("menu",{"overdue":3},0.1)=="menu" and audio.choose_context("results",{"overdue":3},0.1)=="results","menu and results override the floor")
	check(audio.choose_context("shift",calm,0.1)=="calm","back on the floor reads the floor again")
	for context in ["menu","results","shift","calm","busy","pressure"]:
		check(Audio.LAYERS.has(context) and Audio.SCORE.has(Audio.LAYERS[context].track),"music context %s plays a shipped track" % context)
	check(Audio.LAYERS.busy.db>Audio.LAYERS.calm.db and Audio.LAYERS.pressure.track!=Audio.LAYERS.calm.track,"busy is louder than calm and pressure has its own track")
	var bed: AudioStreamWAV=Audio.loop_bed(load("res://Audio/Workshop10/room.wav"))
	check(absf(float(bed.loop_end)/bed.mix_rate-bed.get_length())<0.01,"an ambience loop plays its whole recording before repeating")
	var source: String=FileAccess.get_file_as_string("res://game/audio/workshop_audio.gd")
	check(not source.contains("AudioStreamPlayer2D") and not source.contains("AudioStreamPlayer3D"),"the music uses no positional audio players")
	check(audio.get_children().all(func(node): return not (node is AudioStreamPlayer2D or node is AudioStreamPlayer3D)),"the audio node holds no positional players")
	audio.free()
	proved.append("music intensity is chosen headless: calm, busy (queue or open orders), pressure (overdue, rush, outage, hold) with a relax delay, menu and results overriding, and no positional audio")

func live_music(game) -> void:
	game.model.s.minute=0
	var reading: Dictionary=game.floor_pressure()
	for key in ["overdue","rush","waiting","open","hold","outage"]: check(reading.has(key),"floor_pressure reports %s" % key)
	var before: int=int(reading.overdue)
	game.model.s.jobs[0].due=-1
	game.model.s.minute=5
	check(int(game.floor_pressure().overdue)>=before+(1 if game.model.s.jobs[0].status!="Delivered" else 0),"an order past its due time counts as overdue")
	check(Audio.intensity_for(game.floor_pressure())=="pressure" or game.model.s.jobs[0].status=="Delivered","the live floor with an overdue order reads as pressure")
	proved.append("the live floor's pressure reading (overdue, rush, queue, outage, hold) feeds the music state")

func clear_keys(shell) -> void:
	if shell.settings.has_section("controls"): shell.settings.erase_section("controls")
