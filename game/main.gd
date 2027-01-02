extends Control
const Company=preload("res://game/sim/company.gd")
const BusinessDesk=preload("res://game/ui/business_desk.gd")
const Scorm=preload("res://game/ui/scorm.gd")
const RefusalAdvice=preload("res://game/ui/refusal_advice.gd")
const Units=preload("res://game/sim/units.gd")
const MotionArt=preload("res://game/render/motion_art.gd")
const Model = preload("res://game/sim/simulation.gd")
const OrderLog = preload("res://game/sim/order_log.gd")
const ScenarioStars=preload("res://game/sim/scenario_stars.gd")
const SimpleMode=preload("res://game/ui/simple_mode.gd")
const LessonLink=preload("res://game/ui/lesson_link.gd")
const FirstHourWords=preload("res://game/ui/first_hour_words.gd")
const SmallFloor=preload("res://game/ui/small_floor_ui.gd")
const DecisionMomentUi=preload("res://game/ui/decision_moment_ui.gd")
const DecisionFilm=preload("res://game/sim/decision_film.gd")
const ProductUI = preload("res://game/ui/product_ui.gd")
const LayoutTools = preload("res://game/planner/layout_tools.gd")
const BuilderActions = preload("res://game/ui/builder_actions.gd")
const Exchange = preload("res://game/ui/document_exchange.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const FloorGeometry = preload("res://game/render/floor_geometry.gd")
const UiTheme = preload("res://game/ui/ui_theme.gd")
const WallView = preload("res://game/ui/wall_view.gd")
const FloorHud = preload("res://game/ui/floor_hud.gd")
const BuildCatalogue = preload("res://game/ui/build_catalogue_ui.gd")
const INK = UiTheme.INK
const MUTED = UiTheme.MUTED
const GOLD = UiTheme.TANGERINE_DARK
const TEAL = UiTheme.TEAL_DARK
const FLOOR_INK = UiTheme.FLOOR_INK
const FLOOR_GOLD = UiTheme.FLOOR_GOLD
const FLOOR_TEAL = UiTheme.FLOOR_TEAL
var model = Model.new()
var ghost = null
var scratch = null ## The model of a shop that is never autosaved, so that it cannot replace the player's last shift (#1696).
var running = false
var speed = 1
var accumulator = 0.0
var advance_until: int=-1
## What the clock says when it has run on to that minute.
var advance_note: String=ORDER_NOTE
const ORDER_NOTE="Scheduled order received. Review the new commitment."
## #429: the first important moment of a session always pauses; later ones only where the player chose it.
var decision_seen:=false
var pause_notice: String="" # Only a decision stop pins its explanation, never an ordinary notice.
const PAUSE_MESSAGES={"critical":"Paused: a fault or safety incident needs attention.",
	"holds":"Paused: a machine stop or quality hold needs attention.",
	"deadlines":"Paused: a delivery missed its time.","commitments":"Paused: a new order arrived. Review the commitment."}
var stick_directions: Dictionary={}
const SECONDS_PER_TICK = 0.3
const MAX_TICKS_PER_FRAME = 8
## Keeping the picture moving on a large site. Off headless, so suites that step _process get exact tick counts.
## Ticks stop once a frame has spent TICK_BUDGET_USEC (game time slows instead; the same minutes happen in the same
## order, live and Ghost together), the screens and the floor update at most every FAST_REDRAW_MS at fast speeds,
## and the hourly autosave also waits AUTOSAVE_REAL_MS, since 60x passes an hour every few seconds.
const TICK_BUDGET_USEC = 10000
const FAST_REDRAW_MS = 100
const AUTOSAVE_REAL_MS = 60000
var paced: bool=DisplayServer.get_name()!="headless"
var refreshed_ms: int=0
var floor_drawn_ms: int=0
var autosaved_ms: int=-AUTOSAVE_REAL_MS
## What is selected on the floor, as ["stations", index] or ["items", uid]. While building it can be several machines;
## `selected_station` and `selected_item` are the one selected thing, else -1 (#1910).
var selected=BuilderActions.new()
var selected_station: int:
	get: return selected.only("stations")
	set(value): selected.choose("stations",value)
var selected_worker: int=-1
var wall_view=WallView.new()
var hud
var view_3d: Control  ## the open 3D view, null on the normal floor
var build_catalogue
var build_footprint: Vector2i=Vector2i.ONE
var pending_template: Array=[]
## Site placement tool: the catalogue id being placed, its area size (rooms, crane bays, markings),
## the selected placed item's uid (kept in `selected`) and the uid being moved (-1 when none).
var site_build_id: String=""
var site_size: Vector2i=Vector2i.ONE
var selected_item: int:
	get: return selected.only("items")
	set(value): selected.choose("items",value)
var site_moving: int=-1
var top_panel: Panel
var status_panel: Panel
var release_rule_button: Button
var clearance_button: Button
var priorities_button: Button
var tracked_order: int=-1
var inspected_order: int=-1  ## #325: the order the shared inspector card shows, when no worker or machine is selected
var build_kind = -1
var moving = false
const FLOOR_VIEWS=["Floor","Flow","Capacity","Quality","Logistics","Services"]
const FLOOR_LEGENDS=["","The walk each person still has · dashed to pick up, solid while carrying", "Finished batches that wait at each machine, and the room for them · point at one for more · cross: stopped or full · ring: waiting for work", "Held and reworked batches show labelled markers", "Batches that wait to be carried · belts, aisles, carts and racks","Utility points, and which open orders fit each machine · a cross marks a problem, with its reason beside it"]
var floor_view: int=0
var overlay_picker: OptionButton
var overlay_legend: Label
var floor_geometry=FloorGeometry.new()
var workshop_guide=WorkshopGuide.new()
var session_panels
var inspector_history=InspectorHistory.new()
var queue_badges: Dictionary={}
var keyboard_floor: bool=false
var floor_return_focus: WeakRef
var floor_cursor_button: Button
var hover = Vector2i(-1,-1)
var placement_rotation: int=0
var cost_pops: Array=[]
const POP_MS=900
var placement_error: String=""
## Planner: the live placement preview (site_placement.gd machine_preview), its overlay
## findings, a blueprint waiting to be pasted (copy, starter cells) and the copy clipboard.
var placement_preview: Dictionary={}
var placement_findings: Array=[]
var pending_paste: Dictionary={}
var clipboard: Dictionary={}
var origin = Vector2(735,315)
var extra_width: float=0.0  ## V04: canvas width beyond 1440 on a phone; half of it moves the floor and centred panels
var orders_drawer: Array[Node]=[]
var upgrade_button: Button
var station_drawer: Array[Node]=[]
var orders_toggle: Button
var station_toggle: Button
var handover_button: Button
var crew_toggle: Button
var active_drawer: String=""
const DEFAULT_ZOOM = 1.25
var zoom = DEFAULT_ZOOM
var reduced_motion: bool=false
var ghost_taken_at: int=0 # minute the current Ghost was captured (#430)
## PX-025: crates moving between cells with nobody carrying them, {job id: {"from": cell, "at": seconds}}.
var handoffs: Dictionary={}
var strong_grid: bool=false
const VIEW_SETTINGS_PATH="user://view_settings.cfg"
var pan = Vector2.ZERO
var floor_backdrop
var floor_3d  ## the same floor in 3D models, behind everything the painter draws
var detail    ## how much of its detail the floor shows (#1698)
## A paused floor is redrawn when what it shows changes, and at least this often as a backstop.
const PAUSED_REDRAW_MS=3000
var paused_floor_key: int=0
var soundscape_key: Array=[]
var pressure_key: Array=[]
var pressure_reading: Dictionary={}
var paused_floor_drawn_ms: int=0
var font: Font = UiTheme.body_font()
var ui: Control
var controls: Array = []
var status: Label
var simple_prompt: Label
var order_box: VBoxContainer
var order_scroll: ScrollContainer
var product_panel: PanelContainer
var order_filter: LineEdit
var station_queue_button: Button
var station_order_button: Button
var station_safety_button: Button
var station_service_button: Button
var cash_outlook_button: Button
var campaign_progress_button: Button
var finance_desk_button: Button
var station_relocate_button: Button
var station_dismantle_button: Button
var station_buffer_button: Button
var report_back: Button
const People = preload("res://game/sim/people.gd")
const Practice = preload("res://game/sim/supervised_practice.gd")
const L = preload("res://game/ui/localization.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const CampaignProgressUI = preload("res://game/ui/campaign_progress_ui.gd")
const ShiftProblemCard=preload("res://game/ui/shift_problem_card.gd")
const Farewell=preload("res://game/ui/farewell.gd")
const Investigation = preload("res://game/ui/investigation.gd")
const WorkshopGuide=preload("res://game/ui/workshop_guide.gd")
const InspectorHistory=preload("res://game/ui/inspector_history.gd")
const WorkshopArt=preload("res://game/render/workshop_art.gd")
const Shell=preload("res://game/ui/shell.gd")
const FloorPainter=preload("res://game/render/floor_painter.gd")
const FloorCamera=preload("res://game/ui/floor_camera.gd")
const RealDownload=preload("res://game/render/real_download.gd")
const PlacementTool=preload("res://game/ui/placement_tool.gd")
const ReportDialogs=preload("res://game/ui/report_dialogs.gd")
const AlertInbox=preload("res://game/ui/alert_inbox.gd")
const ExperimentUi=preload("res://game/ui/experiment_ui.gd")
const PlayerCampaignUi=preload("res://game/ui/player_campaign_ui.gd")
const ChangeRuleUi=preload("res://game/ui/change_rule_ui.gd")
const HudPanels=preload("res://game/ui/hud_panels.gd")
const CasualMode=preload("res://game/ui/casual_mode.gd")
const FloorCallouts=preload("res://game/ui/floor_callouts.gd")
const FloorSignals=preload("res://game/ui/floor_signals.gd")
const ForemanGuide=preload("res://game/ui/foreman_guide.gd")
const InventorySurface=preload("res://game/ui/inventory_surface.gd")
const LayoutRoutesUi=preload("res://game/ui/layout_routes_ui.gd")
const DebriefBoardUi=preload("res://game/ui/debrief_board.gd")
const FinanceSurface=preload("res://game/ui/finance_surface.gd")
const PipelinePage=preload("res://game/ui/pipeline_page.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const Floor3D=preload("res://game/ui/floor_3d.gd")
const DetailSteps=preload("res://game/ui/detail_steps.gd")
const FloorBackdrop=preload("res://game/render/floor_backdrop.gd")
const ShiftPlanUi=preload("res://game/ui/shift_plan_ui.gd")
const IntentUi=preload("res://game/ui/intent_ui.gd")
const SessionPanels=preload("res://game/ui/session_panels.gd")
const FieldGuide=preload("res://game/ui/field_guide.gd")
const ItemInventory=preload("res://game/sim/item_inventory.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const ActionSearch=preload("res://game/ui/action_search.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const SeededChallenge=preload("res://game/sim/seeded_challenge.gd")
const CrewRace=preload("res://game/sim/crew_race.gd")
const WeeklyUi=preload("res://game/ui/weekly_challenge_ui.gd")
const ItemInventoryUI=preload("res://game/ui/item_inventory_ui.gd")
const PANEL_DARK=UiTheme.PANEL_DARK
var alerts_button: Button
var station_investigate_button: Button
var people_panel: PanelContainer
var people_text: Label
var people_roster: OptionButton
var practice_button: Button
var metrics: Label
var floor_tools: MenuButton
var floor_brand: Label
var floor_caption: Label
var optional_toolbar: Array[Button]=[]
var compare: Label
var inspector: Label
var event_label: Label
var play_button: Button
var order_button: Button
var cap_button: Button
var policy_button: Button
var owner_pos = Vector2(4,7)
var walking = false
var owner_path: Array = []
var owner_timer = 0.0
var help_panel: PanelContainer
var report_panel: PanelContainer
var experiment_panel: PanelContainer
var experiment_name: LineEdit
var experiment_hypothesis: LineEdit
var experiment_minutes: SpinBox
var experiment_limits: Dictionary={}
var experiment_followup: LineEdit
var experiment_result: Dictionary={}
var experiment_plan
var experiment_baseline
var experiment_running: bool=false
var report_text: Label
var report_links: GridContainer
var report_replay: Button
var opening_shift: Dictionary={}
var run_started: String=Time.get_datetime_string_from_system() # #141: start of the run the learner record will log
var report_scroll: ScrollContainer
var mission: Label
var rush_promise_button: Button
var build_tools: Array[Button]=[]
var build_hint: Label
var build_mode: bool=false
var mode_button: Button
var game_menu: MenuButton
var speed_picker: OptionButton
var business_panel: PanelContainer
var business_scroll: ScrollContainer
var business_text: Label
var next_difficulty: int=1
var next_company: String=""
var names_kept: Array=[]  # the shop whose typed names localization.gd holds
var next_sign: int=0
var difficulty_button: Button
## Buttons whose text carries locale money or a changing value: [button, Callable returning the text, optional tooltip Callable].
var money_labels: Array=[]
var inventory_panel: PanelContainer
var inventory_text: Label
var inventory_stock: Label  ## the stock figures; in the evening they stand under what the next shift lacks
var receiving_button: Button
var warehouse_button: Button
var shipping_button: Button
var safety_button: Button
var warehouse_inventory_button: Button
var warehouse_report_open: bool=false
var supplier_picker: OptionButton
var material_buttons: Array[Button]=[]
var blueprint_panel: PopupPanel
const SAVE_PATH = "user://first_shift.json"
const BACKUP_PATH = "user://first_shift.backup.json"
const PENDING_PATH = "user://first_shift.pending.json"
const AUTOSAVE_INTERVAL = 60
## A save keeps up to three copies of the game, each about 20 KB larger every shift, so this is some 1,000 shifts.
## Settled orders are history: each save appends them once to an append-only log (order_log.gd), so saving stays flat as it grows.
const MAX_SAVE_BYTES = 67108864
var save_panel: PanelContainer
var save_title: Label
var save_selector: OptionButton
var save_name: LineEdit
var save_action: Button
var saving_slot: bool

var workshop_art=WorkshopArt.new()
var workshop_audio=WorkshopAudioCue.new()
## Equipment, vehicle and site cues (equipment_audio.gd), fed from tick diffs in _process; silent when headless.
var equipment_audio=EquipmentAudioCue.new()
var shell=Shell.new()

## Cohesive areas live in helper modules that hold this node as `main`.
var floor_painter=FloorPainter.new(self)
var floor_camera=FloorCamera.new(self)
var placement_tool=PlacementTool.new(self)
var report_dialogs=ReportDialogs.new(self)
var alert_inbox=AlertInbox.new(self)
var decision_film=DecisionFilm.new()
var experiment_ui=ExperimentUi.new(self)
var hud_panels=HudPanels.new(self)
var casual_mode=CasualMode.new(self)
## Production definition surface, status vocabulary and floor callouts.
var production_surface:
	get:
		if production_surface_module==null: production_surface_module=load("res://game/ui/production_surface.gd").new(self)
		return production_surface_module
var production_surface_module=null
var floor_callouts=FloorCallouts.new(self)
## #295/#296/#298: fading floor labels, worker status marks and emergency icons.
var floor_signals=FloorSignals.new(self)
var building_show=preload("res://game/ui/building_show.gd").new(self)
var room_voices=preload("res://game/ui/room_voices.gd").new(self)
## #316: the foreman's speech bubble and floor markings for the guided shift.
var foreman=ForemanGuide.new(self)
## Inventory ledger, dock, scheduling rules, constraint and timed flow in the game.
var inventory_surface=InventorySurface.new(self)
var freight_surface:
	get:
		if freight_surface_module==null: freight_surface_module=load("res://game/ui/freight_surface.gd").new(self)
		return freight_surface_module
var freight_surface_module=null
## Evidence desk is only constructed when first requested.
var ghost_evidence:
	get:
		if ghost_evidence_module==null: ghost_evidence_module=load("res://game/ui/ghost_evidence_ui.gd").new(self)
		return ghost_evidence_module
var ghost_evidence_module=null
var layout_routes=LayoutRoutesUi.new(func(): return model,func(): return ghost,begin_report_page,
	func(label: String, action: Callable): report_link(label,action),show_report_page,jump_to_event,func(): return floor_view==5)
var debrief_board
var finance_surface=FinanceSurface.new(self)
## The PEOPLE DESK module loads on first use (it is not needed until the desk is opened).
var people_surface:
	get:
		if people_desk==null: people_desk=load("res://game/ui/people_surface.gd").new(self)
		return people_desk
var people_desk=null
## Sweep screens: the SAFETY AND QUALITY DESK module loads on first use too.
var operations_desk:
	get:
		if operations_desk_module==null: operations_desk_module=load("res://game/ui/operations_desk.gd").new(self)
		return operations_desk_module
var operations_desk_module=null
## #108/#110: the shift huddle and handover pages load on first use.
var shift_rituals:
	get:
		if shift_rituals_module==null: shift_rituals_module=load("res://game/ui/shift_rituals.gd").new(self)
		return shift_rituals_module
var shift_rituals_module=null
## Epic #1516: the pages before a shift load on first use.
var preparation_page:
	get:
		if preparation_page_module==null: preparation_page_module=load("res://game/ui/preparation_page.gd").new(self)
		return preparation_page_module
var preparation_page_module=null
## What each later Game menu entry opens, shown as its tooltip (English source text).
## G-010: the Menu's entries under three headings, each with the id handle_game_menu() answers to. Find an entry by its id, never by its place.
const GAME_MENU=[["Game",[["Save",0],["Load",1],["Restart",2],["Advance to next scheduled order",7],["Shift report",17],["Friday Rush",4],["Main menu",100]]],
	["Desks",[["Inventory ledger",8],["Dock appointments",9],["Scheduling rules",10],["Constraint and flow",11],["Outbound desk",12],["Ghost evidence",13],["Finance desk",14],["People desk",15],["Safety and quality desk",16]]],
	["Help and view",[["Field guide",3],["Find an action",19],["Simple guided mode",18],["Motion",5],["Grid contrast",6]]]]
const GAME_MENU_TITLES=110
const DESK_MENU=1

## G-220: the simple mode leaves the desks out. No chapter asks for one, alerts open them, and Find an action still lists them.
func desk_hidden(id: int) -> bool: return shell!=null and (SimpleMode.enabled(self) or desk_missing(id))

## G-181: a desk this workplace does not have is not in the Menu.
func desk_missing(id: int) -> bool:
	if model==null: return false
	match id:
		8,9: return not inventory_surface.has_ledger()
		12: return not (model.s.has("packaging") and freight_surface.has_desk()) # asked at startup, when the desk is not loaded yet
	return false

## Fills the Menu again when another set of desks belongs in it. Every entry that stays keeps its text and state.
func layout_game_menu() -> void:
	var menu: PopupMenu=game_menu.get_popup()
	var groups: Array=GAME_MENU.map(func(group): return [group[0],group[1].filter(func(entry): return group!=GAME_MENU[DESK_MENU] or not desk_hidden(entry[1])).filter(func(entry): return not (entry[1] in SimpleMode.LATER_MENU and shell!=null and SimpleMode.enabled(self) and SimpleMode.first_hour(self)))])
	var wanted: Array=[]
	for group in groups: wanted.append_array(group[1].map(func(entry): return entry[1]))
	if menu.get_meta("entries",[])==wanted: return
	menu.set_meta("entries",wanted)
	var kept: Dictionary={}
	for index in menu.item_count: kept[menu.get_item_id(index)]=[menu.get_item_text(index),menu.get_item_tooltip(index),menu.is_item_disabled(index)]
	menu.clear()
	for at in groups.size():
		if groups[at][1].is_empty(): continue
		menu.add_separator(kept.get(GAME_MENU_TITLES+at,[groups[at][0]])[0],GAME_MENU_TITLES+at)
		for entry in groups[at][1]:
			var id: int=entry[1]
			menu.add_item(entry[0],id)
			if not kept.has(id):
				if GAME_MENU_TIPS.has(id): menu.set_item_tooltip(menu.item_count-1,L.t(GAME_MENU_TIPS[id]))
				continue
			menu.set_item_text(menu.item_count-1,kept[id][0])
			menu.set_item_tooltip(menu.item_count-1,kept[id][1])
			menu.set_item_disabled(menu.item_count-1,kept[id][2])
	var developer=menu.get_node_or_null("DebugMenu")
	if developer!=null: menu.add_submenu_node_item("Debug menu",developer)

## The simple interface may have left the entry out; refresh() names it again when it is back.
func name_menu_entry(id: int, text: String) -> void:
	var index: int=game_menu.get_popup().get_item_index(id)
	if index>=0: game_menu.get_popup().set_item_text(index,text)

const GAME_MENU_TIPS={19:"Type an action's name to see its cost and why it is unavailable. Key: K.",18:"Fewer panels and a next-step prompt. Choose it again for the full interface. Hazards stay visible.",8:"Stock by location, lot and state, with every movement.",9:"Inbound dock slots, arrivals and receipts.",
	10:"Release, dispatch and assignment rules with the capacity plan.",11:"The constraint stage and timed flow through the floor.",
	12:"Pack loads, book carriers and follow orders out of the gate to payment.",13:"Ghost run inputs, calibration and the evidence behind each result.",
	14:"Quotes and bids, cash forecast, capital plan, daily management and the balanced review.",
	15:"Delegation, site cases, roster board, floor walks, crew advice, handling and the overnight handover.",
	16:"Safety reports and stop-work, hazards and egress, traffic, quality gates, maintenance work orders and continuity.",
	17:"Read the shift report: on-time orders, cash and what to learn."}
var production_button: Button

## A host takes over before _ready adds these parts to the scene, so nothing else would free them.
func _notification(what: int) -> void:
	if what!=NOTIFICATION_PREDELETE: return
	for part in [workshop_guide,workshop_art,workshop_audio,equipment_audio,shell]:
		if is_instance_valid(part) and part.get_parent()==null: part.free()

func _ready() -> void:
	var launch_args=OS.get_cmdline_user_args()
	# Standalone SceneTree probes can skip the shared suite base. Check before UI or autosaves.
	if get_tree().get_script()!=null or "--qa" in launch_args or "--smoke-session" in launch_args:
		if not preload("res://game/automation_profile.gd").check(get_tree()):
			process_mode=Node.PROCESS_MODE_DISABLED
			return
	if "--market-host" in launch_args: # #132: only when the instructor asks for it
		load("res://game/market_host.gd").take_over(self)
		return
	if "--coop-host" in launch_args: # #209: only when a player asks for it
		load("res://game/coop_host.gd").share(self)
		return
	if "--save-host" in launch_args: # #230: only when the provider asks for it
		load("res://game/save_host.gd").start_saves(self)
		return
	# The panels below are built once. Built in English, their text is a key that the tree shows in the chosen language.
	TranslationServer.set_locale("en")
	theme=UiTheme.build()
	DialogFit.watch(get_tree())
	if get_tree().current_scene==self:
		get_tree().auto_accept_quit=false
		get_tree().root.close_requested.connect(request_window_close)
	add_child(workshop_art)
	add_child(workshop_audio)
	equipment_audio.silent=DisplayServer.get_name()=="headless"
	add_child(equipment_audio)
	floor_backdrop=FloorBackdrop.new(self)
	add_child(floor_backdrop)
	move_child(floor_backdrop,0)
	floor_3d=Floor3D.new(self)
	detail=DetailSteps.new(self)
	add_child(floor_3d)
	move_child(floor_3d,0)
	make_ui()
	product_panel=ProductUI.new()
	ui.add_child(product_panel)
	product_panel.setup(self)
	optional_toolbar.append(button_at("Products",Rect2(828,32,108,42),product_panel.open))
	blueprint_panel=LayoutTools.new(self)
	add_child(blueprint_panel)
	build_tools.append(button_at("Blueprints",Rect2(924,774,192,38),blueprint_panel.open_blueprints))
	placement_tool.set_build_mode(false,false)
	var shift_plan=ShiftPlanUi.new()
	add_child(shift_plan)
	var pause_for_plan=func():
		running=false
		cancel_tool()
	shift_plan.setup(func(): return model,pause_for_plan,refresh,set_status)
	shift_plan.add_button("Agree a signal to stop",false,"signal")
	shift_plan.add_button("State my intent",false,"intent")
	shift_plan.custom_action.connect(func(action):
		shift_plan.hide()
		if action=="intent": IntentUi.open(self)
		else: preparation_page.show_signal())
	optional_toolbar.append(button_at("Shift plan",Rect2(706,32,112,42),shift_plan.open_plan))
	floor_tools=MenuButton.new()
	floor_tools.text="Manage"
	floor_tools.position=Vector2(720,22)
	floor_tools.size=Vector2(220,60)
	floor_tools.focus_mode=Control.FOCUS_ALL
	floor_tools.add_theme_font_size_override("font_size",26)
	ui.add_child(floor_tools)
	var tools=floor_tools.get_popup()
	tools.add_theme_font_size_override("font_size",24)
	for index in optional_toolbar.size(): tools.add_item(optional_toolbar[index].text,index)
	tools.id_pressed.connect(func(index: int): optional_toolbar[index].pressed.emit())
	build_catalogue=BuildCatalogue.new()
	ui.add_child(build_catalogue)
	build_catalogue.setup(self)
	hud=FloorHud.new()
	hud.setup(self)
	get_window().size_changed.connect(layout_floor_toolbar)
	layout_floor_toolbar()
	refresh()
	for opened in [help_panel,report_panel,business_panel,inventory_panel,save_panel,product_panel,experiment_panel,people_panel,build_catalogue]:
		if opened!=null: workshop_audio.wire_panel(opened)
	add_child(shell)
	shell.setup(self)
	session_panels=SessionPanels.install(self)
	ui.add_child(workshop_guide)
	workshop_guide.setup(self)
	layout_floor_toolbar()  # #309: place the guide and case cards made after the first layout
	if DisplayServer.get_name()!="headless" and "--qa" not in OS.get_cmdline_user_args():
		shell.open_start()
	set_status("Welcome to your first shift. Press Run to watch the crew at work.")
	Scorm.launch(start_workplace_case,func(): return model,set_status,open_hazard_lesson) # #145: a learning package opens its case
	LessonLink.launch(self) # #1696: a link opens its lesson
	if "--qa" in OS.get_cmdline_user_args():
		for i in range(60): model.tick()
		refresh()
		queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://preview.png")
		get_tree().quit()
	if "--smoke-session" in OS.get_cmdline_user_args():
		call_deferred("smoke_packaged_session")

func checkpoint_for_close() -> bool:
	return not shell.session_open or save_game(3)

func request_window_close() -> void:
	if checkpoint_for_close():
		get_tree().quit()
	else:
		running=false
		shell.confirm_discard("Autosave failed. Quit without saving?",func(): get_tree().quit())

func smoke_packaged_session() -> void:
	var mode: String="resume" if "--smoke-resume" in OS.get_cmdline_user_args() else "create"
	if mode=="resume":
		var previous=model
		shell.open_title()
		shell.open_saved(2)
		var resumed: bool=model!=previous and model.s.minute==20 and ghost!=null and ghost.s.minute==20 and not shell.is_open()
		print("Packaged restart and resume: ", "PASS" if resumed else "FAIL")
		get_tree().quit(0 if resumed else 1)
		return
	var error=start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json"))
	if not error.is_empty():
		push_error(error)
		get_tree().quit(1)
		return
	for minute in range(20):
		model.tick()
		ghost.tick()
	save_game(2,"Packaged smoke session")
	if "--smoke-recovery" in OS.get_cmdline_user_args():
		save_game(2,"Backup recovery check")
		var damaged=FileAccess.open(slot_paths(2)[0],FileAccess.WRITE)
		if damaged==null:
			get_tree().quit(1)
			return
		damaged.store_string("{")
		damaged.close()
	var saved: bool=read_slot(2).get("current",{}).get("minute",-1)==20
	print("Packaged play and save: ", "PASS" if saved else "FAIL")
	get_tree().quit(0 if saved else 1)

func box_style(color: Color, border: Color = Color("2a4145")) -> StyleBoxFlat:
	var style: StyleBoxFlat=UiTheme.surface(color,border)
	if color.a<=0.01: return style
	style.content_margin_left=12
	style.content_margin_right=12
	style.content_margin_top=8
	style.content_margin_bottom=8
	return style

func panel(rect: Rect2) -> Panel:
	var p = Panel.new()
	p.position=rect.position
	p.size=rect.size
	p.add_theme_stylebox_override("panel",box_style(Color("12252b")))
	ui.add_child(p)
	return p

func label_at(text: String, pos: Vector2, dimensions: Vector2, font_size: int = 16, color: Color = INK, parent: Node = null) -> Label:
	var l=Label.new()
	l.text=text
	l.position=pos
	l.size=dimensions
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	(parent if parent!=null else ui).add_child(l)
	return l

func apply_floor_text(extra: int) -> void:
	for control in ui.get_children():
		if control is Button and controls.has(control):
			control.add_theme_font_size_override("font_size",14+extra)
		elif control is Label:
			if not control.has_meta("original_font"):
				control.set_meta("original_font",control.get_theme_font_size("font_size"))
			control.add_theme_font_size_override("font_size",int(control.get_meta("original_font"))+extra)
			control.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			# #62: a box shorter than one line of the larger text would draw nothing at all.
			control.size.y=maxf(control.size.y,ceilf(control.get_theme_font("font").get_height(control.get_theme_font_size("font_size"))))

	if session_panels!=null: session_panels.layout_all()
	if floor_tools!=null: layout_floor_toolbar()

## What each caption-only toolbar button does, shown as its tooltip (ACC-081). English source text.
const TOOL_HELP={
	"Products":"Open product recipes, routings and which orders use them.",
	"Shift plan":"Plan the shift: priorities, staffing and what to watch.",
	"Business":"Contracts, trust, purchasing and the campaign for this site.",
	"Shift report":"Read the shift report: on-time orders, cash and what to learn.",
	"Save a Ghost":"Save the factory as a Ghost, change your plan, then compare the same shift.",
	"Shift priorities":"List overdue orders, shortages and queues in the order to fix them.",
	"Priorities":"List overdue orders, shortages and queues in the order to fix them.",
	"Clearance":"Show the clear space around each machine on the floor.",
	"Release rule":"Choose how many orders are released to the floor and in what order.",
	"Warehouse":"Stock locations, capacity and lot moves",
	"Blueprints":"Save, load and share floor layouts as blueprints.",
	"Orders":"Open the order book and search or filter customer orders.",
	"Machines":"Open the machine overview: status, queues and breakdowns.",
	"Crew":"Open the crew panel: who is working, tired or needs attention.",
	"Shipping":"See packing queues, staging space and the next carrier pickup.",
	"Safety":"Review work stoppages and record verification.",
	"Receiving":"Check incoming loads, counts and inspection holds.",
	"Investigate stoppage…":"Explain why this machine stopped: the cause, its evidence and what to do next.",
	"Inspect work queue":"List the batches waiting at this machine and why each one is waiting.",
	"Inspect current batch":"Open the batch this machine is working on: its order, due time and progress.",
	"Review safety stop":"Read this machine's safety stop and record verification before it restarts.",
	"Assign qualified cover":"Send a qualified crew member to take over this machine's interrupted work.",
	"Maintenance…":"Service and repair this machine or schedule a preventive service.",
	"Upgrade equipment":"Raise this machine one Mk level: faster work for the quoted price, then a commissioning period.",
	"Output buffer and tools":"Set how many finished batches this machine may hold and which tool pool it shares.",
	"Relocate machine  ·  $100":"Pick this machine up and place it elsewhere for $100; the preview shows whether the new spot fits.",
	"Dismantle machine":"Remove this machine and refund part of its price; queued work must move first.",
	"Production routing…":"Item revisions, routes, which machines can run each operation and why, batch plans and order timelines."
}

## Tooltip for a toolbar or drawer button; a "(F)"-style default key names the key the player chose.
func tool_tip(source: String) -> String:
	var text: String=L.t(TOOL_HELP.get(source,source))
	return hud.shown_keys(text) if hud!=null else text

func button_at(text: String, rect: Rect2, action: Callable, accent: bool = false) -> Button:
	var b=Button.new()
	b.text=text
	b.focus_mode=Control.FOCUS_ALL
	b.position=rect.position
	b.size=rect.size
	b.add_theme_font_size_override("font_size",14)
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text=tool_tip(text)
	b.set_meta("source_text",text)
	if accent: b.theme_type_variation="AccentButton"
	b.pressed.connect(action)
	ui.add_child(b)
	controls.append(b)
	return b

func layout_floor_toolbar() -> void:
	var fitted: float=UiTheme.fit_canvas(get_window())
	var grown: float=fitted-extra_width  # read after fit_canvas, which can lay everything out by itself
	extra_width=fitted
	if build_catalogue!=null and build_catalogue.visible: build_catalogue.refit()
	origin.x+=grown*0.5
	for plain in [save_panel,product_panel,experiment_panel,help_panel]:
		if plain!=null: plain.position.x+=grown*0.5
	var pixels=UiTheme.window_pixels(get_window())
	var compact: bool=UiTheme.compact_window(pixels)
	for control in optional_toolbar: control.visible=not compact
	floor_tools.visible=compact
	floor_brand.visible=not compact
	floor_caption.visible=not compact
	var text_extra: int=shell.hud_text_extra()
	metrics.add_theme_font_size_override("font_size",(28 if compact else 20)+text_extra)
	status.add_theme_font_size_override("font_size",(20 if compact else 13)+text_extra)
	overlay_picker.add_theme_font_size_override("font_size",(20 if compact else 14)+text_extra)
	overlay_legend.add_theme_font_size_override("font_size",(17 if compact else 13)+text_extra)
	for toggle in [orders_toggle,station_toggle,receiving_button,warehouse_button,shipping_button,safety_button]:
		toggle.add_theme_font_size_override("font_size",(18 if compact else 14)+text_extra)
	var cursor_key: String=OS.get_keycode_string(shell.floor_shortcut())
	floor_cursor_button.text=L.f("Floor cursor [%s]",[cursor_key])
	floor_cursor_button.add_theme_font_size_override("font_size",(23 if compact else 14)+text_extra)
	if build_mode and build_kind<0 and pending_paste.is_empty() and not placement_tool.selecting_region: build_hint.text=placement_tool.choose_machine_hint()
	for index in build_tools.size():
		var tool: Button=build_tools[index]
		tool.add_theme_font_size_override("font_size",(21 if compact else 14)+text_extra)
		tool.position=Vector2(274+index*228,774) if compact else Vector2(320+index*200,774)
		tool.size=Vector2(216,50) if compact else Vector2(192,38)
	build_hint.add_theme_font_size_override("font_size",(22 if compact else 14)+text_extra)
	inspector.add_theme_font_size_override("font_size",(20 if compact else 16)+text_extra)
	for control in station_drawer:
		if control is Button: control.add_theme_font_size_override("font_size",(18 if compact else 14)+text_extra)
	var first_row=[mode_button,play_button,speed_picker,crew_toggle,game_menu]
	var starts=[250,368,512,600,1307]
	var widths=[108,134,78,96,95]
	for index in first_row.size():
		var control: Control=first_row[index]
		if compact:
			control.position=Vector2(35+index*224,22) if index<3 else Vector2(947+(index-3)*218,22)
			control.size=Vector2(210,60)
		else:
			control.position=Vector2(starts[index],32)
			control.size=Vector2(widths[index],42)
		control.add_theme_font_size_override("font_size",(26 if compact else 14)+text_extra)
	if hud!=null: hud.layout(compact,text_extra)
	for plain in [save_panel,product_panel,experiment_panel,help_panel]:
		if plain!=null: plain.theme=UiTheme.text_theme(UiTheme.body_size(pixels))
	SimpleMode.apply(self)
	fit_button_text()
	ask_to_turn.call_deferred(pixels)

var turn_notice: AcceptDialog
var turn_asked: bool=false

## #62: a phone held upright shows the wide floor in a small strip. The game stops and asks for the phone to be turned;
## the notice leaves by itself once it is, and a player who closes it is not asked again until the next launch.
func ask_to_turn(pixels: Vector2i) -> void:
	var upright: bool=UiTheme.window_scale(pixels)<0.5 and pixels.y>pixels.x
	if is_instance_valid(turn_notice):
		if not upright: turn_notice.queue_free()
		return
	if not upright or turn_asked: return
	running=false
	turn_notice=AcceptDialog.new()
	turn_notice.title=""  # text this large does not fit in a title bar
	turn_notice.dialog_text=L.t("The game is wider than this screen, so everything is small. Turn your phone sideways, or make the window wider.")
	turn_notice.dialog_autowrap=true
	turn_notice.get_label().custom_minimum_size.x=1180  # a wrapped label without a width makes the dialog a tall, thin column
	turn_notice.ok_button_text=L.t("Close")
	turn_notice.theme=UiTheme.text_theme(int(UiTheme.on_screen(14.0,pixels)))
	turn_notice.add_theme_constant_override("buttons_min_width",400)
	turn_notice.add_theme_constant_override("buttons_min_height",int(UiTheme.on_screen(44.0,pixels)))
	turn_notice.confirmed.connect(func(): turn_asked=true; turn_notice.queue_free())
	turn_notice.canceled.connect(func(): turn_asked=true)
	turn_notice.exclusive=not get_window().get_embedded_subwindows().any(func(window): return window.exclusive and window.visible)  # only one window may block the others
	DialogFit.present(self,turn_notice,Vector2i(1240,440))

## Large text in a small window (HC-30): a visible HUD button whose caption is wider than its box gets a
## smaller font, never below 12, until it fits. The size the layout chose is kept as the base, so a shorter
## caption later grows back; a size the layout sets again becomes the new base.
func fit_button_text() -> void:
	if ui==null: return
	for control in ui.get_children():
		if not control is Button or not control.visible or control.clip_text or control.text.is_empty(): continue
		var current: int=control.get_theme_font_size("font_size")
		var base: int=int(control.get_meta("fit_base",current)) if int(control.get_meta("fit_set",-1))==current else current
		var box: StyleBox=control.get_theme_stylebox("normal")
		var room: float=control.size.x-box.get_margin(SIDE_LEFT)-box.get_margin(SIDE_RIGHT)
		if control.icon!=null and control.vertical_icon_alignment==VERTICAL_ALIGNMENT_CENTER: room-=control.icon.get_width()+control.get_theme_constant("h_separation")
		var font: Font=control.get_theme_font("font")
		var widest: String=Array(control.text.split("\n")).reduce(func(a,b): return a if a.length()>=b.length() else b,"")
		# #62: in a small window a build tool wraps to its second line before its text shrinks.
		if hud!=null and hud.compact and control.autowrap_mode!=TextServer.AUTOWRAP_OFF: widest=Array(widest.split(" ")).reduce(func(a,b): return a if a.length()>=b.length() else b,"")
		var fitted: int=base
		while fitted>12 and font.get_string_size(widest,HORIZONTAL_ALIGNMENT_LEFT,-1,fitted).x>room: fitted-=1
		control.set_meta("fit_base",base)
		control.set_meta("fit_set",fitted)
		if fitted!=current: control.add_theme_font_size_override("font_size",fitted)

func make_ui() -> void:
	ui=Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	make_floor_controls()
	make_toolbar()
	make_drawers()
	make_floor_labels()
	make_report_panel()
	experiment_ui.make_experiment_panel()
	make_save_panel()
	make_business_panel()
	debrief_board=DebriefBoardUi.new()
	debrief_board.setup(ui,func(): return model,func(): return ghost,func():
		report_panel.hide()
		running=false,
		show_report,jump_to_event,set_status)
	debrief_board.teams_of=report_dialogs.teams_of_case
	make_inventory_panel()

## Overlay picker and the floor tool buttons above the floor.
func make_floor_controls() -> void:
	overlay_picker=OptionButton.new()
	overlay_picker.position=Vector2(966,240)
	overlay_picker.size=Vector2(150,34)
	overlay_picker.tooltip_text="Factory overlay. Press the route shortcut to toggle Flow."
	overlay_picker.focus_mode=Control.FOCUS_ALL
	for caption in FLOOR_VIEWS: overlay_picker.add_item(caption)
	overlay_picker.item_selected.connect(floor_camera.set_floor_view)
	ui.add_child(overlay_picker)
	overlay_legend=label_at("",Vector2(784,280),Vector2(340,36),13,MUTED)
	overlay_legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	priorities_button=button_at("Priorities",Rect2(810,240,144,32),hud_panels.open_shift_priorities)
	clearance_button=button_at("Clearance",Rect2(688,240,110,32),hud_panels.show_clearance)
	release_rule_button=button_at("Release rule",Rect2(560,240,116,32),hud_panels.open_release_rule)
	floor_cursor_button=button_at("Floor cursor",Rect2(325,240,218,32),func(): floor_camera.set_keyboard_floor(not keyboard_floor))
	floor_cursor_button.tooltip_text="Use the arrow keys to move around the factory and Enter to inspect or place a machine."

## Top bar, game menu, saved view options and the report buttons.
func make_toolbar() -> void:
	top_panel=panel(Rect2(18,16,1404,76))
	floor_brand=label_at("UNDER NEW\nMANAGEMENT",Vector2(36,32),Vector2(204,42),16)
	floor_brand.autowrap_mode=TextServer.AUTOWRAP_OFF
	floor_brand.tooltip_text="Under New Management: A Matter of Process"
	floor_brand.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	mode_button=button_at("Enter Build",Rect2(250,32,108,42),func(): placement_tool.set_build_mode(not build_mode))
	play_button=button_at("Run  [Space]",Rect2(368,32,134,42),press_run,true)
	order_button=button_at("Choose order",Rect2(228,32,134,42),func(): casual_mode.open_casual_orders())
	speed_picker=OptionButton.new()
	speed_picker.position=Vector2(512,32)
	speed_picker.size=Vector2(78,42)
	for rate in [1,4,12,60]: speed_picker.add_item("%d×" % rate,rate)
	speed_picker.item_selected.connect(func(index): set_speed(speed_picker.get_item_id(index)))
	ui.add_child(speed_picker)
	crew_toggle=button_at("Crew",Rect2(600,32,96,42),func():
		if people_panel.visible: people_panel.hide()
		else:
			inspector_history.clear()
			set_floor_drawer("")
			hud_panels.open_people(hud_panels.first_crew_issue())
	)
	optional_toolbar.append(button_at("Business",Rect2(946,32,108,42),hud_panels.open_business))
	optional_toolbar.append(button_at("Shift report",Rect2(1064,32,103,42),report_dialogs.show_report))
	optional_toolbar.append(button_at("Save a Ghost",Rect2(1177,32,120,42),fork_baseline))
	game_menu=MenuButton.new()
	game_menu.text="Menu"
	game_menu.focus_mode=Control.FOCUS_ALL
	game_menu.position=Vector2(1307,32)
	game_menu.size=Vector2(95,42)
	ui.add_child(game_menu)
	var menu=game_menu.get_popup()
	layout_game_menu()
	menu.id_pressed.connect(handle_game_menu)
	# #327, #1223: developer exports live in a debug menu that needs a debug build and `-- --debug-menu`; players never see it.
	if OS.is_debug_build() and "--debug-menu" in OS.get_cmdline_user_args():
		var developer=PopupMenu.new()
		developer.name="DebugMenu"
		developer.add_item("Export comparison JSON",0)
		developer.add_item("Export readable comparison",1)
		if OS.has_feature("web"): developer.add_item("Download comparison CSV",2)
		developer.add_item("Download latest archived experiment" if OS.has_feature("web") else "Open experiment library",3)
		developer.id_pressed.connect(func(id: int): [experiment_ui.export_comparison,experiment_ui.export_readable_comparison,experiment_ui.export_web_csv,experiment_ui.open_experiment_archive][id].call())
		menu.add_submenu_node_item("Debug menu",developer)
	var view_settings=ConfigFile.new()
	if view_settings.load(VIEW_SETTINGS_PATH)==OK:
		reduced_motion=view_settings.get_value("view","reduced_motion",false)==true
		strong_grid=view_settings.get_value("view","strong_grid",false)==true
	RealDownload.mount()
	# Without a screen (tests, servers) there is nothing to draw a rich floor on; tests switch it on themselves.
	var look: int=FloorCamera.saved_look(view_settings) if DisplayServer.get_name()!="headless" else 1
	floor_camera.realistic=(look==2 or view_settings.get_value("view","real_floor",false)==true) and FloorCamera.RealArt.available()
	floor_3d.set_on(look==0)
	floor_camera.update_view_labels()
	orders_toggle=button_at("Orders",Rect2(18,108,125,32),func(): open_floor_drawer("orders"))
	station_toggle=button_at("Machines",Rect2(1297,108,125,32),hud_panels.open_machine_overview)
	receiving_button=button_at("Receiving",Rect2(152,108,142,32),func(): open_floor_report(report_dialogs.show_receiving))
	receiving_button.tooltip_text="Check incoming loads, counts and inspection holds."
	warehouse_button=button_at("Warehouse",Rect2(1142,108,145,32),func(): open_floor_report(report_dialogs.show_warehouse))
	shipping_button=button_at("Shipping",Rect2(18,146,125,32),func():
		if model.s.get("shipping",{}).is_empty() and freight_surface.has_desk(): freight_surface.open_desk()
		else: open_floor_report(report_dialogs.show_shipping))
	shipping_button.tooltip_text="See packing queues, staging space and the next carrier pickup."
	safety_button=button_at("Safety",Rect2(1297,146,125,32),func(): open_floor_report(report_dialogs.show_safety_incidents))
	safety_button.tooltip_text="Review work stoppages and record verification."

## Order book and machine inspector drawers, hidden until opened.
func make_drawers() -> void:
	var drawer_start=ui.get_child_count()
	panel(Rect2(18,148,274,626))
	label_at("THE ORDER BOOK",Vector2(34,154),Vector2(240,26),17)
	order_box=VBoxContainer.new()
	order_scroll=ScrollContainer.new()
	order_scroll.follow_focus=true
	order_filter=LineEdit.new()
	order_filter.position=Vector2(32,181)
	order_filter.size=Vector2(246,30)
	order_filter.placeholder_text="Search orders"
	order_filter.text_changed.connect(func(_query): refresh_orders())
	ui.add_child(order_filter)
	order_scroll.position=Vector2(32,219)
	order_scroll.size=Vector2(246,468)
	order_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	ui.add_child(order_scroll)
	order_box.add_theme_constant_override("separation",10)
	order_scroll.add_child(order_box)
	label_at("RELEASE & DISPATCH",Vector2(34,693),Vector2(240,24),12,MUTED)
	cap_button=button_at("WIP limit: 4",Rect2(32,724,116,34),func(): model.set_wip_cap(Model.MIN_WIP_CAP if model.s.cap>=Model.MAX_WIP_CAP else model.s.cap+2); refresh())
	policy_button=button_at("Due date",Rect2(156,724,120,34),func(): model.set_dispatch_policy("High value" if model.s.policy=="Due date" else "Due date"); refresh())
	orders_drawer=ui.get_children().slice(drawer_start)
	drawer_start=ui.get_child_count()
	var machine_drawer=panel(Rect2(1138,148,284,566))
	machine_drawer.add_theme_stylebox_override("panel",box_style(Color("282d28"),Color("867253")))
	label_at("MACHINE INSPECTOR",Vector2(1154,161),Vector2(250,27),16,GOLD)
	inspector=label_at("Select a machine on the floor.",Vector2(1154,197),Vector2(250,82),16)
	station_investigate_button=button_at("Investigate stoppage…",Rect2(1154,283,250,34),report_dialogs.investigate_selected_station)
	station_queue_button=button_at("Inspect work queue",Rect2(1154,321,250,34),hud_panels.open_selected_queue)
	station_order_button=button_at("Inspect current batch",Rect2(1154,361,250,34),hud_panels.open_selected_batch)
	station_safety_button=button_at("Review safety stop",Rect2(1154,401,250,34),hud_panels.open_selected_safety)
	handover_button=button_at("Assign qualified cover",Rect2(1154,401,250,34),func():
		report_action(model.handover_incident.bind(selected_station))
		refresh()
	)
	station_service_button=button_at("Maintenance…",Rect2(1154,441,250,34),hud_panels.open_station_maintenance)
	upgrade_button=button_at("Upgrade equipment",Rect2(1154,481,250,34),func(): CampaignProgressUI.upgrade_equipment(self,selected_station))
	station_buffer_button=button_at("Output buffer and tools",Rect2(1154,521,250,34),hud_panels.open_station_buffer)
	station_relocate_button=button_at("Relocate machine  ·  $100",Rect2(1154,561,250,34),placement_tool.begin_move)
	station_dismantle_button=button_at("Dismantle machine",Rect2(1154,601,250,34),placement_tool.dismantle_selected)
	for cue in [station_dismantle_button.mouse_entered,station_dismantle_button.focus_entered]: cue.connect(placement_tool.preview_removal)
	production_button=button_at("Production routing…",Rect2(1154,641,250,30),func(): production_surface.open(selected_station))
	station_drawer=ui.get_children().slice(drawer_start)
	for node in orders_drawer+station_drawer: node.hide()

## Floor captions, build tools and the status line.
func make_floor_labels() -> void:
	metrics=label_at("",Vector2(320,110),Vector2(790,48),20)
	compare=label_at("GHOST MODE   /   Save a Ghost, change your plan, compare the same shift.",Vector2(320,166),Vector2(790,64),14,TEAL)
	floor_caption=label_at("PRODUCTION FLOOR 01",Vector2(320,216),Vector2(230,22),12,MUTED)
	simple_prompt=label_at("",Vector2(560,216),Vector2(550,22),13,TEAL)
	simple_prompt.accessibility_live=AccessibilityServer.LIVE_POLITE
	simple_prompt.hide()
	mission=label_at("",Vector2(320,704),Vector2(790,50),14,MUTED)
	rush_promise_button=button_at("Inspect rush order",Rect2(927,708,176,32),report_dialogs.open_pinned_promise)
	alerts_button=button_at("Alerts",Rect2(927,668,176,32),report_dialogs.open_alert_board)
	for kind in Model.TYPES.size():
		var least: int=mini(int(Model.PRICES[kind]),BuildCatalogue.cheapest(kind))
		var label_for=func(): return L.t(Model.TYPES[kind])+" "+L.money(int(Model.PRICES[kind])) if SmallFloor.on(model) else L.f("%s from %s",[L.t(Model.TYPES[kind]),L.money(least)])
		var build_button: Button=button_at(label_for.call(),Rect2(320+kind*200,774,192,38),func():
			if SmallFloor.on(model): placement_tool.begin_build(kind) # #1702: one machine of each kind, in the hand at once
			else: placement_tool.open_family(kind))
		var tip_for=func(): return L.t("Take this machine, then choose a floor tile.") if SmallFloor.on(model) else L.f("Show each %s machine you can buy. Choose one, then a floor tile.",L.t(Model.TYPES[kind]))
		build_button.tooltip_text=tip_for.call()
		money_labels.append([build_button,label_for,tip_for])
		build_tools.append(build_button)
	build_hint=label_at("",Vector2(320,734),Vector2(800,38),14,INK)
	build_hint.accessibility_live=AccessibilityServer.LIVE_POLITE
	event_label=label_at("",Vector2(32,788),Vector2(270,70),12,MUTED)
	status_panel=panel(Rect2(18,858,1404,32))
	status=label_at("",Vector2(32,862),Vector2(1372,25),13,GOLD)
	status.accessibility_live=AccessibilityServer.LIVE_POLITE  # #231: screen readers announce each status message

## Field guide and the report panel with its export and experiment actions.
func make_report_panel() -> void:
	help_panel=PanelContainer.new()
	help_panel.position=Vector2(360,210)
	help_panel.size=Vector2(700,540)
	help_panel.add_theme_stylebox_override("panel",box_style(PANEL_DARK,TEAL))
	ui.add_child(help_panel)
	# Its longest page is taller than the room under the floor's top buttons, so it scrolls.
	var guide_scroll=ScrollContainer.new()
	guide_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	guide_scroll.follow_focus=true
	guide_scroll.custom_minimum_size.y=530
	help_panel.add_child(guide_scroll)
	guide_scroll.add_child(FieldGuide.build())
	help_panel.visible=false
	report_panel=PanelContainer.new()
	report_panel.position=Vector2(345,170)
	report_panel.custom_minimum_size=Vector2(610,250)
	report_panel.add_theme_stylebox_override("panel",box_style(PANEL_DARK,TEAL))
	ui.add_child(report_panel)
	var content=VBoxContainer.new()
	report_panel.add_child(content)
	report_scroll=ScrollContainer.new()
	report_scroll.follow_focus=true
	report_scroll.custom_minimum_size=Vector2(750,395)
	report_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(report_scroll)
	report_text=Label.new()
	report_text.add_theme_font_size_override("font_size",14)
	report_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	report_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var report_body=VBoxContainer.new()
	report_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	report_scroll.add_child(report_body)
	report_body.add_child(report_text)
	report_links=GridContainer.new()
	report_links.columns=1
	report_body.add_child(report_links)
	report_panel.visibility_changed.connect(func():
		if report_panel.visible: report_scroll.set_deferred("scroll_vertical",0)
	)
	# B8: follow_focus scrolls before the report's wrapped text has its final height, and the later layout
	# pass drops the scroll back to the top; scroll once the frame's layout has settled instead.
	get_viewport().gui_focus_changed.connect(report_focus_changed)
	report_replay=Button.new()
	report_replay.text=L.t("Replay this shift")
	report_replay.theme_type_variation="AccentButton"
	report_replay.pressed.connect(restart)
	content.add_child(report_replay)
	report_replay.hide()
	# #327: the comparison exports moved to Menu > Debug menu.
	var decision_button=Button.new()
	decision_button.name="RecordExperiment"
	decision_button.text="Record experiment decision"
	decision_button.pressed.connect(experiment_ui.record_experiment_decision)
	content.add_child(decision_button)
	var trials_button=Button.new()
	trials_button.name="RunExperiment"
	trials_button.text="Run Ghost experiment"
	trials_button.pressed.connect(experiment_ui.OwnTest.open.bind(experiment_ui))
	content.add_child(trials_button)
	var moment_button=Button.new()
	moment_button.name="TryDifferentDecision"
	moment_button.text="Try a different decision"
	moment_button.pressed.connect(func(): report_panel.hide(); DecisionMomentUi.open(self))
	content.add_child(moment_button)
	var plan_button=Button.new()
	plan_button.name="BackToPlan"
	plan_button.text="Back to my plan"
	plan_button.pressed.connect(func(): report_panel.hide(); open_site_setup())
	content.add_child(plan_button)
	report_back=Button.new()
	report_back.text="Back to floor"
	report_back.focus_mode=Control.FOCUS_ALL
	report_back.pressed.connect(func():
		if not inspector_history.back(self): report_panel.hide()
	)
	content.add_child(report_back)
	report_panel.hide()

## Business panel: purchasing, finance and the campaign actions.
## #57: hidden while the guided shift runs, because each one replaces the shift.
const SHIFT_REPLACING=["Advance to next shift","Workplace scenario import","Workshop scenario library"]
var replacing_actions: Array[Button]=[]
var concept_buttons: Array=[]

func make_business_panel() -> void:
	business_panel=PanelContainer.new()
	business_panel.position=Vector2(350,245)
	business_panel.custom_minimum_size=Vector2(740,360)
	business_panel.add_theme_stylebox_override("panel",box_style(PANEL_DARK,TEAL))
	ui.add_child(business_panel)
	business_scroll=ScrollContainer.new()
	business_scroll.follow_focus=true
	business_scroll.custom_minimum_size=Vector2(720,490)
	business_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	business_panel.add_child(business_scroll)
	var business_content=VBoxContainer.new()
	business_content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	business_scroll.add_child(business_content)
	business_text=Label.new()
	business_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	business_text.add_theme_font_size_override("font_size",14)
	var inventory_button=Button.new()
	inventory_button.name="MaterialsAndPurchasing"
	inventory_button.text=L.t("Materials and purchasing")
	inventory_button.focus_mode=Control.FOCUS_ALL
	inventory_button.pressed.connect(hud_panels.open_inventory)
	business_content.add_child(inventory_button)
	cash_outlook_button=Button.new()
	cash_outlook_button.text="Cash outlook"
	cash_outlook_button.tooltip_text="See booked invoice payments, remaining payroll, and the estimated cash low point."
	cash_outlook_button.pressed.connect(hud_panels.open_cash_outlook)
	business_content.add_child(cash_outlook_button)
	finance_desk_button=Button.new()
	finance_desk_button.name="FinanceDesk"
	finance_desk_button.text="Finance desk"
	finance_desk_button.focus_mode=Control.FOCUS_ALL
	finance_desk_button.tooltip_text="Quotes and bids, cash forecast, capital plan, daily management and the balanced review."
	finance_desk_button.pressed.connect(func():
		business_panel.hide()
		finance_surface.open_desk())
	business_content.add_child(finance_desk_button)
	var sites_button=Button.new()
	sites_button.name="SitesDesk"
	sites_button.text=L.t("Sites")
	sites_button.focus_mode=Control.FOCUS_ALL
	sites_button.tooltip_text=L.t("See how full the site is, relocate to a larger one, open a second site or switch between them.")
	sites_button.pressed.connect(func():
		business_panel.hide()
		operations_desk.show_sites())
	business_content.add_child(sites_button)
	campaign_progress_button=Button.new()
	campaign_progress_button.pressed.connect(hud_panels.open_campaign_progress)
	business_content.add_child(campaign_progress_button)
	business_content.add_child(business_text)
	difficulty_button=Button.new()
	difficulty_button.text=difficulty_label()
	difficulty_button.pressed.connect(func():
		next_difficulty=(next_difficulty+1)%Model.DIFFICULTIES.size()
		difficulty_button.text=difficulty_label()
	)
	business_content.add_child(difficulty_button)
	for entry in [
		["Choose repeat or custom work for next shift",hud_panels.choose_contract],
		["Negotiate payment terms for next shift",func(): business_action("rotate_customer_terms")],
		["Review customer bids for next shift",hud_panels.open_customer_bids],
		["Sales pipeline",open_sales_pipeline],
		["Extend booked bid by 15m · 8% discount",func(): business_action("revise_booked_bid")],
		["Rotate dispatch lead",hud_panels.choose_lead],
		["Set purchasing backup",hud_panels.choose_purchasing_backup],
		["Toggle lead authority over quality holds",func(): business_action("toggle_lead_authority")],
		["Change lead purchasing limit",func(): business_action("change_purchase_limit")],
		["Coach the Assembly setup · 18m",func(): business_action("coach_setup")],
		["Plan quick-change tooling for selected machine…",experiment_ui.open_tooling_project],
		["Fit fixture on selected Assembly · %s",func(): report_action(model.install_fixture.bind(selected_station)); refresh(),func(): return L.f("Fit fixture on selected Assembly · %s",L.money(Model.FIXTURE_COST))],
		["Qualified lead: stop or release selected machine",hud_panels.toggle_selected_stop_work],
		["Toggle Assembly quality hold",func(): business_action("toggle_quality_hold")],
		["Review and clear quality hold",func(): business_action("review_quality_hold")],
		["Pause / resume work release",func(): business_action("toggle_release_pause")],
		["Request emergency bridge funding",func(): business_action("request_bridge_funding")],
		["Run the night unattended to 08:00",run_night],
		["Advance to next shift",func(): report_dialogs.start_next_shift()],
		["Workplace scenario import",casual_mode.open_workplace_import],
		["Workshop scenario library",casual_mode.open_workshop_library],
		["Back to floor",func(): business_panel.hide()]
	]:
		var action=Button.new()
		action.focus_mode=Control.FOCUS_ALL
		action.text=entry[2].call() if entry.size()>2 else entry[0]
		for concept in [["Plan quick-change","tooling"],["Coach the Assembly","coaching"],["quality hold","hold"]]:
			if entry[0].contains(concept[0]): concept_buttons.append([action,concept[1]])
		if entry[0] in SHIFT_REPLACING: replacing_actions.append(action)
		if entry.size()>2: money_labels.append([action,entry[2]])
		action.pressed.connect(entry[1])
		action.set_meta("key",entry[0])
		if entry[0]=="Back to floor": action.name="BusinessBack"
		business_content.add_child(action)
	BusinessDesk.group(self,business_content)
	business_panel.hide()

## Materials and purchasing panel.
func make_inventory_panel() -> void:
	inventory_panel=PanelContainer.new()
	inventory_panel.position=Vector2(445,300)
	inventory_panel.custom_minimum_size=Vector2(550,240)
	inventory_panel.add_theme_stylebox_override("panel",box_style(PANEL_DARK,TEAL))
	ui.add_child(inventory_panel)
	var inventory_content=VBoxContainer.new()
	inventory_panel.add_child(inventory_content)
	inventory_text=Label.new()
	inventory_text.add_theme_font_size_override("font_size",17)
	inventory_content.add_child(inventory_text)
	inventory_stock=Label.new()
	inventory_stock.add_theme_font_size_override("font_size",17)
	inventory_content.add_child(inventory_stock)
	var spare=Button.new()
	spare.name="SparePartButton"
	var spare_label=func(): return L.f("Order spare part · %s · %s",[L.money(Model.SPARE_COST),L.duration(Model.SUPPLY_LEAD)])
	spare.text=spare_label.call()
	money_labels.append([spare,spare_label])
	spare.pressed.connect(func(): report_action(model.buy_spare); hud_panels.refresh_inventory())
	inventory_content.add_child(spare)
	supplier_picker=OptionButton.new()
	for supplier in Model.SUPPLIERS:
		supplier_picker.add_item(supplier_label(supplier))
	# The latest choice wins: picking here replaces the per-material choices made on the comparison.
	supplier_picker.item_selected.connect(func(_index):
		if model.s.has("supply"): model.s.supply.erase("chosen")
		hud_panels.refresh_inventory())
	inventory_content.add_child(supplier_picker)
	for kind in Model.MATERIALS.size():
		var purchase=Button.new()
		purchase.focus_mode=Control.FOCUS_ALL
		purchase.text=L.f("Order %d %s  ·  %s",[Model.SUPPLY_LOT,L.t(Model.MATERIALS[kind]),L.money(Model.SUPPLY_LOT*Model.MATERIAL_PRICES[kind])])
		purchase.pressed.connect(func(): report_action(model.buy_material.bind(kind,hud_panels.order_supplier(kind))); hud_panels.refresh_inventory())
		inventory_content.add_child(purchase)
		material_buttons.append(purchase)
	var material_plan=Button.new()
	material_plan.name="MaterialPlan"
	material_plan.text="Material plan"
	material_plan.pressed.connect(inventory_surface.open_plan)
	inventory_content.add_child(material_plan)
	var compare_suppliers=Button.new()
	compare_suppliers.name="CompareSuppliers"
	compare_suppliers.text="Compare suppliers"
	compare_suppliers.pressed.connect(func(): report_dialogs.show_supplier_comparison(0))
	inventory_content.add_child(compare_suppliers)
	var lots=Button.new()
	lots.text="Review material lots"
	lots.pressed.connect(report_dialogs.show_material_lots)
	inventory_content.add_child(lots)
	warehouse_inventory_button=Button.new()
	warehouse_inventory_button.text="Warehouse and stock moves"
	warehouse_inventory_button.pressed.connect(func(): report_dialogs.show_warehouse(-1,hud_panels.open_inventory))
	inventory_content.add_child(warehouse_inventory_button)
	ItemInventoryUI.add_controls(func(): return model,set_status,self,inventory_content)
	var back=Button.new()
	back.name="InventoryBack"
	back.text="Back to business"
	back.focus_mode=Control.FOCUS_ALL
	back.pressed.connect(func():
		if not inspector_history.back(self):
			inventory_panel.hide()
			hud_panels.open_business()
	)
	inventory_content.add_child(back)
	inventory_panel.hide()

func supplier_label(supplier: Dictionary) -> String:
	# G-101: what the speed costs, and how often this supplier was late, before the choice instead of after it.
	var index: int=Model.SUPPLIERS.find(supplier)
	var opens: bool=model!=null and model.s.has("supply") and model.minutes_after_opening(int(model.s.minute)+model.supplier_lead(index))==0
	var text: String=L.f("%s supplier · materials when the next shift opens",L.t(str(supplier.name))) if opens else L.f("%s supplier · materials in %s",[L.t(str(supplier.name)),L.duration(int(supplier.lead))])
	var percent: int=int(Model.SupplierPerformance.agreed(model,index).get("percent",supplier.percent))-100 if model!=null else int(supplier.percent)-100
	if percent!=0: text+=" · "+L.f("%d%% dearer" if percent>0 else "%d%% cheaper",absi(percent))
	var seen: Dictionary=Model.SupplierPerformance.observed(model).get(supplier.name,{}) if model!=null else {}
	if int(seen.get("arrived",0))>0: text+=" · "+L.f("late %d of %d",[int(seen.late),int(seen.arrived)])
	return text

func difficulty_label() -> String:
	return L.f("New campaign difficulty: %s",L.t(Model.DIFFICULTIES[next_difficulty]))

func open_people(index: int=-1) -> void: hud_panels.open_people(index)

func refresh_people() -> void: hud_panels.refresh_people()

func talk_to_worker(index: int) -> void: hud_panels.talk_to_worker(index)

## Crew floor markers (ACC-020). Every marker that applies is stacked above the worker, NOTICE nearest
## the head so it is never hidden by another state. Each line has a word and a distinct shape, the
## 30–59% fatigue band included, and the text grows with the large-floor-text setting. The same lines
## are given to the crew avatars as their accessible names (floor_hud.gd).
const MARKER_SHAPES={"NOTICE":"square","STEADY":"circle","TIRED":"triangle","EXHAUSTED":"diamond"}
var crew_marker_cache: Dictionary={}

func floor_text_extra() -> int: return floor_painter.floor_text_extra()

## Station name captions on the floor: zoom-scaled, plus the Larger floor text setting.
func station_name_font_size() -> int: return floor_painter.station_name_font_size()

func crew_marker_font_size() -> int: return floor_painter.crew_marker_font_size()

## Marker lines for one worker, nearest the head first: [{id, text, shape}].
func crew_markers(w: Dictionary) -> Array[Dictionary]: return floor_painter.crew_markers(w)

func crew_marker_text(w: Dictionary) -> String: return floor_painter.crew_marker_text(w)

func open_crew_development(index: int, review: bool) -> void: hud_panels.open_crew_development(index,review)

func open_inventory() -> void: hud_panels.open_inventory()

func open_business() -> void: hud_panels.open_business()

func launch_business(origin_cell: int, sandbox: bool=false) -> void:
	reset_shift(false)
	empty_floor_warned=false
	stations_warned=false
	if sandbox: model.start_sandbox(origin_cell)
	else:
		model.start_business(origin_cell,next_difficulty,true)
		Company.set_company(model.s,next_company,next_sign)
		model.s.business[Model.ShiftProblems.KEY]={"seed":randi() if paced else 2} # each run meets its own problems; a run without a window always the same
	ghost=model.copy_model()
	opening_shift=model.s.duplicate(true)
	floor_camera.fit_site_camera()
	business_panel.hide()
	set_status(EMPTY_FLOOR_PROMPT if model.s.stations.is_empty() else "Your shop is open. Press Run to start the shift, or click a machine to see what it does.")
	refresh()
	if model.s.stations.any(func(station): return station.get("broken",false)): point_at_repair() # the turnaround opens with one down

func open_customer_bids() -> void: hud_panels.open_customer_bids()

func toggle_selected_stop_work() -> void: hud_panels.toggle_selected_stop_work()

func business_action(method: String) -> void:
	if not model.s.has("business"): return
	if method=="next_business_shift": idle_offered_shift=-1
	var previous_shift: int=model.s.business.shift
	var previous_sector: int=model.s.business.sector
	var previous_chapter: String=model.s.business.get("chapters",{}).get("current",{}).get("kind","")
	var were_leaving: bool=model.s.business.get("demand_level","")=="leaving"
	report_action(Callable(model,method))
	if model.s.business.shift!=previous_shift:
		run_started=Time.get_datetime_string_from_system()
		ghost=model.copy_model()
		ghost_taken_at=0
		opening_shift=model.s.duplicate(true)
		selected_station=-1
		set_floor_drawer("",false)
		placement_tool.cancel_tool()
		business_panel.hide()
		save_game(3)
		var known: String=ShiftProblemCard.today(model)
		if not known.is_empty(): set_status(known)
		if not shift_rituals.pending().is_empty(): shift_rituals.show_handover()
		Farewell.show(self,model,int(model.s.business.get("shift_start",0)))
		if model.s.business.sector>previous_sector:
			workshop_audio.play_cue("commission")
			var bench: int=CampaignProgressUI.wiring_bench(model)
			if bench>=0 and model.wired_chapter(int(model.s.business.sector)): centre_floor(model.cell_vec(model.s.stations[bench].cell)) # G-065: closing the brief shows what changed in the hall
			if model.CraneBay.bay(model.s).has_area(): floor_camera.fit_site_camera() # the hall has grown
			set_status(L.f("%s commissioned. The new chapter order is ready to review.",L.t(Model.SECTORS[model.s.business.sector])))
		if model.s.business.sector>previous_sector or model.s.business.get("chapters",{}).get("current",{}).get("kind","")!=previous_chapter or (not were_leaving and model.s.business.get("demand_level","")=="leaving"): CampaignProgressUI.show_brief(self)
		elif shift_rituals.pending().is_empty(): CampaignProgressUI.show_morning(self)
	refresh()
	if model.s.business.shift==previous_shift: return
	if model.s.business.shift==2: set_status((ShiftProblemCard.today(model)+" "+L.f("Looking for something? Press %s and type what you want to do.",OS.get_keycode_string(shell.shortcut("find")))).strip_edges()) # G-225
	point_at_repair()

## A broken machine stays down until somebody presses Repair, so a new shift and the arrival of a spare part open its card.
## At a new shift this comes after refresh(), which announces the goal on the same line.
## `interrupt` false: an open page or tool stays as it is, and only the status line says so.
## `without_part`: also when no spare part is here yet; the card then leads to ordering one.
func point_at_repair(interrupt: bool=true, without_part: bool=false) -> void:
	var parts: int=int(model.s.get("supply",{}).get("spares",0))
	if (parts==0 and not without_part) or model.s.has(Model.Maintenance.KEY): return # a technician has work orders
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if not station.get("broken",false) or int(station.get("service_left",0))>0: continue
		if interrupt or not (moving or build_kind>=0 or placement_tool.site_tool_active() or hud.desk_open()):
			selected_station=index
			set_floor_drawer("machine",false)
			refresh()
		var name: String=L.dynamic(model.station_name(station))
		if parts>0: set_status(L.f("%s has broken down and your spare part is here. Press Repair… on its card.",name))
		elif int(model.s.supply.get("spare_due",0))>0: set_status(L.f("%s has broken down. The spare part on order arrives at minute %d.",[name,int(model.s.supply.spare_due)]))
		else: set_status(L.f("%s has broken down. Press Repair… on its card to order the spare part.",name))
		return

## The first breakdown of a campaign always stops the clock and asks whether later ones should. Before, a new player at 12x
## found out in the evening, when the shift was lost.
func first_breakdown(before: Dictionary) -> bool:
	return model.is_campaign() and not bool(shell.settings.get_value("time","breakdown_asked",false)) and alert_snapshot().faults>int(before.faults)

func ask_about_breakdowns() -> void:
	shell.settings.set_value("time","breakdown_asked",true)
	shell.save_settings()
	if bool(shell.settings.get_value("time","critical",false)): return # chosen already
	var dialog=ConfirmationDialog.new()
	dialog.name="BreakdownQuestion"
	dialog.title=L.t("Your first breakdown")
	dialog.dialog_text=L.t("A machine has broken down and stays stopped until you have it repaired. The clock has stopped so that you can act.\n\nShould the clock stop every time there is a fault or an incident? You can change this in Settings.")
	dialog.dialog_autowrap=true
	dialog.ok_button_text=L.t("Yes, stop the clock")
	dialog.cancel_button_text=L.t("No, let it run")
	add_child(dialog)
	dialog.confirmed.connect(func():
		shell.settings.set_value("time","critical",true)
		shell.save_settings()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(520,230))

## set_status that also returns the text, for tools that report what they did.
func open_sales_pipeline() -> void:
	PipelinePage.open(self,func(): return model,refuse,func(said: String):
		set_status(said)
		refresh())

func set_status_text(text: String) -> String:
	set_status(text)
	return text

func set_status(message: String) -> void:
	status.text=L.dynamic(message)
	if session_panels!=null: session_panels.show_result(status.text)

## Pages, notices and the status line hold finished text, so after a language change nothing written before it stays.
func language_changed() -> void:
	inspector_history.clear()
	hud.close_panels()
	build_catalogue.hide()
	if hud.change_marker!=null: hud.change_marker.hide()
	set_status("")
	refresh()

## A refusal: the reason on the status line with the refusal sound (ACC-970).
func refuse(message: String) -> void:
	message=SmallFloor.said(model,message)
	var advised: String=RefusalAdvice.add(message)
	status.text=L.dynamic(message)+advised.trim_prefix(message)
	if session_panels!=null: session_panels.show_result(status.text)
	workshop_audio.feedback("refuse")

## #69: the answer to one action: its reason when it was refused, else what was done.
func answer(reason: String, done: String) -> void:
	if reason.is_empty(): set_status(done)
	else: refuse(reason)

## Runs a model action that answers with a message; one that changed nothing was refused.
func report_action(action: Callable) -> void:
	var before: int=model.s.hash()
	var message: String=action.call()
	if model.s.hash()==before: refuse(message)
	else:
		set_status(message)
		refresh() # a paused floor would otherwise keep showing the old cash (#1217)

func open_floor_drawer(drawer: String) -> void:
	if keyboard_floor: floor_camera.set_keyboard_floor(false,false)
	inspector_history.clear()
	report_panel.hide()
	set_floor_drawer(drawer)

func open_floor_report(show_entry: Callable) -> void:
	if keyboard_floor: floor_camera.set_keyboard_floor(false,false)
	inspector_history.clear()
	show_entry.call()

func set_floor_drawer(drawer: String, toggle: bool=true) -> void:
	var opened: String=active_drawer
	active_drawer="" if toggle and active_drawer==drawer else drawer
	if not active_drawer.is_empty() and active_drawer!=opened: workshop_audio.feedback("panel")
	for node in orders_drawer: node.visible=active_drawer=="orders"
	for node in station_drawer: node.visible=active_drawer=="machine"
	# #68: a drawer docks like a panel, so opening one closes the open floor panel.
	if not active_drawer.is_empty():
		if hud!=null: hud.close_panels()
		else: people_panel.hide()
	if active_drawer=="orders": refresh_orders()
	hud_panels.refresh_station_details()
	# #324: the HUD hides the notices under an open order book at once, not at the next refresh.
	if hud!=null: hud.sync()
	fit_button_text()
	queue_redraw()

func refresh() -> void:
	if has_node("NothingLeft") and model.shift_ended(): get_node("NothingLeft").queue_free() # an unanswered offer must not cover the report
	L.today=int(model.calendar_snapshot().day)-1
	var named: Array=[model.get_instance_id(),model.s.jobs.size(),model.s.workers.size()]
	if named!=names_kept:
		names_kept=named
		L.keep_typed([str(model.s.get("business",{}).get("company","")),str(model.s.get("workplace",{}).get("name",""))]+(model.s.jobs+model.s.workers).map(func(item): return str(item.name)))
	floor_signals.orders_dirty=true
	floor_painter.next_state_hash_ms=0
	building_show.notice()
	var next_order: int=next_scheduled_order()
	layout_game_menu()
	var advance_at: int=game_menu.get_popup().get_item_index(7) # -1 on a first shift, which Godot reads as the last entry
	if advance_at>=0: game_menu.get_popup().set_item_disabled(advance_at,running or next_order<0)
	var order_clock: int=next_order+Model.OPENING_CLOCK_MINUTE
	name_menu_entry(7,L.t("Advance to next scheduled order") if next_order<0
		else L.f("Advance to next scheduled order (%s)",L.clock_time(order_clock%Model.MINUTES_PER_DAY/60,order_clock%60)))
	cash_outlook_button.visible=model.s.has("finance")
	BusinessDesk.refresh(self)
	for pair in concept_buttons: pair[0].tooltip_text=ConceptIndex.label(pair[1])
	finance_desk_button.visible=finance_surface.available()
	campaign_progress_button.visible=CampaignProgressUI.available(model)
	if campaign_progress_button.visible:
		campaign_progress_button.text=CampaignProgressUI.milestone(model)
		campaign_progress_button.tooltip_text=L.t("Campaign progress and commissioning requirements.")
	var order_alerts: int=model.s.jobs.filter(func(job): return not hud_panels.order_issue(job).is_empty()).size()
	var machine_alerts: int=0
	for index in model.s.stations.size(): machine_alerts+=int(not hud_panels.machine_issue(index).is_empty())
	var crew_alert: int=model.s.workers.filter(func(worker): return model.worker_incident_active(worker)).size()
	var receiving: Dictionary=model.s.get("supply",{}).get("receiving",{})
	receiving_button.visible=not receiving.is_empty() and not build_mode
	var dock: Dictionary=receiving.get("dock",{})
	receiving_button.text=L.t("Receiving")+("  !" if Model.Receiving.ready(dock,model.s.minute) else "")
	report_dialogs.refresh_warehouse_button()
	var shipping: Dictionary=model.s.get("shipping",{})
	shipping_button.visible=not shipping.is_empty() and not build_mode and active_drawer!="orders"
	if shipping_button.visible:
		var blocked_shipments: int=model.s.jobs.filter(func(job): return hud_panels.shipping_needs_attention(job)).size()
		update_attention(shipping_button,"Shipping",blocked_shipments,"Batches are held, waiting for staging space, or past due.","Packing, staging, and carrier pickups.")
	safety_button.visible=model.s.has("safety_incidents") and not build_mode and active_drawer!="machine"
	if safety_button.visible:
		var active: int=model.s.safety_incidents.filter(func(incident): return incident.minute<=model.s.minute and not incident.has("controlled_at")).size()
		update_attention(safety_button,"Safety",active,"Open work stoppages require review.","Safety incidents and verification records.")
	update_attention(orders_toggle,"Orders",order_alerts,"Orders needing attention appear first.","Search and inspect active orders.")
	update_attention(station_toggle,"Machines",machine_alerts,"Machines needing attention appear first.","Inspect machines and their queues.")
	update_attention(crew_toggle,"Crew",crew_alert,"Crew assignments have been interrupted.","Crew, skills, and floor observations.")
	# #68: Business holds the shipping and safety reports now, so its badge counts theirs; the rail's Machines
	# button carries the machine count.
	var business_alerts: int=0
	if not shipping.is_empty(): business_alerts+=model.s.jobs.filter(func(job): return hud_panels.shipping_needs_attention(job)).size()
	if model.s.has("safety_incidents"): business_alerts+=model.s.safety_incidents.filter(func(incident): return incident.minute<=model.s.minute and not incident.has("controlled_at")).size()
	update_attention(optional_toolbar[0],"Business",business_alerts,"Shipping or safety need attention.","Contracts, trust, purchasing and floor reports.")
	if hud!=null: update_attention(hud.rail_button("Machines"),"Machines",machine_alerts,"Machines needing attention appear first.","Inspect machines and their queues.")
	if people_panel==null: hud_panels.make_people_panel()
	hud_panels.refresh_people()
	play_button.text=("%s  [%s]" % [L.t("Pause" if running else "Run"),L.t(OS.get_keycode_string(shell.shortcut("run")))])
	var casual: bool=model.s.get("casual_factory",false)
	if casual and model.open_orders()>0: play_button.text=L.t("Pause" if running else "Resume")
	# #1346: choosing an order is its own button. One order at a time, so it waits while an order is open.
	order_button.disabled=model.open_orders()>0 or session_ended()
	order_button.tooltip_text=L.t("Finish the open order first. You work on one order at a time." if order_button.disabled else "See the orders on offer and pick the next one.")
	if order_button.disabled and order_button.has_focus(): play_button.grab_focus()
	if order_button.visible!=casual:
		order_button.visible=casual
		if hud!=null: layout_floor_toolbar()
	if hud!=null and hud.campaign_button.text!=hud.campaign_caption(): layout_floor_toolbar()
	if hud!=null and simple_prompt.get_meta("simple",false)!=SimpleMode.enabled(self): layout_floor_toolbar() # the first shift of a new player has the simple interface
	if casual and model.open_orders()==0: play_button.tooltip_text=L.t("Pick an order to work on, then start the shift clock.")
	elif running: play_button.tooltip_text=L.t("Pause the shift clock so you can plan while no time passes.")
	else: play_button.tooltip_text=L.t("Start the shift clock so the crew and machines begin working.")
	if session_ended(): # #62: the clock cannot run again, and the button already opens the report
		play_button.text="%s  [%s]" % [L.t("Report"),L.t(OS.get_keycode_string(shell.shortcut("run")))]
		play_button.tooltip_text=L.t("Read the shift report: on-time orders, cash and what to learn.")
	cap_button.text=L.f("WIP limit: %d",model.s.cap)
	cap_button.tooltip_text=L.t("Most batches released to the floor at once. Click to step the limit up.")+"\n"+ConceptIndex.label("wip")
	policy_button.text=L.f("Dispatch: %s",L.t(model.s.policy))
	policy_button.tooltip_text=policy_button.text+"\n"+L.t("Dispatch priority. Click to switch between earliest due date and highest value first.")
	SimpleMode.update_prompt(self)
	var clock: Dictionary=model.calendar_snapshot()
	var completion_label: String=L.t("delivered") if model.s.has("finance") else L.t("shipped")
	metrics.text=L.f("%s %02d:%02d    |    %s cash    |    %d %s   ·   %d open",[L.weekday_short(str(clock.weekday)),clock.hour,clock.minute,L.money(int(model.s.cash)),model.s.completed,completion_label,model.open_orders()])
	if ghost!=null:
		compare.text=L.f("GHOST · SAME %dm    Shipped %d vs %d  •  Late %d vs %d\nPlan vs Ghost  •  Cash %s  •  Travel %d vs %d tiles",[model.s.minute,model.s.completed,ghost.s.completed,model.s.late,ghost.s.late,L.signed_money(int(model.s.cash-ghost.s.cash)),model.s.travel,ghost.s.travel])
	else: compare.text=L.t("GHOST MODE   /   Save a Ghost, change your plan, compare the same shift.")
	if model.s.get("casual_factory",false) and ghost==null:
		compare.text=L.f("Casual Factory · Shift %d · %d total shipped",[model.s.business.shift,model.s.completed])
	var tile_cm: int=model.s.get("site",{}).get("tile_cm",0)
	if tile_cm>0:
		var width_m: float=model.site_width()*tile_cm/100.0
		var height_m: float=model.site_height()*tile_cm/100.0
		compare.text+=L.f("\nFloor %.1f × %.1f m · %.1f m walked",[width_m,height_m,model.s.travel*tile_cm/100.0])
	if model.s.has("business"):
		var b: Dictionary=model.s.business
		name_menu_entry(4,"Friday Rush")
		mission.text=L.f("%s   •   Shift %d   •   Close at %dm\nDeliver at least %d orders on time to earn customer trust.",[L.t(Model.SECTORS[b.sector]),b.shift,model.shift_limit(),model.delivery_target()])
		var chapter=Model.Chapters.brief(model)
		if not chapter.is_empty():
			mission.text=L.f("%s · Shift %d\n%s",[L.t(chapter.title),b.shift,chapter_commitment(chapter)])+"\n"+CampaignProgressUI.trust_line(model)
			if CampaignProgressUI.crisis_line(model)!="": mission.text+="\n"+CampaignProgressUI.crisis_line(model)
			var known: String=ShiftProblemCard.today(model)
			if not known.is_empty(): mission.text+="\n"+known
		if model.is_sandbox():
			mission.text=L.f("Practice sandbox   •   Shift %d\nThe shift closes when all orders are delivered.",b.shift)
		# #311: a workshop case names its own workplace.
		var workplace: Dictionary=model.s.get("workplace",{})
		business_text.text=L.f("%s  /  SHIFT %d\nNext contract: %s   •   Dispatch lead: %s\nExpansion: %s\n%s",[L.t(workplace.name) if workplace.has("name") else L.t(Model.SECTORS[b.sector]),b.shift,L.t(b.contract),L.t("Owner") if b.lead<0 else model.s.workers[b.lead].name,L.f("%d qualifying shifts left",b.project) if b.project>0 else L.t("No active project"),L.t("Sam: custom fit failures cluster on the most complex setup." if b.defects>0 else "A dispatch lead stays available until other qualified workers are assigned.")])
		if not chapter.is_empty():
			business_text.text+="\n\n"+chapter_brief_text(chapter)+"\n"
		business_text.text+="\n"+L.dynamic(model.quality_status())
		var expansion_review: String=model.expansion_review_summary()
		if not expansion_review.is_empty(): business_text.text+="\n"+L.dynamic(expansion_review)
		if b.has("difficulty") and not model.is_sandbox() and not model.is_workplace():
			business_text.text+=L.f("\n%s difficulty · %s bridge balance",[L.t(Model.DIFFICULTIES[b.difficulty]),L.money(int(b.get("bridge_due",0)))])
		if b.project>0:
			var readiness: String=model.commissioning_summary()
			if not readiness.is_empty(): business_text.text+="\n"+L.t("Commissioning readiness")+"\n"+L.dynamic(readiness)
		var terms: String=model.customer_terms_label()
		if not terms.is_empty(): business_text.text+="\n"+L.f("Next payment terms: %s",[L.dynamic(terms)])
		if b.lead>=0:
			business_text.text+="\n"+L.f("Lead authority: %s",[L.t("Quality holds after two fit failures" if b.get("lead_authority",false) else "Owner controls quality holds")])
			business_text.text+=L.f("\nLead purchasing: %s spent of %s this shift",[L.money(int(b.get("lead_spend",0))),L.money(Model.ShiftIntent.cap(model,int(b.get("purchase_limit",0))))])
			var backup: int=b.get("purchasing_backup",-1)
			business_text.text+=L.f(" · Backup: %s",[model.s.workers[backup].name if backup>=0 else L.t("None")])
		if b.has("lead_decision"): business_text.text+="\n"+L.dynamic(b.lead_decision)
	elif model.s.get("friday",false):
		name_menu_entry(4,"First Shift")
		mission.text=L.f("FRIDAY RUSH   •   Close at %dm   •   Rush due at %dm\nTargets: rush on time, %d on-time shipments, %s closing cash.",[Model.RUSH_CLOSE,Model.RUSH_DUE,Model.FRIDAY_ON_TIME_TARGET,L.money(int(Model.FRIDAY_CASH_TARGET))])
	else:
		name_menu_entry(4,"Friday Rush")
		mission.text=L.t("Receive > Cut > Assemble > Inspect > Ship")
	if model.is_workplace():
		var customer_orders: int=model.s.jobs.filter(func(job): return not job.has("component_for")).size()
		mission.text=L.f("%s · Shift %d\n%d customer order" if customer_orders==1 else "%s · Shift %d\n%d customer orders",[L.t(model.s.workplace.name),model.s.business.shift,customer_orders])
		var place: String=PlayerCampaignUi.place(model)+ChangeRuleUi.note(model) # a shift has at most one of them
		if not place.is_empty(): mission.text=place+"\n"+mission.text
	var rush_case: bool=report_dialogs.is_rush_workshop()
	var promise: int=Investigation.pinned_promise(self)
	rush_promise_button.visible=promise>=0 and not build_mode and active_drawer!="orders" and (hud==null or not hud.desk_open())
	if promise>=0:
		rush_promise_button.text=Investigation.promise_label(self,promise)
		UiTheme.set_accessible(rush_promise_button,rush_promise_button.text,L.t("Open the pinned customer order."))
	var open_alerts: int=Investigation.alerts(self).size()
	alerts_button.visible=not build_mode and (hud==null or not hud.desk_open())
	update_attention(alerts_button,"Alerts",open_alerts,"Stoppages and risks: open one to see its cause, affected work and response.",Investigation.no_alerts(model))
	if rush_case:
		var commitment: Dictionary=model.s.jobs[0]
		mission.text=L.f("RUSH CONTROL MODULE · %s · Due %dm · %s\n%s",[L.money(int(commitment.price)),commitment.due,FirstHourWords.status(self,commitment),L.dynamic(model.reason(commitment))])
	if not model.s.has("business"):
		business_text.text=L.t("NO BUSINESS OPEN\nStart one from the title screen: Play, then Campaign.")
	if active_drawer=="orders": refresh_orders()
	hud_panels.refresh_station_details()
	decision_film.note(model,opening_shift)
	alert_inbox.update()
	decision_film.look(model,alert_inbox.visible_now())
	event_label.text=L.dynamic("\n".join(model.s.events.slice(0,3)))
	if hud!=null: hud.sync()
	fit_button_text()
	queue_redraw()

## #1004: the campaign chapter brief in the player's language, composed from its parts.
func chapter_commitment(chapter: Dictionary) -> String:
	return L.dynamic(chapter.commitment)  # translated by its composed-message pattern (an event template after #1108)

func chapter_brief_text(chapter: Dictionary) -> String:
	var description: String=L.t(chapter.intro)+" "+L.t(chapter.plan)
	if not chapter.extra.is_empty(): description+=" "+L.dynamic(chapter.extra)
	var mastery: String=L.f("Also deliver %s by shift minute %d.",[L.job(chapter.mastery_name),chapter.mastery_minute])
	if chapter.cash_target>=0: mastery+=" "+L.f("Close with at least %s cash.",[L.money(chapter.cash_target)])
	elif not chapter.mastery_condition.is_empty(): mastery+=" "+L.t(chapter.mastery_condition)
	return "%s\n%s\n%s\n%s\n%s" % [L.t(chapter.title),L.t(chapter.bridge),description,chapter_commitment(chapter),L.f("Optional mastery · %s",[mastery])]

func refresh_orders() -> void:
	var query=order_filter.text.strip_edges().to_lower()
	var orders: Array=model.s.jobs.filter(func(job):
		if job.finished>=0 and job.finished<=model.shift_start(): return false
		return query.is_empty() or ("%02d %s %s %s" % [job.id+1,job.name+" "+L.job(job.name),job.status,hud_panels.order_issue(job)]).to_lower().contains(query)
	)
	orders.sort_custom(func(a,b):
		var a_flag: bool=not hud_panels.order_issue(a).is_empty()
		var b_flag: bool=not hud_panels.order_issue(b).is_empty()
		return a_flag if a_flag!=b_flag else a.id<b.id
	)
	while order_box.get_child_count()<orders.size():
		var b=Button.new()
		b.focus_mode=Control.FOCUS_ALL
		b.custom_minimum_size=Vector2(228,53)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		hud.fit_order_row(b)
		b.add_theme_stylebox_override("normal",box_style(Color("1a3036")))
		b.add_theme_stylebox_override("focus",box_style(Color.TRANSPARENT,GOLD))
		b.pressed.connect(func():
			inspector_history.clear()
			inspector_history.push(self,Callable(),b)
			report_dialogs.inspect_order(b.get_meta("order"))
		)
		order_box.add_child(b)
	for i in order_box.get_child_count():
		var b=order_box.get_child(i)
		b.visible=i<orders.size()
		if not b.visible: continue
		var j: Dictionary=orders[i]
		b.set_meta("order",j.id)
		var due_in_shift: int=j.due-model.shift_start()
		var due_label: String=L.t("overdue from prior shift") if due_in_shift<0 else L.f("due %dm",due_in_shift)
		var issue: String=hud_panels.order_issue(j)
		var state: String="! "+issue if not issue.is_empty() else ("ON TIME" if j.status=="Delivered" and j.finished<=j.due else j.status)
		state="! "+L.t(issue) if not issue.is_empty() else L.t(state)
		b.text="%02d  %s\n%s · %s" % [j.id+1,L.t(j.name),state,due_label]
		b.add_theme_color_override("font_color",TEAL if j.status=="Delivered" else (GOLD if not issue.is_empty() else INK))
		b.tooltip_text=model.reason(j)

func update_attention(button: Button, title: String, count: int, reason: String, help: String) -> void:
	button.set_meta("attention",[title,count,reason if count>0 else help])
	button.text=L.t(title)
	button.tooltip_text=L.t(reason if count>0 else help)
	if "accessibility_name" in button: button.set("accessibility_name",L.f("%s, %d need attention",[L.t(title),count]) if count>0 else L.t(title))
	for state in ["font_color","font_hover_color","font_focus_color"]:
		button.add_theme_color_override(state,GOLD if count>0 else INK)
	hud_panels.set_alert_badge(button,count)

## Attention badge (ACC-032): a separate "!N" chip inside the right edge of a toolbar button. The
## button's content margin reserves the badge's width, so an ellipsised title can never run under it,
## and the alert is a glyph, a count and an outlined shape, not colour alone.
const ATTENTION_STYLES=["normal","hover","pressed","hover_pressed","disabled","focus"]
const BADGE_INSET=5.0

func alert_badge(button: Button) -> Label: return hud_panels.alert_badge(button)

func place_alert_badges() -> void: hud_panels.place_alert_badges()

## Static toolbar and report buttons made by button_at() keep their English source in metadata and
## show it through localization.gd (ACC-030); the floor HUD calls this on every sync.
func localise_toolbar() -> void:
	if build_mode and build_kind<0 and not moving and not placement_tool.site_tool_active() and pending_paste.is_empty() and not placement_tool.selecting_region: build_hint.text=placement_tool.choose_machine_hint()
	for entry in money_labels:
		entry[0].text=entry[1].call()
		if entry.size()>2: entry[0].tooltip_text=entry[2].call()
	if difficulty_button!=null: difficulty_button.text=difficulty_label()
	if supplier_picker!=null:
		for index in mini(supplier_picker.item_count,Model.SUPPLIERS.size()): supplier_picker.set_item_text(index,supplier_label(Model.SUPPLIERS[index]))
	for button in optional_toolbar+[priorities_button,clearance_button,release_rule_button]:
		if button.has_meta("source_text"):
			button.text=L.t(button.get_meta("source_text"))
			button.tooltip_text=tool_tip(button.get_meta("source_text"))
	# Machine drawer buttons keep their dynamic captions; their tooltips follow locale and remapped keys.
	for node in station_drawer:
		if node is Button and node.has_meta("source_text") and node not in [upgrade_button,station_service_button,production_button]:
			node.tooltip_text=tool_tip(node.get_meta("source_text"))
	game_menu.text=L.t("Menu")
	game_menu.tooltip_text=L.t("Save, load, restart, field guide and view options")
	# The later Game menu entries carry localised captions and tooltips.
	var menu: PopupMenu=game_menu.get_popup()
	for id in GAME_MENU_TIPS:
		var index: int=menu.get_item_index(id)
		if index<0: continue
		if not menu.has_meta("source_%d" % id): menu.set_meta("source_%d" % id,menu.get_item_text(index))
		menu.set_item_text(index,L.t(menu.get_meta("source_%d" % id)))
		menu.set_item_tooltip(index,L.t(GAME_MENU_TIPS[id]))
	finance_desk_button.text=L.t("Finance desk")
	finance_desk_button.tooltip_text=L.t(GAME_MENU_TIPS[14])
	var tools: PopupMenu=floor_tools.get_popup()
	for index in mini(tools.item_count,optional_toolbar.size()): tools.set_item_text(index,optional_toolbar[index].text)
	receiving_button.tooltip_text=L.t("Check incoming loads, counts and inspection holds.")
	floor_camera.show_legend()

func order_issue(job: Dictionary) -> String: return hud_panels.order_issue(job)

func machine_issue(index: int) -> String: return hud_panels.machine_issue(index)

func show_machine_overview() -> void: hud_panels.show_machine_overview()

func focus_station(index: int) -> void: hud_panels.focus_station(index)

func centre_floor(cell: Vector2i, target: Vector2=Vector2(720,490)) -> void: floor_camera.centre_floor(cell,target)

func refresh_station_details() -> void: hud_panels.refresh_station_details()

func open_shift_priorities() -> void: hud_panels.open_shift_priorities()

func shift_priorities() -> Array[Dictionary]: return hud_panels.shift_priorities()

func clear_report_links() -> void: report_dialogs.clear_report_links()

func report_link(label: String, action: Callable) -> Button: return report_dialogs.report_link(label,action)

func report_navigation_link(label: String, reopen: Callable, action: Callable) -> void: report_dialogs.report_navigation_link(label,reopen,action)

## Investigation path (ACC-120 to ACC-124). The alert board lists every stoppage and risk; each row
## opens the shared inspector card, so a warning reaches its cause, affected work and a response in
## two selections. Cards render into the report panel, so Back restores context through inspector_history.
func open_alert_board() -> void: report_dialogs.open_alert_board()

func investigate(entity: String, index: int) -> void: report_dialogs.investigate(entity,index)

func back_caption() -> String: return report_dialogs.back_caption()

func open_detail_report() -> void: report_dialogs.open_detail_report()

func inspect_order(id: int, queue_kind: int=-1): return report_dialogs.inspect_order(id,queue_kind)

func confirm_customer_return(id: int, queue_kind: int): return report_dialogs.confirm_customer_return(id,queue_kind)

func confirm_batch_remake(id: int, queue_kind: int) -> void: report_dialogs.confirm_batch_remake(id,queue_kind)

func show_receiving() -> void: report_dialogs.show_receiving()

func show_shipping(order: int=-1) -> void: report_dialogs.show_shipping(order)

func confirm_extra_collection(order: int, quote: Dictionary) -> void: report_dialogs.confirm_extra_collection(order,quote)

func show_safety_incidents(station_filter: int=-1) -> void: report_dialogs.show_safety_incidents(station_filter)

func close_work_dialog(dialog: ConfirmationDialog, opener: Control) -> void: report_dialogs.close_work_dialog(dialog,opener)

func add_dialog_quantity(body: VBoxContainer, item_name: String, field: SpinBox) -> void: report_dialogs.add_dialog_quantity(body,item_name,field)

func inspect_material_lot(id: int, order_id: int, queue_kind: int, return_action: Callable=Callable()): return report_dialogs.inspect_material_lot(id,order_id,queue_kind,return_action)

func set_build_mode(enabled: bool) -> void: placement_tool.set_build_mode(enabled)

func handle_game_menu(id: int) -> void:
	if shell.guiding() and id in shell.GUIDE_BLOCKED_MENU: return
	match id:
		0: open_save_panel(true)
		1: open_save_panel(false)
		2: confirm_restart()
		3: toggle_field_guide()
		4: switch_scenario()
		5: floor_camera.toggle_motion()
		6: floor_camera.toggle_grid_contrast()
		7: advance_to_scheduled_order()
		8: inventory_surface.open_ledger()
		9: inventory_surface.open_dock()
		10: inventory_surface.open_rules()
		11: inventory_surface.open_flow()
		12: freight_surface.open_desk()
		13: ghost_evidence.open_evidence()
		14: finance_surface.open_desk()
		15: people_surface.open_desk()
		16: operations_desk.open_desk()
		17: report_dialogs.show_report()
		18: SimpleMode.toggle(self)
		19: ActionSearch.open(self)
		100: confirm_session_change("Return to the main menu?",shell.open_title)

func next_scheduled_order() -> int:
	if model.open_orders()>model.s.jobs.filter(func(job): return job.status=="Scheduled").size(): return -1
	for event in model.s.get("timeline",[]):
		if event.kind=="rush_order" and event.minute>model.s.minute: return event.minute
	return -1

func advance_to_scheduled_order() -> void:
	var target:=next_scheduled_order()
	if running or target<0: return
	toggle_run()
	if running: advance_until=target

var advance_works: int=-1 # the room whose works are waited for
const WORKS_NOTE="The building work is ready."

## #1943: nobody has to watch building work: the clock runs on to its last minute, and stops for whatever it always stops for.
func run_on_to_works(minute: int, uid: int) -> void:
	if not running: toggle_run()
	if not running: return
	advance_until=minute
	advance_note=WORKS_NOTE
	advance_works=uid

## The building works that were cancelled and not told yet: each is said once, at the first minute somebody can hear it (#1943).
func cancelled_works() -> PackedStringArray:
	var entries: Array=model.get_meta("works_cancelled",[])
	model.set_meta("works_cancelled",[])
	return PackedStringArray(entries.map(func(entry): return L.dynamic(entry[1])))

## HF-18: hands the floor to the appointed leads until 08:00, at the fastest clock.
func run_night() -> void:
	var refusal: String=model.start_night()
	if not refusal.is_empty():
		refuse(refusal)
		return
	business_panel.hide()
	report_panel.hide()
	running=false
	toggle_run()
	if running: advance_until=int(model.s.business.night.until)

const EMPTY_FLOOR_PROMPT="Your floor is empty. Choose Build and place a cutting station before you press Run."

var empty_floor_warned:=false
var stations_warned:=false

## The kinds of machine that open orders still need and the floor does not have (#1223: a newcomer who placed only a cutter ran a shift that could not finish an order).
func missing_stations() -> Array[String]:
	return report_dialogs.Insights.missing_stations(model,model.s.jobs)

func toggle_run() -> void:
	advance_until=-1
	advance_note=ORDER_NOTE
	if not running and shell.holds_clock():
		refuse("Move Assembly first, then press Run. To play without the lesson, press Close tutorial.")
		return
	# An empty campaign floor runs a whole shift with nothing to do: send the player to Build once, then honour a second Run.
	if not running and not empty_floor_warned and model.is_campaign() and model.s.stations.is_empty() and not session_ended():
		empty_floor_warned=true
		refuse(EMPTY_FLOOR_PROMPT+" Press Run again to run it empty anyway.")
		open_build_catalogue()
		return
	if not running and not stations_warned and model.is_campaign() and not model.s.stations.is_empty() and not session_ended():
		var missing: Array[String]=missing_stations()
		if not missing.is_empty():
			stations_warned=true
			set_build_mode(true)
			refuse(L.f("Orders also need: %s. Place each one before you press Run, or press Run again to go on without.",[", ".join(missing)]))
			return
	if not running and SmallFloor.on(model) and not SmallFloor.missing(model).is_empty():
		set_build_mode(true)
		refuse(SmallFloor.prompt(self))
		return
	if not running and Model.IndustryCampaign.undecided(model): # G-165
		casual_mode.ask_district()
		return
	if not running and model.s.get("casual_factory",false) and model.open_orders()==0 and not session_ended():
		casual_mode.open_casual_orders()
		return
	placement_tool.paused_clock=false # Run starts the clock itself
	if build_mode: placement_tool.set_build_mode(false)
	product_panel.hide()
	experiment_panel.hide()
	inventory_panel.hide()
	if session_ended():
		report_dialogs.show_report()
		return
	running=not running
	if running: clear_pause_notice()
	if not running: save_game(3)
	if running and warehouse_report_open:
		report_panel.hide()
		warehouse_report_open=false
	if running: placement_tool.cancel_tool()
	refresh()

## #429: a new or loaded session never inherits the last one's speed.
func reset_time_controls() -> void:
	clear_pause_notice()
	reset_speed()
	decision_seen=model.s.get("minute",0)>0

func reset_speed() -> void:
	speed=1
	speed_picker.select(speed_picker.get_item_index(1))

func show_pause_notice(message: String) -> void:
	set_status(message)
	pause_notice=status.text
	stopped_itself_ms=Time.get_ticks_msec()

const RUN_GUARD_MS=500
var stopped_itself_ms: int=-RUN_GUARD_MS

## Run by hand. A press meant to stop the clock can land just after it stopped by itself, and must not start it again.
func press_run() -> void:
	if running or Time.get_ticks_msec()-stopped_itself_ms>=RUN_GUARD_MS: toggle_run()

func clear_pause_notice() -> void:
	if not pause_notice.is_empty() and status.text==pause_notice: status.text=""
	pause_notice=""

var out_of_money_shift: int=-1
var starved_shift: int=-1
var idle_offered_shift: int=-1

## G-102: the material no order can start without, when nothing is being made and none is on its way; "" otherwise.
func starved_of() -> String:
	if not model.is_campaign() or not model.s.has("supply") or model.shift_ended(): return ""
	var open: Array=model.live_jobs().filter(func(job): return not job.has("component_for") and not Model.OrderStatus.is_finished(job) and job.status!="Scheduled")
	if open.is_empty(): return ""
	var lacking: String=""
	for job in open:
		if job.status!="Backlog" or model.ClaimWalk.hides(model,job): return ""
		var short: String=model.material_shortage(job)
		if short.is_empty() or model.s.supply.incoming.any(func(delivery): return Model.MATERIALS[int(delivery.kind)]==short): return ""
		lacking=short
	return lacking

## G-107: with every order shipped, the rest of the shift can be run through. The clock goes on while the question stands.
func offer_the_end() -> void:
	if not model.is_campaign() or idle_offered_shift==int(model.s.business.shift) or model.s.completed==0 or model.open_orders()>0 or model.shift_limit()-int(model.s.minute)<15: return
	idle_offered_shift=int(model.s.business.shift)
	var dialog=ConfirmationDialog.new()
	dialog.name="NothingLeft"
	dialog.title=L.t("Every order has shipped")
	dialog.dialog_text=L.f("%s of this shift are left and no order is open. You can run through to the end now, or use the time to train, service or rebuild.",L.duration(model.shift_limit()-int(model.s.minute)))
	dialog.dialog_autowrap=true
	dialog.ok_button_text=L.t("Run to the end")
	dialog.cancel_button_text=L.t("Stay on the floor")
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		if model.shift_ended(): return
		if not running: toggle_run()
		speed=int(speed_picker.get_item_id(speed_picker.item_count-1))
		speed_picker.select(speed_picker.item_count-1))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(520,220))

## Why the clock should stop after this tick, or "". Cheap reads only: it runs every tick.
func pause_reason(before: Dictionary) -> String:
	var now: Dictionary=alert_snapshot()
	if model.is_campaign() and float(before.cash)>=0 and now.cash<0 and out_of_money_shift!=int(model.s.business.shift):
		out_of_money_shift=int(model.s.business.shift) # once a shift: small payments can carry the balance over zero and back
		return L.t("Paused: you have no money left. Look for payments due today, buy nothing, and finish above zero: a shift that ends below zero needs a loan, and on Hard it ends the business.")
	if Model.ShiftPreparation.signal_now(model): return L.t("Paused: the stop signal that you agreed is here.") # #1720
	var elsewhere: String=Model.ShiftPreparation.signal_elsewhere(model)
	if elsewhere!="": return L.f("Paused: the stop signal that you agreed at %s is here. Switch to that site under Sites to stop the plan.",[L.dynamic(elsewhere)])
	if now.gone>int(before.gone): return L.t("Paused: somebody has left the company.")
	if model.is_campaign() and int(model.s.minute)%5==0 and starved_shift!=int(model.s.business.shift):
		var lacking: String=starved_of()
		if lacking!="":
			starved_shift=int(model.s.business.shift)
			return L.f("Paused: no order can start without %s, and none is on its way. Order it at the stock terminal.",L.t(lacking))
	var changed: Array=[]
	if now.faults>int(before.faults) or now.incidents>int(before.incidents): changed.append("critical")
	if now.holds.any(func(id): return id not in before.holds): changed.append("holds")
	if now.late>int(before.late): changed.append("deadlines")
	if now.orders>int(before.orders): changed.append("commitments")
	for kind in changed:
		# A skip is for waiting with no decision in it: a hazard or a missed deadline always ends it.
		var skipped_over: bool=advance_until>=0 and kind!="commitments"
		# G-109: a stop the player has switched off stays off; one never touched happens the first time (#429).
		var setting: String="critical" if kind=="holds" else kind
		var chosen: bool=shell.settings.has_section_key("time",setting)
		var first_time: bool=not decision_seen or (kind=="critical" and first_breakdown(before))
		if skipped_over or (bool(shell.settings.get_value("time",setting,false)) if chosen else first_time):
			decision_seen=true
			var more: Array=[report_dialogs.Insights.arrived_late(model) if kind=="deadlines" else "",overdue_reason(before,now)].filter(func(part): return part!="")
			return PAUSE_MESSAGES[kind] if more.is_empty() else L.t(PAUSE_MESSAGES[kind])+" "+" ".join(more)
	return overdue_reason(before,now)

## Owner decision on #429: only by choice, and then once, in the minute after an order's promise. An order that
## arrives with its promise already past does not stop the clock. In a challenge, a player who has not chosen gets one
## stop, at the first missed promise (G-055): six can fail within seconds at 4x.
func overdue_reason(before: Dictionary, now: Dictionary) -> String:
	if shell.settings.has_section_key("time","overdue"):
		if not bool(shell.settings.get_value("time","overdue",false)): return ""
	elif not model.is_workplace() or model.s.jobs.any(func(job): return not job.has("component_for") and job.status not in ["Scheduled","Consumed"] and (int(job.finished)>int(job.due) if job.status=="Delivered" else int(job.due)<int(before.minute))): return ""
	var orders: PackedStringArray=[]
	for job in model.live_jobs():
		if int(job.due)<int(before.minute) or int(job.due)>=int(now.minute): continue
		if job.has("component_for") or job.status in ["Delivered","Scheduled","Consumed"]: continue
		orders.append("%02d" % (int(job.id)+1))
	if orders.is_empty(): return ""
	if orders.size()==1: return L.f("Paused: order %02d is past its promised time and has not been delivered.",int(orders[0]))
	return L.f("Paused: orders %s are past their promised time and have not been delivered.",", ".join(orders))

func set_speed(value: int) -> void:
	speed=value
	set_status(L.f("Speed %d×. This changes how fast you watch, not how well the shop works.",speed))

## #430: a recorded baseline is replaced only after the player agrees; the first capture needs no question.
func fork_baseline(confirmed: bool=false) -> void:
	if ghost!=null and ghost.s.minute>0 and not confirmed:
		shell.confirm_discard(L.f("Replace the Ghost from minute %d with one from minute %d?",[ghost.s.minute,model.s.minute]),fork_baseline.bind(true))
		return
	experiment_result={}
	ghost=model.copy_model()
	ghost_taken_at=model.s.minute
	set_status(L.f("Ghost saved at %dm. Change your factory; the Ghost keeps its original layout and rules.",model.s.minute))
	refresh()

func begin_build(kind: int) -> void: placement_tool.begin_build(kind)

func dismantle_selected() -> void: placement_tool.dismantle_selected()

func begin_move() -> void: placement_tool.begin_move()

func cancel_tool() -> void: placement_tool.cancel_by_player()

func update_placement() -> void: placement_tool.update_placement()

func toggle_walk() -> void:
	walking=not walking
	placement_tool.cancel_tool()
	set_status("Walk mode: click a reachable floor tile. In walk mode you watch the floor and cannot give orders." if walking else "Management mode: select a station or inspect an order.")

func switch_scenario() -> void:
	var friday: bool=not model.s.get("friday",false)
	if model.s.minute==0 and ghost==null and not model.s.has("business") and model.layout_history.is_empty():
		reset_shift(friday)
		return
	var dialog=ConfirmationDialog.new()
	dialog.title=L.t("Switch scenario")
	dialog.dialog_text="Switch scenario and replace the current unsaved shift?"
	add_child(dialog)
	dialog.confirmed.connect(func(): reset_shift(friday); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

## The shift as it was last written to a slot by the player, so that leaving right after saving asks nothing (G-012).
var saved_state: int=0

## True when leaving this session now would lose something the player did.
func has_unsaved_progress() -> bool:
	if model.s.hash()==saved_state: return false
	if not opening_shift.is_empty(): return model.s!=opening_shift
	return model.s.minute>0 or not model.layout_history.is_empty()

func confirm_session_change(question: String, action: Callable) -> void:
	if has_unsaved_progress(): shell.confirm_discard(L.t(question),action)
	else: action.call()

## A finished shift has its report and autosave, so only an unfinished shift asks first.
func confirm_restart() -> void:
	if session_ended(): restart()
	else: confirm_session_change("Restart from the beginning of this shift?",restart)

func restart() -> void:
	if WeeklyUi.scored(self):
		refuse("This is your one scored attempt of the week, so it cannot start over. Practice comes after it.")
		return
	if session_ended(): shell.keep_attempt(model) # PX-010
	if model.s.has("replay_objective") and not opening_shift.is_empty(): # a save can lose its opening; never load {}
		report_dialogs.ReplayQuestion.start(self,model.s.replay_objective.variant)
		return
	# The First Shift lesson has no business but does have an opening to return to (#431).
	if model.s.has("business") or not opening_shift.is_empty():
		if opening_shift.is_empty():
			refuse("This save has no shift opening snapshot. Load an earlier save or start a new session.")
			return
		var snapshot=opening_shift.duplicate(true)
		reset_shift(false)
		model.s=snapshot
		opening_shift=snapshot.duplicate(true)
		ghost=null if model.s.get("casual_factory",false) else model.copy_model()
		floor_camera.fit_site_camera()
		set_status("Shift restarted from its opening state.")
		refresh()
	else:
		reset_shift(model.s.get("friday",false))

func reset_shift(friday: bool) -> void:
	run_started=Time.get_datetime_string_from_system()
	advance_until=-1
	tracked_order=-1
	inspected_order=-1
	opening_shift={}
	set_floor_drawer("",false)
	placement_tool.set_build_mode(false,false)
	product_panel.hide()
	people_panel.hide()
	experiment_panel.hide()
	experiment_result={}
	experiment_ui.earlier.clear()
	model=Model.new()
	ghost=null
	ghost_taken_at=0
	running=false
	accumulator=0
	reset_time_controls()
	if supplier_picker!=null: supplier_picker.select(0) # T-096: a choice from the last shift would be made already in this one
	selected_station=-1
	selected_item=-1
	selected_worker=-1
	owner_pos=Vector2(4,7)
	owner_path=[]
	placement_tool.cancel_tool()
	report_panel.hide()
	business_panel.hide()
	inventory_panel.hide()
	if friday:
		model.start_friday()
		ghost=model.copy_model()
		set_status("Friday Rush is paused at 08:24. The Ghost is saved. Expect the rush order at 08:42.")
	else:
		set_status("A new shift: eight orders, four people and three machines.")
	refresh()

func is_rush_workshop() -> bool: return report_dialogs.is_rush_workshop()

func rush_result(order: Dictionary) -> String: return report_dialogs.rush_result(order)

func append_campaign_cash_recovery(lines: Array[String], recovery: String) -> void: report_dialogs.append_campaign_cash_recovery(lines,recovery)

func show_report() -> void: report_dialogs.show_report()

## #80: the two steps of a report page, handed to panels that do not know the main scene.
func begin_report_page(title: String) -> void:
	report_dialogs.clear_report_links()
	session_panels.set_report_style(title)

func show_report_page(text: String) -> void:
	report_text.text=text
	report_dialogs.open_detail_report()

# Methods, not lambdas: the viewport outlives this node, and a bound method disconnects when it is freed.
func report_focus_changed(control: Control) -> void:
	if report_panel.visible and report_scroll.is_ancestor_of(control) and not get_tree().process_frame.is_connected(scroll_to_report_focus):
		get_tree().process_frame.connect(scroll_to_report_focus,CONNECT_ONE_SHOT)

func scroll_to_report_focus() -> void:
	var control: Control=get_viewport().gui_get_focus_owner()
	if control!=null and report_scroll.is_ancestor_of(control): report_scroll.ensure_control_visible(control)

func toggle_field_guide() -> void:
	if help_panel.visible:
		help_panel.hide()
		return
	running=false
	report_panel.hide()
	inventory_panel.hide()
	business_panel.hide()
	experiment_panel.hide()
	help_panel.show()
	help_panel.find_child("GlossarySearch",true,false).grab_focus.call_deferred()
	refresh()

func open_trial_setups(write: bool) -> void: experiment_ui.open_trial_setups(write)

func open_experiment() -> void: experiment_ui.open_experiment()

func run_tooling_trial(index: int) -> void: experiment_ui.run_tooling_trial(index)

func run_experiment(source_plan=null, source_baseline=null, replay: Dictionary={}, finished: Callable=Callable()): return await experiment_ui.run_experiment(source_plan,source_baseline,replay,finished)

func make_save_panel() -> void:
	save_panel=PanelContainer.new()
	save_panel.position=Vector2(460,305)
	save_panel.custom_minimum_size=Vector2(520,195)
	save_panel.add_theme_stylebox_override("panel",box_style(PANEL_DARK,TEAL))
	ui.add_child(save_panel)
	var content=VBoxContainer.new()
	save_panel.add_child(content)
	save_title=Label.new()
	save_title.name="SaveTitle"
	save_title.theme_type_variation="RibbonLabel"
	content.add_child(save_title)
	save_selector=OptionButton.new()
	save_selector.item_selected.connect(func(_index): update_save_name())
	content.add_child(save_selector)
	save_name=LineEdit.new()
	save_name.placeholder_text="Optional save name"
	save_name.max_length=48
	content.add_child(save_name)
	save_action=Button.new()
	save_action.pressed.connect(confirm_save_action)
	content.add_child(save_action)
	var portable=VBoxContainer.new()
	content.add_child(portable)
	for label in ["Export portable save…","Import portable save…"]:
		var button=Button.new()
		button.text=label
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(export_portable_save if label.begins_with("Export") else import_portable_save)
		portable.add_child(button)
	var close=Button.new()
	close.name="SaveBack"
	close.text="Back to floor"
	close.pressed.connect(func(): save_panel.hide())
	content.add_child(close)
	save_panel.hide()

func open_save_panel(for_save: bool) -> void:
	running=false
	saving_slot=for_save
	save_selector.clear()
	for slot in range(3 if for_save else 4):
		var data=read_slot(slot)
		var label=slot_label(slot,data.get("name",""))
		if not Company.name_of(data.get("current",{})).is_empty(): label+=" · "+Company.name_of(data.current)
		label+=" · "+L.t("Empty") if data.is_empty() else " · %dm" % int(data.current.minute)
		save_selector.add_item(label)
	var empty: Array=range(3).filter(func(slot): return for_save and read_slot(slot).is_empty())
	save_selector.select(0 if empty.is_empty() else empty[0]) # G-011: saving offers a free place before it offers to replace
	update_save_name()
	save_panel.show()
	refresh()
	# #42: Save and Load show different controls, and switching while open raises no visibility change.
	session_panels.loop_focus(save_panel,false)
	# PX-081: keyboard focus moves into the save panel so Tab and Enter reach its controls.
	save_selector.grab_focus.call_deferred()

func slot_label(slot: int, item_name: String) -> String:
	if slot==3: return L.t("Autosave")
	return L.f("Slot %d",[slot+1]) if item_name.is_empty() else L.f("Slot %d · %s",[slot+1,item_name])

func update_save_name() -> void:
	var data=read_slot(save_selector.selected)
	save_name.text=data.get("name","")
	save_name.visible=saving_slot
	save_title.text=L.t("Save game" if saving_slot else "Load game")
	save_action.text=("Save selected slot" if data.is_empty() else "Replace selected save") if saving_slot else "Load selected slot"

func confirm_save_action() -> void:
	var slot=save_selector.selected
	var existing=read_slot(slot)
	if not existing.is_empty():
		var item_name=save_name.text.strip_edges()
		var write=saving_slot
		var dialog=ConfirmationDialog.new()
		dialog.title=L.t("Save game" if write else "Load game")
		dialog.dialog_text=L.f("Replace this save?\n%s",[save_selector.get_item_text(slot)]) if write else "Load this save and replace the current unsaved shift?"
		add_child(dialog)
		dialog.confirmed.connect(func():
			if write: save_game(slot,item_name)
			else: load_game(slot)
			save_panel.hide()
			dialog.queue_free()
		)
		dialog.canceled.connect(dialog.queue_free)
		dialog.close_requested.connect(dialog.queue_free)
		dialog.popup_centered()
		return
	if saving_slot: save_game(slot,save_name.text.strip_edges())
	else: load_game(slot)
	save_panel.hide()

func slot_paths(slot: int) -> Array[String]:
	if "--smoke-session" in OS.get_cmdline_user_args():
		return ["user://smoke.json","user://smoke.backup.json","user://smoke.pending.json"]
	if slot==0: return [SAVE_PATH,BACKUP_PATH,PENDING_PATH]
	var stem="user://autosave" if slot==3 else "user://save_%d" % (slot+1)
	return [stem+".json",stem+".backup.json",stem+".pending.json"]

## Slot path -> MD5 of the file there, for saves this session has already validated.
var save_checked: Dictionary={}
## The history log this session is appending to (see history_commit); empty when the next save starts a new one.
var history_log: Dictionary={}

func save_game(slot: int=0, item_name: String="") -> bool:
	if slot==3 and (is_same(model,scratch) or SmallFloor.on(model)): return true
	WeeklyUi.keep_place(self) # #1665
	var paths=slot_paths(slot)
	var history=history_commit()
	if history.has("error"):
		refuse("Save failed while writing the order history. Previous save retained. Free some disk space, then save again.")
		return false
	var f=FileAccess.open(paths[2],FileAccess.WRITE)
	if f==null:
		refuse("Save failed: could not open local save file. Check free disk space, then save again.")
		return false
	f.store_string(JSON.stringify(snapshot_envelope(item_name,history)))
	f.flush()
	var write_error=f.get_error()
	f.close()
	if write_error!=OK:
		refuse("Save failed while writing. Previous save retained. Free some disk space, then save again.")
		return false
	if not save_file_readable(paths[2]) or (not history.is_empty() and not history_states_valid()):
		refuse("Save failed validation. Previous save retained. Save again, or choose another slot.")
		return false
	var checked: String=FileAccess.get_md5(paths[2])
	# Re-reading a long game's previous save doubled the cost of saving; skip it while those bytes are the ones checked.
	# An unchecked previous save (after a restart) is read in full: a log-length check alone would back up a save that cannot load.
	if save_checked.get(paths[0],"-")==FileAccess.get_md5(paths[0]) or not read_candidate(paths[0]).is_empty():
		var backup_error=DirAccess.copy_absolute(ProjectSettings.globalize_path(paths[0]),ProjectSettings.globalize_path(paths[1]))
		if backup_error!=OK:
			refuse("Could not back up the previous save. Previous save retained. Choose another slot.")
			return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(paths[2]),ProjectSettings.globalize_path(paths[0]))!=OK:
		refuse("Could not replace the save. Previous save retained. Close programs using the file, or choose another slot.")
		return false
	save_checked[paths[0]]=checked
	saved_state=model.s.hash()
	if slot!=3: set_status(L.f("√ Saved to %s at %s.",["%s (%s)" % [slot_label(slot,item_name),shell.describe_save({"current":model.s}).get_slice("\n",0)],Time.get_time_string_from_system().left(5)]))
	return true

func snapshot_envelope(item_name: String, history: Dictionary) -> Dictionary:
	var envelope={"version":1,"build":ProjectSettings.get_setting("application/config/version"),"saved_at":Time.get_datetime_string_from_system(),"run_started":run_started,"name":item_name,"current":OrderLog.snapshot(model.s,history.get("current",0)),"ghost":OrderLog.snapshot(ghost.s,history.get("ghost",0)) if ghost!=null else null,"opening_shift":opening_shift,"tracked_order":tracked_order,"guide_progress":shell.guide_snapshot(),"decision_film":decision_film.stops}
	if not history.is_empty(): envelope["history"]=history
	return envelope

## Appends the orders that settled since this log's last save, and returns the reference the snapshot stores:
## {} while no order is archived, {"error":...} when the log cannot be written. A session keeps appending to one
## log only while that log is exactly what it last wrote for this state; otherwise (a new game, another save
## loaded) it starts a new log, so no save that points at an older log is changed.
func history_commit() -> Dictionary:
	var lineage: Dictionary=history_log
	var ghost_state=ghost.s if ghost!=null else null
	var continuing: bool=not lineage.is_empty() and is_same(lineage.state,model.s) and is_same(lineage.jobs,model.s.jobs)
	continuing=continuing and (is_same(lineage.ghost,ghost_state) if ghost_state!=null else lineage.ghost==null)
	continuing=continuing and log_length(lineage.get("log","")) == lineage.get("bytes",-1)
	if not continuing:
		lineage={"log":"","bytes":0,"counts":{"current":0,"ghost":0},"state":model.s,"jobs":model.s.jobs,"ghost":ghost_state}
	var counts: Dictionary=lineage.counts
	var archived: Dictionary={"current":OrderLog.settled_through(model.s.jobs,counts.current),"ghost":OrderLog.settled_through(ghost.s.jobs,counts.ghost) if ghost!=null else 0}
	var text: String=OrderLog.lines(model.s,"current",counts.current,archived.current)
	if ghost!=null: text+=OrderLog.lines(ghost.s,"ghost",counts.ghost,archived.ghost)
	if not text.is_empty():
		if lineage.log.is_empty():
			lineage.log=OrderLog.new_name()
			while FileAccess.file_exists("user://"+lineage.log): lineage.log=OrderLog.new_name()
		var file=FileAccess.open("user://"+lineage.log,FileAccess.READ_WRITE if lineage.bytes>0 else FileAccess.WRITE)
		if file==null: return {"error":"open"}
		file.seek_end()
		file.store_string(text)
		file.flush()
		var length: int=file.get_length()
		var error=file.get_error()
		file.close()
		# A failed append can leave a torn line; keeping the last good length makes the next save start a new log.
		if error!=OK or length!=lineage.bytes+text.to_utf8_buffer().size(): return {"error":"write"}
		lineage.bytes=length
		lineage.counts=archived
	if archived.current==0 and archived.ghost==0:
		history_log={}
		return {}
	history_log=lineage
	return {"log":lineage.log,"bytes":lineage.bytes,"current":archived.current,"ghost":archived.ghost}

## Takes a loaded save's log as this session's, when the log is still exactly as that save left it.
func history_adopt(data: Dictionary) -> void:
	history_log={}
	var reference: Dictionary=data.get("history_ref",{})
	if reference.is_empty() or log_length(reference.log)!=reference.bytes: return
	history_log={"log":reference.log,"bytes":reference.bytes,"counts":{"current":reference.current,"ghost":reference.ghost},"state":model.s,"jobs":model.s.jobs,"ghost":ghost.s if ghost!=null else null}

func log_length(name: String) -> int:
	var file=FileAccess.open("user://"+name,FileAccess.READ) if name!="" else null
	if file==null: return -1
	var size=file.get_length()
	file.close()
	return size

## Whether a save file on disk is readable. A save with a history reference is checked by its log's length here,
## because reading the whole log on every save would make saving slow again; the caller checks the state itself.
func save_file_readable(path: String) -> bool:
	if not FileAccess.file_exists(path): return false
	var parser=JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path))!=OK or not parser.data is Dictionary: return false
	var data: Dictionary=parser.data
	if data.get("history") is Dictionary:
		var reference: Dictionary=data.history
		return OrderLog.valid_name(reference.get("log")) and int(reference.get("bytes",-1))>=0 and log_length(reference.log)>=int(reference.bytes)
	return not read_candidate(path).is_empty()

