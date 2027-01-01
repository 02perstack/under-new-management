extends RefCounted
const ActionSearch=preload("res://game/ui/action_search.gd")
const Batched=preload("res://game/render/batched.gd")

## Camera, view settings and floor input: iso projection, zoom/rotate/pan, wall modes, overlays,
## the keyboard/controller floor cursor and mouse/key input handlers forwarded from main.
## Split out of main.gd as a pure refactor: `main` is the floor scene (main.gd); every
## main.gd member is reached through it. Callers outside keep using main.gd, which forwards.

const WallView = preload("res://game/ui/wall_view.gd")
const SitePlacement = preload("res://game/sim/site_placement.gd")
const SmallFloor=preload("res://game/ui/small_floor_ui.gd")
const UsedParts = preload("res://game/ui/used_parts.gd")
const Builder = preload("res://game/ui/builder_actions.gd")
const IdleDuties = preload("res://game/sim/idle_duties.gd")
const RoomAbilities = preload("res://game/sim/room_abilities.gd")
const FLOOR_VIEWS=["Floor","Flow","Capacity","Quality","Logistics","Services"]
const DEFAULT_ZOOM = 1.25
const RealArt=preload("res://game/render/real_art.gd")
const MAX_ZOOM = 1.5
const REAL_MAX_ZOOM = 3.0 # the realistic pictures are four times as fine
const VIEW_SETTINGS_PATH="user://view_settings.cfg"
const L = preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Company=preload("res://game/sim/company.gd")
const GamepadInput=preload("res://game/ui/gamepad_input.gd")
const ZOOM_ANCHOR=Vector2(720,470)
const SessionPanels=preload("res://game/ui/session_panels.gd")
const Words=preload("res://game/ui/device_words.gd")

var main
## PX-035: the tile last picked and which of its stacked objects is active (cycled by clicking again or C).
var pick_cell: Vector2i=Vector2i(-1,-1)
var pick_index: int=0
## The look chosen for the flat floor: the realistic pictures, or the drawn ones. It is kept while the 3D floor is shown.
var realistic: bool=false
## HF-23 drag: the machine pressed in Build mode and the tile the press started on.
var drag_station: int=-1
var drag_origin: Vector2i=Vector2i(-1,-1)
var dragging: bool=false
## #227: Ctrl held when a machine was pressed, so the drag copies it instead of moving it.
var drag_copy: bool=false
## #228: Shift cycles backwards through the stacked objects.
var pick_backwards: bool=false
const NO_CELL:=Vector2i(-9999,-9999)
## Corner where a drag to draw a room began.
var area_start: Vector2i=NO_CELL
var erasing: bool=false
## HC-24: where the left button went down on the floor; moving past PAN_SLOP grabs the view.
const PAN_SLOP=8.0
var pan_press: Vector2=Vector2.INF
var panning: bool=false


func _init(host) -> void:
	main=host


## #1305: photo mode hides the interface and stops the clock; Enter saves the floor as a picture, Escape leaves.
## Only visibility and `running` change, never the model. The caption is a label, so it is part of the picture.
const PHOTO_DIR="user://photos"
var photo_hidden: Array[Control]=[]
var photo_caption_label: Label
var photo_buttons: HBoxContainer  # a finger has no Enter and no Escape
var photo_for: Callable  # who gets the next picture in place of the photo folder (#1948)

static func photo_caption(state: Dictionary) -> String:
	var name: String=Company.name_of(state)
	var parts: Array=[name if not name.is_empty() else L.t("Unnamed company"),L.f("Shift %d",int(state.get("business",{}).get("shift",1))),L.dynamic(str(state.get("workplace",{}).get("name","")))]
	return " · ".join(parts.filter(func(part): return not part.is_empty()))

func enter_photo_mode() -> void:
	if main.shell.is_open() or photo_hidden.size()>0: return
	main.running=false
	for node in main.get_children():
		if node is Control and node.visible and node!=main.floor_backdrop and node!=main.floor_3d: photo_hidden.append(node)
	for node in photo_hidden: node.hide()
	photo_caption_label=Label.new()
	photo_caption_label.text=photo_caption(main.model.s)
	photo_caption_label.position=Vector2(24,main.size.y-40)
	main.add_child(photo_caption_label)
	if main.floor_3d.using=="touch":
		photo_buttons=HBoxContainer.new()
		photo_buttons.position=Vector2(24,24)
		var window: Vector2i=UiTheme.window_pixels(main.get_window())
		for row in [["Take the picture",take_photo],["Leave photo mode",leave_photo_mode]]:
			var button:=Button.new()
			button.text=L.t(row[0])
			button.custom_minimum_size=Vector2(180,maxf(60.0,UiTheme.on_screen(44.0,window)))  # as the walking buttons of floor_3d.gd
			button.add_theme_font_size_override("font_size",maxi(UiTheme.BODY_SIZE,UiTheme.least_text(window)))
			button.pressed.connect(row[1])
			photo_buttons.add_child(button)
		main.add_child(photo_buttons)
	main.queue_redraw()

func leave_photo_mode() -> void:
	for node in photo_hidden:
		if is_instance_valid(node): node.show()
	photo_hidden.clear()
	photo_for=Callable()
	if photo_caption_label!=null: photo_caption_label.queue_free()
	photo_caption_label=null
	if photo_buttons!=null: photo_buttons.queue_free()
	photo_buttons=null
	main.refresh()

## Writes the image to the user folder and returns the file path, or "" when there is no picture to save.
static func save_photo(image: Image, stamp: String) -> String:
	if image==null or image.is_empty(): return ""
	DirAccess.make_dir_recursive_absolute(PHOTO_DIR)
	var path: String="%s/factory_%s.png" % [PHOTO_DIR,stamp]
	return path if image.save_png(path)==OK else ""

