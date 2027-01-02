extends "res://tests/test_case.gd"
## UI restyle (ACC-012): toybox theme, floor HUD, wall modes and cutaway geometry, camera rotation,
## build catalogue screen and placement, keyboard focus order and 800 × 600 text-scale layout.

const UiTheme=preload("res://game/ui/ui_theme.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Templates=preload("res://game/sim/planner_equipment_templates.gd")

class StubModel:
	var s: Dictionary={"site":{"rooms":[{"name":"QC lab","bounds":[2,2,4,3]}]}}
	func site_width() -> int: return 10
	func site_height() -> int: return 8
	func floor_has(cell: Vector2i) -> bool: return cell.x>=0 and cell.y>=0 and cell.x<10 and cell.y<8
	func receiving_cell() -> Vector2i: return Vector2i(0,4)
	func dispatch_cell() -> Vector2i: return Vector2i(9,5)

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	theme_checks(game)
	await wall_mode_checks(game)
	geometry_checks()
	rotation_checks(game)
	await catalogue_checks(game)
	await focus_checks(game)
	await heading_checks(game)
	await small_window_checks(game)
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: toybox theme and fonts, floor HUD, wall Up/Cutaway/Down with cutaway geometry and auto-drop, 90° camera turns, build catalogue placement, focus order and 800×600 text scaling.")
		quit(0)
	else:
		print("FAIL: %d restyle checks failed." % failures.size())
		quit(1)

## Every sign in the texts of the game has a shape in the fonts we ship: in a browser a missing one is an empty box.
func signs(folder: String) -> void:
	var comment:=RegEx.create_from_string("(?m)^\\s*#.*$")
	var unusual:=RegEx.create_from_string("[^\\x{00}-\\x{7E}\\x{7F}\\x{202F}\\x{66B}\\x{66C}\\x{FEFF}\\x{FFFF}]") # the last ones are only looked for, never shown
	for name in DirAccess.get_files_at(folder):
		if not name.get_extension() in ["gd","json"]: continue
		var text: String=FileAccess.get_file_as_string(folder.path_join(name))
		if name.ends_with(".gd"): text=comment.sub(text,"",true)
		var missing:={}
		for found in unusual.search_all(text): if not UiTheme.body_font().has_char(found.get_string().unicode_at(0)): missing[found.get_string()]=true
		check(missing.is_empty(),"our fonts have the signs of %s: %s" % [name,missing.keys()])
	for name in DirAccess.get_directories_at(folder): signs(folder.path_join(name))

func theme_checks(game) -> void:
	check(UiTheme.fonts_bundled(),"Baloo 2 and Nunito load from Art/Fonts")
	for path in ["res://Art/Fonts/Baloo2-OFL.txt","res://Art/Fonts/Nunito-OFL.txt"]:
		check(FileAccess.get_file_as_string(path).contains("SIL Open Font License"),"font licence bundled: "+path)
	for letter in "ñáéíóúü¿¡×·…":
		check(UiTheme.body_font().has_char(letter.unicode_at(0)) and UiTheme.heading_font().has_char(letter.unicode_at(0)),"fonts cover Spanish pilot glyph "+letter)
	for face in [UiTheme.body_font(),UiTheme.strong_font(),UiTheme.heading_font()]:
		var plain: FontVariation=face.duplicate()
		plain.fallbacks=[ThemeDB.fallback_font]
		for size in [12,16,19,24,33]: check(is_equal_approx(face.get_height(size),plain.get_height(size)),"the signs leave every line as tall as it was, at %d" % size)
	signs("res://game")
	signs("res://Training")
	check(game.theme!=null and game.theme.default_font==UiTheme.body_font(),"main applies the shared theme")
	var normal: StyleBoxFlat=game.theme.get_stylebox("normal","Button")
	check(normal.border_width_left==2 and normal.border_color==UiTheme.INK and normal.bg_color==UiTheme.CREAM,"buttons use cream faces with 2 px ink outlines at rest")
	check(game.theme.get_stylebox("hover","Button").border_width_left==UiTheme.OUTLINE,"hover thickens the outline to 3 px")
	check(normal.shadow_offset==Vector2(2,2) and normal.shadow_color==UiTheme.INK,"buttons cast a hard ink shadow")
	var focus: StyleBoxFlat=game.theme.get_stylebox("focus","Button")
	check(focus.border_width_left>=4 and focus.expand_margin_left>=4 and not focus.draw_center,"focus outline is thick and drawn outside the control")
	var panel: StyleBoxFlat=game.business_panel.get_theme_stylebox("panel")
	check(panel.bg_color.get_luminance()>0.8 and panel.border_color==UiTheme.INK,"operations desk uses a light toybox surface")
	check(game.business_text.get_theme_color("font_color").get_luminance()<0.2,"panel text is dark ink on the light surface")
	check(game.play_button.theme_type_variation=="AccentButton","Run is the tangerine accent")
	for control in (game.hud.rail+game.hud.overlay_chips+game.hud.wall_buttons+game.hud.camera_buttons+[game.play_button,game.mode_button,game.crew_toggle,game.orders_toggle]).filter(func(node): return node.is_visible_in_tree()):
		check(control.size.y>=UiTheme.TARGET and control.size.x>=UiTheme.TARGET-4,"touch target 44 px+: %s %s" % [control.name,control.size])
	for state in UiTheme.STATES:
		check(not str(UiTheme.STATES[state].word).is_empty(),"state %s has a word" % state)
	var shapes: Dictionary={}
	for state in UiTheme.STATES: shapes[UiTheme.STATES[state].shape]=true
	check(shapes.size()==UiTheme.STATES.size(),"each crew state has its own marker shape, not just a colour")
	game.refresh()
	for avatar in game.hud.avatars:
		if not avatar.visible: continue
		var worker: Dictionary=game.model.s.workers[avatar.get_meta("worker")]
		check(avatar.tooltip_text.begins_with(worker.name) and avatar.tooltip_text.contains(UiTheme.STATES[avatar.state].word.to_lower()),"crew avatar names the person and their state in words")
	# Tooltip proof on the visible rail (the legacy floor cursor button is always hidden now).
	check(not game.floor_cursor_button.is_visible_in_tree(),"the legacy floor cursor button is hidden")
	for button in game.hud.rail+game.hud.camera_buttons:
		check(button.is_visible_in_tree() and not button.get_tooltip(button.size*0.5).strip_edges().is_empty(),"visible HUD button %s has a tooltip" % button.name)
	check(game.hud.avatars.filter(func(avatar): return avatar.visible).size()==game.model.s.workers.filter(func(worker): return not worker.has("departed")).size(),"crew bar shows everyone on the roster")

func wall_mode_checks(game) -> void:
	check(game.wall_view.mode==WallView.CUTAWAY,"cutaway is the default wall mode")
	check(game.hud.wall_buttons[WallView.CUTAWAY].button_pressed and game.hud.wall_buttons[WallView.CUTAWAY].text.begins_with("•"),"cutaway radio is marked selected by state and text")
	game.cycle_walls()
	check(game.wall_view.mode==WallView.DOWN and game.hud.wall_buttons[WallView.DOWN].button_pressed,"walls cycle to Down")
	game.cycle_walls()
	check(game.wall_view.mode==WallView.UP,"walls cycle to Up")
	game.cycle_walls()
	check(game.wall_view.mode==WallView.CUTAWAY,"walls cycle back to Cutaway")
	game.hud.wall_buttons[WallView.UP].pressed.emit()
	check(game.wall_view.mode==WallView.UP and game.status.text.begins_with("Walls up:"),"wall radio sets the mode and announces it")
	game.set_wall_mode(WallView.CUTAWAY)
	var focused=root.gui_get_focus_owner()
	if focused!=null: focused.release_focus()
	await settle(1)
	await key(KEY_W)
	check(game.wall_view.mode==WallView.DOWN,"W cycles walls")
	await key(KEY_W)
	check(game.wall_view.mode==WallView.UP,"W cycles on to Up")
	await key(KEY_TAB)
	check(game.wall_view.mode==WallView.UP and root.gui_get_focus_owner()!=null,"Tab keeps its keyboard-focus role instead of changing walls")
	game.play_button.grab_focus()
	await settle(1)
	await key(KEY_TAB)
	check(game.wall_view.mode==WallView.UP and root.gui_get_focus_owner()!=game.play_button and root.gui_get_focus_owner()!=null,"Tab moves focus from a focused control")
	root.gui_get_focus_owner().release_focus()
	game.set_wall_mode(WallView.CUTAWAY)
	game.hud.lens_menu.id_pressed.emit(101)
	check(game.wall_view.mode==WallView.DOWN,"Lenses > Walls cycles the mode")
	game.set_wall_mode(WallView.CUTAWAY)

func key(code: Key) -> void:
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event)
		await settle(1)

