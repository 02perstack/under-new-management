extends PanelContainer
## Build catalogue screen: production-stage and site tabs, machine cards with size, crew skill,
## install cost and capability, a detail panel, and a Place action that hands the chosen catalogue
## template (planner_equipment_templates.gd all_process()) to the live floor placement tool.
## Accessibility (ACC-021): arrows move between tabs, cards and Place; Enter on a card goes to Place;
## Escape in the detail panel returns to the card; the selected tab, filter and card are marked by
## text as well as colour; focus rings are never clipped; large text wraps instead of truncating.
## Localisation (ACC-022): every label goes through localization.gd, catalogue rows keyed by id.

const UiTheme=preload("res://game/ui/ui_theme.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Templates=preload("res://game/sim/planner_equipment_templates.gd")
const L=preload("res://game/ui/localization.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
const Nodes=preload("res://game/ui/nodes.gd")
const Simulation=preload("res://game/sim/simulation.gd")
const SITE_TABS=[
	["storage","Storage"],["handling","Handling & vehicles"],["packing","Packing & shipping"],
	["rooms","Rooms & work areas"],["site","Docks, yard & walls"]
]
const FILTERS=["All","Fits my floor","Affordable"]
const SELECTED_MARK="• "
## Padding inside scroll areas so the 4 px focus ring drawn outside a control is never clipped.
const RING_ROOM=8
## The printed 16-bit catalogue: a desk, a bound book and two paper pages.
const DESK=Color("3d2b23")
const COVER=Color("8f3b2c")
const PAGE=Color("f7ecd4")
const SQUARED=["Button","CardButton","CardButtonOn","ChipButton","ChipButtonOn","AccentButton","TealButton"]
## Every fixed player-facing template this screen shows; localization_coverage_tests.gd checks each
## has Spanish text, and checks the source has no other literal assigned to a visible property.
const UI_STRINGS=["Build","BUDGET","SITE","Search machines and capabilities","Search the catalogue","Done building",
	"PRODUCTION STAGES","UNM SUPPLY CO. · PAGE %d OF %d","No. %d","All","Fits my floor","Affordable","Search: %s","%d machines match",
	"%d machines · each handles different stock, sizes and volumes","%d items · placed and sized in the site planner",
	"%s tab, %d items","selected","Selected","Footprint in tiles","Crew skill","Install cost","%s slots","Capacity","%s kg","Load",
	"Licence","Driver licence needed","Ability multiplier","%s, %d by %d tiles, crew skill %s, install $%s","%s · %s department",
	"Footprint","Height","Works on","Cycle","Crew","Needs","Buffer","Price","%s × %s m (%d × %d tiles)","%s m","Up to %d kg and %d cm",
	"%d min per batch","%s qualification","%s kW power","%d batches out","Makes possible: %s.","Place · $%s","Place %s for $%s",
	"Choose a floor tile next. R rotates, Escape cancels.","Open site planner…","Open the site planner",
	"Racks, vehicles, packing, rooms and site items are laid out in the site planner, which starts a new scenario.",
	"Laid out in the site planner. Starting a planned site replaces the unsaved shift.","Restart the shift to change the layout.",
	"Not enough cash: $%s needed.","This machine is larger than the floor.","%s packing up to %s kg / %s cm, %s min each",
	"%s kg, %s cm wide, %s min per tile","%s ×%s","Yes","No","%d × %d tiles · 1 tile = %s m",
	"Arrows move between cards. Enter goes to Place. Escape returns to the card.",
	"Storage","Handling & vehicles","Packing & shipping","Rooms & work areas","Docks, yard & walls"]

## Sprite for a catalogue row (ACC-087): machines from machine_art.gd, every site item from floor_art.gd
## (placed items by id, vehicles by their toward-camera body, rooms by their first kit). Null when none exists.
static func art_texture(id: String, machine: bool) -> Texture2D:
	if machine: return MachineArt.texture(id)
	for suffix in ["","_toward_empty","_toward_body","_a"]:
		var found: Texture2D=FloorArt.texture(id+suffix)
		if found!=null: return found
	return null

class Glyph extends Control:
	var colour: Color=UiTheme.TANGERINE
	var footprint: Vector2i=Vector2i.ONE
	var role: String="process"
	var texture: Texture2D

	func _draw() -> void:
		var ink=UiTheme.INK
		var area=Rect2(Vector2(4,4),size-Vector2(8,8))
		draw_rect(area,colour.lerp(UiTheme.CREAM,0.72))
		# Checkerboard dither, fading in toward the foot of the picture, as old printed sprites did.
		for y in range(int(area.size.y*0.45),int(area.size.y)-3,4):
			for x in range((y/4%2)*4,int(area.size.x)-3,8):
				draw_rect(Rect2(area.position+Vector2(x,y),Vector2(4,4)),Color(colour,0.28))
		draw_rect(area,ink,false,2.0)
		if texture!=null:
			var fit: float=minf((area.size.x-4)/texture.get_width(),(area.size.y-4)/texture.get_height())
			var drawn: Vector2=Vector2(texture.get_size())*fit
			draw_texture_rect(texture,Rect2(area.get_center()-drawn*0.5,drawn),false)
			return
		var cells: Vector2i=Vector2i(clampi(footprint.x,1,6),clampi(footprint.y,1,6))
		var cell: float=minf((area.size.x-12)/cells.x,(area.size.y-12)/cells.y)
		var body=Rect2(area.get_center()-Vector2(cells)*cell*0.5,Vector2(cells)*cell)
		draw_rect(Rect2(body.position+Vector2(3,3),body.size),Color(ink,0.85))
		draw_rect(body,colour)
		for x in range(1,cells.x): draw_line(body.position+Vector2(x*cell,0),body.position+Vector2(x*cell,body.size.y),Color(ink,0.25),1.0)
		for y in range(1,cells.y): draw_line(body.position+Vector2(0,y*cell),body.position+Vector2(body.size.x,y*cell),Color(ink,0.25),1.0)
		draw_rect(body,ink,false,2.0)
		var panel=Rect2(body.position+body.size*Vector2(0.62,0.18),body.size*Vector2(0.26,0.3))
		draw_rect(panel,UiTheme.CREAM)
		draw_rect(panel,ink,false,1.5)
		match role:
			"cut": draw_line(body.position+body.size*Vector2(0.12,0.75),body.position+body.size*Vector2(0.55,0.25),ink,2.5,true)
			"assembly": draw_circle(body.position+body.size*Vector2(0.3,0.6),cell*0.22,ink)
			"inspection": draw_arc(body.position+body.size*Vector2(0.3,0.55),cell*0.25,0,TAU,16,ink,2.0,true)
			_: draw_rect(Rect2(body.position+body.size*Vector2(0.15,0.5),body.size*Vector2(0.35,0.2)),ink)

var host
var tab: String="stage:0"
var filter: int=0
var selected: int=0
var compact: bool=false
var font_extra: int=0
var title_label: Label
var subtitle_label: Label
var budget_value: Label
var site_value: Label
var search: LineEdit
var done_button: Button
var category_box: VBoxContainer
var filter_row: HBoxContainer
var grid: GridContainer
var card_scroll: ScrollContainer
var detail: VBoxContainer
var detail_panel: PanelContainer
var detail_scroll: ScrollContainer
var detail_name: Label
var detail_stage: Label
var detail_facts: GridContainer
var detail_note: Label
var place_button: Button
## Site rows keep a route to the scenario site planner beside direct floor placement.
var planner_button: Button
## PX-031: catalogue machine ids picked for side-by-side comparison (at most COMPARE_LIMIT).
var compare_ids: Array=[]
var compare_button: Button
var compare_label: Label
var feedback: Label
var tab_buttons: Dictionary={}
var filter_buttons: Array[Button]=[]
var cards: Array[Button]=[]
var entries: Array=[]
var category_panel: ScrollContainer
var page_number: Label
var header: HFlowContainer
## [control, property, english] fixed texts re-applied on open so a locale change takes effect.
var fixed_texts: Array=[]


func setup(game) -> void:
	host=game
	name="BuildCatalogue"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var backdrop=StyleBoxFlat.new()
	backdrop.bg_color=DESK
	add_theme_stylebox_override("panel",backdrop)
	theme=book_theme()
	var margin=MarginContainer.new()
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,18)
	add_child(margin)
	var page=VBoxContainer.new()
	page.add_theme_constant_override("separation",14)
	margin.add_child(page)
	build_header(page)
	build_body(page)

## The game's own button and note styles with square, hard-edged corners.
static func book_theme() -> Theme:
	var source: Theme=UiTheme.build()
	var theme_out:=Theme.new()
	for type in SQUARED:
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			if source.has_stylebox(state,type): theme_out.set_stylebox(state,type,squared(source.get_stylebox(state,type)))
	for type in ["NoteTint","ChipPanel","CashChipPanel"]:
		if source.has_stylebox("panel",type): theme_out.set_stylebox("panel",type,squared(source.get_stylebox("panel",type)))
	for state in ["normal","focus"]: theme_out.set_stylebox(state,"LineEdit",squared(source.get_stylebox(state,"LineEdit")))
	return theme_out

static func squared(box: StyleBox) -> StyleBox:
	var copy: StyleBox=box.duplicate()
	if copy is StyleBoxFlat:
		copy.set_corner_radius_all(0)
		copy.anti_aliasing=false
	return copy

## The heading face without smoothing, for a printed-pixel look on large titles only.
static func pixel_font() -> Font:
	var face: Font=UiTheme.heading_font().duplicate(true)
	var file: FontFile=face.base_font.duplicate() if face is FontVariation and face.base_font is FontFile else null
	if file!=null:
		file.antialiasing=TextServer.FONT_ANTIALIASING_NONE
		file.subpixel_positioning=TextServer.SUBPIXEL_POSITIONING_DISABLED
		face.base_font=file
	return face

static func sheet(fill: Color, border: int, padding: int, shadow: int=0) -> StyleBoxFlat:
	var style: StyleBoxFlat=UiTheme.panel_style(fill,0,Color(0,0,0,0.45),border,shadow)
	style.anti_aliasing=false
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: style.set_content_margin(side,padding)
	return style

## Title, search and the Done button.
func build_header(page: VBoxContainer) -> void:
	header=HFlowContainer.new()
	header.name="Header"
	header.add_theme_constant_override("h_separation",10)
	header.add_theme_constant_override("v_separation",8)
	page.add_child(header)
	var title_chip=PanelContainer.new()
	title_chip.theme_type_variation="ChipPanel"
	var title=Label.new()
	title.theme_type_variation="HeadingLabel"
	title.add_theme_color_override("font_color",UiTheme.TANGERINE_DARK)
	fixed(title,"Build")
	title_chip.add_child(title)
	header.add_child(title_chip)
	budget_value=chip(header,"BUDGET","CashChipPanel")
	site_value=chip(header,"SITE","ChipPanel")
	var spacer=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	search=LineEdit.new()
	search.name="CatalogueSearch"
	fixed(search,"Search machines and capabilities","placeholder_text")
	search.custom_minimum_size=Vector2(300,UiTheme.TARGET)
	search.clear_button_enabled=true
	search.text_changed.connect(func(_text): selected=0; rebuild_cards())
	header.add_child(search)
	done_button=Button.new()
	done_button.name="DoneBuilding"
	fixed(done_button,"Done building")
	done_button.theme_type_variation="TealButton"
	done_button.custom_minimum_size.y=UiTheme.TARGET
	done_button.pressed.connect(close)
	header.add_child(done_button)

## Category list, machine cards and the detail panel with its actions.
func build_body(page: VBoxContainer) -> void:
	var body=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",0) # index tabs sit against the book
	page.add_child(body)
	category_panel=ScrollContainer.new()
	category_panel.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	category_panel.follow_focus=true
	category_panel.custom_minimum_size.x=236
	body.add_child(category_panel)
	category_box=VBoxContainer.new()
	category_box.name="Categories"
	category_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	category_box.add_theme_constant_override("separation",6)
	ring_room(category_panel).add_child(category_box)
	desk_caption(category_box,"PRODUCTION STAGES")
	var stages: Array=Catalogue.data().get("stages",[])
	for index in stages.size():
		add_tab("stage:%d" % index,Color(str(stages[index].get("colour","#e8743b"))))
	desk_caption(category_box,"SITE")
	for site_tab in SITE_TABS:
		add_tab("site:"+site_tab[0],Color.TRANSPARENT)
	var book=PanelContainer.new()
	book.name="Book"
	book.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	book.add_theme_stylebox_override("panel",sheet(COVER,3,10,6))
	body.add_child(book)
	var spread=HBoxContainer.new()
	spread.add_theme_constant_override("separation",0)
	book.add_child(spread)
	var left_page=PanelContainer.new()
	left_page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left_page.add_theme_stylebox_override("panel",sheet(PAGE,2,12))
	spread.add_child(left_page)
	var centre=VBoxContainer.new()
	centre.add_theme_constant_override("separation",10)
	left_page.add_child(centre)
	var spine=ColorRect.new()
	spine.color=COVER.darkened(0.45)
	spine.custom_minimum_size.x=8
	spread.add_child(spine)
	title_label=Label.new()
	title_label.theme_type_variation="HeadingLabel"
	title_label.add_theme_font_override("font",pixel_font())
	title_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	centre.add_child(title_label)
	subtitle_label=Label.new()
	subtitle_label.theme_type_variation="CaptionLabel"
	subtitle_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	centre.add_child(subtitle_label)
	filter_row=HBoxContainer.new()
	filter_row.name="Filters"
	filter_row.add_theme_constant_override("separation",8)
	centre.add_child(filter_row)
	for index in FILTERS.size():
		var chip_button=Button.new()
		chip_button.name="Filter%d" % index
		chip_button.custom_minimum_size.y=UiTheme.TARGET
		chip_button.toggle_mode=true
		chip_button.pressed.connect(func(): filter=index; selected=0; rebuild_cards())
		filter_row.add_child(chip_button)
		filter_buttons.append(chip_button)
	card_scroll=ScrollContainer.new()
	card_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	card_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.follow_focus=true
	centre.add_child(card_scroll)
	grid=GridContainer.new()
	grid.name="Cards"
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	ring_room(card_scroll).add_child(grid)
	page_number=Label.new()
	page_number.theme_type_variation="CaptionLabel"
	page_number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	centre.add_child(page_number)
	detail_panel=PanelContainer.new()
	detail_panel.name="SelectedItem"
	detail_panel.custom_minimum_size.x=300
	detail_panel.add_theme_stylebox_override("panel",sheet(PAGE,2,12))
	spread.add_child(detail_panel)
	detail_scroll=ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.follow_focus=true
	detail_panel.add_child(detail_scroll)
	detail=VBoxContainer.new()
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation",10)
	ring_room(detail_scroll).add_child(detail)
	detail_name=Label.new()
	detail_name.theme_type_variation="HeadingLabel"
	detail_name.add_theme_font_override("font",pixel_font())
	detail_name.add_theme_constant_override("line_spacing",-8)
	detail_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(detail_name)
	detail_stage=Label.new()
	detail_stage.theme_type_variation="CaptionLabel"
	detail_stage.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(detail_stage)
	detail_facts=GridContainer.new()
	detail_facts.name="Facts"
	detail_facts.columns=2
	detail_facts.add_theme_constant_override("h_separation",8)
	detail.add_child(detail_facts)
	var note_panel=PanelContainer.new()
	note_panel.theme_type_variation="NoteTint"
	detail.add_child(note_panel)
	detail_note=Label.new()
	detail_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail_note.custom_minimum_size.x=200
	note_panel.add_child(detail_note)
	place_button=Button.new()
	place_button.name="Place"
	place_button.theme_type_variation="AccentButton"
	place_button.custom_minimum_size.y=48
	place_button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	place_button.pressed.connect(place_selected)
	detail.add_child(place_button)
	planner_button=Button.new()
	planner_button.name="OpenPlanner"
	planner_button.custom_minimum_size.y=UiTheme.TARGET
	planner_button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	planner_button.pressed.connect(open_planner)
	detail.add_child(planner_button)
	compare_button=Button.new()
	compare_button.name="CompareMachine"
	compare_button.custom_minimum_size.y=UiTheme.TARGET
	compare_button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	compare_button.pressed.connect(toggle_compare)
	detail.add_child(compare_button)
	compare_label=Label.new()
	compare_label.name="CompareTable"
	compare_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(compare_label)
	feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_color_override("font_color",UiTheme.WARN_INK)
	detail.add_child(feedback)
	refresh_texts()
	hide()


## Wraps a scroll area's content in padding wide enough for an outside focus ring.
func ring_room(scroll: ScrollContainer) -> MarginContainer:
	var room=MarginContainer.new()
	room.name="RingRoom"
	room.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	room.mouse_filter=Control.MOUSE_FILTER_PASS
	for side in ["left","right","top","bottom"]: room.add_theme_constant_override("margin_"+side,RING_ROOM)
	scroll.add_child(room)
	return room


func fixed(control: Control, english: String, property: String="text") -> void:
	fixed_texts.append([control,property,english])
	control.set(property,L.t(english))


func refresh_texts() -> void:
	for row in fixed_texts:
		row[0].set(row[1],L.t(row[2]))
	UiTheme.set_accessible(search,L.t("Search the catalogue"))
	for index in filter_buttons.size():
		var on: bool=index==filter
		filter_buttons[index].text=(SELECTED_MARK if on else "")+L.t(FILTERS[index])
		UiTheme.set_accessible(filter_buttons[index],L.t(FILTERS[index])+(" · "+L.t("selected") if on else ""))
	refresh_tab_texts()


func chip(parent: Control, caption_text: String, variation: String) -> Label:
	var panel=PanelContainer.new()
	panel.theme_type_variation=variation
	parent.add_child(panel)
	var stack=VBoxContainer.new()
	stack.add_theme_constant_override("separation",-4)
	panel.add_child(stack)
	var small=Label.new()
	small.theme_type_variation="CaptionLabel"
	fixed(small,caption_text)
	stack.add_child(small)
	var value=Label.new()
	value.add_theme_font_override("font",UiTheme.heading_font())
	stack.add_child(value)
	return value


func caption(parent: Control, text: String) -> void:
	var label=Label.new()
	label.theme_type_variation="CaptionLabel"
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	fixed(label,text)
	parent.add_child(label)


## Captions sit on the dark desk beside the book, so they print light.
func desk_caption(parent: Control, text: String) -> void:
	caption(parent,text)
	parent.get_child(-1).add_theme_color_override("font_color",PAGE)


func add_tab(id: String, swatch: Color) -> void:
	var button=Button.new()
	button.name="Tab_"+id.replace(":","_")
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y=UiTheme.TARGET
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.set_meta("tab",id)
	button.pressed.connect(func(): select_tab(id))
	if swatch.a>0:
		# #313: the swatch is the button's icon, so a wrapped name stays beside it instead of under it.
		var image: Image=Image.create(14,14,false,Image.FORMAT_RGBA8)
		image.fill(UiTheme.INK)
		image.fill_rect(Rect2i(2,2,10,10),swatch)
		button.icon=ImageTexture.create_from_image(image)
		for state in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_hover_pressed_color","icon_focus_color"]:
			button.add_theme_color_override(state,Color.WHITE)
		button.set_meta("marker",true)
	category_box.add_child(button)
	tab_buttons[id]=button


func tab_title(id: String) -> String:
	if id.begins_with("stage:"):
		var index: int=int(id.get_slice(":",1))
		return L.stage_long(index,Catalogue.stage(index))
	for site_tab in SITE_TABS:
		if "site:"+site_tab[0]==id: return L.t(site_tab[1])
	return id


func tab_count(id: String) -> int:
	if id.begins_with("stage:"): return Catalogue.machines(int(id.get_slice(":",1))).size()
	return Catalogue.data().get(id.get_slice(":",1),[]).size()


## Selected tab is marked by a leading bullet and "selected" in its accessible name, not colour alone.
func refresh_tab_texts() -> void:
	for id in tab_buttons:
		var button: Button=tab_buttons[id]
		var on: bool=id==tab
		button.text=(SELECTED_MARK if on else "")+"%s · %d" % [tab_title(id),tab_count(id)]
		UiTheme.set_accessible(button,L.f("%s tab, %d items",[tab_title(id),tab_count(id)])+(", "+L.t("selected") if on else ""))


func open(start_tab: String="") -> void:
	host.running=false
	if not start_tab.is_empty(): tab=start_tab
	feedback.text=""
	refresh_texts()
	layout()
	refresh_header()
	select_tab(tab,false)
	show()
	move_to_front()
	var focus: Button=tab_buttons.get(tab)
	if focus!=null: focus.grab_focus.call_deferred()


func close() -> void:
	hide()
	var target: Control=host.hud.rail_button("Build") if host.hud!=null else null
	if target!=null and target.is_visible_in_tree(): target.grab_focus.call_deferred()


func refresh_header() -> void:
	budget_value.text=L.money(int(host.model.s.cash))
	var tile_m: float=float(Catalogue.data().get("tile_m",2.0))
	var tile_cm: int=int(host.model.s.get("site",{}).get("tile_cm",0))
	if tile_cm>0: tile_m=tile_cm/100.0
	site_value.text=L.f("%d × %d tiles · 1 tile = %s m",[host.model.site_width(),host.model.site_height(),L.num(snappedf(tile_m,0.01))])


## Digits grouped for the current locale (delegates to the ACC-031 formatter).
static func group_digits(value: int) -> String:
	return L.number(value)


func select_tab(id: String, reset_selection: bool=true) -> void:
	if not tab_buttons.has(id): id="stage:0"
	tab=id
	if reset_selection: selected=0
	for key in tab_buttons:
		var button: Button=tab_buttons[key]
		button.theme_type_variation="CardButtonOn" if key==tab else ""
		button.button_pressed=false
	refresh_tab_texts()
	rebuild_cards()


func is_stage_tab() -> bool:
	return tab.begins_with("stage:")


func stage_index() -> int:
	return int(tab.get_slice(":",1)) if is_stage_tab() else -1


## Rows for the current tab, search and filter. Machine rows carry their all_process() index.
## Search matches the English catalogue text and the text shown in the player's language.
func current_entries() -> Array:
	var query: String=search.text.strip_edges().to_lower()
	var rows: Array=[]
	var machines: Array=Catalogue.machines()
	var offset: int=Templates.PROCESS.size()
	if is_stage_tab() or not query.is_empty():
		for index in machines.size():
			var machine: Dictionary=machines[index]
			if query.is_empty() and int(machine.stage)!=stage_index(): continue
			if not query.is_empty():
				var stage: Dictionary=Catalogue.stage(int(machine.stage))
				var haystack: String="%s %s %s %s %s %s" % [machine.name,machine.capability,stage.get("long",""),
					L.machine_name(machine),L.machine_capability(machine),L.stage_long(int(machine.stage),stage)]
				if not haystack.to_lower().contains(query): continue
			rows.append({"machine":machine,"template":offset+index})
	else:
		var section: String=tab.get_slice(":",1)
		for row in Catalogue.data().get(section,[]): rows.append({"site":row,"section":section})
	if filter>0:
		rows=rows.filter(func(row): return not row.has("machine") or passes_filter(row))
	return rows


func passes_filter(row: Dictionary) -> bool:
	var spec: Array=Templates.all_process()[row.template]
	if filter==1:
		var columns: int=host.model.site_width()
		var rows: int=host.model.site_height()
		return (spec[2]<=columns and spec[3]<=rows) or (spec[3]<=columns and spec[2]<=rows)
	if filter==2: return host.model.s.cash>=install_cost(spec)
	return true


static func install_cost(spec: Array) -> int:
	if spec.size()>8: return int(spec[8])
	return int(Simulation.PRICES[int(spec[1])])


func rebuild_cards() -> void:
	entries=current_entries()
	for index in filter_buttons.size():
		filter_buttons[index].theme_type_variation="ChipButtonOn" if index==filter else "ChipButton"
		filter_buttons[index].button_pressed=index==filter
		filter_buttons[index].disabled=not is_stage_tab() and search.text.strip_edges().is_empty() and index>0
	refresh_texts_for_filters()
	var query: String=search.text.strip_edges()
	if not query.is_empty():
		title_label.text=L.f("Search: %s",query)
		subtitle_label.text=L.f("%d machines match",entries.size())
	elif is_stage_tab():
		title_label.text=tab_title(tab)
		subtitle_label.text=L.f("%d machines · each handles different stock, sizes and volumes",entries.size())
	else:
		title_label.text=tab_title(tab)
		subtitle_label.text=L.f(Placement.TEXT.tab_subtitle,entries.size())
	var pages: Array=tab_buttons.keys()
	page_number.text=L.f("UNM SUPPLY CO. · PAGE %d OF %d",[pages.find(tab)+1,pages.size()])
	for card in cards:
		grid.remove_child(card)
		card.queue_free()
	cards.clear()
	for index in entries.size():
		var card=make_card(entries[index],index)
		grid.add_child(card)
		cards.append(card)
	selected=clampi(selected,0,maxi(0,entries.size()-1))
	show_detail()
	layout()


func refresh_texts_for_filters() -> void:
	for index in filter_buttons.size():
		var on: bool=index==filter
		filter_buttons[index].text=(SELECTED_MARK if on else "")+L.t(FILTERS[index])
		UiTheme.set_accessible(filter_buttons[index],L.t(FILTERS[index])+(" · "+L.t("selected") if on else ""))


## Tab and controller shoulders cycle inside the catalogue: categories, filters, cards, detail, header.
## Arrow keys use explicit neighbours: tabs → selected card → Place, grid rows and columns, and back.
func update_focus_chain() -> void:
	var ordered: Array[Control]=[]
	collect_focus(category_box,ordered)
	collect_focus(filter_row,ordered)
	collect_focus(grid,ordered)
	collect_focus(detail_panel,ordered)
	collect_focus(header,ordered)
	for index in ordered.size():
		ordered[index].focus_next=ordered[index].get_path_to(ordered[(index+1)%ordered.size()])
		ordered[index].focus_previous=ordered[index].get_path_to(ordered[posmod(index-1,ordered.size())])
	update_arrow_neighbours()


func update_arrow_neighbours() -> void:
	var tab_button: Button=tab_buttons.get(tab)
	var card: Button=cards[selected] if selected>=0 and selected<cards.size() else null
	var first_filter: Button=filter_buttons[0]
	var place_ready: bool=place_button.is_visible_in_tree() and not place_button.disabled
	for button in tab_buttons.values():
		if card!=null: button.focus_neighbor_right=button.get_path_to(card)
	var columns: int=maxi(1,grid.columns)
	for index in cards.size():
		var item: Button=cards[index]
		var column: int=index%columns
		item.focus_neighbor_left=item.get_path_to(cards[index-1] if column>0 else tab_button)
		if column<columns-1 and index+1<cards.size(): item.focus_neighbor_right=item.get_path_to(cards[index+1])
		elif place_ready: item.focus_neighbor_right=item.get_path_to(place_button)
		else: item.focus_neighbor_right=item.get_path_to(item)
		item.focus_neighbor_top=item.get_path_to(cards[index-columns] if index>=columns else first_filter)
		var below: Button=item
		if index+columns<cards.size(): below=cards[index+columns]
		elif index/columns<(cards.size()-1)/columns: below=cards.back()
		item.focus_neighbor_bottom=item.get_path_to(below)
	if card!=null: place_button.focus_neighbor_left=place_button.get_path_to(card)
	for chip_button in filter_buttons:
		if not cards.is_empty(): chip_button.focus_neighbor_bottom=chip_button.get_path_to(cards[0])


func collect_focus(parent: Node, found: Array[Control]) -> void:
	for child in parent.get_children():
		if child is Control and child.visible and child.focus_mode==Control.FOCUS_ALL and not (child is BaseButton and child.disabled):
			found.append(child)
		if child is Control and child.visible: collect_focus(child,found)


## Escape inside the detail panel returns to the selected card; elsewhere it closes the catalogue.
func _input(event) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"): return
	var focused: Control=get_viewport().gui_get_focus_owner()
	if focused!=null and detail_panel.is_ancestor_of(focused) and selected<cards.size():
		cards[selected].grab_focus()
		get_viewport().set_input_as_handled()


func focus_place() -> void:
	if place_button.is_visible_in_tree() and not place_button.disabled: place_button.grab_focus()
	elif selected<cards.size(): cards[selected].grab_focus()


func make_card(entry: Dictionary, index: int) -> Button:
	var card=Button.new()
	card.name="Card%d" % index
	card.focus_mode=Control.FOCUS_ALL
	card.clip_contents=true
	card.pressed.connect(func(): selected=index; show_detail())
	card.focus_entered.connect(func(): if selected!=index: selected=index; show_detail())
	card.gui_input.connect(func(event): if event.is_action_pressed("ui_accept") and not event.is_echo(): focus_place.call_deferred())
	var stack=VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left=10
	stack.offset_right=-10
	stack.offset_top=8
	stack.offset_bottom=-10
	stack.add_theme_constant_override("separation",4)
	card.add_child(stack)
	var number=Label.new()
	number.name="Number"
	number.theme_type_variation="CaptionLabel"
	number.mouse_filter=Control.MOUSE_FILTER_IGNORE
	number.text=L.f("No. %d",(tab_buttons.keys().find(tab)+1)*100+index+1)
	stack.add_child(number)
	var glyph=Glyph.new()
	glyph.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	glyph.name="Art"
	glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
	glyph.custom_minimum_size.y=96
	stack.add_child(glyph)
	var title=Label.new()
	title.name="Name"
	title.add_theme_font_override("font",UiTheme.heading_font())
	title.add_theme_constant_override("line_spacing",-8)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(title)
	var does=Label.new()
	does.name="Does"
	does.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	does.max_lines_visible=2
	does.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	does.clip_text=true
	does.custom_minimum_size.y=1
	does.size_flags_vertical=Control.SIZE_EXPAND_FILL
	does.add_theme_color_override("font_color",Color("4a4038"))
	does.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(does)
	var tags=HFlowContainer.new()
	tags.name="Tags"
	tags.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tags.add_theme_constant_override("h_separation",4)
	tags.add_theme_constant_override("v_separation",4)
	stack.add_child(tags)
	var spoken: String
	var described: String
	if entry.has("machine"):
		var machine: Dictionary=entry.machine
		var spec: Array=Templates.all_process()[entry.template]
		var stage: Dictionary=Catalogue.stage(int(machine.stage))
		glyph.colour=Color(str(stage.get("colour","#e8743b")))
		glyph.footprint=Vector2i(int(spec[2]),int(spec[3]))
		glyph.role=str(stage.get("role","process"))
		glyph.texture=art_texture(str(machine.id),true)
		title.text=L.machine_name(machine)
		does.text=L.machine_capability(machine)
		var skill: String=L.stage_name(int(machine.skill),Catalogue.stage(int(machine.skill)))
		tag(tags,"%d × %d" % [spec[2],spec[3]],UiTheme.CREAM,"Footprint in tiles")
		tag(tags,skill,UiTheme.CREAM,"Crew skill")
		tag(tags,L.money(install_cost(spec)),UiTheme.TEAL_TINT,"Install cost")
		card.set_meta("template",entry.template)
		spoken=L.f("%s, %d by %d tiles, crew skill %s, install $%s",[title.text,spec[2],spec[3],skill,group_digits(install_cost(spec))])
		described=does.text
	else:
		var row: Dictionary=entry.site
		glyph.colour=UiTheme.TEAL if entry.section in ["handling","packing"] else UiTheme.BUTTER
		glyph.role="site"
		glyph.footprint=Placement.default_size(str(row.id))
		glyph.texture=art_texture(str(row.id),false)
		title.text=L.row_text(row,"name")
		does.text=site_summary(row)
		if row.has("capacity"): tag(tags,L.f("%s slots",L.num(row.capacity)),UiTheme.CREAM,"Capacity")
		if row.has("capacity_kg"): tag(tags,L.f("%s kg",L.num(row.capacity_kg)),UiTheme.CREAM,"Load")
		if row.get("licence",false): tag(tags,L.t("Licence"),UiTheme.BUTTER_TINT,"Driver licence needed")
		if row.has("ability"): tag(tags,"×%s" % L.num(row.multiplier),UiTheme.TEAL_TINT,"Ability multiplier")
		if Placement.placeable(str(row.id)): tag(tags,L.money(Placement.price(str(row.id))),UiTheme.TEAL_TINT,"Install cost")
		spoken=title.text
		described=does.text
	var mark=tag(tags,SELECTED_MARK+L.t("Selected"),UiTheme.PEACH,"selected")
	mark.name="SelectedMark"
	mark.visible=false
	card.set_meta("spoken",spoken)
	card.set_meta("described",described)
	UiTheme.set_accessible(card,spoken,described)
	return card


func tag(parent: Control, text: String, fill: Color, meaning: String) -> PanelContainer:
	var box=PanelContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style=UiTheme.panel_style(fill,0,UiTheme.INK,2,0)
	style.anti_aliasing=false
	style.content_margin_left=5
	style.content_margin_right=5
	style.content_margin_top=0
	style.content_margin_bottom=0
	box.add_theme_stylebox_override("panel",style)
	box.tooltip_text=L.t(meaning)
	var label=Label.new()
	label.text=text
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",UiTheme.strong_font())
	box.add_child(label)
	parent.add_child(box)
	return box


static func site_summary(row: Dictionary) -> String:
	if row.has("note"): return L.row_text(row,"note")
	if row.has("ability"): return L.f("%s ×%s",[ability_name(str(row.ability)),L.num(row.multiplier)])
	if row.has("format"): return L.f("%s packing up to %s kg / %s cm, %s min each",[L.row_text(row,"format"),L.num(row.max_kg),L.num(row.max_cm),L.num(row.minutes)])
	if row.has("capacity_kg"):
		if row.has("width_cm") and row.has("minutes_per_tile"): return L.f("%s kg, %s cm wide, %s min per tile",[L.num(row.capacity_kg),L.num(row.width_cm),L.num(row.minutes_per_tile)])
		return L.f("%s kg",L.num(row.capacity_kg))+" · "+kind_name(str(row.get("kind","site")))
	return kind_name(str(row.get("kind","site")))


static func ability_name(ability: String) -> String:
	return L.catalogue("ability."+ability,ability.replace("_"," ").capitalize())


static func kind_name(kind: String) -> String:
	return L.catalogue("kind."+kind,kind.replace("_"," ").capitalize())


static func field_name(field: String) -> String:
	return L.catalogue("field."+field,field.replace("_"," ").capitalize())


## A site row value as the player reads it: words keyed by catalogue id, booleans as Yes/No.
static func field_value(row: Dictionary, field: String) -> String:
	var value=row[field]
	match field:
		"kind": return kind_name(str(value))
		"ability": return ability_name(str(value))
		"direction": return L.catalogue("direction."+str(value),str(value).capitalize())
		"format": return L.row_text(row,"format")
	if value is bool: return L.t("Yes" if value else "No")
	if value is Array: return L.show(" × ".join(value.map(func(item): return L.num(item)))+" m")
	return L.num(value)


func selected_entry() -> Dictionary:
	return entries[selected] if selected>=0 and selected<entries.size() else {}


func show_detail() -> void:
	for card_index in cards.size():
		var on: bool=card_index==selected
		var card: Button=cards[card_index]
		card.theme_type_variation="CardButtonOn" if on else "CardButton"
		var mark: Control=card.find_child("SelectedMark",true,false)
		if mark!=null: mark.visible=on
		UiTheme.set_accessible(card,str(card.get_meta("spoken",""))+(", "+L.t("selected") if on else ""),str(card.get_meta("described","")))
	Nodes.clear_children(detail_facts)
	feedback.text=""
	var entry: Dictionary=selected_entry()
	detail_panel.visible=not entry.is_empty()
	planner_button.visible=not entry.is_empty() and not entry.has("machine")
	compare_button.visible=not entry.is_empty() and entry.has("machine")
	compare_label.text=compare_text(compare_ids,host.model)
	compare_label.visible=compare_ids.size()>=1
	if entry.is_empty():
		place_button.disabled=true
		update_focus_chain.call_deferred()
		return
	if entry.has("machine"):
		var machine: Dictionary=entry.machine
		var spec: Array=Templates.all_process()[entry.template]
		var stage: Dictionary=Catalogue.stage(int(machine.stage))
		var size_m: Array=machine.size_m
		var department: Dictionary={"id":str(stage.get("department","")),"name":str(stage.get("department","")).capitalize()}
		detail_name.text=L.machine_name(machine)
		detail_stage.text=L.f("%s · %s department",[L.stage_long(int(machine.stage),stage),L.department_name(department)])
		fact("Footprint",L.f("%s × %s m (%d × %d tiles)",[L.num(size_m[0]),L.num(size_m[1]),spec[2],spec[3]]))
		fact("Height",L.f("%s m",L.num(size_m[2])))
		fact("Works on",L.f("Up to %d kg and %d cm",[spec[5],spec[6]]))
		fact("Cycle",L.f("%d min per batch",spec[4]))
		fact("Crew",L.f("%s qualification",L.stage_name(int(machine.skill),Catalogue.stage(int(machine.skill)))))
		fact("Needs",L.f("%s kW power",L.num(machine.power_kw)))
		fact("Buffer",L.f("%d batches out",spec[7]))
		fact("Price",L.money(install_cost(spec)))
		detail_note.text=L.f("Makes possible: %s.",L.machine_capability(machine))
		var cost: int=install_cost(spec)
		place_button.text=L.f("Place · $%s",group_digits(cost))
		UiTheme.set_accessible(place_button,L.f("Place %s for $%s",[detail_name.text,group_digits(cost)]),L.t("Choose a floor tile next. R rotates, Escape cancels."))
		var reason: String=place_blocker(spec)
		place_button.disabled=not reason.is_empty()
		feedback.text=reason
		compare_button.text=L.t("Remove from compare") if str(machine.id) in compare_ids else L.t("Add to compare")
		UiTheme.set_accessible(compare_button,compare_button.text,L.t("Compare speed, price, upkeep, staffing and ports with other machines before placing."))
	else:
		var row: Dictionary=entry.site
		detail_name.text=L.row_text(row,"name")
		detail_stage.text=tab_title("site:"+entry.section)
		for key in row:
			if key in ["id","name","note"]: continue
			fact_text(field_name(str(key)),field_value(row,str(key)))
		var id: String=str(row.id)
		var tiles: Vector2i=Placement.default_size(id)
		var size_m: Array=row.get("size_m",[])
		if size_m.size()>=2: fact("Footprint",L.f("%s × %s m (%d × %d tiles)",[L.num(size_m[0]),L.num(size_m[1]),tiles.x,tiles.y]))
		var cost: int=Placement.price(id)
		fact("Price",L.money(cost))
		detail_note.text=site_summary(row)+"
"+L.f(Placement.TEXT.effect,Placement.effect_text(host.model.s,id))
		place_button.text=L.f("Place · $%s",group_digits(cost))
		UiTheme.set_accessible(place_button,L.f("Place %s for $%s",[detail_name.text,group_digits(cost)]),L.t(Placement.TEXT.place_help))
		planner_button.text=L.t("Open site planner…")
		UiTheme.set_accessible(planner_button,L.t("Open the site planner"),L.t("Racks, vehicles, packing, rooms and site items are laid out in the site planner, which starts a new scenario."))
		var reason: String=site_blocker(cost)
		place_button.disabled=not reason.is_empty()
		feedback.text=reason
	update_focus_chain.call_deferred()


func fact(term: String, value: String) -> void:
	fact_text(L.t(term),value)


func fact_text(term: String, value: String) -> void:
	var key=Label.new()
	key.text=term
	key.theme_type_variation="CaptionLabel"
	key.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	key.custom_minimum_size.x=96 if not compact else 130
	detail_facts.add_child(key)
	var answer=Label.new()
	answer.text=value
	answer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	answer.custom_minimum_size.x=140 if not compact else 180
	answer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	detail_facts.add_child(answer)
	apply_fonts(detail_facts)


func place_blocker(spec: Array) -> String:
	if host.model.shift_ended(): return L.t("Restart the shift to change the layout.")
	if host.model.s.cash<install_cost(spec): return L.f("Not enough cash: $%s needed.",group_digits(install_cost(spec)))
	var columns: int=host.model.site_width()
	var rows: int=host.model.site_height()
	if not ((spec[2]<=columns and spec[3]<=rows) or (spec[3]<=columns and spec[2]<=rows)): return L.t("This machine is larger than the floor.")
	return ""


func site_blocker(cost: int) -> String:
	if host.model.shift_ended(): return L.t("Restart the shift to change the layout.")
	if host.model.s.cash<cost: return L.f("Not enough cash: $%s needed.",group_digits(cost))
	return ""


func open_planner() -> void:
	hide()
	host.open_site_setup()


func place_selected() -> void:
	var entry: Dictionary=selected_entry()
	if entry.is_empty(): return
	if not entry.has("machine"):
		var reason: String=site_blocker(Placement.price(str(entry.site.id)))
		if not reason.is_empty():
			feedback.text=reason
			return
		hide()
		host.begin_site_build(str(entry.site.id))
		return
	var spec: Array=Templates.all_process()[entry.template]
	var why: String=place_blocker(spec)
	if not why.is_empty():
		feedback.text=why
		return
	hide()
	host.begin_catalogue_build(spec)


func layout() -> void:
	var pixels=Vector2(host.get_window().size)
	compact=UiTheme.compact_window(pixels)
	font_extra=2*int(host.shell.settings.get_value("accessibility","floor_text",false))
	var body_size: int=(21 if compact else 14)+font_extra
	category_panel.custom_minimum_size.x=300 if compact else 236
	detail_panel.custom_minimum_size.x=360 if compact else 300
	search.custom_minimum_size.x=220 if compact else 300
	var screen_width: float=minf(size.x,host.ui.size.x) if host.ui!=null else size.x
	var sides: float=maxf(category_panel.custom_minimum_size.x,category_panel.get_combined_minimum_size().x)+maxf(detail_panel.custom_minimum_size.x,detail_panel.get_combined_minimum_size().x)
	var available: float=maxf(320.0,screen_width-36-sides-32-2*RING_ROOM-card_scroll.get_v_scroll_bar().get_combined_minimum_size().x-4)
	grid.columns=clampi(int(available/(230.0 if compact else 152.0)),1,5)
	var card_width: float=floorf((available-12*(grid.columns-1)-14)/grid.columns)
	for card in cards: card.custom_minimum_size=Vector2(card_width,(330 if compact else 228)+font_extra*14)
	title_label.add_theme_font_size_override("font_size",(36 if compact else 28)+font_extra)
	detail_name.add_theme_font_size_override("font_size",(30 if compact else 21)+font_extra)
	for button in tab_buttons.values():
		button.custom_minimum_size.y=60 if compact else UiTheme.TARGET
	apply_fonts(self,body_size)
	fit_cards.call_deferred()
	update_focus_chain.call_deferred()


## Cards in a row share the tallest card's height; a long (translated) name or large text makes the
## card taller instead of being cut off.
func fit_cards() -> void:
	var base: float=(330 if compact else 228)+font_extra*14
	for card in cards:
		if not is_instance_valid(card): continue
		var stack: Control=card.get_child(0)
		card.custom_minimum_size.y=maxf(base,stack.get_combined_minimum_size().y+18)


func apply_fonts(root: Node, body_size: int=-1) -> void:
	if body_size<0: body_size=(21 if compact else 14)+font_extra
	for child in root.get_children():
		if child==title_label or child==detail_name: continue
		if child is Label:
			var small: bool=child.theme_type_variation=="CaptionLabel" or child.get_parent().get_parent() is HFlowContainer
			var heading: bool=child.name=="Name" or child==budget_value or child==site_value
			child.add_theme_font_size_override("font_size",body_size-(3 if small else 0)+(3 if heading else 0))
		elif child is Button or child is LineEdit:
			child.add_theme_font_size_override("font_size",body_size)
		apply_fonts(child,body_size)


# ---------------------------------------------------------------- PX-031 filter and compare

const COMPARE_LIMIT=4
## The catalogue has no tier field: a machine's tier is its crew qualification (skill stage) plus one,
## so tier 1 needs the basic cutting qualification and higher tiers need later-stage qualifications.
static func machine_tier(machine: Dictionary) -> int:
	return int(machine.get("skill",0))+1

## Catalogue machines matching every given criterion: "process" (stage id), "fits" (Vector2i floor
## tiles, either orientation), "max_tiles" (footprint area) and "tier" (exact). Missing keys match all.
static func filter_machines(criteria: Dictionary) -> Array:
	return Catalogue.machines().filter(func(machine):
		if criteria.has("process") and int(machine.stage)!=int(criteria.process): return false
		var w: int=int(machine.footprint[0])
		var h: int=int(machine.footprint[1])
		if criteria.has("fits"):
			var fits: Vector2i=criteria.fits
			if not ((w<=fits.x and h<=fits.y) or (h<=fits.x and w<=fits.y)): return false
		if criteria.has("max_tiles") and w*h>int(criteria.max_tiles): return false
		if criteria.has("tier") and machine_tier(machine)!=int(criteria.tier): return false
		return true)

## Side-by-side comparison rows from the catalogue figures that placement and the simulation use:
## speed (minutes per batch), price (charged on placement), upkeep (power draw, kW), staffing (the
## qualification an operator needs, one operator per machine) and ports (operator face plus output buffer).
static func compare_rows(ids: Array) -> Array:
	var rows: Array=[]
	for id in ids:
		for machine in Catalogue.machines():
			if str(machine.id)!=str(id): continue
			rows.append({"id":str(machine.id),"name":str(machine.name),"speed_minutes":int(machine.minutes),
				"price":Catalogue.game_price(machine),"upkeep_kw":float(machine.power_kw),"staffing":1,
				"qualification":int(machine.skill),"tier":machine_tier(machine),
				"footprint":Vector2i(int(machine.footprint[0]),int(machine.footprint[1])),
				"ports":{"work_face":1,"output_buffer":int(machine.output_buffer)}})
	return rows

static func compare_text(ids: Array, model=null) -> String:
	var lines: Array=[]
	for row in compare_rows(ids):
		lines.append(L.f("%s: %d min · %s · %s kW · 1 operator (tier %d) · %d × %d tiles · out %d",[
			L.machine_name(Catalogue.machines().filter(func(m): return str(m.id)==row.id).front()),row.speed_minutes,
			L.money(row.price),L.num(row.upkeep_kw),row.tier,row.footprint.x,row.footprint.y,row.ports.output_buffer]))
		var machine: Dictionary=Catalogue.machines().filter(func(m): return str(m.id)==row.id).front()
		lines[-1]+=" · "+L.f("%d clear tile(s) to service",int(machine.get("service_tiles",1)))
		if model!=null:
			var limit: Dictionary=Capital.constraint(model)
			if not limit.is_empty():
				lines[-1]+=" · "+(L.t("its stage is the bottleneck now: speed pays") if int(limit.kind)==int(machine.stage) else L.f("not the bottleneck now (%s is): extra speed waits",L.t(str(limit.stage))))
	return "\n".join(lines)

func toggle_compare() -> void:
	var entry: Dictionary=selected_entry()
	if entry.is_empty() or not entry.has("machine"): return
	var id: String=str(entry.machine.id)
	if id in compare_ids: compare_ids.erase(id)
	else:
		compare_ids.append(id)
		while compare_ids.size()>COMPARE_LIMIT: compare_ids.pop_front()
	show_detail()
