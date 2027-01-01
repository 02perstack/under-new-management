extends Node
## Floor HUD in the approved Workplace layout: top bar (brand, time and shift, cash, on-time, run and
## speed, main tools), a second row of floor reports, overlay chips, a left floor-tool rail, wall and
## camera controls, a compact crew avatar bar with department rings and status markers, a selected
## worker inspector and a mini-map. Existing main.gd controls are re-homed here, never removed.
const Batched=preload("res://game/render/batched.gd")

const ChangeMarker=preload("res://game/ui/change_marker.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const Explain=preload("res://game/ui/explain.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const Workshop3D=preload("res://game/ui/workshop_3d.gd")
const L=preload("res://game/ui/localization.gd")
const HazardHunt=preload("res://game/ui/hazard_hunt.gd")
const ClaimHunt=preload("res://game/ui/claim_hunt.gd")
const EnergyHunt=preload("res://game/ui/energy_hunt.gd")
const Status=preload("res://game/ui/status_vocabulary.gd")
const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")
const ShiftGoals=preload("res://game/sim/shift_goals.gd")
const SimpleMode=preload("res://game/ui/simple_mode.gd")
const CashTiming=preload("res://game/sim/cash_timing.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const JobTicket=preload("res://game/ui/job_ticket.gd")
const DeviceWords=preload("res://game/ui/device_words.gd")
const FirstHourWords=preload("res://game/ui/first_hour_words.gd")
const IdleDuties=preload("res://game/sim/idle_duties.gd")
## Alert captions (PX-087): every captioned cue shows here the moment it plays, muted or not. A shape mark
## and a kind word carry the meaning, so it never depends on colour; urgent cues hold longest.
const CAPTION_WORDS={"urgent":"URGENT","warning":"WARNING","success":"DONE","info":"NOTE","interface":"INTERFACE"}
const CAPTION_SECONDS={"urgent":4.0,"warning":3.5,"success":2.5,"info":2.5,"interface":1.2}
const CAPTION_FILL={"urgent":UiTheme.WARN_TINT,"warning":UiTheme.BUTTER_TINT,"success":UiTheme.LEAF_TINT,"info":UiTheme.TEAL_TINT,"interface":UiTheme.CREAM}
## PX-087: simultaneous captions stack, one row per cue (a repeat restarts its row), the most urgent
## nearest the status line. CAPTION_SLOTS covers every captioned cue in workshop_audio.gd, so each caption shows
## at the moment its cue plays; should more kinds ever be added, a routine caption beyond the slots waits
## (never dropped) and then holds for its full time, while urgent and warning captions still show at once.
const CAPTION_RANK={"urgent":0,"warning":1,"success":2,"info":3,"interface":4}
const CAPTION_SLOTS=8
const CAPTION_GAP=6.0
const CREW_RIGHT=1206.0
const MANAGE_HELP="Shift plan, products, save a Ghost and other tools."
## Camera buttons: node name and accessible name (ACC-030 routes the names through L).
const CAMERA=[["RotateLeft","Rotate camera left (Q)"],["RotateRight","Rotate camera right (E)"],["ZoomOut","Zoom out"],["ZoomIn","Zoom in"]]
const WORKER_ACTIONS=["Talk","Crew file","Close"]
const WORKER_GLYPHS=["Talk","Crew","Close"]
## #325: the machine's actions as [main.gd member, icon]. The card shows a proxy for each that the player can use now.
## #325: [main.gd member, icon, word under it]. Those that are always there come first, so the rest never move them (G-031).
const MACHINE_ACTIONS=[["station_investigate_button","Investigate","Why?"],["station_queue_button","Orders","Queue"],["production_button","Routes","Routes"],
	["station_service_button","Maintain","Maintain"],["station_buffer_button","Buffer","Output"],["station_relocate_button","Move","Move"],
	["station_dismantle_button","Dismantle","Remove"],["upgrade_button","Upgrade","Upgrade"],["station_order_button","Batch","Batch"],
	["station_safety_button","Safety","Safety"],["handover_button","Crew","Cover"],["crew_toggle","Talk","Open Crew"]]
## #68: the five buttons on the right of the top strip, as [main.gd member, icon, name, help, shortcut action].
const TOP_BUTTONS=[["mode_button","Build","Build","Open the Build controls","build"],["crew_toggle","Crew","Crew","Crew, skills, and floor observations.","crew"],
	["orders_toggle","Orders","Orders","Search and inspect active orders.","orders"],["business_button","Business","Business","Contracts, trust, purchasing and floor reports.","business"],
	["game_menu","Menu","Menu","Save, load, restart, field guide and view options",""]]
const TOP_ICON=24
const SPEEDS=[1,4,12,60]
const SKIN=["f2c9a0","c8a07e","f0d2b4","c99273","a9785a"]
const RAIL=[
	["Select","Inspect machines, orders and people (Escape clears tools)"],
	["Machines","Machine overview: status, queues and breakdowns"],
	["Lenses","Floor lenses: Flow, Capacity, Quality, Logistics, walls and clearance"],
	["Undo","Undo the last layout change (Ctrl+Z)"],
	["Redo","Redo the layout change (Ctrl+Y)"]
]

class Avatar extends Button:
	var initial: String=""
	var ring: Color=Color.WHITE
	var skin: Color=Color("f0d2b4")
	var state: String="working"
	var chosen: bool=false

	func _draw() -> void:
		var centre: Vector2=size*0.5
		var radius: float=minf(size.x,size.y)*0.5-4
		if chosen: Batched.circle(self,centre,radius+4,UiTheme.TANGERINE)
		Batched.circle(self,centre,radius,skin)
		Batched.arc(self,centre,radius-1.5,0,TAU,32,ring,4.0,true)
		Batched.arc(self,centre,radius+0.5,0,TAU,32,UiTheme.INK,1.5,true)
		var font: Font=UiTheme.heading_font()
		var font_size: int=int(radius*0.95)
		var text_size: Vector2=font.get_string_size(initial,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)
		draw_string(font,centre+Vector2(-text_size.x*0.5,font_size*0.36),initial,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,UiTheme.INK)
		UiTheme.draw_state(self,centre+Vector2(radius*0.72,radius*0.72),maxf(5.0,radius*0.3),state)

class MiniMap extends Button:
	var hud
	## The floor tiles sit on their own layer, redrawn only when the site, view or size changes; stations, crew
	## and the view box are drawn above them on every update, in the same order as before.
	var tiles: Control
	var marks: Control
	var tiles_key: int=0

	func layer(drawing: Callable) -> Control:
		var item=Control.new()
		item.mouse_filter=Control.MOUSE_FILTER_IGNORE
		item.focus_mode=Control.FOCUS_NONE
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		item.draw.connect(func(): drawing.call(item))
		add_child(item,false,Node.INTERNAL_MODE_BACK)
		return item

	## Called on every HUD update instead of redrawing the whole map.
	func refresh() -> void:
		if hud==null: return
		if tiles==null:
			tiles=layer(draw_tiles)
			marks=layer(draw_marks)
		var game=hud.host
		# The floor sets these when it draws, which can come after this update; set them now so a new site is
		# measured with its own size.
		game.wall_view.set_site(game.model.site_width(),game.model.site_height())
		var key: int=hash([size,game.wall_view.view_size(),game.wall_view.turn,game.model.site_width(),game.model.site_height(),game.model.s.get("site",{}).get("mask",[])])
		if key!=tiles_key:
			tiles_key=key
			tiles.queue_redraw()
		marks.queue_redraw()

	func frame() -> Array:
		var view: Vector2i=hud.host.wall_view.view_size()
		var inner=Rect2(Vector2(8,8),size-Vector2(16,16))
		var scale_factor: float=minf(inner.size.x/float(view.x+view.y),inner.size.y/(float(view.x+view.y)*0.5))
		var offset: Vector2=inner.position+Vector2(view.y*scale_factor+(inner.size.x-(view.x+view.y)*scale_factor)*0.5,(inner.size.y-(view.x+view.y)*scale_factor*0.5)*0.5)
		return [scale_factor,offset]

	func draw_tiles(canvas: Control) -> void:
		var game=hud.host
		var placed: Array=frame()
		var scale_factor: float=placed[0]
		var offset: Vector2=placed[1]
		for y in game.model.site_height():
			for x in game.model.site_width():
				if not game.model.floor_has(Vector2i(x,y)): continue
				var p=point(Vector2(x,y),scale_factor,offset)
				Batched.polygon(canvas,PackedVector2Array([p+Vector2(0,-0.25)*scale_factor,p+Vector2(0.5,0)*scale_factor,p+Vector2(0,0.25)*scale_factor,p+Vector2(-0.5,0)*scale_factor]),UiTheme.CARD.darkened(0.04*float((x+y)%2)))

	func draw_marks(canvas: Control) -> void:
		var game=hud.host
		var placed: Array=frame()
		var scale_factor: float=placed[0]
		var offset: Vector2=placed[1]
		for station in game.model.s.stations:
			var p=point(Vector2(station.cell[0],station.cell[1]),scale_factor,offset)
			var colour: Color=Color(str(Catalogue.stage(int(station.kind)).get("colour","#e8743b")))
			canvas.draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),colour)
			Batched.rect(canvas,Rect2(p-Vector2(3,3),Vector2(6,6)),UiTheme.INK,false,1.0)
		for index in game.model.s.workers.size():
			var worker: Dictionary=game.model.s.workers[index]
			if worker.has("departed"): continue
			var p=point(Vector2(game.model.cell_vec(IdleDuties.shown_cell(worker))),scale_factor,offset)
			Batched.circle(canvas,p,2.5 if index!=game.selected_worker else 4.0,UiTheme.TEAL_DARK if index!=game.selected_worker else UiTheme.TANGERINE)
		var centre_cell: Vector2=Vector2(game.from_screen(game.floor_camera.middle(Vector2(720,470))))
		var c=point(centre_cell,scale_factor,offset)
		Batched.rect(canvas,Rect2(c-Vector2(14,9),Vector2(28,18)),UiTheme.INK,false,2.0)

	func point(cell: Vector2, scale_factor: float, offset: Vector2) -> Vector2:
		var view: Vector2=hud.host.wall_view.to_view(cell)
		return offset+Vector2(view.x-view.y,(view.x+view.y)*0.5)*scale_factor

	func cell_at(local: Vector2) -> Vector2i:
		var game=hud.host
		var view: Vector2i=game.wall_view.view_size()
		var inner=Rect2(Vector2(8,8),size-Vector2(16,16))
		var scale_factor: float=minf(inner.size.x/float(view.x+view.y),inner.size.y/(float(view.x+view.y)*0.5))
		var offset: Vector2=inner.position+Vector2(view.y*scale_factor+(inner.size.x-(view.x+view.y)*scale_factor)*0.5,(inner.size.y-(view.x+view.y)*scale_factor*0.5)*0.5)
		var p: Vector2=(local-offset)/scale_factor
		var turned=Vector2((p.x+2.0*p.y)*0.5,(2.0*p.y-p.x)*0.5)
		var cell: Vector2=game.wall_view.from_view(turned)
		return Vector2i(roundi(cell.x),roundi(cell.y))

	func _gui_input(event) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var cell: Vector2i=cell_at(event.position)
			hud.host.centre_floor(cell,Vector2(720,470))
			accept_event()

var host
var root: Control
var brand_chip: PanelContainer
var clock_caption: Label
var clock_value: Label
var cash_value: Label
var cash_slip: Label  ## #320: the next unpaid delivery's "+$900 in 25 min"
var ontime_caption: Label
var ontime_value: Label
var change_marker: ChangeMarker
var chips: Array[PanelContainer]=[]
var rail: Array[Button]=[]
var overlay_box: PanelContainer
var tool_height: float=0.0
## The buttons the last layout gave a place in the Build bar; the simple mode leaves some out.
var bar_tools: Array=[]
var strip_under: float=72.0  ## #68: the first free row under the top strip
var overlay_chips: Array[Button]=[]
var walls_box: PanelContainer
var walls_caption: Label
var wall_buttons: Array[Button]=[]
var camera_box: PanelContainer
var camera_buttons: Array[Button]=[]
var crew_box: PanelContainer
var crew_row: HBoxContainer
var crew_scroll: ScrollContainer
var dense_crew:=false
var crew_back: Button
var crew_next: Button
var avatars: Array[Avatar]=[]
var worker_card: PanelContainer
# Use the same appearance and equipment as the procedural figure on the floor.
class CrewPortrait extends Control:
	const Look=preload("res://game/render/crew_look.gd")
	var portrait_mesh: ArrayMesh
	var face_visible: bool
	var expression: int=0
	func _init() -> void:
		name="CrewPortrait"
		custom_minimum_size=Vector2(72,72)
		size_flags_vertical=Control.SIZE_SHRINK_CENTER
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		clip_contents=true
	static func mood_for(person: Dictionary) -> int:
		var state: Dictionary=person.get("wellbeing",{})
		if state.has("notice") or int(state.get("fatigue",0))>=Wellbeing.EXHAUSTED: return -2
		if int(state.get("fatigue",0))>=Wellbeing.TIRED or int(state.get("morale",65))<40: return -1
		if int(state.get("morale",65))>=80 or state.get("served",false): return 2
		return 1 if int(state.get("morale",65))>=60 else 0

	func present(person: Dictionary, worn: Dictionary={}) -> void:
		var next=Look.figure_mesh(person,"stand",worn,2.3)
		var mood:=mood_for(person)
		if next==portrait_mesh and expression==mood: return
		expression=mood
		portrait_mesh=next
		face_visible=Look.appearance(person).headwear not in ["welding_helmet","face_shield"]
		queue_redraw()
	func _draw() -> void:
		if portrait_mesh==null: return
		var scale_factor:=minf(size.x,size.y)/72.0
		var offset: Vector2=size*0.5
		Batched.circle(self,offset,35*scale_factor,UiTheme.TEAL_DARK)
		Batched.circle(self,offset,32*scale_factor,UiTheme.BUTTER_TINT)
		draw_set_transform(offset+Vector2(0,97)*scale_factor,0.0,Vector2.ONE*2.3*scale_factor)
		draw_mesh(portrait_mesh,null)
		if face_visible:
			var bend:=float(expression)*0.68
			for side in [-1.0,1.0]:
				Batched.line(self,Vector2(side*1.4,-46.6+bend*0.6),Vector2(side*4.3,-46.6),UiTheme.INK,0.75,true)
			Batched.polyline(self,PackedVector2Array([Vector2(-2.0,-39.9),Vector2(0,-39.9+bend),Vector2(2.0,-39.9)]),UiTheme.INK,0.9,true)
		draw_set_transform(Vector2.ZERO)

var crew_portrait: CrewPortrait
var worker_name: Label
var worker_role: Label
## #327: each management panel's key numbers as large figures, keyed by panel.
var figure_rows: Dictionary={}
## #297: wage and licences under the role, and the worker's statuses with what would help.
var worker_profile: Label
var worker_statuses: Label
var worker_energy: Label
var worker_energy_bar: ProgressBar
var worker_mood: Label
var worker_mood_bar: ProgressBar
var worker_now: Label
var worker_notice: Label
var worker_notice_box: PanelContainer
var worker_buttons: Array[Button]=[]
## #325: the card is one inspector for a worker, a machine or nothing; `card_kind` says which it shows.
var card_kind: String=""
var worker_section: Array[Control]=[]
var machine_actions: GridContainer
var machine_proxies: Array[Button]=[]
var card_hint: Label
var hunt: HazardHunt  ## #533: the safety walk played on the floor
var claims: ClaimHunt  ## #669: a claim about a waiting order, checked on the floor
var energy: EnergyHunt  ## #1755: energy that nobody needs, looked for on a quiet floor
var hunts: Array=[]  ## the three walks; at most one is on the floor
var ask_button: Button  ## #71
var drawer_store: Control
var minimap: MiniMap
var status_box: Panel
var next_goal: Label
var ghost_button: Button  ## #59: way into the Ghost layer, shown once a baseline exists
var cancel_move_button: Button
## #317: messages are short notices that fade, not a bar. The text stays for screen readers.
const NOTICE_MS=6000
const NOTICE_FADE_MS=800
var notice_text: String=""
var status_font: int=14
var notice_until: int=0
var notice_left: float=100.0
var goals_box: Panel  ## #72: the shift's goals, directly above the notices
var goals_label: Label
var ticket_toggle: Button  ## #317: collapses the job ticket to its header and back
var ticket_open: bool=true
var ticket_chosen: bool=false  ## the player's own choice wins over folding the ticket in a crowded small window
var goal_states: Dictionary={}  ## goal id -> state last shown, so a change is announced once
var goals_model=null  ## the model goal_states belongs to; a new game or a load starts afresh
var happening_button: Button
var catalogue_button: Button
var rotate_button: Button
const BuildShelf=preload("res://game/ui/build_shelf.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")
var shelf: PanelContainer
var hint_home: Vector2
var rooms_home: Vector2
var tools_depth: float=0.0
var rooms_button: Button
var caption_box: Control  ## AlertCaption: the stack of caption rows
var caption_label: Label  ## the newest caption's text
var caption_rows: Array=[]  ## {"cue","kind","ms","until","shown","panel","label"}; shown=-1 while waiting
var arrange_pending: bool=false
var caption_slot: Dictionary={"anchor":Vector2.ZERO,"width":680.0,"strip":Rect2(912,160,218,44)}
var caption_area: Rect2=Rect2(740,600,680,14)  ## left, bottom edge, width and font size of the stack
var caption_cue: String=""
var caption_kind: String=""
var caption_until_ms: int=0
var captions_shown: Array=[]  ## {"cue","text","kind","ms","until"}: what the HUD showed and when
var compact: bool=false
var least_text: int=0  ## #62: the font size a small window draws at 11 pixels; 0 at full size
var bar_height: float=0.0 # of the bar of a running workshop, which the bottom row stands on (#62)
var text_extra: int=0
var focus_signature: String=""
var top_buttons: Array[Button]=[]  ## #68: the icon buttons on the right of the top strip
var lens_menu: PopupMenu  ## #68: the Lenses rail button's floor views and clearance
var floor_reports: HFlowContainer  ## #68: the old second row, now at the top of the business desk
var campaign_button: Button  ## G-060: customer trust in view, and the campaign brief behind it
var speed_box: HBoxContainer  ## #68: the speed control in place of the speed dropdown
var speed_chip: Button  ## One chip shows the current rate and cycles it on each press


func setup(game) -> void:
	host=game
	name="FloorHud"
	root=game.ui
	game.add_child(self)
	brand_chip=make_chip("ChipPanel")
	host.floor_brand.reparent(brand_chip)
	host.floor_brand.add_theme_font_override("font",UiTheme.heading_font())
	host.floor_brand.add_theme_color_override("font_color",UiTheme.TANGERINE_DARK)
	var clock=make_value_chip("ChipPanel")
	clock_caption=clock[0]; clock_value=clock[1]
	var cash=make_value_chip("CashChipPanel")
	cash[0].text="CASH"
	cash[0].add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	cash_value=cash[1]
	cash_slip=Label.new()
	cash_slip.name="CashSlip"
	cash_slip.theme_type_variation="CaptionLabel"
	cash_slip.add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	cash_value.get_parent().add_child(cash_slip)
	cash_slip.hide()
	var ontime=make_value_chip("ChipPanel")
	ontime_caption=ontime[0]; ontime_value=ontime[1]
	host.play_button.theme_type_variation="AccentButton"
	host.floor_tools.text=L.t("Manage")
	host.floor_tools.tooltip_text=L.t(MANAGE_HELP)
	host.overlay_picker.hide()
	host.metrics.hide()
	host.floor_caption.hide()
	for control in [host.top_panel,host.status_panel]: control.hide()
	build_overlay_chips()
	build_walls()
	build_camera()
	build_crew_bar()
	build_map_and_status()
	build_top_strip()
	rehome_second_row()
	build_lens_menu()
	install_docking()
	build_inspector()
	sync()

