extends RefCounted
## #316: the guided First Shift points at what to use on the floor itself. A shift foreman speaks each instruction in a
## speech bubble beside the target; painted safety-yellow arrows and taped outlines mark the machine, tile or HUD button;
## when the player completes a step the foreman says so for a few seconds and the next step starts.
## Reads shell.guide_step only (shell.gd decides when a step is done); it never changes the model.
const Batched=preload("res://game/render/batched.gd")

const Words=preload("res://game/ui/device_words.gd")
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

const YELLOW=Color("f2c230")
const TAPE_INK=Color("263438")
const CONFIRM_MS=4000
const BUBBLE_WIDTH=250.0

## target: machine (any), station:<name>, button:<toolbar text>, none. `say` is the instruction, `done` the confirmation.
const STEPS=[
	{"target":"station:Cutting","say":"Click a machine to see how it is doing. Start with Cutting.","done":"Good. That card tells you how a machine is doing."},
	{"target":"none","say":"","done":""}, # saving the copy by hand (G-021); the numbers stay, because saves hold them
	{"target":"station:Assembly","say":"Click Assembly, press Move, then pick the taped tile closer to Cutting.","done":"Moved. Shorter walks should help."},
	{"target":"button:Run","say":"Press Run and watch the first enclosure being made.","done":"Your first enclosure is assembled."},
	{"target":"button:Compare","say":"See what your move changed.","done":"That is the comparison. Well done."},
	{"target":"button:Run","say":"Lesson done. Now press Run to finish the shift.","done":""},
]

var main
var shown_step: int=-1
var shown_model
var confirm_text: String=""
var confirm_until: int=0
var now_ms: int=-1
## Where the bubble was last drawn; the machine tags on the floor keep clear of it.
var bubble: Rect2
## True while an arrow is bobbing, so the floor keeps redrawing.
var animating: bool=false
var reader: Control

func _init(host) -> void:
	main=host

func clock() -> int:
	return now_ms if now_ms>=0 else Time.get_ticks_msec()

func active() -> bool:
	var shell=main.shell
	return shell!=null and shell.guide_step>=0 and shell.guided_model==main.model and not shell.is_open() and not main.report_panel.visible and not (shell.guide_step<4 and main.session_ended())

## Notes a completed step: the foreman confirms it for CONFIRM_MS. Called every frame; cheap.
func sync() -> void:
	var shell=main.shell
	if shell==null or shell.guide_step<0 or shell.guided_model!=main.model:
		shown_step=-1
		shown_model=null
		return
	if shown_model!=main.model: confirm_text="" # praise from the shift before says nothing about this one
	if shown_model==main.model and shown_step>=0 and shell.guide_step>shown_step and not STEPS[mini(shown_step,STEPS.size()-1)].done.is_empty():
		confirm_text=STEPS[shown_step].done
		confirm_until=clock()+CONFIRM_MS
	shown_step=shell.guide_step
	shown_model=main.model

func confirming() -> bool:
	return not confirm_text.is_empty() and clock()<confirm_until

func step() -> Dictionary:
	return STEPS[clampi(main.shell.guide_step,0,STEPS.size()-1)]

## What the foreman says now: the confirmation first, then the step's instruction (translated).
func speech() -> String:
	if not active(): return ""
	# The plans are already running: there is nothing to press, and the card says what to watch.
	if main.running and main.shell.guide_step in [3,5]: return ""
	if main.shell.guide_step==5 and main.report_dialogs.onward().get("earned",false) and not confirming(): return main.shell.shift_answer("First Shift complete. You kept %d promises and the Ghost kept %d. Press Report for the next step.")
	if main.shell.guide_step==5 and main.session_ended() and not confirming(): return L.t("First Shift complete. Did shorter walking improve delivery? Try another layout to find out.")
	if confirming(): return L.t(confirm_text)
	if main.shell.assembly_busy(): return "" if main.running else L.t("Assembly is busy. Press Run, and pause when it is free.")
	if main.shell.lamp_open(): return "" # #1714: the player's own idea, so nobody points at an answer
	if main.shell.extra_order_open(): return L.t("Your call: take the extra order, or say no. The guide card has the details.")
	if on_card(): return L.t("Now press Move on this card.")
	if placing(): return Words.say("Now click the taped tile, closer to Cutting.")
	return Words.say(step().say)

## The Move step has three presses: the machine, the icon on its card, then the tile. The marks follow them.
func holds_assembly() -> bool:
	return active() and main.shell.guide_step==2 and main.selected_station>=0 and main.selected_station==station_index("Assembly")

func placing() -> bool: return holds_assembly() and main.moving

func on_card() -> bool: return holds_assembly() and not main.moving and main.hud.move_action().is_visible_in_tree()

## The real HUD control a step points at: Run, or the guide card's button that opens the comparison.
func button_named(text: String) -> Button:
	match text:
		"Run": return main.play_button
		"Compare": return main.shell.guide_compare
		"Take": return main.shell.guide_take
		"Relocate": return main.hud.move_action()
	return null