func take_photo() -> void:
	if photo_buttons!=null: photo_buttons.hide()  # not part of the picture
	await RenderingServer.frame_post_draw
	finish_photo(main.get_viewport().get_texture().get_image())

func finish_photo(image: Image) -> void:
	if photo_hidden.is_empty(): return # photo mode was left, or the key was pressed twice, before the picture was drawn
	var receiver: Callable=photo_for
	if receiver.is_valid():
		leave_photo_mode()
		receiver.call(image)
		return
	var path: String=save_photo(image,Time.get_datetime_string_from_system().replace(":","-"))
	leave_photo_mode()
	main.set_status(L.f("Photo saved to %s",ProjectSettings.globalize_path(path)) if not path.is_empty() else L.t("The photo could not be saved."))

## V04: a point of the 1440 x 900 design on this canvas, which is wider on a phone.
func middle(point: Vector2) -> Vector2:
	return point+Vector2(main.extra_width*0.5,0)


func centre_floor(cell: Vector2i, target: Vector2=Vector2(720,490)) -> void:
	main.pan+=middle(target)-iso(Vector2(cell))
	main.queue_redraw()


func iso(cell: Vector2) -> Vector2:
	if main.wall_view.turn!=0: cell=main.wall_view.to_view(cell)
	return main.origin+main.pan+Vector2((cell.x-cell.y)*31,(cell.x+cell.y)*15.5)*main.zoom


func toggle_motion() -> void:
	main.reduced_motion=not main.reduced_motion
	save_view_settings()


func toggle_grid_contrast() -> void:
	main.strong_grid=not main.strong_grid
	save_view_settings()


## The floor a new player sees first, and the one "Restore display defaults" gives back: the realistic one where its pictures are.
static func standard_look() -> int:
	return 2 if RealArt.available() else 0


## The floor of the saved view settings. Somebody who played before the realistic floor came may have no such file, and keeps the 3D floor.
static func saved_look(settings: ConfigFile) -> int:
	if settings.get_value("view","floor_3d",true)==true: return 0
	return 2 if settings.get_value("view","real_floor",false)==true and RealArt.available() else 1


## The floor's look: 0 the 3D floor, 1 the drawn pictures, 2 the realistic ones (real_art.gd).
func floor_look() -> int:
	return 0 if main.floor_3d.wanted else 2 if realistic else 1


func set_floor_look(look: int) -> void:
	if look>0: realistic=look==2 and RealArt.available()
	main.floor_3d.set_on(look==0)
	save_view_settings()


## Called whenever the 3D floor appears or goes, however it was switched, so the two are never drawn over each other.
func show_flat(flat: bool) -> void:
	RealArt.on=realistic and flat
	if not RealArt.on and main.zoom>MAX_ZOOM: zoom_camera(0.0)


func update_view_labels() -> void:
	var menu: PopupMenu=main.game_menu.get_popup()
	menu.set_item_text(menu.get_item_index(5),"Motion: reduced" if main.reduced_motion else "Motion: smooth")
	menu.set_item_text(menu.get_item_index(6),"Grid contrast: high" if main.strong_grid else "Grid contrast: normal")
	main.queue_redraw()


func save_view_settings() -> void:
	update_view_labels()
	var settings=ConfigFile.new()
	settings.load(VIEW_SETTINGS_PATH) # the parts used last are kept there too
	settings.set_value("view","reduced_motion",main.reduced_motion)
	settings.set_value("view","strong_grid",main.strong_grid)
	settings.set_value("view","floor_3d",main.floor_3d.wanted)
	settings.set_value("view","real_floor",realistic)
	if settings.save(VIEW_SETTINGS_PATH)!=OK:
		main.set_status("View preference changed for this session. Could not save it.")


func worker_screen_position(worker: Dictionary) -> Vector2:
	# #341: a worker on an idle duty is drawn at the duty spot, not their model cell.
	var target=Vector2(main.model.cell_vec(IdleDuties.shown_cell(worker)))+side_by_side(worker,IdleDuties.shown_cell,0)
	if main.reduced_motion or not main.running or main.speed>4: return iso(target)
	var previous=Vector2(main.model.cell_vec(IdleDuties.shown_previous(worker)))+side_by_side(worker,IdleDuties.shown_previous,1)
	return iso(previous.lerp(target,clampf(main.accumulator/main.SECONDS_PER_TICK,0.0,1.0)))


## Tile -> the people drawn on it, [now, a minute ago]. Held for one redraw only, so it cannot go stale:
## without it every position scanned the whole crew twice (8 ms a frame for 50 workers in a browser).
var crowds: Array=[]

func index_crowds() -> void:
	crowds=[{},{}]
	for worker in main.model.s.workers:
		crowds[0].get_or_add(main.model.cell_vec(IdleDuties.shown_cell(worker)),[]).append(worker)
		crowds[1].get_or_add(main.model.cell_vec(IdleDuties.shown_previous(worker)),[]).append(worker)

## A tile is 2-2.5 m, so the model lets people share one; draw them side by side instead of on one spot.
## The offset runs along the screen horizontal and keeps every figure inside its tile.
func side_by_side(worker: Dictionary, drawn_at: Callable, when: int) -> Vector2:
	var here: Array=drawn_at.call(worker)
	var shared: Array=crowds[when].get(main.model.cell_vec(here),[]) if not crowds.is_empty() \
		else main.model.s.workers.filter(func(other): return drawn_at.call(other)==here)
	var count: int=shared.size()
	if count<2: return Vector2.ZERO
	var rank: int=0
	for i in count:
		if is_same(shared[i],worker): rank=i
	var spread: float=(float(rank)-float(count-1)*0.5)*minf(0.46,0.9/float(count-1))
	return Vector2(spread,-spread)


func from_screen(point: Vector2) -> Vector2i:
	var cell: Vector2=floor_point(point)
	return Vector2i(round(cell.x),round(cell.y))

