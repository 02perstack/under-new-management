extends RefCounted
## Toybox Workshop theme with Bright Board Game controls: warm cream, tangerine and teal surfaces,
## Baloo 2 headings over Nunito body text, 3 px ink outlines, hard drop shadows and 44 px targets.
## One builder feeds the floor HUD, menus, panels and dialogs so the look stays consistent.

const CREAM=Color("fffbf4")
const PAPER=Color("f6efe3")
const SAND=Color("f3e8d6")
const CARD=Color("f7eedf")
const INK=Color("2b2622")
const MUTED=Color("6b6058")
const TANGERINE=Color("e8743b")
const TANGERINE_DARK=Color("8a3a12")
const PEACH=Color("ffe7d6")
const TEAL=Color("2e9c90")
const TEAL_DARK=Color("1f5a55")
const TEAL_TINT=Color("ddefe9")
const CORAL=Color("f27c5c")
const WARN_TINT=Color("ffe7e0")
const WARN_INK=Color("6e2414")
const BUTTER=Color("f2c14e")
const BUTTER_TINT=Color("fff0bc")
const LEAF=Color("7bc96f")
const LEAF_TINT=Color("e6f2dc")
const STONE=Color("d5dadd")
const GROUND=Color("dce8cf")
const FOCUS=Color("1747c9")
const TEAL_MID=Color("1f6e67")

## Shared floor presentation colours.
const FLOOR_INK=Color("e6eee9")
const FLOOR_GOLD=Color("f7c979")
const FLOOR_TEAL=Color("69d4bd")

## Legacy panel fill; surface() maps it to the current theme.
const PANEL_DARK=Color("142b32")

const OUTLINE=3
const SHADOW=4
const TARGET=44
## How far a pressed button drops: onto the end of its own shadow.
const PRESS_DROP=3
const BODY_SIZE=16

const BODY_PATH="res://Art/Fonts/Nunito-Variable.ttf"
const HEADING_PATH="res://Art/Fonts/Baloo2-Variable.ttf"
## Arrows, ticks and other signs that the two fonts lack. A browser has no fonts of the system to borrow them
## from. Cut with the line height of the body font (harness/art_source/signs_font.py), because the tallest fallback sets every line.
const SIGNS_PATH="res://Art/Fonts/WorkshopSigns.ttf"

## Crew and machine states. Each pairs a colour with a shape and a word so colour is never the only cue.
const STATES={
	"working":{"colour":LEAF,"shape":"circle","word":"Working"},
	"attention":{"colour":BUTTER,"shape":"triangle","word":"Needs attention"},
	"stopped":{"colour":CORAL,"shape":"square","word":"Stopped"},
	"off":{"colour":STONE,"shape":"ring","word":"Off shift or on break"}
}

static var _fonts: Dictionary={}
static var _pictures: Dictionary={}
static var _text_themes: Dictionary={}


static func _variable(path: String, weight: int) -> Font:
	var key="%s:%d" % [path,weight]
	if _fonts.has(key): return _fonts[key]
	var file=load(path) if ResourceLoader.exists(path) else null
	if not file is Font:
		_fonts[key]=ThemeDB.fallback_font
		return _fonts[key]
	var font=FontVariation.new()
	font.base_font=file
	var tag: int=TextServerManager.get_primary_interface().name_to_tag("wght")
	font.variation_opentype={tag:weight}
	font.fallbacks=[ThemeDB.fallback_font]+([load(SIGNS_PATH)] if ResourceLoader.exists(SIGNS_PATH) else [])
	_fonts[key]=font
	return font


static func body_font() -> Font: return _variable(BODY_PATH,700)
static func strong_font() -> Font: return _variable(BODY_PATH,800)
static func heading_font() -> Font: return _variable(HEADING_PATH,800)


static func fonts_bundled() -> bool:
	return body_font()!=ThemeDB.fallback_font and heading_font()!=ThemeDB.fallback_font


## Rounded panel with an ink outline and a hard (unblurred) offset shadow.
static func panel_style(fill: Color=CREAM, radius: int=16, shadow: Color=INK, outline: int=OUTLINE, offset: int=SHADOW) -> StyleBoxFlat:
	var style=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=INK
	style.set_border_width_all(outline)
	style.set_corner_radius_all(radius)
	style.shadow_color=shadow if offset>0 else Color.TRANSPARENT
	style.shadow_size=1 if offset>0 else 0
	style.shadow_offset=Vector2(offset,offset)
	style.anti_aliasing=true
	style.content_margin_left=14
	style.content_margin_right=14
	style.content_margin_top=10
	style.content_margin_bottom=10
	return style


