extends Control
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

signal site_selected(index: int)

const BASE_SIZE=Vector2(570,210)
const SITES=[Vector2(94,118),Vector2(247,67),Vector2(432,83),Vector2(483,160)]
const PLOTS=["b9a871","aab188","9b9f74","b5a37f"]
const ROOFS=["898b7a","b86142","657f88","c38f51"]
const TARGET_SIZE=Vector2(88,66)
const MAP_INK=Color("513e30")
var site_names: Array[String]=[]
var hotspots: Array[Button]=[]
var awards: Array[int]=[]
## The site a newcomer should take; it carries a flag with words.
var first_site: int=-1
var hovered_site: int=-1
var selected_site: int=0:
	set(value):
		selected_site=value
		for index in hotspots.size():
			hotspots[index].set_pressed_no_signal(index==selected_site)
		queue_redraw()

func _ready() -> void:
	custom_minimum_size=BASE_SIZE
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	var clear_style=StyleBoxEmpty.new()
	var focus_style=StyleBoxFlat.new()
	focus_style.bg_color=Color.TRANSPARENT
	focus_style.border_color=MAP_INK
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(7)
	for index in SITES.size():
		var target=Button.new()
		target.name="Site%d" % (index+1)
		target.toggle_mode=true
		target.button_pressed=index==selected_site
		target.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		target.accessibility_name=site_names[index] if index<site_names.size() else L.f("Site %d",[index+1])
		if index==first_site: target.accessibility_name=L.t(target.accessibility_name)+". "+L.t("Start here")
		target.tooltip_text=target.accessibility_name
		for state in ["normal","hover","pressed","hover_pressed"]:
			target.add_theme_stylebox_override(state,clear_style)
		target.add_theme_stylebox_override("focus",focus_style)
		target.mouse_entered.connect(func(): hovered_site=index; queue_redraw())
		target.mouse_exited.connect(func(): hovered_site=-1; queue_redraw())
		target.pressed.connect(func():
			selected_site=index
			site_selected.emit(index)
		)
		add_child(target)
		hotspots.append(target)
	resized.connect(layout_hotspots)
	layout_hotspots()

func layout_hotspots() -> void:
	var factor=size/BASE_SIZE
	for index in hotspots.size():
		var hotspot: Button=hotspots[index]
		hotspot.position=(SITES[index]-TARGET_SIZE*0.5+Vector2(0,4))*factor
		hotspot.size=TARGET_SIZE*factor
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0.0,size/BASE_SIZE)
	draw_rect(Rect2(Vector2.ZERO,BASE_SIZE),Color("d6c5a3"))
	var river=PackedVector2Array([Vector2(-30,199),Vector2(62,190),Vector2(161,195),Vector2(284,170),Vector2(381,173),Vector2(449,131),Vector2(578,117)])
	draw_polyline(river,Color("8aa7a1"),32,true)
	draw_polyline(river,Color("aac0ae"),19,true)
	var road=PackedVector2Array([Vector2(-20,147),Vector2(87,145),Vector2(225,102),Vector2(303,109),Vector2(450,113),Vector2(501,181),Vector2(587,187)])
	draw_polyline(road,Color("ad9572"),13,true)
	draw_polyline(road,Color("e6d3aa"),9,true)
	for index in SITES.size():
		draw_site(SITES[index],index)
	for point in [Vector2(27,60),Vector2(54,69),Vector2(132,46),Vector2(158,54),Vector2(339,54),Vector2(367,61),Vector2(532,53),Vector2(556,72),Vector2(339,131),Vector2(350,146),Vector2(102,175)]:
		draw_circle(point+Vector2(3,3),9,Color("b5ad83"))
		draw_circle(point,8,Color("718263"))
		draw_circle(point-Vector2(2,3),5,Color("889578"))
	for index in SITES.size():
		var pin: Vector2=SITES[index]+Vector2(0,26)
		var selected=index==selected_site
		var factor=size/BASE_SIZE
		draw_set_transform(pin*factor,0.0,Vector2.ONE*minf(factor.x,1.0))
		if selected or index==hovered_site:
			draw_arc(Vector2.ZERO,15.0,0.0,TAU,24,Color("fff1c4") if selected else Color("755644"),2.0,true)
		draw_circle(Vector2.ZERO,12,MAP_INK)
		draw_circle(Vector2.ZERO,9,Color("efc375") if selected else Color("f1e2be"))
		draw_string(get_theme_default_font(),Vector2(-4,5),str(index+1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("3a3026"))
	if first_site>=0:
		var words: String=L.t("Start here")
		var letters: int=int(UiTheme.on_screen(12.0,UiTheme.window_pixels(get_window())))
		var font: Font=get_theme_default_font()
		var sign_size: Vector2=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,letters)+Vector2(14,4)
		var corner: Vector2=(SITES[first_site]+Vector2(46,-22))*size/BASE_SIZE
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		draw_style_box(UiTheme.panel_style(Color("efc375"),6,MAP_INK),Rect2(corner,sign_size))
		draw_string(font,corner+Vector2(7,2+font.get_ascent(letters)),words,HORIZONTAL_ALIGNMENT_LEFT,-1,letters,Color("3a3026"))
	draw_set_transform(Vector2.ZERO,0.0,size/BASE_SIZE)
	draw_rect(Rect2(Vector2(1,1),BASE_SIZE-Vector2(2,2)),Color("a08866"),false,2.0)