## The exact (fractional) floor position under a screen point; iso() maps it back to the same point.
func floor_point(point: Vector2) -> Vector2:
	var p=(point-main.origin-main.pan)/main.zoom
	var cell:=Vector2((p.x/31+p.y/15.5)/2,(p.y/15.5-p.x/31)/2)
	return main.wall_view.from_view(cell) if main.wall_view.turn!=0 else cell


## #545: two fingers move and zoom the floor. One finger works as the mouse does, but its press waits until it is lifted,
## because it may become a drag of the floor or the first finger of a pinch.
var fingers: Dictionary={}
var pinched: bool=false
var tap: InputEventMouseButton=null

func follow_fingers(event) -> void:
	if event is InputEventScreenTouch:
		if event.pressed: fingers[event.index]=event.position
		else: fingers.erase(event.index)
		if fingers.size()>1 and not pinched:
			pinched=true
			tap=null
			pan_press=Vector2.INF
			panning=false
			if area_start!=NO_CELL: finish_area()
		elif fingers.is_empty(): pinched=false
		return
	if not fingers.has(event.index): return
	var before: Array=fingers.values()
	fingers[event.index]=event.position
	if before.size()!=2: return
	var after: Array=fingers.values()
	main.pan+=(after[0]+after[1]-before[0]-before[1])*0.5
	zoom_camera(main.zoom*(after[0].distance_to(after[1])/maxf(before[0].distance_to(before[1]),1.0)-1.0),(after[0]+after[1])*0.5)

## True when the event is a finger's and nothing is left to do with it.
func finger_mouse(event) -> bool:
	if not event is InputEventMouse or event.device!=InputEvent.DEVICE_ID_EMULATION: return false
	if pinched and not (event is InputEventMouseButton and not event.pressed): return true
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT or main.placement_tool.drawable() or not main.placement_tool.pulling.is_empty(): return false
	if event.pressed:
		tap=event
		pan_press=event.position
		return true
	var press: InputEventMouseButton=tap if not panning else null
	tap=null
	if press!=null:
		press=press.duplicate()
		press.device=0
		if main.placement_tool.shows_first(from_screen(press.position)): return false
		var cash: float=main.model.s.cash
		_gui_input(press)
		if main.model.s.cash!=cash: main.placement_tool.shown_at=NO_CELL  # a tool that stays in hand starts again
	return false

func _gui_input(event) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		follow_fingers(event)
		return
	if finger_mouse(event): return
	if event is InputEventMouseMotion:
		if area_start!=NO_CELL: drag_area(from_screen(event.position))
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT: main.placement_tool.pull_to(from_screen(event.position))
		var held_left: bool=event.button_mask&MOUSE_BUTTON_MASK_LEFT and pan_press!=Vector2.INF
		if held_left and not panning and event.position.distance_to(pan_press)>PAN_SLOP:
			panning=true
			main.pan+=event.position-pan_press-event.relative
		if event.button_mask&MOUSE_BUTTON_MASK_MIDDLE or (held_left and panning):
			main.pan+=event.relative
			main.queue_redraw()
			return
	if event is InputEventMouseMotion and not main.keyboard_floor and event.device!=InputEvent.DEVICE_ID_EMULATION:
		var tile=from_screen(event.position)
		if drag_station>=0 and not dragging and tile!=drag_origin and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			start_drag()
		if area_start==NO_CELL and tile!=main.hover:
			main.hover=tile
			main.placement_tool.update_placement()
	if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and area_start!=NO_CELL: finish_area()
	if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		pan_press=Vector2.INF
		panning=false
		if area_start!=NO_CELL: finish_area()
		main.placement_tool.pulling.erase("press")
		finish_drag(from_screen(event.position))
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: zoom_camera(0.1,event.position)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN: zoom_camera(-0.1,event.position)
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			if main.placement_tool.drawable(): start_area(from_screen(event.position),true)
			else: rotate_tool()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if main.keyboard_floor: set_keyboard_floor(false)
			if not main.moving and main.build_kind<0 and not main.walking and not main.placement_tool.selecting_region and main.pending_paste.is_empty():
				for kind in main.queue_badges:
					if main.queue_badges[kind].has_point(event.position):
						main.inspector_history.clear()
						main.inspector_history.push(main)
						main.hud_panels.inspect_queue(kind)
						return
			# #298/#296: a click on an emergency icon or a worker's status mark selects its person or machine.
			if not main.moving and main.build_kind<0 and not main.walking and (main.floor_signals.click_emergency(event.position) or main.floor_signals.click_status(event.position)): return
			if not main.moving and main.build_kind<0 and not main.walking and main.room_voices.click(event.position): return # #1945
			# #319: a click on a problem pictogram selects its machine and explains the problem.
			if not main.moving and main.build_kind<0 and not main.walking:
				var pict: Dictionary=main.inventory_surface.pictogram_at(event.position)
				if not pict.is_empty():
					main.selected_station=int(pict.index)
					main.set_floor_drawer("machine",false)
					main.set_status(main.inventory_surface.explain_pictogram(pict))
					main.refresh()
					return
			var pressed_cell: Vector2i=from_screen(event.position)
			# #306: a click on a machine's drawn body selects it, not the tile behind the sprite.
			if not main.moving and main.build_kind<0 and not main.walking and not main.placement_tool.site_tool_active() \
				and main.pending_paste.is_empty() and not main.placement_tool.selecting_region and station_on(pressed_cell)<0:
				var hit: int=station_at_point(event.position)
				if hit>=0: pressed_cell=main.model.cell_vec(main.model.s.stations[hit].cell)
			if not main.placement_tool.pulling.is_empty():
				main.placement_tool.take_wall(from_screen(event.position))
				pan_press=Vector2.INF
				return
			# A room or zone is drawn by dragging and placed on release.
			if main.placement_tool.drawable():
				start_area(pressed_cell,event.ctrl_pressed)
				return
			if event.shift_pressed and adds_here(pressed_cell):
				main.placement_tool.add_at(pressed_cell)
				main.refresh()
				return
			pick_backwards=event.shift_pressed
			activate_floor_tile(pressed_cell)
			pick_backwards=false
			drag_copy=event.ctrl_pressed
			drag_station=main.selected_station if main.build_mode and main.placement_tool.choosing.is_empty() and not main.moving and main.build_kind<0 and not main.placement_tool.site_tool_active() and main.pending_paste.is_empty() and not main.placement_tool.selecting_region and main.selected_station>=0 and pressed_cell in main.model.station_cells(main.model.s.stations[main.selected_station]) else -1
			drag_origin=pressed_cell
			pan_press=event.position if drag_station<0 else Vector2.INF