## #68: Build, Crew, Orders, Business and Menu become icon buttons with a short name under the icon, so a new
## player can read them and a gamepad player sees the name without hovering. Badges sit on the corner.
func build_top_strip() -> void:
	for entry in TOP_BUTTONS:
		var button: Button=top_button(entry[0])
		button.set_meta("corner_badge",true)
		button.theme_type_variation="IconButton"
		button.icon=hud_icon(entry[1],TOP_ICON)
		button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		top_buttons.append(button)
	campaign_button=host.button_at("",Rect2(0,0,10,10),func(): host.open_floor_report(func(): host.CampaignProgressUI.show_brief(host)))
	campaign_button.name="CampaignButton"
	campaign_button.theme_type_variation="IconButton"
	campaign_button.hide()
	host.play_button.icon=hud_icon("Play",22,UiTheme.INK,UiTheme.INK)
	host.floor_tools.hide()
	brand_chip.hide()
	# Speed: one chip shows the rate and cycles it, instead of four buttons or a dropdown.
	speed_box=HBoxContainer.new()
	speed_box.name="SpeedButtons"
	speed_box.add_theme_constant_override("separation",2)
	root.add_child(speed_box)
	speed_chip=Button.new()
	speed_chip.name="SpeedChip"
	speed_chip.focus_mode=Control.FOCUS_ALL
	speed_chip.theme_type_variation="ChipButton"
	speed_chip.pressed.connect(cycle_speed)
	speed_chip.draw.connect(draw_speed_steps)
	speed_box.add_child(speed_chip)
	host.speed_picker.hide()

## The rates the chip cycles: simple mode offers only the two slowest, as its buttons did before.
func speed_rates() -> Array:
	return [1,4] if SimpleMode.enabled(host) else SPEEDS

## G-039: one mark for each speed there is, filled up to the one in use.
func draw_speed_steps() -> void:
	var rates: Array=speed_rates()
	var at: int=rates.find(host.speed_picker.get_selected_id())
	var wide: float=minf(7.0,(speed_chip.size.x-10.0)/rates.size()-2.0)
	var left_edge: float=(speed_chip.size.x-(wide+2.0)*rates.size()+2.0)*0.5
	for index in rates.size():
		speed_chip.draw_rect(Rect2(left_edge+(wide+2.0)*index,speed_chip.size.y-11.0,wide,4.0),UiTheme.INK if index<=at else Color(UiTheme.INK,0.25))

func cycle_speed() -> void:
	var rates: Array=speed_rates()
	var current: int=host.speed_picker.get_selected_id()
	set_speed(rates[(rates.find(current)+1)%rates.size()] if rates.has(current) else rates[0])

## The + and - keys: one step faster or slower, without starting again at the other end.
func step_speed(by: int) -> void:
	var rates: Array=speed_rates()
	set_speed(rates[clampi(rates.find(host.speed_picker.get_selected_id())+by,0,rates.size()-1)])

func set_speed(next: int) -> void:
	host.speed_picker.select(host.speed_picker.get_item_index(next))
	host.speed_picker.item_selected.emit(host.speed_picker.selected)
	sync()

func top_button(member: String) -> Button:
	return host.optional_toolbar[0] if member=="business_button" else host.get(member)

## #68: the second row of floor reports moves into the business desk and the order book. The buttons keep
## their actions, badges and visibility rules; only where they sit changes.
func rehome_second_row() -> void:
	floor_reports=HFlowContainer.new()
	floor_reports.name="FloorReports"
	floor_reports.add_theme_constant_override("h_separation",6)
	floor_reports.add_theme_constant_override("v_separation",6)
	var content: Node=host.business_scroll.get_child(0)
	content.add_child(floor_reports)
	content.move_child(floor_reports,0)
	host.station_toggle.hide()  # the rail's Machines button replaces it
	for button in host.optional_toolbar.slice(1)+[host.receiving_button,host.warehouse_button,host.shipping_button,host.safety_button]:
		button.reparent(floor_reports,false)
		button.custom_minimum_size=Vector2(0,UiTheme.TARGET)
		button.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		button.autowrap_mode=TextServer.AUTOWRAP_OFF
		button.position=Vector2.ZERO
	# #327: the order book opens with its key figures above the list.
	var order_figures=HBoxContainer.new()
	order_figures.name="KeyFigures"
	order_figures.add_theme_constant_override("separation",2)
	order_figures.position=host.order_scroll.position
	order_figures.size=Vector2(host.order_scroll.size.x,64)
	root.add_child(order_figures)
	root.move_child(order_figures,host.order_scroll.get_index())
	host.orders_drawer.append(order_figures)
	order_figures.visible=host.active_drawer=="orders"
	figure_rows["orders"]=order_figures
	host.order_scroll.position.y+=70
	host.order_scroll.size.y-=70
	# The order book gains its release rule and shift priorities under the dispatch buttons.
	host.order_scroll.size.y-=44
	for node in host.orders_drawer:
		if node is Control and node.position.y>host.order_scroll.position.y+host.order_scroll.size.y and node!=host.order_scroll: node.position.y-=44
	var row_y: float=host.cap_button.position.y+42
	var half: float=(host.policy_button.position.x+host.policy_button.size.x-host.cap_button.position.x-8.0)*0.5
	host.release_rule_button.position=Vector2(host.cap_button.position.x,row_y)
	host.priorities_button.position=Vector2(host.cap_button.position.x+half+8.0,row_y)
	for button in [host.release_rule_button,host.priorities_button]: button.size=Vector2(half,34)
	for button in [host.release_rule_button,host.priorities_button]:
		root.move_child(button,host.policy_button.get_index()+1)
		host.orders_drawer.append(button)
		button.visible=host.active_drawer=="orders"
	host.clearance_button.hide()
	host.floor_cursor_button.hide()
	overlay_box.hide()
	walls_box.hide()

## #68: one eye button on the rail lists the floor views and the clearance check, in place of the lens tabs.
func build_lens_menu() -> void:
	lens_menu=PopupMenu.new()
	lens_menu.name="LensMenu"
	root.add_child(lens_menu)
	# G-040: how you look at the floor, what it marks, and things to do on it.
	lens_menu.add_separator("Views",LENS_TITLES)
	if Workshop3D.Scene.available():
		lens_menu.add_check_item("3D floor",103)
		lens_menu.add_item("First person",104)
	lens_menu.add_item("Walls",101)
	lens_menu.add_separator("Lenses",LENS_TITLES+1)
	for index in host.FLOOR_VIEWS.size(): lens_menu.add_radio_check_item(host.FLOOR_VIEWS[index],index)
	lens_menu.add_item("Clearance",100)
	lens_menu.add_separator("Activities",LENS_TITLES+2)
	lens_menu.add_item("Safety walk",105)
	lens_menu.add_item("Check a claim",106)
	lens_menu.add_item("Energy walk",107)
	lens_menu.id_pressed.connect(func(id: int):
		if id==100: host.clearance_button.pressed.emit()
		elif id==101: host.cycle_walls()
		elif id==102: Workshop3D.open(host).show_library(true)
		elif id==103:
			host.floor_3d.set_on(not host.floor_3d.wanted)
			host.floor_camera.save_view_settings()
		elif id==104: host.floor_3d.enter_eyes()
		elif id==105: hunt.start()
		elif id==106: claims.toggle()
		elif id==107: energy.start()
		else: host.set_floor_view(id)
		sync())

const LENS_TITLES=110
func open_lens_menu() -> void:
	for index in 3: lens_menu.set_item_text(lens_menu.get_item_index(LENS_TITLES+index),L.t(["Views","Lenses","Activities"][index]))
	for index in host.FLOOR_VIEWS.size():
		lens_menu.set_item_text(lens_menu.get_item_index(index),L.t(host.FLOOR_VIEWS[index]))
		lens_menu.set_item_checked(lens_menu.get_item_index(index),index==host.floor_view)
	lens_menu.set_item_text(lens_menu.get_item_index(101),"%s: %s  %s" % [L.t("Walls"),L.t(host.wall_view.MODE_NAMES[host.wall_view.mode]),shown_keys("(W)")])
	lens_menu.set_item_tooltip(lens_menu.get_item_index(101),shown_keys(L.t("Cycle walls Up, Cutaway and Down (W)")))
	lens_menu.set_item_text(lens_menu.get_item_index(100),L.t("Clearance"))
	lens_menu.set_item_tooltip(lens_menu.get_item_index(100),L.t(host.TOOL_HELP["Clearance"]))
	lens_menu.set_item_text(lens_menu.get_item_index(105),L.t("Safety walk"))
	lens_menu.set_item_tooltip(lens_menu.get_item_index(105),L.t("Walk the floor and look for hazards. While you walk, the game hides its hazard marks and evidence. There is no clock on this, and noting something that turns out to be fine costs nothing."))
	var walking: bool=hunts.any(func(walk): return walk.walking())
	lens_menu.set_item_disabled(lens_menu.get_item_index(105),walking)
	lens_menu.set_item_text(lens_menu.get_item_index(107),L.t("Energy walk"))
	lens_menu.set_item_tooltip(lens_menu.get_item_index(107),L.t("Look for energy that nobody needs: motors left on, air that leaks, heat that goes outside. Go when nothing is being made, or you will hear only the machines."))
	lens_menu.set_item_disabled(lens_menu.get_item_index(107),walking)
	# T-017: offered only while somebody has a claim to check, and it says so.
	var claim_now: bool=claims.walking() or not host.model.ClaimWalk.waiting(host.model).is_empty()
	lens_menu.set_item_text(lens_menu.get_item_index(106),L.t("Stop checking the claim" if claims.walking() else ("Check a claim" if claim_now else "Check a claim (no order waits for one now)")))
	lens_menu.set_item_tooltip(lens_menu.get_item_index(106),L.t("Somebody says why an order waits. Walk to the machines, sort what you see from what you are told, then decide whether it is true. There is no clock on this."))
	lens_menu.set_item_disabled(lens_menu.get_item_index(106),(walking and not claims.walking()) or not claim_now)
	# G-043: the unreviewed models are a tool for trainers and makers, not a player's view.
	var drafts: int=lens_menu.get_item_index(102)
	if drafts>=0: lens_menu.remove_item(drafts)
	if Workshop3D.Scene.available() and host.shell.settings.get_value("gameplay","trainer_controls",false): lens_menu.add_item(L.t("3D model drafts"),102)
	if lens_menu.get_item_index(103)>=0:
		for entry in [[103,"3D floor"],[104,"First person"]]: lens_menu.set_item_text(lens_menu.get_item_index(entry[0]),L.t(entry[1]))
		lens_menu.set_item_checked(lens_menu.get_item_index(103),host.floor_3d.wanted)
	var button: Button=rail_button("Lenses")
	var at: Rect2=button.get_global_rect()
	lens_menu.popup(Rect2i(Vector2i(at.end.x+6,at.position.y),Vector2i.ZERO))

## #68: floor panels dock. Opening one closes the panel before it, the worker card and any open drawer,
## so panels never stack. Selecting a worker or opening a drawer closes the open panel the same way.
func dock_panels() -> Array[Control]:
	return [host.report_panel,host.business_panel,host.inventory_panel,host.people_panel,host.help_panel,host.save_panel,host.product_panel,host.experiment_panel,host.debrief_board]

## #62: a new language, price or text size can need a taller row than the last layout measured.
func fit_tools() -> void:
	if host.build_mode and bar_tools.any(func(tool): return tool.size.y>tool_height+0.5): layout(compact,text_extra)

func desk_open() -> bool:
	return dock_panels().any(func(panel: Control) -> bool: return panel!=null and panel.visible)

func install_docking() -> void:
	for panel in dock_panels():
		panel.mouse_force_pass_scroll_events=false # G-016: a list at its end does not zoom the floor behind it
		panel.visibility_changed.connect(dock.bind(panel))
		panel.visibility_changed.connect(host.queue_redraw) # #62: a paused floor too takes its machine callouts off the page
		# #62: at once, so focus can go back to the control the desk stood on.
		panel.visibility_changed.connect(func(): if not panel.visible: yield_to_desk())

func dock(opened: Control) -> void:
	if not opened.visible: return
	for panel in dock_panels():
		if panel!=opened and panel.visible: panel.hide()
	# #62: only Business closes the drawer; Back restores a drawer under the report.
	if opened==host.business_panel and not host.active_drawer.is_empty(): host.set_floor_drawer("",false)
	if host.selected_worker>=0:
		host.selected_worker=-1
		sync_worker_card()

func close_panels() -> void:
	for panel in dock_panels():
		if panel.visible: panel.hide()

## Overlay chips that switch the floor view.
func build_overlay_chips() -> void:
	overlay_box=PanelContainer.new()
	overlay_box.name="MapOverlays"
	overlay_box.theme_type_variation="ChipPanel"
	root.add_child(overlay_box)
	var overlay_row=HBoxContainer.new()
	overlay_row.add_theme_constant_override("separation",4)
	overlay_box.add_child(overlay_row)
	for index in host.FLOOR_VIEWS.size():
		var chip=Button.new()
		chip.text=host.FLOOR_VIEWS[index]
		chip.focus_mode=Control.FOCUS_ALL
		chip.toggle_mode=true
		chip.pressed.connect(func(): host.set_floor_view(index))
		overlay_row.add_child(chip)
		overlay_chips.append(chip)
	for entry in RAIL:
		var button=Button.new()
		button.name="Rail"+entry[0]
		button.set_meta("tool",entry[0])
		button.theme_type_variation="RailButton"
		button.focus_mode=Control.FOCUS_ALL
		# Icon above the label; the RailButton face reserves the top margin for it.
		var glyph=TextureRect.new()
		glyph.texture=rail_icon(entry[0])
		glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		glyph.offset_left=-11
		glyph.offset_right=11
		glyph.offset_top=6
		glyph.offset_bottom=28
		button.add_child(glyph)
		button.pressed.connect(rail_pressed.bind(entry[0]))
		root.add_child(button)
		rail.append(button)

## Wall mode buttons.
func build_walls() -> void:
	walls_box=PanelContainer.new()
	walls_box.name="WallDisplay"
	walls_box.theme_type_variation="ChipPanel"
	root.add_child(walls_box)
	var walls_stack=VBoxContainer.new()
	walls_stack.add_theme_constant_override("separation",2)
	walls_box.add_child(walls_stack)
	walls_caption=Label.new()
	walls_caption.theme_type_variation="CaptionLabel"
	walls_stack.add_child(walls_caption)
	var wall_row=HBoxContainer.new()
	wall_row.add_theme_constant_override("separation",4)
	walls_stack.add_child(wall_row)
	var group=ButtonGroup.new()
	for index in host.wall_view.MODE_NAMES.size():
		var choice=Button.new()
		choice.name="Walls"+host.wall_view.MODE_NAMES[index]
		choice.text=host.wall_view.MODE_NAMES[index]
		choice.toggle_mode=true
		choice.button_group=group
		choice.focus_mode=Control.FOCUS_ALL
		choice.pressed.connect(func(): host.set_wall_mode(index))
		wall_row.add_child(choice)
		wall_buttons.append(choice)

## Camera rotate and zoom buttons.
func build_camera() -> void:
	camera_box=PanelContainer.new()
	camera_box.name="Camera"
	camera_box.theme_type_variation="ChipPanel"
	root.add_child(camera_box)
	var camera_row=HBoxContainer.new()
	camera_row.add_theme_constant_override("separation",4)
	camera_box.add_child(camera_row)
	var camera_actions: Array[Callable]=[func(): host.rotate_camera(-1),func(): host.rotate_camera(1),func(): host.zoom_camera(-0.1),func(): host.zoom_camera(0.1)]
	for index in CAMERA.size():
		var button=Button.new()
		button.name=CAMERA[index][0]
		if index<2:
			button.icon=rail_icon(CAMERA[index][0])
			button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		else: button.text="-" if index==2 else "+"
		button.theme_type_variation="ChipButton"
		button.focus_mode=Control.FOCUS_ALL
		button.pressed.connect(camera_actions[index])
		camera_row.add_child(button)
		camera_buttons.append(button)

## Scrolling crew portrait bar and the selected-worker card.
func build_crew_bar() -> void:
	crew_box=PanelContainer.new()
	crew_box.name="CrewOnShift"
	crew_box.theme_type_variation="ChipPanel"
	root.add_child(crew_box)
	var crew_strip=HBoxContainer.new()
	crew_box.add_child(crew_strip)
	crew_back=crew_arrow("‹","Show earlier crew",-1)
	crew_strip.add_child(crew_back)
	crew_scroll=ScrollContainer.new()
	crew_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	crew_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	crew_scroll.follow_focus=true
	crew_strip.add_child(crew_scroll)
	crew_row=HBoxContainer.new()
	crew_row.add_theme_constant_override("separation",6)
	crew_scroll.add_child(crew_row)
	crew_next=crew_arrow("›","Show more crew",1)
	crew_strip.add_child(crew_next)
	make_worker_card()

## Mini-map, status line, notices and captions, then the HUD order beneath overlays.
func build_map_and_status() -> void:
	minimap=MiniMap.new()
	minimap.name="MiniMap"
	minimap.hud=self
	minimap.focus_mode=Control.FOCUS_NONE
	minimap.theme_type_variation="CardButton"
	root.add_child(minimap)
	status_box=Panel.new()
	status_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status_box.add_theme_stylebox_override("panel",UiTheme.panel_style(UiTheme.CREAM,12,UiTheme.INK,2,0))
	root.add_child(status_box)
	root.move_child(status_box,0)
	next_goal=Label.new()
	next_goal.name="FoldedTicketGoal"
	next_goal.mouse_filter=Control.MOUSE_FILTER_IGNORE
	next_goal.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	next_goal.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	next_goal.add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	var goal_style=UiTheme.panel_style(UiTheme.TEAL_TINT,12,UiTheme.TEAL_DARK,2,0)
	goal_style.content_margin_top=0
	goal_style.content_margin_bottom=0
	goal_style.content_margin_left=12
	goal_style.content_margin_right=12
	next_goal.add_theme_stylebox_override("normal",goal_style)
	next_goal.hide()
	root.add_child(next_goal)
	goals_box=Panel.new()
	goals_box.name="ShiftGoals"
	goals_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	goals_box.add_theme_stylebox_override("panel",UiTheme.panel_style(UiTheme.INK,14,UiTheme.TEAL,0,3))
	goals_box.visible=false
	root.add_child(goals_box)
	root.move_child(goals_box,0)
	goals_label=Label.new()
	goals_label.name="ShiftGoalsText"
	goals_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	goals_label.add_theme_color_override("font_color",UiTheme.CREAM)
	goals_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	goals_box.add_child(goals_label)
	ticket_toggle=Button.new()
	ticket_toggle.name="JobTicketToggle"
	ticket_toggle.focus_mode=Control.FOCUS_ALL
	ticket_toggle.flat=true
	ticket_toggle.add_theme_color_override("font_color",UiTheme.CREAM)
	ticket_toggle.pressed.connect(func():
		ticket_open=not ticket_open
		ticket_chosen=true
		host.refresh())
	goals_box.add_child(ticket_toggle)
	caption_box=Control.new()
	caption_box.name="AlertCaption"
	caption_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption_box.visible=false
	root.add_child(caption_box)
	host.workshop_audio.cue_caption.connect(show_caption)
	happening_button=host.button_at(L.t("What is happening?"),Rect2(0,0,10,10),func(): host.open_floor_report(host.report_dialogs.show_happening))
	happening_button.name="WhatIsHappening"
	for label in [host.mission,host.event_label]: label.add_theme_color_override("font_color",UiTheme.CREAM)
	host.status.add_theme_color_override("font_color",UiTheme.INK)
	catalogue_button=host.button_at(L.t("Catalogue…"),Rect2(0,0,10,10),func(): host.open_build_catalogue())
	catalogue_button.theme_type_variation="AccentButton"
	host.build_tools.append(catalogue_button)
	for tool in host.build_tools: tool.resized.connect(fit_tools,CONNECT_DEFERRED) # a wrapped name grows its button a frame later
	shelf=BuildShelf.new()
	host.ui.add_child(shelf)
	shelf.setup(host)
	# #43: turning the tool needs an on-screen control, not only the R key.
	rooms_button=host.button_at(L.t("Draw room"),Rect2(0,0,10,10),func():
		if not host.placement_tool.painted.is_empty():
			host.placement_tool.build_painted()
			return
		if not host.placement_tool.pulling.is_empty():
			host.placement_tool.build_pull()
			return
		host.cancel_tool()
		shelf.rooms_open=not shelf.rooms_open
		host.refresh())
	rotate_button=host.button_at(L.t("Rotate"),Rect2(0,0,10,10),func(): host.floor_camera.rotate_tool())
	cancel_move_button=host.button_at(L.t("Cancel move"),Rect2(0,0,10,10),func():
		host.cancel_tool()
		host.refresh())
	cancel_move_button.visible=false
	ghost_button=host.button_at(L.t("Ghost layer"),Rect2(0,0,10,10),func(): host.floor_painter.toggle_ghost())
	ghost_button.name="GhostLayer"
	ghost_button.toggle_mode=true
	ghost_button.visible=false
	for node in host.orders_drawer: node.position+=Vector2(78,-20)
	for node in host.station_drawer: node.position.y-=20
	# Keep the HUD beneath the report, business, guide and save overlays.
	var anchor: int=host.help_panel.get_index()
	for node in chips+[overlay_box]+rail+[walls_box,camera_box,crew_box,worker_card,minimap,catalogue_button]:
		root.move_child(node,anchor)
		anchor+=1
	sync()