func geometry_checks() -> void:
	var view=WallView.new()
	var model=StubModel.new()
	var walls: Array=view.segments(model)
	var building: Array=walls.filter(func(wall): return wall.kind=="building")
	var rooms: Array=walls.filter(func(wall): return wall.kind=="room")
	var building_length: float=0.0
	for wall in building: building_length+=wall.a.distance_to(wall.b)
	check(is_equal_approx(building_length,2*(10+8)-2),"building perimeter is walled with receiving and dispatch openings")
	var room_length: float=0.0
	for wall in rooms: room_length+=wall.a.distance_to(wall.b)
	check(is_equal_approx(room_length,2*(4+3)-1),"room is walled on four sides with one doorway")
	check(rooms.all(func(wall): return wall.name=="QC lab"),"room walls carry the room name for signage")
	for turn in 4:
		view.turn=turn
		check(view.sign_walls(walls).size()==1,"a room has one sign however its walls are split, at turn %d" % turn)
	view.turn=0
	var front: Array=walls.filter(func(wall): return view.faces_camera(wall))
	var back: Array=walls.filter(func(wall): return not view.faces_camera(wall))
	check(not front.is_empty() and not back.is_empty(),"some walls face the camera and some are back walls")
	check(front.all(func(wall): return wall.normal.x>0.5 or wall.normal.y>0.5),"at the default view, walls facing +x/+y face the camera")
	view.set_mode(WallView.CUTAWAY)
	check(front.all(func(wall): return view.wall_height(wall)==WallView.STUB_HEIGHT),"cutaway drops walls facing the camera to knee-high stubs")
	check(back.all(func(wall): return view.wall_height(wall)==WallView.FULL_HEIGHT),"cutaway keeps back walls at full height")
	check(WallView.STUB_HEIGHT>0.0 and WallView.STUB_HEIGHT<WallView.FULL_HEIGHT*0.35,"stubs are knee-high, not removed")
	view.set_mode(WallView.UP)
	check(walls.all(func(wall): return view.wall_height(wall)==WallView.FULL_HEIGHT),"walls up stand everything at full height")
	view.set_mode(WallView.DOWN)
	check(walls.all(func(wall): return view.wall_height(wall)==0.0),"walls down become floor outlines")
	view.set_mode(WallView.UP)
	var person=Vector2(3,3)
	var room_front: Array=rooms.filter(func(wall): return wall.normal==Vector2(0,1))
	var room_back: Array=rooms.filter(func(wall): return wall.normal==Vector2(0,-1))
	var dropped: Array=room_front.filter(func(wall): return view.wall_height(wall,person)==WallView.STUB_HEIGHT)
	check(dropped.size()==1 and dropped[0].a.x<=4.5 and dropped[0].b.x>=4.5,"the wall section between the camera and the selected person drops automatically")
	check(room_front.all(func(wall): return view.occludes(wall,person)==(wall in dropped)),"only wall sections that hide the person drop")
	check(room_back.all(func(wall): return view.wall_height(wall,person)==WallView.FULL_HEIGHT),"walls behind the selected person stay up")
	check(room_front.all(func(wall): return view.wall_height(wall,Vector2(8,1))==WallView.FULL_HEIGHT),"walls far from the selected person stay up")
	for turn in 4:
		view.turn=turn
		for wall in walls:
			var outward: Vector2=view.turn_vector(wall.normal)
			check(view.faces_camera(wall)==(outward.x>0.5 or outward.y>0.5),"facing follows the camera turn")
		check(walls.filter(func(wall): return view.faces_camera(wall)).size()>0,"every view has near walls to cut away")
		for y in 8:
			for x in 10:
				var cell=Vector2(x,y)
				check(view.from_view(view.to_view(cell)).is_equal_approx(cell),"view transform round-trips at turn %d" % turn)
		for direction in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			check(Vector2i(view.turn_vector(Vector2(view.cell_direction(direction))))==direction,"arrow keys follow the turned view")
	view.turn=2
	check(walls.filter(func(wall): return view.faces_camera(wall)).all(func(wall): return wall.normal.x<-0.5 or wall.normal.y<-0.5),"after a half turn the former back walls face the camera")