## "-$1,050" lifting off the spot just paid for.
func pop_cost(cell: Vector2i, spent: float) -> void:
	if spent>0.0: main.cost_pops.append({"cell":cell,"text":"-"+L.money(int(spent)),"at":Time.get_ticks_msec()})


func drag_area(tile: Vector2i) -> void:
	if not main.placement_tool.drawable():
		area_start=NO_CELL
		return
	var limit: int=SitePlacement.MAX_AREA-1
	var end: Vector2i=area_start+(tile-area_start).clamp(Vector2i(-limit,-limit),Vector2i(limit,limit))
	var size: Vector2i=(end-area_start).abs()+Vector2i.ONE
	var corner: Vector2i=Vector2i(mini(area_start.x,end.x),mini(area_start.y,end.y))
	if size==main.site_size and corner==main.hover: return
	main.site_size=size
	main.hover=corner
	main.placement_tool.update_placement()


func start_area(cell: Vector2i, erase: bool) -> void:
	if not main.model.floor_has(cell): return
	area_start=cell
	erasing=erase
	main.hover=cell
	main.site_size=Vector2i.ONE
	pan_press=Vector2.INF
	main.hud.shelf.visible=false # clear the floor while painting
	main.queue_redraw()


func finish_area() -> void:
	area_start=NO_CELL
	if main.placement_tool.drawable(): main.placement_tool.paint(Rect2i(main.hover,main.site_size),erasing)


## Shift and a click or Enter add a machine to the selection while building. Where several things share the tile, Shift
## steps back through them instead.
func adds_here(cell: Vector2i) -> bool:
	return main.build_mode and not main.placement_tool.hands_full() and station_on(cell)>=0 and stacked_objects(cell).size()<2

func station_on(cell: Vector2i) -> int:
	for index in main.model.s.stations.size():
		if cell in main.model.station_cells(main.model.s.stations[index]): return index
	return -1


## #306: the frontmost machine whose drawn body (its tile and the sprite standing on it) covers a screen point.
func station_at_point(point: Vector2) -> int:
	var found: int=-1
	var nearest: float=-INF
	for index in main.model.s.stations.size():
		var station: Dictionary=main.model.s.stations[index]
		var cell: Vector2=Vector2(station.cell[0],station.cell[1])
		var body: Rect2=Rect2(iso(cell)+Vector2(-31,-66)*main.zoom,Vector2(62,81.5)*main.zoom)
		var depth: float=main.wall_view.depth(cell)
		if body.has_point(point) and depth>nearest:
			found=index
			nearest=depth
	return found


## HF-23: pressing a machine in Build mode and dragging picks it up (the relocation preview follows
## the pointer); releasing on another tile commits the move with the usual rules and $100 cost.
func start_drag() -> void:
	main.selected_station=drag_station
	if drag_copy:
		# #227: Ctrl+drag copies; the clipboard blueprint follows the pointer and releasing pastes it.
		main.placement_tool.copy_selected()
		main.placement_tool.begin_paste(main.clipboard)
		dragging=not main.pending_paste.is_empty()
		return
	main.placement_tool.begin_move()
	dragging=main.moving


func finish_drag(cell: Vector2i) -> void:
	var was_dragging: bool=dragging
	var copying: bool=drag_copy
	dragging=false
	drag_copy=false
	drag_station=-1
	if not was_dragging: return
	if cell==drag_origin or not main.model.floor_has(cell):
		main.placement_tool.cancel_tool()
		main.set_status(L.t("Copy cancelled. Nothing was placed.") if copying else L.t("Move cancelled. The machine stays where it was."))
		main.refresh()
		return
	activate_floor_tile(cell)


## R or a right click: turns the pasted blueprint or the machine being placed or moved.
func rotate_tool() -> void:
	if not main.pending_paste.is_empty():
		main.placement_tool.rotate_paste()
		return
	main.placement_rotation=(main.placement_rotation+1)%4
	main.placement_tool.update_placement()


## PX-035: objects stacked on a tile that a click would choose between (site items only in Build).
func stacked_objects(cell: Vector2i) -> Array:
	var objects: Array=SitePlacement.objects_at(main.model,cell)
	if not main.build_mode: objects=objects.filter(func(entry): return entry.kind!="item")
	return objects


## Selects the next object on a tile with several (the first on a new tile). Returns false when the tile
## holds at most one object, so the ordinary selection applies.
func pick_next(cell: Vector2i) -> bool:
	var objects: Array=stacked_objects(cell)
	if objects.size()<2:
		pick_cell=cell
		pick_index=0
		return false
	pick_index=posmod(pick_index+(-1 if pick_backwards else 1),objects.size()) if cell==pick_cell else 0
	pick_cell=cell
	var chosen: Dictionary=objects[pick_index]
	main.selected_station=-1
	main.selected_item=-1
	match chosen.kind:
		"station":
			main.selected_station=int(chosen.index)
			main.set_floor_drawer("machine",false)
			main.refresh()
		"worker": main.select_worker(int(chosen.index))
		"item": main.placement_tool.select_site_item(int(chosen.index))
	main.set_status(Words.say("%d of %d here: %s. Click again or press C for the next, Shift for the previous.",[pick_index+1,objects.size(),chip_name(chosen)]))
	main.queue_redraw()
	return true