func make_chip(variation: String) -> PanelContainer:
	var chip=PanelContainer.new()
	chip.theme_type_variation=variation
	chip.mouse_filter=Control.MOUSE_FILTER_PASS
	root.add_child(chip)
	chips.append(chip)
	return chip


func make_value_chip(variation: String) -> Array:
	var chip=make_chip(variation)
	var stack=VBoxContainer.new()
	stack.add_theme_constant_override("separation",-6)
	chip.add_child(stack)
	var caption=Label.new()
	caption.theme_type_variation="CaptionLabel"
	stack.add_child(caption)
	var value=Label.new()
	value.add_theme_font_override("font",UiTheme.heading_font())
	stack.add_child(value)
	return [caption,value]


func make_worker_card() -> void:
	worker_card=PanelContainer.new()
	worker_card.resized.connect(dock_card)
	# #62: wrapped text asks for a tall box before it knows its width; the card then comes back to its content.
	worker_card.minimum_size_changed.connect(worker_card.reset_size)
	worker_card.name="SelectedWorker"
	root.add_child(worker_card)
	var stack=VBoxContainer.new()
	stack.add_theme_constant_override("separation",7)
	worker_card.add_child(stack)
	var identity=HBoxContainer.new()
	identity.add_theme_constant_override("separation",10)
	stack.add_child(identity)
	crew_portrait=CrewPortrait.new()
	identity.add_child(crew_portrait)
	var details=VBoxContainer.new()
	details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	details.alignment=BoxContainer.ALIGNMENT_CENTER
	identity.add_child(details)
	worker_name=Label.new()
	worker_name.theme_type_variation="HeadingLabel"
	worker_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	details.add_child(worker_name)
	worker_role=Label.new()
	worker_role.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	worker_role.add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	details.add_child(worker_role)
	worker_profile=Label.new()
	worker_profile.name="WorkerProfile"
	worker_profile.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(worker_profile)
	worker_energy=Label.new()
	worker_energy.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(worker_energy)
	worker_energy_bar=ProgressBar.new()
	worker_energy_bar.show_percentage=false
	worker_energy_bar.custom_minimum_size.y=12
	stack.add_child(worker_energy_bar)
	worker_mood=Label.new()
	worker_mood.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART # "process · order · task" is longer than the card
	stack.add_child(worker_mood)
	worker_mood_bar=ProgressBar.new()
	worker_mood_bar.show_percentage=false
	worker_mood_bar.custom_minimum_size.y=12
	stack.add_child(worker_mood_bar)
	var now_box=PanelContainer.new()
	now_box.theme_type_variation="NoteTint"
	stack.add_child(now_box)
	worker_now=Label.new()
	worker_now.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	now_box.add_child(worker_now)
	worker_statuses=Label.new()
	worker_statuses.name="WorkerStatuses"
	worker_statuses.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	worker_statuses.add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	stack.add_child(worker_statuses)
	worker_notice_box=PanelContainer.new()
	worker_notice_box.theme_type_variation="WarnTint"
	stack.add_child(worker_notice_box)
	worker_notice=Label.new()
	worker_notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	worker_notice.add_theme_color_override("font_color",UiTheme.WARN_INK)
	worker_notice_box.add_child(worker_notice)
	worker_section=[worker_energy,worker_energy_bar,worker_mood,worker_mood_bar,now_box]
	var actions=HBoxContainer.new()
	actions.name="WorkerActions"
	actions.add_theme_constant_override("separation",6)
	stack.add_child(actions)
	var worker_actions: Array[Callable]=[func(): host.talk_to_worker(host.selected_worker),func(): host.open_people(host.selected_worker),func(): host.select_worker(-1)]
	for index in WORKER_ACTIONS.size():
		var button=Button.new()
		button.name="Worker"+WORKER_ACTIONS[index].replace(" ","")
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if index==0: button.theme_type_variation="AccentButton"
		button.icon=hud_icon(WORKER_GLYPHS[index],18)
		button.pressed.connect(worker_actions[index])
		actions.add_child(button)
		worker_buttons.append(button)
	machine_actions=GridContainer.new()
	machine_actions.columns=3
	machine_actions.name="MachineActions"
	machine_actions.add_theme_constant_override("h_separation",6)
	machine_actions.add_theme_constant_override("v_separation",6)
	stack.add_child(machine_actions)
	ask_button=Button.new()
	ask_button.name="InspectAsk"
	ask_button.pressed.connect(ask_about_card)
	stack.add_child(ask_button)
	card_hint=Label.new()
	card_hint.name="InspectorHint"
	card_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card_hint.add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	stack.add_child(card_hint)
	worker_card.hide()


## #325: the Machine Inspector drawer becomes the shared card. Its readout moves into the card, and its
## buttons move into a hidden store: the card shows an icon proxy for each one the player can use now, so
## every rule that enables, hides or labels a machine action still runs on the original button.
func build_inspector() -> void:
	drawer_store=Control.new()
	drawer_store.name="MachineDrawerStore"
	drawer_store.visible=false
	root.add_child(drawer_store)
	var stack: VBoxContainer=worker_card.get_child(0)
	for node in host.station_drawer:
		if node==host.inspector: continue
		node.reparent(drawer_store,false)
	host.inspector.reparent(stack,false)
	stack.move_child(host.inspector,worker_now.get_parent().get_index()+1)
	stack.move_child(machine_actions,1) # above the readouts, whose lines wrap and would push the buttons about
	host.inspector.position=Vector2.ZERO
	host.inspector.custom_minimum_size=Vector2.ZERO
	host.inspector.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	host.inspector.add_theme_color_override("font_color",UiTheme.INK)
	host.inspector.mouse_filter=Control.MOUSE_FILTER_PASS
	for action in MACHINE_ACTIONS:
		var source: Button=machine_source(action[0])
		if source==null: continue
		var proxy=Button.new()
		proxy.name="Inspect"+action[1]
		proxy.theme_type_variation="IconButton"
		proxy.icon=hud_icon(action[1],22)
		word_under_icon(proxy,action[2])
		proxy.set_meta("source",source)
		proxy.pressed.connect(func(): source.pressed.emit())
		machine_actions.add_child(proxy)
		machine_proxies.append(proxy)
	var close=Button.new()
	close.name="InspectClose"
	close.theme_type_variation="IconButton"
	close.icon=hud_icon("Close",22)
	word_under_icon(close,"Close")
	close.pressed.connect(close_inspector)
	machine_actions.add_child(close)
	machine_proxies.append(close)
	hunt=HazardHunt.new(host)
	claims=ClaimHunt.new(host)
	energy=EnergyHunt.new(host)
	hunts=[hunt,claims,energy]
	for walk in hunts: walk.build(stack,root)


func word_under_icon(button: Button, word: String) -> void:
	button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.custom_minimum_size=Vector2(42,48)
	button.set_meta("word",word)

func move_action() -> Button: return machine_actions.get_node("InspectMove")

func machine_source(member: String) -> Button:
	return host.get(member)


## #71: Back returns to the floor as it was, with the same person, machine or order selected.
func ask_about_card() -> void:
	var entity: String={"worker":"person","machine":"machine"}.get(card_kind,"")
	var index: int=host.selected_worker if card_kind=="worker" else host.selected_station
	if card_kind=="order":
		index=host.inspected_order
		entity=host.report_dialogs.Investigation.entity_for_job(host.model.s.jobs[index])
	host.inspector_history.clear()
	# Opening a panel drops the selected person, so Back has to select them again.
	var worker: int=host.selected_worker
	host.inspector_history.push(host,func():
		host.selected_worker=worker
		return ask_button,ask_button)
	host.report_dialogs.ask(entity,index,"what")


func close_inspector() -> void:
	host.selected_station=-1
	host.selected_worker=-1
	host.inspected_order=-1
	host.set_floor_drawer("",false)
	host.refresh()


static func rail_icon(caption: String) -> ImageTexture: return hud_icon(caption)


## Line icons on a 22-unit grid in the rail's ink style (#68): closed shapes are filled, then every line is
## inked over them with round ends. Drawn as smooth shapes, so a big icon keeps its fill and its thin parts.
static func hud_icon(caption: String, pixels: int=22, ink: Color=UiTheme.INK, fill: Color=UiTheme.BUTTER) -> ImageTexture:
	var strokes: Array=[]
	var plot=func(points: Array): strokes.append(points)
	var ring: Array=range(24).map(func(step): return Vector2(11,11)+Vector2.from_angle(TAU*step/24)*8.5)
	ring.append(ring[0])
	match caption:
		"Select": plot.call([Vector2(5,3),Vector2(17,11),Vector2(11,12),Vector2(8,18),Vector2(5,3)])
		"Build": plot.call([Vector2(4,18),Vector2(12,10)]); plot.call([Vector2(10,4),Vector2(18,12),Vector2(15,15),Vector2(7,7),Vector2(10,4)])
		"Walls": plot.call([Vector2(3,6),Vector2(19,6),Vector2(19,16),Vector2(3,16),Vector2(3,6)]); plot.call([Vector2(3,11),Vector2(19,11)]); plot.call([Vector2(9,6),Vector2(9,11)]); plot.call([Vector2(14,11),Vector2(14,16)])
		"Routes": plot.call([Vector2(3,17),Vector2(8,15),Vector2(10,7),Vector2(14,5),Vector2(17,12),Vector2(19,17)]); plot.call([Vector2(16,15),Vector2(19,17),Vector2(20,13)])
		"Zones": plot.call([Vector2(4,4),Vector2(18,4),Vector2(18,18),Vector2(4,18),Vector2(4,4)]); plot.call([Vector2(4,11),Vector2(18,11)])
		"Undo": plot.call([Vector2(8,6),Vector2(4,10),Vector2(8,14)]); plot.call([Vector2(4,10),Vector2(14,10),Vector2(17,13),Vector2(14,17),Vector2(10,17)])
		"Redo": plot.call([Vector2(14,6),Vector2(18,10),Vector2(14,14)]); plot.call([Vector2(18,10),Vector2(8,10),Vector2(5,13),Vector2(8,17),Vector2(12,17)])
		"RotateLeft": plot.call([Vector2(16,6),Vector2(11,4),Vector2(6,7),Vector2(4,12),Vector2(7,17),Vector2(12,19),Vector2(17,16)]); plot.call([Vector2(16,2),Vector2(16,6),Vector2(12,7)])
		"RotateRight": plot.call([Vector2(6,6),Vector2(11,4),Vector2(16,7),Vector2(18,12),Vector2(15,17),Vector2(10,19),Vector2(5,16)]); plot.call([Vector2(6,2),Vector2(6,6),Vector2(10,7)])
		"Walk": plot.call([Vector2(11,3),Vector2(12,5)]); plot.call([Vector2(11,7),Vector2(10,12),Vector2(6,18)]); plot.call([Vector2(10,12),Vector2(14,18)]); plot.call([Vector2(7,10),Vector2(11,8),Vector2(15,11)])
		"Lenses": plot.call([Vector2(2,11),Vector2(6,7),Vector2(11,6),Vector2(16,7),Vector2(20,11),Vector2(16,15),Vector2(11,16),Vector2(6,15),Vector2(2,11)]); plot.call([Vector2(11,9),Vector2(13,11),Vector2(11,13),Vector2(9,11),Vector2(11,9)])
		"Play": plot.call([Vector2(7,5),Vector2(17,11),Vector2(7,17),Vector2(7,5)])
		"Pause": plot.call([Vector2(8,5),Vector2(8,17)]); plot.call([Vector2(14,5),Vector2(14,17)])
		"Crew": plot.call([Vector2(6,4),Vector2(9,4),Vector2(9,7),Vector2(6,7),Vector2(6,4)]); plot.call([Vector2(3,17),Vector2(4,11),Vector2(11,11),Vector2(12,17)]); plot.call([Vector2(14,6),Vector2(17,6),Vector2(17,9),Vector2(14,9),Vector2(14,6)]); plot.call([Vector2(13,11),Vector2(19,12),Vector2(20,17)])
		"Orders": plot.call([Vector2(5,4),Vector2(17,4),Vector2(17,19),Vector2(5,19),Vector2(5,4)]); plot.call([Vector2(9,2),Vector2(13,2),Vector2(13,5),Vector2(9,5),Vector2(9,2)]); plot.call([Vector2(8,10),Vector2(14,10)]); plot.call([Vector2(8,14),Vector2(14,14)])
		"Business": plot.call([Vector2(3,19),Vector2(3,10),Vector2(8,13),Vector2(8,10),Vector2(13,13),Vector2(13,4),Vector2(17,4),Vector2(17,19),Vector2(3,19)])
		"Menu": plot.call([Vector2(4,6),Vector2(18,6)]); plot.call([Vector2(4,11),Vector2(18,11)]); plot.call([Vector2(4,16),Vector2(18,16)])
		"Clock": plot.call(ring); plot.call([Vector2(11,7),Vector2(11,11),Vector2(15,13)])
		"Cash": plot.call(ring); plot.call([Vector2(14,7),Vector2(9,7),Vector2(8,9),Vector2(9,11),Vector2(13,11),Vector2(14,13),Vector2(13,15),Vector2(8,15)]); plot.call([Vector2(11,5),Vector2(11,17)])
		"OnTime": plot.call(ring); plot.call([Vector2(7,11),Vector2(10,14),Vector2(15,8)])
		"Machines": plot.call([Vector2(11,2),Vector2(13,5),Vector2(17,4),Vector2(17,8),Vector2(20,11),Vector2(17,14),Vector2(17,18),Vector2(13,17),Vector2(11,20),Vector2(9,17),Vector2(5,18),Vector2(5,14),Vector2(2,11),Vector2(5,8),Vector2(5,4),Vector2(9,5),Vector2(11,2)]); plot.call([Vector2(11,8),Vector2(14,11),Vector2(11,14),Vector2(8,11),Vector2(11,8)])
		"Investigate": plot.call([Vector2(9,3),Vector2(14,5),Vector2(15,10),Vector2(12,15),Vector2(7,15),Vector2(4,11),Vector2(5,6),Vector2(9,3)]); plot.call([Vector2(13,14),Vector2(19,19)])
		"Batch": plot.call([Vector2(4,8),Vector2(11,4),Vector2(18,8),Vector2(18,16),Vector2(11,20),Vector2(4,16),Vector2(4,8)]); plot.call([Vector2(4,8),Vector2(11,12),Vector2(18,8)]); plot.call([Vector2(11,12),Vector2(11,20)])
		"Safety": plot.call([Vector2(11,3),Vector2(20,19),Vector2(2,19),Vector2(11,3)]); plot.call([Vector2(11,9),Vector2(11,13)]); plot.call([Vector2(11,16),Vector2(11,16)])
		"Maintain": plot.call([Vector2(4,18),Vector2(12,10)]); plot.call([Vector2(12,10),Vector2(11,6),Vector2(14,3),Vector2(15,6),Vector2(17,7),Vector2(19,8),Vector2(16,11),Vector2(12,10)])
		"Upgrade": plot.call([Vector2(11,3),Vector2(18,10),Vector2(14,10),Vector2(14,19),Vector2(8,19),Vector2(8,10),Vector2(4,10),Vector2(11,3)])
		"Buffer": plot.call([Vector2(3,8),Vector2(19,8),Vector2(19,18),Vector2(3,18),Vector2(3,8)]); plot.call([Vector2(3,13),Vector2(19,13)]); plot.call([Vector2(7,4),Vector2(15,4)])
		"Move": plot.call([Vector2(11,3),Vector2(11,19)]); plot.call([Vector2(3,11),Vector2(19,11)]); plot.call([Vector2(8,6),Vector2(11,3),Vector2(14,6)]); plot.call([Vector2(8,16),Vector2(11,19),Vector2(14,16)]); plot.call([Vector2(6,8),Vector2(3,11),Vector2(6,14)]); plot.call([Vector2(16,8),Vector2(19,11),Vector2(16,14)])
		"Dismantle": plot.call([Vector2(5,6),Vector2(17,6)]); plot.call([Vector2(9,6),Vector2(9,3),Vector2(13,3),Vector2(13,6)]); plot.call([Vector2(6,6),Vector2(7,19),Vector2(15,19),Vector2(16,6)])
		"Close": plot.call([Vector2(5,5),Vector2(17,17)]); plot.call([Vector2(17,5),Vector2(5,17)])
		"Lock": plot.call([Vector2(5,10),Vector2(17,10),Vector2(17,19),Vector2(5,19),Vector2(5,10)]); plot.call([Vector2(7,10),Vector2(7,6),Vector2(9,3),Vector2(13,3),Vector2(15,6),Vector2(15,10)])
		"Talk": plot.call([Vector2(3,4),Vector2(19,4),Vector2(19,14),Vector2(10,14),Vector2(6,18),Vector2(6,14),Vector2(3,14),Vector2(3,4)])
		_: plot.call([Vector2(11,2),Vector2(20,11),Vector2(11,20),Vector2(2,11),Vector2(11,2)]); plot.call([Vector2(11,8),Vector2(11,14)]); plot.call([Vector2(8,11),Vector2(14,11)])
	var fills: String=""
	var lines: String=""
	for points in strokes:
		var path: String="<path d='M"+"L".join(points.map(func(point): return "%.2f %.2f" % [point.x,point.y]))
		if points.size()>3 and points[0]==points[-1]:
			if fill.a>0.0: fills+=path+"Z' fill='#%s'/>" % fill.to_html(false)
			path+="Z"
		lines+=path+"' fill='none' stroke='#%s' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'/>" % ink.to_html(false)
	return UiTheme.picture(fills+lines,Vector2i(pixels,pixels))


## Rail tools are identified by their English tool id, never by the (translated) caption.
func rail_button(tool: String) -> Button:
	for button in rail:
		if button.get_meta("tool","")==tool: return button
	return null


func rail_pressed(caption: String) -> void:
	match caption:
		"Select":
			host.cancel_tool()
			if host.walking: host.toggle_walk()
			if host.build_mode: host.set_build_mode(false)
			host.set_status(DeviceWords.say("Select: click a machine, order marker or person on the floor."))
		"Machines": host.hud_panels.open_machine_overview()
		"Lenses": open_lens_menu()
		"Undo": host.layout_history_step(false)
		"Redo": host.layout_history_step(true)
	sync()


## Customer trust as the top bar shows it, "" outside the campaign.
func campaign_caption() -> String:
	if not host.model.is_campaign() or not host.Model.Chapters.enabled(host.model): return ""
	var trust: int=int(host.model.s.business.trust)
	return "%s\n%d/6" % [L.t("Trust"),trust] if compact else "%s\n%s" % [L.t("Campaign"),L.f("Trust %d/6",trust)]