func station_index(name: String) -> int:
	for index in main.model.s.stations.size():
		if main.model.station_name(main.model.s.stations[index])==name: return index
	return -1

## The marked target of the current step: {kind: station|button|tile|none, rect: Rect2 in screen space, tile: Vector2i or
## null, card: the card a button stands on}.
func target() -> Dictionary:
	if not active() or main.shell.lamp_open(): return {"kind":"none"}
	var spec: String="button:Run" if main.shell.assembly_busy() else "button:Take" if main.shell.extra_order_open() else "button:Relocate" if on_card() else step().target
	if placing() and move_tile().x>=0:
		var middle: Vector2=main.floor_camera.iso(Vector2(move_tile()))
		return {"kind":"tile","tile":move_tile(),"rect":Rect2(middle-Vector2(32,16)*main.zoom,Vector2(64,32)*main.zoom)}
	if spec.begins_with("button:"):
		var button: Button=button_named(spec.trim_prefix("button:"))
		if button==main.play_button and main.running: return {"kind":"none"}
		if button!=null and button.is_visible_in_tree():
			var found: Dictionary={"kind":"button","rect":button.get_global_rect()}
			for card in [main.shell.guide_card,main.hud.worker_card]: if card.is_ancestor_of(button): found.card=card.get_global_rect()
			if on_card(): found.tile=move_tile()
			return found
	elif spec.begins_with("station:"):
		var index: int=station_index(spec.trim_prefix("station:"))
		if index>=0:
			var st: Dictionary=main.model.s.stations[index]
			var point: Vector2=main.floor_camera.iso(Vector2(int(st.cell[0]),int(st.cell[1])))
			var found: Dictionary={"kind":"station","index":index,"name":L.dynamic(main.model.station_name(st)),"rect":Rect2(point-Vector2(34,52)*main.zoom,Vector2(68,64)*main.zoom)}
			if main.shell.guide_step==2: found.tile=move_tile()
			return found
	return {"kind":"none"}

## The tile for the Move step: two tiles from Cutting towards Assembly, which keeps the machine's service tile
## clear of Cutting (a tile right beside it keeps no more promises than not moving). Vector2i(-1,-1) when none is free.
func move_tile() -> Vector2i:
	var cutting: int=station_index("Cutting")
	var assembly: int=station_index("Assembly")
	if cutting<0 or assembly<0: return Vector2i(-1,-1)
	var from: Vector2i=main.model.cell_vec(main.model.s.stations[cutting].cell)
	var aim: Vector2i=from+(main.model.cell_vec(main.model.s.stations[assembly].cell)-from).sign()*2
	var best: Vector2i=Vector2i(-1,-1)
	var best_distance: int=999
	for dx in range(-3,4):
		for dy in range(-3,4):
			var cell: Vector2i=aim+Vector2i(dx,dy)
			var distance: int=absi(dx)+absi(dy)
			if distance>=best_distance or cell==from or main.model.blocked(cell,assembly): continue
			best=cell
			best_distance=distance
	return best

# ---------------------------------------------------------------- drawing

func draw() -> void:
	sync()
	animating=false
	bubble=Rect2()
	if not active(): return
	var aim: Dictionary=target()
	var bob: float=0.0
	if not main.reduced_motion and aim.kind!="none":
		bob=sin(float(clock())/220.0)*4.0
		animating=true
	if aim.kind!="none":
		# A card lies over the floor and would hide marks behind it; there the button itself is orange.
		if not aim.has("card"):
			if aim.kind!="tile": draw_outline(aim.rect)
			# G-028: over a button at the top of the window the arrow would be cut off; the bubble's tail points at it.
			if aim.rect.position.y>=44.0: draw_arrow(aim.rect,bob)
		if aim.has("name"): draw_name(aim.rect,aim.name)
		if aim.has("tile") and aim.tile.x>=0: draw_tile(aim.tile)
	draw_bubble(aim)
	update_reader()

## Taped outline: safety-yellow corners with a dark edge, like masking tape on the floor or a frame round a button.
func draw_outline(rect: Rect2) -> void:
	var box: Rect2=rect.grow(5.0)
	Batched.rect(main,box,TAPE_INK,false,5.0)
	Batched.rect(main,box,YELLOW,false,3.0)

## A painted arrow above the target, pointing down at it.
func draw_arrow(rect: Rect2, bob: float) -> void:
	var tip: Vector2=Vector2(rect.get_center().x,rect.position.y-8.0+bob)
	var points=PackedVector2Array([tip,tip+Vector2(-13,-15),tip+Vector2(-5,-15),tip+Vector2(-5,-30),tip+Vector2(5,-30),tip+Vector2(5,-15),tip+Vector2(13,-15)])
	var outline: PackedVector2Array=points.duplicate()
	outline.append(points[0])
	Batched.polygon(main,points,YELLOW)
	Batched.polyline(main,outline,TAPE_INK,2.0,true)