## A machine without its own name is labelled by its process; a person keeps their name.
static func chip_name(chosen: Dictionary) -> String:
	return str(chosen.label) if chosen.kind=="worker" else L.t(str(chosen.label))


## #228: what the badge over a stacked tile says: which object of how many is selected. {} when the
## tile holds one object or the active one is no longer the selection.
func stack_chip() -> Dictionary:
	if not main.model.floor_has(pick_cell): return {}
	var objects: Array=stacked_objects(pick_cell)
	if objects.size()<2 or pick_index>=objects.size(): return {}
	var chosen: Dictionary=objects[pick_index]
	var current: int=-1
	match chosen.kind:
		"station": current=main.selected_station
		"worker": current=main.selected_worker
		"item": current=main.selected_item
	if current!=int(chosen.index): return {}
	var words: String=L.f("%d / %d · %s",[pick_index+1,objects.size(),chip_name(chosen)])
	return {"cell":pick_cell,"nth":pick_index,"count":objects.size(),"text":words}


func draw_stack_chip() -> void:
	var chip: Dictionary=stack_chip()
	if chip.is_empty(): return
	var extra: int=main.floor_painter.floor_text_extra()
	var width: float=main.font.get_string_size(chip.text,HORIZONTAL_ALIGNMENT_LEFT,-1,13+extra).x+22.0
	var top: Vector2=iso(Vector2(chip.cell))+Vector2(0,-92.0*main.zoom)
	var rect:=Rect2(top-Vector2(width*0.5,13),Vector2(width,26+extra))
	var style: StyleBoxFlat=UiTheme.panel_style(UiTheme.INK,9,UiTheme.INK,2,0)
	style.border_color=UiTheme.FLOOR_GOLD
	main.draw_style_box(style,rect)
	main.draw_string(main.font,rect.position+Vector2(11,18+extra),chip.text,HORIZONTAL_ALIGNMENT_LEFT,-1,13+extra,UiTheme.CREAM)
	for index in int(chip.count):
		Batched.circle(main,Vector2(top.x+(index-(int(chip.count)-1)*0.5)*10.0,rect.end.y+8.0),3.0,UiTheme.FLOOR_GOLD if index==int(chip.nth) else UiTheme.MUTED)


## The active object of a stacked tile: {"kind","index","label"} or {}.
func picked_object() -> Dictionary:
	var objects: Array=stacked_objects(pick_cell)
	return objects[pick_index] if pick_index<objects.size() else {}


func activate_floor_tile(cell: Vector2i) -> void:
	if not main.model.floor_has(cell):
		if main.build_kind>=0 or main.moving or main.placement_tool.site_tool_active() or not main.pending_paste.is_empty(): main.refuse("That is outside the building. Choose a floor tile.")
		return
	if main.placement_tool.selecting_region:
		main.placement_tool.select_region_corner(cell)
		return
	if not main.placement_tool.choosing.is_empty():
		main.placement_tool.choose(cell)
		return
	if not main.pending_paste.is_empty():
		main.placement_tool.paste_at(cell)
		return
	if main.placement_tool.site_tool_active():
		if main.placement_tool.painted.is_empty(): main.placement_tool.place_site_item(cell)
		else: main.placement_tool.build_painted()
		return
	if main.build_kind>=0 or main.moving:
		var site_error: String=SitePlacement.machine_blocker(main.model,cell,main.placement_rotation,Vector2i.ONE if main.moving else main.build_footprint,main.selected_station if main.moving else -1)
		if not site_error.is_empty():
			main.refuse(site_error)
			return
		var template_price: int=int(main.pending_template[8]) if not main.moving and main.pending_template.size()>8 else -1
		var cash: float=main.model.s.cash
		var walks: Dictionary=SitePlacement.walks(main.model)
		var message: String=main.model.place(main.build_kind if main.build_kind>=0 else main.model.s.stations[main.selected_station].kind,cell,main.selected_station if main.moving else -1,main.placement_rotation,false,Vector2i.ONE if main.moving else main.build_footprint,template_price)
		if message.begins_with("Layout updated"):
			if not main.moving and not main.pending_template.is_empty(): main.placement_tool.apply_catalogue_template(main.pending_template)
			if not main.moving: UsedParts.add(str(main.pending_template[0]) if not main.pending_template.is_empty() else "kind%d" % main.build_kind)
			main.workshop_audio.play_cue("placement")
			pop_cost(cell,cash-float(main.model.s.cash))
			# Shift keeps the same machine in hand for the next one.
			if not main.moving and Input.is_key_pressed(KEY_SHIFT): main.placement_tool.update_placement()
			else: main.placement_tool.cancel_tool()
			if main.shell.guiding() and main.shell.guide_step<4: message="Moved. Shorter walks should help." # G-021: the Ghost is explained at the comparison
			if main.keyboard_floor: message+=Words.of(" Enter inspects the placed machine. Tab returns to tools.")
			main.set_status(main.placement_tool.with_detour(message,walks))
		else: main.refuse(SmallFloor.said(main.model,message))
		main.refresh()
	elif main.walking:
		for index in main.model.s.workers.size():
			if main.model.cell_vec(IdleDuties.shown_cell(main.model.s.workers[index]))==cell and not main.model.s.workers[index].has("departed"):
				main.hud_panels.talk_to_worker(index)
				return
		if not main.model.blocked(cell): main.owner_path=main.model.path_between(Vector2i(main.owner_pos),cell)
	else:
		if main.floor_view==4:
			var warehouse: Dictionary=main.model.s.get("supply",{}).get("warehouse",{})
			for index in warehouse.get("locations",[]).size():
				if cell==main.model.cell_vec(warehouse.locations[index].cell):
					main.report_dialogs.show_warehouse(index)
					return
		if pick_next(cell): return
		main.selected_station=-1
		for i in main.model.s.stations.size():
			if cell in main.model.station_cells(main.model.s.stations[i]): main.selected_station=i
		if main.selected_station<0:
			for index in main.model.s.workers.size():
				if main.model.cell_vec(IdleDuties.shown_cell(main.model.s.workers[index]))==cell and not main.model.s.workers[index].has("departed"):
					main.select_worker(index)
					return
		if main.selected_station<0 and not main.build_mode and not main.inventory_surface.zone_at(cell).is_empty():
			main.inventory_surface.open_zone(main.inventory_surface.zone_at(cell))
			return
		var previous_item: int=main.selected_item
		main.selected_item=SitePlacement.item_at(main.model.s,cell) if main.build_mode and main.selected_station<0 else -1
		if main.selected_item>=0:
			main.placement_tool.select_site_item(main.selected_item,previous_item)
			return
		if main.selected_station<0 and not main.build_mode and main.layout_routes.inspect_tile(cell): return
		if main.selected_station>=0:
			if main.keyboard_floor:
				set_keyboard_floor(false,false)
				main.hud_panels.focus_station(main.selected_station)
			else: main.set_floor_drawer("machine",false)
		elif main.keyboard_floor and main.build_mode and not RoomAbilities.room_at(main.model.s,[cell.x,cell.y]).is_empty():
			main.placement_tool.RoomWorksUi.open_remarks(main,main.model,RoomAbilities.room_at(main.model.s,[cell.x,cell.y])) # #1945
			return
		else:
			# #299: a click on empty floor clears the inspector, as in other management games.
			if main.active_drawer=="machine": main.set_floor_drawer("",false)
			if main.selected_worker>=0: main.select_worker(-1)
		main.refresh()