## Positions every HUD element for the 1440 × 900 design canvas, wider on a phone (V04). Compact windows (under 1000 × 625
## pixels) get larger type and targets because the canvas is scaled down.
func layout(is_compact: bool, extra: int) -> void:
	compact=is_compact
	# V04: on a phone the canvas is wider; the left group stays, the right group moves out and centred parts move halfway.
	var wide: float=host.extra_width
	text_extra=extra
	var window: Vector2i=UiTheme.window_pixels(host.get_window()) if host.is_inside_tree() else Vector2i(1440,900)
	least_text=UiTheme.least_text(window)
	var phone: bool=UiTheme.phone_window(window)
	var body: int=(maxi(20,least_text+1) if compact else 14)+extra
	var caption: int=(maxi(16,least_text) if compact else 11)+extra
	var value: int=(maxi(24,least_text+2) if compact else 18)+extra
	# #326: in a small window, canvas sizes grow so targets stay at least 44 pixels on screen.
	var target: float=maxf(UiTheme.TARGET,UiTheme.on_screen(44.0,window)) if compact else float(UiTheme.TARGET)
	var row_height: float=maxf(60.0,UiTheme.on_screen(46.0,window)) if compact else 50.0
	var top: float=14.0
	brand_chip.visible=false
	host.floor_brand.add_theme_font_size_override("font_size",14+extra)
	for label in [clock_caption,ontime_caption,cash_value.get_parent().get_child(0)]: label.add_theme_font_size_override("font_size",caption)
	for label in [clock_value,cash_value,ontime_value]: label.add_theme_font_size_override("font_size",value)
	# #68 top strip. Left: the clock, cash and on-time chips.
	var x: float=20.0
	for line in [clock_caption,ontime_caption,cash_slip,cash_value.get_parent().get_child(0)]:
		line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	cash_slip.add_theme_font_size_override("font_size",caption if compact else 12)
	var chip_widths: Array=[130.0,188.0,120.0] if compact else [126.0,163.0,148.0]
	# #62: a chip is as wide as its longest caption (G-213, G-035).
	var chip_margin: float=chips[1].get_theme_stylebox("panel").get_minimum_size().x+2.0
	var longest: Array=[L.f("SHIFT %d",[88]),L.t("CASH"),L.t("ON TIME")]
	if not compact: longest=[L.f("%s · SHIFT %d",["WED",88])+" · "+L.t("EVENING"),L.f("CASH · %s OWED",L.money(88888)),L.f("ON TIME · %d OPEN",[88])]
	for index in 3: chip_widths[index]=maxf(chip_widths[index],clock_caption.get_theme_font("font").get_string_size(longest[index],HORIZONTAL_ALIGNMENT_LEFT,-1,caption).x+chip_margin)
	for index in range(1,chips.size()):
		var width: float=chip_widths[index-1]
		place(chips[index],Rect2(x,top,width,row_height))
		x+=width+8
	campaign_button.text=campaign_caption()
	campaign_button.visible=not campaign_button.text.is_empty()
	var campaign_width: float=0.0
	if campaign_button.visible:
		var words: Array=Array(campaign_button.text.split("\n"))
		campaign_width=8.0+campaign_button.get_theme_stylebox("normal").get_minimum_size().x
		campaign_width+=words.map(func(word): return campaign_button.get_theme_font("font").get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,caption+1).x).max()
		place(campaign_button,Rect2(x,top,campaign_width,row_height),caption+1)
		x+=campaign_width+8
	# Centre: run, pause and speed.
	var run_width: float=140.0 if compact else 132.0
	# Run keeps its full type: it widens to its caption, icon and margins instead of shrinking the text.
	var captions=[host.play_button.text]
	if host.shell!=null:
		var key_name=L.t(OS.get_keycode_string(host.shell.shortcut("run")))
		for action in ["Run","Pause","Report"]: captions.append("%s  [%s]" % [L.t(action),key_name])
	for caption_text in captions:
		run_width=maxf(run_width,host.play_button.get_theme_font("font").get_string_size(caption_text,HORIZONTAL_ALIGNMENT_LEFT,-1,body).x+56.0)
	var speed_width: float=maxf(56.0,target) if compact else 44.0
	if speed_chip!=null:
		speed_chip.custom_minimum_size=Vector2(speed_width,row_height)
		speed_chip.add_theme_font_size_override("font_size",body-1)
	speed_box.reset_size()
	var speed_size: float=speed_box.get_combined_minimum_size().x
	# #1346: Choose order stands left of Run in the casual factory. Its width comes from its one fixed caption.
	var order_width: float=0.0
	if host.order_button.visible: order_width=host.order_button.get_theme_font("font").get_string_size(L.t("Choose order"),HORIZONTAL_ALIGNMENT_LEFT,-1,body).x+34.0
	var order_space: float=order_width+6.0 if order_width>0.0 else 0.0
	var centre_left: float=720.0+wide*0.5-(order_space+run_width+6.0+speed_size)*0.5
	place(host.order_button,Rect2(centre_left,top,order_width,row_height),body)
	place(host.play_button,Rect2(centre_left,top,run_width,row_height),body)
	speed_box.position=Vector2(centre_left+run_width+6.0,top)
	speed_box.size=Vector2(speed_size,row_height)
	place(host.speed_picker,Rect2(speed_box.position,Vector2(speed_size,row_height)))
	# Right: Build, Crew, Orders, Business and Menu, each an icon over its name.
	var right: float=1420.0+wide
	var button_width: float=row_height+(22.0 if compact else 16.0)
	# Large text widens every strip button to the longest caption, so captions grow instead of shrinking.
	var caption_font: Font=top_buttons[0].get_theme_font("font")
	# #62: the strip has room for larger captions only on the wider canvas of a phone.
	var strip_text: int=(caption+2 if phone else 18+extra) if compact else caption+1
	for button in top_buttons:
		# #314: count the face's own margins, so no caption (or its badge) trims "Orders" to "Order…".
		var margins: float=button.get_theme_stylebox("normal").get_minimum_size().x
		button_width=maxf(button_width,caption_font.get_string_size(L.t("Build") if compact and button==host.mode_button else button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,strip_text).x+margins+2.0)
	for index in range(top_buttons.size()-1,-1,-1):
		right-=button_width
		place(top_buttons[index],Rect2(right,top,button_width,row_height),strip_text)
		right-=6.0
	# An icon over its name stands taller than the row, so the whole strip takes the tallest button's height.
	var strip_height: float=row_height
	for button in top_buttons: strip_height=maxf(strip_height,button.size.y)
	for control in chips.slice(1)+top_buttons+[campaign_button,host.order_button,host.play_button,speed_box,host.speed_picker]: control.size.y=strip_height
	if speed_chip!=null: speed_chip.custom_minimum_size.y=strip_height
	# #43: Run and speed shift left of the icon buttons; a window too narrow for that gives them a second row.
	var group: float=order_space+run_width+6.0+speed_size
	# The ticket also says what the shift does to trust, so in a very narrow row this button is the first to go.
	if campaign_button.visible and top_buttons[0].position.x-6.0-group<x:
		campaign_button.hide()
		x-=campaign_width+8
	if compact and host.build_mode:
		# #62: Build changes to Live floor, which is longer in Spanish; the button grows into the free space on its left.
		var room: float=top_buttons[0].position.x-6.0-x
		if room>=group: room-=group
		var needs: float=caption_font.get_string_size(L.t("Live floor"),HORIZONTAL_ALIGNMENT_LEFT,-1,strip_text).x+top_buttons[0].get_theme_stylebox("normal").get_minimum_size().x+2.0
		var grow: float=clampf(needs-button_width,0.0,maxf(0.0,room))
		top_buttons[0].position.x-=grow
		top_buttons[0].size.x+=grow
	var fitted: float=minf(maxf(centre_left,x),top_buttons[0].position.x-6.0-group)
	var second_row: bool=fitted<x
	if second_row: fitted=centre_left
	host.order_button.position=Vector2(fitted,top+(strip_height+8.0 if second_row else 0.0))
	host.play_button.position=host.order_button.position+Vector2(order_space,0)
	speed_box.position=host.play_button.position+Vector2(run_width+6.0,0)
	host.speed_picker.position=speed_box.position
	for button in host.optional_toolbar: button.visible=true
	host.floor_tools.visible=false
	host.floor_caption.visible=false
	host.floor_cursor_button.visible=false
	host.game_menu.flat=false
	# Under the strip: the Ghost comparison and the lens legend, centred over the floor.
	var under: float=top+row_height+8.0
	# A strip button with large text can stand taller than the row; everything below starts under the tallest.
	for button in top_buttons+[host.play_button]: under=maxf(under,button.position.y+button.size.y+8.0)
	strip_under=under
	# #62: large text folds the top strip onto two rows; the experiment desk starts below both.
	if host.experiment_panel!=null:
		# #62: larger text wraps in the rows of buttons instead of pushing the panel off a small window.
		for button in host.experiment_panel.find_children("*","Button",true,false):
			if not button.get_parent() is HBoxContainer or button is OptionButton: continue
			button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF
			button.size_flags_horizontal=Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
		host.experiment_panel.position.y=maxf(160.0,under)
		host.experiment_panel.get_child(0).custom_minimum_size.y=705.0-host.experiment_panel.position.y
		host.experiment_panel.reset_size()
	place(host.compare,Rect2(320+wide*0.5,under,800,(52 if compact else 36)),(body-4 if compact else 11+extra))
	host.compare.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	host.compare.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	host.compare.add_theme_stylebox_override("normal",UiTheme.panel_style(UiTheme.CREAM,12,UiTheme.INK,2,0))
	host.compare.add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	host.compare.add_theme_font_override("font",UiTheme.strong_font())
	var overlay_top: float=under
	place(host.overlay_legend,Rect2(360+wide*0.5,under+4.0,720,24),caption+1)
	host.overlay_legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	host.floor_camera.show_legend()
	host.overlay_legend.add_theme_color_override("font_color",UiTheme.INK)
	var bottom: float=886.0 if bar_height==0.0 else 892.0-bar_height
	# Left floor-tool rail.
	var rail_top: float=overlay_top
	# A compact rail shows icons only, square, and names each tool on hover.
	var rail_size: Vector2=Vector2.ONE*maxf(60.0,UiTheme.on_screen(46.0,window)) if compact else Vector2(60,58)
	# The whole rail fits above the bottom edge, even in the smallest window.
	if compact: rail_size=Vector2.ONE*maxf(44.0,minf(rail_size.x,floorf((bottom-rail_top)/rail.size())-6.0))
	# #62: the order book starts at 98, so a widened rail moves towards the edge instead of under it.
	var rail_left: float=clampf(92.0-rail_size.x,2.0,20.0)
	# #326: everything on the left starts clear of the rail, which a small window widens.
	var left: float=maxf(100.0,rail_left+rail_size.x+12.0)
	for index in rail.size():
		var button: Button=rail[index]
		place(button,Rect2(rail_left,rail_top+index*(rail_size.y+6),rail_size.x,rail_size.y),(18 if compact else 11)+extra)
		button.add_theme_constant_override("h_separation",0)
		button.add_theme_font_override("font",UiTheme.strong_font())
		# Icon-only in compact: a larger glyph centred in the square; otherwise above the caption.
		var glyph: TextureRect=button.get_child(0)
		var side: float=roundf(rail_size.x*0.5) if compact else 22.0
		# Icons are drawn pixel by pixel, so redraw one only when its size changes.
		if glyph.texture==null or glyph.texture.get_width()!=int(side): glyph.texture=hud_icon(button.get_meta("tool"),int(side))
		glyph.set_anchors_preset(Control.PRESET_CENTER if compact else Control.PRESET_CENTER_TOP)
		glyph.offset_left=-side*0.5
		glyph.offset_right=side*0.5
		glyph.offset_top=-side*0.5 if compact else 6.0
		glyph.offset_bottom=side*0.5 if compact else 28.0
	# Bottom: walls and camera, crew bar, mini-map, status line.
	walls_caption.add_theme_font_size_override("font_size",caption)
	for button in wall_buttons+camera_buttons:
		button.add_theme_font_size_override("font_size",body-1 if button in wall_buttons else body+4)
		button.custom_minimum_size=Vector2(target if button in camera_buttons else 60,target)
	walls_box.reset_size()
	walls_box.position=Vector2(left,bottom-walls_box.get_combined_minimum_size().y)
	var map_size: Vector2=Vector2(200,136)
	# #68: the walls row is gone (the rail's Walls button cycles it) and the camera buttons sit on the mini-map.
	camera_box.reset_size()
	var camera_size: Vector2=camera_box.get_combined_minimum_size()
	camera_box.position=Vector2(1420+wide-camera_size.x,bottom-map_size.y-8-camera_size.y)
	var crew_left: float=left
	crew_box.position=Vector2(crew_left,bottom-(66 if compact else 58))
	layout_crew()
	place(minimap,Rect2(Vector2(1420+wide,bottom)-map_size,map_size))
	# On a phone the row keeps room for two lines of a long notice, so the second one covers nothing.
	var status_height: float=38.0 if compact else 32.0
	if UiTheme.window_scale(window)<0.5: status_height=ceilf(UiTheme.on_screen(12.0,window)*2.2)
	status_font=(int(UiTheme.on_screen(14.0,window)) if compact else 14)+extra
	# #62: larger text goes to two lines at once; what the gaps of 8 above and below do not hold is kept free here.
	if extra>0: status_height=maxf(status_height,notice_lines(status_font)-16.0)
	var status_top: float=crew_box.position.y-8.0-status_height
	place(status_box,Rect2(left,status_top,1200+wide-left,status_height))
	place(host.status,Rect2(left+12,status_top+4,1176+wide-left,status_height-8.0),status_font)
	place(next_goal,Rect2(left,status_top,1200+wide-left,status_box.size.y),host.status.get_theme_font_size("font_size"))
	notice_rect=status_box.get_rect()
	host.status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	# #317: the job ticket stands above the notice line; alerts and the other shortcuts sit beside it.
	var notice_width: float=440.0 if compact else 360.0
	notice_left=left
	fit_notice()
	ticket_width=notice_width
	ticket_bottom=status_top-10.0
	goals_label.add_theme_font_size_override("font_size",maxi(body,int(UiTheme.on_screen(14.0,window))+extra))
	ticket_toggle.add_theme_font_size_override("font_size",maxi(body-2,least_text+extra))
	place(host.rush_promise_button,Rect2(left+8,ticket_bottom-target-8,notice_width-16,target),body-1)
	place_goals()
	# Alerts (ACC-120): the stoppage list sits beside the ticket.
	var side: float=(330 if compact else 260)
	place(host.alerts_button,Rect2(left+10+notice_width,status_top-target-10,side,target),body-1)
	place(happening_button,Rect2(left+10+notice_width,status_top-2*target-18,side,target),body-1)
	place(ghost_button,Rect2(left+10+notice_width,status_top-3*target-26,side,target),body-1)
	# Captions (PX-087) stack upward from the status line to the right edge, clear of the mini-map, and wrap.
	var caption_left: float=left+10+notice_width+(340 if compact else 270)
	caption_area=Rect2(caption_left,minf(status_top-10,bottom-map_size.y-8),1420+wide-caption_left,body)
	arrange_captions()
	var tool_size: Vector2=Vector2(220,maxf(54.0,target)) if compact else Vector2(196,UiTheme.TARGET)
	tool_size.x+=4*extra # larger text needs wider buttons
	# #43: the tool grid wraps before the camera buttons and mini-map.
	var per_row: int=clampi(int((camera_box.position.x-left)/(tool_size.x+8)),3,5)
	# #62: a long name or price wraps to a second line, so the rows are as tall as the tallest tool.
	bar_tools=SimpleMode.build_tools(host)
	for tool in host.build_tools:
		tool.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		tool.add_theme_font_size_override("font_size",body)
		tool.size=tool_size
		tool_size.y=maxf(tool_size.y,tool.size.y)
	tool_height=tool_size.y
	var tools_top: float=status_top-10-ceili(float(bar_tools.size())/per_row)*(tool_size.y+8)
	for index in bar_tools.size():
		var tool: Button=bar_tools[index]
		if host.build_tools.find(tool)<8:
			tool.expand_icon=true
			for state in ["normal","hover","pressed","focus","hover_pressed"]:
				tool.add_theme_color_override("icon_"+state+"_color",Color.WHITE)
			tool.add_theme_constant_override("icon_max_width",42 if compact else 38)
			tool.add_theme_constant_override("h_separation",6)
			tool.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			tool.alignment=HORIZONTAL_ALIGNMENT_CENTER
		var row: int=index/per_row
		var column: int=index%per_row
		place(tool,Rect2(left+column*(tool_size.x+8),tools_top+row*(tool_size.y+8),tool_size.x,tool_size.y),body)
	# Rotate takes a free cell of the grid; a full grid puts it at the right end of the hint row.
	var count: int=bar_tools.size()
	var grid_width: float=per_row*(tool_size.x+8)-8
	var spare: bool=count%per_row!=0
	var cell_width: float=maxf(150.0,body*7.0) if compact else 150.0
	var hint_height: float=maxf(30.0,ceilf(body*1.4))
	place(host.build_hint,Rect2(left,tools_top-4.0-hint_height,grid_width-(cell_width+8.0)*(1 if spare else 2),hint_height),body)
	var ribbon=UiTheme.panel_style(UiTheme.TEAL_DARK,8,UiTheme.INK,1,0)
	ribbon.set_content_margin_all(0)
	ribbon.content_margin_left=10
	host.build_hint.add_theme_stylebox_override("normal",ribbon)
	host.build_hint.add_theme_color_override("font_color",UiTheme.CREAM)
	host.build_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	host.build_hint.autowrap_mode=TextServer.AUTOWRAP_OFF
	host.build_hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	shelf.position=Vector2(left,tools_top-tool_size.y-14-shelf.fit(body,grid_width))
	hint_home=host.build_hint.position
	tools_depth=status_top-10.0-tools_top
	var cell: Vector2=Vector2(left+(count%per_row)*(tool_size.x+8),tools_top+(count/per_row)*(tool_size.y+8))
	rotate_slot=Rect2(cell if spare else Vector2(left+grid_width-cell_width,tools_top-tool_size.y-8),Vector2(cell_width,tool_size.y))
	place(rotate_button,rotate_slot,body)
	place(rooms_button,Rect2(left+grid_width-(cell_width if spare else cell_width*2.0+8.0),tools_top-tool_size.y-8,cell_width,tool_size.y),body)
	rooms_home=rooms_button.position
	# Inspector column and drawers sit under the overlay row.
	# A phone's card is wider and closer set, because the canvas is no taller there.
	worker_card.custom_minimum_size.x=(maxi(360,least_text*(23 if phone else 18)) if compact else 284)
	worker_card.get_child(0).add_theme_constant_override("separation",0 if phone else 7)
	place(worker_card,Rect2(1138+wide,overlay_top,284,0))
	dock_card()
	for label in [worker_role,worker_profile,worker_energy,worker_mood,worker_now,worker_statuses,worker_notice]: label.add_theme_font_size_override("font_size",body-1)
	worker_name.add_theme_font_size_override("font_size",value+3)
	for button in worker_buttons: button.add_theme_font_size_override("font_size",body)
	for control in [ask_button,card_hint]+machine_proxies: control.add_theme_font_size_override("font_size",maxi(16,least_text))
	# #327: panel text uses the HUD's body size, so large text grows it too.
	for label in [host.report_text,host.business_text,host.people_text]:
		if label!=null: label.add_theme_font_size_override("font_size",body)
	if change_marker!=null: change_marker.add_theme_font_size_override("font_size",maxi(16+extra,least_text))
	figure_body=(20 if compact else 14)+extra
	if host.shell!=null and host.shell.guide_card!=null:
		var guide: PanelContainer=host.shell.guide_card
		if guide.theme!=null: UiTheme.set_text_size(guide.theme,maxi(host.shell.menu_text_size(),least_text))
		guide.custom_minimum_size.x=maxf(275.0,least_text*17.0)
		guide.position=Vector2(left,overlay_top)
		guide.reset_size()
	# #309: the workshop case card sits beside the tool rail like the guide card.
	if host.workshop_guide!=null and host.workshop_guide.heading!=null:
		host.workshop_guide.theme=UiTheme.text_theme(least_text)
		host.workshop_guide.heading.add_theme_font_size_override("font_size",maxi(16,least_text))
		host.workshop_guide.position=Vector2(left,overlay_top)
		host.workshop_guide.fit()
	layout_order_book(left,under,status_top-10.0,extra)
	sync()
	host.place_alert_badges()