func rotation_checks(game):
	var centre=Vector2(game.model.site_width()-1,game.model.site_height()-1)*0.5
	var anchor: Vector2=game.iso(centre)
	for step in 4:
		game.rotate_camera(1)
		check(game.iso(centre).distance_to(anchor)<0.01,"camera turns keep the site centre in place")
		for y in game.model.site_height():
			for x in game.model.site_width():
				var cell=Vector2i(x,y)
				check(game.from_screen(game.iso(Vector2(cell)))==cell,"screen picking matches drawing at turn %d" % game.wall_view.turn)
	check(game.wall_view.turn==0,"four quarter turns return to the original view")
	game.rotate_camera(-1)
	check(game.wall_view.turn==3,"Q turns the other way")
	game.rotate_camera(1)
	var walls: Array=game.wall_view.segments(game.model)
	check(not walls.is_empty(),"the live floor builds wall segments")
	game.select_worker(0)
	check(game.wall_focus_cell()==Vector2(game.model.cell_vec(game.model.s.workers[0].cell)),"selected worker feeds the wall auto-drop")
	check(game.hud.worker_card.visible and game.hud.worker_name.text==game.model.s.workers[0].name,"worker inspector shows the selected person")
	check(game.hud.worker_energy.text.contains("%"),"energy is shown as text, not only a bar")
	game.select_worker(-1)
	check(not game.hud.worker_card.visible,"closing the inspector clears the selection")

