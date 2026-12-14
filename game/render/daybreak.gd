extends Node2D
## A miniature shift using the same sprite atlas as the workshop. No live shift is running.
const Floor=preload("res://game/render/floor_art.gd")
const Machine=preload("res://game/render/machine_art.gd")
const Ink=Color("203637")
const Gold=Color("edaf45")

static func mount(target: TextureRect) -> void:
	var stage=SubViewport.new()
	stage.size=Vector2i(1440,900)
	stage.disable_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ONCE
	target.add_child(stage)
	stage.add_child(new())
	target.texture=stage.get_texture()
	target.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST

func point(x: float,y: float) -> Vector2:
	return Vector2(1080+(x-y)*86,120+(x+y)*43)

func box(x: float,y: float,w: float,h: float,c: Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)

func poly(points: Array,c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),c)

func sprite(tex: Texture2D,at: Vector2,width: float,flip: bool=false) -> void:
	var h=width*tex.get_height()/tex.get_width()
	draw_set_transform(at,0,Vector2(-1 if flip else 1,1))
	draw_texture_rect(tex,Rect2(-width/2,-h,width,h),false)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	box(0,0,1440,900,Color("16383c"))
	for j in 24:
		draw_line(Vector2(0,j*50),Vector2(1440,j*50-720),Color("214347"),2)
		draw_line(Vector2(0,j*50-720),Vector2(1440,j*50),Color("214347"),2)
	for i in 10:
		for j in 8:
			var a=point(i,j)
			poly([a,point(i+1,j),point(i+1,j+1),point(i,j+1)],Color("ac9879"))
			poly([a+Vector2(0,1),point(i+1,j)+Vector2(-2,0),point(i+1,j+1)-Vector2(0,1),point(i,j+1)+Vector2(2,0)],Color("f5e5c6") if (i+j)%2 else Color("ebd9bb"))
	for j in 8:
		var a=point(j,0)
		var b=point(j+1,0)
		var c=point(0,j)
		var d=point(0,j+1)
		for pair in [[a,b],[c,d]]:
			var u: Vector2=pair[0]
			var v: Vector2=pair[1]
			var rise=Vector2(0,184)
			poly([u,v,v-rise,u-rise],Color("c87847") if u==a and v==b else Color("e9af69"))
			poly([u,v,v-Vector2(0,40),u-Vector2(0,40)],Color("537a75"))
			for top in [62,118]:
				var n=u.lerp(v,0.08)-Vector2(0,top)
				var m=u.lerp(v,0.92)-Vector2(0,top)
				poly([n,m,m-Vector2(0,47),n-Vector2(0,47)],Color("ffe6a0") if j%3 else Color("ffce77"))
				draw_line(n.lerp(m,0.5),n.lerp(m,0.5)-Vector2(0,47),Ink,4)
				draw_line(n,m,Ink,4)
			draw_line(u,u-rise,Ink,8)
			draw_line(u-rise,v-rise,Ink,12)
	for j in 4:
		var a=point(0,j*2+0.2)
		var b=point(0,j*2+1.5)
		poly([a,b,b+Vector2(370,100),a+Vector2(370,100)],Color("fff6a54e"))
	for x in [3.6,5.35]:
		draw_line(point(x,0),point(x,8),Color("ca8d32"),9)
		draw_line(point(x,0),point(x,8),Color("fff4ae"),4)
	for j in range(7):
		var a=point(3.75,j+0.28)
		draw_line(a,a+Vector2(17,-9),Ink,5)
		draw_line(a+Vector2(18,-9),a+Vector2(35,0),Ink,5)
	sprite(Floor.texture("s04"),point(0.7,1.3),176,true)
	sprite(Floor.texture("s02"),point(2,0.6),246)
	sprite(Floor.texture("s08"),point(0.7,2.55),105)
	sprite(Floor.texture("p00"),point(5,1.1),215)
	sprite(Machine.texture(Machine.machine_id({"kind":0}),true),point(2,3.0),282,true)
	sprite(load("res://Art/Sprites/crew-0-work.png"),point(3,3.1)+Vector2(0,34),192)
	sprite(Floor.texture("s03"),point(6.8,2.9),218)
	sprite(Machine.texture(Machine.machine_id({"kind":1}),true),point(6.1,4.4),272)
	sprite(load("res://Art/Sprites/crew-2.png"),point(5.1,4.3)+Vector2(0,29),171,true)
	sprite(load("res://Art/Sprites/pallet.png"),point(2,6),122)
	sprite(load("res://Art/Sprites/crew-1-carry.png"),point(4.55,6.25)+Vector2(0,32),188)
	sprite(Machine.texture(Machine.machine_id({"kind":2}),true),point(7.45,6.5),260)
	sprite(Floor.texture("s08"),point(8.35,7),116)
	sprite(load("res://Art/Sprites/crew-3-work.png"),point(6.45,7.3)+Vector2(0,34),180,true)
	for j in 10:
		var a=point(j,8)
		var b=point(j+1,8)
		poly([a,b,b+Vector2(0,36),a+Vector2(0,36)],Color("88634d"))
		draw_line(a,b,Ink,5)
		draw_line(a+Vector2.DOWN*30,b+Vector2.DOWN*30,Ink,6)