## #62: in a small window the order book is as wide and tall as its text needs; at full size it stands where it was built.
var book_home: Array=[]

func layout_order_book(left: float, top: float, bottom: float, extra: int) -> void:
	if book_home.is_empty():
		for node in host.orders_drawer:
			var font_size: int=-1 if node is Container else (14 if node is Button else int(node.get_meta("original_font",node.get_theme_font_size("font_size"))))
			book_home.append([node,node.get_rect(),font_size])
	for home in book_home: place(home[0],home[1],home[2]+(extra if home[0] is Label or home[0] is Button else 0))
	for row in host.order_box.get_children(): fit_order_row(row)
	host.policy_button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF
	host.policy_button.clip_text=compact
	host.orders_drawer[4].modulate.a=0.0 if compact else 1.0  # its caption gives its place to the list
	host.order_box.add_theme_constant_override("separation",6 if compact else 10)
	host.order_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
	if not compact and bar_height==0.0:
		# Larger floor text makes the first row of buttons taller, so it moves up off the second.
		var over: float=maxf(0.0,maxf(host.cap_button.get_rect().end.y,host.policy_button.get_rect().end.y)+2.0-host.release_rule_button.position.y)
		for button in [host.cap_button,host.policy_button]: button.position.y-=over
		return
	var words: int=maxi(16,least_text)+extra
	var line: float=ceilf(words*1.45)
	var width: float=words*20.0
	var inner: float=width-24.0
	var x: float=left+12.0
	var half: float=(inner-8.0)*0.5
	var short: float=floorf(inner*0.4)
	# Two lines inside the button's own edges, so the long dispatch rule is read whole and stays off the row below.
	var action: float=ceilf(host.policy_button.get_theme_font("font").get_height(words)*2.0+host.policy_button.get_theme_stylebox("normal").get_minimum_size().y)+4.0
	var y: float=top+8.0
	place(host.orders_drawer[0],Rect2(left,top,width,bottom-top))
	place(host.orders_drawer[1],Rect2(x,y,inner,line),words)
	y+=line+4.0
	place(host.order_filter,Rect2(x,y,inner,line+16.0),words)
	y+=line+22.0
	sync_figures()
	var figures: Control=figure_rows["orders"]
	place(figures,Rect2(x,y,inner,figures.get_combined_minimum_size().y))
	y+=figures.size.y+8.0
	var actions: float=bottom-10.0-action-8.0-line-14.0
	place(host.order_scroll,Rect2(x,y,inner,maxf(60.0,actions-8.0-y)))
	place(host.cap_button,Rect2(x,actions,short,action),words)
	place(host.policy_button,Rect2(x+short+8.0,actions,inner-short-8.0,action),words)
	place(host.release_rule_button,Rect2(x,actions+action+8.0,half,line+14.0),words)
	place(host.priorities_button,Rect2(x+half+8.0,actions+action+8.0,half,line+14.0),words)

func fit_order_row(row: Button) -> void:
	row.add_theme_font_size_override("font_size",maxi(13,least_text))
	row.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF


func place(control: Control, rect: Rect2, font_size: int=-1) -> void:
	control.position=rect.position
	control.size=rect.size
	if font_size>0: control.add_theme_font_size_override("font_size",font_size)


func layout_crew() -> void:
	var diameter: float=54.0 if compact else 46.0
	for avatar in avatars: avatar.custom_minimum_size=Vector2(diameter,diameter)
	# A larger crew scrolls: the portraits stay left of the mini-map, with arrows, wheel and keyboard focus.
	var shown: int=avatars.filter(func(avatar): return avatar.visible).size()
	var wanted: float=shown*diameter+maxf(0.0,shown-1.0)*6.0
	var limit: float=CREW_RIGHT+host.extra_width-crew_box.position.x-28.0
	var overflow: bool=wanted>limit
	crew_back.visible=overflow
	crew_next.visible=overflow
	crew_scroll.custom_minimum_size=Vector2(maxf(diameter,minf(wanted,limit-112.0 if overflow else limit)),diameter)
	crew_box.reset_size()
	if overflow:
		var bar: HScrollBar=crew_scroll.get_h_scroll_bar()
		crew_back.disabled=crew_scroll.scroll_horizontal<=0
		crew_next.disabled=crew_scroll.scroll_horizontal>=int(wanted-crew_scroll.custom_minimum_size.x) and bar!=null


func crew_arrow(text: String, help: String, direction: int) -> Button:
	var button=Button.new()
	button.text=text
	button.add_theme_font_size_override("font_size",24)
	button.theme_type_variation="ChipButton"
	button.custom_minimum_size=Vector2(UiTheme.TARGET,UiTheme.TARGET)
	button.focus_mode=Control.FOCUS_NONE
	UiTheme.set_accessible(button,L.t(help))
	button.pressed.connect(func():
		crew_scroll.scroll_horizontal+=int(direction*crew_scroll.size.x*0.8)
		layout_crew())
	button.hide()
	return button


func worker_department(worker: Dictionary) -> Dictionary:
	var department_id: String=str(worker.get("department",""))
	if department_id.is_empty():
		var skills: Array=worker.get("skills",[])
		var stage: int=int(skills[0]) if not skills.is_empty() else 1
		department_id=str(Catalogue.stage(stage).get("department","office"))
	for department in Catalogue.data().get("departments",[]):
		if department.id==department_id: return department
	return {"id":department_id,"name":department_id.capitalize(),"colour":"#7e8f55"}


func worker_state(worker: Dictionary) -> String:
	var model=host.model
	if model.worker_incident_active(worker): return "stopped"
	if model.window_active(worker.get("personal_leave",[])) or not model.roster_window_active(worker) or model.calendar_break_active(worker) or worker.get("break_until",0)>model.s.minute:
		return "off"
	var wellbeing: Dictionary=worker.get("wellbeing",{})
	if wellbeing.has("notice") or int(wellbeing.get("fatigue",0))>=Wellbeing.TIRED or worker.has("aisle_wait_tile"): return "attention"
	return "working"


func worker_activity(worker: Dictionary) -> String:
	var task: String=str(worker.get("task","Idle"))
	# #341: an idle worker's routine duty, such as cleaning or calibrating.
	if not IdleDuties.label(worker).is_empty(): return IdleDuties.label(worker)
	if worker.get("job",-1)>=0 and worker.job<host.model.s.jobs.size():
		return "%s · order %02d %s" % [task,worker.job+1,host.model.s.jobs[worker.job].name]
	return task


func crew_badge(index: int) -> String:
	return "%02d" % (index+1)

func reveal_avatar(avatar: Avatar) -> void:
	# Wait for the roster's container to finish sorting newly added buttons.
	await crew_scroll.get_tree().process_frame
	if not is_instance_valid(avatar): return
	if avatar.is_visible_in_tree() and avatar.chosen:
		crew_scroll.ensure_control_visible(avatar)
		layout_crew()

func sync_crew() -> void:
	var workers: Array=host.model.s.workers
	var active: Array=[]
	for index in workers.size():
		if not workers[index].has("departed"): active.append(index)
	dense_crew=active.size()>12
	while avatars.size()<active.size():
		var avatar=Avatar.new()
		avatar.focus_mode=Control.FOCUS_ALL
		avatar.flat=true
		avatar.pressed.connect(func(): host.select_worker(avatar.get_meta("worker",-1)))
		crew_row.add_child(avatar)
		avatars.append(avatar)
	for slot in avatars.size():
		var avatar: Avatar=avatars[slot]
		avatar.visible=slot<active.size()
		if not avatar.visible: continue
		var index: int=active[slot]
		var worker: Dictionary=workers[index]
		var department: Dictionary=worker_department(worker)
		avatar.set_meta("worker",index)
		avatar.initial=crew_badge(index) if dense_crew else str(worker.name).left(1).to_upper()
		avatar.ring=Color(str(department.colour))
		avatar.skin=Color(SKIN[index%SKIN.size()])
		avatar.state=worker_state(worker)
		if index==host.selected_worker and not avatar.chosen:
			reveal_avatar.call_deferred(avatar)
		avatar.chosen=index==host.selected_worker
		## Screen-reader equivalent of the floor markers (ACC-020): every marker line is in the name.
		var markers: String=host.crew_marker_text(worker) if host.has_method("crew_marker_text") else ""
		var spoken: String=L.f("%s, %s, %s",[worker.name,L.department_name(department),L.t(UiTheme.STATES[avatar.state].word).to_lower()])
		if not markers.is_empty(): spoken+=", "+markers
		avatar.set_meta("markers",markers)
		if dense_crew: spoken="#"+avatar.initial+" · "+spoken+" · "+L.t("Hold Alt to show crew numbers")
		UiTheme.set_accessible(avatar,spoken,L.dynamic(worker_activity(worker))+"\n"+(L.f("Floor markers: %s",markers) if not markers.is_empty() else L.t("No floor markers")))
		var look: int=hash([avatar.initial,avatar.ring,avatar.skin,avatar.state,avatar.chosen])
		if look!=int(avatar.get_meta("look",0)):
			avatar.set_meta("look",look)
			avatar.queue_redraw()
	layout_crew()


## #62: a long machine name or large text widens the card; it grows to the left, never off the window.
func dock_card() -> void:
	worker_card.position.x=1422.0+host.extra_width-maxf(worker_card.size.x,worker_card.get_combined_minimum_size().x)

func sync_worker_card() -> void:
	var index: int=host.selected_worker
	var workers: Array=host.model.s.workers
	var show_worker: bool=index>=0 and index<workers.size() and not workers[index].has("departed") and host.active_drawer.is_empty() and not host.build_mode
	var show_machine: bool=host.active_drawer=="machine" and not host.build_mode
	card_kind="worker" if show_worker else ("" if not show_machine else ("machine" if host.selected_station>=0 and host.selected_station<host.model.s.stations.size() else "empty"))
	# #325: an inspected order fills the card when no worker or machine does; picking either one replaces it for good.
	if not card_kind.is_empty() or not host.active_drawer.is_empty(): host.inspected_order=-1
	elif host.inspected_order>=0 and host.inspected_order<host.model.s.jobs.size() and not host.build_mode: card_kind="order"
	# Docked panels cover the card; showing both left clipped fragments of it around the panel edge.
	worker_card.visible=not card_kind.is_empty() and not dock_panels().any(func(panel): return panel.visible)
	for node in worker_section: node.visible=card_kind=="worker" or card_kind=="machine"
	crew_portrait.visible=card_kind=="worker"
	worker_profile.visible=card_kind=="worker"
	worker_statuses.visible=false
	worker_buttons[0].get_parent().visible=card_kind=="worker"
	machine_actions.visible=card_kind=="machine" or card_kind=="empty" or card_kind=="order"
	# #299: the card's own readouts replace the drawer readout, which stays on hover over the cause line.
	host.inspector.visible=false
	card_hint.visible=card_kind=="empty"
	ask_button.visible=card_kind in ["worker","machine","order"]
	ask_button.text=L.t("What is this?")
	worker_role.visible=card_kind!="empty"
	if card_kind=="machine" or card_kind=="empty":
		sync_machine_card()
		return
	for walk in hunts: walk.sync_card()
	if card_kind=="order":
		sync_order_card()
		return
	if not show_worker: return
	var worker: Dictionary=workers[index]
	var department: Dictionary=worker_department(worker)
	var wellbeing: Dictionary=worker.get("wellbeing",{})
	var fatigue: int=int(wellbeing.get("fatigue",0))
	var energy: int=100-roundi(100.0*fatigue/Wellbeing.FATIGUE_MAX)
	var state: String=worker_state(worker)
	crew_portrait.present(worker,host.floor_painter.crew_cloth())
	worker_name.text=str(worker.name)
	var skills: Array=[]
	for skill in worker.get("skills",[]): skills.append(L.t(Catalogue.STAGE_NAMES[clampi(int(skill),0,Catalogue.STAGE_NAMES.size()-1)]))
	worker_role.text="%s · %s" % [L.department_name(department),", ".join(skills) if not skills.is_empty() else L.t("No qualifications yet")]
	worker_energy.text=L.f("Energy %d%% · %s",[energy,L.t(Wellbeing.fatigue_label(fatigue))])
	worker_energy_bar.value=energy
	var morale: int=int(wellbeing.get("morale",Wellbeing.MORALE_START))
	worker_mood.text=L.f("Mood %d / 100",morale)
	worker_mood_bar.value=morale
	worker_now.text=L.f("Now: %s\nState: %s",[L.dynamic(worker_activity(worker)),L.t("On shift" if state=="working" else UiTheme.STATES[state].word)])
	worker_notice_box.visible=wellbeing.has("notice") or state=="stopped"
	worker_notice.text=L.t("Notice given · talk to them before they leave." if wellbeing.has("notice") else "Stopped · an incident has interrupted their work.")
	var licences: Array=worker.get("licences",[]).map(func(licence): return L.t(str(licence)))
	var default_wage: float=0.0 if host.model.s.get("workplace",{}).get("custom_roster",false) else 0.5
	worker_profile.text=L.f("Wage %s/h · %s",[host.model.dollars(roundi(60.0*float(worker.get("wage",default_wage)))),
		L.f("Licences: %s",", ".join(licences)) if not licences.is_empty() else L.t("No licences")])
	var statuses: PackedStringArray=worker_status_lines(worker)
	worker_statuses.text="
".join(statuses)
	worker_statuses.visible=not statuses.is_empty()
	UiTheme.set_accessible(worker_energy_bar,worker_energy.text)
	UiTheme.set_accessible(worker_mood_bar,worker_mood.text)


## #297: each non-urgent status, what it means and what would help. Notice and incidents use the issue line.
func worker_status_lines(worker: Dictionary) -> PackedStringArray:
	var model=host.model
	var lines: PackedStringArray=[]
	var wellbeing: Dictionary=worker.get("wellbeing",{})
	var fatigue: int=int(wellbeing.get("fatigue",0))
	if fatigue>=Wellbeing.EXHAUSTED: lines.append(L.t("Exhausted · works 30% slower. Send them on a break."))
	elif fatigue>=Wellbeing.TIRED: lines.append(L.t("Tired · works 15% slower. A break restores energy."))
	var break_left: int=int(worker.get("break_until",0))-int(model.s.minute)
	if break_left>0: lines.append(L.f("On break · back in %s.",L.duration(int(break_left))))
	if int(worker.get("training",0))>0: lines.append(L.f("Training · %s left before they can work.",L.duration(int(worker.training))))
	if worker.has("aisle_wait_tile"): lines.append(L.t("Waiting in an aisle · clear the route so they can pass."))
	var morale: int=int(wellbeing.get("morale",Wellbeing.MORALE_START))
	if wellbeing.has("notice") and Wellbeing.last_decision(wellbeing)=="ignored":
		lines.append(L.t("After an unanswered request, a new promise earns no morale boost until kept."))
	if wellbeing.has("ambition"):
		var wish: String=L.dynamic(Wellbeing.ambition_text(model,str(wellbeing.ambition)))
		if morale<40 and not wellbeing.has("notice"): lines.append(L.f("Low morale · %s. Supporting that lifts their mood.",wish))
		else: lines.append(L.f("Ambition · %s.",wish))
	return lines


## #325: an order fills the card with its name, due time and state; only Close shows, the traveler is the report it opened from.
func sync_order_card() -> void:
	var job: Dictionary=host.model.s.jobs[host.inspected_order]
	worker_name.text=L.f("#%02d %s",[host.inspected_order+1,L.job(job.name)])
	worker_role.text=L.f("Order · due minute %d · %s",[int(job.due),L.dynamic(host.model.reason(job))])
	worker_notice_box.visible=false
	for proxy in machine_proxies:
		proxy.visible=not proxy.has_meta("source")
		if proxy.visible: UiTheme.set_accessible(proxy,L.t("Close"),L.t("Close the inspector and clear the selection."))


## #325: a machine fills the same card as a worker: its name, its state, the readout and one issue line.
## Only the actions the player can use now show; with no machine selected, a short hint replaces them.
func sync_machine_card() -> void:
	var empty: bool=card_kind=="empty"
	worker_name.text=L.t("Inspector") if empty else L.dynamic(host.model.station_name(host.model.s.stations[host.selected_station]))+Status.twin_number(host.model,host.selected_station)
	card_hint.text=DeviceWords.say("Click a machine or a person on the floor to inspect it.")
	var issue: String="" if empty else host.hud_panels.machine_issue(host.selected_station)
	if not empty:
		var activity: String=host.model.station_activity(host.selected_station)
		worker_role.text=L.f("Machine · %s",Status.state_text(issue if Status.STATES.has(issue) else activity))
	worker_notice_box.visible=not issue.is_empty()
	if not issue.is_empty(): worker_notice.text=Status.state_text(issue) if Status.STATES.has(issue) else L.t(issue)
	for proxy in machine_proxies:
		proxy.text=L.t(proxy.get_meta("word"))
		if not proxy.has_meta("source"):
			proxy.visible=not empty
			UiTheme.set_accessible(proxy,L.t("Close"),L.t("Close the inspector and clear the selection."))
			proxy.tooltip_text=L.t("Close")
			continue
		var source: Button=proxy.get_meta("source")
		proxy.visible=not empty and source.visible and not source.disabled
		var caption: String=source.text.strip_edges()
		# G-046: a machine that stands for want of a qualified person offers the way to one.
		if source==host.crew_toggle: proxy.visible=proxy.visible and host.inventory_surface.lacks_people(host.selected_station)
		# #1352: a machine that is down says so on the button.
		if source==host.station_service_button and host.model.s.stations[host.selected_station].get("broken",false): proxy.text=L.t(caption)
		proxy.tooltip_text=caption+("\n"+source.tooltip_text if not source.tooltip_text.is_empty() and source.tooltip_text!=caption else "")
		UiTheme.set_accessible(proxy,caption,source.tooltip_text)
	if not empty: fill_machine_readouts(host.selected_station,issue)
	# #432: the guide hides these actions on purpose, so it is the only voice while it runs.
	if not empty and not (host.shell!=null and host.shell.guiding()):
		card_hint.text="\n".join(unavailable_reasons(host.selected_station))
		card_hint.visible=not card_hint.text.is_empty()
	for walk in hunts: walk.sync_card()


## #69: the card hides actions that cannot be used, so it says why and what to do next.
func unavailable_reasons(index: int) -> PackedStringArray:
	var model=host.model
	var station: Dictionary=model.s.stations[index]
	var out: PackedStringArray=[]
	if model.station_level(station)<3:
		var cost: int=model.equipment_upgrade_cost(station)
		if model.shift_ended(): out.append(L.t("Upgrade: the shift has ended. Start the next shift first."))
		elif station.get("broken",false): out.append(L.t("Upgrade: the machine is broken down. Repair it first."))
		elif station.busy>=0: out.append(L.t("Upgrade: the machine has a batch on it. Wait until it is finished."))
		elif int(station.get("fixture_ready",0))>model.s.minute: out.append(L.f("Upgrade: new equipment is being commissioned until minute %d.",[int(station.fixture_ready)]))
		elif not model.station_available(station): out.append(L.t("Upgrade: the machine is not available yet. Wait for it, or clear what is stopping it."))
		elif model.s.cash<cost: out.append(L.f("Upgrade: costs %s and you have %s. Wait for customer payments.",[L.money(cost),L.money(int(model.s.cash))]))
	if host.hud_panels.machine_issue(index)=="Assignment interrupted":
		var cover: Dictionary=model.cover_for(index)
		if cover.has("refusal"): out.append(L.f("Cover: %s",L.dynamic(cover.refusal)))
	if not model.s.has("supply"): out.append(L.t("Maintain: this scenario has no maintenance. Start a campaign from the main menu to manage it."))
	return out


