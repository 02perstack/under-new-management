extends RefCounted
## The build catalogue's printed look: serif type, painted paper, and the things left on the desk.
## Textures come from harness/art_source/catalogue.py. No state; build_catalogue_ui.gd does the layout.

const UiTheme=preload("res://game/ui/ui_theme.gd")

## The game's own palette (ui_theme.gd), so the book reads as part of the same world.
const INK=UiTheme.INK
const SEPIA=Color("5b3f2a")
const MUTED=UiTheme.MUTED
const FADED=Color("6f6256")
const RED=UiTheme.TANGERINE_DARK
const ORANGE=UiTheme.TANGERINE
const PEACH=UiTheme.PEACH
const TEAL=UiTheme.TEAL
const PAPER=Color("f4ead4")
const WHITE_PAPER=UiTheme.CREAM
const ON_DESK=Color("f3e3c3")

const REGULAR_PATH="res://Art/Fonts/STIXGeneral.ttf"
const BOLD_PATH="res://Art/Fonts/STIXGeneralBol.ttf"
const ITALIC_PATH="res://Art/Fonts/STIXGeneralItalic.ttf"

static var _cache: Dictionary={}


static func art(name: String) -> Texture2D:
	var path: String="res://Art/Catalogue/"+name
	if not _cache.has(path): _cache[path]=load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


static func _face(path: String, spacing: int=0) -> Font:
	var key: String="%s:%d" % [path,spacing]
	if _cache.has(key): return _cache[key]
	var face:=FontVariation.new()
	face.base_font=load(path) if ResourceLoader.exists(path) else UiTheme.body_font()
	face.fallbacks=[UiTheme.body_font()]
	face.spacing_glyph=spacing
	_cache[key]=face
	return face


static func headline() -> Font: return UiTheme.heading_font()
static func regular() -> Font: return _face(REGULAR_PATH)
static func bold() -> Font: return _face(BOLD_PATH)
static func italic() -> Font: return _face(ITALIC_PATH)
## Letterspaced capitals for running heads.
static func spaced() -> Font: return _face(BOLD_PATH,3)
static func tight() -> Font: return _face(BOLD_PATH,1)


static func box(fill: Color, padding: int=0, border: int=0, border_colour: Color=SEPIA) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border_colour
	style.set_border_width_all(border)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: style.set_content_margin(side,padding)
	return style


static func painted(name: String, padding: int, tile: bool=false) -> StyleBox:
	var texture: Texture2D=art(name)
	if texture==null: return box(PAPER,padding)
	var style:=StyleBoxTexture.new()
	style.texture=texture
	if tile:
		style.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		style.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: style.set_content_margin(side,padding)
	return style


## A small outlined label, like the chips in the game's HUD.
static func pill(fill: Color, edge: Color) -> StyleBoxFlat:
	var style:=box(fill,3,2,edge)
	style.set_corner_radius_all(6)
	style.content_margin_left=7
	style.content_margin_right=7
	return style


## An index tab in the game's chip style: cream, outlined, hard-shadowed, with the section's colour down its edge.
static func tab(colour: Color, open: bool, lit: bool) -> StyleBoxFlat:
	var style:=box(PEACH if open else (Color.WHITE if lit else UiTheme.CREAM),9,2,INK)
	style.border_width_left=10
	style.border_color=INK
	style.set_corner_radius_all(0)
	style.corner_radius_top_left=10
	style.corner_radius_bottom_left=10
	style.content_margin_left=16
	style.shadow_color=INK
	style.shadow_size=1
	style.shadow_offset=Vector2(-3 if open else -2,3 if open else 2)
	style.set_meta("swatch",colour)
	return style


## An unavailable button on the dark desk: dull sand, quieter than a working button but still readable.
static func faded() -> StyleBoxFlat:
	return UiTheme.button_style(Color("a3937a"),"disabled")


static func _buttons(theme: Theme, type: String, normal: StyleBox, hover: StyleBox, ink: Color) -> void:
	for state in ["normal","disabled"]: theme.set_stylebox(state,type,normal)
	for state in ["hover","pressed","hover_pressed"]: theme.set_stylebox(state,type,hover)
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		theme.set_color(state,type,ink)
	theme.set_color("font_disabled_color",type,Color(ink,0.5))