func catalogue_checks(game) -> void:
	game.restart()
	await settle()
	# #68: the rail's Build moved to the strip; the build mode's Catalogue button opens the catalogue.
	game.mode_button.pressed.emit()
	await settle()
	game.hud.catalogue_button.pressed.emit()
	await settle()
	var screen=game.build_catalogue
	check(screen.visible and game.build_mode and not game.running,"Build tool opens the catalogue and pauses")
	check(screen.tab_buttons.size()==8+5,"eight stage tabs and five site categories")
	# ACC-3723: an unavailable button on the dark desk is duller than the paper buttons beside it, and Done and the tabs agree.
	for button in [screen.done_button,screen.tab_buttons["stage:3"]]:
		var dull: Color=button.get_theme_stylebox("disabled").bg_color
		check(dull==Color("a3937a") and dull.get_luminance()<UiTheme.SAND.get_luminance()-0.2,"%s uses the dull sand face when unavailable: %s" % [button.name,dull.to_html(false)])
	for index in 8:
		check(screen.tab_buttons.has("stage:%d" % index),"stage tab %d" % index)
	check(screen.tab=="stage:0" and screen.cards.size()==Catalogue.machines(0).size(),"first stage lists its machines")
	var offset: int=Templates.PROCESS.size()
	for card in screen.cards:
		var spec: Array=Templates.all_process()[card.get_meta("template")]
		var title: Label=card.find_child("Name",true,false)
		check(title!=null and title.text==spec[0],"card name comes from all_process(): %s" % spec[0])
		var tags: Array=card.find_child("Tags",true,false).get_children().map(func(tag): return tag.get_child(0).text)
		check(tags.has("%d × %d" % [spec[2],spec[3]]),"card shows footprint for %s" % spec[0])
		check(tags.has(Catalogue.STAGE_NAMES[int(Catalogue.machines()[card.get_meta("template")-offset].skill)]),"card shows crew skill for %s" % spec[0])
		check(tags.any(func(text): return text.begins_with("$")),"card shows cost for %s" % spec[0])
		check(not card.find_child("Does",true,false).text.is_empty(),"card shows capability for %s" % spec[0])
	screen.select_tab("stage:4")
	check(screen.cards.size()==Catalogue.machines(4).size(),"stage tabs switch the machine list")
	screen.cards[2].pressed.emit()
	var chosen_template: Array=Templates.all_process()[screen.cards[2].get_meta("template")]
	check(screen.selected==2 and screen.detail_name.text==chosen_template[0],"choosing a card fills the detail panel")
	check(screen.detail_facts.get_child_count()>=12 and screen.place_button.text.begins_with("Place · $"),"detail lists facts and a priced Place action")
	screen.select_tab("site:storage")
	check(screen.cards.size()==Catalogue.data().storage.size() and screen.place_button.text.begins_with("Place · $") and screen.planner_button.text.begins_with("Open site planner"),"site categories list catalogue rows with a priced Place action and a planner route")
	screen.select_tab("stage:0")
	screen.search.text="laser"
	screen.search.text_changed.emit("laser")
	check(not screen.cards.is_empty() and screen.entries.all(func(entry): return (entry.machine.name+entry.machine.capability).to_lower().contains("laser")),"search filters machines by name and capability")
	screen.search.text=""
	screen.search.text_changed.emit("")
	screen.filter_buttons[1].pressed.emit()
	check(screen.entries.all(func(entry): return screen.passes_filter(entry)),"Fits my floor keeps only machines that fit the site")
	screen.filter_buttons[0].pressed.emit()
	var target: int=-1
	for index in screen.cards.size():
		var row: Array=Templates.all_process()[screen.cards[index].get_meta("template")]
		if row[2]*row[3]>1 and game.model.s.cash>=screen.install_cost(row): target=index; break
	check(target>=0,"a multi-tile machine is affordable")
	screen.cards[target].pressed.emit()
	chosen_template=Templates.all_process()[screen.cards[target].get_meta("template")]
	var stations_before: int=game.model.s.stations.size()
	screen.place_button.pressed.emit()
	await settle()
	check(not screen.visible and game.build_kind==int(chosen_template[1]) and game.build_footprint==Vector2i(chosen_template[2],chosen_template[3]) and game.pending_template==chosen_template,"Place hands the template to the floor placement tool")
	var cell: Vector2i=Vector2i(-1,-1)
	for y in game.model.site_height():
		for x in game.model.site_width():
			if cell.x<0 and game.model.place(int(chosen_template[1]),Vector2i(x,y),-1,0,true,game.build_footprint).is_empty(): cell=Vector2i(x,y)
	check(cell.x>=0,"a free spot exists for %s" % chosen_template[0])
	game.activate_floor_tile(cell)
	check(game.model.s.stations.size()==stations_before+1,"placing adds the machine")
	var station: Dictionary=game.model.s.stations.back()
	check(station.get("name")==chosen_template[0] and station.get("process_minutes")==chosen_template[4] and station.footprint==[chosen_template[2],chosen_template[3]] and station.max_workpiece=={"kg":chosen_template[5],"cm":chosen_template[6]},"placed machine carries the catalogue template")
	check(game.build_kind<0 and game.pending_template.is_empty(),"placement finishes the tool")
	check(game.model.validate_state(),"state stays valid after catalogue placement")
	game.save_game(7,"Catalogue placement")
	game.restart()
	game.load_game(7)
	check(game.model.s.stations.size()==stations_before+1 and game.model.s.stations.back().get("name")==chosen_template[0],"catalogue machine survives save and load")
	check(not game.model.undo_layout().begins_with("Undo requires"),"catalogue placement can be undone")
	game.set_build_mode(false)
	check(not screen.visible,"leaving Build closes the catalogue")