## #299: a machine's health, the process it runs and how far through, and the measured cause, in the same
## readouts a worker uses. An emergency adds its description to the issue line.
func fill_machine_readouts(index: int, issue: String) -> void:
	var model=host.model
	var station: Dictionary=model.s.stations[index]
	var interval: int=model.SERVICE_INTERVAL
	var wear: int=int(station.get("wear",0))
	var health: int=clampi(100-roundi(100.0*wear/interval),0,100)
	worker_energy_bar.visible=model.s.has("supply")
	if not model.s.has("supply"): worker_energy.text=L.t("Condition is not tracked on this floor")
	elif station.get("service_left",0)>0:
		worker_energy.text=L.f("Repair · %s left" if station.get("broken",false) else "Maintenance · %s left",L.duration(int(station.service_left)))
	elif station.get("broken",false):
		health=0
		worker_energy.text=L.t("Broken · a spare part is needed")
	elif wear>=interval: worker_energy.text=L.f("Health %d%% · worn, work runs 8m slower",health)
	else: worker_energy.text=L.f("Health %d%% · service due in %s",[health,L.duration(int(interval-wear))])
	worker_energy_bar.value=health
	var busy: int=int(station.busy)
	var worker: Dictionary=model.s.workers[busy] if busy>=0 else {}
	var job_index: int=int(worker.get("job",-1))
	if job_index<0 or job_index>=model.s.jobs.size():
		var waiting: int=model.floor_jobs().filter(func(job): return job.status=="Waiting" and job.stage==station.kind).size()
		worker_mood.text=L.f("No work running · %d waiting",waiting)
		worker_mood_bar.hide()
	else:
		var job: Dictionary=model.s.jobs[job_index]
		var process: String=L.t(Catalogue.STAGE_NAMES[clampi(int(job.stage),0,Catalogue.STAGE_NAMES.size()-1)])
		var order: String="#%02d %s" % [int(job.id)+1,L.job(job.name)]
		worker_mood_bar.visible=worker.task=="Processing"
		if worker.task=="Processing":
			var total: int=maxi(1,int(worker.get("processing_total",worker.remaining)))
			var done: int=clampi(total-int(worker.remaining),0,total)
			worker_mood.text=L.f("%s · %s · %d of %dm",[process,order,done,total])
			worker_mood_bar.value=100.0*done/total
		else: worker_mood.text=L.f("%s · %s · %s",[process,order,L.dynamic(str(worker.task))])
	var cause: Array[String]=host.inventory_surface.inspector_lines(index)
	worker_now.text=cause[0] if not cause.is_empty() else L.f("%d processing minutes so far",int(station.worked))
	worker_now.mouse_filter=Control.MOUSE_FILTER_PASS
	worker_now.tooltip_text=(host.inspector.text+"
"+host.inspector.tooltip_text).strip_edges()
	UiTheme.set_accessible(worker_energy_bar,worker_energy.text)
	UiTheme.set_accessible(worker_mood_bar,worker_mood.text)
	var hold: Dictionary=model.active_safety_hold(station)
	if not hold.is_empty(): worker_notice.text+="
"+L.dynamic(str(hold.get("hazard","")))


## Tooltips name the default key in parentheses; show the key the player has actually chosen (ACC-084).
const KEY_HINTS={"(W)":"walls","(Q)":"camera_left","(E)":"camera_right","(V)":"routes"}

func shown_keys(text: String) -> String:
	for hint in KEY_HINTS:
		if text.contains(hint): text=text.replace(hint,"(%s)" % OS.get_keycode_string(host.shell.shortcut(KEY_HINTS[hint])))
	return text

## #221: controls with a keyboard shortcut end their tooltip with the key the player has bound, so hovering
## teaches it. Idempotent: the last suffix is stripped before the next is added, and a tooltip that already
## names the key (the top strip, rail and camera buttons) is left alone.
func hint_shortcuts() -> void:
	var pairs: Array=[[host.play_button,"run"]]
	for button in wall_buttons: pairs.append([button,"walls"])
	for pair in pairs: add_key_hint(pair[0],OS.get_keycode_string(host.shell.shortcut(pair[1])))


func add_key_hint(control: Control, key: String) -> void:
	var tip: String=control.tooltip_text
	var old: String=str(control.get_meta("key_hint","")) if control.has_meta("key_hint") else ""
	if not old.is_empty(): tip=tip.trim_suffix(old)
	var suffix: String=" (%s)" % key
	if tip.contains(suffix.strip_edges()) or tip.contains("[%s]" % key): control.remove_meta("key_hint")
	else:
		control.tooltip_text=tip+suffix
		control.set_meta("key_hint",suffix)


func sync() -> void:
	if host==null or host.model==null: return
	var clock: Dictionary=host.model.calendar_snapshot()
	var shift: int=int(host.model.s.get("business",{}).get("shift",1))
	clock_caption.text=L.f("SHIFT %d",shift) if compact else L.f("%s · SHIFT %d",[L.weekday_short(str(clock.weekday)).to_upper(),shift])
	clock_value.text=L.clock_time(int(clock.hour),int(clock.minute))
	# Sweep (HC-19): evening and night shifts say so beside the clock.
	var light: String=str(host.floor_painter.daylight().phase) if host.get("floor_painter")!=null else "day"
	if light!="day" and not compact: clock_caption.text+=" · "+L.t({"night":"NIGHT","dusk":"EVENING","dawn":"DAWN"}[light])
	clock_value.get_parent().get_parent().tooltip_text=L.f("%s · %s",[L.date_label(clock),L.t("Shift clock")])
	cash_value.text=L.money(int(host.model.s.cash))
	var cash_chip: Control=cash_value.get_parent().get_parent()
	if host.model.s.cash<0: cash_chip.add_theme_stylebox_override("panel",UiTheme.panel_style(UiTheme.WARN_TINT,12,UiTheme.WARN_INK,2,0))
	else: cash_chip.remove_theme_stylebox_override("panel")
	cash_value.add_theme_color_override("font_color",UiTheme.INK if host.model.s.cash>=0 else UiTheme.WARN_INK)
	if change_marker==null:
		change_marker=ChangeMarker.new(func(): return host.model,host.iso)
		host.ui.add_child(change_marker)
		host.ui.move_child(change_marker,0) # #62: a note on the floor, so pages cover it
	change_marker.sync()
	sync_cash_slip()
	ontime_caption.text=L.t("ON TIME") if compact else L.f("ON TIME · %d OPEN",host.model.open_orders())
	var promises: Dictionary=Insights.totals(host.model) # G-201: the same count as the shift report
	ontime_value.text="%d / %d" % [promises.on_time,promises.due]
	ontime_value.get_parent().get_parent().tooltip_text=L.f("Promises kept: %d of %d orders delivered or overdue · %d open · %s cash",[promises.on_time,promises.due,host.model.open_orders(),L.money(int(host.model.s.cash))])
	localise()
	for index in overlay_chips.size():
		var on: bool=index==host.floor_view
		overlay_chips[index].theme_type_variation="ChipButtonOn" if on else "ChipButton"
		overlay_chips[index].text=("• " if on else "")+L.t(host.FLOOR_VIEWS[index])
		overlay_chips[index].set_pressed_no_signal(on)
	for index in wall_buttons.size():
		var on: bool=index==host.wall_view.mode
		wall_buttons[index].theme_type_variation="ChipButtonAccent" if on else "ChipButton"
		wall_buttons[index].text=("• " if on else "")+L.t(host.wall_view.MODE_NAMES[index])
		UiTheme.set_accessible(wall_buttons[index],L.f("Walls %s",L.t(host.wall_view.MODE_NAMES[index].to_lower()))+(" · "+L.t("selected") if on else ""),L.t(host.wall_view.MODE_HELP[index]))
		wall_buttons[index].set_pressed_no_signal(on)
	var rail_on: Dictionary={"Select":host.build_kind<0 and not host.moving and not host.walking and not host.keyboard_floor,"Machines":host.active_drawer=="machine",
		"Lenses":host.floor_view!=0}
	for button in rail:
		button.theme_type_variation="RailButtonOn" if rail_on.get(button.get_meta("tool"),false) else "RailButton"
	var drawer_open: bool=host.active_drawer=="orders"
	if speed_chip!=null: speed_chip.text="%d×" % host.speed_picker.get_selected_id()
	# #327: the Ghost comparison lives in the shift report's figures, not on the floor.
	host.compare.visible=false
	sync_figures()
	covered=[desk_open(),crowded()]
	for chip in chips.slice(1): chip.visible=not (host.report_panel.visible and host.session_panels.other_floor)
	if caption_box!=null: caption_box.visible=not host.report_panel.visible and caption_rows.any(func(row): return int(row.shown)>=0)
	var floor_cards: bool=not host.build_mode and not drawer_open and not desk_open()
	# Decided here, so a drawer that opens or closes between two refreshes hides or returns it at once.
	host.rush_promise_button.visible=floor_cards and host.report_dialogs.Investigation.pinned_promise(host)>=0
	host.alerts_button.visible=not host.build_mode and not desk_open() and not host.alerts_button in yielded
	# #62: a small window's second-row speed buttons would draw over the Business desk.
	if speed_box!=null: speed_box.visible=not host.report_panel.visible and not (compact and desk_open())
	# #317: the ticket carries the case title and targets; events show as fading notices.
	host.event_label.visible=false
	host.mission.visible=false
	sync_goals()
	if host.build_mode and bar_tools!=SimpleMode.build_tools(host): layout(compact,text_extra) # another order needs other machines
	catalogue_button.visible=host.build_mode
	# #43: moving a machine from its card also gets on-screen Rotate and Cancel.
	var card_move: bool=host.moving and not host.build_mode
	rotate_button.visible=host.build_mode or host.moving
	rooms_button.visible=host.build_mode and not SimpleMode.enabled(host)
	if not host.build_mode or host.build_kind>=0 or host.moving: shelf.rooms_open=false
	if not host.build_mode or shelf.rooms_open: shelf.family=-1
	var painting: bool=not host.placement_tool.painted.is_empty()
	rooms_button.text=L.f("Build · %s",L.money(host.placement_tool.paint_price())) if painting else L.t("Draw room" if host.placement_tool.pulling.is_empty() else "Build")
	# The floor stays clear while a room is being painted.
	shelf.sync(shelf.ROOMS if shelf.rooms_open else shelf.family)
	# #1223: once a machine or item is picked, the shelf and family buttons leave the floor until it is placed or cancelled.
	# G-127: that holds for a room, a plain station and a move too, and the hint drops into their place.
	var placing: bool=host.build_mode and (host.build_kind>=0 or host.moving or host.placement_tool.site_tool_active())
	if placing: shelf.hide()
	host.build_hint.position=hint_home+Vector2(0,tools_depth if placing else 0.0)
	rooms_button.position=rooms_home+Vector2(0,tools_depth if placing else 0.0)
	for tool in host.build_tools: tool.visible=host.build_mode and not placing and tool in bar_tools
	if placing: rooms_button.visible=painting or not host.placement_tool.pulling.is_empty()
	fit_tools()
	rotate_button.position=Vector2(1410.0-rotate_slot.size.x+host.extra_width,camera_box.position.y-rotate_slot.size.y-8) if card_move or placing else rotate_slot.position
	cancel_move_button.text=L.t("Cancel placement" if placing and not host.moving and host.site_moving<0 else "Cancel move")
	cancel_move_button.visible=card_move or placing
	cancel_move_button.position=rotate_button.position-Vector2(rotate_slot.size.x+20,0)
	cancel_move_button.size=Vector2(rotate_slot.size.x+12,rotate_slot.size.y)
	ghost_button.visible=floor_cards and host.ghost!=null
	ghost_button.text="%s  [%s]" % [L.t("Ghost layer"),OS.get_keycode_string(host.shell.shortcut("ghost"))]
	ghost_button.set_pressed_no_signal(host.floor_painter.show_ghost)
	sync_crew()
	sync_worker_card()
	for walk in hunts: walk.sync()
	minimap.refresh()
	if happening_button!=null:
		var signs: int=Explain.warnings(host.model).size()
		happening_button.text=L.t("What is happening?")+(" · %d" % signs if signs>0 else "")
		happening_button.visible=floor_cards
	gate_guide()
	update_focus_chain()
	hint_shortcuts()


## #57, G-026: the first shift starts with Run, Select and Build. Crew, Orders and Machines come when the lesson is done, for
## the rest of the shift; Business, the lenses and the comparison tools when the shift is over. Everything returns when the guide is closed.
var gated: Array[Control]=[]

func gate_guide() -> void:
	if host==null or host.shell==null or happening_button==null: return
	var guiding: bool=host.shell.guiding()
	var hide: Array=[]
	if host.shell.guide_step>=0 and host.shell.guided_model==host.model and (guiding or not host.session_ended()):
		hide=[host.optional_toolbar[0],overlay_box,happening_button,ghost_button]
		if guiding: hide.append_array([host.crew_toggle,host.orders_toggle,crew_box])
		hide.append_array(rail.filter(func(button): return button.get_meta("tool")!="Select" and (guiding or button.get_meta("tool")!="Machines")))
		hide.append_array(host.replacing_actions)
	var previous: Array=gated.duplicate()
	for control in previous:
		if not control in hide: control.visible=not (SimpleMode.enabled(host) and control.get_meta("tool","") in SimpleMode.HIDDEN_TOOLS)
	gated.clear()
	for control in hide:
		if control.visible or control in previous:
			control.visible=false
			gated.append(control)
	var look: String="AccentButton" if host.foreman.on_card() else "IconButton"
	if not machine_proxies.is_empty() and move_action().theme_type_variation!=look: move_action().theme_type_variation=look
	var menu: PopupMenu=host.game_menu.get_popup()
	for id in host.shell.GUIDE_BLOCKED_MENU:
		if menu.get_item_index(id)>=0: menu.set_item_disabled(menu.get_item_index(id),guiding)


## #72: the shift's goals above the notices, shown with the notices. A goal that appears, or is met or missed,
## is announced once on the status line. Reads ShiftGoals only and never writes to the model.
func sync_goals() -> void:
	var shell=host.shell
	var guide_step: int=shell.guide_step if shell!=null and shell.guided_model==host.model else -1
	var first: String=FirstHourWords.kind(host) # #1711: everyday words, and no formal name before it was used
	var goals: Array=JobTicket.objectives(host.model,guide_step,host.casual_mode.casual_goal,host.casual_mode.casual_goal_met,"" if first.is_empty() else FirstHourWords.RUSH_GOAL)
	var lines: Array[String]=[]
	for goal in goals: lines.append(JobTicket.line(goal))
	if not host.mission.text.is_empty(): lines.push_front("
".join(Array(host.mission.text.split("
")).map(func(line): return L.dynamic(line))))
	# #64: the scenario opens with what it practises.
	var practised: Array=ConceptIndex.for_session(host.model)
	if not practised.is_empty() and first.is_empty() and not host.model.is_campaign(): lines.append(L.f("Practising: %s",", ".join(practised)))
	var header: String=L.t("ORDER TICKET")
	if host.tracked_order>=0 and host.tracked_order<host.model.s.jobs.size():
		var job: Dictionary=host.model.s.jobs[host.tracked_order]
		# #432 Stage 57: the followed order says where it stands, through delivery and payment.
		var progress: String=JobTicket.progress_line(host.model,job)
		if not progress.is_empty(): lines.push_front(progress)
		announce_progress(progress)
		if job.status!="Delivered":
			var status: String=FirstHourWords.status(host,job)
			var step="#%02d   "%(host.tracked_order+1)+L.job(job.name)+"   /   "+status
			for worker in host.model.s.workers:
				if int(worker.get("job",-1))==host.tracked_order and not worker.has("departed"):
					step+="   /   "+str(worker.name)
					break
			lines.push_front(step)
			header="#%02d   "%(host.tracked_order+1)+status
	else: progress_said=[host.model,-1,""]
	# #432: while the guide gives the step, the ticket waits folded, unless the player is following an order on it.
	var guiding: bool=guide_step>=0 and guide_step<5 and host.tracked_order<0
	# #62: it covers the floor, so it starts folded, and always does in a small window. It opens by itself for a followed order and
	# where the shift has a goal of its own: a campaign promise or the objective of a case (G-030, G-051).
	var has_goal: bool=host.model.is_campaign() or goals.any(func(goal): return goal.id=="case")
	if not ticket_chosen: ticket_open=not compact and not guiding and (host.tracked_order>=0 or has_goal)
	# The promise most at risk stays in view until the player folds the ticket themselves.
	promise_stays=not ticket_open and not ticket_chosen and not compact and not guiding
	goals_label.text="
".join(lines)
	goals_label.visible=ticket_open
	# Reuse the translated ticket line and progress. Keep the original notice for assistive technology.
	var promise_line: String=host.chapter_commitment(host.Model.Chapters.brief(host.model)) if host.model.is_campaign() and host.Model.Chapters.enabled(host.model) else ""
	next_goal.text="" if ticket_open or guiding else (promise_line if not promise_line.is_empty() else first_active_line(goals))
	if next_goal.text.is_empty(): next_goal.hide()
	ticket_toggle.icon=hud_icon("Orders",18,UiTheme.CREAM,UiTheme.TEAL_DARK)
	ticket_toggle.text=header+("  ▲" if ticket_open else "  ▼")
	UiTheme.set_accessible(ticket_toggle,L.t("Order ticket"),L.t("Show or hide the current objectives."))
	goals_box.visible=not host.build_mode and host.active_drawer!="orders" and not desk_open()
	UiTheme.set_accessible(goals_box,L.t("Order ticket"),"
".join(lines))
	announce_goals(ShiftGoals.goals(host.model))
	place_goals()

## Says a change in the followed order's progress once on the status line. A new model (a load, a new shift)
## or a newly followed order only sets the baseline, so a reload never repeats a milestone.
var progress_said: Array=[null,-1,""]

func announce_progress(progress: String) -> void:
	var key: Array=[host.model,host.tracked_order,progress]
	if progress_said[0]==host.model and progress_said[1]==host.tracked_order and progress_said[2]!=progress and not progress.is_empty():
		host.set_status(progress)
	progress_said=key

static func first_active_line(goals: Array) -> String:
	for goal in goals:
		if goal.state=="active": return JobTicket.line(goal).trim_prefix("[ ] ")
	return ""

static func goal_line(goal: Dictionary) -> String:
	var text: String=L.f(goal.text,goal.args) if not goal.args.is_empty() else L.t(goal.text)
	match goal.state:
		"met": return L.f("DONE · %s",text)
		"missed": return L.f("MISSED · %s",text)
	return text+(" · %d/%d" % [goal.progress,goal.target] if goal.target>1 else "")

func announce_goals(goals: Array) -> void:
	var states: Dictionary={}
	for goal in goals: states[goal.id]=goal.state
	if host.model!=goals_model:
		goals_model=host.model
		goal_states=states
		return
	# Only while the shift runs, so the end-of-shift message is never replaced; a missed goal shows in the panel.
	if not host.model.shift_ended():
		for goal in goals:
			if goal_states.get(goal.id,"")==goal.state or goal.state=="missed": continue
			host.set_status(goal_line(goal) if goal_states.has(goal.id) else L.f("New shift goal: %s",goal_line(goal)))
	goal_states=states

## The ticket grows upward from the notice line, as tall as its wrapped text plus the pinned promise.
var ticket_width: float=360.0
var ticket_bottom: float=800.0
var promise_stays: bool=false
var rotate_slot: Rect2

func place_goals() -> void:
	if goals_box==null: return
	var width: float=ticket_width
	# #326: the label measures itself at this width, so its line spacing is counted and nothing spills out.
	goals_label.size=Vector2(width-28.0,0.0)
	var text_height: float=ceilf(goals_label.get_minimum_size().y) if ticket_open else 0.0
	ticket_toggle.reset_size()
	var head: float=ceilf(ticket_toggle.get_minimum_size().y)
	ticket_toggle.position=Vector2(8,4)
	var promise: Button=host.rush_promise_button
	var pinned: float=promise.size.y+8.0 if promise.visible and (ticket_open or promise_stays) else 0.0
	if not ticket_open and pinned==0.0:
		width=minf(width,ticket_toggle.get_minimum_size().x+16.0)
		if goals_box.visible: promise.visible=false
	goals_box.size=Vector2(width,text_height+head+18.0+pinned if ticket_open else head+8.0+pinned)
	goals_box.position=Vector2(notice_left,ticket_bottom-goals_box.size.y)
	goals_label.position=Vector2(14,head+10.0)
	goals_label.size=Vector2(width-28.0,text_height)
	# #62: a long guide card in a small window reaches down over the ticket, which waits folded then: it leaves whole.
	if guide_cards().any(func(card): return card.get_global_rect().intersects(goals_box.get_global_rect())): goals_box.hide()
	layout_floor_shortcuts()

## The first-shift card and the workshop case card, when they show.
func guide_cards() -> Array:
	return [host.shell.guide_card if host.shell!=null else null,host.workshop_guide].filter(func(card): return card!=null and card.visible)

## Where the cards over the floor stand now. They grow with their text, a frame after a refresh.
func card_places() -> Array:
	return (guide_cards()+([worker_card] if worker_card.visible else [])).map(func(card): return card.get_global_rect())

## #62: where the words of a view may stand: right of the tool rail, the cards beside it and an open order book.
func legend_room() -> Vector2:
	var left: float=rail[0].get_global_rect().end.x+10.0
	for card in guide_cards()+[host.orders_drawer[0]]:
		if card.visible: left=maxf(left,card.get_global_rect().end.x+10.0)
	return Vector2(left,1420.0+host.extra_width)

func layout_floor_shortcuts() -> void:
	if ghost_button==null or camera_box==null: return
	host.floor_camera.show_legend()
	var buttons=[host.alerts_button,happening_button,ghost_button]
	var start: float=goals_box.position.x+goals_box.size.x+10.0
	# #62: an open drawer stands over the ticket's place; the shortcuts start clear of its actions.
	if not host.active_drawer.is_empty():
		for node in host.orders_drawer:
			if node is Control and node.visible: start=maxf(start,node.get_global_rect().end.x+10.0)
	var heights: float=ghost_button.size.y
	# #62: a card that reaches down to this row pushes the shortcuts aside instead of lying over them.
	var limit: float=camera_box.position.x-24.0
	for card in guide_cards():
		if card.get_global_rect().end.y>ticket_bottom-heights: start=maxf(start,card.get_global_rect().end.x+10.0)
	if worker_card.visible and worker_card.get_global_rect().end.y>ticket_bottom-heights: limit=minf(limit,worker_card.position.x-24.0)
	var available: float=limit-start
	var required:=0.0
	for button in buttons:
		required+=button.get_combined_minimum_size().x
	if heights<=0: return
	if required>available:
		for i in buttons.size():
			place(buttons[i],Rect2(notice_left+ticket_width+10,ticket_bottom-heights-i*(heights+8),330 if compact else 260,heights))
		return
	if compact:
		# #62: a trimmed caption reports no width of its own, so a small window shares the row by the words.
		var needs: Array=buttons.map(func(button):
			button.add_theme_font_size_override("font_size",maxi(19,least_text)+text_extra)
			return button.get_theme_stylebox("normal").get_minimum_size().x+button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(19,least_text)+text_extra).x+4.0)
		var words: float=needs[0]+needs[1]+needs[2]
		for index in 3:
			var span: float=floorf(needs[index]*minf(1.0,available/words)+maxf(0.0,available-words)/3.0)
			place(buttons[index],Rect2(start,ticket_bottom-heights,span,heights))
			start+=span+8.0
		return
	var spare: float=floorf((available-required)/3.0)
	for button in buttons:
		var span: float=button.get_combined_minimum_size().x+spare
		place(button,Rect2(start,ticket_bottom-heights,span,heights))
		start+=span+8.0


## #1211: names a button the player can press now. The guide disables Restart, and a campaign shift goes on from its report.
func shift_complete_message() -> String:
	if host.report_dialogs.onward().get("earned",false): return "Shift complete. The orange button in the report is your next step. It is already selected."
	if host.shell.guiding():
		if host.shell.guide_step>=3: return "Shift complete. The report compares your shift with the Ghost."
		return "Shift complete. Close the report and press Close tutorial to try another plan from the Menu."
	if host.model.is_campaign() and not host.report_dialogs.is_rush_workshop() and host.model.campaign_cash_blocker().is_empty():
		return "Shift complete. The orange button in the report is your next step. It is already selected."
	return "Shift complete. Press Replay this shift in the report to try another plan."


## #62: a long notice in a small window gets smaller, never below 12 pixels on screen, then takes two close lines in
## the gap between the shortcuts and the crew bar before it is cut short.
var notice_rect: Rect2

## The height of two close lines. A label leaves out a line that has less.
func notice_lines(size: int) -> float: return 2.0*host.status.get_theme_font("font").get_height(size)+notice_spacing(size)

func notice_spacing(size: int) -> int: return mini(0,ceili(size*1.1-host.status.get_theme_font("font").get_height(size)))

func fit_notice() -> void:
	var font: Font=host.status.get_theme_font("font")
	var room: float=1200.0+host.extra_width-notice_left
	# Larger floor text asked for bigger letters, so it goes straight to two lines, unless a desk needs the room.
	var least: int=status_font if (text_extra>0 and not desk_open()) or not host.is_inside_tree() else mini(status_font,ceili(UiTheme.on_screen(12.0,UiTheme.window_pixels(host.get_window()))))
	var fitted: int=status_font
	while fitted>least and font.get_string_size(notice_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fitted).x+28.0>room: fitted-=1
	var wide: float=font.get_string_size(notice_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fitted).x+28.0
	var wraps: bool=wide>room
	host.status.add_theme_font_size_override("font_size",fitted)
	host.status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wraps else TextServer.AUTOWRAP_OFF
	host.status.max_lines_visible=2 if wraps else -1
	host.status.add_theme_constant_override("line_spacing",notice_spacing(fitted) if wraps else 0)
	# A second line grows down into the gap above the crew first, so an open desk above does not hide the answer (#69).
	var grow: float=maxf(0.0,notice_lines(fitted)-notice_rect.size.y) if wraps else 0.0
	status_box.position=notice_rect.position-Vector2(0,maxf(0.0,grow-8.0))
	status_box.size=Vector2(minf(wide,room),notice_rect.size.y+grow)
	host.status.size=Vector2(status_box.size.x-24.0,notice_lines(fitted) if wraps else 0.0)
	host.status.position=Vector2(status_box.position.x+12.0,status_box.get_rect().get_center().y-host.status.size.y*0.5)


## A new message shows for NOTICE_MS, sized to its text, then fades. Reduced motion holds it, then hides it.
func sync_notice(now_ms: int) -> void:
	if status_box==null: return
	# Restore the decision after a temporary message. A repeated stop can have exactly the same text.
	var reason: String="" if host.running else host.pause_notice
	if not reason.is_empty() and notice_text!=reason and host.status.text==notice_text and now_ms>=notice_until:
		host.status.text=reason
	if host.status.text!=notice_text:
		notice_text=host.status.text
		notice_until=now_ms+NOTICE_MS
		fit_notice()
	var left_ms: int=notice_until-now_ms
	var alpha: float=0.0
	if not notice_text.is_empty() and left_ms>0:
		alpha=1.0 if host.reduced_motion else clampf(float(left_ms)/NOTICE_FADE_MS,0.0,1.0)
	if not reason.is_empty() and notice_text==reason: alpha=1.0
	# #69: the answer to a desk action stays in sight under the desk; it hides only where a desk covers the line.
	# An open desk that shows the answer itself needs no second copy on the floor.
	if host.session_panels.answering() or dock_panels().any(func(panel: Control) -> bool: return panel!=null and panel.visible and panel.get_global_rect().intersects(status_box.get_global_rect())): alpha=0.0
	status_box.modulate.a=alpha
	host.status.modulate.a=alpha
	next_goal.visible=alpha==0.0 and goals_box.visible and not ticket_open and not next_goal.text.is_empty()

## Player-facing HUD text through localization.gd (ACC-030). Runs on every sync, so switching the
## language in Settings updates the HUD without rebuilding it. English ids stay in metadata.
## workshop_audio.gd:cue_caption → a HUD caption row, shown at the same moment the cue plays (muted, headless
## or web-locked play included) for CAPTION_SECONDS of its kind. Cues raised together each get their own row;
## a repeat of a showing cue restarts that row's time. floor_hud.gd:show_caption
func show_caption(cue: String, _text: String, kind: String) -> void:
	if kind=="interface": return  # #1214: a selection shows itself; its sound needs no banner
	var now: int=Time.get_ticks_msec()
	var heard: Array=host.workshop_audio.cue_log
	if not heard.is_empty() and heard.back().cue==cue: now=int(heard.back().ms)
	var row: Dictionary={}
	for existing in caption_rows:
		if existing.cue==cue: row=existing
	if row.is_empty():
		row={"cue":cue,"kind":kind,"panel":Panel.new(),"label":Label.new(),"shown":-1,"until":-1}
		row.panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.panel.add_theme_stylebox_override("panel",UiTheme.panel_style(CAPTION_FILL.get(kind,UiTheme.CREAM),12,UiTheme.INK,3 if kind=="urgent" else 2,0))
		row.label.name="AlertCaptionText"
		row.label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.label.add_theme_color_override("font_color",UiTheme.INK)
		row.label.add_theme_font_override("font",UiTheme.strong_font())
		row.label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		row.label.add_theme_constant_override("line_spacing",0)  # caption_text_height measures without it; the last line was dropped
		row.label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		row.label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		row.label.clip_text=true  # the row sizes it; a minimum height left over from a narrower slot must not
		row.panel.add_child(row.label)
		caption_box.add_child(row.panel)
		row.label.size=Vector2(caption_area.size.x-28.0,0)
		caption_rows.append(row)
	row.ms=now
	row.model=host.model
	row.label.text=caption_text(cue,kind)
	caption_cue=cue
	caption_kind=kind
	caption_label=row.label
	row.shown=now if row_fits(row) else -1
	row.until=now+hold_ms(kind) if int(row.shown)>=0 else -1
	caption_until_ms=int(row.until)
	arrange_captions()
	if int(row.shown)>=0: log_shown(row,now)

## What the HUD showed and when: the cue's own minute ("ms") and the moment its row appeared ("shown").
func log_shown(row: Dictionary, at: int) -> void:
	var entry: Dictionary={}
	for field in ["cue","kind","ms","until"]: entry[field]=row[field]
	entry.text=row.label.text
	entry.shown=at
	captions_shown.append(entry)
	if captions_shown.size()>WorkshopAudio.CAPTION_LOG_MAX: captions_shown.pop_front()

static func hold_ms(kind: String) -> int:
	return int(float(CAPTION_SECONDS.get(kind,2.5))*1000.0)

## A new row shows at once while a slot is free, or when it outranks a showing row (that row then waits and
## later gets its full time).
func row_fits(row: Dictionary) -> bool:
	var showing: Array=caption_rows.filter(func(other): return other!=row and int(other.shown)>=0)
	if showing.size()<CAPTION_SLOTS: return true
	showing.sort_custom(caption_before)
	var last: Dictionary=showing.back()
	if int(CAPTION_RANK.get(row.kind,4))>=int(CAPTION_RANK.get(last.kind,4)): return false
	last.shown=-1
	last.until=-1
	return true

static func caption_before(a: Dictionary, b: Dictionary) -> bool:
	var rank_a: int=int(CAPTION_RANK.get(a.kind,4))
	var rank_b: int=int(CAPTION_RANK.get(b.kind,4))
	return rank_a<rank_b if rank_a!=rank_b else int(a.ms)>int(b.ms)

## The showing rows from the bottom up by urgency (then newest); each row is as tall as its wrapped text, so a
## full caption is never trimmed. floor_hud.gd:arrange_captions
func arrange_captions() -> void:
	if caption_box==null: return
	var showing: Array=caption_rows.filter(func(row): return int(row.shown)>=0)
	showing.sort_custom(caption_before)
	var font_size: int=int(caption_area.size.y)
	caption_slot=free_caption_slot(showing)
	# #1214: what still fits nowhere waits for a place, least urgent first, instead of covering a control.
	while showing.size()>1 and not caption_slot.clear and not host.report_panel.visible:
		var last: Dictionary=showing.pop_back()
		last.shown=-1
		last.until=-1
		caption_slot=free_caption_slot(showing)
	var top: float=0.0
	var columns: int=int(caption_slot.get("columns",1))
	var per: int=ceili(float(showing.size())/columns)
	var column_width: float=caption_column_width(caption_slot.width,columns)
	for row in caption_rows: row.panel.visible=int(row.shown)>=0
	for index in showing.size():
		var row: Dictionary=showing[index]
		if per>0 and index%per==0: top=0.0
		var strip: bool=row.kind=="interface"
		var width: float=caption_slot.strip.size.x if strip else column_width
		var inner: float=width-28.0
		row.label.add_theme_font_size_override("font_size",font_size)
		var text_height: float=caption_text_height(row.label.text,inner,font_size)
		var height: float=maxf(float(UiTheme.TARGET),ceilf(text_height)+24.0)
		if not strip: top-=height
		row.panel.position=caption_slot.strip.position-caption_slot.anchor if strip else Vector2((index/maxi(per,1))*(column_width+CAPTION_GAP),top)
		row.panel.size=Vector2(width,height)
		row.label.position=Vector2(14,(height-ceilf(text_height)-4.0)*0.5)
		# Width first: an autowrapped label measures its minimum height at its current width.
		row.label.size=Vector2(inner,row.label.size.y)
		row.label.size=Vector2(inner,ceilf(text_height)+4.0)
		UiTheme.set_accessible(row.panel,row.label.text)
		if not strip: top-=CAPTION_GAP
	caption_box.position=caption_slot.anchor
	caption_box.size=Vector2(caption_slot.width,0)
	if not showing.is_empty() and not arrange_pending:
		# A label re-measures its wrapped height after a width change; settle the heights once more next frame.
		arrange_pending=true
		call_deferred("settle_caption_labels")
	caption_box.visible=not host.report_panel.visible and not showing.is_empty()
	if not showing.is_empty(): UiTheme.set_accessible(caption_box," / ".join(showing.map(func(row): return row.label.text)))

static func caption_text_height(text: String, width: float, font_size: int) -> float:
	return UiTheme.strong_font().get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,width-6.0,font_size,-1,
		TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE).y

## Open panels, drawers, cards and build tools: the controls a caption must not cover.
func caption_obstacles() -> Array[Rect2]:
	var rects: Array[Rect2]=[]
	var nodes: Array=[host.report_panel,host.business_panel,host.inventory_panel,host.people_panel,host.experiment_panel,host.product_panel,
		host.help_panel,host.save_panel,worker_card,host.orders_drawer[0],host.station_drawer[0]]
	if host.build_mode: nodes.append_array(shelf.cards.get_children()+[shelf.compare_button]+host.build_tools+[catalogue_button,rooms_button,rotate_button])
	nodes.append_array([ghost_button,happening_button,host.alerts_button]+hunts.map(func(walk): return walk.bar))
	# #1214: nor a floor control. An open desk or report already covers those.
	if not host.report_panel.visible: nodes.append_array(top_buttons+[host.order_button,host.play_button,speed_box])
	if not desk_open(): nodes.append_array(camera_buttons+rail+[minimap,crew_box,rotate_button,cancel_move_button,goals_box,host.alert_inbox.stack])
	if host.shell!=null and host.shell.guide_card!=null: nodes.append(host.shell.guide_card)
	if host.workshop_guide!=null: nodes.append(host.workshop_guide)
	for node in nodes:
		if is_instance_valid(node) and node.is_visible_in_tree(): rects.append(node.get_global_rect())
	return rects

## Where captions go now: the usual stack above the status line, or the first place that covers no open control.
## A routine interface caption has its own strip beside the overlay chips.
func free_caption_slot(showing: Array) -> Dictionary:
	var slot: Dictionary=caption_slot_around(showing,caption_obstacles())
	# #1214: an open desk can fill a small window. A caption may then lie on the desk, but not on its controls.
	if not slot.clear and desk_open() and not host.report_panel.visible: slot=caption_slot_around(showing,desk_controls())
	return slot

func desk_controls() -> Array[Rect2]:
	var rects: Array[Rect2]=[]
	for button in root.find_children("*","BaseButton",true,false):
		if not button.is_visible_in_tree() or caption_box.is_ancestor_of(button): continue
		var rect: Rect2=button.get_global_rect()
		var parent: Node=button.get_parent()
		while parent is Control:
			if parent is ScrollContainer: rect=rect.intersection(parent.get_global_rect())
			parent=parent.get_parent()
		if rect.has_area(): rects.append(rect)
	return rects

func caption_slot_around(showing: Array, blocked: Array[Rect2]) -> Dictionary:
	var left: float=caption_area.position.x
	var bottom: float=caption_area.position.y
	var font_size: int=int(caption_area.size.y)
	var tools_bottom: float=minf(bottom,host.build_hint.position.y-6.0)
	var column: float=1134.0+host.extra_width
	var choices: Array=[[left,bottom,caption_area.size.x],[left,bottom,column-4.0-left],[column,bottom,286.0],[left,tools_bottom,caption_area.size.x],
		[left,tools_bottom,column-4.0-left],[column,tools_bottom,286.0],[100.0,(goals_box.position.y if goals_box.visible else ticket_bottom)-8.0,212.0]]
	# #1214: before falling back onto the camera buttons, stack above them.
	choices.insert(3,[left,camera_box.position.y-8.0,caption_area.size.x])
	choices.insert(4,[column,camera_box.position.y-8.0,286.0])
	if host.report_panel.visible:
		choices.push_front([110.0,895.0,1210.0])
	var chosen: Array=choices[2] if host.report_panel.visible or host.business_panel.visible else choices[0]
	# A small window can fill every usual place; then the stack takes the lowest free spot of another column,
	# standing on top of whatever control is in the way.
	if not host.report_panel.visible and not showing.is_empty():
		var floors: Array=blocked.map(func(rect): return rect.position.y-8.0)
		floors.append(bottom)
		floors.sort()
		floors.reverse()
		for area in [[left,caption_area.size.x,1],[notice_left+70.0,620.0,1],[420.0,620.0,1],[notice_left+70.0,460.0,1],
			[notice_left+70.0,1000.0,2],[420.0,1000.0,2],[notice_left+70.0,680.0,2],[112.0,660.0,2],[112.0,740.0,2],[112.0,930.0,3],[112.0,1300.0,3],[112.0,1300.0,4]]:
			for under in floors: choices.append([area[0],under,area[1],area[2]])
	var stack: Rect2=Rect2()
	var heights: Dictionary={}
	var columns: int=1
	for choice in choices:
		var split: int=int(choice[3]) if choice.size()>3 else 1
		var shape: Array=[choice[2],split]
		if not heights.has(shape): heights[shape]=caption_stack_height(showing,choice[2],split,font_size)
		var tall: float=heights[shape]
		if choice.size()>3 and choice[1]-tall<top_buttons[0].get_global_rect().end.y+8.0: continue
		var area: Rect2=Rect2(choice[0],choice[1]-tall,choice[2],tall)
		if choice==chosen: stack=area
		if not blocked.any(func(rect): return rect.intersects(area)):
			chosen=choice
			stack=area
			columns=split
			break
	# #68: the lens tabs are gone, so interface captions take the row under the top strip.
	var chip_list: Rect2=Rect2(310.0,strip_under,0.0,UiTheme.TARGET)
	var strips: Array=[Rect2(chip_list.end.x+10.0,chip_list.position.y,maxf(190.0,column-6.0-chip_list.end.x-10.0),UiTheme.TARGET),
		Rect2(column,chip_list.position.y,286,UiTheme.TARGET),Rect2(100,chip_list.position.y,212,UiTheme.TARGET)]
	# A tall caption stack can reach the strip row (a lowered strip, #43), so the strip stops short of it.
	if stack.size.y>0.0:
		if stack.intersects(strips[0]): strips[0].size.x=maxf(190.0,stack.position.x-10.0-strips[0].position.x)
		blocked.append(stack)
	var strip: Rect2=strips[0]
	for candidate in strips:
		if not blocked.any(func(rect): return rect.intersects(candidate)):
			strip=candidate
			break
	return {"anchor":Vector2(chosen[0],chosen[1]),"width":float(chosen[2]),"columns":columns,"strip":strip,
		"clear":not blocked.any(func(rect): return rect!=stack and rect.intersects(stack))}

static func caption_column_width(width: float, columns: int) -> float:
	return (width-CAPTION_GAP*(columns-1))/columns

## Height of the tallest column when the rows, most urgent first, fill `columns` columns in turn.
static func caption_stack_height(showing: Array, width: float, columns: int, font_size: int) -> float:
	var tall: Array=[]
	tall.resize(columns)
	tall.fill(0.0)
	var per: int=ceili(float(showing.size())/columns)
	for index in showing.size():
		var row: Dictionary=showing[index]
		if row.kind!="interface": tall[index/per]+=caption_row_height(row.label.text,caption_column_width(width,columns),font_size)+CAPTION_GAP
	return tall.max()

static func caption_row_height(text: String, width: float, font_size: int) -> float:
	return maxf(float(UiTheme.TARGET),ceilf(caption_text_height(text,width-28.0,font_size))+24.0)

func settle_caption_labels() -> void:
	arrange_pending=false
	for row in caption_rows:
		if is_instance_valid(row.label) and int(row.shown)>=0: row.label.size=Vector2(row.label.size.x,row.panel.size.y-(row.label.position.y*2.0))

## Hides each caption once its time is up and lets a waiting caption take a free slot for its full time.
## floor_hud.gd:sync_caption
func sync_caption(now_ms: int) -> void:
	if caption_box==null or caption_rows.is_empty(): return
	var changed: bool=false
	for row in caption_rows.duplicate():
		if row.model!=host.model or int(row.shown)>=0 and now_ms>=int(row.until): # a new shift does not hear the last one
			caption_rows.erase(row)
			row.panel.queue_free()
			changed=true
	var waiting: Array=caption_rows.filter(func(row): return int(row.shown)<0)
	waiting.sort_custom(caption_before)
	for row in waiting:
		var showing: Array=caption_rows.filter(func(other): return int(other.shown)>=0)
		if showing.size()>=CAPTION_SLOTS: break
		if not showing.is_empty() and not host.report_panel.visible:
			showing.append(row)
			showing.sort_custom(caption_before)
			if not free_caption_slot(showing).clear: break
		row.shown=now_ms
		row.until=now_ms+hold_ms(row.kind)
		log_shown(row,now_ms)
		changed=true
	if changed or caption_rows.any(func(row): return int(row.shown)>=0) and free_caption_slot(caption_rows.filter(func(row): return int(row.shown)>=0))!=caption_slot: arrange_captions()

## Kind word and the cue's caption in the current language, e.g. "URGENT · Fault: a machine has stopped."
static func caption_text(cue: String, kind: String) -> String:
	return "%s · %s" % [L.t(CAPTION_WORDS.get(kind,"NOTE")),WorkshopAudio.caption(cue)]

## The caption rows on screen, top to bottom, as {"cue","kind","text","rect","label"}.
func visible_captions() -> Array:
	var rows: Array=caption_rows.filter(func(row): return int(row.shown)>=0)
	rows.sort_custom(func(a, b): return a.panel.position.y<b.panel.position.y)
	return rows.map(func(row): return {"cue":row.cue,"kind":row.kind,"text":row.label.text,"rect":row.panel.get_global_rect(),"label":row.label})

func _process(_delta: float) -> void:
	sync_caption(Time.get_ticks_msec())
	sync_notice(Time.get_ticks_msec())
	if host!=null and host.alert_inbox!=null: host.alert_inbox.place()
	# The Business desk and the guidance card open and close without a refresh.
	if host!=null and happening_button!=null and [desk_open(),crowded()]!=covered: sync()
	if host!=null and camera_box!=null:
		if card_places()!=cards_stood:
			cards_stood=card_places()
			sync_goals()
		yield_to_desk()

var covered: Array=[false,false]
var cards_stood: Array=[]

## #62: an open desk, or a tall worker or machine card, owns the space it stands on. A group of floor controls it touches hides whole, so no
## half-covered button takes a click, and comes back when the desk closes or moves off it.
var yielded: Array[Control]=[]

func yield_to_desk() -> void:
	var desks: Array=(dock_panels()+[worker_card]).filter(func(panel: Control) -> bool: return panel!=null and panel.visible)
	# An alert count hangs over the edge of its rail button, the note of a delivery stands on the floor and the
	# words of a lens above it: a page would cut them in half.
	for mark in rail.map(host.hud_panels.alert_badge)+[change_marker,host.overlay_legend]:
		if mark!=null: mark.modulate.a=0.0 if desks.any(func(desk): return desk.get_global_rect().intersects(mark.get_global_rect())) else 1.0
	if desks.is_empty() and yielded.is_empty(): return
	var under: Array[Control]=[]
	# Back returns to an order book under the report, so the book stays open and only leaves the screen.
	for group in [rail,[camera_box],[minimap],[crew_box],[host.alerts_button],host.orders_drawer]:
		if desks.any(func(desk): return group.any(func(control): return desk.get_global_rect().intersects(control.get_global_rect()))): under.append_array(group)
	var before: Array[Control]=yielded.duplicate()
	for control in before:
		if control in under: continue
		control.visible=not control in host.orders_drawer or host.active_drawer=="orders"
		yielded.erase(control)
	for control in under:
		if not control.visible: continue
		control.hide()
		if not control in yielded: yielded.append(control)
	if yielded==before: return
	host.SimpleMode.apply(host)
	sync()

func crowded() -> bool:
	return compact and ((host.workshop_guide!=null and host.workshop_guide.visible) or host.shell.guiding())

## #320: the cash chip shows what is owed but unpaid, the next slips from the ledger's own timing, and the last hour on hover.
func sync_cash_slip() -> void:
	var model=host.model
	var owed: int=CashTiming.owed(model)
	cash_value.get_parent().get_child(0).text=L.t("CASH") if owed<=0 or compact else L.f("CASH · %s OWED",L.money(owed))
	var slips: Array=CashTiming.slips(model)
	cash_slip.visible=not slips.is_empty()
	if not slips.is_empty():
		var extra: String="" if slips.size()==1 else " (+%d)" % (slips.size()-1)
		cash_slip.text=L.f("+%s in %d min%s",[L.money(slips[0].amount),slips[0].left,extra]) if slips[0].left>0 else L.f("+%s · paid now",L.money(slips[0].amount))
		# #62: the small chip has room for the amount and the minutes; the tooltip keeps the rest.
		if compact: cash_slip.text="+%s · %dm" % [L.money(slips[0].amount),slips[0].left]
	var recent: Dictionary=CashTiming.recent(model)
	cash_value.get_parent().get_parent().tooltip_text=L.f("Last hour: %s in · %s out · %s accruing",[L.money(recent["in"]),L.money(recent.out),L.money(recent.accruing)])+"
"+L.f("%s owed to you",L.money(owed))

func localise() -> void:
	for row in caption_rows: row.label.text=caption_text(row.cue,row.kind)
	arrange_captions()
	# PX-086: the walls caption names the remapped key, like the tooltips.
	walls_caption.text=L.t("WALLS · W").trim_suffix("W")+OS.get_keycode_string(host.shell.shortcut("walls"))
	host.floor_tools.text=L.t("Manage")
	host.floor_tools.tooltip_text=L.t(MANAGE_HELP)
	catalogue_button.text=L.t("Catalogue…")
	catalogue_button.tooltip_text=L.t("Open the full Build catalogue: machines, storage, rooms and site items with prices and sizes.")
	for button in rail:
		var tool: String=button.get_meta("tool")
		button.text="" if compact else L.t(tool)
		# #62: a caption set for a moment (the Machines count) stretches the button; the compact rail is square.
		if compact: button.size.x=button.size.y
		for entry in RAIL:
			if entry[0]==tool: UiTheme.set_accessible(button,L.t(tool),shown_keys(L.t(entry[1]))+(L.f(" · now %s",L.t(host.wall_view.MODE_NAMES[host.wall_view.mode])) if tool=="Walls" else ""))
	for index in overlay_chips.size():
		UiTheme.set_accessible(overlay_chips[index],L.f("%s overlay",L.t(host.FLOOR_VIEWS[index])),L.t(host.FLOOR_LEGENDS[index]))
	for index in camera_buttons.size():
		UiTheme.set_accessible(camera_buttons[index],shown_keys(L.t(CAMERA[index][1])))
	UiTheme.set_accessible(crew_back,L.t("Show earlier crew"))
	UiTheme.set_accessible(crew_next,L.t("Show more crew"))
	for index in worker_buttons.size():
		worker_buttons[index].text=L.t(WORKER_ACTIONS[index])
	# #297: Close is an icon, like the machine card's, so the profile card keeps its width in large text.
	worker_buttons[-1].text=""
	worker_buttons[-1].size_flags_horizontal=Control.SIZE_SHRINK_END
	UiTheme.set_accessible(worker_buttons[-1],L.t("Close"),L.t("Close the inspector and clear the selection."))
	UiTheme.set_accessible(minimap,L.t("Mini-map"),L.t("Click to centre the camera there."))
	host.localise_toolbar()
	iconize()


## #68: each strip button shows its short name under the icon. The tooltip and accessible name add its key and
## help; a button with an attention count explains the count instead.
func iconize() -> void:
	for index in top_buttons.size():
		var button: Button=top_buttons[index]
		var name: String=L.t("Live floor") if button==host.mode_button and host.build_mode else L.t(TOP_BUTTONS[index][2])
		var help: String=L.t("Return to the live factory floor") if button==host.mode_button and host.build_mode else L.t(TOP_BUTTONS[index][3])
		button.text=name
		var action: String=TOP_BUTTONS[index][4]
		var keyed: String=name+(" (%s)" % OS.get_keycode_string(host.shell.shortcut(action)) if not action.is_empty() else " (Esc)")
		if button.has_meta("attention") and int(button.get_meta("attention")[1])>0:
			var attention: Array=button.get_meta("attention")
			button.tooltip_text=keyed+"\n"+L.t(attention[2])
			if "accessibility_name" in button: button.set("accessibility_name",L.f("%s, %d need attention",[name,attention[1]]))
		else:
			button.tooltip_text=keyed+"\n"+help
			if "accessibility_name" in button: button.set("accessibility_name",name)
	if campaign_button!=null: UiTheme.set_accessible(campaign_button,campaign_button.text.replace("\n",", "),L.t("Campaign")+": "+L.t("your goal, the next step and what this shift does to customer trust."))
	host.play_button.icon=hud_icon("Investigate" if host.session_ended() else ("Pause" if host.running else "Play"),22,UiTheme.INK,UiTheme.INK)
	if speed_chip!=null: UiTheme.set_accessible(speed_chip,L.f("Speed %d×",host.speed_picker.get_selected_id()),L.f("Steps: %s.",[", ".join(speed_rates().map(func(rate): return "%d×" % rate))])+" "+L.t("Free · the + and - keys do the same."))

var figure_body: int=14

## #327: a row of large figures with a short label under each, placed at `index` in `parent`.
func figure_row(name: String, parent: Node, index: int) -> Container:
	var arranged: Container=host.session_panels.cards.get(name) if host.get("session_panels")!=null else null
	if arranged!=null:
		if figure_rows.get(name)!=arranged:
			if figure_rows.has(name): figure_rows[name].queue_free()
			figure_rows[name]=arranged
		return arranged
	if figure_rows.has(name): return figure_rows[name]
	var row=HBoxContainer.new()
	row.name="KeyFigures"
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	parent.move_child(row,index)
	figure_rows[name]=row
	return row

## Fills a figure row with [value, label] pairs, building or dropping tiles to match.
func set_figures(row: Container, pairs: Array, compact: bool=false) -> void:
	while row.get_child_count()<pairs.size():
		var tile=PanelContainer.new()
		tile.theme_type_variation="NoteTint"
		if compact:
			var face=UiTheme.panel_style(UiTheme.PAPER,10,UiTheme.INK,2,0)
			face.set_content_margin_all(2)
			tile.add_theme_stylebox_override("panel",face)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var stack=VBoxContainer.new()
		stack.add_theme_constant_override("separation",0)
		tile.add_child(stack)
		var value=Label.new()
		value.name="Value"
		value.add_theme_color_override("font_color",UiTheme.INK)
		stack.add_child(value)
		if row.has_meta("crew_figures") or row.has_meta("shift_figures"):
			var marks=["Build","Clock","Crew","Talk"] if row.has_meta("crew_figures") else ["OnTime","Clock","Orders","Batch","Cash"]
			var mark=TextureRect.new()
			mark.texture=hud_icon(marks[row.get_child_count()%marks.size()],26,UiTheme.TEAL_DARK)
			mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
			value.add_child(mark)
			mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT,Control.PRESET_MODE_MINSIZE)
		var caption=Label.new()
		caption.name="Caption"
		if host.session_panels!=null and not row.has_meta("shift_figures"): caption.set_meta(host.session_panels.FONT_META,12) # so a desk's layout and this one agree in a small window
		caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		caption.add_theme_color_override("font_color",UiTheme.TEAL_DARK)
		stack.add_child(caption)
		row.add_child(tile)
	while row.get_child_count()>pairs.size():
		var extra: Node=row.get_child(-1)
		row.remove_child(extra)
		extra.queue_free()
	for index in pairs.size():
		var tile: PanelContainer=row.get_child(index)
		if row.has_meta("shift_figures"):
			var hues=[UiTheme.TEAL_TINT,UiTheme.WARN_TINT if int(pairs[1][0])>0 else UiTheme.PAPER,UiTheme.BUTTER_TINT,UiTheme.PAPER,UiTheme.CREAM]
			var face=UiTheme.panel_style(hues[index%hues.size()],11,UiTheme.INK,1,0)
			face.set_content_margin_all(6 if compact else 9)
			face.content_margin_left=16
			face.border_width_left=8
			face.border_color=[UiTheme.TEAL_DARK,Color("bd5534") if int(pairs[1][0])>0 else Color("82796c"),Color("d28b29"),Color("466f94"),Color("785f93")][index%5]
			tile.add_theme_stylebox_override("panel",face)
		var value: Label=tile.get_child(0).get_child(0)
		var caption: Label=tile.get_child(0).get_child(1)
		value.text=str(pairs[index][0])
		caption.text=str(pairs[index][1])
		if value.get_child_count()>0: value.get_child(0).visible=value.text.length()<=7
		# A narrow panel such as the order book keeps its figures to one line of label.
		value.add_theme_font_size_override("font_size",figure_body+(9 if compact else 12))
		caption.add_theme_font_size_override("font_size",maxi(figure_body-(3 if compact else 2),0 if row.has_meta("shift_figures") else least_text)) # the report's own layout enlarges its captions
		caption.autowrap_mode=TextServer.AUTOWRAP_OFF if compact else TextServer.AUTOWRAP_WORD_SMART
		if "accessibility_name" in tile: tile.set("accessibility_name","%s: %s" % [caption.text,value.text])