func history_states_valid() -> bool:
	return model.validate_state() and (ghost==null or ghost.validate_state())

## Rebuilds the orders a snapshot keeps in its log, so the save reads back as one whole state.
func restore_history(data: Dictionary, allow: bool) -> Dictionary:
	var reference=data.history
	if not allow or not reference is Dictionary or not data.get("current") is Dictionary or not data.current.get("jobs") is Array: return {}
	var counts={"current":int(reference.get("current",-1)),"ghost":int(reference.get("ghost",-1))}
	var size=int(reference.get("bytes",-1))
	if not OrderLog.valid_name(reference.get("log")) or counts.current<0 or counts.ghost<0 or size<0: return {}
	var raw: PackedByteArray=FileAccess.get_file_as_bytes("user://"+reference.log)
	if raw.size()<size: return {}
	var rows: Dictionary=OrderLog.read(raw.slice(0,size),counts)
	if rows.is_empty(): return {}
	data.current.jobs=rows.current+data.current.jobs
	if data.get("ghost")!=null:
		if not data.ghost is Dictionary or not data.ghost.get("jobs") is Array: return {}
		data.ghost.jobs=rows.ghost+data.ghost.jobs
	elif counts.ghost>0: return {}
	data.erase("history")
	data.history_ref={"log":reference.log,"bytes":size,"current":counts.current,"ghost":counts.ghost}
	return data