## #62: a small plate under text that floats over the floor, so trees, walls and machines never run through it.
## The label becomes as wide as its text and is centred on `centre_x`. Words too long for the room between the tool rails wrap.
static func fit_plate(label: Label, centre_x: float, most: float=INF) -> void:
	if not label.has_theme_stylebox_override("normal"):
		var style: StyleBoxFlat=panel_style(CREAM,8,INK,1,0)
		style.set_content_margin_all(4)
		label.add_theme_stylebox_override("normal",style)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var font: Font=label.get_theme_font("font")
	var font_size: int=label.get_theme_font_size("font_size")
	var words: Vector2=font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)
	var room: float=minf(most,label.get_viewport_rect().size.x-260.0 if label.is_inside_tree() else words.x)
	var lines: int=1
	if words.x>room:
		words=font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,room,font_size,-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND)
		lines=roundi(words.y/font.get_height(font_size))
	label.autowrap_mode=TextServer.AUTOWRAP_WORD if lines>1 else TextServer.AUTOWRAP_OFF
	label.size=Vector2(ceilf(words.x)+20.0,ceilf(font.get_height(font_size)*lines+label.get_theme_constant("line_spacing")*(lines-1))+8.0)
	label.position.x=centre_x-label.size.x*0.5


## Button face; vertical margins keep every button at least 44 px tall at body size.
static func button_style(fill: Color, state: String="normal", radius: int=12) -> StyleBoxFlat:
	var offset: int=2
	if state=="disabled": offset=0
	var style=panel_style(fill,radius,INK,2 if state=="normal" else OUTLINE,offset)
	if state=="disabled": style.border_color=MUTED
	style.content_margin_left=14
	style.content_margin_right=14
	style.content_margin_top=10
	style.content_margin_bottom=10
	return sink(style) if state=="pressed" else style


## A pressed key drops: its face and contents move down over the space its shadow had, and its size stays.
static func sink(style: StyleBoxFlat) -> StyleBoxFlat:
	style.shadow_color=Color.TRANSPARENT
	style.shadow_size=0
	style.expand_margin_top=-PRESS_DROP
	style.expand_margin_bottom=PRESS_DROP
	style.content_margin_top+=PRESS_DROP
	style.content_margin_bottom-=PRESS_DROP
	return style


## High-visibility keyboard/controller focus ring drawn outside the control's own outline.
static func focus_style(radius: int=14) -> StyleBoxFlat:
	var style=StyleBoxFlat.new()
	style.draw_center=false
	# G-212: no button outline or panel is this blue, and the light edge keeps it visible on dark panels.
	style.border_color=FOCUS
	style.set_border_width_all(4)
	style.set_corner_radius_all(radius)
	style.set_expand_margin_all(4)
	style.shadow_color=CREAM
	style.shadow_size=2
	return style


static func field_style(focused: bool=false) -> StyleBoxFlat:
	var style=panel_style(CREAM,10,INK,2 if not focused else 3,0)
	if focused: style.border_color=FOCUS
	style.content_margin_top=8
	style.content_margin_bottom=8
	style.content_margin_left=10
	style.content_margin_right=10
	return style


## Maps the former dark-surface palette onto toybox surfaces; light fills are kept as authored.
static func surface(fill: Color, border: Color=INK) -> StyleBoxFlat:
	if fill.a<=0.01:
		var ring=focus_style()
		ring.border_color=FOCUS if border==INK else border.darkened(0.35)
		return ring
	var light: bool=fill.get_luminance()>=0.45
	return panel_style(fill if light else CREAM)


static func _button_states(theme: Theme, type: String, fill: Color, hover: Color, ink: Color, radius: int=12) -> void:
	theme.set_stylebox("normal",type,button_style(fill,"normal",radius))
	theme.set_stylebox("hover",type,button_style(hover,"hover",radius))
	theme.set_stylebox("pressed",type,button_style(hover.darkened(0.06),"pressed",radius))
	theme.set_stylebox("hover_pressed",type,button_style(hover.darkened(0.06),"pressed",radius))
	theme.set_stylebox("disabled",type,button_style(SAND,"disabled",radius))
	theme.set_stylebox("focus",type,focus_style(radius+2))
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		theme.set_color(state,type,ink)
	theme.set_color("font_disabled_color",type,MUTED)
	# Icons bring their own ink and fill, so a tint would only blacken the fill.
	for state in ["normal","hover","pressed","hover_pressed","focus"]: theme.set_color("icon_%s_color" % state,type,Color.WHITE)
	theme.set_color("icon_disabled_color",type,Color(1,1,1,0.45))