## A tooltip swallows the Escape that closes it, and a click outside an open question takes the keys away from it
## (G-190, G-158). Both get the key a second time, where the player meant it.
func redirected(event: InputEventKey) -> bool:
	var windows: Array=main.get_viewport().get_embedded_subwindows().filter(func(window): return window.visible)
	var questions: Array=windows.filter(func(window): return window is AcceptDialog)
	if not questions.is_empty() and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_TAB]:
		questions.back().grab_focus()
		main.get_viewport().set_input_as_handled()
	elif event.keycode!=KEY_ESCAPE or not windows.any(func(window): return window.theme_type_variation=="TooltipPanel"): return false
	main.get_viewport().push_input.call_deferred(event.duplicate())
	return true


func _input(event) -> void:
	if event is InputEventKey and event.pressed and not event.echo and redirected(event): return
	if event is InputEventKey and event.keycode==KEY_ALT and not event.echo:
		main.queue_redraw()
	main.floor_3d.note_input(event)
	if main.floor_3d.pad_input(event):
		main.get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var axis_key:=Vector2i(event.device,event.axis)
		var previous: int=main.stick_directions.get(axis_key,0)
		var direction: int=GamepadInput.stick_direction(event.axis_value,previous)
		if direction==0: main.stick_directions.erase(axis_key)
		else: main.stick_directions[axis_key]=direction
		if direction!=0 and direction!=previous:
			var buttons: Array=[JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT] if event.axis==JOY_AXIS_LEFT_X else [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]
			var simulated=InputEventJoypadButton.new()
			simulated.button_index=buttons[int(direction>0)]
			simulated.pressed=true
			main.get_viewport().push_input.call_deferred(simulated)
		main.get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton:
		if event.button_index==JOY_BUTTON_X and not main.shell.is_open():
			main.get_viewport().set_input_as_handled()
			if event.pressed: main.press_run()
			return
		var gamepad=GamepadInput
		var keyboard_event: InputEventKey=gamepad.to_key(event,main.shell.floor_shortcut())
		if keyboard_event!=null:
			main.get_viewport().set_input_as_handled()
			main.get_viewport().push_input.call_deferred(keyboard_event)
		return
	if event is InputEventKey and event.pressed and not event.echo and main.shell.screen==main.shell.LANDING and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE]:
		main.shell.open_title()
		main.get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and runs_the_clock(event):
		main.get_viewport().set_input_as_handled()
		main.press_run()
		main.queue_redraw()
		return
	if event is InputEventKey and event.pressed and not main.shell.is_open() and not main.floor_3d.eyes:
		if main.floor_3d.reading(): return # #62: one rule says which pages own the screen
		if main.shell.event_key(event)==main.shell.floor_shortcut() and not event.echo:
			set_keyboard_floor(not main.keyboard_floor)
			main.get_viewport().set_input_as_handled()
		elif main.keyboard_floor and handle_floor_cursor(event): main.get_viewport().set_input_as_handled()


## The run key belongs to the clock while the floor is in front: a focused button would take Space first and open its page again (G-210).
## In an open panel, and where text is typed, the key keeps its usual meaning.
func runs_the_clock(event: InputEventKey) -> bool:
	if main.shell.is_open() or main.floor_3d.eyes or photo_hidden.size()>0 or event.ctrl_pressed or event.alt_pressed: return false
	if main.shell.event_key(event)!=main.shell.shortcut("run"): return false
	if main.hud==null or main.floor_3d.reading(): return false
	var focused: Control=main.get_viewport().gui_get_focus_owner()
	return not (focused is LineEdit or focused is TextEdit)