func focus_checks(game) -> void:
	game.restart()
	await settle()
	game.refresh()
	await settle()
	var chain: Array=[]
	var control: Control=game.play_button
	for step in 400:
		chain.append(control)
		control=control.get_node(control.focus_next)
		if control==game.play_button: break
	check(control==game.play_button,"floor focus chain wraps back to Run")
	check(chain.all(func(item): return item.is_visible_in_tree() and item.focus_mode==Control.FOCUS_ALL),"focus chain holds only visible focusable controls")
	# #68: the lens tabs and the walls row are gone; Lenses and Walls are rail buttons.
	var order=[game.play_button,game.mode_button,game.crew_toggle,game.hud.rail[0],game.hud.camera_buttons[0],game.hud.avatars[0]]
	var last: int=-1
	for item in order:
		var at: int=chain.find(item)
		check(at>last,"focus order: %s follows the previous HUD group" % item.name)
		last=at
	for item in (game.hud.rail+game.hud.overlay_chips+game.hud.wall_buttons+game.hud.camera_buttons).filter(func(node): return node.is_visible_in_tree()):
		check(chain.has(item),"%s is reachable by keyboard" % item.name)
	game.play_button.grab_focus()
	await settle(1)
	await key(KEY_TAB)
	check(root.gui_get_focus_owner()==chain[1],"Tab follows the HUD focus chain")
	game.set_floor_drawer("orders",false)
	game.refresh()
	await settle(1)
	control=game.play_button
	chain.clear()
	for step in 400:
		chain.append(control)
		control=control.get_node(control.focus_next)
		if control==game.play_button: break
	check(chain.has(game.order_filter) and chain.find(game.order_filter)>chain.find(game.hud.overlay_chips[0]),"open order drawer joins the focus chain after the overlays")
	game.set_floor_drawer("",false)
	game.open_build_catalogue()
	await settle()
	var screen=game.build_catalogue
	check(root.gui_get_focus_owner()==screen.tab_buttons["stage:0"],"catalogue opens with focus on the current stage tab")
	var visits: Array=[]
	control=screen.tab_buttons["stage:0"]
	for step in 200:
		visits.append(control)
		control=control.find_next_valid_focus()
		if control==null or control==screen.tab_buttons["stage:0"]: break
	var first_card: int=visits.find(screen.cards[0])
	check(visits.find(screen.tab_buttons["site:site"])<visits.find(screen.filter_buttons[0]) and visits.find(screen.filter_buttons[0])<first_card and first_card<visits.find(screen.place_button),"catalogue Tab order: categories, filters, cards, Place")
	check(visits.all(func(item): return screen.is_ancestor_of(item)),"catalogue focus stays inside the catalogue")
	await key(KEY_ESCAPE)
	check(not screen.visible,"Escape closes the catalogue")
	game.set_build_mode(false)