static func build(base_size: int=BODY_SIZE) -> Theme:
	var theme=Theme.new()
	theme.default_font=body_font()
	theme.default_font_size=base_size
	style_controls(theme)
	style_fields_and_windows(theme)
	style_bars_and_lists(theme)
	style_control_icons(theme,base_size)
	style_hud_variations(theme,base_size)
	return theme


## A picture drawn from SVG at run time on a `grid`-unit square (or wider): smooth at any size, no file to ship.
static func picture(shapes: String, pixels: Vector2i, grid: Vector2=Vector2(22,22)) -> ImageTexture:
	var key: String="%s%s%s" % [shapes,pixels,grid]
	if not _pictures.has(key):
		var image=Image.new()
		image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 %s %s'>%s</svg>" % [pixels.x,pixels.y,grid.x,grid.y,shapes])
		_pictures[key]=ImageTexture.create_from_image(image)
	return _pictures[key]


## Tick boxes, radio marks, switches, slider knobs and arrows in the ink style, sized to the text beside them.
## On is dark with a mark and off is an empty light shape, so the two differ without colour.
static func style_control_icons(theme: Theme, text_size: int) -> void:
	var side: int=roundi(text_size*1.4)
	var square: Vector2i=Vector2i(side,side)
	for state in ["","_disabled"]:
		var ink: String="#"+(MUTED if state else INK).to_html(false)
		var off: String="#"+(SAND if state else CREAM).to_html(false)
		var on: String="#"+(MUTED if state else TEAL_DARK).to_html(false)
		var box: String="<rect x='2' y='2' width='18' height='18' rx='5' stroke='%s' stroke-width='2.6' fill='%s'/>"
		var dot: String="<circle cx='11' cy='11' r='9' stroke='%s' stroke-width='2.6' fill='%s'/>"
		var track: String="<rect x='1.5' y='2' width='41' height='18' rx='9' stroke='%s' stroke-width='2.6' fill='%s'/><circle cx='%d' cy='11' r='6' stroke='%s' stroke-width='2.2' fill='%s'/>"
		var tick: String="<path d='M6 11.5 L9.8 15.3 L16 7.5' fill='none' stroke='%s' stroke-width='3' stroke-linecap='round' stroke-linejoin='round'/>" % off
		var marks: Dictionary={
			"unchecked":box % [ink,off],"checked":box % [ink,on]+tick,
			"radio_unchecked":dot % [ink,off],"radio_checked":dot % [ink,off]+"<circle cx='11' cy='11' r='5' fill='%s'/>" % on}
		for type in ["CheckBox","PopupMenu"]:
			for mark in marks: theme.set_icon(mark+state,type,picture(marks[mark],square))
		theme.set_icon("unchecked"+state,"CheckButton",picture(track % [ink,off,11,ink,"#"+SAND.to_html(false)],Vector2i(side*2,side),Vector2(44,22)))
		theme.set_icon("checked"+state,"CheckButton",picture(track % [ink,on,33,ink,off],Vector2i(side*2,side),Vector2(44,22)))
	var knob: String="<circle cx='11' cy='11' r='%s' fill='#%s' stroke='#%s' stroke-width='%s'/>"
	theme.set_icon("grabber","HSlider",picture(knob % [8,CREAM.to_html(false),INK.to_html(false),2.6],square))
	theme.set_icon("grabber_highlight","HSlider",picture(knob % [9.5,TEAL_MID.to_html(false),TEAL_MID.to_html(false),3]+knob % [6.5,CREAM.to_html(false),INK.to_html(false),2.2],square))
	theme.set_icon("grabber_disabled","HSlider",picture(knob % [8,SAND.to_html(false),MUTED.to_html(false),2.6],square))
	var cross: String="<path d='M5 5 L17 17 M17 5 L5 17' fill='none' stroke='#%s' stroke-width='3.4' stroke-linecap='round'/>"
	theme.set_icon("close","Window",picture(cross % INK.to_html(false),Vector2i(18,18)))
	theme.set_icon("close_pressed","Window",picture(cross % TEAL_DARK.to_html(false),Vector2i(18,18)))
	var chevron: String="<path d='%s' fill='none' stroke='%s' stroke-width='3.4' stroke-linecap='round' stroke-linejoin='round'/>"
	var small: Vector2i=Vector2i(side,side)*3/4
	# White, because the drop-down tints its arrow with its own text colour.
	theme.set_icon("arrow","OptionButton",picture(chevron % ["M4 8 L11 15 L18 8","#ffffff"],small))
	theme.set_constant("modulate_arrow","OptionButton",1)
	theme.set_constant("arrow_margin","OptionButton",10)
	theme.set_icon("submenu","PopupMenu",picture(chevron % ["M8 4 L15 11 L8 18","#"+INK.to_html(false)],small))
	for state in ["","_hover","_pressed","_disabled"]:
		var ink: String="#"+(MUTED if state=="_disabled" else INK).to_html(false)
		theme.set_icon("up"+state,"SpinBox",picture(chevron % ["M4 16 L11 9 L18 16",ink],small))
		theme.set_icon("down"+state,"SpinBox",picture(chevron % ["M4 6 L11 13 L18 6",ink],small))