## #1223: the instruction names a machine, so the marked machine carries that name.
func draw_name(rect: Rect2, text: String) -> void:
	var font: Font=main.font
	var size: int=15+main.floor_text_extra()
	var extent: Vector2=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
	var box: Rect2=Rect2(Vector2(rect.get_center().x-extent.x*0.5-8.0,rect.end.y+10.0),extent+Vector2(16,8))
	main.draw_rect(box.grow(2.0),TAPE_INK)
	main.draw_rect(box,YELLOW)
	main.draw_string(font,box.position+Vector2(8,4+font.get_ascent(size)),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,UiTheme.INK)

## Taped diamond on the floor tile where the machine should go.
func draw_tile(tile: Vector2i) -> void:
	var c: Vector2=main.floor_camera.iso(Vector2(tile))
	var z: float=main.zoom
	var ring=PackedVector2Array([c+Vector2(0,-16)*z,c+Vector2(32,0)*z,c+Vector2(0,16)*z,c+Vector2(-32,0)*z,c+Vector2(0,-16)*z])
	Batched.polygon(main,ring.slice(0,4),Color(YELLOW,0.18))
	Batched.polyline(main,ring,TAPE_INK,5.0,true)
	Batched.polyline(main,ring,YELLOW,3.0,true)

func draw_bubble(aim: Dictionary) -> void:
	var text: String=speech()
	if text.is_empty(): return
	var font: Font=main.font
	var size: int=maxi(15,main.hud.least_text)  # #62: readable in a small window
	var across: float=BUBBLE_WIDTH*size/15.0
	var wrapped: Vector2=font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,across,size)
	var box_size: Vector2=wrapped+Vector2(24,20)
	var view: Vector2=main.get_viewport_rect().size
	var anchor: Vector2=aim.rect.get_center() if aim.kind!="none" else Vector2(view.x*0.5,view.y*0.35)
	# Beside the target: below a HUD button (it sits at the top), to the right of a machine, clamped inside the view.
	var spot: Vector2=Vector2(anchor.x+aim.rect.size.x*0.5+24.0,anchor.y-box_size.y*0.5) if aim.kind in ["station","tile"] else Vector2(anchor.x-box_size.x*0.5,(aim.rect.end.y+30.0) if aim.kind=="button" else anchor.y)
	if aim.has("card"): spot=Vector2(aim.card.position.x-box_size.x-24.0 if anchor.x>view.x*0.5 else aim.card.end.x+24.0,anchor.y-box_size.y*0.5)
	spot=Vector2(clampf(spot.x,8.0,view.x-box_size.x-8.0),clampf(spot.y,8.0,view.y-box_size.y-8.0))
	var box: Rect2=Rect2(spot,box_size)
	# The machine card opens over that spot, so then the bubble hangs below the machine and its name, or below the tile.
	var card: Control=main.hud.worker_card
	if aim.kind in ["station","tile"] and card.visible and card.get_global_rect().intersects(box):
		aim={"kind":"button","rect":aim.rect.grow_side(SIDE_BOTTOM,36.0 if aim.kind=="station" else 0.0)}
		box.position=Vector2(clampf(anchor.x-box_size.x*0.5,8.0,view.x-box_size.x-8.0),aim.rect.end.y+30.0)
	# The tail points from the bubble at the marked target.
	if aim.has("card"):
		var edge: float=box.end.x if spot.x<anchor.x else box.position.x
		var middle: float=box.get_center().y
		Batched.polygon(main,PackedVector2Array([Vector2(aim.card.position.x if spot.x<anchor.x else aim.card.end.x,anchor.y),Vector2(edge,middle-10.0),Vector2(edge,middle+10.0)]),TAPE_INK)
	elif aim.kind in ["station","tile"]:
		var cy: float=box.get_center().y
		Batched.polygon(main,PackedVector2Array([Vector2(aim.rect.end.x+4.0,anchor.y),Vector2(box.position.x,cy-10.0),Vector2(box.position.x,cy+10.0)]),TAPE_INK)
	elif aim.kind=="button":
		var cx: float=clampf(anchor.x,box.position.x+16.0,box.end.x-16.0)
		Batched.polygon(main,PackedVector2Array([Vector2(anchor.x,aim.rect.end.y+6.0),Vector2(cx-10.0,box.position.y),Vector2(cx+10.0,box.position.y)]),TAPE_INK)
	bubble=box.grow(2.0)
	main.draw_rect(bubble,TAPE_INK)
	main.draw_rect(box,UiTheme.CREAM)
	main.draw_rect(Rect2(box.position,Vector2(6,box.size.y)),YELLOW)
	main.draw_multiline_string(font,box.position+Vector2(16,10+font.get_ascent(size)),text,HORIZONTAL_ALIGNMENT_LEFT,across,size,-1,UiTheme.INK)

## The foreman's words as an accessible node, so a screen reader hears each instruction and confirmation.
func update_reader() -> void:
	if main.ui==null: return
	if reader==null or not is_instance_valid(reader):
		reader=Control.new()
		reader.name="ForemanSpeech"
		reader.mouse_filter=Control.MOUSE_FILTER_IGNORE
		reader.size=Vector2.ZERO
		main.ui.add_child(reader)
	var text: String=speech()
	if reader.tooltip_text!=text: UiTheme.set_accessible(reader,L.t("Shift foreman"),text)