## Everything inside the catalogue: serif type, ink on paper, no app-style chrome.
static func theme() -> Theme:
	var out:=Theme.new()
	out.default_font=regular()
	for type in ["Label","Button","LineEdit","CardButton","CardButtonOn","ChipButton","ChipButtonOn","AccentButton","TealButton"]:
		out.set_font("font",type,regular())
	out.set_font("font","HeadingLabel",bold())
	out.set_font("font","CaptionLabel",italic())
	for type in ["Label","HeadingLabel"]: out.set_color("font_color",type,INK)
	out.set_color("font_color","CaptionLabel",FADED)
	var clear:=box(Color.TRANSPARENT,8)
	var tint:=box(Color(SEPIA,0.09),8)
	_buttons(out,"Button",box(Color.TRANSPARENT,8,1),box(Color(SEPIA,0.09),8,1),INK)
	for type in ["CardButton","CardButtonOn"]: _buttons(out,type,box(Color.TRANSPARENT),box(Color(SEPIA,0.05)),INK)
	_buttons(out,"ChipButton",clear,tint,FADED)
	var chosen: StyleBoxFlat=box(Color.TRANSPARENT,8)
	chosen.border_width_bottom=2
	chosen.border_color=RED
	_buttons(out,"ChipButtonOn",chosen,chosen,INK)
	# Order and Done are the game's own buttons: orange and teal, outlined, with the hard shadow.
	var game: Theme=UiTheme.build()
	for type in ["AccentButton","TealButton"]:
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			if game.has_stylebox(state,type): out.set_stylebox(state,type,game.get_stylebox(state,type))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
			if game.has_color(state,type): out.set_color(state,type,game.get_color(state,type))
		out.set_font("font",type,UiTheme.strong_font())
	out.set_stylebox("disabled","TealButton",faded())
	out.set_color("font_disabled_color","TealButton",INK)
	for state in ["normal","focus"]:
		var field:=box(WHITE_PAPER if state=="normal" else Color.TRANSPARENT,10,2 if state=="normal" else 3,INK if state=="normal" else UiTheme.TEAL_DARK)
		field.set_corner_radius_all(8)
		out.set_stylebox(state,"LineEdit",field)
	out.set_color("font_color","LineEdit",INK)
	out.set_color("font_placeholder_color","LineEdit",FADED)
	out.set_stylebox("panel","NoteTint",box(Color(SEPIA,0.07),10))
	for type in ["ChipPanel","CashChipPanel"]: out.set_stylebox("panel",type,box(Color.TRANSPARENT,4))
	return out


## Prints a picture as a one-ink engraving: cross-hatched by shade, so the paper shows through.
static func engraving() -> ShaderMaterial:
	if _cache.has("engraving"): return _cache["engraving"]
	var shader:=Shader.new()
	shader.code="""shader_type canvas_item;
void fragment(){
	float shade=1.0-dot(COLOR.rgb,vec3(0.3,0.59,0.11));
	vec2 p=FRAGCOORD.xy;
	float one=step(fract((p.x+p.y)/4.0),clamp(shade*1.25-0.12,0.0,0.85));
	float two=step(fract((p.x-p.y)/4.0),clamp(shade*1.6-0.75,0.0,0.7));
	float wash=shade*0.34;
	float ink=clamp(max(max(one,two)*0.92,wash)+step(0.78,shade)*0.6,0.0,1.0);
	COLOR=vec4(vec3(0.22,0.14,0.09),ink*COLOR.a+0.06*COLOR.a);
}"""
	var material:=ShaderMaterial.new()
	material.shader=shader
	_cache["engraving"]=material
	return material


## An engraved plate: the picture over a hatched shadow, with no frame.
class Plate extends Control:
	var texture: Texture2D

	func _draw() -> void:
		var floor_y: float=size.y*0.82
		for row in 9:
			var reach: float=size.x*0.42*sqrt(maxf(0.0,1.0-pow((row-4)/4.6,2)))
			draw_line(Vector2(size.x*0.5-reach,floor_y+row*3-12),Vector2(size.x*0.5+reach,floor_y+row*3-12),Color(SEPIA,0.2),1.0,true)


class Picture extends Control:
	var texture: Texture2D

	func _draw() -> void:
		if texture==null: return
		var fit: float=minf(size.x/texture.get_width(),size.y/texture.get_height())
		var drawn: Vector2=Vector2(texture.get_size())*fit
		draw_texture_rect(texture,Rect2((size-drawn)*0.5,drawn),false)


## One advertisement's printed furniture: a column rule under it, and the reader's mark when chosen.
class Frame extends Control:
	var chosen: bool=false

	func _draw() -> void:
		draw_line(Vector2(10,size.y-4),Vector2(size.x-10,size.y-4),Color(SEPIA,0.55),1.0)
		draw_line(Vector2(size.x*0.3,size.y-1),Vector2(size.x*0.7,size.y-1),Color(SEPIA,0.3),1.0)
		if not chosen: return
		draw_rect(Rect2(2,4,size.x-4,size.y-12),Color(UiTheme.FLOOR_GOLD,0.2))
		# A red-pencil tick in the margin, pressed harder on the way up.
		var at:=Vector2(size.x-34,26)
		draw_polyline(PackedVector2Array([at+Vector2(-9,-2),at+Vector2(-3,7),at+Vector2(1,4)]),Color(UiTheme.TEAL_DARK,0.9),3.0,true)
		draw_polyline(PackedVector2Array([at+Vector2(-3,6),at+Vector2(6,-9),at+Vector2(18,-21)]),Color(UiTheme.TEAL_DARK,0.85),4.0,true)