## Buttons, check boxes and popup menus.
static func style_controls(theme: Theme) -> void:
	for type in ["Button","OptionButton","MenuButton"]:
		_button_states(theme,type,CREAM,PEACH,INK)
	for type in ["CheckBox","CheckButton"]:
		var flat=StyleBoxFlat.new()
		flat.bg_color=Color.TRANSPARENT
		flat.content_margin_top=10
		flat.content_margin_bottom=10
		flat.content_margin_left=6
		flat.content_margin_right=6
		for state in ["normal","pressed","hover","hover_pressed","disabled"]:
			theme.set_stylebox(state,type,flat)
		theme.set_stylebox("focus",type,focus_style(10))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			theme.set_color(state,type,INK)
		theme.set_color("font_disabled_color",type,MUTED)
	theme.set_color("font_color","LinkButton",TEAL_MID)
	theme.set_color("font_hover_color","LinkButton",TEAL_DARK)
	theme.set_color("font_color","Label",INK)
	theme.set_color("font_shadow_color","Label",Color.TRANSPARENT)
	theme.set_color("default_color","RichTextLabel",INK)
	theme.set_stylebox("panel","PanelContainer",panel_style(CREAM))
	theme.set_stylebox("panel","Panel",panel_style(CREAM))
	theme.set_stylebox("panel","PopupPanel",panel_style(CREAM,14,INK,OUTLINE,0))
	var popup=panel_style(CREAM,12,INK,OUTLINE,0)
	popup.content_margin_top=6
	popup.content_margin_bottom=6
	theme.set_stylebox("panel","PopupMenu",popup)
	var popup_hover=StyleBoxFlat.new()
	popup_hover.bg_color=PEACH
	popup_hover.set_corner_radius_all(8)
	theme.set_stylebox("hover","PopupMenu",popup_hover)
	theme.set_color("font_color","PopupMenu",INK)
	theme.set_color("font_hover_color","PopupMenu",INK)
	theme.set_color("font_disabled_color","PopupMenu",MUTED)
	theme.set_color("font_separator_color","PopupMenu",MUTED)
	theme.set_constant("v_separation","PopupMenu",14)

## Text fields, tooltips, windows and dialogs.
static func style_fields_and_windows(theme: Theme) -> void:
	for type in ["LineEdit","TextEdit","SpinBox"]:
		theme.set_stylebox("normal",type,field_style())
		theme.set_stylebox("focus",type,field_style(true))
		theme.set_stylebox("read_only",type,field_style())
		theme.set_color("font_color",type,INK)
		theme.set_color("font_placeholder_color",type,MUTED)
		theme.set_color("caret_color",type,INK)
		theme.set_color("selection_color",type,Color(TEAL,0.35))
		theme.set_color("font_selected_color",type,INK)
		theme.set_color("font_uneditable_color",type,MUTED)
		theme.set_color("font_readonly_color",type,INK)
	var tooltip=panel_style(INK,10,INK,0,0)
	theme.set_stylebox("panel","TooltipPanel",tooltip)
	theme.set_color("font_color","TooltipLabel",CREAM)
	var window_border=panel_style(CREAM,16,INK,OUTLINE,0)
	window_border.expand_margin_top=36
	window_border.set_expand_margin(SIDE_LEFT,6)
	window_border.set_expand_margin(SIDE_RIGHT,6)
	window_border.set_expand_margin(SIDE_BOTTOM,6)
	theme.set_stylebox("embedded_border","Window",window_border)
	theme.set_stylebox("embedded_unfocused_border","Window",window_border)
	theme.set_color("title_color","Window",INK)
	theme.set_font("title_font","Window",heading_font())
	theme.set_constant("title_height","Window",34)
	theme.set_constant("close_h_offset","Window",22)
	theme.set_constant("close_v_offset","Window",26)
	var dialog=StyleBoxFlat.new()
	dialog.bg_color=CREAM
	dialog.set_content_margin_all(12)
	dialog.set_expand_margin_all(2)  # a scaled-down window otherwise leaves a dark sliver along its edge
	theme.set_stylebox("panel","AcceptDialog",dialog)

