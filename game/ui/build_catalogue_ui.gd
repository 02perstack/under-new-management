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
const Print=preload("res://game/ui/catalogue_print.gd")
const SITE_TABS=[
	["storage","Storage"],["handling","Handling & vehicles"],["packing","Packing & shipping"],
	["rooms","Rooms & work areas"],["site","Docks, yard & walls"]
]
const FILTERS=["All","Fits my floor","Affordable"]
const SELECTED_MARK="• "
## Padding inside scroll areas so the 4 px focus ring drawn outside a control is never clipped.
const RING_ROOM=8
## Invented makers, one per production stage, and the line each one sells with.
const MAKERS=[
	["HARROW & FINCH","Straight cuts. No second thoughts."],
	["BELLAMY BENCHWORKS","Everything within arm's reach."],
	["TRUELINE INSTRUMENTS","If it's out, you'll know."],
	["OAKSHAW FORMING","Bent to your will."],
	["PELLMAN MACHINE TOOL","Holds tolerance all shift."],
	["ARCWELL WELDING","Joins that stay joined."],
	["GLOSS & GRAIN","The finish your customer sees."],
	["CORVALE ELECTRICAL","Wired right, first time."],
]
const HOUSE_MAKER=["UNM SUPPLY CO.","Everything else your floor needs."]
## Every fixed player-facing template this screen shows; localization_coverage_tests.gd checks each
## has Spanish text, and checks the source has no other literal assigned to a visible property.
const UI_STRINGS=["Build","BUDGET","SITE","Search machines and capabilities","Search the catalogue","Done building",
	"PRODUCTION STAGES","ORDER FORM","Under New Management · Supply Catalogue","Best price","Fastest","Can't afford","Not available","Not available now","Bar and tube","Sheet and plate","Boards and mixed materials","Benches and kits","Pressing and fitting","Lines and large builds","Checking and measuring","Testing and release","Bending and curving","Punching and stamping","Shaping and pressing","Milling","Turning and repair","Holes and bores","Precision finishing","Arc welding","Sheet and stud welding","Other joining","Surface preparation","Coating and curing","Cosmetic finish","Wiring and looms","Boards and soldering","No. %d","◄ Previous page","Next page ►",
	"%d min per batch · up to %d kg · %s kW","Straight cuts. No second thoughts.","Everything within arm's reach.","If it's out, you'll know.","Bent to your will.","Holds tolerance all shift.","Joins that stay joined.","The finish your customer sees.","Wired right, first time.","Everything else your floor needs.","All","Fits my floor","Affordable","Search: %s","%d machines match",
	"%d machines · each handles different stock, sizes and volumes","%d items · placed and sized in the site planner",
	"%s tab, %d items","selected","Selected","Footprint in tiles","Crew skill","Install cost","%s slots","Capacity","%s kg","Load",
	"Licence","Driver licence needed","Ability multiplier","%s, %d by %d tiles, crew skill %s, install $%s","%s · %s department",
	"Footprint","Height","Works on","Cycle","Crew","Needs","Buffer","Price","%s × %s m (%d × %d tiles)","%s m","Up to %d kg and %d cm",
	"%d min per batch","%s qualification","%s kW power","%d batches out","Makes possible: %s.","Place · $%s","Place %s for $%s",
	"Choose a floor tile next. R rotates, Escape cancels.","Open site planner…","Open the site planner",
	"Racks, vehicles, packing, rooms and site items are laid out in the site planner, which starts a new scenario.",
	"Laid out in the site planner. Starting a planned site replaces the unsaved shift.","Continue to the next shift first, then change the layout.",
	"Not enough cash: $%s needed.","This machine is larger than the floor.","%s packing up to %s kg / %s cm, %s min each",
	"%s kg, %s cm wide, %s min per tile","%s ×%s","Yes","No","%d × %d tiles · 1 tile = %s m",
	"Arrows move between cards. Enter goes to Place. Escape returns to the card.",
	"Storage","Handling & vehicles","Packing & shipping","Rooms & work areas","Docks, yard & walls"]

## Sprite for a catalogue row (ACC-087): machines from machine_art.gd, every site item from floor_art.gd
## (placed items by id, vehicles by their toward-camera body, rooms by their first kit). Null when none exists.
static func art_texture(id: String, machine: bool) -> Texture2D:
	if machine: return MachineArt.texture(id,true)
	for suffix in ["","_toward_empty","_toward_body","_a"]:
		var found: Texture2D=FloorArt.texture(id+suffix)
		if found!=null: return found
	return null