static func blot(page: Control, centre: Vector2, radius: float, turn: float, strength: float=1.0) -> void:
	var texture: Texture2D=art("stain.png")
	if texture==null: return
	page.draw_set_transform(centre,turn)
	page.draw_texture_rect(texture,Rect2(-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(1,1,1,strength))
	page.draw_set_transform(Vector2.ZERO)


## The painted leaves, then this spread's own handling marks (`leaf` picks them, always the same way).
static func page(canvas: Control, leaf: int) -> void:
	var wide: float=canvas.size.x
	var tall: float=canvas.size.y
	var texture: Texture2D=art("spread.jpg")
	if texture!=null: canvas.draw_texture_rect(texture,Rect2(Vector2.ZERO,canvas.size),false)
	else: canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),PAPER)
	# Running rules inside each leaf's margin.
	for start in [14.0,wide*0.5+14.0]:
		var rule:=Rect2(start,12,wide*0.5-28,tall-24)
		canvas.draw_rect(rule,Color(SEPIA,0.5),false,1.0)
		canvas.draw_rect(rule.grow(-3),Color(SEPIA,0.3),false,1.0)
	match leaf%3:
		0:
			blot(canvas,Vector2(wide-78,66),74,0.4,0.8)
			blot(canvas,Vector2(wide-150,28),50,2.6,0.45)
		1: blot(canvas,Vector2(46,tall-66),82,3.6,0.65)
		2: blot(canvas,Vector2(wide*0.5+40,tall-34),52,1.2,0.4)
	# A crease from being folded back.
	var from:=Vector2(wide*(0.84+0.03*(leaf%3)),tall)
	var to:=Vector2(wide,tall*(0.80-0.04*(leaf%4)))
	canvas.draw_line(from,to,Color(SEPIA,0.16),1.0,true)
	canvas.draw_line(from+Vector2(1.5,1.5),to+Vector2(1.5,1.5),Color(1,1,0.95,0.45),2.0,true)
	# A paper marker left in.
	var flag_y: float=tall*(0.26+0.12*(leaf%4))
	var colour: Color=[Color("c9562f"),Color("39776b"),Color("cda23a")][leaf%3]
	canvas.draw_rect(Rect2(wide-12,flag_y+3,30,20),Color(0,0,0,0.25))
	canvas.draw_rect(Rect2(wide-14,flag_y,30,20),Color(colour,0.9))


## The leather boards, with a tooled line, and the shadow the book casts.
static func cover(book: Control) -> void:
	var area:=Rect2(Vector2.ZERO,book.size)
	book.draw_rect(Rect2(area.position+Vector2(6,7),area.size),Color(0,0,0,0.55))
	var hide: Texture2D=art("leather.jpg")
	if hide!=null: book.draw_texture_rect(hide,area,true)
	book.draw_rect(area,INK,false,3.0)
	book.draw_rect(area.grow(-6),Color(UiTheme.TANGERINE,0.9),false,2.0)


static func corner(button: Button, side: int) -> void:
	var texture: Texture2D=art("curl.png")
	if texture==null: return
	var span: float=button.size.y*(1.18 if button.is_hovered() else 1.0)
	var at:=Vector2(button.size.x,button.size.y)
	if side<0:
		button.draw_set_transform(Vector2(0,at.y),0.0,Vector2(-1,1))
		button.draw_texture_rect(texture,Rect2(0,-span,span,span),false)
		button.draw_set_transform(Vector2.ZERO)
	else: button.draw_texture_rect(texture,Rect2(at-Vector2(span,span),Vector2(span,span)),false)


static func slip(panel: Control) -> void:
	var texture: Texture2D=art("slip.jpg")
	panel.draw_rect(Rect2(Vector2(5,6),panel.size),Color(0,0,0,0.55))
	if texture!=null: panel.draw_texture_rect(texture,Rect2(Vector2.ZERO,panel.size),false)
	panel.draw_rect(Rect2(Vector2.ZERO,panel.size),INK,false,3.0)
	panel.draw_rect(Rect2(Vector2(9,9),panel.size-Vector2(18,18)),Color(UiTheme.TANGERINE,0.7),false,1.0)
	# Perforations along the tear-off edge.
	for y in range(14,int(panel.size.y)-10,14): panel.draw_circle(Vector2(1,y),3.0,Color(0.16,0.1,0.07,0.8))


static func clip(holder: Control) -> void:
	var texture: Texture2D=art("paperclip.png")
	if texture==null: return
	holder.draw_set_transform(Vector2(holder.size.x-64,-84),0.1) # the slip's top margin is 50 px
	holder.draw_texture(texture,Vector2.ZERO)
	holder.draw_set_transform(Vector2.ZERO)


static func desk(panel: Control) -> void:
	var texture: Texture2D=art("desk.jpg")
	if texture!=null: panel.draw_texture_rect(texture,Rect2(Vector2.ZERO,panel.size),false)


## A dotted leader under each line of the order slip, as on a printed form.
static func leaders(facts: GridContainer) -> void:
	for index in range(1,facts.get_child_count(),2):
		var answer: Control=facts.get_child(index)
		var y: float=answer.position.y+answer.size.y+1
		for x in range(0,int(facts.size.x),6): facts.draw_rect(Rect2(x,y,2,1),Color(SEPIA,0.45))