## Progress bars, rules, lists and scroll bars.
static func style_bars_and_lists(theme: Theme) -> void:
	var bar_back=panel_style(SAND,6,INK,2,0)
	bar_back.set_content_margin_all(0)
	var bar_fill=StyleBoxFlat.new()
	bar_fill.bg_color=TEAL
	bar_fill.set_corner_radius_all(5)
	theme.set_stylebox("background","ProgressBar",bar_back)
	theme.set_stylebox("fill","ProgressBar",bar_fill)
	theme.set_color("font_color","ProgressBar",INK)
	var rule=StyleBoxLine.new()
	rule.color=Color(INK,0.35)
	rule.thickness=2
	theme.set_stylebox("separator","HSeparator",rule)
	for type in ["ItemList","Tree"]:
		theme.set_stylebox("panel",type,panel_style(CREAM,10,INK,2,0))
		theme.set_color("font_color",type,INK)
		theme.set_color("font_selected_color",type,INK)
		theme.set_color("font_hovered_color",type,INK)
		theme.set_color("font_hovered_selected_color",type,INK)
		var row=panel_style(PEACH,6,INK,2,0)
		row.set_content_margin_all(4)
		for state in ["selected","selected_focus","hovered_selected","hovered_selected_focus"]: theme.set_stylebox(state,type,row)
		var under_pointer=panel_style(Color(PEACH,0.6),6,INK,0,0)
		under_pointer.set_content_margin_all(4)
		theme.set_stylebox("hovered",type,under_pointer)
	# The open tab is dark with light text; the others are cream, so they differ in grey too.
	for type in ["TabBar","TabContainer"]:
		theme.set_stylebox("tab_selected",type,button_style(TEAL_DARK,"disabled"))
		theme.get_stylebox("tab_selected",type).border_color=INK
		theme.set_stylebox("tab_unselected",type,button_style(CREAM))
		theme.set_stylebox("tab_hovered",type,button_style(PEACH))
		theme.set_stylebox("tab_disabled",type,button_style(SAND,"disabled"))
		theme.set_stylebox("tab_focus",type,focus_style())
		theme.set_color("font_selected_color",type,CREAM)
		theme.set_color("font_unselected_color",type,INK)
		theme.set_color("font_hovered_color",type,INK)
		theme.set_color("font_disabled_color",type,MUTED)
	theme.set_stylebox("panel","TabContainer",panel_style(CREAM,12,INK,2,0))
	for part in ["slider","grabber_area","grabber_area_highlight"]:
		var bar=panel_style(SAND if part=="slider" else TEAL,6,INK,2,0)
		bar.set_content_margin_all(6)
		theme.set_stylebox(part,"HSlider",bar)
	var scroll_track=StyleBoxFlat.new()
	scroll_track.bg_color=Color(INK,0.12)
	scroll_track.set_corner_radius_all(6)
	scroll_track.set_content_margin_all(5)
	for type in ["VScrollBar","HScrollBar"]: theme.set_stylebox("scroll",type,scroll_track)
	var scroll_grab=StyleBoxFlat.new()
	scroll_grab.bg_color=Color(INK,0.55)
	scroll_grab.set_corner_radius_all(6)
	scroll_grab.set_content_margin_all(5)
	for type in ["VScrollBar","HScrollBar"]:
		theme.set_stylebox("grabber",type,scroll_grab)
		theme.set_stylebox("grabber_highlight",type,scroll_grab)
		theme.set_stylebox("grabber_pressed",type,scroll_grab)