## What each machine is for. The book lists a section's machines in these groups.
const THEMES=[
	["Bar and tube",["m00","m01","m09"]],
	["Sheet and plate",["m03","m04","m05","m06"]],
	["Boards and mixed materials",["m02","m07","m08"]],
	["Benches and kits",["m50","m51","m52"]],
	["Pressing and fitting",["m53","m54","m55"]],
	["Lines and large builds",["m56","m57","m58","m59"]],
	["Checking and measuring",["m70","m71","m72","m73","m74"]],
	["Testing and release",["m75","m76","m77","m78","m79"]],
	["Bending and curving",["m10","m11","m16","m17"]],
	["Punching and stamping",["m12","m13","m14"]],
	["Shaping and pressing",["m15","m18","m19"]],
	["Milling",["m20","m21","m22"]],
	["Turning and repair",["m23","m24"]],
	["Holes and bores",["m25","m26","m29"]],
	["Precision finishing",["m27","m28"]],
	["Arc welding",["m30","m31","m32","m36"]],
	["Sheet and stud welding",["m33","m34","m35"]],
	["Other joining",["m37","m38","m39"]],
	["Surface preparation",["m40","m41","m42","m43","m44"]],
	["Coating and curing",["m45","m46","m47","m49"]],
	["Cosmetic finish",["m48"]],
	["Wiring and looms",["m60","m61","m64","m65","m66"]],
	["Boards and soldering",["m62","m63","m67","m68","m69"]],
]

static func theme_index(id: String) -> int:
	for index in THEMES.size():
		if id in THEMES[index][1]: return index
	return THEMES.size()


## The words a machine earns against the others sold for the same job.
static func stamps(machine: Dictionary) -> Array[String]:
	var found: Array[String]=[]
	var rivals: Array=Catalogue.machines(int(machine.stage)).filter(func(other): return theme_index(str(other.id))==theme_index(str(machine.id)))
	if rivals.size()<2: return found
	if rivals.all(func(other): return str(other.id)==str(machine.id) or Catalogue.game_price(other)>Catalogue.game_price(machine)): found.append("Best price")
	if rivals.all(func(other): return str(other.id)==str(machine.id) or int(other.minutes)>int(machine.minutes)): found.append("Fastest")
	return found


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
var right_number: Label
var flip: Control
var pages: Control
var flip_at: float=1.0
var flip_side: int=1
var flip_tween: Tween
var header: HFlowContainer
var heads: BoxContainer
var masthead: Label
var gutter: Control
## Machines down one page; two when both fit whole, otherwise one.
var rows: int=2
## The first machine on the open page, so a resize keeps the reader's place.
var page_first: int=0
var fit_queued: bool=false
## Fits left for these cards, so two sizes can never take turns for ever.
var fits_left: int=0
## False once the larger picture has squeezed the text of these cards too far.
var large_picture: bool=true
## [control, property, english] fixed texts re-applied on open so a locale change takes effect.
var fixed_texts: Array=[]


func setup(game) -> void:
	host=game
	name="BuildCatalogue"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel",Print.box(Color("3b281c")))
	theme=Print.theme()
	draw.connect(Print.desk.bind(self))
	var margin=MarginContainer.new()
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,18)
	add_child(margin)
	var page=VBoxContainer.new()
	page.add_theme_constant_override("separation",14)
	margin.add_child(page)
	build_header(page)
	build_body(page)