## Key numbers for the business desk, crew panel and order book. The shift report fills its own figures in
## SessionPanels.set_report_totals(), with the Ghost comparison.
func sync_figures() -> void:
	var model=host.model
	var s: Dictionary=model.s
	if host.business_text!=null and host.business_text.get_parent()!=null and s.has("business"):
		var business: Dictionary=s.business
		# Under the desk's title, above its actions.
		var desk: Node=host.business_text.get_parent()
		var title: Array=desk.get_children().filter(func(node): return node is Label and node.text=="BUSINESS")
		set_figures(figure_row("business",desk,title.front().get_index()+1 if not title.is_empty() else 0),[
			[L.money(int(s.cash)),L.t("Cash")],["%d / 6" % int(business.get("trust",0)),L.t("Customer trust")],
			["%d / %d" % [model.on_time(),s.completed],L.t("On time")],[str(int(business.get("shift",1))),L.t("Shift")]])
	if host.people_panel!=null and host.people_text!=null:
		var index: int=host.people_roster.selected
		if index>=0 and index<s.workers.size():
			var person: Dictionary=s.workers[index]
			var peers=0
			var peak=0
			for other in s.workers.size():
				if other==index or s.workers[other].has("departed"): continue
				var bond=Wellbeing.rapport(model,index,other)
				if bond>0: peers+=1
				peak=maxi(peak,bond)
			set_figures(figure_row("crew",host.people_text.get_parent(),host.people_text.get_index()),[
				[str(person.skills.size()),L.t("Qualified processes")],
				[str(person.get("wellbeing",{}).get("career",[]).size()),L.t("Career milestones")],
				[str(peers),L.t("Colleagues with rapport")],[str(peak),L.t("Closest working bond")]])
	if figure_rows.has("orders"):
		var late_now: int=0
		var due_soon: int=0
		for job in s.jobs:
			if OrderStatus.is_finished(job): continue
			if int(job.due)<int(s.minute): late_now+=1
			elif int(job.due)<=int(s.minute)+60: due_soon+=1
		set_figures(figure_rows["orders"],[[str(model.open_orders()),L.t("Open")],[str(late_now),L.t("Late now")],[str(due_soon),L.t("Due in 1h")]],true)