## Variations used by the floor HUD and the build catalogue.
static func style_hud_variations(theme: Theme, base_size: int) -> void:
	theme.set_type_variation("AccentButton","Button")
	_button_states(theme,"AccentButton",TANGERINE,Color("f08c55"),INK)
	theme.set_stylebox("disabled","AccentButton",button_style(SAND,"disabled"))
	theme.set_type_variation("TealButton","Button")
	_button_states(theme,"TealButton",TEAL_DARK,TEAL_MID,CREAM)
	theme.set_type_variation("ChipButton","Button")
	_chip_states(theme,"ChipButton",SAND,INK)
	theme.set_type_variation("BackButton","Button") # quieter than an action, but outlined: without it the way back looked switched off (G-189)
	_button_states(theme,"BackButton",SAND,CREAM,INK)
	theme.set_type_variation("ChipButtonOn","Button")
	_chip_states(theme,"ChipButtonOn",INK,CREAM)
	theme.set_type_variation("ChipButtonAccent","Button")
	_chip_states(theme,"ChipButtonAccent",TANGERINE,INK)
	theme.set_type_variation("RailButton","Button")
	_button_states(theme,"RailButton",CREAM,PEACH,INK,14)
	theme.set_type_variation("RailButtonOn","Button")
	_button_states(theme,"RailButtonOn",PEACH,PEACH,INK,14)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var active: StyleBoxFlat=theme.get_stylebox(state,"RailButtonOn").duplicate()
		active.set_border_width_all(5)
		active.border_color=TANGERINE_DARK
		theme.set_stylebox(state,"RailButtonOn",active)
	for type in ["RailButton","RailButtonOn"]:
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			var compact_face: StyleBoxFlat=theme.get_stylebox(state,type).duplicate()
			compact_face.set_content_margin_all(4)
			compact_face.content_margin_top=28
			if state.ends_with("pressed"): sink(compact_face)
			theme.set_stylebox(state,type,compact_face)
	# #68: the top strip's square icon buttons keep the button face with a small margin around the icon.
	theme.set_type_variation("IconButton","Button")
	_button_states(theme,"IconButton",CREAM,PEACH,INK,14)
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var icon_face=theme.get_stylebox(state,"IconButton")
		if icon_face==null: continue
		icon_face=icon_face.duplicate()
		icon_face.set_content_margin_all(6)
		if state.ends_with("pressed"): sink(icon_face)
		theme.set_stylebox(state,"IconButton",icon_face)
	theme.set_constant("h_separation","IconButton",2)  # #68: the gap between a strip icon and the name under it
	theme.set_type_variation("CardButton","Button")
	_button_states(theme,"CardButton",CREAM,PEACH,INK,16)
	theme.set_type_variation("CardButtonOn","Button")
	_button_states(theme,"CardButtonOn",PEACH,PEACH,INK,16)
	var selected_card=button_style(PEACH,"normal",16)
	selected_card.shadow_color=TANGERINE
	selected_card.shadow_offset=Vector2(5,5)
	theme.set_stylebox("normal","CardButtonOn",selected_card)
	theme.set_type_variation("HeadingLabel","Label")
	theme.set_font("font","HeadingLabel",heading_font())
	theme.set_font_size("font_size","HeadingLabel",base_size+8)
	theme.set_color("font_color","HeadingLabel",INK)
	# The green ribbon that carries the title of every menu and plain panel.
	theme.set_type_variation("RibbonLabel","Label")
	theme.set_font("font","RibbonLabel",heading_font())
	theme.set_font_size("font_size","RibbonLabel",base_size+6)
	theme.set_color("font_color","RibbonLabel",CREAM)
	var ribbon=panel_style(TEAL_DARK,11,INK,0,0)
	ribbon.set_content_margin_all(6)
	ribbon.content_margin_left=24
	ribbon.border_width_left=9
	ribbon.border_color=Color("f1ae3c")
	theme.set_stylebox("normal","RibbonLabel",ribbon)
	theme.set_type_variation("CaptionLabel","Label")
	theme.set_font("font","CaptionLabel",strong_font())
	theme.set_font_size("font_size","CaptionLabel",maxi(11,base_size-4))
	theme.set_color("font_color","CaptionLabel",MUTED)
	theme.set_type_variation("ChipPanel","PanelContainer")
	var chip=panel_style(CREAM,14)
	chip.content_margin_top=3
	chip.content_margin_bottom=3
	chip.content_margin_left=12
	chip.content_margin_right=12
	theme.set_stylebox("panel","ChipPanel",chip)
	theme.set_type_variation("CashChipPanel","PanelContainer")
	var cash=chip.duplicate()
	cash.bg_color=TEAL_TINT
	theme.set_stylebox("panel","CashChipPanel",cash)
	theme.set_type_variation("NoteTint","PanelContainer")
	theme.set_stylebox("panel","NoteTint",panel_style(CARD,12,INK,2,0))
	theme.set_type_variation("WarnTint","PanelContainer")
	theme.set_stylebox("panel","WarnTint",panel_style(WARN_TINT,12,INK,2,0))