func layout_overlaps(game, label: String):
	var logical: Vector2=game.ui.size
	var groups: Array=[game.play_button,game.speed_picker,game.mode_button,game.crew_toggle,game.orders_toggle,game.floor_tools,game.game_menu,
		game.station_toggle,game.release_rule_button,game.clearance_button,game.priorities_button,game.receiving_button,game.warehouse_button,game.shipping_button,game.safety_button,
		game.hud.overlay_box,game.hud.walls_box,game.hud.camera_box,game.hud.crew_box,game.hud.minimap,game.hud.status_box]+game.optional_toolbar+game.hud.rail+game.hud.chips
	var shown: Array=groups.filter(func(item): return item.is_visible_in_tree())
	for item in shown:
		check(Rect2(Vector2.ZERO,logical).grow(1).encloses(item.get_rect()),"%s stays on screen at %s: %s" % [item.name,label,item.get_rect()])
		check(item.size.x>=item.get_combined_minimum_size().x-0.5 and item.size.y>=item.get_combined_minimum_size().y-0.5,"%s is large enough for its text at %s" % [item.name,label])
	for a in shown.size():
		for b in range(a+1,shown.size()):
			var overlap: Rect2=shown[a].get_rect().intersection(shown[b].get_rect())
			check(overlap.get_area()<2.0,"%s and %s do not overlap at %s" % [shown[a].name,shown[b].name,label])
	return shown