## Title, search and the Done button.
func build_header(page: VBoxContainer) -> void:
	header=HFlowContainer.new()
	header.name="Header"
	header.add_theme_constant_override("h_separation",18)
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
	title_chip.visible=false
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
	book.add_theme_stylebox_override("panel",Print.box(Color.TRANSPARENT,13))
	book.draw.connect(Print.cover.bind(book))
	body.add_child(book)
	var spread=HBoxContainer.new()
	spread.add_theme_constant_override("separation",0)
	book.add_child(spread)
	var left_page=PanelContainer.new()
	left_page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left_page.add_theme_stylebox_override("panel",Print.box(Color.TRANSPARENT,24))
	left_page.draw.connect(func(): Print.page(left_page,int(left_page.get_meta("leaf",0)),grid.columns==1))
	pages=left_page
	spread.add_child(left_page) # one sheet; the spine is drawn down its middle
	var centre=VBoxContainer.new()
	centre.add_theme_constant_override("separation",6)
	left_page.add_child(centre)
	heads=BoxContainer.new()
	heads.add_theme_constant_override("separation",64)
	centre.add_child(heads)
	var left_head=VBoxContainer.new()
	var right_head=VBoxContainer.new()
	right_head.alignment=BoxContainer.ALIGNMENT_END
	for half in [left_head,right_head]:
		half.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		heads.add_child(half)
	title_label=Label.new()
	title_label.theme_type_variation="HeadingLabel"
	title_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	masthead=Label.new()
	masthead.theme_type_variation="CaptionLabel"
	masthead.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	masthead.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	masthead.add_theme_color_override("font_color",Print.RED)
	masthead.add_theme_font_override("font",Print.tight())
	masthead.uppercase=true
	fixed(masthead,"Under New Management · Supply Catalogue")
	left_head.add_child(masthead)
	left_head.add_child(title_label)
	subtitle_label=Label.new()
	subtitle_label.theme_type_variation="CaptionLabel"
	subtitle_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	left_head.add_child(subtitle_label)
	filter_row=HBoxContainer.new()
	filter_row.name="Filters"
	filter_row.add_theme_constant_override("separation",8)
	right_head.add_child(filter_row)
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
	card_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	centre.add_child(card_scroll)
	grid=GridContainer.new()
	grid.name="Cards"
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",64) # the gutter between the two leaves
	grid.add_theme_constant_override("v_separation",12)
	ring_room(card_scroll).add_child(grid)
	var turner=HBoxContainer.new()
	centre.add_child(turner)
	turn_corner(turner,"◄ Previous page",-1)
	page_number=Label.new()
	page_number.theme_type_variation="CaptionLabel"
	page_number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	page_number.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	turner.add_child(page_number)
	gutter=Control.new()
	gutter.custom_minimum_size.x=64
	turner.add_child(gutter)
	right_number=Label.new()
	right_number.theme_type_variation="CaptionLabel"
	right_number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	right_number.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	turner.add_child(right_number)
	turn_corner(turner,"Next page ►",1)
	flip=Control.new()
	flip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	flip.draw.connect(draw_flip)
	left_page.add_child(flip)
	# The scroll range settles a frame after the cards do; keep the open page in place when it does.
	card_scroll.get_v_scroll_bar().changed.connect(func(): card_scroll.scroll_vertical=roundi(current_spread()*spread_height()))
	card_scroll.gui_input.connect(wheel_turns_page)
	card_scroll.resized.connect(queue_fit) # the page height is only known once laid out
	detail_panel=PanelContainer.new()
	detail_panel.name="SelectedItem"
	detail_panel.custom_minimum_size.x=300
	var slip_margin: StyleBoxFlat=Print.box(Color.TRANSPARENT,22)
	slip_margin.content_margin_top=50
	detail_panel.add_theme_stylebox_override("panel",slip_margin)
	detail_panel.draw.connect(Print.slip.bind(detail_panel))
	var gap=Control.new()
	gap.custom_minimum_size.x=22
	body.add_child(gap)
	body.add_child(detail_panel)
	var clip_holder=Control.new() # drawn over the slip's own contents
	clip_holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_holder.draw.connect(Print.clip.bind(clip_holder))
	detail_panel.add_child(clip_holder)
	detail_scroll=ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.follow_focus=true
	detail_panel.add_child(detail_scroll)
	detail=VBoxContainer.new()
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation",10)
	ring_room(detail_scroll).add_child(detail)
	var form_title=Label.new()
	form_title.add_theme_font_override("font",Print.spaced())
	form_title.add_theme_color_override("font_color",Print.RED)
	form_title.uppercase=true
	fixed(form_title,"ORDER FORM")
	detail.add_child(form_title)
	detail_name=Label.new()
	detail_name.theme_type_variation="HeadingLabel"
	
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
	detail_facts.add_theme_constant_override("v_separation",5)
	detail_facts.draw.connect(Print.leaders.bind(detail_facts))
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
	value.add_theme_font_override("font",Print.headline())
	value.add_theme_color_override("font_color",Print.ON_DESK)
	small.add_theme_color_override("font_color",Color(Print.ON_DESK,0.7))
	stack.add_child(value)
	return value