static func _chip_states(theme: Theme, type: String, fill: Color, ink: Color) -> void:
	for state in ["normal","hover","pressed","hover_pressed"]:
		var style=StyleBoxFlat.new()
		style.bg_color=fill if state=="normal" else (fill.lightened(0.12) if fill.get_luminance()<0.5 else PEACH)
		if state.ends_with("pressed"): style.bg_color=style.bg_color.darkened(0.08)
		style.set_corner_radius_all(10)
		style.content_margin_left=10
		style.content_margin_right=10
		style.content_margin_top=8
		style.content_margin_bottom=8
		theme.set_stylebox(state,type,style)
	var disabled=StyleBoxFlat.new()
	disabled.bg_color=SAND.darkened(0.04)
	disabled.set_corner_radius_all(10)
	disabled.set_content_margin_all(8)
	theme.set_stylebox("disabled",type,disabled)
	theme.set_stylebox("focus",type,focus_style(12))
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		theme.set_color(state,type,ink if state=="font_color" or fill.get_luminance()<0.5 else INK)
	theme.set_color("font_disabled_color",type,MUTED)


## Theme for older code paths that set their own overrides: applies the heading face to a label.
static func heading(label: Label, size: int=22) -> void:
	label.add_theme_font_override("font",heading_font())
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",INK)


## Draws a state marker with a distinct shape per state (circle, triangle, square, ring).
static func draw_state(canvas: CanvasItem, centre: Vector2, radius: float, state: String) -> void:
	var info: Dictionary=STATES.get(state,STATES.off)
	var colour: Color=info.colour
	match info.shape:
		"circle":
			canvas.draw_circle(centre,radius,colour)
			canvas.draw_arc(centre,radius,0,TAU,20,INK,2.0,true)
		"triangle":
			var points=PackedVector2Array([centre+Vector2(0,-radius*1.15),centre+Vector2(radius*1.1,radius*0.85),centre+Vector2(-radius*1.1,radius*0.85)])
			canvas.draw_colored_polygon(points,colour)
			points.append(points[0])
			canvas.draw_polyline(points,INK,2.0,true)
		"square":
			var box=Rect2(centre-Vector2.ONE*radius*0.9,Vector2.ONE*radius*1.8)
			canvas.draw_rect(box,colour)
			canvas.draw_rect(box,INK,false,2.0)
		_:
			canvas.draw_circle(centre,radius,CREAM)
			canvas.draw_arc(centre,radius,0,TAU,20,INK,2.0,true)
			canvas.draw_arc(centre,radius*0.45,0,TAU,12,MUTED,2.0,true)


## Whether a live control can receive programmatic focus.
static func focusable(control) -> bool:
	return is_instance_valid(control) and control is Control and control.is_visible_in_tree() \
		and not control.is_queued_for_deletion() and control.focus_mode!=Control.FOCUS_NONE \
		and not (control is BaseButton and control.disabled)


## #289: moves a floor panel's Back under its content at the bottom left, so it never scrolls out of view.
static func pin_back(panel: PanelContainer, back: Button) -> void:
	var content: Control=panel.get_child(0)
	var frame=VBoxContainer.new()
	frame.name="BackFrame"
	panel.add_child(frame)
	content.reparent(frame)
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if back.get_parent()==null: frame.add_child(back)
	else: back.reparent(frame)
	back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	back.set_meta("pinned_back",true)


## V03: the window measured in page pixels. A phone browser packs two or three device pixels into one page pixel, so
## its window counts as large while its text is tiny; only the web build is measured this way.
static func window_pixels(window: Window) -> Vector2i:
	return page_pixels(window.size,DisplayServer.screen_get_scale() if OS.has_feature("web") else 1.0)

static func page_pixels(size: Vector2i, density: float) -> Vector2i:
	return Vector2i(Vector2(size)/maxf(density,1.0))

