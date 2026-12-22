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
const FOCUS=Color("1f6e67")

## Shared floor presentation colours.
const FLOOR_INK=Color("e6eee9")
const FLOOR_GOLD=Color("f7c979")
const FLOOR_TEAL=Color("69d4bd")

## Legacy panel fill; surface() maps it to the current theme.
const PANEL_DARK=Color("142b32")

const OUTLINE=3
const SHADOW=4
const TARGET=44
const BODY_SIZE=16

const BODY_PATH="res://Art/Fonts/Nunito-Variable.ttf"
const HEADING_PATH="res://Art/Fonts/Baloo2-Variable.ttf"

## Crew and machine states. Each pairs a colour with a shape and a word so colour is never the only cue.
const STATES={
	"working":{"colour":LEAF,"shape":"circle","word":"Working"},
	"attention":{"colour":BUTTER,"shape":"triangle","word":"Needs attention"},
	"stopped":{"colour":CORAL,"shape":"square","word":"Stopped"},
	"off":{"colour":STONE,"shape":"ring","word":"Off shift or on break"}
}

static var _fonts: Dictionary={}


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
	font.fallbacks=[ThemeDB.fallback_font]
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
## The label becomes as wide as its text and is centred on `centre_x`.
static func fit_plate(label: Label, centre_x: float) -> void:
	if not label.has_theme_stylebox_override("normal"):
		var style: StyleBoxFlat=panel_style(CREAM,8,INK,1,0)
		style.set_content_margin_all(4)
		label.add_theme_stylebox_override("normal",style)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var font: Font=label.get_theme_font("font")
	var font_size: int=label.get_theme_font_size("font_size")
	label.size=Vector2(ceilf(font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)+20.0,ceilf(font.get_height(font_size))+8.0)
	label.position.x=centre_x-label.size.x*0.5


## Button face; vertical margins keep every button at least 44 px tall at body size.
static func button_style(fill: Color, state: String="normal", radius: int=12) -> StyleBoxFlat:
	var offset: int=2
	if state=="pressed": offset=1
	if state=="disabled": offset=0
	var style=panel_style(fill,radius,INK,2 if state=="normal" else OUTLINE,offset)
	if state=="disabled": style.border_color=MUTED
	style.content_margin_left=14
	style.content_margin_right=14
	style.content_margin_top=10
	style.content_margin_bottom=10
	return style


## High-visibility keyboard/controller focus ring drawn outside the control's own outline.
static func focus_style(radius: int=14) -> StyleBoxFlat:
	var style=StyleBoxFlat.new()
	style.draw_center=false
	style.border_color=FOCUS
	style.set_border_width_all(4)
	style.set_corner_radius_all(radius)
	style.set_expand_margin_all(4)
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
	theme.set_color("icon_normal_color",type,ink)
	theme.set_color("icon_hover_color",type,ink)
	theme.set_color("icon_pressed_color",type,ink)
	theme.set_color("icon_focus_color",type,ink)


static func build(base_size: int=BODY_SIZE) -> Theme:
	var theme=Theme.new()
	theme.default_font=body_font()
	theme.default_font_size=base_size
	style_controls(theme)
	style_fields_and_windows(theme)
	style_bars_and_lists(theme)
	style_hud_variations(theme,base_size)
	return theme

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
	theme.set_color("font_color","LinkButton",FOCUS)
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
	var dialog=StyleBoxFlat.new()
	dialog.bg_color=CREAM
	dialog.set_content_margin_all(12)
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
	theme.set_stylebox("tab_selected","TabBar",button_style(PEACH))
	theme.set_stylebox("tab_unselected","TabBar",button_style(CREAM))
	theme.set_stylebox("tab_hovered","TabBar",button_style(PEACH))
	theme.set_color("font_selected_color","TabBar",INK)
	theme.set_color("font_unselected_color","TabBar",INK)
	theme.set_color("font_hovered_color","TabBar",INK)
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
	_button_states(theme,"TealButton",TEAL_DARK,FOCUS,CREAM)
	theme.set_type_variation("ChipButton","Button")
	_chip_states(theme,"ChipButton",SAND,INK)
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
			theme.set_stylebox(state,type,compact_face)
	# #68: the top strip's square icon buttons keep the button face with a small margin around the icon.
	theme.set_type_variation("IconButton","Button")
	_button_states(theme,"IconButton",CREAM,PEACH,INK,14)
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var icon_face=theme.get_stylebox(state,"IconButton")
		if icon_face==null: continue
		icon_face=icon_face.duplicate()
		icon_face.set_content_margin_all(6)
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


## #326: how much the 1440 x 900 canvas is scaled to fit the window (1.0 at full size).
static func window_scale(pixels: Vector2i) -> float:
	return minf(float(pixels.x)/1440.0,float(pixels.y)/900.0)

## #326: below 90% scale the HUD switches to its compact layout, whose larger canvas sizes keep text and targets
## at a readable size on screen instead of shrinking with the window.
static func compact_window(pixels: Vector2i) -> bool:
	return window_scale(pixels)<0.9

## The canvas size that draws at least `screen_pixels` on screen at this window's scale.
static func on_screen(screen_pixels: float, pixels: Vector2i) -> float:
	return ceilf(screen_pixels/minf(1.0,window_scale(pixels)))

static func set_accessible(control: Control, name: String, description: String="") -> void:
	# B5: a tooltip never repeats the caption already on the control; it adds the description, if any.
	var caption: String=str(control.get("text")).strip_edges() if "text" in control else ""
	if caption==name.strip_edges(): control.tooltip_text=description
	else: control.tooltip_text=name if description.is_empty() else "%s\n%s" % [name,description]
	if "accessibility_name" in control: control.set("accessibility_name",name)
	if not description.is_empty() and "accessibility_description" in control: control.set("accessibility_description",description)