func set_keyboard_floor(enabled: bool, restore_focus: bool=true) -> void:
	main.keyboard_floor=enabled
	if enabled:
		var focused=main.get_viewport().gui_get_focus_owner()
		main.floor_return_focus=weakref(focused if focused!=null else (main.hud.rail_button("Select") if main.hud!=null else main.floor_cursor_button))
		if focused!=null: focused.release_focus()
		if not main.model.floor_has(main.hover): main.hover=main.model.receiving_cell()
		keep_floor_cursor_in_view()
		if main.build_kind>=0 or main.moving or main.placement_tool.site_tool_active() or main.placement_tool.selecting_region or not main.pending_paste.is_empty(): main.placement_tool.update_placement()
		else: main.set_status(Words.say("Floor cursor: arrows move, Enter inspects, Tab returns to controls."))
	else:
		if restore_focus:
			var target=main.floor_return_focus.get_ref() if main.floor_return_focus!=null else null
			if not main.inspector_history.focusable(target): target=main.floor_cursor_button if main.floor_cursor_button.is_visible_in_tree() or main.hud==null else main.hud.rail_button("Select")
			target.grab_focus()
		main.floor_return_focus=null
	main.queue_redraw()


func handle_floor_cursor(event: InputEventKey) -> bool:
	var directions={KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}
	if event.keycode in directions:
		var next: Vector2i=main.hover+main.wall_view.cell_direction(directions[event.keycode])
		if Rect2i(0,0,main.model.site_width(),main.model.site_height()).has_point(next):
			main.hover=next
			keep_floor_cursor_in_view()
			main.placement_tool.update_placement()
			# #231: with no tool in hand, the status line (a polite live region) says what is under the cursor.
			if main.build_kind<0 and not main.moving and not main.placement_tool.site_tool_active() and not main.placement_tool.selecting_region and main.pending_paste.is_empty():
				main.set_status(main.floor_signals.cell_text(next))
			main.queue_redraw()
		return true
	if event.echo: return false
	match event.keycode:
		KEY_ENTER,KEY_KP_ENTER:
			if event.shift_pressed and adds_here(main.hover):
				main.placement_tool.add_at(main.hover)
				main.refresh()
			elif main.model.floor_has(main.hover): activate_floor_tile(main.hover)
			else: main.set_status("This tile is outside the factory floor.")
		KEY_TAB:
			set_keyboard_floor(false)
			main.set_status(Words.say("Floor cursor closed. Tab moves through controls."))
		KEY_ESCAPE:
			main.placement_tool.cancel_tool()
			set_keyboard_floor(false)
			main.set_status(Words.say("Floor cursor closed. Tab moves through controls."))
		_:
			return false
	return true


func keep_floor_cursor_in_view() -> void:
	var point: Vector2=iso(Vector2(main.hover))
	var right: float=main.extra_width+(1080.0 if main.active_drawer=="machine" else 1300.0)
	var left: float=main.orders_drawer[0].get_rect().end.x-50.0 if main.active_drawer=="orders" else 140.0
	main.pan+=Vector2(clampf(point.x,left,right),clampf(point.y,290.0,718.0))-point


## One Escape too many while backing out of pages does not open the pause menu (G-014).
const BACKING_OUT=400
var left_at: int=-BACKING_OUT


## Escape on a page under a desk presses that page's own way back (G-189).
func up_one_page() -> bool:
	if main.debrief_board.visible:
		var inner: Node=main.debrief_board.talk.get_node_or_null("TalkBack") # a moment or the lines: back to the board first
		(inner if inner!=null else main.debrief_board.find_child("BoardBack",true,false)).pressed.emit()
		return true
	if not main.report_panel.visible: return false
	for link in main.report_links.get_children():
		if link is Button and link.is_visible_in_tree() and not link.disabled and not link.is_queued_for_deletion() and SessionPanels.way_back(link):
			link.pressed.emit()
			return true
	return false


## #62: while a page has the screen, these keys still act: the clock and its speed, other pages, and the way back. No key changes the floor behind it.
const PAGE_KEYS=[KEY_ESCAPE,KEY_SPACE,KEY_EQUAL,KEY_PLUS,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT,KEY_K,KEY_B,KEY_P,KEY_O,KEY_U]