## #326: how much the 1440 x 900 canvas is scaled to fit the window (1.0 at full size).
static func window_scale(pixels: Vector2i) -> float:
	return minf(float(pixels.x)/1440.0,float(pixels.y)/900.0)

## V04: a phone held sideways, which is flatter than the canvas and small.
static func phone_window(pixels: Vector2i) -> bool:
	return window_scale(pixels)<0.5 and pixels.x*900>pixels.y*1440

## Sets how the canvas fits this window and returns the width it has beyond 1440. The canvas fills every window wider than
## 16:10, such as a 16:9 screen (G-003). In a browser the page around it (game/web/page.html) takes care of taller windows.
## Deferred, because a new fit set while the engine still applies a resize leaves the picture squeezed or cropped;
## the change sends size_changed again, so everything is then laid out for it.
static func fit_canvas(window: Window) -> float:
	var pixels: Vector2i=window_pixels(window)
	var wide: bool=pixels.x*900>pixels.y*1440
	var aspect: Window.ContentScaleAspect=Window.CONTENT_SCALE_ASPECT_EXPAND if wide else Window.CONTENT_SCALE_ASPECT_KEEP
	if window.content_scale_aspect!=aspect: window.set_deferred("content_scale_aspect",aspect)
	return maxf(0.0,window.get_visible_rect().size.x-1440.0) if wide else 0.0

## #326: below 90% scale the HUD switches to its compact layout, whose larger canvas sizes keep text and targets
## at a readable size on screen instead of shrinking with the window.
static func compact_window(pixels: Vector2i) -> bool:
	return window_scale(pixels)<0.9

## Sizes for text, headings and the marks beside them; everything else in `theme` stays as it is.
static func set_text_size(theme: Theme, size: int) -> void:
	if theme.default_font_size==size: return
	theme.default_font_size=size
	theme.set_font_size("font_size","HeadingLabel",size+8)
	theme.set_font_size("font_size","RibbonLabel",size+6)
	theme.set_font_size("font_size","CaptionLabel",maxi(11,size-4))
	theme.set_font_size("title_font_size","Window",size)
	if size>BODY_SIZE: theme.set_constant("v_separation","PopupMenu",4)  # taller rows need less air between them
	style_control_icons(theme,size)

## Text sizes only, for a dialog, plain panel or menu in a small window; null when the window needs no growth.
## The look still comes from the theme above it.
static func text_theme(size: int) -> Theme:
	if size<=BODY_SIZE: return null
	if not _text_themes.has(size):
		_text_themes[size]=Theme.new()
		set_text_size(_text_themes[size],size)
	return _text_themes[size]

## What the Menu text setting adds to every page, dialog and menu over the floor: 0, 4 or 8 (G-213). The shell sets it.
static var menu_growth: int=0

## The body size that keeps text as large on screen as it is at full size, like the menus and reports.
static func body_size(pixels: Vector2i) -> int:
	return (roundi(BODY_SIZE/clampf(window_scale(pixels),0.5,1.0)) if compact_window(pixels) else BODY_SIZE)+menu_growth

## #62: the smallest text a small window should use: about 11 pixels on screen, or less where the canvas has no room
## for it. A phone held sideways has the wider canvas, so it can take larger type. 0 at full size.
static func least_text(pixels: Vector2i) -> int:
	return mini(int(on_screen(11.0,pixels)),26 if phone_window(pixels) else 21) if compact_window(pixels) else 0

## The canvas size that draws at least `screen_pixels` on screen at this window's scale.
static func on_screen(screen_pixels: float, pixels: Vector2i) -> float:
	return ceilf(screen_pixels/minf(1.0,window_scale(pixels)))

## The size of words drawn in a chart or a diagram, a little under the `body` text beside it, so it grows with that in a small window.
static func drawing_text(body: int) -> int:
	return maxi(14,roundi(body*0.85))

static func set_accessible(control: Control, name: String, description: String="") -> void:
	# B5: a tooltip never repeats the caption already on the control; it adds the description, if any.
	var caption: String=str(control.get("text")).strip_edges() if "text" in control else ""
	if caption==name.strip_edges(): control.tooltip_text=description
	else: control.tooltip_text=name if description.is_empty() else "%s\n%s" % [name,description]
	if "accessibility_name" in control: control.set("accessibility_name",name)
	if not description.is_empty() and "accessibility_description" in control: control.set("accessibility_description",description)