func caption(parent: Control, text: String) -> void:
	var label=Label.new()
	label.theme_type_variation="CaptionLabel"
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	fixed(label,text)
	parent.add_child(label)


## Mouse shortcut only: keyboard and controller turn pages by moving between the machines.
func turn_corner(parent: Control, text: String, side: int) -> void:
	var button=Button.new()
	button.focus_mode=Control.FOCUS_NONE
	button.custom_minimum_size=Vector2(72,58)
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	fixed(button,text,"tooltip_text")
	button.draw.connect(Print.corner.bind(button,side))
	button.mouse_entered.connect(button.queue_redraw)
	button.mouse_exited.connect(button.queue_redraw)
	button.pressed.connect(func(): turn_page(side))
	parent.add_child(button)


## A leaf sweeping over from one page to the other.
func draw_flip() -> void:
	if flip_at>=1.0: return
	var single: bool=grid.columns==1
	var width: float=0.0 if single else flip.size.x*0.5
	var edge: float=flip.size.x*(1.0-flip_at if flip_side>0 else flip_at) if single else width+width*cos(flip_at*PI)*flip_side
	var lift: float=sin(flip_at*PI)*26.0
	var leaf:=PackedVector2Array([Vector2(width,0),Vector2(edge,-lift),Vector2(edge,flip.size.y-lift),Vector2(width,flip.size.y)])
	if absf(edge-width)<2.0: return
	flip.draw_colored_polygon(leaf,Print.PAPER.darkened(0.03+0.14*sin(flip_at*PI)))
	flip.draw_line(leaf[1],leaf[2],Color(Print.SEPIA,0.8),2.0,true)


func animate_flip(side: int) -> void:
	if host.reduced_motion: return
	flip_side=side
	if flip_tween!=null: flip_tween.kill()
	flip_tween=create_tween()
	flip_tween.tween_method(func(value: float): flip_at=value; flip.queue_redraw(),0.0,1.0,0.35)


func per_view() -> int:
	return rows*maxi(1,grid.columns)


func spread_height() -> float:
	return rows*(cards[0].custom_minimum_size.y+grid.get_theme_constant("v_separation")) if not cards.is_empty() else 1.0


func current_spread() -> int:
	return page_first/per_view()


func spread_count() -> int:
	return maxi(1,ceili(cards.size()/float(per_view())))


## Turning past either end of a section opens the next one, so it reads as one book.
func turn_page(step: int) -> void:
	animate_flip(step)
	var target: int=current_spread()+step
	if (target<0 or target>=spread_count()) and search.text.strip_edges().is_empty():
		var sections: Array=tab_buttons.keys()
		select_tab(sections[posmod(sections.find(tab)+step,sections.size())])
		if step<0: show_spread.call_deferred(spread_count()-1)
		return
	show_spread(clampi(target,0,spread_count()-1))


func show_spread(index: int) -> void:
	page_first=index*per_view()
	card_scroll.scroll_vertical=roundi(index*spread_height())
	show_page_number()


