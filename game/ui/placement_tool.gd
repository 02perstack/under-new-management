extends RefCounted
const Batched=preload("res://game/render/batched.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

## Build and placement mode: machine build/move/dismantle, the catalogue and site placement tools,
## blueprint templates and layout history steps.
## Split out of main.gd as a pure refactor: `main` is the floor scene (main.gd); every
## main.gd member is reached through it. Callers outside keep using main.gd, which forwards.
## #80: the *_plan previews take the model and plain values only; update_* apply their result to the screen.

const RefusalAdvice = preload("res://game/ui/refusal_advice.gd")
const SitePlacement = preload("res://game/sim/site_placement.gd")
const RoomWorksUi = preload("res://game/ui/room_works_ui.gd")
const RoomWorks = preload("res://game/sim/room_works.gd")
const Openings = preload("res://game/sim/wall_openings.gd")
const L = preload("res://game/ui/localization.gd")
const SmallFloor = preload("res://game/ui/small_floor_ui.gd")
const UsedParts = preload("res://game/ui/used_parts.gd")
const Builder = preload("res://game/ui/builder_actions.gd")
const Words = preload("res://game/ui/device_words.gd")

var main
var selecting_region: bool=false
var region_start: Vector2i=Vector2i(-1,-1)
## What a click on the floor does while things are chosen for a builder action: "add", "box" (two corners), "take" or "".
var choosing: String=""
var paste_source: Dictionary={}
var paste_turns: int=0
## The tiles of a copied room or zone in the hand, from its corner. It is put down whole instead of painted (#1901).
var copied: Array=[]
## #37: the unfinished edit held while the player is out of Build.
var planned: Dictionary={}
## The tile on which a finger was shown what it holds.
var shown_at: Vector2i=NOWHERE
const NOWHERE:=Vector2i(-9999,-9999)
const PLAN_FIELDS=["build_kind","moving","build_footprint","pending_template","site_build_id","site_size","site_moving","pending_paste","placement_rotation"]


func _init(host) -> void:
	main=host


## The bar opens the shelf of one kind of machine; nothing is in hand, or can be bought, until a card is chosen.
func open_family(kind: int) -> void:
	var again: bool=main.hud.shelf.family==kind
	cancel_tool()
	if not again: main.hud.shelf.family=kind
	main.refresh()


## In Build the hint is the one line about the tool in hand, so the notice line keeps the last answer.
func open_room_works(uid: int) -> void:
	RoomWorksUi.open(main,func(): return main.model,uid,func(said: String, began: bool):
		main.set_status(said)
		if began: main.workshop_audio.play_cue("placement")
		main.refresh()
		main.queue_redraw(),begin_pull.bind(uid),func():
		main.refresh()
		main.queue_redraw(),main.run_on_to_works)


## #1936: the room whose walls are being pulled: {"uid", "from", "to"} as [x, y, width, height]; {} when none is. The
## rotation of the tool in hand says which wall, in the order of SitePlacement.SERVICE: bottom, left, top, right.
const PULL="pull"
var pulling: Dictionary={}


func begin_pull(uid: int) -> void:
	if not main.build_mode: set_build_mode(true)
	cancel_tool()
	var room: Dictionary=RoomWorks.room_of(main.model.s,RoomWorks.room_item(main.model.s,uid))
	if room.is_empty(): return
	pulling={"uid":uid,"from":room.bounds.map(func(part): return int(part)),"to":room.bounds.map(func(part): return int(part))}
	main.site_build_id=PULL
	main.placement_rotation=3
	update_placement()
	main.refresh()


## The wall nearest to the tile that was pressed.
func take_wall(cell: Vector2i) -> void:
	var t: Array=pulling.to
	var point:=Vector2(cell)
	var low:=Vector2(t[0]-0.5,t[1]-0.5)
	var high:=low+Vector2(t[2],t[3])
	var ends: Array=[[Vector2(low.x,high.y),high],[low,Vector2(low.x,high.y)],[low,Vector2(high.x,low.y)],[Vector2(high.x,low.y),high]]
	var far: Array=ends.map(func(wall): return Geometry2D.get_closest_point_to_segment(point,wall[0],wall[1]).distance_to(point))
	if far[main.placement_rotation%4]>far.min()+0.01: main.placement_rotation=far.find(far.min())
	pulling.press=cell
	pulling.start=t.duplicate()
	update_placement()


func pull_to(cell: Vector2i) -> void:
	if not pulling.has("press"): return
	pulling.to=pulling.start.duplicate()
	push_wall((cell-pulling.press)[0 if main.placement_rotation%2==1 else 1]*(1 if main.placement_rotation%4 in [0,3] else -1))


## Moves the chosen wall out by so many tiles, or in when it is less than 0, as far as the site and the size limit allow.
func push_wall(tiles: int) -> void:
	var side: int=main.placement_rotation%4
	var along: int=1 if side in [0,2] else 0
	var t: Array=pulling.to
	var room_left: int=t[along] if side in [1,2] else [main.model.site_width(),main.model.site_height()][along]-t[along]-t[along+2]
	var by: int=clampi(tiles,1-t[along+2],maxi(0,mini(room_left,SitePlacement.MAX_AREA-t[along+2])))
	if side in [1,2]: t[along]-=by
	t[along+2]+=by
	update_placement()


func pull_text(offer: Dictionary) -> String:
	var text: String=L.f("New size %d × %d tiles",[pulling.to[2],pulling.to[3]])+" · "+(str(offer.summary) if offer.ok else str(offer.error))
	return text+" "+Words.say("Drag a wall, or choose one with R and move it with [ and ]. Build starts the work.")


func build_pull() -> void:
	var said: String=RoomWorks.start(main.model,int(pulling.uid),"resize",pulling.to)
	if RoomWorks.succeeded(main.model):
		main.workshop_audio.play_cue("placement")
		cancel_tool()
		main.set_status(said)
	else: main.refuse(said)
	main.refresh()
	main.queue_redraw()


func say(message: String) -> void:
	message=SmallFloor.said(main.model,message)
	if main.build_mode: main.build_hint.text=message
	else: main.set_status(message)


func choose_machine_hint() -> String:
	return Words.say("Choose a machine. Press %s for keyboard placement.",[OS.get_keycode_string(main.shell.floor_shortcut())])


func set_build_mode(enabled: bool, checkpoint: bool=true) -> void:
	if main.keyboard_floor: main.floor_camera.set_keyboard_floor(false)
	if main.build_mode and not enabled:
		keep_plan()
		if checkpoint and main.shell.session_open: main.save_game(3)
	var entering: bool=enabled and not main.build_mode
	var resumes: bool=not enabled and main.build_mode and checkpoint and paused_clock and not main.session_ended()
	if entering: paused_clock=main.running
	elif not enabled: paused_clock=false
	main.build_mode=enabled
	cancel_tool()
	if not enabled and main.selected.items.size()>1: main.selected_station=-1
	if enabled:
		if main.hud!=null: main.hud.close_panels()
		main.running=false
		main.walking=false
	main.mode_button.text=L.t("Live floor" if enabled else "Build")
	main.mode_button.tooltip_text=L.t("Return to the live factory floor" if enabled else "Open the Build controls")
	main.build_hint.visible=enabled
	main.build_hint.text=choose_machine_hint()
	main.mission.visible=not enabled
	for tool in main.build_tools: tool.visible=enabled
	if not enabled and main.build_catalogue!=null: main.build_catalogue.hide()
	if entering: resume_plan()
	if main.hud!=null and main.hud.compact: main.layout_floor_toolbar()  # #62: a small window gives Live floor a wider button
	if entering and paused_clock: main.set_status("Paused to build. The clock starts again when you leave Build.")
	if resumes:
		main.running=true
		main.clear_pause_notice()
	main.refresh()


## Build stopped a running clock, so leaving it starts the clock again.
var paused_clock: bool=false


func keep_plan() -> void:
	planned={}
	if paste_source.has("move") or not pulling.is_empty(): return
	if main.build_kind<0 and not main.moving and not site_tool_active() and main.pending_paste.is_empty(): return
	for field in PLAN_FIELDS: planned[field]=main.get(field)
	planned.merge({"model":main.model,"station":main.selected_station,"paste_source":paste_source,"paste_turns":paste_turns,"copied":copied})


## A plan belongs to its session, and a move to the machine that was selected for it.
func resume_plan() -> void:
	var plan: Dictionary=planned
	planned={}
	if plan.is_empty() or not is_same(plan.model,main.model) or (plan.moving and plan.station!=main.selected_station): return
	for field in PLAN_FIELDS: main.set(field,plan[field])
	paste_source=plan.paste_source
	paste_turns=plan.paste_turns
	copied=plan.copied
	update_placement()


## A finger cannot rest on a tile, so its first tap shows what it holds there, with the price and whether it fits; the second
## tap on that tile places it (#2182). Returns whether this tap only shows.
func shows_first(cell: Vector2i) -> bool:
	if not hands_full() or selecting_region or not main.model.floor_has(cell) or (cell==shown_at and cell==main.hover): return false
	if main.keyboard_floor: main.floor_camera.set_keyboard_floor(false)
	shown_at=cell
	main.hover=cell
	update_placement()
	return true


func begin_build(kind: int) -> void:
	shown_at=NOWHERE
	main.running=false
	main.walking=false
	main.build_kind=kind
	main.moving=false
	main.placement_rotation=0
	update_placement()
	main.refresh()


func dismantle_selected() -> void:
	main.running=false
	cancel_tool()
	if main.selected.items.size()>1:
		dismantle_together()
		return
	if main.selected_item>=0 and main.selected_station<0:
		var chosen: int=SitePlacement.find(main.model.s,main.selected_item)
		if chosen>=0 and main.model.s.site_items[chosen].effect=="room":
			open_room_works(main.selected_item)
			return
		var item_result: String=SitePlacement.dismantle(main.model,main.selected_item)
		if SitePlacement.succeeded(main.model):
			main.selected_item=-1
			main.set_status(item_result)
		else: main.refuse(item_result)
		main.refresh()
		return
	var result: String=main.model.dismantle_station(main.selected_station)
	if result.begins_with("Dismantled"):
		main.selected_station=-1
		main.set_status(result)
	else: main.refuse(result)
	main.refresh()


## #14: shown before the Dismantle button is pressed.
func preview_removal() -> void:
	if main.selected_station<0 and main.selected_item<0: return
	var text: String=SitePlacement.removal_text(SitePlacement.removal_preview(main.model,main.selected_station,main.selected_item))
	main.station_dismantle_button.tooltip_text=text
	main.set_status(text)


func begin_move() -> void:
	if main.selected_station<0:
		main.refuse("Select a station on the factory floor first.")
		return
	main.running=false
	main.walking=false
	shown_at=NOWHERE
	main.build_kind=-1
	main.moving=true
	main.placement_rotation=main.model.s.stations[main.selected_station].get("rotation",0)
	update_placement()
	main.refresh()


func cancel_tool() -> void:
	shown_at=NOWHERE
	selecting_region=false
	choosing=""
	painted.clear()
	copied=[]
	if main.hud!=null and main.hud.shelf!=null: main.hud.shelf.family=-1
	region_start=Vector2i(-1,-1)
	sure=[]
	pulling={}
	paste_source={}
	paste_turns=0
	main.build_kind=-1
	main.moving=false
	main.build_footprint=Vector2i.ONE
	main.pending_template=[]
	main.site_build_id=""
	main.site_moving=-1
	main.pending_paste={}
	main.placement_preview={}
	main.placement_findings=[]
	if main.build_mode: main.build_hint.text=choose_machine_hint()
	main.queue_redraw()


## #69: Escape and Cancel say what happened. cancel_tool stays silent for the paths that report their own result.
func cancel_by_player() -> void:
	var message: String=""
	if main.moving: message="Move cancelled. The machine stays where it was."
	elif main.build_kind>=0 or site_tool_active(): message="Placement cancelled. Nothing more will be placed or charged."
	cancel_tool()
	if not message.is_empty(): main.set_status(L.t(message))


func update_placement() -> void:
	if selecting_region:
		update_region_hint()
		main.queue_redraw()
		return
	if not main.pending_paste.is_empty():
		update_paste_preview()
		return
	if site_tool_active():
		update_site_placement()
		return
	if not main.moving and main.build_kind<0: return
	var kind: int=main.model.s.stations[main.selected_station].kind if main.moving else main.build_kind
	var plan: Dictionary=machine_plan(main.model,kind,main.hover,main.placement_rotation,Vector2i.ONE if main.moving else main.build_footprint,
		main.selected_station if main.moving else -1,[] if main.moving else main.pending_template)
	main.placement_error=plan.error
	main.placement_preview=plan.preview
	main.placement_findings=plan.findings
	var cost: int=SitePlacement.MOVE_COST if main.moving else (int(main.pending_template[8]) if main.pending_template.size()>8 else int(main.model.PRICES[kind]))
	var message: String=L.f("Moving costs %s",L.money(cost)) if main.moving else L.money(cost)
	if not main.model.floor_has(main.hover): message+=". "+L.t("Choose a floor tile.")
	elif not main.placement_error.is_empty(): message=L.f("Blocked: %s",RefusalAdvice.add(L.dynamic(main.placement_error)))
	else:
		message=L.f("Fits. %s.",message)
		for finding in main.placement_preview.get("services",[]): message+=" "+L.dynamic(str(finding.text))
		message+=" "+Words.say("%s · %s rotates",[Words.say("Enter places" if main.keyboard_floor else "Click to place"),OS.get_keycode_string(main.shell.shortcut("rotate"))])
		if main.build_kind>=0 and Words.hand=="keys": message+=" · "+L.t("Shift places more")
	if main.moving and not main.placement_error.is_empty(): message=L.f("Moving costs %s",L.money(cost))+". "+message
	say(message)
	main.queue_redraw()


## `moving` is the station being relocated (-1 for a new machine); `template` is the catalogue row or [].
static func machine_plan(model, kind: int, cell: Vector2i, rotation: int, footprint: Vector2i, moving: int, template: Array) -> Dictionary:
	var price: int=int(template[8]) if template.size()>8 else -1
	var error: String=model.place(kind,cell,moving,rotation,true,footprint,price)
	if error.is_empty(): error=SitePlacement.machine_blocker(model,cell,rotation,footprint,moving)
	var preview: Dictionary={}
	var findings: Array=[]
	if model.floor_has(cell):
		preview=SitePlacement.machine_preview(model,kind,cell,rotation,footprint,moving,price,str(template[0]) if not template.is_empty() else "")
		findings=SitePlacement.overlay_findings(model,preview)
	return {"error":SmallFloor.said(model,error),"preview":preview,"findings":findings}


func layout_history_step(forward: bool) -> void:
	main.set_status(SitePlacement.redo(main.model) if forward else SitePlacement.undo(main.model))
	main.selected_station=-1
	cancel_tool()
	main.refresh()


func open_build_catalogue(start_tab: String="") -> void:
	if main.keyboard_floor: main.floor_camera.set_keyboard_floor(false,false)
	if not main.build_mode: set_build_mode(true)
	elif main.hud!=null: main.hud.close_panels()
	main.build_catalogue.open(start_tab)


## Starts floor placement for a catalogue template row from planner_equipment_templates.all_process().
func begin_catalogue_build(spec: Array) -> void:
	if not main.build_mode: set_build_mode(true)
	cancel_tool()
	begin_build(int(spec[1]))
	main.build_footprint=Vector2i(clampi(int(spec[2]),1,6),clampi(int(spec[3]),1,6))
	main.pending_template=spec.duplicate()
	update_placement()
	main.build_hint.text=Words.say("Placing %s (%d × %d tiles). Click a tile or press %s for the floor cursor; R rotates.",[spec[0],main.build_footprint.x,main.build_footprint.y,OS.get_keycode_string(main.shell.floor_shortcut())])
	main.refresh() # begin_build() refreshed before the machine was in hand, which left the picture shelf over the floor


func site_tool_active() -> bool:
	return not main.site_build_id.is_empty() or main.site_moving>=0


func site_tool_id() -> String:
	if main.site_moving>=0:
		var index: int=SitePlacement.find(main.model.s,main.site_moving)
		return str(main.model.s.site_items[index].id) if index>=0 else ""
	return main.site_build_id


## Starts floor placement for a non-machine catalogue item (storage, handling, packing, room or site item).
func begin_site_build(id: String) -> void:
	if not main.build_mode: set_build_mode(true)
	cancel_tool()
	main.running=false
	main.walking=false
	main.site_build_id=id
	main.site_size=SitePlacement.default_size(id)
	main.placement_rotation=0
	main.selected_item=-1
	main.selected_station=-1
	update_placement()
	if Openings.KINDS.has(id):
		main.build_hint.text=Words.say("Click a floor tile beside a wall. R or a right click chooses the next wall.")
		main.refresh()
		return
	var dims: Vector2i=SitePlacement.footprint(id,0,main.site_size)
	main.build_hint.text=Words.say(SitePlacement.TEXT.placing,[L.row_text(SitePlacement.row(id),"name"),dims.x,dims.y,
		L.money(SitePlacement.price(id,dims)),OS.get_keycode_string(main.shell.floor_shortcut())])
	if drawable() and not main.keyboard_floor: main.build_hint.text=draw_hint()
	main.refresh()


func update_site_placement() -> void:
	var id: String=site_tool_id()
	if id.is_empty():
		cancel_tool()
		return
	if id==PULL:
		var offer: Dictionary=RoomWorks.quote(main.model,int(pulling.uid),"resize",pulling.to)
		main.placement_error=offer.error
		say(pull_text(offer))
		main.queue_redraw()
		return
	if Openings.KINDS.has(id):
		main.placement_rotation=Openings.turn_to_wall(main.model,main.hover,main.placement_rotation)
		if sure!=[main.hover,main.placement_rotation]: sure=[]
		var found: Dictionary=Openings.offer(main.model,id,main.hover,main.placement_rotation)
		main.placement_error=found.error
		say(opening_text(id,found))
		main.queue_redraw()
		return
	var plan: Dictionary=site_plan(main.model,id,main.hover,main.placement_rotation,main.site_size,main.site_moving,copied_at(main.hover))
	main.placement_error=plan.error
	say(draw_hint() if drawable() and not main.keyboard_floor else str(plan.message))
	main.queue_redraw()


## G-134: a room takes two steps with the mouse, so the hint names both.
func draw_hint() -> String:
	return L.f("%s · %s a tile. Paint its tiles on the floor, then press Build.",[L.row_text(SitePlacement.row(main.site_build_id),"name"),L.money(SitePlacement.price(main.site_build_id,Vector2i.ONE))])


static func site_plan(model, id: String, cell: Vector2i, rotation: int, size: Vector2i, moving: int, tiles: Array=[]) -> Dictionary:
	var error: String=SitePlacement.check(model,id,cell,rotation,size,moving,tiles)
	var dims: Vector2i=SitePlacement.dims_for(model,id,cell,rotation,size)
	var cost: int=SitePlacement.MOVE_COST if moving>=0 else SitePlacement.price(id,dims if tiles.is_empty() else Vector2i(tiles.size(),1))
	if error.is_empty() and model.s.cash<cost: error=L.t("Insufficient cash for this change. Wait for customer payments or choose a cheaper option.")
	var name: String="%s · %s" % [L.row_text(SitePlacement.row(id),"name"),L.money(cost)]
	var message: String=Words.say(SitePlacement.TEXT.ready,[name]) if error.is_empty() else L.f(SitePlacement.TEXT.blocked,RefusalAdvice.add(L.t(error)))
	if error.is_empty() and model.floor_has(cell): message+="  ·  "+SitePlacement.site_preview_text(SitePlacement.site_preview(model,id,cell,rotation,size,moving))
	return {"error":error,"message":message}


## The door that a second click walls up, as [tile, rotation] (#1935).
var sure: Array=[]


func opening_text(id: String, found: Dictionary) -> String:
	if not found.error.is_empty(): return L.f("Blocked: %s",found.error)
	if not found.closes: return L.f("Fits. %s.","%s · %s" % [L.t(Openings.KINDS[id].name),L.money(found.cost)])+" "+Words.say("R or a right click chooses the next wall.")
	if found.warning.is_empty(): return Words.say("Click to wall up this window for %s.",[L.money(found.cost)])
	return found.warning+" "+Words.say("Click again to wall it up for %s." if not sure.is_empty() else "Click twice to wall it up for %s.",[L.money(found.cost)])


## A door or window keeps its tool in hand, so several go in one after another.
func place_opening(cell: Vector2i) -> void:
	var id: String=main.site_build_id
	main.placement_rotation=Openings.turn_to_wall(main.model,cell,main.placement_rotation)
	var found: Dictionary=Openings.offer(main.model,id,cell,main.placement_rotation)
	if not found.warning.is_empty() and sure!=[cell,main.placement_rotation]:
		sure=[cell,main.placement_rotation]
		main.refuse(opening_text(id,found))
		say(opening_text(id,found))
		return
	sure=[]
	var walks: Dictionary=SitePlacement.walks(main.model)
	var message: String=Openings.place(main.model,id,cell,main.placement_rotation)
	if SitePlacement.succeeded(main.model):
		main.workshop_audio.play_cue("placement")
		main.floor_camera.pop_cost(cell,found.cost)
		main.set_status(with_detour(message,walks))
		say(message)
	else: main.refuse(message)
	main.refresh()
	main.queue_redraw()


func place_site_item(cell: Vector2i) -> void:
	if not pulling.is_empty():
		build_pull()
		return
	if Openings.KINDS.has(main.site_build_id):
		place_opening(cell)
		return
	var message: String
	var cash: float=main.model.s.cash
	var walks: Dictionary=SitePlacement.walks(main.model)
	if main.site_moving>=0: message=SitePlacement.move(main.model,main.site_moving,cell,main.placement_rotation)
	else: message=SitePlacement.place(main.model,main.site_build_id,cell,main.placement_rotation,main.site_size,copied_at(cell))
	if SitePlacement.succeeded(main.model):
		main.workshop_audio.play_cue("placement")
		main.floor_camera.pop_cost(cell,cash-float(main.model.s.cash))
		if main.site_moving>=0 or not Input.is_key_pressed(KEY_SHIFT): cancel_tool()
		main.set_status(with_detour(message,walks))
	else: main.refuse(message)
	main.refresh()


## G-135: what a change did to the walks, after its own message.
func with_detour(message: String, before: Dictionary) -> String:
	var longer: String=SitePlacement.detour(before,SitePlacement.walks(main.model))
	return message if longer.is_empty() else L.dynamic(message)+" "+longer+" "+L.t("Undo takes it back.")


## Tiles painted for the room being drawn: drags add, right or Ctrl drags erase, Build places them.
var painted: Dictionary={}


func paint(area: Rect2i, erase: bool) -> void:
	var next: Dictionary=painted.duplicate()
	for cell in SitePlacement.cells_of(area.position,area.size):
		if erase: next.erase(cell)
		elif main.model.floor_has(cell): next[cell]=true
	var span: Rect2i=span_of(next.keys())
	if span.size.x>SitePlacement.MAX_AREA or span.size.y>SitePlacement.MAX_AREA:
		main.refuse(L.f("Areas are 1 to %d tiles per side.",SitePlacement.MAX_AREA))
		return
	painted=next
	main.site_size=Vector2i.ONE
	var message: String=Words.say("%d tiles · %s. Click or drag to add, right-click or Ctrl to erase, then Build.",[painted.size(),L.money(paint_price())])
	if painted.is_empty(): message=Words.say("Click or drag on the floor to paint the room.")
	else:
		var error: String=paint_error()
		if not error.is_empty(): message=L.f("Blocked: %s",error)
		else:
			# G-135: tried on a copy, so a wall across the only route is known before it is paid for.
			var sample=main.model.copy_model()
			SitePlacement.place(sample,main.site_build_id,span.position,0,span.size,painted.keys())
			message=(SitePlacement.detour(SitePlacement.walks(main.model),SitePlacement.walks(sample))+" "+message).strip_edges()
	main.build_hint.text=message
	main.refresh()
	main.queue_redraw()


static func span_of(cells: Array) -> Rect2i:
	if cells.is_empty(): return Rect2i()
	var low: Vector2i=cells[0]
	var high: Vector2i=cells[0]
	for cell in cells:
		low=low.min(cell)
		high=high.max(cell)
	return Rect2i(low,high-low+Vector2i.ONE)


func paint_price() -> int:
	return SitePlacement.price(main.site_build_id,Vector2i(painted.size(),1))


func paint_error() -> String:
	var span: Rect2i=span_of(painted.keys())
	return SitePlacement.check(main.model,main.site_build_id,span.position,0,span.size,-1,painted.keys())


func build_painted() -> void:
	if painted.is_empty(): return
	var span: Rect2i=span_of(painted.keys())
	var cash: float=main.model.s.cash
	var walks: Dictionary=SitePlacement.walks(main.model)
	var message: String=SitePlacement.place(main.model,main.site_build_id,span.position,0,span.size,painted.keys())
	if SitePlacement.succeeded(main.model):
		main.workshop_audio.play_cue("placement")
		main.floor_camera.pop_cost(span.get_center(),cash-float(main.model.s.cash))
		painted.clear()
		if not Input.is_key_pressed(KEY_SHIFT): cancel_tool()
		main.set_status(with_detour(message,walks))
	else: main.refuse(message)
	main.refresh()


func copied_at(cell: Vector2i) -> Array: return copied.map(func(tile): return cell+tile)


## A resizable area that is being painted (not moved, and no copy).
func drawable() -> bool:
	return copied.is_empty() and not main.site_build_id.is_empty() and main.site_moving<0 and SitePlacement.resizable(main.site_build_id)


func resize_site_tool(step: Vector2i) -> void:
	if not pulling.is_empty(): push_wall(step.x+step.y)
	if main.site_build_id.is_empty() or not SitePlacement.resizable(main.site_build_id): return
	if not copied.is_empty() and copied.size()<main.site_size.x*main.site_size.y:
		main.refuse("A copied shape keeps its shape and size.")
		return
	main.site_size=Vector2i(clampi(main.site_size.x+step.x,1,SitePlacement.MAX_AREA),clampi(main.site_size.y+step.y,1,SitePlacement.MAX_AREA))
	if not copied.is_empty(): copied=SitePlacement.cells_of(Vector2i.ZERO,main.site_size)
	update_placement()


func select_site_item(uid: int, previous: int=-1) -> void:
	var index: int=SitePlacement.find(main.model.s,uid)
	if index<0: return
	var item: Dictionary=main.model.s.site_items[index]
	var again: bool=previous==uid
	main.selected_item=uid
	if item.effect=="room":
		main.set_status(Words.say(SitePlacement.TEXT.room_selected,[SitePlacement.shown_label(item),L.money(SitePlacement.MOVE_COST)]))
		main.refresh()
		main.queue_redraw()
		if again: open_room_works(uid)
		return
	main.set_status(Words.say(SitePlacement.TEXT.selected,[SitePlacement.shown_label(item),
		L.money(SitePlacement.refund(item)),L.money(SitePlacement.MOVE_COST)])+"  ·  "+SitePlacement.removal_text(SitePlacement.removal_preview(main.model,-1,uid)))
	main.refresh()
	main.queue_redraw()


func begin_site_move() -> void:
	var index: int=SitePlacement.find(main.model.s,main.selected_item)
	if index<0: return
	var item: Dictionary=main.model.s.site_items[index]
	var uid: int=main.selected_item
	cancel_tool()
	main.site_moving=uid
	main.site_size=Vector2i(int(item.size[0]),int(item.size[1]))
	main.placement_rotation=int(item.rotation)
	update_placement()
	main.set_status(Words.say(SitePlacement.TEXT.moving,[SitePlacement.shown_label(item)]))


func apply_catalogue_template(spec: Array) -> void:
	var station: Dictionary=main.model.s.stations.back()
	station.merge({"name":str(spec[0]),"process_minutes":int(spec[4]),"max_workpiece":{"kg":int(spec[5]),"cm":int(spec[6])},
		"output_buffer":clampi(int(spec[7]),0,8)},true)
	if not main.model.layout_history.is_empty() and main.model.layout_history.back().removed<0:
		main.model.layout_history.back().after=main.model.s.stations.duplicate(true)


# ---------------------------------------------------------------- Copy, paste and starter cells (HF-23, PX-032)

const LayoutTools=preload("res://game/planner/layout_tools.gd")

## Ctrl+C: the selected machine becomes a one-machine partial blueprint on the clipboard.
func copy_selected() -> String:
	if main.selected_station<0: return main.set_status_text(L.t("Select a machine to copy."))
	main.clipboard=LayoutTools.copy_station(main.model,main.selected_station)
	return main.set_status_text(Words.say("Copied %s. Ctrl+V pastes it at a floor tile.",[main.clipboard.name]))

## #1901: a copy of what is under the pointer or the floor cursor, in the hand: a machine, or an item or room of the site.
func take_copy() -> String:
	for index in main.model.s.stations.size():
		if main.hover not in main.model.station_cells(main.model.s.stations[index]): continue
		main.clipboard=LayoutTools.copy_station(main.model,index)
		return begin_paste(main.clipboard,UsedParts.of(main.model.s.stations[index]))
	var found: int=SitePlacement.find(main.model.s,SitePlacement.item_at(main.model.s,main.hover))
	if found<0: return main.set_status_text(L.t("Nothing stands there to copy."))
	return take_item(main.model.s.site_items[found])

func take_item(item: Dictionary) -> String:
	begin_site_build(str(item.id))
	main.site_size=Vector2i(int(item.size[0]),int(item.size[1]))
	if SitePlacement.resizable(str(item.id)): copied=SitePlacement.item_cells(item).map(func(tile): return tile-main.model.cell_vec(item.cell))
	main.placement_rotation=int(item.rotation)
	update_placement()
	return main.build_hint.text

# ---------------------------------------------------------------- The builder actions on the floor (#1910)

## Something is in the hand, or a rectangle is being drawn.
func hands_full() -> bool: return main.build_kind>=0 or main.moving or site_tool_active() or not main.pending_paste.is_empty() or selecting_region

## Carries out one action of builder_actions.gd. `pressed` means a button, so nothing is under the pointer yet.
## Returns whether there was something to do.
func act(action: String, pressed: bool=false) -> bool:
	if action in ["undo","redo"]:
		layout_history_step(action=="redo")
		return true
	if action=="turn" and hands_full():
		main.floor_camera.rotate_tool()
		return true
	if not main.build_mode and pressed: set_build_mode(true)
	if not main.build_mode: return false
	if action in Builder.ON_PLAN:
		var on: bool=choosing!=action
		cancel_tool()
		if action=="take" and not pressed: take_copy()
		elif on and action=="box": begin_region_capture()
		elif on: main.build_hint.text=Words.say("Choose things one by one. A second click takes one out again." if action=="add" else "Choose what to copy.")
		if on and (action!="take" or pressed): choosing=action
		main.refresh()
		return true
	if hands_full() or main.selected.items.is_empty(): return false
	var station: int=main.selected_station
	var item: int=SitePlacement.find(main.model.s,main.selected_item)
	match action:
		"move","turn":
			if station>=0:
				if action=="turn": main.hover=main.model.cell_vec(main.model.s.stations[station].cell)
				begin_move()
			elif item>=0:
				if action=="turn": main.hover=main.model.cell_vec(main.model.s.site_items[item].cell)
				begin_site_move()
			else: hold_together(true,action=="turn")
			if action=="turn" and hands_full(): main.floor_camera.rotate_tool()
		"copy":
			if station>=0:
				copy_selected()
				begin_paste(main.clipboard,UsedParts.of(main.model.s.stations[station]))
			elif item>=0: take_item(main.model.s.site_items[item])
			else: hold_together(false,false)
		"remove": dismantle_selected()
	return true

## A click or Enter on a tile while things are chosen one by one.
func choose(cell: Vector2i) -> void:
	main.hover=cell
	if choosing=="take": take_copy()
	else: add_at(cell)
	main.refresh()

## Adds the machine on this tile to what is selected, or takes it out.
func add_at(cell: Vector2i) -> void:
	var index: int=main.floor_camera.station_on(cell)
	if index<0:
		main.refuse(Words.say("Only machines can be selected together on the running floor. Click a room or another item alone."))
		return
	main.selected_item=-1
	main.selected.toggle([["stations",index]])
	say_selected()

func say_selected() -> void:
	main.set_status(L.f("Selected: %d",[main.selected.items.size()]))
	main.queue_redraw()

func chosen_machines() -> Array:
	var indices: Array=main.selected.items.map(func(pair): return pair[1])
	indices.sort()
	return indices

## The selected machines in the hand, as a copy with the links between them or to be moved.
func hold_together(moves: bool, at_home: bool) -> void:
	var chosen: Array=chosen_machines()
	var area=Rect2i(main.model.service_cell(chosen[0]),Vector2i.ONE)
	for index in chosen: for cell in main.model.station_cells(main.model.s.stations[index])+[main.model.service_cell(index)]: area=area.merge(Rect2i(cell,Vector2i.ONE))
	var names: String=", ".join(chosen.map(func(index): return L.dynamic(main.model.station_name(main.model.s.stations[index]))))
	var blueprint: Dictionary=LayoutTools.Partial.capture(main.model,names.left(48),area,chosen)
	if blueprint.is_empty():
		main.refuse("These machines cannot be held together. Choose fewer.")
		return
	if moves: blueprint.merge({"move":chosen,"links":[]},true)
	else: main.clipboard=blueprint
	if at_home: main.hover=area.position
	begin_paste(blueprint)
	main.refresh()

func dismantle_together() -> void:
	var chosen: Array=chosen_machines()
	chosen.reverse() # the last first, so that the numbers stay right
	var cash: float=main.model.s.cash
	var refused: String=main.model.layout_together(func(model):
		for index in chosen:
			var name: String=L.dynamic(model.station_name(model.s.stations[index]))
			var message: String=model.dismantle_station(index)
			if not message.begins_with("Dismantled"): return L.f("%s: %s",[name,L.dynamic(message)])
		return "")
	if refused.is_empty():
		main.selected_station=-1
		main.set_status(Words.say("Machines removed: %d. Resale credit: %s. Ctrl+Z brings them back.",[chosen.size(),L.money(int(main.model.s.cash-cash))]))
	else: main.refuse(refused)
	main.refresh()


## Ctrl+V or a starter cell: the next floor click (or Enter) places this blueprint with its corner there.
func begin_paste(blueprint: Dictionary, part: String="") -> String:
	if blueprint.is_empty() or not LayoutTools.valid_blueprint(blueprint): return main.set_status_text(L.t("Copy a machine or choose a starter cell first."))
	if not main.build_mode: set_build_mode(true)
	cancel_tool()
	main.running=false
	main.walking=false
	paste_source=blueprint.duplicate(true)
	if not part.is_empty(): paste_source.part=part # what the shelf calls it once it stands
	main.pending_paste=paste_source.duplicate(true)
	update_paste_preview()
	return main.status.text

func paste_at(cell: Vector2i) -> String:
	var blueprint: Dictionary=main.pending_paste
	var moves: bool=blueprint.has("move")
	var error: String=main.model.layout_together(func(model): return LayoutTools.move_together(model,blueprint,cell)) if moves else LayoutTools.paste_at(main.model,blueprint,cell)
	if not error.is_empty():
		main.refuse(L.dynamic(error))
		return main.status.text
	if blueprint.has("part"): UsedParts.add(blueprint.part)
	if Input.is_key_pressed(KEY_SHIFT) and not moves: update_paste_preview() # keeps it in hand, as for a machine from the shelf
	else: cancel_tool()
	main.workshop_audio.play_cue("placement")
	main.refresh()
	if moves: return main.set_status_text(Words.say("Moved %s. Ctrl+Z undoes the whole move.",[blueprint.name]))
	return main.set_status_text(Words.say("Placed %s. Ctrl+Z undoes the whole paste.",[blueprint.name]))

func begin_starter(id: String) -> String:
	return begin_paste(LayoutTools.starter_cell(id))


## Two floor corners select a reusable partial layout; selecting never edits simulation state.
func begin_region_capture() -> void:
	if not main.build_mode: set_build_mode(true)
	cancel_tool()
	main.running=false
	main.walking=false
	selecting_region=true
	update_region_hint()
	main.queue_redraw()

func region_area() -> Rect2i:
	if region_start.x<0: return Rect2i(main.hover,Vector2i.ONE)
	var low=Vector2i(mini(region_start.x,main.hover.x),mini(region_start.y,main.hover.y))
	return Rect2i(low,Vector2i(absi(main.hover.x-region_start.x)+1,absi(main.hover.y-region_start.y)+1))

func update_region_hint() -> void:
	var text=Words.say("Select the first corner. Click a tile or use the floor cursor and Enter; Escape cancels.")
	if region_start.x>=0:
		var area=region_area()
		text=Words.say("Rectangle %d × %d tiles. Select the opposite corner; Escape cancels.",[area.size.x,area.size.y])
	main.build_hint.text=text
	main.set_status(text)

func select_region_corner(cell: Vector2i) -> void:
	main.hover=cell
	if region_start.x<0:
		region_start=cell
		update_region_hint()
		main.queue_redraw()
		return
	var area=region_area()
	if choosing=="box":
		cancel_tool()
		main.selected_item=-1
		main.selected.items=range(main.model.s.stations.size()).filter(func(index): return main.model.station_cells(main.model.s.stations[index]).any(area.has_point)).map(func(index): return ["stations",index])
		if main.selected.items.is_empty(): main.set_status(L.t("Nothing stands in that box."))
		else: say_selected()
		main.refresh()
		return
	cancel_tool()
	if main.keyboard_floor: main.floor_camera.set_keyboard_floor(false,false)
	main.blueprint_panel.receive_region(area)

func rotate_paste() -> void:
	if int(paste_source.get("version",1))!=2: return
	var next_turns=(paste_turns+1)%4
	var rotated=LayoutTools.Partial.rotate(paste_source,next_turns)
	if rotated.is_empty():
		main.set_status(L.t("This rotation would put a linked service point outside the selection. Select a larger rectangle."))
		return
	paste_turns=next_turns
	main.pending_paste=rotated
	update_paste_preview()

func update_paste_preview() -> void:
	if main.pending_paste.is_empty(): return
	var plan: Dictionary=paste_plan(main.model,main.pending_paste,main.hover)
	main.placement_error=plan.error
	main.placement_preview=plan.preview
	var hint: String=plan.hint
	main.build_hint.text=hint
	main.set_status(hint)
	main.queue_redraw()

## Pastes into a copy, so the preview refuses exactly what the paste would.
static func paste_plan(model, blueprint: Dictionary, cell: Vector2i) -> Dictionary:
	var moves: bool=blueprint.has("move")
	var error: String=LayoutTools.move_together(model.copy_model(),blueprint,cell) if moves else LayoutTools.paste_at(model.copy_model(),blueprint,cell)
	var preview: Dictionary={"cost":SitePlacement.MOVE_COST*blueprint.move.size() if moves else LayoutTools.paste_cost(model,blueprint),"machines":blueprint.stations.size(),"links":blueprint.get("links",[]).size(),"zones":blueprint.get("zones",[]).size()}
	var detail: String=L.f("%d machines · %d links · %d zones · %s",[preview.machines,preview.links,preview.zones,L.money(preview.cost)])
	var hint: String=Words.say("Placing %s: %s. Click or Enter places; R rotates; Escape cancels.",[blueprint.name,detail])
	if int(blueprint.get("version",1))!=2: hint=Words.say("Placing %s for %s. Click a floor tile for its corner; Escape cancels.",[blueprint.name,L.money(preview.cost)])
	if not moves:
		for line in LayoutTools.Partial.sold_note(model,blueprint): hint+=" "+L.f(line[0],[line[1]])
	if moves: hint=Words.say("Moving %s: %s. Click or Enter places; R rotates; Escape cancels.",[blueprint.name,L.money(preview.cost)])
	if not error.is_empty(): hint+="  "+L.dynamic(error)
	return {"error":error,"preview":preview,"hint":hint}


func draw_area(area: Rect2i, color: Color) -> void:
	var corner=Vector2(area.position)-Vector2(0.5,0.5)
	var points=PackedVector2Array([main.iso(corner),main.iso(corner+Vector2(area.size.x,0)),main.iso(corner+Vector2(area.size)),main.iso(corner+Vector2(0,area.size.y)),main.iso(corner)])
	Batched.polyline(main,points,color,2.0,true)

func draw_blueprint_overlay() -> void:
	if main.selected.items.size()>1:
		for index in chosen_machines():
			if index>=main.model.s.stations.size(): continue
			for cell in main.model.station_cells(main.model.s.stations[index]):
				main.diamond(main.iso(Vector2(cell)),Color(UiTheme.FLOOR_GOLD,0.35),UiTheme.FLOOR_GOLD)
				main.floor_painter.mark_tile(main.iso(Vector2(cell)),"tick",UiTheme.FLOOR_GOLD)
	if selecting_region and main.model.floor_has(main.hover):
		draw_area(region_area(),UiTheme.FLOOR_GOLD)
		return
	if main.pending_paste.is_empty(): return
	var blueprint: Dictionary=main.pending_paste
	var color=UiTheme.FLOOR_TEAL if main.placement_error.is_empty() else Color("f28b82")
	if blueprint.has("size"): draw_area(Rect2i(main.hover,Vector2i(int(blueprint.size[0]),int(blueprint.size[1]))),color)
	for station in blueprint.stations:
		var positioned=station.duplicate(true)
		positioned.cell=[main.hover.x+int(station.cell[0]),main.hover.y+int(station.cell[1])]
		for cell in main.model.station_cells(positioned):
			main.diamond(main.iso(Vector2(cell)),Color(color,0.28),color)
			if not main.placement_error.is_empty(): main.floor_painter.mark_tile(main.iso(Vector2(cell)),"cross",color)
	for link in blueprint.get("links",[]):
		var points=PackedVector2Array()
		for cell in link.get("route",[link.from,link.to]): points.append(main.iso(Vector2(main.hover)+Vector2(float(cell[0]),float(cell[1]))))
		if points.size()>1: Batched.polyline(main,points,color,3.0,true)

	for kind in blueprint.get("zones",{}):
		for tile in blueprint.zones[kind]:
			var cell=main.hover+Vector2i(int(tile[0]),int(tile[1]))
			draw_area(Rect2i(cell,Vector2i.ONE),color)