func small_window_checks(game) -> void:
	game.layout_floor_toolbar()
	await settle()
	check(not game.hud.compact,"1440 × 900 uses the full HUD")
	layout_overlaps(game,"1440 × 900")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","floor_text",true)
	game.apply_floor_text(2)
	game.layout_floor_toolbar()
	game.refresh()
	await settle()
	check(game.hud.compact,"800 × 600 uses the compact HUD")
	var logical: Vector2=game.ui.size
	var scale: float=minf(800.0/1440.0,600.0/900.0)
	var shown: Array=layout_overlaps(game,"800 × 600")
	for item in shown:
		if item is Button and not item.text.is_empty():
			check(item.get_theme_font_size("font_size")*scale>=9.5,"%s \"%s\" text is at least 10 px on screen (%d)" % [item.name,item.text,item.get_theme_font_size("font_size")])
			check(item.size.y>=UiTheme.TARGET,"%s keeps a 44 px+ target" % item.name)
			var needed: Vector2=item.get_combined_minimum_size()
			check(item.size.y>=needed.y-0.5,"%s is tall enough for its scaled text" % item.name)
	for label in [game.hud.clock_value,game.hud.cash_value,game.hud.ontime_value]:
		check(label.get_theme_font_size("font_size")*scale>=12,"top bar values stay legible")
		var chip: Control=label.get_parent().get_parent()
		check(chip.size.x>=chip.get_combined_minimum_size().x-0.5,"chip fits its text")
	game.open_build_catalogue()
	await settle(4)
	var screen=game.build_catalogue
	check(screen.compact and screen.grid.columns<=3,"catalogue uses fewer, larger cards when small")
	for card in screen.cards:
		check(card.get_global_rect().position.x>=0 and card.get_global_rect().end.x<=logical.x+1,"cards fit the width at 800 × 600")
	check(screen.detail_panel.get_global_rect().end.x<=logical.x+1 and screen.detail_panel.visible,"detail panel stays on screen")
	check(screen.place_button.get_theme_font_size("font_size")*scale>=10,"catalogue text scales up")
	screen.close()
	game.set_build_mode(false)
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.apply_floor_text(0)
	root.size=Vector2i(1440,900)
	await settle()

## ACC-3726, ACC-3727 and ACC-3728: one heading, one menu page look, and an open tab that does not look disabled.
func heading_checks(game) -> void:
	game.open_save_panel(true)
	check(game.save_title.theme_type_variation=="RibbonLabel" and game.save_title.text=="Save game","Save carries the ribbon title")
	game.open_save_panel(false)
	check(game.save_title.text=="Load game","Load carries the ribbon title")
	game.save_panel.hide()
	check(game.product_panel.find_child("ProductTitle",true,false).theme_type_variation=="RibbonLabel","Products carries the ribbon title")
	game.shell.open_credits()
	await settle(6)
	var fill: Color=game.shell.shell_panel.get_theme_stylebox("panel").bg_color
	check(game.shell.menu_scroll.size.y<=game.shell.menu_box.get_combined_minimum_size().y+12.0,"a short menu page ends after its last row")
	check(not game.shell.message.visible,"an empty note takes no line under the page")
	game.shell.refuse("Not now.")
	await settle()
	check(game.shell.message.visible,"a note written later shows")
	for page in ["open_settings","open_controls"]:
		game.shell.call(page)
		await settle(6)
		check(game.shell.shell_panel.get_theme_stylebox("panel").bg_color==fill and game.shell.heading.theme_type_variation=="RibbonLabel","%s uses the same page and bar as the other menus" % page)
		check(root.get_visible_rect().encloses(game.shell.shell_panel.get_global_rect()),"%s stays on the screen" % page)
	game.shell.hide()
	game.shell.screen=""
	game.operations_desk.safety_management.open(1)
	await settle()
	var open: Array=game.report_links.get_children().filter(func(link): return link is Button and link.text.begins_with("● "))
	check(open.size()==1 and open[0].button_pressed and not open[0].disabled,"the open safety tab is sunk, not greyed out")
	game.report_panel.hide()