func _unhandled_key_input(event) -> void:
	if not event.pressed or event.echo: return
	if photo_hidden.size()>0:
		if event.keycode==KEY_ENTER: take_photo()
		elif event.keycode==KEY_ESCAPE: leave_photo_mode()
		return
	if main.blueprint_panel.visible: return
	if main.shell.is_open():
		if event.keycode==KEY_ESCAPE: main.shell.close_menu()
		return
	var pressed: int=main.shell.event_key(event)
	if event.ctrl_pressed and pressed in [KEY_C,KEY_V]:
		if main.floor_3d.reading(): return
		if pressed==KEY_C:
			if not main.placement_tool.act("copy"): main.placement_tool.copy_selected()
		else: main.placement_tool.begin_paste(main.clipboard)
		main.queue_redraw()
		return
	if main.session_panels.lesson and main.report_panel.visible and pressed!=KEY_ESCAPE: return # T-021: a lesson covers the floor
	var key: int=main.shell.meant_key(pressed)
	if key==0: return
	if main.floor_3d.reading() and key not in PAGE_KEYS: return
	var action: String=Builder.action_of(key,event.ctrl_pressed,event.shift_pressed)
	if not action.is_empty() and main.placement_tool.act(action):
		main.queue_redraw()
		return
	match key:
		KEY_V: toggle_routes()
		KEY_G: main.floor_painter.toggle_ghost()
		KEY_C:
			pick_backwards=event.shift_pressed
			if main.model.floor_has(pick_cell): pick_next(pick_cell)
			pick_backwards=false
		KEY_SPACE: main.press_run()
		# #68: the top strip's buttons have keys.
		KEY_K: if not event.ctrl_pressed and not main.shell.guiding(): ActionSearch.open(main)
		KEY_B: if not event.ctrl_pressed: main.mode_button.pressed.emit()
		KEY_P: if not event.ctrl_pressed: main.crew_toggle.pressed.emit()
		KEY_O: if not event.ctrl_pressed: main.orders_toggle.pressed.emit()
		KEY_U: if not event.ctrl_pressed: main.optional_toolbar[0].pressed.emit()
		KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: main.hud.step_speed(1)
		KEY_MINUS,KEY_KP_SUBTRACT: main.hud.step_speed(-1)
		KEY_ESCAPE:
			if main.debrief_board.visible and up_one_page(): return # #62: the history below knows only the pages that the board was opened from
			if main.inspector_history.back(main) or up_one_page(): return
			if main.build_catalogue.visible:
				main.build_catalogue.close()
				return
			var had_overlay: bool=main.hud.desk_open() or not main.active_drawer.is_empty() or main.build_kind>=0 or main.moving or main.placement_tool.site_tool_active() or not main.pending_paste.is_empty() or main.placement_tool.selecting_region or not main.placement_tool.choosing.is_empty() or main.selected.items.size()>1 or main.selected_worker>=0
			if main.selected_worker>=0: main.select_worker(-1)
			var building: bool=main.build_mode
			main.hud.close_panels()
			main.placement_tool.cancel_by_player()
			main.set_floor_drawer("",false)
			main.selected_station=-1
			main.refresh()
			if had_overlay: left_at=Time.get_ticks_msec()
			elif main.build_mode: main.set_build_mode(false)
			elif Time.get_ticks_msec()-left_at>=BACKING_OUT: main.shell.open_pause()
			# #42: after the panels' own focus restore, a keyboard close never leaves focus nowhere; Run is the fallback.
			if (had_overlay or building) and not main.keyboard_floor: (func(): if main.get_viewport().gui_get_focus_owner()==null and main.play_button.is_visible_in_tree(): main.play_button.grab_focus()).call_deferred()
		KEY_BRACKETLEFT: main.placement_tool.resize_site_tool(Vector2i(0,-1) if event.shift_pressed else Vector2i(-1,0))
		KEY_BRACKETRIGHT: main.placement_tool.resize_site_tool(Vector2i(0,1) if event.shift_pressed else Vector2i(1,0))
		KEY_LEFT: main.pan.x+=30
		KEY_RIGHT: main.pan.x-=30
		KEY_UP: main.pan.y+=20
		KEY_DOWN: main.pan.y-=20
		KEY_HOME: main.pan=Vector2.ZERO; main.zoom=DEFAULT_ZOOM
		KEY_W: cycle_walls()
		KEY_F: main.floor_3d.enter_eyes()
		KEY_Q: rotate_camera(-1)
		KEY_E: rotate_camera(1)
	main.queue_redraw()


func toggle_routes() -> void:
	set_floor_view(0 if main.floor_view==1 else 1)


func set_floor_view(index: int) -> void:
	main.floor_view=clampi(index,0,FLOOR_VIEWS.size()-1)
	main.overlay_picker.select(main.floor_view)
	show_legend()
	if main.hud!=null: main.hud.sync()
	main.queue_redraw()


## #62: the floor view's explanation on a plate as wide as its text, over the middle of the floor where no card stands there.
func show_legend() -> void:
	var legend: Label=main.overlay_legend
	legend.text=main.floor_painter.lens_legend()
	legend.visible=not legend.text.is_empty()
	var centre: float=middle(Vector2(720,0)).x
	if main.hud==null: return UiTheme.fit_plate(legend,centre)
	var room: Vector2=main.hud.legend_room()
	UiTheme.fit_plate(legend,centre,room.y-room.x-20.0)
	legend.position.x=clampf(legend.position.x,room.x,room.y-legend.size.x)


func wall_focus_cell():
	if main.selected_worker<0 or main.selected_worker>=main.model.s.workers.size() or main.model.s.workers[main.selected_worker].has("departed"): return null
	return Vector2(main.model.cell_vec(IdleDuties.shown_cell(main.model.s.workers[main.selected_worker])))


func set_wall_mode(mode: int) -> void:
	main.wall_view.set_mode(mode)
	main.set_status(L.t(WallView.MODE_HELP[main.wall_view.mode]))
	if main.hud!=null: main.hud.sync()
	main.queue_redraw()


func cycle_walls() -> void:
	set_wall_mode((main.wall_view.mode+1)%WallView.MODE_NAMES.size())


## Turns the camera a quarter turn around the site centre, keeping the centre where it was on screen.
func rotate_camera(step: int) -> void:
	if main.floor_3d.eyes:
		main.floor_3d.turn(Vector2(-step*PI/8,0))  # looking round without a drag
		return
	main.wall_view.set_site(main.model.site_width(),main.model.site_height())
	var centre=Vector2(main.model.site_width()-1,main.model.site_height()-1)*0.5
	var before: Vector2=iso(centre)
	main.wall_view.rotate_view(step)
	main.pan+=before-iso(centre)
	main.set_status(L.f("Camera view %d of 4. Cutaway follows whichever walls face you.",main.wall_view.turn+1))
	if main.hud!=null: main.hud.sync()
	main.queue_redraw()


func zoom_camera(amount: float, anchor: Vector2=middle(ZOOM_ANCHOR)) -> void:
	# B5: keep the exact point under the cursor still, not the centre of its tile.
	var cell: Vector2=floor_point(anchor)
	main.zoom=clampf(main.zoom+amount,0.7,REAL_MAX_ZOOM if RealArt.on else MAX_ZOOM)
	main.pan+=anchor-iso(cell)
	main.queue_redraw()


func fit_site_camera() -> void:
	var width: float=main.model.site_width()
	var height: float=main.model.site_height()
	main.zoom=minf(MAX_ZOOM,minf(1170.0/((width+height)*31.0),520.0/((width+height)*15.5)))
	main.pan=middle(Vector2(720,490))-main.origin-Vector2((width-height)*15.5,(width+height-2.0)*7.75)*main.zoom
	if main.wall_view.turn!=0:
		main.wall_view.set_site(main.model.site_width(),main.model.site_height())
		main.pan+=middle(Vector2(720,490))-iso(Vector2(width-1,height-1)*0.5)
	main.owner_pos=Vector2(main.model.receiving_cell()) if main.model.s.has("site") else Vector2(4,7)
	main.owner_path=[]