func wheel_turns_page(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: return
	if event.pressed: turn_page(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
	card_scroll.accept_event()


func show_page_number() -> void:
	var leaves: int=mini(2,grid.columns)
	var left: int=leaves*mini(current_spread(),spread_count()-1)+1
	page_number.text="—  %d  —" % left
	right_number.text="—  %d  —" % (left+1)
	pages.set_meta("leaf",tab_buttons.keys().find(tab)*7+left/leaves)
	pages.queue_redraw()


## Captions sit on the dark desk beside the book, so they print light.
func desk_caption(parent: Control, text: String) -> void:
	caption(parent,text)
	parent.get_child(-1).add_theme_color_override("font_color",Print.ON_DESK)
	parent.get_child(-1).uppercase=true


func add_tab(id: String, swatch: Color) -> void:
	var button=Button.new()
	button.name="Tab_"+id.replace(":","_")
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y=UiTheme.TARGET
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.set_meta("tab",id)
	button.pressed.connect(func(): select_tab(id))
	button.set_meta("swatch",swatch if swatch.a>0 else Color("8a7a63"))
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
		for state in ["normal","hover","pressed","hover_pressed"]:
			button.add_theme_stylebox_override(state,Print.tab(button.get_meta("swatch"),on,state!="normal"))
		button.add_theme_stylebox_override("disabled",Print.faded())
		button.add_theme_color_override("font_disabled_color",Print.INK)
		button.add_theme_font_override("font",Print.headline())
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


## The least any machine of this stage costs: the "from" price on the Build bar.
static func cheapest(kind: int) -> int:
	return Catalogue.machines(kind).map(func(machine): return Catalogue.game_price(machine)).min()


func rebuild_cards() -> void:
	entries=current_entries()
	if entries.all(func(entry): return entry.has("machine")):
		entries.sort_custom(func(a,b):
			var one: int=theme_index(str(a.machine.id))
			var two: int=theme_index(str(b.machine.id))
			return str(a.machine.id)<str(b.machine.id) if one==two else one<two)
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
	for card in cards:
		grid.remove_child(card)
		card.queue_free()
	cards.clear()
	for index in entries.size():
		var card=make_card(entries[index],index)
		grid.add_child(card)
		cards.append(card)
	selected=clampi(selected,0,maxi(0,entries.size()-1))
	card_scroll.scroll_vertical=0
	page_first=0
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
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL # the two pages share the width evenly
	card.focus_mode=Control.FOCUS_ALL
	card.clip_contents=true
	card.pressed.connect(func(): selected=index; show_detail())
	card.focus_entered.connect(func():
		show_spread(index/per_view())
		if selected!=index:
			selected=index
			show_detail())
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
	stack.minimum_size_changed.connect(queue_fit) # wrapped text knows its height only after its width
	var stage_maker: Array=MAKERS[int(entry.machine.stage)%MAKERS.size()] if entry.has("machine") else HOUSE_MAKER
	var band: Color=Color(str(Catalogue.stage(int(entry.machine.stage)).get("colour","#e8743b"))) if entry.has("machine") else UiTheme.TEAL
	var theme_at: int=theme_index(str(entry.machine.id)) if entry.has("machine") else THEMES.size()
	var theme_name=Label.new()
	theme_name.name="Theme"
	theme_name.set_meta("heading","—  %s  —" % (L.t(THEMES[theme_at][0]) if theme_at<THEMES.size() else tab_title(tab)))
	theme_name.text=theme_name.get_meta("heading")
	theme_name.uppercase=true
	theme_name.add_theme_font_override("font",Print.spaced())
	theme_name.add_theme_color_override("font_color",band.darkened(0.45))
	theme_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	theme_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	theme_name.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(theme_name)
	var advert=HBoxContainer.new()
	advert.mouse_filter=Control.MOUSE_FILTER_IGNORE
	advert.size_flags_vertical=Control.SIZE_EXPAND_FILL
	advert.add_theme_constant_override("separation",8)
	stack.add_child(advert)
	var plate=Print.Plate.new()
	plate.name="Art"
	plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	advert.add_child(plate)
	var glyph=Print.Picture.new()
	glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.add_child(glyph)
	var words=VBoxContainer.new()
	words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",2)
	advert.add_child(words)
	var title=Label.new()
	title.name="Name"
	title.add_theme_font_override("font",Print.headline())
	title.add_theme_constant_override("line_spacing",-3)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	words.add_child(title)
	var number=Label.new()
	number.name="Number"
	number.theme_type_variation="CaptionLabel"
	number.mouse_filter=Control.MOUSE_FILTER_IGNORE
	number.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	number.text="%s · %s" % [stage_maker[0].capitalize().replace("Unm ","UNM "),L.f("No. %d",(tab_buttons.keys().find(tab)+1)*100+index+1)]
	words.add_child(number)
	var does=Label.new()
	does.name="Does"
	does.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	does.add_theme_constant_override("line_spacing",-2)
	does.mouse_filter=Control.MOUSE_FILTER_IGNORE
	words.add_child(does)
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
		glyph.texture=art_texture(str(machine.id),true)
		title.text=L.machine_name(machine)
		does.text=L.machine_capability(machine)
		var specs=Label.new()
		specs.name="Specs"
		specs.theme_type_variation="CaptionLabel"
		specs.text=L.f("%d min per batch · up to %d kg · %s kW",[spec[4],spec[5],L.num(machine.power_kw)])
		specs.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		specs.mouse_filter=Control.MOUSE_FILTER_IGNORE
		words.add_child(specs)
		var skill: String=L.stage_name(int(machine.skill),Catalogue.stage(int(machine.skill)))
		tag(tags,"%d × %d" % [spec[2],spec[3]],UiTheme.CREAM,"Footprint in tiles")
		tag(tags,skill,UiTheme.CREAM,"Crew skill")
		tag(tags,L.money(install_cost(spec)),UiTheme.TEAL_TINT,"Install cost")
		card.set_meta("template",entry.template)
		spoken=L.f("%s, %d by %d tiles, crew skill %s, install $%s",[title.text,spec[2],spec[3],skill,group_digits(install_cost(spec))])
		described=does.text
	else:
		var row: Dictionary=entry.site
		glyph.texture=art_texture(str(row.id),false)
		title.text=L.row_text(row,"name")
		does.text=site_summary(row)
		if row.has("capacity"): tag(tags,L.f("%s slots",L.num(row.capacity)),UiTheme.CREAM,"Capacity")
		if row.has("capacity_kg"): tag(tags,L.f("%s kg",L.num(row.capacity_kg)),UiTheme.CREAM,"Load")
		if row.get("licence",false): tag(tags,L.t("Licence"),UiTheme.BUTTER_TINT,"Driver licence needed")
		if row.has("ability") and not row.has("note"): tag(tags,"×%s" % L.num(row.multiplier),UiTheme.TEAL_TINT,"Ability multiplier")
		if Placement.placeable(str(row.id)): tag(tags,L.money(Placement.price(str(row.id))),UiTheme.TEAL_TINT,"Install cost")
		spoken=title.text
		described=does.text
	var reason: String=entry_blocker(entry)
	if not reason.is_empty():
		glyph.modulate.a=0.3
		var unavailable: PanelContainer=tag(plate,L.t("Can't afford" if reason.begins_with(L.f("Not enough cash: $%s needed.","").split("$")[0]) else "Not available").to_upper(),Print.PAPER,"Not available now")
		unavailable.name="Unavailable"
		unavailable.add_theme_stylebox_override("panel",Print.pill(Print.WHITE_PAPER,Print.MUTED))
		unavailable.get_child(0).add_theme_color_override("font_color",Print.MUTED)
		# Stamped across the picture, a little crooked.
		unavailable.grow_horizontal=Control.GROW_DIRECTION_BOTH
		unavailable.grow_vertical=Control.GROW_DIRECTION_BOTH
		unavailable.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		unavailable.rotation=-0.12
		unavailable.resized.connect(func(): unavailable.pivot_offset=unavailable.size*0.5)
		spoken+=", "+reason
		card.tooltip_text=reason
	if entry.has("machine"):
		for word in stamps(entry.machine):
			var stamp: PanelContainer=tag(tags,L.t(word).to_upper(),Print.PAPER,word)
			stamp.add_theme_stylebox_override("panel",Print.pill(Print.PEACH,Print.RED))
			stamp.get_child(0).add_theme_color_override("font_color",Print.RED)
	var frame=Print.Frame.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(frame)
	var mark=tag(tags,SELECTED_MARK+L.t("Selected"),Print.PAPER,"selected")
	mark.get_child(0).add_theme_color_override("font_color",Print.RED)
	mark.name="SelectedMark"
	mark.visible=false
	plate.texture=glyph.texture
	card.set_meta("spoken",spoken)
	card.set_meta("described",described)
	UiTheme.set_accessible(card,spoken,described)
	return card


## Why this entry cannot be placed right now ("" when it can): the rule the Place button uses.
func entry_blocker(entry: Dictionary) -> String:
	if entry.has("machine"): return place_blocker(Templates.all_process()[entry.template])
	var row: Dictionary=entry.site
	return site_blocker(Placement.price(str(row.id))) if Placement.placeable(str(row.id)) else ""


func tag(parent: Control, text: String, fill: Color, meaning: String) -> PanelContainer:
	var box=PanelContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style=Print.box(Color.TRANSPARENT,0)
	style.content_margin_left=4
	style.content_margin_right=4
	box.add_theme_stylebox_override("panel",style)
	box.tooltip_text=L.t(meaning)
	var label=Label.new()
	label.text=text
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",Print.headline())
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
		var frame: Print.Frame=card.get_child(1)
		frame.chosen=on
		frame.queue_redraw()
		UiTheme.set_accessible(card,str(card.get_meta("spoken",""))+(", "+L.t("selected") if on else ""),str(card.get_meta("described","")))
	Nodes.clear_children(detail_facts)
	feedback.text=""
	var entry: Dictionary=selected_entry()
	detail_panel.visible=not entry.is_empty()
	planner_button.visible=not entry.is_empty() and not entry.has("machine")
	compare_button.visible=not entry.is_empty() and entry.has("machine")
	compare_label.text=compare_text(compare_ids,host.model,host.inventory_surface.limit())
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
			if key in ["id","name","note"] or (row.has("note") and key in ["ability","multiplier"]): continue # the note says it in words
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
	if host.model.shift_ended(): return L.t(host.model.layout_closed())
	if host.model.s.cash<install_cost(spec): return L.f("Not enough cash: $%s needed.",group_digits(install_cost(spec)))
	var columns: int=host.model.site_width()
	var rows: int=host.model.site_height()
	if not ((spec[2]<=columns and spec[3]<=rows) or (spec[3]<=columns and spec[2]<=rows)): return L.t("This machine is larger than the floor.")
	return ""


func site_blocker(cost: int) -> String:
	if host.model.shift_ended(): return L.t(host.model.layout_closed())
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
	# G-105: one dear machine can leave a new business without the money for the rest of its line.
	var left: int=int(host.model.s.cash)-install_cost(spec)
	var rest: int=rest_of_line(int(spec[1]))
	if rest>left and warned_for!=str(spec[0]):
		warned_for=str(spec[0])
		feedback.text=L.f("This leaves %s. The other machines your orders need cost at least %s. Press again to buy it anyway.",[L.money(left),L.money(rest)])
		return
	warned_for=""
	hide()
	host.begin_catalogue_build(spec)

var warned_for: String=""

## The cheapest way to buy the steps that no machine covers yet, without the one being bought.
func rest_of_line(kind: int) -> int:
	if not host.model.is_campaign(): return 0
	var total: int=0
	for stage in host.model.CORE_STAGES:
		if stage!=kind and not host.model.s.stations.any(func(station): return int(station.kind)==stage): total+=int(host.model.PRICES[stage])
	return total


## The window was turned or resized with the book open: its cards keep the old width, and the page with them, until laid out again.
func refit() -> void:
	for card in cards: card.custom_minimum_size.x=0
	layout.call_deferred()


func layout() -> void:
	var pixels=Vector2(UiTheme.window_pixels(host.get_window()))
	compact=UiTheme.compact_window(pixels)
	font_extra=2*host.shell.floor_text_step()
	var body_size: int=(22 if compact else 16)+font_extra
	category_panel.custom_minimum_size.x=300 if compact else 236
	detail_panel.custom_minimum_size.x=360 if compact else 300
	search.custom_minimum_size.x=220 if compact else 300
	var screen_width: float=minf(size.x,host.ui.size.x) if host.ui!=null else size.x
	var sides: float=maxf(category_panel.custom_minimum_size.x,category_panel.get_combined_minimum_size().x)+maxf(detail_panel.custom_minimum_size.x,detail_panel.get_combined_minimum_size().x)
	var available: float=maxf(320.0,screen_width-36-sides-82-2*RING_ROOM-card_scroll.get_v_scroll_bar().get_combined_minimum_size().x-4)
	grid.columns=1 if compact or available<520 else 2 # two facing pages
	var single: bool=grid.columns==1
	masthead.visible=not single
	subtitle_label.visible=not single
	heads.vertical=single
	heads.add_theme_constant_override("separation",4 if single else 64)
	gutter.visible=not single
	right_number.visible=not single
	pages.queue_redraw()
	var card_width: float=floorf((available-grid.get_theme_constant("h_separation")*(grid.columns-1)-14-24)/grid.columns)
	for card in cards: card.custom_minimum_size=Vector2(card_width,page_base())
	title_label.add_theme_font_size_override("font_size",(36 if compact else 28)+font_extra)
	detail_name.add_theme_font_size_override("font_size",(30 if compact else 21)+font_extra)
	for button in tab_buttons.values():
		button.custom_minimum_size.y=60 if compact else UiTheme.TARGET
	apply_fonts(self,body_size)
	fits_left=8
	large_picture=true
	queue_fit()
	update_focus_chain.call_deferred()


## The least height one of `down` cards needs to fill a page of the book.
func page_base(down: int=2) -> float:
	var gap: float=grid.get_theme_constant("v_separation")
	return floorf((card_scroll.size.y-2*RING_ROOM-gap*(down-1))/down)


func queue_fit() -> void:
	if fit_queued or fits_left<=0: return
	fit_queued=true
	fits_left-=1
	fit_cards.call_deferred()


## Cards share the tallest card's height, and a page holds only cards that fit whole: a long (translated)
## name or large text means one card on the page, never a cut one.
func fit_cards() -> void:
	fit_queued=false
	var tallest: float=(230 if compact else 200)+font_extra*14
	for card in cards:
		if not is_instance_valid(card): continue
		var width: float=card.custom_minimum_size.x-20
		var picture: Control=card.find_child("Art",true,false)
		picture.custom_minimum_size=Vector2(132,116)
		picture.size_flags_vertical=Control.SIZE_FILL
		var top: Label=card.find_child("Theme",true,false)
		top.add_theme_font_override("font",Print.spaced())
		if not fit_line(top,(22 if compact else 16)+font_extra,(17 if compact else 13)+font_extra,width):
			top.add_theme_font_override("font",Print.tight()) # a long heading gives up its letterspacing before it wraps
			fit_line(top,(22 if compact else 16)+font_extra,(17 if compact else 13)+font_extra,width)
		tallest=maxf(tallest,card.get_child(0).get_combined_minimum_size().y+18)
	rows=2 if tallest<=page_base(2) else 1
	var roomy: bool=large_picture and page_base(1)-tallest>90
	large_picture=roomy or rows==2
	for index in cards.size():
		if not is_instance_valid(cards[index]): continue
		# Alone on its page, a machine gets a larger picture.
		if rows==1 and roomy:
			var plate: Control=cards[index].find_child("Art",true,false)
			plate.custom_minimum_size=Vector2(200,200)
			plate.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		cards[index].custom_minimum_size.y=maxf(tallest,page_base(rows))
		# A heading is printed once, at its first card on the page.
		var heading: Label=cards[index].find_child("Theme",true,false)
		var above: int=index-grid.columns
		var repeated: bool=index%per_view()>=grid.columns and cards[above].find_child("Theme",true,false).get_meta("heading")==heading.get_meta("heading")
		heading.text="" if repeated else heading.get_meta("heading")
	var head_width: float=pages.size.x-48 if grid.columns==1 else (pages.size.x-48-64)*0.5
	fit_line(title_label,(36 if compact else 28)+font_extra,(26 if compact else 20)+font_extra,head_width)
	fit_line(masthead,(22 if compact else 16)+font_extra-3,12+font_extra,head_width)
	# Room for a whole last spread, so a section with a spare row still turns to a fresh page.
	grid.custom_minimum_size.y=spread_count()*spread_height()-grid.get_theme_constant("v_separation")
	show_spread.call_deferred(current_spread())


## Largest size from `most` down to `least` that keeps the label on one line; false when even that is too wide.
func fit_line(label: Label, most: int, least: int, width: float) -> bool:
	var text: String=str(label.get_meta("heading",label.text))
	if label.uppercase: text=text.to_upper()
	var font: Font=label.get_theme_font("font")
	while most>least and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,most).x>width: most-=1
	label.add_theme_font_size_override("font_size",most)
	return font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,most).x<=width


