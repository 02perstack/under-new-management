extends VBoxContainer
const Sound=preload("res://game/audio/workshop_audio.gd")
const LengthBox=preload("res://game/ui/length_box.gd")
const L=preload("res://game/ui/localization.gd")

const Scenario=preload("res://game/sim/scenario_io.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Structure=preload("res://game/sim/planner_structure.gd")
const Terrain=preload("res://game/sim/planner_terrain.gd")
const VehicleRoute=preload("res://game/sim/planner_vehicle_route.gd")
const AreaTemplates=preload("res://game/sim/planner_area_templates.gd")
const Rooms=preload("res://game/sim/planner_rooms.gd")
const EquipmentTemplates=preload("res://game/sim/planner_equipment_templates.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const MachineServices=preload("res://game/sim/machine_services.gd")
const SiteAreas=preload("res://game/sim/site_areas.gd")
const SupplyDemand=preload("res://game/planner/scenario_timeline_editor.gd")
const Warehouse=preload("res://game/planner/warehouse_editor.gd")
const ShippingEditor=preload("res://game/planner/scenario_shipping_editor.gd")
const SafetyEditor=preload("res://game/planner/scenario_safety_editor.gd")
const PartsEditor=preload("res://game/planner/scenario_parts_editor.gd")
const ProductEditor=preload("res://game/planner/scenario_product_editor.gd")
const ReceivingEditor=preload("res://game/planner/scenario_receiving_editor.gd")
const LayoutFiles=preload("res://game/planner/scenario_planner.gd")
const SitePlan=preload("res://game/planner/site_plan.gd")
const Group=preload("res://game/planner/plan_group.gd")
const Builder=preload("res://game/ui/builder_actions.gd")
const UsedParts=preload("res://game/ui/used_parts.gd")
const GroupPicture=preload("res://game/ui/group_picture.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const TestPanel=preload("res://game/planner/layout_trial_panel.gd")
const Preflight=preload("res://game/planner/scenario_preflight_dialog.gd")
const Challenges=preload("res://game/sim/layout_challenges.gd")
const DuelUi=preload("res://game/planner/layout_duel_ui.gd")
const Checks=preload("res://game/sim/scenario_preflight.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const Basics=preload("res://game/planner/scenario_basics_editor.gd")
const CaseEditor=preload("res://game/planner/scenario_case_editor.gd")
const CalibrationEditor=preload("res://game/planner/scenario_calibration_editor.gd")
const Nodes=preload("res://game/ui/nodes.gd")
const FloorHud=preload("res://game/ui/floor_hud.gd")
const Localization=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const PlannerTerrainEditor=preload("res://game/planner/planner_terrain_editor.gd")
const ScenarioRosterEditor=preload("res://game/planner/scenario_roster_editor.gd")
const Units=preload("res://game/sim/units.gd")
const PictureFile=preload("res://game/sim/picture_file.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const RoomWorksUi=preload("res://game/ui/room_works_ui.gd")
const AISLE_DIRECTIONS=["both","east","west","south","north"]
const AISLE_SYMBOLS={"both":"A","east":"E","west":"W","south":"S","north":"N"}
const CM_PER_FOOT=30.48
## The plan takes what the page leaves it, but never less than this.
const PLAN_HEIGHT=300.0
const TRAY_HEIGHT=104.0
## The plan grows to this at most, in steps of a quarter (#1895).
const MAX_ZOOM=3.0
const ZOOM_STEP=1.25
## T-111, #1895: a few named groups of tools under the plan. None of them hides others.
## Each lists the tools that work on the plan: brush key, caption.
const GROUPS=[
	["Machines",[["pick","Select or move"]]],
	["People",[["pick","Select or move"],["person","Add a person"]]],
	["Building",[["floor","Floor on or off"],["wall","Wall"],["column","Column"],["door","Inner door"],["receiving","Entry"],["dispatch","Exit"],["measure","Measure"]]],
	["Areas",[["storage","Storage area"],["handoff","Handoff area"],["aisle","Aisle area"],["erase","Clear area"]]],
	["Work",[]],["Goods",[]],["Checks",[]],["Drawings",[]]]
## The steps of an order that the row of machine pictures offers a machine for.
const CARD_STAGES=3
const BRUSH_ORDER=["floor","receiving","dispatch","storage","handoff","aisle","erase"]
## These paint every tile the pointer passes while the button is held.
const PAINTS=["floor","storage","handoff","aisle","erase","wall","column"]
const EVENT_TARGETS=[
	["stations","outages","Machine outage"],
	["links","outages","Handoff outage"],
	["workers","incident_absences","Staff absence"]
]

## Edits the same document the existing scenario importer validates.
var source: TextEdit
var shell # the keys the player chose; null in a designer on its own
var grid: SitePlan
## The tool in use. The buttons of the groups choose it, so the list itself is not shown.
var brush: OptionButton
var rail: HFlowContainer
var tray: ScrollContainer
var pages: Dictionary={}
var side: ScrollContainer
var details: VBoxContainer
var tools=ButtonGroup.new()
## The row of pictures, and what is in it in its usual order: what was placed last goes to the front (#1901).
var card_row: HBoxContainer
var card_order: Array=[]
var used_heading: Label
var saved_heading: Label
## The tool or part in use, as the buttons call it.
var in_hand: String="pick"
var test_button: Button
var test: TestPanel
## The next tile chosen is where the selected things go. The preview shows them there.
var moving: bool=false
var grab=Vector2i.ZERO
## What a click on the plan does while several things are selected one by one: "add", "box" (two corners), "take" (a copy of it), or "" (#1898).
var choosing: String=""
var box_from: Vector2i=SitePlan.NOWHERE
## A click on one thing of a group: it stays a group while it is dragged, else that thing is picked alone.
var pressed_on: Array=[]
## One drag of the brush is one step to undo. While it lasts the plan is kept here, and written once at the end (#1888).
var stroke: bool=false
var stroke_draft: Dictionary={}
## Where people stood when the tiles were last labelled: a wall can push them aside.
var stood: Array=[]
var stroke_floor: String=""
var width_input: SpinBox
var tile_size_input: SpinBox
var tile_units: OptionButton
var imperial_tiles: bool=false
## HF-19: the exact typed tile length in tenths of a mm (0 when the size came from the number box).
var typed_tenths: int=0
var tile_length_input: LineEdit
var measure_start=Vector2i(-1,-1)
var dimension_summary: Label
var undo_button: Button
var redo_button: Button
var undo_drafts: Array[Dictionary]=[]
var redo_drafts: Array[Dictionary]=[]
var height_input: SpinBox
var aisle_limit: SpinBox
var feedback: Label
var grid_scroll: ScrollContainer
## The plan and what lies over it: the note about the tile in use.
var plan_view: Control
## Room around the enlarged plan, so that every place on it can stay under the pointer or go to the middle.
var room: MarginContainer
var enlarged: bool=false
var note: Label
var underlay: Texture2D
var underlay_span=Vector2(12,10)
var underlay_offset=Vector2.ZERO
var underlay_turns: int=0
var underlay_file: String=""
var lock_dimensions: CheckBox
var stored: Callable=Exchange.when_kept # a test puts a browser with a blocked storage here
var known_plan: String="" # a template, a file or a gallery entry as it was opened: it needs no second copy
const UNDERLAY_DIR="user://underlays/"
const MAX_DRAWING=8*1024*1024
const DRAWING_SIDE=4096
## What is wrong with the plan now, from find_problems.
var problems: Array=[]
## The plan as it was last read for the estimate of a preview: its text, the shop it makes and its walking (#1904).
var known: Dictionary={}
var preflight_tile=Vector2i(-1,-1)
var preflight_target: Button
var traffic_reference: Dictionary={}

func setup(input: TextEdit) -> void:
	name="SiteEditor"
	source=input
	brush=OptionButton.new()
	brush.hide()
	add_child(brush)
	brush.accessibility_name="Plan tool"
	for label in ["Toggle floor","Set receiving","Set dispatch"]: brush.add_item(label)
	for kind in Zones.KINDS: brush.add_item(L.t("Paint ")+L.t(Zones.LABELS[kind]).to_lower())
	brush.add_item("Erase zone")
	for kind in Structure.LABELS:
		brush.add_item(L.t("Place ")+L.t(Structure.LABELS[kind]).to_lower())
		brush.set_item_metadata(brush.item_count-1,kind)
	for kind in MachineServices.KINDS:
		brush.add_item(L.t("Toggle supply: ")+L.t(MachineServices.KIND_NAMES[kind]).to_lower())
		brush.set_item_metadata(brush.item_count-1,"supply:"+kind)
	for key in ["pick","person","copy"]+cards().map(func(machine): return "machine:"+str(machine.id)):
		brush.add_item(key)
		brush.set_item_metadata(brush.item_count-1,key)
	brush.add_item("Measure between tiles")
	build_plan_grid()
	build_tool_groups()
	show_group("Machines")
	draw_grid()

func _notification(what: int) -> void:
	if what==NOTIFICATION_THEME_CHANGED and side!=null: side.custom_minimum_size.x=get_theme_default_font_size()*17.0
	elif what in [NOTIFICATION_EXIT_TREE,NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_WM_WINDOW_FOCUS_OUT] or what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree(): end_stroke()

## A key can open a page that reads the plan, or undo a step, so it ends the stroke first.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed: end_stroke()

func brush_index(key: String) -> int:
	if key=="measure": return brush.item_count-1
	if key in BRUSH_ORDER: return BRUSH_ORDER.find(key)
	for index in brush.item_count:
		if str(brush.get_item_metadata(index))==key: return index
	return -1

func brush_key() -> String:
	if brush.selected==brush.item_count-1: return "measure"
	return BRUSH_ORDER[brush.selected] if brush.selected<BRUSH_ORDER.size() else str(brush.get_item_metadata(brush.selected))

func use_tool(key: String) -> void:
	end_stroke()
	test.close()
	in_hand=key
	brush.select(brush_index("copy" if key.begins_with("saved:") else key))
	measure_start=Vector2i(-1,-1)
	moving=false
	grab=SitePlan.NOWHERE # a drag that goes on from here moves nothing
	grid.shift=Vector2i.ZERO
	stop_choosing()
	if key!="copy": grid.ghost=held_item(key)
	grid.ghost_kind="workers" if key=="person" else "stations"
	grid.just_placed=Rect2i()
	if key!="pick": grid.picked=[]
	grid.queue_redraw()
	show_note(grid.aimed_cell())
	show_details(grid.draft)

## Opens one group beside the plan and takes up its first tool.
func show_group(caption: String) -> void:
	for key in pages: pages[key].visible=key==caption
	for button in rail.get_children(): button.set_pressed_no_signal(button.name==caption)
	var choices: Array=GROUPS.filter(func(row): return row[0]==caption)[0][1]
	if not choices.is_empty(): pages[caption].find_children("Tool_*","Button",true,false)[0].button_pressed=true
	use_tool(choices[0][0] if not choices.is_empty() else "pick")
	link_focus()

## Tab leaves the plan for the open group, Shift+Tab for the list of groups. The arrow keys move inside the plan.
func link_focus() -> void:
	var opened: Button=rail.get_children().filter(func(button): return button.button_pressed)[0]
	var first: Button=pages.values().filter(func(page): return page.visible)[0].find_children("*","Button",true,false)[0]
	for tile in grid.get_children():
		tile.focus_next=tile.get_path_to(first)
		tile.focus_previous=tile.get_path_to(opened)

## A labelled tool button added to `parent`; `key` names the node for tests and keyboard navigation.
func tool_button(parent: Control, key: String, caption: String) -> Button:
	var button=Button.new()
	if not key.is_empty(): button.name=key
	button.text=caption
	parent.add_child(button)
	return button

## The settings of one group, in a page under the plan.
func tool_group(caption: String) -> HFlowContainer:
	var page=VBoxContainer.new()
	pages[caption]=page
	tray.get_child(0).add_child(page)
	var choices=HFlowContainer.new()
	page.add_child(choices)
	for row in GROUPS.filter(func(entry): return entry[0]==caption)[0][1]:
		var choice: Button=tool_button(choices,"Tool_"+row[0].replace(":","_"),row[1])
		choice.toggle_mode=true
		choice.button_group=tools
		choice.pressed.connect(func(): use_tool(row[0]))
	var open=Button.new()
	open.name=caption
	open.text=caption
	open.toggle_mode=true
	open.pressed.connect(func(): show_group(caption))
	rail.add_child(open)
	var row=HFlowContainer.new()
	pages[caption].add_child(row)
	return row

## The machines of the catalogue that the designer can place, step by step.
static func cards() -> Array:
	return Catalogue.machines().filter(func(machine): return int(machine.stage)<CARD_STAGES)

## A row of machine pictures: a press takes one up, a drag carries it onto the plan.
func build_machine_cards() -> void:
	var shelf=ScrollContainer.new()
	shelf.name="MachineCards"
	shelf.follow_focus=true
	shelf.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	shelf.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var line=HBoxContainer.new()
	pages["Machines"].add_child(line)
	var select: Control=pages["Machines"].get_child(0) # stays in view while the cards scroll
	select.reparent(line,false)
	select.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	select.custom_minimum_size.x=get_theme_default_font_size()*9.0
	line.add_child(shelf)
	card_row=HBoxContainer.new()
	shelf.add_child(card_row)
	used_heading=card_heading("Last used")
	saved_heading=card_heading("Saved groups")
	var stage: int=-1
	for machine in cards():
		if int(machine.stage)!=stage:
			stage=int(machine.stage)
			card_heading(Scenario.Model.TYPES[stage])
		var card: Button=part_card("Card_"+str(machine.id),"%s\n%s · %s" % [L.machine_name(machine),L.f("%d min",int(machine.minutes)),L.money(int(machine.cost))],MachineArt.texture(str(machine.id)),"machine:"+str(machine.id))
		card.set_meta("part",str(machine.name))
		card.tooltip_text=L.machine_capability(machine)
	card_order=card_row.get_children()
	show_saved_groups()

func card_heading(caption: String) -> Label:
	var heading=Label.new()
	heading.text=caption
	heading.add_theme_font_override("font",UiTheme.strong_font())
	card_row.add_child(heading)
	return heading

func part_card(id: String, caption: String, picture: Texture2D, key: String) -> Button:
	var card: Button=tool_button(card_row,id,caption)
	card.icon=picture
	card.add_theme_constant_override("icon_max_width",56)
	card.toggle_mode=true
	card.button_group=tools
	card.custom_minimum_size.y=64
	card.alignment=HORIZONTAL_ALIGNMENT_LEFT
	card.pressed.connect(func(): use_tool(key))
	card.gui_input.connect(func(event: InputEvent): carry(card,key,event))
	return card

## The groups of the library that the running floor uses too, each as a picture with its name.
func show_saved_groups() -> void:
	for old in card_order.filter(func(node): return str(node.get_meta("part","")).begins_with("saved:")):
		card_order.erase(old)
		card_row.remove_child(old)
		old.queue_free()
	var place: int=card_order.find(saved_heading)+1
	for saved in LayoutTools.load_library():
		var key: String="saved:"+saved.name
		var card: Button=part_card("Group","%s\n%s" % [saved.name,L.f("Machines: %d",saved.stations.size())],GroupPicture.new(saved),key)
		card.set_meta("part",key)
		card.set_meta("group",saved)
		card.tooltip_text=L.f("Saved group: %s",saved.name)
		card_order.insert(place,card)
		place+=1
	arrange_cards()

func arrange_cards() -> void:
	for index in card_order.size(): card_row.move_child(card_order[index],index)
	used_heading.visible=UsedParts.to_front(card_row,1)>0
	saved_heading.visible=str(card_row.get_child(saved_heading.get_index()+1).get_meta("part","")).begins_with("saved:")

## What was just placed goes to the front of the pictures, when it has one.
func remember_part(part: String) -> void:
	if not card_order.any(func(node): return node.get_meta("part","")==part): return
	UsedParts.add(part)
	arrange_cards()

## Dragging a card: the machine follows the pointer over the plan and stands where it is let go.
func carry(card: Button, key: String, event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT and not Rect2(Vector2.ZERO,card.size).has_point(event.position):
		if in_hand!=key:
			card.button_pressed=true
			use_tool(key)
		var before: Vector2i=grid.ghost_cell
		grid.ghost_cell=grid.cell_at(plan_point(card,event.position))
		if grid.ghost_cell!=before: show_note(grid.ghost_cell)
		grid.queue_redraw()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and grid.ghost_cell!=SitePlan.NOWHERE:
		var cell: Vector2i=grid.ghost_cell
		grid.ghost_cell=SitePlan.NOWHERE
		var over: bool=grid_scroll.get_global_rect().has_point(card.get_global_transform()*event.position)
		if over and grid.floor_or_wall(cell): edit_tile(cell)
		let_go()

## Back to the select tool; what was just placed stays picked.
func let_go() -> void:
	var placed: Array=grid.selected.items
	for button in tools.get_buttons():
		if button.name=="Tool_pick" and button.is_visible_in_tree(): button.button_pressed=true
	use_tool("pick")
	if not placed.is_empty(): select(placed)

func plan_point(from: Control, point: Vector2) -> Vector2:
	return grid.get_global_transform().affine_inverse()*(from.get_global_transform()*point)

## V14: every planner tool, in named groups under the plan.
func build_tool_groups() -> void:
	tool_group("Machines")
	build_machine_cards()
	var people=tool_group("People")
	var building=tool_group("Building")
	var areas=tool_group("Areas")
	var work=tool_group("Work")
	var equipment=tool_group("Goods")
	var checks=tool_group("Checks")
	var building_more=tool_group("Drawings")
	width_input=dimension(building,"Width",12)
	height_input=dimension(building,"Height",10)
	tile_size_input=dimension(building,"Tile size",4)
	tile_size_input.min_value=0
	tile_units=OptionButton.new()
	tile_units.name="TileUnits"
	tile_units.accessibility_name="Tile size units"
	tile_units.add_item("cm")
	tile_units.add_item("ft")
	imperial_tiles=Localization.feet
	tile_units.select(1 if imperial_tiles else 0)
	tile_units.item_selected.connect(change_tile_units)
	building.add_child(tile_units)
	tile_length_input=LineEdit.new()
	tile_length_input.name="TileLength"
	tile_length_input.placeholder_text="or type 10 ft 6 in"
	tile_length_input.accessibility_name="Tile size as a length with units"
	tile_length_input.custom_minimum_size.x=140
	tile_length_input.text_submitted.connect(type_tile_length)
	building.add_child(tile_length_input)
	show_tile_scale(0)
	lock_dimensions=CheckBox.new()
	lock_dimensions.name="LockDimensions"
	lock_dimensions.text="Lock dimensions"
	lock_dimensions.tooltip_text="Refuses changes to the floor size, tile size and underlay width until unticked."
	lock_dimensions.toggled.connect(set_dimension_lock)
	building.add_child(lock_dimensions)
	var apply: Button=tool_button(building,"ApplySiteSize","Apply size")
	apply.pressed.connect(resize_site)
	for kind in ["stations","links"]:
		var edit=Button.new()
		edit.text="Machines" if kind=="stations" else "Belts & handoffs"
		edit.pressed.connect(func(): open_equipment_editor(kind))
		equipment.add_child(edit)
	for kind in MachineServices.KINDS:
		var supply: Button=tool_button(equipment,"Tool_supply_"+kind,L.t("Supply: ")+L.t(MachineServices.KIND_NAMES[kind]).to_lower())
		supply.toggle_mode=true
		supply.button_group=tools
		supply.pressed.connect(func(): use_tool("supply:"+kind))
	var warehouse: Button=tool_button(equipment,"WarehouseSetup","Warehouse")
	warehouse.pressed.connect(func():
		var draft=read_draft()
		if not draft.is_empty(): Warehouse.open(self,draft,warehouse)
	)
	var layouts: Button=tool_button(building_more,"LayoutFiles","Layout files")
	layouts.pressed.connect(func(): LayoutFiles.open(self,layouts))
	var terrain: Button=tool_button(building_more,"TerrainSetup",Localization.t("Yards and ramps"))
	terrain.pressed.connect(func(): PlannerTerrainEditor.open(self,terrain))
	var events=Button.new()
	events.text="Event timeline"
	events.pressed.connect(open_event_editor)
	var basics: Button=tool_button(checks,"ScenarioBasics","Basics")
	basics.pressed.connect(func(): Basics.open(self,basics))
	var case_page: Button=tool_button(checks,"ScenarioCase","Case")
	case_page.pressed.connect(func(): CaseEditor.open(self,case_page))
	var calibrate: Button=tool_button(checks,"ScenarioCalibration","Calibrate")
	calibrate.pressed.connect(func(): CalibrationEditor.open(self,calibrate))
	var roster: Button=tool_button(people,"ScenarioRoster","Weekly roster")
	roster.pressed.connect(func(): ScenarioRosterEditor.open(self,roster))
	var preflight: Button=tool_button(checks,"OpenPreflight","Preflight")
	preflight.pressed.connect(func(): Preflight.open(self,preflight))
	work.add_child(events)
	var products: Button=tool_button(work,"ProductSetup","Products")
	products.pressed.connect(func():
		var draft=read_draft()
		if not draft.is_empty(): ProductEditor.open(self,draft,products)
	)
	var orders: Button=tool_button(work,"OpeningOrdersSetup","Orders")
	orders.pressed.connect(func():
		var draft=read_draft()
		if not draft.is_empty(): PartsEditor.open(self,draft,orders)
	)
	var supply_demand: Button=tool_button(work,"","Supply & demand")
	supply_demand.pressed.connect(func():
		var draft=read_draft()
		if not draft.is_empty(): SupplyDemand.open(self,draft,supply_demand)
	)
	var receiving: Button=tool_button(work,"ReceivingSetup","Receiving")
	receiving.pressed.connect(func():
		var draft=read_draft()
		if not draft.is_empty(): ReceivingEditor.open(self,draft,receiving)
	)
	var shipping: Button=tool_button(work,"ShippingSetup","Shipping")
	shipping.pressed.connect(func():
		var draft=read_draft()
		if not draft.is_empty(): ShippingEditor.open(self,draft,shipping)
	)
	var safety: Button=tool_button(work,"SafetySetup","Safety incidents")
	safety.pressed.connect(func():
		var draft=read_draft()
		if not draft.is_empty(): SafetyEditor.open(self,draft,safety)
	)
	var clearance: Button=tool_button(checks,"","Check clearance")
	clearance.pressed.connect(check_clearance)
	var equipment_route: Button=tool_button(checks,"","Check handling route")
	equipment_route.pressed.connect(check_handling_route)
	var floor_reference: Button=tool_button(building_more,"","Plan underlay")
	floor_reference.pressed.connect(open_underlay_settings)
	var area_templates: Button=tool_button(areas,"AreaTemplates","Area templates")
	area_templates.pressed.connect(open_area_templates)
	var area_rules: Button=tool_button(areas,"AreaRules","Area rules")
	area_rules.pressed.connect(open_area_rules)
	var rooms: Button=tool_button(building_more,"WorkRooms","Work rooms")
	rooms.pressed.connect(open_work_rooms)
	var equipment_templates: Button=tool_button(equipment,"EquipmentTemplates","Equipment templates")
	equipment_templates.pressed.connect(open_equipment_templates)
	var traffic: Button=tool_button(checks,"","Study traffic")
	traffic.pressed.connect(open_traffic_study)
	var aisle_rules: Button=tool_button(areas,"","Aisle rules")
	aisle_rules.pressed.connect(func(): open_aisle_rules(aisle_rules))
	aisle_limit=SpinBox.new()
	aisle_limit.max_value=8
	aisle_limit.custom_minimum_size.x=62
	aisle_limit.get_line_edit().accessibility_name="Entries per lane"
	aisle_limit.tooltip_text="Entries per lane in one simulated minute. Set tile width in Aisle rules. Zero is unlimited."
	aisle_limit.value_changed.connect(set_aisle_capacity)
	var aisle_label=Label.new()
	aisle_label.text="Entries/lane"
	aisle_label.tooltip_text=aisle_limit.tooltip_text
	areas.add_child(aisle_label)
	areas.add_child(aisle_limit)
	var legend=Label.new()
	legend.text="S storage · H handoff · A aisle"
	areas.add_child(legend)

## The plan as large as the page allows; what is picked and what is said stand beside it, the tools under it.
func build_plan_grid() -> void:
	rail=HFlowContainer.new()
	rail.name="Groups"
	var beside=VBoxContainer.new()
	var plan_tools=HFlowContainer.new()
	for row in [["ZoomOut","−","Zoom out",func(): zoom_plan(1.0/ZOOM_STEP,aimed_point())],["ZoomIn","+","Zoom in",func(): zoom_plan(ZOOM_STEP,aimed_point())],["WholeSite","Whole site","Shows the whole plan again (Home).",show_whole]]:
		var change: Button=tool_button(plan_tools,row[0],row[1])
		change.tooltip_text=row[2]
		if row[1].length()==1: change.accessibility_name=row[2]
		change.pressed.connect(row[3])
	undo_button=Button.new()
	undo_button.icon=FloorHud.rail_icon("Undo")
	undo_button.tooltip_text="Undo edit"
	undo_button.accessibility_name="Undo edit"
	undo_button.pressed.connect(func(): restore_draft(undo_drafts,redo_drafts,false))
	plan_tools.add_child(undo_button)
	redo_button=Button.new()
	redo_button.icon=FloorHud.rail_icon("Redo")
	redo_button.tooltip_text="Redo edit"
	redo_button.accessibility_name="Redo edit"
	redo_button.pressed.connect(func(): restore_draft(redo_drafts,undo_drafts,true))
	plan_tools.add_child(redo_button)
	source.text_changed.connect(func():
		update_draft_history()
		LayoutTest.keep(source.text))
	update_draft_history()
	dimension_summary=Label.new()
	dimension_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var work=HBoxContainer.new()
	work.size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_child(work)
	plan_view=Control.new()
	plan_view.custom_minimum_size.y=PLAN_HEIGHT
	plan_view.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	work.add_child(plan_view)
	grid_scroll=ScrollContainer.new()
	grid_scroll.follow_focus=true
	grid_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	plan_view.add_child(grid_scroll)
	grid=SitePlan.new()
	grid.underlay_drawing=draw_underlay
	grid.pointed.connect(point_at)
	grid.aimed.connect(func(): show_note(grid.aimed_cell()))
	grid.ghost_problem=ghost_problem
	grid.size_flags_horizontal=Control.SIZE_EXPAND|Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical=Control.SIZE_EXPAND|Control.SIZE_SHRINK_CENTER
	room=MarginContainer.new()
	room.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	room.size_flags_vertical=Control.SIZE_EXPAND_FILL
	grid_scroll.add_child(room)
	room.add_child(grid)
	grid_scroll.gui_input.connect(view_input)
	note=Label.new()
	note.name="TileNote"
	note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.max_lines_visible=3
	note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	note.add_theme_stylebox_override("normal",UiTheme.panel_style(UiTheme.CREAM,4,Color.TRANSPARENT,4,0))
	note.hide()
	plan_view.add_child(note)
	grid_scroll.resized.connect(func():
		if enlarged: set_room(grid_scroll.size/2.0)
		else: show_whole())
	work.add_child(beside)
	beside.add_child(plan_tools)
	side=ScrollContainer.new()
	side.follow_focus=true
	side.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	side.custom_minimum_size.x=get_theme_default_font_size()*17.0
	side.size_flags_vertical=Control.SIZE_EXPAND_FILL
	beside.add_child(side)
	var panel=VBoxContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var edge=MarginContainer.new() # keeps the words clear of the scroll bar
	edge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edge.add_theme_constant_override("margin_right",14)
	side.add_child(edge)
	edge.add_child(panel)
	details=VBoxContainer.new()
	details.name="Details"
	panel.add_child(details)
	feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	test=TestPanel.new(self)
	test.size_flags_vertical=Control.SIZE_EXPAND_FILL
	beside.add_child(test)
	beside.add_child(dimension_summary)
	beside.add_child(feedback)
	test_button=tool_button(beside,"TestLayout","Test this layout")
	test_button.theme_type_variation="AccentButton"
	test_button.tooltip_text="Plays one shift of this plan on a copy and compares it with your last version."
	test_button.pressed.connect(func(): test.start())
	add_child(test.strip)
	add_child(rail)
	tray=ScrollContainer.new()
	tray.name="Tray"
	tray.follow_focus=true
	tray.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	tray.custom_minimum_size.y=TRAY_HEIGHT
	add_child(tray)
	var shelf=VBoxContainer.new()
	shelf.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tray.add_child(shelf)

func open_underlay_settings() -> void:
	var dialog=AcceptDialog.new()
	dialog.title="Plan underlay"
	add_child(dialog)
	var body: VBoxContainer=RoomWorksUi.page(dialog)
	var hint=Label.new()
	hint.text="Enter the image's real width, or its span in tiles, then its offset and turn. OK saves the calibration with a scaled site; the image stays on this computer."
	hint.custom_minimum_size.x=380
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(hint)
	var fields=GridContainer.new()
	fields.columns=2
	body.add_child(fields)
	var inputs: Dictionary={}
	add_number(fields,inputs,"span_x","Span across",int(underlay_span.x),1,48)
	add_number(fields,inputs,"span_y","Span deep",int(underlay_span.y),1,48)
	add_number(fields,inputs,"offset_x","Offset across",int(underlay_offset.x),-24,24)
	add_number(fields,inputs,"offset_y","Offset deep",int(underlay_offset.y),-24,24)
	var real_width=LineEdit.new()
	real_width.name="UnderlayWidth"
	real_width.placeholder_text="Image width, e.g. 12 m"
	real_width.accessibility_name="Real width of the image"
	body.add_child(real_width)
	real_width.text_submitted.connect(func(text: String): hint.text=calibrate_underlay(text))
	var second=LineEdit.new()
	second.name="UnderlayCheck"
	second.placeholder_text="Check: image depth, e.g. 8 m"
	second.accessibility_name="A second known distance: real depth of the image"
	body.add_child(second)
	second.text_submitted.connect(func(text: String): hint.text=check_underlay(text))
	var turn=OptionButton.new()
	turn.name="UnderlayTurn"
	turn.accessibility_name="Image orientation"
	for degrees in [0,90,180,270]: turn.add_item(L.f("Turned %d°",[degrees]))
	turn.select(underlay_turns)
	turn.item_selected.connect(func(index: int): underlay_turns=index; grid.queue_redraw())
	body.add_child(turn)
	var floor_row=HFlowContainer.new()
	body.add_child(floor_row)
	var floor_inputs: Array=[]
	for caption in ["Floor width","Floor depth"]:
		var field=LineEdit.new()
		field.name=caption.replace(" ","")
		field.placeholder_text=caption+", e.g. 12 m"
		field.accessibility_name=caption
		floor_row.add_child(field)
		floor_inputs.append(field)
	var size_floor=Button.new()
	size_floor.name="SetFloorSize"
	size_floor.text="Set floor size"
	size_floor.pressed.connect(func(): hint.text=set_floor_size(floor_inputs[0].text,floor_inputs[1].text))
	floor_row.add_child(size_floor)
	for field in inputs.values():
		field.value_changed.connect(func(_value):
			underlay_span=Vector2(inputs.span_x.value,inputs.span_y.value)
			underlay_offset=Vector2(inputs.offset_x.value,inputs.offset_y.value)
			grid.queue_redraw()
		)
	var pick=Button.new()
	pick.name="LoadDrawing"
	pick.text="Load PNG or JPEG"
	body.add_child(pick)
	var picker=FileDialog.new()
	picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	picker.access=FileDialog.ACCESS_FILESYSTEM
	picker.filters=PackedStringArray(["*.png,*.jpg,*.jpeg ; Plan images"])
	dialog.add_child(picker)
	var loaded=func(error: String):
		if not error.is_empty(): hint.text=Sound.refused(self,error)
		else: dialog.hide(); dialog.queue_free()
	pick.pressed.connect(func():
		if not OS.has_feature("web"): picker.popup_centered_ratio(0.65)
		else: Exchange.open_picture(dialog,MAX_DRAWING,func(chosen: Dictionary): loaded.call(chosen.error if chosen.has("error") else use_underlay(chosen.name,chosen.bytes))) # #1953
	)
	picker.file_selected.connect(func(path): loaded.call(load_underlay(path)))
	var clear=Button.new()
	clear.text="Clear underlay"
	clear.disabled=underlay==null
	clear.pressed.connect(func():
		underlay=null
		underlay_file=""
		var draft=read_draft()
		if not draft.is_empty() and draft.site.has("underlay"):
			draft.site.erase("underlay")
			write_draft(draft)
		draw_grid()
		dialog.queue_free()
	)
	body.add_child(clear)
	dialog.confirmed.connect(func(): store_underlay(); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

## Exact tile length in tenths of a millimetre, or 0 on an unscaled site.
func site_tile_tenths(site: Dictionary) -> int:
	if not Units.whole(site.get("tile_cm"),25,500): return 0
	return int(site.get("tile_tenths",int(site.tile_cm)*100))

## #16: a typed real width sets the image's span from the site's own tile length; depth follows the picture.
func calibrate_underlay(text: String) -> String:
	var draft=read_draft()
	if not draft.is_empty() and draft.site.get("locked",false): return Sound.refused(self,LOCKED)
	var tile: int=0 if draft.is_empty() else site_tile_tenths(draft.site)
	var parsed: Dictionary=LengthBox.typed(text)
	if parsed.has("error"): return Sound.refused(self,Localization.t(parsed.error))
	if tile<=0 or underlay==null or int(parsed.tenths)<=0: return Sound.refused(self,"Load an image and set the tile size first.")
	var across: float=float(parsed.tenths)/tile
	underlay_span=Vector2(across,across*underlay.get_height()/underlay.get_width())
	grid.queue_redraw()
	return L.f("The image spans %.2f × %.2f tiles.",[underlay_span.x,underlay_span.y])

## Whole tiles that cover the measured lengths, saying how much each was rounded up.
const LOCKED="Dimensions are locked. Untick Lock dimensions to change them."

func set_dimension_lock(locked: bool) -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	if locked: draft.site.locked=true
	else: draft.site.erase("locked")
	write_draft(draft)

func set_floor_size(width_text: String, depth_text: String) -> String:
	var draft=read_draft()
	if not draft.is_empty() and draft.site.get("locked",false): return Sound.refused(self,LOCKED)
	var tile: int=0 if draft.is_empty() else site_tile_tenths(draft.site)
	if tile<=0: return Sound.refused(self,"Set the tile size and apply it first.")
	var tiles: Array=[]
	var over: Array=[]
	for text in [width_text,depth_text]:
		var parsed: Dictionary=LengthBox.typed(text)
		if parsed.has("error"): return Sound.refused(self,Localization.t(parsed.error))
		var count: int=ceili(float(parsed.tenths)/tile)
		if count<Scenario.Model.MIN_SITE_SIZE or count>Scenario.Model.MAX_SITE_SIZE:
			return Sound.refused(self,L.f("Each side must be %d to %d tiles; choose another tile size.",[Scenario.Model.MIN_SITE_SIZE,Scenario.Model.MAX_SITE_SIZE]))
		tiles.append(count)
		over.append(count*tile-int(parsed.tenths))
	width_input.value=tiles[0]
	height_input.value=tiles[1]
	resize_site()
	return L.f("Floor set to %d × %d tiles. Rounded up by %s across and %s deep.",[tiles[0],tiles[1],LengthBox.shown(over[0]),LengthBox.shown(over[1])])

func store_underlay() -> void:
	var draft=read_draft()
	if draft.is_empty() or underlay==null or underlay_file.is_empty(): return
	var tile: int=site_tile_tenths(draft.site)
	if tile<=0:
		feedback.text=Sound.refused(self,"Set a tile size to save the underlay with the site.")
		return
	draft.site.underlay={"image":underlay_file,"width_tenths":roundi(underlay_span.x*tile),"depth_tenths":roundi(underlay_span.y*tile),
		"offset":[int(underlay_offset.x),int(underlay_offset.y)],"turns":underlay_turns}
	write_draft(draft)

## Restores a saved calibration, and the image too when this computer has it.
func restore_underlay(site: Dictionary) -> void:
	if not site.has("underlay") or not Units.valid_underlay(site): return
	var saved: Dictionary=site.underlay
	var tile: float=site_tile_tenths(site)
	underlay_span=Vector2(int(saved.width_tenths)/tile,int(saved.depth_tenths)/tile)
	underlay_offset=Vector2(int(saved.offset[0]),int(saved.offset[1]))
	underlay_turns=int(saved.turns)
	if underlay_file!=saved.image:
		underlay=null
		underlay_file=saved.image
		if FileAccess.file_exists(UNDERLAY_DIR+underlay_file): load_underlay(UNDERLAY_DIR+underlay_file,false)

## HF-20: a second known distance, not used for scaling, says whether the calibration can be trusted.
func check_underlay(text: String) -> String:
	var draft=read_draft()
	var tile: int=0 if draft.is_empty() else site_tile_tenths(draft.site)
	var parsed: Dictionary=LengthBox.typed(text)
	if parsed.has("error"): return Sound.refused(self,Localization.t(parsed.error))
	if tile<=0 or underlay==null or int(parsed.tenths)<=0: return Sound.refused(self,"Load an image and set the tile size first.")
	var apart: float=absf(underlay_span.y*tile-int(parsed.tenths))*100.0/int(parsed.tenths)
	var verdict: String=L.f("The image reads %s deep; you measured %s (%.1f%% apart).",[LengthBox.shown(roundi(underlay_span.y*tile)),LengthBox.shown(int(parsed.tenths)),apart])
	return verdict+" "+Localization.t("The calibration holds." if apart<=2.0 else "Check the width again, or the picture is stretched or skewed.")

## A tool dialog that stays open on OK until its action succeeds; its first child is the content column.
func tool_dialog(caption: String, ok_text: String) -> ConfirmationDialog:
	var dialog=ConfirmationDialog.new()
	dialog.title=caption
	dialog.ok_button_text=ok_text
	dialog.dialog_hide_on_ok=false
	add_child(dialog)
	dialog.add_child(VBoxContainer.new())
	return dialog

## Left and top tile inputs, in a four-column grid added to `body`.
func anchor_fields(body: Control, inputs: Dictionary) -> GridContainer:
	var fields=GridContainer.new()
	fields.columns=4
	body.add_child(fields)
	add_number(fields,inputs,"anchor_x","Left tile",0,0,23)
	add_number(fields,inputs,"anchor_y","Top tile",0,0,23)
	return fields

func open_area_templates() -> void:
	var dialog: ConfirmationDialog=tool_dialog("Area templates","Place area")
	var body: VBoxContainer=dialog.get_child(0)
	var picker=OptionButton.new()
	body.add_child(picker)
	for area in AreaTemplates.AREAS:
		picker.add_item(L.f("%s · %d × %d tiles · %s",[L.t(area[0]),area[1],area[2],L.t(Zones.LABELS[area[3]])]))
	var inputs: Dictionary={}
	anchor_fields(body,inputs)
	var rotate=CheckBox.new()
	rotate.text="Rotate 90°"
	body.add_child(rotate)
	var note=Label.new()
	note.custom_minimum_size.x=450
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.text="Place a marked storage, handoff or aisle area. Set up racks, appointments and permissions with their separate controls."
	body.add_child(note)
	dialog.confirmed.connect(func():
		var draft=read_draft()
		if draft.is_empty():
			note.text=feedback.text
			return
		var spot=Vector2i(int(inputs.anchor_x.value),int(inputs.anchor_y.value))
		var result=AreaTemplates.apply(draft,picker.selected,spot,rotate.button_pressed)
		if result.has("error"):
			note.text=Sound.refused(self,result.error)
			return
		write_draft(result.draft)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

## HF-22: what each named area may hold, how much, and who may work there.
func open_area_rules() -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	if draft.site.get("areas",[]).is_empty():
		feedback.text=Sound.refused(self,"Place an area from Area templates first.")
		return
	var dialog: ConfirmationDialog=tool_dialog("Area rules","Save rules")
	var body: VBoxContainer=dialog.get_child(0)
	var picker=OptionButton.new()
	picker.name="Area"
	for area in draft.site.areas: picker.add_item(str(area.name))
	body.add_child(picker)
	var stock=OptionButton.new()
	stock.name="AreaStock"
	for key in SiteAreas.STOCK: stock.add_item(SiteAreas.STOCK_NAMES[key])
	body.add_child(stock)
	var fields=GridContainer.new()
	fields.columns=2
	body.add_child(fields)
	var inputs: Dictionary={}
	add_number(fields,inputs,"capacity","Capacity in batches (0 is unlimited)",0,0,99)
	var lead=CheckBox.new()
	lead.name="AreaLeadOnly"
	lead.text="Lead only"
	body.add_child(lead)
	var vehicles=CheckBox.new()
	vehicles.name="AreaVehicles"
	vehicles.text="Vehicles allowed"
	body.add_child(vehicles)
	var remove=CheckBox.new()
	remove.text="Remove this area's rules"
	body.add_child(remove)
	var show=func(index: int):
		var area: Dictionary=draft.site.areas[index]
		stock.select(SiteAreas.STOCK.find(area.stock))
		inputs.capacity.value=int(area.capacity)
		lead.button_pressed=area.access=="lead"
		vehicles.button_pressed=area.vehicles
	picker.item_selected.connect(show)
	show.call(0)
	dialog.confirmed.connect(func():
		var latest=read_draft()
		if latest.is_empty(): return
		if remove.button_pressed: latest.site.areas.remove_at(picker.selected)
		else: latest.site.areas[picker.selected].merge({"stock":SiteAreas.STOCK[stock.selected],"capacity":int(inputs.capacity.value),
			"access":"lead" if lead.button_pressed else "anyone","vehicles":vehicles.button_pressed},true)
		write_draft(latest)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func open_equipment_templates() -> void:
	var dialog: ConfirmationDialog=tool_dialog("Equipment templates","Apply template")
	var body: VBoxContainer=dialog.get_child(0)
	var category=OptionButton.new()
	category.add_item("Process stations")
	category.add_item("Handling and support")
	body.add_child(category)
	var picker=OptionButton.new()
	body.add_child(picker)
	var inputs: Dictionary={}
	var fields: GridContainer=anchor_fields(body,inputs)
	var turn=OptionButton.new()
	for angle in [0,90,180,270]: turn.add_item("%d°" % angle)
	body.add_child(turn)
	var note=Label.new()
	note.custom_minimum_size.x=465
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)
	var show_details=func(index: int):
		var support=category.selected==1
		var list=EquipmentTemplates.SUPPORT if support else EquipmentTemplates.all_process()
		var spec: Array=list[index]
		fields.visible=not support or spec[1]=="rack"
		turn.visible=not support
		if not support:
			note.text=L.f("%s · %d × %d tiles · %d min · fits up to %d kg / %d cm · buffer %d.",[
				L.t(Scenario.Model.TYPES[spec[1]]),spec[2],spec[3],spec[4],spec[5],spec[6],spec[7]])
		elif spec[1]=="rack": note.text=L.f("Adds a rack with capacity for %d stock units.",spec[2])
		elif spec[1]=="cart":
			note.text=L.f("Replaces the outbound cart. Capacity %d kg, width %d cm, speed %d min per tile.",[spec[2],spec[3],spec[4]])
		else:
			note.text=L.f("Sets the %s packing profile to %d kg / %d cm and %d min per batch.",[spec[2],spec[3],spec[4],spec[5]])
		note.text+=L.t(" Example game parameters.")
	var populate=func(index: int):
		picker.clear()
		for spec in EquipmentTemplates.SUPPORT if index==1 else EquipmentTemplates.all_process(): picker.add_item(spec[0])
		show_details.call(0)
	category.item_selected.connect(populate)
	picker.item_selected.connect(show_details)
	populate.call(0)
	dialog.confirmed.connect(func():
		var draft=read_draft()
		if draft.is_empty():
			note.text=feedback.text
			return
		var cell=Vector2i(int(inputs.anchor_x.value),int(inputs.anchor_y.value))
		var result=EquipmentTemplates.apply(draft,picker.selected,category.selected==1,cell,turn.selected)
		if result.has("error"):
			note.text=Sound.refused(self,result.error)
			return
		write_draft(result.draft)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

## What the Work rooms form has no field for stays: the kind of a room, and its shape, doors and windows while its walls stand.
static func keep_unshown(old: Dictionary, room: Dictionary) -> void:
	var stands: bool=range(4).all(func(side): return int(old.bounds[side])==int(room.bounds[side]))
	for key in old:
		if not room.has(key) and key!="purpose" and (stands or key not in ["tiles","doors","windows"]): room[key]=old[key]

func open_work_rooms() -> void:
	var dialog: ConfirmationDialog=tool_dialog("Work rooms","Save room")
	var body: VBoxContainer=dialog.get_child(0)
	var picker=OptionButton.new()
	body.add_child(picker)
	var name_input=LineEdit.new()
	name_input.placeholder_text="Room name"
	name_input.max_length=40
	body.add_child(name_input)
	var fields=GridContainer.new()
	fields.columns=4
	body.add_child(fields)
	var inputs: Dictionary={}
	add_number(fields,inputs,"room_x","Left tile",0,0,23)
	add_number(fields,inputs,"room_y","Top tile",0,0,23)
	add_number(fields,inputs,"room_width","Width",2,1,24)
	add_number(fields,inputs,"room_height","Depth",2,1,24)
	add_number(fields,inputs,"room_capacity","Crew capacity",1,1,16)
	var access=OptionButton.new()
	access.add_item("Qualified crew")
	access.add_item("Designated lead only")
	access.add_item("Break room")
	access.add_item("Purchasing office")
	body.add_child(access)
	var remove=Button.new()
	remove.text="Remove selected room"
	body.add_child(remove)
	var note=Label.new()
	note.custom_minimum_size.x=460
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.text="Room rules govern active machine assignments within the marked service tiles."
	body.add_child(note)
	var opening=read_draft()
	if opening.is_empty():
		dialog.queue_free()
		return
	var records: Array=opening.site.get("rooms",[]).duplicate(true)
	var original=source.text
	picker.add_item("New room")
	for room in records: picker.add_item(room.name)
	remove.disabled=true
	picker.item_selected.connect(func(index):
		var room: Dictionary=records[index-1] if index>0 else {}
		var bounds: Array=room.get("bounds",[0,0,2,2])
		name_input.text=room.get("name","")
		inputs.room_x.value=bounds[0]
		inputs.room_y.value=bounds[1]
		inputs.room_width.value=bounds[2]
		inputs.room_height.value=bounds[3]
		inputs.room_capacity.value=room.get("capacity",1)
		access.select(["qualified","lead","break","office"].find(room.get("access","qualified") if room.get("purpose","work")=="work" else room.purpose))
		remove.disabled=index==0
	)
	var save_rooms=func(updated: Array):
		if source.text!=original:
			note.text=Sound.refused(self,"The plan changed. Reopen Work rooms to edit the current plan.")
			return
		var candidate=opening.duplicate(true)
		if updated.is_empty(): candidate.site.erase("rooms")
		else: candidate.site.rooms=updated
		var result=Scenario.parse(JSON.stringify(candidate))
		if result.has("error"):
			note.text=Sound.refused(self,result.error)
			return
		write_draft(candidate)
		dialog.queue_free()
	remove.pressed.connect(func():
		var updated=records.duplicate()
		updated.remove_at(picker.selected-1)
		save_rooms.call(updated)
	)
	dialog.confirmed.connect(func():
		var updated=records.duplicate()
		var room={"name":name_input.text.strip_edges(),"bounds":[
			int(inputs.room_x.value),int(inputs.room_y.value),int(inputs.room_width.value),int(inputs.room_height.value)],
			"capacity":int(inputs.room_capacity.value),"access":"lead" if access.selected==1 else "qualified"}
		if access.selected==2: room.purpose="break"
		if access.selected==3: room.purpose="office"
		if picker.selected>0: keep_unshown(records[picker.selected-1],room)
		if picker.selected==0: updated.append(room)
		else: updated[picker.selected-1]=room
		save_rooms.call(updated)
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func load_underlay(path: String, redraw: bool=true) -> String:
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_DRAWING: return Exchange.PICTURE_TOO_LARGE
	return use_underlay(path.get_file(),file.get_buffer(file.get_length()),redraw,not path.begins_with(UNDERLAY_DIR))

## A drawing from a file or from the browser (#1953): the same limits for both, checked before anything is decoded.
func use_underlay(file_name: String, bytes: PackedByteArray, redraw: bool=true, store: bool=true) -> String:
	if bytes.size()>MAX_DRAWING: return Exchange.PICTURE_TOO_LARGE
	var drawing: Dictionary=PictureFile.read(bytes,DRAWING_SIDE)
	if drawing.has("error"): return "Choose an image no larger than 4096 × 4096." if drawing.error=="size" else "This image could not be opened. Choose a valid PNG or JPEG."
	underlay=ImageTexture.create_from_image(drawing.image)
	var kept_name: String=file_name.get_file().validate_filename()
	if kept_name.length()>120: kept_name=kept_name.get_basename().left(100)+"."+kept_name.get_extension().left(10) # the longest name a plan may hold
	if store: kept_name=free_name(kept_name,bytes)
	underlay_file=kept_name
	var draft: Dictionary=read_draft() if store else {}
	if not draft.is_empty() and draft.site.has("underlay") and Units.valid_underlay(draft.site):
		# The plan names its drawing, and every redraw brings that one back: it takes the new one, as wide as the old.
		draft.site.underlay.image=kept_name
		draft.site.underlay.depth_tenths=clampi(roundi(float(draft.site.underlay.width_tenths)*drawing.image.get_height()/drawing.image.get_width()),1,Units.MAX_TENTHS)
		write_draft(draft)
	if redraw: draw_grid()
	if store:
		DirAccess.make_dir_recursive_absolute(UNDERLAY_DIR)
		var path: String=UNDERLAY_DIR+kept_name
		if FileAccess.get_file_as_bytes(path)==bytes or write_whole(path,bytes): stored.call(get_tree(),path,drawing_kept)
		else: drawing_kept(false)
	return ""

## Writes the file and reads it back. Half a file is not left behind.
static func write_whole(path: String, bytes: PackedByteArray) -> bool:
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(path)==bytes: return true
	DirAccess.remove_absolute(path)
	return false

## The name under which this drawing can be kept: plans name their drawing, so a file with another picture is never replaced.
## A file that is no readable picture, left by a write that failed, counts as free.
func free_name(wanted: String, bytes: PackedByteArray) -> String:
	var found: String=wanted
	var number: int=2
	while FileAccess.file_exists(UNDERLAY_DIR+found):
		var there: PackedByteArray=FileAccess.get_file_as_bytes(UNDERLAY_DIR+found)
		if there==bytes or PictureFile.read(there,DRAWING_SIDE).has("error"): break
		found="%s_%d.%s" % [wanted.get_basename().left(100),number,wanted.get_extension().left(10)]
		number+=1
	return found

func drawing_kept(stays: bool) -> void:
	if not stays: feedback.text=Sound.refused(self,"The drawing is in use now, but it could not be stored. Load it again next time.")

func draw_underlay() -> void:
	if underlay==null: return
	var turned: bool=underlay_turns%2==1
	# A quarter turn keeps the same top-left corner and swaps the image's sides.
	var size: Vector2=Vector2(underlay_span.y,underlay_span.x) if turned else underlay_span
	var tiles=Transform2D(Vector2(SitePlan.HALF.x,SitePlan.HALF.y)*grid.zoom,Vector2(-SitePlan.HALF.x,SitePlan.HALF.y)*grid.zoom,grid.iso(Vector2(-0.5,-0.5)))
	grid.draw_set_transform_matrix(tiles*Transform2D(underlay_turns*PI/2.0,underlay_offset+size/2.0))
	grid.draw_texture_rect(underlay,Rect2(-underlay_span/2.0,underlay_span),false,Color(1,1,1,0.72))
	grid.draw_set_transform(Vector2.ZERO)

func preflight_action_label(issue: Dictionary) -> String:
	match issue.action:
		"stations": return "Review machine"
		"links": return "Review belt or handoff"
		"orders": return "Open Orders"
		"warehouse": return "Open Warehouse"
		"receiving": return "Open Receiving"
		"shipping": return "Open Shipping"
		"safety": return "Open Safety incidents"
		"floor": return "Review floor"
		"people": return "Move onto the floor"
		"basics": return "Open Basics"
	return "Review scenario text"

func review_preflight_issue(issue: Dictionary) -> void:
	feedback.text=""
	highlight_preflight_tile(issue.tile)
	if issue.action=="people":
		var draft=read_draft()
		if draft.is_empty(): return
		var moved: String=moved_inside(draft)
		write_draft(draft)
		feedback.text=moved
		return
	if issue.action in ["stations","links"]:
		open_equipment_editor(issue.action,issue.index)
	else:
		var button_name: String={"orders":"OpeningOrdersSetup","warehouse":"WarehouseSetup","receiving":"ReceivingSetup",
			"shipping":"ShippingSetup","safety":"SafetySetup","basics":"ScenarioBasics"}.get(issue.action,"")
		if not button_name.is_empty():
			var button: Button=find_child(button_name,true,false)
			button.pressed.emit()
		elif not is_instance_valid(preflight_target):
			var shown: BaseButton=find_child("EditScenarioText",true,false)
			if shown!=null: shown.button_pressed=true # T-115: the text is folded away, so focus alone showed nothing
			source.grab_focus()
	var existing=feedback.text
	feedback.text=issue.text if existing.is_empty() else existing

func highlight_preflight_tile(cell: Vector2i) -> void:
	preflight_target=null
	preflight_tile=cell
	grid.marked=cell
	grid.queue_redraw()
	if not grid.floor_or_wall(cell): return
	preflight_target=grid.tile_at(cell)
	preflight_target.grab_focus()
	if not get_tree().process_frame.is_connected(centre_tile): get_tree().process_frame.connect(centre_tile,CONNECT_ONE_SHOT)

## PX-040: put a preflight tile in the middle of the grid view (as far as the grid's edges allow), once the
## frame's layout has settled so follow_focus cannot pull it back to an edge.
func centre_tile() -> void:
	var tile: Control=preflight_target
	if not is_instance_valid(tile) or not is_instance_valid(grid_scroll): return
	var offset: Vector2=tile.get_global_rect().get_center()-grid_scroll.get_global_rect().get_center()
	grid_scroll.scroll_horizontal+=int(offset.x)
	grid_scroll.scroll_vertical+=int(offset.y)

func set_aisle_capacity(value: float) -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	if not draft.get("site") is Dictionary: return
	if value==0: draft.site.erase("aisle_capacity")
	else: draft.site.aisle_capacity=int(value)
	write_draft(draft)

func open_aisle_rules(opener: Control=null) -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var site: Dictionary=draft.site
	var parsed=Zones.parse(site)
	if parsed.has("error"):
		feedback.text=Sound.refused(self,parsed.error)
		return
	var aisles: Array=parsed.zones.get("aisle",[])
	if aisles.is_empty():
		feedback.text=Sound.refused(self,"Choose Paint aisle and mark floor tiles before setting their rules.")
		return
	if parsed.aisle_rules.is_empty(): site.erase("aisle_rules")
	else: site.aisle_rules=parsed.aisle_rules
	var dialog: ConfirmationDialog=tool_dialog("Aisle direction and width","Apply rules")
	var body: VBoxContainer=dialog.get_child(0)
	var hint=Label.new()
	hint.custom_minimum_size.x=520
	hint.size.x=520
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint.text="Set the direction for entering and leaving each marked tile. Use Paint mode to apply the same direction and lane count to several tiles."
	body.add_child(hint)
	var controls=HBoxContainer.new()
	body.add_child(controls)
	var direction=OptionButton.new()
	direction.name="Direction"
	for label in ["Both ways","East →","West ←","South ↓","North ↑"]: direction.add_item(label)
	controls.add_child(direction)
	var lanes=SpinBox.new()
	lanes.name="Lanes"
	lanes.prefix="Lanes "
	lanes.custom_minimum_size.x=90
	lanes.min_value=1
	lanes.max_value=6
	controls.add_child(lanes)
	var paint=CheckButton.new()
	paint.name="Paint"
	paint.text="Paint mode"
	controls.add_child(paint)
	var reset=Button.new()
	reset.name="Reset"
	reset.text="Reset selected"
	controls.add_child(reset)
	var summary=Label.new()
	summary.name="Summary"
	body.add_child(summary)
	var rules: Dictionary={}
	for rule in parsed.aisle_rules:
		rules[Vector2i(int(rule.tile[0]),int(rule.tile[1]))]=rule
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(520,230)
	body.add_child(scroll)
	var tiles=GridContainer.new()
	tiles.name="AisleTiles"
	tiles.columns=int(site.width)
	scroll.add_child(tiles)
	var error=Label.new()
	error.name="Error"
	error.size.x=520
	error.custom_minimum_size.x=520
	error.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(error)
	var state={"tile":Vector2i(int(aisles[0][0]),int(aisles[0][1]))}
	var points: Dictionary={}
	var capacity=site.get("aisle_capacity",0)
	var rate: int=int(capacity) if capacity is float or capacity is int else 0
	var show_tile=func(cell: Vector2i):
		var button: Button=points[cell]
		var rule=rules.get(cell,{"direction":"both","width":1})
		button.set_pressed_no_signal(cell==state.tile)
		button.text=AISLE_SYMBOLS[rule.direction]+str(rule.width)
		button.tooltip_text=L.f("Tile (%d, %d) · %s · %d lane(s)",[cell.x,cell.y,L.t(rule.direction),rule.width])
	var show_selection=func():
		var cell: Vector2i=state.tile
		var rule=rules.get(cell,{"direction":"both","width":1})
		if not paint.button_pressed:
			direction.select(AISLE_DIRECTIONS.find(rule.direction))
			lanes.set_value_no_signal(rule.width)
		var limit: String=L.t("Unlimited entries") if rate==0 else L.f("%d entries/min",rate*rule.width)
		summary.text=L.f("Tile (%d, %d) · %s · %d %s · %s",[
			cell.x,cell.y,L.t("Both ways") if rule.direction=="both" else L.t(rule.direction).capitalize(),rule.width,L.t("lane" if rule.width==1 else "lanes"),limit])
		show_tile.call(cell)
	var save_selection=func():
		var cell: Vector2i=state.tile
		Zones.set_rule(site,cell,AISLE_DIRECTIONS[direction.selected],int(lanes.value))
		rules[cell]=Zones.rule_at(site,cell)
		error.text=""
		show_selection.call()
	var marked=Zones.tiles({"zones":parsed.zones})
	for y in int(site.height):
		for x in int(site.width):
			var cell=Vector2i(x,y)
			var tile=Button.new()
			tile.custom_minimum_size=Vector2(27,22)
			tile.text="·" if x<str(site.mask[y]).length() and site.mask[y][x]=="." else "×"
			tile.disabled=marked.get(cell)!="aisle"
			tile.toggle_mode=not tile.disabled
			if not tile.disabled:
				points[cell]=tile
				show_tile.call(cell)
				tile.pressed.connect(func():
					var previous: Vector2i=state.tile
					state.tile=cell
					show_tile.call(previous)
					if paint.button_pressed: save_selection.call()
					else: show_selection.call()
				)
			tiles.add_child(tile)
	direction.item_selected.connect(func(_index):
		if not paint.button_pressed: save_selection.call()
	)
	lanes.value_changed.connect(func(_value):
		if not paint.button_pressed: save_selection.call()
	)
	paint.toggled.connect(func(_enabled): show_selection.call())
	reset.pressed.connect(func():
		Zones.set_rule(site,state.tile,"both",1)
		rules.erase(state.tile)
		error.text=""
		show_selection.call()
	)
	var close=func():
		dialog.hide()
		dialog.queue_free()
		if is_instance_valid(opener): opener.call_deferred("grab_focus")
	dialog.confirmed.connect(func():
		var result=Scenario.parse(JSON.stringify(draft))
		if result.has("error"):
			error.text=Sound.refused(self,result.error)
			if result.error.contains("connected") or result.error.contains("unreachable"):
				error.text+=L.t(" Reset a one-way tile or leave a return route.")
			return
		write_draft(draft)
		close.call()
	)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	show_selection.call()
	dialog.popup_centered(Vector2i(620,405))
	var selected: Button=points[state.tile]
	selected.grab_focus()
	scroll.ensure_control_visible.call_deferred(selected)

## Re-reads the site's zone rules after an edit; false after showing why they do not parse.
func refresh_zones(site: Dictionary) -> bool:
	var zone_result=Zones.parse(site)
	if zone_result.has("error"):
		feedback.text=Sound.refused(self,zone_result.error)
		return false
	if not zone_result.zones.is_empty(): site.zones=zone_result.zones
	else: site.erase("zones")
	return true

func open_traffic_study() -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var result=Scenario.parse(JSON.stringify(draft))
	if result.has("error"):
		feedback.text=Sound.refused(self,result.error)
		return
	var model=result.model
	var dialog=AcceptDialog.new()
	dialog.title="Factory traffic study"
	dialog.ok_button_text="Close"
	dialog.size=Vector2i(660,670)
	add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var options=HBoxContainer.new()
	body.add_child(options)
	var duration=Label.new()
	duration.text="Study duration (min)"
	options.add_child(duration)
	var horizon=SpinBox.new()
	horizon.custom_minimum_size.x=84
	horizon.min_value=1
	horizon.max_value=Scenario.Model.SHIFT_LENGTH
	horizon.value=120
	options.add_child(horizon)
	var measure=Button.new()
	measure.text="Run study"
	options.add_child(measure)
	var layer=OptionButton.new()
	layer.add_item("Combined map")
	layer.add_item("Walking routes")
	layer.add_item("Belts and aisles")
	layer.add_item("Hotspots")
	options.add_child(layer)
	var summary=Label.new()
	summary.custom_minimum_size.x=550
	summary.size.x=550
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(summary)
	var legend=Label.new()
	legend.custom_minimum_size.x=550
	legend.size.x=550
	legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	legend.text="P unladen · M loaded · X shared walking · ! overlap or opposing moves\nB belt · E terminal · C shared terminal · # belt on marked aisle · Q output wait · W aisle wait"
	body.add_child(legend)
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(540,240)
	body.add_child(scroll)
	var tiles=GridContainer.new()
	tiles.columns=model.site_width()
	scroll.add_child(tiles)
	var detail=Label.new()
	detail.custom_minimum_size.x=550
	detail.size.x=550
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(detail)
	var review=HBoxContainer.new()
	body.add_child(review)
	var hotspot=OptionButton.new()
	hotspot.custom_minimum_size.x=230
	review.add_child(hotspot)
	var keep=Button.new()
	keep.text="Keep layout as reference"
	review.add_child(keep)
	var clear_reference=Button.new()
	clear_reference.text="Clear reference"
	review.add_child(clear_reference)
	var comparison=Label.new()
	comparison.custom_minimum_size.x=550
	comparison.size.x=550
	comparison.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(comparison)
	var waits=OptionButton.new()
	waits.name="OpenWait"
	waits.accessibility_name="Open the event behind a wait"
	waits.clip_text=true
	waits.custom_minimum_size.x=550
	body.add_child(waits)
	var painted=Zones.tiles(model.s.site)
	var belts=Traffic.belt_tiles(model)
	var analysis: Dictionary={}
	var buttons: Dictionary={}
	for y in model.site_height():
		for x in model.site_width():
			var cell=Vector2i(x,y)
			var tile=Button.new()
			tile.custom_minimum_size=Vector2(22,22)
			tile.pressed.connect(func(): detail.text=traffic_tile_detail(cell,analysis,painted))
			tiles.add_child(tile)
			buttons[cell]=tile
	var repaint=func():
		for cell in buttons:
			var button: Button=buttons[cell]
			button.text=traffic_symbol(cell,analysis,painted,belts,model,layer.selected)
			button.tooltip_text=traffic_tile_detail(cell,analysis,painted)
	hotspot.item_selected.connect(func(index: int):
		if index==0: return
		var cell: Vector2i=hotspot.get_item_metadata(index)
		var tile: Button=buttons[cell]
		detail.text=traffic_tile_detail(cell,analysis,painted)
		tile.grab_focus()
		scroll.ensure_control_visible(tile)
	)
	waits.item_selected.connect(func(index: int):
		if index==0: return
		var wait: Dictionary=analysis.waits[index-1]
		detail.text=Traffic.wait_text(wait)
		if buttons.has(wait.cell): scroll.ensure_control_visible(buttons[wait.cell])
	)
	var run=func():
		analysis.clear()
		analysis.merge(Traffic.analyze(model,int(horizon.value)))
		summary.text=L.f("%d simulated minutes · %d delivered (%d on time)\n%d unladen / %d loaded steps · %d opposing crossings (%d loaded/unladen)\n%d belt batch-minutes · %d worker-minutes at %d active terminals\n%d station-block minutes · %d belt-buffer wait minutes\nMarked aisle tiles blocked by belts: %d",[
			analysis.minutes,analysis.delivered,analysis.on_time,analysis.unladen_steps,analysis.material_steps,analysis.crossings,analysis.mixed_crossings,
			analysis.belt_batch_minutes,analysis.terminal_worker_minutes,analysis.terminal_overlap_tiles,
			analysis.station_block_minutes,analysis.belt_buffer_minutes,analysis.blocked_aisle_tiles])
		detail.text=L.f("Shared space indicates potential conflict. Aisle entries per lane/min: %s. Aisle delay: %d worker-minutes.",[
			str(analysis.aisle_capacity) if analysis.aisle_capacity>0 else L.t("unlimited"),analysis.aisle_wait_minutes])
		hotspot.clear()
		hotspot.add_item("Jump to hotspot")
		for cell in Traffic.hotspots(analysis):
			var counts: Dictionary=analysis.tiles[cell]
			hotspot.add_item("(%d, %d) %s" % [cell.x,cell.y,traffic_hotspot_label(counts)])
			hotspot.set_item_metadata(hotspot.item_count-1,cell)
		hotspot.disabled=hotspot.item_count==1
		waits.clear()
		waits.add_item(L.f("Open a wait (%d recorded, %d service-failure minutes)",[analysis.waits.size(),analysis.service_wait_minutes]))
		for wait in analysis.waits: waits.add_item(Traffic.wait_text(wait).get_slice("\n",0))
		waits.disabled=waits.item_count==1
		clear_reference.disabled=traffic_reference.is_empty()
		if traffic_reference.is_empty():
			comparison.text="Keep a reference, edit the layout and reopen this study in the same site setup."
		else:
			var compared: Dictionary=Traffic.compare_layouts(traffic_reference.model,model,int(horizon.value))
			var was: Dictionary=compared.first
			var now: Dictionary=compared.second
			comparison.text=L.f("Change vs reference · %dm horizon · Delivered %+d (%+d on time)\nLabour %+d walking steps · Transfer %+d belt batch-minutes · Dispatch %+d batch-minutes waiting to leave\nOpposing crossings %+d · Blocked aisle tiles %+d\nStation-block %+d · Belt wait %+d · Aisle wait %+d minutes\nWorker-minutes at active terminals %+d",[
				int(horizon.value),now.delivered-was.delivered,now.on_time-was.on_time,
				now.labour_steps-was.labour_steps,now.transfer_minutes-was.transfer_minutes,now.dispatch_minutes-was.dispatch_minutes,
				now.crossings-was.crossings,now.blocked_aisle_tiles-was.blocked_aisle_tiles,
				now.station_block_minutes-was.station_block_minutes,now.belt_buffer_minutes-was.belt_buffer_minutes,
				now.aisle_wait_minutes-was.aisle_wait_minutes,
				now.terminal_worker_minutes-was.terminal_worker_minutes])
			if not compared.crossings.is_empty():
				var worst: Vector2i=compared.crossings[0].cell
				comparison.text+="\n"+L.f("The tile that changed most is (%d, %d).",[worst.x,worst.y])
			if traffic_reference.conditions!=study_conditions(draft):
				comparison.text+=L.t("\nOther scenario inputs also changed. Compare with care.")
		repaint.call()
	keep.pressed.connect(func():
		traffic_reference={"model":model,"conditions":study_conditions(draft)}
		run.call()
	)
	clear_reference.pressed.connect(func():
		traffic_reference={}
		run.call()
	)
	measure.pressed.connect(run)
	layer.item_selected.connect(func(_index): repaint.call())
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(660,670))
	run.call()

func study_conditions(draft: Dictionary) -> Dictionary:
	var conditions=draft.duplicate(true)
	for field in ["name","site","links"]:
		conditions.erase(field)
	for machine in conditions.get("stations",[]):
		for field in ["x","y","rotation","footprint","name"]:
			machine.erase(field)
	for worker in conditions.get("workers",[]):
		for field in ["x","y"]:
			worker.erase(field)
	return conditions

func traffic_hotspot_label(counts: Dictionary) -> String:
	if counts.aisle_wait_minutes>0: return "Aisle wait"
	if counts.station_block_minutes>0 or counts.belt_buffer_minutes>0: return "Output wait"
	if counts.aisle_blocked: return "Blocked aisle"
	if counts.terminal_worker_minutes>0: return "Shared belt terminal"
	if counts.crossings>0: return "Opposing crossing"
	return "Worker overlap"

func traffic_symbol(cell: Vector2i, study: Dictionary, painted: Dictionary, belts: Dictionary, model, layer: int) -> String:
	var counts: Dictionary=study.tiles.get(cell,{})
	if layer==3:
		if counts.get("aisle_wait_minutes",0)>0: return "W"
		if counts.get("station_block_minutes",0)>0 or counts.get("belt_buffer_minutes",0)>0: return "Q"
		if counts.get("aisle_blocked",false): return "#"
		if counts.get("terminal_worker_minutes",0)>0: return "C"
		return "!" if counts.get("overlap",0)>0 or counts.get("crossings",0)>0 else "·"
	if layer!=1:
		if belts.get(cell)=="interior" and painted.get(cell)=="aisle": return "#"
		if counts.get("terminal_worker_minutes",0)>0: return "C"
	if layer!=2:
		if counts.get("overlap",0)>0 or counts.get("crossings",0)>0: return "!"
		var loaded: bool=counts.get("material",0)>0
		var unladen: bool=counts.get("unladen",0)>0
		if loaded and unladen: return "X"
		if loaded: return "M"
		if unladen: return "P"
	if belts.get(cell)=="terminal": return "E"
	if belts.get(cell)=="interior": return "B"
	if model.blocked(cell): return "■"
	if cell==model.receiving_cell(): return "R"
	if cell==model.dispatch_cell(): return "D"
	return Zones.SYMBOLS.get(painted.get(cell,""),"·")

func traffic_tile_detail(cell: Vector2i, study: Dictionary, painted: Dictionary) -> String:
	var counts: Dictionary=study.tiles.get(cell,{})
	var zone: String=Zones.LABELS.get(painted.get(cell,""),"Unmarked")
	return L.f("(%d, %d) · %s · %d loaded / %d unladen steps\nPeak %d people · %d overlap minutes · %d opposing crossings (%d loaded/unladen)\n%d belt batch-minutes · %d worker-minutes at active terminal\n%d station-block · %d belt wait · %d aisle wait minutes",[
		cell.x,cell.y,L.t(zone),counts.get("material",0),counts.get("unladen",0),counts.get("peak",0),counts.get("overlap",0),counts.get("crossings",0),
		counts.get("mixed_crossings",0),counts.get("belt_batch_minutes",0),counts.get("terminal_worker_minutes",0),
		counts.get("station_block_minutes",0),counts.get("belt_buffer_minutes",0),counts.get("aisle_wait_minutes",0)])

func check_clearance() -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var result=Scenario.parse(JSON.stringify(draft))
	if result.has("error"):
		feedback.text=Sound.refused(self,result.error)
		return
	var model=result.model
	feedback.text=model.clearance_summary()
	for station in model.s.stations:
		for finding in MachineServices.findings(model,station):
			if not finding.ok: feedback.text+="\n%s · %s · %s" % [model.station_name(station),finding["class"],finding.text]
	var dialog=AcceptDialog.new()
	dialog.title="Walkway clearance"
	dialog.ok_button_text="Close"
	add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var destination=OptionButton.new()
	for station in model.s.stations: destination.add_item(model.station_name(station))
	destination.add_item("Dispatch")
	body.add_child(destination)
	var summary=Label.new()
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(summary)
	var scale_factor: int=model.s.site.get("tile_cm",0)
	var width_input_cm=SpinBox.new()
	width_input_cm.min_value=0
	width_input_cm.max_value=1200
	width_input_cm.suffix="cm"
	LengthBox.apply(width_input_cm)
	width_input_cm.custom_minimum_size.x=115
	var width_row=HBoxContainer.new()
	width_row.visible=scale_factor>0
	var width_label=Label.new()
	width_label.text="Required straight clearance (0 to skip)"
	width_row.add_child(width_label)
	width_row.add_child(width_input_cm)
	width_input_cm.get_line_edit().accessibility_name=width_label.text
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(540,240)
	body.add_child(scroll)
	var tiles=GridContainer.new()
	tiles.columns=model.site_width()
	scroll.add_child(tiles)
	body.add_child(width_row)
	var occupied: Dictionary=model.belt_occupancy()
	var start: Vector2i=model.receiving_cell()
	var affects=Label.new()
	affects.name="ClearanceAffects"
	affects.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(affects)
	var draw_step=func(index: int):
		var finish: Vector2i=model.service_cell(index) if index<model.s.stations.size() else model.dispatch_cell()
		var primary: Array=model.path_between(start,finish).map(model.cell_vec)
		# HF-24: what depends on this destination being reachable.
		var hit: Dictionary=Traffic.affected_at(model,[finish])
		affects.text=L.f("Depends on this access: %d load(s), %d person(s) [%s], %d operation(s)",[hit.loads.size(),hit.people.size(),", ".join(hit.people),hit.operations.size()])
		var obstruction=Vector2i(-1,-1)
		if primary.size()>1: obstruction=primary[(primary.size()-1)>>1]
		var alternate=clearance_detour(model,start,finish,obstruction) if obstruction.x>=0 else []
		var detour="No alternate walk with the tested tile closed."
		if primary.size()==1: detour="The shortest walk has no interior tile to test."
		if primary.is_empty(): detour="No walking route."
		if start==finish: detour="Receiving and the selected destination share a tile."
		elif not alternate.is_empty(): detour="Detour: %d tiles (%+d)." % [alternate.size(),alternate.size()-primary.size()]
		summary.text=L.f("Shortest walk: %d tiles. %s\nR receiving · T target · 1 shortest · 2 detour · + shared · X tested closure · B belt · ■ blocked.",[primary.size(),detour])
		var tile_cm: int=int(model.s.site.get("tile_cm",0))
		if tile_cm>0 and (not primary.is_empty() or start==finish):
			summary.text+=L.f("\nShortest walk: %s",[physical_distance(primary.size(),tile_cm)])
			if not alternate.is_empty(): summary.text+=L.f(" · Detour: %s",[physical_distance(alternate.size(),tile_cm)])
		if scale_factor>0 and LengthBox.cm(width_input_cm)>0 and not primary.is_empty():
			var bottleneck=route_cross_section(model,start,primary)
			var clearance_cm: int=bottleneck.span*scale_factor
			var spot: Vector2i=bottleneck.tile
			summary.text+=L.f("\nStraight clearance at (%d, %d): %s. %s Turns and swept paths require separate checks.",[
				spot.x,spot.y,physical_distance(bottleneck.span,scale_factor),
				L.t("Below requirement." if clearance_cm<LengthBox.cm(width_input_cm) else "Meets width requirement.")
			])
		Nodes.clear_children(tiles)
		for y in model.site_height():
			for x in model.site_width():
				var cell=Vector2i(x,y)
				var tile=Label.new()
				tile.custom_minimum_size=Vector2(20,18)
				tile.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				tile.text=clearance_symbol(model,cell,start,finish,obstruction,primary,alternate,occupied)
				tiles.add_child(tile)
	destination.item_selected.connect(draw_step)
	width_input_cm.value_changed.connect(func(_value): draw_step.call(destination.selected))
	draw_step.call(0)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func clearance_detour(model, start: Vector2i, finish: Vector2i, obstruction: Vector2i) -> Array:
	return model.path_between(start,finish,obstruction).map(model.cell_vec)

func check_handling_route() -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var parsed=Scenario.parse(JSON.stringify(draft))
	if parsed.has("error"):
		feedback.text=Sound.refused(self,parsed.error)
		return
	var model=parsed.model
	var pitch: int=model.s.site.get("tile_cm",0)
	if pitch<=0:
		feedback.text=Sound.refused(self,"Set a physical tile size before checking handling clearance.")
		return
	var dialog=AcceptDialog.new()
	dialog.title="Handling route"
	add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var fields=GridContainer.new()
	fields.columns=4
	body.add_child(fields)
	var inputs: Dictionary={}
	add_number(fields,inputs,"start_x","Start x",model.receiving_cell().x,0,model.site_width()-1)
	add_number(fields,inputs,"start_y","Start y",model.receiving_cell().y,0,model.site_height()-1)
	add_number(fields,inputs,"finish_x","Finish x",model.dispatch_cell().x,0,model.site_width()-1)
	add_number(fields,inputs,"finish_y","Finish y",model.dispatch_cell().y,0,model.site_height()-1)
	add_number(fields,inputs,"load_width","Loaded width (cm)",80,1,1200)
	add_number(fields,inputs,"load_length","Loaded length (cm)",140,1,1200)
	var summary=Label.new()
	summary.custom_minimum_size.x=400
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(summary)
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(400,210)
	body.add_child(scroll)
	var grid_preview=GridContainer.new()
	grid_preview.columns=model.site_width()
	scroll.add_child(grid_preview)
	var run=func():
		var start=Vector2i(int(inputs.start_x.value),int(inputs.start_y.value))
		var finish=Vector2i(int(inputs.finish_x.value),int(inputs.finish_y.value))
		var route=VehicleRoute.find_route(model,start,finish,LengthBox.cm(inputs.load_width),LengthBox.cm(inputs.load_length))
		summary.text="No handling route fits. Try an interior start or finish, clear obstructions, or use smaller equipment."
		if not route.is_empty():
			summary.text=L.t("Route fits this grid check. Travel: ")+physical_distance(route.size()-1,pitch)+"."
		summary.text+=L.t("\nThis check uses a centred rectangle and a conservative turn envelope. Steering and load stability are outside this check.")
		Nodes.clear_children(grid_preview)
		for y in model.site_height():
			for x in model.site_width():
				var cell=Vector2i(x,y)
				var tile=Label.new()
				tile.custom_minimum_size=Vector2(20,18)
				tile.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				tile.text="S" if cell==start else ("F" if cell==finish else ("+" if cell in route else ("×" if model.blocked(cell) else "·")))
				grid_preview.add_child(tile)
	var evaluate: Button=tool_button(body,"","Check route")
	evaluate.pressed.connect(run)
	run.call()
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func route_cross_section(model, start: Vector2i, route: Array) -> Dictionary:
	var previous=start
	var result={"span":model.site_width()+model.site_height(),"tile":start}
	for cell in route:
		var heading: Vector2i=cell-previous
		if heading==Vector2i.ZERO: continue
		var cross=Vector2i(-heading.y,heading.x)
		var span=1
		for direction in [-cross,cross]:
			var probe: Vector2i=cell+direction
			while not model.blocked(probe):
				span+=1
				probe+=direction
		if span<result.span: result={"span":span,"tile":cell}
		previous=cell
	return result

func clearance_symbol(model, cell: Vector2i, start: Vector2i, finish: Vector2i, obstruction: Vector2i, primary: Array, alternate: Array, belts: Dictionary) -> String:
	if cell==start: return "R"
	if cell==finish: return "T"
	if cell==obstruction: return "X"
	if cell in primary and cell in alternate: return "+"
	if cell in primary: return "1"
	if cell in alternate: return "2"
	if belts.has(cell): return "B"
	return "■" if model.blocked(cell) else "·"

func dimension(parent: Control, label: String, initial: int) -> SpinBox:
	var pair=HBoxContainer.new()
	parent.add_child(pair)
	var caption=Label.new()
	caption.text=label
	pair.add_child(caption)
	var field=SpinBox.new()
	field.custom_minimum_size.x=62
	field.get_line_edit().accessibility_name=L.f("%s in tiles",[label])
	field.min_value=4
	field.max_value=24
	field.value=initial
	pair.add_child(field)
	return field

func open_event_editor() -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var targets: Array[Dictionary]=[]
	for definition in EVENT_TARGETS:
		var records=draft.get(definition[0],[])
		if not records is Array: continue
		for record in records:
			if not record is Dictionary: continue
			var caption: String=record.get("name","Worker") if definition[0]=="workers" else item_label(definition[0],record)
			targets.append({"record":record,"key":definition[1],"label":"%s: %s" % [L.t(definition[2]),caption]})
	if targets.is_empty():
		feedback.text="Add a machine, handoff or named worker before scheduling events."
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="Scenario event timeline"
	dialog.ok_button_text="Apply schedule"
	add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var hint=Label.new()
	hint.text="Times are shift minutes. Work can resume at the end minute."
	body.add_child(hint)
	var list=ItemList.new()
	list.custom_minimum_size=Vector2(560,180)
	body.add_child(list)
	var fields=GridContainer.new()
	fields.columns=2
	body.add_child(fields)
	var picker=OptionButton.new()
	for target in targets: picker.add_item(target.label)
	add_equipment_field(fields,"Affected resource",picker)
	var numbers: Dictionary={}
	add_number(fields,numbers,"start","Start minute",30,0,Scenario.Model.SHIFT_LENGTH-1)
	add_number(fields,numbers,"end","End minute",45,1,Scenario.Model.SHIFT_LENGTH)
	var actions=HBoxContainer.new()
	body.add_child(actions)
	var add=Button.new()
	add.text="Add event"
	actions.add_child(add)
	var remove=Button.new()
	remove.text="Remove selected event"
	actions.add_child(remove)
	var status=Label.new()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x=560
	body.add_child(status)
	var refresh=func():
		list.clear()
		var schedule: Array[Dictionary]=[]
		for index in targets.size():
			var target: Dictionary=targets[index]
			var parsed=Scenario.parse_windows(target.record.get(target.key,[]),target.label)
			if parsed.has("error"):
				status.text=parsed.error
				continue
			for window in parsed.windows:
				schedule.append({"target":index,"start":window[0],"end":window[1]})
		schedule.sort_custom(func(a,b): return a.start<b.start)
		for event in schedule:
			list.add_item(L.f("%03d - %03dm   %s",[event.start,event.end,targets[event.target].label]))
			list.set_item_metadata(list.item_count-1,event)
		remove.disabled=true
	list.item_selected.connect(func(_index): remove.disabled=false)
	add.pressed.connect(func():
		var target: Dictionary=targets[picker.selected]
		var old=target.record.get(target.key,[])
		var parsed=Scenario.parse_windows(old,target.label)
		if parsed.has("error"):
			status.text=Sound.refused(self,parsed.error)
			return
		var windows: Array=parsed.windows
		windows.append([int(numbers.start.value),int(numbers.end.value)])
		windows.sort_custom(func(a,b): return a[0]<b[0])
		parsed=Scenario.parse_windows(windows,target.label)
		if parsed.has("error"):
			status.text=Sound.refused(self,parsed.error)
			return
		target.record[target.key]=parsed.windows
		status.text=""
		refresh.call()
	)
	remove.pressed.connect(func():
		var selected=list.get_selected_items()
		if selected.is_empty(): return
		var event: Dictionary=list.get_item_metadata(selected[0])
		var target: Dictionary=targets[event.target]
		var windows: Array=target.record[target.key]
		for index in windows.size():
			if windows[index][0]==event.start and windows[index][1]==event.end:
				windows.remove_at(index)
				break
		status.text=""
		refresh.call()
	)
	dialog.confirmed.connect(func(): write_draft(draft); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	refresh.call()
	dialog.popup_centered()

func read_draft(normalize_layout: bool=true) -> Dictionary:
	if not stroke_draft.is_empty(): return stroke_draft
	var json=JSON.new()
	if json.parse(source.text)!=OK:
		feedback.text=Sound.refused(self,"Fix the scenario JSON before editing.")
		return {}
	var draft=json.data
	if not draft is Dictionary or not draft.get("site") is Dictionary:
		feedback.text=Sound.refused(self,"Restore a valid site object in the scenario text before editing the grid.")
		return {}
	if not normalize_layout: return draft
	var site: Dictionary=draft.site
	if not site.has("mask") and Units.whole(site.get("width"),4,24) and Units.whole(site.get("height"),4,24):
		site.mask=[]
		for row in int(site.height): site.mask.append(".".repeat(int(site.width)))
	if not site.has("dispatch") and site.get("receiving") is Array:
		site.dispatch=site.receiving.duplicate()
	if not site.get("mask") is Array or not site.get("receiving") is Array or not site.get("dispatch") is Array:
		feedback.text=Sound.refused(self,"The editor needs a mask and receiving and dispatch coordinates.")
		return {}
	return draft

func open_equipment_editor(kind: String, preferred: int=-1) -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var items=draft.get(kind,[])
	if not items is Array or items.any(func(item): return not item is Dictionary):
		feedback.text=Sound.refused(self,"Restore a valid list before editing this section.")
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="Machine editor" if kind=="stations" else "Belts and handoffs"
	dialog.ok_button_text="Apply changes"
	dialog.dialog_hide_on_ok=false
	add_child(dialog)
	# Both pages can be taller than a small window, so they scroll.
	var body=VBoxContainer.new()
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(520,420)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	dialog.add_child(scroll)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var picker=OptionButton.new()
	picker.name="EquipmentPicker"
	body.add_child(picker)
	var fields=GridContainer.new()
	fields.columns=2
	body.add_child(fields)
	var route_preview=VBoxContainer.new()
	body.add_child(route_preview)
	var remove=CheckBox.new()
	remove.text="Remove selected item"
	body.add_child(remove)
	for index in items.size():
		picker.add_item("%d · %s" % [index+1,item_label(kind,items[index])])
	picker.add_item("Add machine" if kind=="stations" else "Add handoff")
	var controls: Dictionary={}
	var change=func(index: int):
		Nodes.clear_children(fields)
		controls.clear()
		remove.disabled=index>=items.size()
		remove.button_pressed=false
		fill_equipment_fields(fields,controls,kind,items[index] if index<items.size() else {})
		Nodes.clear_children(route_preview)
		if kind=="links":
			build_route_preview(route_preview,draft,controls)
	picker.item_selected.connect(change)
	if preferred>=0 and preferred<items.size(): picker.select(preferred)
	change.call(picker.selected)
	var status=Label.new()
	status.custom_minimum_size.x=360
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	dialog.confirmed.connect(func():
		var latest=read_draft()
		if latest.is_empty(): return
		var updated=update_equipment(latest,kind,picker.selected,controls,remove.button_pressed)
		if not updated.is_empty():
			status.text=Sound.refused(self,updated)
			scroll.set_deferred("scroll_vertical",int(body.size.y)) # the message stands at the end of the page
			return
		write_draft(latest)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func build_route_preview(parent: VBoxContainer, draft: Dictionary, controls: Dictionary) -> void:
	var site: Dictionary=draft.site
	var help=Label.new()
	help.text="Choose edge-adjacent tiles. Start at pickup and end at a service tile (S). M marks a machine."
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(help)
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(400,160)
	scroll.follow_focus=true
	parent.add_child(scroll)
	var preview=GridContainer.new()
	preview.columns=clampi(int(site.get("width",1)),1,24)
	scroll.add_child(preview)
	var tiles: Dictionary={}
	var markers: Dictionary={}
	var result=Scenario.parse(JSON.stringify(draft))
	if result.has("model"):
		var model=result.model
		for index in model.s.stations.size():
			for tile in model.station_cells(model.s.stations[index]): markers[tile]="M"
			markers[model.service_cell(index)]="S"
			markers["service %s" % model.service_cell(index)]=model.station_name(model.s.stations[index])
	for y in mini(site.mask.size(),24):
		var row: String=str(site.mask[y])
		for x in mini(row.length(),preview.columns):
			var at=Vector2i(x,y)
			var button=Button.new()
			button.custom_minimum_size=Vector2(27,27)
			button.disabled=row[x]!="." or markers.get(at)=="M"
			button.tooltip_text=L.f("Tile %d, %d",[x,y])
			preview.add_child(button)
			tiles[at]=button
			button.pressed.connect(func():
				var route=read_route(controls.route.text)
				if route.has("error"):
					help.text=route.error
					return
				var points: Array=route.points
				if [x,y] in points:
					help.text="This tile is already on the route. Use Undo tile to remove the last segment."
					return
				if not points.is_empty():
					var last: Array=points[-1]
					if absi(x-last[0])+absi(y-last[1])!=1:
						help.text="Choose a tile sharing an edge with the last route tile."
						return
				points.append([x,y])
				set_preview_route(controls,points)
				help.text=L.f("%d route tiles. Apply changes to check floor access and machine clearance.",points.size())
			)
	var actions=HBoxContainer.new()
	parent.add_child(actions)
	for action in ["Undo tile","Clear route"]:
		var button=Button.new()
		button.text=action
		actions.add_child(button)
		button.pressed.connect(func():
			if action=="Clear route":
				set_preview_route(controls,[])
				return
			var route=read_route(controls.route.text)
			if route.has("error"):
				help.text=route.error
				return
			if not route.points.is_empty():
				route.points.pop_back()
				set_preview_route(controls,route.points)
		)
	controls.route.text_changed.connect(func(_text): paint_route_tiles(tiles,site,controls.route.text,markers))
	paint_route_tiles(tiles,site,controls.route.text,markers)

const ROUTE_ARROWS={Vector2i(1,0):"→",Vector2i(-1,0):"←",Vector2i(0,1):"↓",Vector2i(0,-1):"↑"}

## PX-036: while drawing, each belt tile shows the direction the load travels, the end shows ■, free tiles
## that can extend the belt show +, and a service point the belt can end on next shows S+ with its machine.
func paint_route_tiles(tiles: Dictionary, site: Dictionary, text: String, markers: Dictionary) -> void:
	var route=read_route(text)
	var points: Array=route.get("points",[])
	var indices: Dictionary={}
	for index in points.size():
		indices[Vector2i(points[index][0],points[index][1])]=index
	var last: Vector2i=Vector2i(points[-1][0],points[-1][1]) if not points.is_empty() else Vector2i(-99,-99)
	for at in tiles:
		var button: Button=tiles[at]
		var coordinate=[at.x,at.y]
		var service: String=str(markers.get("service %s" % at,""))
		var next_step: bool=not points.is_empty() and not indices.has(at) and not button.disabled and absi(at.x-last.x)+absi(at.y-last.y)==1
		var note: String=""
		if indices.has(at):
			var step: int=indices[at]
			if step==points.size()-1: button.text="■"
			else: button.text=ROUTE_ARROWS.get(Vector2i(points[step+1][0],points[step+1][1])-at,"?")
			note=" · route step %d" % (step+1)
		else:
			button.text=markers.get(at,"×" if button.disabled else "·")
			if coordinate==site.receiving: button.text="R"
			elif coordinate==site.dispatch: button.text="D"
			if next_step: button.text="S+" if not service.is_empty() else "+"
		if not service.is_empty(): note+=" · service point for "+service+(" · the belt can end here next" if next_step else "")
		elif next_step: note+=" · the belt can continue here"
		button.tooltip_text=L.f("Tile %d, %d%s",[at.x,at.y,note])

func set_preview_route(controls: Dictionary, points: Array) -> void:
	var entries: Array[String]=[]
	for tile in points:
		entries.append("%d,%d" % tile)
	controls.route.text="; ".join(entries)
	if not points.is_empty():
		controls.from_x.value=points[0][0]
		controls.from_y.value=points[0][1]
		controls.to_x.value=points[-1][0]
		controls.to_y.value=points[-1][1]
	controls.route.text_changed.emit(controls.route.text)

func read_route(text: String) -> Dictionary:
	var points: Array=[]
	if text.strip_edges().is_empty(): return {"points":points}
	for token in text.split(";"):
		var pair=token.split(",")
		if pair.size()!=2 or not pair[0].strip_edges().is_valid_int() or not pair[1].strip_edges().is_valid_int():
			return {"error":"Enter belt tiles as x,y pairs separated by semicolons."}
		points.append([int(pair[0]),int(pair[1])])
	return {"points":points}

func item_label(kind: String,item: Dictionary) -> String:
	if kind=="stations":
		return "%s (%s, %s)" % [machine_name(item),place(item.get("x")),place(item.get("y"))]
	return "%s → %s" % [item.get("from",[]).map(place),item.get("to",[]).map(place)]

## Its own name, or the work it does: "Cutting" (T-114).
func machine_name(item: Dictionary) -> String:
	return grid.station_name(item)

func place(value) -> String:
	return str(int(value)) if value is float or value is int else "?"

func fill_equipment_fields(fields: GridContainer, controls: Dictionary, kind: String, item: Dictionary) -> void:
	if kind=="stations":
		var name_field=LineEdit.new()
		name_field.text=str(item.get("name",""))
		name_field.placeholder_text="Use the default process name"
		name_field.max_length=60
		add_equipment_field(fields,"Name",name_field)
		controls["name"]=name_field
		var process=OptionButton.new()
		for label in ["Cutting","Assembly","Inspection"]: process.add_item(label)
		process.select(clampi(int(item.get("kind",0)),0,2))
		add_equipment_field(fields,"Process",process)
		controls["kind"]=process
		add_number(fields,controls,"x","Anchor X",int(item.get("x",0)),0,99)
		add_number(fields,controls,"y","Anchor Y",int(item.get("y",0)),0,99)
		var footprint=point(item,"footprint",[1,1])
		add_number(fields,controls,"width","Footprint width",int(footprint[0]),1,6)
		add_number(fields,controls,"height","Footprint height",int(footprint[1]),1,6)
		var turn=OptionButton.new()
		for label in ["0° · south","90° · west","180° · north","270° · east"]: turn.add_item(label)
		turn.select(clampi(int(item.get("rotation",0)),0,3))
		add_equipment_field(fields,"Service orientation",turn)
		controls["rotation"]=turn
		add_number(fields,controls,"process_minutes","Minutes (0 uses default)",int(item.get("process_minutes",0)),0,220)
		add_number(fields,controls,"output_buffer","Output buffer (0 is unlimited)",int(item.get("output_buffer",0)),0,8)
		add_number(fields,controls,"tool_pool","Shared tool (0 is dedicated)",int(item.get("tool_pool",0)),0,8)
		var limit=item.get("max_workpiece",{})
		if not limit is Dictionary: limit={}
		add_number(fields,controls,"max_workpiece_kg","Workpiece limit (kg, 0 is unlimited)",int(limit.get("kg",0)),0,10000)
		add_number(fields,controls,"max_workpiece_cm","Workpiece limit (cm, 0 is unlimited)",int(limit.get("cm",0)),0,2000)
		add_equipment_field(fields,"Shape (untick to cut tiles away)",shape_drawer(controls,item.get("shape",[])))
		for port in MachineServices.PORTS:
			var side=OptionButton.new()
			side.name=port
			side.add_item("Not declared")
			for label in MachineServices.SIDES: side.add_item(label)
			side.select(int(item.get(port,-1))+1)
			add_equipment_field(fields,port.capitalize()+" port",side)
			controls[port]=side
		var needs=HFlowContainer.new()
		controls["utilities"]={}
		for need in MachineServices.KINDS:
			var tick=CheckBox.new()
			tick.name="Needs_"+need
			tick.text=MachineServices.KIND_NAMES[need]
			tick.button_pressed=need in item.get("utilities",[])
			needs.add_child(tick)
			controls.utilities[need]=tick
		add_equipment_field(fields,"Utilities needed",needs)
		var attachment=OptionButton.new()
		attachment.name="attachment"
		for label in ["No infeed table","Infeed table stowed","Infeed table fitted"]: attachment.add_item(label)
		attachment.select(MachineServices.ATTACHMENTS.find(item.get("attachment","none")))
		add_equipment_field(fields,"Attachment",attachment)
		controls["attachment"]=attachment
	else:
		for key in ["from","to"]:
			var endpoint=point(item,key,[0,0])
			add_number(fields,controls,key+"_x",key.capitalize()+" X",int(endpoint[0]),0,99)
			add_number(fields,controls,key+"_y",key.capitalize()+" Y",int(endpoint[1]),0,99)
		add_number(fields,controls,"minutes","Transfer minutes",int(item.get("minutes",4)),1,220)
		add_number(fields,controls,"capacity","Capacity in batches",int(item.get("capacity",1)),1,8)
		var route=LineEdit.new()
		route.placeholder_text="Example: 2,3; 3,3; 4,3"
		var points: Array[String]=[]
		for tile in item.get("route",[]):
			if tile is Array and tile.size()==2: points.append("%s,%s" % tile)
		route.text="; ".join(points)
		add_equipment_field(fields,"Belt tiles (blank for handoff)",route)
		controls["route"]=route
		add_number(fields,controls,"buffer","Belt output buffer (batches)",int(item.get("buffer",1)),1,8)

## HC-11: one toggle per footprint tile. Resizing the footprint redraws the grid, keeping what still fits.
func shape_drawer(controls: Dictionary, shape: Array) -> GridContainer:
	var drawer=GridContainer.new()
	drawer.name="ShapeDrawer"
	controls["shape"]=drawer
	var draw=func(rows: Array):
		Nodes.clear_children(drawer)
		drawer.columns=int(controls.width.value)
		for y in int(controls.height.value):
			for x in drawer.columns:
				var tick=Button.new()
				tick.toggle_mode=true
				tick.custom_minimum_size=Vector2(26,26)
				tick.accessibility_name=L.f("Machine tile %d, %d",[x+1,y+1])
				tick.button_pressed=y>=rows.size() or x>=str(rows[y]).length() or str(rows[y])[x]=="#"
				tick.text="■" if tick.button_pressed else "·"
				tick.toggled.connect(func(on: bool): tick.text="■" if on else "·")
				drawer.add_child(tick)
	draw.call(shape)
	for side in ["width","height"]: controls[side].value_changed.connect(func(_value): draw.call(drawn_shape(drawer)))
	return drawer

static func drawn_shape(drawer: GridContainer) -> Array:
	var rows: Array=[]
	var row: String=""
	for tick in drawer.get_children():
		if tick.is_queued_for_deletion(): continue
		row+="#" if tick.button_pressed else "."
		if row.length()==drawer.columns:
			rows.append(row)
			row=""
	return rows

func point(item: Dictionary,key: String,fallback: Array) -> Array:
	var value=item.get(key)
	return value if value is Array and value.size()==2 else fallback

func add_equipment_field(fields: GridContainer, label: String, control: Control) -> void:
	var caption=Label.new()
	caption.text=label
	fields.add_child(caption)
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fields.add_child(control)

func add_number(fields: GridContainer,controls: Dictionary,key: String,label: String,value: int,minimum: int,maximum: int) -> void:
	var number=SpinBox.new()
	number.name=key
	number.min_value=minimum
	number.max_value=maximum
	number.value=value
	if label.contains("(cm"): LengthBox.apply(number)
	add_equipment_field(fields,LengthBox.caption(label),number)
	controls[key]=number

func update_equipment(draft: Dictionary,kind: String,index: int,controls: Dictionary,remove: bool) -> String:
	var items: Array=draft.get(kind,[])
	if index<0 or index>items.size(): return "Reopen the editor and select an item."
	if remove:
		if kind=="stations" and draft.get("safety_incidents") is Array:
			var incidents: Array=draft.safety_incidents
			for incident in incidents:
				if incident is Dictionary and incident.get("station")==index:
					return "Reassign or remove this machine's scheduled safety incidents first."
			for incident in incidents:
				if incident is Dictionary and Units.whole(incident.get("station"),index+1,items.size()-1):
					incident.station=int(incident.station)-1
		items.remove_at(index)
		return ""
	if index==items.size() and items.size()>=32: return "The scenario supports up to 32 items in this list."
	var item: Dictionary=items[index].duplicate(true) if index<items.size() else {}
	if kind=="stations":
		item.kind=controls.kind.selected
		item.x=int(controls.x.value)
		item.y=int(controls.y.value)
		item.rotation=controls.rotation.selected
		item.footprint=[int(controls.width.value),int(controls.height.value)]
		var wide: Array=item.footprint if item.rotation%2==0 else [item.footprint[1],item.footprint[0]]
		var outside: String=off_floor(draft.site,[item.x+wide[0]-1,item.y+wide[1]-1])
		if not outside.is_empty(): return outside
		var item_name: String=controls.name.text.strip_edges()
		if item_name.is_empty(): item.erase("name")
		else: item.name=item_name
		var minutes: int=int(controls.process_minutes.value)
		if minutes==0: item.erase("process_minutes")
		else: item.process_minutes=minutes
		if controls.has("output_buffer"): item.output_buffer=int(controls.output_buffer.value)
		if controls.has("tool_pool"): item.tool_pool=int(controls.tool_pool.value)
		if controls.has("max_workpiece_kg") and controls.has("max_workpiece_cm"):
			var kg: int=int(controls.max_workpiece_kg.value)
			var cm: int=LengthBox.cm(controls.max_workpiece_cm)
			if (kg==0)!=(cm==0): return "Provide both workpiece limits, or set both to zero."
			if kg==0: item.erase("max_workpiece")
			else: item.max_workpiece={"kg":kg,"cm":cm}
		if controls.has("shape"):
			var shape: Array=drawn_shape(controls.shape)
			if shape.all(func(row): return not "." in row): item.erase("shape")
			elif not Scenario.Model.valid_shape(shape,item.footprint): return "Keep at least one machine tile against every side of the footprint."
			else: item.shape=shape
		for port in MachineServices.PORTS:
			if not controls.has(port): continue
			if controls[port].selected<=0: item.erase(port)
			else: item[port]=controls[port].selected-1
		if controls.has("utilities"):
			var needs: Array=MachineServices.KINDS.filter(func(need): return controls.utilities[need].button_pressed)
			if needs.is_empty(): item.erase("utilities")
			else: item.utilities=needs
		if controls.has("attachment"):
			if controls.attachment.selected<=0: item.erase("attachment")
			else: item.attachment=MachineServices.ATTACHMENTS[controls.attachment.selected]
	else:
		item.from=[int(controls.from_x.value),int(controls.from_y.value)]
		item.to=[int(controls.to_x.value),int(controls.to_y.value)]
		if item.from==item.to: return "Choose two different endpoints."
		for end in [item.from,item.to]:
			var outside: String=off_floor(draft.site,end)
			if not outside.is_empty(): return outside
		item.minutes=int(controls.minutes.value)
		item.capacity=int(controls.capacity.value)
		if controls.has("route"):
			item.erase("route")
			item.erase("buffer")
			var parsed=read_route(controls.route.text)
			if parsed.has("error"): return parsed.error
			if not parsed.points.is_empty():
				item.route=parsed.points
				item.buffer=int(controls.buffer.value)
				var candidate=draft.duplicate(true)
				var links: Array=candidate.get(kind,[])
				if index==links.size(): links.append(item)
				else: links[index]=item
				candidate[kind]=links
				var result=Scenario.parse(JSON.stringify(candidate))
				if result.has("error"): return result.error
	if index==items.size(): items.append(item)
	else: items[index]=item
	draft[kind]=items
	return ""

## A number outside the plan is refused with the numbers that fit (T-114), never changed in silence.
func off_floor(site: Dictionary, far: Array) -> String:
	if far[0]<int(site.width) and far[1]<int(site.height): return ""
	return L.f("That is outside the floor. X goes from 0 to %d and Y from 0 to %d, and a machine must fit with its whole size.",[int(site.width)-1,int(site.height)-1])

## Puts people, the entry and the exit that lost their tile on the nearest free one, and says who moved (T-112).
func moved_inside(draft: Dictionary) -> String:
	var moved: Array=Scenario.move_inside(draft)
	if moved.is_empty(): return ""
	return L.f("Moved to the nearest free floor tile: %s.",[", ".join(moved.map(func(row): return "%s (%d, %d)" % [L.t(row.name),row.to.x,row.to.y]))])

func tile_centimetres() -> int:
	return roundi(tile_size_input.value*CM_PER_FOOT) if imperial_tiles else int(tile_size_input.value)

func change_tile_units(index: int) -> void:
	var tile_cm:=tile_centimetres()
	imperial_tiles=index==1
	show_tile_scale(tile_cm,typed_tenths)

## Typed lengths in any unit ("10 ft 6 in", "3.2 m") set the tile size and keep the exact value.
func type_tile_length(text: String) -> void:
	var parsed: Dictionary=LengthBox.typed(text)
	if parsed.has("error"):
		feedback.text=Sound.refused(self,Localization.t(parsed.error))
		return
	if int(parsed.tenths)<2500 or int(parsed.tenths)>50000:
		feedback.text=Sound.refused(self,Localization.t("Enter a tile from 25 to 500 cm (0.82 to 16.41 ft)."))
		return
	show_tile_scale(roundi(float(parsed.tenths)/100.0),int(parsed.tenths))
	feedback.text=Localization.f("Tile size %s. Apply the site size to keep it.",LengthBox.shown(int(parsed.tenths)))

func show_tile_scale(tile_cm: int, tenths: int=0) -> void:
	typed_tenths=tenths if tenths>0 and roundi(float(tenths)/100.0)==tile_cm else 0
	tile_size_input.step=0.01 if imperial_tiles else 1.0
	tile_size_input.max_value=16.41 if imperial_tiles else 500.0
	var exact_cm: float=typed_tenths/100.0 if typed_tenths>0 else float(tile_cm)
	tile_size_input.set_value_no_signal(exact_cm/CM_PER_FOOT if imperial_tiles else float(tile_cm))
	if tile_length_input!=null: tile_length_input.text=LengthBox.shown(typed_tenths) if typed_tenths>0 else ""
	tile_size_input.get_line_edit().accessibility_name="Tile size in feet" if imperial_tiles else "Tile size in centimetres"
	tile_size_input.tooltip_text=(
		"Use 0.82-16.41 ft per tile, or zero for an unscaled plan. The saved scale rounds to the nearest centimetre."
		if imperial_tiles else "Use 25-500 cm per tile, or zero for an unscaled plan."
	)

func resize_site() -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var site: Dictionary=draft.site
	if site.get("locked",false):
		feedback.text=Sound.refused(self,LOCKED)
		return
	if not refresh_zones(site): return
	var tile_cm:=tile_centimetres()
	if tile_size_input.value>0 and tile_cm<25:
		feedback.text=Sound.refused(self,"Enter at least 0.82 ft, or zero for an unscaled plan." if imperial_tiles else "Enter at least 25 cm, or zero for an unscaled plan.")
		return
	if tile_cm==0 and not site.get("terrain",[]).is_empty():
		feedback.text=Sound.refused(self,Localization.t("Remove yards and ramps before clearing the measured tile size."))
		return
	if tile_cm==0: site.erase("tile_cm")
	else: site.tile_cm=tile_cm
	if tile_cm>0 and typed_tenths>0 and roundi(float(typed_tenths)/100.0)==tile_cm: site.tile_tenths=typed_tenths
	else: site.erase("tile_tenths")
	site.width=int(width_input.value)
	site.height=int(height_input.value)
	var rows: Array[String]=[]
	for y in site.height:
		var row: String=str(site.mask[y]) if y<site.mask.size() else ""
		rows.append(row.left(site.width).rpad(site.width,"."))
	site.mask=rows
	Zones.crop(site)
	Structure.crop(site)
	Terrain.crop(site)
	Rooms.crop_openings(site)
	var terrain_result=Terrain.parse(site)
	if terrain_result.has("error"):
		feedback.text=Sound.refused(self,Localization.dynamic(terrain_result.error))
		return
	var told: Array=[moved_inside(draft)]
	write_draft(draft)
	var blockers: Array=Preflight.Checks.inspect(source.text).filter(func(issue): return issue.blocking).map(func(issue): return L.dynamic(issue.text))
	if not blockers.is_empty(): told.append(L.f("Still to put right (%d, all in Preflight): %s",[blockers.size(),blockers[0]]))
	feedback.text=" ".join(told.filter(func(line): return not line.is_empty()))
	if feedback.text.is_empty(): feedback.text=L.t("Everything still fits.")

func edit_tile(cell: Vector2i) -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var site: Dictionary=draft.site
	if moving:
		put_group(grid.ghost.group,cell)
		return
	var tool: String=brush_key()
	if tool=="measure":
		measure_tile(site,cell)
		return
	if tool=="pick":
		choose(SitePlan.standing(draft,cell),cell)
		return
	if tool.begins_with("machine:") or tool in ["person","copy"]:
		place_new(draft,cell)
		return
	if cell.y>=site.mask.size(): return
	var row: String=str(site.mask[cell.y])
	if cell.x>=row.length(): return
	var at=[cell.x,cell.y]
	var is_door: bool=cell in [grid.receiving_cell(),grid.dispatch_cell()] # a list from the text has decimals, so [0,5] never equals it
	var structure=Structure.parse(site)
	if structure.has("error"):
		feedback.text=Sound.refused(self,structure.error)
		return
	var structural_brush=brush.get_item_metadata(brush.selected)
	if structural_brush is String and structural_brush.begins_with("supply:"):
		MachineServices.set_supply(site,cell,structural_brush.trim_prefix("supply:"))
		write_draft(draft)
		return
	if structural_brush is String:
		var wants_floor: bool=structural_brush=="door"
		if not wants_floor and is_door:
			feedback.text=Sound.refused(self,"Move the entry or exit before blocking this tile.")
			return
		if not wants_floor and SitePlan.standing(draft,cell).has("stations"):
			feedback.text=Sound.refused(self,"Move the machine before you block its tile.")
			return
		if not wants_floor: Zones.set_tile(site,cell,"")
		Structure.set_tile(site,cell,structural_brush)
		site.mask[cell.y]=row.left(cell.x)+("." if wants_floor else "#")+row.substr(cell.x+1)
		var moved: String=moved_inside(draft)
		write_draft(draft)
		feedback.text=moved
		return
	if not refresh_zones(site): return
	match brush.selected:
		0:
			if is_door:
				feedback.text=Sound.refused(self,"Move the entry or exit before removing this tile.")
				return
			if SitePlan.standing(draft,cell).has("stations"):
				feedback.text=Sound.refused(self,"Move the machine before you block its tile.")
				return
			Structure.set_tile(site,cell,"")
			site.mask[cell.y]=row.left(cell.x)+("#" if row[cell.x]=="." else ".")+row.substr(cell.x+1)
			if row[cell.x]==".": Zones.set_tile(site,cell,"")
			var moved: String=moved_inside(draft)
			write_draft(draft)
			feedback.text=moved
			return
		1:
			if row[cell.x]!="#" and cell!=grid.dispatch_cell(): site.receiving=at
		2:
			if row[cell.x]!="#" and cell!=grid.receiving_cell(): site.dispatch=at
		_:
			if row[cell.x]=="#":
				feedback.text=Sound.refused(self,"Choose a floor tile for the zone.")
				return
			var zone_index=brush.selected-3
			Zones.set_tile(site,cell,Zones.KINDS[zone_index] if zone_index<Zones.KINDS.size() else "")
	write_draft(draft)

func write_draft(draft: Dictionary) -> void:
	if stroke:
		stroke_draft=draft
		feedback.text=""
		label_tiles(draft,[grab]+stood+standing_places(draft))
		return
	var text=JSON.stringify(draft,"\t")
	if text==source.text: return
	if not undo_drafts.is_empty() and undo_drafts.back().after!=source.text:
		undo_drafts.clear()
	redo_drafts.clear()
	undo_drafts.append({"before":source.text,"after":text})
	if undo_drafts.size()>32: undo_drafts.pop_front()
	show_draft(text)

## Writes what the stroke changed, as one step to undo. What was said about its last tile stays readable.
func end_stroke() -> void:
	stroke=false
	if stroke_draft.is_empty(): return
	var draft: Dictionary=stroke_draft
	var said: String=feedback.text
	stroke_draft={}
	write_draft(draft)
	feedback.text=said

## Another plan in the place of this one, as one step to undo. The plan that gives way is put aside first (#1948); false
## when that failed, and then it stays. `elsewhere`: the new plan can be opened again from where it came. `said` is what the
## caller tells the player; what happened to the old plan follows it.
func open_plan(text: String, elsewhere: bool=true, said: String="") -> bool:
	end_stroke()
	var broken: bool=not Scenario.draft_problem(source.text).is_empty()
	var old: String=LayoutTest.kept() if broken else source.text # a text broken by hand: its last version that worked
	var path: String=""
	if not old in ["",text,known_plan]:
		path=LayoutTest.set_aside(old)
		if path.is_empty():
			feedback.text=Sound.refused(self,"Your plan stays, because it could not be put aside. Free some disk space or save the plan first.")
			return false
		if broken: said+=" "+L.t("The text of your plan could not be read. Its last version that worked is under New plan, Your earlier plans.")
	elif broken: said+=" "+L.t("The text of your plan could not be read and was not put aside. While the designer is open, Undo edit brings it back.")
	known_plan=text if elsewhere else ""
	undo_drafts.append({"before":source.text,"after":text})
	redo_drafts.clear()
	show_draft(text)
	feedback.text=said.strip_edges()
	if not path.is_empty(): stored.call(get_tree(),path,func(stays: bool):
		if not stays: feedback.text=(feedback.text+" "+Sound.refused(self,L.t("The browser did not store the file, because its storage is full or blocked. It is gone when you close this page."))).strip_edges())
	return true

func restore_draft(history: Array[Dictionary], reverse: Array[Dictionary], redo: bool) -> void:
	end_stroke()
	if history.is_empty(): return
	var edit: Dictionary=history.back()
	var expected: String=edit.before if redo else edit.after
	if source.text!=expected:
		update_draft_history()
		return
	reverse.append(history.pop_back())
	show_draft(edit.after if redo else edit.before)

func update_draft_history() -> void:
	undo_button.disabled=undo_drafts.is_empty() or undo_drafts.back().after!=source.text
	redo_button.disabled=redo_drafts.is_empty() or redo_drafts.back().before!=source.text

func show_draft(text: String) -> void:
	measure_start=Vector2i(-1,-1)
	source.text=text
	LayoutTest.keep(text)
	update_draft_history()
	feedback.text=""
	preflight_tile=Vector2i(-1,-1)
	grid.just_placed=Rect2i()
	stop_moving()
	draw_grid()

func draw_grid() -> void:
	test.close()
	var draft=read_draft()
	if draft.is_empty(): return
	var site: Dictionary=draft.site
	var tile_cm: int=int(site.tile_cm) if Units.whole(site.get("tile_cm"),25,500) else 0
	restore_underlay(site)
	lock_dimensions.set_pressed_no_signal(site.get("locked",false)==true)
	var capacity=site.get("aisle_capacity",0)
	if capacity is int or capacity is float: aisle_limit.set_value_no_signal(capacity)
	if Units.whole(site.get("width"),Scenario.Model.MIN_SITE_SIZE,Scenario.Model.MAX_SITE_SIZE):
		width_input.set_value_no_signal(site.width)
		show_tile_scale(tile_cm,int(site.get("tile_tenths",0)) if Units.valid_tile_tenths(site) else 0)
	if Units.whole(site.get("height"),Scenario.Model.MIN_SITE_SIZE,Scenario.Model.MAX_SITE_SIZE):
		height_input.set_value_no_signal(site.height)
	if site.mask.is_empty() or site.mask.size()>24: return
	var columns: int=str(site.mask[0]).length()
	if columns<1 or columns>24: return
	dimension_summary.text=L.f("Plan: %d × %d tiles",[columns,site.mask.size()])
	if tile_cm>0:
		dimension_summary.text+=L.f(" · Width %s · Depth %s",[physical_distance(columns,tile_cm),physical_distance(site.mask.size(),tile_cm)])
	preflight_target=null
	if grid.lay_out(columns,mini(site.mask.size(),24)):
		for index in grid.get_child_count(): grid.get_child(index).pressed.connect(edit_tile.bind(Vector2i(index%columns,int(index/float(columns)))))
		show_whole()
		link_focus()
	label_tiles(draft,range(grid.get_child_count()).map(func(index): return Vector2i(index%columns,int(index/float(columns)))))
	grid.selected.items=grid.selected.items.filter(func(id): return grid.zones.has(id[1]) if id[0]=="zones" else id[1]<SitePlan.items(draft,id[0]).size())
	problems=find_problems(draft)
	grid.warnings=problems.filter(func(row): return row.cell!=SitePlan.NOWHERE)
	grid.marked=Vector2i(-1,-1)
	if preflight_tile!=Vector2i(-1,-1): highlight_preflight_tile(preflight_tile)
	show_details(draft)

func standing_places(draft: Dictionary) -> Array: return SitePlan.items(draft,"workers").map(SitePlan.corner)

## Writes on these tiles what they are and what stands there, and draws the plan.
func label_tiles(draft: Dictionary, cells: Array) -> void:
	var site: Dictionary=draft.site
	var zone_result=Zones.parse(site)
	var marked=Zones.tiles({"zones":zone_result.get("zones",{})})
	var structure: Dictionary=Structure.parse(site).get("tiles",{})
	var room_tiles: Dictionary=Rooms.parse(site).get("tiles",{})
	var aisle_rules: Dictionary={}
	for rule in zone_result.get("aisle_rules",[]):
		aisle_rules[Vector2i(int(rule.tile[0]),int(rule.tile[1]))]=rule
	grid.show_plan(draft,marked,structure)
	var entry: Vector2i=grid.receiving_cell()
	var exit: Vector2i=grid.dispatch_cell()
	var standing: Dictionary=SitePlan.all_standing(draft)
	for cell in cells:
		if not grid.floor_or_wall(cell): continue
		var x: int=cell.x
		var y: int=cell.y
		var row: String=str(site.mask[y])
		var tile: Button=grid.tile_at(cell)
		var zone: String=marked.get(cell,"")
		var symbol: String=Zones.SYMBOLS.get(zone,"·")
		tile.text="R" if cell==entry else ("D" if cell==exit else (symbol if x<row.length() and row[x]=="." else "×"))
		tile.tooltip_text=L.f("Tile %d, %d · %s",[x,y,L.t(Zones.LABELS.get(zone,"Unmarked"))])
		if zone=="aisle":
			var rule=aisle_rules.get(cell,{"direction":"both","width":1})
			tile.tooltip_text+=L.f(" · %s · %d lane(s)",[L.t(str(rule.direction)),rule.width])
		for kind in site.get("utilities",{}):
			if site.utilities[kind].any(func(point): return int(point[0])==x and int(point[1])==y):
				tile.tooltip_text+=" · "+L.t(MachineServices.KIND_NAMES[kind])
				if tile.text=="·": tile.text="U"
		var area: Dictionary=SiteAreas.at(site,cell)
		if not area.is_empty(): tile.tooltip_text+=" · "+str(area.name)
		tile.modulate.a=0.65 if underlay!=null else 1.0
		if structure.has(cell):
			var kind: String=structure[cell]
			if cell!=entry and cell!=exit: tile.text=Structure.SYMBOLS[kind]
			tile.tooltip_text+=" · "+L.t(Structure.LABELS[kind])
		if room_tiles.has(cell):
			var room: Dictionary=room_tiles[cell]
			tile.tooltip_text+=L.f(" · %s · %d crew",[room.name,room.capacity])
			if room.access=="lead": tile.tooltip_text+=L.t(" · Lead only")
		var stands: Array=standing.get(cell,[])
		if not stands.is_empty():
			var item: Dictionary=draft[stands[0]][stands[1]]
			tile.tooltip_text+=" · "+(machine_name(item) if stands[0]=="stations" else str(item.get("name","")))
		if cell==entry: tile.tooltip_text+=" · "+L.t("Entry")
		if cell==exit: tile.tooltip_text+=" · "+L.t("Exit")
		tile.accessibility_name=tile.tooltip_text
	stood=standing_places(draft)

## The wheel enlarges the place under the pointer, the middle button moves the plan.
func view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_plan(ZOOM_STEP if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/ZOOM_STEP,event.position)
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_MIDDLE: scroll_plan(-event.relative)
	else: return
	grid_scroll.accept_event()

## The point of the view that a key or a button enlarges: the tile in use, else the middle.
func aimed_point() -> Vector2:
	var cell: Vector2i=grid.aimed_cell()
	var at: Vector2=grid_scroll.get_global_transform().affine_inverse()*(grid.get_global_transform()*grid.iso(Vector2(cell)))
	return at if cell!=SitePlan.NOWHERE and Rect2(Vector2.ZERO,grid_scroll.size).has_point(at) else grid_scroll.size/2.0

## What is under `at` in the view stays there.
func zoom_plan(by: float, at: Vector2) -> void:
	var under: Vector2=plan_point(grid_scroll,at)/grid.zoom
	var whole: float=grid.whole_zoom(grid_scroll.size)
	var next: float=minf(grid.zoom*by,MAX_ZOOM)
	if next<whole*1.01:
		show_whole()
		return
	enlarged=true
	grid.set_zoom(next)
	set_room(grid_scroll.size/2.0)
	scroll_plan(grid_scroll.get_global_transform().affine_inverse()*(grid.get_global_transform()*(under*next))-at)

func show_whole() -> void:
	enlarged=false
	grid.set_zoom(grid.whole_zoom(grid_scroll.size))
	set_room(Vector2.ZERO)

func set_room(around: Vector2) -> void:
	for side_name in ["left","right"]: room.add_theme_constant_override("margin_"+side_name,int(around.x))
	for side_name in ["top","bottom"]: room.add_theme_constant_override("margin_"+side_name,int(around.y))
	settle_plan()

func scroll_plan(by: Vector2) -> void:
	grid_scroll.scroll_horizontal+=roundi(by.x)
	grid_scroll.scroll_vertical+=roundi(by.y)
	settle_plan()

## Lays the view out now, so that the next turn of the wheel in the same frame measures from the right place.
func settle_plan() -> void:
	grid_scroll.get_combined_minimum_size() # tells the scroll bars how far they reach
	for box in [grid_scroll,room,grid]: box.notification(NOTIFICATION_SORT_CHILDREN)

## What is on the tile in use, along the edge of the plan that is farther from it.
func show_note(cell: Vector2i) -> void:
	note.visible=grid.floor_or_wall(cell)
	if not note.visible: return
	var change: String=look_ahead(cell)
	note.text=(change+"\n" if not change.is_empty() else "")+grid.tile_at(cell).tooltip_text
	note.accessibility_live=AccessibilityServer.LIVE_POLITE if not change.is_empty() else AccessibilityServer.LIVE_OFF
	var low: bool=(grid_scroll.get_global_transform().affine_inverse()*(grid.get_global_transform()*grid.iso(Vector2(cell)))).y>grid_scroll.size.y/2.0
	note.grow_vertical=Control.GROW_DIRECTION_END if low else Control.GROW_DIRECTION_BEGIN
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if low else Control.PRESET_BOTTOM_WIDE,Control.PRESET_MODE_MINSIZE)

## The plan with what is in the hand put down on this tile, or with what is dragged where it is now, and the machines
## that are new there: {"plan","machines"}. Empty when it does not fit or no machine is among it.
func plan_ahead(cell: Vector2i) -> Dictionary:
	var draft: Dictionary=grid.draft.duplicate(true)
	var own: Array=grid.selected.items
	var placed: Array
	if moving or grid.shift!=Vector2i.ZERO:
		var group: Dictionary=grid.ghost.group if moving else Group.cut(draft,own)
		var at: Vector2i=cell if moving else group.at+grid.shift
		if not Group.problem(grid,draft,group,at,own).is_empty(): return {}
		placed=Group.move(grid,draft,group,at,own).chosen
	elif grid.ghost.is_empty() or grid.just_placed.has_point(cell) or not ghost_problem(cell).is_empty(): return {}
	elif grid.ghost.has("group"): placed=Group.paste(grid,draft,grid.ghost.group,cell).chosen
	elif grid.ghost_kind=="stations":
		placed=[["stations",draft.stations.size()]]
		draft.stations.append(grid.ghost.merged({"x":cell.x,"y":cell.y}))
	var machines: Array=placed.filter(func(id): return id[0]=="stations").map(func(id): return id[1])
	return {"plan":draft,"machines":machines} if not machines.is_empty() else {}

## Points the arrows of the work through the preview on this tile, and says in one line what it changes, or "".
func look_ahead(cell: Vector2i) -> String:
	grid.flow=[]
	if not grid.floor_or_wall(cell) or not grid.draft.get("stations") is Array: return ""
	var ahead: Dictionary=plan_ahead(cell)
	if ahead.is_empty(): return ""
	grid.flow=Group.flow(grid,ahead.plan,ahead.machines)
	if known.get("text","")!=source.text:
		known={"text":source.text,"model":Scenario.parse(source.text).get("model")}
		if known.model!=null: known.now=LayoutTest.outlook(known.model,grid.draft)
	return LayoutTest.outlook_text(known.now,LayoutTest.outlook(known.model,ahead.plan)) if known.model!=null else ""

## The mouse on the plan: a press picks or paints, a drag moves or keeps painting, letting go ends it.
func point_at(cell: Vector2i, point: Vector2, phase: String) -> void:
	if phase=="cancel":
		let_go()
		return
	var tool: String=brush_key()
	if phase=="add" and (tool!="pick" or moving): phase="press" # Shift means nothing to the other tools
	test.close()
	if phase=="release":
		var shift: Vector2i=grid.shift
		grid.shift=Vector2i.ZERO
		end_stroke()
		if shift!=Vector2i.ZERO: move_picked(shift)
		elif not grid.box.is_empty(): choose_box(grid.box[0],cell)
		elif not pressed_on.is_empty(): pick(pressed_on)
		pressed_on=[]
		if choosing!="box": box_from=SitePlan.NOWHERE
		return
	if phase=="add":
		grab=SitePlan.NOWHERE # a drag that goes on from here moves nothing
		add(grid.item_at(point),cell)
		return
	if phase=="press":
		end_stroke() # one whose release never came
		grab=cell
		stroke=tool in PAINTS and not moving
		if tool=="pick" and not moving:
			var found: Array=grid.item_at(point)
			if found.is_empty() and grid.selected.has("zones",cell): found=["zones",cell]
			if choosing.is_empty() and found in grid.selected.items and (grid.selected.items.size()>1 or found[0]=="zones"): pressed_on=found
			else:
				var closes_box: bool=choosing=="box" and box_from!=SitePlan.NOWHERE
				choose(found if found.is_empty() or found[0]!="zones" else [],cell)
				if closes_box: grab=SitePlan.NOWHERE # the pointer may slip on the second corner
				elif found.is_empty() and choosing.is_empty(): box_from=cell
			return
		stroke_floor="#" if grid.floor_has(cell) else "."
		if grid.floor_or_wall(cell): edit_tile(cell)
		return
	if tool=="pick":
		if moving or grab==SitePlan.NOWHERE: return
		if box_from!=SitePlan.NOWHERE:
			if cell!=box_from or not grid.box.is_empty(): grid.box=[box_from,cell]
			grid.queue_redraw()
		elif choosing.is_empty() and not grid.selected.items.is_empty():
			if grid.shift!=cell-grab:
				grid.shift=cell-grab
				show_note(cell)
			grid.queue_redraw()
	elif stroke and cell!=grab and grid.floor_or_wall(cell):
		grab=cell
		if tool=="floor" and grid.floor_has(cell)==(stroke_floor=="."): return
		if tool!="floor" and (grid.structure if tool in ["wall","column"] else grid.zones).get(cell,"erase")==tool: return
		edit_tile(cell)

func pick(what: Array) -> void: select([what] if not what.is_empty() else [])

func select(what: Array) -> void:
	grid.selected.items=what
	grid.queue_redraw()
	var draft=read_draft()
	if draft.is_empty(): return
	feedback.text=""
	show_details(draft)

## A click or Enter on a tile with the select tool.
func choose(found: Array, cell: Vector2i) -> void:
	if choosing=="add": add(found,cell)
	elif choosing=="take": take(found,cell)
	elif choosing!="box": pick(found)
	elif box_from==SitePlan.NOWHERE:
		box_from=cell
		feedback.text=L.t("Choose the opposite corner of the box.")
	else: choose_box(box_from,cell)

## Adds what is on the tile to the selection, or takes it out. On free floor that is the whole area the tile belongs to.
func add(found: Array, cell: Vector2i) -> void:
	var more: Array=[found] if not found.is_empty() else Group.area_at(grid.zones,cell)
	if more.is_empty(): return
	grid.selected.toggle(more)
	select(grid.selected.items)

## A copy of what is on the tile, with all its settings, in the hand. On free floor that is the whole area (#1901).
func take(found: Array, cell: Vector2i) -> void:
	var what: Array=[found] if not found.is_empty() else Group.area_at(grid.zones,cell)
	if what.is_empty():
		feedback.text=L.t("Nothing stands there to copy.")
		return
	if brush_key()!="pick": let_go()
	select(what)
	hold_selected(true)

func choose_box(from: Vector2i, to: Vector2i) -> void:
	stop_choosing()
	select(Group.in_box(grid.draft,grid.zones,from,to))
	if grid.selected.items.is_empty(): feedback.text=L.t("Nothing stands in that box.")

func stop_choosing() -> void:
	choosing=""
	box_from=SitePlan.NOWHERE
	grid.box=[]
	pressed_on=[]

func stop_moving() -> void:
	if moving: grid.ghost={}
	moving=false
	grid.queue_redraw()

## Why something of this size cannot stand on these tiles, or "".
func place_problem(draft: Dictionary, at: Vector2i, size: Vector2i) -> String:
	for y in size.y:
		for x in size.x:
			var cell: Vector2i=at+Vector2i(x,y)
			if not grid.floor_has(cell): return "It does not fit there. Choose free floor inside the walls."
			if cell==grid.receiving_cell() or cell==grid.dispatch_cell(): return "Keep the entry and the exit free."
			if not SitePlan.standing(draft,cell).is_empty(): return "Something already stands there."
	return ""

## What a tool puts on the plan, or nothing for a tool that does not.
func held_item(key: String) -> Dictionary:
	if key=="person": return {"skills":[0],"hourly_wage":30}
	if key.begins_with("saved:"):
		var group: Dictionary=Group.from_blueprint(card_order.filter(func(node): return node.get_meta("part","")==key)[0].get_meta("group"))
		return {"group":group,"footprint":[group.size.x,group.size.y]}
	if not key.begins_with("machine:"): return {}
	var machine: Dictionary=cards().filter(func(row): return str(row.id)==key.trim_prefix("machine:"))[0]
	return {"kind":int(machine.stage),"name":str(machine.name),"footprint":machine.footprint.map(func(side): return int(side)),
		"process_minutes":int(machine.minutes),"output_buffer":int(machine.output_buffer)}

func ghost_problem(cell: Vector2i) -> String:
	if grid.ghost.has("group"): return Group.problem(grid,grid.draft,grid.ghost.group,cell,grid.selected.items if moving else [])
	return place_problem(grid.draft,cell,SitePlan.size_of(grid.ghost))

func place_new(draft: Dictionary, cell: Vector2i) -> void:
	var kind: String=grid.ghost_kind
	var there: Array=SitePlan.standing(draft,cell)
	if not there.is_empty() and grid.ghost.get("group",{}).get("items",[]).size()<2:
		pick(there)
		return
	if grid.ghost.has("group"):
		paste_group(draft,cell)
		return
	var problem: String=place_problem(draft,cell,SitePlan.size_of(grid.ghost))
	var list: Array=SitePlan.items(draft,kind)
	if problem.is_empty() and list.size()>=(Scenario.MAX_WORKERS if kind=="workers" else 32): problem="The scenario supports no more of these."
	if not problem.is_empty():
		feedback.text=Sound.refused(self,problem)
		return
	var item: Dictionary=grid.ghost.duplicate(true)
	item.merge({"x":cell.x,"y":cell.y},true)
	if kind=="workers": item.name=Group.free_name(list)
	draft[kind]=list+[item]
	grid.picked=[kind,list.size()]
	write_draft(draft)
	grid.just_placed=Rect2i(cell,SitePlan.size_of(item))
	if kind=="stations": remember_part(UsedParts.of(item))

func paste_group(draft: Dictionary, cell: Vector2i) -> void:
	var group: Dictionary=grid.ghost.group
	if group.items.any(func(entry): return entry.id[0]=="zones") and not refresh_zones(draft.site): return
	var problem: String=Group.problem(grid,draft,group,cell)
	if problem.is_empty() and not Group.has_room(draft,group): problem="The scenario supports no more of these."
	if not problem.is_empty():
		feedback.text=Sound.refused(self,problem)
		return
	var done: Dictionary=Group.paste(grid,draft,group,cell)
	grid.selected.items=done.chosen
	write_draft(draft)
	grid.just_placed=Rect2i(cell,group.size)
	remember_part(UsedParts.of(group.items[0].item) if in_hand=="copy" and group.items.size()==1 and group.items[0].id[0]=="stations" else in_hand)
	say_lost_belts(done.lost)

func move_picked(by: Vector2i) -> void:
	var group: Dictionary=cut_selected()
	if not group.is_empty(): put_group(group,group.at+by)

func turn_picked() -> void:
	var group: Dictionary=cut_selected()
	if group.is_empty(): return
	Group.turn(group)
	put_group(group,group.at)

func cut_selected() -> Dictionary:
	var draft=read_draft()
	return Group.cut(draft,grid.selected.items) if not draft.is_empty() and not grid.selected.items.is_empty() else {}

## The selected things go where the group says, all or none, as one step to undo.
func put_group(group: Dictionary, at: Vector2i) -> void:
	var own: Array=grid.selected.items
	stop_moving()
	var draft=read_draft()
	if draft.is_empty() or own.any(func(id): return id[0]=="zones") and not refresh_zones(draft.site): return
	var problem: String=Group.problem(grid,draft,group,at,own)
	if not problem.is_empty():
		feedback.text=Sound.refused(self,problem)
		return
	var done: Dictionary=Group.move(grid,draft,group,at,own)
	grid.selected.items=done.chosen
	write_draft(draft)
	say_lost_belts(done.lost)

func say_lost_belts(count: int) -> void:
	if count>0: feedback.text=L.f("Belts that lost their drawn way: %d. Draw it again under Goods, Belts & handoffs.",[count])

## The selected things in the hand: they follow the pointer until a tile is chosen.
func hold_selected(copies: bool) -> void:
	var group: Dictionary=cut_selected()
	if group.is_empty(): return
	if copies: use_tool("copy")
	else:
		stop_choosing()
		moving=true
	grid.ghost={"group":group,"footprint":[group.size.x,group.size.y]}
	grid.queue_redraw()
	show_note(grid.aimed_cell())
	feedback.text=L.t("Choose where the copy stands." if copies else "Choose the new tile.")

## Carries out one of the builder actions. Returns whether there was something to do.
func act(action: String) -> bool:
	match action:
		"undo": restore_draft(undo_drafts,redo_drafts,false)
		"redo": restore_draft(redo_drafts,undo_drafts,true)
		"take" when grid.aimed_cell()!=SitePlan.NOWHERE: take(grid.aimed_item(),grid.aimed_cell())
		"add","box","take":
			if brush_key()!="pick": let_go()
			var on: bool=choosing!=action
			stop_choosing()
			stop_moving()
			if on: choosing=action
			show_details(grid.draft)
			feedback.text=L.t({"add":"Choose things one by one. A second click takes one out again.","box":"Choose the first corner of the box.","take":"Choose what to copy."}[action]) if on else ""
		"turn" when grid.ghost.has("group"):
			Group.turn(grid.ghost.group)
			grid.ghost.footprint.reverse()
			grid.queue_redraw()
			show_note(grid.aimed_cell())
		"turn" when not grid.ghost.is_empty() and grid.ghost_kind=="stations":
			grid.ghost.rotation=(int(grid.ghost.get("rotation",0))+1)%4
			grid.queue_redraw()
			show_note(grid.aimed_cell())
		_:
			if grid.selected.items.is_empty() or action=="turn" and not can_turn(): return false
			match action:
				"turn": turn_picked()
				"move": hold_selected(false)
				"copy": hold_selected(true)
				"remove": remove_picked()
	return true

## One person or one area tile looks the same from every side.
func can_turn() -> bool: return grid.picked.is_empty() or grid.picked[0]=="stations"

## The keys of the builder actions, + and - zoom, Home shows the whole site; never while a text field has the keyboard.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or not is_visible_in_tree() or get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit: return
	var key: int=event.keycode
	if shell!=null and not event.is_command_or_control_pressed():
		var pressed: int=shell.event_key(event)
		if shell.meant_key(pressed)!=pressed: key=shell.meant_key(pressed)
	var action: String=Builder.action_of(key,event.is_command_or_control_pressed(),event.shift_pressed)
	if key==KEY_C and action.is_empty() and not event.is_command_or_control_pressed(): action="copy" # C alone copied here before both builders had the same keys
	if not action.is_empty():
		if not act(action): return
	elif event.is_command_or_control_pressed(): return
	elif event.keycode in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD]: zoom_plan(ZOOM_STEP,aimed_point())
	elif event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]: zoom_plan(1.0/ZOOM_STEP,aimed_point())
	elif key==KEY_HOME: show_whole()
	else: return
	get_viewport().set_input_as_handled()

## Takes the selected things away, all or none, with the belts that ended at a machine among them.
func remove_picked() -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	var chosen: Array=grid.selected.items.duplicate()
	if chosen.any(func(id): return id[0]=="zones") and not refresh_zones(draft.site): return
	var links: Array=SitePlan.items(draft,"links").filter(func(link): return Group.owner(draft,chosen,Group.tile(link.get("from")))<0 and Group.owner(draft,chosen,Group.tile(link.get("to")))<0)
	var gone: int=SitePlan.items(draft,"links").size()-links.size()
	var problem: String=""
	if gone>0: draft.links=links
	if chosen.any(func(id): return id[0]=="workers") and chosen.filter(func(id): return id[0]=="workers").size()>=draft.workers.size(): problem="A plan needs at least one person."
	chosen.sort_custom(func(a,b): return a[0]<b[0] or a[0]==b[0] and a[0]!="zones" and a[1]>b[1]) # the last first, so that the numbers stay right
	for id in chosen:
		if not problem.is_empty(): break
		if id[0]=="workers": draft.workers.remove_at(id[1])
		elif id[0]=="zones": Zones.set_tile(draft.site,id[1],"")
		else:
			var words: String=Group.name_of(id,draft.stations[id[1]])
			problem=update_equipment(draft,"stations",id[1],{},true)
			if not problem.is_empty() and chosen.size()>1: problem=L.f("%s: %s",[words,L.t(problem)])
	if not problem.is_empty():
		feedback.text=Sound.refused(self,problem)
		return
	grid.picked=[]
	write_draft(draft)
	if gone>0: feedback.text=L.f("Belts that ended there went too: %d.",[gone])

## The buttons that change what is selected, from the list of builder actions.
func action_buttons(row: Control, actions: Array) -> void:
	for action in actions:
		if action=="turn" and not can_turn(): continue
		var button: Button=tool_button(row,action.capitalize()+"Picked",Builder.ACTIONS[action].text)
		button.tooltip_text=Builder.key_hint(action,Builder.ACTIONS[action].key if shell==null else shell.builder_key(action))
		if action in Builder.ON_PLAN:
			button.toggle_mode=true
			button.button_pressed=choosing==action
		button.pressed.connect(func(): act(action))

func save_button(row: Control) -> void:
	if grid.selected.items.any(func(id): return id[0]!="workers"): tool_button(row,"SaveGroup","Save as a group…").pressed.connect(open_save_group)

func open_save_group() -> void:
	var dialog: ConfirmationDialog=tool_dialog("Save as a group","Save")
	var body: VBoxContainer=dialog.get_child(0)
	var field=LineEdit.new()
	field.name="GroupName"
	field.placeholder_text="Name of the group"
	field.accessibility_name="Name of the group"
	field.max_length=48
	body.add_child(field)
	dialog.register_text_enter(field)
	var words=Label.new()
	words.custom_minimum_size.x=450
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.text="The group appears with the machine pictures, here and on the running floor. A name you used before replaces that group. People are not saved with it."
	body.add_child(words)
	dialog.confirmed.connect(func():
		var problem: String=save_group(field.text)
		if problem.is_empty(): dialog.queue_free()
		else: words.text=Sound.refused(self,problem))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	field.grab_focus()

## Puts the selected machines and areas in the library. Returns why not, or "".
func save_group(caption: String) -> String:
	if caption.strip_edges().is_empty(): return "Give the group a name."
	var blueprint: Dictionary=Group.to_blueprint(cut_selected(),caption.strip_edges())
	if blueprint.is_empty(): return "This selection cannot be saved as a group. Choose fewer things."
	var problem: String=LayoutTools.keep(blueprint)
	if not problem.is_empty(): return problem
	show_saved_groups()
	feedback.text=L.f("Saved group: %s",blueprint.name)
	return ""

func show_group_details(draft: Dictionary) -> void:
	var title=Label.new()
	title.text=L.f("Selected: %d",[grid.selected.items.size()])
	title.add_theme_font_override("font",UiTheme.strong_font())
	details.add_child(title)
	var names: Array=[]
	var tiles: int=0
	for id in grid.selected.items:
		if id[0]=="zones": tiles+=1
		else: names.append(Group.name_of(id,draft[id[0]][id[1]]))
	if tiles>0: names.append(L.f("Area tiles: %d",[tiles]))
	var list=Label.new()
	list.text=" · ".join(names)
	list.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	details.add_child(list)
	var row=HFlowContainer.new()
	details.add_child(row)
	action_buttons(row,Builder.ON_SELECTION+Builder.ON_PLAN)
	save_button(row)

## T-111: what is picked on the plan, with the few things people change most. The full editors stay one press away.
func show_details(draft: Dictionary) -> void:
	var focused: Control=details.get_viewport().gui_get_focus_owner() if details.is_inside_tree() else null
	var held: String=str(focused.name) if focused!=null and details.is_ancestor_of(focused) else ""
	Nodes.clear_children(details)
	if grid.selected.items.size()>1 or not grid.picked.is_empty() and grid.picked[0]=="zones": show_group_details(draft)
	else: show_one(draft)
	var again: Control=details.find_child(held,true,false) if not held.is_empty() else null
	if again!=null: again.grab_focus()

func show_one(draft: Dictionary) -> void:
	if grid.picked.is_empty() or grid.picked[1]>=SitePlan.items(draft,grid.picked[0]).size():
		grid.picked=[]
		var challenge: Dictionary=Challenges.of(draft)
		var words: String=DuelUi.task(draft) if challenge.is_empty() else L.t(challenge.name)+"\n"+Challenges.task(challenge)
		if not words.is_empty():
			var task=Label.new()
			task.name="Challenge"
			task.text=words
			task.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			details.add_child(task)
		var select_row=HFlowContainer.new()
		if brush_key()=="pick": action_buttons(select_row,Builder.ON_PLAN)
		if brush_key()=="pick" and show_problems(draft):
			details.add_child(select_row)
			return
		var hint=Label.new()
		hint.text="Click a tile to place it. R turns it, the right button lets go."
		if brush_key()=="pick": hint.text="Click a machine or a person to change it, or drag it to move it. Drag over free floor to select several things."
		elif grid.ghost.is_empty(): hint.text="Click a tile, or drag over several." if brush_key() in PAINTS else "Click a tile on the plan."
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		details.add_child(hint)
		if brush_key()=="pick": details.add_child(select_row)
		else: select_row.free()
		return
	var item: Dictionary=draft[grid.picked[0]][grid.picked[1]]
	var station: bool=grid.picked[0]=="stations"
	var title=Label.new()
	title.text=machine_name(item) if station else str(item.get("name",""))
	title.add_theme_font_override("font",UiTheme.strong_font())
	details.add_child(title)
	var row=HFlowContainer.new()
	if station:
		var facts=Label.new()
		facts.text=machine_facts(draft,grid.picked[1])
		facts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		details.add_child(facts)
		for problem in problems:
			if problem.get("station",-1)==grid.picked[1]: add_problem(draft,problem)
	else: add_person_fields(item)
	details.add_child(row)
	action_buttons(row,Builder.ON_SELECTION+Builder.ON_PLAN)
	save_button(row)
	if station: tool_button(row,"PickedSettings","All settings…").pressed.connect(func(): open_equipment_editor("stations",grid.picked[1]))
	details.add_child(HSeparator.new())

## What stops this plan or an order in it: words, the tile it is about, and the machine nobody can work.
func find_problems(draft: Dictionary) -> Array:
	var found: Array=[]
	var skills: Array=[]
	for worker in SitePlan.items(draft,"workers"):
		for skill in worker.get("skills",[]): skills.append(int(skill))
	# A plan without people gets the standard crew, who can do every step.
	for index in (SitePlan.items(draft,"stations").size() if draft.has("workers") else 0):
		var item: Dictionary=draft.stations[index]
		var kind: int=int(item.get("kind",0))
		if kind in skills or kind<0 or kind>=CARD_STAGES: continue
		found.append({"text":L.f("Nobody here can do %s.",[L.t(Scenario.Model.TYPES[kind])]),"cell":SitePlan.corner(item),"station":index,"skill":kind})
	for row in Checks.inspect(source.text):
		if row.blocking or row.group=="Machines": found.append({"text":L.dynamic(row.text),"cell":row.tile if row.tile!=Checks.NO_TILE else SitePlan.NOWHERE})
	return found

## With nothing picked, the page beside the plan lists what is wrong. Returns whether anything is.
func show_problems(draft: Dictionary) -> bool:
	if problems.is_empty(): return false
	var title=Label.new()
	title.text="Before this can work"
	title.add_theme_font_override("font",UiTheme.strong_font())
	details.add_child(title)
	for row in problems.slice(0,4): add_problem(draft,row)
	return true

func add_problem(draft: Dictionary, row: Dictionary) -> void:
	var words=Label.new()
	words.text="! "+row.text
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_color_override("font_color",UiTheme.TANGERINE_DARK)
	details.add_child(words)
	if not row.has("skill"): return
	var people: Array=range(draft.workers.size())
	people.sort_custom(func(a,b): return draft.workers[a].get("skills",[]).size()<draft.workers[b].get("skills",[]).size())
	var pupil: int=people[0]
	var teach: Button=tool_button(details,"Teach",L.f("Teach %s",[str(draft.workers[pupil].get("name",""))]))
	teach.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	teach.pressed.connect(func():
		change_person(pupil,func(worker): worker.skills.append(row.skill)))

## Its minutes and, once the plan holds together, the walk from the step before it.
func machine_facts(draft: Dictionary, index: int) -> String:
	var item: Dictionary=draft.stations[index]
	var kind: int=clampi(int(item.get("kind",0)),0,2)
	var result: Dictionary=Scenario.parse(source.text)
	var defaults=draft.get("process_minutes",[])
	var minutes: int=int(item.get("process_minutes",defaults[kind] if defaults is Array and defaults.size()>kind else 0))
	var words: String=L.f("%d min for each batch",minutes) if minutes>0 else L.t("Usual minutes for each batch")
	if not result.has("model") or kind==0: return words
	var model=result.model
	var steps: Array=[]
	for other in model.s.stations.size():
		if int(model.s.stations[other].kind)!=kind-1: continue
		var path: Array=model.path_between(model.service_cell(other),model.service_cell(index))
		if not path.is_empty(): steps.append([path.size(),LayoutTest.shown_name(model.station_name(model.s.stations[other]))])
	if steps.is_empty(): return words
	steps.sort()
	return words+"\n"+L.f("%d steps from %s",[steps[0][0],steps[0][1]])

func add_person_fields(item: Dictionary) -> void:
	var index: int=grid.picked[1]
	var skills=HFlowContainer.new()
	details.add_child(skills)
	for skill in 3:
		var tick=CheckBox.new()
		tick.name="Skill%d" % skill
		tick.text=Scenario.Model.TYPES[skill]
		tick.button_pressed=item.get("skills",[]).any(func(known): return int(known)==skill)
		tick.toggled.connect(func(on: bool): change_person(index,func(worker):
			worker.skills=worker.skills.filter(func(known): return int(known)!=skill)
			if on: worker.skills.append(skill)))
		skills.add_child(tick)
	var pay=HBoxContainer.new()
	details.add_child(pay)
	var caption=Label.new()
	caption.text="Pay per hour ($)"
	pay.add_child(caption)
	var wage=SpinBox.new()
	wage.name="Wage"
	wage.max_value=1000
	wage.value=int(item.get("hourly_wage",0))
	wage.get_line_edit().accessibility_name="Pay per hour ($)"
	wage.value_changed.connect(func(value: float): change_person(index,func(worker): worker.hourly_wage=int(value)))
	pay.add_child(wage)

func change_person(index: int, change: Callable) -> void:
	var draft=read_draft()
	if draft.is_empty(): return
	change.call(draft.workers[index])
	if draft.workers[index].skills.is_empty():
		show_details(read_draft())
		feedback.text=Sound.refused(self,"Everyone needs at least one skill.")
		return
	write_draft(draft)

func measure_tile(site: Dictionary, cell: Vector2i) -> void:
	if measure_start.x<0:
		measure_start=cell
		feedback.text=L.f("Select a second tile to measure from (%d, %d).",[cell.x,cell.y])
		return
	var offset=cell-measure_start
	var distance=Vector2(offset).length()
	var tile_cm: int=int(site.tile_cm) if Units.whole(site.get("tile_cm"),25,500) else 0
	feedback.text=L.f("Centre to centre: %.2f tiles (%d across, %d deep).",[distance,absi(offset.x),absi(offset.y)])
	if tile_cm>0: feedback.text+=" "+physical_distance(distance,tile_cm)
	measure_start=Vector2i(-1,-1)

func physical_distance(tiles: float, tile_cm: int) -> String:
	var metres=tiles*tile_cm/100.0
	if Localization.feet: return Localization.show("%.2f m" % metres)
	return "%.2f m (%.2f ft)" % [metres,metres/0.3048]