## Explicit Tab / shoulder-button order across the floor: top bar, reports, tool rail, overlays,
## open drawer, inspector, build tools, walls, camera and crew. Anything else focusable follows.
func update_focus_chain() -> void:
	var ordered: Array[Control]=[]
	var known: Array=[host.order_button,host.play_button,speed_chip,host.speed_picker]
	known.append(campaign_button)
	known.append_array(top_buttons)
	known.append_array(rail)
	known.append_array(overlay_chips)
	known.append_array(host.orders_drawer)
	known.append_array(collect(host.order_box))
	known.append_array(worker_buttons)
	known.append_array(machine_proxies)
	known.append_array([host.alerts_button,host.rush_promise_button])
	known.append_array(host.build_tools)
	known.append_array([rotate_button,cancel_move_button,ghost_button])
	known.append_array(wall_buttons)
	known.append_array(camera_buttons)
	known.append_array(avatars)
	for control in known:
		if control is Control and focusable(control) and not ordered.has(control): ordered.append(control)
	var extras: Array[Control]=[]
	collect_into(root,extras,ordered)
	ordered.append_array(extras)
	var signature: String=""
	for control in ordered: signature+=str(control.get_instance_id())+","
	if signature==focus_signature: return
	focus_signature=signature
	for index in ordered.size():
		var control: Control=ordered[index]
		control.focus_next=control.get_path_to(ordered[(index+1)%ordered.size()])
		control.focus_previous=control.get_path_to(ordered[posmod(index-1,ordered.size())])


func collect(parent: Node) -> Array:
	var found: Array=[]
	if parent==null: return found
	for child in parent.get_children():
		if child is Control: found.append(child)
	return found


func collect_into(parent: Node, found: Array[Control], skip: Array[Control]) -> void:
	for child in parent.get_children():
		if not child is Control: continue
		if child==host.build_catalogue or child in dock_panels(): continue
		if focusable(child) and not skip.has(child): found.append(child)
		collect_into(child,found,skip)


static func focusable(control: Control) -> bool:
	return is_instance_valid(control) and control.is_visible_in_tree() and control.focus_mode==Control.FOCUS_ALL and not (control is BaseButton and control.disabled)