func apply_fonts(root: Node, body_size: int=-1) -> void:
	if body_size<0: body_size=(22 if compact else 16)+font_extra
	for child in root.get_children():
		if child==title_label or child==detail_name: continue
		if child is Label:
			var small: bool=child.theme_type_variation=="CaptionLabel" or child.get_parent().get_parent() is HFlowContainer
			var heading: bool=child.name=="Name" or child==budget_value or child==site_value or str(child.text).begins_with("$")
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

static func compare_text(ids: Array, model=null, limit: Dictionary={}) -> String:
	var lines: Array=[]
	for row in compare_rows(ids):
		lines.append(L.f("%s: %d min · %s · %s kW · 1 operator (tier %d) · %d × %d tiles · out %d",[
			L.machine_name(Catalogue.machines().filter(func(m): return str(m.id)==row.id).front()),row.speed_minutes,
			L.money(row.price),L.num(row.upkeep_kw),row.tier,row.footprint.x,row.footprint.y,row.ports.output_buffer]))
		var machine: Dictionary=Catalogue.machines().filter(func(m): return str(m.id)==row.id).front()
		lines[-1]+=" · "+L.f("%d clear tile(s) to service",int(machine.get("service_tiles",1)))
		if model!=null:
			if limit.is_empty(): limit=Capital.constraint(model)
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