func draw_site(point: Vector2, index: int) -> void:
	if index<hotspots.size() and not hotspots[index].visible: return
	draw_colored_polygon(PackedVector2Array([point+Vector2(-40,5),point+Vector2(13,-13),point+Vector2(43,4),point+Vector2(-9,24)]),Color(PLOTS[index]))
	if selected_site==index:
		draw_polyline(PackedVector2Array([point+Vector2(-40,5),point+Vector2(13,-13),point+Vector2(43,4),point+Vector2(-9,24),point+Vector2(-40,5)]),Color("155248"),3,true)
	if index in awards:
		var post=point+Vector2(-32,6)
		draw_line(post,post-Vector2(0,38),MAP_INK,2)
		draw_colored_polygon(PackedVector2Array([post-Vector2(0,38),post+Vector2(20,-32),post-Vector2(0,24)]),Color("16604d"))
	if index==0:
		for offset in [Vector2(-16,0),Vector2(6,-7),Vector2(15,1)]:
			draw_line(point+offset,point+offset-Vector2(0,10),Color("b9612d"),4)
			draw_circle(point+offset-Vector2(0,10),2,Color("fff3ce"))
		draw_polyline(PackedVector2Array([point+Vector2(-26,4),point+Vector2(10,-9),point+Vector2(27,1),point+Vector2(-8,13),point+Vector2(-26,4)]),Color("8c8063"),2,true)
		return
	var front=point+Vector2(-23,6)
	var side=point+Vector2(14,-7)
	var back=point+Vector2(35,2)
	var lower=point+Vector2(-2,16)
	var height=Vector2(0,-23-index*2)
	draw_colored_polygon(PackedVector2Array([front,lower,lower+height,front+height]),Color("b08864"))
	draw_colored_polygon(PackedVector2Array([lower,back,back+height,lower+height]),Color("ead3a9"))
	draw_colored_polygon(PackedVector2Array([front+height,side+height,back+height,lower+height]),Color(ROOFS[index]))
	for x in [0,10,20]:
		var ridge=front+height+Vector2(x,-x*0.35)
		draw_line(ridge,ridge+Vector2(21,10),Color(1,1,1,0.32),2,true)
	if index==2:
		for x in [-32,-22]:
			draw_rect(Rect2(point+Vector2(x,4),Vector2(9,7)),Color("845335"))
			draw_rect(Rect2(point+Vector2(x,4),Vector2(9,2)),Color("ebc886"))
	if index==3:
		var dial=point+Vector2(9,-22)
		draw_circle(dial,10,MAP_INK)
		draw_circle(dial,8,Color("fff2c7"))
		draw_polyline(PackedVector2Array([dial-Vector2(0,6),dial,dial+Vector2(5,2)]),MAP_INK,2,true)
	for offset in [5,17,29]:
		var window=lower+Vector2(offset,-offset*0.37-13)
		draw_rect(Rect2(window,Vector2(7,5)),Color("5c7574"))