func read_slot(slot: int) -> Dictionary:
	var paths=slot_paths(slot)
	for index in range(2):
		var data=read_candidate(paths[index])
		if data.is_empty(): continue
		data.recovered=index==1
		data.modified=FileAccess.get_modified_time(paths[index])
		# Backup status for Continue and Load: the backup was loaded, a valid backup is kept, or none exists yet.
		data.backup="recovered" if index==1 else ("kept" if not read_candidate(paths[1]).is_empty() else "none")
		save_problem=""
		return data
	return {}

func read_candidate(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	return parse_save_text(FileAccess.get_file_as_string(path),true)

## Why the last parse_save_text() refused validation, or "" when it did not get that far.
var save_problem: String=""

## allow_history: only a slot file may name a history log; text from outside the game (portable saves) must be whole.
func parse_save_text(text: String, allow_history: bool=false) -> Dictionary:
	save_problem=""
	if text.to_utf8_buffer().size()>MAX_SAVE_BYTES: return {}
	var parser=JSON.new()
	if parser.parse(text)!=OK: return {}
	var data=parser.data
	save_problem=FileVersion.unmarked(data)
	if not data is Dictionary or not Units.whole(data.get("version"),1,1): return {}
	if not data.get("name","") is String: return {}
	if data.has("history"):
		data=restore_history(data,allow_history)
		if data.is_empty(): return {}
	data=SaveValidation.normalize(data)
	Model.migrate_state(data.get("current"))
	Model.migrate_state(data.get("ghost"))
	Model.migrate_state(data.get("opening_shift"))
	save_problem=SaveValidation.problem(data.get("current"))
	if save_problem.is_empty() and data.get("ghost")!=null: save_problem=SaveValidation.problem(data.ghost)
	if not save_problem.is_empty(): return {}
	var candidate=Model.new()
	candidate.s=data.current
	save_problem=candidate.state_problem()
	if not save_problem.is_empty(): return {}
	if data.get("ghost")!=null:
		var baseline=Model.new()
		baseline.s=data.ghost
		save_problem=baseline.state_problem()
		if not save_problem.is_empty() or baseline.s.minute!=candidate.s.minute or baseline.shift_start()!=candidate.shift_start(): return {}
		for field in ["business","workplace","friday"]:
			if baseline.s.has(field)!=candidate.s.has(field): return {}
	if not data.get("tracked_order",-1) is int: data.erase("tracked_order")
	if data.has("guide_progress"):
		var progress=data.guide_progress
		if not progress is Dictionary or (not progress.is_empty() and (not progress.get("step") is int or not progress.get("edit_minute") is int or progress.edit_minute>data.current.minute)):
			data.erase("guide_progress")
	if not DecisionFilm.valid(data.get("decision_film")): data.erase("decision_film")
	if not restore_opening_is_valid(data.get("opening_shift")):
		data.erase("opening_shift")
	return data

func portable_save_text() -> String:
	return JSON.stringify({"version":1,"build":ProjectSettings.get_setting("application/config/version"),
		"run_started":run_started,"name":save_name.text.strip_edges(),"current":model.s,"ghost":ghost.s if ghost!=null else null,
		"opening_shift":opening_shift,"tracked_order":tracked_order,"guide_progress":shell.guide_snapshot()})

func export_portable_save() -> void:
	var text=portable_save_text()
	if parse_save_text(text).is_empty():
		refuse("This shift cannot be exported because its saved state did not validate. Load an earlier save and export that.")
		return
	Exchange.save_json(self,"under-new-management-save.json",text,func(result: Dictionary):
		if result.has("error"): refuse(result.error)
		else: set_status("Portable save exported. Keep a copy outside browser storage."))

func import_portable_save() -> void:
	running=false
	Exchange.open_json(self,MAX_SAVE_BYTES,func(result: Dictionary):
		if result.has("error"):
			refuse(result.error)
			return
		var data=parse_save_text(result.get("text",""))
		if data.is_empty():
			refuse("Portable save is incompatible or invalid. Current shift retained." if save_problem.is_empty() else "Portable save is incompatible or invalid: %s Current shift retained." % save_problem)
			return
		var dialog=ConfirmationDialog.new()
		dialog.title="Import portable save"
		dialog.dialog_text=L.f("Open %s at minute %d? This replaces the unsaved shift. Existing save slots stay available.",[L.t("Unnamed shift") if data.get("name","").strip_edges().is_empty() else data.name,data.current.minute])
		dialog.ok_button_text="Open imported shift"
		add_child(dialog)
		dialog.confirmed.connect(func():
			restore_save_data(data)
			save_panel.hide()
			dialog.queue_free())
		dialog.canceled.connect(dialog.queue_free)
		dialog.close_requested.connect(dialog.queue_free)
		dialog.popup_centered(Vector2i(500,180)))

func restore_opening_is_valid(value) -> bool:
	Model.migrate_state(value)
	if not valid_save_shape(value): return false
	var candidate=Model.new()
	candidate.s=value
	return candidate.validate_state()

func valid_save_shape(state) -> bool:
	return SaveValidation.check_state(state)

func load_game(slot: int=0) -> void:
	advance_until=-1
	product_panel.hide()
	var data=read_slot(slot)
	if data.is_empty():
		refuse("No readable save in this slot. Current shift retained. Choose a slot with a saved name." if save_problem.is_empty() else "No readable save in this slot: %s Current shift retained." % save_problem)
		return
	restore_save_data(data)
	saved_state=model.s.hash()

func restore_save_data(data: Dictionary) -> void:
	advance_until=-1
	product_panel.hide()
	# #1531: a run that is resumed on another day began on its first day. A save from before this was kept begins now.
	var began=data.get("run_started")
	run_started=began if began is String and LearnerRecord.is_day(began.left(10)) else Time.get_datetime_string_from_system()
	model=Model.new()
	model.s=data.current
	tracked_order=int(data.get("tracked_order",-1))
	if tracked_order<0 or tracked_order>=model.s.jobs.size(): tracked_order=-1
	ghost=null
	if data.get("ghost")!=null:
		ghost=Model.new()
		ghost.s=data.ghost
	history_adopt(data)
	decision_film.loaded=data.get("decision_film",[])
	opening_shift=data.get("opening_shift",{}).duplicate(true)
	floor_camera.fit_site_camera()
	experiment_panel.hide()
	experiment_result={}
	experiment_ui.earlier.clear()
	report_panel.hide()
	business_panel.hide()
	inventory_panel.hide()
	running=false
	selected_station=-1
	# Item uids restart per save: a kept selection would point at a different item.
	selected_item=-1
	selected_worker=-1
	accumulator=0
	reset_time_controls()
	placement_tool.set_build_mode(false,false)
	set_status("Recovered the previous save from backup. Paused for review." if data.get("recovered",false) else "Shift and Ghost restored. Paused for review.")
	shell.restore_guide(data.get("guide_progress",{}))
	refresh()

## Floor readings behind the adaptive music (ACC-089): overdue orders, the unfinished rush order, outages,
## quality holds, and how many orders wait or are open.
## The music reading for the current minute. It is rebuilt only when the clock, the order book or a hold
## changes, not on every frame.
func floor_pressure() -> Dictionary:
	var key: Array=[model.get_instance_id(),int(model.s.minute),model.s.jobs.size(),bool(model.s.get("quality_hold",false)),int(model.s.completed)]
	if key!=pressure_key:
		pressure_key=key
		pressure_reading=measure_floor_pressure()
	return pressure_reading

func measure_floor_pressure() -> Dictionary:
	var overdue: int=0
	var waiting: int=0
	for job in model.s.jobs:
		if job.has("component_for") or job.status=="Delivered": continue
		if job.due<model.s.minute: overdue+=1
		if job.status=="Waiting": waiting+=1
	var rush: bool=model.s.get("friday",false) and model.s.jobs.size()>Model.RUSH_ORDER and model.s.jobs[Model.RUSH_ORDER].finished<0
	return {"overdue":overdue,"rush":rush,"waiting":waiting,"open":model.open_orders(),
		"hold":bool(model.s.get("quality_hold",false)),"outage":model.s.stations.any(func(station): return model.station_outage_active(station))}

## The success music (ACC-972): something shipped, nothing shipped late, nothing is overdue and nobody paid for it.
func shift_succeeded() -> bool:
	var shipped: bool=false
	var spare: int=shell.extra_orders()
	for job in model.s.jobs:
		if job.has("component_for"): continue
		if job.status=="Delivered":
			if job.finished>job.due:
				spare-=1
				if spare<0: return false
			shipped=true
		elif job.due<model.s.minute: return false
	return shipped and Model.HarmCheck.paid(model).is_empty() # #1633

func tick_budget_used(ticks: int, elapsed_usec: int) -> bool:
	return ticks>0 and elapsed_usec>=TICK_BUDGET_USEC

func periodic_save_due(now_ms: int, paced: bool) -> bool:
	return (ghost==null or ghost.s.minute==model.s.minute) and model.s.minute%AUTOSAVE_INTERVAL==0 and (not paced or now_ms-autosaved_ms>=AUTOSAVE_REAL_MS)

## #1354: a minimised window draws nothing, so the shift waits. A skip to a set minute stops by itself and is left alone.
func pause_for_minimised() -> void:
	if not running or advance_until>=0: return
	accumulator=0.0
	running=false
	save_game(3)
	refresh()
	show_pause_notice("The shift paused because the window was minimised.")
	stopped_itself_ms=-RUN_GUARD_MS # nobody pressed to stop it, so the next Run is meant

## G-027: the first lesson has no ledger to open, so its costs rise from the floor as they are paid: the material when
## orders are released, and the wages each half hour.
func tell_costs(since: int) -> void:
	if model.s.get("workshop_guide",{}).get("kind","")!="first_shift": return
	var material: int=0
	for job in model.s.jobs:
		if int(job.started)>since: material+=int(job.material)
	var costs: Array=[]
	if material>0: costs.append([model.receiving_cell(),"Materials -%s",material])
	if int(model.s.minute)/30>since/30: costs.append([model.cell_vec(model.s.workers[0].cell),"Wages -%s",int(model.wage_per_minute()*30)])
	for cost in costs: cost_pops.append({"cell":cost[0],"text":L.f(cost[1],L.money(cost[2])),"at":Time.get_ticks_msec()+1500}) # stands still first, so it can be read

func _process(delta) -> void:
	floor_signals.watch_frame()
	building_show.watch()
	room_voices.watch()
	if not cost_pops.is_empty():
		cost_pops=cost_pops.filter(func(pop): return Time.get_ticks_msec()-pop.at<POP_MS)
		queue_redraw()
	var tool_cue: String=equipment_audio.floor_change(model)
	if not tool_cue.is_empty():
		equipment_audio.enabled=equipment_sound_enabled()
		equipment_audio.play(tool_cue)
	workshop_audio.set_active(running)
	var music_base="shift"
	if shell.is_open(): music_base="menu"
	elif session_ended(): music_base="success" if shift_succeeded() else "results"
	elif not running: music_base="planning"
	workshop_audio.set_music_context(workshop_audio.choose_context(music_base,floor_pressure() if music_base=="shift" else {},delta))
	# The headless display server always reports a minimised window.
	if running and DisplayServer.get_name()!="headless" and get_window().mode==Window.MODE_MINIMIZED: pause_for_minimised()
	if running:
		accumulator+=MAX_TICKS_PER_FRAME*SECONDS_PER_TICK if advance_until>=0 else delta*speed
	# Most frames advance no tick; the alert and sound snapshots are taken only when one is due.
	if running and accumulator>=SECONDS_PER_TICK:
		decision_film.note(model,opening_shift)
		var deliveries_before: int=model.s.completed
		var alerts_before: Dictionary=alert_snapshot()
		var sound_before: Dictionary=equipment_snapshot()
		var pause_before: Dictionary=alerts_before
		var cells_before: Dictionary=MotionArt.job_cells(model)
		var ticks=0
		var began: int=Time.get_ticks_usec()
		var minute_before: int=model.s.minute
		# One autosave per frame: several triggers can land in the same minute, and each save parses two files.
		var autosave_due: bool=false
		while accumulator>=SECONDS_PER_TICK and ticks<MAX_TICKS_PER_FRAME:
			if paced and tick_budget_used(ticks,Time.get_ticks_usec()-began): break
			ticks+=1
			accumulator-=SECONDS_PER_TICK
			var parts: int=int(model.s.get("supply",{}).get("spares",0))
			decision_film.ticked=true
			model.tick()
			if ghost!=null: ghost.tick()
			inventory_surface.after_tick()
			if int(model.s.get("supply",{}).get("spares",0))>parts: point_at_repair(false)
			var adoption: Dictionary=model.s.get("plan_adoption",{})
			if not adoption.is_empty() and model.s.minute==adoption.review_at:
				adoption.observed_on_time=model.on_time()
				adoption.observed_cash=int(model.s.cash)
				model.log_event("Adopted plan reached its scheduled review. Open the shift report to compare with the trial.")
				autosave_due=true
			if model.s.get("casual_factory",false): casual_mode.advance_casual_maintenance()
			var workshop_checkpoint: bool=workshop_guide.after_tick()
			if periodic_save_due(Time.get_ticks_msec(),paced): autosave_due=true
			if model.night_over():
				advance_until=-1
				accumulator=0.0
				running=false
				save_game(3)
				autosave_due=false
				refresh()
				people_surface.show_overnight()
				break
			if advance_until>=0 and model.s.minute>=advance_until:
				# Something else can happen in the arrival minute; the order is named already.
				var also: String="" if model.s.get("business",{}).has("night") else pause_reason(pause_before.merged({"orders":alert_snapshot().orders},true))
				advance_until=-1
				accumulator=0.0
				running=false
				# A work in this room that was cancelled at an earlier minute says nothing about the one that was waited for.
				var failed: bool=advance_note==WORKS_NOTE and model.get_meta("works_cancelled",[]).any(func(entry): return entry[0]==advance_works and entry[2]==int(model.s.minute))
				var said: PackedStringArray=cancelled_works()
				if not failed: said.insert(0,L.dynamic(advance_note))
				if not also.is_empty(): said.append(L.t(also))
				show_pause_notice(" ".join(said))
				save_game(3)
				autosave_due=false
				refresh()
				break
			if SmallFloor.over(model): # #1702: one order, so its delivery is the end
				running=false
				refresh()
				SmallFloor.show_result(self)
				break
			if session_ended():
				running=false
				supplier_picker.select(0) # G-101: an emergency choice ends with the shift; overnight every supplier but Economy arrives alike
				set_status(hud.shift_complete_message())
				if report_dialogs.is_rush_workshop():
					var rush: Dictionary=model.s.jobs[0]
					var guard: Dictionary=model.s.jobs[4]
					var on_time: bool=rush.finished>=0 and rush.finished<=rush.due
					shell.record_rush_result(on_time,on_time and guard.finished>=0 and guard.finished<=guard.due,[rush.finished,guard.finished])
					ScenarioStars.record(model)
				elif model.is_campaign():
					Model.Chapters.record_close(model)
					shell.record_campaign_shift(model)
				report_dialogs.record_finished_run() # before the autosave, so the save keeps its marker
				save_game(3)
				autosave_due=false
				shell.open_end_report()
				break
			# A workshop checkpoint has already stopped the clock with its own prompt.
			var pause: String="" if workshop_checkpoint or SmallFloor.on(model) or model.s.get("business",{}).has("night") else pause_reason(pause_before)
			if not (workshop_checkpoint or SmallFloor.on(model) or model.s.get("business",{}).has("night")):
				var cancelled: PackedStringArray=cancelled_works()
				if not pause.is_empty(): cancelled.insert(0,L.t(pause))
				pause=" ".join(cancelled)
			var broke: bool=alert_snapshot().faults>int(pause_before.faults)
			var first: bool=first_breakdown(pause_before)
			pause_before=alert_snapshot()
			if not pause.is_empty():
				advance_until=-1
				accumulator=0.0
				running=false
				refresh() # first: it announces a changed shift goal, which must not replace the reason
				show_pause_notice(pause)
				Farewell.show(self,model,int(model.s.minute))
				if broke and model.is_campaign(): point_at_repair(true,true)
				if first: ask_about_breakdowns()
				if Model.ShiftPreparation.signal_now(model): preparation_page.show_signal()
				break
			offer_the_end()
			if model.s.get("casual_factory",false) and model.s.completed>deliveries_before:
				save_game(3)
				autosave_due=false
				casual_mode.open_casual_orders()
				break
			if workshop_checkpoint:
				workshop_audio.play_cue("complete")
				break
		decision_film.note(model,opening_shift)
		tell_costs(minute_before)
		# Time the budget could not simulate is dropped, not owed.
		if paced: accumulator=minf(accumulator,MAX_TICKS_PER_FRAME*SECONDS_PER_TICK)
		MotionArt.record_handoffs(cells_before,model,Time.get_ticks_msec()/1000.0,handoffs)
		if autosave_due:
			autosaved_ms=Time.get_ticks_msec()
			save_game(3)
		if ticks>0 and running and (not paced or Time.get_ticks_msec()-refreshed_ms>=FAST_REDRAW_MS):
			refreshed_ms=Time.get_ticks_msec()
			refresh()
		voice_alerts(alerts_before)
		if ticks>0: sound_equipment(sound_before)
	if running and not shell.is_open():
		# The reading changes only with the clock or the camera; workshop_audio re-applies the levels each frame.
		var view_key: Array=[model.get_instance_id(),int(model.s.minute),zoom,size,iso(Vector2.ZERO)]
		if view_key!=soundscape_key:
			soundscape_key=view_key
			var reading: Dictionary=soundscape_reading()
			workshop_audio.set_soundscape(reading.zoom,reading.machines,reading.vehicles,reading.location)
	if not owner_path.is_empty():
		owner_timer+=delta
		if owner_timer>=0.12:
			owner_timer=0
			var next=model.cell_vec(owner_path.front())
			if not model.walking_step_allowed(Vector2i(owner_pos),next) or model.blocked(next):
				owner_path=model.path_between(Vector2i(owner_pos),model.cell_vec(owner_path.back()))
				if owner_path.is_empty(): return
			var c=owner_path.pop_front()
			owner_pos=Vector2(c[0],c[1])
	floor_backdrop.sync()
	detail.watch(Time.get_ticks_msec())
	# At 12x and faster a walking worker crosses tiles between frames, so a few pictures a second show as much.
	var due: bool=detail.due(Time.get_ticks_msec()-floor_drawn_ms,0 if speed<12 else FAST_REDRAW_MS)
	floor_3d.sync(delta,due or speed>=12 and int(detail.step().gap)==0)
	var key: int=floor_painter.paused_key() if not running else 0
	var moving_floor: bool=running and due
	if moving_floor or (floor_signals.fading or foreman.animating) and (due or int(detail.step().gap)==0) or (not running and (key!=paused_floor_key or Time.get_ticks_msec()-paused_floor_drawn_ms>=PAUSED_REDRAW_MS)):
		floor_drawn_ms=Time.get_ticks_msec()
		paused_floor_key=key
		paused_floor_drawn_ms=Time.get_ticks_msec()
		queue_redraw()

## Alert feed (PX-087): the floor counts behind the captioned event cues, read before a batch of ticks.
func alert_snapshot() -> Dictionary:
	var worked: int=0
	var faults: int=0
	# Which machines are stopped, not how many: one can restart as another stops. Safety holds count as incidents.
	var holds: Array=[-1] if model.s.get("quality_hold",false) else []
	var known: Dictionary=model.ShiftProblems.record(model).get("now",{}) # announced yesterday and answered: news, but nothing to decide
	var announced: int=int(known.station) if known.get("kind","")=="stop" else -1
	for index in model.s.stations.size():
		var machine: Dictionary=model.s.stations[index]
		if machine.has("holds") or machine.get("stop_work",false) or (model.link_outage_active(machine) and index!=announced): holds.append(index)
		worked+=int(machine.get("worked",0))
		faults+=int(machine.get("broken",false))
	return {"minute":int(model.s.minute),"cash":float(model.s.cash),"gone":model.s.workers.filter(func(worker): return worker.has("departed") and not worker.has("temporary")).size(),"worked":worked,"faults":faults,"holds":holds,"training":int(model.s.training),
		"completed":int(model.s.completed),"late":int(model.s.late),
		"orders":model.s.jobs.reduce(func(count,job): return count+int(not job.has("component_for")),0),
		"incidents":model.s.get("safety_incidents",[]).size()}

## Plays the cue for each event since `before`: a new fault, a commissioned fixture, finished training and a
## delivery that shipped late or on time (plus the ambient machine cycle at 1×). Each captioned cue reaches the
## HUD caption through workshop_audio.gd:cue_caption at the same moment. Returns the cues asked for.
## main.gd:voice_alerts
func voice_alerts(before: Dictionary) -> Array[String]:
	var now: Dictionary=alert_snapshot()
	var asked: Array[String]=[]
	if now.faults>int(before.faults): asked.append("fault")
	if model.s.stations.any(func(station):
		var is_ready: int=int(station.get("fixture_ready",0))
		return is_ready>int(before.minute) and is_ready<=model.s.minute
	): asked.append("commission")
	if now.training>int(before.training): asked.append("training")
	if now.completed>int(before.completed): asked.append("late" if now.late>int(before.late) else "delivery")
	if now.worked>int(before.worked) and speed==1: asked.append("cycle")
	for cue in asked: workshop_audio.play_cue(cue)
	return asked

## Soundscape feed (PX-088): camera zoom, the floor cell at the centre of the view, and the working machines
## and moving vehicles or walking crew whose tiles are inside the camera's view. Panning away from the line
## or zooming out changes what the machine and movement layers carry. main.gd:soundscape_reading
func soundscape_reading() -> Dictionary:
	var view: Rect2=Rect2(Vector2.ZERO,size).grow(48.0*zoom)
	var in_view=func(cell) -> bool: return view.has_point(iso(Vector2(model.cell_vec(cell))))
	var machines: int=0
	for index in model.s.stations.size():
		if model.station_activity(index)=="Working" and in_view.call(model.s.stations[index].cell): machines+=1
	var is_moving: int=0
	for unit in model.s.get("fleet",{}).get("units",[]):
		if (int(unit.get("move",-1))>=0 or unit.has("duty")) and in_view.call(unit.cell): is_moving+=1
	for worker in model.s.workers:
		if worker.get("previous",worker.cell)!=worker.cell and in_view.call(worker.cell): is_moving+=1
	return {"zoom":zoom,"location":from_screen(size*0.5),"machines":machines,"vehicles":is_moving}

## Equipment sound feed: the per-station worked counts, moving fleet units, truck phases and packed
## deliveries before a batch of ticks, so sound_equipment() can voice what changed.
func equipment_snapshot() -> Dictionary:
	var fleet: Dictionary=model.s.get("fleet",{})
	return {"crane_lifts":model.crane_lifts,"worked":model.s.stations.map(func(station): return int(station.get("worked",0))),
		"moving":fleet.get("units",[]).map(func(unit): return int(unit.get("move",-1))>=0 or unit.has("duty")),
		"trucks":fleet.get("trucks",[]).map(func(truck): return str(truck.get("phase",""))),
		"completed":int(model.s.completed)}

## The player's Effects (SFX) setting: master mute or an Effects level of zero silences equipment cues.
func equipment_sound_enabled() -> bool:
	if shell==null or shell.settings==null: return true
	if bool(shell.settings.get_value("audio","muted",false)): return false
	return int(shell.settings.get_value("audio","effects",WorkshopAudioCue.CHANNELS["Effects"]))>0

const WorkshopAudioCue=preload("res://game/audio/workshop_audio.gd")
const VEHICLE_SOUND_EVENTS={"forklift_drive":"forklift","pallet_jack":"cart","crane_hum":"crane"}
const TRUCK_SOUND_EVENTS={"Yard":"truck_arrive","At door":"dock_door","Departed":"air_brake"}

## Voices station cycles, fleet units starting a move, truck phase changes and packed deliveries since
## `before` through equipment_audio (its cooldowns and voice limits decide what is heard). Returns the
## cues that played.
func sound_equipment(before: Dictionary) -> Array[String]:
	var played: Array[String]=[]
	equipment_audio.enabled=equipment_sound_enabled()
	equipment_audio.floor_change(model)
	if model.crane_lifts>int(before.get("crane_lifts",model.crane_lifts)) and equipment_audio.on_vehicle("lift"):
		played.append(EquipmentAudioCue.cue_for_vehicle("lift"))
	var worked: Array=before.get("worked",[])
	for index in mini(worked.size(),model.s.stations.size()):
		var station: Dictionary=model.s.stations[index]
		if int(station.get("worked",0))>int(worked[index]) and equipment_audio.on_station_cycle(station):
			played.append(equipment_audio.station_cue(station))
	var fleet: Dictionary=model.s.get("fleet",{})
	var is_moving: Array=before.get("moving",[])
	var units: Array=fleet.get("units",[])
	for index in mini(is_moving.size(),units.size()):
		var unit: Dictionary=units[index]
		if is_moving[index] or not (int(unit.get("move",-1))>=0 or unit.has("duty")): continue
		var event: String=VEHICLE_SOUND_EVENTS.get(EquipmentAudioCue.cue_for_catalogue_id(str(unit.get("type",""))),"")
		if not event.is_empty() and equipment_audio.on_vehicle(event): played.append(EquipmentAudioCue.cue_for_vehicle(event))
	var trucks: Array=fleet.get("trucks",[])
	var phases: Array=before.get("trucks",[])
	for index in mini(phases.size(),trucks.size()):
		var phase: String=str(trucks[index].get("phase",""))
		if phase!=phases[index] and TRUCK_SOUND_EVENTS.has(phase) and equipment_audio.on_site(TRUCK_SOUND_EVENTS[phase]):
			played.append(EquipmentAudioCue.cue_for_site(TRUCK_SOUND_EVENTS[phase]))
	if int(model.s.completed)>int(before.get("completed",0)) and equipment_audio.on_site("pack"): played.append("tape")
	return played

const EquipmentAudioCue=preload("res://game/audio/equipment_audio.gd")

func session_ended() -> bool:
	return model.shift_ended() and (model.is_sandbox() or ghost==null or ghost.shift_ended())

func iso(cell: Vector2) -> Vector2: return floor_camera.iso(cell)

func toggle_motion() -> void: floor_camera.toggle_motion()

func toggle_grid_contrast() -> void: floor_camera.toggle_grid_contrast()

func from_screen(point: Vector2) -> Vector2i: return floor_camera.from_screen(point)

func _gui_input(event) -> void:
	if floor_3d.eyes: floor_3d.look_input(event)
	else: floor_camera._gui_input(event)

func activate_floor_tile(cell: Vector2i) -> void: floor_camera.activate_floor_tile(cell)

func _input(event) -> void: floor_camera._input(event)

func set_keyboard_floor(enabled: bool, restore_focus: bool=true) -> void: floor_camera.set_keyboard_floor(enabled,restore_focus)

func _unhandled_key_input(event) -> void:
	if floor_3d.key_input(event): get_viewport().set_input_as_handled()
	else: floor_camera._unhandled_key_input(event)

func diamond(p: Vector2, color: Color, outline: Color = Color.TRANSPARENT) -> void: floor_painter.diamond(p,color,outline)

func block(p: Vector2, height: float, color: Color, scale_value: float = 1.0) -> void: floor_painter.block(p,height,color,scale_value)

func _draw() -> void:
	floor_callouts.update.call_deferred()
	if view_3d!=null or floor_3d.eyes: return  # nothing of the flat floor shows
	floor_signals.reset_frame()
	floor_camera.index_crowds()
	floor_painter._draw()
	inventory_surface.draw_floor()
	floor_signals.draw()
	room_voices.draw()
	foreman.draw()
	placement_tool.draw_blueprint_overlay()
	floor_camera.draw_stack_chip()
	floor_camera.crowds=[]

func toggle_routes() -> void: floor_camera.toggle_routes()

func set_floor_view(index: int) -> void: floor_camera.set_floor_view(index)

func wall_focus_cell(): return floor_camera.wall_focus_cell()

func set_wall_mode(mode: int) -> void: floor_camera.set_wall_mode(mode)

func cycle_walls() -> void: floor_camera.cycle_walls()

## Turns the camera a quarter turn around the site centre, keeping the centre where it was on screen.
func rotate_camera(step: int) -> void: floor_camera.rotate_camera(step)

const ZOOM_ANCHOR=Vector2(720,470)

func zoom_camera(amount: float, anchor: Vector2=floor_camera.middle(ZOOM_ANCHOR)) -> void: floor_camera.zoom_camera(amount,anchor)

func layout_history_step(forward: bool) -> void: placement_tool.layout_history_step(forward)

## Jumps from a results-timeline row to its order, resource and floor location (PX-063): tracks the order,
## selects the station or worker and centres the camera on the row's cell. main.gd:jump_to_event
func jump_to_event(row: Dictionary) -> Dictionary:
	if int(row.get("order",-1))>=0: tracked_order=int(row.order)
	if int(row.get("station",-1))>=0: selected_station=int(row.station)
	if int(row.get("worker",-1))>=0: selected_worker=int(row.worker)
	var cell: Array=row.get("cell",[])
	if cell.size()==2: floor_camera.centre_floor(Vector2i(int(cell[0]),int(cell[1])),Vector2(720,450))
	refresh()
	return {"order":tracked_order,"station":selected_station,"worker":selected_worker,"centre":from_screen(size*0.5)}

func select_worker(index: int) -> void:
	selected_worker=index if index>=0 and index<model.s.workers.size() else -1
	if selected_worker>=0:
		if active_drawer!="": set_floor_drawer("",false)
		if hud!=null: hud.close_panels()
		var worker: Dictionary=model.s.workers[selected_worker]
		set_status(L.f("%s selected. Walls between you and them drop automatically.",worker.name))
	refresh()
	queue_redraw()

func open_build_catalogue(start_tab: String="") -> void: placement_tool.open_build_catalogue(start_tab)

## Starts floor placement for a catalogue template row from planner_equipment_templates.all_process().
func begin_catalogue_build(spec: Array) -> void: placement_tool.begin_catalogue_build(spec)

## Starts floor placement for a non-machine catalogue item (storage, handling, packing, room or site item).
func begin_site_build(id: String) -> void: placement_tool.begin_site_build(id)

func begin_site_move() -> void: placement_tool.begin_site_move()

func open_station_buffer() -> void: hud_panels.open_station_buffer()

func inspect_queue(kind: int) -> void: hud_panels.inspect_queue(kind)

func open_workshop_library(): return casual_mode.open_workshop_library()

func open_campaign_builder() -> void: casual_mode.open_campaign_builder()

## `noted` is false for the small floor, which leaves no record (#1702).
func start_workplace_case(source: String, noted: bool=true) -> String:
	var result: Dictionary=ScenarioIo.parse(source)
	if result.has("error"): return result.error
	reset_shift(false)
	model=result.model
	workshop_guide.activate_case(source)
	ghost=model.copy_model()
	opening_shift=model.s.duplicate(true)
	floor_camera.fit_site_camera()
	var record_note: String=LearnerRecord.note_opened(str(model.s.workplace.name)) if noted else "" # #1782
	set_status(L.f("Welcome to %s.",L.dynamic(L.t(model.s.workplace.name))) if record_note.is_empty() else record_note)
	if shell.is_open(): shell.enter_session()
	refresh()
	return ""

## Opens one hazard lesson by its id, for a learning package. Returns "" or why it could not.
func open_hazard_lesson(id: String) -> String:
	var hazards=load("res://game/ui/plant_hazard_ui.gd")
	if hazards.find_case(id,hazards.player_cases()).is_empty():
		if hazards.Reviews.only and hazards.cases().any(func(entry): return str(entry.id)==id): return "This device opens only reviewed hazard lessons, and no qualified person has signed this one."
		return "This version of the game does not have that lesson."
	if shell.is_open(): shell.enter_session()
	hazards.show_case(self,id)
	return ""

func casual_source(challenge: String) -> Dictionary: return casual_mode.casual_source(challenge)

func start_seeded_challenge(challenge_seed: int) -> void:
	var problem: String=open_numbered_day(SeededChallenge.start(challenge_seed))
	if not problem.is_empty(): shell.message.text=problem

## #1658: "" when the race is on, else why not.
func start_crew_race(number: int, crew: String) -> String:
	return open_numbered_day(CrewRace.start(number,crew))

func open_numbered_day(result: Dictionary) -> String:
	if result.has("error"): return L.t(result.error)
	var error: String=start_workplace_case(JSON.stringify(result.scenario))
	if not error.is_empty(): return error
	model=result.model
	ghost=model.copy_model()
	opening_shift=model.s.duplicate(true)
	refresh()
	return ""

func start_casual_factory(challenge: String="First Workshop") -> void:
	var source: Dictionary=casual_mode.casual_source(challenge)
	source.name="Casual Factory" if challenge=="First Workshop" else "Casual Factory / "+challenge
	if challenge=="Lean Start":
		source.cash=1400
		source.stock=[2,0,0]
	source.erase("shipping")
	for order in source.orders: order.erase("package")
	var error=start_workplace_case(JSON.stringify(source))
	if not error.is_empty():
		shell.message.text=error
		return
	model.s.casual_factory=true
	model.s.jobs.clear()
	ghost=null
	opening_shift=model.s.duplicate(true)
	save_game(3)
	refresh()
	casual_mode.open_casual_orders()

func casual_contract_minutes(offer: Dictionary) -> int: return casual_mode.casual_contract_minutes(offer)

func casual_goal(challenge: String) -> String: return casual_mode.casual_goal(challenge)

func casual_goal_met(challenge: String) -> bool: return casual_mode.casual_goal_met(challenge)

func advance_casual_maintenance() -> void: casual_mode.advance_casual_maintenance()

func open_casual_orders() -> void: casual_mode.open_casual_orders()

func fit_site_camera() -> void: floor_camera.fit_site_camera()

func open_site_setup(copy: String="") -> void: casual_mode.open_site_setup(copy)

func open_workplace_import(site_setup: bool=false) -> void: casual_mode.open_workplace_import(site_setup)




























































